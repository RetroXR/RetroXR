#pragma once

// VlcPlayer — a libVLC-backed video/DVD engine exposed to GDScript.
//
// Owns a libVLC instance + media player, takes the decoded pictures through
// libVLC's video callbacks, and hands the latest one to Godot as a texture
// (poll GetTexture() after calling UpdateFrame() each frame). The decoder's own
// YUV planes are converted by the GPU (YuvToRgba); libVLC converts them to RGBA
// on the CPU where there is no RenderingDevice, or for a rarer pixel format.
// For DVDs it opens dvd:// (dvdnav) so real disc menus render into the picture;
// menu navigation and chapter/title control are forwarded to libVLC.
//
// libVLC types are kept out of this header (handles stored as void*, callbacks
// declared with the raw C signatures) so RegisterTypes and other TUs need not
// see <vlc/vlc.h>.

#include "CardSubtitles.hpp"

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/classes/image.hpp>
#include <godot_cpp/classes/image_texture.hpp>
#include <godot_cpp/classes/texture2d.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/vector2i.hpp>

#include <array>
#include <atomic>
#include <cstdint>
#include <memory>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

namespace Xenu
{

class SurfaceVideo;

class YuvToRgba;

class VlcPlayer : public godot::RefCounted
{
    GDCLASS(VlcPlayer, godot::RefCounted);

  public:
    VlcPlayer();
    ~VlcPlayer();

    // Open a DVD image (VIDEO_TS folder or .iso) via dvd:// (menus), or a plain
    // media path when is_dvd is false. A string that already carries a URI
    // scheme ("http://", "rtsp://", "udp://", ...) is passed to libVLC verbatim
    // and is_dvd is ignored. Returns true on success -- but note that for a URL
    // that only means the MRL parsed: an unreachable host or a stream that never
    // decodes reports itself later through the "error" signal, not here.
    bool Open(const godot::String &path, bool is_dvd = true);

    // Per-media libVLC options ("http-user-agent=...", no leading colon) for the
    // NEXT Open() only, which applies and clears them. An IPTV playlist's
    // #EXTVLCOPT lines arrive this way. A playlist is downloaded from anywhere, so
    // only the names in kAllowedMediaOptions pass (sout and its kin write files);
    // the rest are refused with a warning. A separate call rather than an Open()
    // argument so GDScript can skip it on a build that predates it.
    void SetMediaOptions(const godot::PackedStringArray &options);

    // Build the libVLC instance on a worker thread. The first Open() in a process
    // does it inline, and it walks the whole plugin tree to do it -- 55 ms with
    // every plugin already in the OS file cache, seconds cold. Idempotent, and
    // safe to leave uncalled: Open() still builds one, it just blocks.
    void WarmUp();
    // False while WarmUp() is still working. A caller that can wait (a tuner
    // showing static, say) should park its Open() until this turns true; one that
    // cannot may call Open() regardless and take the wait.
    bool IsReady() const;

    // Tear the player down with a time budget, for a node that is going away.
    //
    // The destructor cannot be bounded. libVLC 3 has no async Stop, so
    // ~VlcPlayer() blocks in libvlc_media_player_stop for as long as that takes,
    // and on a source that has stopped answering (an unreachable tuner URL) that
    // is an unbounded block on whichever thread frees the object -- in this app,
    // the main thread during a room change.
    //
    // So the Stop runs on a worker and the caller waits at most budget_ms for it.
    // Past that the player is ABANDONED: a reference is parked in a graveyard so
    // the object outlives the room, and the worker is left to finish whenever it
    // does. It must outlive it -- `this` is the opaque pointer libVLC hands back
    // to every video and audio callback, so freeing it while the media player is
    // still alive is a use-after-free, which is worse than the hitch. Abandoning
    // keeps the object, its libVLC instance and one thread until the Stop is
    // through and the next player is made; it mirrors Libretro::AbandonWrapper,
    // for the same reason. Not only a dead source is this slow: a video with
    // subtitles, stopped as it opens, takes up to six seconds (libVLC's subtitle
    // decoder sleeps that long for a video output that is gone already).
    //
    // Idempotent, and safe to skip: the destructor still tears down, unbounded.
    void Shutdown(int budget_ms = 2000);
    // The extension is going away.
    static void ShutdownAll();

    // How text subtitles look, on every player: a font family of the system's ("" = libVLC's own
    // pick) and a percentage of libVLC's size (10-500). libVLC reads both as its instance is built,
    // so Open() builds a new one when they have changed; a video that is open keeps what it has.
    // Subtitles that are pictures (a DVD's) and those with styles of their own (.ass) are not touched.
    static void SetSubtitleStyle(const godot::String &font, int percent);

