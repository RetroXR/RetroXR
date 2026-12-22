## ReStellaBsxExport -- the BS-X satellite stream files (BSX<LCI>-<n>.bin) of one broadcast, byte for byte.
##
## Port of client/internal/bsx/export.go of reStella View, itself the subset of LuigiBlood's SatellaWave "Export
## BS-X" (MIT) the station uses: welcome message, town status, directory (folders + download files) and the channel
## map BSX0124-0.bin, with shop items, include files and the Event Plaza expansion (ReStellaPlaza). Not ported, as
## in Go: script expansions (the bytecode is undocumented), patches.
##
## libretro snes9x reads these files from its CONTENT directory (bsx.c S9xBSXSetStream, S9xGetDirectory falls back
## to g_rom_dir), so RetroXR writes them beside the BS-X shell it boots (ReStellaService.stage_town).
##
## A broadcast is plain data (ReStellaTown.build makes one):
##   channel   {service, program, name, lci, timeout, type}          (type: TYPE_*)
##   file      a channel plus {id, desc, data: PackedByteArray, autostart, dest, month, day, start_h, start_m,
##             end_h, end_m, at_home, streamed}
##   folder    {name, message, type (0 building, 1 NPC), id, mugshot, purpose, files: [file]}
##   broadcast {welcome, welcome_text, town, town_apu, town_radio, town_npc: [ids 0..63], fountain, season, dir,
##             folders: [folder], extra: [channel] (the time channels), plaza: PackedByteArray (optional: one
##             SatellaWave <eventplaza> element, the Event Plaza on air)}
## `render` returns the files as {name: bytes} without touching a disk; `export` writes them.
class_name ReStellaBsxExport
extends RefCounted

const TYPE_NONE := 0
const TYPE_MESSAGE := 1
const TYPE_TOWN := 2
const TYPE_DIRECTORY := 3
const TYPE_PATCH := 4
const TYPE_FILE := 5
const TYPE_DATA := 6

## The channel map's own LCI: never given to a channel.
const MAP_LCI := 0x0124
const MAP_FILE := "BSX0124-0.bin"
const FRAGMENT := 32768
const MAX_DIRECTORY := 0x4000
const MAX_MAP := 1485
## What a destination may hold: 1 the 4 Mbit PSRAM, 3 the Memory Pack's free space, 2 the whole 8 Mbit pack.
const DEST_LIMITS := {1: 0x80000, 2: 0x100000, 3: 0x80000}


## The download destination of a broadcast ROM of `size` bytes, as SatellaWave picks it by default (Go
## bsx.Destination, 7c10cf5): 3 (Memory Pack free space) up to 512 KiB, 2 (whole Memory Pack) above. Never 1
## (PSRAM): with Snes9x (stock and the RetroXR fork) every PSRAM download fails on "view now" with Error 09, native
## Arkanoid and F-Zero included (real BIOS, reStella wiki PSRAM-downloads.md).
static func destination(size: int) -> int:
	return 3 if size <= 0x80000 else 2


## SatellaWave's Program.GetNextLCI(): the next free logical channel after 0x0120, never MAP_LCI.
static func next_lci(used: Dictionary) -> int:
	var n := 0x0120
	while used.has(n) or n == MAP_LCI:
		n = (n & 0x1F) | (n >> 3)
		n += 1
		n = (n | ((n & 0x3E0) << 3) | 0x0020) & 0xFFFF
	return n


## The offset of a BS-X header (at 0x7FB0 or 0xFFB0 of a 128 KiB block), or -1.
static func find_bs_header(data: PackedByteArray) -> int:
	for i in data.size() / 0x20000:
		for base: int in [0x7FB0, 0xFFB0]:
			var off := base + i * 0x20000
			if off + 48 > data.size():
				continue
			if data[off + 0x2C] ^ data[off + 0x2E] == 0xFF and data[off + 0x2D] ^ data[off + 0x2F] == 0xFF \
					and (data[off + 0x2A] == 0x33 or data[off + 0x2A] == 0xFF):
				return off
	return -1


