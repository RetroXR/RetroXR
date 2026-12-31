#pragma once
// Subtitles on a video a PC's graphics card decodes (Windows and Linux): our side of the libVLC module in
// vlc-module/retroxr_subtitles.c, which keeps them until the picture is out of video memory.

// Whether this platform has a graphics card's decoder that hands its pictures back through memory.
#if defined(_WIN32) || (defined(__linux__) && !defined(__ANDROID__))
#define XENU_CARD_DECODER
#endif

#ifdef XENU_CARD_DECODER

#include <string>

namespace Xenu::CardSubtitles
{

/// Find the module in libVLC's plugin folder. False: it is not there or not of this version, and
/// the card's decoder must not be used, or subtitles are lost.
bool Load(const std::string &plugins);
/// The video output's thread: draw the subtitles that belong on the picture now in `planes`.
void Draw(void *player, const char *chroma, unsigned width, unsigned height, void *const *planes,
          const unsigned *pitches, const unsigned *lines);
/// The same thread: the output is closing.
void Forget(void *player);

} // namespace Xenu::CardSubtitles

#endif
