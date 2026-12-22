## ReStellaMarker -- the Extended Broadcast selection marker: a tiny original SNES program a building lists in place
## of a standalone game, and the WRAM signature it leaves when the player starts it.
##
## Port of client/internal/bsx/marker.go of reStella View (0719757), byte for byte: restella_tests checks the ROM
## against Go's golden SHA-256. A standalone game (`load_mode: rom`: a translation, an MSU-1 pack) cannot be a BS-X
## download, so its building lists a MARKER: the BIOS runs it only after the player received and started it, so its
## effect proves a confirmed selection. It blanks the screen to a solid colour, writes a 16-byte signature into WRAM
## at WRAM_OFFSET ($7F:F000) and halts; the client reads WRAM, checks the signature and launches the game.
##
## Signature: "RSXB" | version 1 | directory revision | token (8 bytes) | 0 | check byte (sum of bytes 0-14). The
## token is token(content id, airing start); a client accepts a signature only when its revision and token are what
## it broadcasts now (ReStellaTown.selection), so a marker from an older directory never launches anything.
class_name ReStellaMarker
extends RefCounted

## The offset into the 128 KiB WRAM ($7F:F000) where the marker writes its signature.
const WRAM_OFFSET := 0x1F000
const MAGIC := "RSXB"
const VERSION := 1
## The screen colour (BGR555, deep blue) a marker shows while the client takes over (Go town.MarkerColour).
const COLOUR := 0x5000


## The 8-byte token binding a marker to a content id and an airing (UTC start, unix seconds) (Go MarkerToken).
static func token(content_id: String, start: int) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	# Built byte by byte: a GDScript String cannot hold the NUL separators.
	var head := "restella-extended-broadcast".to_utf8_buffer()
	head.append(0)
	head.append_array(content_id.to_utf8_buffer())
	head.append(0)
	h.update(head)
	var be := PackedByteArray()
	be.resize(8)
	for i in 8:
		be[i] = (start >> (56 - 8 * i)) & 0xFF
	h.update(be)
	return h.finish().slice(0, 8)


## The 16 bytes the marker writes into WRAM (Go MarkerSignature).
static func signature(revision: int, tok: PackedByteArray) -> PackedByteArray:
	var s := MAGIC.to_ascii_buffer()
	s.append_array([VERSION, revision & 0xFF])
	s.append_array(tok.slice(0, 8))
	s.append(0)
	var sum := 0
	for b in s:
		sum += b
	s.append(sum & 0xFF)
	return s


## The signature in a WRAM image (Go ReadMarker): {"revision": int, "token": PackedByteArray}, or {} when there is
## none or it is damaged.
static func read(wram: PackedByteArray) -> Dictionary:
	if wram.size() < WRAM_OFFSET + 16:
		return {}
	var s := wram.slice(WRAM_OFFSET, WRAM_OFFSET + 16)
	if s.slice(0, 4).get_string_from_ascii() != MAGIC or s[4] != VERSION:
		return {}
	var sum := 0
	for i in 15:
		sum += s[i]
	if sum & 0xFF != s[15]:
		return {}
	return {"revision": s[5], "token": s.slice(6, 14)}


## The marker program (Go MarkerROM): a 512 KiB LoROM BS file (four 128 KiB blocks: one or two blocks with
## destination 3 gave a black screen in the real BIOS) with a valid BS header and checksum, mostly 0xFF padding.
static func rom(revision: int, tok: PackedByteArray, colour: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(0x80000)
	out.fill(0xFF)
	var code := PackedByteArray([
		0x78,                           # SEI
		0x18, 0xFB,                     # CLC; XCE: native mode
		0xC2, 0x30,                     # REP #$30
		0xA2, 0xFF, 0x1F,               # LDX #$1FFF
		0x9A,                           # TXS
		0xE2, 0x20,                     # SEP #$20: 8-bit A
		0x4B, 0xAB,                     # PHK; PLB
		0x9C, 0x00, 0x42,               # STZ $4200: no NMI/IRQ
		0x9C, 0x0C, 0x42,               # STZ $420C: no HDMA
		0xA9, 0x80, 0x8D, 0x00, 0x21,   # LDA #$80; STA $2100: forced blank
		0x9C, 0x2C, 0x21,               # STZ $212C
		0x9C, 0x2D, 0x21,               # STZ $212D
		0x9C, 0x30, 0x21,               # STZ $2130
		0x9C, 0x31, 0x21,               # STZ $2131
		0x9C, 0x21, 0x21,               # STZ $2121: colour 0
		0xA9, colour & 0xFF, 0x8D, 0x22, 0x21,          # LDA #lo; STA $2122
		0xA9, (colour >> 8) & 0xFF, 0x8D, 0x22, 0x21,   # LDA #hi; STA $2122
		0xA9, 0x0F, 0x8D, 0x00, 0x21,   # LDA #$0F; STA $2100: screen on
		0xA2, 0x00, 0x00,               # LDX #0
		0xBD, 0x00, 0x81,               # loop: LDA $8100,X
		0x9F, 0x00, 0xF0, 0x7F,         # STA $7FF000,X
		0xE8,                           # INX
		0xE0, 0x10, 0x00,               # CPX #16
		0xD0, 0xF3,                     # BNE loop
		0xCB,                           # halt: WAI
		0x80, 0xFD,                     # BRA halt
	])
	for i in code.size():
		out[i] = code[i]
	var sig := signature(revision, tok)
	for i in sig.size():
		out[0x100 + i] = sig[i]
	out[0xF0] = 0x40   # RTI, target of every interrupt vector
	# BS header at $7FB0 (LoROM).
	for i in range(0x7FB0, 0x7FE0):
		out[i] = 0
	var put := func(at: int, text: String) -> void:
		var b := text.to_ascii_buffer()
		for i in b.size():
			out[0x7FB0 + at + i] = b[i]
	put.call(0x00, "RS")
	put.call(0x02, "XB  ")
	put.call(0x10, "RESTELLA XB     ")
	out[0x7FB0 + 0x20] = 0x0F   # four 128 KiB blocks
	out[0x7FB0 + 0x24] = 0x00
	out[0x7FB0 + 0x25] = 0xFC   # unlimited starts
	out[0x7FB0 + 0x26] = 0x10
	out[0x7FB0 + 0x27] = 0x08   # January 1st
	out[0x7FB0 + 0x28] = 0x30   # LoROM, fast
	out[0x7FB0 + 0x29] = 0x10
	out[0x7FB0 + 0x2A] = 0x33
	out[0x7FB0 + 0x2B] = 0x00
	for i in range(0x7FE0, 0x7FE4):
		out[i] = 0
	for o in range(0x7FE4, 0x8000, 2):
		out[o] = 0xF0
		out[o + 1] = 0x80
	out[0x7FFC] = 0x00
	out[0x7FFD] = 0x80
	# The BIOS starts a program received in a building through $FFEC.
	out[0x7FEC] = 0x00
	out[0x7FED] = 0x80
	var sum := 0
	for i in out.size():
		if i < 0x7FB0 or i >= 0x7FE0:
			sum += out[i]
	sum &= 0xFFFF
	var inv := ~sum & 0xFFFF
	out[0x7FDC] = inv & 0xFF
	out[0x7FDD] = inv >> 8
	out[0x7FDE] = sum & 0xFF
	out[0x7FDF] = sum >> 8
	return out
