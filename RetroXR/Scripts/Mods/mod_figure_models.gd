## ModFigureModels — the models mods give particular toys-to-life figures.
##
## The game stands every figure as a standee on its line's base (ToyFigure). A
## mod gives a figure its real look by naming WHICH figure, by what the tag says
## it is, never by a hash of the dump: a dump carries its tag's own UID and the
## game's save (a Skylander's level and gold, an amiibo's app data), so two
## copies of one character hash apart and one copy's hash moves as it is played.
##
## A key is one of:
##   amiibo        the figure's 8-byte id as 16 hex digits, "head" then "tail"
##                 as amiibo databases list them: "0000000000000002" is Mario
##                 (Smash). Separators and a 0x are ignored, case too.
##   skylanders    "<character id>" or "<character id>/<variant id>", the two
##                 little-endian words at 0x10 and 0x1C of block 1, in decimal
##                 (or 0x hex). A variant's own model wins over the character's.
##   any line      "name:<file name>", the dump's file name without its
##                 extension, any case: what Infinity and Dimensions figures
##                 are matched by, as their ids are encrypted on the tag.
##
## The row is {scene, on_base}: `scene` a PackedScene of the WHOLE figure, base
## included, its origin the middle of the base's underside (where the tag is),
## +Y up and its front toward +Z; with `on_base` true the model stands on the
## game's own base instead, its origin at the base's top, and the name stays
## printed round it. The model is looks only: its collision is the figure's,
## fitted to the model's bounds, and any physics body in it is switched off.
##
## One mod per key: a second is told who has it.
class_name ModFigureModels
extends RefCounted

## systemid -> {key -> {owner, scene, on_base, key}}
static var _rows: Dictionary = {}


## The key as stored, or "" when it is not a key for that line.
static func normalize_key(systemid: String, key: String) -> String:
	var k := key.strip_edges()
	if k.to_lower().begins_with("name:"):
		var stem := k.substr(5).strip_edges().to_lower()
		for ext: String in (FigureShelves.SPECS.get(systemid, {"exts": []}) as Dictionary)["exts"]:
			if stem.ends_with("." + ext):
				stem = stem.get_basename()
		return "" if stem.is_empty() else "name:" + stem
	match systemid:
		FigureShelves.AMIIBO:
			var hex := k.to_lower().replace("0x", "")
			for sep: String in ["-", " ", ":", "_"]:
				hex = hex.replace(sep, "")
			return hex if hex.length() == 16 and hex.is_valid_hex_number() else ""
		FigureShelves.SKYLANDERS:
			var parts := k.split("/")
			if parts.size() > 2:
				return ""
			var nums: Array[int] = []
			for p: String in parts:
				var n := _number(p.strip_edges())
				if n < 0 or n > 0xFFFF:
					return ""
				nums.append(n)
			return str(nums[0]) if nums.size() == 1 else "%d/%d" % [nums[0], nums[1]]
	return ""


static func _number(s: String) -> int:
	if s.to_lower().begins_with("0x"):
		var h := s.substr(2)
		return h.hex_to_int() if not h.is_empty() and h.is_valid_hex_number() else -1
	return s.to_int() if s.is_valid_int() else -1


## The mod holding a key, or "".
static func owner_of(systemid: String, key: String) -> String:
	var k := normalize_key(systemid, key)
	var row: Variant = (_rows.get(systemid, {}) as Dictionary).get(k)
	return "" if row == null else str((row as Dictionary)["owner"])


## "" on success, else why the row was refused.
static func register(systemid: String, key: String, row: Dictionary, owner_id: String) -> String:
	if not FigureShelves.handles(systemid):
		return "'%s' is not a figure line (%s)" % [systemid, ", ".join(FigureShelves.SYSTEMIDS)]
	var k := normalize_key(systemid, key)
	if k.is_empty():
		return "'%s' is not a %s key: %s" % [key, systemid, _key_help(systemid)]
	var scene := str(row.get("scene", ""))
	if scene.is_empty() or not ResourceLoader.exists(scene):
		return "scene does not exist: %s" % scene
	var held := owner_of(systemid, k)
	if not held.is_empty() and held != owner_id:
		return "%s %s already has a model from mod '%s'" % [systemid, k, held]
	if not _rows.has(systemid):
		_rows[systemid] = {}
	(_rows[systemid] as Dictionary)[k] = {"owner": owner_id, "scene": scene,
		"on_base": bool(row.get("on_base", false)), "key": k}
	return ""


static func _key_help(systemid: String) -> String:
	match systemid:
		FigureShelves.AMIIBO:
			return "16 hex digits (head + tail) or name:<file name>"
		FigureShelves.SKYLANDERS:
			return "<character id>, <character id>/<variant id> or name:<file name>"
	return "name:<file name>"


## The row for a shelf row (FigureShelves.row_for), or {}: the tag's id with its
## variant, then the id alone, then the file name.
static func lookup(systemid: String, figure: Dictionary) -> Dictionary:
	var rows: Dictionary = _rows.get(systemid, {})
	if rows.is_empty():
		return {}
	var tries: Array[String] = []
	var id := str(figure.get("id", ""))
	if not id.is_empty():
		tries.append(id)
		if id.contains("/"):
			tries.append(id.get_slice("/", 0))
	var name := str(figure.get("name", ""))
	if not name.is_empty():
		tries.append("name:" + name.to_lower())
	for k: String in tries:
		if rows.has(k):
			return rows[k]
	return {}


## Every key a mod holds, for the Mods page and a withdraw.
static func keys_of(owner_id: String) -> Array[String]:
	var out: Array[String] = []
	for sid: String in _rows:
		for k: String in _rows[sid]:
			if str(_rows[sid][k]["owner"]) == owner_id:
				out.append("%s %s" % [sid, k])
	return out


static func drop_mod(owner_id: String) -> void:
	var dropped := 0
	for sid: String in _rows:
		var rows: Dictionary = _rows[sid]
		for k: String in rows.keys():
			if str(rows[k]["owner"]) == owner_id:
				rows.erase(k)
				dropped += 1
	if dropped > 0:
		print("[Mods] %s withdrew %d figure model(s)" % [owner_id, dropped])
