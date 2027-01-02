# libretro-godot architecture and dependencies

Moved verbatim out of `CLAUDE.md` on 2026-09-18; `CLAUDE.md` keeps the summary and links here.

## Architecture

### Multi-Instance Design (post-refactor)
Each `Libretro` GDExtension Node owns its own `Wrapper` instance and emulation thread. Multiple `Libretro` nodes can run simultaneously in the same scene, each with a different core/content. This replaced an earlier singleton design.

### Threading Model
Emulation runs on a dedicated `std::thread` owned by `Wrapper`. The main Godot thread communicates with it via a lock-free `ReaderWriterQueue` using a **command pattern** (`ThreadCommand` subclasses: `ThreadCommandCreateTexture`, `ThreadCommandInitAudio`, `ThreadCommandUpdateTexture`). The `Libretro` node's `_process()` drains this queue each frame.

Because libretro callbacks are static C functions, the correct `Wrapper*` is found via a `thread_local` pointer:
```cpp
// Set at emulation thread start, cleared at end:
thread_local Wrapper* t_current_wrapper = nullptr;

// All handlers and Core call:
Wrapper* w = Wrapper::GetCurrentThreadWrapper();
```
ThreadCommands that execute on the main thread carry an explicit `Wrapper*` and call `SetCurrentThreadWrapper` around their work so handler callbacks invoked during Execute() can also resolve the right instance.

### Key Classes (extensions/libretro-godot/src/)

- **Wrapper** — Per-instance emulation orchestrator. Owns the emulation thread, all handlers, the command queue, and a back-pointer `Libretro* m_libretro_node`. Exposes `GetCurrentThreadWrapper()` / `SetCurrentThreadWrapper(Wrapper*)` as static helpers for the thread-local pattern.
- **Core** — Dynamically loads a libretro core (`.dll` on Windows, `.so` on Linux/Android,
  `.dylib` on macOS) via `DynLib.hpp`, copies it to a temp directory for isolation, and
  binds all libretro callback function pointers. All callbacks resolve the current wrapper
  via `GetCurrentThreadWrapper()`.
- **Libretro** — The GDExtension Node exposed to GDScript. Instance methods only (`StartContent`, `StopContent`, `SetCoreOption`). Owns a `std::unique_ptr<Wrapper> m_wrapper`. Emits the `options_ready` signal via `NotifyOptionsReady()` (called from Wrapper across the thread boundary using `call_deferred`).

### Handler Subsystems
Each handler is owned by a `Wrapper` instance and manages one libretro subsystem:
- **VideoHandler** — Texture creation/updates, hardware rendering, rotation. It owns the
  HW-render contexts, and there are more than the software/Vulkan/OpenGL trio named
  elsewhere in this file: `VulkanContext` (with a `VulkanContextStub` for platforms
  without it), `D3D11Context` and `D3D12Context` on Windows, and `MacMetalLayer.mm` on
  macOS. `PixelSwizzle.hpp` handles the format conversions between them.
- **AudioHandler** — Audio stream generation and playback
- **InputHandler** — Per-port input state and joypad/mouse/keyboard mapping (Godot keycodes ↔ libretro keycodes). It does **not** read the global Godot `Input` singleton — there is not one reference to it in `InputHandler.cpp`. State is PUSHED in from GDScript, per port: `Libretro.SetJoypadState(port, buttons, alx, aly, arx, ary)` plus `SetJoypadTriggers(port, l2, r2)` (what a core asking for L2 or R2 as an analog button reads; 0, and every other button, is the button in full), `SetMousePosition`/`SetMouseButtons`, `SetKeyState`, `SetLightgunPosition`/`SetLightgunButtons`, `SetPointerIndexState` (multi-touch/IR), `SetAnalogLeft`/`Right`, `SetSensorAccel`/`SetSensorGyro` and `SetPortDevice`. So two `Libretro` nodes in one scene have entirely independent controller state, which is what lets one room hold several machines — and what lets netplay replay a remote peer's port without touching local hardware. The callers are `retro_controller.gd`, `pad_receiver.gd`, `wiimote.gd`, `handheld_input.gd` and `netplay_session.gd`. A held button is answered 1 or 0 (`ButtonMask.hpp`), never its bit: `input_state` returns an `int16_t`, which dropped the light gun's RELOAD (id 16) for as long as it returned the bit.
- **EnvironmentHandler** — Libretro environment callbacks (system dirs, VFS, disk control).
  `GET_USERNAME` and `GET_LANGUAGE` answer process-wide statics, `Libretro.SetUsername` /
  `SetLanguage` (2026-11-11; before that every core was told "DefaultUser" and English).
  `AppPrefs.apply_core_identity()` pushes them at boot, when OPTIONS > Systems > Player
  Name or Emulator Language changes, and when RetroAchievements reads or changes its
  saved username. Both start automatic: the name is the RetroAchievements username, else
  the desktop login (`USERNAME`/`USER`; nothing on the headset), else "Player"; the
  language is `CoreLanguage.for_locale(OS.get_locale())`, with en_GB deliberately read as
  plain English. A run copies the name as it starts (the core keeps the pointer); the
  language is read on every ask, so `PeekCoreOptions` follows it too.
