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
- **A poster's `image_path` may be a `res://` picture** (`Poster._load_image` goes through ResourceLoader: in an export an
  imported picture is no FILE). It is GPU-compressed, where a player's own picture is resident as RGBA. In a session a
  `res://` picture is left alone on a peer (`NetObjectSync._resolve_file_fields`): every install has it.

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

Shipped: `bedroom_90s` (the first launch's) and `chicago_den`, the Chicago High-Rise as a game den with its bedroom. Its
rugs and pictures were painted by Codex. Its rugs come first in the file, since the furniture stands on them; spots for an
arcade cabinet (left of the wall unit, by the entry), consoles and a computer are left empty.

OWED: a headset, a Quest first launch, an exported build, a session with a layout standing.
