# The Chicago High-Rise (the room `chicago`)

An apartment on the 37th floor over Lincoln Park in Chicago, at night, in a blizzard: a glass wall onto the park,
Lake Shore Drive and the lake, and a sliding door onto a balcony with the storm blowing past it. Built and baked in
RetroXR-models `rooms/chicago` from OpenStreetMap (credited in the About panel, ODbL). It was that repository's mod
`xenu.chicagotower` for a day and was never published, so there is nothing to migrate and no pack to refuse.

## Where it lives, and what is generated

| | |
|---|---|
| `Scenes/ChicagoHighRiseScene.tscn` | the room: `xr_init.gd`, the PlayerRig, the set, a two-gang switch plate, five `WallOutlet`s. GENERATED |
| `Scenes/Objects/room/chicago_set.tscn` | the set alone (what the models repo's demo runs). GENERATED |
| `imported-assets/chicago_tower/` | `room_data.json` (GENERATED), the GLB, textures, lightmaps, the wind (its README lists them) |
| `Scripts/Objects/room/chicago/chicago_set.gd` | builds the set from `room_data.json`: materials, lights, probe, colliders, sound, doors, the storm |
| `Scripts/Objects/room/chicago/chicago_lamp_group.gd` | a switch gang's group member, passing `set_lit` to the set |
| `Shaders/chicago/` | the room's shaders; the AgX include is the Starlight Arcade's (`Shaders/starlight/tonemap.gdshaderinc`) |
| `Textures/Rooms/chicago.png` | its card on the SCENE tab |

**GENERATED means written by RetroXR-models `rooms/chicago/make_scenes.py`** (`build_all.py --from scenes`; the
checkout found by `--project`, `$RETROXR_PROJECT` or `~/RetroXR-project`): change the generator and run it, never
the file. `rooms/chicago/import_game.py` then imports new assets as they ship: textures VRAM Compressed, High
Quality on `lightmap_*`, `reflect_*`, `outside_*`, `home_wall` and `floor`, the GLB at `generate_lods=false`. The
script and shaders are hand-written and live only here; the models repo's `godot_demo` stages its copy of the set
from this checkout at the same `res://` paths, so **`chicago_set.gd` must keep running with no game around it**:
`VRSlidingDoor`, `VRDoor` and the interior door's model are looked up by path, never by class, and the demo falls
back to a stand-in leaf and bare openings.

A shipped room's card on the SCENE tab is added BY HAND in `scene_view.gd` (only mod rooms get one from
`RoomCatalog`); `chicago_room_tests` checks it is there.

## How it draws (21 draws, 69 k triangles, all unshaded)

- **The shell** is unshaded with its light baked in four states (`off`, `room`, `balcony`, `both`): one 2048
  lightmap a state, each with its own range. The two gangs (`SwitchPlate/RoomLamps`, `SwitchPlate/BalconyLight`,
  `LightSwitch` on the groups `chicago_room` and `chicago_balcony`) pick the state. Three omnis and a dim
  directional light only what the player brings.
- **The balcony's light is baked ALONE** (`lamp`) and added: `balcony` = off + lamp, `both` = room + lamp.
  Indoors it is all bounce off the snow; baked as a whole state the walls came out grainy, and `both` carried
  three bakes' noise. The models repo's `encode.py` filters each pass on a blurred guide, within its charts.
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

The wall switches, the outlets, the two hinged doors and whatever the player brings are lit by the set's three omnis,
one faint directional and the environment's ambient, per light state (`room_data.json` `lights`, `ambient`); on a
headset `RuntimePropVolume` builds the props' volume from the same. **The data's colors are LINEAR and the set turns
them into sRGB `Color`s** (`_color`): handed over raw, the warm lamps were orange and the night blue, and a white
switch plate read as a dull tan. The levels are set against the baked wall behind the switch plate: the plate reads
about twice the wall with the lamps on (172 against 90 of 255) and stays findable in the dark (45 against 22).

**On a headset that light is a volume, and the room says how far it reaches.** `RuntimePropVolume` spans the lights
and what was spawned; this room's two lamps span 3 m of its 7, so the doors and the switch plate on its walls were
outside the volume, flat on the prop shader's `outside_light`: dark gray. The set is in the group
`RuntimePropVolume.BOUNDS_GROUP` and answers `prop_volume_bounds()` with its colliders' span; with it the headset's
path reads as the desktop's does (105 against 102 of 255 at the open closet door, 140 against 139 at the switch
plate). `--shell-unshaded` alone does NOT show this on a desktop, where no run-time volume is made (`_desktop`): a
probe has to add the `RuntimePropVolume` to the room itself.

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
