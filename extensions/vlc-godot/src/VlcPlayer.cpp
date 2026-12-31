#include "VlcPlayer.hpp"
#include "CardSubtitles.hpp"
#include "SurfaceVideo.hpp"
#include "VaapiCard.hpp"
#include "YuvMatrix.hpp"
#include "YuvToRgba.hpp"

#include <godot_cpp/classes/audio_server.hpp>
#include <godot_cpp/classes/dir_access.hpp>
#include <godot_cpp/classes/os.hpp>
#include <godot_cpp/classes/project_settings.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>
#include <godot_cpp/variant/dictionary.hpp>

#include <vlc/vlc.h>

#ifdef __ANDROID__
#include <godot_cpp/classes/java_class_wrapper.hpp>
#include <godot_cpp/classes/java_class.hpp>
#endif

#include <algorithm>
#include <chrono>
#include <initializer_list>
#include <iterator>
#include <memory>
#include <thread>
#include <cstdarg>
#include <cstdio>
#include <cstdlib>
#include <cstring>

#ifdef _WIN32
#include <windows.h>
#else
#include <dlfcn.h>
#endif

using namespace godot;

namespace Xenu
{

static void set_plugin_path_env(const char *path)
{
#ifdef _WIN32
    _putenv_s("VLC_PLUGIN_PATH", path);
#else
    setenv("VLC_PLUGIN_PATH", path, 1);
#endif
}

#ifdef __ANDROID__
// RetroXR's own addition to libVLC (docs/patches/libvlc-android): not in the vendored headers.
extern "C" void libvlc_media_player_set_android_windows(libvlc_media_player_t *mp, void *video, void *subtitles,
                                                        void (*region)(void *opaque, int left, int top, int right,
                                                                       int bottom),
                                                        void *opaque);

// What GetDecodedChroma() answers for pictures we never see: libVLC's own name for them.
static constexpr uint32_t kDrawnByDecoder = 'A' | 'N' << 8 | 'O' << 16 | 'P' << 24;

// libvlc_new() aborts the whole process (assert s_jvm != NULL in libVLC's
// android/specific.c) unless libvlc.so's JNI_OnLoad has run — and Godot loads
// GDExtension dependencies with dlopen, which never calls JNI_OnLoad. Route a
// Java System.loadLibrary("vlc") through JavaClassWrapper instead: the managed
// caller frame under a Godot callback is GodotLib.step, whose classloader is
// the app's, so ART resolves libvlc.so from the APK's native lib dir, notices
// it is already loaded, and runs its JNI_OnLoad — handing libVLC the JavaVM.
static bool ensure_android_jvm()
{
    static bool s_done = false;
    if (s_done)
    {
        return true;
    }
    JavaClassWrapper *jcw = JavaClassWrapper::get_singleton();
    if (!jcw)
    {
        UtilityFunctions::push_error("VlcPlayer: JavaClassWrapper unavailable");
        return false;
    }
    Ref<JavaClass> system_class = jcw->wrap("java.lang.System");
    if (system_class.is_null())
    {
        UtilityFunctions::push_error("VlcPlayer: could not wrap java.lang.System");
        return false;
    }
    system_class->call("loadLibrary", "vlc");
    s_done = true;
    return true;
}
#endif

namespace
{
// Players whose Stop outran its budget. Holding a Ref keeps the object -- and so
// the opaque pointer libVLC's callbacks still carry -- alive until the Stop is
// through. Under the mutex: a cabinet's attract video is shut down on a worker.
struct Abandoned
{
    godot::Ref<Xenu::VlcPlayer> player;
    std::shared_ptr<std::atomic<bool>> stopped;
};
std::mutex s_abandoned_mutex;

// Never destroyed: as a plain static it went with the library, after the engine, and letting go
// of a player then crashed every exit that had abandoned one.
std::vector<Abandoned> &abandoned_players()
{
    static std::vector<Abandoned> *all = new std::vector<Abandoned>();
    return *all;
}

void release_stopped_players()
{
    std::vector<Abandoned> stopped; // let go of after the lock
    std::lock_guard<std::mutex> lock(s_abandoned_mutex);
    std::vector<Abandoned> &all = abandoned_players();
    const auto from = std::stable_partition(all.begin(), all.end(), [](const Abandoned &a)
                                            { return !a.stopped->load(std::memory_order_acquire); });
    std::move(from, all.end(), std::back_inserter(stopped));
    all.erase(from, all.end());
}

// Keep this library's code in the process until the very end.
void stay_loaded()
{
#ifdef _WIN32
    HMODULE self = nullptr;
    GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_PIN,
                       reinterpret_cast<LPCWSTR>(&stay_loaded), &self);
#else
    Dl_info self = {};
    if (dladdr(reinterpret_cast<void *>(&stay_loaded), &self) != 0)
    {
        dlopen(self.dli_fname, RTLD_NOW | RTLD_NODELETE);
    }
#endif
}
} // namespace

void VlcPlayer::ShutdownAll()
{
    release_stopped_players();
    std::lock_guard<std::mutex> lock(s_abandoned_mutex);
    if (!abandoned_players().empty())
    {
        UtilityFunctions::print("[VlcPlayer] ", static_cast<int64_t>(abandoned_players().size()),
                                " player(s) still stopping: left to the end of the process");
        stay_loaded(); // their threads are in it
    }
}

VlcPlayer::VlcPlayer()
{
    release_stopped_players();
    // Decode at the rate the room MIXES at, not a fixed 48 kHz. Every owner
    // pushes our PCM frame-for-frame into a SpatialAudioEmitter, which plays it
    // at AudioServer's rate; project.godot asks for 48000 but a device may give
    // anything (a Quest reports 44100 regardless), and 48k played at 44.1k came
    // out 8% slow, a semitone and a half flat -- with skips, as the lead check
    // in ReadAudio threw samples away to catch the picture. libVLC resamples.
    if (AudioServer *as = AudioServer::get_singleton())
    {
        const int mix = (int)as->get_mix_rate();
        if (mix > 0)
        {
            m_audio_rate = mix;
        }
    }
    if (m_audio_rate != 48000)
    {
        UtilityFunctions::print("[VlcPlayer] audio out at ", m_audio_rate, " Hz (the mix rate)");
    }

    // Four seconds of stereo headroom. Not for stall tolerance -- it has to
    // outrun libVLC's decoder, which hands over PCM up to two seconds before its
    // Play date. A two-second ring is exactly lapped by that, and the wrap
    // overwrites the very samples that are next to be served.
    m_audio_ring.assign((size_t)m_audio_rate * m_audio_channels * 4, 0);

    // Here rather than in EnsureInstance: this runs on Godot's thread, and
    // EnsureInstance may not.
    String plugins = ProjectSettings::get_singleton()->globalize_path("res://vlc-godot/plugins");
#ifdef _WIN32
    // An exported build has no res:// folder on disk, and globalize_path hands
    // back the relative "vlc-godot/plugins", which libVLC cannot use. The export
    // copies the tree to "plugins" beside the executable (the dependencies in
    // vlc_godot.gdextension), next to libvlccore.dll, where libVLC itself looks.
    if (plugins.is_relative_path() || !DirAccess::dir_exists_absolute(plugins))
    {
        plugins = OS::get_singleton()->get_executable_path().get_base_dir().path_join("plugins");
    }
#elif defined(__APPLE__)
    // macOS has a tree of its own (Tools/download/download_vlc_macos.sh): the folder
    // above holds the Windows plugins. An exported .app carries it in
    // Contents/Frameworks, beside libvlccore.dylib, and the executable is in
    // Contents/MacOS.
    plugins = ProjectSettings::get_singleton()->globalize_path("res://vlc-godot/macos/plugins");
    if (plugins.is_relative_path() || !DirAccess::dir_exists_absolute(plugins))
    {
        plugins = OS::get_singleton()
                      ->get_executable_path()
                      .get_base_dir()
                      .path_join("../Frameworks/plugins")
                      .simplify_path();
    }
#elif !defined(__ANDROID__)
    // Linux has the system's plugins, which libVLC finds by itself; this folder adds our own module
    // to them. An export has it beside the executable.
    plugins = ProjectSettings::get_singleton()->globalize_path("res://vlc-godot/linux/plugins");
    if (plugins.is_relative_path() || !DirAccess::dir_exists_absolute(plugins))
    {
        plugins = OS::get_singleton()->get_executable_path().get_base_dir().path_join("plugins");
    }
#endif
    m_plugin_path = plugins.utf8().get_data();
}

VlcPlayer::~VlcPlayer()
{
    // A libvlc_new in flight owns members of this object.
    if (m_warm_thread.joinable())
    {
        m_warm_thread.join();
    }
    // Normally a no-op: Shutdown() has already stopped and released the player,
    // so this only runs unbounded for an owner that never called it.
    ReleasePlayer();
    if (m_vlc)
    {
        libvlc_release(static_cast<libvlc_instance_t *>(m_vlc));
        m_vlc = nullptr;
    }
}

