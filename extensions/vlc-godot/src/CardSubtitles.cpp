#ifdef _WIN32

#include "CardSubtitles.hpp"

#include <godot_cpp/variant/utility_functions.hpp>

#include <windows.h>

#include <atomic>
#include <filesystem>
#include <mutex>

namespace Xenu::CardSubtitles
{

namespace
{

using DrawFn = int (*)(void *, const char *, unsigned, unsigned, void *const *, const unsigned *, const unsigned *);
using ForgetFn = void (*)(void *);

std::once_flag s_once;
std::atomic<DrawFn> s_draw{nullptr};
std::atomic<ForgetFn> s_forget{nullptr};

} // namespace

bool Load(const std::string &plugins)
{
    std::call_once(
        s_once,
        [&plugins]()
        {
            const std::filesystem::path path = (std::filesystem::path(std::u8string(plugins.begin(), plugins.end())) /
                                                "video_filter" / "libretroxr_subtitles_plugin.dll")
                                                   .make_preferred();
            // The same path libVLC loads it by, so the same copy of it.
            const HMODULE module = LoadLibraryW(path.c_str());
            if (module)
            {
                s_forget = reinterpret_cast<ForgetFn>(GetProcAddress(module, "retroxr_subtitles_forget"));
                s_draw = reinterpret_cast<DrawFn>(GetProcAddress(module, "retroxr_subtitles_draw"));
            }
            if (!s_draw || !s_forget)
            {
                godot::UtilityFunctions::push_warning(
                    "[VlcPlayer] no ", godot::String(path.c_str()), " (error ", static_cast<int64_t>(GetLastError()),
                    "): video is decoded in software, for its subtitles would be lost");
            }
        });
    return s_draw && s_forget;
}

void Draw(void *player, const char *chroma, unsigned width, unsigned height, void *const *planes,
          const unsigned *pitches, const unsigned *lines)
{
    if (const DrawFn draw = s_draw)
    {
        draw(player, chroma, width, height, planes, pitches, lines);
    }
}

void Forget(void *player)
{
    if (const ForgetFn forget = s_forget)
    {
        forget(player);
    }
}

} // namespace Xenu::CardSubtitles

#endif
