## ReStellaPamphlet -- the programme guide the player holds: this week, and the week behind it.
##
## The pamphlet is a PDFBook whose path is an EPUB this file writes, so the book pipeline (pages, paper, hands,
## saves, netplay) is the one every other book uses and nothing about paper is repeated. The EPUB is REWRITTEN
## when the pamphlet is spawned and again when the room boots with one in it (SceneManager's restore hands the
## saved path back to `refresh`), so the pages are always the schedule as the station last published it.
##
## It is a guide, not the whole table: a week holds ~2800 entries across the six buildings, so each day lists the
## special broadcasts (events, premieres, series parts) and the SoundLink hour, and the front page says what is on
## air in every building right now.
class_name ReStellaPamphlet
extends RefCounted

## The file every pamphlet is. One path, so a saved room with a pamphlet in it finds it again.
const FILE_NAME := "restella_programme_guide.epub"
const SOURCES_SHOWN: PackedStringArray = ["event", "premiere", "series"]
const SOUNDLINK := "soundlink"
const NOW_AHEAD := 3
## Every pamphlet book in the room is in this group, so a rewritten guide can be reopened in each of them.
const GROUP := &"restella_pamphlet"
## The spawn menu's token for a pamphlet (the Satellaview card's row).
const SPAWN_TOKEN := "restella_pamphlet"


static func default_path() -> String:
	return "user://restella/".path_join(FILE_NAME)


## True for the guide's own file, whichever spelling of the user folder a save holds.
static func is_pamphlet_path(path: String) -> bool:
	return path.get_file() == FILE_NAME and path.get_base_dir().get_file() == "restella"


static func xml_escape(s: String) -> String:
	return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;")


## "UTC+1" / "UTC-5:30" / "UTC".
static func zone_label(bias_minutes: int) -> String:
	if bias_minutes == 0:
		return "UTC"
	var a := absi(bias_minutes)
	var hm := "%d" % (a / 60) if a % 60 == 0 else "%d:%02d" % [a / 60, a % 60]
	return "UTC%s%s" % ["+" if bias_minutes > 0 else "-", hm]


