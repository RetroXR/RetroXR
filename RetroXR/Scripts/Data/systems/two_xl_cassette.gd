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
## The group an ordinary cassette deck's bay takes (cassette_player.tscn, a mod's hi-fi): a 2-XL cassette joins it
## (RetroCartridge._apply_tape_shell), so a deck takes it as it takes a music tape and plays its sides (TwoXlDeckTape).
const DECK_GROUP := &"audio_cassette"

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
## Their shells' black (the compact cassette's own Cassette_Shell): side B has no label, only this.
const SHELL_COLOR := Color(0.014, 0.014, 0.015)

const MAX_DEPTH := 8
const MAX_COVER_BYTES := 8 * 1024 * 1024
const MAX_META_BYTES := 1024 * 1024

## path -> {mtime, info}: a zip is read once per change.
static var _cache: Dictionary = {}
static var _seconds_cache: Dictionary = {}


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
## The cover is shown as the core shows it (label_from_photo), then cut and turned onto the cassette's label.
static func cover_file(rom_path: String) -> String:
	var info := inspect(rom_path)
	var entry := str(info.get("cover", ""))
	if not bool(info.get("ok", false)) or entry.is_empty():
		return ""
	var dir := "user://cache/2-xl/labels"
	var dest := dir.path_join("%s_v%d.png" % [rom_path.md5_text(), LABEL_VERSION])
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
	print("[2-XL] %s: label from %s (%dx%d -> %dx%d)" % [rom_path.get_file(), entry, img.get_width(), img.get_height(),
		label.get_width(), label.get_height()])
	DirAccess.make_dir_recursive_absolute(dir)
	if label.save_png(dest) != OK:
		push_warning("[2-XL] cannot write the label cache %s" % dest)
		return ""
	return dest


## Layer III bitrates (kbps) by index, MPEG-1 and MPEG-2 / 2.5; sample rates by version (3, 2, 0) and index.
const MP3_KBPS_V1 := [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320]
const MP3_KBPS_V2 := [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160]
const MP3_RATES := {3: [44100, 48000, 32000], 2: [22050, 24000, 16000], 0: [11025, 12000, 8000]}
## Where the label lies on the cassette's face (CompactCassette's LabelA in the shell's frame, mm: side A +Z, head
## edge -Y), and the shell's own outline a photo of the whole cassette shows.
## Bumped whenever label_from_photo changes what it makes: the cached labels and the menu's pictures of the cassettes
## (MenuThumbBaker's key) are made again.
const LABEL_VERSION := 4
const SHELL_MM := Rect2(-50.2, -31.9, 100.4, 63.8)
const LABEL_MM := Rect2(-44.8, -14.0, 89.6, 40.4)
## A picture this much wider than tall, once turned, is a photo of a whole cassette (a shell is 1.57), and is cut
## to the label's place on it; any other picture is fitted whole.
const PHOTO_ASPECT := Vector2(1.3, 1.8)


## The cover as the label of side A, in the shell's frame.
##
## The core's own rule first (twixel engine/src/render.c, the cover thumbnail and popup): a portrait cover (taller
## than 1.1 x its width: a cassette photographed standing on its end) is turned a quarter CLOCKWISE, which puts the
## tape opening at the top and the printed title upright under the window. Every cover is then as the core shows it:
## upright with the head edge up. A Tiger 2-XL cassette is printed to be read that way, and stands so in the robot's
## door (TwoXlTigerModel.SEAT_BASIS).
##
## Then a photo of the whole cassette is cut to the label's place on the shell, and laid on the label as it reads: the
## title upright on the cassette as the game draws every cassette (head edge down: in a hand, on a menu tile, in the
## robot's door).
static func label_from_photo(img: Image) -> Image:
	var out := img.duplicate() as Image
	if out.get_width() == 0 or out.get_height() == 0:
		return out
	if out.get_height() * 10 > out.get_width() * 11:
		out.rotate_90(CLOCKWISE)
	var aspect := float(out.get_width()) / out.get_height()
	if aspect >= PHOTO_ASPECT.x and aspect <= PHOTO_ASPECT.y:
		var ow := out.get_width()
		var oh := out.get_height()
		var u0 := (LABEL_MM.position.x - SHELL_MM.position.x) / SHELL_MM.size.x
		var u1 := (LABEL_MM.end.x - SHELL_MM.position.x) / SHELL_MM.size.x
		# Head edge at the top: rows run from the shell's -Y.
		var v0 := (LABEL_MM.position.y - SHELL_MM.position.y) / SHELL_MM.size.y
		var v1 := (LABEL_MM.end.y - SHELL_MM.position.y) / SHELL_MM.size.y
		out = out.get_region(Rect2i(int(u0 * ow), int(v0 * oh), int((u1 - u0) * ow), int((v1 - v0) * oh)))
	return out


