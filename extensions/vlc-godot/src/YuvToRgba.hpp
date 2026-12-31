#pragma once
// A decoder's own pictures (4:2:0 YUV) turned into the RGBA texture the room samples, by the GPU.
//
// libVLC would do it on the CPU: a third of a core for one 1080p video on a Quest, and with the
// matrix of standard definition whatever the picture. Here the decoder's planes are uploaded as
// they are (1.5 bytes a pixel, not 4), into a buffer, and a compute shader writes the texture.

#include <godot_cpp/classes/texture2drd.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/rid.hpp>

#include <array>
#include <atomic>
#include <memory>
#include <mutex>

namespace Xenu
{

/// The converted picture. It owns its GPU memory, so a caller may keep showing the last
/// picture of a player that is gone (ArcadeAttract does, while a video is opened again).
class VlcFrameTexture : public godot::Texture2DRD
{
    GDCLASS(VlcFrameTexture, godot::Texture2DRD);

  public:
    ~VlcFrameTexture();

    /// Render thread. Takes the texture over.
    void Adopt(const godot::RID &picture);

  protected:
    static void _bind_methods() {}

  private:
    godot::RID m_picture;
};

/// One media's converter: made when libVLC says what the pictures are, dropped with the media.
class YuvToRgba : public std::enable_shared_from_this<YuvToRgba>
{
  public:
    struct Format
    {
        unsigned width = 0; ///< what is shown
        unsigned height = 0;
        unsigned stored_width = 0; ///< with the decoder's padding, right and below
        unsigned stored_height = 0;
        bool three_planes = false; ///< I420 (Y, U, V); else NV12 (Y, UV)
        bool full_range = false;   ///< 0-255; else 16-235, as nearly all video is
        /// 0: a sample is a byte. Else it is two, and this is what 255 of a byte is in them
        /// (P010, whose 10 bits are the upper ones: 65280; I420 of 10 bits: 1020).
        unsigned wide_white = 0;
    };

    /// Main thread. Build the shader the first time; false where there is no RenderingDevice
    /// (headless, the Compatibility renderer).
    static bool Prepare();
    /// Any thread but the render thread. Whether the shader is there, waiting for it a moment.
    static bool Ready();
    /// The extension is going away.
    static void Shutdown();

    explicit YuvToRgba(const Format &format);
    ~YuvToRgba();

    /// libVLC's thread. Where the next picture's planes go: PlaneLines() lines of PlanePitch() bytes.
    void Lock(void **planes);
    /// libVLC's thread. The picture written since Lock() is the newest one.
    void Publish();
    int PlaneCount() const;
    unsigned PlanePitch(int plane) const;
    unsigned PlaneLines(int plane) const;

    /// Main thread. Have the newest picture converted, before the frame being made is drawn.
    void Update();
    /// Main thread. Null until the first picture is on it.
    godot::Ref<godot::Texture2D> Texture() const;

  private:
    unsigned PlaneStart(int plane) const;
    void Convert();     // render thread
    bool MakeTexture(); // render thread

    const Format m_format;

    // Three pictures change hands, so that nobody waits and nothing is copied: libVLC writes one,
    // the newest finished one waits, the render thread uploads the third.
    std::mutex m_mutex;
    std::array<godot::PackedByteArray, 3> m_pictures; // each: its planes, one after another
    int m_writing = 0;
    int m_waiting = 1;
    int m_uploading = 2;
    bool m_fresh = false; // m_waiting has not been uploaded

    std::atomic<bool> m_queued{false};
    std::atomic<bool> m_shown{false};
    bool m_failed = false; // render thread

    godot::RID m_planes;
    godot::RID m_uniforms;
    godot::PackedByteArray m_params;
    godot::Ref<VlcFrameTexture> m_texture;
};

} // namespace Xenu