void VlcPlayer::Shutdown(int budget_ms)
{
    if (m_shutdown_started.exchange(true))
    {
        return;
    }

    // Building the instance is a local plugin-tree walk with no network in it, so
    // this join is bounded in practice -- and it has to happen before the Stop:
    // the worker below writes m_vlc.
    if (m_warm_thread.joinable())
    {
        m_warm_thread.join();
    }
    if (!m_mp)
    {
        return;
    }

    // The worker holds no reference: either we wait it out below, or the
    // graveyard takes one, so `this` outlives the thread either way. A Ref
    // captured here could instead drop the last reference on the worker and
    // delete a Godot Object off the main thread.
    auto done = std::make_shared<std::atomic<bool>>(false);
    std::thread(
        [this, done]()
        {
            ReleasePlayer();
            done->store(true, std::memory_order_release);
        })
        .detach();

    const auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(budget_ms);
    while (!done->load(std::memory_order_acquire))
    {
        if (std::chrono::steady_clock::now() >= deadline)
        {
            UtilityFunctions::push_warning(
                "VlcPlayer: stop exceeded ", budget_ms,
                " ms; abandoning the player (its thread and libVLC instance stay until it is through)");
            std::lock_guard<std::mutex> lock(s_abandoned_mutex);
            abandoned_players().push_back({godot::Ref<VlcPlayer>(this), done});
            return;
        }
        std::this_thread::sleep_for(std::chrono::milliseconds(1));
    }
}

// One libvlc_new at a time in the whole process. Two players warming up together
// (a combination set's built-in VCR and DVD, built in the same frame) each held
// only their own m_instance_mutex, so their WarmUp threads ran libvlc_new at once:
// libVLC's first-time init (libvlc_InternalInit) read uninitialised heap
// (0xbaadf00d) and killed the process with 0xC0000005, traced under cdb
// 2026-11-01. The plugin path is a process environment variable that libvlc_new
// reads, so it is set under the same lock.
static std::mutex s_libvlc_new_mutex;

namespace
{
struct SubtitleStyle
{
    std::string font;
    int percent = 100;
    unsigned serial = 0; // of the call that set it; 0: never
};
std::mutex s_subtitle_mutex;
SubtitleStyle s_subtitle_style;
bool s_no_text_renderer = false; // under s_libvlc_new_mutex
} // namespace

void VlcPlayer::SetSubtitleStyle(const String &font, int percent)
{
    const std::string family = font.utf8().get_data();
    percent = std::clamp(percent, 10, 500);
    std::lock_guard<std::mutex> lock(s_subtitle_mutex);
    if (s_subtitle_style.serial > 0 && family == s_subtitle_style.font && percent == s_subtitle_style.percent)
    {
        return;
    }
    s_subtitle_style = {family, percent, s_subtitle_style.serial + 1};
    UtilityFunctions::print("[VlcPlayer] subtitles from the next video on: ", font, " at ", percent, "%");
}

#ifndef __ANDROID__
static void log_to_stderr(void *, int level, const libvlc_log_t *ctx, const char *format, va_list args)
{
    const char *module = nullptr;
    libvlc_log_get_context(ctx, &module, nullptr, nullptr);
    char line[1024];
    std::vsnprintf(line, sizeof line, format, args);
    std::fprintf(stderr, "[VLC %d] %s: %s\n", level, module ? module : "?", line);
}
#endif

void VlcPlayer::EnsureInstance(bool restyle)
{
    // Held for the whole of libvlc_new: WarmUp() and Open() both come through
    // here, from different threads, and the loser must wait rather than build a
    // second instance.
    std::lock_guard<std::mutex> lock(m_instance_mutex);
    SubtitleStyle style;
    {
        std::lock_guard<std::mutex> style_lock(s_subtitle_mutex);
        style = s_subtitle_style;
    }
    if (m_vlc)
    {
        if (!restyle || style.serial == m_subtitle_style)
        {
            return;
        }
        libvlc_release(static_cast<libvlc_instance_t *>(m_vlc));
        m_vlc = nullptr;
    }
    m_subtitle_style = style.serial;
    std::lock_guard<std::mutex> process_lock(s_libvlc_new_mutex);
#ifdef __ANDROID__
    if (!ensure_android_jvm())
    {
        UtilityFunctions::push_error("VlcPlayer: libVLC JavaVM handoff failed; DVD playback unavailable");
        return;
    }
#endif
    // Point libVLC at the plugin tree we ship next to the extension.
    const char *plugins = m_plugin_path.c_str();
    set_plugin_path_env(plugins);

    std::vector<const char *> args = {
        "--no-video-title-show",
        "--no-snapshot-preview",
        // Rate changes must bend PITCH, not preserve it. VLC's default is to
        // time-stretch audio so a faster rate keeps the same note, which is
        // right for watching a film at 1.5x and exactly backwards for a record
        // played at the wrong speed -- the whole point of a 33 on a 45 is that
        // it comes out high. Turning the stretcher off is what makes SetRate
        // sound like a turntable rather than a fast-forward button.
        "--no-audio-time-stretch",
#if defined(__ANDROID__) && defined(DEBUG_ENABLED)
        // Debug builds: full module/demux tracing to logcat (tag "VLC") — the
        // Android pipeline is young; keep failures diagnosable over adb. A
        // release build ran it too, for every player of a room, until 2026-12-30.
        "-vv",
#else
        "--quiet",
#endif
    };
    const std::string font = "--freetype-font=" + style.font;
    const std::string size = "--sub-text-scale=" + std::to_string(style.percent);
    const size_t without = args.size();
    if (style.serial > 0 && !s_no_text_renderer)
    {
        args.push_back(size.c_str());
        if (!style.font.empty())
        {
            args.push_back(font.c_str());
        }
    }
    m_vlc = libvlc_new(static_cast<int>(args.size()), args.data());
    if (!m_vlc && args.size() > without)
    {
        // An option nobody has is refused, and the font is the text renderer's: a Linux distribution
        // may have that plugin in a package of its own.
        m_vlc = libvlc_new(static_cast<int>(without), args.data());
        if (m_vlc)
        {
            s_no_text_renderer = true;
            UtilityFunctions::push_warning("[VlcPlayer] this libVLC has no text renderer (its freetype plugin): "
                                           "text subtitles will not show");
        }
    }
    if (!m_vlc)
    {
        UtilityFunctions::push_error("VlcPlayer: libvlc_new failed (check VLC_PLUGIN_PATH: ", String::utf8(plugins),
                                     ")");
    }
#ifndef __ANDROID__
    // Everything libVLC says, on stderr: which decoder it tried and why it gave that up. A
    // Quest's debug build has it in logcat (-vv above).
    else if (std::getenv("XENU_VLC_LOG") != nullptr)
    {
        libvlc_log_set(static_cast<libvlc_instance_t *>(m_vlc), log_to_stderr, nullptr);
    }
#endif
    m_instance_ready.store(true, std::memory_order_release);
}

void VlcPlayer::WarmUp()
{
    if (m_instance_ready.load(std::memory_order_acquire) || m_warm_thread.joinable())
    {
        return;
    }
#ifdef __ANDROID__
    // The JavaVM handoff has to run on the thread Godot called us on: it resolves
    // libvlc.so through the calling frame's classloader, and a worker thread has
    // no Java frame to inherit one from. Cheap, and it only happens once per
    // process; libvlc_new is the part worth moving.
    if (!ensure_android_jvm())
    {
        UtilityFunctions::push_error("VlcPlayer: libVLC JavaVM handoff failed; DVD playback unavailable");
        m_instance_ready.store(true, std::memory_order_release);
        return;
    }
#endif
    m_warm_thread = std::thread(
        [this]()
        {
            EnsureInstance();
            // Also on the failure paths above: a caller parked on IsReady() must not
            // be left parked by a libvlc_new that never worked.
            m_instance_ready.store(true, std::memory_order_release);
        });
}

bool VlcPlayer::IsReady() const
{
    return m_instance_ready.load(std::memory_order_acquire);
}

void VlcPlayer::ReleasePlayer()
{
    if (m_mp)
    {
        libvlc_media_player_stop(static_cast<libvlc_media_player_t *>(m_mp));
        libvlc_media_player_release(static_cast<libvlc_media_player_t *>(m_mp));
        m_mp = nullptr;
    }
    // Forget the old picture. Without this the previous media's dimensions
    // survive into the next Open(), so a stream that never decodes still
    // reports a plausible GetVideoSize() and reads as live -- which is
    // exactly how a caller distinguishes a working source from a dead one.
    // The player is released above, so no VLC thread can be writing here.
    {
        std::lock_guard<std::mutex> lock(m_mutex);
#ifdef __ANDROID__
        if (m_surface)
        {
            m_surface->Close();
            m_surface.reset();
        }
#endif
        m_width = 0;
        m_height = 0;
        m_frame_dirty = false;
        m_size_dirty = false;
        m_frame_count = 0;
        m_decoded_chroma = 0;
        m_shared.resize(0);
        m_decode.clear();
        m_yuv.reset();
    }
    {
        std::lock_guard<std::mutex> lock(m_audio_mutex);
        m_audio_head = 0;
        m_audio_tail = 0;
        m_audio_count = 0;
        m_frames_out = 0;
        m_anchor_index = 0;
        m_anchor_pts = 0;
        m_pts_anchored = false;
    }
}