## How long the cassette's tape runs (seconds): track 1's length, read off its MP3 (the Xing / Info or VBRI frame count,
## else the constant bitrate over the audio's bytes). 0 when it cannot be read. Cached per file.
static func tape_seconds(path: String) -> float:
	var mtime := FileAccess.get_modified_time(path) if FileAccess.file_exists(path) else 0
	var hit: Dictionary = _seconds_cache.get(path, {})
	if not hit.is_empty() and int(hit["mtime"]) == mtime:
		return float(hit["s"])
	var secs := 0.0
	var info := inspect(path)
	if info["ok"] and not (info["tracks"] as Array).is_empty():
		var zip := ZIPReader.new()
		if zip.open(path) == OK:
			secs = mp3_seconds(zip.read_file(str(info["tracks"][0])))
			zip.close()
	_seconds_cache[path] = {"mtime": mtime, "s": secs}
	return secs


## An MP3's length in seconds from its first frame (0 when no MPEG audio frame is found).
static func mp3_seconds(b: PackedByteArray) -> float:
	var at := 0
	if b.size() > 10 and b[0] == 0x49 and b[1] == 0x44 and b[2] == 0x33:      # "ID3"
		at = 10 + ((b[6] & 0x7f) << 21 | (b[7] & 0x7f) << 14 | (b[8] & 0x7f) << 7 | (b[9] & 0x7f))
		if b[5] & 0x10:
			at += 10
	var limit := mini(b.size() - 4, at + 65536)
	while at < limit and not (b[at] == 0xff and (b[at + 1] & 0xe0) == 0xe0 and (b[at + 1] >> 1) & 3 == 1 \
			and (b[at + 2] >> 4) not in [0, 15] and (b[at + 2] >> 2) & 3 != 3):
		at += 1
	if at >= limit:
		return 0.0
	var version := (b[at + 1] >> 3) & 3          # 3 MPEG-1, 2 MPEG-2, 0 MPEG-2.5
	var mpeg1 := version == 3
	var kbps: int = (MP3_KBPS_V1 if mpeg1 else MP3_KBPS_V2)[b[at + 2] >> 4]
	var rate: int = MP3_RATES[version][(b[at + 2] >> 2) & 3] if MP3_RATES.has(version) else 0
	if kbps == 0 or rate == 0:
		return 0.0
	var per_frame := 1152 if mpeg1 else 576
	var mono := (b[at + 3] >> 6) == 3
	var xing := at + 4 + (17 if mono else 32) if mpeg1 else at + 4 + (9 if mono else 17)
	if xing + 12 <= b.size():
		var tag := b.slice(xing, xing + 4).get_string_from_ascii()
		if (tag == "Xing" or tag == "Info") and _be32(b, xing + 4) & 1:
			return float(_be32(b, xing + 8)) * per_frame / rate
	var vbri := at + 36
	if vbri + 18 <= b.size() and b.slice(vbri, vbri + 4).get_string_from_ascii() == "VBRI":
		return float(_be32(b, vbri + 14)) * per_frame / rate
	return float(b.size() - at) * 8.0 / (kbps * 1000.0)


static func _be32(b: PackedByteArray, at: int) -> int:
	return b[at] << 24 | b[at + 1] << 16 | b[at + 2] << 8 | b[at + 3]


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