- **OptionsHandler** — Core option parsing (v1/v2 formats), categorization, persistence.
  The `_INTL` forms take `us` and lay `local` over it by option key, value and category
  key, string by string, as RetroArch does. A translation is usually partial, and taking
  `local` alone (as it did until 2026-11-11, harmless only while every core was told
  English) would drop every option it leaves out. Checked with gambatte and flycast:
  33 and 89 options in English, Japanese and French alike.
- **MessageHandler** — Notification/message interface
- **LogHandler** — Log callback forwarding
- **CameraHandler** — `RETRO_ENVIRONMENT_GET_CAMERA_INTERFACE`, with the Godot-free
  `CameraStream.hpp` under it. libretro's camera is a PUSH interface: the frontend calls
  the core's `frame_raw_framebuffer`. So GDScript only leaves a picture
  (`Libretro.PushCameraFrame`, RGBA8, exactly `GetCameraFrameSize()`), and the emulation
  thread hands the core the newest one immediately before every `retro_run`.
  `IsCameraActive()` is the core having STARTED its camera, not having asked for the
  interface. Lives as long as its `Wrapper`, like `MicrophoneHandler`, and like it goes
  quiet in netplay: every peer's core is handed the same blank. The one consumer is the
  Game Boy Camera on mGBA (`gb-cartridges.md` §2x-cam).
- **RetroAchievements** — `RetroAchievements.cpp/.hpp`, backed by the `external/rcheevos`
  submodule, whose `src/`, `src/rcheevos/`, `src/rapi/` and `src/rhash/` trees are
  compiled straight into the extension (no external dependency). It hashes content by
  RetroAchievements' own console-specific rules rather than by plain file digest. The
  GDScript half lives in `RetroXR/Scripts/Data/ra/` (`ra_config`, `ra_consoles`,
  `ra_session`) and `RetroXR/Scripts/Net/ra/ra_http_bridge.gd`.
- **LinkCoordinator** — `LinkCoordinator.cpp/.hpp` + `LinkInterface.hpp`. A process-wide
  singleton joining two cores on one emulated wire; see §2g. Not per-`Wrapper`, unlike
  everything else in this list.

### Data Flow
```
GDScript UI → Libretro Node (instance) → Wrapper (per-node) → Core + Handlers → Libretro Core (.dll/.so/.dylib)
                                               ↑ ThreadCommand queue (ReaderWriterQueue) ↓
                                         Main thread (_process drains queue)
```

### A core that throws (2027-01-01)

