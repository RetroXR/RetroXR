## ReStellaBiosPatch -- the reStella View project's small IPS text patches for the player's own BS-X BIOS, applied IN
## MEMORY to the copy RetroXR boots (user://restella/town/BS-X Town.sfc), never to the player's file.
##
## Port of client/internal/biospatch of reStella View (5a33c48, c3f3342, 4ca2ee7). A patch is applied only when the
## BIOS's SHA-256 equals its target_sha256, the patch itself hashes to patch_sha256 and the result to result_sha256;
## any other file boots unchanged. Each patch holds only text written by the project, never BIOS data (reStella wiki
## BIOS-patches.md). The bytes below are copied from client/internal/biospatch/patches/ (canonical:
## station/bios-patches/); restella_tests checks them against the manifest hashes.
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
