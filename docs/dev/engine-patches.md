# The patched Quest engine

Moved verbatim out of `CLAUDE.md` on 2026-09-18; `CLAUDE.md` keeps the summary and links here.

### Godot 4.8 (2026-12-04): the engine every build ships now

The project moved to 4.8 on 2026-12-04. The engine is upstream 4.8-stable (`6b1d9928da`, merged 2026-12-11; RC 3,
`3977c58c20`, and RC 2, `5ba7e0ac41`, before it; each merged into the branch, not rebased, so every `ENGINE_COMMIT` an older RetroXR names stays reachable) plus the 63 commits in `docs/patches/godot-4.8/series`, on
branch `retroxr-4.8` of RetroXR/godot; `Tools/engine/ENGINE_COMMIT` pins its head (`9ef82cdc83`, the 63rd patch on the 4.8-stable merge `a76bd8e473`; `1ff9cf4aac` and its revert `8f40a583c7` before it come to nothing). Everything
below about the 4.7.2 patches still describes what each one does; how the 4.8 set differs:

- **Carried over unchanged** (12): the discardable scene buffers and their subsampled twins, every clear
  attachment, the pipeline-cache size, the shader group saved from its last variant, the RD handed back at
  `finish()`, `tick()`/`pre_draw()` queued to the render thread, the pool releasing callables before the
  languages finish, the inline shader compile on a pool thread, the pump thread, opaque near first, the
  shadow atlas, and the GDScript null native call.
- **Adapted** (4): **VRS** keeps upstream's every-frame refresh for an XR map (upstream `e27f952ac4`) and
  re-arms only `VRS_TEXTURE`, RetroXR's "Godot" foveation (Meta's map is the runtime's own and never copied;
  the game has used only Meta's since 2026-12-05, so the patch no longer has a caller in RetroXR);
  **the direct render target** moved its shader flag to a free bit and clears in linear, as 4.8 converts the
  clear color earlier; **the sky pass** follows it; **the shader cache save** merged with 4.8's parallel
  cache loading.
- **New** (8): `shader-cache-load-inline-on-pool-thread` (4.8 loads shader caches as pool tasks, which would
  bring the boot deadlock back); the two **quit hangs** found on 4.8 and present in 4.7.2 too
  (`worker-pool-languages-exit`: a render-thread pipeline compile posted while the script languages exit;
  `resource-loader-abandoned-load`: a dangling "current load" after a load abandoned at cleanup), 40/40
  clean quits after 3 hangs in ~25; **64 MiB VMA blocks** (`vma-64mib-blocks`, Android `Graphics`
  1,374 -> ~1,020 MB on a Quest 3); **the XR viewport's own color buffer freed** while the swapchain image
  overrides it (`xr-viewport-color-release`, two 2940x3080 layers, -70 to -140 MB); and
  `etcpak-android-default`, which replaces `etc2-encoder-android` with upstream's own
  `etcpak_export_templates` option, defaulted on for Android (`performance.md`, "The three engine changes");
  and `worker-pool-pre-exit-wake`, a THIRD quit hang: `_switch_runlevel()` wakes each worker once, so one
  that woke while a task was still queued did not count itself idle and, the task taken by another, slept
  uncounted for ever (`exit_languages_threads()` waiting with both queues empty, 6 of 20 counted, read in
  cdb). The thread that counts itself with the queues empty now wakes every uncounted one. Texture
  streaming made it common (`seat_tests` hung 1 run in ~6 at six at a time); 72/72 clean quits after.
  And `staging-block-rows` (2026-12-05, the 24th): `_texture_initialize` reserved `pitch * height` of upload
  staging for a block-compressed level, `block_h` times its data (four times for BC7 / ETC2 RGBA8 / ASTC 4x4;
  upstream has the same line), so a 2048 x 2048 texture's transfer worker kept a 32 MiB staging buffer where
  8 MiB holds it. On a desk with Windows' free page lists empty that was one or two frames of 85-125 ms as a
  menu page filled (`performance.md`, "Hitches as a game list opens with Live 3D tiles"); on any platform it
  is host memory held for nothing. Measured on the desktop only.
