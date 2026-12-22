## ReStellaPlaza -- the Event Plaza building of the event on air: the station's plaza index, and the encoder that
## turns one SatellaWave <eventplaza> element into the directory's expansion chunk.
##
## Port of client/internal/bsx/plaza.go (EncodePlaza, expansionPacket) and client/internal/station/plaza.go
## (loadPlazas, getVerified, PlazaOnAir) of reStella View, themselves ports of SatellaWave's EventPlaza export
## (ChannelClass.cs / Program.cs ExportBSX, MIT). The bytes must stay identical to SatellaWave: restella_tests checks
## them against SatellaWave's own export (Tests/fixtures/restella_plaza, copied from the Go client's testdata).
##
## Protocol (api/v1/plaza/index.json, optional: older stations have none): {"protocol_version": 1, "plazas": [{id,
## event_id, title, start, end, sha256, url "plaza/<id>.xml", reconstructed: true, credit}]}. A plaza file is kept
## only when its SHA-256 is the one the index names; outside its window nothing is exported at all, because the BIOS
## shows whatever the directory carries.
class_name ReStellaPlaza
extends RefCounted

const INDEX := "plaza/index.json"
## Plazas starting within this time are fetched now, so a later rebuild works offline (Go plazaLookahead).
const LOOKAHEAD := 8 * 86400
## How often the optional index is asked for again.
const INDEX_EVERY := 30 * 60
## How long the after-run line stays after a run's last airing, and how early the construction line shows before
## its first (Go AfterRun/ConstructionLead).
const AFTER_RUN := 86400
const CONSTRUCTION_LEAD := 2 * 86400
const MONTHS: PackedStringArray = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]


## Whether `url` is a plaza file the index may name: the protocol's own pattern, so a server cannot steer a path.
static func is_plaza_url(url: String) -> bool:
	return RegEx.create_from_string("^plaza/[a-z0-9][a-z0-9_]{1,63}\\.xml$").search(url) != null