// True when the string already carries a URI scheme -- "http://", "rtsp://",
// "udp://" and so on. Deliberately strict about the shape (RFC 3986 scheme:
// ALPHA *( ALPHA / DIGIT / "+" / "-" / "." )) so a Windows path never matches:
// "C:/x" has no "//", and a bare "//server/share" has no scheme before it.
static bool has_uri_scheme(const String &p)
{
    int sep = p.find("://");
    if (sep <= 0)
    {
        return false;
    }
    const String scheme = p.substr(0, sep);
    for (int i = 0; i < scheme.length(); ++i)
    {
        const char32_t c = scheme[i];
        const bool alpha = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z');
        const bool rest = (c >= '0' && c <= '9') || c == '+' || c == '-' || c == '.';
        if (i == 0 ? !alpha : !(alpha || rest))
        {
            return false;
        }
    }
    return true;
}

// The per-media options an IPTV playlist may set (M3uPlaylist's ALLOWED_VLC_OPTIONS;
// checked here again because this is where they reach libVLC), and input-repeat, which
// an arcade cabinet's attract video loops with (ArcadeAttract).
static const char *const kAllowedMediaOptions[] = {
    "http-user-agent", "http-referrer", "http-referer", "network-caching", "adaptive-logic", "input-repeat",
};

void VlcPlayer::SetMediaOptions(const PackedStringArray &options)
{
    m_next_media_options.clear();
    for (int64_t i = 0; i < options.size(); ++i)
    {
        String opt = options[i].strip_edges();
        if (opt.begins_with(":"))
        {
            opt = opt.substr(1);
        }
        const int64_t eq = opt.find("=");
        const String name = (eq >= 0 ? opt.substr(0, eq) : opt).strip_edges().to_lower();
        bool allowed = false;
        for (const char *ok : kAllowedMediaOptions)
        {
            allowed = allowed || name == String(ok);
        }
        if (!allowed)
        {
            UtilityFunctions::push_warning("VlcPlayer: refused media option '", name, "'");
            continue;
        }
        // A value with a newline could smuggle a second option past the check.
        if (opt.contains("\n") || opt.contains("\r"))
        {
            UtilityFunctions::push_warning("VlcPlayer: refused media option '", name, "' (line break)");
            continue;
        }
        m_next_media_options.push_back(std::string(":") + opt.utf8().get_data());
    }
}

void VlcPlayer::SetHardwareDecoding(bool enabled)
{
    m_hardware_decoding = enabled;
}

bool VlcPlayer::GetHardwareDecoding() const
{
    return m_hardware_decoding;
}

void VlcPlayer::SetGpuConversion(bool enabled)
{
    m_gpu_conversion = enabled;
}

void VlcPlayer::SetDirectRendering(bool enabled)
{
    m_direct_rendering = enabled;
}

bool VlcPlayer::GetDirectRendering() const
{
    return m_direct_rendering;
}

bool VlcPlayer::GetGpuConversion() const
{
    return m_gpu_conversion;
}

bool VlcPlayer::Open(const String &path, bool is_dvd)
{
    // Taken now, so a failed Open() does not leave them waiting for the next one.
    std::vector<std::string> media_options;
    media_options.swap(m_next_media_options);

    ReleasePlayer();
    EnsureInstance(true);
    if (!m_vlc)
    {
        return false;
    }
    m_use_gpu = m_gpu_conversion && YuvToRgba::Prepare();

    libvlc_instance_t *inst = static_cast<libvlc_instance_t *>(m_vlc);
    String p = path.replace("\\", "/");
    // A URL is already an MRL -- pass it through untouched. Rewriting it the way
    // a path is rewritten below would yield "file:///http://host/..." and Open
    // nothing. is_dvd is ignored here: a scheme names its own access module.
    const bool is_url = has_uri_scheme(p);
    String mrl;
    if (is_url)
    {
        mrl = p;
    }
    else
    {
        // Build an MRL. dvd:// for a DVD image (VIDEO_TS folder / .iso, dvdnav menus);
        // file:// for a plain media file (more robust on Windows than new_path).
        // Unix-style absolute paths already start with '/': adding another slash
        // makes VLC parse `//sdcard/...` as an authority and fail to stat it.
        if (!p.begins_with("/"))
        {
            p = String("/") + p;
        }
        mrl = (is_dvd ? String("dvd://") : String("file://")) + p;
    }
    libvlc_media_t *media = libvlc_media_new_location(inst, mrl.utf8().get_data());
    if (!media)
    {
        const char *err = libvlc_errmsg();
        UtilityFunctions::push_error("VlcPlayer: could not create media for ", mrl, ": ",
                                     err ? String::utf8(err) : String("(no libvlc error)"));
        return false;
    }

    if (is_url)
    {
        // A live stream has no seekable start to buffer against, so give the
        // demuxer a jitter cushion before it starts handing over pictures.
        // Broadcast MPEG-TS off an HDHomeRun arrives in bursts; the default
        // (300 ms) underruns on the first GOP.
        libvlc_media_add_option(media, ":network-caching=1500");
    }
#ifdef __ANDROID__
    std::shared_ptr<SurfaceVideo> surface;
    if (m_hardware_decoding && (is_url || !is_dvd))
    {
        // libVLC never picks MediaCodec unasked: its modules have priority 0. "all" after them
        // is the software decoder, for what the headset has no decoder for (MPEG-2, so a DVD
        // image is not even asked about) or refuses.
        libvlc_media_add_option(media, ":codec=mediacodec_ndk,mediacodec_jni,all");
        if (m_direct_rendering)
        {
            surface = SurfaceVideo::Open();
        }
        if (!surface)
        {
            libvlc_media_add_option(media, ":no-mediacodec-dr"); // its pictures come to CbLock
        }
    }
#endif
#ifdef XENU_CARD_DECODER
    // XENU_VLC_HW: d3d11va, dxva2 (Windows), vaapi_drm (Linux, on an NVIDIA card too) or none, to try one.
    const char *only = std::getenv("XENU_VLC_HW");
#ifdef _WIN32
    const char *decoder = "any";
    const bool card = true;
#else
    // By name: "any" passes over it, and the other VA-API module needs a window of libVLC's own.
    const char *decoder = "vaapi_drm";
    const bool card = only || (m_hardware_decoding && m_use_gpu && VaapiCard::Available());
#endif
    if (m_hardware_decoding && m_use_gpu && card && CardSubtitles::Load(m_plugin_path))
    {
        // libvlc_video_set_callbacks below turns the graphics card's decoder off for its player; the media's
        // own option wins. Software for what the card has no decoder for.
        libvlc_media_add_option(media, (std::string(":avcodec-hw=") + (only ? only : decoder)).c_str());
    }
#endif
    // After the default, so a playlist's own network-caching wins.
    for (const std::string &opt : media_options)
    {
        libvlc_media_add_option(media, opt.c_str());
    }

    libvlc_media_player_t *mp = libvlc_media_player_new_from_media(media);
    libvlc_media_release(media);
    if (!mp)
    {
#ifdef __ANDROID__
        if (surface)
        {
            surface->Close();
        }
#endif
        return false;
    }
    m_mp = mp;

    libvlc_video_set_callbacks(mp, CbLock, CbUnlock, CbDisplay, this);
    libvlc_video_set_format_callbacks(mp, CbFormat, CbCleanup);
#ifdef __ANDROID__
    if (surface)
    {
        libvlc_media_player_set_android_windows(
            mp, surface->VideoWindow(), surface->SubtitleWindow(),
            [](void *self, int left, int top, int right, int bottom)
            { static_cast<SurfaceVideo *>(self)->SubtitleRegion(left, top, right, bottom); }, surface.get());
        std::lock_guard<std::mutex> lock(m_mutex);
        m_surface = surface;
    }
#endif

    // Route audio to Godot: decode to interleaved S16 stereo at the mix rate into our ring
    // buffer; the owner drains it into an AudioStreamGenerator on a 3D player.
    libvlc_audio_set_format(mp, "S16N", m_audio_rate, m_audio_channels);
    libvlc_audio_set_callbacks(mp, CbAudioPlay, nullptr, nullptr, CbAudioFlush, nullptr, this);

    // Open() builds a NEW media player, which starts at 1.0 whatever the last one
    // was doing. A deck that set its speed before loading would otherwise have the
    // setting silently forgotten by the load.
    if (m_rate != 1.0f)
    {
        libvlc_media_player_set_rate(mp, m_rate);
    }

    AttachEvents();
    return true;
}

void VlcPlayer::AttachEvents()
{
    if (!m_mp)
    {
        return;
    }
    libvlc_event_manager_t *em = libvlc_media_player_event_manager(static_cast<libvlc_media_player_t *>(m_mp));
    // CbEvent uses a VLC-free signature in the header; the pointer types are
    // ABI-compatible, so cast to libvlc_callback_t at the attach site.
    const libvlc_callback_t cb = reinterpret_cast<libvlc_callback_t>(&VlcPlayer::CbEvent);
    // EndReached alone is enough for a file, which either opens or does not.
    // A network stream fails long after Open() returned true -- an unreachable
    // host, a channel with no free tuner -- so the caller needs to hear about
    // the states too, or a dead stream is indistinguishable from a slow one.
    static const libvlc_event_e k_events[] = {
        libvlc_MediaPlayerEndReached, libvlc_MediaPlayerEncounteredError, libvlc_MediaPlayerBuffering,
        libvlc_MediaPlayerPlaying,    libvlc_MediaPlayerStopped,
    };
    for (libvlc_event_e ev : k_events)
    {
        libvlc_event_attach(em, ev, cb, this);
    }
}

