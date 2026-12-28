# The Chicago High-Rise (the room `chicago`)

A one-bedroom apartment on the 37th floor over Lincoln Park in Chicago, at night, in a blizzard: a glass wall onto the park,
Lake Shore Drive and the lake, and a sliding door onto a balcony with the storm blowing past it. Built and baked in
RetroXR-models `rooms/chicago` from OpenStreetMap (credited in the About panel, ODbL). It was that repository's mod
`xenu.chicagotower` for a day and was never published, so there is nothing to migrate and no pack to refuse.

## Where it lives, and what is generated

| | |
|---|---|
| `Scenes/ChicagoHighRiseScene.tscn` | the room: `xr_init.gd`, the PlayerRig, the set, a two-gang switch plate, the bedroom's one-gang (`BedroomSwitch`), seven `WallOutlet`s. GENERATED |
| `Scenes/Objects/room/chicago_set.tscn` | the set alone (what the models repo's demo runs). GENERATED |
| `imported-assets/chicago_tower/` | `room_data.json` (GENERATED), the GLB, textures, lightmaps, the wind (its README lists them) |
| `Scripts/Objects/room/chicago/chicago_set.gd` | builds the set from `room_data.json`: materials, lights, probe, colliders, sound, doors, the storm |
| `Scripts/Objects/room/chicago/chicago_lamp_group.gd` | a switch gang's group member, passing `set_lit` to the set |
| `Shaders/chicago/` | the room's shaders; the AgX include is the Starlight Arcade's (`Shaders/starlight/tonemap.gdshaderinc`) |
| `Textures/Rooms/chicago.png` | its card on the SCENE tab |

**GENERATED means written by RetroXR-models `rooms/chicago/make_scenes.py`** (`build_all.py --from scenes`; the
checkout found by `--project`, `$RETROXR_PROJECT` or `~/RetroXR-project`): change the generator and run it, never
the file. `rooms/chicago/import_game.py` then imports new assets as they ship: textures VRAM Compressed, High
Quality on `lightmap_*`, `bed_*`, `spill_*`, `reflect_*`, `outside_*`, `home_wall` and `floor`, the GLB at `generate_lods=false`. The
script and shaders are hand-written and live only here; the models repo's `godot_demo` stages its copy of the set
from this checkout at the same `res://` paths, so **`chicago_set.gd` must keep running with no game around it**:
`VRSlidingDoor`, `VRDoor` and the interior door's model are looked up by path, never by class, and the demo falls
back to a stand-in leaf and bare openings.

A shipped room's card on the SCENE tab is added BY HAND in `scene_view.gd` (only mod rooms get one from
`RoomCatalog`); `chicago_room_tests` checks it is there.

## Two rooms, and the one nobody is in

It was a studio until 2026-12-22. The living room kept its size, its place and its names; a wall with a door in it
(`BedroomDoor`, a `VRDoor`) and the **bedroom** were added on its +X side, with a closet behind two sliding leaves
(`BedroomClosetLeft`, `BedroomClosetRight`: `VRSlidingDoor`s, each covering half), a bathroom door that never opens
(`BathDoor`), a kitchenette in the living room (it opens, below) and the balcony run along both. The bedroom has its own
1024 lightmap in two states (`BED_PASSES`: dark, lamps on; `BAKED_BED`), its own reflection in its window, its own
probe and its own switch (group `chicago_bedroom`, `set_bedroom`). **Each room is baked with the door SHUT**: what comes
through it open is a bake of its own (next section), and the balcony's lamp and the storm by the bedroom's window do not know the
bedroom's switch.

**With that door shut, the room the player is not in is hidden, and everything standing in it** (`_update_rooms`,
`rooms_shown`). The two windows are in one plane, so neither room sees into the other through them; on the balcony, or
with the door off its latch, both are drawn. Hidden with a room: its shell, its doors, the switch plate and outlets on
its walls, and every `spawned` object whose origin and bodies are all in it (`_seen`: a thing in a hand is never
hidden, a cord with one plug in the drawn room is drawn whole). What has been moved since is looked at again every
half second. Only what the set hid does it show again. It is this player's picture alone: machines there run on and
are heard, nothing is saved or sent. A camera OBJECT left in the hidden room (an EyeToy, a Game Boy Camera) films an
empty one.

