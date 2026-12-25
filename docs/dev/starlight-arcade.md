# The Starlight Arcade (the arcade room)

Since 2026-12-01 the arcade room (`RoomCatalog` id `arcade`, the room a first launch opens in) is the Starlight
Arcade: a 12 x 9 m 1980s arcade with baked light, built and baked in RetroXR-models `rooms/arcade`. Until then it
was that repository's mod `xenu.starlightarcade` (room `xenu.starlightarcade:arcade`), and the arcade was
`Scenes/MainScene.tscn`, a 10 x 10 m box of plaster, neon strips and posters, which is gone except as the easter egg
below (its GI bakes `Scenes/baked/arcade_gi_*.res` went with it).

## Where it lives, and what is generated

| | |
|---|---|
| `Scenes/StarlightArcadeScene.tscn` | the room. GENERATED |
| `Scenes/Objects/room/starlight_set.tscn` | the set alone (what the models repo's demo runs). GENERATED |
| `imported-assets/starlight_arcade/` | `room_data.json` (GENERATED), the GLBs, textures, lightmaps, sounds, licences |
| `Scripts/Objects/room/starlight/starlight_set.gd` | builds the set from `room_data.json`: materials, lights, probe, colliders, sound, doors |
| `Scripts/Objects/room/starlight/starlight_lamp_group.gd` | a switch gang's group member, passing `set_lit` to the set |
| `Scripts/Objects/room/starlight/old_arcade_backroom.gd` | the old arcade behind the STAFF ONLY door |
| `Scenes/Objects/room/old_arcade_backroom.tscn` | that room: MainScene's shell, signs, posters and lamps only |
| `Shaders/starlight/` | the room's own shaders (unshaded baked shell, projected lot, rain on the glass, AgX tonemap) |

**GENERATED means written by RetroXR-models `rooms/arcade/make_scenes.py`** (`build_all.py --from scenes`, the
checkout found by `--project`, `$RETROXR_PROJECT` or `~/RetroXR-project`): change the generator and run it, never
the file. The scripts and shaders are hand-written and live only here; the models repo's `godot_demo` stages its
copy of the set from this checkout at the same `res://` paths, so `starlight_set.gd` must keep running with no game
around it (everything of the game's it reaches for, `VRDoor`, `QualityManager`, `ModQuality`, is looked up by path
or by name, never by class). After a re-import, textures back to VRAM Compressed (High Quality on lightmaps,
reflections, outside, carpet, glass, details) and both GLBs to `generate_lods=false`
(`imported-assets/starlight_arcade/README.md`).

**The glass's material is at `render_priority = -1`**, below everything else that blends. At 1 it drew after
whatever stood in the room in front of the doors and writes no depth, and its rain and reflection lay over the
spawn menu (seen on a Quest, 2026-12-01; the Chicago High-Rise's window had the same).

## Saves moved with it

- **Node paths a save names never change**: `Set/ExitDoor`, `Set/FrontDoor0/1`, `SwitchPlate/Spots|House`,
  `Outlets/Outlet0..5/TopPort|BottomPort`. The outlets are now the game's `WallOutlet` (the mod swapped its US
  plates at load time, `outlets.gd`, gone), under the same names.
- **`RoomMigration`** (`Scripts/Data/persistence/room_migration.gd`, run by `SceneManager._ready` before its prefs)
  moves `user://scenes/xenu.starlightarcade%3Aarcade/` into `user://scenes/arcade/`: manifests merged, an id already
  taken renamed, an old-arcade slot whose name an arriving one shares marked `(old arcade)`, the slot pictures and
  the carry with them. The old folder going away is the marker; a failed move keeps it to try again. Prefs are
  re-keyed as they load (`RoomMigration.current_id`), the moved room's active slot winning.
- The old arcade's own slots stay and now restore into this room (a different shape: what stood by its walls may
  stand in this one's).
- **An installed copy of the old pack is refused** (`ModManager.ABSORBED_MODS`, the reason on the Mods page): it
  would add a second Starlight Arcade whose slots live in the folder that was just emptied. Its mod.io page
  (6470424) was not touched by the game; the models repo dropped its id.

## The old arcade behind the STAFF ONLY door

The crash-bar door at the back wall (`VRDoor`, `opener = PUSH_BAR`, 30 degrees, a closer) used to open onto a
0.9 m box of nothing. The old arcade stands there now, turned half round so ITS north doorway (1.2 m, centered) is
behind ours and the OUTER face of its north wall meets the back of ours, the end of the door's 0.15 m reveals
(`make_scenes.py` `backroom_tf`, `OLD_HALF` 5.15; origin (-4.6, 0, -9.8)). Until 2026-12-03 it was the INNER face
(-9.65): the old wall then filled the same slab as ours, its outer face on our wall's own face, and the whole back
wall z-fought whenever the door was open. Its carpet runs 0.3 m past that wall, to our wall's face, so the
threshold under the door is not a hole (`backroom/` checks both). Through the 30 degrees you see its tiled ceiling and fixtures, the green and pink neon and the
carpet.

- **Shown only while the door is off its latch or open** (`door_changed`; hidden, its 28 meshes and 7 lamps cost
  nothing).
- **Its own render layer, `1 << 13`**: its lamps light only it (`light_cull_mask`), and the set's lamps clear that
  bit (`starlight_set.gd` `BACKROOM_LAYER`), so neither room's light reaches the other through the wall. Lit by
  Godot (its old lit materials), not baked; ambient and tonemap are the Starlight's environment's.
- **Not reachable, saved or spawned**: no colliders, no outlets, and the old room's Table (a spawnable in
  `"spawned"`) is not in it. The set's `back_door_void_*` colliders still stand in the doorway.
- Checks: `starlight_room_tests` (`backroom/`: layers, the doorway lined up on the door, hidden shut and shown open;
  `migrate/`; `catalog/`, `scene/`). How it looks: `DevTools/room/starlight_backroom_probe` (windowed, `--state=`;
  shots `shut` the control, `ajar`, `peek`, `gap`).

Headset, Quest cost with the door open and a real two-peer session OWED.

## Room Options

Walls, floor, ceiling, rain and the neon's buzz (`RoomOptionCatalog` "arcade"; `starlight_set.gd` `set_room_option`,
2026-12-25). The rules of a finish here (laid by facing, `UNDERCOAT`, the rubber base, `glow`) are in
`room-layouts.md`. The rest:

- **The bake is the room's own whatever is on the walls**: white walls are lit as black ones were, with no light thrown
  back off them, and the room in the storefront glass's reflection stays the one it was baked with.
- **A wall finish goes over the big neon sign's board too** (`SIGN_BOARD`, a black box 25 mm proud of the back wall). It is
  12 triangles of the trim's mesh, so the first finish splits them out into a second surface (`_split_sign_board`), which
  then wears the walls' own material; the room's own walls give it the trim's again. Painted and not taken away, because
  the neon's light is baked on it and the wall behind it is baked dark.
- **Rain off is `rain` 0 on four materials** (`glass`, `outside_bg`, `outside_fg`, `outside_baked`) and the loop muted. The
  puddles and wet asphalt are in the bake and stay. Back on is `null`, the shader's own default.
- **A sound the player switched off is in `_silenced`**, which `_apply_state` asks: a light switch plays and stops the
  same players, and would bring it back.
- `finish.gdshaderinc` (the high-rise's shaders include it too) and `cove.gdshaderinc` are in `Shaders/starlight/`.

## Shadows off on a desktop

The shell is drawn from its bake alone and the lights' negative twins go, live (`flat_shell`, 2026-12-24): `chicago-high-rise.md`, "Shadows off", covers all three rooms.
