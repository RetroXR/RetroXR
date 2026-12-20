## TwoXlCassette — what a 2-XL cassette is, read the way the twixel core reads it.
##
## The talking robot's cassettes are ROMs of the `2-xl` system (ES-DE has no folder for it, so the
## slug is RetroXR's): a .zip of one folder holding the cassette's four MP3 tracks, an optional
## metadata.json and an optional cover picture. The core (twixel, martinellimarco/twixel,
## engine/src/cassette.c) is the authority on what loads, so these rules are ITS rules, restated
## and nothing more:
##
##   - The MP3 files are grouped by folder (hidden files, `__MACOSX`, `Thumbs.db` and `desktop.ini`
##     skipped, at most 8 folders deep). With one folder that is the cassette; with several, the one
##     folder whose files pass the track rule, else the zip is refused ("one cassette per zip").
##   - The track rule: names ending in Track1..Track4 (`track`, an optional separator ` _ -`, an
##     optional `0`, the digit; at the name's start or after a separator; any case), each once. Else
##     exactly four MP3 files, taken in name order. Anything else is refused: the number of FILES in
##     the zip says nothing (a zip with Track1..Track8 loads, on its first four).
##   - metadata.json and the cover sit beside the tracks. The cover: front.jpg, front.jpeg, front.png
##     in that order, else the first other .jpg/.jpeg/.png by name; buttonoverlay.* never.
##
## A twixel cassette is FOUR tracks: the core knows no other (no eight-track cassette exists for it),
## which is why there is no Mego here (docs/dev/2-xl.md). Whether an MP3 decodes is the core's to
## find out at load (`content_load_failed`); this file never opens a track.
##
## Pure statics over files: nothing of the room.
class_name TwoXlCassette
extends RefCounted

const SYSTEMID := "2-xl"
const CORE := "twixel"

## What a medium is to a 2-XL robot.
const FORMAT_FOUR_TRACK := "2xl_four_track"   # a twixel cassette (a 2-xl ROM the core loads)
const FORMAT_COMMON := "common_cassette"      # RetroXR's music cassette (AudioCassette)
const FORMAT_INVALID := "invalid"             # a 2-xl ROM the core would refuse
const FORMAT_OTHER := "other"                 # anything else

## Which media each robot takes, by model id. Only the Tiger is built (the Mego is not: its
## eight-track cartridges have no core, docs/dev/2-xl.md).
const ACCEPTS := {
	"tiger": [FORMAT_FOUR_TRACK, FORMAT_COMMON],
}

## The cassettes' hubs: black plastic (their shells are the compact cassette's own black).
const HUB_COLOR := Color(0.03, 0.03, 0.035)

const MAX_DEPTH := 8
const MAX_COVER_BYTES := 8 * 1024 * 1024
const MAX_META_BYTES := 1024 * 1024

## path -> {mtime, info}: a zip is read once per change.
static var _cache: Dictionary = {}


## The cassette in `path` as the core would take it:
##   ok        bool     whether the core would load it
##   error     String   why not, in the core's words
##   root      String   the folder inside the zip holding the tracks ("" = the zip's root)
##   tracks    Array    the four track entries, track 1 first
##   cover     String   the cover's entry, or ""
##   metadata  Dictionary  metadata.json's object, {} when absent or not an object
##   meta_ok   bool     false when metadata.json is there and is not a JSON object (the core ignores it)
static func inspect(path: String) -> Dictionary:
	var mtime := FileAccess.get_modified_time(path) if FileAccess.file_exists(path) else 0
	var hit: Dictionary = _cache.get(path, {})
	if not hit.is_empty() and int(hit["mtime"]) == mtime and mtime != 0:
		return hit["info"]
	var info := _inspect(path)
	_cache[path] = {"mtime": mtime, "info": info}
	return info


