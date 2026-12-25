## RoomLayouts — furnished rooms that come ready-made: a layout is a room as somebody furnished it, shipped as a file.
##
## A layout is a save slot's JSON (ScenePersistence, the same version and the same entries) that the game or a mod
## carries, so whatever a slot can hold a layout can. It stands in its room's slot list under Clean Room, read-only as
## Clean Room is: loading it puts the room back as it was made, saving goes to a slot of the player's own, and the
## periodic autosave gives the player one the same way. Its slot id is "layout:<layout id>", which no saved slot can be
## (those are eight hex digits); a layout whose mod has gone fails to load and leaves the room bare.
##
## Made from a saved room by Tools/make_room_layout.py. Everything a layout names must be there for every player: no
## path into anybody's library, no console or other thing that only a mod has.
class_name RoomLayouts
extends RefCounted

const SLOT_PREFIX := "layout:"

## room, name (its card in the slot list), path (the JSON), thumbnail (16:9).
## Ids are PERSISTED (prefs.json holds the slot a room stands on): never rename one.
const _LAYOUTS: Dictionary = {
	"bedroom_90s": {
		"room": "bedroom",
		"name": "Furnished Bedroom",
		"path": "res://imported-assets/room_layouts/bedroom_90s/layout.json",
		"thumbnail": "res://Textures/Rooms/bedroom_90s.png",
	},
	# The same room in its other look (RoomLook "bedroom_blue", which the file names): a blue wall, plaid on the bed.
	"bedroom_90s_blue": {
		"room": "bedroom",
		"name": "Blue Bedroom",
		"path": "res://imported-assets/room_layouts/bedroom_90s_blue/layout.json",
		"thumbnail": "res://Textures/Rooms/bedroom_90s_blue.png",
	},
	"chicago_den": {
		"room": "chicago",
		"name": "Furnished Apartment",
		"path": "res://imported-assets/room_layouts/chicago_den/layout.json",
		"thumbnail": "res://Textures/Rooms/chicago_den.png",
	},
}

## room id -> the layout it stands on in an install that has never been played (SceneManager.furnish_first_launch).
const FIRST_LAUNCH: Dictionary = {"bedroom": "bedroom_90s"}

static var _overlay := ModOverlayTable.new(_LAYOUTS)


static func row(layout_id: String) -> Dictionary:
	return _overlay.table().get(layout_id, {}) as Dictionary


static func is_layout_slot(slot_id: String) -> bool:
	return slot_id.begins_with(SLOT_PREFIX)


static func slot_of(layout_id: String) -> String:
	return SLOT_PREFIX + layout_id


## The layout's file for a slot id, "" for a slot that is no layout or a layout that is not here.
static func path_of_slot(slot_id: String) -> String:
	return str(row(slot_id.trim_prefix(SLOT_PREFIX)).get("path", "")) if is_layout_slot(slot_id) else ""


static func thumbnail_of_slot(slot_id: String) -> String:
	return str(row(slot_id.trim_prefix(SLOT_PREFIX)).get("thumbnail", "")) if is_layout_slot(slot_id) else ""


## `room_id`'s layouts as slot rows, shipped ones first (ScenePersistence.get_slots).
static func slots_for(room_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var table := _overlay.table()
	for layout_id: String in table:
		if str(table[layout_id]["room"]) == room_id:
			out.append({"id": slot_of(layout_id), "name": str(table[layout_id]["name"]), "readonly": true, "layout": true})
	return out


static func shipped_ids() -> Array:
	return _LAYOUTS.keys()


## Returns "" on success.
static func register_mod_layout(layout_id: String, spec: Dictionary, owner_id: String) -> String:
	if _overlay.is_shipped(layout_id):
		return "'%s' is a shipped layout" % layout_id
	if _overlay.is_mod(layout_id):
		return "'%s' is already registered by mod '%s'" % [layout_id, _overlay.owner_of(layout_id)]
	var room_id := str(spec.get("room", ""))
	if not RoomCatalog.has_slots(room_id):
		return "room '%s' is not here or keeps no save slots" % room_id
	var path := str(spec.get("path", ""))
	if not path.begins_with("res://") or not FileAccess.file_exists(path):
		return "layout file does not exist: '%s'" % path
	var version := int(JsonStore.read_dict(path).get("version", 0))
	if version != ScenePersistence.VERSION:
		return "layout file is version %d, this build reads %d" % [version, ScenePersistence.VERSION]
	var thumbnail := str(spec.get("thumbnail", ""))
	if not thumbnail.is_empty() and not SceneThumbnail.picture_exists(thumbnail):
		print("[RoomLayouts] %s: thumbnail does not exist, ignored: %s" % [layout_id, thumbnail])
		thumbnail = ""
	_overlay.add(layout_id, {"room": room_id, "name": str(spec.get("name", layout_id)), "path": path,
		"thumbnail": thumbnail}, owner_id)
	return ""


static func drop_mod(owner_id: String) -> void:
	_overlay.drop_owner(owner_id)