    // Android: let the headset's own video decoder take what it can (MediaCodec), software
    // the rest. On by default; read by the next Open(). Does nothing elsewhere.
    void SetHardwareDecoding(bool enabled);
    bool GetHardwareDecoding() const;
    // Convert pictures on the GPU (on by default; read by the next Open()). Off is for comparing.
    void SetGpuConversion(bool enabled);
    bool GetGpuConversion() const;
    // Android: have the headset's decoder draw straight into the texture, its pictures never in our
    // memory (on by default; read by the next Open()). What it cannot decode comes as before.
    void SetDirectRendering(bool enabled);
    bool GetDirectRendering() const;
    // The pixel format the decoder hands over, before the conversion to RGBA: "I420" from the
    // software decoder, "NV12" from MediaCodec, "ANOP" drawn directly. Empty until the first picture is set up.
    godot::String GetDecodedChroma() const;

    void Play();
    void Pause();
    void Stop();
    void SetPaused(bool paused);
    bool IsPlaying() const;

    // Copy the most recently decoded frame into the texture. Call once per frame
    // from the owning node's _process; cheap when no new frame arrived.
    void UpdateFrame();
    godot::Ref<godot::Texture2D> GetTexture() const;
    godot::Vector2i GetVideoSize() const;

    // Pictures libVLC has delivered since this media was opened. Reset by
    // Open()/Stop(). A live source makes this climb every frame; a source that
    // has died mid-stream leaves it stuck while the last picture stays on the
    // texture, which is otherwise indistinguishable from a working still frame.
    int64_t GetFrameCount() const;
    int64_t GetShownCount() const;

    // DVD menu navigation (modes: activate=0,up=1,down=2,left=3,right=4,popup=5).
    void Navigate(int mode);
    void MenuUp();
    void MenuDown();
    void MenuLeft();
    void MenuRight();
    void MenuActivate();
    void MenuPopup();
    // Return to the disc's root menu (the "Menu" button). libVLC 3's Navigate()
    // has no root-menu mode, so jump to the first menu-flagged title instead.
    void GoToMenu();

    void NextChapter();
    void PrevChapter();
    void SetChapter(int chapter);
    int GetChapter() const;
    int GetChapterCount() const;

    void SetTitle(int title);
    int GetTitle() const;
    int GetTitleCount() const;
    bool IsInMenu() const;

    double GetPosition() const; // 0..1
    void SetPosition(double pos);
    int64_t GetLength() const; // ms
    // A local file's length (ms) without playing it: libVLC's preparser, local only, waiting up to
    // `timeout_ms`. -1 when it cannot tell (not a file, a parse failure or timeout, no duration in it).
    // Blocking, and safe off the main thread once the instance exists (warm_up() on the main thread
    // first: on Android the JavaVM handoff needs it). RetroXR's cassette and LP sides are laid out by it.
    int64_t ProbeLengthMs(const godot::String &path, int timeout_ms);
    int64_t GetTime() const;    // ms
    void SetVolume(int volume); // 0..100 (libVLC internal gain)
    void SetRate(float rate);   // 1.0 = the media's own speed
    float GetRate() const;

    // Godot-routed audio: libVLC decodes to a PCM ring buffer here; the owner
    // pulls frames each _process into an AudioStreamGenerator on a 3D player, so
    // DVD sound is spatialised at the TV and follows Godot's volume/attenuation.
    int GetAudioRate() const;     // Hz (AudioServer's mix rate)
    int GetAudioChannels() const; // channels (we request stereo = 2)
    // Pop up to max_frames stereo frames (L,R in -1..1); returns what was ready.
    godot::PackedVector2Array ReadAudio(int max_frames);

    // PCM libVLC has handed over and we have not served yet, in milliseconds.
    // This is occupancy, not latency: libVLC decodes audio far ahead of the Play
    // dates it stamps on it, so a healthy stream sits near that run-ahead.
    int GetAudioBacklogMs() const;

    // How far ahead of its own Play date the next sample we would serve is, in
    // milliseconds, and the figure ReadAudio steers that to. Setting it is how
    // the audio is dialled against the video path's own latency; see ReadAudio
    // for what the number means physically.
    int GetAudioLeadMs() const;
    int GetAudioLeadTargetMs() const;
    void SetAudioLeadMs(int ms);

    // Audio-track + subtitle (spu) selection for the options panel. Each entry is
    // { "id": int, "name": String }; id -1 disables (subtitles off).
    godot::Array GetAudioTracks() const;
    /// What the open media IS, as against what it is decoded to: each stream's
    /// codec, size / frame rate or sample rate / channels and bitrate, plus the
    /// input's statistics. Audio is always handed to the room as S16 stereo at
    /// m_audio_rate, so get_audio_rate() is the OUTPUT rate and this is the only
    /// place a file's own rate can be read. Empty until VLC has demuxed the media.
    godot::Dictionary GetMediaInfo() const;
    int GetAudioTrack() const;
    void SetAudioTrack(int id);
    /// Off: the sound plays on and no picture is decoded, so the player holds no decoder; the last picture stays. On
    /// again, it comes back at the sound's place, from the key frame before it.
    void SetVideoEnabled(bool enabled);
    godot::Array GetSubtitleTracks() const;
    int GetSubtitle() const;
    void SetSubtitle(int id);