static func _inspect(path: String) -> Dictionary:
	var out := {"ok": false, "error": "", "root": "", "tracks": [], "cover": "", "metadata": {}, "meta_ok": true}
	if path.is_empty() or not FileAccess.file_exists(path):
		out["error"] = "The cassette file is missing."
		return out
	if path.get_extension().to_lower() != "zip":
		out["error"] = "A 2-XL cassette is a .zip (this is .%s)." % path.get_extension()
		return out
	var zip := ZIPReader.new()
	if zip.open(path) != OK:
		out["error"] = "The zip cannot be read (damaged or incomplete)."
		return out
	var files := zip.get_files()
	var groups := {}   # folder -> PackedStringArray of entries
	for entry: String in files:
		if entry.ends_with("/") or excluded_path(entry):
			continue
		var base := entry.get_file()
		if not is_mp3(base):
			continue
		var folder := entry.substr(0, entry.length() - base.length())
		if folder.count("/") > MAX_DEPTH:
			continue
		# A packed array is a value: append to the one in the dictionary, not a copy of it.
		var group: PackedStringArray = groups.get(folder, PackedStringArray())
		group.append(entry)
		groups[folder] = group
	if groups.is_empty():
		out["error"] = "The zip contains no MP3 files."
		zip.close()
		return out
	var root := ""
	var order := []
	if groups.size() == 1:
		root = str(groups.keys()[0])
		var picked := resolve_tracks(groups[root])
		if picked.is_empty():
			out["error"] = "Found %d MP3 file%s, expected 4 or Track1-4." % [(groups[root] as PackedStringArray).size(),
				"" if (groups[root] as PackedStringArray).size() == 1 else "s"]
			zip.close()
			return out
		order = picked
	else:
		var passing := 0
		var keys := groups.keys()
		keys.sort()
		for folder: String in keys:
			var picked := resolve_tracks(groups[folder])
			if picked.is_empty():
				continue
			passing += 1
			if passing == 1:
				root = folder
				order = picked
		if passing != 1:
			out["error"] = "The zip contains %d folders with MP3 files: one cassette per zip." % groups.size()
			zip.close()
			return out
	out["root"] = root
	out["tracks"] = order
	# metadata.json and the cover beside the tracks.
	var cover := ""
	var cover_rank_best := 99
	for entry: String in files:
		if entry.ends_with("/") or excluded_path(entry):
			continue
		var base := entry.get_file()
		if entry.substr(0, entry.length() - base.length()) != root:
			continue
		if base.to_lower() == "metadata.json":
			var bytes := zip.read_file(entry)
			if bytes.size() <= MAX_META_BYTES:
				var parsed: Variant = JSON.parse_string(bytes.get_string_from_utf8())
				if parsed is Dictionary:
					out["metadata"] = parsed
				else:
					out["meta_ok"] = false
			else:
				out["meta_ok"] = false
			continue
		var rank := cover_rank(base)
		if rank == 0:
			continue
		if rank < cover_rank_best or (rank == cover_rank_best and rank == COVER_RANK_OTHER and base < cover.get_file()):
			cover_rank_best = rank
			cover = entry
	out["cover"] = cover
	zip.close()
	out["ok"] = true
	return out


## The four tracks of one folder's MP3 entries, track 1 first, or [] when they break the rule.
static func resolve_tracks(entries: PackedStringArray) -> Array:
	var slot := ["", "", "", ""]
	var dup := false
	for e: String in entries:
		var k := track_number(e.get_file())
		if k >= 1 and k <= 4:
			if not str(slot[k - 1]).is_empty():
				dup = true
			else:
				slot[k - 1] = e
	if not dup and not slot.has(""):
		return slot
	if entries.size() == 4:
		var sorted := Array(entries)
		sorted.sort_custom(func(a: String, b: String) -> bool:
			var c := a.get_file().to_lower().casecmp_to(b.get_file().to_lower())
			if c != 0:
				return c < 0
			return a.get_file() < b.get_file())
		return sorted
	return []


## The track a name says it is (1..4), or 0: the core's tw_track_number_from_name.
static func track_number(name: String) -> int:
	var n := name
	if n.to_lower().ends_with(".mp3"):
		n = n.substr(0, n.length() - 4)
	if n.length() < 6:
		return 0
	var last := n.unicode_at(n.length() - 1)
	if last < 0x31 or last > 0x34:
		return 0
	var digit := last - 0x30
	n = n.substr(0, n.length() - 1)
	if n.ends_with("0"):
		n = n.substr(0, n.length() - 1)
	if not n.is_empty() and " _-".contains(n[n.length() - 1]):
		n = n.substr(0, n.length() - 1)
	if n.length() < 5 or n.substr(n.length() - 5).to_lower() != "track":
		return 0
	n = n.substr(0, n.length() - 5)
	if not n.is_empty() and not " _-.".contains(n[n.length() - 1]):
		return 0
	return digit


static func is_mp3(base: String) -> bool:
	return base.length() > 4 and base.to_lower().ends_with(".mp3")