A core says "I cannot go on" by throwing a C++ exception (MAME's `emu_fatalerror`: `SEGA 3D: Max polygon limit
exceeded` in Daytona, an unknown SHARC register in Midnight Run). Nothing caught it, so the whole app closed, on a Quest
and on a PC. It now costs that one machine: `Libretro.core_failed(message)`, `RetroSystem._on_core_failed` switches it
off, shows the core's own words on it, stops a netplay session it is in, and a cabinet goes back to its attract. A throw
during the load comes out of `content_load_failed`, as a refusal does.

- **Every call into a core is guarded**: the entry points are `CoreCall`s (`CoreCall.hpp`, called as the functions they
  are), and a callback the core handed over goes through `GuardCore("name", fn)`. Wrap a new one.
- **A core that failed is never called again**, its teardown included: no `retro_unload_game`, no last save (the file
  keeps the last periodic write, at most 10 s old), and its library, trampolines, handlers and render context are kept
  until the app closes (`Wrapper::KeepFailedRun`), since its own threads may still run. So each failure costs the memory
  of that game. The trampolines are disarmed: its threads find no machine.
- **What is not caught**: a bad memory access, `abort()`, and a throw on a thread the core started itself. Those still
  close the app.
- **`CoreGuard.cpp` leaves without unwinding the core's frames, and must.** Core and extension each carry a C++ runtime.
  An `__except` around a MinGW core ends the process after the first destructor (GCC resumes towards a handler of its
  own, and has none). A plain `catch` on Linux aborts in `_Unwind_SetGR` wherever libgcc is linked in statically, which
  ours is. So on Windows the filter `longjmp`s out, and on Linux and Android a frame written in assembly has a
  personality that does, while the unwinder is still searching. The message is read through the Itanium ABI's layouts:
  `catch (const std::exception&)` does not match another runtime's.
- **Closing the app must not run a failed core's static destructors** (`DynLib_Abandon`): they aborted every quit after a
  failure.
- Checks: `tests/core_guard_test.cpp` (no Godot), and `DevTools/cores/core_failure_probe` with
  `tests/throwing_core.cpp`, built with the compiler the real cores use (MinGW; an MSVC-only check passed while every
  MinGW core still took the app down). Judge it by the exit code too. A hardware-rendered core failing, and the two MAME
  games themselves, are OWED.

### What holds a core to its speed (2027-01-01)

`Wrapper::EmulationThreadLoop` has two waits. The BRAKE is the audio sink: a machine whose
sound is draining runs a frame when the mixer wants one. The CEILING is the declared fps, and
it is the only one left when no sound drains: a console with no lead to a television
(`RetroSystem._apply_audio_playing`), or a bare `Libretro` node in a probe.

**On a Quest `mupen64plus_next_gles3` up to v11 breaks the ceiling.** RetroXR's fork (branch
`retroxr`) had an old `libretro-common/libco/aarch64.c` that saves `x8`-`x15` where it means
`d8`-`d15`, the registers a callee must keep; the loop's frame length and margins live in
`d8`-`d12`, so after one `retro_run` they are the core's numbers. Measured in the bedroom on a
Quest 3 with Super Mario 64 in a real N64, that core and then the same with a newer
libretro-common's file (`parallel-gx2`'s), fps and new pictures a second:

| | v11 | v12 |
|---|---|---|
| on a television | 60 fps, 50 pictures | 60 fps, 59 pictures |
| no lead at all | 410 fps | 60 fps |
| lead pulled mid-game | 337 fps | 60 fps |

A Dreamcast (flycast) treated the same way holds 60 throughout. The room keeps 72 fps either
way, but the v11 game runs ahead five to seven times too fast while nobody can see it. The
file was replaced in **v12** (2027-01-01). Savestates were checked there with Mario Kart 64 and
Ocarina of Time: 21 round trips each, and a state v11 wrote loads in v12. `pcsx_rearmed` and
`ppsspp` carry the old file too, whether built or not.

**Open: Ocarina of Time on a television shows about 50 new pictures a second with either core**
(48-56 on v12, 48 on v11), and 59 on v12 with the lead out, so with the BRAKE its frames come
unevenly and two fall in one drawn frame. Nothing is refused by the ring. Not looked into.

### Heap pointer tagging (Android)
`RegisterTypes.cpp` turns off Android's native heap pointer tagging when the extension
loads (`mallopt(M_BIONIC_SET_HEAP_TAGGING_LEVEL, M_HEAP_TAGGING_LEVEL_NONE)`, API 31+).
With it on, `malloc` pointers carry a tag in the top byte but a signal handler receives
fault addresses without it, so a core that matches faults against its own memory never
claims them: flycast without nvmem died on its first write to a protected RAM page
(flyinghead/flycast#2498). RetroArch opts out in its manifest instead
(libretro/RetroArch#19280).

### GDScript Side
- **Where the scripts live** (`RetroXR/Scripts/`, one line per top-level folder):
  `Audio/` the microphone reader, listener and emitters; `Data/` stores, catalogues, paths
  and migrations (no nodes in a room); `Desktop/` the flat-screen hand, pad and window;
  `Effects/` one-shot visual effects; `Interaction/` grabbing, locks, pointer fit and
  seated collision; `Mods/` the mod loader and its API; `Net/` netplay, RomM, mod.io,
  RetroAchievements and the rendezvous; `Objects/` everything placed in a room (`systems/`
  the machines, `system_models/` their bodies, `controllers/`, `peripherals/`, `media/`,
  `cables/` with `link/` `ethernet/` `ilink/` `power/`, `audio/` the speakers and amplifier,
  `tv/`, `books/`, `room/`, `widgets/`, `highlights/`); `UI/` panels, the spawn menu and
  widgets; `XR/` the headset side (rig, hands, passthrough, focus mode). `boot_scene.gd`
  and `quality_manager.gd` sit at the root.
- `RetroXR/Scenes/BootScene.tscn` is `run/main_scene` on every platform. It enters
  `SceneManager.boot_room()`: the last room a transition brought the player to, recorded
  once its contents finished arriving (`room` in `user://scenes/prefs.json`), else the
  arcade on Android and the bedroom elsewhere. A room run directly (F6, a suite, a probe)
  is never recorded. The root is still readying its children when the boot
  scene's `_ready` runs, so the swap is deferred: a room's `_ready` runs inside the first
  `SceneTree.process`, after that frame's `xrWaitFrame`, not inside `SceneTree.initialize`.
- **Every room's root is an `XRInit`** (`Scripts/XR/xr_init.gd`, or a script extending it,
  as `passthrough_init.gd` does) with its `scene_id` set. That root marks the viewport
  `use_xr` and applies the headset's quality defaults; nothing before the room does, and
  any room can be the first of a launch. Passthrough's root was a plain `Node3D` counting on
  the arcade having done it, so a launch remembered in passthrough ran on a Quest with
  every frame empty (`OpenXR: No viewport was marked with use_xr, there is no rendered
  output!` each frame, the app alive at 72 fps): the 2026-10-21 "freeze when passthrough
  was the last environment". `scene_tests boot/` walks every room's root.
