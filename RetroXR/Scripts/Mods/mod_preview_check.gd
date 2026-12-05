## ModPreviewCheck -- is a PACK ready to ship: are its menu previews baked into it?
##
## A pack ships its menu previews (ModPreviews: res://mods/<id>/menu_copies/) or each thing it
## adds or changes is BUILT on the player's machine, on the main thread, the first time its
## tile shows (a console: a frame of 200 ms and more, and again whenever a mod it is keyed with
## changes; 297 mods ran here with none baked, 2026-12-05). `pack_mod.gd --check` refuses a
## pack this finds a problem with.
##
## The bake (Tools/bake_mod_previews.py) writes a manifest for EVERY pack of the family it
## bakes, one with nothing to show included, so a pack with none was never baked; and it stamps
## the version it baked ("mod": "id@version"), so previews carried over from an older version
## of the mod do not pass for this one.
##
## Free of the menu's classes on purpose: the packer runs as --script, before any autoload,
## and ModPreviews and MenuThumbBaker do not compile there. The three numbers are theirs,
## restated; `spawn_menu_tests previews/` holds them equal.
class_name ModPreviewCheck
extends RefCounted

## ModPreviews.FORMAT, MenuThumbBaker.TWIN_VERSION, MenuThumbBaker.VERSION, ModPreviews.DIR.
const FORMAT := 1
const TWIN := 4
const PICTURE := 28
const DIR := "menu_copies"

const HOW := "bake it: python Tools/bake_mod_previews.py --packs <folder of packs> --out <folder>"


## Why the pack is not ready to ship, in words, or "" when it is. `data` is its
## menu_copies/manifest.json ({} when it has none), `files` every member of the pack as
## res:// paths, `root` its own folder ("res://mods/<id>/").
static func pack_problem(id: String, version: String, data: Dictionary, files: PackedStringArray,
		root: String) -> String:
	if data.is_empty():
		return "it ships no menu previews (%s%s/manifest.json): %s" % [root, DIR, HOW]
	if int(data.get("format", 0)) != FORMAT or int(data.get("twin", 0)) != TWIN or int(data.get("picture", 0)) != PICTURE:
		return "its menu previews are of another format (%s/%s/%s, this build %d/%d/%d) and would not be used: %s" % [
			data.get("format"), data.get("twin"), data.get("picture"), FORMAT, TWIN, PICTURE, HOW]
	var stamped := str(data.get("mod", ""))
	if stamped != "%s@%s" % [id, version]:
		return "its menu previews were baked for %s, and this is %s@%s: %s" % [
			stamped if not stamped.is_empty() else "no version", id, version, HOW]
	var here := root.path_join(DIR)
	for row: Variant in data.get("copies", []):
		if not (row is Dictionary):
			continue
		for key: String in ["file", "picture"]:
			var name := str((row as Dictionary).get(key, ""))
			if not name.is_empty() and not files.has(here.path_join(name)):
				return "its previews name %s for %s, which is not in the pack: %s" % [name,
					(row as Dictionary).get("token", "?"), HOW]
	return ""
