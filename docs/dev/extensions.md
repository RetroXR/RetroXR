# The sibling GDExtensions

Moved verbatim out of `CLAUDE.md` on 2026-09-18; `CLAUDE.md` keeps the summary and links here.

### A Quest can run STALE extension binaries, and only says so at the call

The built `.so`/`.dll` files are gitignored build artifacts, and **`Tools/build.py` is
per-platform**: building for `windows` leaves the `android` binaries exactly as they were. So
a C++ change plus a Windows rebuild makes everything pass on desktop and in CI while the
Quest keeps whatever was last built for it — for as long as nobody rebuilds android.

The failure is invisible until the moment a renamed method is called, on device only:

```
SCRIPT ERROR: Invalid call. Nonexistent function 'open' in base 'PDFRenderer'.
```

The class registers, the library initialises, `ClassDB.instantiate()` succeeds — only the
method is missing, because that binary still binds the OLD name.

Found 2026-09-20: `godot-pdfium` was renaming `load` → `open` on Sep 5 for Windows while the
android build stayed at Sep 2, so **every PDF manual on the Quest had been failing to open
since**, presenting as an unloaded book (navy covers, no pages — see `books.md`). CBZ manuals
kept working throughout because they never touch `PDFRenderer`, which is exactly why "books
work on the Quest" was true and misleading at the same time. Every other extension was stale
too, and `surround-godot` had no android build at all — the export ships a **0-byte `.so`**
for a missing one rather than failing.

- **Check before blaming the data.** The bound names are in the binary:
  `strings <lib> | grep -x "open\|close\|render_page"`, android against windows. Dates alone
  are a good smell test: `ls -la */*android*template_debug*.so */*windows*template_debug*.dll`.
- **Rebuild both targets** — `--target debug` is what a local sideload uses, `--target release`
  what a local release export uses. A debug-only rebuild leaves a release export broken.
- CI is not affected: `release.yml` builds the android extensions from source on every run.
  This bites **locally exported** builds only, which is what sideloading a debug APK is.

### Sibling GDExtensions (archive-godot, verlet-rope, vlc-godot, godot-pdfium, metaxr-audio, surround-godot, paper-godot, grab-godot, haptics-godot)

(`extensions/qr-scanner-android/` is there too, but it is a Gradle/Kotlin Android plugin, not a
GDExtension: CLAUDE.md "Android plugin".) Nine other C++ GDExtensions live beside libretro-godot in `extensions/`, each with the same layout
(`extensions/<name>/` with `SConstruct` + `SConscript` + `src/`, reusing `../libretro-godot/godot-cpp`,
deploying to `RetroXR/<name>/`). Build each **from its own directory** (each has its own
`VariantDir('Temp')`), or all at once with `Tools/build.py`.

- **archive-godot** — `RommArchiveExtractor`, a bounded-memory ZIP reader used by RomM
  downloads. It streams archive members directly to temporary files, validates their sizes
  and CRCs, then promotes them into place. It is pure godot-cpp and deliberately separate
  from the libretro emulator bridge.
  ```bash
  cd archive-godot && scons platform=macos arch=arm64 target=template_debug macos_deployment_target=13.0
  ```

