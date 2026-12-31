#ifdef __ANDROID__

#define EGL_EGLEXT_PROTOTYPES
#define VK_USE_PLATFORM_ANDROID_KHR

#include "SurfaceVideo.hpp"
#include "RenderThread.hpp"
#include "YuvMatrix.hpp"

#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <GLES3/gl3.h>
// After gl3.h
#include <GLES2/gl2ext.h>
#include <android/data_space.h>
#include <android/hardware_buffer.h>
#include <media/NdkImageReader.h>
#include <vulkan/vulkan.h>

#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/project_settings.hpp>
#include <godot_cpp/classes/rendering_device.hpp>
#include <godot_cpp/classes/rendering_server.hpp>
#include <godot_cpp/variant/callable_method_pointer.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <dlfcn.h>
#include <poll.h>
#include <time.h>
#include <unistd.h>

#include <algorithm>
#include <cmath>
#include <condition_variable>
#include <functional>
#include <future>
#include <map>
#include <string>
#include <thread>
#include <unordered_map>

using namespace godot;

namespace Xenu
{

namespace
{

using Clock = std::chrono::steady_clock;

// One shown, one being drawn, one resting: enough for 30 pictures a second. A faster video asks
// for more as it runs short.
constexpr int kFirstSlots = 3;
constexpr int kMostSlots = 6;
// The images a reader lets us hold: the one kept, and the two acquireLatestImage needs.
constexpr int kImages = 3;
// libVLC gives a picture's subtitles just before the picture. Those that come alone (while
// paused) are drawn over the picture there is after this long.
constexpr std::chrono::milliseconds kSubtitlesAlone(10);

void close_fd(int &fd)
{
    if (fd >= 0)
    {
        ::close(fd);
    }
    fd = -1;
}

bool signaled(int fence)
{
    if (fence < 0)
    {
        return true;
    }
    pollfd p = {fence, POLLIN, 0};
    return ::poll(&p, 1, 0) > 0;
}

// ── Godot's Vulkan device ────────────────────────────────────────────────────

struct Vulkan
{
    VkDevice device = VK_NULL_HANDLE;
    VkPhysicalDevice gpu = VK_NULL_HANDLE;
    PFN_vkGetMemoryFdKHR get_memory_fd = nullptr;
};
Vulkan s_vk;
uint64_t s_rest = 4; // frames a texture may still be sampled in after it is replaced
std::atomic<uint64_t> s_frames{0};

struct Dead
{
    VkImage image;
    VkDeviceMemory memory;
    uint64_t free_at;
};
std::mutex s_dead_mutex;
std::vector<Dead> s_dead;

// Main thread, after every frame.
void reap()
{
    const uint64_t frames = static_cast<uint64_t>(Engine::get_singleton()->get_frames_drawn());
    s_frames.store(frames);
    std::lock_guard<std::mutex> lock(s_dead_mutex);
    const auto gone = std::partition(s_dead.begin(), s_dead.end(), [&](const Dead &d) { return frames < d.free_at; });
    for (auto it = gone; it != s_dead.end(); ++it)
    {
        vkDestroyImage(s_vk.device, it->image, nullptr);
        vkFreeMemory(s_vk.device, it->memory, nullptr);
    }
    s_dead.erase(gone, s_dead.end());
}

// Render thread. Null when it is all there, else what is missing.
const char *find_vulkan()
{
    RenderingDevice *rd = Device();
    if (!rd)
    {
        return "there is no RenderingDevice";
    }
    s_vk.gpu = reinterpret_cast<VkPhysicalDevice>(
        rd->get_driver_resource(RenderingDevice::DRIVER_RESOURCE_PHYSICAL_DEVICE, RID(), 0));
    s_vk.device =
        reinterpret_cast<VkDevice>(rd->get_driver_resource(RenderingDevice::DRIVER_RESOURCE_LOGICAL_DEVICE, RID(), 0));
    if (!s_vk.gpu || !s_vk.device)
    {
        return "the renderer is not Vulkan";
    }
    // Resolves only when Godot enabled the extension on its device.
    s_vk.get_memory_fd = reinterpret_cast<PFN_vkGetMemoryFdKHR>(vkGetDeviceProcAddr(s_vk.device, "vkGetMemoryFdKHR"));
    if (!s_vk.get_memory_fd)
    {
        return "Godot's Vulkan device has no VK_KHR_external_memory_fd";
    }
    return nullptr;
}

// ── The painter: a thread with a GL context, shared by every player ──────────

const char *const kVertex = R"(#version 300 es
out highp vec2 at;
void main()
{
    at = vec2(float((gl_VertexID << 1) & 2), float(gl_VertexID & 2));
    gl_Position = vec4(at * 2.0 - 1.0, 0.0, 1.0);
}
)";

// Row 0 is the top one in the decoder's buffer, in libVLC's subtitles and for Godot alike, so
// nothing is flipped. The sampler gives the YUV as it is: asked for RGB, a Quest's driver uses the
// matrix of standard definition for every video.
const char *const kFragment = R"(#version 300 es
#extension GL_EXT_YUV_target : require
precision highp float;
uniform __samplerExternal2DY2YEXT picture;
uniform vec4 crop;
uniform vec4 to_rgb[3];
in vec2 at;
out vec4 color;
void main()
{
    vec4 yuv = vec4(texture(picture, crop.xy + at * crop.zw).xyz, 1.0);
    color = vec4(dot(to_rgb[0], yuv), dot(to_rgb[1], yuv), dot(to_rgb[2], yuv), 1.0);
}
)";