## The programme's own 128 KiB blocks of a Memory Pack dump in pack order, or empty to keep the linear read (Go
## bsx.programBlocks, 1cbe3ba). A dump of a whole pack that held several programmes keeps each one in the blocks the
## BIOS allocated, listed by the header bitmap at 0x7FD0 (Tamori no Picross 8-13: 0x87 = blocks 0, 1, 2, 7; blocks
## 3-6 are another programme); the linear read sends a foreign block and the BIOS gives Error 09 at launch. Only a
## non-contiguous bitmap whose lowest block holds the header and whose blocks all lie in the file is gathered: a
## contiguous one is the linear read already, and extracted files keep their old bitmap.
static func program_blocks(data: PackedByteArray, off: int) -> PackedByteArray:
	var bm := data[off + 0x20]
	if bm == 0 or data[off + 0x21] != 0 or data[off + 0x22] != 0 or data[off + 0x23] != 0:
		return PackedByteArray()
	var blocks: Array[int] = []
	for i in 8:
		if (bm >> i) & 1 == 1:
			blocks.append(i)
	if blocks[-1] - blocks[0] + 1 == blocks.size():
		return PackedByteArray()
	if blocks[0] != off >> 17 or (blocks[-1] + 1) * 0x20000 > data.size():
		return PackedByteArray()
	var out := PackedByteArray()
	for i in blocks:
		out.append_array(data.slice(i * 0x20000, (i + 1) * 0x20000))
	return out


## One programme of a Memory Pack dump as its own file (Go bsx.SelectProgram, a718561; manifest files[].program_header
## and program_blocks): the 128 KiB blocks of `mask` (bit i = block i), or of the header bitmap when `mask` is 0, in
## pack order. `off` is the programme's BS header (0 = the first one find_bs_header finds). A combined dump (Tamori
## no Picross 8-13 + Bakushow Mondai, header at 0x67FB0, bitmap 0x78) carries a second programme the scan never
## reaches. A stale bitmap (Gekkan Coin Toss: 0x21 on a full 1 MiB programme) is overridden by `mask`, and the copy's
## bitmap then names its blocks contiguously, so the exporter sends them all. The lowest block must hold the header.
## Returns {"data": PackedByteArray, "error": String}.
static func select_program(data: PackedByteArray, off: int, mask: int) -> Dictionary:
	if off == 0:
		off = find_bs_header(data)
		if off == -1:
			return {"data": PackedByteArray(), "error": "no BS header in the file"}
	if off < 0 or off + 48 > data.size():
		return {"data": PackedByteArray(), "error": "program header 0x%x lies outside the 0x%x-byte file" % [off, data.size()]}
	if data[off + 0x2C] ^ data[off + 0x2E] != 0xFF or data[off + 0x2D] ^ data[off + 0x2F] != 0xFF \
			or (data[off + 0x2A] != 0x33 and data[off + 0x2A] != 0xFF):
		return {"data": PackedByteArray(), "error": "no BS header at 0x%x" % off}
	var bm := mask & 0xFF
	if bm == 0:
		bm = data[off + 0x20]
		if bm == 0 or data[off + 0x21] != 0 or data[off + 0x22] != 0 or data[off + 0x23] != 0:
			return {"data": PackedByteArray(), "error": "BS header at 0x%x has no block bitmap" % off}
	var out := PackedByteArray()
	var first := -1
	var count := 0
	for i in 8:
		if (bm >> i) & 1 == 0:
			continue
		if first == -1:
			first = i
		if (i + 1) * 0x20000 > data.size():
			return {"data": PackedByteArray(), "error": "program block %d lies beyond the file" % i}
		out.append_array(data.slice(i * 0x20000, (i + 1) * 0x20000))
		count += 1
	if first != off >> 17:
		return {"data": PackedByteArray(), "error": "BS header at 0x%x is not in the first program block %d" % [off, first]}
	if mask & 0xFF != 0:
		var rel := off - first * 0x20000
		out[rel + 0x20] = ((1 << count) - 1) & 0xFF
		out[rel + 0x21] = 0
		out[rel + 0x22] = 0
		out[rel + 0x23] = 0
	return {"data": out, "error": ""}


