# NVIDIA path tracing and DLSS (desktop, experimental)

NVIDIA's Godot fork (github.com/NVIDIA-RTX/godot, branch `nvidia-pt-dlss`) adds a
hardware path tracer and DLSS (Super Resolution + Ray Reconstruction) through
NVIDIA Streamline. RetroXR offers both in the GRAPHICS tab **only when it runs on
that engine**: the shipped build is stock 4.7.2 and never shows the rows.

## What the fork is

- **4.8-dev, not 4.7.** `nvidia-pt-dlss` is 4.7-stable + upstream master + two
  squashed commits: `9b854bebc2` "NVIDIA: Dependencies" (Streamline 2.10.0 headers,
  glslang/re-spirv/spirv-reflect patches) and `49a825dc52` "NVIDIA: Pathtracer +
  DLSS" (~36.6k lines). There is also `backport/nvidia-pt-dlss-4.6.3`; no 4.7.
- **Forward+ only, Vulkan or D3D12, Windows only for DLSS** (`use_streamline` is
  forced off elsewhere). Nothing for the mobile renderer, so never the Quest.
- **No stereo.** Neither the path tracer nor DLSS has multiview; DLSS keeps one
  viewport handle per Godot viewport. PCVR stands both down, as Render Scale is.
- Cherry-picking `49a825dc52` onto `retroxr-4.7.2` conflicts in 15 files (it leans
  on 4.8-dev renderer APIs); merging the branch conflicts in 22. Not attempted.

## Building it (2026-11-12)

The test checkout is `~/godot-rtx`, a `git worktree` of `~/godot`, on branch
`nvidia-pt-dlss-retroxr` = NVIDIA's branch + one fix of ours (below). **Since 2026-12-18 it is branch `nvidia-pt-dlss-retroxr-4.8`, rebased onto
`retroxr-4.8` at 4.8-stable** (the NVIDIA merge redone on `b62142ece6`, the old tip tagged
`backup/nvidia-pt-dlss-retroxr-4.8-pre-rebase`; redone again 2026-12-24 on `9a64e184a3`, tip `6dc9739eee`, the old one tagged
`backup/nvidia-pt-dlss-retroxr-4.8-on-b62142ece6`; `retroxr-4.8` at `9ef82cdc83` merged in 2026-12-30, tip `6ba2b13d7b`: the Windows editor builds and the path-traced bedroom loads whole), and a fresh worktree builds with `~/godot`'s `bin/build_deps` linked in
(a directory junction) instead of the two install scripts. Its `bin/` holds the Streamline 2.14.16 SDK's `bin/x64` DLLs,
each signed by NVIDIA Corporation. `~/godot` and
its Quest build stay on `retroxr-4.7.2`, untouched.

```bash
cd ~/godot-rtx
python misc/scripts/install_accesskit.py           # a fresh checkout has neither
python misc/scripts/install_d3d12_sdk_windows.py
~/.local/bin/scons.exe platform=windows target=editor -j18     # ~12 min cold
```

**CI builds the engine by hand** (2026-11-26): `.github/workflows/engine-rtx.yml` (Actions > engine-rtx > Run
workflow, `ref` default `nvidia-pt-dlss-retroxr-4.8`, `targets` editor / template_release / both). It checks out
**RetroXR/godot** at that ref, so the branch must be pushed there first, and uploads `godot-rtx-windows-<commit>`:
the exes plus the DLLs `Tools/package_rtx.py` fetches. Until 2026-12-26 it still called `install_winrt.py`, which 4.8
does not have, so it had never built the 4.8 branch. The game on this engine is release.yml's ("In a release", below).

**Runtime DLLs are not in the repo.** The engine `LoadLibrary`s `sl.interposer.dll`
from beside the executable; without it DLSS silently does not exist. Copy
`bin/x64/*.dll` from the Streamline SDK release matching the headers' MINOR
(`sl_version.h` 2.14.16 -> `NVIDIA-RTX/Streamline` release `v2.14.16`, 276 MB zip; 2.10.0 -> `v2.10.3`
before 2026-12-04)
into `bin/`. Streamline verifies NVIDIA's signature on each and logs it.

