# Starlight Arcade

The arcade room (`RoomCatalog` id `arcade`, `Scenes/StarlightArcadeScene.tscn`), built in RetroXR-models
`rooms/arcade` (the user's own repository: the project's licence) and baked in Cycles there. It was the mod
`xenu.starlightarcade` until 2026-12-01; its slots move to `user://scenes/arcade/` at the first launch
(`RoomMigration`), and an installed copy of the old pack is refused (`ModManager.ABSORBED_MODS`).

Everything here, `room_data.json`, `Scenes/Objects/room/starlight_set.tscn` and `Scenes/StarlightArcadeScene.tscn`
is WRITTEN by that repository's `rooms/arcade/make_scenes.py` (`build_all.py --from scenes`): change it there and
run it again, never by hand. What lives only here is the hand-written code: `Scripts/Objects/room/starlight/`
(the set, the switch groups, the old arcade behind the STAFF ONLY door) and `Shaders/starlight/`.

| path | what |
|---|---|
| `model/starlight_arcade_{high,mobile}.glb` | the room, per tier (desktop / Quest: `ModQuality`) |
| `tex/*_{high,mobile}.png` | its tiled surface textures, per tier |
| `lightmaps/lightmap_*.png`, `reflect_*.png` | the four light states' baked light and the glass's reflection of each |
| `lightmaps/outside_*.png` | the parking lot, projected (`bg`, `fg`) and baked (`baked`) |
| `audio/*.wav` | neon buzz, fluorescent hum, rain (synthesized) |
| `room_data.json` | lights, colliders, doors, probe, sound, palettes, in Godot's frame |

After a re-import: every texture VRAM Compressed (`texture_import_tests`), High Quality on `lightmap_*`,
`reflect_*`, `outside_*`, `carpet_*`, `glass_*`, `details_*`, and both GLBs at `generate_lods=false`.

## Credits (also in the About panel)

- The neon's tube lines are drawn from the Hershey fonts: created by Dr. A. V. Hershey at the U. S. National
  Bureau of Standards; the format of the font data was originally created by James Hurt, Cognition, Inc.
  (`licenses/hershey-LICENSE.txt`).
- The signs are lettered in Audiowide, Monoton and Pacifico, SIL Open Font License 1.1 (`licenses/*-OFL.txt`).
- `Shaders/starlight/tonemap.gdshaderinc`'s AgX curve is Benjamin Wrensch's "Minimal AgX Implementation", MIT
  License, Copyright (c) Missing Deadlines / Benjamin Wrensch.
