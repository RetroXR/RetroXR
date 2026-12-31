#include "VaapiCard.hpp"

#if defined(__linux__) && !defined(__ANDROID__)

#include <godot_cpp/variant/utility_functions.hpp>

#include <cstdlib>
#include <dlfcn.h>
#include <fcntl.h>
#include <filesystem>
#include <string>
#include <system_error>
#include <unistd.h>

namespace Xenu::VaapiCard
{

namespace
{

// What libVLC 3 tries, in its order (modules/hw/vaapi/vlc_vaapi.c).
constexpr const char *kDevices[] = {"renderD128", "card0", "renderD129", "card1"};
constexpr const char *kDriverChoice = "LIBVA_DRIVER_NAME"; // libva's own: this driver, for every card

// libva, opened and not linked: a system may have none.
struct Libva
{
    void *(*display)(int fd) = nullptr;
    int (*initialize)(void *display, int *major, int *minor) = nullptr;
    int (*terminate)(void *display) = nullptr;
    const char *(*vendor)(void *display) = nullptr;
    void *(*on_error)(void *display, void (*callback)(void *, const char *), void *user) = nullptr;
    void *(*on_info)(void *display, void (*callback)(void *, const char *), void *user) = nullptr;

    bool Load()
    {
        void *va = dlopen("libva.so.2", RTLD_NOW);
        void *drm = dlopen("libva-drm.so.2", RTLD_NOW);
        if (!va || !drm)
        {
            return false;
        }
        display = reinterpret_cast<decltype(display)>(dlsym(drm, "vaGetDisplayDRM"));
        initialize = reinterpret_cast<decltype(initialize)>(dlsym(va, "vaInitialize"));
        terminate = reinterpret_cast<decltype(terminate)>(dlsym(va, "vaTerminate"));
        vendor = reinterpret_cast<decltype(vendor)>(dlsym(va, "vaQueryVendorString"));
        on_error = reinterpret_cast<decltype(on_error)>(dlsym(va, "vaSetErrorCallback"));
        on_info = reinterpret_cast<decltype(on_info)>(dlsym(va, "vaSetInfoCallback"));
        return display && initialize && terminate && vendor && on_error && on_info;
    }
};

// The driver that starts for this device, by its own name for itself. Empty: none does.
std::string driver_of(const Libva &va, const char *device)
{
    const int fd = open((std::string("/dev/dri/") + device).c_str(), O_RDWR | O_CLOEXEC);
    if (fd < 0)
    {
        return {};
    }
    std::string name;
    if (void *display = va.display(fd))
    {
        va.on_error(display, nullptr, nullptr);
        va.on_info(display, nullptr, nullptr);
        int major = 0;
        int minor = 0;
        if (va.initialize(display, &major, &minor) == 0)
        {
            const char *vendor = va.vendor(display);
            name = vendor ? vendor : "unnamed";
        }
        va.terminate(display);
    }
    close(fd);
    return name;
}

bool is_nvidia(const std::string &driver)
{
    return driver.find("NVDEC") != std::string::npos;
}

// By the kernel's driver, without starting anything.
bool is_nvidia_card(const char *device)
{
    std::error_code none;
    const auto driver = std::filesystem::read_symlink(std::string("/sys/class/drm/") + device + "/device/driver", none);
    return !none && driver.filename() == "nvidia";
}

// What LIBVA_DRIVER_NAME calls it.
const char *choice_for(const std::string &driver)
{
    const auto has = [&driver](const char *part) { return driver.find(part) != std::string::npos; };
    return has("iHD") ? "iHD" : has("i965") ? "i965" : has("Mesa") && has("AMD") ? "radeonsi" : nullptr;
}

// The one libVLC will come to, as things are set now.
std::string first_driver(const Libva &va)
{
    for (const char *device : kDevices)
    {
        if (std::string driver = driver_of(va, device); !driver.empty())
        {
            return driver;
        }
    }
    return {};
}

bool look()
{
    Libva va;
    if (!va.Load())
    {
        return false;
    }
    std::string driver;
    if (std::getenv(kDriverChoice))
    {
        driver = first_driver(va); // the player's own choice stands
    }
    else
    {
        bool nvidia_first = false;
        for (const char *device : kDevices)
        {
            if (is_nvidia_card(device))
            {
                nvidia_first = true;
                continue;
            }
            if (driver = driver_of(va, device); !driver.empty())
            {
                break;
            }
        }
        if (nvidia_first && !driver.empty())
        {
            const char *choice = choice_for(driver);
            if (!choice)
            {
                return false;
            }
            setenv(kDriverChoice, choice, 1);
            driver = first_driver(va);
            if (driver.empty() || is_nvidia(driver))
            {
                unsetenv(kDriverChoice);
                return false;
            }
        }
    }
    if (driver.empty() || is_nvidia(driver))
    {
        return false;
    }
    godot::UtilityFunctions::print("[VlcPlayer] HD videos are decoded by: ", godot::String::utf8(driver.c_str()));
    return true;
}

} // namespace

bool Available()
{
    static const bool available = look();
    return available;
}

} // namespace Xenu::VaapiCard

#endif