- **The room scenes at the `Scenes/` root are PascalCase on purpose** (`StarlightArcadeScene`,
  `BedroomScene`, `PassthroughScene`, and `BootScene`), unlike
  every other `.tscn`. `RoomCatalog` names them by path and mods and probes load them by
  path (the mod repo's `menu_probe.gd` loads `StarlightArcadeScene.tscn`), so a rename is a break, not
  a tidy-up: the arcade's was `MainScene.tscn` until the Starlight Arcade replaced it (2026-12-01), and every probe
  that loaded it was rewritten. New scenes are snake_case.
- `RetroXR/Scripts/Objects/systems/system.gd` (`RetroSystem`) — the per-machine controller every console, handheld and arcade cabinet runs on, one per machine in the room. Has `@onready var _libretro: Libretro = $Libretro` wired to a child `Libretro` node in the scene tree.
  Its concerns live in child components built in `_init` (so a bare `RetroSystem.new()` in a
  suite still answers): `SaveStateController`, `MemoryCardController`, `SystemAudio`,
  `ExpansionLaunch`, `SystemExpansions` (sockets, covers, the unit list), `SystemVideoLead`
  (the captive video-out lead; the `VideoChannel` records stay on the machine),
  `SystemCaptivePads`, `SystemPorts` (controller ports and USB sockets: what is seated,
  what the core is told, the per-port pad-type/pak options; `controller_ports()`),
  `SystemTray` (the disc drive: loader, lid, spin, the core's disk-control mirror;
  `disc_tray()`), and the five `ConsoleStorage`s (VMU, Sega CD, Saturn, 3DO, Xbox),
  which power-on, stop, a session's start and the first frame walk IN ORDER
  (`RetroSystem._storages`; a session stages only the Sega CD and Saturn ones, see each
  `stages_in_session()`). What other code calls BY NAME on the machine stays as a one-line
  forwarder; suites hold the component (`sys.controller_ports().controller_info`,
  `sys.disc_tray().open`) rather than reaching for the machine's privates, and the few
  private names the model packs' probes read (`_tray_open`, `_controller_info`,
  `_accepts_plug`, ...) are kept as forwarding properties/methods. The by-name contracts with no base class are written down as lists:
  `NetMachine` (what NetplaySession calls on RetroSystem/GbPrinter/VmuCard) and
  `AvSourceContract` (what a set calls on a console/VCR/DVD); `system_tests contract/`
  checks the scripts against them. Which power method to call is documented on
  `RetroSystem.power_on` (`toggle_power` is the netplay-aware one).
  `RetroSystem.stale_libretro_methods()` asks ClassDB once per process whether the loaded
  extension binds every Libretro method the scripts call, and logs a STALE build loudly.