- **verlet-rope** — `Xenu::VerletRope`, the simulated cable hanging off every controller and
  A/V plug. Lived inside `libretro-godot` until 2026-08-02 and was moved out (and purged from
  that submodule's history) because it never belonged there: it includes nothing from libretro
  and libretro includes nothing from it. Pure godot-cpp, no third-party dependency, so it is
  one of the simplest extensions to build. How the cord, its plugs and friction meet:
  `rope.md`.
  ```bash
  cd verlet-rope && scons platform=windows arch=x86_64 target=template_debug
  cd verlet-rope && scons platform=macos arch=arm64 target=template_debug macos_deployment_target=13.0
  ```

- **vlc-godot** — libVLC-backed `VlcPlayer`, used by both the DVD player **and** the VHS/VCR
  (the old `eirteam.ffmpeg` addon was dropped 2026-07-14 — libVLC is the single video backend;
  it also handles x265/HEVC, which eirteam.ffmpeg did not).
  ```bash
  cd vlc-godot
  PATH="$HOME/.local/bin:$PATH" scons platform=linux arch=x86_64 target=template_debug
  PATH="$HOME/.local/bin:$PATH" scons platform=linux arch=x86_64 target=template_release
  ```
  Linux links the system `libvlc` (Fedora `vlc-devel` provides `/lib64/libvlc.so` + headers;
  runtime needs `vlc-libs`). HEVC works out of the box via VLC's system plugin dir — the only plugin
  we add is our own, below, built with the extension when libVLC's plugin headers are there (`vlc-devel`; Debian and
  Ubuntu: `libvlccore-dev`). Output: `RetroXR/vlc-godot/libvlc_godot.linux.template_{debug,release}.x86_64.so`.

  **How a picture reaches the texture.** Whatever decodes it, the YUV planes are turned into RGBA by the GPU
  (`YuvToRgba`, a compute shader; its SPIR-V is written by `tools/compile_shaders.py`), not by libVLC on the CPU, which
  is left for a rarer pixel format and where there is no RenderingDevice (headless). The matrix is ours
  (`YuvMatrix.hpp`): BT.709 for HD, BT.601 below, unless the stream says otherwise.

  **On a Quest the headset's decoder draws into the texture itself** (`SurfaceVideo`): MediaCodec writes to an
  `AImageReader`'s buffers, a thread with a GL context of its own converts them and lays the subtitles on top, into
  images on Godot's Vulkan device. What has no hardware decoder (MPEG-2; AV1 before the Quest 3) comes through memory,
  decoded in software.
  - **`GetTexture()` is then a different object for each picture**: read it every frame, never keep it, and never
    `get_image()` it. `TVDisplay` counts them as one moving picture by their source (`av_tests`
    `display/a new texture for every frame is still one picture`), or the phosphor starts over on each.
  - The Quest's GL driver converts every video as BT.601, so the shader samples the raw YUV
    (`GL_EXT_YUV_target`) and applies our matrix.
  - Vulkan handles come from `RenderingDevice.get_driver_resource` on the RENDER thread only.
  - **`prepare()` is waited for** (`s_preparing`): the first video sets the way up, and one opened meanwhile on another worker was told it
    was not there and decoded through memory for as long as it played.
  - `set_video_enabled(false)` switches the video track off: sound goes on, no decoder is held, the last picture stays.
  - `set_hardware_decoding`, `set_gpu_conversion` and `set_direct_rendering` switch each step off, for comparing.

  **On Windows the graphics card decodes what is HD** (1280 wide or more, or over 576 lines; 2026-12-31): Direct3D 11, else
  DXVA2, else software, one after the other as libVLC proposes them to `CbFormat`. The pictures come back through memory
  (NV12, or 10-bit `I0AL`) and `YuvToRgba` converts them; why not straight into the texture, and why small videos stay in
  software, is performance.md, "Videos on a PC's graphics card".
  - `libvlc_video_set_callbacks` switches the card's decoder off; the media option `:avcodec-hw=any` puts it back.
  - **libVLC 3 blends subtitles onto the picture before it leaves the card, and cannot blend there: they vanish without a
    word.** Our own libVLC module (`vlc-module/retroxr_subtitles.c`, `Tools/build_vlc_module_windows.sh`, shipped as
    `plugins/video_filter/libretroxr_subtitles_plugin.dll`) takes them instead, and `CardSubtitles` draws them with libVLC's
    own blender once the planes are in memory. It fits any 3.0.x and nothing else: build it again when libVLC moves past that. Missing, the
    video is decoded in software and the log says why.
  - A picture is asked for at the size it is stored (1920 x 1088) and cropped by our shader, or libVLC copies it once more.
  - A video filmed turned (a phone's) stays in software, where libVLC turns it.
  - `XENU_VLC_LOG=1` puts all libVLC says on stderr (not on Android, where logcat has it); `XENU_VLC_HW=dxva2` (or `d3d11va`,
    `none`) tries one decoder.
  - macOS decodes in software, as before.

  **On Linux the graphics card decodes what is HD too** (2026-12-31), through VA-API: the same way back through memory
  (`I420`), the same sizes left to software, the same subtitle module (`linux/plugins/video_filter/`, not committed).
  - The decoder has to be asked for by name, `:avcodec-hw=vaapi_drm`: it has priority 0, so `any` never tries it, and the
    `vaapi` one that `any` does try takes its pictures from a window of libVLC's own. It needs no display server.
  - **Never an NVIDIA card** (`VaapiCard`). Its VA-API driver (`nvidia-vaapi-driver` 0.0.18, the direct backend) now and
    then never marks a picture as done, and `vaSyncSurface` waits for it for good: 9 of 96 plays on a GTX 1080 stood still
    from the first picture and could not be stopped, 0 of 96 on the Intel HD 530 beside it (3 of 96 with
    `avcodec-threads=1`; `NVD_BACKEND=egl` showed nothing at all). Upstream: elFarto/nvidia-vaapi-driver#468, open.
  - libVLC takes the first of `renderD128`, `card0`, `renderD129`, `card1` whose driver starts, and cannot be told
    another. So where an NVIDIA card comes first and another is there, `VaapiCard` sets `LIBVA_DRIVER_NAME` to the other's
    driver, which the NVIDIA one's node then refuses. One the player has set is left as it is. An NVIDIA card alone: software.
  - `XENU_VLC_HW=vaapi_drm` skips that choice (libVLC's first card, NVIDIA or not), `none` is software.
  - libVLC 3's VA-API module knows no AV1, so that is software whatever the card can do.
  - **10 bits stay in software** (`is_broken_on_card`), another fault and libVLC's own: a driver that
    cannot map a decoded picture (`vaDeriveImage`; NVIDIA's) has it copied through an image, and libVLC 3 takes the first
    format the driver lists that is NV12 or P010 without asking which the video is (`CreateFallbackImage`,
    modules/hw/vaapi/chroma.c). NVIDIA lists NV12 first, so 10 bits went through a buffer of 8: garbage. With P010 put first the same card is right to a level of 1.

  **A player whose stop takes over two seconds is abandoned** (`Shutdown`), and let go of once it is through. A video with
  subtitles stopped in the first moments is one: libVLC's subtitle decoder waits up to six seconds for a video output that
  is gone. Every exit after such a one crashed until 2026-12-31, the list of them being destroyed after the engine
  (`vlc_decode_probe --only=subs_text --cycles=6`, which must exit 0).

  **`RetroXR/vlc-godot/libvlc.so` (the Quest's) is OUR build, not the AAR's**: the AAR's never uses the hardware decoder
  for an app that takes the pictures itself, and draws no text subtitle. `docs/patches/libvlc-android/` has the changes and
  why, `Tools/build_libvlc_android.sh` builds it (Linux or WSL). A newer libVLC means moving both.

  **Text subtitles** (OPTIONS > General > Subtitles, `SubtitleStyle`, `AppPrefs.subtitle_font` / `subtitle_size`): libVLC
  draws them with a font of the system's, one family per style and platform. Its text renderer reads the options of the
  libVLC INSTANCE and never a media's, so `Open()` builds a new instance after a change: it applies from the next video.
  A DVD's subtitles are pictures and an .ass file has styles of its own; neither changes. Windows needs the `text_renderer`
  plugin and the text decoders beside it (added 2026-12-30: until then it drew no text subtitle).

  `DevTools/av/vlc_decode_probe` (windowed; Quest recipe in its header) checks all of it against known pictures;
  `subtitle_tests` the option.

- **godot-pdfium** — `PDFRenderer` (opens a PDF, renders a page to a Godot `Image`), backed by
  the bblanchon/pdfium-binaries `libpdfium`. Every platform's prebuilt is committed, so a fresh
  clone needs no fetch; `Tools/download/download_pdfium.sh` refreshes them when you do (it replaced the
  PowerShell script, which only knew win-x64 + android-arm64):
  ```bash
  Tools/download/download_pdfium.sh -p linux     # just this platform's lib; include/ untouched
  Tools/download/download_pdfium.sh -p mac       # macOS arm64 (`mac-x64` for Intel)
  cd godot-pdfium
  PATH="$HOME/.local/bin:$PATH" scons platform=linux arch=x86_64 target=template_debug
  PATH="$HOME/.local/bin:$PATH" scons platform=linux arch=x86_64 target=template_release
  scons platform=macos arch=arm64 target=template_debug macos_deployment_target=13.0
  ```
  On macOS, the two runtime dylibs coexist under `mac-arm64/` and `mac-x64/`; each extension
  uses an architecture-specific `@loader_path` load command. **Linux rpath gotcha:** the
  shipped `libpdfium.so` shares its SONAME with the Android arm64 copy
  that sits in the output-dir root (tracked in git, referenced by the android `[dependencies]`
  block). An x86_64 lib with the same name would clobber it and break Quest exports, so the
  Linux lib installs to a `linux-x64/` **subdir** and the SConscript adds
  `LINKFLAGS=["-Wl,-R,'$$ORIGIN/linux-x64'"]` (quote exactly like godot-cpp's `tools/linux.py` —
  an unquoted `$$ORIGIN` collapses to a bare `/linux-x64` under this SCons). godot-cpp already
  injects a bare `$ORIGIN` entry, so final RUNPATH is `$ORIGIN:$ORIGIN/linux-x64`; the loader
  skips the arch-mismatched arm64 lib and falls through to the x86_64 subdir. Verify with
  `objdump -p …so | grep RUNPATH` and `ldd …so | grep pdfium` (must resolve, not "not found").
  Added 2026-07-15.

- **surround-godot** — `Xenu::SurroundDecoder`, the Dolby Surround / Pro Logic II matrix
  decoder, and `Xenu::SurroundAudio`, the factory singleton `libretro-godot` reaches it
  through. All five platforms — pure C++ with no third-party runtime — though only
  windows/android have voices to place it on, since that is where `metaxr-audio` ships.
  It is an extension of its own for a LICENCE reason rather than a tidiness one:
  FreeSurround is GPLv2+, `libretro-godot` is MIT and published separately, and
  `metaxr-audio`'s GPLv3 §7 exception is not the user's to grant over Kothe's code.
  See §2r.
  ```bash
  cd surround-godot && scons platform=windows arch=x86_64 target=template_debug
  cd surround-godot && python tests/run_tests.py     # matrix, ring and pro_logic; no Godot needed
  ```

- **paper-godot** — `Xenu::PaperSheetSolver`, the Game Boy Printer's thermal paper
  (`GbThermalRibbon` is its GDScript face: it keeps the sheet, feeds it and hands a torn
  length over, and steps nothing itself). All platforms, pure C++, no dependencies. It is
  the ONLY solver: where the class is missing (the library not loaded, or a platform still
  on a build from before 2026-11-12) the paper holds its shape and says so once at error
  level, and `gb_printer_tests` fails. Until then it was two ports (`PaperStripSolver`,
  `PaperRibbonSolver`) of two GDScript solvers, matched to the bit with `-ffp-contract=off`
  and the engine's own `sin`/`cos`; all of that is gone with the scripts it matched
  (`gb-printer.md` says what replaced it and why). `PaperSheetSolver.tune(name, value)` is
  a probe's knob on its constants, process-wide; nothing shipped calls it.
  ```bash
  python Tools/build.py windows --only paper-godot
  python Tools/build.py android --only paper-godot
  "$godot" --headless --path RetroXR res://DevTools/perf/paper_sheet_probe.tscn   # numbers, timings
  ```

- **haptics-godot** — `Xenu::ParametricHaptics`, an `OpenXRExtensionWrapper` for
  `XR_EXT_haptic_parametric` (`haptics.md`). Its initialization level is CORE, not SCENE as the
  others': OpenXR asks its wrappers what they want at SERVERS. The OpenXR headers it compiles
  against are the engine's, copied to `thirdparty/openxr/` with their license. No runtime
  dependency; without a headset it is there and says unsupported.

- **grab-godot** — `Xenu::GrabDriverTick`, the per-physics-tick half of godot-xr-tools'
  `XRToolsGrabDriver` (`addons/godot-xr-tools/objects/grab_points/grab_driver.gd`, which
  stays the driver: its fields, API, snap-preview helpers and its own `_physics_process`).
  A driver that finds the class (`XRToolsGrabDriver.native_tick`, default
  `ClassDB.class_exists`) adds one as an INTERNAL child at its own physics priority and
  stops ticking itself; the C++ does what `_physics_process` does line for line and calls
  back into the script only for what is rare or is the room's (`_preview_step` of a
  hand-held object, `_priority_for`, `_update_weight`, `set_arrived`, `_target_gone`). The
  holder epoch it needs is pushed by `XRToolsGrabDriver.wake_all()`, which
  `XRToolsSnapZone._note_held` calls after every bump. Where the class is missing (a
  platform not rebuilt) the GDScript tick runs, as before, and `[Grab] grab drivers tick
  …` says which at the first driver. **A change to either tick must be made to BOTH**:
  `grab_driver_tests` plays one scripted room with each and holds every pose to 1e-5.
  Pure C++, all platforms, no new godot-cpp classes. Cost: `DevTools/perf/grab_driver_probe`
  (windowed, `--native=0|1`). Measured on desktop 2026-11-13, 200 drivers, stock 4.7.2
  editor binary (debug GDScript), GDScript -> C++ per driver per tick: resting 0 -> 0 (they
  stop ticking, `REST_AFTER`); sockets on float noise (wake and early-out every tick) 1.41
  -> 1.17 us; sockets moving 3.39 -> 3.01 us; hand-held 10.1 -> 10.4 us (the preview search
  over every live zone is GDScript either way, and dominates). What remains is not the
  script call: it is the push itself (RemoteTransform3D -> the body) and the socket's own
  transform notification and `wake()`, both the same in either mode. A Quest is OWED.
  ```bash
  python Tools/build.py windows --only grab-godot
  python Tools/build.py android --only grab-godot
  ```

- **metaxr-audio's objects must be out of the AudioServer before this extension
  deinitialises.** Godot frees an extension's class records at
  `deinitialize_extensions(SCENE)`, and it deletes the AudioServer after that, much
  later. A playback the AudioServer still holds is released then, through the freed
  record, and faults. The mixer's `AudioStreamPlayer` therefore plays a NATIVE
  `AudioStreamPolyphonic`, with the mix running inside it as its one voice (`m_poly`).
  `ReleaseMixer` calls its `stop()`, which drops our playback synchronously under the
  audio lock. It does this from a frame, or from our own deinit while the records
  still exist. Before this change only the window's close button was safe
  (`PrepareForQuit`). Every `get_tree().quit()` let the tree free the player after
  the last frame, and whether the audio thread moved it to the graveyard in time was a
  coin toss: two Saturn cores crashed at exit 4 of 9 times, and 0 of 15 after the
  change. Under gdb, launch `Godot_*.exe`, not `_console.exe`. The console exe is a
  wrapper that starts the real one as a child, so gdb sees only the wrapper exit
  cleanly.