const char *const kSubtitleFragment = R"(#version 300 es
precision highp float;
uniform sampler2D picture;
in vec2 at;
out vec4 color;
void main()
{
    color = texture(picture, at);
}
)";

struct Program
{
    GLuint id = 0;
    GLint crop = -1;
    GLint to_rgb = -1;
};

class Painter
{
  public:
    // Null when this headset cannot; `why` then says what is missing.
    static std::unique_ptr<Painter> Start(std::string &why)
    {
        std::unique_ptr<Painter> p(new Painter());
        std::promise<std::string> made;
        std::future<std::string> result = made.get_future();
        p->m_thread = std::thread([painter = p.get(), &made]() { painter->Run(made); });
        why = result.get();
        if (why.empty())
        {
            return p;
        }
        p->m_thread.join();
        return nullptr;
    }

    ~Painter()
    {
        if (m_thread.joinable())
        {
            {
                std::lock_guard<std::mutex> lock(m_mutex);
                m_stop = true;
            }
            m_wake.notify_all();
            m_thread.join();
        }
    }

    void Post(std::function<void()> job, std::chrono::milliseconds delay = std::chrono::milliseconds(0))
    {
        {
            std::lock_guard<std::mutex> lock(m_mutex);
            m_jobs.emplace(Clock::now() + delay, std::move(job));
        }
        m_wake.notify_one();
    }

    // The rest: from a job only.
    EGLImageKHR Import(AHardwareBuffer *buffer)
    {
        const EGLint attributes[] = {EGL_IMAGE_PRESERVED_KHR, EGL_TRUE, EGL_NONE};
        return create_image(display, EGL_NO_CONTEXT, EGL_NATIVE_BUFFER_ANDROID, get_client_buffer(buffer), attributes);
    }

    // Have the GPU wait for `fence`, which is taken over.
    void WaitFor(int fence)
    {
        if (fence < 0)
        {
            return;
        }
        const EGLint attributes[] = {EGL_SYNC_NATIVE_FENCE_FD_ANDROID, fence, EGL_NONE};
        const EGLSyncKHR sync = create_sync(display, EGL_SYNC_NATIVE_FENCE_ANDROID, attributes);
        if (sync == EGL_NO_SYNC_KHR)
        {
            pollfd p = {fence, POLLIN, 0};
            ::poll(&p, 1, 100);
            ::close(fence);
            return;
        }
        wait_sync(display, sync, 0);
        destroy_sync(display, sync);
    }

    // Send what was drawn to the GPU; signals when it is done.
    int Flush()
    {
        const EGLSyncKHR sync = create_sync(display, EGL_SYNC_NATIVE_FENCE_ANDROID, nullptr);
        glFlush();
        if (sync == EGL_NO_SYNC_KHR)
        {
            glFinish();
            return -1;
        }
        const int fence = dup_fence(display, sync);
        destroy_sync(display, sync);
        return fence;
    }

    EGLDisplay display = EGL_NO_DISPLAY;
    Program video;
    Program subtitles;
    GLuint picture_texture = 0;
    GLuint subtitle_texture = 0;

    PFNEGLDESTROYIMAGEKHRPROC destroy_image = nullptr;
    PFNGLEGLIMAGETARGETTEXTURE2DOESPROC image_to_texture = nullptr;
    PFNGLCREATEMEMORYOBJECTSEXTPROC create_memory = nullptr;
    PFNGLDELETEMEMORYOBJECTSEXTPROC delete_memory = nullptr;
    PFNGLMEMORYOBJECTPARAMETERIVEXTPROC memory_parameter = nullptr;
    PFNGLIMPORTMEMORYFDEXTPROC import_memory = nullptr;
    PFNGLTEXSTORAGEMEM2DEXTPROC texture_in_memory = nullptr;

  private:
    Painter() = default;

    template <typename F> bool Find(F &out, const char *name, std::string &why)
    {
        out = reinterpret_cast<F>(eglGetProcAddress(name));
        if (!out && why.empty())
        {
            why = std::string("GL has no ") + name;
        }
        return out != nullptr;
    }