// ── transport ────────────────────────────────────────────────────────────────

void VlcPlayer::Play()
{
    if (m_mp)
    {
        libvlc_media_player_play(static_cast<libvlc_media_player_t *>(m_mp));
    }
}

void VlcPlayer::Pause()
{
    if (m_mp)
    {
        libvlc_media_player_set_pause(static_cast<libvlc_media_player_t *>(m_mp), 1);
    }
}

void VlcPlayer::Stop()
{
    if (m_mp)
    {
        libvlc_media_player_stop(static_cast<libvlc_media_player_t *>(m_mp));
    }
}

void VlcPlayer::SetPaused(bool paused)
{
    if (m_mp)
    {
        libvlc_media_player_set_pause(static_cast<libvlc_media_player_t *>(m_mp), paused ? 1 : 0);
    }
}

bool VlcPlayer::IsPlaying() const
{
    return m_mp && libvlc_media_player_is_playing(static_cast<libvlc_media_player_t *>(m_mp));
}

// A FourCC as its four characters (VLC stores them little-endian: 'h264').
static String fourcc_text(uint32_t c)
{
    char s[5] = {static_cast<char>(c & 0xff), static_cast<char>((c >> 8) & 0xff), static_cast<char>((c >> 16) & 0xff),
                 static_cast<char>((c >> 24) & 0xff), 0};
    for (int i = 0; i < 4; ++i)
    {
        if (s[i] < 32 || s[i] > 126)
        {
            s[i] = '?';
        }
    }
    return String(s).strip_edges();
}

// ── video frame handoff ──────────────────────────────────────────────────────

void VlcPlayer::UpdateFrame()
{
    std::lock_guard<std::mutex> lock(m_mutex);
#ifdef __ANDROID__
    if (m_surface && m_surface->Update())
    {
        const unsigned width = static_cast<unsigned>(m_surface->Width());
        const unsigned height = static_cast<unsigned>(m_surface->Height());
        if (width != m_width || height != m_height)
        {
            m_width = width;
            m_height = height;
            m_decoded_chroma = kDrawnByDecoder;
            UtilityFunctions::print("[VlcPlayer] picture ", m_width, "x", m_height, ", drawn by the headset's decoder");
        }
        m_texture = m_surface->Texture();
        return;
    }
#endif
    const bool resized = m_size_dirty && m_width > 0 && m_height > 0;
    if (resized)
    {
        // NV12 on a Quest and DX11 or DXA9 on Windows (DX10, DXA0: 10 bits), VAOP on Linux are the hardware's decoder,
        // I420 the software one.
        UtilityFunctions::print("[VlcPlayer] picture ", m_width, "x", m_height, ", decoded as ",
                                fourcc_text(m_decoded_chroma), m_hardware_decoding ? "" : " (hardware decoding off)",
                                ", converted on the ", m_yuv ? "GPU" : "CPU");
        m_size_dirty = false;
    }
    if (m_yuv)
    {
        m_yuv->Update();
        // Not before it holds a picture: until then the last media's stays.
        const Ref<Texture2D> converted = m_yuv->Texture();
        if (converted.is_valid())
        {
            m_texture = converted;
        }
        return;
    }
    if (resized)
    {
        // With the first picture when it is here already: an empty one is a dark frame.
        const bool filled = m_frame_dirty && m_shared.size() == (int64_t)m_width * m_height * 4;
        m_image = filled ? Image::create_from_data(m_width, m_height, false, Image::FORMAT_RGBA8, m_shared)
                         : Image::create_empty(m_width, m_height, false, Image::FORMAT_RGBA8);
        m_image_texture = ImageTexture::create_from_image(m_image);
        m_texture = m_image_texture;
        m_frame_dirty = false;
        return;
    }
    if (!m_frame_dirty || m_image_texture.is_null() || m_image.is_null())
    {
        return;
    }
    m_image->set_data(m_width, m_height, false, Image::FORMAT_RGBA8, m_shared);
    m_image_texture->update(m_image);
    m_frame_dirty = false;
}

Ref<Texture2D> VlcPlayer::GetTexture() const
{
    return m_texture;
}

Vector2i VlcPlayer::GetVideoSize() const
{
    return Vector2i((int)m_width, (int)m_height);
}

/// Moves with what get_texture() shows, for an owner that draws only then: get_frame_count() is ahead of it on a
/// Quest, by the frame or two a picture waits for the GPU.
int64_t VlcPlayer::GetShownCount() const
{
#ifdef __ANDROID__
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        if (m_surface)
        {
            return m_frame_count + m_surface->ShownSerial();
        }
    }
#endif
    return GetFrameCount();
}

int64_t VlcPlayer::GetFrameCount() const
{
    std::lock_guard<std::mutex> lock(m_mutex);
#ifdef __ANDROID__
    if (m_surface)
    {
        return m_frame_count + m_surface->Pictures();
    }
#endif
    return m_frame_count;
}

// The size libVLC offers is the decoder's buffer, padding and all (1920x1090 for a 1080p file).
// Asked for as it is, libVLC stretches the picture over the padding; the media knows its true size.
// (A broadcast's .ts does not say it this early, and stays stretched by those ten lines.)
static void drop_padding(libvlc_media_player_t *mp, unsigned &width, unsigned &height)
{
    constexpr unsigned kMostPadding = 128;
    unsigned w = 0;
    unsigned h = 0;
    if (libvlc_video_get_size(mp, 0, &w, &h) != 0)
    {
        return;
    }
    if (w > width || h > height)
    {
        std::swap(w, h); // a phone's video: the media's size is from before it was turned
    }
    if (w > 0 && h > 0 && w <= width && h <= height && width - w < kMostPadding && height - h < kMostPadding)
    {
        width = w;
        height = h;
    }
}

// A PC graphics card's decoder (Windows: DX.., DXA.; Linux: VA-API's VAO.): its picture is in video memory, and libVLC
// copies it out for us.
static bool from_graphics_card(uint32_t decoded)
{
    const std::string chroma(reinterpret_cast<const char *>(&decoded), 4);
    return chroma == "DX11" || chroma == "DX10" || chroma == "DXA9" || chroma == "DXA0" || chroma == "VAOP" ||
           chroma == "VAO0";
}

// What to ask libVLC for so the GPU can do the rest, given what the decoder has. False for a
// format that is not 4:2:0 (screen captures, 4:4:4), which would lose color on the way.
static bool planes_for_gpu(char *chroma, YuvToRgba::Format &format)
{
    const auto offered = [chroma](std::initializer_list<const char *> any)
    { return std::any_of(any.begin(), any.end(), [chroma](const char *c) { return std::memcmp(chroma, c, 4) == 0; }); };
    // DXA9 and DX11: a graphics card's picture, still in video memory.
    if (offered({"NV12", "DXA9", "DX11"}))
    {
        std::memcpy(chroma, "NV12", 4);
        return true;
    }
    if (offered({"P010"}))
    {
        format.wide_white = 255 << 8;
        return true;
    }
    format.three_planes = true;
    // A card's of 10 bits: not P010, which libVLC cannot draw a subtitle on.
    if (offered({"DXA0", "DX10"}))
    {
        std::memcpy(chroma, "I0AL", 4);
        format.wide_white = 255 << 2;
        return true;
    }
    if (offered({"J420"}))
    {
        format.full_range = true;
        return true;
    }
    // VAOP: a Linux card's, which libVLC copies out as this and nothing else.
    if (offered({"I420", "IYUV", "YV12", "VAOP"}))
    {
        std::memcpy(chroma, "I420", 4);
        return true;
    }
    // 9, 10 and 12 bits a sample, the lower ones of two bytes: as they are.
    const std::pair<const char *, unsigned> wide[] = {{"I09L", 9}, {"I0AL", 10}, {"I0CL", 12}};
    for (const auto &[name, bits] : wide)
    {
        if (offered({name}))
        {
            format.wide_white = 255u << (bits - 8);
            return true;
        }
    }
    return false;
}

// Whether a video track of what is open is one that `is` says yes to.
template <typename Predicate> static bool any_video_track(libvlc_media_player_t *mp, Predicate is)
{
    libvlc_media_t *media = libvlc_media_player_get_media(mp);
    if (!media)
    {
        return false;
    }
    libvlc_media_track_t **tracks = nullptr;
    const unsigned count = libvlc_media_tracks_get(media, &tracks);
    bool found = false;
    for (unsigned i = 0; i < count; ++i)
    {
        found |= tracks[i]->i_type == libvlc_track_video && is(*tracks[i]);
    }
    libvlc_media_tracks_release(tracks, count);
    libvlc_media_release(media);
    return found;
}

// A phone's video, which libVLC turns upright on its way to us.
static bool is_turned(libvlc_media_player_t *mp)
{
    return any_video_track(mp, [](const libvlc_media_track_t &track)
                           { return track.video->i_orientation != libvlc_video_orient_top_left; });
}

