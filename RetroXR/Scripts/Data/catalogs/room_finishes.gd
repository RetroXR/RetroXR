## RoomFinishes — what a wall, a floor or a ceiling can be made of: a coat of paint, a wallpaper, boards, a carpet.
##
## Every surface a room offers on its Room Options page (RoomOptionCatalog, type "surface") lists the finishes made for its
## kind, whichever room it is in, so a mod's wallpaper is there for the bedroom and for the high-rise without naming either.
##
## Row fields:
##   label      its name in the list
##   for        the kinds of surface it goes on: "wall", "floor", "ceiling"
##   color      the color the surface comes out, on average. Alone it is PAINT: the surface keeps its own texture (plaster)
##              and is tinted so that it averages this. With a texture it dyes the texture the same way.
##   texture    a tiling picture, with `meters` one tile covers. The others are optional and only a room lit by Godot's
##              lights shows them: normal (OpenGL, +Y up), roughness_tex, ao, roughness (a number, 0.9)
##   mean       the texture's own average color: what `color` is worked out against. Needed with both.
##   glow       true: the texture's alpha is fluorescent dye, which shines in a room with blacklights (the arcade). Elsewhere
##              nothing reads it.
##   swatch     a small square picture for the list; a finish without one shows its color, or its texture
##
## The player's own pictures are finishes too, for any surface (RoomTextures, ids "file:<name>").
##
## Ids are PERSISTED in saved rooms: never rename one. A saved one whose mod has gone leaves the surface as the room was
## made, and is kept for when the mod comes back.
class_name RoomFinishes
extends RefCounted

const KINDS := ["wall", "floor", "ceiling"]
const DIR := "res://imported-assets/room_finishes/"
## The list's own small pictures: drawn by the menu, so they import as the menu's do and not as a model's texture.
const SWATCHES := "res://Textures/Rooms/finishes/"
const BEDROOM := "res://imported-assets/bedroom/materials/"
const CHICAGO := "res://imported-assets/chicago_tower/tex/"

const PAINTED := ["wall", "ceiling"]
const WALL := ["wall"]
const FLOOR := ["floor"]

## Average colors, measured in linear light and written back as sRGB (Tools/gen/gen_room_finishes.py --means).
const MEAN_PLASTER := Color(0.843, 0.828, 0.815)
const MEAN_CARPET := Color(0.736, 0.692, 0.579)
const MEAN_OAK := Color(0.584, 0.473, 0.366)

const _CARPET := {
	"for": FLOOR, "texture": BEDROOM + "Carpet016_1K-JPG_Color.jpg", "meters": 1.25, "mean": MEAN_CARPET,
	"normal": BEDROOM + "Carpet016_1K-JPG_NormalGL.jpg", "roughness_tex": BEDROOM + "Carpet016_1K-JPG_Roughness.jpg",
	"ao": BEDROOM + "Carpet016_1K-JPG_AmbientOcclusion.jpg", "roughness": 1.0,
}
const _OAK := {"for": FLOOR, "texture": CHICAGO + "floor.png", "meters": 2.4, "mean": MEAN_OAK, "roughness": 0.55}

static var _overlay := ModOverlayTable.new(_shipped())