## The plazas of an index worth having at `now` (Go loadPlazas): well-formed, reconstructed, a window that has not
## ended (or whose run's after-run line still shows, AFTER_RUN past run_end) and starts within LOOKAHEAD. Each: {id,
## start, end (unix), sha256, url, next, run_start, run_end (unix, -1 = none), message, construction, after
## ({lang: text}, the organiser lines of airing plazas, see line)}.
static func wanted(index: Dictionary, now: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var list: Variant = index.get("plazas", [])
	if not list is Array:
		return out
	for p: Variant in list:
		if not p is Dictionary:
			continue
		var pd: Dictionary = p
		var s := ReStellaSchedule.parse_ts(str(pd.get("start", "")))
		var e := ReStellaSchedule.parse_ts(str(pd.get("end", "")))
		var url := str(pd.get("url", ""))
		if s < 0 or e <= s or not is_plaza_url(url) or not pd.get("reconstructed", false) is bool \
				or not bool(pd.get("reconstructed", false)):
			continue
		var run_end := ReStellaSchedule.parse_ts(str(pd.get("run_end", "")))
		if (e <= now and not (run_end >= 0 and run_end + AFTER_RUN > now)) or s > now + LOOKAHEAD:
			continue
		out.append({"id": str(pd.get("id", "")), "start": s, "end": e, "sha256": str(pd.get("sha256", "")).to_lower(),
			"url": url, "next": ReStellaSchedule.parse_ts(str(pd.get("next", ""))),
			"run_start": ReStellaSchedule.parse_ts(str(pd.get("run_start", ""))), "run_end": run_end,
			"message": _lines(pd.get("message")), "construction": _lines(pd.get("construction")),
			"after": _lines(pd.get("after"))})
	return out


static func _lines(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


## A {next} time for the door box (Go NextClock): "Dec 15 14:40" (en), "12/15 14:40" (ja), `bias` seconds east of UTC.
static func next_clock(t: int, bias: int, language: String) -> String:
	var d := Time.get_datetime_dict_from_unix_time(t + bias)
	if language == "ja":
		return "%d/%d %02d:%02d" % [d["month"], d["day"], d["hour"], d["minute"]]
	return "%s %d %02d:%02d" % [MONTHS[int(d["month"]) - 1], d["day"], d["hour"], d["minute"]]


## The Event Plaza folder message of an airing plaza among `plazas` (wanted's, Go PlazaLine), or "": the organiser
## line with the next episode while a plaza with a message is on air, the construction line in the CONSTRUCTION_LEAD
## before a run's first airing, the after-run line for AFTER_RUN after its last. Times in `bias` seconds east of UTC
## (JST for the Japan schedule). A line that does not fit the 32x3 door box is dropped, so the greeting stays.
static func line(plazas: Array, now: int, language: String, bias: int) -> String:
	var pick := func(m: Dictionary, next: int) -> String:
		var s := str(m.get(language, ""))
		if s.is_empty():
			s = str(m.get("en", ""))
		if s.is_empty() or (s.contains("{next}") and next < 0):
			return ""
		s = s.replace("{next}", next_clock(next, bias, language) if next >= 0 else "")
		if not ReStellaSjis.fits(s, ReStellaSjis.LINE_WIDTH, ReStellaSjis.BOX_LINES):
			return ""
		return s
	var air := on_air(plazas, now)
	if not air.is_empty():
		return pick.call(_lines(air.get("message")), int(air.get("next", -1)))
	for pv: Variant in plazas:
		if not pv is Dictionary:
			continue
		var p: Dictionary = pv
		var rs := int(p.get("run_start", -1))
		var re := int(p.get("run_end", -1))
		if rs < 0:
			continue
		if now < rs and now >= rs - CONSTRUCTION_LEAD:
			var s: String = pick.call(_lines(p.get("construction")), rs)
			if not s.is_empty():
				return s
		if re >= 0 and now >= re and now < re + AFTER_RUN:
			var s: String = pick.call(_lines(p.get("after")), -1)
			if not s.is_empty():
				return s
	return ""


## Whether `data` hashes to `want` (lower-case hex SHA-256).
static func verified(data: PackedByteArray, want: String) -> bool:
	if data.is_empty():
		return false
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(data)
	return h.finish().hex_encode() == want


## The plaza whose window holds `now` among `plazas` ({start, end, xml}), or {} (Go PlazaOnAir). Only a plaza with
## its verified bytes counts.
static func on_air(plazas: Array, now: int) -> Dictionary:
	for p: Variant in plazas:
		if p is Dictionary and not ((p as Dictionary).get("xml", PackedByteArray()) as PackedByteArray).is_empty() \
				and int((p as Dictionary)["start"]) <= now and now < int((p as Dictionary)["end"]):
			return p
	return {}


static func _le16(out: PackedByteArray, v: int) -> void:
	out.append(v & 0xFF)
	out.append((v >> 8) & 0xFF)


static func _sized(out: PackedByteArray, data: PackedByteArray) -> void:
	_le16(out, data.size())
	out.append_array(data)


## Go strconv.ParseUint(s, base, 16): -1 when `s` is not a number that fits 16 bits.
static func _uint16(s: String, base: int) -> int:
	if s.is_empty():
		return -1
	var digits := "0123456789abcdef".substr(0, base)
	var v := 0
	for ch in s.to_lower():
		var d := digits.find(ch)
		if d < 0:
			return -1
		v = v * base + d
		if v > 0xFFFF:
			return -1
	return v


## Go base64.StdEncoding.Strict(): canonical padded base64 only (line breaks ignored, as Go's decoder does).
## Returns [ok: bool, bytes].
static func _b64(s: String) -> Array:
	var t := s.replace("\r", "").replace("\n", "")
	if t.length() % 4 != 0 or RegEx.create_from_string("^[A-Za-z0-9+/]*={0,2}$").search(t) == null:
		return [false, PackedByteArray()]
	if t.is_empty():
		return [true, PackedByteArray()]
	var raw := Marshalls.base64_to_raw(t)
	return [Marshalls.raw_to_base64(raw) == t, raw]


## The parts of one <eventplaza> element: {name, palette, map, door, tiles, tileset, collisions: String, frames:
## [{duration, tiles: [{x, y, bg1, bg2}]}]}, or {} when it is not one (another root, a DOCTYPE, broken XML).
static func _parse(src: PackedByteArray) -> Dictionary:
	if src.get_string_from_utf8().to_upper().contains("<!DOCTYPE"):
		return {}
	var x := XMLParser.new()
	if x.open_buffer(src) != OK:
		return {}
	var out := {"name": "", "palette": "", "map": "", "door": "", "tiles": "", "tileset": "", "collisions": "",
		"frames": []}
	var stack: PackedStringArray = []
	var root_seen := false
	while true:
		var err := x.read()
		if err == ERR_FILE_EOF:
			break
		if err != OK:
			return {}
		match x.get_node_type():
			XMLParser.NODE_ELEMENT:
				var tag := x.get_node_name()
				if stack.is_empty():
					if root_seen or tag != "eventplaza":
						return {}
					root_seen = true
					out["name"] = x.get_named_attribute_value_safe("name")
				elif stack.size() == 2 and stack[1] == "animation" and tag == "frame":
					(out["frames"] as Array).append({"duration": x.get_named_attribute_value_safe("duration"), "tiles": []})
				elif stack.size() == 3 and stack[2] == "frame" and tag == "tile":
					var frames: Array = out["frames"]
					((frames[-1] as Dictionary)["tiles"] as Array).append({"x": x.get_named_attribute_value_safe("x"),
						"y": x.get_named_attribute_value_safe("y"), "bg1": x.get_named_attribute_value_safe("bg1tile"),
						"bg2": x.get_named_attribute_value_safe("bg2tile")})
				if not x.is_empty():
					stack.append(tag)
			XMLParser.NODE_ELEMENT_END:
				if stack.is_empty():
					return {}
				stack.resize(stack.size() - 1)
			XMLParser.NODE_TEXT, XMLParser.NODE_CDATA:
				if stack.size() == 2 and ["palette", "map", "door", "tiles", "tileset", "collisions"].has(stack[1]):
					out[stack[1]] = str(out[stack[1]]) + x.get_node_data()
	return out if root_seen else {}


## One <eventplaza> element (SatellaWave repository format) as the payload of expansion chunk 1 (Go EncodePlaza).
## `chunk_offset` is the payload's absolute directory offset: SatellaWave pads the animation block by it. Empty when
## SatellaWave could not export it either.
static func encode(src: PackedByteArray, chunk_offset: int) -> PackedByteArray:
	var p := _parse(src)
	if p.is_empty():
		return PackedByteArray()
	var pal: Array = _b64(p["palette"])
	var til: Array = _b64(p["tiles"])
	var tset: Array = _b64(p["tileset"])
	var col: Array = _b64(p["collisions"])
	if not (pal[0] and til[0] and tset[0] and col[0]):
		return PackedByteArray()
	var palette: PackedByteArray = pal[1]
	var tileset: PackedByteArray = tset[1]
	var collision: PackedByteArray = col[1]
	var map := str(p["map"])
	var door := str(p["door"])
	if palette.size() != 48 or map.length() != 112 or door.length() != 28 or not door.replace("0", "").replace("1", "").is_empty():
		return PackedByteArray()
	if tileset.size() % 8 != 0 or collision.size() < tileset.size() / 8:
		return PackedByteArray()
	# SatellaWave copies 16 raw bytes, a cut double-byte character included.
	var out := ReStellaSjis.encode(str(p["name"])).slice(0, 16)
	out.resize(16)
	out.append(0)
	for i in range(0, 48, 3):
		_le16(out, palette[i] * 31 / 255 | (palette[i + 1] * 31 / 255) << 5 | (palette[i + 2] * 31 / 255) << 10)
	for i in 28:
		var v := _uint16(map.substr(i * 4, 4), 16)
		if v < 0:
			return PackedByteArray()
		if door[i] == "1":
			v |= 0x8000
		_le16(out, v)
	var anim := PackedByteArray()
	var frames: Array = p["frames"]
	if frames.is_empty():
		anim.append_array([0xFF, 0xFF])
	else:
		anim.resize(4 + 4 * frames.size())
		anim.append_array([0xFE, 0xFF])
		for i in frames.size():
			var f: Dictionary = frames[i]
			var d := _uint16(str(f["duration"]), 10)
			if d < 0:
				return PackedByteArray()
			var at := out.size() + 2 + anim.size()
			anim[4 + 4 * i] = at & 0xFF
			anim[5 + 4 * i] = (at >> 8) & 0xFF
			anim[6 + 4 * i] = d & 0xFF
			anim[7 + 4 * i] = (d >> 8) & 0xFF
			for t: Dictionary in f["tiles"]:
				var vals: Array[int] = [_uint16(str(t["x"]), 10), _uint16(str(t["y"]), 10), _uint16(str(t["bg1"]), 16),
					_uint16(str(t["bg2"]), 16)]
				for v: int in vals:
					if v < 0:
						return PackedByteArray()
					_le16(anim, v)
			anim.append_array([0x00, 0x80])
	# SatellaWave pads so that the tile data never starts at offset 0x00 or 0x01 of a 256-byte page (BS-X copy bug).
	var pad := (chunk_offset + out.size() + 2 + anim.size() + 2) & 0xFF
	if pad <= 1:
		var z := PackedByteArray()
		z.resize(2 - pad)
		anim.append_array(z)
	_sized(out, anim)
	_sized(out, til[1])
	var tiles := PackedByteArray()
	var i := 0
	while i + 1 < tileset.size():
		var v := (tileset[i] | tileset[i + 1] << 8) & ~0x2000
		if collision[i / 8] & 0x20 != 0:   # priority comes from the collision byte of the metatile
			v |= 0x2000
		_le16(tiles, v)
		i += 2
	_sized(out, tiles)
	_sized(out, collision)
	var doors := PackedByteArray()
	for k in 28:
		if door[k] == "1":
			doors.append_array([6 + k % 4, 13 + k / 4])
	doors.append_array([0xFF, 0xFF])
	_sized(out, doors)
	return out


## The directory's tail (Go expansionPacket): one expansion entry holding the Event Plaza chunk, or a single 0 byte
## when there is no plaza. `offset` is the directory's length before it. {"bytes", "error"}
static func expansion_packet(plaza: PackedByteArray, has_folders: bool, offset: int) -> Dictionary:
	if plaza.is_empty():
		return {"bytes": PackedByteArray([0]), "error": ""}
	if not has_folders:
		return {"bytes": PackedByteArray(), "error": "directory expansions require at least one folder"}
	var payload := encode(plaza, offset + 5 + 3)
	if payload.is_empty():
		return {"bytes": PackedByteArray(), "error": "invalid Event Plaza"}
	if payload.size() > 0xFFFF:
		return {"bytes": PackedByteArray(), "error": "plaza chunk too large"}
	var body := PackedByteArray([1])
	_le16(body, payload.size())
	body.append_array(payload)
	body.append(0)
	var out := PackedByteArray([1, 0, 0, (body.size() >> 8) & 0xFF, body.size() & 0xFF])
	out.append_array(body)
	return {"bytes": out, "error": ""}