    std::string Setup()
    {
        display = eglGetDisplay(EGL_DEFAULT_DISPLAY);
        if (display == EGL_NO_DISPLAY || !eglInitialize(display, nullptr, nullptr))
        {
            return "no EGL display";
        }
        const EGLint config_attributes[] = {EGL_RENDERABLE_TYPE, EGL_OPENGL_ES3_BIT_KHR, EGL_SURFACE_TYPE,
                                            EGL_PBUFFER_BIT, EGL_NONE};
        EGLConfig config = nullptr;
        EGLint count = 0;
        if (!eglChooseConfig(display, config_attributes, &config, 1, &count) || count == 0)
        {
            return "no EGL config";
        }
        const EGLint context_attributes[] = {EGL_CONTEXT_CLIENT_VERSION, 3, EGL_NONE};
        m_context = eglCreateContext(display, config, EGL_NO_CONTEXT, context_attributes);
        if (m_context == EGL_NO_CONTEXT || !eglMakeCurrent(display, EGL_NO_SURFACE, EGL_NO_SURFACE, m_context))
        {
            return "no GL context";
        }

        std::string why;
        Find(get_client_buffer, "eglGetNativeClientBufferANDROID", why);
        Find(create_image, "eglCreateImageKHR", why);
        Find(destroy_image, "eglDestroyImageKHR", why);
        Find(create_sync, "eglCreateSyncKHR", why);
        Find(destroy_sync, "eglDestroySyncKHR", why);
        Find(wait_sync, "eglWaitSyncKHR", why);
        Find(dup_fence, "eglDupNativeFenceFDANDROID", why);
        Find(image_to_texture, "glEGLImageTargetTexture2DOES", why);
        Find(create_memory, "glCreateMemoryObjectsEXT", why);
        Find(delete_memory, "glDeleteMemoryObjectsEXT", why);
        Find(memory_parameter, "glMemoryObjectParameterivEXT", why);
        Find(import_memory, "glImportMemoryFdEXT", why);
        Find(texture_in_memory, "glTexStorageMem2DEXT", why);
        if (!why.empty())
        {
            return why;
        }

        why = Build(video, kFragment);
        if (why.empty())
        {
            why = Build(subtitles, kSubtitleFragment);
        }
        glGenTextures(1, &picture_texture);
        glGenTextures(1, &subtitle_texture);
        GLuint vertices = 0; // drawing without one is an error in some drivers
        glGenVertexArrays(1, &vertices);
        glBindVertexArray(vertices);
        glDisable(GL_DITHER);
        // The subtitles over the picture, which stays opaque
        glBlendFuncSeparate(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA, GL_ZERO, GL_ONE);
        return why;
    }

    static std::string Build(Program &out, const char *fragment_source)
    {
        const auto compile = [](GLenum kind, const char *source)
        {
            const GLuint shader = glCreateShader(kind);
            glShaderSource(shader, 1, &source, nullptr);
            glCompileShader(shader);
            return shader;
        };
        const GLuint vertex = compile(GL_VERTEX_SHADER, kVertex);
        const GLuint fragment = compile(GL_FRAGMENT_SHADER, fragment_source);
        out.id = glCreateProgram();
        glAttachShader(out.id, vertex);
        glAttachShader(out.id, fragment);
        glLinkProgram(out.id);
        GLint linked = 0;
        glGetProgramiv(out.id, GL_LINK_STATUS, &linked);
        std::string why;
        if (!linked)
        {
            char log[512] = "";
            glGetShaderInfoLog(fragment, sizeof(log), nullptr, log);
            why = std::string("the shader does not build: ") + log;
        }
        glDeleteShader(vertex);
        glDeleteShader(fragment);
        glUseProgram(out.id);
        out.crop = glGetUniformLocation(out.id, "crop");
        out.to_rgb = glGetUniformLocation(out.id, "to_rgb");
        glUniform1i(glGetUniformLocation(out.id, "picture"), 0);
        return why;
    }

    void Run(std::promise<std::string> &made)
    {
        pthread_setname_np(pthread_self(), "VlcPainter");
        const std::string why = Setup();
        made.set_value(why);
        if (why.empty())
        {
            Work();
        }
        if (m_context != EGL_NO_CONTEXT)
        {
            eglMakeCurrent(display, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
            eglDestroyContext(display, m_context);
        }
        if (display != EGL_NO_DISPLAY)
        {
            eglTerminate(display); // counted on Android: the cores' own contexts live on
        }
        eglReleaseThread();
    }

    void Work()
    {
        std::unique_lock<std::mutex> lock(m_mutex);
        while (true)
        {
            if (m_jobs.empty())
            {
                if (m_stop)
                {
                    return;
                }
                m_wake.wait(lock);
                continue;
            }
            const auto first = m_jobs.begin();
            if (first->first > Clock::now() && !m_stop)
            {
                const Clock::time_point due = first->first;
                m_wake.wait_until(lock, due);
                continue;
            }
            std::function<void()> job = std::move(first->second);
            m_jobs.erase(first);
            lock.unlock();
            job();
            job = nullptr; // what it held goes here, not under the lock
            lock.lock();
        }
    }

    std::thread m_thread;
    std::mutex m_mutex;
    std::condition_variable m_wake;
    std::multimap<Clock::time_point, std::function<void()>> m_jobs; // by when they are due
    bool m_stop = false;

    EGLContext m_context = EGL_NO_CONTEXT;
    PFNEGLGETNATIVECLIENTBUFFERANDROIDPROC get_client_buffer = nullptr;
    PFNEGLCREATEIMAGEKHRPROC create_image = nullptr;
    PFNEGLCREATESYNCKHRPROC create_sync = nullptr;
    PFNEGLDESTROYSYNCKHRPROC destroy_sync = nullptr;
    PFNEGLWAITSYNCKHRPROC wait_sync = nullptr;
    PFNEGLDUPNATIVEFENCEFDANDROIDPROC dup_fence = nullptr;
};

// How the video's colors are coded. The decoder says, from the file; before Android 14 there is no
// asking, and the size decides.
void colors_of(const AImage *image, int width, int height, YuvStandard &standard, bool &full_range)
{
    using GetDataSpace = media_status_t (*)(const AImage *, int32_t *);
    static const GetDataSpace get = reinterpret_cast<GetDataSpace>(::dlsym(RTLD_DEFAULT, "AImage_getDataSpace"));
    int32_t space = 0;
    if (get && get(image, &space) != AMEDIA_OK)
    {
        space = 0;
    }
    full_range = (space & RANGE_MASK) == RANGE_FULL;
    switch (space & STANDARD_MASK)
    {
    case STANDARD_BT709:
        standard = kBt709;
        break;
    case STANDARD_BT601_625:
    case STANDARD_BT601_625_UNADJUSTED:
    case STANDARD_BT601_525:
    case STANDARD_BT601_525_UNADJUSTED:
        standard = kBt601;
        break;
    case STANDARD_BT2020:
    case STANDARD_BT2020_CONSTANT_LUMINANCE:
        standard = kBt2020;
        break;
    default:
        standard = IsHighDefinition(width, height) ? kBt709 : kBt601;
        break;
    }
}

std::unique_ptr<Painter> s_painter;
std::mutex s_preparing;             // held while the first video sets this up: videos open on workers, several at once
bool s_tried = false;               // s_preparing
std::atomic<bool> s_refused{false}; // it is there and failed: later videos go through memory

void refuse(const char *what)
{
    if (!s_refused.exchange(true))
    {
        UtilityFunctions::push_error("[VlcPlayer] ", what,
                                     ": this video stays dark, and the next ones go through memory");
    }
}

// Any thread but the render thread. The first video waits for it: a few milliseconds, most of them the GL context's.
// Those opened meanwhile wait as well; told "tried, and not there", they went through memory for as long as they
// played.
bool prepare()
{
    std::lock_guard<std::mutex> preparing(s_preparing);
    if (s_tried)
    {
        return s_painter && !s_refused.load();
    }
    s_tried = true;
    const Clock::time_point began = Clock::now();
    auto found = std::make_shared<std::promise<const char *>>();
    std::future<const char *> missing = found->get_future();
    OnRenderThread([found]() { found->set_value(find_vulkan()); });
    std::string why;
    if (missing.wait_for(std::chrono::seconds(1)) != std::future_status::ready)
    {
        why = "the render thread did not answer";
    }
    else if (const char *what = missing.get())
    {
        why = what;
    }
    else
    {
        s_painter = Painter::Start(why);
    }
    if (!s_painter)
    {
        UtilityFunctions::print("[VlcPlayer] decoded pictures go through memory: ", String::utf8(why.c_str()));
        return false;
    }
    const int64_t queue =
        ProjectSettings::get_singleton()->get_setting("rendering/rendering_device/vsync/frame_queue_size", 2);
    s_rest = static_cast<uint64_t>(std::max<int64_t>(1, queue)) + 2;
    RenderingServer::get_singleton()->connect("frame_post_draw", callable_mp_static(&reap));
    UtilityFunctions::print("[VlcPlayer] the headset's decoder draws straight into Godot's textures (ready in ",
                            static_cast<int64_t>((Clock::now() - began) / std::chrono::milliseconds(1)), " ms)");
    return true;
}

} // namespace

