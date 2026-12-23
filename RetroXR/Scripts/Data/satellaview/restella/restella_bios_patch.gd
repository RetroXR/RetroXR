## ReStellaBiosPatch -- the reStella View project's small IPS text patches for the player's own BS-X BIOS, applied IN
## MEMORY to the copy RetroXR boots (user://restella/town/BS-X Town.sfc), never to the player's file.
##
## Port of client/internal/biospatch of reStella View (5a33c48, c3f3342, 4ca2ee7). A patch is applied only when the
## BIOS's SHA-256 equals its target_sha256, the patch itself hashes to patch_sha256 and the result to result_sha256;
## any other file boots unchanged. Each patch holds only text written by the project, never BIOS data (reStella wiki
## BIOS-patches.md). The bytes below are copied from client/internal/biospatch/patches/ (canonical:
## station/bios-patches/); restella_tests checks them against the manifest hashes.
##
## The BPS applier (apply_bps) and the header checksum fix (fix_checksum) are Go biospatch's too (f1cb277): what the
## English BIOS translation and the translations made from the player's own dumps are built with.
class_name ReStellaBiosPatch
extends RefCounted

## The embedded patches, in the Go manifest's order (patches.json): id, target/result/patch SHA-256, the IPS as hex.
const PATCHES: Array[Dictionary] = [
	{
		"id": "bsx-en-drmfree-viewnow",
		"target_name": "BS-X (En) (DRM-Free)",
		"target_sha256": "35a2a8620c63019bde530c24603431e851185248a93d1b92e23fb5f8c869a88e",
		"result_sha256": "a9f32dab3f705097c60e3dc16b6851ff4e3caa92b869263f79325ef9e6a1705d",
		"patch_sha256": "2609075403322790fed47036f6b13a4c2f816bb835be8f2eb1ef26390592f427",
		# 'View it now? Yes / No' for the post-download dialog the fan translation left in Japanese, and English
		# descriptions for Dr. Hiroshi's Sprint Shoes and Soap Shoes in place of the '?????' placeholder.
		"ips": "5041544348042c48002e56696577206974206e6f773f5c6e5c6e5c7830345965735c7831324e6f00000000000000000000"
			+ "000000000000000448f30024486f6c64204220746f20646173682061207768696c652e000000000000000000000000000449"
			+ "8200244b6565707320796f757220666565742066726573682e0000000000000000000000000000454f46",
	},
]


## A patched copy of `data` (Go ApplyIPS): plain IPS records and RLE records, the optional truncation size after EOF.
## Returns {"data": PackedByteArray, "error": String}; a record running past the end of the file is refused.
static func apply_ips(data: PackedByteArray, ips: PackedByteArray) -> Dictionary:
	if ips.size() < 8 or ips.slice(0, 5).get_string_from_ascii() != "PATCH":
		return {"data": PackedByteArray(), "error": "not an IPS patch"}
	var out := data.duplicate()
	var i := 5
	while true:
		if i + 3 > ips.size():
			return {"data": PackedByteArray(), "error": "IPS patch ends without EOF"}
		if ips.slice(i, i + 3).get_string_from_ascii() == "EOF":
			i += 3
			break
		if i + 5 > ips.size():
			return {"data": PackedByteArray(), "error": "truncated IPS record"}
		var off := ips[i] << 16 | ips[i + 1] << 8 | ips[i + 2]
		var n := ips[i + 3] << 8 | ips[i + 4]
		i += 5
		var chunk := PackedByteArray()
		if n == 0:   # RLE: 2-byte count, 1 byte value
			if i + 3 > ips.size():
				return {"data": PackedByteArray(), "error": "truncated IPS RLE record"}
			chunk.resize(ips[i] << 8 | ips[i + 1])
			chunk.fill(ips[i + 2])
			i += 3
		else:
			if i + n > ips.size():
				return {"data": PackedByteArray(), "error": "truncated IPS record data"}
			chunk = ips.slice(i, i + n)
			i += n
		if off + chunk.size() > out.size():
			return {"data": PackedByteArray(), "error": "IPS record at 0x%X runs past the end of the file" % off}
		for k in chunk.size():
			out[off + k] = chunk[k]
	if ips.size() == i + 3:   # truncation extension
		var size := ips[i] << 16 | ips[i + 1] << 8 | ips[i + 2]
		if size <= out.size():
			out = out.slice(0, size)
	return {"data": out, "error": ""}


