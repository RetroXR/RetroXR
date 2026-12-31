## RoomCatalog — every room RetroXR can be standing in, in one table.
##
## This replaced four parallel tables that each held a slice of the same fact:
## SceneManager.SCENE_PATHS (id -> .tscn), SCENE_TITLES (the upper-case name the
## loading screen shows), SLOT_ROOMS (which rooms keep save slots), and
## SpawnMenuSceneView.ROOM_TITLES (the menu's own casing). Four places to edit
## for one room, in two files, with nothing checking they agreed — and the two
## title tables in particular were free to drift, since nothing reads both.
##
## Row fields:
##   path        the room's .tscn
##   title       loading-screen copy; upper-case, because that screen shouts
##   menu_title  the SCENE tab's card and its slot header
##   has_slots   rooms you furnish yourself, where a slot IS the room
##   furnishings false for a room with slots whose card has no Furnishings button; optional, true
##   thumbnail   the room card's stock picture (SceneThumbnail), optional; a
##               slot's own picture is shown over it once the room has one
##
## has_slots is the one that is not cosmetic. A room whose contents are authored
## in its own .tscn must not keep slots: a slot of
## what was spawned on top would restore a handful of objects into a room that
## already has its own.
class_name RoomCatalog
extends RefCounted

const _ROOMS: Dictionary = {
	# The Starlight Arcade (RetroXR-models rooms/arcade; the xenu.starlightarcade mod until 2026-12-01). It kept
	# the id: "arcade" names the slot folder and is the room a first launch opens in. The room it replaced,
	# MainScene.tscn, stands behind its STAFF ONLY door (old_arcade_backroom.gd).
	"arcade": {
		"path": "res://Scenes/StarlightArcadeScene.tscn",
		"title": "STARLIGHT ARCADE", "menu_title": "Starlight Arcade", "has_slots": true,
		"thumbnail": "res://Textures/Rooms/arcade.png",
	},
	"bedroom": {
		"path": "res://Scenes/BedroomScene.tscn",
		"title": "90s BEDROOM", "menu_title": "90s Bedroom", "has_slots": true,
		"thumbnail": "res://Textures/Rooms/bedroom.png",
	},
	# A 37th-floor apartment over Lincoln Park in a blizzard, with a balcony (RetroXR-models rooms/chicago).
	"chicago": {
		"path": "res://Scenes/ChicagoHighRiseScene.tscn",
		"title": "CHICAGO HIGH-RISE", "menu_title": "Chicago High-Rise", "has_slots": true,
		"thumbnail": "res://Textures/Rooms/chicago.png",
	},
	"passthrough": {
		"path": "res://Scenes/PassthroughScene.tscn",
		"title": "PASSTHROUGH", "menu_title": "Passthrough AR", "has_slots": true,
		# The player's real room is furnished already.
		"furnishings": false,
	},
}

## Rooms contributed by mods, merged after the shipped ones.
static var _overlay := ModOverlayTable.new(_ROOMS)


static func _table() -> Dictionary:
	return _overlay.table()


static func has(room_id: String) -> bool:
	return _table().has(room_id)


static func ids() -> Array:
	return _table().keys()


## The row for a room, or {} — never null, so a caller can .get() through it.
static func row(room_id: String) -> Dictionary:
	return _table().get(room_id, {}) as Dictionary


static func path_of(room_id: String) -> String:
	return str(row(room_id).get("path", ""))


## Loading-screen copy. Falls back to the id rather than to empty, so a room with
## a missing title still says something while it builds.
static func title_of(room_id: String) -> String:
	return str(row(room_id).get("title", room_id.to_upper()))


static func menu_title_of(room_id: String) -> String:
	var r := row(room_id)
	return str(r.get("menu_title", r.get("title", room_id)))


## The stock picture's path, or "" for a room without one (passthrough: its
## picture is whatever the headset sees).
static func thumbnail_of(room_id: String) -> String:
	return str(row(room_id).get("thumbnail", ""))


static func has_slots(room_id: String) -> bool:
	return bool(row(room_id).get("has_slots", false))


## Whether the room's card offers its furnishing layouts (RoomFurnishings).
static func has_furnishings(room_id: String) -> bool:
	return has_slots(room_id) and bool(row(room_id).get("furnishings", true))


## Every room that keeps save slots, in table order. Was SceneManager.SLOT_ROOMS.
static func slot_rooms() -> Array[String]:
	var out: Array[String] = []
	for room_id: String in _table():
		if has_slots(room_id):
			out.append(room_id)
	return out


## True for a room a mod brought. The SCENE tab uses it to mark them, and a save
## slot belonging to one is left alone rather than pruned when the mod is absent.
static func is_mod_room(room_id: String) -> bool:
	return _overlay.is_mod(room_id)


static func owner_of(room_id: String) -> String:
	return _overlay.owner_of(room_id)


## Register a mod room. Returns "" on success.
static func register_mod_room(room_id: String, spec: Dictionary, owner_id: String) -> String:
	if _ROOMS.has(room_id):
		return "'%s' is a shipped room" % room_id
	if _overlay.is_mod(room_id):
		return "'%s' is already registered by mod '%s'" % [room_id, owner_of(room_id)]
	var path := str(spec.get("path", ""))
	if path.is_empty():
		return "no path"
	# ResourceLoader, not FileAccess: a res:// path inside a mounted pack is
	# remapped, and FileAccess.file_exists reports false for every one of them.
	if not ResourceLoader.exists(path):
		return "scene does not exist: %s" % path
	var menu_title := str(spec.get("menu_title", spec.get("title", room_id)))
	# Optional, and a wrong one costs the card its picture, not the mod its room.
	var thumbnail := str(spec.get("thumbnail", ""))
	if not thumbnail.is_empty() and not SceneThumbnail.picture_exists(thumbnail):
		print("[RoomCatalog] room %s: thumbnail does not exist, ignored: %s" % [room_id, thumbnail])
		thumbnail = ""
	# None given: the pack's own thumbnail.png, the 16:9 picture every pack ships
	# for its mod.io page. A raw PNG in the pack (no .import), which is why
	# SceneThumbnail reads it as bytes.
	if thumbnail.is_empty():
		var pack_picture := "res://mods/%s/%s" % [owner_id, ModManifest.THUMBNAIL_NAME]
		if SceneThumbnail.picture_exists(pack_picture):
			thumbnail = pack_picture
			print("[RoomCatalog] room %s: card picture is the pack's %s" % [room_id, pack_picture])
	_overlay.add(room_id, {
		"path": path,
		"title": str(spec.get("title", menu_title.to_upper())),
		"menu_title": menu_title,
		"has_slots": bool(spec.get("has_slots", true)),
		"thumbnail": thumbnail,
	}, owner_id)
	return ""


static func drop_mod(owner_id: String) -> void:
	_overlay.drop_owner(owner_id)