- **Dropped**, upstream has them: the four backported fixes, `safe-numeric-constexpr`, the Perfetto script
  tracer.
  And `xr-swapchain-size-sync` (2026-12-07, the 25th): upstream `e27f952ac4` keeps the main swapchain when the
  recommended size shrinks, and `OpenXRAPI::process()` mirrors that by only GROWING the main thread's copy of its size
  (`main_swapchain_size`, what `get_render_target_size()` answers off the render thread). But `pre_draw_viewport()`
  also remakes the swapchain when subsampled images switch on or off, at the recommended size of the moment, which can
  be SMALLER: an eye buffer below 1x (RetroXR's Eye Buffer 85%) applied as Meta foveation starts. The main thread went
  on sizing the XR viewport at the old size and `draw_viewports()` skipped every frame for good (`XR viewport has not
  been resized to the XR render target size yet`, 2,527 times in a player's log): a black headset at 72 fps with the
  game running behind it, from v0.17.0 (the move to 4.8). 4.7.2 remade the swapchain whenever the size changed and both
  threads used the recommended size, so they never parted. `create_main_swapchains()` now records the size it made under
  a mutex and `process()` adopts a newly made size before its grow check. A player stuck on it gets in once with
  `vrsprobe.cfg` `{"boot_eye_buffer": 1.0}` in the data folder (read once, deleted) and sets Eye Buffer to 100%.
  And `direct-msaa-format` (2026-12-22, the 31st): a Quest's view blinked black, up to every other frame and at a
  steady 72 fps by `VrApi`'s count. `direct-render-target` resolved the scene's RGB10A2 MSAA buffer into the headset's
  RGBA8 sRGB image, and Vulkan requires a resolve to have its source's format
  (`VUID-VkSubpassDescription2-externalFormatResolve-09339`). The pass now draws into an MSAA buffer in the target's
  own format, and the scene's is made only when a pass asks for it. It took direct drawing, foveation AND MSAA
  together, whole sets of eye images at a time; why foveation matters is not known. Quest 3, filmed: 13 of 15 image
  sets black without it, 0 of 60 with (2x and 4x MSAA, plain and subsampled images; `bedroom-probe.md`, "What came of
  it"), and a player saw none. Found with the Khronos validation layer in a test APK: its messages come through
  `_debug_report_callback`, so grep a log for `VUID-`. `extension-image-view-usage` (the 30th) is the other error the
  layer reported, and not the cause: a view of an OpenXR image in another format was given a usage of zero, because
  the engine records none for an image it did not make.
  And `pump-runs-awaited-task` (2026-12-23, the 32nd): a player's Quest 3 stayed on the loading screen for good. The
  render thread is the worker pool's pump task and took no queued task while it waited, so the canvas pipeline's compile
  it waited for needed another worker. The other three were inside loads waiting for each other and for the main thread,
  itself waiting for the render thread. It now runs the one task it waits for, and still no other. The hang was read from
  the player's log and never seen here; the engine test `[WorkerThreadPool]` reproduces it and fails without the patch.
  And `jolt-jobs-waiting` (2026-12-23, the 33rd): a physics step froze up to 2.8 s while every worker compiled shaders,
  its finished jobs piling up to `cMaxPhysicsJobs`. From an eighth of that on, new jobs are left to the stepping thread
  (`performance.md`, "Freezes with the shader caches empty"). Both on a Quest 3 with the caches emptied: a full bedroom
  loaded at MSAA off, 2x and 4x (debug template) and once with the release template, then once more with warm caches.
  And `texture-streaming-cpu-estimate` (2026-12-23, the 34th): `rendering/textures/streaming/estimate_on_cpu`, off by
  default and ON in RetroXR's `project.godot`, Forward Mobile only. Streaming learned the level to load from a storage
  buffer every fragment of a streamed material wrote to; now `MeshStorage` measures each surface's UV density once, as
  it is added, and the renderer works the level out from that, the instance's scale and its distance. Multimeshes,
  triplanar materials and a shader that writes `UV` in a way it cannot follow (`SceneShaderForwardMobile`) still
  report from the shader. Numbers and what was looked at: `performance.md`, "What streaming's feedback costs".
  And seven on 2026-12-24 (the 35th to the 41st), all for the headset's view:
  - `direct-dither-encoded-steps` and `direct-dither-half-precision`: drawing straight into the sRGB target, the scene
    shader dithered in LINEAR light, where half of 1/255 near black is six 8-bit steps: grain in dark areas, black not
    black, and every additive layer lifting what was behind it. The dither is now about one step of the encoded color
    everywhere (rms against a float render: 2.95 -> 0.49 steps in the bedroom), at 0.08 ms on a Quest 3.
  - `precompile-override-target-format`: pipelines made ahead of time assumed the renderer's own targets, whose usage
    flags are in the framebuffer format, so every one made for the headset's swapchain missed and was compiled again as
    its surface was first drawn (12 of 12 new materials -> 0 at draw time).
  - `xr-acquire-before-frame-begin`: waiting for the next eye image inside the frame counted as time the frame took, so
    the runtime started frames earlier, which made the next wait longer. A session late once, after a room's load, stayed
    two frames behind for good: predicted latency (`Prd` in VrApi) ~70 -> 37 ms in Chicago and the bedroom, no change in
    the arcade. OWED: one load in the runs with it stalled ~1.4-2.5 s once, most likely the shader caches after an
    install, not proven.
  - `respv-inlined-decorations`: re-spirv left stray words behind when it inlined a function with `RelaxedPrecision`
    results, so a half precision function in a shader made it SLOWER (+1.18 ms; -0.55 with the patch).
  - `xr-swapchain-shrink-foveation`: a smaller eye buffer was drawn into a part of the swapchain, for which the runtime's
    density map gives nothing, so turning the size down switched foveation off and cost more than it saved.
  - `xr-layer-mipmaps-world-scale`: `OpenXRCompositionLayer.mipmap_count`, smaller copies of a layer's picture made in
    linear light as its viewport is drawn (Vulkan only), and a layer placed and sized by the world scale. `ScreenLayer`
    looks for that property and leaves every screen in the room without it (performance.md, "Screens on layers of their own").
  And `mesh-prepare-materials` (2026-12-24, the 42nd): `RenderingServer.mesh_prepare_materials(mesh, materials)` compiles
  a mesh's pipelines for the materials an instance wears over it, and waits, on the thread that calls it. Loading a mesh
  did that for its own materials only, so an override's was compiled as it was first drawn: a freeze of 0.9-1.0 s per lit
  material on a Quest with an empty pipeline cache. Call it on a worker. The menu's 3D tiles use it
  (`MenuThumbBaker.prepare_shaders`; performance.md, "The freeze of ~1 s").
  And two fixes for foveation on Mesa's Turnip, the open Adreno driver (2026-12-25, the 43rd and 44th; a Quest runs
  Qualcomm's own driver, not this one):
  - `subpass-dependency-by-region`: every subpass dependency carries `VK_DEPENDENCY_BY_REGION_BIT`. Without it a
    dependency covers the whole framebuffer, so Turnip gives up tiled drawing for the pass, and foveation with it. The
    same change as godotengine/godot#124811 (open). It reaches EVERY Vulkan device.
  - `pipeline-pass-msaa-no-store`: the render pass made only to create pipelines against no longer stores its
    multisample attachments. Turnip drops the density map from a pass that does, so its pipelines did not scale to the
    foveated tiles and MSAA with foveation came out garbled (godotengine/godot#124165), by reading Turnip's source.
  Run on a Quest 3 (2026-12-25, the Chicago room, unattended): 72 fps with foveation at level 3, both eyes clean, the
  foveated edges as stepped as in the previous engine's captures, no engine error the old one did not log. OWED: neither
  has run on a Turnip device, and no game has been played in a headset on this engine.
  And `dependency-release-unhook` (2026-12-16, the 28th): a RELEASE build aborted on quit with a visual node
  leaked past the scene tree (`double free or corruption (!prev)`, the Linux AppImage with a full room; very likely
  the Windows teardown deaths `SceneManager.restart_app` describes). `RenderingServerDefault::_finish` deletes the
  rasterizer, and the mesh and material storages with it, before `RSG::scene`; `~Dependency` unhooked itself from
  the instances tracking it only under `DEBUG_ENABLED`, so the leaked instance's `~DependencyTracker` then erased
  itself from the freed map. The unhooking now runs in every build (the warning stays debug-only), which is why
  editor and debug-template runs never showed it. Reproduced with a Linux ASan `template_release` and a project that
  leaks one `MeshInstance3D` (use-after-free in `DependencyTracker::clear` from `Instance::~Instance`, freed in
  `MeshStorage::~MeshStorage`); patched, 1 / 50 / 500 leaked instances exit 0 with no report. The leak itself is
  RetroXR's and still there (`Pages in use exist at exit in PagedAllocator ...GeometryInstance...`): now only a
  warning. Never judge this from an editor run: debug builds take the good path.
  And `external-memory-win32` (2026-12-11, the 27th): Godot's Vulkan device also requests
  `VK_KHR_external_memory_win32` on Windows, optionally, beside the `VK_KHR_external_memory_fd` stock already asks for.
  libretro-godot imports a D3D11/D3D12 core's shared textures into Godot's device through it (an NT handle the core's
  device made), so the frame is sampled where it was drawn: performance.md "Frames that never leave the GPU". Without
  it, `[SharedFrames]` says so and those cores read back through host memory as before.
  And `roughness-detect-hint-range` (2026-12-10, the 26th; an editor fix, nothing a player runs): the material
  storage (RD and GLES3) took a texture for a roughness map when `hint >= HINT_ROUGHNESS_R || hint <=
  HINT_ROUGHNESS_GRAY`, which every hint passes, and read its channel as `hint - HINT_ROUGHNESS_R`, negative for
  any other hint; the importer then wrote `roughness/mode = channel + 2` into the texture's `.import`. So every editor
  session that DREW a material rewrote its textures' `.import`s: a normal map became `roughness/mode=1` with itself
  as `src_normal` (sometimes its `.godot/imported/…stex` path), and a texture further below the roughness hints
  `mode=-5`, no value of the enum, beside an unrelated normal map — ~180 files of one checkout's dirty tree on
  2026-12-10. Upstream has the same `||`. `&&` now; measured with a box, an albedo and a normal map in a scratch
  project (the stock build reports the normal map "used as a roughness map" and writes mode 1; ours keeps 0, and the
  normal-map and 3D detections still apply). A headless `--editor --quit` never draws, so it never did this.

**RC 3** (merged 2026-12-10, `0deaeb96f5`): 21 upstream commits on RC 2; one conflict, `shader_rd.cpp`. RC 3's
#126086 compiles a cached variant again when the driver refuses its bytecode and has `_compile_version_end_inline`
save the group again; RetroXR saves a COMPILED group from its last variant instead (the shader group save above) and
loads a group inline on a pool thread, so the merge keeps the inline load, takes the fallback, and saves at the end
only a group that came from the cache and had to compile (`group_compile_remaining` is set by a compile, never by a
load), or that group would compile again at every launch. Checked on the desktop: the editor builds, a scratch
project's warm-cache run logs no error and no cache miss, RetroXR's `--editor --quit` is clean. Quest OWED.

**4.8-stable** (merged 2026-12-11, `a76bd8e473`): 18 upstream commits on RC 3, no conflict, none touching a file of
the series (the diff from the tag to the merge is the RC 3 merge's diff from RC 3, line for line). Its Android
change is `openxrVendorsVersion` 5.2.1 in `config.gradle` (the Android editor's), copied into the local
`android/build/config.gradle` by hand with `.build_version` rather than reinstalling the shared template.

**Versions.** Our builds say `4.8.stable.custom_build.<hash>` (`4.8.rc` until the stable merge), so the editor's export templates live in
`%APPDATA%/Godot/export_templates/4.8.stable/` (copy `~/godot/bin/android_source.zip` and the two APKs there after
`target=template_release generate_apk=yes`) and `android/.build_version` reads `4.8.stable`. CI uses the official
4.8-stable editor and templates (`4.8.stable`, from `godotengine/godot-builds`) and lays our engine over them as before.
That pairing holds because the formats an export writes are the release's own: the pack format is still 4, scripts tokenize the same,
and exports convert text scenes to binary. One thing did: RC 1 saves a text scene with metadata as
`format=5` and upstream reverted that after RC 1, so a scene saved by the OFFICIAL RC 1 editor can be
unreadable to ours (RC 2, RC 3 and stable have the revert). Edit the project only with ours (CLAUDE.md, "Godot binary"). A 4.8.x patch
release goes the same way: merge its tag into `retroxr-4.8` and move `GODOT_VERSION` / `GODOT_TEMPLATE_DIR` in both
workflows with it, so CI and the engine stay one version.

The engine was tested before the move on the desktop (145/147 suites, the bedroom identical to 4.7.2 under
Forward+ and Mobile) and on a Quest 3 in the player's own Chicago room (four boots with streaming off and on;
the frame drawn as before). Texture streaming is ON since 2026-12-04, the model textures imported with the
streamed importer (`performance.md`, "Texture streaming").

### A switch for eye tracked foveation (2026-12-25): `godot-4.8-eye-tracked-foveation-switch.patch`

The engine already had `XR_META_foveation_eye_tracked`, but asked for the eye tracked profile whenever the headset
could do it, and told a script nothing. `OpenXRInterface` now has `foveation_eye_tracked` (settable while running),
`is_foveation_eye_tracked_supported()` and `is_foveation_eye_tracked_valid()` (the headset gives a gaze now). The
device and every image are still made for it once, from what the headset SUPPORTS, so the switch only changes the
profile and the offsets. On a headset without eye tracking nothing differs. What RetroXR does with it:
performance.md, "Foveation that follows the eyes".

### `as` on a freed object crashed a release build (2026-12-27)

`gdscript-cast-freed-object`: `as` checked for a freed object only in debug builds. A release build now gives null, as
`is` already checks; a debug build still stops with "Trying to cast a freed object". Tested with a small Windows release
template: 3/3 crashes before, 0/3 after. Not run on a Quest.

### Threaded web requests spun while they waited (2026-12-26)

Game audio crackled as the app read the core list. A threaded `HTTPRequest` puts its `HTTPClient` in blocking mode, and
`HTTPClientTCP::_get_http_data` then called `get_partial_data` over and over until the server answered: a whole core for
each request in flight. RetroXR asked GitHub about 27 cores at once. Stock Godot has it (issue #33479, since 2019), and
cancelling or freeing such a request while the server is silent froze the main thread for good.

- `net-socket-http-shutdown`, `http-threaded-wait-on-socket`: upstream PR #121228 (Fabio Alessandrelli), unchanged, open
  when taken. The read waits on the socket and a cancel shuts the connection down to end the wait. Drop both when merged.
- `winsock-shutdown-wakes-wait`: ours, and the PR does not work on Windows without it. `select()` there does NOT return
  for a shutdown made on this side (12 of 12 combinations; Linux's `poll()` does), so a cancel froze on the third try. An
  unlimited wait on a TCP socket now waits for the network and for an event `shutdown()` sets. No timer: one would hide
  a missed wake-up.

Measured on the PC with `DevTools/net/http_wait_probe` (its server is `http_wait_server.py` beside it) and
`core_list_probe` (the real list), before -> after: busiest moment of the fetch 18-19 cores -> 1 (with the app asking 4 at
a time, `CoreDownloadManager.VERSION_PROBES_AT_ONCE`); a SNES game beside 27 waiting requests on 6 cores 41-44 fps with
its sound queue drained and 28 underruns in one round of 4 -> 60 fps and none; 2,880 cancels at random moments, no freeze.
27 at once still cost 18-31 ms frames after the engine fix (certificates), which is why the app asks 4 at a time. Not run
on a Quest.

### Three fixes from reading these patches again (2026-12-25)

- `mesh-prepare-materials-queue` (engine `93615ad442`): on a worker, `mesh_prepare_materials` read the mesh and the
  materials while the render thread could still be making or changing them. A mesh made just before was "mesh is null"
  and nothing was compiled; one being DRAWN while its materials changed crashed the render thread (a Quest 3: 2 runs in 5
  of 15 s, always the same index check; the PC: 4 in 4; none with the fix, 4 and 6 runs). It now waits for the command
  queue, and leaves the mesh's cache of materials alone, which is the render thread's. A wait costs up to a frame a call, so
  `meshes_prepare_materials(meshes, materials)` takes a list and waits once (150 meshes: 7 ms, not 350). RetroXR calls it
  through `ShaderAhead.prepare`, never the one-mesh call in a loop.
- `quit-serve-rendering-server` (`c18e89c15b`): with no render thread of its own (`thread_model` 1, the default, which is
  Linux and macOS here) the server runs other threads' calls on the main thread, and at quit the main thread only waited for
  the pool: a task waiting for an answer from the server hung the quit. It now serves the server while it waits. Run on
  Windows in that mode only.
- `eye-tracked-foveation-stale-answer` (`2dea5a51f5`): `is_foveation_eye_tracked_valid()` still said true once foveation
  was off or the session over. Never run on a headset that tracks eyes.

Looked at and NOT changed: a layer's picture is waited for inside the frame (`xrWaitSwapchainImage`), which reads like late
frames for every screen on a layer. Measured on a Quest 3 with three layers: 0.007-0.01 ms a frame, the same before
the frame begins, and the same with the GPU at 100% (46 fps).

### Pipelines made ahead of time (2026-12-28): `godot-4.8-direct-pass-pipelines.patch`

A mesh's pipelines are made as it LOADS, for a description of the buffers its pass will draw into: format, samples **and the
usage flags of every attachment**. One flag off and none of them fits; each is made again as the thing is first drawn, with
the frame waiting. Nothing looks wrong when it happens, only `RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW` tells, and it has
happened twice: with the headset's swapchain (`precompile-override-target-format`), and with `direct-pass-buffers`, which
made the direct pass's depth and MSAA color `TRANSIENT` and left the description as it was. `RenderSceneBuffersRD` says
those flags in one place now (`get_color_msaa_direct_usage_bits()`, `get_depth_direct_usage_bits()`), for the buffers and
the description alike. (Since the next patch the description is taken from the framebuffer a view really draws into; only
the guess for what loads before the first frame, `_find_expected_pipeline_passes()`, still spells the flags out, and
**whoever changes a scene buffer's format or usage changes that with it.**)

PC, mobile renderer, made at draw time (`c33ae5853a` / `8fd75da332` / `d9d0b72711`): 40 boxes with a shader each 0 / 40 / 0;
32 of the game's own objects 0 / 18 / 0; the frame that brings 8 never-seen shaders into view ~1 / 5-14 / ~1 ms. Not
measured on a headset. `engine_pipeline_tests` holds it, for a window and for a stand-in headset with two eyes. A desktop
game run says nothing about it unless post AA is OFF: SMAA, a desktop's default, rules the direct pass out.

### Only for the passes that really draw (2026-12-29): `godot-4.8-pipelines-for-drawn-passes.patch`

What a surface might be drawn into was a set of FLAGS (`GlobalPipelineData`), raised by views, lights and render targets and
never lowered, and every surface got an ubershader for every combination of them: single view and multiview, direct and
through a copy, the renderer's own target and the headset's. On a Quest about one in ten was ever drawn with. It is a LIST
of passes now (`PipelinePass`: shader version, the format of the framebuffer a view really has, the layers its camera sees,
lightmaps or not), taken from each view as it draws:

- a view is on the list from the second frame in a row it draws until its viewport goes; one that draws now and then (a
  menu tile, a screen's picture) has only what it SHOWS compiled, together, at each draw;
- shadows and reflection probes join as they are first drawn, and what they need is compiled together before that draw;
- until a view has drawn, the main viewport's pass is worked out from the project settings, ONCE, in the constructor. Threads
  that load meshes read the list, and asking a texture format's samples off the render thread is an error (2,198 of them in
  the first version, and a wrong guess). With a headset there is no guess: its images come from the runtime.

Quest 3, debug, on the cable (which can raise the clock ceilings), the same APK with the library swapped:

| | before | after |
|---|---:|---:|
| ubershaders, furnished bedroom | ~1,170 | ~123 |
| first launch, furnished bedroom, to the room | 86 s | 49 s |
| first launch, empty bedroom / arcade / Chicago | 46 / 44 / 44 s | 32 / 31 / 30 s |
| later launches | 18-23 s | 18-23 s |
| PSS, furnished bedroom, first launch / later | 3,136 / 2,985 MB | 2,802 / 2,748 MB |
| PSS, empty bedroom / arcade / Chicago, later launch | 2,730 / 2,806 / 2,794 MB | 2,562 / 2,632 / 2,614 MB |
| first NES ever spawned, longest frame (3 rooms) | 582-727 ms | 598-735 ms |
| first TV ever spawned, empty bedroom (3 fresh installs) | 182 / 429 / 381 ms | 305 / 289 / 311 ms |

(The furnished bedroom's rows are a build with a counter in it, 4 runs before and 6 after; the others one run each.) **The
pause when a shader is seen for the first time is NOT this and is still there**: it is the driver compiling the one shader
the frame needs. A headset picture of each room looks the same on both.

PC, mobile renderer, three runs each: shadows switched on for the first time made 38 pipelines at draw time, now 0;
changed to another quality 45, now 12; every room change the same as before within the noise. NOT covered: a release build,
mods, a Quest 2, and Forward+, which has its own copy of the flags and was not touched. `engine_pipeline_tests` holds the
count: four things may have exactly four pipelines made for them.

### Kept for as long as the game ran, and read by nothing (2026-12-29): `godot-4.8-packed-shader-stages.patch`, `godot-4.8-script-members-only.patch`

Two things the engine worked out once and never let go of. Together they were nearly half of the game's memory on a Quest 3.

**Shaders (`c3364f0ef2`, the Vulkan driver).** A raster shader with specialization constants is optimized by re-spirv each time a
pipeline is made, so every stage of every loaded shader was kept PARSED, tens of times what it takes in the shader cache.
It is outside Godot's own heap count, which is why no monitor showed it: it is much of the "C heap beyond Godot's own allocator" of
the memory census in performance.md. A stage is kept as the shader container holds it now, compressed, and unpacked when a
pipeline needs it; the ones used last stay unpacked, up to 32 MiB (`UnpackedShaderStageCache`).
- It is still decoded once as it loads: a damaged shader cache has to be found while it can be replaced.
- No plain `VkShaderModule` is made for such a shader unless re-spirv could not optimize it. Compute and raytracing shaders keep
  theirs and are no longer parsed.
- Upstream has the same problem open as godotengine/godot#126317.

**Scripts (`9ef82cdc83`, GDScriptCache).** The cache's parsers tell a script what members another one has. A script's own compile
parses it again (`GDScript::reload`), so the function bodies in them were read by code completion only, and scripts that name
each other kept each other's alive for good. A running game frees a body as soon as it has been parsed, and keeps what is left
from one script to the next instead of parsing it again.
- `retained_parsers` lets go of a script when its source changes, when ANY pack is mounted (`PackedData::get_mount_count`), and
  for good at `clear()`: one kept after that was freed with the cache itself and crashed the quit.
- An annotation at the end of a body belongs to the next member, so that body is kept; freeing it crashed.
- The editor keeps every body. **`GDScriptCache::get_parser(FULLY_SOLVED)` is an error in a running game.**

The furnished bedroom, debug, warm caches, the engines in turn. The Quest was on the cable (which can raise the clock ceilings), the
same APK with the library swapped:

| | before | shaders | shaders + scripts |
|---|---:|---:|---:|
| Quest 3, PSS (3 launches each) | 2,784 / 2,781 / 2,756 MB | | 1,511 / 1,509 / 1,515 MB |
| Quest 3, native heap | 2,159 / 2,146 / 2,149 MB | | 877 / 875 / 878 MB |
| Quest 3, to the room, mean of 13 launches | 18.1 s | | 15.6 s |
| desktop, private memory (3 starts each) | 3,838 / 3,799 / 3,794 MB | 2,805 / 2,811 / 2,822 MB | 2,581 / 2,572 / 2,582 MB |
| desktop, Godot's heap | 892 MiB | 916 MiB | 780 MiB |
| desktop, to the room | 15.0-15.2 s | 14.9-15.4 s | 13.9-14.2 s |

**Frame times did not move.** `stutter_probe`'s spawns, three runs each: Quest p50 13.9 ms on both, p99 19.1 / 19.3 ms, 640-722 /
594-649 ms lost to late frames a run; desktop p50 1.90 and p99 3.30 ms on both. One spawn looked 1 ms worse on the Quest at 24
spawns each (the sofa's longest frame, 16.3 / 17.4 ms) and was noise at 56 (16.7 / 17.1 ms, two late frames on each). A stage
unpacked with a frame waiting would show there. A build that logged them had none once the room was open (desktop three runs,
Quest one), and twelve behind the loading screen on the Quest, 1.2 ms at most.

NOT covered: a release build, a Quest 2, Linux and macOS, other rooms, a mod pack that replaces a script in play (the unit test mounts
one). Held by a test in the engine itself (`gdscript_test_runner_suite.h`, "A running game keeps only the members of the scripts others
depend on"; needs a `tests=yes` build); five ways to break it were tried and it failed on each. The shader half has no test of
its own.

### Two ways a load hung the game for good (2026-12-27)

Read out of the code after Quest 2 players of v0.20.0-beta.1 were stuck on "RESTORING OBJECTS 0 / 125". **That this is what
they hit is NOT proven**: no log of theirs, no Quest run, and the old engine restored the 90s bedroom 50 of 50 times here.
All tests: Windows editor, 3 to 6 workers.

- `resource-loader-pool-run-no-lock` (`f5b7aa59cc`): **ours**, from the leftover-run patch below, so in v0.20.0-beta.1 and
  not in v0.19.1. A pool run counted itself out under `thread_load_mutex`, after giving up its reference to the token;
  `load_threaded_get()` could then be the one to delete the token, which waits for that run with the lock held. The count
  is atomic now. It hits the way `ModelWarmer` loads (ask once a frame, take it when loaded): 5 of 24 runs of 500 files
  hung, 0 of 24 since; in a tight loop 12 of 12, 0 of 18 since.
- `gdscript-lent-compile-lock` (`dcca9a3f14`): Godot's own, in v0.19.1 too. A script's compile holds the script cache's
  lock; a `preload()` in it that waited for a load on another thread never ended when that load needed a script.
  `LendableMutex` (`core/os/lendable_mutex.h`) lends the lock to the one thread whose work the holder waits for. 60 scripts
  and scenes that preload each other, from several threads: 12 of 15 runs hung, 0 of 260 since; with rings 11 of 15, 0 of
  120 since.
- `resource-loader-waits-never-stall` (`31f3050f1c`; from a review of the one above, 2026-12-27): three waits it left open, one of them new
  with it. All three hung every run of a small project built to hit them, and none was ever seen in the game.
  - **The render thread waits for a group of jobs while a load fills every worker.** New with the lent lock: a loading
    thread takes no other job, so nobody was left to run the group. The render thread now runs what it waits for itself,
    as the loading ones do, and so does the main thread, which is the render thread where there is no separate one
    (Linux, macOS). Two loads and four workers hung before either patch too. A Quest does not come here: it culls on
    one thread (`threaded_cull_minimum_instances.android`), and a pool thread compiles its shader group inline.
  - **A ring that closes while one of its threads sleeps in the pool.** The thread with the lowest id breaks a ring,
    and that one was not looking. It takes one job at a time now and looks again after each, and says so meanwhile.
  - **A lent lock on its way back.** The lender left the list of waiting threads before it had its lock, so a borrower
    that came to wait for it then saw no ring.
- `lent-lock-waits-for-its-borrower` (`c33ae5853a`, 2026-12-27): the last of those was half done. The lender stayed in the
  list as waiting for the load it had waited for, which is over by then, so only a borrower doing that very load saw the
  ring; with a third thread between the two both still slept (4 of 4 runs). It waits for what its borrower is doing now.
- `direct-pass-buffers` (`82e1cd91a8`, 2026-12-28): ~290 MB of a Quest's graphics memory. A pass that draws straight into
  the headset's image still had a color, a depth and an MSAA depth buffer made for it that it never reads; the mobile
  renderer makes each when something first asks for it now (`RenderSceneBuffersRD::ensure_internal_texture()`,
  `ensure_depth_texture()`; the clustered renderer still makes them all in `configure()`). The depth and MSAA color the
  pass does draw into are `TRANSIENT`, and `texture_create()` asked for lazily allocated memory for those and then
  overwrote it, so they had real memory. **What reads the color or depth brings its buffer back** (glow, a
  `hint_screen_texture` or `hint_depth_texture` material), and it stays until the buffers are next configured. New engine
  code that takes `RB_TEX_COLOR` / `RB_TEX_DEPTH` by name must call the ensure first. Numbers: performance.md,
  "Qualcomm's best practices, checked".
- `replaced-shader-freed-once` (`383fb9baf1`, 2026-12-28): replacing a 3D shader's code (Screen Light does it to every shader
  that takes the glow) while a pipeline of it was still queued freed its pipelines twice, "Attempted to free invalid ID", and
  a new shader first used by a loading thread leaked the old one, "free_rid can only be called from the render thread". The
  first is upstream's too. A small project with 4 workers: errors in most runs before, none since, both renderers.
  Quest 3, the same probe: 218 double frees and 252 leaks before, none since; GPU time unchanged.
- `quit-during-load-serves-rendering` (`8fd75da332`, 2026-12-28): `quit-serve-rendering-server` above, for the wait before it:
  `clear_thread_load_tasks()` waits for the loads in progress, and with `thread_model` 1 one that asked the rendering server
  something hung the quit. 8 of 52 runs of `engine_load_tests`' three-worker case never closed, 0 of 487 since. The suite
  passes either way: it looks for FINISHED, not for the exit.

`engine_load_tests` holds all of these: each case is a small project run by the engine under test and stopped when it
hangs. Red on every engine that lacks one of them, the control never. The main thread's half has its own case, as no
Windows or Quest build draws there.

**What the second one changed for the game: a thread in the middle of a load runs nothing in the pool but what it waits
for.** It used to pick up other low-priority jobs while it waited, past the pool's limit for them (one slot with 4 workers),
and that had hidden a queue: the 90s bedroom waited 534 ms for its TV and not 184. Letting it do so again hung 1 ring run of
120, so the restore asks for its TV models up front (performance.md, "Restoring a room").

A scene and a script that preload each other still give a parse error when the script is loaded first, on one thread too:
Godot's own limit, left alone. The log says when it happens again: `[ResourceLoader] thread N has waited 15 s for '...'`
and `[ScriptLock] ... waited ...`, each with what every thread waits for. `[ScriptLock] lent to the thread its holder was
waiting for`, once a run, is the fix at work and no fault.

### A load's leftover pool run (2026-12-21): `godot-4.8-resource-loader-leftover-run.patch`

`load()` called from a `WorkerThreadPool` task posts a pool task for the file and then runs the load itself while
it waits (`_load_complete_inner()`), and nobody takes the posted run back. Three faults came of it, all in upstream
4.8-stable and in `master` of this date, whose `resource_loader.cpp` is the same file:

- **Every file such a job loaded stayed in memory for good**, on any machine: the leftover run dropped the last
  reference to the load's token without deleting it (39 of 39 sound takes still cached).
- **It loaded each file a second time** when it landed on the thread that had done the load: 600 loads for 300 files
  with 4 workers.
- **It crashed or hung the quit**: `clear_thread_load_tasks()` freed the load tasks the queued runs point at. With 4
  workers, 300 files and a quit as soon as the job was done, 29 of 30 runs; 0 of 40 with the patch.

The pool's run now returns at once when the load is done, deletes the token if it held the last reference, and is
counted, so the cleanup waits for it. `background_task_tests` `load/` is the regression case.

Found as `pointer_fit_tests` crashing 0xC0000005 on CI AFTER its 353 checks, and never here: R.O.B.'s 36 motor takes
decode in one job, and the runs left behind outlived the suite. **CI has 4 workers and this desktop 20, and a CPU
affinity mask does not change that**: Godot counts the machine's cores. To meet CI's pool locally, run a copy of the
project (directory junctions will do) with an `override.cfg` of `[threading]` `worker_pool/max_threads=4`. A Quest
has 4 too (`max_threads.android`). Not run on a headset.

`tests.yml` ran the suites on a stock Godot until this; it builds and caches our editor now, as nothing else can
pass a suite that needs an engine fix.

### Desktop releases ship it too (2026-11-18)

Until then only the Quest ran the patched engine; Windows, Linux and macOS exported with the stock 4.7.2
templates, so a fix such as `godot-4.7.2-shadow-atlas-stuck-redraw.patch` never reached a desktop player.

`Tools/engine/ENGINE_COMMIT` pins ONE engine commit (full hash) on `retroxr-4.7.2` for every platform.
release.yml's `engine` job builds each desktop release template from it on the platform's own runner
(`windows_release_x86_64.exe`, `linux_release.x86_64`, `linux_release.arm64`, and a universal
`godot_macos_release.universal` lipo'd from arm64 + x86_64), `production=yes`, with the dependencies Godot's
own CI installs (AccessKit everywhere, ANGLE and D3D12 on Windows, ANGLE and the Vulkan SDK on macOS) so the
feature set matches stock. The result is cached by the commit: a release that does not move the engine builds
nothing. Each export job installs the stock templates as before and then lays our release binary over the
stock one (inside `macos.zip` on macOS); the debug templates and the Windows console wrapper stay stock, as an
`--export-release` never uses them. Every desktop export then greps its binary for the pinned commit's first
nine characters (the version banner, `4.7.2.stable.custom_build.<hash>`) and fails the build without it.

**The Quest's library is built there too (2026-11-19).** The `engine` job's `android` row builds
`template_release` for arm64 on Ubuntu with the recipe below (no Swappy, no `production=yes`: the build that
was tested on a headset; Godot's SCons installs the NDK it asks for through the runner's sdkmanager), the same
check greps it for the pin, and the `quest` job hands it to `place_engine.py --so`. Until then both
libraries were committed under `Tools/engine/android/` (Git LFS, ~70 MB each per engine move); they were
deleted, and `git log -- Tools/engine/android` finds the old ones.

**Moving the engine:** commit on `retroxr-4.7.2` and push it (the job checks out RetroXR/godot at the pin),
and write the new full hash into `ENGINE_COMMIT`, so the Quest and the desktops never ship different engines.
For local Quest exports, rebuild the two Android libraries in `~/godot` at that commit (below):
`place_engine.py` takes them from the engine tree's own build output and refuses one that does not name
the pin.

The editor you run the project in is still whatever Godot you start. To see an engine patch on the desktop
before a release, run the project with an editor built from the branch (`~/godot/bin/godot.windows.editor.
x86_64.console.exe`, built with `d3d12=no accesskit=no` when their SDKs are not installed).

### The Quest ships a PATCHED engine

The stock 4.7.2 Android template has eight defects on a Quest 3 that each have
a fix: a boot deadlock in the Forward Mobile shader lock scope; a Vulkan
pipeline cache that is thrown away on every launch, and a shader cache that never
saves a group nothing asked for (both below); colour and
depth buffers stored every frame though nothing reads them (and their
subsampled twins); the swapchain loaded into tile memory every bin though the
pass overwrites it; the foveation density map left blank after any MSAA or
eye-buffer change (the update mode ONCE was demoted to DISABLED and never
re-armed, 28 ms instead of 13); and every frame going through a 10-bit scene
buffer plus a tonemap subpass even when that subpass is a copy. The fixes are
`docs/patches/godot-4.7.2/godot-4.7.2-*.patch`, applied on the engine branch `retroxr-4.7.2`
(4.7.2-stable + all of them) in `~/godot`, pushed to
https://github.com/RetroXR/godot/tree/retroxr-4.7.2. The arm64 library is
built from that branch at `ENGINE_COMMIT` (by CI for a release, in `~/godot` for a
local export; `$RETROXR_GODOT_DIR` points elsewhere) and `Tools/place_engine.py`
swaps it into the Android build template's AAR:

```bash
python Tools/place_engine.py --target release --so <lib>   # what release.yml runs before the export
python Tools/place_engine.py --target debug     # for a local Quest export
python Tools/place_engine.py --target debug --check     # exit 1 if the AAR is not ours
python Tools/place_engine.py --target debug --restore   # deliberate stock A/B ONLY
```

**The template must stay patched, and exports now see to it.** The AAR under
`RetroXR/android/build/libs/` is shared by every export from the checkout, so a
`--restore` "to undo" after a probe build (the advice this file used to give) silently
made every later local build stock. That happened on 2026-09-27 and was found on
2026-09-30 as "the Quest is stuck on the loading screen": stock hung 4 launches of 4
at the first stereo frame, the patched engine booted 5 of 5. Main thread and all four
`WorkerThread`s were parked in `futex_wait` (stacks: quest-device.md). Since then
`addons/retroxr_build_stamp`'s export plugin runs `place_engine.py --target <debug|
release>` at the start of every Android export (a no-op when the AAR already carries
the library; it compares the zip entry's CRC), and errors loudly if it cannot.
`RETROXR_STOCK_ENGINE=1` skips it for a deliberate comparison. At run time a stock
engine names itself: the banner says `4.7.2.stable.official` (ours: `custom_build`)
and `boot_scene.gd` logs `[Boot] running STOCK Godot` as an error.

### The ETC2 encoder (`godot-4.7.2-etc2-encoder-android.patch`)

Not a defect: a capability. Godot registers its texture ENCODERS only with
`TOOLS_ENABLED`, so an export template can decode ETC2/ASTC but `Image.compress()` returns
`ERR_UNAVAILABLE`. RetroXR compresses PDF pages at run time on a Quest (books.md), so the
etcpak wrapper and its registration now also build with `ANDROID_ENABLED`. The encoder
sources (`ProcessRGB`, `ProcessDxtc`) were in every build already; the library grew 34 KB (debug) and 43 KB (release).
`PDFBook._can_compress_pages()` asks rather than assumes, so a stock engine falls back to
RGBA8 pages instead of half-converting them. ASTC's encoder is still editor-only.

### The pipeline cache (`godot-4.7.2-pipeline-cache-size.patch`)

`user://vulkan/pipelines.mobile.adreno_(tm)_740.cache` was rewritten on every boot and
rejected on the next one (`--verbose`: "Invalid Vulkan pipelines cache header",
then `Startup PSO cache (0.0 MiB)`). `pipeline_cache_serialize()` sized its buffer from
the last size query, recorded the size `vkGetPipelineCacheData` actually wrote in the
header, and returned the buffer at the queried size; the Adreno driver writes a few
hundred bytes less than it reports (349 of 16 MiB), and the loader requires
`data_size == file length - header`. So every launch recompiled every pipeline:
**~95 CPU-seconds of `libllvm-qgl.so` on all four workers from 13 s to 61 s**
(simpleperf, quest-device.md), which also starved the threaded loads queued behind it
and stalled single frames for 9-11 s. The patch trims the buffer to what was written,
and reads an old padded file up to its `data_size` instead of discarding it. Upstream
master has the same code as of 2026-09-30. Arcade slot, Quest 3, steady state:

| | room restored | curtain lifts |
|---|---|---|
| before | 37-41 s | 72-75 s |
| cache patch | 17.5 s | 39 s |
| + 2048 px page cap (books.md) | 17.3 s | 25-26 s |
| + ETC2 pages, model textures VRAM | 17.2 s | 19.7 s |
| + shader cache, no stand-in warm | 18.4 s (31 objects) | ~18.4 s |

The last row's room had grown from 17 objects to 31; the curtain now lifts when the
restore ends, and the room holds 72 fps from ~3 s after (with the warm it ran 1-9 fps for
up to 20 s more).

**The stand-in warm is gone** (`SceneManager._warm_models`, `ModelWarmer.skip_stand_ins`).
It built and drew every stand-in under the curtain because a cold spawn of the 3DS one
took 3.9 s, nearly all pipeline and shader compiles that both caches threw away. With the
caches kept, a cold spawn measured on the Quest (no warm, 2026-09-30): GBA 37 ms, Wii 76,
N64 19, DS 184, PSP 78, Famicom 48, Virtual Boy 81, Lynx 54. That is what the warm saved,
for 2.5-7 s of curtain, and run after the curtain it would put all of them into the room
at once. The bespoke shells' GLBs still load at boot, off the main thread
(`request_shells`, `warm_shells`). Anything that loads a model GLB in `_ready` must be
fetched with `ModelWarmer.acquire()` before it is built: cartridges were not, and an N64
cart's body was a 625 ms frozen frame in the arcade restore (`RetroCartridge.body_model_for`,
`scene_tests` `cartbody/`).

Remaining, measured but not fixed: ~7 s from engine start to the first autoload
`_ready` is the autoloads' transitive preloads (UI nobody sees at boot among them: the
controller-diagram art, the HSV wheel shader, the toast host); and a build deployed with
remote debugging on (its command line carries `--remote-debug tcp://localhost:6007`)
spends 3.3 s at launch failing to connect when no editor is listening. A CLI
`--export-debug` does not.

### The shader cache (`godot-4.7.2-shader-cache-unused-group.patch`)

`ShaderRD` saved a compiled group to `user://shader_cache/` only in
`_compile_version_end`, which runs when one of the group's variants is ASKED for. Every
material eagerly compiles all its enabled groups, and on a Quest in XR the scene is drawn
with the multiview ones, so the plain group of a material drawn only in stereo finished
compiling and was never committed: discarded unsaved, compiled again next launch. The same
13 `SceneForwardMobileShaderRD` groups every boot (`--verbose`: "Shader cache miss"), 8 of
them on the main thread before the autoloads were ready, 0.6 s with one 585 ms stall, plus
worker time the threaded loads queued behind. Now each group compile carries a countdown of
its variants and the last to finish saves the group from the worker (if every enabled
variant compiled); `_compile_version_end` only releases the countdown. The miss message
names the group. Measured: 0 misses on the second boot after install (a room with new
materials compiled 153 on the first, and kept them).

**The direct render path is a project setting**,
`rendering/renderer/mobile/render_directly_to_target` (on in `project.godot`;
the engine default is off). With it the scene is drawn in one subpass straight
into the swapchain, or resolved into it under MSAA, and the scene shader
applies the environment's tonemapper in its epilogue, and so does the sky
pass. It only engages when the tonemap subpass would be a copy: no glow and no
colour adjustments (a sky room measured 3.70 -> 3.59 ms, same picture).
`rendering/renderer/mobile/direct_target_srgb_view` (default on) draws through
an sRGB view so the hardware encodes and blending stays linear; off, the shader
encodes and transparent surfaces blend on encoded values. Measured 2026-09-09,
arcade slot, MAX foveation, GPU 545 MHz, App ms:

| view                        | subpass | direct |
|-----------------------------|--------:|-------:|
| full view 1.5x, MSAA 2x     | 5.7     | 4.3    |
| empty frame 1.75x           | 3.4     | 3.1    |
| full view 1.5x, no MSAA     | 3.3     | 3.7    |

So it is the MSAA path it pays for; the per-fragment Filmic costs more than the
subpass on a plain view. **Do not read an sRGB-view experiment off a screencap
alone**: RenderingDevice used to declare a framebuffer on a shared view with
the OWNER's format, so an sRGB view stored raw linear values (a picture three
times too dark in the mid-tones) with no error anywhere. Fixed in the same
patch; the resolve path had encoded correctly all along, which is how it was
caught.

### Render-thread and shutdown fixes (2026-11-08)

Neither is a Quest defect; both are carried for every target built from the branch.

- `godot-4.7.2-render-thread-rd-handback.patch`: with the SEPARATE render thread,
  `RenderingServerDefault::finish()` never handed the RenderingDevice back to the main
  thread, so `~RenderingDevice`'s `finalize()` failed its render-thread guard on quit
  ("This function (finalize) can only be called from the render thread"), returned early
  and leaked every RID (upstream issue #119000, same fix as open PR #123391). Tested on a
  Quest 3 with `thread_model.android=2`: boots, runs, quits on Back with no error. The
  Quest itself keeps the default model: it ran the same 36/72 either way (performance.md).
- `godot-4.7.2-safe-numeric-constexpr.patch`: upstream #123291 (master only, never in
  4.7), `SafeNumeric`/`SafeFlag` constant-initialised. A `profiler=tracy` Windows build
  exited 3 on `!is_main_thread_assigned` (even `--version`): Tracy's static profiler
  touched a `thread_local` during CRT start-up and `Thread::caller_id` took the main
  thread's id from a counter not yet initialised. No known trigger on the Quest.

- `godot-4.7.2-render-thread-interpolation.patch` (engine e6a96fe79a): with the SEPARATE
  render thread, `RenderingServer.tick()`/`pre_draw()` ran on the main thread, and MultiMesh
  physics interpolation in them writes instance buffers (`_multimesh_set_buffer` ->
  `buffer_update`): "This function (buffer_update) can only be called from the render thread",
  and an interpolated MultiMesh's instances scattered or vanished (the bedroom blinds on
  Windows, 2026-11-08). Both are now queued to the render thread. Upstream has the same code.
  Desktop builds ship STOCK Godot, so the game also opts its script-driven MultiMeshes out of
  interpolation (game afcdd6b9); the Quest keeps the default thread model and is unaffected.
  Checked on a `profiler=tracy` Windows editor from this tree: no `buffer_update` error with
  interpolation forced on, stock 4.7.2 logs it 8 times.

### Never-waited tasks at quit (2026-11-11)

- `godot-4.7.2-worker-pool-shutdown.patch` (engine c21eee7ebe): a `WorkerThreadPool` task nobody
  waited for stays in the pool's `tasks` until `finish()`, which runs from `unregister_core_types()`,
  after `ScriptServer::finish_languages()`. A GDScript lambda kept there holds its script, and
  freeing it ran `~GDScript` against a finished `GDScriptLanguage`: a quit crash (Quest tombstone
  2026-11-09, `recursive_mutex::lock` <- `GDScript::cancel_pending_functions` <- `~GDScript` <-
  `~GDScriptLambdaCallable` <- `WorkerThreadPool::finish` <- `unregister_core_types`; the frames were
  named by relinking `bin/obj` without `-s`, see quest-device.md "Reading a tombstone").
  `exit_languages_threads()` now releases every COMPLETED task's callable while the languages are up
  (outside the lock); a task still queued keeps its callable, as a worker can still pick it up. The
  same crash is what `book_tests`' exit code guards (testing.md). Desktop runs stock Godot, so the
  game claims its fire-and-forget tasks itself as well (`BackgroundTask`, `background_task_tests`).
  Built for both targets; not yet run on a headset.

- `godot-4.7.2-opaque-near-first.patch` (engine bcf004eecc): the mobile renderer drew opaque surfaces in
  shader/material order, depth last, and the key's `depth_layer` is 16 slices of the FAR PLANE (XRCamera3D's
  4000 m), so a whole room was slice 0 and nothing was ever near-first. Now: render priority, then the instance's
  distance in 0.5 m slices, then the old key, so a tile GPU rejects hidden fragments early and batching inside a
  slice is kept. Starlight Arcade on a Quest 3, MSAA 2x, cull k 40: 15.4 -> 13.4 ms an eye pass, fragments
  15.6 -> 13.6 M (a strict depth sort measured the same, without priority or batching); default settings App
  11.4 -> 10.1 ms. `rendering/renderer/mobile/opaque_near_first` = false switches it off (read every frame;
  `vrsprobe.cfg` `"opaque_near_first": false` is the control arm). The opaque STENCIL path keeps its own sort.

- `godot-4.7.2-upstream-backports.patch` (engine 40d22789de, 2026-11-13): four upstream master fixes cherry-picked
  with `-x` after a sweep of the 159 master commits touching the mobile renderer, Vulkan, OpenXR, the worker pool,
  Jolt and Android since 4.7.2 (the 4.7 branch's 90 since are editor fixes): reflection probes leaking the atlas's
  colour buffer on every clear (`29d351f9eb`; the Starlight Arcade has a probe and runs with 290-900 MB free), the
  mobile render list reading the pass mode at run time instead of its template argument (`206cc3b68f`), the render
  graph treating read-only slices of one texture as a dependency on itself (`1ae3ce3a01`), and MultiMesh indirect
  command buffers leaking (`49af1976af`). Worth porting later, not cherry-pickable: `e27f952ac4` (OpenXR keeps the
  swapchain when the eye buffer SHRINKS, so a governor eye step stops reallocating it) and `9bafe29097` (a lockless
  Jolt contact listener).

Rebuild both libraries when a patch changes (each ~1 min incremental, the
first build of a tree ~5 min):
`cd ~/godot && ANDROID_HOME=C:/android/sdk ~/.local/bin/scons platform=android arch=arm64
target=template_release generate_apk=no -j14` (and `template_debug`). The result,
`platform/android/java/lib/libs/<target>/arm64-v8a/libgodot_android.so`, is what
`place_engine.py` places: nothing is copied into this repo.
Commit on the engine branch FIRST and build after: the banner's hash is HEAD at build
time, and a library built from an uncommitted tree names the commit before its fix.
`scons` is not on PATH in Git Bash: `~/.local/bin/scons` (2026-11-04). `ANDROID_HOME` is the SDK folder (`C:/android/sdk`, which holds NDK 29); plain `C:/android` fails at once looking for `cmdline-tools`.
A shader include placed under `shaders/effects/` is not a dependency of the
forward_mobile shaders (their SCsub globs `*_inc.glsl` and `../*_inc.glsl`), and
one placed inside the `!MODE_UNSHADED` guard is missing from every unshaded
variant, which fails at pipeline creation with "no matching overloaded
function" and a SIGTRAP in a worker thread, not at build time. Measured earlier
the same day at 1.5x: App 13.1 -> 11.5 ms for the discardable and clear
patches; the deadlock fix booted 10/10 where stock hung on launch 2.

### Three more (2026-11-13): cold-cache and render-thread deadlocks, Perfetto

- `godot-4.7.2-shader-compile-inline-on-pool-thread.patch`: a pool thread compiles a shader group INLINE.
  `_compile_version_end` blocked in `wait_for_group_task_completion`, which runs no queued work; mesh loads
  holding all four Quest workers in `mesh_generate_pipelines` -> `version_is_valid` left nothing to compile, and a
  room's restore hung for good on any cold shader cache (the first boot after ANY scene-shader change: an app
  update). Found with lldb-server via run-as (quest-device.md), frames named by relinking `bin/obj` without `-s`.
- `godot-4.7.2-pump-thread-no-collaboration.patch`: the pump thread (the rendering server's, `thread_model`
  separate, which `project.godot` now uses on Android) never takes queued tasks while it waits. It ran a resource
  load whose `texture_set_path()` flushed the render queue on the same thread and drew a frame INSIDE the load:
  3 of 8 room restores hung; with the patch 10 of 10. **The separate render thread on Android needs this patch:
  a stock or older template with `thread_model.android=2` hangs boots.**
- `godot-4.7.2-perfetto-script-tracer.patch`: `profiler=perfetto` builds only (performance.md "Recipe: Perfetto on
  a Quest"); the script tracer's set was one unlocked static shared by every thread and crashed within seconds.

### A shadow stuck redrawing (2026-11-18): `godot-4.7.2-shadow-atlas-stuck-redraw.patch`

`LightStorage::shadow_atlas_update_light` (RD and GLES3) stored a light's version in its atlas slot only on the
branch where the light does not want to move. A light whose slot is not the size its coverage wants
(`should_realloc`) and that finds no free slot of that size returned `should_redraw` with the slot's version stale:
after ONE change it redrew its whole shadow map every frame for as long as it waited, in a crowded atlas for good.
The patch stores the version in the slot it keeps before that return. Still in upstream `master` and `4.7` as of
2026-11-14; engine commit `6ea121d9ff`, pushed. Found in the Starlight Arcade on the desktop (performance.md, "What
redraws the shadows"): ~3,000 shadow draws a frame with nothing moving, every light alone settling to 0.
Verified on the desktop with a Windows editor built from the branch (`d3d12=no accesskit=no`: their SDKs are not
installed here): the arcade autosave, `XENU_SHADOW_DIRTY_ATLAS` (every light dirtied once by a hair of shadow bias,
nothing moved), Godot's default quadrants: stock **4,151 shadow draws every frame from then on**, twice; patched
**0**, twice. Uniform quadrants: 0 on both.

The desktop runs the stock official engine, so the game ALSO lays the atlas out uniformly
(`QualityManager.UNIFORM_SHADOW_QUADRANT`), which never reaches that branch; with this patch the Quest could go back
to Godot's default quadrants and their bigger top slots. Every engine built at the pin carries it.