static var _crc_table := PackedInt64Array()


## The CRC-32 (IEEE, as Go hash/crc32.ChecksumIEEE) of `b`: what a BPS patch records for its source, target and itself.
static func crc32(b: PackedByteArray) -> int:
	if _crc_table.is_empty():
		_crc_table.resize(256)
		for n in 256:
			var c := n
			for _k in 8:
				c = (0xEDB88320 ^ (c >> 1)) if c & 1 else c >> 1
			_crc_table[n] = c
	var t := _crc_table
	var c := 0xFFFFFFFF
	for x in b:
		c = t[(c ^ x) & 0xFF] ^ (c >> 8)
	return c ^ 0xFFFFFFFF


## One BPS variable-length number at `at[0]` (moved past it), -1 when truncated or too large (Go bpsNum).
static func _bps_num(p: PackedByteArray, at: PackedInt64Array, end: int) -> int:
	var r := 0
	var s := 1
	while true:
		if at[0] >= end:
			return -1
		var x := p[at[0]]
		at[0] += 1
		r += (x & 0x7f) * s
		if x & 0x80:
			return r
		s <<= 7
		r += s
		if s > 1 << 56:
			return -1
	return -1


## The target of a BPS patch (beat format) applied to `src` (Go biospatch.ApplyBPS, f1cb277): the patch's own CRC-32,
## the source's and the result's are checked, and every read and copy stays inside its buffer. Returns
## {"data": PackedByteArray, "error": String}; `src` is never changed.
static func apply_bps(src: PackedByteArray, p: PackedByteArray) -> Dictionary:
	var fail := func(why: String) -> Dictionary: return {"data": PackedByteArray(), "error": why}
	if p.size() < 4 + 12 or p.slice(0, 4).get_string_from_ascii() != "BPS1":
		return fail.call("not a BPS patch")
	var foot := p.size() - 12
	if crc32(p.slice(0, p.size() - 4)) != p.decode_u32(p.size() - 4):
		return fail.call("BPS patch is damaged")
	if crc32(src) != p.decode_u32(foot):
		return fail.call("BPS patch is for another file")
	var at := PackedInt64Array([4])
	var ss := _bps_num(p, at, foot)
	var ts := _bps_num(p, at, foot)
	var ms := _bps_num(p, at, foot)
	if ss < 0 or ts < 0 or ms < 0:
		return fail.call("truncated BPS number")
	if ss != src.size() or ts > 64 << 20 or at[0] + ms > foot:
		return fail.call("BPS header does not match")
	at[0] += ms
	var out := PackedByteArray()
	var src_rel := 0
	var tgt_rel := 0
	while at[0] < foot:
		var n := _bps_num(p, at, foot)
		if n < 0:
			return fail.call("truncated BPS number")
		var l := (n >> 2) + 1
		var o := out.size()
		if o + l > ts:
			return fail.call("BPS writes past the target")
		match n & 3:
			0:   # SourceRead
				if o + l > src.size():
					return fail.call("BPS reads past the source")
				out.append_array(src.slice(o, o + l))
			1:   # TargetRead
				if at[0] + l > foot:
					return fail.call("truncated BPS data")
				out.append_array(p.slice(at[0], at[0] + l))
				at[0] += l
			_:   # SourceCopy / TargetCopy
				var d := _bps_num(p, at, foot)
				if d < 0:
					return fail.call("truncated BPS number")
				var off := d >> 1
				if d & 1:
					off = -off
				if n & 3 == 2:
					src_rel += off
					if src_rel < 0 or src_rel + l > src.size():
						return fail.call("BPS source copy out of range")
					out.append_array(src.slice(src_rel, src_rel + l))
					src_rel += l
				else:
					tgt_rel += off
					if tgt_rel < 0 or tgt_rel >= o:
						return fail.call("BPS target copy out of range")
					if tgt_rel + l <= o:
						out.append_array(out.slice(tgt_rel, tgt_rel + l))
						tgt_rel += l
					else:
						for _k in l:   # overlapping: byte by byte, as the format means
							out.append(out[tgt_rel])
							tgt_rel += 1
	if out.size() != ts or crc32(out) != p.decode_u32(foot + 4):
		return fail.call("BPS result does not match the patch's target")
	return {"data": out, "error": ""}