// ── SurfaceFrame ─────────────────────────────────────────────────────────────

SurfaceFrame::~SurfaceFrame()
{
    set_texture_rd_rid(RID());
    FreeOnRenderThread(m_picture);
    if (m_image || m_memory)
    {
        std::lock_guard<std::mutex> lock(s_dead_mutex);
        s_dead.push_back({reinterpret_cast<VkImage>(m_image), reinterpret_cast<VkDeviceMemory>(m_memory),
                          s_frames.load() + s_rest + 1});
    }
}

bool SurfaceFrame::Make(int width, int height, int &fd, uint64_t &bytes)
{
    // UNORM and its sRGB twin: Godot samples a color texture through an sRGB view.
    const VkFormat formats[2] = {VK_FORMAT_R8G8B8A8_UNORM, VK_FORMAT_R8G8B8A8_SRGB};
    VkImageFormatListCreateInfo list{VK_STRUCTURE_TYPE_IMAGE_FORMAT_LIST_CREATE_INFO};
    list.viewFormatCount = 2;
    list.pViewFormats = formats;
    VkExternalMemoryImageCreateInfo external{VK_STRUCTURE_TYPE_EXTERNAL_MEMORY_IMAGE_CREATE_INFO};
    external.pNext = &list;
    external.handleTypes = VK_EXTERNAL_MEMORY_HANDLE_TYPE_OPAQUE_FD_BIT;
    VkImageCreateInfo info{VK_STRUCTURE_TYPE_IMAGE_CREATE_INFO};
    info.pNext = &external;
    info.flags = VK_IMAGE_CREATE_MUTABLE_FORMAT_BIT;
    info.imageType = VK_IMAGE_TYPE_2D;
    info.format = VK_FORMAT_R8G8B8A8_UNORM;
    info.extent = {static_cast<uint32_t>(width), static_cast<uint32_t>(height), 1};
    info.mipLevels = 1;
    info.arrayLayers = 1;
    info.samples = VK_SAMPLE_COUNT_1_BIT;
    info.tiling = VK_IMAGE_TILING_OPTIMAL;
    info.usage = VK_IMAGE_USAGE_SAMPLED_BIT | VK_IMAGE_USAGE_TRANSFER_SRC_BIT | VK_IMAGE_USAGE_TRANSFER_DST_BIT |
                 VK_IMAGE_USAGE_COLOR_ATTACHMENT_BIT;
    VkImage image = VK_NULL_HANDLE;
    if (vkCreateImage(s_vk.device, &info, nullptr, &image) != VK_SUCCESS)
    {
        return false;
    }
    m_image = reinterpret_cast<uint64_t>(image);

    VkMemoryRequirements needs{};
    vkGetImageMemoryRequirements(s_vk.device, image, &needs);
    VkPhysicalDeviceMemoryProperties kinds{};
    vkGetPhysicalDeviceMemoryProperties(s_vk.gpu, &kinds);
    uint32_t kind = 0;
    while (kind < kinds.memoryTypeCount &&
           !((needs.memoryTypeBits & (1u << kind)) &&
             (kinds.memoryTypes[kind].propertyFlags & VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT)))
    {
        ++kind;
    }
    if (kind == kinds.memoryTypeCount)
    {
        return false;
    }
    VkMemoryDedicatedAllocateInfo dedicated{VK_STRUCTURE_TYPE_MEMORY_DEDICATED_ALLOCATE_INFO};
    dedicated.image = image;
    VkExportMemoryAllocateInfo exported{VK_STRUCTURE_TYPE_EXPORT_MEMORY_ALLOCATE_INFO};
    exported.pNext = &dedicated;
    exported.handleTypes = VK_EXTERNAL_MEMORY_HANDLE_TYPE_OPAQUE_FD_BIT;
    VkMemoryAllocateInfo allocate{VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO};
    allocate.pNext = &exported;
    allocate.allocationSize = needs.size;
    allocate.memoryTypeIndex = kind;
    VkDeviceMemory memory = VK_NULL_HANDLE;
    if (vkAllocateMemory(s_vk.device, &allocate, nullptr, &memory) != VK_SUCCESS)
    {
        return false;
    }
    m_memory = reinterpret_cast<uint64_t>(memory);
    VkMemoryGetFdInfoKHR get{VK_STRUCTURE_TYPE_MEMORY_GET_FD_INFO_KHR};
    get.memory = memory;
    get.handleType = VK_EXTERNAL_MEMORY_HANDLE_TYPE_OPAQUE_FD_BIT;
    if (vkBindImageMemory(s_vk.device, image, memory, 0) != VK_SUCCESS ||
        s_vk.get_memory_fd(s_vk.device, &get, &fd) != VK_SUCCESS || fd < 0)
    {
        return false;
    }
    bytes = needs.size;

    m_picture = Device()->texture_create_from_extension(
        RenderingDevice::TEXTURE_TYPE_2D, RenderingDevice::DATA_FORMAT_R8G8B8A8_UNORM,
        RenderingDevice::TEXTURE_SAMPLES_1,
        RenderingDevice::TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice::TEXTURE_USAGE_CAN_COPY_FROM_BIT, m_image, width,
        height, 1, 1);
    if (!m_picture.is_valid())
    {
        close_fd(fd);
        return false;
    }
    set_texture_rd_rid(m_picture);
    return true;
}

