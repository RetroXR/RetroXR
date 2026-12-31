# Our own libVLC module, on Linux

Linux uses the system's libVLC and its plugins. This folder adds one of ours to them:
`video_filter/libretroxr_subtitles_plugin.so`, which keeps the subtitles of a video the graphics card decodes.

It is built with the extension (`python Tools/build.py linux --only vlc-godot`) and not committed. That needs libVLC's
plugin headers: `vlc-devel` on Fedora, `libvlccore-dev` on Debian and Ubuntu. Without it the game warns and decodes in
software.

An export carries this folder as `plugins/` beside the executable (`../../vlc_godot.gdextension`), so it has to exist
even with nothing built in it.