**The DLSS model DLLs are NVIDIA's own SDK's, newer than Streamline's** (2026-11-12): `nvngx_dlss.dll`,
`nvngx_dlssd.dll` (Ray Reconstruction) and `nvngx_dlssg.dll` in `bin/` are **310.9.16** (the DLSS 4.5
generation, second-gen Ray Reconstruction), from `github.com/NVIDIA/DLSS` tag `v310.9.16`,
`lib/Windows_x86_64/rel/` (signature checked: NVIDIA Corporation). Streamline 2.10.3's bundled 310.5.2 are kept in
`bin/dlss-310.5.2-backup/`. The interposer stays 2.10.3 (the engine's headers); the driver loads its own Streamline
plugins over the air (2.14.16 here, `C:/ProgramData/NVIDIA/NGX/models/sl_*`). Which DLL is really in use is read
off the running engine's modules (the child `godot.windows.editor.x86_64.exe`, not the console wrapper), never the
log: Streamline does not log the `nvngx` it opens. RetroXR sets no DLSS preset (Streamline's default).

**Streamline 2.14.16 (2026-12-04, engine `3f044bbf65` on `nvidia-pt-dlss-retroxr-4.8`).** The headers are
the release's stock `include/` with the one edit the 2.10 copy carried: the `[[deprecated]]` on the
`PFun_slSetTag` alias in `sl_core_api.h` stays commented out. Every DLSS / DLSS-D preset kept its value,
so the engine compiles unchanged (its Super Resolution presets count up from F, which 2.14 calls
deprecated; RetroXR sets none). The 2.14.16 SDK bundles the SAME DLSS models, 310.9.16, byte for byte,
so the overlay above is now a no-op. Checked on the RTX 5070 with a throwaway project: plugins load and
verify, DLSS and Ray Reconstruction report available, frames render in `SCALING_3D_MODE_DLSS`. The same
run with the 2.10.3 DLLs beside the exe came out identical: the runtime takes either header version, and
the driver's own over-the-air plugins are loaded either way, so only the modules list says which ran.
DLSS 5 ("3D-guided neural rendering") is in no public Streamline release yet.

## Our fix on top: `4bdd1f149b`

`scene_depth_fetch()` (the new `SCENE_DEPTH` built-in) built a `sampler2D` from
`depth_buffer` in multiview DEPTH variants, where it is a `texture2DArray`, so
every multiview depth variant failed to compile and the process then crashed in
deep recursion. Any project with OpenXR enabled compiles those variants even on a
flat desktop; NVIDIA's own samples have XR off. Guard is now plain
`USE_MULTIVIEW`, as the mobile renderer already had it. Worth sending upstream.

## Running RetroXR on it

The project imports clean under 4.8-dev (no script/shader errors) and every
GDExtension built for 4.7 loads. **Never open the real checkout with it** -- the
editor converts project files. Test from a copy:

- `~/RetroXR-rtx` is a DETACHED git worktree of this repo (`git worktree add
  --detach ~/RetroXR-rtx master`; refresh with `git -C ~/RetroXR-rtx checkout --detach
  master`). Its only local edits are test scaffolding, visible in `git diff`:
  `project.godot` gets `config/use_custom_user_dir=true` +
  `custom_user_dir_name="RetroXR-rtx"` (so `user://` is `%APPDATA%/RetroXR-rtx`,
  seeded from the real one minus caches), the `RtxShot` autoload
  (`RtxShot="*res://DevTools/perf/rtx_shot.gd"`) and `pathtracing/max_transparency_layers=0`. Never carry those,
  or the `.import` files the 4.8 editor rewrites, to master. GDExtension binaries,
  `.godot/` and mod packs are gitignored: copy them in. A plain copy (the first
  attempt) drifted, and runs before the user dir was set read AND wrote the
  player's real saves and prefs.
- `DevTools/perf/rtx_shot.gd` (in the repo since 2026-12-04, an autoload in the copy only; it lived
  untracked in `~/RetroXR-rtx/RetroXR/rtx/` until then): `RTX_SHOT=secs,...` saves
  the root viewport and logs luma, fps and the environment; `RTX_ENV=k=v,...`
  changes the environment at 30 s (`tonemap exposure ambient glow debug`);
  `RTX_ROOM=<id>` changes room at 12 s; `RTX_DUMP=1` lists the room shell's meshes;
  `RTX_LOOK=<name>` puts a camera before a spawned object and `RTX_HOVER=<name>`
  shows its hover highlight (35 s); `RTX_NO_DLSS=1` drops to bilinear at 30 s.
- Never judge it with `--write-movie` or `--fixed-fps` (bug 2 below).

## The GRAPHICS rows (`QualityManager`, `graphics_view.gd`)

- **Upscaler** FSR 1 / DLSS, shown when `supports_dlss()`: Forward+, no XR, the
  engine has `Viewport.SCALING_3D_MODE_DLSS`, and the `Streamline` singleton's
  `get_capability(DLSS)` is true (it is false without the DLLs or an RTX card).
  DLSS clamps Render Scale to 1.0 (DLAA): above that the engine only downsamples.
- **Path Tracing** on/off, **Bounces** 1-8, **Samples per Pixel** 1/2/4, shown
  when `supports_path_tracing()`: Forward+, no XR, `Environment` has
  `set_pathtracing_enabled`, and the device has `SUPPORTS_RAYTRACING_PIPELINE`.
- **The path tracer always brings DLSS with it** (`effective_dlss()`): its
  denoiser is Ray Reconstruction, which runs only inside the DLSS pass. Without it
  every frame is raw one-sample grain (measured on a Cornell box).
- It is set on each room's own `Environment` in `configure_environment`, like AO.
- Every `SubViewport` gets `use_pathtracing = false` (`_keep_raster`): one that
  shares the room's world (Game Boy Camera lens, thumbnails) would otherwise run a
  whole path-traced frame of its own with no DLSS pass to denoise it.
- Every property and constant of the fork's is reached BY NAME (`set()`,
  `ClassDB`) so the scripts parse on stock 4.7.2. `quality_tests rtx/` holds on both.
- Prefs `path_tracing pt_bounces pt_samples dlss` are kept on any engine.

## Measured (RTX 5070 Laptop, 1280x720)

| scene | raster | path traced | path traced + DLSS 0.58 |
|---|---|---|---|
| Cornell box (`~/godot-rtx-test`) | 234 fps | 69 fps, grainy | 158 fps, clean |
| Bedroom (base game) | ~160 fps | -- | ~161-165 fps, correct |
| Starlight Arcade (mod) | ~84 fps (High) | -- | **white-out**, see below |

## Open problems

1. **Pre-lit rooms blew out -- FIXED for the Starlight Arcade** (RetroXR-models `5e50d6a14`). Its shell
   bakes its light into `EMISSION` (`baked_surface_shadowed`), reads a light total from uniform arrays the
   tracer never fills (`ALBEDO` x80), and shadows with NEGATIVE twin lights culled to the shell, which a
   tracer does not honour: mean luma 0.92, white. Under `effective_path_tracing()` the mod swaps the shell's
   materials to `pt_surface` (real albedo; painted glow and the bake's own lamps, bright in the bake AND
   unsaturated, as emission), hides the twins and lets the
   shell cast; live through `QualityManager.path_tracing_changed`. 0.213 traced vs 0.225 raster. Its neon,
   EXIT letters, troffer lenses and tubes swap to `pt_emissive` (RetroXR-models `de4be8032`), and the guessed
   lamps are off (they lit the sign's white board into a blob). **Baked lighting is the Quest's only**: path
   traced, the shell keeps none of its bake (`bake_fill` 0, RetroXR-models `pt.bake_fill`), the tracer lights the
   room (0.089/0.112 vs 0.102/0.126 with 0.8 baked). An untraced desktop keeps the baked shell: it has no
   traced lighting to use. Any other pre-lit room needs the same. **The Chicago High-Rise has it** (2026-12-18,
   `chicago-high-rise.md` "Path traced": its shell `pt_surface`, its snow `pt_snow`, its lenses `pt_glow`, the desktop's
   lamps casting, the twins off).
   **Two tracer rules that cost a round each:** an `unshaded` material's ALBEDO is NOT light to the tracer (it
   is shaded as paint: write EMISSION, render mode shaded). **Since changed** (engine `be5cb04fb9`, 2026-12-18):
   `shade_local_surface` returns an unshaded surface's ALBEDO + EMISSION as its radiance, weighted by
   `emission_indirect` on bounces, so an unshaded picture (the Chicago city outside) is seen as itself AND lights the
   room; a pre-lit shell left unshaded would glow its bake into the props. EMISSION on a shaded material is still the
   way for a lamp; and the tracer does NOT fill uniform ARRAYS
   (`uniform vec3 palette[8]` read as zeros, so the tubes emitted black; use one uniform per slot).
2. **DLSS drew black under `--fixed-fps` / `--write-movie` -- FIXED** (engine `6596d3acd3`): `Main::iteration`
   returned before the marker that fetches Streamline's frame token, so every frame reused the first one.
3. **Hang entering a room -- FIXED** (engine `cf4c66767a`), path tracing on or off. Not NVIDIA's: upstream
   4.8-dev made the shader-cache load a pool group task (#119123), and a pool thread that queued a group then
   waited on it in `ShaderRD::_compile_version_end`, holding the version mutex. A group wait runs nothing
   itself, so a room of meshes starved the pool (cdb: 20/20 workers held or waited on version mutexes, the
   render thread blocked in `enable_group`, main in `push_and_sync`). A pool thread's batch now runs inline.
   5 of 6 launches hung before, 0 of 8 after. Stock 4.7.2 predates #119123. Capture recipe: attach cdb
   (WinDbg package, `amd64\cdb.exe -p <pid> -pv`) to `godot.windows.editor.x86_64.exe`, the CHILD of the
   console wrapper, with a `debug_symbols=yes` build.
4. **A material whose hit shader fails to compile drops out of the traced scene**
   (no fallback; sources dumped to `%TEMP%/rt_shader_hg*_closest_hit.glsl` +
   `.err.txt`). Engine commit `e7868a64a1` adds stand-ins for `dFdx`/`dFdy`
   (+Coarse/Fine, zero) and `textureQueryLod` (level 0, a MACRO: Vulkan GLSL refuses
   a sampler constructor as a call argument), as the fork already had for
   `fwidth`: 14 of RetroXR's 20 failing groups compile and the bedroom has none
   left. Still failing: `sampler2DArray` uniforms (the fork's bindless textures are
   2D only: the printer paper). `texture()`/`textureProj()` with a bias are now
   their Lod forms in hit shaders (engine `342d992bfa`, `function_renames_by_arity`), so only the
   `sampler2DArray` case is left. **The printer paper no longer meets it** (2026-12-24): while the room is traced
   `GbPrinter` wears the paper shader with `FLAT_STRIP` defined, which has no layers in it, and hands it the strip as one
   picture (`gb_printer_tests` "traced"). No material of the game's fails now (no `.err.txt` after the three rooms, a
   printer and the menu); a mod's could.
6. **Raster-only tricks are traced as solid geometry by default.** The hover
   highlight is an inflated overlay mesh (stencil mask + outline, `depth_test`
   disabled); at the default `max_transparency_layers` (4) every alpha-pass material
   is traced, so the overlay became a shell over the object and hid its labels. At
   0 the engine rasterises the alpha list over the traced image instead -- which the
   test worktree sets; RetroXR's `project.godot` does not yet.
7. **MSAA swallowed that overlay -- FIXED in RetroXR (`8f55d951`).** The tracer
   writes its image to the internal texture and the fork skips the colour MSAA
   resolve, but the transparent pass draws into `get_color_pass_fb()`, the
   MULTISAMPLED buffer when MSAA is on, which nothing resolves: a TV's picture (the
   CRT material writes ALPHA for its glass edge) and the hover outline vanished,
   DLSS on or off. `QualityManager.effective_msaa()` is off while path tracing
   (`quality_tests rtx/`). Proven by `RTX_LOOK=tv RTX_HOVER=tv` with the saved MSAA
   at 4x: screen, outline, labels and the VCR display all drawn, 165 fps. Upstream,
   the transparent pass should draw into the non-MSAA target under the tracer.
