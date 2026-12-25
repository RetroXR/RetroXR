## RoomOptionCatalog — what each room lets the player change about itself: the rows of the SCENE tab's Room Options page.
##
## A room with no row here has no such page. What the player picked is not kept here but in the room that wears it
## (RoomOptions), and in its save slot.
##
## Row fields:
##   type      "surface"  a wall, a floor, a ceiling: takes a finish (RoomFinishes)
##             "switch"   a thing that is there or is not
##             "choice"   one of `choices` ([[label, value], ...]), for a room's own script to act on
##   label     its name on the page
##   group     the heading it stands under
##   hint      a sentence about it (optional)
##   default   a switch's or a choice's value in the room as it was made (a switch: true). A surface's is always the
##             room's own finish, and has no id.
##   of        a surface: "wall", "floor" or "ceiling"
##   meshes    a surface: the MeshInstance3Ds that wear it, by path from the room's root
##   slot      a surface: which of the mesh's materials (0)
##   base      a surface: its own texture's average color, which paint is worked out against (white)
##   sense     a surface: which way the texture runs along the wall, seen from inside the room (RoomOptions.dress)
##   nodes     a switch: the nodes it shows and hides, by path
##
## A row with no `meshes` or `nodes` is acted on by the room itself: any node in the group "room_option_listener" is told
## of every option as it changes (RoomOptions).
##
## Option ids are PERSISTED in the room's slots: never rename one.
##
## Offer only what can go without leaving something behind. The light in these rooms is baked: a thing big enough to cast a
## shadow in the bake leaves the shadow on the floor when it is hidden, and a wall's color is in the light round it only as
## it was when baked.
class_name RoomOptionCatalog
extends RefCounted

const TYPES := ["surface", "switch", "choice"]

## Seen from inside the room, a world-space texture runs to the right along the window's wall and the wall opposite the
## door, and to the left along the other two. Up it is drawn upside down along all four.
const RIGHT := Vector2(1, -1)
const LEFT := Vector2(-1, -1)

const _ROOMS: Dictionary = {
	"bedroom": {
		"wall_window": {"type": "surface", "of": "wall", "group": "Walls", "label": "Window Wall", "sense": RIGHT,
			"base": RoomFinishes.MEAN_PLASTER,
			"meshes": ["Room/NorthWallW", "Room/NorthWallE", "Room/NorthWallSill", "Room/NorthWallHead"]},
		"wall_far": {"type": "surface", "of": "wall", "group": "Walls", "label": "Wall Across from the Door", "sense": RIGHT,
			"base": RoomFinishes.MEAN_PLASTER, "meshes": ["Room/EastWall"]},
		"wall_closet": {"type": "surface", "of": "wall", "group": "Walls", "label": "Closet Wall", "sense": LEFT,
			"base": RoomFinishes.MEAN_PLASTER, "meshes": ["Room/SouthWallW", "Room/SouthWallE", "Room/SouthWallHead"]},
		"wall_door": {"type": "surface", "of": "wall", "group": "Walls", "label": "Door Wall", "sense": LEFT,
			"base": RoomFinishes.MEAN_PLASTER, "meshes": ["Room/WestWallN", "Room/WestWallS", "Room/WestWallHead"]},
		"floor": {"type": "surface", "of": "floor", "group": "Floor and Ceiling", "label": "Floor",
			"base": RoomFinishes.MEAN_CARPET, "meshes": ["Floor/MeshInstance3D", "Closet/Base", "Closet/Threshold"]},
		"ceiling": {"type": "surface", "of": "ceiling", "group": "Floor and Ceiling", "label": "Ceiling",
			"base": RoomFinishes.MEAN_PLASTER, "meshes": ["Room/Ceiling"]},
		"window_lights": {"type": "switch", "group": "Things in the Room", "label": "String Lights on the Window",
			"nodes": ["WindowLights"]},
		"sun_dust": {"type": "switch", "group": "Things in the Room", "label": "Dust in the Sunlight",
			"nodes": ["SunDust"]},
		"time_lever": {"type": "switch", "group": "Things in the Room", "label": "Time of Day Lever",
			"hint": "Hiding the lever leaves the time of day where it is.", "nodes": ["Furniture/TimeLever"]},
	},
	# The set wears one material a room, made anew each visit: chicago_set.gd puts the finish on it (set_room_option).
	"chicago": {
		"living_walls": {"type": "surface", "of": "wall", "group": "Living Room", "label": "Walls",
			"base": Color(0.865, 0.854, 0.832)},
		"living_floor": {"type": "surface", "of": "floor", "group": "Living Room", "label": "Floor",
			"base": RoomFinishes.MEAN_OAK},
		"living_ceiling": {"type": "surface", "of": "ceiling", "group": "Living Room", "label": "Ceiling",
			"base": Color(0.906, 0.906, 0.896)},
		"bed_walls": {"type": "surface", "of": "wall", "group": "Bedroom", "label": "Walls",
			"base": Color(0.865, 0.854, 0.832)},
		"bed_floor": {"type": "surface", "of": "floor", "group": "Bedroom", "label": "Floor",
			"base": RoomFinishes.MEAN_OAK},
		"bed_ceiling": {"type": "surface", "of": "ceiling", "group": "Bedroom", "label": "Ceiling",
			"base": Color(0.906, 0.906, 0.896)},
		"snowfall": {"type": "switch", "group": "Outside", "label": "Falling Snow",
			"hint": "The flakes near the windows. The snow on the balcony and over the city stays."},
	},
	# As the high-rise's: starlight_set.gd acts on them. `base` is what its paint goes on (its UNDERCOAT), not the room's
	# own texture.
	"arcade": {
		"walls": {"type": "surface", "of": "wall", "group": "Walls, Floor and Ceiling", "label": "Walls",
			"base": Color(0.865, 0.854, 0.832)},
		"floor": {"type": "surface", "of": "floor", "group": "Walls, Floor and Ceiling", "label": "Floor"},
		"ceiling": {"type": "surface", "of": "ceiling", "group": "Walls, Floor and Ceiling", "label": "Ceiling",
			"base": Color(0.821, 0.825, 0.802)},
		"rain": {"type": "switch", "group": "Rain and Sound", "label": "Rain",
			"hint": "On the glass, over the parking lot, and the sound of it. The ground outside stays wet."},
		"neon_buzz": {"type": "switch", "group": "Rain and Sound", "label": "Neon Buzz",
			"hint": "The hum of the neon sign."},
	},
}