## A copy of a LoROM image with the SNES header checksum (0x7FDC complement, 0x7FDE checksum) set to the real 16-bit
## sum of its bytes (Go biospatch.FixChecksum): our own computation, no third-party data.
static func fix_checksum(rom: PackedByteArray) -> PackedByteArray:
	var out := rom.duplicate()
	if out.size() < 0x8000:
		return out
	out[0x7FDC] = 0xFF
	out[0x7FDD] = 0xFF
	out[0x7FDE] = 0
	out[0x7FDF] = 0
	var s := 0
	for x in out:
		s += x
	s &= 0xFFFF
	out.encode_u16(0x7FDC, s ^ 0xFFFF)
	out.encode_u16(0x7FDE, s)
	return out


## Lower-case hex SHA-256 of `b`.
static func sha256(b: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(b)
	return h.finish().hex_encode()


## `bios` with every patch of `patches` (PATCHES' shape) whose hashes match applied in order (Go Apply): {"data": the
## bytes to boot (`bios` itself when nothing applies, never changed in place), "applied": PackedStringArray of ids}.
static func apply_with(bios: PackedByteArray, patches: Array) -> Dictionary:
	var cur := bios
	var applied := PackedStringArray()
	for p: Dictionary in patches:
		if sha256(cur) != str(p["target_sha256"]):
			continue
		var ips := str(p["ips"]).hex_decode()
		if sha256(ips) != str(p["patch_sha256"]):
			continue
		var r := apply_ips(cur, ips)
		if not str(r["error"]).is_empty() or sha256(r["data"]) != str(p["result_sha256"]):
			continue
		cur = r["data"]
		applied.append(str(p["id"]))
	return {"data": cur, "applied": applied}


## The bytes to boot for the player's BIOS `bios` (Go town.BootBIOS): the embedded patches applied when `enabled`
## (the card's "BIOS text fixes" row, on by default), else `bios` unchanged.
static func boot_bytes(bios: PackedByteArray, enabled: bool) -> PackedByteArray:
	if not enabled:
		return bios
	return apply_with(bios, PATCHES)["data"]


## The bytes to boot for the player's BIOS (Go town.BootBIOS, d3d4851): turned into the English BIOS by its fan
## translation (ReStellaFanPatch.translate_bios) when `translate` and one is known for its hash, then with the text
## fixes when `text_fixes`. Any failure keeps the previous bytes. `patch_dir` / `made_dir` are ReStellaFanPatch's,
## `table` its BIOS_TRANSLATIONS (a suite hands a synthetic one).
## Returns {"data", "note": a line for the player about the translation ("" when none was asked for or known)}.
static func boot(bios: PackedByteArray, translate: bool, text_fixes: bool, patch_dir: String, made_dir: String,
		table: Array[Dictionary] = ReStellaFanPatch.BIOS_TRANSLATIONS) -> Dictionary:
	var note := ""
	var data := ReStellaLocal.normalize(bios)
	if translate and not ReStellaFanPatch.bios_translation_for(sha256(data), table).is_empty():
		var r := ReStellaFanPatch.translate_bios(data, patch_dir, made_dir, table)
		if str(r["error"]).is_empty():
			data = r["data"]
			note = "English BIOS: %s, %s" % [str(r["translation"]["name"]), str(r["translation"]["credit"])]
		else:
			note = "English BIOS not applied (%s): booting your Japanese BIOS as it is" % str(r["error"])
	else:
		data = bios
	return {"data": boot_bytes(data, text_fixes), "note": note}