8. **Text printed on a blended decal was smeared by Ray Reconstruction -- FIXED in RetroXR (`63d527d1`).**
   The PS1 mod's "SONY"/"PlayStation" (an `ALPHA_DEPTH_PRE_PASS` surface over the shell) blurred to blobs
   path traced, at DLAA 100% too, while raster + DLSS 58% kept it sharp. The raw trace HAD the text; the RR
   diffuse-albedo guide (Viewport debug draw 29 on the fork) did not, because with
   `max_transparency_layers` 0 a blended surface is rasterised over the trace, and RR denoises away colour
   detail the guides do not explain. `PathTracedDecals` draws such materials (depth pre-pass, alpha from a
   texture, opaque colour) as alpha SCISSOR while the tracer runs -- opaque to it, so in the guides -- and
   puts them back after (`quality_tests decal/`). Glass and tints still blend: text on THOSE would still
   smear; the general fix is the engine's transparent pass writing the RR guides.
11. **The 90s bedroom's fake bounce lights are off while tracing** (2026-12-18, `QualityManager._sync_fake_bounce_light`):
   its `Dusk` fill and the globe's `FloorBounce` (`ShellLighting.SHELL_ONLY_GROUP`, the same two the headset's bake retires)
   cast nothing, so under a tracer that bounces for real they shone through walls on top of it. `visible`, only for a
   light it hid itself (a retired one stays retired), live with the switch; `quality_tests rtx/`. Measured with the
   player's slot (two cabinets, the desk; `bedroom_probe --pt=on`, globe 0.6 in both legs): traced with them on was raster's
   level (overview 123 / 120), off it is about a quarter darker (93) with the cabinets' and desk's shadows on the walls
   deeper: the honest traced room, as Chicago's and Starlight's are. Nothing else in the bedroom needed changing: its
   shell is `pbr_surface` lit by Godot on a desktop, and every material traced (no failed hit shader).
