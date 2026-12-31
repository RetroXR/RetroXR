#include "YuvToRgba.hpp"
#include "RenderThread.hpp"
#include "YuvMatrix.hpp"
#include "YuvToRgbaSpirv.hpp"

#include <godot_cpp/classes/rd_pipeline_specialization_constant.hpp>
#include <godot_cpp/classes/rd_shader_spirv.hpp>
#include <godot_cpp/classes/rd_texture_format.hpp>
#include <godot_cpp/classes/rd_texture_view.hpp>
#include <godot_cpp/classes/rd_uniform.hpp>
#include <godot_cpp/classes/rendering_device.hpp>
#include <godot_cpp/variant/typed_array.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <chrono>
#include <condition_variable>
#include <cstring>

using namespace godot;

namespace Xenu
{

namespace
{

struct Params
{
    float to_rgb[3][4];
    int32_t chroma_width;
    int32_t chroma_height;
    int32_t luma_pitch;
    int32_t chroma_pitch;
    int32_t u_at;
    int32_t v_at;
    float scale;
};
static_assert(sizeof(Params) == 76, "the shader's push constant, to the byte or the engine refuses it");

// The pixels one workgroup writes: 8 x 8 invocations of 4 x 2 (shaders/yuv_to_rgba.comp).
constexpr unsigned kGroupWidth = 32;
constexpr unsigned kGroupHeight = 16;

// The shader, shared by every player. Its RIDs belong to the render thread.
enum class ShaderState
{
    None,
    Building,
    Ready,
    Failed
};
std::mutex s_shader_mutex;
std::condition_variable s_shader_changed;
ShaderState s_shader_state = ShaderState::None;
struct Shader
{
    RID shader;
    RID pipeline;
    RID wide_pipeline; // for samples of two bytes
};
// Made with the shader and not before: a RID as a static asks the engine to construct it while the
// library is still being loaded, and the library then fails to.
std::unique_ptr<Shader> s_shader;

bool build_shader()
{
    RenderingDevice *rd = Device();
    if (!rd)
    {
        return false;
    }
    PackedByteArray code;
    code.resize(sizeof(kYuvToRgbaSpirv));
    std::memcpy(code.ptrw(), kYuvToRgbaSpirv, sizeof(kYuvToRgbaSpirv));
    Ref<RDShaderSPIRV> spirv;
    spirv.instantiate();
    spirv->set_stage_bytecode(RenderingDevice::SHADER_STAGE_COMPUTE, code);
    s_shader = std::make_unique<Shader>();
    s_shader->shader = rd->shader_create_from_spirv(spirv, "vlc_yuv_to_rgba");
    if (!s_shader->shader.is_valid())
    {
        return false;
    }
    s_shader->pipeline = rd->compute_pipeline_create(s_shader->shader);
    Ref<RDPipelineSpecializationConstant> wide;
    wide.instantiate();
    wide->set_constant_id(0);
    wide->set_value(true);
    TypedArray<RDPipelineSpecializationConstant> constants;
    constants.push_back(wide);
    s_shader->wide_pipeline = rd->compute_pipeline_create(s_shader->shader, constants);
    return s_shader->pipeline.is_valid() && s_shader->wide_pipeline.is_valid();
}

} // namespace

// ── VlcFrameTexture ──────────────────────────────────────────────────────────

VlcFrameTexture::~VlcFrameTexture()
{
    FreeOnRenderThread(m_picture);
}

void VlcFrameTexture::Adopt(const RID &picture)
{
    m_picture = picture;
    set_texture_rd_rid(picture);
}

// ── YuvToRgba ────────────────────────────────────────────────────────────────

bool YuvToRgba::Prepare()
{
    if (!Device())
    {
        return false;
    }
    {
        std::lock_guard<std::mutex> lock(s_shader_mutex);
        if (s_shader_state != ShaderState::None)
        {
            return s_shader_state != ShaderState::Failed;
        }
        s_shader_state = ShaderState::Building;
    }
    OnRenderThread(
        []()
        {
            const bool built = build_shader();
            if (!built)
            {
                UtilityFunctions::push_warning("[VlcPlayer] the GPU color conversion could not be built: "
                                               "libVLC converts video on the CPU");
            }
            {
                std::lock_guard<std::mutex> lock(s_shader_mutex);
                s_shader_state = built ? ShaderState::Ready : ShaderState::Failed;
            }
            s_shader_changed.notify_all();
        });
    return true;
}

bool YuvToRgba::Ready()
{
    // Only a process's first video can find it unfinished, and by milliseconds. The limit is for
    // a render thread that is stuck.
    std::unique_lock<std::mutex> lock(s_shader_mutex);
    s_shader_changed.wait_for(lock, std::chrono::seconds(1), []() { return s_shader_state != ShaderState::Building; });
    return s_shader_state == ShaderState::Ready;
}

void YuvToRgba::Shutdown()
{
    {
        std::lock_guard<std::mutex> lock(s_shader_mutex);
        if (s_shader_state != ShaderState::Ready)
        {
            s_shader.reset();
            return;
        }
        s_shader_state = ShaderState::Failed;
    }
    // The pipelines go with their shader.
    FreeOnRenderThread(s_shader->shader);
    s_shader.reset();
}

YuvToRgba::YuvToRgba(const Format &format) : m_format(format)
{
    for (PackedByteArray &picture : m_pictures)
    {
        picture.resize(PlaneStart(PlaneCount()));
    }
}

YuvToRgba::~YuvToRgba()
{
    FreeOnRenderThread(m_uniforms); // before what it is made of
    FreeOnRenderThread(m_planes);
}

int YuvToRgba::PlaneCount() const
{
    return m_format.three_planes ? 3 : 2;
}

unsigned YuvToRgba::PlanePitch(int plane) const
{
    // Aligned as libVLC aligns its own pictures; the shader needs a multiple of 4.
    const unsigned luma = (m_format.stored_width + 63) / 64 * 64 * (m_format.wide_white > 0 ? 2 : 1);
    return plane > 0 && m_format.three_planes ? luma / 2 : luma;
}

unsigned YuvToRgba::PlaneLines(int plane) const
{
    return plane == 0 ? m_format.stored_height : (m_format.stored_height + 1) / 2;
}

// In a picture's bytes. Of the plane past the last one: the size of a picture.
unsigned YuvToRgba::PlaneStart(int plane) const
{
    unsigned at = 0;
    for (int i = 0; i < plane; ++i)
    {
        at += PlanePitch(i) * PlaneLines(i);
    }
    return at;
}

void YuvToRgba::Lock(void **planes)
{
    // Only this thread writes m_writing.
    uint8_t *picture = m_pictures[m_writing].ptrw();
    for (int i = 0; i < PlaneCount(); ++i)
    {
        planes[i] = picture + PlaneStart(i);
    }
}

void YuvToRgba::Publish()
{
    std::lock_guard<std::mutex> lock(m_mutex);
    std::swap(m_writing, m_waiting);
    m_fresh = true;
}

void YuvToRgba::Update()
{
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        if (!m_fresh)
        {
            return;
        }
    }
    if (m_queued.exchange(true))
    {
        return; // the one on its way takes the newest picture when it runs
    }
    OnRenderThread([self = shared_from_this()]() { self->Convert(); });
}