## `data` cut in 32 KiB fragments, each with its 10-byte fragment header: {"BSX<LCI>-<n>.bin": bytes}.
static func channel_files(data: PackedByteArray, lci: int) -> Dictionary:
	var out := {}
	var n := maxi((data.size() + FRAGMENT - 1) / FRAGMENT, 1)
	for i in n:
		var chunk := data.slice(i * FRAGMENT, mini((i + 1) * FRAGMENT, data.size()))
		var size := chunk.size() + 5
		var off := i * FRAGMENT
		var b := PackedByteArray([0, i, (size >> 16) & 0xFF, (size >> 8) & 0xFF, size & 0xFF, 1, n,
			(off >> 16) & 0xFF, (off >> 8) & 0xFF, off & 0xFF])
		b.append_array(chunk)
		out["BSX%04X-%d.bin" % [lci, i]] = b
	return out


static func _fixed(b: PackedByteArray, n: int) -> PackedByteArray:
	var out := b.slice(0, n)
	out.resize(n)
	return out


static func _file_entry(f: Dictionary, size: int) -> PackedByteArray:
	var c := PackedByteArray([int(f["id"]), 0])
	c.append_array(_fixed(ReStellaSjis.encode(str(f["name"])), 20))
	c.append(0)
	var d := ReStellaSjis.encode(ReStellaSjis.dialogue(str(f["desc"]), 254))
	c.append(d.size() + 1)
	c.append_array(d)
	c.append(0)
	var svc := int(f["service"])
	var prog := int(f["program"])
	c.append_array([(svc >> 8) & 0xFF, svc & 0xFF, (prog >> 8) & 0xFF, prog & 0xFF])
	c.append_array([(size >> 16) & 0xFF, (size >> 8) & 0xFF, size & 0xFF, 0, 0, 0])
	var fl := 0
	if not bool(f["at_home"]):
		fl |= 1 << 2
	if bool(f.get("streamed", false)):
		fl |= 1 << 3
	c.append_array([fl, 0, (int(f["autostart"]) | int(f["dest"]) << 2) & 0xFF, 0, 0])
	c.append_array([(int(f["month"]) << 4) & 0xFF, (int(f["day"]) << 3) & 0xFF])
	var sm := int(f["start_m"])
	c.append_array([(int(f["start_h"]) << 3 | sm >> 3) & 0xFF, (sm << 5 | int(f["end_h"])) & 0xFF,
		(int(f["end_m"]) << 2) & 0xFF])
	c.append_array([0, 0, 0, 0, 0, 0])   # the next include file's channel, set by _link_include
	return c


## The most a shop item can cost: the price is twelve ASCII digits.
const MAX_PRICE := 999999999999


## A shop item's 171-byte directory record (Go itemEntry, bade108): id, 0, name (20, Shift-JIS, cut), 0, 0x79,
## description (36, line breaks as spaces), 0, usage text (70, BS-X dialogue), 0, the price as twelve ASCII digits,
## 0 for a one-use item else 1, then 26 zero bytes. Empty when the price does not fit.
## `item`: {id, name, desc, usage, price, one_use}.
static func item_entry(item: Dictionary) -> PackedByteArray:
	var price := int(item.get("price", 0))
	if price > MAX_PRICE or price < 0:
		return PackedByteArray()
	var c := PackedByteArray([int(item.get("id", 0)) & 0xFF, 0])
	c.append_array(_fixed(ReStellaSjis.encode(ReStellaSjis.cut(str(item.get("name", "")), 20)), 20))
	c.append_array([0, 0x79])
	var desc := str(item.get("desc", "")).replace("\r", " ").replace("\n", " ")
	c.append_array(_fixed(ReStellaSjis.encode(ReStellaSjis.cut(desc, 36)), 36))
	c.append(0)
	c.append_array(_fixed(ReStellaSjis.encode(ReStellaSjis.dialogue(str(item.get("usage", "")), 70)), 70))
	c.append(0)
	c.append_array(("%012d" % price).to_ascii_buffer())
	c.append(0 if bool(item.get("one_use", false)) else 1)
	var tail := PackedByteArray()
	tail.resize(26)
	c.append_array(tail)
	return c


## Points a directory entry at the next file of its include chain: its service and program go into the entry's
## last six bytes (Go linkInclude; the two after them stay 0).
static func _link_include(entry: PackedByteArray, next: Dictionary) -> void:
	var at := entry.size() - 6
	var svc := int(next["service"])
	var prog := int(next["program"])
	entry[at] = (svc >> 8) & 0xFF
	entry[at + 1] = svc & 0xFF
	entry[at + 2] = (prog >> 8) & 0xFF
	entry[at + 3] = prog & 0xFF


