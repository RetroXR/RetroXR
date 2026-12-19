## ModPreviews — the menu copies and pictures a MOD ships, baked when it was packed.
##
## The game ships a copy of each of its own things (MenuThumbBaker.SHIPPED_COPIES),
## in its own look. With mods running that is the wrong look for most of the menu,
## and a headset built every changed thing for real, once, behind a loading curtain:
## 356 of them with the xenu mods (2026-11-29). So a pack carries its own, under
## res://mods/<id>/menu_copies/, written by DevTools/mods/bake_previews on a desk:
##
##   manifest.json   {"format", "twin", "picture", "region", "names": [...],
##                    "noop":   {token: the game's signature of the thing},
##                    "copies": [{"token", "with": ["id@version", ...],
##                                "needs": ["id@version", ...], "not": [id, ...], "file", "picture",
##                                "base", "c": [n], "l": [n], "r": 1}]}
##   <token>.scn     the copy; parts/ its meshes and painted textures, each once
##   <token>.pic     its flat picture (WebP bytes)
##
## WHICH COPY IS RIGHT. A mod's hook matches by class, and wide: a pair of
## headphones watching every jack "touched" every power cord, 290 of the game's 385
## things were touched by some mod, and few were changed by it. So a pack also says
## which things it matches and does NOT change ("noop", measured at the bake: the
## thing was built with the mod and without, and drew the same). The mods that
## shape a thing here are then those that match it less those that say noop, and
## a copy is taken only when it was baked `with` exactly those, at these versions,
## and what they depend on (`needs`) is running at the versions it was baked on.
## Some mods change a thing by a way no hook or id shows (a board inside a cabinet): the
## bake finds them by what the thing loads, and the copy made with one `needs` it, the
## copy made without names it in `not`, and is refused while it runs.
## Anything else -- an old pack with no manifest, another format, a mod nobody
## baked with -- has no copy, and its things are built here as before.
class_name ModPreviews
extends RefCounted

const FORMAT := 1
const DIR := "menu_copies"

## token -> Array of copy entries (names resolved, "dir" and "owner" added).
static var _copies: Dictionary = {}
## token -> {mod id: the game signature it was measured against}.
static var _noops: Dictionary = {}
## Mod ids running with a manifest this build can read.
static var _baked: Dictionary = {}
## Running mods that have none: their things are found and built here.
static var _unbaked: PackedStringArray = []
## token -> the entry chosen (or {}), for the index as it stands.
static var _chosen: Dictionary = {}


static func dir_of(mod_id: String) -> String:
	return "res://mods/%s/%s" % [mod_id, DIR]


## Read the running mods' manifests. `versions` is {id: "id@version"} of the running
## mods; `given` a suite's {id: manifest} in place of the packs' own.
static func index(versions: Dictionary, given: Variant = null) -> void:
	var began := Time.get_ticks_msec()
	_copies.clear()
	_noops.clear()
	_baked.clear()
	_chosen.clear()
	_unbaked = PackedStringArray()
	for id: String in versions:
		var data: Dictionary = {}
		if given is Dictionary:
			data = (given as Dictionary).get(id, {})
		elif FileAccess.file_exists(dir_of(id).path_join("manifest.json")):
			data = JsonStore.read_dict(dir_of(id).path_join("manifest.json"), "ModPreviews")
		if not _readable(id, data):
			_unbaked.append(id)
			continue
		_baked[id] = true
		_take(id, data)
	if not versions.is_empty():
		print("[ModPreviews] %d of %d running mods ship previews: %d things, read in %d ms%s" % [_baked.size(),
			versions.size(), _copies.size(), Time.get_ticks_msec() - began,
			("; none from " + ", ".join(_unbaked.slice(0, 12))) if not _unbaked.is_empty() else ""])


static func _readable(id: String, data: Dictionary) -> bool:
	if data.is_empty():
		return false
	if int(data.get("format", 0)) != FORMAT or int(data.get("twin", 0)) != MenuThumbBaker.TWIN_VERSION \
			or int(data.get("picture", 0)) != MenuThumbBaker.VERSION:
		print("[ModPreviews] %s: its previews are of another format (%s/%s/%s, this build %d/%d/%d): not used" % [id,
			data.get("format"), data.get("twin"), data.get("picture"),
			FORMAT, MenuThumbBaker.TWIN_VERSION, MenuThumbBaker.VERSION])
		return false
	return true


