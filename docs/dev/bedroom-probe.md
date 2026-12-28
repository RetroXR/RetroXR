# §2b — the bedroom's saved visual probe

Moved verbatim out of `CLAUDE.md` on 2026-09-18; `CLAUDE.md` keeps the summary and links here.

### 2b. The bedroom's saved visual probe

`RetroXR/DevTools/models/bedroom_probe.tscn` — do NOT hand-roll another one. It carries the
still framings for that room (overview, bed, desk, window, TV corner, bookcases,
wardrobe, light switch, `blind_close` for the blind's slats from below) plus a flythrough: 360 deg in place at the room centre,
then a lap walking forward round a circle sized to clear the furniture.

```bash
"$godot" --path RetroXR --resolution 320x240 --position 20,20     res://DevTools/models/bedroom_probe.tscn -- --mode=stills      # or flythrough, both
```

Windowed, not `--headless` — the dummy renderer returns a blank image. PNGs land
in `res://probe_out/` (gitignored). Encode a flythrough at 24 fps with imageio and
**pass `-crf 24`**: the default quality puts an 11 s clip at 21 MB, CRF 24 at 2 MB
with no visible difference.

It forces the ceiling-light energy to 0.6 on purpose. The scene authors 1.2 and
`QualityManager._adjust_lights` has not run that early, so a naive probe renders
the room brighter than any player sees it.

**The headset's baked shell lighting** (`DevTools/room/bake_shell_gi.gd`) is judged with
`-- --mode=stills --shell-unshaded --empty-room`, plus `--lights-off` for the other
volume. `--empty-room` drops the PlayerRig so the saved slot is not restored, because its
tables and TVs stand in front of the corners being judged. The baker strips the rig for
the same reason: the first bedroom bake ran with a slot restored and baked that slot's
furniture into the walls as blocky blue shadows. The baker also inherited the saved
time-of-day lever, which a headset wall never follows, so it now pins the authored dusk
(`-- --time=0..1` to choose another time).

**The closet door** (`VRDoor`, `doors.md`): `--stills=closet` renders only that framing
(`--stills=a,b` takes any list), `--door=<deg>` stands every VRDoor that far open first
(0 = shut and latched, through the restore path a save takes), and `--door-sweep=N`
saves `closet_000.png`… as the door turns 0 -> 95 deg, for an mp4 of the swing.

**Path traced** (NVIDIA's engine fork, `nvidia-rtx.md`): `-- --pt=on` turns the game's Path Tracing on (without saving
prefs) and renders through the ROOT viewport, the only one the tracer and its DLSS denoiser run on, so run it at
`--resolution 1000x750`; each still waits until the tracer's frames are final. `--out=<dir>` writes elsewhere. Traced, the
globe and the sun have their real sizes (the fan's blades throw a soft shadow on the ceiling), and the walls' painted
corner shading, the fake bounce lights and the posters' own glow are off (`nvidia-rtx.md`, problems 11 and 12).

**What moves by itself** (`--clip=N`): N frames of each `--stills=` framing from a still camera, saved
`<shot>_0000.png` on. Run it with `--fixed-fps 48` and encode at 24. `--time=0..1` sets the time of day first and
`--blinds=<drop>,<tilt>` the blinds.

### Dust in the window's sunlight (2026-12-22)

`SunDust` (`Scripts/Objects/room/sun_dust.gd`, `Shaders/sun_dust.gdshader`; the scene's `SunDust` node) is 600 specks in
one additive draw. The vertex shader drifts, turns and lights them, so nothing runs per frame. A speck is lit only
inside `WindowSun`'s cone AND on a line from it through the window's hole below the blind (what comes between level
slats is `WindowBlinds.slat_leak()`); one out of the light collapses to a point and covers no pixel. Dust throws light
on, so it is brightest looking toward the window. `WindowBlinds.daylight_changed` tells it about the blinds and the time
of day; from blue hour on, or behind shut slats, it is hidden. A speck is never drawn under 1.4 px of radius (smaller
ones shimmer) and is dimmed for what that adds.

`window_z`, `opening` and `box` are measured off this room's window: `sun_dust_tests` checks them against the scene's sun
and blinds. There is no haze on purpose: a visible shaft is blended fill over half the view. Look:
`bedroom_probe --stills=dust,dust_side`. **OWED: its GPU cost on a Quest** (a sweep step `{"label": "dust", "hide": ["SunDust"]}`)
and how it looks in a headset.

**Overwriting a texture in place needs a reimport.** A game run keeps serving the
cached `.ctex`, so two successive recolours of the bed's atlas appeared to do
nothing at all. Run `--editor --quit` between the overwrite and the render.

### Quest bedroom lighting comparison

**A desktop with Shadows off uses these lightmaps too** (2026-12-24, live): `chicago-high-rise.md`, "Shadows off".

**The lightmaps are the default on a headset since 2026-12-21** (`ShellLighting.use_bedroom_maps`): the walls, floor
and ceiling read one 2D lightmap where they read two 3D volumes and a normal map. `--bedroom-volume` puts them back
on the volume, and so does a sweep step `"bedroom_volume": true`. A wall that no longer matches its bake stays on the
volume with a log line, and `prop_lighting_tests` `maps/` fails.

Regenerate `Scenes/baked/bedroom_maps.res` after editing the bedroom shell or rebaking
its two GI volumes. The probe reads the authored geometry before it enters the tree.
It projects the existing lighting and corner shading onto UV2 and keeps the tiled
albedo and carpet AO separate. Both atlases are 512 square, with 18 samples per
metre and linear filtering. The RGBA8 texture stores the square root of irradiance
divided by two. The baker rejects peaks over 4. Fine normal-map relief is omitted
on the mapped shell.

```bash
"$godot" --headless --path RetroXR res://DevTools/models/bedroom_probe.tscn -- --bake-maps
"$godot" --path RetroXR --rendering-method mobile --xr-mode off --disable-vsync \
  res://DevTools/models/bedroom_probe.tscn -- --shell-unshaded --stills=overview,desk \
  --bench --bedroom-volume --vertex-props
```

Drop either flag to test the parts separately. Drop both for the reference. Add
`--lights-off` to verify switching. PC timings cover the still viewport only.
For the Quest, use the existing `vrsprobe.cfg` mechanism with the bedroom loaded.
Keep the headset stationary. The first step warms both pipelines. Repeat the last
three steps to check drift. Each step restores the reference before the next baseline.

```json
{
  "no_governor": true, "boot_eye_buffer": 1.75, "boot_msaa": 1,
  "boot_foveation": 3, "boot_glow": false, "after_sec": 16, "frames": 120,
  "sweep": [
    {"label": "warm", "bedroom_volume": true, "vertex_props": true},
    {"label": "volume", "bedroom_volume": true},
    {"label": "props", "vertex_props": true},
    {"label": "both", "bedroom_volume": true, "vertex_props": true}
  ]
}
```

### Quest 3 results from 2026-12-20

These lightmaps took their tiling UV from the vertex stage, which is what made them slow (see "A furnished bedroom"
below); the shipped shader does not. Vertex GI on props remains opt-in. The headset save drew 116 calls and 32,193
primitives in the measured view. Nineteen shell meshes and 13 prop materials
switched. These are medians of four 120-frame means, each following a fresh
baseline. Positive deltas mean slower. The delta column uses the paired samples.

| Variant | Reference GPU ms | Variant GPU ms | Paired change in ms |
|---|---:|---:|---:|
| 1024 RGBH lightmaps | 14.32 | 16.63 | +2.32 |
| Vertex GI on eligible props | 14.29 | 14.26 | -0.07 |
| RGBH and vertex GI | 14.29 | 16.64 | +2.38 |
| 512 RGBA8 lightmaps | 14.10 | 17.12 | +3.05 |
| RGBA8 and vertex GI | 14.10 | 17.05 | +2.96 |

The stock bedroom path wins over both atlas implementations. This measures the
whole mesh and material substitution. It does not isolate texture format, sorting,
or shader arithmetic. The prop result is inside the room's measurement noise.
The debug build used the patched db2b66ff9 engine installed locally. The newer
b62142ece pin changes release shutdown. VrApi reported SF=1.75 and Fov=3.
The timings exclude the warm-up step and a discarded run with a shader load error.

With geometry left visible, hiding WindowSun saved 0.47 and 0.45 ms after
warm-up. Hiding the wash light saved 0.86 and 0.51 ms. These are separate
comparisons. Hiding all three lights also changed the bound volume to the off
state, so that result cannot isolate lighting arithmetic. Hiding the 71 meshes
with per-pixel StandardMaterial3D saved 2.16–2.83 ms across three sessions but
removed 63 draws. Do not treat that as the saving from a shader change.

The visible-material census **before** hiding anything counted 15 distinct
materials skipped solely for surface overrides and six solely for material
overrides. Count with a standalone
`{"shading_census": true}` step since a hide in the same step runs first.

### Mobile room lighting

The bedroom's PropLighting node lists four authored overrides in
`static_bake_materials`. Mat_trim covers 12 window pieces, 12 baseboard
pieces, the closet shelf and rail. Mat_tod_plate covers the fixed backplate
of the time lever. Mat_tod_arm and Mat_tod_ball cover the arm and knob.
The mobile lighting path translates each material once and shares it
across the matching surfaces. On desktop
the original materials remain active, even with the Mobile renderer selected.
The developer flag `--shell-unshaded` explicitly previews the headset path.

With a valid bake, PropLighting removes the room's Light3D instances from the
rendering scenario. Their logical state still drives switches and bake updates.
The same rule applies to lights and props added after startup, including mods.
Preview subtrees marked to skip conversion and separate worlds are excluded.
Supported opaque surfaces use the baked volume. An opaque override keeps its
own StandardMaterial3D on the surface, because scripts hold it, compare it and
repaint it. The renderer draws it with the prop shader instead
(`RenderingServer.material_set_shader`, the shader's `NATIVE_PARAMS` variant).
The engine pushes the material's properties by name, so a repaint still
arrives. Until 2026-12-21 these overrides were only made unshaded. They showed
their raw color, and the light gray GameCube plug glowed white in the dim room.
The engine puts its own shader back when a feature is switched on the material,
and sends no signal, so PropLighting looks at emission every frame and at
transparency, culling and normal mapping every 0.25 s. A lit lamp keeps the
engine's shader for its glow. A surface the prop shader cannot draw
(transparent, triplanar) is still unshaded. Vertex colors are drawn since 2026-12-24
(`VERTEX_COLOR`, a variant only the materials that use them pay for): shading painted
into a mesh's vertices kept its material off the bake at its raw color, and the
burgundy bean bag was pink on a Quest. Native emission and custom shaders can still
produce their own effects. A visible light node in a probe log therefore
doesn't imply a real-time light pass. The shading census counts material
entries and can include both an override and its active surface.
A kept material on the bake is counted as "on the bake", not as lit.

Run `godot --path RetroXR --xr-mode off --rendering-method mobile res://Tests/prop_lighting_tests.tscn`
with a display to exercise the renderer. The test samples an ordinary lit
shader with ambient lighting disabled before conversion, after conversion,
after toggling a light and adding another, and after teardown. Headless runs
cover material and node lifecycles but skip pixel readback.

On 2026-12-21 a PC check loaded 2,044 imported model scenes and 198 text
scenes from the locally installed mod archives. It copied 23,484 directly
declared mesh instances and their materials into a running test room.
No non-emissive native surfaces remained lit. The 324 native emissive
surface entries kept their material modes. This checks mesh conversion,
including repeated assets and LODs. It doesn't exercise every mod script.

The Quest 3 bedroom save on 2026-12-21 reported zero native lit entries
in both counts, down from 51 on 42 nodes. At 1.75×, 2× MSAA, High foveation
and governor off, the median of twelve 150-frame GPU averages was 12.75 ms
with 116 draws and 32,193 primitives. The prior 13.51 ms trim result below
was from a separate session. This is a stationary comparison, not a paired
measurement of the room-wide change. The debug APK used patched engine
`db2b66ff9` because the pinned `b62142ece` binary was unavailable.

### Window and exterior

The mobile bedroom composites glass in the foreground, backdrop and sky
shaders. The eye ray intersects the two fixed sash planes to sample the dust.
The glass colour blends before tone mapping, so expect small differences
around bright highlights. Desktop keeps the two transparent quads.
For a paired comparison, use a `{"label":"panes","separate_glass":true}`
sweep step, discard the first pair and repeat. The step restores the panes
and turns off the combined glass for its duration. Check the `window`,
`window_side` and `blind_close` stills with `--shell-unshaded --bench`.

The street meshes use the padded opening as their mobile culling bounds.
Keep the depth offset when changing these bounds. Without it, near-first
sorting drew the exterior too early, taking the Quest 3 view to 14.99 ms.
With a PC camera at the window still position, turning to yaw 95° or 135°
culled all three or two remaining street draws. Yaw 0°, 25° and 70° kept
all visible layers. The room walls must enclose the rest of the exterior.

On 2026-12-21 hiding glass and street together saved a median 0.79 ms
over three pairs on the previous lighting build. That is a visibility
test, not the expected saving from a shader change. Reducing street LOD
bias to 0.025 saved only 0.05 ms over five pairs, so geometry stays unchanged.

With the corrected sort offset, the Quest 3 at 1.75×, MSAA 2×, High foveation
and governor off measured 12.30 ms combined and 12.57 ms separate. Six
145-frame pairs after warm-up saved 0.25, 0.33, 0.23, 0.68, 0.26 and 0.29 ms
(median 0.275 ms). Draws fell from 116 to 114. Both arms used the window
bounds and the same street geometry. This measures a single headset view.

### Prop highlights on Quest 3

On 2026-12-21 the same headset save drew 114 calls and 32,189 primitives
at 1.75×, MSAA 2×, High foveation and governor off. Temporary shader swaps
covered 45 materials, including five with metal. Each step followed a fresh
baseline. An unchanged shader swap served as the control.

* Sharing the fifth-power Fresnel term, reusing the normal/light dot product
  and dropping a second view normalization measured 12.29 ms versus 12.27 ms
  for the original. Across eight 190-frame pairs after warm-up the median
  paired change was 0.03 ms slower. The unchanged control varied by up to
  0.11 ms in either direction.
* A separate 105-frame sweep tried compiling out the metal path on the 40
  non-metal materials. Its median change across six pairs was 0.01 ms slower.
* Removing reflections and highlights altogether saved 0.37 ms in that
  shorter sweep. This also removes the sheen that makes dark consoles legible
  and the reflection that gives metal its colour. Keep the original shader.

These are stationary bedroom measurements. For close-up comparisons use
`DevTools/models/sega_dark_probe.tscn -- --empty-room --shell-unshaded`.

### Bedroom wall, carpet and ceiling shader

On mobile, `BAKED_SHELL` compiles out the four-light fallback for the
bedroom's three covered materials when both switch states have loaded.
Daylight tint, contact shadows, texture projection, carpet AO and normal
mapping still use the same code. As a runtime shader it appears under
`runtime` in a material census. Other rooms keep their existing shaders.

Use `{"label":"full","full_shell":true}` for a sweep step that restores
the general shader on the same meshes with the same GI textures. Discard
the first pair to warm the pipeline. Negative savings mean the specialized
shader was faster. Include steps with just a label as timing controls.

In an exploratory Quest 3 sweep on 2026-12-21, moving projection and contact
coordinates into the vertex stage cost 3.99 ms per frame. Removing normal
mapping from that version still cost 3.19 ms. Neither variant shipped.

In the final Quest 3 debug build, eight 150-frame pairs after warm-up
measured 11.09 ms general and 10.93 ms specialized in one stationary view.
Paired savings were 0.11, 0.27, 0.59, 0.18, 0.13, 0.17, 0.04 and 0.15 ms
(median 0.16 ms). Four controls had a median difference below 0.01 ms.
Both arms used 1.75×, MSAA 2×, High foveation, governor off, 114 draws
and 32,189 primitives. Compare within the run because absolute timings
shifted between sessions.

### Custom shaders on the bake

A custom lit shader (a page, a cord, a disc, a reflective LCD) had only the ambient once the room's lights were
detached, so in 0.20.0-beta.1 a magazine stayed dark with the lamp on. The ones in `PropLighting.BAKE_SHADERS` are now
drawn by a variant: the same code, unshaded, with a call to `room_bake.gdshaderinc` at the end of `fragment()`. The
object keeps its own ShaderMaterial and only the renderer's shader under it changes, so scripts can go on comparing and
setting it. Shadows and a custom `light()` (a disc's rainbow from a lamp) are not drawn.

- A new lit shader for something in a room goes in `BAKE_SHADERS`. A mod's own shader is not touched.
- A script that swaps a kept material on an object already in the room calls `PropLighting.material_changed(mesh)`.
- `room_bake.gdshaderinc` prefixes every name with `rb_`: a parameter may not shadow a uniform of the shader it joins.

`prop_lighting_tests` `custom/` renders each one lit and dark. It needs a window, so CI skips it.

### Screen Light on the bake

A `ScreenCastLight` is a Light3D, so it reached nothing once the lights were detached. `ScreenCastLight.publish`
now gives the two screens that light the most, as seen from the camera, to `screen_glow.gdshaderinc` as global
uniforms, and the prop shader, the custom shaders' bake and the bedroom's shell add them. One beam a screen, fading with the
squared cosine off its axis (a cone's edge showed as an oval on the wall), in the
picture's mean color: no left and right, no highlight, no shadow. The Screen Light switch still starts off on a
headset. Close to a set it is softer than the real lights were (`SG_SOFTEN`, and no nearer than half the picture's
diagonal), or white paper burned out.

Quest 3, 2026-12-27, bedroom, one pose, no core running, plugged in with the GPU level fixed at 4, eye buffer 1.0,
2x MSAA, mean of four runs of 150 frames:

| Screen Light | GPU ms |
|---|---:|
| off | 4.55 |
| compiled in, no screen lit | 4.91 |
| one screen | 5.34 |
| two screens | 6.60 |

So the switch takes the code out: `ScreenCastLight.compile_glow` writes the define in `screen_glow_switch.gdshaderinc`
and every shader that includes it recompiles. Flipping it holds a frame for 0.4 to 0.7 s, 1.3 s the first time. Focus
Mode only darkens the screens and recompiles nothing. A room's own TV counts as a screen: leave it out when timing one.

Tried and taken out, 2026-12-28: `mediump` from the offset on in `screen_glow.gdshaderinc`. Same setup, six runs of 120
frames, full against half: one screen 5.33 and 5.37 ms, two 6.31 and 6.51, the ranges overlapping. The compiled shader
was not looked at, so whether the driver used 16-bit registers is not known.

The squared cosine costs what the cone did: bedroom, two screens, six runs of 100 frames, 5.70 ms against 5.73. The one-screen
runs were disturbed by shaders still compiling in the background: let `[ModelWarmer]` finish before timing.

The Chicago High-Rise's and the Starlight Arcade's own shells take it through `screen_glow_wall.gdshaderinc`, in the
unshaded `baked_surface` only: a desktop's shadowed shell does not. In Chicago a screen past the wall between the two
rooms does not count for a room's shell (`glow_side`); on doors and props it still does. The balcony's snow takes none.

Quest 3, 2026-12-28, engine 82e1cd91a8, same setup but foveation 3, lights off, six runs of 100 frames, GPU ms:

| Screens | Chicago, props only | and walls | Starlight, props only | and walls |
|---|---:|---:|---:|---:|
| off | 3.33 | | 2.40 | |
| one | 3.37 | 4.20 | 2.47 | 3.45 |
| two | 3.60 | 5.43 | 2.46 | 4.68 |

### Historical trim comparison

The following comparison predates the room-wide change. The probe step
`{"label":"original","realtime_trim":true}` restores the authored overrides
but leaves room lights detached in current builds.

On 2026-12-20 the Quest 3 at 1.75×, MSAA 2× and High foveation with the
governor off measured 13.94 ms real-time and 13.51 ms baked (medians of six
150-frame averages per arm after warm-up). The paired savings were 0.44,
0.41, 0.63, 0.41, 0.46 and 0.40 ms. The unchanged control differed by 0.01 ms.
All steps kept the same three lights, 116 draws and 32,193 primitives. The
headset census went from 78 to 51 per-pixel StandardMaterial3D entries. This
is one stationary view of the headset save, so other views and mobile devices
need their own timings.

## A furnished bedroom on the Quest 3 (2026-12-21)

The numbers above are for the bare room (114 draws). This is a player's saved
bedroom with 19 objects (GameCube, Pico, four GBAs with their leads, a TV, all
off): 293 draws, 193k primitives. 1.75x, MSAA 2x, High foveation, glow off,
governor off, GPU at 640 MHz. Six paired 150-frame steps each, shuffled; every
step has its own baseline. The controls moved by at most 0.08 ms.

| Step | Median change in GPU ms |
|---|---|
| `subsampled` | -1.76 (-1.18 to -2.70) |
| `bedroom_maps` + `maps_fragment_uv` | -0.71 (-0.58 to -0.79) |
| `bedroom_maps`, UV per vertex | +2.26 |
| sharpening 0 / 1 instead of 2 | -0.11 / -0.05 |
| cords hidden | -0.29 |
| all spawned objects hidden | -4.92 |
| kept materials flat (`kept_unshaded`) | -0.19: what lighting them costs |
| foveation Off / Medium | +5.88 / +1.47 |
| foveation Max | 0.00 (Meta has three levels, so Max is High) |
| MSAA off | -0.19 (-0.47 to +0.77) |

* **The lightmaps were slow because their UV came from the vertex stage.** The
  same lightmaps with the UV worked out per fragment beat the volume.
* **The room sits on the 72 Hz limit.** From launch `VrApi` read 67-70 fps with
  3-7 stale frames a second, and `CPU&GPU` near 43 ms.
* **Remaking the eye images made it faster and it stayed so**: 14.86 ms over four
  controls, 13.54 after a step to eye 1.8 and back with nothing else changed, and
  72 fps with `CPU&GPU` near 27. Why is not known. It may be the images, or only
  the frame loop catching up once a cheaper frame let it.
* With subsampling on from launch the room held 72 fps at 12.08 ms, and the
  lightmaps took a further 0.67. Head height differed between launches, so do not
  subtract one launch's numbers from another's.
* By kind, subsampled on (one 200-frame sample each, baseline 12.04): seven
  systems 1.04 ms, four GameCube-GBA leads 0.52, the TV 0.51, the table 0.46.
* No game was running, and nobody has looked at the subsampled image in the
  headset; the screen captures show no damage.

**What came of it (2026-12-21, cause found 2026-12-22).** The lightmaps are on, with the UV per fragment only. A
player saw the view flash black, and subsampled eye images were blamed and switched off. **They were not the cause:
plain images blink as well.** The cause is the engine patch behind `render_directly_to_target`: under MSAA it resolved
an RGB10A2 buffer into the headset's RGBA8 sRGB image, and Vulkan requires the two formats to match
(`VUID-VkSubpassDescription2-externalFormatResolve-09339`, found with the validation layer in a test APK). It shows
only with direct drawing, foveation AND MSAA all on; why foveation matters is not known.

The fix is the engine patch `direct-msaa-format` (engine-patches.md), in `ENGINE_COMMIT` since 2026-12-22; an older
engine blinks. Black frames per set of eye images, Quest 3, five sets a launch:

| build | launches | sets with black frames |
|---|---|---|
| same APK, format fix off | 3 | 13 of 15 |
| format fix on | 6 | 0 of 30 |
| engine with no test switches: plain, subsampled (3), 4x MSAA (2) | 6 | 0 of 30 |

Subsampled images re-measured on the fixed engine, 2x MSAA: about 12.2 ms on against 15.2 off, **3.0 ms saved**
(six swaps over three launches). The 1.76 ms above was taken with black frames in it; use this one. They are
on by default again, with glow off. A sweep times frames and never sees a black one, so film the screen
(`screenrecord`) and count the black frames too: `VrApi` read a steady 72 fps throughout.

`"subsampled": false` in `vrsprobe.cfg` or in a sweep step switches them off; `"bedroom_volume": true` is the
lightmaps' control arm. Not measured: a Quest 2, a game running.
