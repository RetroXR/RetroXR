# §2u‴ — the PlayStation Vita

Added 2026-12-02. One system, on RetroXR's build of libretro's Vita3K port, in a primitive
PCH-1000 whose screen and rear touchpad are both touched, at once.

| | |
|---|---|
| systemid (ES-DE folder) | `psvita` (libretro's `playstation_vita` reads as it: `SystemIds.LEGACY`) |
| core | `vita3k`, RetroXR's build (`CoreSources`): RetroXR/vita3k-libretro, branch `retroxr` |
| content | `vpk zip pkg bin pup`, full path; a game FOLDER (`eboot.bin` at its top) is one row (`folder_content`) |
| firmware | `vita3k/firmware.pup` + `vita3k/preinst.pup` required, `vita3k/font.pup` optional |
| video | HW: Vulkan (default) or GL, 960 x 544 base |
| savestates | none, so no rewind and no netplay (`NetplayCores` does not list it) |
| touch | the screen on port 0's pointer, the rear pad on port 1's (`vita3k_rear_touch = pointer_port2`) |
| motion | accelerometer (RetroSystem, every handheld) and gyro (the model) |
| RetroAchievements | none (`RaConsoles.UNSUPPORTED`) |
| ScreenScraper | 62 (ES-DE's table) |
| in the room | `psvita_primitive` (`RetroSystemModelPSVita`), a game card in the top edge |

## Where the core comes from

The libretro buildbot builds `vita3k` for Windows, Linux and Android arm64 (no macOS) from
**git.libretro.com/libretro/vita3k-libretro, branch `libretro`** (WizzardSK and others).
It is NOT the core in `~/libretro-cores-retroxr/Vita3K-libretro` (danprice142's original
port, February 2026, long behind); RetroXR's fork is `~/libretro-cores-retroxr/vita3k`,
remotes `libretro` (that repository) and `upstream` (Vita3K/Vita3K).

Two reasons it is a fork and not the buildbot's build:

- **The rear touchpad.** The buildbot's core reads the rear pad as port 0's pointer WHILE
  L2 IS HELD (`libretro_input.cpp`): the front goes dead meanwhile, L2 also reaches the
  game, and a touch on the back with a hand on the screen is impossible. The fork adds
  the option `vita3k_rear_touch` (Input): `l2` (the default, unchanged for RetroArch) or
  `pointer_port2`, where the rear pad is port 1's pointer and the front port 0's, both
  at once, L2 only a button. Its touch reader also SKIPS an unpressed pointer index
  instead of stopping at the first: with a finger per hand on indices 0 and 1, the
  right finger alone used to be dropped. `ForcedCoreOptions.vita_touch` pins it.
- **Upstream.** The buildbot branch last merged upstream Vita3K at build 4250 (2026-11-01);
  the fork merges it to 4492 (`b223c9b48`, 2026-12-02), 239 commits: kernel and io
  correctness, GL renderer fixes, dynarmic, ETC1, the vblank on a kernel event.

**The fork's own rules are in its `AGENTS.md`** (read through `CLAUDE.md`): full upstream
merges only, `git rm -r -q -f --ignore-unmatch --pathspec-from-file=.upstream-excluded`
straight after `git merge` (`-f`: upstream's newly staged files under those paths refuse
a plain `rm`), then put back `.ci/build-windows-cross.sh`, which that list's `.ci` takes
too and which is the fork's own. `upstream.version`, the README's version line and the
`.info`'s `display_version` move with each merge; `CHANGELOG.md` is the fork's.

What the 4492 merge had to carry across, so the next one knows where to look:

- **The vblank.** Upstream wakes display waits through a kernel `SimpleEvent`
  (`wait_vblank_start`/`wait_until_vblank`) and paces vblanks on a thread at a per-game
  rate. The core drives vblanks from `retro_run`, so the thread's loop body is
  `vblank_step()` (`display.cpp`), called by the thread on its timer and by
  `libretro_vblank_tick()` once a `retro_run` at the native 60 Hz; its running state is
  `DisplayState::vblank_clock`. The libretro `ctrl_get` waits with `wait_until_vblank`
  and `ctrl_peek_buttons` (the cheats') reads the libretro pad.
- **Loading.** `libretro_load_app`/`libretro_run_app` CALL upstream's `load_app`/`run_app`
  (`interface.cpp`, built into the core) instead of keeping a copy, which had fallen
  behind (patches, kernel modules, SELF access level, cheats).
- **io.** Upstream's `FileStats` takes an opened stream and lives in a `shared_ptr` under
  `fd_mutex`; the fork's served files (`open_file_hook`, a PKG run without installing)
  ride beside it as an optional `ServedFile`, asked BEFORE a host stream is opened, and
  `read_dir` lists `host_dir_hook`'s extra names after the host's own.
- **FPS Hack** is gone upstream (a per-game vblank rate replaced it), and so is the core
  option.

### Building

The workflow (`.github/workflows/libretro.yml`) builds every platform. Locally, WSL
Ubuntu: the workflow's Linux flags with clang 21 (26.04 has no clang-20 on apt.llvm.org),
the checkout mirrored into the distro's own disk WITH `.git` (ffmpeg's CMake finds its
prebuilt by the submodule's commit). Windows locally: VS 2022 Build Tools, vcpkg at
`C:\vcpkg`, Ninja (pip), Strawberry Perl at `C:\Strawberry` and NASM at `C:\nasm` (the
core builds its own static OpenSSL), `vswhere.exe`'s folder on PATH, the workflow's
`windows-ninja` preset with `-DVCPKG_TARGET_TRIPLET=x64-windows-static-md`; the core
lands in `build/windows-ninja/bin/Release/` (2026-12-03, built).

**Releases are the workflow's builds** (a push to `retroxr` builds every platform; the
repository needed one push touching `.github/workflows/` before GitHub registered its
workflows at all). v1 (`retroxr-vita3k-libretro-v1`, `4ab02bc5`) is run 46897172968's
Windows x64, Linux x64 and Android arm64 cores, each zip the bare library, plus Vita3K's
`COPYING.txt` as `LICENSE.txt`. **Clang takes what MSVC refuses**: a NUL byte between
quotes built in WSL and failed only on Windows, so a WSL build is not proof for Windows.

## Firmware: in system/vita3k/vita3k/

RetroXR hands each core `system/<core>/`. Vita3K appends `/vita3k` to the system
directory it is handed (`libretro_vita3k.cpp`), so its folder, the Vita's storage and the
firmware are `system/vita3k/vita3k/` — the opposite of xemu's trap, so the overlay
`.info` (`libretro-core-info-retroxr/vita3k_libretro.info`) KEEPS the fork's `vita3k/`
prefix and `FirmwareRequirements` resolves it to where the core looks. Sony's three
downloads share one name (`PSP2UPDAT.PUP`); the core tells them apart by `preinst` or
`font` in the file name. It also takes `PSP2UPDAT.PUP` / `PSVUPDAT.PUP` from
`system/vita3k/` itself. It installs each on a game's load.

Saves live in that storage (`ux0/user/00/savedata`), or in the save directory's `vita3k/`
under the core's Storage Location option. Nothing reaches `RommSaveSync`.

## Content

`.vpk`, `.zip`, `.pkg` and a game folder (`eboot.bin`, `sce_sys/` beside it), which the
library lists as one game named for its folder (`content_stem`, `EBOOT` is a format
marker). NoNpDrm's `app/<TITLEID>/` layout is two levels down and not scanned: load its
`eboot.bin` from the folder, or zip it.

## The stand-in (`psvita_primitive.tscn`, `psvita_model.gd`)

Sizes: Sony's 182.0 x 18.6 x 83.5 mm, a 110.7 x 62.9 mm screen (5", 960 x 544). Layout
off Evan-Amos's public-domain photographs of a PCH-1101 (Wikimedia Commons,
`PlayStation-Vita-1101-FL/BL.jpg`): the cross over the left stick and the PS button in
that corner; the diamond over the right stick, SELECT and START in that corner, the front
camera above the diamond; on the top edge L, POWER, the game card slot (left of centre,
`CARD_X`), the accessory port, VOL -/+, R; on the bottom edge the headset jack, the
multi-use connector, the memory card's flap; on the back the touchpad between two finger
rests, the camera above it. Every position is an ESTIMATE off those photographs. **No
measurement of the rear touchpad was found**: it is 110 x 50 mm here, as the photograph
shows it between the finger rests, and maps to Vita3K's whole rear frame. The game card is
22 x 30 x 2 mm (consolemods.org) and wears the generic cartridge box: a Vita card body is
OWED. The scene is WRITTEN by `Tools/gen/gen_psvita_primitive.py` (sizes in one place):
change the generator and rerun it, never the scene; no nameplate (`prints_own_name`), as the RetroXR-models shells carry no logo.

### Touch

Each surface is a `HandheldTouchPad` (`Scripts/Objects/system_models/handheld_touch_pad.gd`):
the DS's bottom-screen touch as a node of its own — laser / reticle (`pointer_event`), a
fingertip that comes onto it (`TouchSmoother`, `TouchFeel`, `PokeTip`'s contact), holding
hands passed over — with `pad_size`, `facing` (+1 a screen, -1 a pad on the back: a tip
counts only on that side, so a finger on the screen never touches the pad behind it),
and the host pointer `port` / `index` it feeds. The rear pad is NOT turned round: the
Vita reports rear touches in the front's orientation, which an unturned frame gives.
Touches go to `RetroSystem.feed_touch_point(port, index, uv, pressed)`, which writes ONE
pointer index (`SetPointerIndexState`) so the surfaces and fingers never clear each other
(`feed_touch`'s `SetPointerState` clears indices 1-3; the DS and 3DS keep it).

Rear pointer indices: 0 the left hand's trigger, 1 the right's, 2 a fingertip or the laser.

**Trigger = a finger on the back.** A Vita has no L2/R2 (or L3/R3); the model masks them
(`get_unsupported_button_mask`), so a holding hand's trigger reaches no core button and
puts that hand's finger on the rear pad instead: on at 0.6, off under 0.35. It lands on
the tracked fingertip when that is over the pad, else on a rest spot on the hand's side
(`REST_X`, `REST_Z`), then follows the hand's movement measured off the UNCLAMPED
projection of its tip (a controller gripping the sides projects off the pad; clamped, its
movement was lost: the suite caught it). A hand that lets go of the Vita, or the machine
switching off, lifts its finger. `trigger_override` is the suite's seam.

### Motion

The accelerometer is RetroSystem's, for every handheld. The gyro is the model's
(`_physics_process`, `MotionSampler`, rad/s on libretro's axes x screen-right, y
screen-top, z out of the screen), through the netplay aux block like the GamePad's.

## Checked, and owed

- `psvita_tests` (56): every table, the overlay `.info`, the firmware paths, our row
  replacing the buildbot's, the touch pin, the touch routing (each surface off-centre, so
  a mirrored one reads wrong), both trigger fingers at once, hysteresis, the swipe, letting
  go, power off; mutation-tested (a mirrored pad: 5 red; one index for both hands: 3 red).
- `control_poke_tests` and `av_tests` list the Vita (its caps poke, its jack faces out).
- `DevTools/models/psvita_render_probe` (headless checks; windowed it photographs face,
  back, edges and a seated card into `probe_out/psvita/`, checked by eye 2026-12-02).
- `DevTools/cores/vita3k_boot_probe` (windowed, a scratch `--root`, `--rearmode=l2` the
  control) boots a game on the real core and taps the front (port 0) and the rear (port 1).
  2026-12-03 on the v1 Windows core: the core loads, logs `Rear touchpad: port 2's pointer
  (front: port 1's)` at WARN (the pin reaches it), installs the firmware from the `.pup`s
  and runs its loader at 60 fps. The LittleBigPlanet (PCSF00021) at hand is a **Vitamin
  dump, which Vita3K refuses** ("Archive must contain sce_sys/param.sfo"): a game needs a
  NoNpDrm dump (`.vpk`/`.zip` with `sce_sys/param.sfo`, or a `.pkg` with its zRIF).
  Firmware for it: Sony still serves `PSVUPDAT.PUP` 3.74 and the font package, matching
  `~/retrobios`' hashes (which lists them; the files are not in that checkout); the
  preinst package was not found, and the core says some games need it.
- **A game boots: LittleBigPlanet (USA, PCSA00017, a NoNpDrm `.zip` with `work.bin`)**,
  2026-12-02 on the v1 Windows core, `vita3k_boot_probe`, firmware + font package only (no
  preinst): the studio logos, the loader, then Sackboy in the opening area, a steady 60 fps
  at 960 x 544 for 300 s, no crash. The front tap and the rear swipe reached the core on
  their own ports (the probe's log); a frame that shows the GAME answering the rear pad is
  still owed (the opening changes on its own).
- **A ROM path with non-ASCII characters is "missing" on Windows, for every system**:
  libretro-godot's `WrapperEmuThread.cpp` checks `std::filesystem::is_regular_file` on a
  narrow `std::string`, which Windows reads in the ANSI code page, not UTF-8
  (`LittleBigPlanet™ PlayStation®Vita [...].zip` was refused; an ASCII hard link loaded).
  FIXED 2026-12-02 (libretro-godot `cab1c46`, `Utf8Path.hpp`: every string-to-path crossing
  goes through `PathFromUtf8`/`PathToUtf8`; `utf8_path_test`, with the old conversion as its
  control): LittleBigPlanet boots from its own name, 60 fps.
- OWED: the game answering the rear pad on a frame, the preinst package, the
  rear pad measured against a game that reads it, a headset's feel of the trigger on the
  back, the cameras and microphone (stubbed in the core), saves backed up, the Quest, a
  Vita game card body, the PCH-ZAC1 adapter brick, a detailed model.
