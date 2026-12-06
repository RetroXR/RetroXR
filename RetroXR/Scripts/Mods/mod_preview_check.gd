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
## each with a FINGERPRINT of the pack's own files as they were when it was baked ("content").
## A pack whose files have changed since does not pass: its previews are of what it was. Not
## its version: a version is a label, a bump with nothing else changed made good previews fail
## and a change with no bump let stale ones through (the first form of this check, 2026-12-05).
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


## Is `path` (a member, "mods/<id>/..." or "res://mods/<id>/...") part of what the mod IS, for
## the fingerprint: its own files, less its previews (they are what is being stamped), its
## mod.json (the version lives there, and a bump is not a change to how a thing looks) and its
## thumbnail (the mod's page, not a thing).
static func counted(path: String, id: String) -> bool:
	var own := "mods/%s/" % id
	var p := path.trim_prefix("res://")
	if not p.begins_with(own) or p.ends_with("/"):
		return false
	var rest := p.trim_prefix(own)
	return not rest.begins_with(DIR + "/") and rest != "mod.json" and rest != "thumbnail.png"


## The fingerprint of a pack's own files: `members` is [[path, size, md5 of its bytes as hex], ...]
## for every counted() member, in any order. The bake computes the same from the zip.
static func fingerprint(members: Array) -> String:
	var lines := PackedStringArray()
	for m: Array in members:
		lines.append("%s\t%d\t%s" % [str(m[0]).trim_prefix("res://"), int(m[1]), str(m[2])])
	lines.sort()
	return ("\n".join(lines) + "\n").md5_text()


## Why the pack is not ready to ship, in words, or "" when it is. `data` is its
## menu_copies/manifest.json ({} when it has none), `files` every member of the pack as
## res:// paths, `root` its own folder ("res://mods/<id>/"), `content_now` the fingerprint()
## of the pack as it is.
static func pack_problem(data: Dictionary, files: PackedStringArray, root: String, content_now: String) -> String:
	if data.is_empty():
		return "it ships no menu previews (%s%s/manifest.json): %s" % [root, DIR, HOW]
	if int(data.get("format", 0)) != FORMAT or int(data.get("twin", 0)) != TWIN or int(data.get("picture", 0)) != PICTURE:
		return "its menu previews are of another format (%s/%s/%s, this build %d/%d/%d) and would not be used: %s" % [
			data.get("format"), data.get("twin"), data.get("picture"), FORMAT, TWIN, PICTURE, HOW]
	var baked_from := str(data.get("content", ""))
	if baked_from.is_empty():
		return "its menu previews do not say what they were baked from (an older bake): %s" % HOW
	if baked_from != content_now:
		return "its files have changed since its menu previews were baked, which are of what it was: %s" % HOW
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
