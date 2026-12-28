# Ready-made room layouts, and the room a first launch opens in

Since 2026-12-22 a brand-new install opens in a **furnished** 90s bedroom, and any room can carry layouts somebody else
furnished (`RoomLayouts`, `Scripts/Data/catalogs/room_layouts.gd`).

**A layout is a save slot's JSON shipped as a file.** Same version, same entries, same restore path, so whatever a slot
can hold a layout can. Its slot id is `layout:<layout id>` (a saved slot's is eight hex digits), and it is never in the
player's manifest: `ScenePersistence.get_slots()` puts the room's layouts after Clean Room.

- **It is read-only, as Clean Room is**: ask `ScenePersistence.is_readonly_slot(id)`, never `== "clean"`, wherever a slot
  would be written, renamed or deleted. An autosave standing on one makes the player a slot of their own and moves them
  to it (`SceneManager._autosave_now`); leaving the room before that keeps nothing, as with Clean Room.
- **Layout ids are PERSISTED** (`prefs.json` holds the slot a room stands on). A layout whose mod has gone does not
  load, says so, and the room stays bare.
- **First launch** (`SceneManager.furnish_first_launch`, called by BootScene alone): no `user://scenes/prefs.json` and no
  room with a manifest. Each room in `RoomLayouts.FIRST_LAUNCH` then stands on its layout, and that is written down at
  once, because the room a boot enters saves nothing by itself. Somebody who played before layouts existed keeps their
  rooms; they find the layout in the bedroom's list on the SCENE tab.
- **No console in a shipped layout**: most console models are mods and a new player has none. No path into anybody's
  library either. `scene_tests` `layouts/` checks both for every shipped layout, that every file it names is here, and
  that it loads whole.
- **Its furniture and rugs are LOCKED IN PLACE** (`"locked": true`, the object menu's own lock, `ObjectLock`; 2026-12-25), so
  a hand reaching for what stands on a shelf cannot bring the shelf. Drawers, doors and seats work all the same, and the
  menu unlocks a piece. What stands on the furniture and hangs on the walls is not locked; a wall shelf and a corkboard
  are, as they hold things. `make_room_layout.py` locks by ScenePersistence's own lists (`--leave-unlocked`), and
  `scene_tests` `layouts/` holds every shipped one to it. **A locked piece never settles**: it stands where the file puts
  it, so a hand-written pose must be a settled one (the apartment's furniture was written 1 to 4 mm up, its floor rocker
  19 mm and level).
- **Whatever parks a body goes through `ObjectLock.set_parked`, never a bare `freeze`** (SurfaceStick, FloatLock,
  RetroSystem's floating). A restore locks first and sticks after, so the lock remembered "loose", and unlocking a rug
  dropped it through its floor. "Is it held" is `SurfaceStick.is_held()`: a locked body is frozen too.
- **A poster's `image_path` may be a `res://` picture** (`Poster._load_image` goes through ResourceLoader: in an export an
  imported picture is no FILE). It is GPU-compressed, where a player's own picture is resident as RGBA. In a session a
  `res://` picture is left alone on a peer (`NetObjectSync._resolve_file_fields`): every install has it.

## The room's other looks (`RoomLook`, 2026-12-24)

A slot or a layout may name a **look**: another paint job for its room. `"look": "bedroom_blue"` has one slate-blue wall
behind the bed, the others off-white, a grayer carpet and a whiter ceiling light. **It stands beside the room as authored
and never replaces it**: a slot that names none (every slot from before) and Clean Room are the room as it was made, and
the owner asked for exactly that when the first try painted `BedroomScene.tscn` itself.

- `Scripts/Objects/room/room_look.gd` is a node in the room; `LOOKS` says which meshes, tints and light colors. A tint is
  over the room's own plaster and carpet, so a look brings no texture. `paint` names ONE mesh of a paint and every mesh
  wearing that material follows; `own` is a mesh by itself.
- **The meshes wear COPIES.** The scene file's materials outlive the room, so a tint written into one would be there on the
  next visit.
- **A look's id is persisted, and names its bake** (`Scenes/baked/<id>_gi_*.res`, `<id>_maps.res`; about 1 MB). Paint is not in a
  bake, a light's color is: after changing a look's `lights` run both, one after the other:

```bash
"$godot" --headless --path RetroXR res://DevTools/room/bake_shell_gi.tscn -- --look=bedroom_blue
"$godot" --headless --path RetroXR res://DevTools/models/bedroom_probe.tscn -- --bake-maps --look=bedroom_blue
```

  Two bakes of the same room are the same pixels in different BYTES (Godot writes a fresh resource id): compare the images.
- `ShellLighting.change_bake` swaps it in a standing room, on a headset and on a desktop with Shadows off.
- In a session it goes to a late joiner with the blinds and the time (`_capture_room_state`, kind `look`).
- The player picks one as **Room Style** on the Room Options page (below), and a slot made from a layout that has one has it.

`scene_tests --only=look`. OWED: a headset, a Quest's load time with the second bake, a session.

## Room Options (2026-12-25)

A third tab on the SCENE page, after Rooms and Objects: a finish for each wall, the floor and the ceiling, and things
that can be switched off. **The tab is there only in a room with at least one option** (`TabStrip.show_tab`); the bedroom,
the high-rise and the arcade have some, passthrough none until a mod adds one.

| | |
|---|---|
| `RoomOptionCatalog` | what a room offers: rows by room and id, `surface` / `switch` / `choice` |
| `RoomFinishes` | what a surface can wear: paints, wallpapers, carpets, boards, tile |
| `RoomTextures` | the player's own pictures, from `<data root>/textures/` |
| `RoomOptions` | the node in the room that holds what was picked and puts it on |
| `RoomOptionsPage` | the page, built from the rows |

- **Saved per slot** as `"room_options"`, only what differs from the room as made; Clean Room is the room as made. Option
  ids, finish ids and file names are PERSISTED. A value whose mod or file is gone is kept and written back, and the wall
  has the room's own meanwhile (the page says "Not Found").
- **In a session the room is the host's** (`EV_ROOM_OPTIONS`, and `_capture_room_state` for a late joiner): the whole room
  goes each time, a guest's pick is refused, and a guest's page can be read and not pressed.
- **Finishes lie OVER the look.** `RoomLook` has them lifted, paints, and has them laid again. Another Room Style takes
  the finishes off, since a style is a set of them, and leaves the switches.
- The bedroom's meshes wear copies, as a look's do. **`uv_sense` in the shell shader turns a picture the right way round
  and up**: the shell works its UVs out from position, and on two of four walls that runs backward. A picture that is not
  square goes on the same uniform's y.
- **Repainting on the same bake keeps the bake** (`ShellLighting.change_bake`), or every pick on a headset read 1 MB again;
  its lightmaps are matched mesh by mesh, so the match is made again each time.
- The high-rise and the arcade are each one model with shaders of its own, so their sets are TOLD (`set_room_option`,
  group `room_option_listener`) and turn `tint`, `albedo_tex` and `finish_tile` themselves, then have their reflection
  probes taken again.
- **A finish there is laid by where the surface is and which way it faces** (`finish.gdshaderinc`), never by the model's
  UVs: those run backward on two of the high-rise's walls, its floors and its ceilings, and on the arcade's back wall, the
  strip over its glass and its ceiling, so a picture with writing on it read mirrored (the high-rise's first day). Plaster and boards do not show it. The check is a lettered
  picture in the textures folder, put on everything (`--set=walls:file:...`), which no headless suite can see.
- **The arcade's own textures are patterns, so paint does not go on them** (`starlight_set.gd` `UNDERCOAT`): the walls have
  the racing stripes and the ceiling is black tile. Paint tints a plain plaster and a white 2x4 tile laid as the black one
  is, and the catalog row's `base` is THAT texture's average. The walls' rubber base is painted in their texture too; under
  a finish the shader draws it (`cove.gdshaderinc`).
- **A finish glows under the arcade's blacklights only if its row says `glow`**, which makes the texture's alpha the dye.
  Any other texture's alpha is 1 all over, and the whole floor would shine. Such a picture imports with
  `process/fix_alpha_border` off.
- The neon's colors are no option: their light is in the bake, so new tubes over the old light would look wrong.
- **A bake does not know a wall was painted**: on a headset a red wall casts no red on the floor. That needs a bake for
  each look, as `bedroom_blue` has.
- Not offered: the ceiling fan, which carries the room's light (its wall switch stops it already), and anything with a
  shadow in the bake. The string lights' faint wash stays in a headset's bake with them off.
- The pictures come from `Tools/gen/gen_room_finishes.py`, from numbers alone. Those textures stay on the PLAIN importer
  (`texture_import_tests` `NEVER_STREAMED`): the shell's UVs are not the mesh's, so streaming would pick the wrong level.

### The player's own textures

`<data root>/textures/`, made at the first launch; the Web File Manager shows it on a Quest. PNG, JPG and WebP, any size and
shape, in the folder or one folder in it. What a file is comes from its first bytes, never its extension. The name gives
the tile's width (`red brick 80cm.jpg`; mm, cm, m, in, ft; 1 m without), and `_normal`, `_roughness` and `_ao` beside it
are its maps; ambientCG's and Poly Haven's own names work, and `_NormalDX`, `_Displacement` and the like are left out.
The folder is read again each time the page is shown.

Read on the pool, shrunk to 2048 px on a desktop and 1024 on a headset, given mipmaps, and compressed to ETC2 where the engine
has the encoder. A finish is `file:<path in the folder>`, looked up in what the scan found and never opened by name, so a
slot or a host cannot name a file outside it. **Another player has no such file and sees the room's own wall.**

`room_options_tests`, `chicago_room_tests --only=options/`, `starlight_room_tests --only=options/`; how it looks is
`DevTools/room/room_options_probe` (windowed;
`--set=wall_far:brick_red,floor:boards_oak`, `--page`, `--room=chicago` or `arcade`, `--shell-unshaded` or `--baked` for the
headset's). OWED: a headset, a Quest's time to read a big picture, a real session.

## Furnishings kept apart from the saves (`RoomFurnishings`)

The **Furnishings** button on a room's card (`FurnishingsPage`, for a room that keeps saves; another room's layouts can only
be looked at, renamed and deleted) saves a room's furnishings as a layout
of their own and puts one on whatever save the room stands in. Files: `user://furnishings/<room>/`, a slot's format,
manifest and picture (the class extends `ScenePersistence`). The ready-made layouts and a mod's are listed first, read-only.

- **What is a furnishing** (`is_furnishing` by class, `is_furnishing_type` for a file): everything on the Furniture tab, a
  mod's object with `tab: "furniture"`, `BedroomDecor`, the shelf, basket and microwave, posters and rugs, the robot gamer,
  the room's own movable pieces that are no television, and the room's style and finishes. A new piece of furniture on a
  class of its own must be added to `is_furnishing`; `room_furnishings_tests kinds/` walks the whole tab. **Televisions and
  boomboxes are gear**: a ready-made layout brings its own only to a room that has none. A poster stuck to gear is that gear's.
- **A save never points at a layout.** Applying changes the room, and the save records the room as it always did.
- **The gear is never rebuilt** by an apply, so a running console runs on. What stood on, in or in a socket of a piece goes to
  the same place on the new piece of the SAME TYPE (nearest first, one for one), what stood on that with it; with no such
  piece it is set down on clear floor within 3 m, never through a wall. Gear a new piece lands on is moved out of its way.
- **Put Back**: the furnishings before the last apply are `_before.json`. Pressed twice it swaps the two. Gear goes back up
  only in the same run and only if it is still where the apply put it.
- `ScenePersistence.swapping` is true during an apply, and nothing writes the room then (half of it is gone).
- Only the host applies in a session; new pieces go out through `on_local_spawn`, the style and finishes as `EV_ROOM_OPTIONS`.

`room_furnishings_tests`; how it looks is `DevTools/room/room_furnishings_probe` (windowed, scratch home). OWED: a headset, a
Quest's time for a swap, a real session.

## Making one

Furnish the room in the game, save it, then:

```bash
python Tools/make_room_layout.py bedroom "90s Bedroom" RetroXR/imported-assets/room_layouts/bedroom_90s
"$godot" --path RetroXR --resolution 640x360 --position 20,20 res://DevTools/room/room_layout_probe.tscn -- \
    --layout=bedroom_90s --from=-1.75,1.75,1.0 --at=1.1,0.75,-0.35 --out=<card>.png
```

then a row in `RoomLayouts._LAYOUTS` (the probe needs the row; give it any picture first). The tool says what it left
out and why. The pictures' `.import` files want the streamed importer (tools.md); the card goes in `Textures/Rooms/`.
A mod registers its own with `ModApi.register_room_layout` (docs/modding.md).

Shipped: `bedroom_90s` (the first launch's), `bedroom_90s_blue` ("Blue Bedroom": the same furniture in the room's
`bedroom_blue` look, the plaid bed and a 2.4 m rug painted by Codex) and `chicago_den`, the Chicago High-Rise as a game den with its bedroom. Its
rugs and pictures were painted by Codex. Its rugs come first in the file, since the furniture stands on them; spots for an
arcade cabinet (left of the wall unit, by the entry), consoles and a computer are left empty.

OWED: a headset, a Quest first launch, an exported build, a session with a layout standing.
