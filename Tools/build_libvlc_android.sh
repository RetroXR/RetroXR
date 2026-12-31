#!/usr/bin/env bash
# build_libvlc_android.sh — build the Quest's libvlc.so, RetroXR/vlc-godot/libvlc.so.
#
# It is VideoLAN's libVLC 3.7.5 for Android (libvlcjni, whose own patches come with it) with
# RetroXR's in docs/patches/libvlc-android/ on top; what each is for is in the README there.
#
#   Tools/build_libvlc_android.sh [work folder]        default ~/libvlc-android
#
# On x86_64 Linux, WSL included: from Windows,
#   wsl -- bash Tools/build_libvlc_android.sh
# It needs git, curl, unzip, a C compiler and the autotools (Debian and Ubuntu: build-essential autoconf automake
# libtool autopoint gettext pkg-config bison flex gperf ninja-build meson cmake python3), about 15 GB, and the network. The NDK is fetched into the work
# folder unless ANDROID_NDK names one. The libraries libVLC itself uses are VideoLAN's prebuilt set for this commit.
# Run again in the same folder, it starts from fresh sources but keeps the NDK and the clones.
#
# After it: build vlc-godot for Android (both targets), and look at the pictures with DevTools/av/vlc_decode_probe.
set -euo pipefail

LIBVLCJNI=81bb02b
VLC=ac6c2a405d652b5576128ceb9fec2c342f0e83ec
NDK=android-ndk-r29

HERE="$(cd "$(dirname "$0")/.." && pwd)"
PATCHES="$HERE/docs/patches/libvlc-android"
OUT="$HERE/RetroXR/vlc-godot/libvlc.so"
WORK="${1:-$HOME/libvlc-android}"

say() { printf '== %s\n' "$*"; }
[[ "$(uname -s)" == Linux ]] || { echo "Linux only (WSL will do)" >&2; exit 1; }
# git am has to have somebody to name
export GIT_COMMITTER_NAME=build GIT_COMMITTER_EMAIL=build@localhost GIT_AUTHOR_NAME=build GIT_AUTHOR_EMAIL=build@localhost

mkdir -p "$WORK"
cd "$WORK"
if [[ -z "${ANDROID_NDK:-}" ]]; then
    if [[ ! -f "$NDK/source.properties" ]]; then
        say "fetching $NDK"
        curl -fL "https://dl.google.com/android/repository/$NDK-linux.zip" -o ndk.zip
        unzip -q ndk.zip
        rm ndk.zip
    fi
    export ANDROID_NDK="$WORK/$NDK"
fi
export ANDROID_HOME="${ANDROID_HOME:-$WORK}" # only looked at for being set

say "libvlcjni $LIBVLCJNI"
[[ -d libvlcjni/.git ]] || git clone https://code.videolan.org/videolan/libvlcjni.git
cd libvlcjni
git checkout -qf "$LIBVLCJNI"
git apply "$PATCHES/libvlcjni-no-fontconfig.patch"

say "VLC $VLC, libvlcjni's patches, then RetroXR's"
if [[ -d vlc/.git ]]; then
    git -C vlc am --abort 2>/dev/null || true
    sh buildsystem/get-vlc.sh --reset
else
    sh buildsystem/get-vlc.sh
fi
git -C vlc am --keep-cr "$PATCHES"/0*.patch

say "building (arm64)"
rm -rf vlc/build-android-aarch64-linux-android libvlc/jni/libs libvlc/jni/obj
export MAKEFLAGS="${MAKEFLAGS:--j$(nproc)}"
export VLC_PREBUILT_CONTRIBS_URL="https://artifacts.videolan.org/vlc/android-arm64/vlc-contrib-aarch64-linux-android-$VLC.tar.bz2"
sh buildsystem/compile-libvlc.sh --no-jni -a arm64 --with-prebuilt-contribs

built=libvlc/jni/libs/arm64-v8a/libvlc.so
symbols="$("$ANDROID_NDK"/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-nm -D "$built")"
[[ "$symbols" == *" T libvlc_media_player_set_android_windows"* ]] \
    || { echo "RetroXR's patches are not in $built" >&2; exit 1; }
cp "$built" "${LIBVLC_OUT:-$OUT}"
say "wrote ${LIBVLC_OUT:-$OUT} ($(stat -c %s "$built") bytes)"
