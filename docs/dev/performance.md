# Screen rendering and frame-transfer profiling

The fast CRT tier now covers ordinary TVs, packed/stereo screen windows, VHS
and analog static. QualityManager.crt_fast selects it (the mobile default);
desktop retains the full tier. Source signal code is shared by both variants,
including VHS effects, packed regions, stereo selection and OSD. The fast tier
uses unshaded glass, an opaque alpha-scissor corner and the existing mobile
mask/beam stage. Packed windows use four clamped minification taps rather than
nine; no tap may sample an adjacent packed screen.

## A tube is drawn from its front only

All eight shaders a set can wear on its glass (crt_effect, screen_window,
vcr_effect, tv_static and their _mobile twins) are cull_back. They were
cull_disabled until 2026-10-14, and a deep tube showed its picture from behind:
standing at the side of the Panasonic CT-20D10B (xenu.panasonic, a 24.9 mm
tube; the stock one bulges 9 mm), the far part of the picture lay over the near
part.

The full tier blends its rounded glass edge (ALPHA), which puts the screen in
the transparent pass. Nothing there writes depth, and one mesh's triangles are
drawn in index order. Past the angle at which the far edge of the tube turns
away (about 76 degrees off axis on that tube) its back faces were painted
straight over the near half's front faces. It shows from ONE side only, the
side whose far triangles come later in the index buffer, and over part of the
height only. The fast tier is opaque, so depth hid it there except through a
scissored corner.

A tube bulges toward the viewer, so its front faces never overlap one another:
with the back ones culled there is nothing left to sort, and no depth prepass
is needed. A new stage shader has to cull back too. av_tests "display/a tube is
drawn from its front only" holds the eight to it. A cabinet's own tube mesh has
to be wound facing out, or it is now not drawn at all.

DevTools/av/tv_side_view_probe (windowed) is how it looks and the check that can
fail: --picture=quarters photographs four colour bands from steep angles on
both sides and fails when a row meets them out of order or skips one. Restoring
cull_disabled fails it at -88, +86 and +88 with 11 to 95 rows out of order, on
crt_effect, screen_window and vcr_effect alike. Four things it had to learn:

- Two bands cannot show the fault. The far half lands beside what can be seen
  of itself and reads as one run. It takes the far QUARTER over the middle.
- A skipped band is the fault too: the blue left after the yellow is one pixel
  wide at 86 degrees.
- The tape's tracking line drags one row sideways, a different row each frame.
  The VCR leg runs with effect_amount 0.
- The stock cabinet's bezel caps are green, blue and yellow and stand in front
  of the bottom of the tube from the side. The checking leg hides them. A deep
  bezel (crt_plain) hides the whole tube at 88 degrees, which is no fault.

screen_window is shared with the DS/3DS panels, the Virtual Boy's lens quads
and the VMU's LCD. Those are flat quads placed by code with +Z facing out; the
DS and 3DS were photographed with the culled shader and both panels still draw.

## Compare shaders

Stage the isolated project as described in Tools/crt_bench/README.md. Run
with --visual for appearance comparisons, --visual --pair=reference,current
for the strict identity check, or --contracts for packed-screen isolation and
OSD assertions. The mobile/full comparison differs by design and is not a
pass/fail appearance test. Inspect the saved images.

Pass --wrapper=screen_window, --wrapper=vcr_effect or --wrapper=tv_static
for the repeated GPU timing experiment. Results are timings_<wrapper>.json.
Metadata identifies mono desktop versus stereo OpenXR; desktop results do not
predict Quest timings. Run GPU experiments sequentially without another game
or GPU capture running.

## Native transfer counters

Rebuild libretro-godot. SetVideoTransferProfiling(true) enables per-instance
counters; GetVideoTransferStats() returns cumulative calls, total_ms and
max_ms per stage. SetVideoTransferProfiling(false) stops collection. No clocks
or log formatting run on the normal disabled path. Snapshots are approximate
while an emulation-thread sample is finishing; use multi-second windows.

| Stage | Meaning | Thread |
|---|---|---|
| readback_total | The readback (Vulkan/D3D11/D3D12 `ReadbackToPixels`, `GlReadback::Read`) CPU wall time, including synchronization and early returns | Emulation |
| readback_wait | Fence waits inside readback_total, including the previous submission | Emulation |
| readback_copy | Mapping, allocating/copying/swizzling and unmapping inside readback_total | Emulation |
| texture_update | CPU Image update/flip and ImageTexture.update call for queued frame updates | Main |

Wait and copy are subsets of total; do not add them to total. Readback attempts
can include deliberately blank fields or failures; copy and texture-update
counts can be lower. texture_update is CPU API time, not GPU upload completion,
and excludes initial texture creation. These counters do not time retro_run or
the room renderer. They accumulate over the VideoHandler lifetime.

For a room capture, place this one-shot JSON in user://vrsprobe.cfg (or the
Quest external files path documented in quality_manager.gd):

~~~json
{"after": 400, "profile_transfers": true, "report": 72}
~~~

[VRSProbe] transfer lines report interval averages per readback attempt and
per main-thread texture update, alongside viewport GPU/CPU measurements. New
Libretro nodes join automatically. The first interval establishes a baseline.
The config is consumed and no graphics preference is saved.

DevTools/perf/video_transfer_probe.tscn measures a single real core with
--root=<isolated core root> --core=<name> --rom=<path> [--warmup=5] [--seconds=15].
The supplied root must contain cores/ and any required system/ firmware. Copy
core options and firmware into scratch storage first: cores write settings
and saves into this root. The probe prints a JSON result and fails if content
fails to load or no texture updates occur. It requires a GPU and real content
and therefore belongs in Tools, not Tests.

## Desktop measurements, 2026-10-12

Godot 4.7.2, NVIDIA RTX 5070 Laptop GPU, Mobile renderer, mono 512x512,
nine screens at one metre, 2x MSAA. Each result is the median of three run
medians (AB, BA, AB), with 30 warmup and 120 sampled frames per run.

| Stage | Full GPU ms | Fast GPU ms | Reduction |
|---|---:|---:|---:|
| Packed window | 0.034 | 0.024 | 29% |
| VHS | 0.031 | 0.025 | 19% |
| Static | 0.029 | 0.023 | 21% |

These are tiny isolated desktop workloads, not whole-room FPS gains or
Quest results. The full 600-sample/multiple-distance run exceeded its time
limit; only completed --quick runs are reported here. Raw samples and GPU
metadata: [desktop-fast-stages.json](../../Tools/crt_bench/results/2026-10-12-desktop-fast-stages.json).

A sequential PCSX2 Vulkan capture (Ace Combat 04, five-second warmup,
15 seconds measured) recorded 899 readback attempts and 472 copied/uploaded
frames. Mean CPU wall times: readback 0.552 ms per attempt, fence waits
0.475 ms per attempt, mapping/copy 0.054 ms per copied frame, and texture
update 0.186 ms per upload. Fence waits dominate the measured readback
path. The thread and subset caveats above apply; no zero-copy change was
made. Player core settings and saves were isolated in temporary storage.

### Every hardware frame is read back ASYNCHRONOUSLY (2026-12-11)

`glReadPixels` into client memory made the emulation thread wait for the
frame's whole GPU work every frame (on the Quest's tiler, all of it).
`GlReadback` (libretro-godot) queues each refresh's read into one of two pixel
buffer objects behind a fence and shows the PREVIOUS frame's buffer: one frame
of display latency. A duplicated refresh (NULL data) hands over the frame in
flight; a netplay replay discards it. A GLES2 context, a GL without buffer
mapping or sync objects, or `XENU_SYNC_READBACK=1` keeps the synchronous
read (`[GLReadback]` logs which and why). On Android the variable can be set
from the probe (`--env=`); on Windows set it in the shell, since the
extension's `getenv` reads the C runtime's copy, which `OS.set_environment`
does not reach.

Measured with `DevTools/perf/video_transfer_probe` (mupen64plus_next,
GLideN64, 20 s after a 10 s warmup; the core runs past 60 there, so frames
are throughput):

| | synchronous | async |
|---|---|---|
| Quest 3, Ocarina of Time, two runs each: fps | 292, 295 | 383, 395 (+32%) |
| Quest 3: readback per frame | 1.19 ms | 0.38 ms |
| Desktop, Super Mario 64, `XENU_UNTHROTTLED=1`: fps | 785 | 856 |
| Desktop paced: readback per frame | 1.05 ms (max 6.5) | 0.17 ms (max 0.44) |