Ref<Texture2D> YuvToRgba::Texture() const
{
    return m_shown.load(std::memory_order_acquire) ? Ref<Texture2D>(m_texture) : Ref<Texture2D>();
}

bool YuvToRgba::MakeTexture()
{
    RenderingDevice *rd = Device();
    m_planes = rd->storage_buffer_create(PlaneStart(PlaneCount()));
    if (!m_planes.is_valid())
    {
        return false;
    }

    // Both formats, because a 3D material samples it as sRGB and the shader writes it as it is.
    Ref<RDTextureFormat> format;
    format.instantiate();
    format->set_format(RenderingDevice::DATA_FORMAT_R8G8B8A8_UNORM);
    format->add_shareable_format(RenderingDevice::DATA_FORMAT_R8G8B8A8_UNORM);
    format->add_shareable_format(RenderingDevice::DATA_FORMAT_R8G8B8A8_SRGB);
    format->set_width(m_format.width);
    format->set_height(m_format.height);
    format->set_usage_bits(RenderingDevice::TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice::TEXTURE_USAGE_STORAGE_BIT |
                           RenderingDevice::TEXTURE_USAGE_CAN_COPY_FROM_BIT);
    Ref<RDTextureView> view;
    view.instantiate();
    const RID picture = rd->texture_create(format, view);
    if (!picture.is_valid())
    {
        return false;
    }
    m_texture.instantiate();
    m_texture->Adopt(picture);

    Ref<RDUniform> source;
    source.instantiate();
    source->set_uniform_type(RenderingDevice::UNIFORM_TYPE_STORAGE_BUFFER);
    source->set_binding(0);
    source->add_id(m_planes);
    Ref<RDUniform> target;
    target.instantiate();
    target->set_uniform_type(RenderingDevice::UNIFORM_TYPE_IMAGE);
    target->set_binding(1);
    target->add_id(picture);
    TypedArray<RDUniform> uniforms;
    uniforms.push_back(source);
    uniforms.push_back(target);
    m_uniforms = rd->uniform_set_create(uniforms, s_shader->shader, 0);

    Params params = {};
    // By the size: what a file says of its own colors does not reach us (libvlc_video_format_cb
    // carries a FourCC and a size).
    YuvToRgbRows(params.to_rgb, IsHighDefinition(m_format.width, m_format.height) ? kBt709 : kBt601,
                 m_format.full_range);
    params.chroma_width = static_cast<int32_t>((m_format.width + 1) / 2);
    params.chroma_height = static_cast<int32_t>((m_format.height + 1) / 2);
    params.luma_pitch = static_cast<int32_t>(PlanePitch(0));
    params.chroma_pitch = static_cast<int32_t>(PlanePitch(1));
    params.u_at = static_cast<int32_t>(PlaneStart(1));
    params.v_at = m_format.three_planes ? static_cast<int32_t>(PlaneStart(2)) : 0;
    params.scale = m_format.wide_white > 0 ? 1.0f / static_cast<float>(m_format.wide_white) : 0.0f;
    m_params.resize(sizeof(params));
    std::memcpy(m_params.ptrw(), &params, sizeof(params));
    return m_uniforms.is_valid();
}