// ── SurfaceVideo ─────────────────────────────────────────────────────────────

// The decoder's few buffers go round and round: each is given to GL once. Painter thread.
struct SurfaceVideo::Imports
{
    std::unordered_map<AHardwareBuffer *, EGLImageKHR> images;

    EGLImageKHR Of(AHardwareBuffer *buffer)
    {
        const auto known = images.find(buffer);
        if (known != images.end())
        {
            return known->second;
        }
        const EGLImageKHR image = s_painter->Import(buffer);
        if (image != EGL_NO_IMAGE_KHR)
        {
            AHardwareBuffer_acquire(buffer); // so that no other can come at its address
            images.emplace(buffer, image);
        }
        return image;
    }

    void Forget(AHardwareBuffer *buffer)
    {
        const auto known = images.find(buffer);
        if (known != images.end())
        {
            s_painter->destroy_image(s_painter->display, known->second);
            AHardwareBuffer_release(buffer);
            images.erase(known);
        }
    }

    void Clear()
    {
        while (!images.empty())
        {
            Forget(images.begin()->first);
        }
    }
};

std::shared_ptr<SurfaceVideo> SurfaceVideo::Open()
{
    if (!prepare())
    {
        return nullptr;
    }
    auto video = std::make_shared<SurfaceVideo>();
    video->m_imports = std::make_unique<Imports>();
    if (!video->MakeReader(video->m_video, false) || !video->MakeReader(video->m_subtitles, true))
    {
        refuse("no surface for the video decoder");
        video->Close();
        return nullptr;
    }
    return video;
}

SurfaceVideo::~SurfaceVideo() = default;

void SurfaceVideo::Shutdown()
{
    if (!s_painter)
    {
        return;
    }
    if (RenderingServer *rs = RenderingServer::get_singleton())
    {
        rs->disconnect("frame_post_draw", callable_mp_static(&reap));
    }
    s_refused.store(true);
    s_painter.reset();
}

bool SurfaceVideo::MakeReader(Reader &out, bool subtitles)
{
    // The size and, for the video, the layout are the producer's to say.
    if (AImageReader_newWithUsage(16, 16, subtitles ? AIMAGE_FORMAT_RGBA_8888 : AIMAGE_FORMAT_PRIVATE,
                                  AHARDWAREBUFFER_USAGE_GPU_SAMPLED_IMAGE, kImages, &out.reader) != AMEDIA_OK)
    {
        out.reader = nullptr;
        return false;
    }
    // Neither listener is called again once its reader is deleted, which a job that holds `this` does.
    AImageReader_ImageListener arrived = {
        this, subtitles ? [](void *self, AImageReader *) { static_cast<SurfaceVideo *>(self)->SubtitlesArrived(); }
                        : [](void *self, AImageReader *) { static_cast<SurfaceVideo *>(self)->PictureArrived(); }};
    AImageReader_BufferRemovedListener removed = {this, [](void *self, AImageReader *, AHardwareBuffer *buffer)
                                                  { static_cast<SurfaceVideo *>(self)->BufferRemoved(buffer); }};
    ANativeWindow *window = nullptr;
    if (AImageReader_setImageListener(out.reader, &arrived) != AMEDIA_OK ||
        AImageReader_setBufferRemovedListener(out.reader, &removed) != AMEDIA_OK ||
        AImageReader_getWindow(out.reader, &window) != AMEDIA_OK)
    {
        return false;
    }
    out.window = window;
    return true;
}