12. **A lamp or a screen that stands in for bounced light has to be told** (2026-12-24, all of it live with the switch,
   none of it on a headset or in the raster picture; `quality_tests rtx/`, `screen_cast_light_tests traced/`):
   - **A screen's glow** (`ScreenCastLight`) is a shadowless, wide light at the strength of everything a picture throws
     about a room. Traced it shone through the cabinet the set stands in and bounced: one TV on its blue screen turned
     Chicago's whole ceiling purple. Traced it casts, has a size (`TRACED_SIZE` of the panel's height) and keeps
     `TRACED_GAIN` 0.25 of its energy.
   - **A lamp's real size** is the `traced_size` meta on the light (`QualityManager.TRACED_SIZE_META`, m): the fan's globe
     0.07, the bedroom's sun 0.12, a decor lamp's bulb 0.03. A light with none is a point, and its shadows are cut with
     a knife. Never `light_size` itself: the raster shadow map turns to its slow soft filter for a sized light.
   - **Every lamp casts while traced**, whatever the Shadows setting says (that row is hidden then): with Shadows off a lamp
     lit through the furniture. A light in `no_shadow` still casts nothing.
   - **A poster's trace of emission is off** (`Poster._apply_glow`): a rug, which is a poster, glowed on a dark floor.
   - **`pbr_surface`'s painted corner shading is off** (the `path_traced` global): the bedroom had a dark band up every corner
     on top of the tracer's own.