static func clock(unix: int, bias_minutes: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(unix + bias_minutes * 60)
	return "%02d:%02d" % [d["hour"], d["minute"]]


static func day_label(unix: int, bias_minutes: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(unix + bias_minutes * 60)
	var names := ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
	var months := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "%s %d %s" % [names[int(d["weekday"])], int(d["day"]), months[int(d["month"]) - 1]]


static func slot_name(station: Dictionary, slot: String) -> String:
	for s: Variant in station.get("slots", []):
		if s is Dictionary and str((s as Dictionary).get("id", "")) == slot:
			return str((s as Dictionary).get("name", slot))
	return slot.capitalize().replace("_", " ")


## The pamphlet as chapters: [{"title": String, "xhtml": String}].
## `entries` is ReStellaSchedule.resolve()'s list; `info` may carry {"offline": bool, "fallback": bool}.
static func chapters(station: Dictionary, entries: Array[Dictionary], now: int, bias_minutes: int,
		info: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append(_front(station, entries, now, bias_minutes, info))
	var ids := ReStellaSchedule.week_ids(now)
	for i in ids.size():
		out.append(_week(station, entries, ids[i], i == 0, bias_minutes))
	return out


static func _front(station: Dictionary, entries: Array[Dictionary], now: int, bias: int, info: Dictionary) -> Dictionary:
	var b := PackedStringArray()
	b.append("<h1>%s</h1>" % xml_escape(str(station.get("name", "reStella View"))))
	b.append("<p><i>%s</i></p>" % xml_escape(str(station.get("slogan", ""))))
	b.append("<p>Programme guide printed %s, %s %s. All times %s.</p>" % [
		day_label(now, bias), clock(now, bias), zone_label(bias), zone_label(bias)])
	if bool(info.get("no_schedule", false)):
		b.append("<p><b>No schedule has been received yet.</b> Bolt a Satellaview under a Super Famicom to tune in "
			+ "to reStella View; this guide fills itself in from the broadcast and keeps the last one for offline use.</p>")
	elif bool(info.get("fallback", false)):
		b.append("<p><b>The station's weekly schedule is not available: this is its fallback loop.</b></p>")
	elif bool(info.get("offline", false)):
		b.append("<p><b>Offline: this is the last schedule received.</b></p>")
	b.append("<h2>On air now</h2>")
	for slot: String in ReStellaSchedule.slots_in(entries):
		b.append("<h3>%s</h3>" % xml_escape(slot_name(station, slot)))
		var cur := ReStellaSchedule.current(entries, slot, now)
		if cur.is_empty():
			b.append("<p>Off air.</p>")
		else:
			b.append("<p><b>%s</b> until %s</p>" % [xml_escape(str(cur.get("title", ""))), clock(int(cur["e"]), bias)])
		for e: Dictionary in ReStellaSchedule.upcoming(entries, slot, now, NOW_AHEAD):
			b.append("<p>%s  %s</p>" % [clock(int(e["s"]), bias), xml_escape(str(e.get("title", "")))])
	return {"title": "On air", "xhtml": _page("On air", "\n".join(b))}


static func _highlight(e: Dictionary) -> bool:
	return SOURCES_SHOWN.has(str(e.get("source", ""))) or str(e.get("daypart", "")) == SOUNDLINK


static func _week(station: Dictionary, entries: Array[Dictionary], week_id: String, this_week: bool, bias: int) -> Dictionary:
	var start := ReStellaSchedule.week_start(week_id)
	var title := "%s: week %s" % ["This week" if this_week else "Next week", week_id.get_slice("-W", 1)]
	var b := PackedStringArray()
	b.append("<h1>%s</h1>" % xml_escape(title))
	b.append("<p>Special broadcasts and the SoundLink hour of each day.</p>")
	var any := false
	for d in 7:
		# A "day" is the READER's day, so the guide matches the clock on the wall: local midnight in UTC terms.
		var lo := start - bias * 60 + d * ReStellaSchedule.DAY
		var hi := lo + ReStellaSchedule.DAY
		var lines := PackedStringArray()
		var seen := {}
		for e: Dictionary in entries:
			if int(e["s"]) < lo or int(e["s"]) >= hi or not _highlight(e):
				continue
			var key := "%d|%s" % [int(e["s"]), str(e.get("title", ""))]
			if seen.has(key):
				continue
			seen[key] = true
			var tag := ""
			if str(e.get("daypart", "")) == SOUNDLINK:
				tag = " [SoundLink]"
			elif str(e.get("source", "")) == "series" and e.get("series") is Dictionary:
				var sr: Dictionary = e["series"]
				tag = " [part %d of %d]" % [int(sr.get("part", 0)), int(sr.get("parts", 0))]
			elif str(e.get("source", "")) == "premiere":
				tag = " [premiere]"
			lines.append("<p>%s  %s - %s%s</p>" % [clock(int(e["s"]), bias), xml_escape(str(e.get("title", ""))),
				xml_escape(slot_name(station, ReStellaSchedule.slot_of(e))), tag])
		if lines.is_empty():
			continue
		any = true
		b.append("<h2>%s</h2>" % day_label(lo, bias))
		b.append_array(lines)
	if not any:
		b.append("<p>Nothing special is announced yet: the station publishes each week a few days ahead.</p>")
	return {"title": title, "xhtml": _page(title, "\n".join(b))}


static func _page(title: String, body: String) -> String:
	return ("<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<html xmlns=\"http://www.w3.org/1999/xhtml\"><head><title>%s</title></head>"
		+ "<body>\n%s\n</body></html>") % [xml_escape(title), body]


## Write chapters as an EPUB. False (and nothing half-written left in place) when the file cannot be made.
static func write_epub(path: String, book_title: String, chapter_list: Array[Dictionary]) -> bool:
	if chapter_list.is_empty():
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var part := path + ".part"
	var zip := ZIPPacker.new()
	if zip.open(part) != OK:
		return false
	var ok := true
	ok = ok and _put(zip, "mimetype", "application/epub+zip")
	ok = ok and _put(zip, "META-INF/container.xml",
		"<?xml version=\"1.0\"?>\n<container version=\"1.0\" xmlns=\"urn:oasis:names:tc:opendocument:xmlns:container\">"
		+ "<rootfiles><rootfile full-path=\"OEBPS/content.opf\" media-type=\"application/oebps-package+xml\"/></rootfiles></container>")
	var items := PackedStringArray()
	var refs := PackedStringArray()
	for i in chapter_list.size():
		var id := "ch%d" % (i + 1)
		items.append("<item id=\"%s\" href=\"%s.xhtml\" media-type=\"application/xhtml+xml\"/>" % [id, id])
		refs.append("<itemref idref=\"%s\"/>" % id)
		ok = ok and _put(zip, "OEBPS/%s.xhtml" % id, str(chapter_list[i]["xhtml"]))
	ok = ok and _put(zip, "OEBPS/content.opf",
		("<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<package xmlns=\"http://www.idpf.org/2007/opf\" version=\"2.0\" unique-identifier=\"id\">"
		+ "<metadata xmlns:dc=\"http://purl.org/dc/elements/1.1/\"><dc:title>%s</dc:title><dc:identifier id=\"id\">restella-guide</dc:identifier>"
		+ "<dc:language>en</dc:language></metadata><manifest>%s</manifest><spine>%s</spine></package>")
		% [xml_escape(book_title), "".join(items), "".join(refs)])
	zip.close()
	if not ok:
		DirAccess.remove_absolute(part)
		return false
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	return DirAccess.rename_absolute(part, path) == OK


static func _put(zip: ZIPPacker, member: String, text: String) -> bool:
	if zip.start_file(member) != OK:
		return false
	var e := zip.write_file(text.to_utf8_buffer())
	zip.close_file()
	return e == OK


## Rebuild the pamphlet file from a schedule. The shell around it (HTTP, the cache, the spawn) calls this.
static func refresh(station: Dictionary, entries: Array[Dictionary], now: int, bias_minutes: int,
		info: Dictionary = {}, path: String = "") -> bool:
	var target := path if not path.is_empty() else default_path()
	var title := "%s - programme guide" % str(station.get("name", "reStella View"))
	return write_epub(target, title, chapters(station, entries, now, bias_minutes, info))
