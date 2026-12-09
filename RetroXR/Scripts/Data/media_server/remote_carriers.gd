## From an item on a server to the carriers that are made of it: how many tapes,
## discs or cassettes, and each one's manifest and pictures (RemoteMedia.write_manifest,
## RemoteArt). The cut is by RUNNING TIME (MediaSplitter), never by file size.
##
## A carrier is {path, title, set_title, seconds, part, parts}: `path` is its manifest, the
## thing the object's video_path / dvd_path / album_path holds. A film, an album, a
## playlist of one carrier's length, a single song: one carrier. A season, a series,
## a long album: several, titled "Show S1 - Tape 2 of 5" and made for ONE length
## (a boxed set matches). The spawn menu puts a set in a box (M5's MediaBoxset).
class_name RemoteCarriers
extends RefCounted


## "Show - Season 1" for a season, "Show - 3. Title" for an episode (a bare "Season 1"
## says nothing in a list of many shows), "Artist - Album" for an album or a song (the
## label of a cassette or a CD has only the one line, and a bare "1986" says nothing);
## anything else its own title.
static func title_of(item: Dictionary) -> String:
	var show_title := str((item.get("series", {}) as Dictionary).get("title", "")) if item.get("series") is Dictionary else ""
	if str(item.get("kind", "")) in ["season", "episode"] and not show_title.is_empty():
		return "%s - %s" % [show_title, str(item.title)]
	var title := str(item.get("title", "Untitled"))
	var artist := str(item.get("artist", "")).strip_edges()
	if str(item.get("kind", "")) in ["album", "song"] and not artist.is_empty() \
			and not title.to_lower().begins_with(artist.to_lower()):
		return "%s - %s" % [artist, title]
	return title


## Pure: what a disc says it holds, one line each: "Season 1" and "Episodes 1-6" (a run), or a line a season for
## a set that spans several ("S1 - Episodes 1-12"). A season whose episodes carry no number (the server lists none) is
## numbered by place: `first` is how many episodes the set's earlier carriers hold, so a second disc says "Episodes 7-12",
## never a bare count. Nothing is said for a movie or a song. Empty when nothing is known.
static func disc_lines(item: Dictionary, entries: Array, first := 0) -> PackedStringArray:
	var out := PackedStringArray()
	var seasons: Array[int] = []
	var runs := {}
	var unnumbered := 0
	for entry: Variant in entries:
		var e: Dictionary = entry
		if not e.has("episode"):
			continue
		var ep := int(e.episode)
		var sn := int(e.get("season", 0))
		if ep <= 0:
			unnumbered += 1
			continue
		if not runs.has(sn):
			runs[sn] = [ep, ep]
			seasons.append(sn)
		else:
			runs[sn][0] = mini(int(runs[sn][0]), ep)
			runs[sn][1] = maxi(int(runs[sn][1]), ep)
	var kind := str(item.get("kind", ""))
	if seasons.size() == 1:
		var r: Array = runs[seasons[0]]
		if seasons[0] > 0:
			out.append("Season %d" % seasons[0])
		elif kind == "season":
			out.append(str(item.get("title", "")))
		out.append(_episodes_word(int(r[0]), int(r[1])))
	elif seasons.size() > 1:
		for sn in seasons:
			var r2: Array = runs[sn]
			out.append("S%d - %s" % [sn, _episodes_word(int(r2[0]), int(r2[1]))] if sn > 0 else _episodes_word(int(r2[0]), int(r2[1])))
	elif unnumbered > 0:
		if kind == "season":
			out.append(str(item.get("title", "")))
		out.append(_episodes_word(first + 1, first + unnumbered))
	var clean := PackedStringArray()
	for line in out:
		if not line.strip_edges().is_empty():
			clean.append(line)
	return clean


static func _episodes_word(first: int, last: int) -> String:
	return "Episode %d" % first if first == last else "Episodes %d-%d" % [first, last]


## Pure: the carriers `entries` (an Array of {path, seconds, title}) make for `kind`,
## each {title, entries, side_b_from, seconds, part, parts, capacity}. No file is
## written.
static func plan(title: String, entries: Array, kind: String) -> Array[Dictionary]:
	var seconds := PackedFloat64Array()
	for entry: Dictionary in entries:
		seconds.append(float(entry.get("seconds", 0.0)))
	var groups := MediaSplitter.split(seconds, kind)
	var out: Array[Dictionary] = []
	for i in groups.size():
		var g: Dictionary = groups[i]
		out.append({
			"title": MediaSplitter.part_title(title, kind, i + 1, groups.size()),
			"set_title": title,
			"entries": entries.slice(int(g.from), int(g.from) + int(g.count)),
			"side_b_from": int(g.side_b_from),
			"seconds": float(g.seconds),
			"part": i + 1,
			"parts": groups.size(),
			"capacity": int(g.capacity),
			# How many entries the carriers before this one hold (a disc's place in its set).
			"first": int(g.from),
		})
	return out


## Coroutine. The manifests (and, with `art`, the pictures beside them) of `plan`'s
## carriers: [{path, title, seconds, part, parts}]. A carrier whose manifest cannot
## be written is left out and logged; the caller compares the count.
## `on_progress` (done, total) is told after each carrier, for a long set to say how far it is.
## `into` is a library folder (RemoteDownloads.root_for): the manifests and pictures are written there, as a download's
## are, so a streamed title stays in the tab "On this device" and can be deleted from it.
static func build(host: Node, item: Dictionary, kind: String, entries: Array, art := true,
		on_progress := Callable(), into := "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var carriers := plan(title_of(item), entries, kind)
	var began := Time.get_ticks_msec()
	for c: Dictionary in carriers:
		var path := RemoteMedia.write_manifest(str(c.title), c.entries, int(c.side_b_from), into, kind)
		if path.is_empty():
			continue
		if art and is_instance_valid(host):
			await RemoteArt.write_sidecars(host, kind, item, path, str(c.set_title), disc_lines(item, c.entries, int(c.first)))
		out.append({"path": path, "title": str(c.title), "set_title": str(c.set_title), "seconds": float(c.seconds),
			"part": int(c.part), "parts": int(c.parts)})
		if on_progress.is_valid():
			on_progress.call(out.size(), carriers.size())
	RemoteArt.forget_fetched()
	print("[RemoteCarriers] '%s' -> %d %s carrier(s) from %d entr%s in %d ms" % [title_of(item), out.size(), kind,
		entries.size(), "y" if entries.size() == 1 else "ies", Time.get_ticks_msec() - began])
	return out