13. **Every process of NVIDIA's starts its updater about 26 times** (`nvngx_update.exe`, ~30 MB each, from `slInit()`), a
   headless one too: a run of the suites left some 270 and the machine out of memory (2026-12-24). A headless process no
   longer starts Streamline (engine `main.cpp`); a windowed one still does it, from the over-the-air flags in
   `drivers/streamline/streamline_context.cpp` (`eAllowOTA | eLoadDownloadedPlugins`).
10. **A cold shader cache leaves surfaces OUT of the traced frame** (2026-12-18, Chicago): a surface is not traced
   until its hit group has compiled in the background (`_hit_group_ready`, counted as `RT_PENDING_SURFACES`), so a
   room's shell can be missing for a minute on the first run: the walls gone and what is behind them seen. Not a bug
   to chase: `RenderingServer.get_rendering_not_ready_reasons()` (the fork's, kept through the 4.8-stable rebase) is
   non-zero until frames are final; a probe must wait on it before judging a shot (`chicago_light_probe._wait_ready`).
   **The player never sees it (2026-12-26): `PathTracerHold` keeps the loading card up** until no surface has been left
   out for five looks in a row, counted once nothing else holds the card. QualityManager makes it only while the tracer
   is on; it joins every card that goes up (launch, room change) and puts one up when Path Tracing is switched on in a
   room. A surface whose shader FAILED would stay pending for good, so it lets go after 3 s with nothing compiling, and
   after 300 s whatever happens (`loading_overlay_tests` `tracer/`). An object spawned later can still miss for a moment.
   Measured on the RTX 5070 (editor build, bedroom, one run each), card up after the room was done: first launch 23-34 s,
   **the second 0.5 s**; switched on in a running room 34.5 s the first time. About 30 hit groups at ~1.5 s each, one after the
   other on one thread (`_build_pipeline_worker`; 47 s of driver time, part of it before the room is done).
   **Only NVIDIA's own disk cache keeps them** (`%USERPROFILE%/AppData/Local/NVIDIA/GLCache`, ~48 MB): with Godot's pipeline
   cache loaded (46 MB) and that one missing, the driver compiled all of them again (43 s) and reported no cache hit.
   So a driver update or a cleared shader cache costs the wait once more.
   **A scratch home needs `AppData/Local/NVIDIA/GLCache` made BEFORE the first launch**: the driver saves nothing on
   launch 1 without the folder, and launch 2 then looks as cold as the first (2026-12-26: that was read as the game's fault).
5. Godot 4.8-dev logs ~11k "causing RenderingServer synchronizations" warnings a
   run with RetroXR's separate render thread, raster or traced alike.
9. **The 3D menu tiles crashed the engine -- FIXED** (engine `74f4cceafe`, 2026-12-02, upstream's
   `1b414da560` cherry-picked). NVIDIA's branch was cut from 4.8-dev master before upstream fixed a
   use-after-return: `instance_geometry_get_shader_parameter_list` and
   `canvas_item_get_instance_shader_parameter_list` take an OUT pointer (`List<PropertyInfo> *`) but were
   `FUNC2C`, which off the render thread only PUSHES the call and returns. The caller's stack `List` is gone
   when the render thread runs `InstanceUniforms::get_property_list` and pushes into it: an access violation
   at `instance_uniforms.cpp:147` from `CommandQueueMT::_flush`. RetroXR reaches it through the 3D menu tile
   copies, which walk a copy's properties (a `GeometryInstance3D` lists its instance shader parameters)
   off the main thread (`MenuThumbBaker._save_twin`, "copied PowerCord: 4 parts"). Stock 4.7.2 has the fix
   (`c1bef1e2c4`, `FUNC2SC`: push and wait), which is why only the RTX build died. The release template
   died with nothing logged 20-30 s after launch, 3 runs of 3, right after a
   `Dumped failed shader … closest_hit.glsl` (problem 4, unrelated and not fatal); the safe thread model did
   not help, because a WORKER thread still pushes. With `74f4cceafe` the same v0.16.0 export, live 3D on,
   ran 180 s with the copy made. No other `FUNC?C` in `servers/` takes a pointer.

## In a release (2026-12-26; built by CI and run on the RTX 5070)

release.yml makes `RetroXR-RTX-windows-x86_64-v<ver>-experimental.zip` in jobs of its own, which no job of the release
needs, so they can fail or be slow without touching it:

- `engine-rtx` builds the template from **`Tools/engine/RTX_ENGINE_COMMIT`** (cached by it), with the shipped
  Windows template's flags. Moving the RTX engine means pushing the branch and writing its new tip there; it does not
  follow `ENGINE_COMMIT`, so a rebase here is a step of its own after an engine move.
- `windows-rtx` is the `windows` job's own steps (YAML anchors: edit them there) with that template, plus
  `Tools/package_rtx.py`: `prepare` gives the build its own user folder (`%APPDATA%/RetroXR-RTX`) and the splash, and
  `runtime` puts the twelve DLLs the engine asks for and NVIDIA's license texts beside the exe. The zip is a run artifact.
- `release-rtx` adds the zip to the release, **only while the repository variable `PUBLISH_RTX_BUILD` is `true`**.
  It is unset, for two things that are the owner's to settle: `LICENSE-EXCEPTION.md` lets RetroXR (GPL-3.0) be
  conveyed with Meta's libraries and no other proprietary one, so NVIDIA's need naming there (other people's
  contributions are GPL-3.0 too); and the RTX SDKs License wants NVIDIA told before a commercial release
  (supplement 4, https://developer.nvidia.com/sw-notification).

The splash carries the license's credit (7.1 b) in words, "NVIDIA RTX(TM)" and "This build uses NVIDIA DLSS", apart from
RetroXR's own mark (`gen_corner_splash.py`; 7.3 b forbids combining the two). An RTX install updates from the RTX
zip alone (`UpdatePlan.pick_asset(..., rtx)`, told by the `Streamline` singleton; `update_tests` `assets/`).

Checked on the RTX 5070 with the editor build and exactly those twelve DLLs: every Streamline capability the engine
asks about. **The game out of CI too** (release.yml run 51968448086, `publish=false`, every job passed): path tracing at
DLSS 67% in the furnished bedroom, right from 45 s to 170 s, a clean exit. That was its THIRD launch. The first, all caches
cold, was still on the loading screen and not answering Windows after about two minutes, when it was stopped; the second had
its room in about 35 s with the walls, floor and ceiling missing at 67 s (problem 10). **A cold first launch left to finish** (empty
scratch home, exe renamed; one run each, sampled every 5 s): with the DEFAULT settings (path tracing and DLSS off) the room is
whole at 58 s; with both already on, the room is up at 88 s and its walls, floor and ceiling come together at 120 s. The window
answers nothing for about 25 s of the first and 55 s of the second, from about 26 s in. Not checked: switching path tracing on
in a running room with a cold cache (expect the same missing walls), and Reflex and frame generation, which no setting turns
on. To run it apart from the player's own files, point
`APPDATA`, `LOCALAPPDATA` and `USERPROFILE` at a scratch folder laid out as Windows does (`AppData/Roaming`, `AppData/Local`;
problem 10 says why; the SECOND launch above was slow only for want of it).

## Making a release build by hand (2026-12-02; v0.16.0's was held for problem 9, fixed since)

What the v0.16.0 attempt did, so the next one starts here:

- `scons platform=windows target=template_release -j18` in `~/godot-rtx` (~25 min cold) gives
  `bin/godot.windows.template_release.x86_64.exe`; the engine-rtx workflow's `targets: template_release`
  does the same in CI.
- Export from a FRESH detached worktree of the release tag (`git worktree add --detach
  ~/RetroXR-rtx-release v0.16.0`, then `git submodule update --init --recursive`), never the main checkout
  or `~/RetroXR-rtx`. `Tools/build.py windows --target both` there. Edits, committed on the detached HEAD
  and tagged `v0.16.0-rtx` locally (never pushed: a `v*` tag runs release.yml), so the build stamp says
  `v0.16.0-rtx` and not `-dirty`: `config/use_custom_user_dir=true` +
  `custom_user_dir_name="RetroXR-RTX"` (4.8 writes user:// resources, menu tile copies among them, that
  4.7 need not read back; the data root is shared, a relocated one is not followed), and the
  "Windows Desktop" preset's `custom_template/release` pointing at the RTX template. Import with the RTX
  editor (`--import`, then `--editor --quit` twice: 0 errors), export, and check the exe names the
  template's commit. The export log's parse errors are DevTools probes and one test suite
  (`archive_safety_tests`: 4.8 rejects `char(0)`), none in the game.
- Beside the exe: every DLL in `~/godot-rtx/bin` (Streamline `bin/x64`, the three `nvngx_dlss*` held to
  engine-rtx.yml's SHA-256s, Godot's D3D12 DLLs), NVIDIA's two licence texts (DLSS/RTX SDKs from
  `NVIDIA/DLSS` at the DLSS tag, Streamline's `license.txt` at its tag) and a readme.
- **The DLSS licence (NVIDIA RTX SDKs License 7.1) wants attribution**: DLSS and the NVIDIA marks on the
  splash, the About box and the credits; naming NVIDIA as supplier on a website needs NVIDIA's written
  approval (7.1 a). The About tab's NVIDIA section (`SpawnMenuAboutView.NVIDIA_SECTION`, shown only when
  the engine has the `Streamline` singleton, `welcome_tests`) is the About/credits part; the splash has its
  credit since 2026-12-26.
- **The RTX build's boot splash is its own** (never master): `Tools/package_rtx.py prepare --root <rtx checkout>`
  makes it and sets it, with the user folder above.
- Asset name must NOT start `RetroXR-win-` (`UpdatePlan.pick_asset` takes the first such zip, so the
  updater could install the RTX build over the regular one): `RetroXR-RTX-windows-x86_64-<ver>-experimental.zip`.
- The desktop is often LOCKED for a background session: a screen grab is all black. Save the root
  viewport from inside the game instead.

Headset: impossible (no stereo). A shipped build would need the fork on 4.7.2 or
RetroXR on 4.8, and the Streamline DLLs (NVIDIA's licence) in the Windows package.
