#include "CardSubtitles.hpp"

#ifdef XENU_CARD_DECODER

#include <godot_cpp/variant/utility_functions.hpp>

#ifdef _WIN32
#include <windows.h>
#else
#include <dlfcn.h>
#endif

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

#ifdef _WIN32
constexpr const char *kModule = "libretroxr_subtitles_plugin.dll";

HMODULE open_module(const std::filesystem::path &path)
{
    return LoadLibraryW(path.c_str());
}

void *find_function(HMODULE module, const char *name)
{
    return reinterpret_cast<void *>(GetProcAddress(module, name));
}

godot::String last_error()
{
    return "error " + godot::String::num_int64(static_cast<int64_t>(GetLastError()));
}
#else
constexpr const char *kModule = "libretroxr_subtitles_plugin.so";

void *open_module(const std::filesystem::path &path)
{
    return dlopen(path.c_str(), RTLD_NOW);
}

void *find_function(void *module, const char *name)
{
    return dlsym(module, name);
}

godot::String last_error()
{
    const char *why = dlerror();
    return godot::String::utf8(why ? why : "not one of ours");
}
#endif

} // namespace

bool Load(const std::string &plugins)
{
    std::call_once(s_once,
                   [&plugins]()
                   {
                       const std::filesystem::path path =
                           (std::filesystem::path(std::u8string(plugins.begin(), plugins.end())) / "video_filter" /
                            kModule)
                               .make_preferred();
                       // The same path libVLC loads it by, so the same copy of it.
                       const auto module = open_module(path);
                       if (module)
                       {
                           s_forget = reinterpret_cast<ForgetFn>(find_function(module, "retroxr_subtitles_forget"));
                           s_draw = reinterpret_cast<DrawFn>(find_function(module, "retroxr_subtitles_draw"));
                       }
                       if (!s_draw || !s_forget)
                       {
                           godot::UtilityFunctions::push_warning(
                               "[VlcPlayer] no ", godot::String(path.c_str()), " (", last_error(),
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