## A file's data as broadcast in directory revision `rev` (Go File.content): an Extended Broadcast marker's
## (`marker`: {content_id, token, colour}) is generated with that revision, any other file's is its `data`.
static func content(f: Dictionary, rev: int) -> PackedByteArray:
	if f.get("marker") is Dictionary:
		var m: Dictionary = f["marker"]
		return ReStellaMarker.rom(rev, m["token"], int(m.get("colour", ReStellaMarker.COLOUR)))
	return f["data"]


## The image a download file carries, and its directory size: Go Export's per-file block (BS header found, size
## from the header's block map, the flash-friendly header patch). {"data", "size", "error"}
static func _file_image(f: Dictionary, rev: int) -> Dictionary:
	var raw: PackedByteArray = content(f, rev)
	var off := find_bs_header(raw)
	var size := raw.size()
	var check := 2
	if off != -1:
		check = 0 if off & 0xFFFF == 0x7FB0 else 1
		if raw[off + 0x20] != 0 and raw[off + 0x21] == 0 and raw[off + 0x22] == 0 and raw[off + 0x23] == 0:
			var bits := 0
			for k in 8:
				bits += (raw[off + 0x20] >> k) & 1
			size = 0x20000 * bits
	var dest := int(f["dest"])
	if DEST_LIMITS.has(dest) and size > int(DEST_LIMITS[dest]):
		return {"error": "file \"%s\" (0x%x bytes) does not fit destination %d" % [f["name"], size, dest]}
	var start := 0
	if off != -1:
		start = off & 0xFF0000
		var gathered := program_blocks(raw, off)
		if not gathered.is_empty():
			raw = gathered
			start = 0
	var arr := PackedByteArray()
	arr.resize(size)
	if start < raw.size():
		var part := raw.slice(start, start + size)
		for k in part.size():
			arr[k] = part[k]
	if check < 2 and dest >= 1:   # flash/PSRAM friendly header
		var o := 0x7FD0 | 0x8000 * check
		if o + 11 <= arr.size():
			for k in 4:
				arr[o + k] = 0xFF
			if arr[o + 5] == 0x80 and arr[o + 4] == 0:
				arr[o + 4] = 1
			arr[o + 6] = 0xFF
			arr[o + 7] = 0xFF
			arr[o + 10] = 0xFF
	return {"data": arr, "size": size, "error": ""}