The saved frames (`--save=`) came out upright with correct colors either way.
On the Quest the probe runs as its own package (preset "Quest transfer probe",
`com.xenu.retroxr.vtprobe`) and reads its arguments from `user://transfer.cfg`;
copy the core and ROM into that package's files (its own `user://`), and
`pm grant` it CAMERA/RECORD_AUDIO/POST_NOTIFICATIONS first, or its first
launch leaves a permission dialog that blocks every later launch ("a
Reprojected OS dialog is currently showing").

**ParaLLEl-RDP is unusable on a Quest**: 0.65 fps after a 60 s warmup
(`--opt=mupen64plus-rdp-plugin=parallel`; the core warns the Adreno 740 has no
`VK_EXT_external_memory_host`, and the core forces the LLE RSP with it).
GLideN64 stays the Quest's renderer. Angrylion (software, threaded) ran the
same game at 84.6 fps there, so a cartridge-less 64DD boot, which GLideN64
cannot draw, is pinned to Angrylion on the Android builds and to ParaLLEl on
desktop Vulkan (`ForcedCoreOptions.disk_drive`). Until 2026-12-11 both mupen
pins compared the core to `"mupen64plus_next"` only, so on a Quest
(`mupen64plus_next_gles3`) neither applied: its 64DD went black and every N64
had the Expansion Pak. `ForcedCoreOptions.is_mupen64plus_next` takes every
build's name. A real 64DD disk on the Quest is still OWED.

**Vulkan, D3D11 and D3D12 work the same way** (they used to wait for their own
copy: Vulkan on the submit's fence, D3D11 in `Map`, D3D12 on an INFINITE
event). Each refresh copies into one of two staging slots and reads the other.
`XENU_SYNC_READBACK=1` (`ReadbackMode.hpp`) makes all four wait for and return
the frame they just copied, the control leg; each context logs which at init.
A duplicated refresh shows the copy in flight, a muted replay drops it
(`VideoHandler::FinishInFlightFrame`).

- **Vulkan** now reports TWO sync indices (`get_sync_index_mask` 0x3, was 0x1),
  and the index moves on at every refresh. Each index has its own command
  buffer, fence and staging buffer. A refresh submits into the current index's
  slot, reads back the other's (waiting for it), and only then moves on, so by
  the time a core draws at index i everything the frontend last submitted at i
  has finished: RetroArch's guarantee, which cores that never call
  `wait_sync_index` depend on. `wait_sync_index` waits on the current index's
  fence. The copy's command buffer ALWAYS ends in a barrier out of the
  transfer stage now (it used to only when a layout restore or ownership
  transfer was due): with no CPU wait, a core drawing every frame into one
  GENERAL image would otherwise overwrite it under the copy.
- **D3D11** copies into one of two staging textures, `Flush`es so the copy
  starts now, and maps the other; the immediate context orders the hazards.
- **D3D12** records onto one of two allocators and readback buffers, each
  with the fence value its copy signals; the core's own transition out of
  `COPY_SOURCE` orders its next draw after the copy. Waits are bounded (2 s).

Measured the same way (readback per frame, async vs sync; fps unthrottled):

| | readback ms | fps |
|---|---|---|
| Quest 3, flycast Vulkan, Quake III, two runs each | 0.19 vs 0.87 | 167-168 vs 166 |
| Quest 3, mupen GLideN64 (GL), again with the shared switch | 0.39 vs 1.19 | 399 vs 293 |
| Desktop, mupen ParaLLEl-RDP Vulkan | 0.04 vs 0.34 | 467 vs 398 |
| Desktop, flycast Vulkan | 0.07 vs 0.38 | 294 vs 292 |
| Desktop, flycast D3D11 | 0.19 vs 0.57 | 294 vs 285 |
| Desktop, Dolphin D3D12, Mario Kart: Double Dash!! | 0.13 vs 0.46 | 146 vs 153 (one run; varies by scene) |

flycast and Dolphin are CPU-bound, so the saved time is headroom rather than
frames. Every async frame saved (`--save=`, the Quest's pulled with `adb
exec-out`, never `adb shell cat`, which mangles a binary) came out upright with
correct colors. `--api=vulkan|d3d11|d3d12|opengl` sets what
GET_PREFERRED_HW_RENDER answers. Not yet run: a GL core on Linux, a Vulkan
core that renders through Dolphin's surface path, netplay rollback on a
hardware core, and a headset look at a moving picture.

### Frames that never leave the GPU: the shared frame ring (2026-12-11)

Before this, every hardware frame went GPU -> CPU -> GPU: copied into host
memory, converted, and uploaded again through `ImageTexture.update`. Measured
on a Quest 3 before the change, what that trip cost a running machine a frame:
emulation thread map + convert 0.10-0.13 ms (`readback_copy`; flycast's NEON
BGRA swizzle 0.108 ms, GLideN64's memcpy 0.105, so the conversion itself is
free); main thread `update` call 0.02-0.03 ms; Godot's own upload about 0.04 ms
of GPU and 0.01 ms of CPU an extra 640x480 frame
(`video_transfer_probe --upload-bench=0,1,4`: 13.94 ms frames at 72 Hz with one
upload a frame, 13.88 with four).

**Now, on a Quest, the frame is copied on the GPU into a texture Godot samples
directly** (`SharedFrameRing`, libretro-godot):

- **Godot's device owns the images.** `SharedFrameRing::Build` allocates 7
  slots (`kSlots`) on GODOT's VkDevice (`RenderingDevice.get_driver_resource`) with memory
  exportable as an opaque fd (`VK_KHR_external_memory_fd`, which Godot enables
  when offered: the Quest's Adreno 740 has it), wraps each with
  `texture_create_from_extension` in a `Texture2DRD`, and exports one fd per
  slot. The images are R8G8B8A8_UNORM, MUTABLE with UNORM + sRGB listed (Godot
  samples colour through an sRGB view), optimal tiling, dedicated allocations;
  the producer's import must describe them identically.
- **The producer imports them.** A Vulkan core's device
  (`VulkanContext::ImportRing`; the device is created with the external-memory
  extensions on all three negotiation paths, `s_AppendFrameSharingExtensions`)
  copies (`vkCmdCopyImage`, RGBA8 UNORM/SRGB) or blits (BGRA8 UNORM, the 10-bit
  UNORMs) the core's image into a free slot, ending in SHADER_READ_ONLY; other
  formats (sRGB BGRA, SNORM) keep the host path, as a blit would decode an sRGB
  image and darken it. A GL core (`GlReadback::ImportRing`,
  `GL_EXT_memory_object_fd`, present on the Quest's GLES) blits FBO 0 into the
  slot with a Y flip, so every slot is top-down.
- **One frame later, as the async readback.** The fence of the copy is waited
  a refresh later; then the slot is shown (`VideoHandler::ShowShared`, a
  main-thread command) and `GetVideoTexture()` returns that slot's Texture2DRD,
  a different object from frame to frame (callers re-read it every frame
  already). A slot replaced on screen is free only once Godot has drawn
  `frame_queue_size + 2` more frames (at once if it was replaced before a frame
  was drawn with it); with none free the frame is not published.
- **Seven slots, and a core's fps does not show one too few** (2027-01-01). A
  slot waits 4 drawn frames after it is replaced, and one more is shown, one
  posted and one being written: 4 + 3. The ring shipped with 4 (2026-12-11), so
  a 60 fps core on a 72 Hz headset found no free slot for about 40% of its
  pictures, which were dropped without a word while every counter read 60 fps.
  Measured on a Quest 3 in the bedroom, NEW pictures a second (a changed
  `GetVideoTexture()`), 4 slots then 7: Quake III on flycast **35 -> 59**, a real
  N64 on a television (Super Mario 64) **30 -> 50**; the room 72 fps in both. The
  N64's other ten had a slot and were replaced before the headset drew them, by
  its core's own uneven pace: with that core fixed (v12) it shows **59**, though
  Ocarina of Time still shows about 50 (`architecture.md`, "What holds a core to its
  speed"). A slot is width x height x 4 bytes: 3.7 MB more in all at
  640x480, 11 MB at 1280x720. The bookkeeping is `FrameSlots.hpp`, free of Godot,
  and `frame_slots_test.cpp` runs it at every pair of rates (4 slots its
  control); `GetVideoTransferStats()["shared_ring"]` counts `pictures` and
  `no_slot`, and `[SharedFrames] ... pictures never shown` is logged every 10 s
  while one in twenty or more is lost. Judge this path by new pictures, never by
  `GetFrameCount`.
- **Threads.** The ring is built and freed on Godot's RENDER thread
  (`SharedFrameRing::OnRenderThread`, through `call_on_render_thread`): a Quest
  renders on a thread of its own as desktop does (`thread_model` 2; on the main
  thread `is_on_render_thread()` is false, measured), and `RenderingDevice`
  refuses every other thread. The savestate readback queues the same way and
  waits with `RenderingServer.force_sync()`. Retired images go on a list freed
  a few frames later from any machine's `_process`, never at once (Godot may
  still be drawing with them). A retiring ring detaches its Texture2DRDs first,
  or a material still holding one binds a freed texture ("not a valid
  texture").
- **D3D11/D3D12 on Windows: the other direction** (2026-12-11). D3D shares a
  texture only as an NT handle IT makes, which Vulkan imports but cannot make, so
  the CORE's device owns these slots: `D3D11Context`/`D3D12Context::
  CreateSharedSlots` makes four TYPELESS textures (`SHARED_NTHANDLE`; a shared
  committed resource), `SharedFrameRing::BuildFromHandles` imports them into
  Godot's device (`VK_EXTERNAL_MEMORY_HANDLE_TYPE_D3D11_TEXTURE_BIT` /
  `_D3D12_RESOURCE_BIT`, which needs `VK_KHR_external_memory_win32`: RetroXR's
  engine patch `external-memory-win32` requests it) and closes the handles, and
  the core copies each frame into a free slot (`CopySubresourceRegion` + an event
  query; `CopyTextureRegion` between COMMON/COPY_DEST barriers + the fence). The
  ring is made in the frame's own family, R8G8B8A8 or B8G8R8A8 (flycast's D3D11
  is BGRA; Godot samples B8G8R8A8 natively), from the first frame's format. The
  D3D device is created on GODOT's GPU, matched by adapter LUID
  (`SharedFrameRing::GodotLuid`, asked of the render thread): on this laptop the
  default adapter need not be the RTX that Godot draws on.
- **When it is not used**, frames take the async host path as before: Vulkan and
  GL cores on Windows (Godot's device has no `external_memory_fd` there; they
  would need OPAQUE_WIN32 exports, not done), a rotated frame (a blit cannot
  turn it), a Vulkan core whose device dropped the extensions (flycast's own
  `VkCreateDevice` ignored `required_device_extensions` until RetroXR/flycast
  `483691a14`, released as `retroxr-flycast-libretro-v14`), an engine without the win32 patch, GLES2,
  and `XENU_NO_SHARED_FRAMES=1` (the A/B switch) or `XENU_SYNC_READBACK=1`.
  `[SharedFrames]` lines say which.

Measured on the Quest 3 (`video_transfer_probe`, 20 s after warmup, shared vs
`XENU_NO_SHARED_FRAMES=1`; texture uploads from the CPU: 0 vs one a frame):

| | fps | emulation-thread readback a frame |
|---|---|---|
| mupen64plus GLideN64, Ocarina of Time (two runs each) | 493-498 vs 399 | 0.22-0.25 vs 0.39 ms |
| Dolphin Vulkan, Mario Kart: Double Dash!!, unthrottled | 185 vs 190 (CPU-bound; noise) | 0.05 vs 0.41 ms |
| parallel-gx2 Vulkan, Nintendo Land, 1280x720, paced | 60 vs 60 | 0.06 vs 0.47 ms |
| flycast Vulkan (RetroXR/flycast `483691a14`), Quake III, paced | 60 vs 60 | 0.063 vs 0.24 ms |

On Windows (RTX 5070 laptop, the patched editor), shared vs host copy:

| | fps | readback a frame |
|---|---|---|
| flycast D3D11 (BGRA), Quake III, unthrottled | 312 vs 308 | 0.054 vs 0.186 ms |
| Dolphin D3D12, Mario Kart: Double Dash!!, unthrottled | 246 vs 245 | 0.024 vs 0.111 ms |

| pcsx2 (LRPS2) D3D12, Gauntlet: Dark Legacy, 639x448, unthrottled | 1310 vs 1204 | 0.005 vs 0.083 ms |

Both with no texture uploads from the CPU, the sampled pictures and the thumbnail
readback matching the host path's. Quest 3, pcsx2 Vulkan (Gauntlet, paced): 60 vs
60 fps, readback 0.075 vs 0.258 ms, no uploads, the picture matching.

More cores the same day (shared vs host copy; Quest legs unthrottled unless paced):

| | fps | readback a frame |
|---|---|---|
| PPSSPP D3D11, Ace Combat X, desktop | 1570 vs 1219 | 0.013 vs 0.117 ms |
| PPSSPP Vulkan, Ace Combat X, Quest 3 | 574 vs 517 | 0.037 vs 0.294 ms |
| Azahar Vulkan, Ocarina of Time 3D (both screens, 400x480), Quest 3 | 374 vs 354 | 0.057 vs 0.290 ms |
| Vita3K Vulkan, vitaSnake (homebrew, GPL-3.0), 960x544, Quest 3, paced | 60 vs 60 | 0.052 vs 0.375 ms |
| Vita3K Vulkan, LittleBigPlanet (NoNpDrm, PCSA00017), 960x544, Quest 3, paced | 60 vs 60 | 0.055 vs 0.348 ms |

Every picture checked against the host path's. On desktop PPSSPP's and Azahar's
Vulkan take the host path (Windows), both correct; melonDS DS renders in software
(desktop and Quest, correct). Vita3K: firmware 3.74 + the font package from Sony's
update servers (MD5s matching ~/retrobios' database), no preinst package; on desktop
vitaSnake reaches its menu on the host path. LittleBigPlanet was still on a grey
scene 200 s in, the same with or without sharing.

**The savestate readback waits for its OWN signal** (`SharedFrameRing::ReadBack`): it
queued the copy and trusted `RenderingServer.force_sync()`, which on a Quest
flushes on the calling thread and returned while the render thread was mid-flush
(LittleBigPlanet's thumbnail came back empty, the copy finishing 1 ms later). A
condition variable now, at most 1 s.

**A shared frame carries the core's ALPHA**, which is whatever its renderer left
there (a PS2's GS output is half alpha). The room's screens ignore it (the CRT
shaders set `ALPHA` themselves; a StandardMaterial3D screen is opaque), but
anything drawing the texture in 2D blends it: the desktop fullscreen view
(`tv_fullscreen.gd`) now draws through a `COLOR.a = 1.0` canvas shader, and so does
the probe's `--save-sampled`. (The Vulkan and GL host paths always passed alpha
through too; only the D3D host path forced it opaque.)

**Not applicable, measured:** pcsx_rearmed renders in software (no hardware
frame to share); xemu creates its own GL context and hands over CPU frames
(`Software rendering: core requested no hardware context`); pcsx2's D3D11
context makes no device at all on libretro-godot's ("GS: no device could be
created on the frontend's context (type 7)", with or without sharing: open); and
ARMSX2 on the Quest published no image in 20 s (every refresh a dupe, with or
without sharing: open, as the ARMSX2-on-Quest OWED in CLAUDE.md §2e-usb).

For GLideN64 that is 292 fps (the blocking glReadPixels) -> 395 (async
readback) -> 495 (shared ring). Every picture was checked the way a display
SAMPLES it (`--save-sampled=`, the texture drawn into a viewport and read
back): correct for all three. **`Texture2DRD.get_image()` on a ring slot is
NOT**: it returns the image's memory in the wrong layout (diagonal stripes,
measured), so `GetVideoImage()` (the savestate thumbnail) reads a slot back
through `SharedFrameRing::ReadBack`, a GPU copy into a texture of Godot's own;
while the ring is on screen it never falls back to the stale host-copied image.

**Resolution changes and several machines, measured (2026-12-11)**
(`video_transfer_probe --extra=<core>|<rom> --change-at=<s>:<key>=<value> --shots=`):

- Windows, four machines at once: flycast, PPSSPP and Dolphin on D3D11 (each its
  own ring, no CPU uploads) and mupen64plus on GL (host path), every picture
  right. PPSSPP's `ppsspp_internal_resolution` set to 960x544 mid-game retires its
  480x270 ring and builds a 960x540 one; flycast's own frame changes in Quake III
  (640x480 -> 640x238 -> 640x476) do the same, the other machines undisturbed.
  The first run dropped three frames because `D3D11Context::WaitQuery` gave up
  after a SPIN COUNT under that load (and a slot given up on stays busy): bounded
  by time now (2 s).
- Quest 3, three machines: PPSSPP and Dolphin on Vulkan, mupen64plus on GL, each
  its own ring, no CPU uploads (426 / 120 / 373 fps unthrottled); PPSSPP's change
  to 960x540 released, rebuilt, imported and retired in 30 ms, pictures right
  before and after.
- **flycast and Dolphin cannot run in one process on a Quest**: flycast's emulation
  thread dies of SIGSEGV seconds in, with the shared ring off as well
  (`XENU_NO_SHARED_FRAMES=1`): the two cores' fault-handler fastmem, as v12 fixed
  for two copies of flycast on Windows. Open, and not the ring's.
- A rebuilt hardware context (SET_SYSTEM_AV_INFO with a new base size) now
  retires the producer's ring and forgets the request (`ReinitHwRenderContext`);
  before, one rebuilt at the same size never asked again.

OWED: netplay rollback (muted replays drop the slot in flight), the RetroXR room
itself rather than the probe, and a headset look.

**The rest of the readback path, looked at the same day:**

- **The GL surface is sized once, at the core's BASE geometry**
  (`InitHwRenderContext`, the Quest's pbuffer and desktop's hidden window). Only
  SET_SYSTEM_AV_INFO rebuilds it; a GL core that grows past base through
  SET_GEOMETRY (a mode change) is read past the surface's edge: undefined
  pixels, normally black. Vulkan sizes by base on purpose (Dolphin's swapchain
  must equal its surface); GL reads the bottom-left `w x h` of FBO 0, so a GL
  surface sized to MAX geometry would be harmless. Not seen in a game:
  GLideN64 reports base = its render size. Fix if a GL core shows it.
- **GL pack state**: the read assumes `GL_PACK_ALIGNMENT` 4 and no
  `GL_PACK_ROW_LENGTH`/skip. No core here changes them (GLideN64 sets only
  UNPACK alignment; flycast's GL renderer neither), so this is latent.
- **D3D11 reads the SRV bound at pixel-shader slot 0**: that IS version 1 of
  the interface (`libretro_d3d11.h`). Version 2 names the frame texture
  (`set_texture`) and adds a context lock; libretro-godot offers version 1
  only, so a core asking for 2 gets 1.
- **CPU format conversion**: NEON for BGRA, memory-bound and free (above);
  only the 10-bit and SNORM paths are scalar, and only Dolphin's desktop
  surfaces produce them.

Validation: both Windows extension targets built; native counter and pixel
swizzle tests passed; the AV suite passed 370 checks; full/reference images
were identical in all 209 cases; packed-region and OSD GPU assertions passed
1,350 checks. Removing packed-region bounds deliberately failed eight
checks. Fast/full images differ by design: the fast tier omits full glass,
grain and glow. A four-second full/fast animation was also inspected.

## Pacing trace in the room

`XENU_PACE_TRACE=1` in the environment adds `Scripts/Objects/systems/pace_trace.gd`
(via `QualityManager`) and prints a `[PaceTrace]` line a second, also written
line-flushed to `user://logs/pace_trace.log` so it can be read while the session runs:
the room's fps, main-thread process ms and mixer underruns, then per running machine
its fps, ms inside `retro_run` (and the worst call), ms asleep on the audio brake, ms
parked on a link bus (`XENU_LINK_WAIT_DIAGNOSTICS=1`, else 0), link advance calls and
how many parked, peers, and the front voice's queue floor..ceiling. A machine that is
slow runs long and parks little; one waiting on another parks for most of it. Off,
nothing is added. `ps2-ilink.md` has the worked example.

## Desktop frame rate cap

GRAPHICS > DISPLAY > Frame Rate Cap (desktop only; Off, 30-144) is
`QualityManager.frame_cap`, saved in `graphics_prefs.json` and applied as
`Engine.max_fps` when the menu restores the desktop window. A headset always runs
uncapped (`apply_frame_cap` checks OpenXR itself: naming `MenuStyle` from that
autoload made a class cycle that broke 13 suites). The desktop room otherwise draws
at the panel's refresh, about 100-120 fps on the laptop in `ps2-ilink.md`, on the same
fast cores the consoles need; what a cap buys them there is not yet measured.
`spawn_menu_tests --only=frame_cap`.


## Arcade cabinets (2026-10-20)

Reported: four cabinets spawned lag a lot, and one game (Cadillacs) played for minutes lags at the first
boss. `DevTools/perf/arcade_scale_probe` (cost of N cabinets, scenes only or with a core running) and
`arcade_soak_probe` (one run of minutes, one CSV row every 5 s, and which series GROW) measure it;
`run_arcade_matrix.py` runs the first over a matrix, one Godot process per row (never loop cores in a
process), repeated and interleaved, and prints the table. `arcade_mesh_census` lists every mesh of a
cabinet with its triangles and shadow mode. `arcade_perf_common.gd` is the shared stage and readings.

```bash
# on a shell whose libc is older than the extensions' (a flatpak VS Code) add --wrap "flatpak-spawn --host"
python RetroXR/DevTools/perf/run_arcade_matrix.py --godot "$godot" --rom ~/retroxr/roms/mame/dino.zip \
    --phase all --repeat 2 --out /tmp/arcade_matrix          # `--phase scene|core`, `--quick`, `--only=`
"$godot" --path RetroXR --display-driver x11 --disable-vsync --resolution 640x360 \
    res://DevTools/perf/arcade_soak_probe.tscn -- --core=fbneo --n=4 --minutes=12 --rom=<dino.zip> --shots=<dir>
```

**What a number means here (each cost a wrong conclusion once):**
- **The window's own GPU time is mostly the wait for the compositor** (about half the frame whatever the scene
  held), so the scene is drawn in a SubViewport and ITS time is read. And **a window is paced by the compositor** whatever
  `--disable-vsync` says (60, sometimes 120 fps): read `main cpu ms/frame` (main-thread CPU from `/proc`,
  per frame) and the GPU cost, not fps. fps is a symptom.
- **On a laptop the integrated GPU's clock is not a constant, and it is what moves.** The same scene read 12 ms
  and 80 ms of GPU depending on what the CPU was doing. Every window therefore records the GPU clock
  (`gt_act_freq_mhz`), the package temperature, the CPU clock and how many cores the REST of the machine was using
  (`other cores busy`); `gpu_mcycles` is GPU ms x MHz, which is comparable across windows. Compare rows only at
  the same `other cores busy` (about 0.4-0.6), and repeat. **A transcoder running beside the first matrix, and a
  probe that hung in teardown and kept drawing, both made fps read 10-115 in one family of rows**; the runner now
  reaps stray probes. Never `pkill -f` a pattern that is also in your own command line: it kills the shell.
- A paced core always reads 60 fps; **`XENU_UNTHROTTLED=1`** (the `unthrottled` rows) shows what it costs.
- A soak player that attaches the panel TOGGLES it (a second press lets go and nobody plays), and a coin close to
  START is the chord that opens Cadillacs' I/O TEST screen; the first 10-minute run sat in it for nine.

**Measured** (Iris Xe laptop, 1280x720 viewport, a stage with a directional and four omni lights casting shadows,
FBNeo and MAME running Cadillacs; `other cores busy` 0.4-0.6; 2 repeats):

| | scene only (door shut) | FBNeo running | MAME running |
|---|---|---|---|
| 1 cabinet, main-thread CPU ms/frame | 3.2 (0 cabinets: 1.8) | 4.2 | 4.2 |
| 4 cabinets, main-thread CPU ms/frame | 3.9 | 6.0 | 6.9 |
| 4 cabinets, process cores busy | 0.47 | 0.82 | 1.08 |
| `retro_run` ms/frame per core (60 fps) | - | 1.3 | 2.2 |
| core cost flat out, 1 core: fps | - | ~1000 | ~570 |
| draw calls / triangles, 4 cabinets | 261 / 233k | 588 / 378k | 590 / 378k |
| RSS, 4 cabinets | 786 MB | 1.19 GB | 2.05 GB |

- **A cabinet is cheap; the machine is what throttles.** About 0.5 ms of main-thread CPU a cabinet idle and about 0.6 running,
  0.3 M GPU cycles; a core 1.3 ms (FBNeo) or 2.2 ms (MAME) of a 16.7 ms frame; texture upload 0.1 ms a frame. What lags
  is the package: the integrated GPU ran 460 MHz with one cabinet, 320-440 with four and **100 MHz when the four cores ran flat
  out (4.4 cores busy)**, at 70-80 C with the CPU at 1.3-2.2 GHz, so anything that burns CPU also slows the GPU
  and frames that the GPU cannot finish are what the player sees as lag. `cast_shadow` off on every mesh changed the GPU cost
  by under 1 ms (the shadow RECEIVERS, the lit floor and the lit panels, are the fragment cost, not the cabinets' casters).
- **Nothing grows.** 12 minutes with four cabinets (the screenshots show a street, a green screen, a dark scene and, from about
  minute 9, the I/O TEST screen again: the scripted player is not a faithful one, and what ends it there was not found), and 4 minutes
  of one cabinet played in the street: nodes, objects, resources, orphans, static
  memory and RSS flat, `retro_run` flat (1.05-1.3 ms; worst call under 27 ms), the core logs 0.04 KB/s. The dips
  (fps 24-30 for two minutes) lined up with `other cores busy` rising to 1.2-1.8 and the GPU clock falling to 220-360 MHz.
  **The lag at the first boss is NOT reproduced**: the scripted player never gets past the first street (it holds RIGHT and
  mashes attack and does not fight), so a boss screen with its extra sprites and QSound voices has not been measured; what
  the run shows is that nothing in the room or the bridge degrades with time, and that a hot, power-limited machine
  (70-72 C from the first minute here) is the likely cause. To check in the room: `XENU_PACE_TRACE=1` and read
  `user://logs/pace_trace.log` through the boss (`run` per machine and the room's `proc` ms), and
  `cat /sys/class/drm/card*/gt_act_freq_mhz` beside it.
- **MAME vs FinalBurn Neo:** MAME costs 1.7x the CPU per core (2.2 vs 1.3 ms), 0.86 GB more RAM for four cabinets (2.05 vs 1.19 GB), and a 4-cabinet room
  at 1.08 cores vs 0.82 slowed the GPU clock from 437 to 324 MHz. MAME also refuses `dino` without `qsound.zip` BESIDE the
  romset (the probe's scratch folder holds a copy; the player's `roms/mame/` does not). The user's `core_defaults.json` maps
  `arcade` to MAME and the shipped default is FinalBurn Neo.

**Kept** (each by an A/B on the same machine, alternating the old and new code; the gains are small, 3-5%, which is
what a cabinet's own scripts are worth here):
- `ArcadeControlModule.show_state` and the stick settle: a panel redrew its seven caps and its stick every frame for ever (a
  `position =` dirties the transform and goes to the renderer even when it holds the value); it now draws when the mask changes, and the lerp snaps and stops.
- `ArcadeInput._send`: the core is told an input once (`_heard_mask`/`_heard_axes`), cleared when the machine is off.
- `ArcadeShadowBudget`: parts under 10 cm cast no shadow (cabinet, bay and board: 71 of 134 shadow draws per light a
  cabinet); the shell, deck and door keep theirs. Four cabinets with every light casting: draws 261 -> 186, triangles 233k -> 113k; the picture does not change, and the GPU
  time on this machine does not measurably either (the A/B read 7.6 -> 7.4 M cycles, inside the noise). It is a Quest-shaped saving, OWED there.

**Tried, not kept:** telling the core nothing shows its picture (`GET_AUDIO_VIDEO_ENABLE` without VIDEO, and dropping any frame it still
hands over): FBNeo `retro_run` 0.99 -> 0.78 ms (-21%), MAME 1.77 -> 1.62 (-8%), the upload to zero, main thread 7.5 -> 6.7 ms.
That is 0.2 ms a cabinet out of view on desktop; it needs a visibility test in the room (`VisibleOnScreenNotifier3D` in a headset is
unproven here) and a rebuild for windows AND android, so the extension change was dropped. What it would take: `Wrapper::SetVideoMuted`
(an atomic), `GetAudioVideoEnable` answering without `RETRO_AV_ENABLE_VIDEO`, `RefreshCallback` returning (after
`CompleteFrameWithoutReadback`) before it converts anything, `Libretro.SetVideoMuted`; `arcade_scale_probe --mute=video` measures it.

**A run writes the cores' saves** (`dino.hi`, `dino.nv` under `libretro/save/fbneo/fbneo/`): `run_arcade_matrix.py` snapshots and restores `core_options/` and the
save folders, the soak probe and ad-hoc runs do NOT, so take a copy of the folder first.

**OWED:** the Quest (4 cores plus the render thread compete there; the cores cost several times more per frame than on this laptop,
so core cost per cabinet and the muted-video idea matter more), a headset, a boss screen, and a second, unthrottled-by-heat
machine to see what the same scene costs when the GPU gets its clock.

## Arcade cabinets in attract (2026-12-30)

Reported from a Quest 3: about 30 cabinets, and with half of them on the room breaks down, worst with their screens in view. `DevTools/perf/attract_scale_probe`
(windowed; `--n=30 --cap=3`) runs the videos alone, on stand-in hosts, with real 640 x 480 H.264 snaps. **On a PC**; no Quest was at hand.

| | cores busy | threads | memory | main thread |
|---|---:|---:|---:|---|
| nothing on | 0.2 | 84 | 1.8 GB | |
| before, 8 on | 0.9 | 164 | 2.2 GB | 10-14 ms a cabinet switched on |
| before, 14 on | 3.0-3.7 | 205-223 | 2.6 GB | the same |
| before, 30 on | - | - | - | **never came back** (stuck opening the 29th; the safety timer ended it) |
| after, 30 on, 3 play | 0.6 | 114 | 2.0 GB | 2-3 ms each, no frame over 20 ms |

- **A video is about 0.1 of a fast core and ten threads, and past a dozen more than that each.** The Quest ran up to 10 at once, and one more player for every cabinet that was only paused.
- No decoder setting is worth having: `--avcodec-threads=1` and `--avcodec-hw=none` were inside the noise at eight videos (one thread each saves 48 threads and no CPU).
- Giving a player to a cabinet, or taking it away, is under 0.6 ms of the main thread now; the 10-20 ms are on a worker.
- libVLC wrote its full trace (`-vv`) to logcat in RELEASE Android builds as well, once for each player. Debug builds only now.
- **Measured on a Quest 3 (2026-12-30, the videos alone, debug build, on the charger):** 30 cabinets on, 0.23 cores busy with none playing and 0.81 with three (0.2 of a core a video); 66 threads against 97; no frame over 20 ms.
- libVLC decoded on the CPU on a Quest too when this was measured. The headset's own decoder does it now, and draws straight into the texture: "Videos on a Quest's own decoder".
- **Switching a cabinet on WAS 105-170 ms of a Quest's main thread (2-3 ms on a PC)**, 4.1 s for 30, with or without a video playing. On a Quest a question to the file system is about a millisecond (a file 0.8-1.0, a folder 1.7, listing a folder 2.8), and `RomLibrary.rom_dirs_for_system("arcade")` asked for seventeen folder names each time it was called, 18 ms, five times and more to find one still. Two changes:
  - **The ROM root is listed, not asked name by name**, and the listing kept while the root's modified time stands (5 s at most: exFAT does not move it; never while it is under 3 s old: the times are whole seconds). Every caller of `rom_dirs_for_system` gains, the game list and the cases too.
  - **The search and the decoding of the still are on a worker** (`ArcadeAttract.load_media` -> `_search` -> `_show_media`; `ask_missing` for the scraper), and a picture's files are looked up once, not twice (`MediaDimensions.find_media`). `start()` returns with the glass still dark; an answer for a cabinet that was switched off, left or asked again is dropped.
  - **Measured on a Quest 3 (2026-12-31, debug build, on the charger, no video playing):** thirty cabinets switched on in 2 ms of the main thread; every game's media known 0.2 s after the first with videos alone and 0.12 s with a 640x480 title each, worst frame meanwhile 16 and 20 ms. `rom_dirs_for_system("arcade")` 18 -> 0.6 ms, finding there is no still 98 -> 10 ms, what is missing 26 -> 3 ms. The headset answered every question about twice as fast in this run as in the one before (a file 0.5 ms, not 0.9), so half of the last three is that. `attract_scale_probe` prints all of it.
- **In the real room (Quest 3, 2026-12-31, debug build, on the charger; `DevTools/perf/attract_room_probe`: the Starlight Arcade, real cabinets, all of them in view):**

  | cabinets, videos | app GPU | app CPU, cores | frames/s | pictures/s each |
  |---|---:|---:|---:|---:|
  | 8, none | 8.2 ms | 0.77 | 72 | |
  | 8, 8 | 8.4-8.5 ms | 1.2 | 72 | 30 |
  | 16, none | 11.1 ms | 1.8 | 72 | |
  | 16, 16 | 11.9 ms | 2.2 | 71 | 30 |
  | 32, none | 29 ms | 1.9 | 27 | |
  | 32, 8 | 24 ms | 2.6 | 35 | 30 |
  | 32, 16 | 24 ms | 2.5 | 30 | 27 |
  | 32, 32 | 24 ms | 2.7 | 28 | **15, and one stood still** |

  - **The cabinets cost the frame, not their videos**: 32 in view are 2200-3000 draws and past the budget with nothing playing. (That run's first legs were still settling: 3 videos read 25.9 ms early and 22.4 ms last.)
  - **Sixteen is what the headset's H.264 decoder takes** (`concurrent-instances max="16"` in its `/vendor/etc/media_codecs.xml`; past it `AMediaCodec.start` fails). Of 32, 14 were decoded into the texture and 2 more by hardware; the rest fell to libVLC on the CPU, which then ran late for all of them.
  - **The same runs after the cabinets were joined and their idle scripts looked at (2026-12-31, same headset, debug, on the charger):**

    | cabinets, videos | draws | app GPU | app CPU, cores | frames/s |
    |---|---:|---:|---:|---:|
    | 8, none | 448 -> 127 | 8.2 -> 5.2 ms | 0.77 -> 0.63 | 72 |
    | 8, 8 | | 8.4 -> 5.4 ms | 1.2 -> 1.1 | 72 |
    | 16, none | 1,021 -> 268 | 11.0 -> 7.6 ms | 1.1 -> 0.91 | 72 |
    | 16, 16 | | 11.9 -> 7.3-8.3 ms | 2.2 -> 1.8 | 71 -> 72 |
    | 32, none | 2,155-2,990 -> 551 | 29 -> 8.9 ms | 1.9 -> 1.3 | 27 -> 72 |
    | 32, 32 | | 24 -> 10-11.5 ms | 2.7 -> 2.6 | 28 -> 51, the videos still 14 pictures/s |

    The 16 with none is one run, `--legs=0,0p` (`p`: part by part). `ArcadeJoin` is arcade.md, "A shut cabinet is drawn joined".
  - **Every 4:2:0 video now takes the direct way** (`ANOP`): videos opened at once on several workers were told "not there" while the first
    still set it up, and went through memory (`NV12`) for good. 4:4:4 snaps (3 of 24) have no hardware decoder and stay in software.
  - **Idle scripts (`--scripts`, a PC, sixteen cabinets):** a seated cash box with its coins asleep does nothing a tick (`_is_idle`),
    `PropLighting` asks a quarter of its kept materials a frame whether they glow, `ArcadeInsides` an eighth of its parts a look.
  - **A paused player keeps its decoder, so a look round used to leave the videos to the CPU** (`--n=32 --turn`, 16 places, 16 cabinets
    before the player and 16 behind, 2026-12-31): turned round, 12 of the 16 came up in software (`I420`) with 16 paused; now none does but
    the 4:4:4 ones. The price is the way back: every screen has its picture again after 1.6 s, not 0.07 (0.4-0.5 s for eight on a PC).
  - **Asking what stands before a screen** (`--wall`; `--legs=16,16s`, `s`: not asked) is ~1.5 ms more a ranking with 32 in view and 16 places,
    on top of 3.4-4.0 ms (debug build). Late frames do not tell the two apart: 27, 45, 35 of ~565 with it, 27, 43, 23 without.
  - **Where a cabinet's speakers are was a walk over all its nodes, twice, each time it was asked** (`audio_speaker_positions`: by every
    ranking for every cabinet, and every frame for each that plays). Found once a form now. 32 cabinets, 16 videos, Quest 3, debug, 2026-12-31:

    | | before | after |
    |---|---:|---:|
    | the 32 asked once | 2.1-2.8 ms | 0.24-0.33 ms |
    | one ranking | 4.4-5.0 ms | 2.0-2.8 ms |
    | the 16 playing ones' own frame | 1.7-3.4 ms | 0.8-1.0 ms |
    | late frames of ~570 | 34, 41 | 15, 20 |
    | the same with no ranking (`--legs=16r`) | 28, 28 | 2, 15 |

    A ranking still lands in a late frame one time in ten (three in ten before): the rays and the views are what is left of it.
  - **What an idle cabinet still ran each frame, and the look at who is in view** (2026-12-31; 32 cabinets, Quest 3, on the charger, a
    RELEASE build this time, `--legs=0,16,0,16 --scripts`, two legs each):

    | | before | after |
    |---|---:|---:|
    | app CPU, none playing | 1.15, 1.17 cores | 1.07, 1.08 |
    | app CPU, 16 playing | 2.10, 2.11 | 1.97, 1.97 |
    | script callbacks a frame | 701 | 440 |
    | the 32 asked whether they are in view | 0.48-0.63 ms | 0.28-0.39 ms |
    | one ranking | 1.6-2.1 ms | 1.3-2.0 ms |
    | late frames of ~577, none and 16 playing | 14, 6 and 1, 3 | 7, 1 and 0, 1 |

    - Coin-door hinges, coin slots and panels poll for a hand only with one near (`PokeWake`, control-poke.md).
    - An EMPTY cash box at rest in its slot, and the coin panel, are not stepped until they move (`PoseWatch`: Godot's own transform note)
      or a coin comes (`ArcadeCashPhysics._wake`). One with a coin in it is stepped every tick as before.
    - A still that is up already is not set on the tube again (`ArcadeScreenModule._showing`).
    - In view: one matrix a view, made once a frame; the middle of the glass on the picture settles it for nearly every glass in view, and
      its corners are only worked out for the rest. The glass itself is looked up once a form (`ArcadeAttract._glass`).
    - **A release build costs the same as a debug one here** (1.2 and 1.15 cores): most of it is not the scripts. What is left of theirs is the
      attract of those that play, `ArcadeInsides`' four looks a second, and the panels within `FarIdle.DISTANCE`, stepped every frame.
    - A release build is measured with its `user://attractroom.cfg` written through a debug build of the same key first (`run-as` refuses a
      release one) and the release installed over it.
  - So a Quest's default is 16 (`AppPrefs.ATTRACT_VIDEOS_QUEST`), a PC's 32; the player can type more, or No Limit. Only cabinets in view, and four more that are heard, ever play.
  - **Four heard and not one on a Quest** (2027-01-01; it was one while a video out of view was still decoded): with the player's back to 24 cabinets
    (`--legs=1t,4t,1t,4t --settle=11`, debug build, on the charger) 0.75 and 0.78 cores with one, 0.79 and 0.79 with four, the GPU the same.

## Videos on a Quest's own decoder (2026-12-30)

How it works is extensions.md, "vlc-godot". Three ways a picture can go, on a Quest 3, a debug build, on its cable at
72 fps, 1080p30 with a text subtitle on:

| | app CPU, 1 video | app CPU, 3 videos | app GPU a frame, 1 / 3 videos |
|---|---|---|---|
| decoded in software, converted by the GPU | - | 1.24 cores | - |
| the headset's decoder, through memory (`hw_gpu`) | 0.30 | 0.58 | 1.52 / 2.13 ms |
| the headset's decoder, straight into the texture (`hw_direct`, what the game does) | 0.26 | 0.40 | 1.32 / 1.53 ms |

- The CPU figures include the app with no video (0.16-0.2). The system's codec service adds the same to both hardware ways.
- One 1080p30 video is about 0.13 ms of the GPU a headset frame on the direct way, the TV's own drawing not counted.
- 1080p60: 0.90 / 0.37 / 0.29 cores. A 480p clip costs about the same on all three, so every size takes the direct way.
- **AV1 has the headset's decoder too since 2026-12-31** (a Quest 3; patch 0003): four 1080p30 at once 1.31 -> 0.37-0.40 cores,
  one 0.50 -> 0.22, 8 and 10 bits, MKV and MP4, the picture right and back after a seek.
- **A silent video's sound costs too little to switch off**: it is decoded and thrown away, and eight at once were 0.57-0.58
  cores with a sound track and 0.53-0.54 without, half a percent of a core each (three runs, 2026-12-31).
- `DevTools/av/vlc_decode_probe` measures them (`--legs=`). OWED: off the cable, and in a room.

**A TV showing one was the dearer half** (2026-12-31): its layer and its phosphor were drawn 72 times a second for a film's
30 pictures, and for a set behind the player too. Now once a picture (below, "Screens on layers of their own"): the TV's own
share of a 1080p film went from ~0.75 to ~0.12 ms of the GPU a frame, and a playing set out of sight from 0.86 to nothing.
`DevTools/perf/tv_video_probe`.

## Videos on a PC's graphics card (2026-12-31)

How it works is extensions.md, "vlc-godot". The laptop (Ryzen AI 9 465, RTX 5070, which does the decoding), a debug build at
72 fps; CPU in cores of the whole process, which is 0.13-0.21 with no video. One run differs from the next by 0.1 or so.

| | software | the card |
|---|---:|---:|
| 4 x 1080p30 H.264 | 0.72-0.89 | 0.41-0.46 |
| 4 x 1080p30 HEVC | 0.71-0.76 | 0.35-0.43 |
| 4 x 1080p30 AV1 | 0.75-0.94 | 0.40-0.54 |
| 4 x 720p30 H.264 / HEVC | 0.54 / 0.81 | 0.44 / 0.39 |
| 4K60 HEVC, 8 / 10 bits | 1.32 / 1.71 | 0.45 / 0.63 |
| 8 x 480p30 H.264 | 0.44 | 0.51 |

- **Below HD the card is the dearer way** (the last row, and 14 W of the card against 7), so `CbFormat` refuses it there.
- The card draws more power for it: 12 -> 14 W with four 1080p videos, 8 -> 13 with four 720p ones (6 with none).
- The first picture is as quick: 70-150 ms on the card, 30-160 in software.
- **Straight into the texture, as on a Quest, was not built.** libVLC 3 has no way to it, so it would be a second module of
  ours holding libVLC's private picture layout, plus a copy between two cards on a laptop like this one. What is left to
  save is about 0.03 cores for a 1080p30 video and 0.25 for 4K60.
- **On integrated graphics it pays as well** (the same laptop's Radeon 880M decoding, 2026-12-31): right pictures for H.264,
  HEVC of 8 and 10 bits, VP9 and AV1, on D3D11; on DXVA2 for H.264 and HEVC, which is all libVLC asks that for there.

  | the Radeon 880M | software | the card |
  |---|---:|---:|
  | 4 x 1080p30 H.264 / HEVC / AV1 | 0.70 / 0.67 / 0.72 | 0.30 / 0.39 / 0.31 |
  | 4K60 HEVC, 8 / 10 bits | 1.39 / 1.91 | 0.33 / 0.51 |

- **AV1 of 10 bits is decoded in software on every card** (`is_broken_on_card`): libVLC 3 gives the card 8-bit surfaces for it.
- `vlc_decode_probe -- --legs=sw_gpu,hw_gpu` compares the two. **Which card decodes is Windows' choice for the program, and
  Godot's exe asks for the fast one** (`NvOptimusEnablement`), whatever `--gpu-index` draws with. To try the other: a COPY of
  the editor with that export and `AmdPowerXpressRequestHighPerformance` set to 0; libVLC's log (`XENU_VLC_LOG=1`) names the
  card. An Intel card on Windows is OWED, and so is drawing the game on the integrated one as well.
- **On Linux** (VA-API, 2026-12-31): an i7-6700K's Intel HD 530 decoding, a GTX 1080 drawing, a debug build; 0.32-0.34 cores
  with no video, and other work on the machine, so take the differences and not the levels.

  | the Intel HD 530, Linux | software | the card |
  |---|---:|---:|
  | 4 x 1080p30 H.264 / HEVC | 1.49 / 1.65 | 0.97 / 1.00 |
  | 4 x 720p30 H.264 | 1.19 | 0.81 |
  | 4K60 HEVC, 8 bits | 2.35 | 1.20 |

  Right pictures for H.264 and HEVC of 8 bits, subtitles too; VP9, AV1 and 10 bits come in software there. An NVIDIA card
  is passed over, for its driver freezes a video now and then (extensions.md, "vlc-godot"). An AMD card on Linux is OWED.

## The insides of a shut cabinet (2026-12-30)

`ArcadeInsides` (arcade.md) hides what a shut cabinet's shell covers. One cabinet from the front, `cabinet_insides_probe` on a PC:

| cabinet | draws before | after | triangles before | after |
|---|---:|---:|---:|---:|
| Morphing (generic) | 182 | 84 | 10,210 | 6,546 |
| Morphing (Neo Geo) | 132 | 76 | 7,982 | 5,898 |
| Morphing (laserdisc) | 143 | 55 | 6,492 | 2,930 |
| New Net City | 97 | 43 | 32,765 | 8,086 |
| Aero City | 104 | 42 | 60,535 | 6,098 |
| Blast City | 109 | 73 | 63,507 | 31,557 |
| NAOMI Universal | 93 | 50 | 29,351 | 7,316 |
| AWSD | 49 | 27 | 9,478 | 5,578 |
| TMNT | 75 | 60 | 26,548 | 10,976 |

Asking costs 1-2 ms of the main thread once and 0.1-0.45 s of a worker, one cabinet at a time; then a look four times a second. Frame time on a Quest OWED.

## Whole-room profile with Tracy (Starlight Arcade autosave, 2026-11-04)

Reported: 50-60 fps on the RTX 5070 laptop. At 165 Hz with vsync a frame over 12.1 ms waits for
every third refresh (55 fps), and the room's main thread was ~12-14 ms on AC. The GPU was 3 ms.

**Measuring traps, each cost a wrong conclusion here:**
- `Performance.TIME_PROCESS` / `TIME_PHYSICS_PROCESS` are the WORST value of the last second, not a mean
  (they read 35 ms in a 17 ms frame). Time frames yourself.
- Jolt reports 0 for `PHYSICS_3D_ACTIVE_OBJECTS`, `_COLLISION_PAIRS` and `_ISLAND_COUNT`.
- On battery the panel drops to 60 Hz and frames pin at 16.7 ms whatever runs: check `PowerOnline`
  (`root/wmi BatteryStatus`) before any timing.
- Switching one thing off at a time and comparing frame times has ~±2 ms of noise across launches and
  ~±0.5 ms within one: it inflated a 0.44 ms saving to "1.3 ms" once. A/B inside ONE process, alternate
  the legs, or use Tracy.

**Tracy recipe** (the engine's own `profiler=tracy`; every GDScript function and the main loop are zoned):
`git clone --depth 1 --branch v0.14.1 https://github.com/wolfpld/tracy ~/tools/tracy`, build
`capture/` and `csvexport/` with CMake, then in `~/godot`:
`~/.local/bin/scons platform=windows target=editor profiler=tracy profiler_path=<tracy> optimize=speed lto=none accesskit=no d3d12=no -j16`
(12 min). Run `tracy-capture -o room.tracy -f -s 75`, then the built editor binary with `--path RetroXR`
(do one warm-up launch first: the custom build recompiles its shader caches), then
`tracy-csvexport -u room.tracy` and analyse a steady window on the main thread by nesting (self time).
The traces are in `~/tools/traces/`.

**Per frame, 25 s steady, 1,391 frames:**

| | ms |
|---|---:|
| Jolt step (`3D physics`, 1.6 steps a frame) | 5.09 (3.2 a step) |
| physics callbacks (`physics_process`: grab drivers 0.46, player body 0.53, cables 0.19, ropes in the 0.67 self) | 2.46 |
| `process` (of which handhelds' `ControlPoke` polls via `handheld_input._local_state`: 1.6-1.9) | 4.69 |
| `RenderingServer::draw` (viewport render 3.34, `draw_graph.end` 1.69) | 5.57 |
| all GDScript functions, own time | 5.96 |

- **The Jolt step is the area monitoring**: all 431 monitoring areas off, 3.2 -> 0.49 ms a step. By group,
  the 151 `XRToolsSnapZone`s are -1.2 ms a step (~8 us each); everything else (109 VRButtons ~1.2 us each,
  ports, slots, hinges) is within noise one group at a time and makes up the rest together. Fixed below: an
  empty zone that snaps only DROPPED objects watches only while a hand holds something.
- 20 motionless rigid bodies never sleep, because the locked main `Table` (frozen KINEMATIC) never falls
  back asleep and Jolt keeps everything touching an active body awake. Measured cost: none.
- The 60 s autosave is a ~37 ms main-thread stall (snapshot 30 ms, encode 5.6 ms).
- Draws: 1,496 calls, 691k triangles; the 20 consoles are 712 of the calls.

**Fixed (2026-11-04), same room, Tracy, one process, the snap-zone rule A/B by its kill switch:**

| | before | after |
|---|---:|---:|
| frame (uncapped) | ~18 ms vsync-paced; 14.48 with only the snap rule off | **11.24 ms (88.8 fps)** |
| Jolt step | 3.2 ms a step | **0.46 ms a step** (269 -> 0 of 367 zones watching) |
| `ControlPoke.poll` (28 a frame) | 1.63 ms | 0.26 ms |
| autosave snapshot + encode | 36-38 ms | ~20 ms (byte-identical slot) |

- Snap zones (`snap_zone.gd`, the xr-tools fork): `_wants_monitoring()` -- an empty DROPPED-mode zone
  watches only while a pickable is held by anything but a zone (`note_hold`, called from
  `XRToolsPickable.pick_up` / every `dropped.emit` / `_exit_tree`); off again `IDLE_OFF_DELAY` (0.5 s)
  after the last hand lets go, because the drop is taken in deferred handlers and reported 0.1 s on.
  RANGE zones always watch; full zones stopped watching already. `idle_unmonitored` is the kill switch.
- `ControlPoke.poll` returns at once with no hand near and nothing held, after `SETTLE_FRAMES` (45) for a
  let-go cap to ease back (`control_poke_tests` `idle_stops` / `idle_wakes`).
- The snapshot no longer walks every object's subtree three times by class name: VRHinge, VRKnob and
  VRSlider join `ScenePersistence.CONTROL_GROUP` in `_init`, LightSwitch joins `SWITCH_GROUP` (WindowBlinds
  `BLINDS_GROUP` and TimeOfDay `CLOCK_GROUP` likewise, 2026-11-11: the slot's `"blinds"` {path, drop, tilt}
  and `"time_of_day"` {path, time} sections, `scene_tests --only=blinds`), and the
  snapshot files those lists in tree order (`is_greater_than`) so an object's list is what its own
  `find_children` gave. A whole-room `find_children` by class name was tried first and was SLOWER
  (8 ms a type: it checks every node's script). Ropes are an engine class and keep their walk.
  `scene_tests --only=descendants`.
- A locked object freezes STATIC (`ObjectLock`), its own mode restored on unlock: the locked table is no
  longer a woken kinematic body holding twenty objects awake (`scene_tests --only=lock`).

**Not done, and why:**
- 60 Hz physics on desktop: `QualityManager.apply_display_rate`'s note keeps the tick fixed for the rope
  solver (tuned and regression-tested at it; `rope_bench`/`rope_stress` are bit-exact oracles), and
  `_desktop` is true for PC VR too. With the step now 0.46 ms it would save ~0.5 ms, not 2.5.
- Rendering (now the largest part, ~5.2 ms of CPU): the main view's render is 3.2 ms and `draw_graph.end`
  1.6 ms; the 40 `render viewport` zones a frame are every ACTIVE viewport, opened before the skip
  check, not 40 renders. The lever is the 712 draw calls of the 20 consoles, which is model work.
- Grab drivers (99 a frame, 0.29 ms) and handheld input's own animation pass (0.9 ms incl.) are left.

**The separate render thread (2026-11-07, Windows only: `rendering/driver/threads/thread_model.windows=2`).**
Godot's default draws on the main thread after scripts and physics; with the SEPARATE model frame N is
drawn while frame N+1 runs, so a frame costs the slower half, not the sum. Measured in the Starlight Arcade
with the stock 4.7.2 binary and every fix above, vsync off, 20 s a run, `--render-thread safe|separate`
alternated, two runs each:

| | safe (main thread) | separate |
|---|---:|---:|
| frame, mean | 8.53 / 9.58 ms (117 / 104 fps) | **5.05 / 5.16 ms (198 / 194 fps)** |
| p95 / p99 | 12.2-12.3 / 14.1-15.0 ms | 8.7-8.8 / 10.2-10.5 ms |

- Godot marks the model EXPERIMENTAL ("several known bugs which can lead to crashing, especially when using
  particles or resizing the window"). Measured here: 40 resizes and 4 fullscreen toggles, three runs, no
  crash; all 104 suites pass on it; the room draws the same (safe vs separate differ on 0.28% of pixels,
  all on cables, the robot and the clock; two safe runs differ on 0.20%).
- **A readback stalled the main thread on the render thread** (fixed): `get_image()` on a viewport texture
  is a round trip that waits for the render thread (and, in either model, for the GPU), which
  `screen_cast_light.gd` did every `screen_light_interval` frames while a picture showed and
  `gb_camera_eye.gd` while it films. Both now go through **`AsyncTextureRead`**
  (`Scripts/Objects/async_texture_read.gd`): `RenderingServer.call_on_render_thread` +
  `RenderingDevice.texture_get_data_async`, the pixels back a frame or two later; with no RD (headless,
  Compatibility) or an unmapped format it reads synchronously as before. Measured with 17 of the probe's
  OWN `ScreenCastLight`s sampling, 20 s a run (`AsyncTextureRead.synchronous` is the A/B switch):

  | | async | blocking `get_image()` |
  |---|---:|---:|
  | separate | **4.14 / 4.58 ms** (242 / 219 fps), p99 8.2-8.8 | 13.09 / 11.69 ms (76 / 86 fps), p99 23-27 |
  | safe | 7.47 ms | 14.74 ms |

  The probe needs lights of its own: feeding the room's lights a picture does nothing, as each TV or
  handheld re-drives its light from its real screen every frame and an off set switches it back off
  (the first table's "17 lights sampling" row, since removed, measured no sampling at all).
- **Never hand the RenderingDevice a GDScript callable that can still be pending at quit.**
  `Main::cleanup` finishes the script languages BEFORE `finalize_display` flushes and frees the RD, so a
  lambda in a pending `texture_get_data_async` was called or freed with no GDScript left: a segfault on
  every quit with a read in flight (3 of 3; 0 of 3 blocking). `AsyncTextureRead` gives the RD only
  native callables (`Callable.create(Callable(owner, method).bind(w, h, fmt), "call_deferred")`); the
  owner takes `(data, width, height, format)` and calls `AsyncTextureRead.image_from()`. 3 of 3 clean
  with 5-9 reads in flight at quit.
- **Fixed in the ENGINE: quitting logged `This function (finalize) can only be called from the render
  thread` and leaked the RD's textures**, only in this model. Not Betsy: `RenderingServerDefault::
  _assign_mt_ids` makes the main RD current on the render thread, `finish()` never hands it back, and
  `DisplayServerWindows` frees the RD on the main thread, so `~RenderingDevice`'s `finalize()` fails its
  `ERR_RENDER_THREAD_GUARD` and returns early, leaking every RID it owns. `finish()` now calls
  `rd->make_current()` once the render thread has exited: `docs/patches/godot-4.7.2/godot-4.7.2-render-thread-rd-handback.patch`
  (in `~/godot`, not yet committed on `retroxr-4.7.2`). Verified with an editor build: no finalize error,
  no leak report; stock 4.7.2 still shows both. **Desktop ships the OFFICIAL templates**, so the stock
  error stays on Windows until upstream fixes it (exit only, harmless). The custom/Tracy build also
  exited 3 on `Thread::release_main_thread` (`!is_main_thread_assigned`), `--version` included: Tracy's
  static `s_profiler` touches a `thread_local` during CRT start-up, MSVC's `__dyn_tls_init` then runs
  EVERY thread-local initialiser, and `Thread::caller_id` took `id_counter.increment()` before
  `id_counter(1)` was dynamically initialised -- 0 + 1 = `MAIN_ID`, so `make_main_thread()` returned
  early without setting the flag (found with a stack dump and a `/MAP` link). Upstream fixed it on master
  (30b9a76d04, `SafeNumeric`/`SafeFlag` constant-initialised), never backported to 4.7: carried as
  `docs/patches/godot-4.7.2/godot-4.7.2-safe-numeric-constexpr.patch`. Any `profiler=tracy` Windows build needs it; the
  Quest's (no profiler) has no known trigger.
- `QualityManager` logs which thread draws (`rendering on a separate render thread` / `the main thread`),
  read from `RenderingServer.is_on_render_thread()`: ProjectSettings does not report the override.
- The Quest (Mobile renderer under OpenXR) and Linux/macOS are untouched; try them separately.

## Restoring a room (2026-11-10)

`DevTools/perf/restore_perf_probe` replays a slot READ-ONLY, windowed (headless loads no shell threaded and draws
nothing, so it measures a different restore): each entry timed by type (its asset wait and its spawn), the
connection pass, then 120 frames. `--noprefetch` is the control for the prefetch, `--boot` starts the shell warm
alongside, `--twice` restores again once everything is cached (what is left is node building), `--roomload=` times
the room scene alone. **Copy the slot first and point `--file=` at the copy**; never run the real app against the
player's `user://` while another instance is up (its autosave writes the same slot). Run under the Tracy editor
build (recipe above) to see where a frame went: `tracy-csvexport -u`, then self time inside the long
`Main::iteration`s, stack-nested by interval.

Starlight Arcade autosave, 151 objects, desktop, stock 4.7.2, separate render thread. Runs vary by a few
seconds with other Godot instances on the machine:

| | before | after |
|---|---:|---:|
| pass 1 (spawn every object) | 15.1 s (6.8 spawn + 8.3 waiting on models) | 4.8-7.6 s (asset wait 5-700 ms) |
| first frame after | 0.67 s (the waits had drawn frames all along) | 1.3-1.6 s |
| restore to settled (pass 1 + connections + 120 frames) | 18.7 s | 8.2-10.9 s |
| everything cached (`--twice`) | 3.2 s | 2.1 s |

What it was, and what changed:
- **Models were loaded one entry at a time.** `_acquire_entry_assets` requested an entry's GLBs only when the loop
  reached it, so the loader threads idled between entries. `ScenePersistence.prefetch_assets` requests every
  entry's models up front, in restore order, and the loop's awaits find them done (`ModelWarmer.prefetch`). A
  system's model SCENE is in the list too (`SystemModelRegistry.packed_scene` load()ed 13 of them on the main
  thread, 1.06 s). A model row's `requires` names EVERY regional GLB (a Genesis waits for eight); with the
  prefetch they load side by side rather than in series.
- **A TV's model files were asked for only as the loop reached the TV** (2026-12-27), as nothing but its cabinet's scene
  names them. They stood in the pool's line behind what the objects before it had posted, eight seats' lights in the 90s
  bedroom: 534 ms of waiting, 4 workers, for three files that load in 9. `ScenePersistence.request_tv_levels` waits for the
  cabinets' scenes alone and asks for the files before the first object is spawned. Restore to settled 1.21 s on the old
  engine, 1.48 s on the new one, 1.11-1.17 s with this (`restore_speed_tests` `tvlevels/`).
- **Threaded loads are low-priority pool tasks**: `low_priority_thread_ratio` 0.3 of the pool, so ~6 loader threads
  on a 20-thread desktop and ONE on the Quest (`max_threads.android=4`, which is deliberate: the app is confined to
  three cores, commits `341ced9d` / `d33e46a8`). That is why the boot's shell warm now waits:
  `SceneManager._after_boot_room` holds `request_shells` + `warm_shells` until the boot room's content is ready
  (120 s cap). Started at once, it queued its 13 GLBs ahead of the restore's (FIFO) and built and drew each shell on
  the main thread under the curtain: 10-13 s and +1.4 GiB of texture beside this restore. Only a process that
  booted through `BootScene` waits; probes and suites warm as before.
- **Every pickable traced its outline at `_ready`**: `PickableHighlight` 1,372 smoothed-normal copies, each
  `surface_get_arrays` a round trip to a render thread busy uploading the room's textures (4.6 s under Tracy, the
  largest single cost). Overlays are now built with no mesh and traced the first time they SHOW (cached per mesh
  as before); `WidgetOutline.set_source` likewise traces on the first `sync(true)`. The first hover of a model not
  outlined before pays its trace then (a few ms; a big console's many meshes, more).
- **That first hover was a 126 ms hitch, and ShadowMerge's re-merges 35 ms, in play (2026-12-05, the profiler:
  `PickableHighlight._build_smoothed_mesh` x39, `ShadowMerge._build_mesh`).** Both were GDScript loops over every
  vertex or index, measured on 216k vertices / 810k indices: the index rebase of a merge 247 ms, the outline's
  normal smoothing 417-532 ms (the editor build; `SurfaceTool.generate_normals` is no faster, 495). Now: the
  rebase is native (`MeshArraysCache.triangles` holds the indices as float triples, offset with one
  `Transform3D` and turned back by `ints_of`: 28 ms for the same 810k, exact below 2^24 vertices); the outline
  reads through `MeshArraysCache` and not `surface_get_arrays` (no GPU read), and keeps its smoothed normals on
  disk beside the surfaces (`MeshArraysCache.derived`, tag `outline_normals`), so the smoothing runs once per
  model ever. A re-merge also REBUILT every group of its object, the unchanged ones too: `_unmerge` freed the
  proxies and `_proxy_meshes` holds weak references; `_merge` now holds the old meshes through itself
  (`shadow_merge_tests` `remerge/`). Each re-merge says why and what it cost: `[ShadowMerge] re-merged <obj>
  (<cause>): N of M shadow meshes built ...`; an outline worked out or slow, `[Highlight] outline of <mesh> traced`.
  Left: the first hover of a model never outlined on this machine still runs the smoothing loop once.
- **Every control walked the whole tree for the controllers**: `find_children("*", "XRController3D")` in each
  VRButton/VRKnob/VRSlider/VRHinge/PageGrab/pad `_ready`, 2.5 s for 230 buttons. `XrControllers.all(tree)` answers
  the same list and walks again only when a controller enters or leaves the tree.
- **`ModHooks` tested every added node against every watcher** (1.39 M `_matches` for 13,605 nodes, ~1.7 s).
  `_classes_of` works the answer out once per native class and per script; watcher changes drop the caches.
- `restore_speed_tests` holds each of these to the answers the slow way gave.

Left, measured, not done:
- Texture memory, +0.9-1.2 GiB by 120 frames after (`RENDER_TEXTURE_MEM_USED`), is NOT uncompressed mod
  textures. Counted (2026-11-11): the 444 imported `.ctex` the restore loads are ~405 MiB and all but one
  VRAM-compressed (BC7 234, BC5 normals 82, BC1 65 MiB; mod packs included), read from each file's header by
  `Tools/perf/texture_census.py` over a `--verbose` log; the textures made at run time are ~254 MiB
  (`restore_perf_probe --runtime-textures`), 175 of it the five books' pages, RGBA8 on desktop BY DESIGN (books.md:
  a Quest's pages are ETC2, and stock templates have no BC encoder); viewports ~60 MiB; labels ~16 MiB; the rest is
  the renderer's own (shadows, MSAA, reflections). Asset waste, FIXED 2026-11-11: `xenu.panasonic`'s LOD1 and
  LOD2 embedded the same images as LOD0 byte for byte, and Godot extracts a GLB's images per GLB, so the set
  loaded every map three times. 1.0.7 is built with RetroXR-models `build_mod.py`'s `share_images` (assets.json),
  which takes the staged GLBs' images out into files they all refer to: desktop textures in the pack 17 -> 7
  (34.6 -> 11.5 MB), the pack 6.8 -> 3.3 MB, every LOD rendered with the one decal texture. Any mod whose LODs
  repeat their images can list them the same way. `Textures/Media/rxr_disc_label.svg` (a texture only) imports
  VRAM Compressed, high quality: 1200^2 BC7 with mipmaps instead of 7.3 MiB lossless.
- What the uploads cost: the first frame after a synchronous restore is 3.3-3.6 s cold against 1.3-1.4 s with
  every texture already on the GPU (`--twice`, `SECOND first 10 frames`), so ~2 s is uploads and first draws. The
  async restore spreads that over its frames; what its 19.7 s is made of is ~150 frames of a settling room at
  60-100 ms each (scripts, physics, live viewports -- the probe has no camera, so not drawing the room).
- The first physics step with 151 new bodies (~430 ms under Tracy) and five books opening their PDFs in `_ready`
  (~220 ms with `pdf_cache` warm, 1.3 s cold).
- Spread across pass 1, none over ~350 ms: port covers' `create_convex_shape` (`cover_slots.gd`), model
  instantiation, mod object scene `load()`s, the core info database's one-time lazy load (399 `.info` files,
  `CoreInfoDatabase.load_from_project`, ~135 ms, paid by whichever object first asks), a mod's `_wear`.
- The room scene itself: 0.8-1.1 s by `load()` (BootScene) on desktop; `use_sub_threads` made no consistent
  difference.
- The Quest is not measured: the boot-warm wait should matter more there (one loader thread), and is OWED on device.

## The Starlight Arcade on a Quest 3, Perfetto (2026-11-13)

The desktop's autosave (242 entries: 31 consoles, 67 cables, 11 NAOMI bays, 9 cabinets) restored on a Quest 3
(Horizon OS 14), debug export of `master` + the working tree. **11-15 fps against 72.** The bare room (no slot)
holds 72 fps at App 5.9 ms, so it is the objects.

**Verdict: CPU-bound on ONE thread.** The main thread (`VkThread`, Godot's main loop on Android) is Running 98.5%
of wall time; every other app thread is under 3% (`_thread_loop` is a GDScript `Thread`, here the web file server's, not
the render thread). Godot's own `Frame time` counter: 58 ms. Physics runs 2 ticks a frame
(the cap), so the room also runs at half speed.

The GPU is NOT what holds it there (31% utilised, `app_gpu_ms` 16.75), but it is over 72 Hz's 13.9 ms on its
own: the 4x MSAA 2064x2163 eye buffer is 15.4 ms of it, the three full-size MSAA-1 surfaces ~0.6 ms each, a
2200x1643 surface (a viewport) and the 516x540 / 258x270 / 2x2 chains (glow / luminance) the rest. Fix the CPU
and the GPU is next. (53 ms of GPU in the first minute is texture upload and the shell warm, not steady state.)

Main thread, simpleperf with DWARF call graphs (no trace session running, so no tracer overhead), share of samples:

| | share | ~ms/frame |
|---|---:|---:|
| `SceneTree::physics_process` (2 ticks) | 53.5% | 31 |
| of it **`Xenu::VerletRope::_physics_process`** | **32.7%** | **19 (9.5 a tick)** |
| - `SolveSurfaceCollision` -> `get_rest_info` (a `Dictionary` per query through godot-cpp) | 16.5% | |
| - `SweepParticleContacts` -> `intersect_ray` | 9.6% | |
| - `StepEnd` -> `CapsuleShape3D::set_height` (every segment collider re-built every tick) | 4.2% | |
| `RenderingServerDefault::_draw` (of it `swap_buffers` / `_end_frame` = Adreno submit 14%) | 18.6% | 11 |
| `SceneTree::process` | 17.9% | 10 |
| all GDScript (`GDScriptInstance::callp`, both trees) | 22.8% | 13 |

Jolt's own step is 2.8 ms; the Jolt time in the flat profile (`QuadTree::CastRay` / `CollideAABox`, ~20%) is the
ROPE's queries. Script ranking from the Perfetto zones (inflated by the tracer, use for order only):
`grab_driver.gd` `_physics_process` 425 calls a frame (~212 live drivers a tick: everything seated in a snap zone
keeps one), `composite_cable.gd` 94, the nine cabinets (`arcade_cabinet_model` `_process`/`_physics_process`/
`_update_ghost` + `arcade_input._show_hands_only`) ~7 ms together, `handheld_input`, `animated_controller`, 21
`vr_hinge`s. A Theora decode (`VideoStreamPlaybackTheora`, the welcome clip?) shows at 1.5%.

**Levers, in order:** the ropes (why 67 settled cables are awake at all -- `XENU_ROPE_DIAG=1`; then raw
`PhysicsServer3D` queries without the `Dictionary`, and no `set_height` on an unchanged segment); grab drivers of
objects resting in snap zones; the cabinets' per-frame work while nobody is near; then the GPU's MSAA eye buffer.
Not measured: a RELEASE export (GDScript is slower in a debug template; the rope extension is `-O2` either way).

### The shared frame ring in a real room (2026-12-11)

`video_transfer_probe --room=1` (`room_ab_runner.gd`) runs the machines INSIDE the default room, swapped
in as BootScene does so its PlayerRig starts OpenXR and restores it, with each screen 1.5 m in front of
the player; `--machines=0` is the room alone, `--env=XENU_NO_SHARED_FRAMES=1` the control. Quest 3, the
bedroom at 72 Hz, Dolphin (Mario Kart: Double Dash!!, Vulkan) and mupen64plus_next_gles3 (GLideN64,
Ocarina of Time) side by side, 60 s a leg, two legs each way:

| | frame interval mean / p99 | missed refresh | GPU ms | Dolphin copy ms/frame | N64 copy ms/frame | CPU uploads |
|---|---|---|---|---|---|---|
| room alone | 13.89 / 16.57 | 0.02% | 10.74 | | | |
| shared | 13.89-13.91 / 15.94-16.87 | 0.02-0.16% | 9.45-10.97 | 0.10-0.11 | 0.38-0.51 | 0 |
| host copy | 13.89 / 15.36-16.40 | 0% | 10.97-11.00 | 0.47-0.48 | 3.15-3.20 | 3,584 + 4,319 |

The headset is fed 72 Hz either way: this room with two machines is not bound by the copy. What moves is
the emulation threads' time, and the N64's GL copy is 8x what the bare stage measured (3.2 against 0.39 ms):
with the room drawing, the async readback waits on a busy GPU. Read the N64's fps there as nothing: the
first run never called `SetAudioPlaying(true)`, so its sink took no audio, the brake measured nothing, and
mupen64plus_next_gles3 ran ~370 fps on its fps ceiling ALONE, which did not hold it (Dolphin's held 60).
The runner now switches audio on as `system.gd` does; in the app the N64 runs at speed (checked in a
headset). Why the ceiling alone does not pace that core on Android is unexplained and latent.

### Recipe: Perfetto on a Quest

- **The engine can emit Godot's zones into Perfetto** (`profiler=perfetto`; every engine zone and every GDScript
  call, through the system backend). Build the SDK amalgamation once (`sdk/perfetto.{cc,h}` from the v50.1 tag into
  `~/tools/perfetto-sdk`), then `ANDROID_HOME=C:/android/sdk ~/.local/bin/scons platform=android arch=arm64
  target=template_debug generate_apk=no profiler=perfetto profiler_path=~/tools/perfetto-sdk debug_symbols=yes`,
  `llvm-strip --strip-debug` a copy for the APK and keep the unstripped one for symbols (same build id).
  `place_engine.py --target debug --so <copy>`, export with `RETROXR_STOCK_ENGINE=1`, then `place_engine.py
  --target debug` to put the shipping engine back in the shared template.
- **Stock 4.7.2's `PerfettoScriptTracer` crashes within 30 s** (SIGSEGV in `~PerfettoScriptTracer`, any thread that
  runs GDScript): `__tracing_system_call` is one unlocked `static HashSet<StringName>` shared by every thread, and
  `tracing` is uninitialised. Fixed in `~/godot` `core/profiling/profiling.h` (`static thread_local`, `= false`);
  it touches only `profiler=perfetto` builds.
- `python Tools/perf/quest_perfetto.py capture --seconds 15 --categories godot --out x.pftrace`, then `analyze`.
  The Quest's GPU sources are `gpu.counters.oculus` / `gpu.renderstages.oculus` (no counter ids to list: it sends
  its own set). `godot_scripting` is ~270k events/s in this room: a 192 MiB ring wrapped and the lost interning
  packets made EVERY later Godot event unreadable (3.5 M `packet_skipped_seq_needs_incremental_state_invalid`) --
  hence `incremental_state_config` and a DISCARD buffer. `trace_start()` can be hours early (stale process stats):
  bound windows by `sched`.
- **A GDExtension's time is NOT zoned**: it shows as `physics_process` SELF time. Ask simpleperf:
  `simpleperf record --app com.xenu.retroxr -e cpu-clock:u -f 500 --call-graph dwarf,16384 --duration 5`, pull it,
  `binary_cache_builder.py -i perf.data -lib <dir with the unstripped libgodot_android.so>` (NDK `simpleperf/`),
  then the NDK's `simpleperf.exe report --symfs binary_cache --tids <main tid> --children --sort symbol`. `-t` alone
  and kernel events are refused on a retail headset; `--app` on a debuggable build works.
- The room slot folder on device was `user://scenes/xenu.starlightarcade%3Aarcade/` (the colon escaped, as on
  desktop) while the room was a mod; since 2026-12-01 it is the game's `arcade`, `user://scenes/arcade/`, and the
  first launch moves the old folder's slots there (`RoomMigration`). An older `…:arcade/` folder is read by nothing. Copy a desktop slot in through `run-as` and
  rewrite its absolute `C:/Users/<you>/retroxr/` paths to `/sdcard/Android/data/com.xenu.retroxr/files/`.

### The cause was not the rope: cabinets pushing on their own doors (same day)

`XENU_ROPE_DIAG` / `rope_frametime` on the headset: 47 of 68 cords awake, 26 with an END moving 100-340 mm a
tick. Restored on a desktop (`restore_perf_probe --room=<mod room> --no-replay --rope-census`, under a scratch
`APPDATA` so the room's own restore reads a COPY of the slot), the ends were on NAOMI cabinets (New Net City, Aero
City, NAOMI Universal: mod models through `ArcadeCabinetFromModel`) flying about the room at up to 14 m/s and
26 rad/s. 8d764ebf / b8eba004 / cff1e958 gave a model's doors and tray solid `AnimatableBody3D`s on the World
layer, as CHILDREN of the cabinet's RigidBody3D, whose mask takes that layer: Godot does not exempt a body from
its descendants, so each cabinet pushed against its own doors for ever. Fixed with a collision exception
(`_exempt_from_own_cabinet`; `arcade_bay_tests` "every door body is exempt", 0 of 3 before). Desktop, same slot:
awake cords 37 -> 5, rope 6 -> 1.1 ms a tick, probe frame ~27 -> ~11.8 ms.

**Probe trap:** a mod room whose root is `xr_init.gd` with a `scene_id` restores its own slot; replaying `--file`
on top (the probe's default) doubles every object, bodies inside bodies, and reproduces nothing real.

### What is left on the Quest: the GPU (18 fps, 47-53 ms GPU)

With the cabinets standing where they belong (they had flown out of view before), the eye viewport is GPU-bound.
`vrsprobe.cfg` `"sweep"` (QualityManager; several what-ifs in one boot, each against a fresh baseline, because a
relaunch points a headset on a desk somewhere else), eye viewport GPU per frame:

| removed | GPU ms | saves |
|---|---:|---:|
| (baseline, 1,230 draws, 1.06 M primitives) | 53 | |
| every spawned object | 7.1 | 46 |
| the room's `Set` (its 18 lights, probe, shell) | 28.1 | 25 |
| the 18 lights | 39.3 | 14 |
| all but the 4 strongest lights | 45.7 | 7.4 |
| the reflection probe | 53.2 | 0 |
| lights AND probe | 27.6 | 26 |
| MSAA 2x -> off | 39.1 | 14 |
| lights, probe and MSAA | 21.1 | 32 |
| every cord (VerletRope tubes, 243 k primitives) | 48.1 | 5.3 |
| outside backdrops / neon / glass / shell | | <= 1.6 |

`bisect_scenes`: only `system` (31) saves real time alone (10.6 ms), the TVs 2.4; the rest is +-2 ms noise
each and 46 ms together. The cost is the props being SHADED by Godot's lit path: the Starlight Arcade bakes its
shell but lights every prop with 18 real lights (no `ShellLighting` / `PropLighting`, which the built-in rooms
use on a headset to put props on a baked, unshaded shader). Lights alone off is the cheap variant only once the
probe goes too (26 ms); the count of lights barely matters (4 kept: 7.4). `debug_draw` 3 (overdraw) SIGTRAPs the
mobile renderer: do not sweep it. The CPU is next after that: ~35 ms of the 58 ms frame is real work at two
physics ticks a frame (the rest is the driver waiting on the GPU).

### The GPU follows the DRAW count (same day, more sweeps)

The props' cost is not their lighting model and not their pixels. Measured on the headset (eye viewport GPU, the
same pose within each run):

| what | GPU ms | draws |
|---|---:|---:|
| baseline | 52.5 | 1,222 |
| every StandardMaterial3D per-VERTEX (3,276 of them, census-checked) | 52.8 | 1,211 |
| mesh LOD threshold 1 -> 64 px | 50.2 | 1,231 (prims 1.06 M -> 0.79 M) |
| eye buffer 0.85 / 0.7 | 43.4 / 38.0 | |
| eye 0.85 + MSAA off / eye 0.7 + MSAA off | 30.3 / 28.9 | (a floor that does not follow pixels) |
| hide parts under 5 / 15 / 40 cm | 39.3 / 29.2 / 16.5 | 707 / 316 / 136 |
| hide everything past 3 m / 2 m | 17.2 / 4.1 | 257 / 8 |
| **detail cull k 150 / 80 / 40** (below) | **41.2** / 36.3 / 29.7 | 790 / 585 / 338 |
| k 40 + MSAA off + eye 0.7 + no prop lights | 12.7 | 335 |

Roughly 30-50 us of GPU a DRAW on a Quest 3 here, lights included, and pipeline compiles were flat across every
step (not the ubershader fallback). The memory counters (~138 MB written a frame, the size of the whole 4x
eye buffer) say the driver renders this pass to system memory rather than in tiles (WRONG, see "MSAA and the draw count" below), which is why MSAA costs
14 ms; that it does so for a 1,200-draw pass is the driver's heuristic, not something Vulkan exposes.

- **Shipped: size-scaled detail culling** (`QualityManager.detail_cull_k`, 150 on a Quest, desktop untouched): a
  part `s` m across stops being drawn beyond `s * 150` m (~8 px on the eye buffer; never under 1.5 m), set as its
  `visibility_range_end` when it enters the tree; a range its author set is kept. 52.5 -> 42.1 ms, 1,222 -> 787
  draws; the room runs 21 fps where it ran 17-19. `vrsprobe.cfg` `"detail_cull_k": 0` is the control.
- **Not shipped, and why:** per-vertex shading (no gain, coarser specular); `rendering/shading/overrides/
  force_vertex_shading.android` HANGS the room's restore for good (every thread asleep right after the model
  prefetch, twice, the stock 242-object slot too): it compiles vertex lighting into every custom shader as well.
  MSAA off, a lower eye buffer and fewer prop lights all reach 72 only together and at a visible price.
- **What would reach 72 without that price is fewer draws a console**: 25-65 each (`nds_primitive` 65,
  `ps2slim` 53, `gamecube` 52, `playstation` 49), one per surface. Merging each model's static surfaces by
  material (at export, RetroXR-models, or at spawn on the headset) is the remaining lever; the CPU, ~35 ms a frame
  of real work at two physics ticks, is the other half of reaching 72.

`vrsprobe.cfg` keys added for this (`QualityManager._probe_sweep`): `sweep` [steps of `hide`, `hide_groups`,
`hide_class`, `hide_small` (m), `hide_far` (m), `lights_off`, `max_lights`, `msaa`, `eye_buffer`, `lod_threshold`,
`debug_draw` (1 = unshaded; 3 = overdraw SIGTRAPs the mobile renderer), `detail_cull_k`, `shading_census`], each
printing the pipeline-compile counters too. `restore_perf_probe` gained `--gpu-census --no-shadows` and `--set-census`.
- **Tried and taken out: merging each object's static surfaces at spawn** (one mesh a material, originals on
  `layers = 0`, unmerged when a hand comes near or a part changes). Merged whole, the small parts lost their own
  culling: 1,054 draws and 1.29 M primitives against 815 / 0.78 M culled, +4.6 ms GPU. Merged by size bucket with
  each bucket's far distance: still 1,019 draws against 816, +2.9 ms. Per-part culling drops more than merging
  saves in this room; a merge pays only at EXPORT, with LODs and culling designed around it (RetroXR-models).
- **The CPU is the other half**: VrApi CPU+GPU 90-96 ms at 20-21 fps, the main thread ~35 ms of real work at two
  physics ticks a frame. Fixing only the GPU leaves the room under 30 fps.

### The pipeline on the Quest, later the same day (what moved the frame rate)

Measured by VrApi FPS/App on the headset, the Starlight Arcade save, the headset resting in one pose:

| change | fps | App (GPU) ms |
|---|---:|---:|
| cabinet self-collision fixed, detail cull k 150 | 21 | 37 |
| + `RuntimePropVolume` and double-sided prop shader (props off Godot's lit path) | 22 | 28 |
| + separate render thread on Android (`thread_model.android=2`) | 26 -> 33 | 27 (frame synthesis removed) |
| + detail cull k 80, eye buffer 0.85 | 46 | 19 |
| + MSAA off | 56-60 | 13 |
| + k 60, eye 0.8 (CPU-bound from here, GPU 75%) | 60-63 | 11 |

- **CPU and GPU were SERIAL** on Android: one thread ran the scripts, recorded the frame, then waited in
  `swap_buffers` for the GPU, so a frame cost CPU + GPU. The separate render thread overlaps them. Two engine fixes
  were needed for it and for cold shader caches (both committed on `retroxr-4.7.2` in `~/godot`; engine-patches.md):
  - `shader_rd.cpp`: a POOL thread compiles a shader group inline instead of queueing a group task and blocking on
    it (`wait_for_group_task_completion` does not run queued work): mesh loads held all four Quest workers in
    `mesh_generate_pipelines` and the restore hung for good on any cold cache (first boot after a shader change).
  - `worker_thread_pool.cpp`: the render thread (the pool thread holding the pump task in separate mode) never
    collaborates on queued work while it waits. It picked up a resource load whose `texture_set_path()` flushed the
    render queue on the same thread, re-entering `_draw` while the main thread held the loader's locks: 1 boot in ~11
    hung. A first fix in `pipeline_hash_map_rd.h` (only the pipeline-compile wait) was not enough; this one held 10/10.
  Stacks were taken with lldb-server via run-as (quest-device.md) and symbolised by relinking `bin/obj` without `-s`.
- **The rope went NaN under the render thread** (5 M `must be normalized` lines, 6 fps). Guarded in the extension
  (StepBegin re-lays a non-finite cord, CouplePlug never applies a non-finite force) and in `PlugTether.reel_in`.
- **Frame synthesis** (`xr/openxr/extensions/frame_synthesis`, XR_EXT_frame_synthesis) is available on a Quest 3 and
  enables, but VrApi never showed SpaceWarp engaged (`SP=N/N/N`) and it cost ~6 ms GPU: removed.
- **Rope switches on a headset: clear them with an EMPTY value** (`setprop debug.xenu.rope_diag "''"`). `0` is a value,
  and `RopeSwitch` treats any value as ON: every measurement after "switching them off" ran with diag and frame timing.
- Uniform light specialization (one pipeline per material, `MULTIPLE` light loops for every draw) measured WORSE
  (51.6 vs 42 ms) and was reverted; per-vertex shading measured nothing.
- What is left is CPU at ~16 ms with the render thread: GDScript ~50% of the main thread, the rope ~24% (queries
  returning Dictionaries; handed to the rope session), the welcome panel's Theora clip ~6% while it is open.

### Release build, the same room (2026-11-13, evening)

A RELEASE export installs over a debug one with the debug key
(`GODOT_ANDROID_KEYSTORE_RELEASE_PATH/_USER/_PASSWORD` = `%APPDATA%\Godot\keystores\debug.keystore`,
`androiddebugkey`, `android`); it is not debuggable, so the probe cfg goes to
`/sdcard/Android/data/com.xenu.retroxr/files/vrsprobe.cfg`. Release GDScript is cheaper: the CPU stopped being
the limit and the GPU became it.

| settings (release) | fps | App ms | GPU% |
|---|---:|---:|---:|
| eye 0.8, MSAA off, detail cull k 60 | 69-71 | 13.0 | 98 |
| eye 0.75, MSAA off, k 60 | 65-69 | 13.1 | 97 (resolution no longer moves it) |
| eye 0.8, MSAA off, **k 40** | **70-72** | **11.3** | 88 |

- The remaining GPU follows draws and vertices, not pixels: what is left to buy is fewer draws a model and LODs
  on the dense models, not resolution.
- Changing foveation mid-session (to MAX) got the app killed by lmkd (`LMKKillNotifier ... RetroXR`): free memory in
  this room runs 290-900 MB, and the swapchain/VRS reallocation tipped it.
- Script profile (`vrsprobe` `profile_scripts`, debug): 7.7 ms a frame in 619 callbacks of 127 scripts; the 213
  grab drivers are 0.9 ms (call overhead, the rest early-out), everything else 0.05-0.6 ms each.

### The governor judges loaded rooms at the player's settings (2026-11-29)

A Quest's bedroom was stored at step 6/6 (eye 0.8x, MSAA off) at a 2.0x eye buffer, though the EMPTY bedroom holds
72 fps at 2.0x with the governor off (`VrApi`: 72.4 and 72.5 fps, App 8.3-8.6 ms, MSAA 2x, foveation 2, a still
headset). Two causes, both fixed in `quality_governor.gd`:

- It judged the room behind a loading curtain: the menu built 541 previews behind one for 8.6 minutes at 46-67 fps.
  Nothing is judged while `LoadingOverlay` is up, and a room's arrival waits for the last curtain to lift.
- Its memory was keyed by the room alone and only ever raised, so one bad session stuck at every setting after it.
  **The memory is GONE (later the same day)**: every room starts from the player's settings, nothing is saved, and
  the old `user://quality_governor.json` is deleted at the first room. Keyed by settings, one heavy Wii U session
  still lowered that room at those settings at every launch after it.

The Graphics page shows the governor's live state under its switch (`QualityManager.governor_status()`,
`SpawnMenuGraphicsView.governor_line`): the step, what each step lowered against the player's own value, and the
last window's frame rate and GPU time. `quality_tests` `auto/` `line/` `up/`.

**It steps back up** (a heavy core switched off leaves the room light again): a window counts toward it when the
frame rate holds AND Godot's GPU timer for the root viewport (`viewport_get_measured_render_time_gpu`), scaled by
what undoing the last step costs, fits in 75% of the frame (13.9 ms at 72 Hz; the compositor's ~2.3 ms is not in
the reading). Three such 4 s windows in a row undo one step. An eye-buffer step costs its pixel ratio (0.9x back to
a 1.75x setting is 3.8x, so it waits for a light room), MSAA 1.3x and a cull 1.15x (estimates). A step down within
30 s of a step up doubles the windows wanted (up to 24). No GPU reading, no step up (logged once). Whether the
timer reads on a Quest's multiview frame is OWED a device check.

### Physics ticks once per displayed frame on a headset (2026-11-13, late)

With the quality governor at its last step the room held 68-71, not 72, with the GPU at 88-92% and App ~11.4 ms:
room to spare on both, so the misses were a periodic spike. Physics ticked at the project's 90 Hz under a 72 Hz
display, so every fourth frame ran TWO physics ticks (Jolt, every awake cord, grab drivers, every
`_physics_process`). `QualityManager._match_physics_rate` now sets `Engine.physics_ticks_per_second` to the
display rate on a headset (desktop stays at 90: the rope oracles are measured there). The rope steps with the delta
it is given (`slice = delta / substeps`), so the longer tick is a longer step, not a stiffer cord; anything counted
in TICKS (a rope's forced sleep after 720, a grab driver resting after 30) now takes 1.25x as long.
`vrsprobe.cfg` `"physics_hz": 90` is the control arm.

| release, default settings, governor at step 6/6, 40 s each | mean fps | seconds under 71 |
|---|---:|---:|
| physics 90 Hz (control) | 71.1 | 11 |
| **physics 72 Hz** | **72.1** | **1** |

### MSAA and the draw count, read from the GPU's own counters (2026-11-13, night)

The earlier line that the eye pass renders "to system memory rather than in tiles" was WRONG. Perfetto's
`gpu.renderstages.oculus` shows one slice per eye pass (`1344x1408 | 24 bit depth | 8 bit stencil | MSAA = 2`) and
no bin/sysmem label, but `gpu.counters.oculus` averaged over each pass settles it. Release build, governor off,
eye buffer 0.8, the same pose; `Tools/perf/quest_eye_pass.py <trace>...` prints this table from a
`quest_perfetto.py capture`:

| per eye pass | fps | pass ms | vertices shaded | primitives | writes | reads |
|---|---:|---:|---:|---:|---:|---:|
| MSAA 2x, detail cull k 150 (1,222 draws) | 42 | 22.7 | 2.09 M | 2.31 M | 33.9 MB | 102 MB |
| MSAA 2x, k 40 (~340 draws) | 60 | 15.3 | 1.53 M | 1.68 M | 26.8 MB | 81 MB |
| MSAA off, k 40 | 72 | 11.3 | 1.07 M | 1.34 M | 23.9 MB | 61 MB |

- **The pass IS tiled and MSAA resolves on chip**: MSAA adds 3 MB of writes (sysmem 2x would write 30+ MB more
  samples); ~24-34 MB is the resolved eyes plus depth. Bandwidth is not what MSAA costs.
- **MSAA costs GEOMETRY**: 2x samples double a pixel's tile memory, so the frame splits into about twice the bins,
  and a tiler re-runs each draw's vertices for every bin it lands in: +43% vertices shaded, +4 ms. The pass is
  vertex-heavy for a VR scene (31-39% of GPU time shading vertices, 176 ALU instructions a vertex), so the bins hurt.
- **"The draw count cost" is mostly vertices times bins**, the draw count being its proxy: culling 1,222 -> ~340
  draws saved 7.4 ms (~8 us a draw, its vertices included, not the 30-50 us measured in debug with lit props).
- Fragments shaded are ~14-20 M a pass for 3.8 M eye pixels: ~4x overdraw, the next thing to look at.
- So the levers, in order: fewer VERTICES (LODs that actually drop on the dense console models; the props' vertex
  shader, 176 ALU, is worth reading), then fewer bins (MSAA, eye buffer), then draws. MSAA comes back for free
  only once the geometry it multiplies is small.

### Meta's foveation is the only one; RetroXR's own map flashed black (2026-11-29, removed 2026-12-05)

Foveation is the headset's own density map, given to the renderer through `VRS_XR`
(`QualityManager.apply_foveation`). RetroXR's own generated map (`VRS_TEXTURE`, the "Godot" choice of the old
Graphics > Foveation Method row, the sections below) put fully black frames on a Quest 3's screen, about one in
three (screen captures 5 of 15 black with it, 0 of 30 with foveation off), and a picture fixed in space after an
eye buffer change. Meta's map later blinked the same way, from an engine bug that needs direct drawing, foveation and
MSAA together (bedroom-probe.md, "What came of it"); it may have been this one too, not tested. At the time: on 2026-12-05 the map, its menu row, the saved
`foveation_method` key (now ignored on load) and the `vrsprobe.cfg` knobs that drove it (`vrs_mode`,
`vrs_radius`, `vrs_strength`) were deleted. The sections below that measure "our map" are history; the
`fov_pattern` probe still measures what Meta's map really does.

- Meta's density maps exist only on eye images made while the OpenXR foveation level is ABOVE ZERO.
  The project creates them at 0 (`xr/openxr/foveation_level=0`), which is why the runtime used to log
  `chain has no foveation images` and why "XR_FB foveation is inert" was measured here before. With Meta
  chosen, the level stays at 1-3, foveation Off included (the viewport just stops reading the map),
  and eye images remade by an eye buffer resize take the level of the moment. A switch to Meta in a
  session that began on Godot waits for the next resize or launch.
- The tell is the runtime's own line, never ours: logcat `SwapChain_Vulkan_Foveated`
  `Imported foveation resources` (the maps exist) against `chain has no foveation images`.
- Measured by the player in the headset: Foveation High against Off at a 1.75x and 2.0x eye buffer, High
  holds 72 fps and Off does not; the lower-rate edge cannot be seen. At Off, 1.75x had the GPU 99% busy
  at its top clock (640 MHz), App 10-12 ms + TW 2.3 ms against 13.9.
- Godot's PR #124344 (master, 2026-10-16: subsampled images with no density map, and a warning for
  foveation without `VRS_XR`) is NOT in our 4.7.2 engine and is not needed for this: subsampled images
  stay off and Meta's method sets `VRS_XR`.

### Glow and foveation together (2026-12-25)

Godot's manual (OpenXR Settings, "Foveation Level") says foveation "is disabled if post effects are used such as glow",
naming no renderer. Read in the engine, that is the COMPATIBILITY renderer, whose glow draws the room into a buffer of
its own that the headset's foveation is not on. RetroXR is on Mobile, where the density map is bound to the main pass
either way and glow refuses only the subsampled images (the class reference says exactly that). Measured on a Quest 3,
the headset's own level 3, `"fov_load": 60`, the starting view (28 draws), GPU ms, two rounds each:

| | foveation OFF | foveation 3 | saved |
|---|---:|---:|---:|
| glow on | 9.64, 9.70 | 5.76, 5.55 | 4.0 |
| glow off (subsampled) | 9.27, 9.48 | 3.69, 3.73 | 5.7 |

So glow keeps about 70% of the saving. Without the load, foveation on, VrApi's App time is 3.5 ms with glow and 2.45 without.

### A Quest does warn an app about heat (2026-12-25, logged, nothing acts on it)

`OpenXRInterface.cpu_level_changed` / `gpu_level_changed` (`XR_EXT_performance_settings`; the names mislead, they carry
a warning level and not a clock) reach an app on a Quest 3. Measured with a bare listener app and the runtime's own
switch, `adb shell setprop debug.oculus.forceThermal N` (`''` to clear), sub domain THERMAL (2) every time:

| forced state | warning | what the headset did (an empty scene) |
|---|---|---|
| 1 | GPU normal -> warning | nothing: 72 fps, same clocks |
| 2 | nothing new | half the frame rate (45 of 90; the display went 72 -> 90 Hz, unexplained) |
| 3 | CPU normal -> warning | clocks capped, CPU 4 -> 3 and GPU 3 -> 2; back to 72 Hz, 36 fps |
| 4 | CPU and GPU warning -> impaired | the same |
| cleared | both -> normal | full rate again within 5 s |

Each arrived within ~20 ms of the runtime's `perfmgr: New thermal state`. Android's own
`cmd thermalservice override-status` moves none of it. **OWED:** a really hot headset: how long there is between
the first warning and the halved frame rate, which is the time quality could be lowered in. `HeatLog` is there to
find out: a `[Heat]` line for every warning, for the frame rate falling under 80% of the display's rate after one (with
how long that took) and for the end of it, each with the room and the quality in force. Warnings go to
`user://logs/godot.log` at once (`run-as com.xenu.retroxr cat files/logs/godot.log`; the last five runs are kept), so
a long session is not lost with logcat. `quality_tests --only=heat`. The levels themselves (`set_cpu_level`, `set_gpu_level`) are not used: the menu rows
for them went on 2026-11-29.

### Foveation that follows the eyes (2026-12-25)

On a headset that tracks eyes (Quest Pro, Meta VR Glasses; no Quest 3 or 3S) the sharp part of the density map moves
with the gaze: `Scripts/XR/eye_tracked_foveation.gd`, applied from `QualityManager.apply_foveation`, over the engine
switch in engine-patches.md. Meta's map for it is cut closer round the middle, so it saves more at the same level and
is WRONG for eyes nobody follows. Hence:

- It is on only with the option on (Graphics > "Foveation Follows Your Eyes", saved as `foveation_eye_tracked`,
  default on), foveation not Off, AND `com.oculus.permission.EYE_TRACKING` granted. Else the fixed map, as before.
- The dialog is raised once a run, when consent is all that is missing and the player is in the room (an unanswered
  one stops an app that is still starting), and again when the player turns the option on.
  `xr/openxr/extensions/automatically_request_runtime_permissions` is off so the OpenXR plugin does not ask at every
  launch whatever the option says. That covers spatial data too, which `SpatialPermission` already asks for itself.
- The gaze never reaches RetroXR: the headset gives the engine an offset for the map.
- `retroxr_build_stamp`'s export plugin declares the permission. The preset's `meta_xr_features/eye_tracking` does
  nothing unless `xr/openxr/extensions/eye_gaze_interaction` is on, which would hand the app the gaze: the first
  export had no permission for that reason. Check an APK with `aapt2 dump permissions`.
- Log: `[Foveation] eye tracked: ...` says what decided it, and five seconds later whether the headset gives a gaze
  (it does not while eye tracking is paused in the system).

On a Quest 3 (2026-12-25) it says "not on this headset", asks nothing, and the fixed map runs as before.

**OWED:** a headset that tracks eyes: the dialog, the picture, what it saves, and the refused and paused cases.

### Foveation on the Quest 3 is a density map, and at eye 0.8 it buys little (2026-11-13, night)

VrApi's `Fov=0` does NOT mean foveation is off: it reports only the RUNTIME's level, which `apply_foveation()` keeps
at 0 on purpose while Godot's own `XRVRS` map is bound (`VRS_TEXTURE`). The Adreno 740 has NO shading-rate
attachment (`attachment_supported` false) and a density-map one, so `_vrs_detect_method` takes the density map on
this headset; both our map and, with `vrsprobe` `"vrs_mode": "xr"`, the runtime's are bound and valid (checked with
temporary engine logging, then reverted: an engine patch to "prefer the density map on Android" was a no-op here).
Release, cull k 40, MSAA 2x, eye 0.8, per eye pass (`quest_eye_pass.py`):

| foveation | fps | pass ms | fragments |
|---|---:|---:|---:|
| OFF | 62 | 14.7 | 15.2 M |
| HIGH, our map (the default) | 60 | 15.3 | 15.8 M |
| HIGH, the runtime's map (`vrs_mode` xr) | 58 | 15.7 | 16.3 M |
| MAX, our map (r 5 %, strength 10) | 70 | 13.0 | 13.8 M |

- At eye 0.8 HIGH is noise; only MAX pays (-1.7 ms), and it was "visibly blocky" at 1.75x in September. The big
  September gains (34 -> 69 fps) were at eye 1.75x, where the pass was fragment-bound; at 0.8 it is vertex-bound.
- The fragment counter barely moves even at MAX: the density map does not cut the vertices replayed per bin,
  which is what MSAA multiplies. Foveation does not bring MSAA back here; fewer vertices does.

### What the Quest 3 actually does with the foveation map (2026-11-13, later)

The report was "foveation only does the bottom third, and it changes with the eye buffer". Both were real:

- **Godot's `XRVRS` measures from the focus against half the buffer's SHORT side, in every direction.** The Quest
  3's lens centre is NDC (0.2425, 0.1932): 62% across (temple side) and 40% down the eye. So HIGH (radius 20,
  strength 2) reached its coarsest rate 29% of the eye height below the centre, the bottom third, and never above it
  inside the visible lens.
- **The boot map was centred on a placeholder.** `get_projection_for_view` answers (0.115, 0.0) until the runtime
  has located its views, which is not symmetric, so the old "retry while the focus is zero" never retried. Any eye
  buffer change rebuilt the map on the real focus and the pattern jumped. `QualityManager` now looks again
  (`FOVEATION_FOCUS_CHECKS`) and rebuilds only when the focus moved.
- The map is RetroXR's own now (`_make_foveation_map`): distance as a fraction of the way from the lens centre to
  the edge on that side, so every edge is reached together at any eye buffer size.
- **OpenXR answers `get_projection_for_view` ONLY on the render thread** (`openxr_api.cpp` `get_view_projection`).
  With the Quest's render thread separate (`thread_model.android=2`, v0.14.0) every read from `QualityManager` failed
  with `!rendering_server->is_on_render_thread()` and a GDScript backtrace (84 in three minutes, measured
  2026-11-20), and every map sat on (0, 0). `_lens_foci` now queues the read with `RenderingServer.call_on_render_thread`
  and builds on the last value read; `_on_lens_foci` rebuilds once when it changes (single-threaded, it reads
  inline). On the Quest 3 after the fix: no error, the map rebuilt on the read 0.4 s after boot.

**Measure the rate, never infer it from the map.** `vrsprobe.cfg` `"fov_pattern": true` covers the view with one
random colour a fragment; `adb exec-out screencap -p > cap.png` and `python Tools/perf/fov_pattern_map.py cap.png
--focus 0.2425,0.1932` print the block size in every cell of each eye (the capture is the eye buffer, undistorted).
What it showed on the Adreno 740, non-subsampled, MSAA 4x:

- **Full rate or 2x2 blocks, nothing coarser**, whatever the map asks. MAX is 2x2 over most of the eye, not 1/16.
- **2x2 begins about a fifth of the way to the edge after the map reaches its coarsest value**, with ragged,
  tile-shaped edges. A gentle ramp never gets there: radius 33 strength 1 was full rate over the whole visible lens.
- An outer strip about 190 px wide on the temple edge stays at full rate in every map (cause unknown).

Arcade, release, eye 1.229x (2064x2163), MSAA 4x (the log's "msaa 2" is the enum), governor off, one still view, `VrApi` App ms over 25 s:

| map (radius, strength; new measure unless said) | fps | App ms | 2x2 begins (way to the edge) |
|---|---:|---:|---|
| OFF | 35.9 | 24.5 | - |
| old HIGH (XRVRS 20, 2, placeholder focus) | 31.2 | 28.0 | bottom third only |
| old MAX (XRVRS 5, 10) | 37.8 | 23.2 | not measured |
| 33, 1 (a ramp) | 26.6 | 32.3 | never |
| LOW 60, 10 | 30.8 | 28.7 | ~0.9 |
| MEDIUM 44, 10 | 32.1 | 27.1 | ~0.75 |
| HIGH 28, 10 | 32.8 | 27.0 | ~0.6 |
| MAX 5, 10 | 35.0 | 24.8 | ~0.35 |

- **Binding the density map costs about 8 ms here with nothing foveated**, and 2x2 over most of the eye only wins
  it back. In this view no tier beats OFF. One view, one run a row (HIGH repeated: 32.33, 32.25).
- A mid-session resize to 1.75x got the app killed again (lmkd), as above; `"boot_eye_buffer"` sets it from the
  first frame instead (`"boot_msaa"`, `"boot_glow"` likewise: set, never saved).

**Why OFF wins: foveation saves no work on this path, and the frame is geometry-bound.** Perfetto, eye pass only,
the same view (eye 1.229x, MSAA 4x): fragments shaded 26.0 M OFF, 26.7 M HIGH, 26.3 M MAX, 30.7 M for the ramp
(which also writes 56 MB against 40). All the extra time is inside the main pass; no pass is added. 2x2 over most of
the eye and as many fragments as before: the non-subsampled density map shades a tile small and expands it (not
proven; the counters do not tell scene fragments from expansion). And there is little to save. `VrApi` App ms:

| eye, MSAA | OFF | HIGH | MAX |
|---|---:|---:|---:|
| 1.229x, 4x | 24.5 | 27.0 | 24.8 |
| 1.229x, off | 19.0 | 19.7 | 18.5 |
| 1.75x, 4x | 31.6 | 35.6 | app died (cause not established) |
| 1.75x, off | 25.7 | 26.5 | 24.2 |

- Twice the pixels (1.229x -> 1.75x, MSAA off) is 19.0 -> 25.7 ms: about a third of the frame scales with pixels,
  the rest is geometry. Foveation can only touch that third and its own cost eats it: +-1 ms at every size, MSAA or
  not. September's 24.8 -> 11.9 ms at 1.75x was a fragment-bound room (lit prop shaders); flat prop shaders and
  near-first drawing have since removed the fragment cost foveation was saving.
- Glow is part of the overhead: glow off, HIGH is 26.1 against 25.3 OFF (0.8 ms, not 2.5).
- **The headset's own map (`vrs_mode` xr, VrApi `Fov=3`) is full rate over the whole eye** by the pattern, at
  29.1 ms. Subsampled images are refused while glow is on ("rendering features in use": glow is a separate post
  pass); with glow off the warning goes, the pattern is still full rate and the frame 27.7 ms. Whether the swapchain
  was really subsampled, and why the runtime's map is inert, are not established. Nothing hung.
- MSAA 4x is 5.5 ms of this view at 1.229x (24.5 against 19.0).

**The density map works; this room has nothing for it to save (same day, later).** `"fov_load": 60` makes every
fragment of the pattern 60 sines dearer, a fragment-bound frame on demand. MSAA off, eye 1.229x:

| | OFF | HIGH | MAX | runtime map, level 3 | the same, subsampled |
|---|---:|---:|---:|---:|---:|
| load, glow on (fps / ms) | 28.8 / 29.7 | 35.9 / 23.4 | 41.0 / 20.4 | | |
| load, glow off | 31.9 / 26.7 | | 44.7 / 18.8 | 35.8 / 23.4 | 37.8 / 22.8 |

MAX removes about 82% of the load and HIGH 65%: +42% and +25% fps. Without the load, a map that asks for full rate
everywhere (`"vrs_strength": 0`) prices the map itself, and MAX against it is all the fragment shading there is:

| MSAA, glow | OFF | map bound, nothing coarse | MAX |
|---|---:|---:|---:|
| 4x, on | 24.5 | 26.1 | 24.8 |
| off, on | 19.0 | 19.7 | 18.5 |
| 4x, off | 25.3 | 26.0 | 23.9 |
| off, off | 18.2 | 18.8 | 17.5 |

- The map costs 0.6-1.6 ms and MAX wins back 1.2-2.1: fragment shading is about 2 ms of an 18-25 ms frame.
- Perfetto counters over the eye pass, OFF against MAX (MSAA 4x, glow on): fragment instructions 107 -> 62 G/s,
  instructions a fragment 74 -> 32, "% Nearest Filtered" 39 -> 58, fragments shaded unchanged (so that counter is
  no measure of foveation: cheap fill-in fragments replace scene ones, the expansion), shaders busy 53% -> 45%, and
  the pass 24.7 -> 25.6 ms. **The shaders are idle half the pass with foveation off**: about 3 M triangles a
  pass, and it is not shading the GPU waits on (which stage is not shown by these counters).
- With the governor on (normal play: step 6, eye 0.8x, MSAA off) the room holds 72 fps at 9.8 ms with foveation
  OFF, HIGH and MAX alike.
- The runtime's own map does save shading under load (3.3 ms) while the pattern is full rate over the visible lens:
  it coarsens the hidden border. Subsampled images add 0.6 ms to that. Without a load both are slower than OFF.
  Runtime level 4 is not a level (VrApi `Fov=0`); the engine then falls back to its own ramp, 33.0 ms.
- **Geometry is the limit, measured:** the same view and pixels (eye 1.229x, MSAA 4x, glow on), only
  `detail_cull_k` moved, App ms OFF / MAX: k 0 26.9 / 27.8, k 150 (default) 24.5 / 24.8, k 40 18.4 / 18.0, k 15
  14.3 / 13.0 (61 -> 65 fps). Culling alone halves the frame; at k 15 the pass is 1.6 M polygons against 2.9 M,
  shaders busy 63% against 53%, and only there does MAX begin to pay (6%).
- **Foveating the geometry was tried and removed.** Shrinking a part's detail-cull range outside the middle of the
  view (nothing inside 25 degrees of straight ahead, a fifth of the range at HIGH and a tenth at MAX by 45 degrees,
  300 parts looked at a frame) returned 0.8 ms in that view: HIGH 26.3 against 27.0, MAX 23.9 against 24.8, OFF
  24.4. What costs there is in the middle of the view. (Its first build crashed the headset: a freed part read out
  of a typed array.)
- So foveation pays in proportion to fragment cost, and the rooms' flat shaders left almost none: about 2 ms is
  the most it can ever return here. It becomes worth having again only where a frame is fragment-bound: after the
  geometry is cut, or with dearer materials.

### Overdraw: opaque surfaces drawn near first (2026-11-13, night)

The eye pass shaded ~4x its pixels. Godot's mobile renderer orders opaque draws by shader and material, and its
depth slice is a sixteenth of the far plane (4000 m), so the room was drawn in material order. Drawing near first
(engine patch `godot-4.7.2-opaque-near-first.patch`, engine-patches.md), release, cull k 40, MSAA 2x, eye 0.8:

| opaque order | fps | pass ms | fragments | vertices |
|---|---:|---:|---:|---:|
| Godot's (shader/material) | 59 | 15.4 | 15.6 M | 1.54 M |
| strict front to back (experiment) | 67-68 | 13.4 | 13.7 M | 1.46 M |
| **priority, 0.5 m depth slices, then material (shipped)** | **65-67** | **13.4** | **13.6 M** | 1.48 M |

Default settings (governor at step 6/6), 43 s settled: mean 71.95 fps, App 10.1 ms, GPU 82% (was ~11.4 ms, 88-92%).
Fragments are still ~3.6x the eye pixels: transparent layers and quad overshading on tiny triangles (back to LODs).

## Shadow draws merged per object (desktop, 2026-11-14)

Reported: about 100 fps in the Starlight Arcade autosave (222 objects) on the RTX 5070 laptop, 2560x1440,
MSAA 4x, the separate render thread. Measured uncapped (vsync off, `Engine.max_fps` 0), each change in ONE
process against its own baseline:

| | frame | fps | draws |
|---|---:|---:|---:|
| baseline | 10.1 ms | ~100 | 8,113 |
| every light's shadow off | 5.2 ms | 194 | 1,984 |
| spawned objects cast no shadow | 5.5 ms | 181 | 2,016 |
| every light hidden | 4.1 ms | 242 | |
| spawned meshes under 3 cm hidden (518) | 8.0 ms | 125 | 6,101 |
| every spawned object's callbacks off | 7.0 ms | 143 | |
| ropes off (87), `PhysicsServer3D` off | ~10 ms | no change | |
| each object casting from its largest part only | 6.0 ms | 166 | 3,814 |

- **The GPU was not the limit** (root viewport ~5 ms). The frame was the render thread issuing draws: the set
  has 17 visible shadow-casting lights (12 spots, 4 omnis, 1 directional), and each draws every caster it reaches.
- A census of the restored room (visible GeometryInstance3Ds per object, detail levels counted once): 3,101
  surfaces, 2,905 casting. They are already about one surface per material, so merging what the objects SHOW reaches
  ~2,410 at best (and would break the scripts that hold their parts: LEDs, labels, editions, PropLighting, the
  outline). A shadow has no material: one shadow mesh per body takes the casters to ~657.
- Scripts were ~3 ms spread thin (no kind over 0.5 ms; the TVs top). The 50 SubViewports are UPDATE_ONCE and ~0.

**`ShadowMerge`** (`Scripts/Objects/room/shadow_merge.gd`, added by QualityManager on Forward+, never headless;
`vrsprobe.cfg` `"no_shadow_merge": true` turns it off for a run, `ShadowMerge.set_enabled()` at run time).
Per spawned object, a few a frame (2.5 ms budget), every part that casts, draws opaque triangles and stays put on
its physics body is merged in the body's space into a shadows-only `MeshInstance3D` (an INTERNAL child named
`ShadowMerge`, in `outline_exclude`, with a material override so PropLighting passes it by); the parts keep drawing,
with `cast_shadow` OFF and the old mode on `META_PART`. Parts with a detail range merge per range and the proxy
carries the range. Left alone: parts under a pivot, hinge, button, stick, lid, door ... (`MOVER_WORDS`, by node name
or script) or an animated track, unless under 4 cm (`SMALL_MOVER`: a cap moves a millimeter); anything under a node
in the `OWN_SHADOW` group (small but goes far: a wrist strap's lock); alpha-cut/hashed
surfaces; skinned and blend-shape meshes; ropes. A flat see-through decal (thinner than 1.5 mm) casts nothing.
Identical objects share one proxy mesh. A part added, removed, hidden, shown or given another mesh
re-merges its object; a watchdog visits each object about once a second and makes a part that moved on its body a
mover for good. Nothing under a top_level node that is no body is merged or re-merges its object (`off_body`): an object's menu and its dropdown's popout quad stand in the world. Merged, a popout open as a re-merge ran was baked into the machine's proxy at the list's height, the menu's once-a-second `_measure_subject` read the proxy as the machine's top and lifted the page 56 cm clear of it, until a re-merge with the list shut put it back (2026-12-10, the VIC-20's Tab menu "sometimes jumps up" as its Physical Keyboard list opens; desktop only, as ShadowMerge is). `shadow_merge_tests` (35).

**A surface's geometry is a GPU read, and a read is a stall (2026-11-17).** `surface_get_arrays` goes to
`MeshStorage::mesh_get_surface`, which `RD::buffer_get_data`s the vertex, attribute and index buffers, and each of
those calls `_flush_and_stall_for_all_frames()`; the main thread waits through it on the render thread
(`mesh_get_surface ... synchronizations` warnings). `PrimitiveMesh.get_mesh_arrays()` is the same read. Reading the
Starlight Arcade's ~1,130 merged surfaces as fast as objects came kept the room at 5-30 fps for ~30 s after it opened.
So: at most `READS_PER_FRAME` (2) reads a frame, an object waiting (casting as it always did) until all its surfaces
are in hand; and every surface read is kept in `user://shadow_merge_cache/` (one `.bin` per surface, ~29 MB for the
arcade, safe to delete) under a key that needs no GPU: an ArrayMesh's `resource_path`, its CPU-side lengths, format
and AABB, and the export's `BuildInfo.describe()` or in a checkout the source file's mtime; a primitive's class and
stored properties under this engine hash. A mesh made at run time (no path) is still read, metered. A line
`[ShadowMerge] N objects merged in T ms: R surfaces read back from the GPU, D from the disk cache` ends each batch.
Measured on the arcade autosave, desktop, two launches: cold 1,134 reads, `mesh_get_surface` warnings 2,147, ~32 s
under 40 fps; warm 9 reads, 191 warnings, ~17 s under 40 fps (the rest of that is the restore itself), the room at
~77 fps after either. The 191 left are other scripts' reads: `held_object_physics._world_aabb`,
`appliance_model.footprint_gate`, `cover_slots._extent`, `scroll_lock_capture._body_boxes` (594 on the cold launch).

**Measured** (same room, one process, merge on and off alternated three times, 3 s each):
7.62 ms (131 fps) on, 9.78 ms (102 fps) off; draws 8,000 -> 5,161; 144 proxies standing for 1,052 parts. Screenshots
of the two legs from one camera differ in 0.009% of pixels by more than 8/255 (the cursor and the robot's idle).

**Left on the table:** the 182 lone parts on their bodies (plug tips, batteries, port covers: one draw already), 58
ropes, ~200 larger movers, and what objects show (one surface per material). The Quest is untouched (mobile renderer,
props on a baked volume); OWED there if its props ever cast.

### What redraws the shadows (2026-11-17)

ShadowMerge made each redraw cheaper; the question it skipped is why spot/omni shadows redraw at all. Godot caches each
one and redraws it only when a caster in its range changes (`RendererSceneCull::make_shadow_dirty`: a transform not
EXACTLY `==` the last, an AABB, pairing in or out, a layer or cast change) or a caster has a material it calls animated
(fragment TIME with discard, vertex TIME). The directional light redraws every frame regardless, once per split.
`Scripts/Objects/systems/shadow_dirty_probe.gd` (`XENU_SHADOW_DIRTY_PROBE=<seconds>`, steps in its header) watches it
in the room. Starlight Arcade autosave, desktop, one process, shadow draws per frame of the root viewport:

| state | shadow draws | render CPU |
|---|---:|---:|
| as found | 7,370 | 9.6-11.2 ms |
| the 4 cabinets that never sleep, frozen | 5,280 | 8.1-9.0 ms |
| and the robot's skinned meshes cast nothing | 4,850 | 7.7-9.3 ms |
| and the ropes cast nothing | 4,540 | |
| and the directional light casts nothing | 3,570 | 7.2-8.3 ms |
| no light casts (the floor) | 0 | 4.9-5.2 ms |

1. **Four arcade cabinets never sleep** (`system.gd` bodies, `freeze=false`, `sleeping=false`): they creep 1-147 um a
   frame, everything hooked to them (VGA anchors, port covers, the JVS converter, plugs) with them, and dirty 17 of the
   18 lights every frame. FIXED below: it was their own standing controller.
2. **The Robot Gamer's idle** poses its skeleton every frame: two spots.
3. **Ropes** (145, 30 awake) are ~300 draws; nothing in the room has a TIME shader.
4. **The atlas, a Godot 4.7.2 bug.** With all of that silenced, every light ALONE settles to 0 shadow draws, yet all
   of them together stayed at a flat ~3,000-3,800 every frame. `LightStorage::shadow_atlas_update_light`: a light
   whose slot is not the size its coverage wants (`should_realloc`) and that finds no free slot returns
   `should_redraw` WITHOUT writing its version into the slot (only the no-realloc branch does), so after ONE dirtying it
   redraws every frame for as long as it stays stuck. Reproduced on demand (`XENU_SHADOW_DIRTY_ATLAS`): atlas rebuilt
   -> 0; the frozen cabinets nudged 1 mm and back -> 2,600-3,650 every frame from then on, on the default quadrants
   (4/4/16/64 shadows); the same on a uniform layout (16/16/16/16) -> 0, twice each. A uniform layout cannot want
   another size, so it never takes that branch; the engine fix is to store the version before that return.

**Fixed (2026-11-18).** *The atlas:* `QualityManager.apply_shadow_quality` gives every quadrant 16 shadows on every
tier (`UNIFORM_SHADOW_QUADRANT`; `quality_tests` `lights/`). The cost is the biggest shadow a light can have: atlas/8
a side, 512 px on HIGH where the default's top quadrants gave 1,024 (lights with small coverage got 512 or less
anyway). *The cabinets:* `XENU_SHADOW_DIRTY_WAKE` showed they touched nothing but the static set; silencing scripts
bisected the waker to `RetroSystemModelArcadeCabinet._physics_process`, the standing controller, which wrote
`angular_velocity` every tick (a written velocity wakes a Jolt body): upright, stripping the solver's residual turn; a
fraction of a degree off, pushing against the floor. A first fix (rest when the tilt stops improving) left one NAOMI
cabinet rocking from one edge of its base to the other, 0.2 to 0.65 degrees, every 1.5-2.5 s (`XENU_SHADOW_DIRTY_TRACK`).
So the controller now takes hold only past `ENGAGE_TILT` (2 degrees) and lets go within `RELEASE_TILT` (0.5); below
that the floor and the low weight settle it, and a sleeping body is never touched (`arcade_variants_tests` `stand/`:
sleeps on the floor, writes nothing upright, leaves a held 1 degree and a 0.2/0.65 rock alone, keeps righting a held 5).

Same room, as found, after both: **0 objects moving** (31 before), 2 of 18 lights dirty (the robot's), shadow draws
**7,050-7,370 -> 2,239** (the directional ~1,050 and the robot's two spots), all draws 9,450 -> 4,292, render CPU
9.6-11.2 -> **6.1 ms**, the probe build's frame 19-23 -> 14.8 ms. Left: the directional light (4 splits to 100 m,
indoors) and the robot's idle; ShadowMerge now pays only when something moves, and is worth re-measuring.

## Mesh reads (2026-11-18)

Godot keeps no CPU copy of a mesh. `surface_get_arrays()`, `get_faces()`, `create_trimesh_shape()`,
`create_convex_shape()` and `Shape3D.get_debug_mesh()` all read it back from the GPU, and `buffer_get_data` waits out
every frame in flight to do it: one read is **11-12 ms on the desktop (up to 30) and 17 ms on a Quest 3**, measured
on 40 room meshes each. Loading the Starlight Arcade autosave did 171 of them on the desktop and ~123 on the headset:
about 2 s of stalls. `Mesh.get_faces()` keeps its triangles for one session only, so every launch paid again.

- **`Shape3D.get_debug_mesh()` reads back even for a box**: it builds its filled faces as an ArrayMesh and then
  calls `surface_get_arrays()` on it. `held_object_physics._world_aabb` (100 a load), `scroll_lock_capture._body_boxes`
  and `tv_resize` only wanted the shape's box; `ShapeBounds.aabb()` works it out from the shape's own properties
  (`shape_bounds_tests`: the same box as the debug mesh for every shape kind).
- **The rest needs real geometry**: `MeshArraysCache` (ShadowMerge's surface cache, moved out and shared) reads a
  surface back once and keeps it, in memory and on disk under a key that needs no GPU (`user://shadow_merge_cache`,
  the folder ShadowMerge already used), so every later launch reads the file. `faces()` / `trimesh_shape()` /
  `vertices()` stand in for `get_faces()` / `create_trimesh_shape()` / `surface_get_arrays()` in
  `appliance_model` (key caps' footprints and shapes), `cover_slots._extent` and the DVD and CD trays
  (`mesh_arrays_cache_tests`).
- **Left reading the GPU**: `cassette_player._split_knob` (rebuilds meshes with every attribute, UVs too, which the
  cache does not keep). `cover_slots.wear` and `cartridge._label_face_bounds` left this list on 2026-12-22 (below).
  Meshes made at run time have no key and are read every launch.
- **Anything worked out FROM a mesh is worked out once too (2026-12-22)**: a loop over a mesh's points in GDScript cost
  every spawn as much as the read did. `answer(mesh, tag, work)` runs `work` once, then answers from memory, and on
  the next launch from the disk; `bounds(mesh, xf)` (the tight box of its points as `xf` places them), `ray(mesh, from,
  dir)` and `has_normals` are built on it. The answer is SHARED: never change what it returns.
- **A shape is shared by every copy of its model**: `trimesh_shape(mesh)` and `hull_shape(mesh, simplify)` return ONE
  Shape3D a mesh. Jolt keeps a built shape as long as its Shape3D lives, so the second remote builds none (9.2 ms of a
  remote's 26 on the desktop went to its hull and laser shape, three GPU reads among them). Never resize or re-point a
  shape these return; duplicate it first. They are let go as the scene tree goes (`drop_shapes`, on the root's
  `tree_exiting`): a shape kept past that outlives the physics server.

Arcade autosave, desktop, `mesh_get_surface ... synchronizations` warnings while it loads: **171 -> 8**, on a second
launch as on a first once the cache has the room. An engine alternative was prototyped and measured (`perf-
investigation` in `~/godot-perf`): ArrayMesh keeping the data it was loaded from and answering `surface_get_arrays()`
with no read (0.03 ms desktop, 0.12 ms Quest, every stall gone), but it keeps every mesh, ~110-140 MB in this room,
on a headset already swapping; the cache keeps only what is read.

## The far side of a prop on the headset's prop shader (2026-12-01)

`pbr_prop_unshaded` lights a prop as `irr * mix(1, ndl, dr.a)`: one irradiance and one direction a texel. A surface
turned away from that direction gets `ndl = 0` at every normal on it, so what was left was one constant: the far
side of the bedroom's closet door (seen from in the closet, or the leaf opened 105 degrees from its hinge side) was
as bright as the desktop's (147 against 145 of 255) and a **blank slab**, no panel and no grain (luminance spread
0.3 against 2.5). The baked volume does cover the closet; it is not the bounds.

The ambient share now varies over the FAR hemisphere only: `far_side = 1 - FAR_SIDE_DIP * dr.a * (1 - nb) *
smoothstep(0, 0.35, nb)` with `nb = clamp(dot(n, -l), 0, 1)`, and `lit = irr * mix(far_side, ndl, dr.a)`. It is a
painter's far side: a core shadow past the terminator and the room's light coming back toward the point facing
straight away, which keeps its level. It is 1 wherever a surface faces the light at all, so nothing lit changes:
the bedroom's overview, TV corner and desk stills are the same picture before and after. The door's far side reads
2.6 and 1.7 of spread against the desktop's 2.5 and 2.4. Checked with a rig-less BedroomScene and its own cameras,
desktop against `--shell-unshaded`; `prop_lighting_tests` `far-side/`. Headset OWED.

## Metals on the headset's prop shader (2026-11-15)

`PropLighting._translate` carried a prop's albedo, normal and emission onto `pbr_prop_unshaded` and dropped
metallic, so on a Quest every metal was drawn as matte paint of its albedo: the closet door's knob (door.glb
`Knob_Metal`, albedo 0.95, metallic 1, roughness 0.375) was flat white where the desktop showed chrome. The
shader now takes the source's scalar `metallic` and `roughness`: a metal loses its diffuse and reflects the
baked volume instead (no probe or cube map): a hemispheric "room" from the irradiance, lighter for a ray
looking up than down, a broad sheen and a roughness-sharpened highlight along the volume's dominant light
direction, Schlick-tinted by the albedo. All of it is behind a uniform `metallic > 0` branch, so a non-metal
costs what it did. **A metallic MAP is not sampled** (a StandardMaterial3D `metallic_texture`, an
`ORMMaterial3D`'s `orm_texture`): those materials stay at metallic 0, the old diffuse look, rather than going all
metal because their contacts are. The start line counts them (`[PropLighting] N prop material(s) ... , M metal`).
The constants (`METAL_ROOM_ALBEDO`, `METAL_FLOOR`/`CEILING`, `METAL_HIGHLIGHT_MAX`) were judged by eye against the
desktop render: `bedroom_probe --stills=closet_knob --empty-room`, with and without `--shell-unshaded`
(windowed). `prop_lighting_tests` `metal/`. Headset OWED.

## Plastic's sheen on the headset's prop shader (2026-12-07)

A non-metal on `pbr_prop_unshaded` was albedo times irradiance and nothing else, so a BLACK console lost the one
thing that shows its shape: the Genesis (GLB albedo ~0.004 linear) drew on a Quest as a featureless black blob,
while the desktop and the spawn menu's 3D tile (off `PropLighting`, lit by its own OmniLight) showed its moulding by
its sheen. The shader now mirrors the room off a non-metal too: Schlick from `DIELECTRIC_F0` 0.04 (Godot's default
`specular`), the grazing rise damped by roughness, with the SAME hemispheric room and capped highlight the metal
path uses (`dielectric_specular` uniform, 1 by default; 0 skips it). **A roughness MAP is not sampled** either: a
glTF's scalar beside one is 1.0, which read as fully matte, so `PropLighting` gives a mapped non-metal
`MAPPED_ROUGHNESS` 0.6 (the Genesis shell's map averages 0.61); a metal keeps its scalar. Judged windowed with
`DevTools/models/sega_dark_probe` (`--empty-room`, with and without `--shell-unshaded`); the bedroom's other props
are unchanged to the eye (`bedroom_probe --stills=tv_corner,desk --shell-unshaded`, term on/off).
**The players' consoles are the MOD models** (`xenu.genesis1`/`xenu.genesis2`/`xenu.segacd`, flat StandardMaterial3D blacks `#0e0e0f`-`#121213` with scalar roughness, no maps, every surface on the prop shader): `sega_dark_probe --pack=<zip> --models=<scene>,<scene>` stands them in the room, and on the headset path they were black slabs with only their print and metal showing until this term; with it their vents, dome and seams read as the desktop's do (upward faces a little greyer, the room's reflection being brightest looking up). `prop_lighting_tests` `sheen/`. Cost is a reflect, two `pow`s and a few multiplies per prop fragment: **Quest frame
time and a headset look OWED.** The Sega CD stand-in (`SegaCd2Primitive`) is on Godot's lighting (it sets
`material_override`, which `PropLighting` passes by); its blacks were RGB 18 (0.6% linear) and are now 38.

## A material the prop shader refuses glows in a dark room (2026-12-26)

On a headset every room light is out of the renderer, so a material `PropLighting` will not carry onto the bake is drawn
UNSHADED: its own color at full strength, whatever the switches say. Two kinds were refused that a room is full of:

- **See-through ones**: the oak wall unit's `LIV_ClearGlass` was two white panels in a dark room.
- **Ones whose texture is point-sampled or does not repeat**: the GameCube-GBA cable's clips, boot and connector
  (`FoldedPaletteTwoSided`), the GameCube's own folded parts and decals, cartridge stickers. `fold_glb_draws.py` (RetroXR-models)
  merges a model's plain colors into one palette texture, read NEAREST with no repeat, to save draws, and that is what
  put them there: before the fold the same clips were plain colors and went dark with the room.

Both are drawn from the bake now. `_drawable()` (what a KEPT material may be, `is_live`) is wider than `_supported()` (what
is replaced outright), and `_live_shader` builds one variant of `pbr_prop_unshaded` per filter, repeat, transparency and
depth mode: `SEE_THROUGH` writes the albedo's alpha, `ALPHA_CUT` its scissor, the map hints are the material's own. **The
opaque variant still writes no ALPHA**, which on a tiled GPU is what keeps early depth. Still refused, and so still
unshaded: `ALPHA_HASH`, additive and multiplied blends, triplanar, `next_pass`, grow, fades, billboards. Against the
desktop's real lights the glass, the clips and the console are the same picture, lamps on and off. `prop_lighting_tests`
`kept/`, and `variants/` in a windowed run. **The fragments that were a constant now read the volume: Quest cost and a
headset look OWED.**

**A poster or a rug gives off no light on a headset** (2026-12-28, `Poster._apply_glow`): its trace of emission (0.1) kept it
off the bake, as anything that emits is, so it shone in a dark room, 3 to 7 times what stood beside it, and took no lamp's
light. With emission off there it is on the bake. A Game Boy print has a second pass (its back), which the bake cannot draw:
it keeps its own shader and the ambient, with its emission at 0. `prop_lighting_tests` `kept/`.

**A game case's cover and a cartridge's or a tape's sticker are told to the bake as they land** (2026-12-29,
`GameCaseModel._art`, a keep case's manual front, `CartridgeLabel.apply_texture`, `VhsCassette.set_label`): the art is
decoded on a worker, after the room has converted the object, so the new material stayed on Godot's lights, which a
headset has none of: the room's one ambient, lamps on or off, wherever it stood. The plastic was on the bake all
along. A material put on an object already in a room needs `PropLighting.material_changed`. `prop_lighting_tests` `case/` `sticker/`.

**Shadows is not a setting on a standalone headset** (`QualityManager.supports_shadows`): with no light in the renderer a
tier above Off drew no shadow and only held its atlas. A tier an old file holds is kept there and not used
(`effective_shadow_quality`); PC VR keeps the row.

## A mesh instance given ANOTHER MESH in the room keeps the old mesh's look (2026-12-11)

The bake's override is translated from the materials of the mesh a `MeshInstance3D` has when it is converted, and a
surface override outlives the mesh under it. So `mi.mesh = other` on a converted instance draws the new shape in the
OLD mesh's picture, on a headset only (a desk has no `ShellLighting`, so nothing shows there and no desktop probe
can catch it). An arcade coin slot's fingertip coin enters as the RETRO XR token and is handed a quarter once a
quarter unit is seated: the quarter wore the token's face, while the same quarter mesh on a new node (the coin in
the return cup) was right. Found only by logging the node's `get_surface_override_material(0)` on the headset.
**After every `mi.mesh = ...` on a mesh that may already be in a room, call `PropLighting.mesh_changed(mi)`**
(takes the bake's overrides off and translates the new mesh as an arriving one; a no-op off a headset).
`ArcadeCoinSlot.set_token` and `ArcadeToken.model_variant` do; `prop_lighting_tests` `remesh/`.

## Anything painted on a prop AFTER it enters the room finds the prop shader (2026-12-07)

`PropLighting` converts a mesh one deferred frame after `node_added`, as a `ShaderMaterial` SURFACE OVERRIDE, and
only a surface with no override of its own. So code that dresses a surface later, from a worker's result or a
signal, meets that override where it expected the authored `BaseMaterial3D`. That shipped in 0.17.0: the room
cartridge's label moved onto a worker (`MediaLabelLoader`, "box art, labels and menu tiles kept compressed"),
landed after the conversion, and `CartridgeLabel.apply_texture` (`get_active_material(0) as BaseMaterial3D`)
refused it, so every UV-labelled cartridge on a Quest showed its title on a blank sticker (NES, 3DS, ...) while
its menu tile (`META_SKIP`, synchronous label) was right and the desktop (no `ShellLighting`, no conversion) was
too. The N64 sticker escaped because its material is not one `_supported` takes. **Start from the mesh's own
`surface_get_material(i)` when the active material is not a `BaseMaterial3D`**, as `apply_texture` now does; the
painted override (anisotropic filter, no repeat) is then one `PropLighting` leaves alone. A headless suite never
sees the race, so `nes_cart_tests` `prop/` puts the prop shader on the sticker by hand before the scan lands.
Found on the headset with a throwaway diagnostic MOD (`on_node_added(&"RetroCartridge", ...)`, logging the
sticker's material a few seconds later), which needs no APK build: a mod's GDScript runs in a release build.

## The prop shader without tangents (2026-12-09)

The eye pass spends a third of its GPU time shading vertices at 176 ALU a vertex ("MSAA and the draw count"). The
prop shader read `TANGENT` and `BINORMAL` in its vertex stage for every prop, so Godot's `TANGENT_USED` path ran for
every prop vertex: the tangent unpacked (a sine and a cosine on a compressed mesh), tangent and binormal turned into
view space, normalized and handed on, and the shader made world-space copies of its own on top. Only a surface with a
normal map uses any of it. `DevTools/perf/room_cost_probe -- --room=<scene> --no-render` counts it with
PropLighting's own rules (desktop meshes, full detail): of the prop-shader vertices, **87% in a saved bedroom
(152,631 of 174,791) and 62% in a saved Chicago room (216,536 of 350,523) have no normal map**.

**`NO_NORMAL_MAP`** (`pbr_prop_unshaded.gdshader`): the tangent varyings, their vertex writes and the fragment's normal
map are inside `#ifndef NO_NORMAL_MAP`. `PropLighting._without_normal_map` builds the variant once per base shader
(plain, double-sided, SURFACE_UV) and gives it to every surface whose material has no normal map, the flattened TV
plastic included; `_is_ours` knows every variant, or a prop leaving the room keeps the bake (the suite caught that).
`prop_lighting_tests` `tangents/` (red with the variant off); `--shell-unshaded` stills of the saved bedroom with and
without it differ only where the fan and the cords moved.

**Measured on a Quest 3 (2026-12-09)**, debug export, the headset's own bedroom save (~22 objects, ~100k primitives,
~155 draws), governor off, one session in one pose: `vrsprobe.cfg` sweep steps `"prop_tangents": true` put every
prop back on the shader with tangents (`PropLighting.use_tangent_variant`, 263 materials) for the step and undo it.

| | variant on | variant off |
|---|---:|---:|
| prop shader's VERTEX stage, compiled (`ovrgpuprofiler -p`, `debug.vulkan.profiler.shaderstats 1`) | 268 instr, 167 ALU, 15 outputs | 367 instr, 243 ALU, 21 outputs |
| eye pass vertex instructions a frame (`ovrgpuprofiler -t 3 -s ...`, 2520x2640, two windows each) | 26.5 / 26.7 M | 28.9 / 28.9 M |
| eye pass instructions per vertex shaded | 158 | 170 |
| GPU ms, the sweep's own timer, profiler off (three pairs) | 9.80-9.93 | 9.81-10.05 |

A prop vertex is 99 instructions (27%) cheaper and the eye pass shades 8% fewer vertex instructions, but in this
light room the frame time does not move beyond its noise (~0.1 ms, +-0.15): vertices are a small part of a 10 ms
pass here. It pays in a room as heavy as the arcade's ("MSAA and the draw count": 1-2 M vertices a pass, a third of
the GPU). Note the prop shader's vertex stage, 367 instructions with tangents, is twice the pass average.
**How to read the Quest's GPU** (the Perfetto `gpu.counters.oculus` / `gpu.renderstages.oculus` sources gave
nothing without it): `adb shell ovrgpuprofiler -e` BEFORE the app starts (`-d` after); `-m -t` lists the
render-stage metrics (21 Vertices Shaded, 22 Vertex Instructions, 25 ALU / Vertex); `-t <s> -s <ids> -P <package>`
traces per surface and bin; `-p -t 1 -P <package>` prints each shader program's compiled stats once
`debug.vulkan.profiler.shaderstats` is 1 before launch. Detailed mode adds GPU overhead: time with it off.

The same count found two groups the prop shader never sees: materials `_supported` refuses (the connector shader,
vertex colours, emission, transparency; 149k vertices in the bedroom) and overrides an object's own scripts paint
(the tinted N64 shells; 85k), which stay on Godot's lit path on a headset by design. What those cost there is OWED.

## Where a light room's GPU goes on a Quest 3, and what does NOT pay (2026-12-09)

The headset's bedroom save (~22 objects), debug export, eye buffer x1.5 (2520x2640), MSAA off, foveation 3,
governor off, `vrsprobe.cfg` sweeps (each step against a fresh baseline; noise ~+-0.3 ms) and `ovrgpuprofiler`:

- **The eye pass (~10 ms)**: Render 4.35, StoreColor 1.95 (the tiles written out: ~53 MB a frame at x1.5),
  Preempt 1.93 (the compositor taking the GPU mid-pass), Binning 0.81 (`ovrgpuprofiler -t 3 -s ...` stages).
- **Hide one group at a time and almost nothing moves** (placed objects 0.77, string lights and their wash light
  0.65, all lights 0.32, shell 0.21, fixtures 0.11, street and unshaded within noise). **Hide all content at once
  and the frame is 5.2 ms against 9.7**: the content costs ~4.5 ms together, because a hidden group's pixels are then
  shaded by whatever is behind it (no walls -> the street). The 5.2 ms floor is the eye buffer's store, the
  compositor and the sky. Sweep key: several `hide` names and `hide_groups` in one step.
- **Fragments are 93% of shader time**, 249 instructions a fragment on average, 0.44 fragments per eye pixel
  (foveation shades the edges coarse: overdraw is not the problem here).
- **The per-fragment tonemap (direct-to-target path) does not pay to remove**: Linear instead of Filmic
  (sweep key `"tonemap": 0`) cuts 26 instructions a fragment (249 -> 223, 10%) and moves the frame -0.26 / +0.71 /
  -0.11 ms, noise. **Shader size does not cost either**: instruction cache misses 0.03%.
- So, keeping the eye buffer, the lever left is our own fragment shaders on large surfaces (shell, street layers,
  the prop shader), not the engine. This room sits at ~10 ms against 72 Hz's 13.9.

## What each shader costs, and the lit surfaces left on a headset (2026-12-09)

Sweep key `"hide_shader"` hides every geometry drawing with a named shader (a file name, `StandardMaterial3D:<shading
mode>`, or `runtime` for one built in code, PropLighting's variants). The headset's bedroom save, eye x1.5, governor
off, against a fresh baseline each (noise ~+-0.3 ms; a hidden group's pixels are then drawn by what is behind it):
**lit StandardMaterial3D 0.96 / 0.88 ms** (141 surfaces lit per pixel by 4 real lights), street and sky 0.51,
**window glass 0.47 (2 draws: a blended pane over a large area)**, connectors and cables 0.27, shell 0.22, the prop
shader 0.19 (320 surfaces), N64 cartridge shaders 0.18, blind slats ~0.

**Which surfaces stay lit, and why**: `room_cost_probe -- --no-render --lit --shell-unshaded` (the headset path on a
desktop) lists them by object with the rule that kept each. The probe makes the room the CURRENT SCENE, as the game
does: under the probe node, restored objects were never converted and 150 surfaces looked lit for no reason. In the
desktop's saved bedroom, 95 lit, half of them cartridge shells: `CartridgeColor` paints a plain colour as a
StandardMaterial3D override and PropLighting leaves overrides alone. **`PropLighting.offer(mesh, surface)`**: the code
that paints an override offers it (META_ADOPT); PropLighting translates it like a mesh material, whichever arrives
first, keeps the painted material to restore, and re-translates when it is offered again after a repaint.
CartridgeColor offers every plain-colour surface (not flake, clear or frost, which are shaders of their own). **`offer` adopts that ONE surface**: the
first version converted the whole mesh, which put a shell's other, not yet painted surfaces on the bake in the middle
of CartridgeColor's paint loop; it then read the prop shader as their source and failed (`resource_name` on Nil,
32 times in a desktop `--shell-unshaded` restore, 9 on the headset: read a probe's SCRIPT ERROR lines, not only its
own). 95 -> 63
lit (a cartridge 6 -> 2: its label and a rear shell surface keep texture repeat off); renders of eight cartridges on
the headset path match with and without (49 px). `prop_lighting_tests` `adopt/`. Left lit: the TV's button caps and
tube collar, the time lever, the blinds' rails and wand, cable breakouts, a mod TV's see-through parts, `repeat` off.
**On the headset** (its own bedroom save, fewer painted cartridges than the desktop's): lit surfaces 187 -> 172, the
lit group's cost 0.96 / 0.88 -> 0.54 / 0.36 ms. Read that as a few tenths of a millisecond: it is near the sweep's
noise (the same run's prop-shader step read -0.72 on a baseline that dipped to 9.19).

## Fewer draws a model: a trial on four (2026-12-22)

A draw is a mesh surface, and the arcade measured ~8 us of a Quest's GPU each. Three ways to have fewer, each tried on a
model of RetroXR-models (desktop counts, `mods/probes/drawcount_probe -- --no-mods --pack= --system= --dist=`):

| model | way | draws | triangles |
|---|---|---|---|
| `xenu.gamecube` | `fold_draws` | 64 -> 28 | 18,472 -> 18,596 |
| `xenu.gcgbalink`'s GBA plug | `fold_draws` | 13 -> 2 | 10,506 -> 10,548 |
| `xenu.gba`, from 1.2 m | a far model | 23 -> 7 | 29,207 -> 12,679 |
| RETRO XR TV, 2 m / 4 m | simpler LOD1 / LOD2, no second jacks | 10 -> 7 | 17,584 -> 6,532 / 15,192 -> 4,920 |

- **`fold_draws`** (a mod's `assets.json`, `mods/tools/fold_glb_draws.py`) joins the parts nothing moves and puts plain
  untextured materials on one small palette. Name every node a script moves and every material one paints.
- **A far model** (`nintendo/gba/console/build_far_level.py`) is one mesh a finish, shown by `visibility_range`; the color
  a face takes is in its second UV, so one shader tints it. **A LOD's normals can lean on its normal map**: LOD1 drawn
  without its map shaded in streaks, so the far model's are fitted to LOD0's surface. **A part modeled inside out** shows
  only while its material draws both sides (the GBA's left side grip).
- **Photograph a new distance after its textures have streamed in** (90 frames), or a sharp label reads as smeared.

**The TV on a Quest 3** (the headset's bedroom save, eye x1.75, governor off, `debug.oculus.gpuLevel 4`, builds in the
order after, before, before, after, 11 windows of 400 frames each): the room 11.64 -> 11.50 ms of GPU, 283 -> 263 draws,
the two sets of readings not overlapping. The whole TV costs ~0.4 ms now. In the same room the consoles together (a
GameCube, four GBAs, a DS, a Pico) cost ~1.7 ms and everything placed ~5.7 ms.
**Hold the GPU level for a small difference**: left alone the clock wandered 456-640 MHz between steps, and "no consoles"
read 9.97 in one build and 10.7 in the other. Wait ~6 s after `guardian_pause 1` too, or Horizon refuses the launch.

**The three mods joined the same way bought nothing measurable** (GameCube, GBA and their link cable; same room, clock
held): 263 -> 169 draws and the frame still ~11.2-11.5 ms of GPU. This room does not wait on its draw count, so do not
join more models for speed here.

**MSAA 4x costs ~40 % over 2x, in the empty bedroom too** (same save and view, foveation 3, governor off, GPU level 4;
`VrApi` App ms, the sweep's own GPU ms in brackets):

| eye buffer, MSAA | whole room | placed objects hidden |
|---|---:|---:|
| 1.75x, 2x | 9.66 (11.35) | 5.86 (5.9) |
| 1.4x, 2x | 7.25 (7.9) | ~4.1 (4.0) |
| 1.4x, 4x | ~9.7-10.3 (11.7) | ~5.75 (5.8) |
| 1.9x, 4x | 13.8, 61 fps (16.15) | ~9.2 (10.8) |

The empty room is 57 draws and 38.7k primitives, so "MSAA costs geometry" (the arcade's answer) does not explain it.
The cause is OPEN. Ruled out by reading the engine: the multisampled color and depth buffers are discardable, so nothing
stores them, and no pipeline asks for per-sample shading. Next: the same sweep with every `VisualInstance3D` hidden, which
prices the pass itself, and a render-stage trace at 2x and 4x.

## Correction: the welcome page was up in every probe run of 2026-12-09

The 2200x1653 surface the traces showed redrawn every third frame (~0.24 ms) was `WelcomePanel`, throttled at 30 a
second, standing 1.1 m wide in front of the headset: it comes up at every launch and nobody was there to press Done.
(The page's real cost was its clip, on the CPU: 51 ms of the main thread a second, and 1.4 late frames a second in the
furnished bedroom. A Quest plays smaller copies since 2026-12-23: welcome.md, "The clips on a Quest".)
`room_cost_probe --viewports` lists every SubViewport with its size and update mode (the two 2x2 ones drawn each frame
are the TVs' phosphor buffers while a set is off). A vrsprobe run now puts the page away once armed (not marked seen;
`"keep_welcome": true` keeps it), and its sweep reads the GPU timer on the render thread, as QualityGovernor does
(it waited for that thread every frame: 5,000-12,000 warnings a run, now 0). The A/B results above stand (both arms
had the page); the absolute ones did not. The headset's bedroom without it: baseline 10.3-10.9 ms, **all content
hidden 4.1 ms** (5.2 with the page), so the room's content is ~6.7 ms; lit StandardMaterial3D (adopt hook in)
0.35 / 0.89, window glass 0.31. The sweep's noise did not shrink with the sync gone: repeat a step to read a few
tenths. The boot's two MSAA lines (4x, then the player's off, the same millisecond in QualityManager._ready, before
anything loads) cost nothing.

## Memory census: what a running room holds (desktop, 2026-12-02)

The Chicago High-Rise with an EMPTY slot, booted through `BootScene` on a copy of a player's `user://` (scratch
`APPDATA`), the player's 40 mods mounted, the saved 2560x1600 window. Windows' counters for the process: 3.0 GB
private, 1.0 GB dedicated + 0.4 GB shared GPU memory. Godot's own: heap (`MEMORY_STATIC`) 651 MiB, renderer
texture 1255 MiB + buffers 104 MiB. The engine alone (an empty project, same binary) is 45 MiB of heap.

**What holds it, measured by FREEING each thing and reading what came back** (`mem_release_probe`):

| | texture | buffers | heap |
|---|---:|---:|---:|
| `ScenePersistence`'s 246 `const := preload(...)` scenes (every spawnable object, furniture and appliances included), held from boot for the life of the process in EVERY room; measured alone in a process with no autoloads | 178.5 | 26.7 | 184.5 |
| the desktop window's MSAA 2x at 2560x1600 | 261.6 | | |
| its screen-space AA (SMAA, on WITH the MSAA) | 77.2 | | |
| the rest of its buffers (Chicago's environment has SSAO on; glow costs nothing measurable) | 165.4 | 41.3 | |
| `ModelWarmer._held`: the six shipped bespoke shells (with this player's mods ALL six rows are overridden by `xenu.*`, so the shipped GLBs it holds are never drawn; the mod's GBA is resident beside the shipped one) | 70.1 | 9.0 | 2.0 |
| the spawn menu's 2200x1800 2D viewport | 16.0 | | |
| the mods mounted at all (boot heap 486 vs 426 MiB with none, the `res://Tests/` rule) | ~31 | | ~60 |
| the Chicago room itself, rig and menu included | 126.1 | 4.9 | 85.3 |

**Fixed the same day: the warm leaves a row a mod replaced in place alone** (`SystemModelRegistry._warms_shipped`,
mods.md). Measured on the same copy, Chicago settled: texture 1255.4 -> 901.3 MiB, buffers 103.8 -> 91.6, heap
650.9 -> 630.2. Far more than `_held`'s 70 MiB: the rest was the warm DRAWING the six rows, i.e. the mods' own
consoles, whose scenes stayed cached (`SystemModelRegistry._packed_scenes`) with what they load. Without mods the
warm is unchanged (`mod_tests` `registry/`).

**The preloads are an A/B now (2026-12-03): Options > Debug > MEMORY > "Load Objects in Background"**
(`AppPrefs.background_object_load`, default OFF, saved, read ONCE at boot: restart required). The 248 scenes
(246 one-line preloads and two split over lines) are PATHS behind `ScenePersistence.load_scene()`;
`start_scene_mode()`, called where `SceneManager._ready` first names the class (where the preloads fired), either
loads and holds every one (OFF: the old behaviour, +201 MiB heap against the old preloads' +204 in the same
process) or holds none (ON). ON, a spawn awaits `acquire_type()` and a restore prefetches each entry's own scene
with its models (`_entry_scene_paths`, `_KIND_SCENES`), both through `ModelWarmer.acquire`, which keeps what was
spawned; a `load_scene()` nothing loaded ahead logs `loaded on the main thread (N ms)`, and a background one
`loaded in the background for a spawn: N ms`. About 48 of the scenes are ALSO preloaded by other scripts (36 by
the spawn menu): those stay in either mode. `scene_tests` `scenes/`. To compare, boot each way into the same
room on the same `APPDATA` copy and read `Tools/godot_vram.py` or the HUD's Memory section; the cost to weigh
is the first spawn of a heavy object (the log line) on a Quest. **Desktop, measured** (windowed, scratch
`APPDATA`, the player's mods): OFF holds 248 of 248 at boot in 3.9 s and a spawn waits 0 ms; ON a first spawn of
`sofa_overstuffed` / `mission_chest` / `bed_waterbed` waited 123-139 / 31-46 / 31 ms on a loader thread while the
frames ran at 16.6-17.1 ms (one 24.5 ms), `instantiate()` 0.2 ms either way. **Quest 3, measured 2026-12-03**
(debug export of `338263445` on engine `6ea121d9f`, the player's own Chicago room with 11 objects and their mods,
`dumpsys meminfo` at 150 s, settled from 60 s; three boots each way, alternating, a boot counted only once its
room logged `shell warm starts after the room's restore`): OFF holds 248 of 248 in 2.9-3.1 s at boot; ON the
native heap is **~80 MiB smaller** (1980-2009 vs 1885-1938 MiB), Graphics the SAME (1083 vs 1082-1084 MiB: the
scenes' textures cost the Quest nothing measurable, unlike the desktop's 166 MiB), total PSS 3177 vs 3095-3148
MiB, and the room is ready **~1.4 s sooner** (39.5-41.2 s vs 38.8-39.5 s from the first log line: the 3 s
preload goes, the restore's own prefetch of its scenes costs back about half). Two OFF boots instead rose
**+263 MiB of Graphics** between 60 and 120 s and never gave it back, each while `MenuThumbBaker` built tiles
that had no picture yet (`building 3D tiles`); one ON boot built tiles too and did not rise, so the cause is
open (the tiles themselves are ~25 MB: 96 kept at 256 px; the transfer workers' staging, below, is the
suspect). Two traps cost runs: a launch right after a force-stop + `prox_open` is sometimes swallowed (check
`pidof`, launch again), and a boot that runs unfocused stalls after the prefetch with a half-built room and
~600 MiB less memory, which reads like a saving. Not yet measured: a first spawn's wait on a Quest (needs a
hand in the headset; the log says `loaded in the background for a spawn: N ms`) and the frame a new object is
first DRAWN (texture uploads, pipelines).

`SystemIcons` (173 SVGs imported Lossless, 37 MB in the list) frees nothing when its cache is cleared: the menu's
tiles hold the textures. **Compressed since 2026-12-04**: the 271 icons import VRAM Compressed, High Quality
(BPTC on desktop, ASTC 4x4 on a Quest), with mipmaps for the 60 px list rows. Measured loading all 271: texture
memory +103.6 -> +63.3 MB on the desktop meter, the icons' own data ~61 MB (RGBA8, no mips) -> 19.5 MB with mips.
Plain DXT5 was tried first and blotched the small red details (a Game Boy's LED, the Genesis's arc); High Quality
matches the SVG's raster (mean pixel error 0.51 against DXT5's 1.54). `texture_import_tests icons/` holds them. **The private memory outside Godot's heap** (Chicago settled: 3.3 GB private, Godot's heap 0.66) was split
with Sysinternals VMMap (`~/tools/sysinternals/vmmap64.exe -p <pid> out.csv`; mind that `_console.exe` is a
wrapper, snapshot its CHILD) and a per-second `VirtualQueryEx` sampler beside markers written by a probe:

| | private MB |
|---|---:|
| an EMPTY Godot project on the same binary and GPU (driver, runtime) | 801 |
| write-combined blocks over that empty project: **Vulkan upload staging left behind by texture uploads** | +1033 |
| the C heap over the empty project's, beyond Godot's own allocator (`MEMORY_STATIC` +616) | ~+600 |
| other private data | +256 |

The write-combined memory is the RenderingDevice's TRANSFER WORKERS (`_acquire_transfer_worker`,
rendering_device.cpp): up to `OS::get_processor_count()` of them (20 on this laptop), each keeping a CPU-memory
staging buffer of `next_power_of_2(the largest transfer it ever made)`, never shrunk or freed. Proven with the
autoloads off: one 64 MiB texture uploaded, +256 MB write-combined, unchanged after the texture was freed; more
uploads grew it to 1.2 GB. The LIVE staging is far smaller than the
write-combined total: Godot's video total (VMA `allocationBytes`, staging included) less textures and buffers is
~245 MB before the shell-warm fix and ~92 MB after, against 1.0-1.5 GB write-combined, so most of it is VMA slack
(blocks partly used or kept empty, see below) or the NVIDIA driver's own. It grows with LOADING, not drawing: 246 scenes loaded but not drawn +464 MB, drawn
+2. A 4096^2 BC7 texture with mips (21.3 MB) leaves a 32 MB buffer in each worker that uploads one. Not settable
from the project, and the same on upstream `master` (2026-11-26). Why it is several times the textures: the buffer
is `MEMORY_ALLOCATION_TYPE_CPU` + `HOST_ACCESS_SEQUENTIAL_WRITE` (device-local preference removed), suballocated
in VMA blocks that grow 32 -> 64 -> 128 -> 256 MB (Godot leaves VMA's 256 MiB `preferredLargeHeapBlockSize`; the
doubling steps in a boot's timeline), a worker that grows frees its old buffer inside a block and takes a bigger
one, and VMA keeps one EMPTY block on purpose (`VmaBlockVector::Free`). The patch to make: a worker idle for ~2 s
of frames (not recording, not submitted) frees its staging buffer and resets `max_transfer_size` and
`staging_buffer_size_allocated`; staging over a few MB is a DEDICATED VMA allocation so freeing it returns the
memory. Expected: back to the empty project's ~200-240 MB once loading stops; nothing changes while it runs. It
matters most on a Quest, where it comes out of the same memory as everything else (not measured there: a Quest
loads on ONE loader thread, so fewer workers grow than the desktop's 20, and ETC2/ASTC sizes match BC's or
halve them). The OTHER staging pool, `texture_update`'s (`rendering/rendering_device/staging_buffer/max_size_mb`,
default 128, RetroXR leaves it), is a project setting and can be lowered per platform.

Of the C heap, drawing those 246 scenes for the first time added ~380 MB that is not Godot's (115 pipelines
compiled: the driver's compiler and pipeline memory); the rest is not attributed without allocation stacks
(WPR / UMDH need an elevated shell). **Much of it was re-spirv's parsed copy of every loaded shader** (found 2026-12-29: ~1.0 GB of a
desktop's bedroom), which the engine no longer keeps: engine-patches.md, "Kept for as long as the game ran".

**Godot's per-resource list leaves out the renderer's own textures.** `Tools/godot_vram.py` (the editor's Video RAM
list) summed 443 MiB of textures against the 1255 MiB the texture meter reads: render-scene buffers, MSAA, SMAA,
SSAO, atlases are RD textures that `texture_debug_usage` never sees. The tool now prints the monitors beside the
list (from the `performance:profile_frame` the game pushes to any debugger), so the gap is visible.

Recipe:

```bash
# the list + monitors of a real boot, on a COPY of user:// (never two instances on the real one)
APPDATA=<scratch with Godot/app_userdata/RetroXR copied in> python Tools/godot_vram.py --port 6008 --after 100 \
    --csv out.csv -- "$godot" --path RetroXR --render-thread safe res://Scenes/BootScene.tscn
# what each suspect frees (windowed; --cached lists the resource cache at boot and after the room)
APPDATA=<scratch> "$godot" --path RetroXR --render-thread safe --resolution 320x240 --position 20,20 \
    res://DevTools/perf/mem_release_probe.tscn -- --scene=res://Scenes/ChicagoHighRiseScene.tscn [--cached]
```

Not measured: the Quest (its eye buffers are the compositor's and the mobile renderer's, so the window rows do not
carry over; the preloads and the shell warm do, in ETC2/ASTC of about the same size), and a room full of objects.

### The Quest's textures, resource by resource (Chicago room, 2026-12-03)

Measured with `Tools/godot_vram.py --listen-only` against a Quest 3 debug build exported with
`command_line/extra_args="--remote-debug tcp://127.0.0.1:6007 --render-thread safe"` and
`adb reverse tcp:6007 tcp:6007` (the list is empty with the separate render thread), 90 s after
boot into the player's Chicago room, Load Objects in Background OFF (the player's setting).
Renderer: 641 MB of textures, 59 MB of buffers; the list names 530 MB of it in 2,855 resources.

| What | MB | Note |
|---|---:|---|
| Render targets ("Render Target (Internal)") | 130 | see below |
| Furniture (seating 43.5, living-room 38.8, beds 12.4, mission 5.2) | 100 | NOT in the room: held by the 248 boot-time object scenes; "Load Objects in Background" ON drops them |
| Run-time textures | 51 | 26 of it is 100 menu-tile pictures at 256 x 256 RGBA8 (uncompressed) |
| Chicago (lightmaps, sky 4096 x 2608) | 40 | the room's own |
| `Textures/SystemIcons` | 38 | 161 icons, all held |
| Appliances | ~40 | the decks' print atlases, 2-4.4 MB each |
| `Textures/menu_thumbs` | 19 | shipped tile pictures |
| Mods (n64pad, gbc, gb, 3ds, s32xcart, gbcart) | ~45 | 20 MB of it is **BPTC**, a desktop-only format: an Adreno cannot sample it, so it is decoded to RGBA8 at load and costs ~4x what the list says |
| Normal maps (ETC2_RG11) | 85 | every 1024 px furniture normal map |

**The render targets:**
- **2940 x 3080 RGB8, two of them, 54 MB: the root (XR) viewport's own color texture, which nothing
  draws into.** Under XR, `RendererViewport::draw_viewports` sets the swapchain image as the render
  target's override every frame and never clears it, and `_update_render_target` skips an overridden
  target -- but the texture it allocated when the viewport was first sized is never freed
  (`TextureStorage::render_target_set_override` only stores the override). An engine patch can free it
  when a color override arrives (and rebuild it if the override is ever cleared).
- 2200 x 1800 RGBA8 x2, 30 MB: the spawn menu's `Viewport2Din3D`, held while the menu is hidden.
- 2200 x 1653 RGBA8 x2, 28 MB: another full-width panel, not yet identified.
- 800 x 620 RGBA8 x6, 11 MB: `core_options_panel.tscn` inside every `system.tscn`: each console in the
  room carries its own options panel viewport while it is hidden.

**Cartridge labels:** the room's two Game Boy labels are 600 x 528 ETC2_RGB8, 0.21 MB each
(1.61 MB as RGBA8 before `MediaArtCache` reached cartridges).

**Menu tile pictures, compressed since (2026-12-03):** every tile picture is 256 x 256 with
transparency. The 412 shipped ones (`Textures/menu_thumbs`) import VRAM Compressed without mipmaps
(`texture_import_tests thumbs/` holds them there: a new one imports Lossless by default), and the
ones baked or saved here are compressed on a worker by `MediaArtCache.compress_flat` (a fresh bake
is saved whole, then its texture is swapped for the compressed one with `set_image`). 256 KB -> 64 KB
each (DXT5 / ETC2 RGBA8, measured), so the census's 26 MB of run-time tiles and 19 MB of shipped
ones come to about 11 MB (estimated from the formats; not yet re-measured on the Quest).

### Texture streaming (Godot 4.8) and VMA block size, on a Quest 3 (2026-12-04)

**On since 2026-12-04**: `rendering/textures/streaming/enabled=true`, and 810 model textures under
`imported-assets/` import with `streamed_texture_2d` (`Tests/texture_import_tests.gd` holds at least
800 of them to it). Left on the plain importer on purpose: the Chicago and Starlight lightmaps,
panoramas and other room data (`chicago_tower/`, `starlight_arcade/`) and the six bedroom street skies,
which the rooms' own shaders draw: streaming learns what a texture needs from a MATERIAL's feedback
(the mobile scene shader, `TEXTURE_STREAMING`), which those do not give. A NEW model texture arrives on
the plain importer (a GLB's extracted textures always do): switch its `.import` to the streamed one,
keeping its uid and its `compress/normal_map`, `compress/high_quality` and `roughness/*` settings.
A streamed texture's `get_image()` reads its full-size level from disk.

**What decides it is UV, not "a room's own shader"**: the mobile scene shader writes feedback only
where the shader uses `UV` (`scene_forward_mobile.glsl`, `UV_USED` or `STREAMING_LOD_USED`), so a
texture sampled at coordinates computed any other way streams to its smallest mip and stays there.
(The CPU estimate, below, reads the mesh's UVs, so the rule is the same.)
The bedroom's street (`street_projection.gdshaderinc` projects its panoramas from `VERTEX`) shipped
that way for a day: its twelve `bg`/`fg` photos, two leaf masks and the TV mask were swept in with
the model textures, and the window showed a pale blue wash with only the 3D proxies (post, mailbox,
bike) keeping a shape. They are plain again and `texture_import_tests` refuses a streamed one under
`bedroom/street/` (`NEVER_STREAMED`); `bedroom_probe --stills=window --empty-room` is the picture.

**The bedroom's walls, carpet and wooden table and the cardboard storage box shipped that way for three weeks**
(2026-12-04 to 12-24, v0.17.0 to v0.19.1): `pbr_surface*.gdshader` works its coordinates out from the
position (`shell_uv()`), so their 13 textures (Carpet016, Plaster001, Wood066, Cardboard004) stood at an
eighth of their size with either way of picking the level. Comparing the two ways with each other
could not show it; comparing each with full detail (`max_lod_override` 0) did. They are on the plain importer now,
11.3 MB of them on a Quest. **`texture_import_tests` `uvless/` finds the next one by itself**: it reads
every shader with its includes, and every scene that puts one that never reads `UV` in a material. It
reads scenes, not code: a texture handed to such a shader from a script still needs its line in
`NEVER_STREAMED`. **The sharp ones cost a Quest 3 nothing that can be measured** (2026-12-24, eye buffer 1.25, 2x MSAA,
foveation 3, GPU level 4; the blurred copies swapped in and out within one launch, two launches): 4.48 ms of GPU
against 4.47 standing still, 3.95 against 3.93 turning, no late frame in 96 s of either; a capture of each shows the
swap took. Plaster, carpet and wood only: nothing in that room wears the cardboard. The other bedroom numbers in
this section were taken with the blurred ones.

Same Chicago room, the player's data, Load Objects in Background OFF, each boot counted only once it
logged `loaded 11 objects` (a first 4.8 boot, its shader cache cold, had not finished its room at
90 s and looked 200 MB lighter: never trust a boot that has not).

**Texture streaming** (engine `retroxr-4.8`, test worktree `godot-4.8`): the 863 VRAM-compressed
textures under `imported-assets/` re-imported with `streamed_texture_2d`; the control is the SAME
build with `rendering/textures/streaming/enabled=false`.

| | streaming off | streaming on |
|---|---:|---:|
| Godot textures | 641 MB | 434 MB |
| `imported-assets` textures | 239 MB | 30 MB |
| Android `Graphics` (meminfo) | 1,107 MB | 1,110 MB |

Most of the 207 MB is the furniture the 248 boot-time object scenes hold and nothing draws: streamed,
it never leaves its smallest level. But **Android's figure does not move**: Godot's "video memory" is
VMA's `allocationBytes` (live allocations, `get_total_memory_used`), while the OS is charged for the
256 MiB blocks VMA keeps, and the space freed stays inside them. Not looked at in a headset (a near
texture's sharpness after it streams up is unverified).

**What streaming's feedback costs** (Quest 3, 2026-12-23): ~1 ms of GPU a frame, and it is the shader's storage buffer
write per fragment, not the texture loading. Furnished bedroom, eye 1.4x, MSAA 2x, foveation 3, levels held, welcome
page put away, autosave off, the view held still and then turned 70 degrees to and fro:

| | streaming on (as shipped then) | materials taking turns (not shipped) | streaming off |
|---|---:|---:|---:|
| GPU, still / turning | 7.0 / 5.8 ms | 6.2 / 4.9 ms | 6.1 / 4.8 ms |
| Godot video memory | ~620 MB | ~615 MB | 883 MB |
| late frames (VrApi `Stale`) turning, all runs | 3 in 207 s | 13 in 230 s | 1 in 92 s |

**Taking turns was tried and taken back out** (engine commit `1ff9cf4aac`, reverted on `retroxr-4.8`; `ENGINE_COMMIT`
never shipped it): a material in view wrote its feedback in one window of eight. It saved ~0.8 ms and added a late
frame about every 17 s of turning, where the shipped engine has one about every 70 s; why is not known. The first launch
of that engine had 10 more in 46 s (not in the table), most likely its shader caches being made again. No frame of any
took over 19.4 ms.

**The level is worked out on the CPU since 2026-12-23** (`rendering/textures/streaming/estimate_on_cpu`, engine
`cee62fb05f`), from an object's distance and its mesh's UV density, as Unity does, so nothing is written per fragment.
Same settings as above, furnished rooms (24-25 consoles from mods in the arcade and Chicago), the two methods in turn:

| | feedback, GPU still / turning | CPU estimate | late frames | Godot video memory |
|---|---:|---:|---:|---:|
| bedroom | 7.1 / 5.9 ms | 6.1 / 4.9 ms | 9 in 490 s -> 9 in 446 s | 613-618 -> 607-613 MB |
| Chicago | 7.44 / 6.50 ms | 6.01 / 5.50 ms | 13 -> 7 in 184 s | ~702 -> ~697 MB |
| arcade | 10.59 / 8.96 ms | 10.13 / 8.53 ms | 111 -> 42 in 184 s | ~710 -> ~690 MB |

An empty arcade gains nothing and an empty Chicago 0.1 / 0.3 ms: only a streamed material wrote. Sharpness, on a PC (the two
methods' chosen levels side by side, 16 views of the furnished arcade and Chicago and a close-up of each of their 24
consoles, `stream_est_probe` in a test worktree): the same level for 84-100% of the textures in a view; a few small ones
a level lower close up (`c64_console_power.png`, a boombox's grille), with no difference to be seen.
**Against full detail, on a PC (2026-12-24):** 344 models with streamed textures (88 from mods) at 20 cm from three sides:
none differs, where the low-detail control shows in 229 of the 1032 views. An NES running a game in the bedroom,
ten views: only what moves differs (the game's picture, the leaves outside, the dust). A thing suddenly 22 cm away is sharp in
under 50 ms with either method. **An NES running a game in the bedroom on a Quest 3** (2026-12-24, the
same settings, the room almost bare: table, TV, NES, pad, lead; two launches): the core at its 60 a second, the room at 72, no late
frame in 120 s with the game on (2 in 80 s before it), GPU 4.44-4.53 ms standing still against 4.40-4.46 before the
power came on. OWED: a look in the headset, a furnished room, and a core that draws with the GPU.

**VMA block size** (engine `retroxr-4.7.2` + `preferredLargeHeapBlockSize = 64 MiB`, the one-line
`_initialize_allocator` change; normal build as the control), two boots each:

| | 256 MiB blocks (stock) | 64 MiB blocks |
|---|---:|---:|
| Android `Graphics` | 1,374 / 1,374 MB | 1,032 / 1,011 MB |
| Total PSS | 3,691 / 3,680 MB | 3,246 / 3,134 MB |
| Godot textures | ~641 MB | 635 / 613 MB |

**About 350 MB of the Quest's GPU memory is VMA block slack**, given back by the block size alone,
with the textures unchanged. That is also why streaming shows no saving to the OS: the two belong
together (smaller blocks let freed allocations be returned). Frame time and load time with 64 MiB
blocks are not measured yet (more, smaller allocations from the driver).

### The three engine changes together, on 4.8 (Quest 3, 2026-12-04)

Engine `retroxr-4.8` with `50b31f4336` (VMA blocks of 64 MiB), `dc19425a37` (an XR viewport's own
color buffer freed while the swapchain image overrides it) and `57e738fda8` (the ETC2 encoder on
by default for Android templates). Test APKs: the two 4.8 exports with their `libgodot_android.so`
swapped, zipaligned (`-P 16`) and re-signed with the same debug key (an install over the app keeps
its data). The room had 13 objects by then (11 in the 4.7.2 runs above). Two boots each:

| 4.8, 64 MiB blocks | Android `Graphics` | Godot textures | Total PSS |
|---|---:|---:|---:|
| streaming off | 1,120 / 1,120 MB | 643 MB | 3,528 MB |
| + viewport color freed | 983 / 1,048 MB | 574 MB | 3,393 / 3,428 MB |
| + streaming | 758 / 757 MB | 367 MB | 3,165 / 3,173 MB |
| + the ETC2 encoder | 757 MB | 364 MB | 3,170 MB |

Against stock 4.7.2 (1,374 MB `Graphics`, ~3,690 MB PSS) that is about **-615 MB of GPU memory
and -520 MB in all**. With 64 MiB blocks streaming's saving does reach the OS (~-250 MB): at 256
it did not. The viewport fix shows in totals only: Godot's texture LIST still names the two
2940 x 3080 targets, since it reads the size the texture handle claims. A headset screen capture
showed the frame drawn as before; no new errors. 4.8's native heap is ~100-180 MB larger than
4.7.2's, which eats into the total. Frame time, load time and a look in the headset (streamed
texture sharpness) are not measured.

### A game's art: one texture, compressed (2026-12-03)

Box art and media labels (`retro_game_case.gd`, `MediaDimensions.load_media_texture`,
`MediaLabelLoader`, the baker's label) all go through `MediaArtCache` now:

- **Compressed** where the GPU reads it: ETC2 on a Quest (the patched engine's encoder; a stock
  engine has none and keeps RGBA8), S3TC on desktop, decided once by a 4x4 trial and logged as
  `[MediaArt] ... mode N`. A PlayStation case's 1,508 x 680 RGBA8 scan with mipmaps is about
  5.5 MiB; compressed it is about 1/8 of that (arithmetic from the format, not measured in a room).
  Made on a worker thread, as the decode already was.
- **Shared**: one texture per picture file (path + modified time + size) and cut, held weakly,
  so every case of the same game and every disc of a set wearing one label is one texture. A tile's
  copy keys the small one separately, so it is NOT shared with the room's full one.
- **Small for the menu**: a thing built `for_picture` keeps its art at 512 px at most. Measured,
  nine PSX tiles: 22 textures, 26.0 MiB -> 2.0 MiB. (The "11 MiB a game" said earlier came from
  the hardware page, `--system=psx`, not the games page.)
- A layout reads the scan's ORIGINAL size from `MediaArtCache.source_size` (a compressed texture is
  padded to 4 px blocks), and whether a sticker is see-through from `MediaArtCache.has_alpha`
  (a compressed texture cannot be read pixel by pixel).

Quest numbers (ETC2 encode time on a worker, the room's saving) are OWED.

## Hitches as a game list opens with Live 3D tiles (desktop, 2026-12-04)

Measured with `DevTools/room/game_menu_probe -- --system=psx --fill-time` (spike frames over 50 ms,
each with its pipeline-compile counts, VRAM delta, nodes added and per-viewport render time) and a
Tracy build of the engine (`profiler=tracy`, Tracy 0.15; `tracy-capture -f`, `tracy-csvexport -u`).
Two causes, neither about texture size, so texture streaming does not touch them.

### Betsy's second Vulkan device (fixed in the project)

The frame after a game page opened ran 215-280 ms, every time, with Live 3D on and never with it off.
In Tracy, the main thread spent ~180-200 ms in a single `vkCreateImage` for a tile texture
(512 x 512 took as long as 2048 x 2048, and `vkAllocateMemory` itself took 0.3-1.1 ms: neither
size nor VMA blocks). Meanwhile, on a worker, `MediaArtCache.compression_mode()`'s 4x4 trial
`Image.compress(COMPRESS_S3TC)` was running for 530 ms: with `compress_with_gpu` on (Godot's
default), S3TC goes to **Betsy**, whose first picture creates a whole second `RenderingDevice`
(`create_local_rendering_device`) and compiles its shaders. Creating that device held up the main
device's texture creation. A desktop RELEASE template could not do it any other way: etcpak (the
CPU encoder) was compiled only into editors and Android templates.

The fix: `rendering/textures/vram_compression/compress_with_gpu=false` (project.godot), and
release.yml builds the desktop templates with `etcpak_export_templates=yes` (cache key v3). Menu
tiles and scraped art now compress to S3TC on the worker that makes them, as the Quest's ETC2
always did. Probe, the same machine and load, two runs a leg: that frame went 279.8 / 278.7 ms
(`--gpu-compress`, the control) -> 59.8 / 56.7 ms. A desktop template built WITHOUT the flag has
no S3TC encoder: `[MediaArt] this build has no encoder` and art stays uncompressed (more VRAM,
no stall).

### A pipeline cache that is full (a patch exists; NOT recommended as written, see the end)

`user://vulkan/pipelines.forward_plus.<gpu>.cache` on an RTX 5070 laptop GPU stood at 98.8 MiB
(103,584,784 bytes) and had not changed since it filled. Every launch compiled the same pipelines
again (StandardMaterial3D ubershaders, `loading_card`, `connector`, mod pad shaders: 10-16 over
30 ms each, 180-300 ms render-thread waits in the worst frames). Instrumented: after 379 pipeline
creations, 57 of them cache MISSES (`VK_EXT_pipeline_creation_feedback`), the driver's cache was
byte-for-byte what was loaded. **NVIDIA's cache, once full, takes nothing more and evicts
nothing**, and Godot saves the cache only when it GROWS (its own FIXME in
`pipeline_cache_query_size`). Godot's cache header carries no engine version, so pipelines for
shaders long since edited away stay in it until it fills: a development machine fills it first,
a player's in time.

Fix (engine): `docs/patches/godot-4.8/godot-4.8-pso-cache-full.patch`, commit `121f2e8887` on the
LOCAL branch `retroxr-4.8-pso-full-cache` (on ENGINE_COMMIT, NOT pushed, NOT yet in `series` or
`ENGINE_COMMIT`: moving the engine is engine-patches.md's recipe). The Vulkan driver chains creation feedback into
every graphics/compute pipeline and counts misses (`pipeline_cache_misses()`; -1 on drivers that
cannot say, which keeps the old rule). At exit, a cache that missed pipelines is serialized even
when it did not grow; written only if its bytes changed; and if it missed pipelines and its bytes
did NOT change, it is full: the file is removed (`[PSO] The pipeline cache is full ...` in the
log) and the next launch builds a new one from what it uses. Measured, starting from the full
cache: run 1 removed it (57 missed), run 2 started cold and saved 10.6 MiB, runs 3 and 4 missed 0
and compiled nothing over 30 ms (16 before). One cold launch is the price, once.

**The same verdict comes from a cache another BUILD wrote (2026-12-05), and removing it is right
there too.** A cache the stock editor saved, loaded by the profiling build (the same commit plus
this patch, so a Vulkan device with one more extension enabled): all 298 pipelines of a menu page
missed and the cache took none (13.2 MiB, nowhere near full) -> removed; the next launch saved
13.3 MiB and the one after missed 0. A renamed copy of the same build misses 0, so it is the
build's device setup and not the exe's name. Stock never heals this: the cache does not grow, so
it is never saved, and the build misses everything for ever. So the first launch after the patch
lands removes the old cache once; a launch with no cache was no slower here (worst frame 35 ms
against 29-45 with one), the driver's own disk cache serving it. The log line names both causes
(`[PSO] The pipeline cache (N MiB) took none of the M pipelines ...`). A miss is not always a slow
compile: only the full cache's 57 were (16 over 30 ms).

**And the full cache no longer costs a frame (2026-12-05, the old file put back).** The 98.8 MiB
file and a fresh 13.3 MiB one, alternated on the same build and route, two rounds: old 92-95
missed, bytes unchanged, 10-11 late frames, worst 29-32 ms, last thing standing at 563-574 ms;
fresh 0 missed, 9-10 late, worst 27-30 ms, 493-502 ms. So the old file is ~70 ms of a page's fill
and no hitch. The hitches of 2026-12-04 needed BOTH the full cache and pipelines made at first
draw on the render thread (the MSAA mismatch below); with those made at load, on the loaders'
threads, a miss holds no frame. **The patch should not be applied as it stands:** its rule
(missed and unchanged -> remove) fires on any cache the driver answers that way, the hit bit does
not say a creation was slow (Khronos: set when the cache avoided most of the work; clear also
means the driver's own cache served it), it compares a 32-bit hash where the investigation
compared bytes, and nothing measured here still needs it. If it is ever wanted, the rule to write
is one on COST (the feedback's `duration` summed over missed pipelines, across launches, the old
file kept until a new one is shown to be better), not on the hit bit alone.

### What was left after those two (2026-12-05)

Same probe, `--system=psx --fill-time --spike-ms=14` (a frame over 13.9 ms is late: 72 Hz), eight
things from copies and 20 tiles, nothing else on the GPU. **`viewport_get_measured_render_time_*`
waits for the render thread (3-16 ms a call): the probe reads it only with `--render-ms` now**, or
late frames breed late frames and the count is the probe's own.

**The engine made load-time pipelines for the wrong MSAA level (fixed in the project).**
`_update_global_pipeline_data_requirements_from_project()` (clustered and mobile) takes the sample
count from the PROJECT SETTING `rendering/anti_aliasing/quality/msaa_3d`, re-read every frame,
not from the viewport. project.godot says 2x; every desktop preset draws 4x. So each mesh's
pipelines were compiled at load, on the loader's thread, for a level nothing draws at, and again at
first draw on the render thread. `QualityManager.apply_msaa()` now sets the setting (in memory,
never saved) to what it gives the window. Eight copies alone: 54 draw-time pipelines and a
68-69 ms frame before, 16 and 18-19 ms after. The menu, three runs a leg: 0 draw-time compiles
against 23-37 (`--project-msaa` puts the setting back, the control). It holds for every first draw
in the game, not the menu only. A Quest's default is 2x, so it already matched. OWED: the quality
governor's step to MSAA off (`quality_governor.gd` sets the viewport directly and does not move
the setting; unmeasured on a headset).

**Script in the tile builder (fixed).** A color swatch was drawn in GDScript, 1,156 `set_pixel`
calls a color (8-9 ms in a frame with new colors): `_hold_icon` fills and blits a ring made once
(`menu_layout_tests swatch/` holds it to the old picture pixel for pixel). And `_token_key` asked
`Mods.fingerprint()` for every thing a mod makes: 1.8 ms each with 295 mods running, 22 ms of a
page; it reads what `_refresh_touch` already read.

Where a page stands, three runs each:

| | late frames | worst | draw-time compiles |
|---|---|---|---|
| flat tiles (`--flat`) | 1 (the page's own build) | 28-34 ms | 0 |
| Live 3D, as committed | 9-11 | 29 ms | 0 |
| Live 3D, MSAA setting as before (`--project-msaa`) | 11-13 | 28-32 ms | 23-37 |

(Before the day's work and with the probe's own reads in, 16-23.) The last copy stands ~500 ms
after the page opens.

**What the late frames are now, and what must be on the main thread.** A copy is read, made and
readied on a worker (`_load_copy`; ~1.5 ms a tile on the main thread to hand it over), its meshes,
textures and shaders created there too. What is left on the main thread is the 2D tile: Controls
enter the scene tree there and nowhere else. `_tile_rows` spends its 8 ms a frame (2 on a Quest) on
2-3 tiles. **The tile build alone does not make a frame late** (flat tiles: the same build, one late
frame, the page's own); with Live 3D the same 8 ms lands on frames that also place the things
(`MenuTileStage.place`, 1.5-7 ms while they arrive), take them from the baker (~1.3 ms each) and
draw them, and that is the nine or ten frames of 16-28 ms.

**The 2D tile, measured part by part** (`MenuFrameCosts.totals()`, printed by the probe as
`menu code over the fill`; the PSX page, 20 tiles, an editor build, 295 mods, page lists not
drained): `tile rows` 78-79 ms a page, **3.9 ms a tile**:

| part of a tile | ms a tile | what it is |
|---|---|---|
| entering the tree in its flow (`add_child`) | 1.27 | 18-21 nodes a tile; 0.3 of it the seven `node_added` listeners a probe has (the room has more) |
| its picture (`get_or_request_token`) | 1.15 | first time a token is asked: which mods touch it 0.47 (with its log line), `file_exists` twice 0.3, the key, the shipped picture's request |
| name, blank mark and picture controls | 0.53 | three controls and their theme overrides |
| shown (`visible = true`) | 0.30 | it waited hidden as a row |
| color strip or hold mark | 0.25-0.35 | a panel, a box and up to five swatches |
| hole, signals, badges, leaving the row list | 0.2 | |

and before any of that the page builds every row as a Button and adds it to the list
(`_populate_systems_detail`, 14-19 ms in the one frame, 4 of it the listeners). Building a tile's
contents BEFORE it enters the tree was tried and is no faster: the same cost moves into
`add_child` (controls and strip 18 -> 11 ms a page, `add_child` 15-19 -> 25-27).

**Fixed: which pictures are saved is read off one listing.** `FileAccess.file_exists` was
0.13-0.17 ms a call (4,700 files in `user://menu_thumbs`, an antivirus behind each lookup) and a
tile asks three times as it is built and shown. `MenuThumbBaker` lists the folder once on a worker
(`_list_saved`; the disk is asked until that lands), and keeps the list as it writes and removes
(`_note_saved`). Four rounds alternating with the disk asked: `tile rows` 71.6 / 84.7 / 75.7 /
86.8 ms a page -> 61.7 / 61.1 / 76.7 / 67.9 (median 80 -> 65). `menu_layout_tests thumbs/saved`.

**Not done, in the order they would pay** (each a change to how the page is built, not a tweak):
a tile built ONCE, in its flow, instead of as a row that enters the list, is hidden, leaves it and
enters again (the first entry, the hide and the show: ~1 ms a tile and most of the page's own late
frame); the color strip as one drawn control instead of eight nodes (~0.5 ms a tile that has
one); the `node_added` listeners, 2.5 us a call each, every node, every listener (a tile is ~20
nodes and enters twice). And two costs of the STAGE that are not the tile's: every page's stage
runs `_process` every frame and `place()` four times a second whether or not its list is in view
(ten stages: 0.4 ms a frame and ~76 of a fill's 130 placings, hidden ones), and `place()` walks
every tile in GDScript (~20 us a tile a call). Unmeasured on a Quest, where each is 3-4 times as
much of a frame. A release build's GDScript is unmeasured here.

**A material made in script has its shader set up on the main thread.** `shader_create_from_code`
runs on the calling thread, and a material created outside a resource load reaches it through the
idle `flush_changes`: one such, 26.5 ms on the main thread in a capture (`_load_from_cache` twice,
12.5 ms each). Which material it was is not traced.

**The 75-120 ms frame: fresh memory for upload staging, four times what the textures need (engine
bug, patch pending).** In four runs in a row one frame 160-260 ms after the page opened ran
75-120 ms, then not once in the next 19. What set it up is a state of the MACHINE: **Windows' free
and zeroed page lists empty** (Task Manager still says 13-16 GiB "available", all of it standby
file cache), the usual state after a build, a big copy or an update (the four stalled runs fell
inside a Windows Update / Store run with VSS snapshots). Made to happen on demand, stock editor,
alternating: lists drained (read files until `\Memory\Free & Zero Page List Bytes` is ~0) ->
two frames of 92-118 and 114-125 ms in EVERY run; refilled (allocate, touch and free 10 GiB) ->
none, worst 30-32 ms, three rounds. A memory hog leaving 1 GiB stalls too; 20 spinning threads and
six writers of fake DLLs (CPU, disk and antivirus load) do not.

What needs the memory: `RenderingDevice::_texture_initialize` sizes each level's staging as
`pitch * height`, where `pitch` is the bytes in one ROW OF BLOCKS and `height` is in pixels. A
level holds `height / block_h` such rows, so every 4x4 block format (BC2-BC7, ETC2 RGBA8, ASTC 4x4)
reserves FOUR times its data, BC1 / ETC2 RGB twice (upstream master has the same line, 2026-12-05).
Only the real bytes are written. A page's three 2048 x 2048 mod textures (5.6 MiB each with
mipmaps: the PlayStation's and PS one's decal sheets, BC7, and the GunCon's normal map, BC5) load
on three workers at once, each reserves 22.4 MiB, and each transfer worker creates and KEEPS a
32 MiB staging buffer (`next_power_of_2`) where 8 MiB holds it: 96 MiB of host-visible memory, so
VMA takes one or two fresh 64 MiB blocks from Windows mid-fill, and every thread touching new
memory then (the staging copies, three workers' `ShaderRD::_load_from_cache`, 30-38 ms each
against 12.5) waits on the kernel finding pages. The frame is the render thread in
`vertex_buffer_create` -> `_acquire_transfer_worker` -> `_wait_for_transfer_worker`, a blocking
`vkWaitForFences` on a worker's submitted upload.

Fix (engine): `docs/patches/godot-4.8/godot-4.8-staging-block-rows.patch`, commit `157c2dc245`, the
head of `retroxr-4.8` and `ENGINE_COMMIT` since 2026-12-05 (in `series`; the next release ships it):
`to_allocate = pitch * (height / block_h)`. Profiling build, lists drained, three rounds
alternating (`XENU_STAGING_LOOSE=1` there puts the old size back, the control): old 113 / 85 /
97 + 91 ms with one or two 64 MiB host-visible blocks taken; fixed 45 / 66 / 43 ms, the page's own
first frame the worst, one 32 MiB block. Pictures of the page through both paths are identical
(`--live`, pixel for pixel). `texture_update` and `texture_get_data` reserve `region_pitch *
region_h` the same way, in the per-frame staging blocks, which are reused: not changed. Tried
first and NOT the cause: copies read two at a time instead of six, and a large staging buffer
given memory of its own instead of a slice of the 64 MiB block (it still stalls: the cost is the
fresh memory, wherever it is carved from). What is left under the drained lists is one fresh
64 MiB DEVICE-local block (the textures themselves) and no late frame from it. **Reproducing a
"came and went" hitch: look at the page lists before the run** (`typeperf "\Memory\Free & Zero
Page List Bytes" -sc 1`); a run's own exit refills them, which is why a second run is clean.

**Things with no copy yet** (`XENU_NO_TWINS=1` builds every one): 3.0-3.1 s to fill a page, worst
frames 135-298 ms, 27-31 late. A real build needs the main thread as written (`_ready` runs only
in the tree) and happens once a thing, after which its copy exists. In it: cable and plug meshes
built and freed again (68 ms a page), hover-highlight overlays (~55 ms, 380 nodes), mods' dress
hooks (77 ms). Shipping copies for mod things, as the 410 shipped ones do, removes it.


## A big library's page: the freeze as it opens, the hitch as it scrolls (desktop, 2026-12-05)

Measured with `DevTools/room/game_menu_probe -- --games=nes --romm --live --scroll-time` (the
synced NES index, 2,740 rows; an editor build, 295 mods, other sessions running, so runs differ
by a third and only ranges are given). The probe times the `open_system` call and the frames
after it, then drags the list 40 px a frame at five depths.

**Opening it froze for 0.5-0.9 s** (the call 162-254 ms, then one frame of 346-643 ms):

- **The list laid itself out four times in that frame**: as one column with no width (6 rows),
  291 px wide (9), five columns (45), at its real height (50). Each pass built more rows and,
  because a slot is `index % pool size` and the pool had grown, bound every row again: 110-161
  binds for the 50 it ended with. `VirtualRowList` now tells DATA from GEOMETRY: a forced pass
  (count, binder, `rebind_visible`) binds every row at once as before, and waits for a width;
  a geometry pass (resize, columns, gap) is gathered and run once at the end of the frame and
  binds only a row whose slot holds another item (`_relayout(force, placed)`).
- **Three lines of overscan each way is 30 tiles on a five-column grid**, for 15 on screen.
  The tile grid keeps one line (`SpawnGameTiles.attach`): 30 pooled tiles, not 50.
- **Every dropdown built its in-panel list's buttons when its options were set**, though on a
  3D panel the list is the popout's own: the region filter's 40 options were 33 ms of the
  open. They are built when that list is first opened (`VRDropdown._build_inline`).

After: the call 58-121 ms, the frame 248-387 ms. **What is left is the tile itself**: a game
tile is 18 nodes and costs 1.0-1.5 ms to build, **2.5-4.3 ms to put in the tree** (1.8 of it the
probe's seven `node_added` listeners, at ~14 us a listener a node; the room has more) and
0.85 ms to bind, so 30 of them are 180-300 ms in one frame. Before that, `_rebuild_romm_rows`
walks all 2,740 index rows in GDScript (50-80 ms). Neither is fixed: why a Control costs
140 us to enter this tree with no listener at all is the next thing to find (the Tracy build).

**Scrolling hitched at every depth** (9-19 of 90 dragged frames over 13.9 ms, worst ~30 ms),
not more the further down: a new line is five binds inside one relayout (6.5-9.5 ms on a
6 ms frame), **and each tile was bound twice**, once as it came into view and again, whole,
when its cover landed (169 binds for 85 tiles). A cover landing now sets the art alone
(`SpawnGameTiles.refresh_art`, from the facts kept at the bind); a bind is 0.85 ms (the row
read from the index 0.29, the picture 0.21, nodes and signals 0.15). After, two runs: 9 / 3 /
3 / 1 / 1 late frames of 90 at the five depths, and 16 / 17 / 17 / 0 / 15 with the machine
busier; a quiet comparison is OWED, and so is a page where the games are on the disk and
their 3D things arrive while it scrolls (the probe's NES games are all on the server).
`menu_layout_tests list/`.

**The tiles are kept from page to page (2026-12-05, later).** A games page made its own
`VirtualRowList`, and so its own 30 tiles, on every open AND on every refresh of the open page
(a scrape or a sync landing). There is one list now (`SpawnMenuSpawnView._tile_list_for`),
marked `SystemGridBrowser.META_KEPT` so `open_system` hides it instead of freeing it, and a page
binds the tiles that are there. **It must stay where it is**: a control moved to another parent
leaves the tree and enters it again at the same cost (5.7 ms a tile measured for a re-add), so
the saving is in never leaving the tree, not in keeping the objects. `SpawnGameTiles.page_left`
(a page populated, or back at the systems) frees the stage and its things as before, clears
every kept tile's cover and logo, and sets the list's count to 0 (hidden behind another page it
still hears the scroll bar). Same probe with `--then=psx`, two runs:

| | the click itself | the frame after |
|---|---|---|
| NES, first open of the session (tiles built) | 60-66 ms | 177-189 ms |
| PlayStation after it (10,705 rows) | 287-312 ms | 19-24 ms |
| NES again (2,740 rows) | 87-100 ms | 10-12 ms |

The frame after the click is gone (248-387 ms before). **What is left is all in the click, and
it is the rows**: `_rebuild_romm_rows` walks every index row in GDScript (about 25 us a row:
60 ms for 2,740, ~260 ms for 10,705) and then binds the 30 tiles (25 ms). That walk is plain
data and is the thing to take off the main thread next. Texture memory read the same on the
page and back at the systems (426 and 434 MiB): the kept tiles pin nothing, and the covers are
the art caches' to keep or drop, as before. Dragging, the same two runs: 0-6 late frames of 90
at each depth. `menu_layout_tests list/` (a kept child never leaves the tree).

**The rows are made on a worker (2026-12-23).** `GameRowModel` is the walk as plain data: the
view fills a snapshot on the main thread (the index's packed arrays from `RommCatalog.columns`,
the download manifest's paths, the gamelist's variant sets as strings), `build` runs on the pool
and also LISTS THE FOLDERS (25 ms for arcade, 144 the first time Windows reads them; a Game Boy
Advance page opens every local ROM's header there), and `_take_rows` lands the result. Rules:

- **A worker reads nothing shared**: not the catalog, the manifest, a gamelist, `RomLibrary`'s
  folder cache or `AdapterRoms`' (`RomLibrary.list_dir`, `RommCacheManifest.relative_to`,
  `GamelistManager.absolute_in` and `AdapterRoms.probe` are the halves that take it all as arguments).
- **A row's `index` means nothing in another index.** `RommCatalog.stamp` says which one the rows
  are of: a sync landing under standing rows, or under the walk, makes them again at once.
- A walk is dropped when its page is left or another begun (`_rows_serial`), and a listing begun
  before a write to the folder is not kept (`_scan_epoch`).
- The rows of the last pages, `ROWS_KEPT` (20,000) in all, stand at once when their page is opened
  again, and the walk only confirms them. Bigger libraries than that push each other out.
- A caller that reads `_romm_rows` right after a rebuild calls `_rebuild_romm_rows(true)` or
  `settle_rows()`.
- The regions' separator is `RommCatalog.REGION_SEP`: it was a raw 0x1F in the source, which no
  editor shows, and the first copy of the walk lost it.

The new rows were held against the old function's, copied whole into a throwaway probe: 78 of 78
pages the same (13 systems, six filters). `spawn_menu_tests rows/`.

**The CONTROLS tab** made its 88 platform tiles again at every visit, each asking three stores
that read and parse their JSON at every question (264 parses). The tiles are kept and compared by
face (name, art, badge), and each store is asked once (`overridden_systems`). `binding_tests` `tiles:`.

`stutter_probe -- --legs=clicks --pages=GAMES,CONTROLS --visits=2`, 57 mods, a debug build, the
click's own call in ms (before, one run -> after, two runs, on a slower day: 8.6 ms frames, not 6.7):

| | first visit | second visit |
|---|---|---|
| nes, 2,740 rows | 40 -> 15, 9 | 54 -> 8, 7 |
| gba, 3,094 | 75 -> 19, 8 | 57 -> 7, 7 |
| psx, 10,705 | 172 -> 25, 11 | 140 -> 11, 10 |
| arcade, 6,791 | 241 -> 45, 24 | 170 -> 15, 16 |
| CONTROLS | 80 -> 13, 9 | 72 -> 4, 4 |

The worst frame of a second visit went from 65-185 ms to 31-47 (17-22 for CONTROLS). What is left is
the landing: laying out the list and binding its 30 tiles, 12-20 ms, and 60 the first time, when
the tiles are built. Not the menu's list, and NOT fixed: the render thread blocks for up to 1 s
now and then as arcade's page is first opened (938 ms before; 1,058 and 1,087 in one run after,
none in the next), seen while 3D tiles with no saved copy were being built.

**The same route on a Quest 3 (2026-12-24)**, 53 mods, debug build, 72 Hz, eye 1.25x, MSAA 2x, GPU/CPU level 4, the
desktop's library indexes copied in; two launches of each, the same app with only the eight scripts swapped. The
click's own call, then the worst frame of the 0.8 s after it, in ms:

| | first visit: before | after | second visit: before | after |
|---|---|---|---|---|
| nes | 85, 82 / 321, 320 | 46, 40 / 210, 206 | 113, 117 / 128, 140 | 42, 42 / 71, 71 |
| gba | 147, 143 / 167, 168 | 43, 42 / 98, 91 | 130, 125 / 153, 142 | 40, 40 / 58, 61 |
| psx | 325, 304 / 348, 324 | 57, 50 / 167, 108 | 255, 258 / 278, 278 | 50, 50 / 69, 67 |
| arcade | 807, 800 / 834, 822 | 134, 126 / 162, 148 | 687, 676 / 709, 695 | 106, 109 / 115, 126 |
| CONTROLS | 11, 9 / 41, 43 | 6, 6 / 41, 31 | 7, 8 / 29, 30 | 3, 2 / 15, 15 |

Still over a frame there: a page's first landing (`list layout`, 45-150 ms, the tiles being built), what the click still
does itself (`games page rows`: 13-28 ms, 60-96 for arcade), the menu's first opening (126-156) and every "back" (28).

**The freeze of ~1 s is on the Quest too, in the tile pages** (`--legs=tiles`: ps2 976-987 ms and wiiu 923-932 in both
launches, nes 932 in one; the render thread busy all the while, on wiiu with no pipeline compiled). **It is NOT the
pipeline cache's save**: with the cache file emptied and its writes timed, no write fell in the ps2 or wiiu page's
filling, and the two that fell in a timed stretch had worst frames of 29 and 32 ms.

**Cause (2026-12-24, an engine that logs each pipeline's request, compile and wait): the draw waits for ONE lit material's
ubershader pipeline, which the Adreno driver takes 0.9-1.0 s to compile.** An unshaded one takes 0.1-0.15 s. Three waits,
three freezes: nes 887 ms of an 896 ms frame, ps2 944 of 960 (`xenu.ilinkhub`'s `clear_plastic`), wiiu 995 of 1003.
A worker that loads a mesh asks for its pipelines and waits for them (`mesh_generate_pipelines`), but only for the
materials IN THE MESH. One set on the OBJECT (`material_override`, a surface override) is first asked for when the
renderer takes the object in (`PIPELINE_SOURCE_SURFACE`), and the same frame draws it (ps2, wiiu). On nes a worker had
asked for it 150 ms earlier, for another mesh, and the draw waited out the rest. It is a cost of an EMPTY pipeline cache:
with the file moved aside, 330 pipelines took over 100 ms and all three freezes came; the next launch had none of either
(worst frame 46 ms). So it is a new install's, or that of an update that changes the shaders. The PC's freeze on
arcade's first visit was not traced.

**Fixed (2026-12-24, engine `9a64e184a3`):** `MenuThumbBaker.prepare_shaders` has the worker that read a copy compile
what its objects wear and wait, through `RenderingServer.mesh_prepare_materials`, a new call on engine branch `retroxr-4.8`.
An engine without it (`has_method`) draws as before, freeze and all. A `PrimitiveMesh` made on a worker reaches the
renderer only with the frame's commands, so those go in a second job two frames later. With an empty cache, worst frame
while filling, before -> after: nes 896 -> 127 ms, ps2 960 -> 46, n64 46 -> 46, wiiu 1003 -> 45; with the cache there,
no freeze either way and a page fills as fast (14 copies 998 -> 1095 ms, one run each). The price is the first time ever:
wiiu's 11 copies took 2.5 s to come in, not 0.5, their flat pictures standing meanwhile. Left over with an empty cache:
0.1-0.17 s frames of the menu's own unshaded shaders (`menu_tile_box`, `tile_cameo`), and a thing BUILT for a tile
(no copy yet) is not prepared. Since engine `2dea5a51f5` (2026-12-25) the whole list goes in ONE call
(`ShaderAhead.prepare`, `meshes_prepare_materials`): the call waits for the renderer now, or it could crash on a mesh the
room was using (engine-patches.md, "Three fixes").

**What a games page holds in texture memory (2026-12-05).** The "426 MiB on the page" above is
the whole process's (the room, every model, the menu, 295 mods): 415 MiB before any games page
is opened. A page's own share was its RomM covers, and it was large for what it is: a cover
went to the GPU as it came off the disk, RGBA at its file's size (0.33 MiB each), the cache
keeps the last 200 shown (`RommArtCache.MAX_TEXTURES`), and it kept them with nothing on screen
to show them. Scrolled through, the NES page stood at 480-482 MiB and stayed there back at the
systems. Now a cover is shaped on its worker (`RommArtCache.shape`: no larger than a tile's
picture, whole 4x4 blocks, `MediaArtCache.compress_flat`) and the cache is emptied when the page
is left for the systems or for another system's page (`_release_covers`; a refresh of the same
page keeps them). Same route: 439-440 MiB with all 200 held, 431 back at the systems with none.
The covers drawn on tiles read the same in a side-by-side crop. NOT done: `ScrapedArtCache`
(box art and logos of games on the disk, 120 kept, uncompressed, with mipmaps where asked) has
the same shape and was not measured, this page's games all being on the server.

**Opening a system's page with 3D tiles: what still blocks, and why (2026-12-05, later still).**
`game_menu_probe -- --system=3ds|n64|psx --fill-time --spike-ms=14`, 297 mods running. A thing
with a saved copy stands from it (read and made on a worker); **a thing with none is BUILT FOR
REAL, on the main thread, in front of the player** on a desk: a console is 150+ nodes (a
Libretro node, 14 areas, 10 audio players, 18 shapes), `model:3ds:placeholder` was one frame of
216 ms and two of 44 and 55, and Godot enters a scene into the tree on the main thread only.
Three things made that common:

- **None of the 297 mods ships copies** (`[ModPreviews] 0 of 297 running mods ship previews`),
  so every mod-made thing is built on the player's machine the first time it is shown.
- **A thing the game has no record of was keyed by EVERY running mod**, so one mod installed or
  updated threw the copy of every such thing away. It is keyed now by the mods that could
  change it (`MenuThumbBaker.could_touch`: the mods its token names, and those that hook a class
  or replace a shipped file, 104 of the 297 here). The change orphaned the old copies ONCE: the
  PlayStation page, all mod consoles, took 5.1 s to fill with 54 late frames (worst 252 ms)
  on its next open, which is also what any mod update used to cost.
- **Seven of the game's own things had no shipped copy** (`rf_game_cable`, `eye_toy`, the Vita
  and Pico and DS stand-ins, the PC Engine's AV cable and booster): shipped now (`--stale`).

From copies, a page still has about eight frames of 15-29 ms while its things arrive (the
Nintendo 64 page, two runs each way). The tile slice is a quarter of the display's own frame
now (`_tile_budget_us`; it was a flat 8 ms, more than a whole frame at 144 Hz), which did not
move that count here: the late frames are the things being handed over and first drawn. One
first-ever open of the N64 page on a new engine build held a frame 2.6 s with 15 pipelines
compiling and the machine paging (45 GiB committed on 31): not reproduced, the second open's
worst was 106 ms. **Not decided:** a desk builds in front of the player and a headset never
does (`headset_rules`; the tile keeps its picture until a loading curtain). Making a desk
follow the headset's rule is the only thing here that ends the real-build frames outright.

**What a real build of a console is made of, and what a tile never needed (2026-12-05, last).**
`XENU_NO_TWINS=1 game_menu_probe -- --system=n64 --fill-time --build-profile` charges each
node's cost to what made it. The N64's console entered the tree in 364 ms and its pad in 149:
196 ms of the page was TWELVE collision shapes given to the physics server, and 70 ms 410 hover
outline overlays, for things that are frozen, taken out of their groups and stripped of their
layers the moment they stand (`MenuTileStage._strip`). A thing built for a picture is marked
before it enters the tree (`MenuThumbBaker._as_picture_subject`: `PickableHighlight.META_PICTURE`
on its root, every `CollisionShape3D` in it disabled), and `PickableHighlight` makes no overlays
under that mark. Same run: the page's builds 564 -> 346 ms, the console's entry 364 -> 210 ms,
the worst frame 503 -> 306 ms; the things look the same on their tiles. **Still a long frame.**
What is left in it, by the profile: twelve shapes ADDED by script after the entry (68 ms, not
reached by the pre-entry pass), the model and its finish each made TWICE for a color variant
(`n64_model.gd` x2 and `n64_finish.gd` x2, ~95 ms), fourteen nodes of the expansions built with
the console (41 ms), and the body itself (20 ms).

## Why a launch takes 44 s: compiling the game's scripts (desktop, 2026-12-05)

Timed line by line (one preview-bake launch, `--verbose`, each line stamped as it arrived): the
engine and Vulkan are up at 1.2 s and the game's first line (`[Boot]`) comes at 25.4 s. All of
that is ONE load: `res://Scripts/Mods/mod_manager.gd`, the first game autoload, starts loading
at 2.9 s and completes at 24.4 s; everything else in the window loads inside it. Godot keeps no
compiled copy of a script between runs, and compiling a script compiles every class it NAMES and
loads every scene it `preload`s, all the way down; `mod_manager.gd` names ~200 classes. A probe
reading `ResourceLoader.has_cached` when the first scene's `_ready` ran: **849 of the game's 1019
scripts (287,000 of 320,000 lines, 90%) and 328 of its 523 scenes** are loaded before any game
code runs. Every launch pays it (each test suite too), the player's behind the loading screen
(an export stores scripts pre-tokenized, which skips only the first step; not measured).
Compiling on first use instead would move it into play as main-thread hitches, so it is left.

The rest of that launch: **2.9 s mounting ONE mod of 22 files**, which is not the mod -- the
first pack mounted while running from the project folder makes `ProjectSettings` add the whole
`res://` tree as a `PackedSourceDirectory`, file by file (89,805 files in 3,180 folders, 23,200
of them in `.godot`); an export runs from a pack already and skips it. 3.5 s of
`ScenePersistence` holding 251 object scenes (the background scene-loading option off, the
default). ~5 s building the menu and settling. A second launch with the shader caches kept
measured the same (42.0 vs 44.3 s): it is not shaders. What this cost the preview bake, and
what was done about it: mods.md, "A pack is not ready to ship without its menu previews".

**The mods' UIDs are read once per pack, not once per launch (2026-12-24).** `ModUids` opened every `.import` and
`.uid` of every mod at each boot (57 packs, 2,824 UIDs). A boot now keeps them in `user://mods_uids.bin`
(`ModUids.register_cached`), an entry used only for a container with the same name, size and modified time; a missing or
damaged file means the walk, as before. The `uids` figure of the `[mods] boot` line, source run, the same 57 packs:
1,023 ms -> 25 ms on the second launch, 30 ms with one pack replaced, 1,331 ms with the file cut in half. In the v0.16
export the walk was 1.5-1.9 s; the export has not been measured with the cache, nor has a Quest. Of what is left of the
mods' boot, the largest part in an export is compiling their 356 entry scripts (3.3-3.8 s); loading those on threads
saved almost nothing (5.0-5.2 s against 5.4-5.7).

**Ten seconds of a desktop launch with no headset connected are Meta's OpenXR runtime (2026-12-24).** Measured with an
empty project too: 10.4 s against 0.2 s with `--xr-mode off`. It is one call, the first one made to the runtime
(`xrEnumerateInstanceExtensionProperties`), and Godot makes it before any script runs, so no script can avoid it.

## Hitches as an object is spawned, and in the MODS tab (2026-12-22)

Measured with `DevTools/perf/stutter_probe` (windowed; the "Quest stutter probe" export preset installs beside the
real app as `com.xenu.retroxr.stutter`): it opens the menu, shows tile pages, spawns things through the menu's own
path and installs a stand-in mod from `Tools/probe_modio_server.py`, and logs every late frame with what ran in it.
`--spawns=a,b` picks the objects.

**What a spawn paid for, and what changed:**

- **Files read on the main thread.** The console's own scene, the units clipped to it and a TV's levels of detail were
  `load()`ed inside `_ready`. `SpawnAssets` says which files a thing needs and `ModelWarmer.acquire` reads them on a
  loader thread before it is built, for the menu's spawn and for a room's restore (`spawn_assets_tests`).
- **Unlit materials given back in one go** (`prop_lighting._release_unlit`): 4.7 s of one headset run.
- **Outline meshes for things nobody has pointed at**: a `PickableHighlight` makes its overlay nodes the first time it
  shows (0.1-0.2 ms for that first hover).
- **Mesh reads, shapes and loops over points** ("Mesh reads", above).
- **Files looked for at every spawn**: each `ResourceLoader.exists` asks every loader, and a NES and its pad ask ~50
  times for their numbered sounds, 4.6 ms. `PcmClip.takes(prefix)` looks once a launch, and again after a pack mounts.
- **Materials copied to be asked a question** (`ModelMaterialFix._walk`): it copies only what it changes now.

Desktop, the SECOND spawn of each (nothing left to read), worst frame, before (one run) -> after (three runs): NES 61 ->
24-27 ms, N64 1971 -> 38-48, PS2 56 -> 24-40, SNES 46 -> 27-29, RETRO XR TV 132 -> 35-39, nightstand 26 -> 11-12,
composite cable 18 -> 12-14. The FIRST spawn of a thing still has a long frame: NES 31-82, N64 68-201, PS2 29-71, TV
42-108, the TV remote 271. **A PSP did not get better** (repeat 44 ms before, 44-47 in three runs after): most of it is the
`xenu.psp` mod's own loops over its vertices.

Quest 3, worst frame in ms with the shader caches filled (2026-12-23). "Old" is three runs; "new, same probe" two runs
of the probe as it was for the old code, whose own `node_added` stopwatches were left on after the first object; "new"
two runs with them off, which is what a player gets.

| | second spawn: old | new, same probe | new | first since launch: old | new |
|---|---|---|---|---|---|
| NES | 56-70 | 50-57 | 45-46 | 116-124 | 57-114 |
| N64 | 193-218 | 92-96 | 77-83 | 290-298 | 142-143 |
| PS2 (fat) | 61-71 | 53 | 42-49 | 70-73 | 46-66 |
| SNES | 56-59 | 58 | 41-48 | 84-85 | 42-62 |
| RETRO XR TV | 114-156 | 71-74 | 47-55 | 116-130 | 81-82 |
| nightstand | 29-30 | 30 | 26-28 | 30 | 32-88 |

So a spawn still drops frames on a headset, one (the nightstand) to five (the N64). By the script profiler, what is left of a repeat is the engine
putting the nodes in the tree (`_place_spawned` self time, 18-35 ms) and, for the N64, its mod's `_paint` and
`n64_finish.gd` (~40 ms, 65 more the first time).

**The MODS tab** rebuilt all three of its pages, every tile, for each mod that landed, shown or not. A page now keeps
its tiles (`ModTileKeeper`, mods.md). Desktop, installing one mod with 50 installed, worst frame: Browse showing
146-187 -> 24-25 ms, Installed 225-329 -> 27-36, menu closed 206-259 -> 17-18; opening the page 136-305 -> 39. The
Quest, old -> new: a mod installing with Browse showing 461-474 -> 19-41 ms, Installed 521-540 -> 44-52, menu closed
528-557 -> 30-36; opening the MODS tab 361-416 -> 68-99, the Installed page 460-469 -> 111-125
(not broken down further; it is the worst frame left in the tab).

**A system's page of 3D tiles, as it opens.** The first page a player opened read every mod object's scene for its plugs
(`ConnectorScan`), and each scene opened its plugs' own scenes again: with 64 mod objects 155 ms, 82 now that each file
is read once and the engine picks out the lines (`mod_tests` `scan/`; the answers for all 64 were compared, old and
new). **On a Quest the reading itself was the cost: 120 of that page's 141 ms of scripts**, because the engine opens a
mod's whole .zip again for every file read out of it, ~2 ms each on `/sdcard` and next to nothing on a PC. The scenes and
the scripts they name are read ahead on a worker now, once the packs are mounted (`ConnectorScan.read_ahead`; mods.md has
the rule that goes with it): the NES page 171-184 ms -> 41-61. A file read that looks free on a desktop is not on a headset.
 `stutter_probe --legs=tiles --scripts`, started with the engine's
`-d --ignore-error-breaks`, prints each page's opening frame by function. Worst frame on a quiet desktop: the first
page opened (NES) 74-90 ms -> 44-48; PS2, N64 and Wii U 28-38, about half of it scripts. An empty shader cache changes
none of these on a desktop. On a Quest the PS2 page did NOT get better, 36-42 ms -> 79-108, and N64 43-54 -> 42-143: the
render thread waits there for a pipeline's compile queued behind other work ("Freezes with the shader caches empty",
below; 38-46 for both pages with that engine fix).

**The menu itself, as it opens**: 67-80 ms -> 21-22 on the desktop (on the Quest 310-363 -> 42-43). It built the
list panel of all 44 dropdowns in one frame, each a quad with a SubViewport, an arc mesh and a list. One list is ever
open, so the dropdowns of a menu share ONE panel now (`DropdownPanel.shared_on`, spawn-menu.md "Dropdowns").

**Time these on a quiet PC.** Another Godot running (a suite, an export, another session's probe) put 100-1450 ms
frames in runs that had none, and they were hunted as RetroXR's for an evening. `tasklist | grep -i godot` first.

**Freezes with the shader caches empty: two causes in the ENGINE, both fixed (2026-12-23).** The first
time a headset draws a thing it compiles its shaders, and an engine move empties that cache on every headset, because the
cache's key carries the engine's hash. The compiles run on the worker pool; the freezes were other threads waiting for it.

- *The physics step.* `JoltJobSystem::Job::queue()` hands every job to `WorkerThreadPool` and the job lives until a worker
  runs it, though the stepping thread has done its work from the barrier long before. With all workers compiling, the
  finished jobs pile up to `cMaxPhysicsJobs` (2048) and `CreateJob` spins until a worker is free. The fix counts the tasks
  waiting and, from an eighth of the limit on, leaves a job to the barrier (engine commit `c601d0bcc2`).
- *The render thread* waits for the one pipeline a draw needs while that compile is still queued behind the others. Engine
  commit `46bdcc6a28` (the loading-screen deadlock's fix: the pump thread runs the queued task it waits for) shortens it.

`Tools/engine/ENGINE_COMMIT` names `c601d0bcc2` since 2026-12-23, so every build after that has both.

Quest 3, caches emptied before each run, worst frame in ms: shipped engine (one run) / the Jolt fix (two) / both (one):
N64 spawned 1518 / 208, 219 / 222; PS2 spawned 1069 / 86, 92 / 85; SNES spawned 2770 / 1118, 3059 / 135; the menu opening
403 / 414, 390 / 156; the NES page 844 / 235, 251 / 147; the PS2 page 3840 / 3592, 3731 / 967; the N64 page 999 / 56, 59 /
35. With both, one or two frames of about a second are still left in a first run, the render thread busy as a new pipeline
is made; which pipeline is not known.

**`shader_baker/enabled` does not help (measured 2026-12-24): leave it off.** The same app exported with it and with the 383
baked files taken out again, Quest 3, engine `c601d0bcc2`, caches emptied. Worst frame in ms, without (two runs) / with (one):
NES page 151, 153 / 154; PS2 page 1033, 987 / 958; N64 spawned 212, 222 / 208; PS2 spawned 88, 86 / 85; the menu opening 166,
169 / 177. The start is no shorter either (81-82 s to entering the room, all three). Two reasons:

- It covers 34 of the 230 shader files that run compiles. The other 196 are nearly all `SceneForwardMobileShaderRD`, most likely
  the materials made in code and in mod packs, which no export sees. The 34 were used: the baked app compiled none of them.
- It bakes SPIR-V only. The driver still builds each pipeline on the headset, and the one-second frame is that: its line
  reads "2 draw pipelines, 2 special pipelines" with the render thread busy for 954-983 ms, with the baker and without.
  A second one like it came during the NES console's spawns in four of six runs (both apps): the render thread busy for
  544-720 ms while the menu's pictures were being made. What it waited for is not known.

It costs 45 MB of app (676.5 -> 721.8 MB packed) and no export time worth naming. Traps for anyone who tries again: with
`--headless` it does nothing and says nothing (it needs a windowed editor with `--rendering-method mobile --rendering-driver
vulkan`); the editor must be the headset's engine commit, as the cache's key holds the engine's hash; and a WINDOWED editor on
the checkout rewrites `.import` files (roughness and normal map detection, 21 of them) and their textures.

One launch in seven of that test crashed on the render thread, 42 s after entering the room: `Adreno-GSL
<gsl_syncobj_base_get> bad refcount`, then a null pointer in `vkWaitForFences` < `RenderingDevice::_stall_for_frame`. It had
the baker on, but so had three launches that did not crash. Cause unknown.

**The pipeline cache is written once 3 MB of new pipelines have come together, or on a clean quit**
(`rendering/rendering_device/pipeline_cache/save_chunk_size_mb`): a headset app that is killed loses what it had not
written and compiles it again. The probe quits by itself at the end; do not `force-stop` a run you will compare.

**Godot's own script profiler answers "which function" with no editor**: run with `-d --ignore-error-breaks`, put
`EngineDebugger.profiler_enable(&"scripts", true)` and `false` round the code, and the `false` prints every function's
self time, total and calls, added up. Native time counts as the calling function's own. Hold the model's files first
(`SpawnAssets.acquire`), or a probe that frees each copy measures the file being read again.

### Mod objects and the arcade cabinet (2026-12-25)

Two causes the first pass had not reached, both paid on EVERY spawn:

- **A mod's object was read by a plain `load()` in the frame of its spawn and dropped with the last copy.** It is read
  ahead and kept now (`SpawnAssets.of_mod_object`), by the menu and by a room's restore; a tile's picture of one keeps nothing.
- **The cabinet's cash box is a mesh made in code**, so no cache knew it and its simplified hull was worked out again each
  time (75 ms on a desktop). All cabinets draw one tray, and a cover slot takes the exact hull of a mesh under
  `CoverSlots.PLAIN_VERTS`: simplifying six flat sheets cost 23-26 ms against 0.1-1.2 and fitted worse.
- The cabinet's coin entry unit was read from the package on every spawn too (6 MB of video memory). `SpawnAssets.of_system`
  names it and the token now. It did not move the worst frame.

Worst frame, `stutter_probe`, desktop with 57 mods (6.1 ms budget), first / repeat:

| | before | after |
|---|---:|---:|
| DualShock 2 (`xenu.ds2`) | 114 / 48 ms | 42 / 24 ms |
| NES dogbone pad | 91 / 30 | 49 / 27 |
| Arcade cabinet, repeat | 112 | 50-52 |

Quest 3, after (13.9 ms budget; debug build, four mod packs; no build without the fixes was measured, and the coin entry
line came later than these): first / repeat DualShock 2 82-113 / 59, dogbone 61 / 58, NES cartridge 28 / 29, NES 40 / 30,
N64 363 / 72, RETRO XR TV 74 / 51, ceramic lamp 29 / 29, arcade cabinet 224-226 / 86-101.

**The cabinet's FIRST spawn after an install froze a Quest for 3.0 s; it is one frame of 146-152 ms now** (empty shader and
pipeline caches; 144-162 with them filled, where it was 224). It was shaders, compiled where they stood because the main thread
asked for them the moment they were made: any call that reads something back from the renderer (`Node.duplicate()` on a mesh
does, through its instance parameters) first waits for whatever has just come in to be drawable, hidden things too.
- The cash box's steel is made in code (triplanar, normal mapped). `ArcadeCashBox.prepare` makes the tray and compiles its
  steel on a worker before the cabinet is built (`SpawnAssets.acquire_system`).
- **Compile a material as the ROOM draws it, not as it is written.** On the bake `PropLighting` has the steel unshaded before
  the first frame, so compiling the lit one ahead cost a worker 3-4 s and left 550 ms of the freeze where it was. `prepare`
  asks `PropLighting.converting()` and compiles the unshaded one.
- The panel's glow and its "1P" label are hidden as a cabinet comes in and were waited for all the same (84 and 117 ms):
  `ArcadePanelGlow.prepare`. The engine makes a label's material itself, so one set alike is kept: materials alike share a
  shader for as long as one of them is there. `spawn_assets_tests` `ahead/` holds both stand-ins to what is really drawn.
- Compiles queue behind each other, so a wait is as long as the queue: the material named by a stopwatch is the one asked
  for, not always the one being compiled. The files in `user://shader_cache` carry the time each was finished.

- **A mesh made in code on a worker is not in the renderer when its maker returns**: its calls stand in the renderer's queue.
  Asked about in the same job it is "Parameter mesh is null" and nothing is compiled, silently but for that line.
  `ShaderAhead.compile` makes on one job, waits for a call queued behind the mesh's own, and compiles on a second: use it.

After an install the cabinet comes about 4.6 s after the press instead of 6.4, the picture moving meanwhile (0.27 s once the
caches are filled).

**The first thing AIMED at after an install cost 269 ms; it is 36 now** (Quest 3, 2026-12-25, a cabinet; one run each). All
outlines share a few shaders, compiled as the first overlay was made, once for each vertex layout: 20 pipelines in that frame.
There are only two layouts (attributes compressed or not: the engine adds tangents wherever there are normals), so
`OutlineShaders` compiles them for two quads once the room is up, asked by the first outline made. After an install that takes
11 s in the background (0.3 s later), and something aimed at sooner still waits. `restore_speed_tests` `outline/ahead`;
`stutter_probe` now says the pipelines of a whole stretch, since one made in a frame that was not late was in no line.

**A Quest froze for 1.3-3.0 s two or three times in the first seconds of the room after an install; the longest frame there is
66 ms now** (Quest 3, 2026-12-25, one run each; 28 ms once the caches are filled, where nothing froze before either). It was
`ModelWarmer`'s own warm-up: once the room is up it DREW each shell, and each handheld's screen as it looks switched on, in a
small viewport, and a draw waits for its shaders. The Game Boy Advance's two screen looks (`picture`, `picture_lit`) held it 1.3
and 2.6 s. That viewport is one-eyed and has no MSAA, so part of what was waited for was of no use to the room. Nothing is
drawn now: `ShaderAhead.looks_of` lists what a model wears and `ShaderAhead.compile` has a worker make it, the way the room draws
(6.7 s in the background after an install, 0.2 s later). The shells wear nothing their GLB's load had not compiled (18 ms).
A screen's material is a COPY that is kept: a `StandardMaterial3D`'s shader goes with the last material that has it.
`stutter_probe` measures from the moment the room opens ("room, as it opens"; it used to sit those seconds out), and its `power`
leg lights a Game Boy Advance's screen: 11 ms on the PC with an empty cache, 823 with the warm-up's screens left out.
What is left of a cabinet spawned again (~86 ms) is spread over ~600 nodes entering the tree, the largest single piece 14 ms.

## The autosave's room picture (Quest 3, 2026-12-23)

Every periodic autosave that found a change also drew the slot's card picture (`SceneThumbnail`): the whole room again,
in a mono 4x MSAA viewport, then `get_image()`. A mono view needs a second set of pipelines for every material in the
room, so the first picture after each launch was the worst: ~1.1 s from start to finish with a frame of 70-86 ms in it.
Later ones waited ~5 ms on the main thread for the pixels. Now the autosave writes the slot and draws nothing; the
SCENE tab takes the picture when its cards come up and the slot is newer than it (`SpawnMenuController.stale_room_picture`),
read back through `AsyncTextureRead`. Furnished bedroom, eye 1.4x, MSAA 2x, levels held, three launches, 24 saves each way:

| | before | after |
|---|---:|---:|
| late frames a save (VrApi `Stale`) | 3.2 | 1.2 |
| worst frame, first save of a launch | 82, 86 ms | 14.8, 15.7 ms |
| frames over 20.8 ms, all saves | 8 | 0 |

- The first picture of a launch still costs that 68-86 ms frame; it falls on the SCENE tab opening now.
- **What is left** is ~7.5 ms of main thread a save: the snapshot ~5, the JSON ~1.8, the digest 0.2. The PNG's
  180 ms on a worker costs no frames.
- `Stale` is counted by the second and the first try of any probe phase carried ~4 of its own: compare with a
  phase that does nothing.

## Screens on layers of their own (Quest 3, 2026-12-24)

A picture drawn as part of the room is sampled twice, into the eye image and again by the headset, which is why the eye
buffer stood at 1.75x: a GBA across the room was unreadable below it. `ScreenLayer` gives each screen that is on a
headset layer (`OpenXRCompositionLayerQuad`), sampled once, at **Graphics > Screen Eye Buffer** (2x, Off to
250%), and the room's own default on a Quest 3 / 3S is 1.25x now. A headset with a saved Eye Buffer keeps it.

- **The layer lies BEHIND the room** (`sort_order` < 0) and shows through a hole drawn on the glass
  (`screen_layer_hole.gdshader`), so hands, lasers, menus and cabinets in front cover it as before. Its picture is the
  glass itself in a `SubViewport` of the same world, through an off-center camera at the player's head: the screen's
  material, corners, sheen and the room's light on it are untouched, and its owner goes on painting the same mesh.
- **A new screen** calls `ScreenLayer.offer_wearing(mesh, near_m, mats)`: it is on a layer while the mesh wears one of
  the materials `mats` returns (its picture, never its dark or attract-off glass). `near_m` is how close it is held,
  where the picture's sizes are counted from (below). So far: every TV, every handheld's screens, an arcade cabinet's monitor, its two side monitors
  and the rifle's eyepiece, the Wii U GamePad, the VMU, the PocketStation.
  A fourth argument says what is on the glass (a stamp; null = never still) and the layer is drawn again only when that changes, the head
  moves or 0.1 s has passed: the TVs, and a cabinet's monitors (2026-12-31).
- **A glass may face any way in its own mesh** (`ScreenLayer.front`, its box's thinnest side): the PocketStation's is a
  `PlaneMesh`, facing +Y, and was measured 21 x 0 mm until this was asked. All 18 others face +Z.
- **And it may LEAN in its own mesh, so ask `ScreenLayer.glass_of`, never `front(get_aabb())`** (2026-12-30). A cabinet
  built from a model (TMNT, Turtles in Time, Aero City, Blast City, New Net City, NAOMI Universal, Atomiswave) keeps the
  tube's lean in the `Screen` mesh's vertices, 19 to 42 degrees, with no turn on the node. Its box is then nearly as deep as it is
  tall, and the layer was laid upright along that box through a leaning hole: reported as a picture that sticks out of
  the cabinet from the side and hurts to look at from the front. The front is now the triangles' own (area-weighted),
  worked out once a mesh and kept on it. A desktop never shows this fault, since its screens are drawn in the room.
  `screen_layer_tests` `lean/`; seen on a headset: OWED.
- **Focus mode's floating screen stays in the room**: at its size the two were as sharp as each other, with a 320 x 240
  and a 1440 x 1080 picture, in the middle and at the ends, and a layer cost 0.7-2.0 ms.
- **It stays in the room** with a picture that differs per eye (Virtual Boy, a 3DS's top screen in 3D), off a headset,
  without RetroXR's engine, or past `most` (4): the ones that look largest win.
- **Anything that ADDS light over a screen must leave the alpha alone**: `render_mode blend_premul_alpha` with `ALPHA = 0.0`,
  never `blend_add`, which adds to the alpha as well. There the hole is solid again and covers the layer with black: the
  Chicago snow drawn in front of a TV was black streaks (2026-12-25; the sun's dust, the city's lights, a clear cartridge's
  gloss and the arcade panel's glow had it too). The same picture otherwise, within 2 of 255 in both renderers
  (`screen_layer_tests` `added/`). A clear cartridge's TINT multiplies, and cannot tint a screen on a layer behind it.
- **A layer is drawn again only when it has to be** (`_must_draw`, 2026-12-31); between, the headset shows the last one. Never
  for a glass no eye has in view (`in_view`), and for an owner that passes `offer` a `stamp` only when that answers something
  new, the eye has moved by 1% of its distance, or 100 ms are up (the room's light on it). `stamp` answers null for a glass
  that moves by itself (snow, a tape's noise, the OSD): every frame. TVs pass one (`TVDisplay.glass_stamp`, from the source's
  `get_picture_count`) and a cabinet's screen (`_glass_stamp`), the rest do not yet. A 30-picture film is then drawn 33.6
  times a second and not 72.
  - **The count must be of the picture SHOWN** (`VlcPlayer.get_shown_count`, never `get_frame_count`, which is up when the
    decoder delivers one): on a Quest the texture follows a frame or two later, and a cabinet drew each picture twice.
  - Use `UPDATE_ALWAYS` for the frame and `UPDATE_DISABLED` after, never `UPDATE_ONCE`: the engine makes the headset a new
    set of images for that each time.
  - The phosphor runs once a picture too, its trail the mean over the frames the picture is up (`TVDisplay.trail_over`).
  - `ScreenLayer.redraw_all` is the old way, for comparing (`tv_video_probe --legs=now,every,behind`).
- Smaller sizes of the picture (`COPIES`, four; three until 2026-12-25) keep it from shimmering at a distance: 5.9 -> 3.5-4.2
  shades a pixel for a GBA at 1.5 m as the head moves, 7.7-9.2 in the room at 1.75x.
- **How large the picture is** (2026-12-25): 2 to 2.8 of its pixels to each of the panel's that the screen covers, with Screen
  Eye Buffer at 200%. Measured on a Quest 3 with a 240 x 160 picture of fine text, how much of the finest detail is left
  (1 = all a panel of those pixels can show), three captures each a part of a pixel apart:

| layer pixels to a panel pixel | 1.25 | 1.5 | 2 | 2.5 | 3.2 | 5 |
|---|---:|---:|---:|---:|---:|---:|
| 0.22 m | 0.56 | 0.66 | 0.83 | 0.87 | 0.89 | - |
| 0.32 m | - | 0.61 | 0.82 | 0.93 | 0.99 | - |
| 0.50 m | 0.53 | - | 0.81 | 0.94 | 0.97 | 0.73 |

  More than that loses detail again, as the headset goes over to a smaller copy; from 3.2 it shimmers half as much again. So
  the layer is made again as the player comes nearer or goes away: `steps_for`, 1.4x a step counted from `near_m`, always for
  1.25x (`SPARE`) nearer than they are, and back only 15% past the edge. The old one stands until the new one has been drawn, and
  no frame is longer for it (38 of them: 19.8 ms at worst, 19.9 for the same movement with none).
  - **A cabinet's game being played keeps ONE size** (`Offer.played`, `PLAYED_STEPS`, 2027-01-01): made for 36 cm, for as long as the
    player is within 1.5 m (1.9 to leave), and it ranks before all that is only on show. At 200% that is 1.5 to 3.1 pixels to each of the
    panel's from 0.5 to 1 m. A player's log had some fifty layers made again in one 80 s game, his and his neighbors'. Leaning 0.3 to 1.1 m
    and back for 10 s on a Quest 3 (`attract_room_probe --n=8 --legs=0 --lean`): 4 made again and 7 late frames before, none and none after.
    A layer's hole counts as no part of the cabinet (`META_HOLE`), or each new layer had its insides asked anew, half a second of a worker,
    and the hole itself hidden with them (arcade.md, "The insides of a shut cabinet").
    Handhelds and televisions still follow the player.
  - Nearer stops at 1536 pixels (`NEARER_SIDE`): a television from 45 cm cost 3 ms at 2048.
  - Farther stops where the screen's shader would begin to skip pixels of the picture (`REACH`, `least_of`): a television's
    takes the mean of four a side, so a 1080p video's layer is 480 wide and a DVD's 180; a handheld's three. A material with
    no `source_tex` never gets smaller than at `near_m`. It was half the picture, which left a 1080p video at 784 from any
    distance. On a PC, 60 televisions at once: 784 wide 1.56 ms, 480 wide 0.87, and closer to the exact mean (error 4.8 of 255
    against 15.1). A shader that read ten a side, for the 200 a television 6 m off needs, was more exact still and cost
    1.7-4.5 ms: the reads cost more than the pixels saved. Not run on a headset.
  - An eye's size comes from `get_recommended_target_size()` (`full_size`), never `get_render_target_size()`: the engine keeps
    the larger eye picture when Eye Buffer is lowered, and 200% to 125% made every layer 1.6x what was asked for.
  - A machine's Debug tab says it: "Screen layer  472 x 304 (200% at 20 cm)" (`SystemDebugReport.screen_rows`), the TVs' too.
  - It was one size for each kind of screen, a handheld's for 45 cm: 208 x 136 for a GBA, fewer than the game's 240 x 160, so
    held to the face it was blurrier than the room at 200% (Golden Sun, the player's own report).
- **Its filter is Meta's supersampling at its best** (`XR_FB_composition_layer_settings/manual/supersampling_mode` 2), not the
  sharpening the room has. The same picture, five captures each. Shimmer: how far a pixel moves between them, of 255:

| | 0.3 m detail | shimmer | 0.6 m detail | shimmer | 1.2 m detail | shimmer |
|---|---:|---:|---:|---:|---:|---:|
| the room at 200% | 0.83 | 8.9 | 0.77 | 15.7 | - | - |
| layer, 208 x 136, no filter (before) | 0.35 | 1.3 | 0.61 | 2.4 | 0.69 | 2.5 |
| ~475 x 310, no filter | 0.54 | - | - | - | 0.69 | 2.5 |
| ~475 x 310, sharpened | 0.77 | 4.0 | 0.84 | 6.3 | 0.87 | 9.5 |
| **~475 x 310, supersampling** | **0.85** | **4.0** | **0.72** | **4.1** | **0.87** | **3.5** |

  A 475 x 310 layer costs 0.2-0.3 ms of App time more than a 208 x 136 one, the filter nothing that shows in TimeWarp. The error against the best possible picture is lower than the room's at each (17 against 28 and 40 of 255).

GPU ms a frame, App + TimeWarp of VrApi, MSAA 2x, High foveation, a TV and a GBA on:

| room | room 1.75x, no layers | room 1.25x, screens 2x | room 1.25x, no layers |
|---|---:|---:|---:|
| Chicago | 10.74 | 8.39 | 7.53 |
| bedroom | 10.91 | 7.50 | 7.76 |
| arcade | 14.71 (66 fps) | 12.23 (73 fps) | 11.69 |

- The size hardly matters to the cost: in the arcade Off 11.66, 100% 11.85, 150% 11.91, 200% 12.17, 250% 12.32.
- **A cabinet's layer costs ~0.6 ms in the arcade, 1.05 in Chicago** (956 x 696, the CRT shader). Six more cabinets round
  the player in the arcade: 58 fps with no layers, 56 with one, 54 with two, 50 with four, 47 with six. What it buys is
  largest AWAY from the middle of the view, where foveation smears a cabinet beside the player's and a layer is spared
  it. The GamePad, VMU and PocketStation cost 0.1-0.15 ms each.
- **The menu is NOT on a layer**: one was built, and cost ~2.5 ms. What it needed was letters made at the size they are
  drawn at (`MenuStyle.fine_text`, `SubViewport.oversampling_override`): 7.56 ms in Chicago against 10.04 with the layer
  and 11.02 before, the text in the middle about as clear. Toward the view's edges it is rougher, from the foveation.
- OWED: a real game core and a real video on a layer (the runs used test pictures), a player's own hands and laser on
  one, a three-monitor cabinet and the rifle's eyepiece on a headset, the detailed handhelds' lids and lenses, a Quest 2.

**The rooms' color curve in half precision** (`Shaders/starlight/tonemap.gdshaderinc`, same day): -0.31 ms a frame in
Chicago, -0.16 in the Starlight, at 1.25x; the bedroom does not use it. At most 0.64 of a 1/255 step from the old one in
sixteen-bit arithmetic, 0.21 in the darks; two pairs of headset photos differ by a median of 0.13-0.20 of a step. A
shorter last step (a polynomial for the sRGB decode) saved ~0.1 ms more and moved the darks by half a step: not taken.
It pays only with the engine's `respv-inlined-decorations`; without it the same code cost +1.18 ms.

## The loading screen while the game is stuck (Quest 3, 2026-12-24)

A restore holds the main thread or the render thread for up to seconds at a time, and nothing the game draws moves while
either is held. Chicago under the card ran at 1 / 10 / 51 / 47 / 62 / 20 / 58 fps, second by second. Spreading the work
thinner is one job per thing that is slow; the card needs none of it to be done.

- **The card is on a headset layer of its own, drawn by a thread of its own** (`LoadingCardLayer`): an
  `OpenXRCompositionLayerQuad` with an ANDROID SURFACE, painted with `android.graphics` through `JavaClassWrapper`
  (`LoadingCardCanvas`). The headset puts the last picture into every frame it shows, whatever the game does. Measured
  with a test app on a Quest 3: through 3 s of a held main thread, 3 s of a held render thread and ten stalls of 0.4 s, a
  new picture every 20-34 ms, while the app itself drew 0, 1 and 10 frames.
- **`LoadingCardArt` draws it, and `LoadingPanel`'s own nodes say where everything stands** (`layout_of`): move a label in
  `loading_panel.tscn` and both cards have it moved. `DevTools/room/loading_card_probe` (windowed) photographs the two
  side by side; they differ by a mean of 1.6 of 255, the robot's frame and the sheen's place.
- The card in the room stands in until the first picture is up, and for good where there is no layer (off a headset, no
  surface in 300 frames, a surface that stops taking pictures). A FAILED load is shown in the room: a layer has no depth
  and covers the menu the player needs then.
- **What the card says is handed over with every change, not once a frame**: the main thread may be held from the next
  line on. One layer serves the rig's panel and the overlay's, so a room change goes from one to the other without a blink.
- **The card is placed, and stands still.** It used to swim after the head, and stopped dead with every held frame. It is
  placed again after the head has been 40 degrees from it for 0.35 s, on a recenter, and when tracking first comes.
- Java from a script: methods are matched by the NUMBER of arguments and a number fits int, long and float alike, so use
  the ones with a single form (`setARGB`, not `setColor`); Godot's own method of a name wins (`Rect.set` is never
  reached); the engine's fallback font is a woff2, which Android does not read.
- `vrsprobe.cfg` `"no_loading_card_layer": true` is the control arm. Logs: `[LoadingCard]` (up after how long, alpha or
  not, the longest wait for a picture).
- OWED: `LoadingCardCanvas` itself on a headset (the test app drew plain shapes, opaque): its alpha, colors and fonts, and
  how the card feels to a person turning their head through a stall.

**The room's props are lit before the card comes down** (`RuntimePropVolume`). From the bedroom to Chicago the volume
took 7903 ms once, 253 ms another time. It was an ordinary job in the worker pool, and a Quest (four threads) gives those
ONE thread, first come first served, so most of that was probably a wait; nothing in the log said so. The card came down on six seconds of 9-25 fps. The state being shown is a
high-priority job now, one being built ahead no longer holds it up, and a card that is up stays (owner `prop_light`)
until what is on the props was built from the lights as they stand after the restore; 10 s at the most. OWED: a room switch on a headset with this in.

**A background job that waits or runs over half a second is logged by name**, with what was ahead of it, as in
`[BackgroundTask] slow: 'RuntimePropVolume' (low priority) waited 7650 ms, ran 250 ms; 3 job(s) were ahead of it: ...`.
Every pool job goes through `BackgroundTask` for that (`start`, or `add` where the caller waits on the id), with a name.
`[ModelWarmer] slow:` says it of a threaded load, which takes the same thread. What the 7.9 s were is still to be read there.

## Ambient occlusion under a lamp's own light (desktop, 2026-12-25)

SSAO is a desktop GPU's alone. Left alone it darkens AMBIENT light only, next to nothing in a room lit by its lamps: its
cost bought about 1 of 255 on average in the bedroom. `QualityManager.configure_environment` sets `ssao_light_affect`
0.5 (`AO_LIGHT_AFFECT`), so it falls under the lamps too; the engine reads that only with `ssao_ao_channel_affect`
above 0. At High the furnished 90s bedroom is 1.8 to 2.5 of 255 darker for it on average, 12 to 14 in the corners and
under the furniture. No extra pass, so no cost was looked for. The Chicago High-Rise changes by 0.3: its walls, floor and
ceiling are unshaded over a baked light, which no SSAO reaches, and only what stands in it is darker.

## FXAA tears the picture on a Quest, so it is not offered there (Quest 3, 2026-12-25)

Edge Smoothing on FXAA showed, now and then with the head moving fast, a diagonal seam with the last picture behind it.
That is a screen tear, and the runtime counts them: `Tear=` in logcat's once-a-second `VrApi` line. One played session, 611 s:
601 tears in the 189 s from when FXAA was switched on (3.2 a second, 28 in the worst; 68 of those seconds had one), 18 in the other 422 s
(0.04). The log has the switch ON (the "subsampled images ... forced it to be disabled" warning) and not OFF: that end is where the tears
stop. The GPU was 79% busy with it and 75% without, so it is not an overload. A capture of a Quest 3 comes out turned by
about 20 degrees, so the panels seem to stand at a slant, which would make a straight tear a diagonal one.

FXAA cannot be the tonemap subpass, so it is a pass of its own: one full-screen triangle over the eye image, which it
also loads first. The guess, NOT tested, is that the compositor cannot get in while that one draw runs and misses its
scan-out. `QualityManager.supports_post_aa()` is false on Android: the row is not on the page and a saved choice stays off
(`quality_tests` `page/`, `effective/`). Anything else with a full-screen pass of its own there (glow) was not looked at:
read `Tear=` before offering it.

## How busy each CPU core is, in the overlay (2026-12-25)

OPTIONS > Debug, FRAME section, "cpu cores %": every core in order, a mean over the 2 s between reads,
colored by the busiest (`CpuCoreLoad`, `cpu_core_load_tests`). It is the whole machine, not RetroXR alone,
and a thread that moves between cores is spread over them, so a full main thread can read as two half-busy cores.

- **A Quest refuses an app `/proc/stat`** (SELinux) and allows `/sys/devices/system/cpu/cpuN/cpuidle/state*/time`,
  the microseconds each core has slept. Measured from adb on a Quest 3 against `/proc/stat`: within about 4 points
  on all six cores, and 100% on both for a core kept busy. Read through `run-as`; the row in the running app is OWED.
- Desktop Linux reads `/proc/stat`. Windows and macOS have neither, so the row is not built there.
- The counters pass 32 bits within the hour: never a `Vector2i`.

## Qualcomm's best practices, checked: half precision, transient buffers, the format list (Quest 3, 2026-12-28)

Three things from Qualcomm's Adreno "Mobile Best Practices" page. Debug export, the bedroom at night, foveation on,
2x MSAA, `gpuLevel`/`cpuLevel` 4, on the cable (which can raise the clock ceilings).

**Half precision in the prop shader pays nothing.** 38 `mediump` qualifiers on its colors, light and masks (positions,
directions and UVs stay full: a 16-bit direction is off by up to 152/255 on shiny metal). The driver does use them,
and it is no cheaper (`ovrgpuprofiler -p`, the fragment stage; Clocks are one 6 m wall wearing it, two readings each):

| | instructions | 32-bit ALU | 16-bit ALU | Clocks |
|---|---:|---:|---:|---:|
| full | 859 | 399 | 10 | 1,129,808 / 1,132,660 |
| half | 870 | 331 | 82 | 1,125,462 / 1,138,281 |

GPU ms with that wall in view: 4.93 full, 5.00 half (6 runs of 100 frames each). The TV glow gave the same answer the
same day (5.33 full, 5.37 half, one screen). The wall shaders were NOT tested: the probe found none of the ones it knew
to change on a headset, where the bedroom's walls wear `bedroom_lightmap.gdshader`.

**The eye pass's buffers: ~293 MB of graphics memory for nothing (fixed in engine `82e1cd91a8`).** Drawing
straight into the headset's image with foveation, Godot still allocated a plain color, depth and MSAA depth buffer that
the pass never reads; and the ones it does draw into were `TRANSIENT` (tile memory only) in name alone, because
`texture_create` overwrote `VMA_MEMORY_USAGE_GPU_LAZILY_ALLOCATED` with `AUTO_PREFER_DEVICE`. The patch makes the first
three only when something asks for them, gives the pass a transient depth buffer, and keeps the lazy usage. Two boots
each, same APK with the library swapped, same room:

| | Graphics | Total PSS | GPU ms, room | GPU ms, wall |
|---|---:|---:|---:|---:|
| engine `c33ae5853a` | 804 / 804 MB | 3,209 / 3,216 MB | 4.58 / 4.60 | 3.88 / 3.89 |
| + the patch | 511 / 511 MB | 2,943 / 2,934 MB | 4.60 / 4.59 | 3.89 / 3.90 |

Both transient buffers (71.5 MB each) land in memory type 8, lazily allocated, with 0 MB committed when made. A
headset screenshot of the room looks the same on both.

**Every way the eye pass can draw, before it shipped** (one boot each engine, the furnished bedroom, a picture of every
case): 2x / off / 4x MSAA, foveation on and off, glow on and off, a `SubViewport` on a card, the eye buffer resized, a
material reading the screen and one reading depth. All 21 pictures match and the logs have the same errors. Graphics MB:

| | old | new |
|---|---:|---:|
| 2x, foveation (what ships) | 803 | 510 |
| 4x, foveation | 1,049 | 538 |
| no MSAA, foveation | 631 | 523 |
| 2x, no foveation | 755 | 538 |
| 2x, foveation, glow | 878 | 845 |
| 2x, foveation, a material that reads the screen / depth | 899 / 937 | 866 / 941 |

So **one material with `hint_screen_texture` or `hint_depth_texture` in view costs a Quest most of the saving**, and
3x the GPU time (4.6 -> 13.5 ms for a 60 cm card): the pass can no longer draw straight into the headset's image.
Glow's time is noisy (6.2 to 8.7 ms within a boot): medians of three boots each 6.62 / 6.55 / 6.42 old, 6.95 / 6.57 / 6.70 new,
so at most ~0.2 ms, and glow is off by default on a Quest.
A release build gives the same (4.53 / 4.57 ms), and on a desktop 240 pictures of a test scene (Mobile and Forward+)
match to 2 levels in 255.

**The other memory for nothing was shaders** (fixed in engine `e43179c43c`, 2026-12-29): nine in ten of the ubershaders made
ahead of time were for a pass that never draws, ~170 MB of PSS in an empty room and 240-375 MB in the furnished bedroom.
The numbers are in engine-patches.md, "Only for the passes that really draw".

**And ~1.26 GB of a Quest's memory was shaders and scripts kept unpacked for nothing** (fixed in engine `9ef82cdc83`, the same day): every
loaded shader's parsed code and every script's syntax tree. PSS 2,773 -> 1,512 MB in the furnished bedroom, a launch 2.5 s shorter, frame
times the same. The numbers are in engine-patches.md, "Kept for as long as the game ran, and read by nothing".

**`XR_KHR_vulkan_swapchain_format_list` is not offered** by the Quest 3's runtime (101 extensions enumerated, it is not
among them), so there is nothing to turn on.