void SurfaceVideo::PictureArrived()
{
    m_video.fresh.store(true);
    AskToPaint();
}

void SurfaceVideo::SubtitlesArrived()
{
    m_subtitles.fresh.store(true);
    if (std::shared_ptr<SurfaceVideo> self = weak_from_this().lock())
    {
        s_painter->Post(
            [self]()
            {
                if (self->m_subtitles.fresh.load())
                {
                    self->Paint();
                }
            },
            kSubtitlesAlone);
    }
}

void SurfaceVideo::BufferRemoved(AHardwareBuffer *buffer)
{
    if (std::shared_ptr<SurfaceVideo> self = weak_from_this().lock())
    {
        s_painter->Post([self, buffer]() { self->m_imports->Forget(buffer); });
    }
}

void SurfaceVideo::AskToPaint()
{
    if (m_asked.exchange(true))
    {
        return; // the one on its way takes the newest when it runs
    }
    if (std::shared_ptr<SurfaceVideo> self = weak_from_this().lock())
    {
        s_painter->Post([self]() { self->Paint(); });
    }
}

// Painter thread. The newest image, in place of the one held.
bool SurfaceVideo::Acquire(Reader &from)
{
    if (!from.fresh.exchange(false))
    {
        return false;
    }
    AImage *image = nullptr;
    int fence = -1;
    if (AImageReader_acquireLatestImageAsync(from.reader, &image, &fence) != AMEDIA_OK || !image)
    {
        return false;
    }
    s_painter->WaitFor(fence);
    DropImage(from);
    from.image = image;
    return true;
}

void SurfaceVideo::DropImage(Reader &from)
{
    if (from.image)
    {
        AImage_deleteAsync(from.image, from.release_fence); // which takes the fence
        from.image = nullptr;
        from.release_fence = -1;
    }
}

void SurfaceVideo::Paint()
{
    m_asked.store(false); // first: what arrives from here on asks again
    if (m_closed.load() || s_refused.load())
    {
        return;
    }
    const bool newer = Acquire(m_video);
    const bool other_text = Acquire(m_subtitles);
    if (other_text)
    {
        FindRegion();
    }
    if (!m_video.image || !(newer || other_text || m_undrawn))
    {
        return;
    }
    const bool first_time = newer || m_undrawn;

    AHardwareBuffer *buffer = nullptr;
    AImageCropRect crop = {};
    if (AImage_getHardwareBuffer(m_video.image, &buffer) != AMEDIA_OK || !buffer)
    {
        refuse("a decoded picture has no buffer");
        return;
    }
    AHardwareBuffer_Desc about = {};
    AHardwareBuffer_describe(buffer, &about);
    if (AImage_getCropRect(m_video.image, &crop) != AMEDIA_OK || crop.right <= crop.left || crop.bottom <= crop.top)
    {
        crop = {0, 0, static_cast<int32_t>(about.width), static_cast<int32_t>(about.height)};
    }
    const int width = crop.right - crop.left;
    const int height = crop.bottom - crop.top;

    std::shared_ptr<Slot> slot;
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        m_width = width;
        m_height = height;
        for (const std::shared_ptr<Slot> &s : m_slots)
        {
            if (s->state == Slot::State::Free && s->width == width && s->height == height)
            {
                slot = s;
                slot->state = Slot::State::Drawing;
                break;
            }
        }
        m_short = !slot;
    }
    m_undrawn = !slot;
    if (!slot)
    {
        return; // Update() frees one or has one made, and asks again
    }

    const float where[4] = {static_cast<float>(crop.left) / about.width, static_cast<float>(crop.top) / about.height,
                            static_cast<float>(width) / about.width, static_cast<float>(height) / about.height};
    const bool drawn = Draw(*slot, buffer, where);
    const int fence = drawn ? s_painter->Flush() : -1;
    if (fence >= 0)
    {
        close_fd(m_video.release_fence);
        m_video.release_fence = ::dup(fence);
        if (m_subtitles.image)
        {
            close_fd(m_subtitles.release_fence);
            m_subtitles.release_fence = ::dup(fence);
        }
    }
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        slot->state = drawn ? Slot::State::Drawn : Slot::State::Free;
        slot->fence = fence;
        slot->serial = ++m_serial;
    }
    if (drawn)
    {
        m_pictures.fetch_add(first_time ? 1 : 0, std::memory_order_relaxed);
    }
}

