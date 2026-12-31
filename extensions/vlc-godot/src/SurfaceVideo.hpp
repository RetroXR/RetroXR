#pragma once
// A Quest's own video decoder drawing straight into the texture the room samples.
//
// MediaCodec writes each picture to a GPU buffer (an AImageReader's), which never passes through
// this process's memory. A thread with a GL context of its own turns it into RGBA, with libVLC's
// subtitles on top, in an image that lives on Godot's Vulkan device; Godot then only samples it.
// Pictures the headset has no decoder for do not come here (YuvToRgba).

#ifdef __ANDROID__

#include <godot_cpp/classes/texture2drd.hpp>
#include <godot_cpp/variant/rid.hpp>

#include <atomic>
#include <cstdint>
#include <memory>
#include <mutex>
#include <vector>

struct AHardwareBuffer;
struct AImage;
struct AImageReader;

namespace Xenu
{

/// One picture's texture. It owns its GPU memory, so a caller may keep showing the last picture
/// of a player that is gone.
class SurfaceFrame : public godot::Texture2DRD
{
    GDCLASS(SurfaceFrame, godot::Texture2DRD);

  public:
    ~SurfaceFrame();

    /// Render thread. Make the image on Godot's device; `fd` is its memory, for GL to import.
    bool Make(int width, int height, int &fd, uint64_t &bytes);

  protected:
    static void _bind_methods() {}

  private:
    godot::RID m_picture;
    uint64_t m_image = 0;  // VkImage
    uint64_t m_memory = 0; // VkDeviceMemory
};

/// One media's surfaces.
class SurfaceVideo : public std::enable_shared_from_this<SurfaceVideo>
{
  public:
    /// Any thread but the render thread. Null where the pictures have to come through memory; the log says why, once.
    static std::shared_ptr<SurfaceVideo> Open();
    /// The extension is going away.
    static void Shutdown();

    SurfaceVideo() = default;
    ~SurfaceVideo();

    void *VideoWindow() const { return m_video.window; }
    void *SubtitleWindow() const { return m_subtitles.window; }
    /// libVLC's thread, before each image it queues on SubtitleWindow(): the part with anything on
    /// it, in its pixels. The rest is not drawn, and with nothing on it none of it is.
    void SubtitleRegion(int left, int top, int right, int bottom);

    /// Main thread, once a frame. True when there is a newer picture to show than last time.
    bool Update();
    /// Main thread. What to show; another texture for each picture.
    godot::Ref<godot::Texture2D> Texture() const;
    int Width() const { return m_shown_width; }
    int Height() const { return m_shown_height; }
    /// Any thread. The pictures drawn so far.
    // Which drawing Texture() is; a subtitle drawn over the same picture is a new one. Main thread.
    int64_t ShownSerial() const { return m_shown ? static_cast<int64_t>(m_shown->serial) : 0; }
    int64_t Pictures() const { return m_pictures.load(std::memory_order_relaxed); }

    /// Any thread, when libVLC is done with the windows. The picture shown stays with its holder.
    void Close();

  private:
    struct Reader
    {
        AImageReader *reader = nullptr;
        void *window = nullptr;
        AImage *image = nullptr;        // the newest, kept until the next (painter)
        int release_fence = -1;         // when the GPU is done with it (painter)
        std::atomic<bool> fresh{false}; // there is a newer one to take
    };
    struct Slot
    {
        enum class State
        {
            Free,
            Drawing,
            Drawn,
            Shown,
            Resting // replaced, but Godot's frames in flight may still sample it
        };
        State state = State::Free;
        godot::Ref<SurfaceFrame> texture;
        int width = 0;
        int height = 0;
        uint64_t serial = 0;
        uint64_t free_at = 0; // Resting: the frame it is free from
        int fence = -1;       // Drawn: signals when the GPU has drawn it
        int fd = -1;          // the memory, until GL has it
        uint64_t bytes = 0;
        unsigned gl_memory = 0; // these three: painter
        unsigned gl_texture = 0;
        unsigned gl_framebuffer = 0;
    };

    struct Imports;
    struct Region
    {
        int64_t since = 0; // CLOCK_MONOTONIC, ns: for the images queued from then on
        int left = 0;
        int top = 0;
        int right = 0;
        int bottom = 0;
    };

    bool MakeReader(Reader &out, bool subtitles);
    // The readers' own threads.
    void PictureArrived();
    void SubtitlesArrived();
    void BufferRemoved(AHardwareBuffer *buffer);

    void AskToPaint();
    // The painter's thread.
    void Paint();
    bool Acquire(Reader &from);
    void DropImage(Reader &from);
    void FindRegion();
    bool Draw(Slot &slot, AHardwareBuffer *buffer, const float crop[4]);
    bool DrawSubtitles(const Slot &slot);

    void MakeSlots(int width, int height, int count); // render thread
    void Discard(std::vector<std::shared_ptr<Slot>> slots);
    void CloseSlots();

    Reader m_video;
    Reader m_subtitles;
    std::unique_ptr<Imports> m_imports; // painter
    std::atomic<bool> m_asked{false};
    std::atomic<bool> m_closed{false};
    std::atomic<int64_t> m_pictures{0};
    Region m_region;        // painter: of the subtitles held
    bool m_undrawn = false; // painter: the picture held has not been drawn, for want of a slot

    std::mutex m_region_mutex;
    std::vector<Region> m_regions; // told and not yet of the past, oldest first

    std::mutex m_mutex; // the slots, and the two below
    std::vector<std::shared_ptr<Slot>> m_slots;
    int m_width = 0; // of the pictures that come now
    int m_height = 0;
    bool m_short = false; // the painter found no slot free
    bool m_making = false;
    uint64_t m_serial = 0;

    std::shared_ptr<Slot> m_shown; // main thread
    int m_shown_width = 0;
    int m_shown_height = 0;
};

} // namespace Xenu

#endif