## A path component that is never part of a cassette (the core's excluded_component).
static func excluded_path(entry: String) -> bool:
	for part: String in entry.split("/", false):
		if part.begins_with(".") or part == "__MACOSX" or part.to_lower() == "thumbs.db" \
				or part.to_lower() == "desktop.ini":
			return true
	return false


const COVER_RANK_OTHER := 4


## The core's cover_rank: 1-3 front.jpg/.jpeg/.png, 4 any other picture, 0 none (buttonoverlay.* never).
static func cover_rank(base: String) -> int:
	var b := base.to_lower()
	if b in ["buttonoverlay.jpg", "buttonoverlay.jpeg", "buttonoverlay.png"]:
		return 0
	if b == "front.jpg":
		return 1
	if b == "front.jpeg":
		return 2
	if b == "front.png":
		return 3
	if (b.ends_with(".jpg") and b.length() > 4) or (b.ends_with(".jpeg") and b.length() > 5) \
			or (b.ends_with(".png") and b.length() > 4):
		return COVER_RANK_OTHER
	return 0


## The robot metadata.json asks for ("new", "old"), or "".
static func model_of(info: Dictionary) -> String:
	var m: Variant = (info.get("metadata", {}) as Dictionary).get("model", "")
	return str(m) if str(m) in ["new", "old"] else ""


## The cassette's label as a file a MediaLabelLoader can decode, made once into the cache, or "" when the cassette
## has no cover (or it is too large for the core to show either). The label is optional: a cassette without one
## loads all the same and wears its title.
##
## A 2-XL cassette's cover is a photo of the WHOLE cassette, standing on its side (the player's set: front.jpg,
## 337 x 540, the head edge at the left). Laid on the label as it is, it was a small sideways cassette in the middle
## of a blurred band. So a photo of a cassette is turned to lie as the model does and cut to the label's own place
## on the shell (label_from_photo); any other picture is used as it is.
static func cover_file(rom_path: String) -> String:
	var info := inspect(rom_path)
	var entry := str(info.get("cover", ""))
	if not bool(info.get("ok", false)) or entry.is_empty():
		return ""
	var dir := "user://cache/2-xl/labels"
	var dest := dir.path_join("%s.png" % rom_path.md5_text())
	if FileAccess.file_exists(dest) \
			and FileAccess.get_modified_time(dest) >= FileAccess.get_modified_time(rom_path):
		return dest
	var zip := ZIPReader.new()
	if zip.open(rom_path) != OK:
		return ""
	var bytes := zip.read_file(entry)
	zip.close()
	if bytes.is_empty() or bytes.size() > MAX_COVER_BYTES:
		print("[2-XL] %s: cover %s not used (%d bytes)" % [rom_path.get_file(), entry, bytes.size()])
		return ""
	var img := Image.new()
	var ext := entry.get_extension().to_lower()
	var err := img.load_png_from_buffer(bytes) if ext == "png" else img.load_jpg_from_buffer(bytes)
	if err != OK or img.is_empty():
		print("[2-XL] %s: cover %s does not decode" % [rom_path.get_file(), entry])
		return ""
	var label := label_from_photo(img)
	print("[2-XL] %s: label from %s (%s)" % [rom_path.get_file(), entry,
		"a photo of the cassette, turned and cut to the label" if label != img else "used as it is"])
	DirAccess.make_dir_recursive_absolute(dir)
	if label.save_png(dest) != OK:
		push_warning("[2-XL] cannot write the label cache %s" % dest)
		return ""
	return dest


## Where the label lies on the cassette's face (CompactCassette's LabelA in the shell's frame, mm: side A +Z, head
## edge -Y), and the shell's own outline a photo of the whole cassette shows.
const SHELL_MM := Rect2(-50.2, -31.9, 100.4, 63.8)
const LABEL_MM := Rect2(-44.8, -14.0, 89.6, 40.4)
## A photo of a cassette is about a shell's proportions (1.57), either way up, give or take the photo's margins.
const PHOTO_ASPECT := Vector2(1.3, 1.8)
## The head edge's band (bare grey plastic) against the far end (the label's coloured paper), each read as brightness
## plus colour along a strip at its end of the long side: the band scores at most this much of the paper. The
## player's 13 photos score 0.30 .. 0.81, a dark shell with a dark label the highest.
const HEAD_BAND_RATIO := 0.88