static var _overlay := ModOverlayTable.new(_flat())


## The rows by "<room>/<option>", which is what tells two rooms' floors apart.
static func _flat() -> Dictionary:
	var out := {}
	for room_id: String in _ROOMS:
		for option_id: String in _ROOMS[room_id]:
			var r: Dictionary = (_ROOMS[room_id][option_id] as Dictionary).duplicate()
			r["room"] = room_id
			r["id"] = option_id
			out[_key(room_id, option_id)] = r
	return out


static func _key(room_id: String, option_id: String) -> String:
	return "%s/%s" % [room_id, option_id]


## A room's options, in the order they were written: shipped, then mods'.
static func rows_for(room_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var table := _overlay.table()
	for key: String in table:
		if str(table[key]["room"]) == room_id:
			out.append(table[key])
	return out


static func has_options(room_id: String) -> bool:
	return not rows_for(room_id).is_empty()


static func row(room_id: String, option_id: String) -> Dictionary:
	return _overlay.table().get(_key(room_id, option_id), {}) as Dictionary


## An option's value in the room as it was made.
static func default_of(r: Dictionary) -> Variant:
	match str(r.get("type", "")):
		"surface":
			return ""
		"switch":
			return bool(r.get("default", true))
	return r.get("default")


## Whether `value` is one this option can have. A finish nobody has registered is not (its mod is off).
static func allows(r: Dictionary, value: Variant) -> bool:
	match str(r.get("type", "")):
		"surface":
			return value is String and (value == "" or (RoomFinishes.has(value)
				and (RoomFinishes.row(value)["for"] as Array).has(r["of"])))
		"switch":
			return value is bool
		"choice":
			for choice: Array in r["choices"]:
				if same(choice[1], value):
					return true
	return false


## Equal, for values that have been through JSON (where 2 comes back as 2.0) and for ones of different types, which
## GDScript will not compare.
static func same(a: Variant, b: Variant) -> bool:
	if (a is int or a is float) and (b is int or b is float):
		return is_equal_approx(float(a), float(b))
	return typeof(a) == typeof(b) and a == b


# ── mods ──────────────────────────────────────────────────────────────────────

## Add one option to a room, a mod's own or a shipped one. Returns "" or why it was refused.
static func register_mod_option(room_id: String, option_id: String, spec: Dictionary, owner_id: String) -> String:
	if not RoomCatalog.has(room_id):
		return "there is no room '%s' (register the room first)" % room_id
	var key := _key(room_id, option_id)
	if _overlay.is_mod(key):
		return "already registered by mod '%s'" % _overlay.owner_of(key)
	var type := str(spec.get("type", ""))
	if not TYPES.has(type):
		return "an option's type is one of %s; not '%s'" % [", ".join(TYPES), type]
	if str(spec.get("label", "")).strip_edges().is_empty():
		return "an option needs a label"
	for field: String in ["meshes", "nodes"]:
		if spec.has(field):
			var paths: Variant = spec[field]
			if not paths is Array or not (paths as Array).all(func(p: Variant) -> bool: return p is String):
				return "`%s` is a list of node paths from the room's root" % field
	match type:
		"surface":
			if not RoomFinishes.KINDS.has(str(spec.get("of", ""))):
				return "a surface is `of` one of %s" % ", ".join(RoomFinishes.KINDS)
			if spec.has("base") and not spec["base"] is Color:
				return "a surface's `base` is a Color"
			if spec.has("sense") and not spec["sense"] is Vector2:
				return "a surface's `sense` is a Vector2"
		"choice":
			var choices: Variant = spec.get("choices", [])
			if not choices is Array or (choices as Array).size() < 2:
				return "a choice needs `choices`: at least two [label, value] pairs"
			for choice: Variant in choices:
				if not choice is Array or (choice as Array).size() < 2 or not RoomOptions.is_plain((choice as Array)[1]):
					return "each of `choices` is [label, value], the value a number, a string or a bool"
	var kept := spec.duplicate(true)
	kept["room"] = room_id
	kept["id"] = option_id
	if type == "choice":
		if not kept.has("default"):
			kept["default"] = kept["choices"][0][1]
		if not allows(kept, kept["default"]):
			return "a choice's default is one of its choices"
	_overlay.add(key, kept, owner_id)
	return ""


static func owner_of(room_id: String, option_id: String) -> String:
	return _overlay.owner_of(_key(room_id, option_id))


static func drop_mod(owner_id: String) -> void:
	_overlay.drop_owner(owner_id)


## For tests, which share process state.
static func clear_mods() -> void:
	_overlay.clear()