**The two floors part under the LEAF, not at the middle of the wall** (2026-12-24, `params.BED_FLOOR_SPLIT`). The game's
interior door hangs its leaf 37-72 mm toward its front; parted at mid-wall, the 37 mm up to the leaf belonged to the
hidden bedroom, and a player looking down at the shut door saw the city 37 floors below. The leaf also clears the floor
by 13 mm, so each room's floor goes on 0.35 m under the other's, 3 mm lower (`BED_FLOOR_LAP`): a low look under the
door meets a floor too. `chicago_room_tests` `rooms/no gap` looks down at the shut door from both sides.

A lamp knows its side of the wall three ways: on a desktop the shell reads only lamps with its own room's tag
(`ROOM_LIGHT_SPECULAR`, `BED_LIGHT_SPECULAR`), and three shadow-only boxes (`divider`) stop a lamp on what the player
brought; on a headset a lamp's `prop_box` meta and `prop_volume_zones()` (the bedroom's own ambient) do it in
`RuntimePropVolume`, to within its 0.3 m texel. `chicago_room_tests` `rooms/`.

## The light through the bedroom's open door (2026-12-26)

With one room lit and the other dark, the light stopped dead at the threshold: a lit floor ending in a straight line, and
an open door leaf glowing white in the dark room. Now each room's lamps are baked ALONE as the OTHER room sees them with the
door at 105 degrees (`bake.py` `spill`, `params.SPILL`), two 1024 maps on the two atlases' own layouts (`spill_light` the
living room's, `spill_bed` the bedroom's). Light adds, so one map serves every state of the room's own switch.

- **The shell**: `doorway.gdshaderinc` in `baked_surface` and `baked_surface_shadowed`, `spill` = the map's range times how much of
  the doorway the leaf leaves clear (`doorway_clear`: 1 - cos of the angle, so half open is a third of it). `_follow_bed_door` moves
  it with the door. At 0 (the door shut, or those lamps off) nothing is fetched. The map is the light at 105 degrees, dimmed: the
  wedge on the floor does not swing with the leaf.
- **A shadow on a desktop takes none of it away**: the shell's shadows are a fraction of its OWN room's lamps.
- **What stands in the room**: on a desktop the real lamps cast through the opening in the divider, as before. On a headset
  `RuntimePropVolume` lets a lamp past its `prop_box` where it sees through its `prop_doorway` (an AABB filling the opening), once
  the doorway is half clear (`DOORWAY_PROPS`, 60 degrees; `prop_volume_doorway`): the volume is one state or another, never a fade.
  That is 6 states more to build ahead (14 in all, so `CACHE_MAX` went from 16 to 32).
- **A shut door's dark side glowed on a headset**, before any of this: one volume holds both rooms and its texel (0.3 m) is
  thicker than the wall, so a surface at the wall blended the lit room in. A volume of two rooms (`prop_volume_zones`) is read
  a texel in front of the surface (`gi_ahead`, `RuntimePropVolume.reads_ahead`), so each side has the room it faces. 0 everywhere
  else.
- **Both ambients follow**, by `spill_share`: the light on a middling texel beside what the room's own lamps give it there (4% of
  the bedroom's, half a percent of the living room's).
- **The strip the shut door stood on was baked black**, and with the door open it was a dark line between two lit floors.
  `bake.py` `sill` lights it again in every pass.
- The path tracer needs none of this: its lamps are real.