bool SurfaceVideo::Draw(Slot &slot, AHardwareBuffer *buffer, const float crop[4])
{
    while (glGetError() != GL_NO_ERROR)
    {
    }
    if (slot.fd >= 0)
    {
        const GLint dedicated = GL_TRUE; // as SurfaceFrame allocates it
        s_painter->create_memory(1, &slot.gl_memory);
        s_painter->memory_parameter(slot.gl_memory, GL_DEDICATED_MEMORY_OBJECT_EXT, &dedicated);
        s_painter->import_memory(slot.gl_memory, slot.bytes, GL_HANDLE_TYPE_OPAQUE_FD_EXT, slot.fd);
        slot.fd = -1; // GL's now
        glGenTextures(1, &slot.gl_texture);
        glActiveTexture(GL_TEXTURE0);
        glBindTexture(GL_TEXTURE_2D, slot.gl_texture);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_TILING_EXT, GL_OPTIMAL_TILING_EXT);
        s_painter->texture_in_memory(GL_TEXTURE_2D, 1, GL_RGBA8, slot.width, slot.height, slot.gl_memory, 0);
        glGenFramebuffers(1, &slot.gl_framebuffer);
        glBindFramebuffer(GL_FRAMEBUFFER, slot.gl_framebuffer);
        glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, slot.gl_texture, 0);
        if (glCheckFramebufferStatus(GL_FRAMEBUFFER) != GL_FRAMEBUFFER_COMPLETE || glGetError() != GL_NO_ERROR)
        {
            refuse("GL cannot draw into Godot's texture");
            return false;
        }
    }
    const EGLImageKHR picture = m_imports->Of(buffer);
    if (picture == EGL_NO_IMAGE_KHR)
    {
        refuse("GL cannot read the decoder's picture");
        return false;
    }

    glBindFramebuffer(GL_FRAMEBUFFER, slot.gl_framebuffer);
    const GLenum all = GL_COLOR_ATTACHMENT0;
    glInvalidateFramebuffer(GL_FRAMEBUFFER, 1, &all); // every pixel is drawn: nothing to load
    glViewport(0, 0, slot.width, slot.height);

    glActiveTexture(GL_TEXTURE0);
    glBindTexture(GL_TEXTURE_EXTERNAL_OES, s_painter->picture_texture);
    s_painter->image_to_texture(GL_TEXTURE_EXTERNAL_OES, static_cast<GLeglImageOES>(picture));
    glTexParameteri(GL_TEXTURE_EXTERNAL_OES, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_EXTERNAL_OES, GL_TEXTURE_MAG_FILTER, GL_LINEAR);

    YuvStandard standard = kBt601;
    bool full_range = false;
    colors_of(m_video.image, slot.width, slot.height, standard, full_range);
    float to_rgb[3][4];
    YuvToRgbRows(to_rgb, standard, full_range);
    glUseProgram(s_painter->video.id);
    glUniform4fv(s_painter->video.crop, 1, crop);
    glUniform4fv(s_painter->video.to_rgb, 3, to_rgb[0]);
    glDrawArrays(GL_TRIANGLES, 0, 3);
    if (!DrawSubtitles(slot))
    {
        refuse("GL cannot read libVLC's subtitles");
        return false;
    }
    if (const GLenum error = glGetError(); error != GL_NO_ERROR)
    {
        UtilityFunctions::push_error("[VlcPlayer] GL error ", static_cast<int64_t>(error), " drawing a picture");
        refuse("a decoded picture could not be drawn");
        return false;
    }
    return true;
}

bool SurfaceVideo::DrawSubtitles(const Slot &slot)
{
    const Region &on = m_region;
    if (!m_subtitles.image || on.right <= on.left || on.bottom <= on.top)
    {
        return true;
    }
    AHardwareBuffer *buffer = nullptr;
    AImage_getHardwareBuffer(m_subtitles.image, &buffer);
    const EGLImageKHR image = buffer ? m_imports->Of(buffer) : EGL_NO_IMAGE_KHR;
    if (image == EGL_NO_IMAGE_KHR)
    {
        return false;
    }
    glBindTexture(GL_TEXTURE_2D, s_painter->subtitle_texture);
    s_painter->image_to_texture(GL_TEXTURE_2D, static_cast<GLeglImageOES>(image));
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);

    // They cover the whole picture, in square pixels of their own: not always the video's size.
    AHardwareBuffer_Desc about = {};
    AHardwareBuffer_describe(buffer, &about);
    const float across = static_cast<float>(slot.width) / about.width;
    const float down = static_cast<float>(slot.height) / about.height;
    const int left = static_cast<int>(std::floor(on.left * across)) - 1; // the filter reaches a pixel out
    const int top = static_cast<int>(std::floor(on.top * down)) - 1;
    const int right = static_cast<int>(std::ceil(on.right * across)) + 1;
    const int bottom = static_cast<int>(std::ceil(on.bottom * down)) + 1;
    glEnable(GL_SCISSOR_TEST);
    glScissor(left, top, right - left, bottom - top);
    glEnable(GL_BLEND);
    glUseProgram(s_painter->subtitles.id);
    glDrawArrays(GL_TRIANGLES, 0, 3);
    glDisable(GL_BLEND);
    glDisable(GL_SCISSOR_TEST);
    return true;
}

void SurfaceVideo::SubtitleRegion(int left, int top, int right, int bottom)
{
    timespec now = {};
    ::clock_gettime(CLOCK_MONOTONIC, &now);
    std::lock_guard<std::mutex> lock(m_region_mutex);
    m_regions.push_back({now.tv_sec * INT64_C(1000000000) + now.tv_nsec, left, top, right, bottom});
}