// AV1 of 10 bits: libVLC 3 has the card decode it into surfaces of 8. One decoder id stands for both depths, and its
// D3D11 module asks for P010 by the id (HEVC and VP9 have one of their own), its DXVA2 module by nothing at all.
// Colored blocks came of it on an AMD card and an NVIDIA one, and on the latter no picture at all.
//
// Linux, any video of 10 bits (VAO0): where the driver cannot map a decoded picture (NVIDIA's), libVLC 3 copies it
// through an image of the first format the driver lists, NV12 or P010, without asking which it is. NVIDIA lists NV12:
// 10 bits through a buffer of 8, garbage.
static bool is_broken_on_card(libvlc_media_player_t *mp, uint32_t decoded)
{
    if (std::memcmp(&decoded, "VAO0", 4) == 0)
    {
        return true;
    }
    return (std::memcmp(&decoded, "DX10", 4) == 0 || std::memcmp(&decoded, "DXA0", 4) == 0) &&
           any_video_track(mp, [](const libvlc_media_track_t &track)
                           { return std::memcmp(&track.i_codec, "av01", 4) == 0; });
}

unsigned VlcPlayer::CbFormat(void **opaque, char *chroma, unsigned *width, unsigned *height, unsigned *pitches,
                             unsigned *lines)
{
    VlcPlayer *self = static_cast<VlcPlayer *>(*opaque);
    libvlc_media_player_t *mp = static_cast<libvlc_media_player_t *>(self->m_mp);
    const unsigned stored_width = *width;
    const unsigned stored_height = *height;
    drop_padding(mp, *width, *height);
    const unsigned w = *width;
    const unsigned h = *height;
    uint32_t decoded = 0;
    std::memcpy(&decoded, chroma, 4);

    const bool to_gpu = self->m_use_gpu && YuvToRgba::Ready();
    const bool from_card = from_graphics_card(decoded);
    if (from_card && !(to_gpu && IsHighDefinition(w, h)))
    {
        // No: libVLC asks again with what it has next, its software decoder last. A small video costs the CPU
        // no less with the card's decoder (the copy out of video memory) and has the card draw twice the power
        // (docs/dev/performance.md, "Videos on a PC's graphics card"); this is the first we hear of the size.
        return 0;
    }
    if (from_card && is_broken_on_card(mp, decoded))
    {
        return 0;
    }

    std::shared_ptr<YuvToRgba> yuv;
    YuvToRgba::Format format;
    format.width = w;
    format.height = h;
    if (from_card && !is_turned(mp))
    {
        // As it is, padding and all: the copy out of video memory stretches nothing, and the shader leaves the
        // padding out. Without it libVLC would copy every picture once more.
        *width = stored_width;
        *height = stored_height;
    }
    format.stored_width = *width;
    format.stored_height = *height;
    if (to_gpu && planes_for_gpu(chroma, format))
    {
        yuv = std::make_shared<YuvToRgba>(format);
        for (int i = 0; i < yuv->PlaneCount(); ++i)
        {
            pitches[i] = yuv->PlanePitch(i);
            lines[i] = yuv->PlaneLines(i);
        }
    }
    else
    {
        std::memcpy(chroma, "RGBA", 4);
        *pitches = w * 4;
        *lines = h;
    }
#ifdef XENU_CARD_DECODER
    self->m_card_picture = {};
    if (from_card && yuv)
    {
        CardPicture &card = self->m_card_picture;
        std::memcpy(card.chroma, chroma, 4);
        card.width = *width;
        card.height = *height;
        std::copy_n(pitches, yuv->PlaneCount(), card.pitches.begin());
        std::copy_n(lines, yuv->PlaneCount(), card.lines.begin());
    }
#endif
    {
        std::lock_guard<std::mutex> lock(self->m_mutex);
        self->m_width = w;
        self->m_height = h;
        self->m_decoded_chroma = decoded;
        self->m_yuv = yuv;
        self->m_decode.assign(yuv ? 0 : (size_t)w * h * 4, 0);
        self->m_shared.resize(yuv ? 0 : (int64_t)w * h * 4);
        self->m_size_dirty = true;
        self->m_frame_dirty = false;
    }
    return 1;
}

void VlcPlayer::CbCleanup(void *opaque)
{
    VlcPlayer *self = static_cast<VlcPlayer *>(opaque);
#ifdef XENU_CARD_DECODER
    CardSubtitles::Forget(self);
#endif
    std::lock_guard<std::mutex> lock(self->m_mutex);
    self->m_decode.clear();
}

void *VlcPlayer::CbLock(void *opaque, void **planes)
{
    VlcPlayer *self = static_cast<VlcPlayer *>(opaque);
    if (self->m_yuv)
    {
        self->m_yuv->Lock(planes);
        return nullptr;
    }
    planes[0] = self->m_decode.empty() ? nullptr : self->m_decode.data();
    return nullptr;
}

void VlcPlayer::CbUnlock(void *opaque, void *picture, void *const *planes)
{
    (void)picture;
#ifdef XENU_CARD_DECODER
    VlcPlayer *self = static_cast<VlcPlayer *>(opaque);
    const CardPicture &card = self->m_card_picture;
    if (card.width > 0)
    {
        CardSubtitles::Draw(self, card.chroma, card.width, card.height, planes, card.pitches.data(), card.lines.data());
    }
#else
    (void)opaque;
    (void)planes;
#endif
}

void VlcPlayer::CbDisplay(void *opaque, void *picture)
{
    (void)picture;
    VlcPlayer *self = static_cast<VlcPlayer *>(opaque);
    std::lock_guard<std::mutex> lock(self->m_mutex);
    if (self->m_yuv)
    {
        self->m_yuv->Publish();
        ++self->m_frame_count;
        return;
    }
    if (!self->m_decode.empty() && (size_t)self->m_shared.size() == self->m_decode.size())
    {
        std::memcpy(self->m_shared.ptrw(), self->m_decode.data(), self->m_decode.size());
        self->m_frame_dirty = true;
        ++self->m_frame_count;
    }
}

void VlcPlayer::CbEvent(const void *event, void *data)
{
    const libvlc_event_t *ev = static_cast<const libvlc_event_t *>(event);
    VlcPlayer *self = static_cast<VlcPlayer *>(data);
    // Runs on a libVLC thread: never touch Godot objects here, only defer. Of one that is
    // shut down nobody is listening, and an abandoned one may outlast the engine.
    if (self->m_shutdown_started)
    {
        return;
    }
    switch (ev->type)
    {
    case libvlc_MediaPlayerEndReached:
        self->call_deferred("emit_signal", "finished");
        break;
    case libvlc_MediaPlayerEncounteredError:
        self->call_deferred("emit_signal", "error");
        break;
    case libvlc_MediaPlayerBuffering:
        self->call_deferred("emit_signal", "buffering", ev->u.media_player_buffering.new_cache);
        break;
    case libvlc_MediaPlayerPlaying:
        self->call_deferred("emit_signal", "playing");
        break;
    case libvlc_MediaPlayerStopped:
        self->call_deferred("emit_signal", "stopped");
        break;
    default:
        break;
    }
}

// ── DVD navigation / chapters / titles ───────────────────────────────────────

void VlcPlayer::Navigate(int mode)
{
    if (m_mp)
    {
        libvlc_media_player_navigate(static_cast<libvlc_media_player_t *>(m_mp), (unsigned)mode);
    }
}

void VlcPlayer::MenuUp()
{
    Navigate(libvlc_navigate_up);
}
void VlcPlayer::MenuDown()
{
    Navigate(libvlc_navigate_down);
}
void VlcPlayer::MenuLeft()
{
    Navigate(libvlc_navigate_left);
}
void VlcPlayer::MenuRight()
{
    Navigate(libvlc_navigate_right);
}
void VlcPlayer::MenuActivate()
{
    Navigate(libvlc_navigate_activate);
}
void VlcPlayer::MenuPopup()
{
    Navigate(libvlc_navigate_popup);
}

void VlcPlayer::GoToMenu()
{
    if (!m_mp)
    {
        return;
    }
    libvlc_media_player_t *mp = static_cast<libvlc_media_player_t *>(m_mp);
    // Find the first title flagged as a menu and jump to it — that returns the
    // dvdnav VM to the disc menu from anywhere in playback. (Navigate(popup)
    // only requests a popup overlay, which most discs ignore mid-title.)
    libvlc_title_description_t **titles = nullptr;
    int n = libvlc_media_player_get_full_title_descriptions(mp, &titles);
    int menu_title = -1;
    if (n > 0 && titles)
    {
        for (int i = 0; i < n; ++i)
        {
            if (titles[i] && (titles[i]->i_flags & libvlc_title_menu))
            {
                menu_title = i;
                break;
            }
        }
        libvlc_title_descriptions_release(titles, n);
    }
    if (menu_title >= 0)
    {
        libvlc_media_player_set_title(mp, menu_title);
    }
    else
    {
        libvlc_media_player_navigate(mp, libvlc_navigate_popup); // fallback
    }
}

void VlcPlayer::NextChapter()
{
    if (m_mp)
    {
        libvlc_media_player_next_chapter(static_cast<libvlc_media_player_t *>(m_mp));
    }
}

void VlcPlayer::PrevChapter()
{
    if (m_mp)
    {
        libvlc_media_player_previous_chapter(static_cast<libvlc_media_player_t *>(m_mp));
    }
}