`chicago_room_tests` `doorway/`; how it looks: `chicago_light_probe --door=100 --bed=off --states=room --cams=doorway,from_bed,bed_door`
(`--volume` for the headset's props).

## The kitchenette opens (2026-12-22)

Eight cabinet doors and the two over the stove, two drawers, the fridge and its freezer. Each is a mesh of its own in the
GLB (`params.KITCHEN_LEAVES`), modeled where it stands shut, and a row in `room_data.json` `kitchen`; `chicago_set.gd`
`_build_kitchen` hangs it on a `VRDoor` with no knob and no latch, or for a drawer on a `VRSlidingDoor` with a `tray`
(`doors.md`). **They are room doors, saved by the name `Set/Kitchen<part>`: never rename one.** Fixed: the oven, and the two
drawer fronts over the sink, whose basin is behind them.

- **The insides are real**: every board, shelf and wall is a box in `colliders`, the sink is a basin, and things stand on
  the shelves. A door or drawer is on the Pickable layer alone, as furniture's are, so an open one never pins the player.
- **How a leaf opens is the model's as well** (`build_room.leaf_pose` = `VRDoor`'s hinge, the front edge). `bake.py` bakes
  the insides last, with the doors (then the drawers) standing open and a small lamp in the fridge: baked shut they
  were black. A pair of doors hinged side by side stops at 80 degrees, short of each other's knobs.
- The light in the fridge is in the bake, so it is on whatever the wall switch says, and lights nothing put in it.
- `chicago_room_tests` `kitchen/`. A hand's feel and the Quest's frame OWED.

## How it draws (44 draws and 40 k triangles with both rooms, all unshaded on a Quest; a desktop's is lit, below)

- **The shell** is unshaded with its light baked in four states (`off`, `room`, `balcony`, `both`): one 2048
  lightmap a state, each with its own range. The two gangs (`SwitchPlate/RoomLamps`, `SwitchPlate/BalconyLight`,
  `LightSwitch` on the groups `chicago_room` and `chicago_balcony`) pick the state. Five omnis and a dim
  directional light only what the player brings.
- **The balcony's light is baked ALONE** (`lamp`) and added: `balcony` = off + lamp, `both` = room + lamp.
  Indoors it is all bounce off the snow; baked as a whole state the walls came out grainy, and `both` carried
  three bakes' noise. The models repo's `encode.py` denoises each pass, a chart at a time
  (Open Image Denoise, `oidn.py`; 2026-12-24). The blur before it, over lamp passes of 256 samples, left the
  walls round a lamp's pool grainy: check a bake with two of them, whose difference is the noise left.
- **The snow** (`baked_snow.gdshader`) is the same baked light turned by a scanned surface's relief (Poly Haven
  `snow_02`, CC0): `snow_relief` holds the normal's x and z on the room's floor plan and the crystals; the ratio
  of the lit relief to the smooth surface the bake saw multiplies the lightmap, toward the lamp, the room and the
  sky as the switches stand. Three fetches, no light loop.
- **The city** is one Cycles panorama from the balcony, in two layers (`outside_bg`, and `outside_fg` for the near
  towers) on depth-pushed proxy meshes, so it has parallax when you walk to the rail. The tower's own face is a
  baked picture; the neighbors' balconies are vertex-lit.
- **The storm**: flakes are quads moved in the vertex shader inside four boxes (`snow_flakes.gdshader`; near, mid,
  at the doorway, spindrift along the balcony), with `drift` and the gusts accumulated by the set's `_process`; the
  far snowfall and squalls are in `storm.gdshaderinc` over the two city layers.
