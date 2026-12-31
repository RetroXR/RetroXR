#!/usr/bin/env bash
# Build RetroXR's libVLC module for Windows (extensions/vlc-godot/vlc-module/) into
# RetroXR/vlc-godot/plugins/video_filter/. Run it in Linux or WSL after a change to the module:
#
#   bash Tools/build_vlc_module_windows.sh <a VLC 3.0.x source tree>
#
# Needs x86_64-w64-mingw32-gcc (Fedora: mingw64-gcc; Debian, Ubuntu: gcc-mingw-w64-x86-64). The
# source tree gives the headers only, which are the same for every 3.0.x: the one
# Tools/build_libvlc_android.sh checks out will do (<its folder>/libvlcjni/vlc). It links against
# the libvlccore.dll we ship.
set -euo pipefail
vlc=${1:?the folder of a VLC 3.0.x source tree}
root=$(cd "$(dirname "$0")/.." && pwd)
out="$root/RetroXR/vlc-godot/plugins/video_filter/libretroxr_subtitles_plugin.dll"
x86_64-w64-mingw32-gcc -std=gnu11 -O2 -Wall -Wextra -Wno-unused-parameter -shared -static-libgcc -s \
    -D__PLUGIN__ -DMODULE_STRING='"retroxr_subtitles"' -D_WIN32_WINNT=0x0601 -D__USE_MINGW_ANSI_STDIO=1 \
    -isystem "$vlc/include" "$root/extensions/vlc-godot/vlc-module/retroxr_subtitles.c" "$root/RetroXR/vlc-godot/libvlccore.dll" -o "$out"
ls -l "$out"