void VlcPlayer::SetChapter(int chapter)
{
    if (m_mp)
    {
        libvlc_media_player_set_chapter(static_cast<libvlc_media_player_t *>(m_mp), chapter);
    }
}

int VlcPlayer::GetChapter() const
{
    return m_mp ? libvlc_media_player_get_chapter(static_cast<libvlc_media_player_t *>(m_mp)) : -1;
}

int VlcPlayer::GetChapterCount() const
{
    return m_mp ? libvlc_media_player_get_chapter_count(static_cast<libvlc_media_player_t *>(m_mp)) : 0;
}

void VlcPlayer::SetTitle(int title)
{
    if (m_mp)
    {
        libvlc_media_player_set_title(static_cast<libvlc_media_player_t *>(m_mp), title);
    }
}

int VlcPlayer::GetTitle() const
{
    return m_mp ? libvlc_media_player_get_title(static_cast<libvlc_media_player_t *>(m_mp)) : -1;
}

int VlcPlayer::GetTitleCount() const
{
    return m_mp ? libvlc_media_player_get_title_count(static_cast<libvlc_media_player_t *>(m_mp)) : 0;
}

bool VlcPlayer::IsInMenu() const
{
    if (!m_mp)
    {
        return false;
    }
    libvlc_media_player_t *mp = static_cast<libvlc_media_player_t *>(m_mp);
    int title = libvlc_media_player_get_title(mp);
    if (title < 0)
    {
        return false;
    }
    libvlc_title_description_t **titles = nullptr;
    int n = libvlc_media_player_get_full_title_descriptions(mp, &titles);
    bool menu = false;
    if (n > 0 && titles)
    {
        if (title < n && titles[title])
        {
            menu = (titles[title]->i_flags & libvlc_title_menu) != 0;
        }
        libvlc_title_descriptions_release(titles, n);
    }
    return menu;
}

// ── position / audio ─────────────────────────────────────────────────────────

double VlcPlayer::GetPosition() const
{
    return m_mp ? libvlc_media_player_get_position(static_cast<libvlc_media_player_t *>(m_mp)) : 0.0;
}

void VlcPlayer::SetPosition(double pos)
{
    if (m_mp)
    {
        libvlc_media_player_set_position(static_cast<libvlc_media_player_t *>(m_mp), (float)pos);
    }
}

int64_t VlcPlayer::GetLength() const
{
    return m_mp ? libvlc_media_player_get_length(static_cast<libvlc_media_player_t *>(m_mp)) : 0;
}

int64_t VlcPlayer::ProbeLengthMs(const String &path, int timeout_ms)
{
    EnsureInstance();
    // Kept: this may be a worker, and an Open() meanwhile may build another.
    std::unique_ptr<libvlc_instance_t, decltype(&libvlc_release)> instance(nullptr, &libvlc_release);
    {
        std::lock_guard<std::mutex> lock(m_instance_mutex);
        if (m_vlc)
        {
            libvlc_retain(static_cast<libvlc_instance_t *>(m_vlc));
            instance.reset(static_cast<libvlc_instance_t *>(m_vlc));
        }
    }
    if (!instance)
    {
        return -1;
    }
    String p = path.replace("\\", "/");
    if (has_uri_scheme(p))
    {
        return -1;
    }
    if (!p.begins_with("/"))
    {
        p = String("/") + p;
    }
    const String mrl = String("file://") + p;
    libvlc_media_t *media = libvlc_media_new_location(instance.get(), mrl.utf8().get_data());
    if (!media)
    {
        return -1;
    }
    const int budget = timeout_ms > 0 ? timeout_ms : 3000;
    if (libvlc_media_parse_with_options(media, libvlc_media_parse_local, budget) != 0)
    {
        libvlc_media_release(media);
        return -1;
    }
    // The preparser runs on libVLC's own thread; its status leaves 0 when it is done, failed, skipped or timed out.
    const auto until = std::chrono::steady_clock::now() + std::chrono::milliseconds(budget + 250);
    libvlc_media_parsed_status_t status = static_cast<libvlc_media_parsed_status_t>(0);
    while ((status = libvlc_media_get_parsed_status(media)) == static_cast<libvlc_media_parsed_status_t>(0) &&
           std::chrono::steady_clock::now() < until)
    {
        std::this_thread::sleep_for(std::chrono::milliseconds(2));
    }
    int64_t ms = -1;
    if (status == libvlc_media_parsed_status_done)
    {
        ms = libvlc_media_get_duration(media);
    }
    else
    {
        libvlc_media_parse_stop(media);
    }
    libvlc_media_release(media);
    return ms > 0 ? ms : -1;
}

int64_t VlcPlayer::GetTime() const
{
    return m_mp ? libvlc_media_player_get_time(static_cast<libvlc_media_player_t *>(m_mp)) : 0;
}

void VlcPlayer::SetVolume(int volume)
{
    if (m_mp)
    {
        libvlc_audio_set_volume(static_cast<libvlc_media_player_t *>(m_mp), volume);
    }
}

/// Playback rate, 1.0 being the media's own speed. Remembered rather than only
/// pushed, because Open() replaces the media player (see there).
///
/// libVLC refuses a rate a demux cannot serve and reports it; the stored value is
/// still what a later Open() re-applies, so a refusal does not leave the object
/// disagreeing with the player about what it asked for.
void VlcPlayer::SetRate(float rate)
{
    if (rate <= 0.0f)
    {
        return;
    }
    m_rate = rate;
    if (m_mp)
    {
        libvlc_media_player_set_rate(static_cast<libvlc_media_player_t *>(m_mp), rate);
    }
}

/// What the PLAYER reports, not what was asked for -- the two differ when a demux
/// will not do the rate.
float VlcPlayer::GetRate() const
{
    if (!m_mp)
    {
        return m_rate;
    }
    return libvlc_media_player_get_rate(static_cast<libvlc_media_player_t *>(m_mp));
}

// ── Godot-routed audio ───────────────────────────────────────────────────────

int VlcPlayer::GetAudioRate() const
{
    return m_audio_rate;
}
int VlcPlayer::GetAudioChannels() const
{
    return m_audio_channels;
}

// Depth the ring is capped at when a source stamps no usable Play dates. Purely
// a ratchet Stop: with no timestamps there is nothing to align against.
static constexpr int kFallbackLeadMs = 80;

void VlcPlayer::CbAudioPlay(void *data, const void *samples, unsigned count, int64_t pts)
{
    VlcPlayer *self = static_cast<VlcPlayer *>(data);
    const int16_t *pcm = static_cast<const int16_t *>(samples);
    const int ch = self->m_audio_channels;
    size_t n = (size_t)count * (size_t)ch; // total int16 samples
    std::lock_guard<std::mutex> lock(self->m_audio_mutex);
    size_t cap = self->m_audio_ring.size();
    if (cap == 0)
    {
        return;
    }

    // pts is when these samples should be heard, on the clock the video output
    // schedules pictures against. Anchor it to the frame index the block starts
    // at -- everything already queued -- so ReadAudio can recover the Play date
    // of whichever sample reaches the head later. Re-anchoring on every block
    // means a seek or a discontinuity is corrected by the next one and no
    // rounding accumulates.
    if (pts > 0)
    {
        self->m_anchor_index = self->m_frames_out + (int64_t)(self->m_audio_count / (size_t)ch);
        self->m_anchor_pts = pts;
        self->m_pts_anchored = true;
    }

    size_t overwritten = 0;
    for (size_t i = 0; i < n; i++)
    {
        self->m_audio_ring[self->m_audio_tail] = pcm[i];
        self->m_audio_tail = (self->m_audio_tail + 1) % cap;
        if (self->m_audio_count < cap)
        {
            self->m_audio_count++;
        }
        else
        {
            self->m_audio_head = (self->m_audio_head + 1) % cap; // overwrite oldest
            overwritten++;
        }
    }
    self->m_frames_out += (int64_t)(overwritten / (size_t)ch);
}

void VlcPlayer::CbAudioFlush(void *data, int64_t pts)
{
    (void)pts;
    VlcPlayer *self = static_cast<VlcPlayer *>(data);
    std::lock_guard<std::mutex> lock(self->m_audio_mutex);
    self->m_audio_head = 0;
    self->m_audio_tail = 0;
    self->m_audio_count = 0;
    // A seek or track change restarts the stream somewhere else on the clock, so
    // the anchor no longer describes anything. The next block re-establishes it.
    self->m_pts_anchored = false;
}

int VlcPlayer::GetAudioBacklogMs() const
{
    std::lock_guard<std::mutex> lock(m_audio_mutex);
    if (m_audio_channels < 1 || m_audio_rate < 1)
    {
        return 0;
    }
    return (int)((m_audio_count / (size_t)m_audio_channels) * 1000 / (size_t)m_audio_rate);
}

int VlcPlayer::GetAudioLeadMs() const
{
    std::lock_guard<std::mutex> lock(m_audio_mutex);
    if (!m_pts_anchored || m_audio_rate < 1)
    {
        return 0;
    }
    const int64_t head_pts = m_anchor_pts - (m_anchor_index - m_frames_out) * 1000000 / m_audio_rate;
    return (int)((head_pts - libvlc_clock()) / 1000);
}

int VlcPlayer::GetAudioLeadTargetMs() const
{
    std::lock_guard<std::mutex> lock(m_audio_mutex);
    return m_audio_lead_ms;
}