- **`city_lights`** is one mesh and one additive draw for everything that moves in the city (traffic, plows, roof
  beacons, steam, aircraft, televisions, Navy Pier's wheel), told apart by UV2.x.
- **Clamp a varying before `sqrt` or `pow`.** Under MSAA an edge pixel's varying is extrapolated past the quad; the
  steam's `sqrt(cuv.y)` was NaN along every plume's foot, a black hairline on a Quest and a white bloom the size of
  a bus in the desktop's glow.

## What Godot lights itself

The wall switches, the outlets, the hinged doors and whatever the player brings are lit by the set's five omnis,
one faint directional and the environment's ambient, per light state (`room_data.json` `lights`, `ambient`); on a
headset `RuntimePropVolume` builds the props' volume from the same. **The data's colors are LINEAR and the set turns
them into sRGB `Color`s** (`_color`): handed over raw, the warm lamps were orange and the night blue, and a white
switch plate read as a dull tan. The levels are set against the baked walls: with the lamps on, a white door reads as
the baked fridge beside it does. **Re-bake the lamps and these go stale**: when the walls got their pools and dark
corners (2026-12-23) the doors and a white shelf glowed cream at the old levels, on the Quest's path alone.

**The lamps are aimed, for contrast** (RetroXR-models `params.py` `CAN_AIMS`, `BED_CAN_AIMS`; `room_state.py` `aim_cans`):
the end cans lean 35 degrees at the side walls and draw a scallop on each, the back middle one leans at the kitchen, the
rest point down, and an area light inside the glass (`NIGHT_COLOR`) is the night's blue. It is all in the bake, so it
costs a headset nothing. Six cans straight down lit walls, floor and ceiling to one flat orange; a narrower cone alone
hardly changed that.

**On a headset that light is a volume, and the room says how far it reaches.** `RuntimePropVolume` spans the lights
and what was spawned; this room's two lamps span 3 m of its 7, so the doors and the switch plate on its walls were
outside the volume, flat on the prop shader's `outside_light`: dark gray. The set is in the group
`RuntimePropVolume.BOUNDS_GROUP` and answers `prop_volume_bounds()` with its colliders' span; with it the headset's
path reads as the desktop's does (105 against 102 of 255 at the open closet door, 140 against 139 at the switch
plate). `--shell-unshaded` alone does NOT show this on a desktop, where no run-time volume is made (`_desktop`): a
probe has to add the `RuntimePropVolume` to the room itself.

**In a dark room the night's light thins out from the glass** (2026-12-28, a Quest player: furniture stayed bright with the
lights off). The volume knows no walls, so the `off` ambient and the night's directional were on everything alike: white
furniture came out at 28 (away from the glass) to 44 (toward it) of 255 at the very back, beside walls baked at 23 in the
middle and under 15 in their darkest quarter (`lightmap_off`; the bedroom's 19 and 11). A dark room's zone now carries `night`
(`prop_volume_zones`, `_night`): both fall from the data's level at the glass to `NIGHT_FLOOR` (0.2) over `NIGHT_REACH`
(1.5 m). A room with its lamps on, the living room with only the balcony's lamps on, and the balcony are as they were, and so
is a desktop. The two numbers are set against the lightmaps' percentiles, not by eye: a headset look OWED.
`chicago_room_tests` `night/`.

**A room lit by directional lights alone has no edge** (2026-12-18). Passthrough's light is one sun and ambient, the
same at every point, so `RuntimePropVolume.is_uniform` builds it 2x2x2 and marks it `unbounded`, and the prop shader
(`gi_unbounded`) never fades it to `outside_light`. Fitted to bounds it was 1.2 m across (the origin, the light,
`PAD`) and a 2 m table in passthrough drew its middle lit and its ends and legs near black. A room with a lamp still
needs its bounds, and they are still measured ONCE: a prop spawned later beyond them still goes flat.
A screen's glow (`ScreenCastLight`) is left out of the volume: one lit set in passthrough gave it that edge again
(2026-12-21).
`prop_lighting_tests unbounded/`.

**The volume follows a wall switch in the same frame.** The set calls `RuntimePropVolume.refresh()` from
`_apply_state`, the volume keeps every light state it has built, and it builds the room's other states ahead
(`prop_volume_states()`, asked of the `BOUNDS_GROUP` node once its own is up). Left to its half-second poll and a
build, the doors' light trailed the walls' on every switch.

**What blends is drawn before the room's own, never after** (`PRIORITY_STORM`, `PRIORITY_RAIL_GLASS`,
`PRIORITY_GLASS`: -3, -2, -1). At 1 and 2 the window drew after anything in the room that blends and writes no
depth, and its frost lay over the spawn menu opened in front of it. The Starlight Arcade's glass had the same and
is at -1. What blends OUTSIDE the glass at the default priority (a clear cartridge carried onto the balcony) now
draws over the frost when seen from indoors: the lesser fault.