- `RetroXR/Scenes/Objects/system.tscn` — the base machine scene. Contains a `Libretro` child node. Its `unique_id` is the value 4000000010, but Godot writes it SIGNED, so the file reads `unique_id=-294967286` — grep for that, not for the decimal above.
- **What a snap zone holds collides with NOTHING** (`pick_up` freezes it, mask 0, and a
  grab driver drags it), so anything standing out of a LOOSE body went through the table:
  a Transfer Pak under an N64 pad sank 2 cm while staying attached (2026-10-23).
  `SeatedCollision.lend(host, guest, zone)` on the zone's `has_picked_up` puts inset copies
  of the guest's shapes on the host (and collision exceptions with every body they stand
  for); `withdraw` on `has_dropped`. Nesting re-lends upward (a cartridge in a pak in a
  pad). Wired: `N64PakPort`, the Transfer Pak's bay, a console's plain cartridge deck, the
  DS Slot-2, every MOUNT_ABOVE expansion in whichever socket holds it (lent in
  `RetroExpansion._bind_host`, taken back in `_unbind_host`, so a direct unbind cleans up
  too) and the cartridge in its own bay, a console standing on a MOUNT_BELOW unit (the
  64DD carries the console), the 32X spacer, a Wii Remote's and a MotionPlus's extension
  port, and the VMU/Memory Unit slots. A socket with nothing else to do uses
  `SeatedCollision.follow(host, zone)`; `withdraw_zone` takes back by zone for a
  `has_dropped` that does not say what left. **Move the zone BEFORE lending**: the pose is read
  once, so a bay moved afterward (`_seat_on_floor`, for a cartridge shorter than the unit's own) left
  the copy standing proud, and a ray from above took the 32X instead of the cartridge (2026-12-21,
  `bay_tests` `cartdrop/`). **Copies alone are not enough under Jolt**: manifold reduction keeps the
  four contact points spanning the most area per floor, the corners of the host's shell,
  and the part hanging under the middle loses its points. Jolt reduces only for a body
  reporting no contacts, so a lending host gets `max_contacts_reported >= 1` and its own
  value back when it lends nothing. `bay_tests pak/` and `cartdrop/` drop the body
  part-down onto a floor; both mutations (copies off, reduction on) go red. Without the
  copies a Super Famicom turned over sank its Super Game Boy's cartridge 12 cm.
  The other way reduction goes wrong: pruning (`PruneContactPoints`) ranks a point by the
  DISTANCE between its pair, which is the same for a gap as for a depth, so a compound
  piece ending within the 20 mm speculative distance above a surface takes the points
  from the pieces touching it; the body sinks until that piece touches and stays there,
  under the 20 mm penetration slop. `xenu.panasonic` 1.0.5 sat 15-19 mm into every table
  (fixed in 1.0.6; the rule for authors is in `docs/modding.md`, under cabinets).
- GDExtension registration at `MODULE_INITIALIZATION_LEVEL_SCENE`.

### Handheld screens: self-lit or lit by the room (2026-10-30)

`RetroSystemModelHandheld._update_screen()` picks the panel's material every frame from
`screen_self_lit()`. Machines whose real panel was a reflective LCD with no light set
`_reflective_lcd = true` in `_init` (Game Boy, GBC, GBA both models, Neo Geo Pocket,
WonderSwan, Pokemon mini, Supervision): their screen is LIT BY THE ROOM
(`screen_pixel_aa_lit` / `gameboy_lcd_lit`, or `picture_material_lit` for the GBA's
null-shader path) unless that machine's own "Self-Lit Screen" is on: the System tab of
its menu (point + menu button), under Ignore Gravity, off by default, shown only where
`has_screen_glow_switch()`, saved per object as `screen_glow: true` (absent = off),
not on the wire. Backlit machines (Game Gear, Lynx, PSP, DS/3DS) and the Virtual Boy
never set it. A room-lit panel also turns its
`ScreenCastLight` off. A subclass that replaces `_lcd_shader` must replace
`_lcd_shader_lit` with its pair; each pair shares one `.gdshaderinc` (the colour), the
two `.gdshader`s differ only in render_mode.

The GBA SP has its own light (`LightButton`, a VRButton over the stand-in's cap between
the screens, so it works by pointer and with "Press by Touch" off): on by default,
it overrides `screen_self_lit()` and offers no "Self-Lit Screen". Saved per object as
`screen_light: false` (absent = on); cosmetic, not on the wire. `system_tests screen_lit/`.

### A tip goes away once its verb is used, so every row is counted (2026-12-25)

`HeldHint` stops showing a row after three uses of what it teaches (`LEARNED_AFTER`), at most one a hold, kept in
`AppPrefs.hint_uses`. **Nothing counts by itself: the code that performs the verb calls `note_used` / `HeldHint.note_on`,
or `note_turned_on` for a turn (a use once a hold adds up to 20 degrees).** The turn, catch, push-out and footprint rows,
the drumstick's and guitar's, the memory cards', the Pico pen's and the AV switch's were declared and never counted, so
they came back on every grab for ever. `held_hint_tests scan/` fails on a row nothing counts.

- A verb worked by a different control in a headset and on a desktop has an id for each (`rotate_yaw_vr` / `rotate_yaw`),
  or learning one retires the other unseen. The desktop ids are also `DesktopPad.PAD_ROWS`' keys: never rename them.
- A row not shown on that object counts nothing (`_ever_shown`), so a site may note both ids.
- `function_pickup.gd` and `ray_floor_preview.gd` must not name `HeldHint` (a load cycle): the pickup emits `ray_turned`
  and `has_transferred`, which `HeldObjectPhysics` counts, and the footprint finds the node by name.
- Each use is logged (`[Hint] rotate_yaw_vr used, 2 of 3`). A suite sets `HeldHint.persist_uses = false`.
- Known limit: a tip for something the player never does stays until they do it.

### Loose objects fall and fly as real ones do (2026-12-02)

Every loose body used to carry `linear_damp = 5` / `angular_damp = 8` (from the initial commit):
a terminal speed of g/5 = 2 m/s, a throw dead in 0.2 s, spin gone in 90 ms, `bounce = 0` and every
cart and disc at Godot's default 1 kg. That is what made tossing anything feel rigid. Now the media,
controllers and paks, hand-held peripherals, consoles, expansions, covers, stands and cells carry:

- **No air drag**: `linear_damp` 0, `angular_damp` 0, except things that ROLL (discs, LPs, cells:
  `angular_damp` 0.4, because Jolt has no rolling resistance and a disc on its edge rolls for ever).
  Sleep (0.15 / 0.1 in `project.godot`) is what settles a thing at rest, not drag.
- **Plastic surfaces**: friction 0.4, bounce 0.25 (discs 0.35 / 0.3); rubber feet 0.9 / 0.1 (console
  stand, GamePad cradle, sensor bar), consoles and the keyboard 0.6 / 0.1, a book 0.5 / 0.05, cells
  their own 0.7 / 0.1. **Godot's Jolt takes the LOWER friction and ADDS the bounces** (clamped to 1,
  `modules/jolt_physics/spaces/jolt_space_3d.cpp`), not Jolt's own sqrt/max: every room surface is
  bounce 0, so the object's own value is the whole bounce, and its friction is what it gets on any
  surface of 0.4 or more.