static func _shipped() -> Dictionary:
	return {
		"paint_white": _paint("White", Color(0.9, 0.89, 0.86)),
		"paint_cream": _paint("Cream", Color(0.88, 0.82, 0.69)),
		"paint_sand": _paint("Sand", Color(0.75, 0.67, 0.55)),
		"paint_butter": _paint("Butter Yellow", Color(0.89, 0.78, 0.48)),
		"paint_terracotta": _paint("Terracotta", Color(0.68, 0.41, 0.3)),
		"paint_rose": _paint("Dusty Rose", Color(0.74, 0.54, 0.54)),
		"paint_plum": _paint("Plum", Color(0.35, 0.24, 0.37)),
		"paint_sky": _paint("Sky Blue", Color(0.6, 0.72, 0.8)),
		"paint_slate": _paint("Slate Blue", Color(0.31, 0.39, 0.51)),
		"paint_sage": _paint("Sage Green", Color(0.56, 0.63, 0.51)),
		"paint_forest": _paint("Forest Green", Color(0.2, 0.31, 0.24)),
		"paint_gray": _paint("Soft Gray", Color(0.64, 0.65, 0.66)),
		"paint_charcoal": _paint("Charcoal", Color(0.24, 0.25, 0.27)),
		"paint_midnight": _paint("Midnight Violet", Color(0.2, 0.16, 0.29)),
		"paint_black": _paint("Black", Color(0.12, 0.12, 0.125)),
		"paper_stripes": _paper("Striped Wallpaper", "paper_stripes", 0.6),
		"paper_diamonds": _paper("Diamond Wallpaper", "paper_diamonds", 0.5),
		"paper_plaid": _paper("Plaid Wallpaper", "paper_plaid", 0.5),
		"paper_squiggles": _paper("90s Squiggles Wallpaper", "paper_squiggles", 0.9),
		"wood_panel": {"label": "Wood Paneling", "for": WALL, "texture": DIR + "wood_panel.jpg", "meters": 1.2,
			"normal": DIR + "wood_panel_normal.png", "roughness": 0.6, "swatch": SWATCHES + "wood_panel.png"},
		"brick_red": {"label": "Red Brick", "for": WALL, "texture": DIR + "brick.jpg", "meters": 0.8128,
			"normal": DIR + "brick_normal.png", "roughness": 0.95, "swatch": SWATCHES + "brick_red.png"},
		"brick_white": {"label": "White Painted Brick", "for": WALL, "texture": DIR + "brick_white.jpg", "meters": 0.8128,
			"normal": DIR + "brick_normal.png", "roughness": 0.75, "swatch": SWATCHES + "brick_white.png"},
		"carpet_beige": _over(_CARPET, "Beige Carpet", Color(0.74, 0.67, 0.55)),
		"carpet_gray": _over(_CARPET, "Gray Carpet", Color(0.52, 0.53, 0.55)),
		"carpet_blue": _over(_CARPET, "Blue Carpet", Color(0.26, 0.35, 0.5)),
		"carpet_green": _over(_CARPET, "Green Carpet", Color(0.3, 0.4, 0.31)),
		"carpet_burgundy": _over(_CARPET, "Burgundy Carpet", Color(0.42, 0.18, 0.2)),
		"carpet_purple": _over(_CARPET, "Purple Carpet", Color(0.27, 0.18, 0.39)),
		"carpet_black": _over(_CARPET, "Black Carpet", Color(0.13, 0.13, 0.14)),
		"carpet_lasers": _neon_carpet("Laser Grid Arcade Carpet", "carpet_lasers"),
		"carpet_ribbons": _neon_carpet("Neon Ribbons Arcade Carpet", "carpet_ribbons"),
		"carpet_confetti": _neon_carpet("Confetti Arcade Carpet", "carpet_confetti"),
		"boards_oak": _over(_OAK, "Oak Boards", MEAN_OAK),
		"boards_walnut": _over(_OAK, "Walnut Boards", Color(0.36, 0.26, 0.19)),
		"boards_gray": _over(_OAK, "Gray Washed Boards", Color(0.56, 0.54, 0.51)),
		"tile_checker": {"label": "Checkered Tile", "for": FLOOR, "texture": DIR + "tile_checker.jpg", "meters": 0.6096,
			"roughness": 0.35, "swatch": SWATCHES + "tile_checker.png"},
		"concrete": {"label": "Concrete", "for": FLOOR, "texture": CHICAGO + "concrete.png", "meters": 1.6,
			"roughness": 0.85, "color": Color(0.56, 0.56, 0.55), "mean": Color(0.646, 0.646, 0.638)},
	}


static func _paint(label: String, color: Color) -> Dictionary:
	return {"label": label, "for": PAINTED, "color": color}


static func _paper(label: String, file: String, meters: float) -> Dictionary:
	return {"label": label, "for": WALL, "texture": DIR + file + ".jpg", "meters": meters, "roughness": 0.92,
		"swatch": SWATCHES + file + ".png"}


static func _neon_carpet(label: String, file: String) -> Dictionary:
	return {"label": label, "for": FLOOR, "texture": DIR + file + ".png", "meters": 1.5, "roughness": 1.0, "glow": true,
		"swatch": SWATCHES + file + ".png"}


## `base` under a name and a color of its own.
static func _over(base: Dictionary, label: String, color: Color) -> Dictionary:
	var out := base.duplicate()
	out["label"] = label
	out["color"] = color
	return out


static func has(finish_id: String) -> bool:
	return not row(finish_id).is_empty()


static func row(finish_id: String) -> Dictionary:
	var table := RoomTextures.rows() if RoomTextures.is_file(finish_id) else _overlay.table()
	return table.get(finish_id, {}) as Dictionary


static func ids() -> Array:
	return RoomTextures.rows().keys() + _overlay.table().keys()


static func shipped_ids() -> Array:
	return _shipped().keys()


## The finishes for one kind of surface, in order: the player's own, the shipped ones, mods'.
static func ids_for(kind: String) -> Array[String]:
	var out: Array[String] = []
	for finish_id: String in ids():
		if (row(finish_id)["for"] as Array).has(kind):
			out.append(finish_id)
	return out


