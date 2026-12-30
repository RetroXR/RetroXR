#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <sys/inotify.h>
#include <unistd.h>

namespace Xenu
{
// Watch the image itself, including reads made directly by a core outside the VFS.
// One nonblocking queue per drive. Identical pending access events coalesce.
class DiskReadMonitor : public godot::RefCounted
{
    GDCLASS(DiskReadMonitor, godot::RefCounted)

    int fd = inotify_init1(IN_NONBLOCK | IN_CLOEXEC);

  protected:
    static void _bind_methods()
    {
        godot::ClassDB::bind_method(godot::D_METHOD("watch", "path"), &DiskReadMonitor::watch);
        godot::ClassDB::bind_method(godot::D_METHOD("poll_reads"), &DiskReadMonitor::poll_reads);
    }

  public:
    ~DiskReadMonitor() override
    {
        if (fd >= 0)
        {
            close(fd);
        }
    }

    bool watch(const godot::String &path)
    {
        return fd >= 0 && inotify_add_watch(fd, path.utf8().get_data(), IN_ACCESS) >= 0;
    }

    bool poll_reads()
    {
        // Folder games (ScummVM) produce variable-length events with filenames.
        // Bound the work on the main thread even if a core reads continuously.
        alignas(inotify_event) char buffer[4096];
        bool accessed = false;
        for (int batch = 0; batch < 4; ++batch)
        {
            const auto bytes = read(fd, buffer, sizeof(buffer));
            if (bytes <= 0)
            {
                break;
            }
            for (const char *ptr = buffer; ptr < buffer + bytes;)
            {
                const auto *event = reinterpret_cast<const inotify_event *>(ptr);
                accessed |= (event->mask & (IN_ACCESS | IN_ISDIR)) == IN_ACCESS;
                ptr += sizeof(inotify_event) + event->len;
            }
        }
        return accessed;
    }
};
}
