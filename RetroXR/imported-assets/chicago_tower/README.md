# Chicago High-Rise

The room `chicago` (`RoomCatalog`, `Scenes/ChicagoHighRiseScene.tscn`): an apartment on the 37th floor over Lincoln
Park in Chicago, at night, in a blizzard, with a balcony behind a sliding door. Built in RetroXR-models
`rooms/chicago` (the user's own repository: the project's licence) from OpenStreetMap, baked and rendered in Cycles
there.

Everything here, `room_data.json`, `Scenes/Objects/room/chicago_set.tscn` and `Scenes/ChicagoHighRiseScene.tscn` is
WRITTEN by that repository's `rooms/chicago/make_scenes.py` (`build_all.py --from scenes`): change it there and run it
again, never by hand. What lives only here is the hand-written code: `Scripts/Objects/room/chicago/` (the set, the
switch groups) and `Shaders/chicago/` (the tonemap include is the Starlight Arcade's, `Shaders/starlight/`).

| path | what |
|---|---|
| `model/chicago_tower.glb` | the room, its tower's face and balconies, the city's two proxies, the snowflakes' boxes, the city's moving lights |
| `tex/*.png` | tiled surface textures; `flakes`, `frost` and `snow_relief` are data (far snowfall and squalls, the glass's ice, the snow's relief and crystals) |
| `lightmaps/lightmap_*.png`, `reflect_*.png` | the four light states' baked light and the glass's reflection of each |
| `lightmaps/bed_*.png`, `reflect_bed_*.png` | the bedroom's own light, dark and lit, and its glass's reflection |
| `lightmaps/spill_light.png`, `spill_bed.png` | what each room's lamps send through the bedroom's open door, on the other room's layout |
| `lightmaps/outside_bg.png`, `outside_fg.png` | the city from the balcony: the backdrop, and the near towers on their own layer |
| `lightmaps/home_wall.png` | the tower's own face, baked |
| `audio/*.wav` | the wind, behind the glass and out in it (synthesized) |
| `room_data.json` | lights, colliders, doors, probe, the storm, in Godot's frame |

After a re-import: every texture VRAM Compressed (`texture_import_tests`), High Quality on `lightmap_*`, `bed_*`, `spill_*`, `reflect_*`,
`outside_*`, `home_wall`, `floor` and `snow_relief`, and the GLB at `generate_lods=false` (its flakes and proxies must keep every
triangle).

## Credits (also in the About panel)

- Map data (c) OpenStreetMap contributors, ODbL 1.0 (openstreetmap.org/copyright): the buildings, park, water, roads
  and shoreline the city was built from.
- The balcony's snow is Poly Haven's `snow_02` (polyhaven.com/a/snow_02), CC0.
- The AgX curve in `Shaders/starlight/tonemap.gdshaderinc` is Benjamin Wrensch's "Minimal AgX Implementation" (MIT).