// Painter thread. An image is stamped with the time it was queued at, just after libVLC told its
// region and before it told another.
void SurfaceVideo::FindRegion()
{
    int64_t queued = 0;
    AImage_getTimestamp(m_subtitles.image, &queued);
    std::lock_guard<std::mutex> lock(m_region_mutex);
    size_t past = 0;
    while (past < m_regions.size() && m_regions[past].since <= queued)
    {
        m_region = m_regions[past++];
    }
    m_regions.erase(m_regions.begin(), m_regions.begin() + static_cast<std::ptrdiff_t>(past));
}

bool SurfaceVideo::Update()
{
    const uint64_t frames = static_cast<uint64_t>(Engine::get_singleton()->get_frames_drawn());
    bool shown = false;
    bool ask = false;
    int make = 0;
    int width = 0;
    int height = 0;
    std::vector<std::shared_ptr<Slot>> old;
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        std::shared_ptr<Slot> newest;
        for (const std::shared_ptr<Slot> &s : m_slots)
        {
            if (s->state == Slot::State::Resting && frames >= s->free_at)
            {
                s->state = Slot::State::Free;
            }
            if (s->state == Slot::State::Drawn && signaled(s->fence) && (!newest || s->serial > newest->serial))
            {
                newest = s;
            }
        }
        if (newest)
        {
            for (const std::shared_ptr<Slot> &s : m_slots)
            {
                if (s->state == Slot::State::Drawn && s->serial < newest->serial)
                {
                    close_fd(s->fence);
                    s->state = Slot::State::Free; // overtaken, never sampled
                }
            }
            if (m_shown)
            {
                m_shown->state = Slot::State::Resting;
                m_shown->free_at = frames + s_rest;
            }
            close_fd(newest->fence);
            newest->state = Slot::State::Shown;
            m_shown = newest;
            shown = true;
        }

        width = m_width;
        height = m_height;
        int fitting = 0;
        bool free = false;
        for (auto it = m_slots.begin(); it != m_slots.end();)
        {
            const Slot &s = **it;
            const bool fits = s.width == width && s.height == height;
            if (!fits && s.state == Slot::State::Free)
            {
                old.push_back(*it); // the video changed size
                it = m_slots.erase(it);
                continue;
            }
            fitting += fits ? 1 : 0;
            free = free || (fits && s.state == Slot::State::Free);
            ++it;
        }
        if (m_short && free)
        {
            m_short = false;
            ask = true;
        }
        else if (m_short && !m_making && fitting < kMostSlots)
        {
            m_making = true;
            make = fitting == 0 ? kFirstSlots : 1;
        }
    }
    if (!old.empty())
    {
        Discard(std::move(old));
    }
    if (ask)
    {
        AskToPaint();
    }
    if (make > 0)
    {
        OnRenderThread([self = shared_from_this(), width, height, make]() { self->MakeSlots(width, height, make); });
    }
    if (shown)
    {
        m_shown_width = m_shown->width;
        m_shown_height = m_shown->height;
    }
    return shown;
}

void SurfaceVideo::MakeSlots(int width, int height, int count)
{
    std::vector<std::shared_ptr<Slot>> made;
    for (int i = 0; i < count && !m_closed.load(); ++i)
    {
        auto slot = std::make_shared<Slot>();
        slot->width = width;
        slot->height = height;
        slot->texture.instantiate();
        if (!slot->texture->Make(width, height, slot->fd, slot->bytes))
        {
            break;
        }
        made.push_back(std::move(slot));
    }
    bool any = false;
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        m_making = false;
        m_slots.insert(m_slots.end(), made.begin(), made.end());
        any = !m_slots.empty();
        m_short = m_short && made.empty();
    }
    if (m_closed.load())
    {
        CloseSlots(); // Close() may have been and gone while this was at it
        return;
    }
    if (!any)
    {
        refuse("no GPU memory for the video's textures");
        return;
    }
    if (!made.empty())
    {
        AskToPaint();
    }
}

Ref<Texture2D> SurfaceVideo::Texture() const
{
    return m_shown ? Ref<Texture2D>(m_shown->texture) : Ref<Texture2D>();
}

// GL's side of them on the painter's thread; the textures go when their last holder does.
void SurfaceVideo::Discard(std::vector<std::shared_ptr<Slot>> slots)
{
    s_painter->Post(
        [slots = std::move(slots)]()
        {
            for (const std::shared_ptr<Slot> &s : slots)
            {
                close_fd(s->fence);
                close_fd(s->fd);
                glDeleteFramebuffers(1, &s->gl_framebuffer); // 0 is ignored
                glDeleteTextures(1, &s->gl_texture);
                if (s->gl_memory)
                {
                    s_painter->delete_memory(1, &s->gl_memory);
                }
            }
        });
}

void SurfaceVideo::CloseSlots()
{
    std::vector<std::shared_ptr<Slot>> slots;
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        slots.swap(m_slots);
    }
    if (!slots.empty() && s_painter)
    {
        Discard(std::move(slots));
    }
}

void SurfaceVideo::Close()
{
    if (m_closed.exchange(true) || !s_painter)
    {
        return;
    }
    s_painter->Post(
        [self = shared_from_this()]()
        {
            for (Reader *r : {&self->m_video, &self->m_subtitles})
            {
                self->DropImage(*r);
                if (r->reader)
                {
                    AImageReader_setImageListener(r->reader, nullptr);
                    AImageReader_setBufferRemovedListener(r->reader, nullptr);
                    AImageReader_delete(r->reader);
                    r->reader = nullptr;
                }
            }
            self->m_imports->Clear();
            glFlush();
        });
    CloseSlots();
}

} // namespace Xenu

#endif
