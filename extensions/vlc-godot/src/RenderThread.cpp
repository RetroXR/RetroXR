#include "RenderThread.hpp"

#include <godot_cpp/classes/rendering_server.hpp>
#include <godot_cpp/variant/callable_method_pointer.hpp>

#include <mutex>
#include <vector>

using namespace godot;

namespace Xenu
{

namespace
{

std::mutex s_queue_mutex;
std::vector<std::function<void()>> s_queue;

void drain_queue()
{
    std::vector<std::function<void()>> work;
    {
        std::lock_guard<std::mutex> lock(s_queue_mutex);
        work.swap(s_queue);
    }
    for (std::function<void()> &job : work)
    {
        job();
    }
}

} // namespace

void OnRenderThread(std::function<void()> job)
{
    RenderingServer *rs = RenderingServer::get_singleton();
    if (!rs)
    {
        return;
    }
    if (rs->is_on_render_thread())
    {
        job();
        return;
    }
    {
        std::lock_guard<std::mutex> lock(s_queue_mutex);
        s_queue.push_back(std::move(job));
    }
    rs->call_on_render_thread(callable_mp_static(&drain_queue));
}

RenderingDevice *Device()
{
    RenderingServer *rs = RenderingServer::get_singleton();
    return rs ? rs->get_rendering_device() : nullptr;
}

void FreeOnRenderThread(const RID &rid)
{
    if (!rid.is_valid())
    {
        return;
    }
    OnRenderThread(
        [rid]()
        {
            if (RenderingDevice *rd = Device())
            {
                rd->free_rid(rid);
            }
        });
}

} // namespace Xenu