## What to put on a surface whose own texture averages `base`: {tint, texture, normal, roughness_tex, ao, roughness,
## tile, glow}, the textures null for none (paint: the surface keeps its own) and `tile` the meters one covers, across and up.
## {} for a finish that is not here, and for the player's own while it is being read (RoomTextures says when it has been).
static func fit(finish_id: String, base: Color) -> Dictionary:
	var r := row(finish_id)
	if r.is_empty():
		return {}
	var maps := {}
	if r.has("file"):
		maps = RoomTextures.pictures(finish_id)
		if maps.is_empty():
			return {}
	else:
		for key: String in ["texture", "normal", "roughness_tex", "ao"]:
			if not str(r.get(key, "")).is_empty():
				maps[key] = load(str(r[key])) as Texture2D
	var texture := maps.get("texture") as Texture2D
	var meters := float(r.get("meters", 1.0))
	var tile := Vector2(meters, meters)
	if texture != null and texture.get_width() > 0:
		tile.y = meters * float(texture.get_height()) / float(texture.get_width())
	var tint := Color.WHITE
	if r.has("color"):
		tint = tint_to(r["color"], base if texture == null else r.get("mean", Color.WHITE) as Color)
	return {"tint": tint, "texture": texture, "normal": maps.get("normal"), "roughness_tex": maps.get("roughness_tex"),
		"ao": maps.get("ao"), "roughness": float(r.get("roughness", 0.9)), "tile": tile, "glow": bool(r.get("glow", false))}


## The tint that makes a texture averaging `mean` average `color`. Multiplied in linear light, as a shader does.
static func tint_to(color: Color, mean: Color) -> Color:
	var c := color.srgb_to_linear()
	var m := mean.srgb_to_linear()
	return Color(c.r / maxf(m.r, 0.001), c.g / maxf(m.g, 0.001), c.b / maxf(m.b, 0.001)).linear_to_srgb()


# ── the list's pictures ───────────────────────────────────────────────────────

const SWATCH_PX := 32
static var _swatches: Dictionary = {}


## The square beside a finish's name: its swatch, or its color, or (a mod's with neither) its texture.
static func swatch(finish_id: String) -> Texture2D:
	if _swatches.has(finish_id):
		return _swatches[finish_id]
	var r := row(finish_id)
	var out: Texture2D = null
	var path := str(r.get("swatch", ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		out = load(path) as Texture2D
	elif r.has("color"):
		out = _plain(r["color"])
	elif r.has("texture") and not r.has("file"):
		out = load(str(r["texture"])) as Texture2D
	_swatches[finish_id] = out
	return out


static func _plain(color: Color) -> Texture2D:
	var img := Image.create_empty(SWATCH_PX, SWATCH_PX, false, Image.FORMAT_RGBA8)
	img.fill(color)
	return ImageTexture.create_from_image(img)


# ── mods ──────────────────────────────────────────────────────────────────────

## Returns "" or why it was refused.
static func register_mod_finish(finish_id: String, spec: Dictionary, owner_id: String) -> String:
	if _overlay.is_mod(finish_id):
		return "already registered by mod '%s'" % _overlay.owner_of(finish_id)
	if str(spec.get("label", "")).strip_edges().is_empty():
		return "a finish needs a label"
	var kinds: Variant = spec.get("for", [])
	if kinds is String:
		kinds = [kinds]
	if not kinds is Array or (kinds as Array).is_empty():
		return "a finish needs `for`: a list of %s" % ", ".join(KINDS)
	for kind: Variant in kinds:
		if not kind is String or not KINDS.has(kind):
			return "a finish is for one of %s; not '%s'" % [", ".join(KINDS), str(kind)]
	if spec.has("color") and not spec["color"] is Color:
		return "a finish's color is a Color"
	if spec.has("glow") and not spec["glow"] is bool:
		return "a finish's glow is true or false"
	var has_texture := not str(spec.get("texture", "")).is_empty()
	if not has_texture and not spec.has("color"):
		return "a finish is a color (paint), a texture, or both"
	if has_texture and spec.has("color") and not spec.get("mean") is Color:
		return "a texture dyed to a `color` needs its own average color, `mean`"
	if has_texture and float(spec.get("meters", 0.0)) <= 0.0:
		return "a texture needs `meters`: how much of the wall one tile covers"
	for key: String in ["texture", "normal", "roughness_tex", "ao", "swatch"]:
		var path := str(spec.get(key, ""))
		if not path.is_empty() and not ResourceLoader.exists(path):
			return "%s does not exist: %s" % [key, path]
	var kept := spec.duplicate(true)
	kept["for"] = kinds
	_overlay.add(finish_id, kept, owner_id)
	_swatches.erase(finish_id)
	return ""


static func owner_of(finish_id: String) -> String:
	return _overlay.owner_of(finish_id)


static func drop_mod(owner_id: String) -> void:
	_overlay.drop_owner(owner_id)
	_swatches.clear()


## For tests, which share process state.
static func clear_mods() -> void:
	_overlay.clear()
	_swatches.clear()