- **Real mass**: a cart is its `MediaDimensions` box at 500 kg/m³ (`RetroCartridge.SHELL_DENSITY`,
  a hollow shell with a board: NES 137 g, 32X 70 g, GBA 9 g), a game disc 1.2 mm of polycarbonate
  over its diameter (`RetroDisc._apply_system_size`), fixed ones in their scenes. A light thing no
  longer counts as a `HeldObjectPhysics` lift-out SUPPORT (`LIFT_SUPPORT_KG` 1.0): every cart did.
- **`continuous_cd`** on all of them: at 90 Hz a 10 m/s throw moves 11 cm a tick.
- **Throws**: the headset hand averages 7 physics ticks (xr-tools `velocity_samples`, a local patch;
  was 5), the desktop hand now throws too (`DesktopPickup._throw_averager`: under 0.4 m/s is a
  set-down, capped 6 m/s / 12 rad/s; a floor placement, a snap zone or the companion slot still
  release at rest).

Left damped on purpose: cords and plugs (their damping is part of the rope tuning, `rope.md`), the
poster and printer paper (paper does fall slowly), a power brick's plugs that
hang on its cords (the ADAPTER itself, whichever body its form makes it -- a brick's Body, a wall
wart's WallPlug, the N64 module's DcPlug -- is loose: `PowerBrick._loosen`, 0.6 / 0.1, `power_tests`
`brick/`; it was missed because the scene's root is a Node3D, 2026-12-07), the arcade bays and the captive arcade gear (its cradles and `_wake_if_hung` are tuned around it).
**TVs and monitors are loose too since 2026-12-17** (`tv.tscn`: no drag, `continuous_cd`, rubber
feet 0.6 / 0.05): a set weighs a CRT's 230 kg/m3 of its collision box (`RetroTV.update_mass`, after
the cabinet is worn and on every resize, as the cube of `scale_factor`, 2-80 kg; an Amiga 1080 is
10 kg); they kept 5 / 8 and Godot's 1 kg, falling at 2 m/s.
**Furniture is loose too since 2026-12-18** (every `Scenes/Objects/furniture/` root: no drag,
`continuous_cd`, its wood or cushion 0.9 / 0): it kept 6 / 9 (the table 5 / 8), a 1.6 m/s terminal
speed and a throw dead in 0.15 s; its masses were already real (a 1.5 kg zabuton to an 85 kg wall unit).
What it carries is let go with its velocity (`CarryContents`). `loose_physics_tests` `furniture/`.
**So are the appliances and the robot gamer since 2026-12-18** (the A/V switch and Satellaview
selector, the cassette, CD, DVD and record players, the VCR, speakers, subwoofer, stands, amp, storage box):
no drag, `continuous_cd`; the six that weighed Godot's 1 kg have a real one (a deck 4.5 kg, a CD player
3.5, a DVD player 2.5, a turntable 6, a VCR 4, the box 0.4). `loose_physics_tests` `appliance/`.
`DevTools`/mod scenes set their own. `loose_physics_tests` holds the line: a real cartridge dropped
1 m lands at gravity's speed, clacks, sleeps, and a 3 m/s throw carries 1.27 m (with the old drag:
1.87 m/s, 0.54 m).