void YuvToRgba::Convert()
{
    m_queued.store(false); // first: a picture that lands from here on asks again
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        if (!m_fresh)
        {
            return;
        }
        std::swap(m_waiting, m_uploading);
        m_fresh = false;
    }
    RenderingDevice *rd = Device();
    if (!rd || m_failed)
    {
        return;
    }
    if (m_texture.is_null() && !MakeTexture())
    {
        m_failed = true;
        UtilityFunctions::push_error("[VlcPlayer] no GPU memory for a ", m_format.width, "x", m_format.height,
                                     " video: it stays dark");
        return;
    }
    const PackedByteArray &picture = m_pictures[m_uploading];
    rd->buffer_update(m_planes, 0, static_cast<uint32_t>(picture.size()), picture);
    const int64_t list = rd->compute_list_begin();
    rd->compute_list_bind_compute_pipeline(list,
                                           m_format.wide_white > 0 ? s_shader->wide_pipeline : s_shader->pipeline);
    rd->compute_list_bind_uniform_set(list, m_uniforms, 0);
    rd->compute_list_set_push_constant(list, m_params, static_cast<uint32_t>(m_params.size()));
    rd->compute_list_dispatch(list, (m_format.width + kGroupWidth - 1) / kGroupWidth,
                              (m_format.height + kGroupHeight - 1) / kGroupHeight, 1);
    rd->compute_list_end();
    m_shown.store(true, std::memory_order_release);
}

} // namespace Xenu