static func _take(id: String, data: Dictionary) -> void:
	var names: Array = data.get("names", [])
	var noop: Dictionary = data.get("noop", {})
	for token: String in noop:
		if not _noops.has(token):
			_noops[token] = {}
		(_noops[token] as Dictionary)[id] = str(noop[token])
	for raw: Variant in data.get("copies", []):
		var row := (raw as Dictionary).duplicate()
		for key: String in ["c", "l"]:
			var out := PackedStringArray()
			for i: Variant in row.get(key, []):
				out.append(str(names[int(i)]))
			row[key] = out
		var with := PackedStringArray()
		for named: Variant in row.get("with", []):
			with.append(mod_id(named))
		with.sort()
		row["with"] = with
		var needs := PackedStringArray()
		for named: Variant in row.get("needs", []):
			needs.append(mod_id(named))
		row["needs"] = needs
		row["not"] = PackedStringArray(row.get("not", []))
		row["owner"] = id
		row["region"] = str(data.get("region", ""))
		var token := str(row["token"])
		if not _copies.has(token):
			_copies[token] = []
		(_copies[token] as Array).append(row)


## The mod a copy names: its id. A copy says WHICH mods it was baked with, and that is all
## that is read: packs baked before 2026-12-05 wrote "id@version", and the version was matched
## too, so one mod's version bump threw away every other pack's copy of each thing it shapes,
## and a pack rebuilt with nothing changed but its number lost its own. A version is a label,
## not what the thing looks like. What keeps a copy from going stale is the packer's check
## (ModPreviewCheck): a pack whose files have changed since its previews were baked does not ship.
static func mod_id(named: Variant) -> String:
	return str(named).get_slice("@", 0)


## The running mods that ship no previews this build can read.
static func unbaked() -> PackedStringArray:
	return _unbaked


## Every token some running mod ships a copy of.
static func tokens() -> Array:
	return _copies.keys()


## The names and files written down for a token the game itself does not ship (a
## mod's own thing): what another mod's hook is matched against. {} when unknown.
static func row_of(token: String) -> Dictionary:
	var best: Dictionary = {}
	for row: Dictionary in _copies.get(token, []):
		if best.is_empty() or (row["with"] as PackedStringArray).size() < (best["with"] as PackedStringArray).size():
			best = row
	return best


## `owners` ({mod id: true}, what matches the thing) less the mods that were
## measured not to change it. A noop measured against another build's thing
## (`game_sig` is this build's) is not taken.
static func without_noops(token: String, owners: Dictionary, game_sig: String) -> Dictionary:
	var said: Dictionary = _noops.get(token, {})
	if said.is_empty():
		return owners
	var out := {}
	for id: String in owners:
		if said.has(id) and _same_base(str(said[id]), game_sig):
			continue
		out[id] = owners[id]
	return out


static func _same_base(baked: String, now: String) -> bool:
	return baked.is_empty() or now.is_empty() or baked == now


## The copy a running mod ships of `token` in the look the running mods give it:
## {"file", "picture"} as res:// paths, or {} when there is none.
## `shapers` is func(row) -> PackedStringArray: the "id@version"s that shape the
## thing, matched against what `row` says it is made of (MenuThumbBaker's rule).
static func copy_of(token: String, versions: Dictionary, game_sig: String, shapers: Callable) -> Dictionary:
	if _chosen.has(token):
		return _chosen[token]
	var out := {}
	var why := PackedStringArray()
	for row: Dictionary in _copies.get(token, []):
		var problem := _problem(token, row, versions, game_sig, shapers)
		if problem.is_empty():
			var dir := dir_of(str(row["owner"]))
			out = {"file": dir.path_join(str(row["file"])), "with": row["with"],
				"picture": dir.path_join(str(row["picture"])) if not str(row.get("picture", "")).is_empty() else ""}
			break
		why.append("%s's (with %s): %s" % [row["owner"], ", ".join(row["with"]), problem])
	if out.is_empty() and not why.is_empty():
		print("[ModPreviews] %s: no baked copy fits: %s" % [token, "; ".join(why)])
	_chosen[token] = out
	return out


static func _problem(token: String, row: Dictionary, versions: Dictionary, game_sig: String, shapers: Callable) -> String:
	for need: Variant in row.get("needs", []):
		if not versions.has(mod_id(need)):
			return "%s is not running" % need
	for other: String in row.get("not", PackedStringArray()):
		if versions.has(other):
			return "%s changes it too" % other
	if not _same_base(str(row.get("base", "")), game_sig):
		return "the game's own thing has changed since"
	if bool(row.get("r", false)) and not token.begins_with("as:") and str(row["region"]) != AppPrefs.mains_region:
		return "baked for outlet region %s" % row["region"]
	var here := PackedStringArray()
	for named: Variant in shapers.call(row):
		here.append(mod_id(named))
	here.sort()
	if here != (row["with"] as PackedStringArray):
		return "shaped here by %s" % (", ".join(here) if not here.is_empty() else "no mod")
	return ""
