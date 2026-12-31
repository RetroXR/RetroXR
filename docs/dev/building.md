# Building the GDExtensions

Moved verbatim out of `CLAUDE.md` on 2026-09-18; `CLAUDE.md` keeps the summary and links here.

## Build Commands

Requires SCons and MSVC (Windows), GCC/Clang (Linux), Xcode command-line tools (macOS),
or Android NDK (Android). The godot-cpp submodule must be initialized first:
```bash
git submodule update --init --recursive
```

### One command for every extension

`Tools/build.py` builds all eight GDExtensions for one platform. It first builds one
shared, trimmed `godot-cpp` static library for each target, then runs the extensions
sequentially with `build_library=no` (they still cannot share a scons invocation —
see below). Prefer it over the per-extension recipes further down, which are kept
because they document each build's quirks. The shared API allowlist is
`Tools/godot_cpp_profile.json`; add a Godot class there when extension C++ starts
including or calling it.

**godot-cpp is the `10.0.1-stable` release, bound to the 4.8 API** (2026-12-16; upstream master
from 2026-12-04, with the move to 4.8; the 4.7 API from 2026-11-10, the 4.5 branch before). godot-cpp
versions itself apart from Godot now (10.x) and has no 4.6, 4.7 or 4.8 branch: one release carries
every API from 4.3 on and is told which to bind. Its `extension_api-4-8.json` is 4.8-stable's
(`6b1d9928da`, our engine's upstream base); re-check against our engine's own dump with
`--dump-extension-api` when the engine moves. Every `.gdextension` says `compatibility_minimum = "4.8"`.
`build.py` passes `api_version=4.8` to godot-cpp and to every
extension, and each `SConscript` sets the same default for a build by hand. The checkout
is still `extensions/libretro-godot/godot-cpp` (that repo's submodule, `branch = master`), shared by
all eight. What the move met: `Math_PI` / `Math_TAU` are `Math::PI` / `Math::TAU`,
`CMP_EPSILON` is `godot::CMP_EPSILON` (it was a macro), and master's rewritten vector
maths rounds differently in the last bit (the rope's oracles moved: `testing.md`).
Master has the `double` overloads of `wrapf` and friends that 4.5 only had in `float`.
A newer master needs an `extension_api-4-7.json` that still matches the engine: build,
then run a Quest export, which is where a stale binding shows.

```bash
python Tools/build.py windows              # both template_debug and template_release
python Tools/build.py android --target release
python Tools/build.py linux --only vlc-godot
python Tools/build.py macos                    # host architecture, macOS 13.0 minimum
python Tools/build.py macos --arch x86_64      # Intel Mac binaries
python Tools/build.py windows --jobs 8 -- verbose=yes    # extra args go to scons
```

Asking for `linux` **from Windows** re-invokes the script inside WSL (`--distro`,
default `Ubuntu`), resetting HOME and PATH — WSL inherits the Windows environment,
whose PATH contains spaces and breaks a bare `export PATH="$HOME/.local/bin:$PATH"`.
Asking for it from Linux just builds. This replaced `Tools/build_linux.sh`.
It reports a per-extension pass/fail table and exits non-zero if anything failed.

**Not all eight ship everywhere.** `metaxr-audio` is windows/android only — it wraps
Meta's `MetaXRAudioUnity` blob, which Meta publishes for win-x64 and android-arm64
alone, and `metaxr_audio.gdextension` has no Linux or macOS entry. The C++ compiles for
Linux perfectly well (the loader just finds nothing and `is_available()` returns
false), so the skip is a shipping decision, not a compile failure. A whole-platform
run skips it with a note; `--only metaxr-audio` on Linux or macOS is an error.
`vlc-godot` is also skipped on macOS because no redistributable libVLC runtime/plugin
tree is vendored yet.

**scons is not installed system-wide in either WSL distro** (`Ubuntu` has g++ but no
scons; `FedoraLinux-44` has neither on PATH). Install it into the distro first.
On this Windows box WSL had no distro at all on 2026-11-01; `wsl --install -d Ubuntu
--no-launch` gave Ubuntu 26.04 (default user root), and `apt-get install build-essential
scons python3 libvlc-dev libvlccore-dev pkg-config` is everything `build.py linux --only vlc-godot` needs.
On the native CachyOS box there is no `pip` on PATH at all (Python 3.14, externally
managed) — `uv tool install scons` is the one that works there, and it lands in
`~/.local/bin` just the same.

Build from **`extensions/`** (not `-C Temp`; `Tools/build.py` does this for you):
```bash
# Windows (PowerShell)
$scons = "$env:APPDATA\Python\Python314\Scripts\scons.exe"   # pip install --user scons
& $scons platform=windows arch=x86_64 target=template_debug dev_build=yes
& $scons platform=windows arch=x86_64 target=template_release

# Android / Quest (bash — requires ANDROID_NDK_ROOT)
ANDROID_NDK_ROOT="C:/android/android-ndk-r27d" ANDROID_HOME="" \
  scons platform=android arch=arm64 target=template_debug ANDROID_HOME=""

# Linux desktop x86_64 (bash — GCC/Clang; SCons via `uv tool install scons`)
scons platform=linux arch=x86_64 target=template_debug
scons platform=linux arch=x86_64 target=template_release

# macOS (build arm64 and x86_64 separately; PDFium requires macOS 13.0)
scons platform=macos arch=arm64 target=template_debug macos_deployment_target=13.0
scons platform=macos arch=x86_64 target=template_release macos_deployment_target=13.0
```

The `SConstruct` is `extensions/SConstruct` (it was at the workspace root until 2026-11-19);
`extensions/libretro-godot/Temp/SConscript` does the actual build logic. (`Temp` is the
`VariantDir` that `SConstruct` declares over `extensions/libretro-godot/`; there is no
`extensions/Temp/`, so a bare `Temp/SConscript` path is wrong.) Output libraries go to
`RetroXR/libretro-godot/`.

The Linux build links `libvulkan.so.1`, `libSDL3.so.0`, and `libGL.so.1` by soname (no
`-dev`/`-devel` packages needed). All three render paths work on Linux: software, Vulkan
HW-render, and OpenGL HW-render (SDL3-created hidden GL window — needs a display server at
runtime). Desktop Linux support was added 2026-07-13 (Windows x86_64 + Android arm64 were
the original targets).

Linux build internals worth knowing: SCons isn't system-wide here — it's `pip install
--user scons` (lands in `~/.local/bin`, so prefix commands with `PATH="$HOME/.local/bin:$PATH"`).
`CallbackTrampolines.cpp` has a dedicated `EmitTrampolineSysV` (x86-64 System V ABI:
RDI/RSI/RDX/RCX/R8/R9 + XMM0-7 + AL) — the Windows `EmitTrampolineX64` uses the wrong ABI, so
Linux/Windows/Android each need their own trampoline. GDScript platform logic used to be
"Android-vs-else(=Windows)"; several files (`core_download_manager.gd`, `download_manifest.gd`,
`spawn_menu.gd`, `rom_library.gd`) were made explicitly Linux-aware (buildbot URL
`nightly/linux/x86_64/latest/`, `.so` ext, `$HOME/retroxr/...` roots). Runtime emulation of a
real core on Linux is only lightly verified — build + extension-load + type-resolution are proven.

The macOS libretro build currently supports software-rendered cores only: Vulkan needs
MoltenVK and the OpenGL path needs a packaged SDL3 runtime. Core downloads use libretro's
`nightly/apple/osx/<arch>/latest/` dylibs, and desktop data remains under `~/retroxr`.
Both extension architectures target macOS 13.0. An official arm64 2048 core was exercised
for 168 frames in a three-second runtime probe; VLC, Meta XR Audio and a signed/notarized
macOS export preset remain future packaging work.

A hardened Mac export will need library validation disabled for downloaded unsigned cores
and unsigned executable memory for callback trampolines; dynarec cores may also need the
JIT entitlement.

## Formatting the C++

`python Tools/format_cpp.py` formats RetroXR's extensions and libretro-godot; `--check` only reports, and is
the `format` job of `tests.yml` (it covers libretro-godot too, which has no CI of its own). clang-format **21**
(`pip install clang-format==21.1.8`, or the one in NDK 29: the two write the same).

- **Why:** `InsertBraces`. A second indented line under an unbraced `if` ran always, and ending netplay on a
  stopped core crashed (2026-12-30). Such code cannot pass the check. The formatter does not know what was
  MEANT: it braces the first line and moves the second out, so read its diff. There is no compiler warning
  for it as well: formatted code never has the misleading indentation one looks for.
- Zephyr's rules with this project's indentation, Allman braces and 120 columns. The two `.clang-format`
  files differ in one line, `PointerAlignment` (libretro-godot writes `Type& name`).
- **Left alone:** a folder of other people's code has a `.clang-format` with `DisableFormat` (an ignore
  pattern's `*` does not reach into subfolders); headers kept identical with the cores' copies and
  `src/link/` are named in libretro-godot's `.clang-format-ignore`. A new one goes in the same way.
- A hand-laid table goes between `// clang-format off` and `// clang-format on`.
- The reformat was checked token by token: only spacing, line breaks and braces changed.
  `git config blame.ignoreRevsFile .git-blame-ignore-revs` keeps it out of `git blame`.

## `**/*.info` belongs in EVERY export preset

`CoreInfoDatabase` reads `res://libretro-core-info/` and `res://libretro-core-info-retroxr/`.
A `.info` file has no Godot importer, so `export_filter="all_resources"` does not carry it —
only `include_filter="**/*.info"` does. Until 2026-09-25 only the Android presets had it, and
a Linux/Windows/macOS export shipped with an EMPTY core database. Nothing errors: the Cores
panel still lists the installed `.so`/`.dll` by filename, but with no `.info` behind it
`CoreInfoDatabase.systemids_of()` returns empty, every core is filed under the `"unknown"`
bucket (`cores_view.gd`), `CoreDefaults.adopt_missing()` adopts nothing, and the Systems tab
ends up holding one tile named after whichever core sorted first. A fresh Linux install
reproduced it exactly: 51 cores downloaded, `core_defaults.json` = `{"unknown": "arduous"}`.

Two habits keep it from coming back: the filter is on all four shipping presets, and
`docs/dev/systemids.md` is the place to look when a system is missing on one platform only.
`Tools/rename_systemids.py` is run on the source directories, so the exported copies are
rewritten by export, not by hand.

## The OpenXR vendors addon ships Meta's AAR only

`RetroXR/addons/godotopenxrvendors/.bin/android/{debug,release}/` keeps
`godotopenxr-meta-*.aar` and the validation layers. The androidxr, khronos, lynx,
magicleap and pico AARs (19.9 MB) were removed on 2026-10-27: every Quest preset in
`export_presets.cfg` enables the Meta plugin and no other. The addon's export plugin
asks for a vendor's AAR only when that vendor is ticked on the preset being exported,
so the editor and a Meta export are unaffected; ticking another vendor needs its two AARs
copied back from the same addon release (5.1.0, see `GodotOpenXRVendors_CHANGES.md`).
Updating the addon from the asset library puts all of them back: delete them again.