  protected:
    static void _bind_methods();

  private:
    // `restyle`: build it again if SetSubtitleStyle() has been called since. No player may be open.
    void EnsureInstance(bool restyle = false);
    void AttachEvents();
    void ReleasePlayer();

    // libVLC video callbacks (raw C signatures matching the libvlc typedefs).
    static void *CbLock(void *opaque, void **planes);
    static void CbUnlock(void *opaque, void *picture, void *const *planes);
    static void CbDisplay(void *opaque, void *picture);
    static unsigned CbFormat(void **opaque, char *chroma, unsigned *width, unsigned *height, unsigned *pitches,
                             unsigned *lines);
    static void CbCleanup(void *opaque);
    // End-of-media event → deferred "finished" signal.
    static void CbEvent(const void *event, void *data);
    // libVLC audio callbacks (VLC-free signatures matching the typedefs).
    static void CbAudioPlay(void *data, const void *samples, unsigned count, int64_t pts);
    static void CbAudioFlush(void *data, int64_t pts);

    void *m_vlc = nullptr;         // libvlc_instance_t*
    void *m_mp = nullptr;          // libvlc_media_player_t*
    unsigned m_subtitle_style = 0; // which SetSubtitleStyle() m_vlc was built with

    // SetMediaOptions()' list, consumed by the next Open().
    std::vector<std::string> m_next_media_options;

    bool m_hardware_decoding = true;
    bool m_gpu_conversion = true;
    bool m_direct_rendering = true;
    bool m_use_gpu = false; // this media: asked for, and there is a RenderingDevice

    // Shutdown() has run. The destructor then has nothing left to block on.
    std::atomic<bool> m_shutdown_started{false};

    // Instance construction, which WarmUp() may be running on its own thread
    // while the main thread calls Open(). m_instance_ready reports that the
    // attempt has finished, success or not -- a caller waiting on it must not be
    // left waiting by a libvlc_new that failed.
    std::thread m_warm_thread;
    std::mutex m_instance_mutex;
    std::atomic<bool> m_instance_ready{false};
    // Resolved once at construction: globalize_path is a Godot call, and the
    // warm thread must not make one.
    std::string m_plugin_path;

    mutable std::mutex m_mutex;
#ifdef __ANDROID__
    std::shared_ptr<SurfaceVideo> m_surface; // set: MediaCodec may draw into it, or decide not to
#endif
    std::shared_ptr<YuvToRgba> m_yuv; // set: the GPU converts, and the two below stay empty
    std::vector<uint8_t> m_decode;    // VLC writes here (single plane, RGBA)
    godot::PackedByteArray m_shared;  // last complete frame, mutex-guarded
    unsigned m_width = 0;
    unsigned m_height = 0;
    uint32_t m_decoded_chroma = 0; // FourCC, what CbFormat was offered
#ifdef XENU_CARD_DECODER
    // The video output's thread: the card's picture as it comes to CbLock. Else width 0.
    struct CardPicture
    {
        char chroma[4] = {};
        unsigned width = 0;
        unsigned height = 0;
        std::array<unsigned, 5> pitches = {}; // libVLC's PICTURE_PLANE_MAX
        std::array<unsigned, 5> lines = {};
    };
    CardPicture m_card_picture;
#endif
    bool m_frame_dirty = false;
    bool m_size_dirty = false;
    int64_t m_frame_count = 0; // pictures delivered since Open(); see GetFrameCount

    godot::Ref<godot::Image> m_image;
    godot::Ref<godot::ImageTexture> m_image_texture;
    godot::Ref<godot::Texture2D> m_texture; // what GetTexture() answers, of either kind

    // Audio PCM ring buffer (interleaved int16), filled on VLC's audio thread.
    mutable std::mutex m_audio_mutex;
    std::vector<int16_t> m_audio_ring;
    size_t m_audio_head = 0;
    size_t m_audio_tail = 0;
    size_t m_audio_count = 0;
    // Playback rate, kept because Open() builds a new media player that would
    // otherwise start back at 1.0.
    float m_rate = 1.0f;

    int m_audio_rate = 48000; // replaced by the mix rate at construction
    int m_audio_channels = 2;

    // Play-date bookkeeping, all read under m_audio_mutex. libVLC stamps every
    // PCM block with the time it should be heard, on the same clock the video
    // output schedules pictures against, so the two are directly comparable --
    // but only if we keep track of which sample is which. m_frames_out counts
    // frames that have left the head; the anchor is the newest block's Play date
    // and the frame index it started at, so the Play date of the sample now at
    // the head is one subtraction away no matter how much has been served.
    int64_t m_frames_out = 0;
    int64_t m_anchor_index = 0;
    int64_t m_anchor_pts = 0;
    bool m_pts_anchored = false;
    int m_audio_lead_ms = 40;
};
} // namespace Xenu