## `img` turned so the cassette's head edge is at the bottom, and cut to the label's place on the face, when it is a
## photo of a whole cassette: a shell's proportions, and one long end darker than the other (the head edge's band
## of bare plastic, the far end the label's paper); a standing photo with no such band has its head edge taken to be
## at the left, as all the player's scans have. Anything else is returned as it is (the same object).
##
## The label is then printed upside down to a cassette lying head edge down, as on the real cassettes: their labels
## read upright with the openings at the top, the way the robot's door holds them (TwoXlTigerModel.SEAT_BASIS).
static func label_from_photo(img: Image) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	if w == 0 or h == 0:
		return img
	var aspect := maxf(w, h) / float(mini(w, h))
	if aspect < PHOTO_ASPECT.x or aspect > PHOTO_ASPECT.y:
		return img
	# The two short-axis ends of the long side: the left and right strips of a standing photo, top and bottom of a
	# lying one.
	var standing := h > w
	var a := _strip_luma(img, standing, true)
	var b := _strip_luma(img, standing, false)
	var dark := minf(a, b)
	var bright := maxf(a, b)
	var plain := bright <= 0.0 or dark > bright * HEAD_BAND_RATIO
	if plain and not standing:
		return img
	if plain:
		# No band to tell by (a label running over the head edge's plastic, "Giochi ed Indovinelli"): a standing photo
		# is taken the way every one of the player's is, the head edge at the left.
		a = 0.0
		b = 1.0
	var out := img.duplicate() as Image
	if standing:
		# Head edge at the left: a quarter turn anticlockwise puts it at the bottom; at the right, clockwise.
		out.rotate_90(COUNTERCLOCKWISE if a < b else CLOCKWISE)
	elif a < b:
		out.rotate_180()     # head edge at the top
	var ow := out.get_width()
	var oh := out.get_height()
	var u0 := (LABEL_MM.position.x - SHELL_MM.position.x) / SHELL_MM.size.x
	var u1 := (LABEL_MM.end.x - SHELL_MM.position.x) / SHELL_MM.size.x
	# Image rows run down from the shell's top (+Y).
	var v0 := (SHELL_MM.end.y - LABEL_MM.end.y) / SHELL_MM.size.y
	var v1 := (SHELL_MM.end.y - LABEL_MM.position.y) / SHELL_MM.size.y
	var rect := Rect2i(int(u0 * ow), int(v0 * oh), int((u1 - u0) * ow), int((v1 - v0) * oh))
	return out.get_region(rect)


## How bright and coloured a strip along one end of the photo's long side is, 8..20 % in from the edge (the first
## end: left of a standing photo, top of a lying one): mean luminance plus mean saturation of the pixels that are
## not black. Bare plastic is dark and grey, a label's paper bright or coloured.
static func _strip_luma(img: Image, standing: bool, first: bool) -> float:
	var w := img.get_width()
	var h := img.get_height()
	var sum := 0.0
	var n := 0
	for i in 12:
		var across := 0.08 + 0.01 * i
		for j in 24:
			var along := (j + 0.5) / 24.0
			var x: int
			var y: int
			if standing:
				x = int((across if first else 1.0 - across) * (w - 1))
				y = int(along * (h - 1))
			else:
				x = int(along * (w - 1))
				y = int((across if first else 1.0 - across) * (h - 1))
			var c := img.get_pixel(x, y)
			sum += c.get_luminance() + (c.s if c.v > 0.1 else 0.0)
			n += 1
	return sum / n


## What `media` is to a 2-XL robot (FORMAT_*), and why: {format, why}.
static func classify(media: Node) -> Dictionary:
	if media == null:
		return {"format": FORMAT_OTHER, "why": "nothing"}
	if media is AudioCassette:
		return {"format": FORMAT_COMMON, "why": "a music cassette"}
	if media is RetroCartridge and SystemIds.canonical(str(media.get("systemid"))) == SYSTEMID:
		var rom := str(media.get("rom_path"))
		var info := inspect(rom)
		if bool(info["ok"]):
			return {"format": FORMAT_FOUR_TRACK, "why": "a four-track 2-XL cassette"}
		return {"format": FORMAT_INVALID, "why": str(info["error"])}
	return {"format": FORMAT_OTHER, "why": "not a cassette (%s)" % media.name}


## Whether robot `model` takes a medium of `format`.
static func accepts(model: String, format: String) -> bool:
	return (ACCEPTS.get(model, []) as Array).has(format)
