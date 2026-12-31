#pragma once
// Work for Godot's render thread, which owns every RenderingDevice object.

#include <godot_cpp/classes/rendering_device.hpp>
#include <godot_cpp/variant/rid.hpp>

#include <functional>

namespace Xenu
{

/// Any thread. Run `job` on the render thread: now when this is it, else before the frame being
/// made is drawn. In the order asked.
void OnRenderThread(std::function<void()> job);

/// Null where there is none (headless, the Compatibility renderer).
godot::RenderingDevice *Device();

/// Any thread. Frees a RenderingDevice object; an invalid RID is nothing to free.
void FreeOnRenderThread(const godot::RID &rid);

} // namespace Xenu