## Dependencies

- **Copy All Errors 1.0.1** — MIT editor plugin in `RetroXR/addons/copy_all_errors/`,
  enabled in `project.godot`. Adds Copy All to Debugger > Errors. Vendored from
  https://github.com/smartmita/godot-copy-all-errors at `6d0ea8e2927a7fe1d96d4e708453869d4cfcf422`.
- **godot-cpp** (submodule, 4.5 branch) — Godot C++ bindings
- **SDL3** — On Windows: core DLL loading (`DynLib.hpp`) + the OpenGL HW-render window. On Linux: the OpenGL HW-render window only (core loading uses `dlopen`); linked against the system `libSDL3.so.0` by soname, headers from `extensions/libretro-godot/external/SDL3/`. Not used on Android (`dlopen` + EGL via `DynLib.hpp`).
- **libretro-common** — Reference implementations for VFS, audio conversion, etc. (`extensions/libretro-godot/external/libretro-common/`)
- **rcheevos** (submodule, `extensions/libretro-godot/external/rcheevos/`) — RetroAchievements support, compiled into the extension. Carries no external dependency of its own.
- **Vulkan-Headers** (submodule, `extensions/libretro-godot/external/vulkan-headers/`) — headers for the Vulkan HW-render path.
- **moodycamel::ReaderWriterQueue** — Lock-free SPSC queue for cross-thread communication
- **godot-xr-tools v4.5.1 — FORKED IN PLACE, not a vendored drop-in.** VR locomotion,
  interactions, finger poses (`RetroXR/addons/godot-xr-tools/`). `plugin.cfg` still
  says 4.5.1 and it is no longer that: 30 commits have landed on it here, 59 files,
  +2841/-381, in snap_zone, player_body, the grab driver and pickable teardown —
  the local patch behind `function_pickup._on_grip_pressed` asking a controller
  whether it wants the grip, the snap zone releasing what it holds when it leaves
  the tree, and the `_property_get_revert` returns Godot 4.7 made mandatory.
  **Dropping a fresh upstream copy over this silently reverts all of it**, and the
  symptoms are grabs and teardown, which no headless suite covers. Diff before
  upgrading: `git log --oneline -- RetroXR/addons/godot-xr-tools`.
  **The player body stands its feet where the VIEW's height puts them, never lower**
  (2026-12-07): the capsule's `player_height_min` (0.4 m on the rig) used to set the
  feet too, so a head under it — a headset taken off and set down, or reporting a
  pose at the floor while off — stood the feet up to 0.4 m under the floor and the
  player fell for ever once it went back on. A capsule still growing on open ground
  is seated by the height it is growing to (it hung, dropped and dipped the view
  30 cm); under a ceiling it hangs as upstream does. A body that falls
  `FELL_OUT_DISTANCE` (30 m) below its last floor anyway is put back there, logged
  `[PlayerBody] fell …`. **One that has not stood on a floor since the room opened goes back to the spawn**
  (2026-12-26; it had no last floor, so it fell for ever: a Quest whose tracking restarted as the room opened).
  Either way it is the FEET that are put back, the origin moved aside for it: with the head meters from where it
  was over the same origin, the origin alone stood the body outside the room again. The Height Offset still works by standing the feet under
  the floor (the floor lifts the view), capped by `player_height_max` (2.5 m: +1.0
  gives a 1.6 m head +0.8). `player_body_tests`.