The balcony's table and chair are on a second body, `PropColliders`, on the Pickable layer alone: what the player
puts down rests on the table's top and the chair's seat, and the player's body (mask 1019, no Pickable) walks
through them.

## Lit on a desktop

**Off a Quest the room is lit for real** (`chicago_set.gd` `dynamic`, `pick_dynamic`: Android stays baked, anything
else is lit; `force_dynamic` = `on`/`off` forces it for a probe, a test or the models repo's demo). It is the
Starlight Arcade's arrangement (`starlight-arcade.md`, its `baked_surface_shadowed`):

- **The lamps are real lights where the bake's hang** (`DESKTOP_RIG`: the six cans and the bedroom's three, aimed as the bake's, and the
  balcony's two downlights, 75; from RetroXR-models `params.py` `CANS`/`BED_CANS`/`BALC_LIGHTS` and `build_room.py` `build_lights`, written into
  the script by hand because the models checkout had no `build/` to run `make_scenes.py` from). They cast as the
  game's Shadows setting allows (`no_shadow_mobile`), follow the two gangs, and replace the data's two omnis, which
  stay the Quest's. The faint night light through the glass (the data's `always` directional) is kept shadowless.
  The props' ambient is the data's times `DESKTOP_AMBIENT` (0.85), or the lamps' shadows on a prop washed out.
- **The shell's light stays the bake's**, on `baked_surface_shadowed` / `baked_snow_shadowed`
  (`shadowed.gdshaderinc`): every lamp has a shadowless NEGATIVE twin that reaches only the shell's layer
  (`SHADOW_LAYER`, 1 << 17), so lamp and twin cancel on the shell except where something the player brought blocks
  the lamp, and the shader darkens the baked color by the blocked FRACTION of its lamps' light
  (`SHADOW_STRENGTH`: 0.85 of it on the floor and walls, 0.9 on the snow; the rest is bounce). With nothing in the
  way the room is the Quest's to the pixel (the probe's means agree to 0.1 of 255 in every state and camera).