void VlcPlayer::SetAudioLeadMs(int ms)
{
    std::lock_guard<std::mutex> lock(m_audio_mutex);
    m_audio_lead_ms = std::clamp(ms, -500, 1000);
}

PackedVector2Array VlcPlayer::ReadAudio(int max_frames)
{
    PackedVector2Array out;
    int ch = m_audio_channels;
    if (ch < 1 || max_frames <= 0)
    {
        return out;
    }
    std::lock_guard<std::mutex> lock(m_audio_mutex);
    size_t cap = m_audio_ring.size();
    if (cap == 0)
    {
        return out;
    }
    int frames_avail = (int)(m_audio_count / (size_t)ch);

    // Serve each sample at its Play date, not at some chosen queue depth.
    //
    // libVLC stamps every block with the time it should be heard and schedules
    // pictures against that same clock, so a picture arriving at CbDisplay and
    // the sample belonging with it carry the same instant and can be compared
    // directly. What libVLC does not do is pace the audio. Routed through
    // callbacks there is no output module to push back, so the decoder runs as
    // far ahead as it is allowed -- measured at two seconds for a file and about
    // half a second for a disc -- and delivers that run-ahead in bursts. The
    // ring is therefore storage for the run-ahead, not a latency to be
    // minimised, and sync is a question of where in it we read from.
    //
    // Which is why no fixed depth can be right. Hold the ring at some number of
    // milliseconds and the sound comes out (run-ahead - depth) early: a setting
    // that suits a disc is over a second wrong on a plain file, and both are
    // wrong again after any hitch that moves the run-ahead. Steer the lead
    // instead -- keep the next sample's Play date a constant interval ahead of
    // now, discarding when we have slipped behind it and waiting when we are in
    // front of it. The media's own buffering then cancels out of the answer.
    //
    // That interval is the one quantity that genuinely belongs to us: how much
    // sooner a sample must leave here than its picture leaves CbDisplay, to pay
    // for the queue and device latency after us against the upload and
    // compositor latency after the picture. Tens of milliseconds, a property of
    // this application rather than of the media, and what SetAudioLeadMs is
    // for.
    const int64_t lead_target = (int64_t)m_audio_lead_ms * 1000;
    const int64_t slack = 20000; // 20 ms, far inside anything perceptible

    auto discard = [&](int n)
    {
        n = std::min(n, frames_avail);
        if (n <= 0)
        {
            return;
        }
        m_audio_head = (m_audio_head + (size_t)n * (size_t)ch) % cap;
        m_audio_count -= (size_t)n * (size_t)ch;
        m_frames_out += n;
        frames_avail -= n;
    };

    if (m_pts_anchored)
    {
        const int64_t head_pts = m_anchor_pts - (m_anchor_index - m_frames_out) * 1000000 / m_audio_rate;
        const int64_t lead = head_pts - libvlc_clock();
        if (lead > lead_target + slack)
        {
            return out; // ahead of the picture: let the clock come to us
        }
        if (lead < lead_target - slack)
        {
            discard((int)(((lead_target - lead) * m_audio_rate) / 1000000));
        }
    }
    else if (frames_avail > (kFallbackLeadMs + 50) * m_audio_rate / 1000)
    {
        // Nothing to align against. Cap the queue so it at least cannot ratchet.
        discard(frames_avail - kFallbackLeadMs * m_audio_rate / 1000);
    }

    int frames = std::min(max_frames, frames_avail);
    if (frames <= 0)
    {
        return out;
    }
    out.resize(frames);
    Vector2 *w = out.ptrw();
    for (int f = 0; f < frames; f++)
    {
        int16_t l = m_audio_ring[m_audio_head];
        m_audio_head = (m_audio_head + 1) % cap;
        int16_t r = l;
        if (ch >= 2)
        {
            r = m_audio_ring[m_audio_head];
            m_audio_head = (m_audio_head + 1) % cap;
        }
        for (int c = 2; c < ch; c++) // discard extra channels (we request stereo)
        {
            m_audio_head = (m_audio_head + 1) % cap;
        }
        w[f] = Vector2((float)l / 32768.0f, (float)r / 32768.0f);
        m_audio_count -= (size_t)ch;
    }
    m_frames_out += frames;
    return out;
}

// ── Audio-track / subtitle selection ─────────────────────────────────────────

static Array vlc_desc_to_array(libvlc_track_description_t *t)
{
    Array a;
    while (t)
    {
        Dictionary d;
        d["id"] = t->i_id;
        d["name"] = String::utf8(t->psz_name ? t->psz_name : "");
        a.append(d);
        t = t->p_next;
    }
    return a;
}

Array VlcPlayer::GetAudioTracks() const
{
    if (!m_mp)
    {
        return Array();
    }
    libvlc_media_player_t *mp = static_cast<libvlc_media_player_t *>(m_mp);
    libvlc_track_description_t *t = libvlc_audio_get_track_description(mp);
    Array a = vlc_desc_to_array(t);
    if (t)
    {
        libvlc_track_description_list_release(t);
    }
    return a;
}

String VlcPlayer::GetDecodedChroma() const
{
    std::lock_guard<std::mutex> lock(m_mutex);
    return m_decoded_chroma ? fourcc_text(m_decoded_chroma) : String();
}

Dictionary VlcPlayer::GetMediaInfo() const
{
    Dictionary out;
    if (!m_mp)
    {
        return out;
    }
    libvlc_media_player_t *mp = static_cast<libvlc_media_player_t *>(m_mp);
    // get_media retains; released below.
    libvlc_media_t *media = libvlc_media_player_get_media(mp);
    if (!media)
    {
        return out;
    }

    libvlc_media_track_t **tracks = nullptr;
    const unsigned count = libvlc_media_tracks_get(media, &tracks);
    Array list;
    for (unsigned i = 0; i < count; ++i)
    {
        const libvlc_media_track_t *t = tracks[i];
        if (!t)
        {
            continue;
        }
        Dictionary d;
        d["id"] = t->i_id;
        d["codec"] = fourcc_text(t->i_codec);
        const char *desc = libvlc_media_get_codec_description(t->i_type, t->i_codec);
        d["codec_name"] = desc ? String::utf8(desc) : String();
        d["bitrate"] = static_cast<int64_t>(t->i_bitrate);
        d["language"] = t->psz_language ? String::utf8(t->psz_language) : String();
        d["description"] = t->psz_description ? String::utf8(t->psz_description) : String();
        switch (t->i_type)
        {
        case libvlc_track_audio:
            d["type"] = "audio";
            if (t->audio)
            {
                d["rate"] = static_cast<int64_t>(t->audio->i_rate);
                d["channels"] = static_cast<int64_t>(t->audio->i_channels);
            }
            break;
        case libvlc_track_video:
            d["type"] = "video";
            if (t->video)
            {
                d["width"] = static_cast<int64_t>(t->video->i_width);
                d["height"] = static_cast<int64_t>(t->video->i_height);
                d["fps_num"] = static_cast<int64_t>(t->video->i_frame_rate_num);
                d["fps_den"] = static_cast<int64_t>(t->video->i_frame_rate_den);
                d["sar_num"] = static_cast<int64_t>(t->video->i_sar_num);
                d["sar_den"] = static_cast<int64_t>(t->video->i_sar_den);
            }
            break;
        case libvlc_track_text:
            d["type"] = "text";
            break;
        default:
            d["type"] = "unknown";
            break;
        }
        list.push_back(d);
    }
    if (tracks)
    {
        libvlc_media_tracks_release(tracks, count);
    }
    out["tracks"] = list;

    libvlc_media_stats_t stats = {};
    if (libvlc_media_get_stats(media, &stats))
    {
        // VLC keeps bitrates in bytes per microsecond x 1000; kbit/s is x 8000.
        out["input_kbps"] = static_cast<double>(stats.f_input_bitrate) * 8000.0;
        out["demux_kbps"] = static_cast<double>(stats.f_demux_bitrate) * 8000.0;
        out["read_bytes"] = static_cast<int64_t>(stats.i_read_bytes);
        out["demux_corrupted"] = static_cast<int64_t>(stats.i_demux_corrupted);
        out["demux_discontinuity"] = static_cast<int64_t>(stats.i_demux_discontinuity);
        out["decoded_video"] = static_cast<int64_t>(stats.i_decoded_video);
        out["decoded_audio"] = static_cast<int64_t>(stats.i_decoded_audio);
        out["displayed_pictures"] = static_cast<int64_t>(stats.i_displayed_pictures);
        out["lost_pictures"] = static_cast<int64_t>(stats.i_lost_pictures);
        out["played_abuffers"] = static_cast<int64_t>(stats.i_played_abuffers);
        out["lost_abuffers"] = static_cast<int64_t>(stats.i_lost_abuffers);
    }
    libvlc_media_release(media);
    return out;
}

int VlcPlayer::GetAudioTrack() const
{
    return m_mp ? libvlc_audio_get_track(static_cast<libvlc_media_player_t *>(m_mp)) : -1;
}

void VlcPlayer::SetAudioTrack(int id)
{
    if (m_mp)
    {
        libvlc_audio_set_track(static_cast<libvlc_media_player_t *>(m_mp), id);
    }
}