## Every file of the broadcast: {"files": {name: PackedByteArray}, "error": String}. On an error (a limit of the
## BS-X passed) "files" holds what was made before it, as Go's Export has written by then.
static func render(b: Dictionary) -> Dictionary:
	var files := {}
	# Linked include files (Go c50650a/c1ecffc): a file's `includes` are received with it, one level deep. In the
	# channel map they come BEFORE their parent, as SatellaWave orders them; in the directory they sit in one extra,
	# hidden folder ("Include", purpose/type byte 0x04 at building 0x15) after the real ones.
	var chains: Array = []
	var include_count := 0
	for fo: Dictionary in b["folders"]:
		for f: Dictionary in fo["files"]:
			var inc: Array = f.get("includes", [])
			for child: Variant in inc:
				if not child is Dictionary or not ((child as Dictionary).get("includes", []) as Array).is_empty():
					return {"files": files, "error": "invalid nested include chain"}
			if not inc.is_empty():
				chains.append(inc)
				include_count += inc.size()
	var file_ids := PackedByteArray()
	var folders: Array = b["folders"]
	var folder_count := folders.size() + (1 if include_count > 0 else 0)
	if include_count > 255 or folder_count > 255:
		return {"files": files, "error": "too many include files or folders"}
	# Byte 0 is the directory's revision (export_id, Go Broadcast.ExportID), shared with the town status.
	var rev := int(b.get("export_id", 0)) & 0xFF
	var d := PackedByteArray([rev, folder_count & 0xFF, 0, 0, 0])
	for fo: Dictionary in folders:
		var fl: Array = fo["files"]
		var items: Array = fo.get("items", [])
		# A shop (purpose 1) lists items, any other folder files: never both (Go bade108).
		if (int(fo.get("purpose", 0)) == 1 and not fl.is_empty()) or (int(fo.get("purpose", 0)) != 1 and not items.is_empty()):
			return {"files": files, "error": "folder %s mixes shop and download entries" % JSON.stringify(str(fo["name"]))}
		if fl.size() + items.size() >= 256:
			return {"files": files, "error": "folder \"%s\" has more than 255 files" % fo["name"]}
		d.append_array([0, fl.size() + items.size()])
		d.append_array(_fixed(ReStellaSjis.encode(str(fo["name"])), 20))
		d.append(0)
		var msg := ReStellaSjis.encode(ReStellaSjis.dialogue(str(fo["message"]), 254))
		d.append(msg.size() + 1)
		d.append_array(msg)
		d.append_array([0, (int(fo.get("purpose", 0)) | int(fo.get("type", 0)) << 1) & 0xFF, int(fo["id"]) & 0xFF,
			0, 0, int(fo["mugshot"]) & 0xFF, 0, 0, 0])
		for it: Dictionary in items:
			var rec := item_entry(it)
			if rec.is_empty():
				return {"files": files, "error": "item price exceeds 12 digits"}
			d.append_array(rec)
		for f: Dictionary in fl:
			var img := _file_image(f, rev)
			if not str(img["error"]).is_empty():
				return {"files": files, "error": img["error"]}
			files.merge(channel_files(img["data"], int(f["lci"])), true)
			file_ids.append(int(f["id"]) & 0xFF)
			var entry := _file_entry(f, int(img["size"]))
			var inc: Array = f.get("includes", [])
			if not inc.is_empty():
				_link_include(entry, inc[0])
			d.append_array(entry)
	if include_count > 0:
		d.append_array([0, include_count])
		d.append_array(_fixed("Include".to_ascii_buffer(), 20))
		d.append_array([0, 14])
		d.append_array("Include Files".to_ascii_buffer())
		d.append_array([0, 4, 0x15, 0, 0, 16, 0, 0, 0])
		for chain: Array in chains:
			for i in chain.size():
				var cf: Dictionary = chain[i]
				var raw: PackedByteArray = cf["data"]
				var dest := int(cf["dest"])
				if (DEST_LIMITS.has(dest) and raw.size() > int(DEST_LIMITS[dest])) or raw.size() > 0xFFFFFF:
					return {"files": files, "error": "include file exceeds destination capacity"}
				files.merge(channel_files(raw, int(cf["lci"])), true)
				var entry := _file_entry(cf, raw.size())
				entry[0] = 1
				if i + 1 < chain.size():
					_link_include(entry, chain[i + 1])
				d.append_array(entry)
	# The tail: the Event Plaza expansion of the event on air (Go expansionPacket), else one 0 byte.
	var tail := ReStellaPlaza.expansion_packet(b.get("plaza", PackedByteArray()), not folders.is_empty(), d.size())
	if not str(tail["error"]).is_empty():
		return {"files": files, "error": tail["error"]}
	d.append_array(tail["bytes"])
	if d.size() > MAX_DIRECTORY:
		return {"files": files, "error": "broadcast too big for the BS-X directory"}
	files.merge(channel_files(d, int(b["dir"]["lci"])), true)

	var welcome := ReStellaSjis.encode(ReStellaSjis.dialogue(str(b["welcome_text"]), 99))
	welcome.append(0)
	files.merge(channel_files(welcome, int(b["welcome"]["lci"])), true)

	# Town status (id 0): APU/radio, the 64 resident flags, fountain and season, the files on air.
	var t := PackedByteArray([0, rev, rev, 0, 0, 0, 0, (int(b.get("town_radio", 0)) << 6 | int(b.get("town_apu", 0)) << 4) & 0xFF, 0])
	var npc := {}
	for id: Variant in b.get("town_npc", []):
		npc[int(id)] = true
	for x in 8:
		var flag := 0
		for y in 8:
			if npc.has(x * 8 + y):
				flag |= 1 << y
		t.append(flag)
	var setup := 0
	var fountain := int(b.get("fountain", 0))
	var season := int(b.get("season", 0))
	if fountain > 0 and fountain <= 12:
		setup |= 1 << (fountain - 1)
	if season > 0 and season <= 4:
		setup |= 1 << (season + 11)
	t.append_array([setup & 0xFF, (setup >> 8) & 0xFF, 0, 0, 0, 0, file_ids.size() & 0xFF])
	t.append_array(file_ids)
	if t.size() > 256:
		return {"files": files, "error": "town status > 256 bytes (too many files)"}
	files.merge(channel_files(t, int(b["town"]["lci"])), true)

	# The channel map: every channel by service, in Go's order. Per folder its shop items, then its files (includes
	# first), like SatellaWave (Go 8fc96c7): an item is listed as a file channel 1.3.0.0, LCI 0000, autostart and
	# destination 0 (SatellaWave's shop item defaults).
	var order: Array = [b["welcome"], b["town"]]
	var autos: Array[int] = [0, 0]
	for fo: Dictionary in folders:
		for _it: Variant in fo.get("items", []):
			order.append({"service": 0x0103, "program": 0, "lci": 0, "timeout": 10, "type": TYPE_FILE})
			autos.append(0)
		for f: Dictionary in fo["files"]:
			for inc: Dictionary in f.get("includes", []):
				order.append(inc)
				autos.append((int(inc["autostart"]) | int(inc["dest"]) << 2) & 0xFF)
			order.append(f)
			autos.append((int(f["autostart"]) | int(f["dest"]) << 2) & 0xFF)
	order.append(b["dir"])
	autos.append(0)
	for c: Dictionary in b.get("extra", []):
		order.append(c)
		autos.append(0)
	var services: Array[int] = []
	for c: Dictionary in order:
		if not services.has(int(c["service"])):
			services.append(int(c["service"]))
	var m := PackedByteArray([0x53, 0x46, 0, 0, 0, 0, services.size()])
	var sum := 0
	for x in m:
		sum += x
	m.append(sum & 0xFF)
	for svc in services:
		var n := 0
		for c: Dictionary in order:
			if int(c["service"]) == svc:
				n += 1
		m.append_array([(svc >> 8) & 0xFF, svc & 0xFF, n & 0xFF])
		for i in order.size():
			var c: Dictionary = order[i]
			if int(c["service"]) != svc:
				continue
			var prog := int(c["program"])
			var to := int(c.get("timeout", 0))
			var lci := int(c.get("lci", 0))
			m.append_array([int(c.get("type", 0)), (prog >> 8) & 0xFF, prog & 0xFF, 0, 0, 0, 0, 0, (to >> 8) & 0xFF,
				to & 0xFF, autos[i], lci & 0xFF, (lci >> 8) & 0xFF])
	if m.size() > MAX_MAP:
		return {"files": files, "error": "channel map too big"}
	var full := PackedByteArray([0, 0, (m.size() >> 16) & 0xFF, (m.size() >> 8) & 0xFF, m.size() & 0xFF])
	full.append_array(m)
	files[MAP_FILE] = full
	return {"files": files, "error": ""}


