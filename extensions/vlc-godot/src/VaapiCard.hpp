#pragma once
// Linux: which graphics card decodes a video. libVLC takes the first one whose VA-API driver starts, and offers no say.

#if defined(__linux__) && !defined(__ANDROID__)

namespace Xenu::VaapiCard
{

/// Whether there is a card to decode with, asked once a process. An NVIDIA one does not count (its driver now and then
/// never finishes a picture, and the video stands still for good): with another card beside it, libVLC is led to that.
bool Available();

} // namespace Xenu::VaapiCard

#endif