- **vlc-godot** (libVLC) — the `VlcPlayer` GDExtension; single video backend for both the DVD
  player and the VHS/VCR. Replaced `eirteam.ffmpeg` (dropped 2026-07-14; libVLC also does x265).
- **godot-pdfium** (PDFium) — the `PDFRenderer` GDExtension for rendering PDF pages (books) to
  Godot `Image`s. Prebuilt `libpdfium` from bblanchon/pdfium-binaries.
- **surround-godot** (FreeSurround) — the `SurroundDecoder` GDExtension, a Dolby Surround /
  Pro Logic II matrix decoder, plus the `SurroundAudio` factory singleton another extension
  reaches it through. GPL-2.0-or-later, vendored from Dolphin's copy, which is why it is an
  extension of its own rather than part of MIT-licensed `libretro-godot`. See §2r.

## Code Conventions

- C++latest standard (MSVC on Windows), C++20 (GCC/Clang/NDK elsewhere)
- Debug logging via `Log`, `LogOK`, `LogWarning`, `LogError` macros
- Libretro option data exposed to GDScript as `LibretroOptionCategory`, `LibretroOptionDefinition`, `LibretroOptionValue` objects
- Callback-based design throughout (video_refresh, audio_sample, input_poll, environment)
- All static libretro callbacks resolve their `Wrapper*` via `Wrapper::GetCurrentThreadWrapper()` — never store a raw global pointer
- `call_deferred` used when Wrapper needs to signal back to the `Libretro` node on the main thread (e.g. `NotifyOptionsReady`)
