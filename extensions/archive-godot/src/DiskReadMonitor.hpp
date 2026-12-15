#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <sys/inotify.h>
#include <unistd.h>

namespace Xenu {
// Watch the image itself, including reads made directly by a core outside the VFS.
// One nonblocking queue per PC. Identical pending access events coalesce.
class DiskReadMonitor : public godot::RefCounted {
    GDCLASS(DiskReadMonitor, godot::RefCounted)

    int fd = inotify_init1(IN_NONBLOCK | IN_CLOEXEC);

protected:
    static void _bind_methods() {
        godot::ClassDB::bind_method(godot::D_METHOD("watch", "path"), &DiskReadMonitor::watch);
        godot::ClassDB::bind_method(godot::D_METHOD("poll_reads"), &DiskReadMonitor::poll_reads);
    }

public:
    ~DiskReadMonitor() override {
        if (fd >= 0)
            close(fd);
    }

    bool watch(const godot::String &path) {
        return fd >= 0 && inotify_add_watch(fd, path.utf8().get_data(), IN_ACCESS) >= 0;
    }

    bool poll_reads() {
        // Individual file watches have no filename payload.
        inotify_event event{};
        bool accessed = false;
        while (read(fd, &event, sizeof(event)) == sizeof(event))
            accessed |= (event.mask & IN_ACCESS) != 0;
        return accessed;
    }
};
}