- **Only the room's lamps count on the shell**: they and their twins carry `light_specular` 0.37
  (`ROOM_LIGHT_SPECULAR`) and the shell's `light()` reads a light only at that `SPECULAR_AMOUNT`. Any other light on
  the shell is multiplied by the color over the lamps' total, which in the dark room is the color over 0.01: a TV's
  glow would burn the wall white. (The Starlight Arcade's shader has no such filter.)
- The shell casts no shadow (its own are in the bake), so a prop under the balcony's table is not in the table's
  shadow. The wall between the two rooms does cast (`_build_divider`). The shader takes eight lamps a shell: the living
  room's six and the balcony's two are all of them.

How it looks and costs: `DevTools/room/chicago_light_probe` (windowed; `--dynamic=on|off`, `--props` puts a coffee
table and a Genesis in the room and a NES on the balcony's table, cameras `table` and `bistro`; `--door=<deg>` stands the bedroom's door open, `--bed=off` darkens it; `--time` times each
state from the spawn with vsync off). `chicago_room_tests` `lit/`.

### Shadows off: the walls from their bake alone (2026-12-24)

With the game's Shadows at Off nothing casts, so all the lit shell and the negative twins did was work out that nothing
is in shadow. A desktop then draws every shipped room's walls, floor and ceiling as a Quest does
(`QualityManager.baked_walls()`: desktop, Shadows Off, no path tracer; `baked_walls_changed` tells the rooms, always
before `path_tracing_changed`), live both ways:

- **Chicago and the Starlight Arcade** (`flat_shell`): the shell on `baked_surface` / `baked_snow`, the twins hidden, and in
  Chicago the shadow-only divider too. The lamps STAY for what stands in the room, so the picture is the old Off's to the pixel.
  A room with its lighting forced (`force_dynamic`, `force_shadows`) does not listen.
- **The 90s bedroom** (`ShellLighting._enter(false)` / `_leave()`): the shell on the Quest's lightmaps
  (`bedroom_maps.res`). This one LOOKS different from the old Off: the window's sun patch on the carpet goes, the walls
  come out a little darker, and a lamp or a TV the player brings no longer lights them. The props keep Godot's lights,
  `PropLighting` stays the headset's. The materials are the scene file's own and outlive the room, so a room left on its bake
  puts them back in `_exit_tree`. `bake_shell_gi.gd` switches `desktop_bake` off, or it would bake its own bake.

`DevTools/room/flat_walls_probe` (windowed, `--room=chicago|arcade|bedroom`, Godot's `--gpu-index` for the other GPU)
photographs and times old Off, new Off and Medium in one process. 1920 x 1080, GPU median ms, an empty room with a table and a Genesis:

| | Medium | Off, walls lit | Off, walls baked |
|---|---|---|---|
| Chicago, RTX 5070 Laptop | 1.50 | 1.45 | 1.20 |
| Starlight Arcade, RTX 5070 Laptop | 1.62 | 1.56 | 1.13 |
| 90s bedroom, RTX 5070 Laptop | 3.35 | 3.12 | 2.42 |
| Chicago, Radeon 880M | 7.7 | 7.5 | 7.4 (within the noise) |
| Starlight Arcade, Radeon 880M | 6.9 | 6.7 | 5.9 |
| 90s bedroom, Radeon 880M | 16.4 | 15.3 | 13.7 |

Tests: `chicago_room_tests` / `starlight_room_tests` `flat/`, `prop_lighting_tests` `desk/`, `quality_tests` `walls/`. A desktop
headset (PC VR) and the switch under a running path tracer OWED.

## Furnished, on a Quest

The `chicago_den` layout from the spawn, turned through eight headings (2026-12-23, `vrsprobe.cfg` `yaw_sweep`, eye buffer
1.75, 2x MSAA, GPU level 4, the sets on their blue screens): 72 fps in every one, App time 5.3-11.0 ms before the aimed lamps and the
pictures, 6.2-11.3 after (the headset lay turned another way, so the headings do not pair up; the GPU's clock moves between
545 and 640 MHz under the same level). Hiding the frames in view changed nothing past the noise (+-0.4 ms). The bedroom
and the balcony are not measured: the probe only turns in place.

**The light through the bedroom's door costs about 0.03 ms** (2026-12-26, a player's own room of 74 objects, the door
93 degrees open, the living room off, eye buffer 1.0, 2x MSAA, 456 MHz throughout): the bedroom's lamps on (every
living room surface takes the light) against both rooms off (nothing fetched), two launches each in turn, eight
headings, 193 draws and 123,153 primitives in all four. VrApi App 2.6-6.4 ms, 72 fps; the headings differ by -0.07 to
+0.10 ms. A larger eye buffer scales it with its pixels.

## Path traced (desktop, NVIDIA's engine fork)

**Under the game's Path Tracing switch the room keeps none of its bake** (2026-12-18, `chicago_set.gd` `path_traced`,
`docs/dev/nvidia-rtx.md`): the Starlight Arcade's arrangement. The shell is `pt_surface` (its albedo and a roughness a
part, `PT_ROUGHNESS`: the floor and trim keep a sheen), the snow `pt_snow` (the scanned relief as its real normal, the
crystals smoother), the lenses `pt_glow` (real emitters, `PT_LENS_GAIN` 0.18: at 0.6 the rail's lenses bloomed into
white blobs). The light is the desktop's rig, every lamp casting whatever the Shadows setting says and the night's
directional too (a shadowless one lights the balcony through the wall); the negative twins are off. The shell casts;
the pictures of the outside, the glass, the storm and the lenses never do (`PT_NO_CAST`), so the night comes in
through the window and the city's own picture, unshaded, is a light to the tracer: with every lamp off the room is lit
by the glass alone and the frames' shadows lie on the floor. Live both ways through `QualityManager.path_tracing_changed`
(only a `dynamic` room: a baked one is never traced). No room data changed, nothing reaches a Quest.