## Writes the broadcast into `dir`, after removing the BSX*.bin a previous broadcast left there (an old programme
## must not stay receivable). {"written": PackedStringArray of paths, "error": String}; nothing is written on an
## error.
static func export(b: Dictionary, dir: String) -> Dictionary:
	var r := render(b)
	if not str(r["error"]).is_empty():
		return {"written": PackedStringArray(), "error": r["error"]}
	if DirAccess.make_dir_recursive_absolute(dir) != OK and not DirAccess.dir_exists_absolute(dir):
		return {"written": PackedStringArray(), "error": "cannot create %s" % dir}
	clear(dir)
	var written := PackedStringArray()
	var files: Dictionary = r["files"]
	for name: String in files.keys():
		var path := dir.path_join(name)
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			return {"written": written, "error": "cannot write %s (%s)" % [path, error_string(FileAccess.get_open_error())]}
		f.store_buffer(files[name])
		f.close()
		written.append(path)
	return {"written": written, "error": ""}


## Removes every BSX*.bin stream file from `dir` (nothing else). Returns how many went.
static func clear(dir: String) -> int:
	var n := 0
	for name in DirAccess.get_files_at(dir):
		if name.begins_with("BSX") and name.get_extension().to_lower() == "bin":
			if DirAccess.remove_absolute(dir.path_join(name)) == OK:
				n += 1
	return n