void VlcPlayer::SetVideoEnabled(bool enabled)
{
    auto *mp = static_cast<libvlc_media_player_t *>(m_mp);
    if (!mp || enabled == (libvlc_video_get_track(mp) >= 0))
    {
        return;
    }
    if (!enabled)
    {
        libvlc_video_set_track(mp, -1);
        return;
    }
    // The first there is: the list begins with "Disable", -1.
    libvlc_track_description_t *tracks = libvlc_video_get_track_description(mp);
    for (libvlc_track_description_t *t = tracks; t; t = t->p_next)
    {
        if (t->i_id >= 0)
        {
            libvlc_video_set_track(mp, t->i_id);
            break;
        }
    }
    if (tracks)
    {
        libvlc_track_description_list_release(tracks);
    }
}

Array VlcPlayer::GetSubtitleTracks() const
{
    if (!m_mp)
    {
        return Array();
    }
    libvlc_media_player_t *mp = static_cast<libvlc_media_player_t *>(m_mp);
    libvlc_track_description_t *t = libvlc_video_get_spu_description(mp);
    Array a = vlc_desc_to_array(t);
    if (t)
    {
        libvlc_track_description_list_release(t);
    }
    return a;
}

int VlcPlayer::GetSubtitle() const
{
    return m_mp ? libvlc_video_get_spu(static_cast<libvlc_media_player_t *>(m_mp)) : -1;
}

void VlcPlayer::SetSubtitle(int id)
{
    if (m_mp)
    {
        libvlc_video_set_spu(static_cast<libvlc_media_player_t *>(m_mp), id);
    }
}

// ── bindings ─────────────────────────────────────────────────────────────────

void VlcPlayer::_bind_methods()
{
    ClassDB::bind_method(D_METHOD("open", "path", "is_dvd"), &VlcPlayer::Open, DEFVAL(true));
    ClassDB::bind_method(D_METHOD("set_media_options", "options"), &VlcPlayer::SetMediaOptions);
    ClassDB::bind_method(D_METHOD("warm_up"), &VlcPlayer::WarmUp);
    ClassDB::bind_method(D_METHOD("is_ready"), &VlcPlayer::IsReady);
    ClassDB::bind_method(D_METHOD("probe_length_ms", "path", "timeout_ms"), &VlcPlayer::ProbeLengthMs, DEFVAL(3000));
    ClassDB::bind_static_method("VlcPlayer", D_METHOD("set_subtitle_style", "font", "percent"),
                                &VlcPlayer::SetSubtitleStyle);
    ClassDB::bind_method(D_METHOD("set_hardware_decoding", "enabled"), &VlcPlayer::SetHardwareDecoding);
    ClassDB::bind_method(D_METHOD("get_hardware_decoding"), &VlcPlayer::GetHardwareDecoding);
    ClassDB::bind_method(D_METHOD("set_gpu_conversion", "enabled"), &VlcPlayer::SetGpuConversion);
    ClassDB::bind_method(D_METHOD("get_gpu_conversion"), &VlcPlayer::GetGpuConversion);
    ClassDB::bind_method(D_METHOD("set_direct_rendering", "enabled"), &VlcPlayer::SetDirectRendering);
    ClassDB::bind_method(D_METHOD("get_direct_rendering"), &VlcPlayer::GetDirectRendering);
    ClassDB::bind_method(D_METHOD("get_decoded_chroma"), &VlcPlayer::GetDecodedChroma);
    ClassDB::bind_method(D_METHOD("play"), &VlcPlayer::Play);
    ClassDB::bind_method(D_METHOD("pause"), &VlcPlayer::Pause);
    ClassDB::bind_method(D_METHOD("stop"), &VlcPlayer::Stop);
    ClassDB::bind_method(D_METHOD("shutdown", "budget_ms"), &VlcPlayer::Shutdown, DEFVAL(2000));
    ClassDB::bind_method(D_METHOD("set_paused", "paused"), &VlcPlayer::SetPaused);
    ClassDB::bind_method(D_METHOD("set_rate", "rate"), &VlcPlayer::SetRate);
    ClassDB::bind_method(D_METHOD("get_rate"), &VlcPlayer::GetRate);
    ClassDB::bind_method(D_METHOD("is_playing"), &VlcPlayer::IsPlaying);
    ClassDB::bind_method(D_METHOD("get_frame_count"), &VlcPlayer::GetFrameCount);
    ClassDB::bind_method(D_METHOD("get_shown_count"), &VlcPlayer::GetShownCount);

    ClassDB::bind_method(D_METHOD("update_frame"), &VlcPlayer::UpdateFrame);
    ClassDB::bind_method(D_METHOD("get_texture"), &VlcPlayer::GetTexture);
    ClassDB::bind_method(D_METHOD("get_video_size"), &VlcPlayer::GetVideoSize);

    ClassDB::bind_method(D_METHOD("navigate", "mode"), &VlcPlayer::Navigate);
    ClassDB::bind_method(D_METHOD("menu_up"), &VlcPlayer::MenuUp);
    ClassDB::bind_method(D_METHOD("menu_down"), &VlcPlayer::MenuDown);
    ClassDB::bind_method(D_METHOD("menu_left"), &VlcPlayer::MenuLeft);
    ClassDB::bind_method(D_METHOD("menu_right"), &VlcPlayer::MenuRight);
    ClassDB::bind_method(D_METHOD("menu_activate"), &VlcPlayer::MenuActivate);
    ClassDB::bind_method(D_METHOD("menu_popup"), &VlcPlayer::MenuPopup);
    ClassDB::bind_method(D_METHOD("go_to_menu"), &VlcPlayer::GoToMenu);

    ClassDB::bind_method(D_METHOD("next_chapter"), &VlcPlayer::NextChapter);
    ClassDB::bind_method(D_METHOD("prev_chapter"), &VlcPlayer::PrevChapter);
    ClassDB::bind_method(D_METHOD("set_chapter", "chapter"), &VlcPlayer::SetChapter);
    ClassDB::bind_method(D_METHOD("get_chapter"), &VlcPlayer::GetChapter);
    ClassDB::bind_method(D_METHOD("get_chapter_count"), &VlcPlayer::GetChapterCount);

    ClassDB::bind_method(D_METHOD("set_title", "title"), &VlcPlayer::SetTitle);
    ClassDB::bind_method(D_METHOD("get_title"), &VlcPlayer::GetTitle);
    ClassDB::bind_method(D_METHOD("get_title_count"), &VlcPlayer::GetTitleCount);
    ClassDB::bind_method(D_METHOD("is_in_menu"), &VlcPlayer::IsInMenu);

    ClassDB::bind_method(D_METHOD("get_position"), &VlcPlayer::GetPosition);
    ClassDB::bind_method(D_METHOD("set_position", "pos"), &VlcPlayer::SetPosition);
    ClassDB::bind_method(D_METHOD("get_length"), &VlcPlayer::GetLength);
    ClassDB::bind_method(D_METHOD("get_time"), &VlcPlayer::GetTime);
    ClassDB::bind_method(D_METHOD("set_volume", "volume"), &VlcPlayer::SetVolume);

    ClassDB::bind_method(D_METHOD("get_audio_rate"), &VlcPlayer::GetAudioRate);
    ClassDB::bind_method(D_METHOD("get_audio_channels"), &VlcPlayer::GetAudioChannels);
    ClassDB::bind_method(D_METHOD("read_audio", "max_frames"), &VlcPlayer::ReadAudio);
    ClassDB::bind_method(D_METHOD("get_audio_backlog_ms"), &VlcPlayer::GetAudioBacklogMs);
    ClassDB::bind_method(D_METHOD("get_audio_lead_ms"), &VlcPlayer::GetAudioLeadMs);
    ClassDB::bind_method(D_METHOD("get_audio_lead_target_ms"), &VlcPlayer::GetAudioLeadTargetMs);
    ClassDB::bind_method(D_METHOD("set_audio_lead_ms", "ms"), &VlcPlayer::SetAudioLeadMs);

    ClassDB::bind_method(D_METHOD("get_audio_tracks"), &VlcPlayer::GetAudioTracks);
    ClassDB::bind_method(D_METHOD("get_media_info"), &VlcPlayer::GetMediaInfo);
    ClassDB::bind_method(D_METHOD("get_audio_track"), &VlcPlayer::GetAudioTrack);
    ClassDB::bind_method(D_METHOD("set_audio_track", "id"), &VlcPlayer::SetAudioTrack);
    ClassDB::bind_method(D_METHOD("set_video_enabled", "enabled"), &VlcPlayer::SetVideoEnabled);
    ClassDB::bind_method(D_METHOD("get_subtitle_tracks"), &VlcPlayer::GetSubtitleTracks);
    ClassDB::bind_method(D_METHOD("get_subtitle"), &VlcPlayer::GetSubtitle);
    ClassDB::bind_method(D_METHOD("set_subtitle", "id"), &VlcPlayer::SetSubtitle);

    ADD_SIGNAL(MethodInfo("finished"));
    ADD_SIGNAL(MethodInfo("error"));
    ADD_SIGNAL(MethodInfo("playing"));
    ADD_SIGNAL(MethodInfo("stopped"));
    ADD_SIGNAL(MethodInfo("buffering", PropertyInfo(Variant::FLOAT, "percent")));
}

} // namespace Xenu