**How it is made to look right** (2026-12-24; the numbers are constants at the top of `chicago_set.gd`, `PT_*`):
- **One curve maps the whole picture, the Environment's (Filmic, white 3), and only while traced.** The raster room has none
  (Linear) because each shader maps itself; the tracer's walls do not, and clipped to cream under every can. The shaders
  that map themselves (the city, the glass, the towers' balconies, `PT_LINEAR`) are the same code with `ROOM_SCENE_LINEAR`
  defined ahead of it, which makes `room_tonemap()` hand on the scene's light. Not AgX, which is nearer the raster
  picture: it washes a television's blue out.
- **The lamps** are 0.7 of the raster rig's energies (that one makes up for the light that never bounces), have a can's
  size (0.06 m, soft shadows) and a softer cone (0.6: a cone of 1 drew the bake's scallops as hard arcs).
- **The snow has the storm's glow** (`pt_snow` `night`): the tracer sees the city only as its pictures, and the lit cloud
  that is most of a snowy night's light is in none of them, so the balcony came out brown.
- A television's glow no longer turns the ceiling purple (`nvidia-rtx.md`, problem 12).

Measured (RTX 5070 Ti, 1280 x 720, DLAA, 3 bounces, 1 spp; `chicago_light_probe --pt=on` against `--dynamic=on`, mean
of the frame): the spawn 118 / 110 lamps on, 29 / 28 all off, 38 / 51 the balcony's light alone (the bake's bounce off
the snow is brighter than the tracer's), the balcony 84 / 95; 3.2-3.5 ms of GPU against 0.7-1.2. A prop on the coffee
table casts the cans' soft shadow; the chair and table on the balcony shadow its snow.

**A cold shader cache draws NO SHELL for a while**: the fork leaves a surface out of the traced scene until its hit
shader has compiled in the background, and the first runs here had no walls, floor or ceiling for their whole minute
(the tower's other balconies seen through where the room should be). It is not the mesh (rebuilding it, compressed or
not, changed nothing once warm). `RenderingServer.get_rendering_not_ready_reasons()` says when frames are final;
the probe waits on it (`_wait_ready`), `--set-raster` is its control (the tracer on, the set on its raster shaders).
`chicago_room_tests` `pt/`. The live switch in a running game and a player's session OWED; a headset never (no stereo).

## Doors, and what a save names

- `Set/BalconyDoor` is a `VRSlidingDoor` (`doors.md`) built round the model's own leaf; the set hears `moved` and
  opens the wind and the doorway's flakes with it. `Set/ClosetDoor` is a `VRDoor` hung from
  `imported-assets/room/interior_door.glb`; `Set/EntryDoor` is the same model, fixed shut.
- **Never rename** `Set/BalconyDoor`, `Set/ClosetDoor`, `SwitchPlate/RoomLamps|BalconyLight` or
  `Outlets/Outlet0..4/TopPort|BottomPort`: saves name them. Slots live in `user://scenes/chicago/`.

## Measured, and how to check it

- Quest 3 (as the mod on 0.15.0, 2026-12-01, 72 Hz, Meta foveation 3, the headset lying still rather than worn):
  at the Quest 3 default, eye buffer x1.75 (2940 x 3080 an eye) with MSAA 2x, 72 fps with 7.6 ms of GPU at the
  spawn with the door shut and 8.2 ms (8.7 at most) on the balcony with it open. At x1.0 with no MSAA, 5.1 and
  4.7 ms. The balcony runs looked up at the rail and the sky, not down at the city. Measured BEFORE the snow's
  relief shader (one more fetch on the snow alone); owed again with it.
- `Tests/chicago_room_tests` (catalog and card, the generated scene, the real set with its doors and their save
  records). The room scene itself hangs a headless run (its PlayerRig), so it is read as text there.
- In the game, windowed: RetroXR-models `python mods/run_probe.py chicago_room_probe` enters the room through
  `SceneManager`, throws the switches, works both doors, walks rays out to the rail, saves and loads a slot. It
  changes the remembered room, so run it with `APPDATA` on a scratch copy of `user://`.
