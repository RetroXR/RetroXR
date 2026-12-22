## Memory card self-tests — both card formats against ONE shared contract, run
## headless with no core, no ROM, no headset and no card in a console.
##
##     "$godot" --headless --path RetroXR res://Tests/card_tests.tscn
##     "$godot" --headless --path RetroXR res://Tests/card_tests.tscn -- --only=gc
##
## Exits 0 when everything passes, 1 otherwise, so it can gate a commit.
##
## Two reasons this exists. The obvious one is that GCCard is new. The other is
## that PS1Card never had a test at all — it was measured against real cards and
## then trusted — so running both formats through the same contract holds the
## older one to what it has only ever satisfied by inspection.
##
## Nothing here loads a fixture off disk. A real GameCube save carries the game's
## own banner and icon artwork, which this repo has no right to redistribute, so
## the pictures are BUILT here and decoded back. That is a stronger check anyway:
## a fixture proves the decoder still does what it did, a round trip proves it
## does the right thing.
extends "res://Tests/test_suite.gd"

## How many cases this file contains, NOT counting the guard below — it is
## checked before it has recorded itself.
const EXPECTED_CASES := 688

var _only := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("--only="):
			_only = str(a).substr("--only=".length())

	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[test] TIMEOUT")
		get_tree().quit(1))

	_test_registry()
	_test_gc_blank()
	_test_gc_roundtrip()
	_test_gc_reject()
	_test_gc_chain()
	_test_gc_pictures()
	_test_ps1_contract()
	_test_n64_contract()
	_test_ps2_blank()
	_test_ps2_ecc()
	_test_ps2_geometry()
	_test_ps2_roundtrip()
	_test_ps2_delete()
	_test_ps2_reject()
	_test_ps2_fat()
	_test_vmu_blank()
	_test_vmu_header_offset()
	_test_vmu_dci()
	_test_vmu_roundtrip()
	_test_vmu_icons()
	_test_vmu_play()
	_test_vmu_lcd()
	_test_sega_cd()
	_test_saturn()
	_test_three_do()
	_test_shared_contract()
	_test_ops()
	_test_save_device()
	_test_format_registry()
	_test_format_contract()
	_test_ps1_disc()

	# A case that never RAN is not a case that passed, and GDScript has no
	# try/catch: a decoder that indexes past its buffer aborts the function it is
	# in, and every case after it simply never prints. Mutation-testing this
	# suite is how that was found — a transposed icon tile dropped six cases and
	# still exited 0, which is the exact shape of a check that cannot fail.
	#
	# Bump this when adding cases; a mismatch means either that, or a case that
	# vanished, and both are worth stopping for.
	if _only.is_empty():
		_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")

	_finish()


func _wanted(name: String) -> bool:
	return _only.is_empty() or name.begins_with(_only)


# --- The registry -------------------------------------------------------------

func _test_registry() -> void:
	var ps1 := CardFormats.for_family("playstation")
	var gc := CardFormats.for_family("gamecube")
	_ok(ps1 != null, "registry/the PlayStation is registered")
	_ok(gc != null, "registry/so is the GameCube")
	_ok(CardFormats.for_family("dreamcast") == null, "registry/an unknown family is null")
	_ok(CardFormats.for_family("") == null, "registry/and so is an empty one")

	# The two extensions must differ, because for_path resolves a family from a
	# filename alone and could not otherwise tell the two folders apart.
	_ok(ps1.extension() != gc.extension(), "registry/the extensions are distinct")
	_ok(ps1.save_extension() != gc.save_extension(), "registry/and so are the save extensions")
	_eq(CardFormats.for_path("/x/y/MEMORY CARD.mcr").id(),
		"playstation", "registry/a path resolves by extension")
	_eq(CardFormats.for_path("/x/y/MEMORY CARD.raw").id(),
		"gamecube", "registry/for the GameCube too")
	_ok(CardFormats.for_path("/x/y/card.bin") == null, "registry/an unknown extension is null")

	# A console reaches its family through its own descriptor, and a Wii must
	# reach the GAMECUBE's — that is the whole reason a family is not a systemid.
	_eq(CardFormats.for_system("psx").id(),
		"playstation", "registry/a PlayStation resolves its family")
	_ok(CardFormats.for_system("nes") == null, "registry/a cartridge console has none")


# --- The GameCube blank -------------------------------------------------------

func _test_gc_blank() -> void:
	var img := GCCard.blank_image()
	_eq(img.size(), 256 * GCCard.BLOCK_SIZE, "gc/blank/a 251 card is 2 MiB")
	_ok(GCCard.is_card_image(img), "gc/blank/it parses as a card")
	_eq(GCCard.free_blocks(img), 251, "gc/blank/with 251 blocks free")
	_eq(GCCard.total_blocks(img), 251, "gc/blank/and 251 in total")
	_eq(GCCard.list_saves(img, false).size(), 0, "gc/blank/holding nothing")

	# Every system block must pass its own checksum, which is the rule the
	# 0xFFFF-becomes-0 quirk exists to satisfy. Getting that wrong makes a card
	# Dolphin refuses, and the refusal looks like a corrupt card to the player.
	_ok(GCCard._checksums_ok(img, 0, GCCard.HDR_CSUM, GCCard.HDR_CSUM),
		"gc/blank/the header checksum is right")
	for b: int in [1, 2]:
		var o := b * GCCard.BLOCK_SIZE
		_ok(GCCard._checksums_ok(img, o, GCCard.DIR_CSUM, o + GCCard.DIR_CSUM),
			"gc/blank/directory copy %d checksums" % b)
	for b: int in [3, 4]:
		var o := b * GCCard.BLOCK_SIZE
		_ok(GCCard._checksums_ok(img, o + GCCard.BAT_UPDATE, GCCard.BLOCK_SIZE - GCCard.BAT_UPDATE, o + GCCard.BAT_CSUM),
			"gc/blank/BAT copy %d checksums" % b)

	# A 59-block card is just as ordinary as a 251, and its size has to come from
	# the image rather than from the family.
	var small := GCCard.blank_image(0x04)
	_ok(GCCard.is_card_image(small), "gc/blank/a 59-block card parses")
	_eq(GCCard.total_blocks(small), 59, "gc/blank/and reports its own size")

	# The blank is deterministic given a format time, so two runs of the suite
	# compare the same bytes.
	_ok(GCCard.blank_image(GCCard.MBIT_251, 12345) == GCCard.blank_image(GCCard.MBIT_251, 12345),
		"gc/blank/it is reproducible")


# --- Round trip ---------------------------------------------------------------

## A .gci with `blocks` blocks of recognisable filler, and a two-line comment.
func _make_gci(gamecode: String, maker: String, name: String, blocks: int,
		comment_one := "A Game", comment_two := "Save Data") -> PackedByteArray:
	var gci := PackedByteArray()
	gci.resize(GCCard.DENTRY_SIZE + blocks * GCCard.BLOCK_SIZE)
	gci.fill(0)
	for i in 4:
		gci[GCCard.E_GAMECODE + i] = gamecode.unicode_at(i)
	for i in 2:
		gci[GCCard.E_MAKERCODE + i] = maker.unicode_at(i)
	for i in name.length():
		gci[GCCard.E_FILENAME + i] = name.unicode_at(i)
	gci[GCCard.E_BANNER] = 0
	GCCard._put_be16(gci, GCCard.E_FIRSTBLK, GCCard.SYSTEM_BLOCKS)
	GCCard._put_be16(gci, GCCard.E_BLOCKS, blocks)
	# No pictures unless a case asks for them.
	for i in 4:
		gci[GCCard.E_IMAGE_OFF + i] = 0xFF
	GCCard._put_be16(gci, GCCard.E_ICON_FMT, 0)
	GCCard._put_be16(gci, GCCard.E_ANIM, 0)
	# Comments live INSIDE the save data, at an offset counted from its start.
	var addr := 0x40
	for i in 4:
		gci[GCCard.E_COMMENTS + i] = (addr >> (8 * (3 - i))) & 0xFF
	var base := GCCard.DENTRY_SIZE + addr
	for i in comment_one.length():
		gci[base + i] = comment_one.unicode_at(i)
	for i in comment_two.length():
		gci[base + 32 + i] = comment_two.unicode_at(i)
	# Filler that says which save and which block, so a mis-spliced card is
	# obvious rather than merely wrong.
	for b in blocks:
		for i in 16:
			gci[GCCard.DENTRY_SIZE + b * GCCard.BLOCK_SIZE + 0x100 + i] = \
				(name.unicode_at(0) + b + i) & 0xFF
	return gci


func _test_gc_roundtrip() -> void:
	var card := GCCard.blank_image()
	var a := _make_gci("GALE", "01", "melee_save", 3, "Super Smash Bros", "Melee data")
	_ok(GCCard.is_gci(a), "gc/round/the built save is a valid gci")

	var one := GCCard.insert_save(card, a)
	_ok(not one.is_empty(), "gc/round/it splices in")
	_ok(GCCard.is_card_image(one), "gc/round/and the card still parses")
	_eq(GCCard.free_blocks(one), 248, "gc/round/three blocks are taken")

	var saves := GCCard.list_saves(one, false)
	_eq(saves.size(), 1, "gc/round/one save is listed")
	_eq(str(saves[0]["name"]), "melee_save", "gc/round/under its filename")
	_eq(str(saves[0]["serial"]), "GALE01", "gc/round/with its serial")
	_eq(int(saves[0]["blocks"]), 3, "gc/round/and its block count")
	_eq(str(saves[0]["title"]), "Super Smash Bros — Melee data",
		"gc/round/its title is both comment lines")

	# The lifted file must be byte-identical to what went in. This is the check
	# that catches a first-block field carried through instead of normalised —
	# which would make a save's hash a fact about where it sat on the card.
	var back := GCCard.extract_save(one, int(saves[0]["block"]))
	_ok(back == a, "gc/round/what comes back out is what went in")

	# A second save of a different game, and the first still readable after it.
	var b := _make_gci("GZLE", "01", "zelda_save", 2)
	var two := GCCard.insert_save(one, b)
	_ok(not two.is_empty(), "gc/round/a second save splices in")
	_eq(GCCard.list_saves(two, false).size(), 2, "gc/round/both are listed")
	_eq(GCCard.free_blocks(two), 246, "gc/round/five blocks are taken")
	_ok(GCCard.extract_save(two, GCCard.block_of(two, "melee_save")) == a,
		"gc/round/the first still extracts unchanged")
	_ok(GCCard.extract_save(two, GCCard.block_of(two, "zelda_save")) == b,
		"gc/round/and so does the second")

	# Delete frees exactly what it took and leaves the neighbour alone. Losing
	# the OTHER save is the failure this whole design is arranged against.
	var gone := GCCard.delete_save(two, GCCard.block_of(two, "melee_save"))
	_ok(not gone.is_empty(), "gc/round/delete returns a card")
	_ok(GCCard.is_card_image(gone), "gc/round/which still parses")
	_eq(GCCard.list_saves(gone, false).size(), 1, "gc/round/one save is left")
	_eq(GCCard.free_blocks(gone), 249, "gc/round/its blocks came back")
	_ok(GCCard.extract_save(gone, GCCard.block_of(gone, "zelda_save")) == b,
		"gc/round/and the neighbour is untouched")
	_eq(GCCard.block_of(gone, "melee_save"), -1, "gc/round/the deleted one is gone")

	# The freed blocks are reusable, which is the point of freeing them.
	var again := GCCard.insert_save(gone, a)
	_ok(not again.is_empty(), "gc/round/the freed blocks take a save again")
	_eq(GCCard.free_blocks(again), 246, "gc/round/back to five taken")

	# Every mutation returns a NEW image; the caller's copy must be untouched, so
	# a verify-then-write gate has something unspoiled to fall back on.
	_eq(GCCard.free_blocks(card), 251, "gc/round/the original card was not mutated")


func _test_gc_reject() -> void:
	var card := GCCard.blank_image()
	var a := _make_gci("GALE", "01", "melee_save", 3)
	var one := GCCard.insert_save(card, a)

	_ok(GCCard.insert_save(one, a).is_empty(), "gc/reject/the same name twice is refused")
	_ok(not GCCard.is_gci(PS1Card.blank_image()), "gc/reject/a PlayStation save is not a gci")
	_ok(GCCard.insert_save(card, PS1Card.blank_image()).is_empty(),
		"gc/reject/and is refused by the card")
	_ok(not GCCard.is_gci(PackedByteArray()), "gc/reject/an empty file is not a gci")

	# A truncated save: the entry says three blocks, the file holds two.
	var short := a.slice(0, GCCard.DENTRY_SIZE + 2 * GCCard.BLOCK_SIZE)
	_ok(not GCCard.is_gci(short), "gc/reject/a truncated gci is refused")

	# A card that does not fit its own header, which is what a truncated image
	# looks like — taking its word for the size would walk off the buffer.
	var chopped := card.slice(0, card.size() - GCCard.BLOCK_SIZE)
	_ok(not GCCard.is_card_image(chopped), "gc/reject/a truncated card is not a card")
	_ok(not GCCard.is_card_image(PS1Card.blank_image()), "gc/reject/nor is a PlayStation card")
	_ok(GCCard.delete_save(card, 0).is_empty(), "gc/reject/deleting a free entry does nothing")
	_ok(GCCard.delete_save(one, 9999).is_empty(), "gc/reject/an out-of-range handle does nothing")

	# A save larger than the card. A 59-block card cannot hold 60 blocks, and the
	# refusal has to come before anything is written.
	var small := GCCard.blank_image(0x04)
	var big := _make_gci("GXXE", "01", "huge", 60)
	_ok(GCCard.insert_save(small, big).is_empty(),
		"gc/reject/a save too big for the card is refused")
	_eq(GCCard.free_blocks(small), 59, "gc/reject/and the card is untouched")


func _test_gc_chain() -> void:
	# Fill a small card, free a hole in the middle, and put a save in it that is
	# bigger than any single run left. It can only fit by CHAINING through the
	# BAT — which is what the format is for, and what an allocator that assumed
	# contiguous blocks would get wrong.
	var card := GCCard.blank_image(0x04)   # 59 blocks
	var names := ["one", "two", "three", "four"]
	for i in names.size():
		card = GCCard.insert_save(card, _make_gci("GA%dE" % i, "01", str(names[i]), 10))
	_eq(GCCard.list_saves(card, false).size(), 4, "gc/chain/four saves fit")
	_eq(GCCard.free_blocks(card), 19, "gc/chain/nineteen blocks left")

	# Free two non-adjacent tens, leaving 39 free in three separate runs.
	card = GCCard.delete_save(card, GCCard.block_of(card, "one"))
	card = GCCard.delete_save(card, GCCard.block_of(card, "three"))
	_eq(GCCard.free_blocks(card), 39, "gc/chain/thirty-nine free after two deletes")

	var wide := _make_gci("GBBE", "01", "wide", 25)
	var out := GCCard.insert_save(card, wide)
	_ok(not out.is_empty(), "gc/chain/a save spanning the gaps fits")
	_ok(GCCard.is_card_image(out), "gc/chain/and the card still parses")
	_eq(GCCard.free_blocks(out), 14, "gc/chain/fourteen left")

	var idx := GCCard.block_of(out, "wide")
	var chain := GCCard.save_chain(out,
		GCCard._be16(out, GCCard.dir_offset(out) + idx * GCCard.DENTRY_SIZE
			+ GCCard.E_FIRSTBLK))
	_eq(chain.size(), 25, "gc/chain/the chain is twenty-five blocks")
	_ok(chain[chain.size() - 1] - chain[0] != 24, "gc/chain/which is genuinely not contiguous")
	_ok(GCCard.extract_save(out, idx) == wide, "gc/chain/and it reads back byte for byte")

	# The neighbours it was threaded around must be intact.
	_ok(not GCCard.extract_save(out, GCCard.block_of(out, "two")).is_empty(),
		"gc/chain/a save it stepped over is unharmed")
	_ok(not GCCard.extract_save(out, GCCard.block_of(out, "four")).is_empty(),
		"gc/chain/and so is the other")


# --- Pictures -----------------------------------------------------------------

## Encode a CI8 tile stream plus its RGB5A3 palette, the way a save carries one.
##
## `tiles` holds one [r5, g5, b5] triple per 8x4 tile, in tile order. The palette
## is built from those 5-bit values DIRECTLY rather than by scaling a Color back
## down — going through a float and multiplying by 31 does not invert LUT5 (index
## 5 is 0x29, and 0x29/255*31 rounds to 4), which is a way to make this helper
## disagree with the decoder over something the decoder gets right.
##
## Written as the inverse of the decoder rather than sharing code with it, so one
## bug cannot hide the other.
func _encode_ci8(tiles: Array, w: int, h: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(w * h + 256 * 2)
	out.fill(0)
	var i := 0
	var tile := 0
	var y := 0
	while y < h:
		var x := 0
		while x < w:
			for iy in 4:
				for ix in 8:
					out[i + ix] = tile
				i += 8
			x += 8
			tile += 1
		y += 4
	for p in tiles.size():
		var c: Array = tiles[p]
		var v: int = 0x8000 | (int(c[0]) << 10) | (int(c[1]) << 5) | int(c[2])
		out[w * h + p * 2] = (v >> 8) & 0xFF
		out[w * h + p * 2 + 1] = v & 0xFF
	return out


func _test_gc_pictures() -> void:
	# A 32x32 icon whose every 8x4 tile is a different colour, laid out in TILE
	# order. A transposed tile loop reorders them, so the decoded image differs —
	# which a flat or symmetric test image would not catch.
	var w := GCCard.ICON_W
	var h := GCCard.ICON_H
	var tiles: Array = []
	var src := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var tile := 0
	var y := 0
	while y < h:
		var x := 0
		while x < w:
			var c := [(tile * 3) % 32, (tile * 7 + 5) % 32, (tile * 11 + 9) % 32]
			tiles.append(c)
			var col := Color(GCCard.LUT5[c[0]] / 255.0, GCCard.LUT5[c[1]] / 255.0,
				GCCard.LUT5[c[2]] / 255.0, 1.0)
			for iy in 4:
				for ix in 8:
					src.set_pixel(x + ix, y + iy, col)
			x += 8
			tile += 1
		y += 4

	var pixels := _encode_ci8(tiles, w, h)
	var gci := _make_gci("GPIC", "01", "picture", 2)
	# One CI8 frame with its OWN palette (format 3), lasting 12 VBlanks.
	gci[GCCard.E_BANNER] = 0
	var addr := 0x400
	for i in 4:
		gci[GCCard.E_IMAGE_OFF + i] = (addr >> (8 * (3 - i))) & 0xFF
	GCCard._put_be16(gci, GCCard.E_ICON_FMT, 3)
	GCCard._put_be16(gci, GCCard.E_ANIM, 3)
	for i in pixels.size():
		gci[GCCard.DENTRY_SIZE + addr + i] = pixels[i]

	var card := GCCard.insert_save(GCCard.blank_image(), gci)
	_ok(not card.is_empty(), "gc/pictures/the save with an icon splices in")
	var saves := GCCard.list_saves(card, true)
	_eq(saves.size(), 1, "gc/pictures/one save")
	var icons: Array = saves[0]["icons"]
	_eq(icons.size(), 1, "gc/pictures/one icon frame came back")
	if icons.size() != 1:
		return

	var got := icons[0] as Image
	_eq(got.get_width(), w, "gc/pictures/it is 32 wide")
	_eq(got.get_height(), h, "gc/pictures/and 32 tall")

	# Every pixel, not a sample: an 8x4 tiling read as 4x4 still produces a
	# picture, and only a full comparison tells the two apart.
	var same := true
	var first_bad := ""
	for py in h:
		for px in w:
			if got.get_pixel(px, py).to_rgba32() != src.get_pixel(px, py).to_rgba32():
				if same:
					first_bad = "at %d,%d got %s want %s" % [px, py,
						got.get_pixel(px, py), src.get_pixel(px, py)]
				same = false
	_ok(same, "gc/pictures/the decoded icon is the icon that went in", first_bad)

	# A frame DELAY of zero ends the list, not a format of zero. With the delay
	# bits cleared the icon must vanish entirely, however the format reads.
	var muted := gci.duplicate()
	GCCard._put_be16(muted, GCCard.E_ANIM, 0)
	var mcard := GCCard.insert_save(GCCard.blank_image(), muted)
	var msaves := GCCard.list_saves(mcard, true)
	_eq((msaves[0]["icons"] as Array).size(),
		0, "gc/pictures/a zero frame delay ends the icon")

	# A save that declares no image at all must decode to no pictures rather
	# than reading whatever bytes happen to sit at offset zero.
	var plain := GCCard.insert_save(GCCard.blank_image(),
		_make_gci("GNON", "01", "noicon", 1))
	var psaves := GCCard.list_saves(plain, true)
	_eq((psaves[0]["icons"] as Array).size(),
		0, "gc/pictures/a save with no image has no icons")
	_ok(psaves[0]["banner"] == null, "gc/pictures/and no banner")


# --- The PlayStation, held to the same contract -------------------------------

func _test_ps1_contract() -> void:
	var img := PS1Card.blank_image()
	_ok(PS1Card.is_card_image(img), "ps1/the blank parses")
	_eq(PS1Card.free_blocks(img), 15, "ps1/with fifteen blocks free")
	_eq(PS1Card.list_saves(img, false).size(), 0, "ps1/holding nothing")
	_ok(not PS1Card.is_card_image(GCCard.blank_image()),
		"ps1/a GameCube card is not a PlayStation card")
	_ok(not PS1Card.is_mcs(GCCard.blank_image()), "ps1/and a GameCube save is not an mcs")

	# Frame 63 is the write-test frame, a copy of the header. Every real card
	# carries it and pcsx_rearmed does not write it; a card without it is the odd
	# one out everywhere except inside that one core.
	_eq(img[63 * PS1Card.FRAME_SIZE], 0x4D, "ps1/frame 63 carries the header")
	_eq(img[64 * PS1Card.FRAME_SIZE - 1], 0x0E, "ps1/and its checksum")

	# A save's title is Shift-JIS. These are the bytes Crash Bandicoot 3 (J) wrote
	# for its PocketStation app; with kana dropped it listed as "3".
	var crash := PackedByteArray([0x83, 0x4E, 0x83, 0x89, 0x83, 0x62, 0x83, 0x56, 0x83, 0x85,
		0x82, 0x52, 0x81, 0x75, 0x82, 0xC7, 0x82, 0xB1, 0x82, 0xC5, 0x82, 0xE0, 0x83, 0x4E,
		0x83, 0x89, 0x83, 0x62, 0x83, 0x56, 0x83, 0x85, 0x82, 0xAD, 0x82, 0xF1, 0x81, 0x76, 0, 0])
	_eq(PS1Card._decode_title(crash), "クラッシュ3「どこでもクラッシュくん」",
		"ps1/a Japanese title reads as Japanese, its full-width digit as ASCII")
	# Kanji (0x889F is the first, 亜), half-width katakana (one byte each) and the
	# ideographic-space padding a title is filled out with.
	_eq(Sjis.to_text(PackedByteArray([0x81, 0x40, 0x88, 0x9F, 0xB1, 0xB2, 0x81, 0x40, 0])), "亜ｱｲ",
		"ps1/kanji and half-width kana decode, the padding is trimmed")
	# A byte that starts no character is skipped alone, so the next still reads.
	_eq(Sjis.to_text(PackedByteArray([0x80, 0x82, 0x60, 0xFF, 0x41])), "AA",
		"ps1/a stray byte costs only itself")
	_ok(Sjis.has_words("クラッシュ") and not Sjis.has_words("「」・　"),
		"ps1/kana are words, brackets and dots are not")


# --- The Controller Pak -------------------------------------------------------

func _zero_serial() -> PackedByteArray:
	var serial := PackedByteArray()
	serial.resize(N64Card.SERIAL_SIZE)
	return serial


func _test_n64_contract() -> void:
	var img := N64Card.blank_image(_zero_serial())
	_ok(N64Card.is_card_image(img), "n64/the blank parses")
	_eq(N64Card.free_blocks(img), 123, "n64/with 123 pages free")
	_eq(N64Card.list_saves(img, false).size(), 0, "n64/holding nothing")
	_ok(not N64Card.is_card_image(PS1Card.blank_image()), "n64/a PlayStation card is not a pak")
	_ok(not N64Card.is_card_image(GCCard.blank_image()), "n64/a GameCube card is not a pak")

	# The pak carries its ID block four times because the N64 reads whichever
	# copy still checksums. Three of them agreeing with the first is what makes
	# a scuffed pak recoverable rather than blank.
	var first := img.slice(32, 32 + N64Card.NOTE_SIZE)
	var copies_agree := true
	for offset: int in N64Card.ID_BLOCK_OFFSETS:
		if img.slice(offset, offset + N64Card.NOTE_SIZE) != first:
			copies_agree = false
	_ok(copies_agree, "n64/the ID block is copied four times")

	var sum := (img[32 + 28] << 8) | img[32 + 29]
	var isum := (img[32 + 30] << 8) | img[32 + 31]
	# The literal, NOT N64Card.ID_SUM_BASE. Checking the code against the constant
	# the code used passes however wrong the constant is; 0xFFF2 is the number the
	# N64 actually wants, so that is the number written here.
	_eq((sum + isum) & 0xFFFF, 0xFFF2, "n64/its two checksums sum to 0xFFF2")

	var table := img.slice(N64Card.PAGE_SIZE, 2 * N64Card.PAGE_SIZE)
	var backup := img.slice(2 * N64Card.PAGE_SIZE, 3 * N64Card.PAGE_SIZE)
	_ok(table == backup, "n64/the index backup matches the table")

	var running := 0
	for i in range(N64Card.DATA_START_PAGE * 2, N64Card.PAGE_SIZE):
		running += table[i]
	_eq(table[1], running & 0xFF, "n64/the index checksum covers the usable pages")

	_ok(N64Card.blank_image(_zero_serial()) == img, "n64/a fixed serial formats identically")

	# A pak the player can fill, then empty again.
	var payload := PackedByteArray()
	payload.resize(N64Card.PAGE_SIZE * 2)
	for i in payload.size():
		payload[i] = i & 0xFF
	var note := N64Card.make_note("MARIO KART", "NKTE", payload)

	var filled := N64Card.insert_save(img, note)
	_ok(not filled.is_empty(), "n64/a note goes on")
	var saves := N64Card.list_saves(filled, false)
	_eq(saves[0].get("name") if saves.size() > 0 else "", "MARIO KART", "n64/and is listed by name")
	_eq(N64Card.free_blocks(filled), 121, "n64/costing its pages")
	_ok(N64Card.extract_save(filled, N64Card.DATA_START_PAGE) == note, "n64/lifts off byte-for-byte")
	_eq(N64Card.block_of(filled, "MARIO KART"), N64Card.DATA_START_PAGE, "n64/block_of finds it")
	_eq(N64Card.block_of(filled, "ZELDA"), -1, "n64/block_of misses what is absent")
	_ok(N64Card.insert_save(filled, note).is_empty(), "n64/the same name twice is refused")

	var huge := PackedByteArray()
	huge.resize(N64Card.PAGE_SIZE * 200)
	_ok(N64Card.insert_save(img, N64Card.make_note("BIG", "NBGE", huge)).is_empty(), "n64/a note larger than the pak is refused")

	var emptied := N64Card.delete_save(filled, N64Card.DATA_START_PAGE)
	_eq(N64Card.free_blocks(emptied), 123, "n64/deleting it frees the pages")
	_eq(N64Card.list_saves(emptied, false).size(), 0, "n64/and empties the list")

	_ok(not N64Card.is_note(img), "n64/a pak image is not a note")
	_ok(N64Card.is_note(note), "n64/but a lifted note is")

	# A pak whose chain eats itself must list nothing rather than spin. This is
	# the shape a half-written pak really takes, and the menu walks it.
	var looped := filled.duplicate()
	var entry := N64Card.PAGE_SIZE + N64Card.DATA_START_PAGE * 2
	looped[entry] = 0x00
	looped[entry + 1] = N64Card.DATA_START_PAGE
	_eq(N64Card.list_saves(looped, false).size(), 0, "n64/a looping chain lists nothing")

	# Lifting the four paks back out of a cartridge save. Every N64 played before
	# the paks were objects wrote into one of these, and they are the only copy.
	var srm := PackedByteArray()
	srm.resize(0x48800)
	for i in N64Card.CARD_SIZE:
		srm[N64Card.srm_offset(2) + i] = filled[i]
	for i in N64Card.CARD_SIZE:
		srm[N64Card.srm_offset(0) + i] = img[i]

	_eq(N64Card.srm_offset(2), 0x10800, "n64/port 3's pak begins at 0x10800")
	_ok(N64Card.slice_srm(srm, 2) == filled, "n64/and lifts out whole")
	_ok(N64Card.has_notes(N64Card.slice_srm(srm, 2)), "n64/carrying its note")
	# A formatted-but-untouched pak is NOT worth rescuing, and is not all zeroes
	# either — the core formats all four at every load whether a game touched them
	# or not, so "is it blank" is the wrong question to ask of one.
	_ok(not N64Card.has_notes(N64Card.slice_srm(srm, 0)), "n64/a formatted but unused pak is not worth keeping")
	_ok(not N64Card.has_notes(N64Card.slice_srm(srm, 1)), "n64/nor is a port that was never formatted at all")
	_ok(N64Card.slice_srm(PackedByteArray(), 0).is_empty(), "n64/a save file too short to hold a pak yields nothing")

	# Restoring from RomM. A frontend that keeps the paks inside the cartridge
	# save uploads that whole .srm, filed under the console rather than the pak.
	var pak := CardFormats.for_family("controller_pak")
	_eq(pak.romm_systemid(), "n64", "n64/RomM is asked under the Nintendo 64 platform")
	_ok(pak.romm_save_extensions().has("srm"), "n64/and a cartridge .srm is accepted from it")
	_eq(pak.saves_in_download(note).size(), 1, "n64/a downloaded note is itself one save")
	var lifted := pak.saves_in_download(srm)
	_eq(lifted.size(), 1, "n64/a downloaded .srm yields the note on its one used pak")
	_ok(lifted.size() == 1 and lifted[0] == note, "n64/byte-for-byte")
	_eq(pak.save_name(note), "MARIO KART", "n64/and names it for the duplicate check")
	_ok(lifted.size() == 1 and not pak.insert_save(pak.blank_image(), lifted[0]).is_empty(),
		"n64/which goes onto a blank pak")
	var untouched := PackedByteArray()
	untouched.resize(0x48800)
	for i in N64Card.CARD_SIZE:
		untouched[N64Card.srm_offset(0) + i] = img[i]
	_eq(pak.saves_in_download(untouched).size(), 0, "n64/a .srm holding only formatted paks yields nothing")
	_eq(pak.saves_in_download(PackedByteArray()).size(), 0, "n64/nor does an empty download")


# --- What every format must do ------------------------------------------------

## The four icons under a VMU's dots: the core's LEDs lighting them, which frames
## have them, and the setting that chooses. The BIOS that lights them for real is
## vmu_lcd_probe's.
func _test_vmu_lcd() -> void:
	var card: VmuCard = load("res://Scenes/Objects/controllers/dreamcast/vmu_card.tscn").instantiate()
	add_child(card)
	card.freeze = true
	var dots := ImageTexture.create_from_image(Image.create(48, 32, false, Image.FORMAT_RGB8))
	var strip := ImageTexture.create_from_image(Image.create(48, 44, false, Image.FORMAT_RGB8))
	card._icon_leds = true
	card._on_core_led(1, true)
	_eq(card._icons_lit, Vector4.ZERO, "vmu_lcd/a card that is off lights nothing")
	_ok(not card._has_icon_leds(dots), "vmu_lcd/and has no icons to draw")
	card._running = true
	card._on_core_led(1, true)
	card._on_core_led(3, true)
	card._on_core_led(4, true)
	card._on_core_led(-1, true)
	_eq(card._icons_lit, Vector4(0, 1, 0, 1), "vmu_lcd/each LED lights its own icon")
	card._on_core_led(1, false)
	_eq(card._icons_lit, Vector4(0, 0, 0, 1), "vmu_lcd/and puts it out")
	_ok(card._has_icon_leds(dots), "vmu_lcd/a frame of dots gets the icons")
	_ok(not card._has_icon_leds(strip), "vmu_lcd/one with them drawn in does not get them twice")
	card._show_lcd(dots)
	_eq((card._lcd.get_surface_override_material(0) as ShaderMaterial).get_shader_parameter("icons_lit"),
		Vector4(0, 0, 0, 1), "vmu_lcd/the glass is told which are lit")
	card._icon_leds = false
	_ok(not card._has_icon_leds(dots), "vmu_lcd/nor does a core not started on LEDs")
	card._running = false
	card.free()

	# The setting: LEDs once, where the core has them, and the player's after that.
	var root := "user://__vmu_lcd_selftest"
	var core := VmuCard.STANDALONE_CORE
	var key := VmuCard.ICON_OPTION
	VmuCard._seed_icon_option(root, {"definitions": {key: FakeOption.new(["enabled", "disabled"])}})
	_ok(not CoreOptionsStore.load_values(root, core).has(key), "vmu_lcd/a core without LEDs is left alone")
	var peeked := {"definitions": {key: FakeOption.new(["drawn", "led", "disabled"])}}
	VmuCard._seed_icon_option(root, peeked)
	_eq(str(CoreOptionsStore.load_values(root, core).get(key)), "led", "vmu_lcd/one with them starts on LEDs")
	CoreOptionsStore.set_value(root, core, key, "drawn")
	VmuCard._seed_icon_option(root, peeked)
	_eq(str(CoreOptionsStore.load_values(root, core).get(key)), "drawn", "vmu_lcd/and a choice of drawn stands")
	for path: String in [CoreOptionsStore.opt_path(root, core), CoreOptionsStore.seeded_path(root),
			CoreOptionsStore.opt_dir(root), root]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## A core option as libretro-godot hands one over, down to what the seeding reads.
class FakeOption:
	var _values: Array = []
	var _value := ""

	func _init(values: Array = [], value := "") -> void:
		_value = value
		for v: String in values:
			_values.append(FakeOption.new([], v))

	func GetValues() -> Array:
		return _values

	func GetValue() -> String:
		return _value


## Selecting a game to play off a VMU: the hand-to-button map, the card's own
## refusals, and the panel row that offers it. None of it needs the core —
## power_on is exercised only on a path that does not exist, which it must
## refuse — so the half that boots vemulator stays in vmu_standalone_probe.
func _test_vmu_play() -> void:
	# The map, pure.
	_eq(VmuInput.mask_from(true, false, false, false, Vector2.ZERO),
		1 << ControllerBindings.JOYPAD_A, "vmu_play/A is A")
	_eq(VmuInput.mask_from(false, true, false, false, Vector2.ZERO),
		1 << ControllerBindings.JOYPAD_B, "vmu_play/B is B")
	_eq(VmuInput.mask_from(false, false, true, false, Vector2.ZERO),
		1 << ControllerBindings.JOYPAD_START, "vmu_play/MODE rides START, as vemulator reads it")
	_eq(VmuInput.mask_from(false, false, false, true, Vector2.ZERO),
		1 << ControllerBindings.JOYPAD_SELECT, "vmu_play/SLEEP rides SELECT")
	_eq(VmuInput.mask_from(false, false, false, false, Vector2(0, 1)),
		1 << ControllerBindings.JOYPAD_UP, "vmu_play/stick up is d-pad UP")
	_eq(VmuInput.mask_from(false, false, false, false, Vector2.ZERO), 0,
		"vmu_play/nothing held is nothing")

	# The map read off a controller, through the latch.
	var origin := XROrigin3D.new()
	add_child(origin)
	var ctrl := XRController3D.new()
	ctrl.tracker = &"right_hand"
	ctrl.pose = &"default"
	origin.add_child(ctrl)
	var tracker := XRControllerTracker.new()
	tracker.name = &"right_hand"
	XRServer.add_tracker(tracker)
	var input := VmuInput.new()
	add_child(input)
	tracker.set_input(&"ax_button", 1.0)
	_eq(input.mask_for(ctrl) & (1 << ControllerBindings.JOYPAD_A),
		1 << ControllerBindings.JOYPAD_A, "vmu_play/the hand's A reaches the mask")
	tracker.set_input(&"ax_button", 0.0)
	tracker.set_input(&"primary", Vector2(1, 0))
	_eq(input.mask_for(ctrl), 1 << ControllerBindings.JOYPAD_RIGHT,
		"vmu_play/the stick is the d-pad")
	tracker.set_input(&"primary", Vector2.ZERO)
	_eq(input.mask_for(ctrl), 0, "vmu_play/and released is released")
	XRServer.remove_tracker(tracker)
	input.free()
	origin.free()

	# A library .vms wrapped as the .dci a card holds, and back: the inverse of
	# extract_save, checked as a round trip rather than against its own
	# fields. Six blocks plus a partial seventh, so the padding is exercised.
	var vms := PackedByteArray()
	vms.resize(6 * VMUCard.BLOCK_SIZE + 100)
	for i in range(vms.size()):
		vms[i] = (i * 7 + 3) & 0xFF
	var dci := VMUCard.dci_from_vms(vms, "WRAP____VMU")
	_ok(VMUCard.is_dci(dci), "vmu_play/a .vms wraps as a well-formed .dci",
		"%d bytes" % dci.size())
	var image := VMUCard.insert_save(VMUCard.blank_image(), dci)
	var back := VMUCard.extract_save(image, int(VMUCard.list_saves(image, false)[0]["block"]))
	_ok(back == dci, "vmu_play/and comes off a card as the same .dci")
	_ok(VMUCard._word_swap(back.slice(VMUCard.DCI_HEADER)).slice(0, vms.size()) == vms,
		"vmu_play/whose body is the .vms it started as")

	# Titles are Shift-JIS. A Western game's full-width letters decode to ASCII,
	# a Japanese game's kana to kana -- never the low byte of every pair (Ikaruga
	# listed as "ij" once).
	var sj := VMUCard.insert_save(VMUCard.blank_image(),
		_vmu_dci(VMUCard.TYPE_DATA, 0, 2, "SJIS____VMU", "PLACEHOLDER", 1))
	var at := VMUCard.block_of(sj, "SJIS____VMU") * VMUCard.BLOCK_SIZE
	for i in range(16):
		sj[at + VMUCard.V_DESC + i] = 0
	for i in range(32):
		sj[at + VMUCard.V_DC_DESC + i] = 0
	var wide := PackedByteArray([0x82, 0x60, 0x82, 0x61, 0x82, 0x62, 0x81, 0x40, 0x82, 0x4F])
	for i in range(wide.size()):
		sj[at + VMUCard.V_DESC + i] = wide[i]
	_eq(str(VMUCard.list_saves(sj, false)[0]["title"]), "ABC 0",
		"vmu_play/a full-width Shift-JIS description reads as its letters")
	# Kana inside full-width brackets, the way a Japanese title is written. The
	# kana were once dropped, which left "()", and that fell back to the name.
	var kana := PackedByteArray([0x81, 0x69, 0x83, 0x43, 0x83, 0x4A, 0x83, 0x8B, 0x83, 0x4B, 0x81, 0x6A])
	for i in range(kana.size()):
		sj[at + VMUCard.V_DESC + i] = kana[i]
		sj[at + VMUCard.V_DC_DESC + i] = kana[i]
	for i in range(kana.size(), 16):
		sj[at + VMUCard.V_DESC + i] = 0
	_eq(str(VMUCard.list_saves(sj, false)[0]["title"]), "(イカルガ)",
		"vmu_play/and kana read as kana: Ikaruga's own title")
	# Brackets alone are still no title: the on-card name, not "()".
	var bare := PackedByteArray([0x81, 0x69, 0x81, 0x6A])
	for i in range(16):
		sj[at + VMUCard.V_DESC + i] = bare[i] if i < bare.size() else 0
	for i in range(32):
		sj[at + VMUCard.V_DC_DESC + i] = bare[i] if i < bare.size() else 0
	_eq(str(VMUCard.list_saves(sj, false)[0]["title"]), "SJIS____VMU",
		"vmu_play/brackets with nothing in them fall back to the on-card name")

	# WHICH description wins, taken from a real card. A VMS carries two: sixteen
	# characters for the file list on the VMU's own 48 x 32 screen, and thirty-two
	# for the console's memory card manager. Goin' Quackers writes "0.0" in the
	# short one and "Donald Duck" in the long one, so preferring the short one put
	# a version number where the player expects a name. This panel is the
	# console's list, so it shows what the console shows.
	var two := VMUCard.insert_save(VMUCard.blank_image(),
		_vmu_dci(VMUCard.TYPE_DATA, 0, 2, "DONALD_Q.AAA", "PLACEHOLDER", 1))
	var two_at := VMUCard.block_of(two, "DONALD_Q.AAA") * VMUCard.BLOCK_SIZE
	for i in range(16):
		two[two_at + VMUCard.V_DESC + i] = 0
	for i in range(32):
		two[two_at + VMUCard.V_DC_DESC + i] = 0
	var short_desc := "0.0".to_ascii_buffer()
	for i in range(short_desc.size()):
		two[two_at + VMUCard.V_DESC + i] = short_desc[i]
	var long_desc := "Donald Duck".to_ascii_buffer()
	for i in range(long_desc.size()):
		two[two_at + VMUCard.V_DC_DESC + i] = long_desc[i]
	_eq(str(VMUCard.list_saves(two, false)[0]["title"]), "Donald Duck",
		"vmu_play/the console's description wins over the card's own short one")
	# And the short one is still the fallback, not dead weight: a save with only
	# the sixteen-character field filled must still read as itself.
	for i in range(32):
		two[two_at + VMUCard.V_DC_DESC + i] = 0
	_eq(str(VMUCard.list_saves(two, false)[0]["title"]), "0.0",
		"vmu_play/and stands in when the console's is empty")

	# The card's own answers.
	var scene: PackedScene = load("res://Scenes/Objects/controllers/dreamcast/vmu_card.tscn")
	var card: Node3D = scene.instantiate()
	add_child(card)
	card.set("freeze", true)
	_ok(card.get_node_or_null("VmuInput") != null, "vmu_play/a card carries its input")
	_eq(str(card.call("playing_title")), "", "vmu_play/an idle card plays nothing")
	_ok(not bool(card.call("power_on", "user://no_such_game.vms")),
		"vmu_play/a game that is not there is refused")
	card.call("seated_in", self, 1)
	_ok(str(card.call("standalone_blocker")).begins_with("seated"),
		"vmu_play/a seated card cannot run a game")
	card.call("unseated")
	_ok(not str(card.call("standalone_blocker")).begins_with("seated"),
		"vmu_play/and can again once pulled")
	card.free()

	# The panel row.
	var fmt := CardFormats.for_family("vmu")
	var game := {"name": "GAME____VMU", "title": "A Game", "blocks": 2, "block": 0,
		"icons": [], "serial": "", "is_game": true}
	var data := {"name": "DATA____VMU", "title": "Some Data", "blocks": 1, "block": 2,
		"icons": [], "serial": "", "is_game": false}
	var ui := MemoryCard2D.new()
	add_child(ui)
	ui.show_play_action = true
	ui.populate("VMU 1", [game, data], 197, 200, fmt)
	_eq(_count_glyph(ui, MenuIcons.PLAY), 1, "vmu_play/play is offered on the game, not the data")
	ui.show_play_action = false
	ui.populate("VMU 1", [game, data], 197, 200, fmt)
	_eq(_count_glyph(ui, MenuIcons.PLAY), 0, "vmu_play/and not at all on a card that only stores")
	ui.show_play_action = true
	ui.playing_title = "A Game"
	ui.populate("VMU 1", [game, data], 197, 200, fmt)
	_eq(_count_glyph(ui, MenuIcons.PLAY), 0, "vmu_play/a running card offers no second game")
	_eq(_count_glyph(ui, MenuIcons.STOP), 1, "vmu_play/but one way to stop")
	_ok(_has_label(ui, "Playing A Game"), "vmu_play/and says what is running")
	ui.playing_title = ""
	ui.play_blocked = "seated in a controller"
	ui.populate("VMU 1", [game, data], 197, 200, fmt)
	var btn := _find_glyph(ui, MenuIcons.PLAY)
	_ok(btn != null and btn.disabled, "vmu_play/a blocked play is shown and cannot be pressed")
	ui.free()

	# Writing a card back WHILE the machine runs, not only at power-off.
	#
	# flycast flushes each maple block write straight into its own file, so its
	# copy is live from the first byte; ours was written once, on the way down.
	# Anything a game put on a VMU therefore lived in flycast's scratch file
	# until the console was powered off, and a hard kill lost it with the card
	# looking untouched. This drives the drain the timer calls.
	var store := VmuStorage.new()
	add_child(store)
	var root := "user://__vmu_drain_selftest"
	var staged := VmuStorage.core_vmu_path(root, "flycast", 0, 0)
	DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path(staged.get_base_dir()))
	# What the core would have left behind: a card with a game written onto it.
	var written := VMUCard.insert_save(VMUCard.blank_image(),
		_vmu_dci(VMUCard.TYPE_GAME, 1, 4, "CHAO____ADV", "CHAO ADVENTURE", 1))
	var wf := FileAccess.open(staged, FileAccess.WRITE)
	wf.store_buffer(written)
	wf.close()
	# And a card of our own for it to land in, starting out blank.
	var drain_id := "__vmu_drain_selftest"
	var card_path := SramPaths.ensure_card(VmuCard.FAMILY, drain_id)
	var cf := FileAccess.open(card_path, FileAccess.WRITE)
	cf.store_buffer(VMUCard.blank_image())
	cf.close()
	# The overlay is OFF, on every port, always. A Dreamcast never draws a VMU
	# onto the television and neither does this room. It used to be staged ON and
	# switched off once the core answered HasVmuScreens() -- which answered true
	# on one content start and false on the next in the same session, leaving the
	# badge burned into the game for the whole of the second one. There is no
	# runtime check left to get this wrong.
	_eq(str(VmuStorage.screen_options(0).get("reicast_vmu1_screen_display")), "disabled",
		"vmu_drain/the overlay is staged off, so a clean picture needs no runtime check")
	_eq(str(VmuStorage.screen_options(2).get("reicast_vmu3_screen_display")), "disabled",
		"vmu_drain/every port, not only the one with a card in it")

	_eq(VMUCard.list_saves(FileAccess.get_file_as_bytes(card_path), false).size(), 0,
		"vmu_drain/the card starts with nothing on it")
	store.set("_staged", {"0:0": drain_id})
	store.set("_drain_dir", root)
	store.set("_drain_core", "flycast")
	store.call("_on_drain_tick")
	var after := VMUCard.list_saves(FileAccess.get_file_as_bytes(card_path), false)
	_eq(after.size(), 1, "vmu_drain/a tick writes what the core wrote back onto it")
	# The deadline is what stops it. Set in the past, one more tick must stop the
	# timer rather than leave it running for the life of the room.
	store.call("start_draining")
	var timer: Timer = store.get_node_or_null("VmuDrainTimer")
	_ok(timer != null and not timer.is_stopped(), "vmu_drain/and the tick is on a timer")
	store.set("_drain_until", Time.get_unix_time_from_system() - 1.0)
	store.call("_on_drain_tick")
	_ok(timer.is_stopped(), "vmu_drain/which stops once the post-power-off window closes")
	store.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(staged))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(card_path))


func _find_glyph(root: Node, glyph: int) -> Button:
	var b := root as Button
	if b != null and b.text == String.chr(glyph):
		return b
	for c in root.get_children():
		var hit := _find_glyph(c, glyph)
		if hit != null:
			return hit
	return null


func _count_glyph(root: Node, glyph: int) -> int:
	var n := 0
	var b := root as Button
	if b != null and b.text == String.chr(glyph):
		n += 1
	for c in root.get_children():
		n += _count_glyph(c, glyph)
	return n


func _has_label(root: Node, text: String) -> bool:
	var l := root as Label
	if l != null and l.text == text:
		return true
	for c in root.get_children():
		if _has_label(c, text):
			return true
	return false


func _test_shared_contract() -> void:
	for fmt: CardFormat in CardFormats.all():
		var n := fmt.id()
		_ok(not fmt.label().is_empty(), "shared/%s/has a label" % n)
		_ok(not fmt.extension().is_empty(), "shared/%s/has an extension" % n)
		_ok(not fmt.save_extension().is_empty(), "shared/%s/has a save extension" % n)
		_ok(not fmt.unit_noun().is_empty(), "shared/%s/has a unit noun" % n)
		# The heading over the save list. Deliberately NOT label(), which names the
		# console family: heading the panel "PlayStation" names the machine rather
		# than the object in your hand, and heading a Controller Pak "Memory Card"
		# is simply the wrong name for it.
		_ok(not fmt.device_noun().is_empty(), "shared/%s/has a device noun" % n)
		_ok(fmt.device_noun() != fmt.label(),
			"shared/%s/which is not the console's name" % n)
		_ok(fmt.icon_fps() > 0.0, "shared/%s/animates above zero" % n)

		var blank := fmt.blank_image()
		_ok(not blank.is_empty(), "shared/%s/blanks a card" % n)
		_ok(fmt.is_card_image(blank), "shared/%s/which parses" % n)
		_eq(fmt.list_saves(blank, false).size(), 0, "shared/%s/holding nothing" % n)
		_eq(fmt.free_blocks(blank),
			fmt.total_blocks(blank), "shared/%s/with everything free" % n)
		_ok(not fmt.is_card_image(PackedByteArray()), "shared/%s/an empty image is not a card" % n)
		_ok(not fmt.is_save_file(PackedByteArray()), "shared/%s/nor is an empty file a save" % n)
		_eq(fmt.block_of(blank, "nothing"),
			-1, "shared/%s/an absent save has no handle" % n)

		# total_blocks must answer for a card that does not exist yet, because
		# that is what a freshly spawned card's panel has to show.
		_ok(fmt.total_blocks(PackedByteArray()) > 0, "shared/%s/an absent card still has a size" % n)

		# A one-block save is one block, and the arithmetic is the format's.
		var one_block: int = fmt.blocks_for_size(
			blank.size() if n == "" else _smallest_save_size(fmt))
		_ok(one_block == 1, "shared/%s/a smallest save is one block" % n, "got %d" % one_block)

		# The card listing narrows RomM by this platform and these extensions, and
		# a family whose own single-save file is not among them could never restore.
		_ok(not fmt.romm_systemid().is_empty(), "shared/%s/names a RomM platform" % n)
		_ok(fmt.romm_save_extensions().has(fmt.save_extension()),
			"shared/%s/and accepts its own save files from it" % n)


## The byte size of the smallest save this format can produce — one block plus
## whatever header its single-save file carries.
func _smallest_save_size(fmt: CardFormat) -> int:
	match fmt.id():
		"gamecube":       return GCCard.DENTRY_SIZE + GCCard.BLOCK_SIZE
		"playstation":    return PS1Card.FRAME_SIZE + PS1Card.BLOCK_SIZE
		"controller_pak": return N64Card.NOTE_SIZE + N64Card.PAGE_SIZE
		# The PS2 counts a container's bytes straight into clusters rather than
		# adding a header, so its smallest one-unit save is exactly one cluster.
		"playstation2":   return PS2Card.CLUSTER_SIZE
		# A .dci is one directory entry followed by whole blocks, so the smallest
		# is that entry plus a single block.
		"vmu":            return VMUCard.DCI_HEADER + VMUCard.BLOCK_SIZE
		# A .scds is a header and whole blocks; the smallest is one raw block.
		"sega_cd_memory", "sega_cd_ram_cart":
			return SegaCdBram.SCDS_HEADER + SegaCdBram.RAW_BLOCK_DATA
		# A .ssav is a header and the data; a byte of data fits in a first block.
		"sega_saturn_memory", "sega_saturn_ram_cart":
			return SaturnBram.SAVE_HEADER + 1
		# A .3dosav is a header and the data, and NVRAM counts in bytes.
		"3do_nvram":      return ThreeDoNvram.SAVE_HEADER + 1
		# An Xbox counts a Memory Unit in 16 KB blocks, and a save is its files'
		# bytes: one full block of them is the largest save that is still one.
		"xbox_mu":        return XboxMemoryUnit.BLOCK_BYTES
	return 0


# --- ops/ ---------------------------------------------------------------------
#
# CardSaveOps is the layer the two card panels drive: it decides what a row may
# do before the player presses anything, so every refusal here is a message
# rather than a failure discovered half way through writing the card.
#
# Only the pure half is exercised. holder_of, write_card, restore_save and the
# backup calls want a live scene tree, a RomM server or both, and belong with
# the probes.

func _test_ops() -> void:
	var gc := CardFormats.for_family("gamecube")

	# A RomM row names the game in "title", a card's own listing in "name", and
	# the panel shows one label for both.
	_eq(CardSaveOps.title_of({"title": "SOULCALIBUR", "name": "slot-1"}), "SOULCALIBUR",
		"ops/a title is preferred when the row carries one")
	_eq(CardSaveOps.title_of({"name": "slot-1"}), "slot-1",
		"ops/the slot name is the fallback label")
	_eq(CardSaveOps.title_of({"title": "", "name": "slot-1"}), "slot-1",
		"ops/an empty title falls back too")
	_eq(CardSaveOps.title_of({}), "", "ops/a row with neither has no label")

	# Size in bytes is the server's unit; blocks are the card's.
	_eq(CardSaveOps.blocks_of(gc, {"size": _smallest_save_size(gc)}),
		gc.blocks_for_size(_smallest_save_size(gc)),
		"ops/a size is converted to the card's own blocks")
	_eq(CardSaveOps.blocks_of(null, {"size": 999999}), 1,
		"ops/with no format a row still costs something rather than nothing")

	# present_slots reads the card image itself, so a blank card holds nothing.
	var blank := gc.blank_image()
	_eq(CardSaveOps.present_slots(gc, blank).size(), 0,
		"ops/a blank card has no slots present")
	_eq(CardSaveOps.present_slots(null, blank).size(), 0,
		"ops/with no format nothing is reported present")

	# The three answers restore_blocker gives, in the order it gives them.
	var row := {"slot": "GAFE01", "size": _smallest_save_size(gc)}
	_eq(CardSaveOps.restore_blocker(gc, row, {}, 59), "",
		"ops/a save that fits an empty card is not blocked")
	_eq(CardSaveOps.restore_blocker(gc, row, {"GAFE01": true}, 59), "already on this card",
		"ops/a save already on the card is refused by name")
	var tight := CardSaveOps.restore_blocker(gc, row, {}, 0)
	_ok(tight.contains("free"), "ops/a card with no room says how much it needs", tight)
	_ok(tight.contains(gc.unit_noun()),
		"ops/and says it in the card family's own word", tight)
	# Presence is checked BEFORE size: a save already there needs no room, and
	# "needs 1 block, 0 free" would be a confusing thing to say about it.
	_eq(CardSaveOps.restore_blocker(gc, row, {"GAFE01": true}, 0), "already on this card",
		"ops/presence is reported ahead of a size refusal")

	# A cartridge .srm on RomM is not one note: its byte size says nothing about
	# pages, so the row costs nothing up front and is sized once it is lifted.
	var pak := CardFormats.for_family("controller_pak")
	var srm_row := {"slot": "autosave", "size": 0x48800, "file_name": "Wonder Project J2.srm"}
	_ok(not CardSaveOps.holds_one_save(pak, srm_row), "ops/a cartridge save is a file of saves, not one")
	_eq(CardSaveOps.blocks_of(pak, srm_row), 0, "ops/which costs nothing until its notes are known")
	_eq(CardSaveOps.restore_blocker(pak, srm_row, {}, 0), "",
		"ops/and is not refused for space before it has been read")
	_ok(CardSaveOps.holds_one_save(gc, {"file_name": "GAFE01.gci"}),
		"ops/a family's own save extension is one save")


## ── registry/ (additions) ──────────────────────────────────────
##
## _test_registry above already pins the pairwise invariants. These three are
## what it does not reach.
func _test_format_registry() -> void:
	if not _wanted("registry"):
		return

	# The pairwise checks above compare the two families we ship. This one holds
	# for a third, which is when a clash would actually happen and when nobody
	# would think to add a case.
	var ids: Array = []
	for fmt: CardFormat in CardFormats.all():
		ids.append(fmt.id())
	_eq(ids.size(), _unique(ids).size(), "registry/every family id is distinct")

	# The id must map to the right CONCRETE adapter, not merely to something that
	# answers the id. Nothing else asserts the wiring between a family string and
	# the class that implements it, so a _build() that registered one format under
	# the other's key would satisfy every case above.
	_ok(CardFormats.for_family("playstation") is PS1CardFormat,
		"registry/the playstation family is a PS1CardFormat")
	_ok(CardFormats.for_family("gamecube") is GCCardFormat,
		"registry/the gamecube family is a GCCardFormat")
	_ok(CardFormats.for_family("sega_cd_memory") is SegaCdMemoryFormat,
		"registry/the sega_cd_memory family is a SegaCdMemoryFormat")
	_ok(CardFormats.for_family("sega_cd_ram_cart") is SegaCdCartFormat,
		"registry/the sega_cd_ram_cart family is a SegaCdCartFormat")
	# Both Sega CD families are one layout, so only the extension tells a unit's
	# memory from a cartridge when all there is to go on is a filename.
	_eq(CardFormats.for_path("/x/y/Backup RAM.crm").id(), "sega_cd_ram_cart",
		"registry/a .crm is the cartridge, not the unit's .brm")
	_ok(CardFormats.for_family("sega_saturn_memory") is SaturnMemoryFormat,
		"registry/the sega_saturn_memory family is a SaturnMemoryFormat")
	_ok(CardFormats.for_family("sega_saturn_ram_cart") is SaturnCartFormat,
		"registry/the sega_saturn_ram_cart family is a SaturnCartFormat")
	_ok(CardFormats.for_family("xbox_mu") is XboxMuCardFormat,
		"registry/the xbox_mu family is an XboxMuCardFormat")
	_eq(CardFormats.for_path("/x/y/mednafen_saturn_libretro_shared.bcr").id(), "sega_saturn_ram_cart",
		"registry/a .bcr is the Saturn's cartridge, not its System Memory")
	_ok(CardFormats.for_family("3do_nvram") is ThreeDoMemoryFormat,
		"registry/the 3do_nvram family is a ThreeDoMemoryFormat")
	_eq(CardFormats.for_path("/x/y/3DO.nvram").id(), "3do_nvram",
		"registry/an older Opera's 3DO.nvram is a 3DO's NVRAM")

	# for_path lowercases before matching, so a card named by a tool that shouts
	# still resolves. Nothing else covers the fold.
	_eq(CardFormats.for_path("/x/y/CARD.RAW").id(), "gamecube",
		"registry/the extension match is case-insensitive")

	# BsxPackFormat is deliberately absent, and this is that decision written
	# where a change would trip it. Membership would make SramPaths.card_save_path
	# file a pack under save/memcards/, but snes9x reads its broadcast packets out
	# of the loaded ROM's own folder — so a pack filed there boots perfectly and
	# receives nothing. bsx_pack_format.gd says so in its own header.
	_ok(CardFormats.for_family("bsx") == null,
		"registry/the Satellaview pack is deliberately NOT a registered family")


## ── contract/ ─────────────────────────────────────────────────────────────────
##
## The two adapters are thin forwards, so what is worth pinning is where they
## deliberately DIFFER -- the places a caller would get wrong by assuming both
## machines behave like the one it was written against.
## Where a game keeps its saves when it keeps none of its own, and the N64 half
## of that, which is decided game by game from the core's ROM database.
func _test_save_device() -> void:
	# Rayman 2 (U) is SaveType=None, Mempak=Yes; Majora's Mask (U) saves to Flash
	# RAM and is not known to use a pak.
	var rayman := _n64_header(0xF3C5BF9B, 0x160F33E2)
	var majora := _n64_header(0x5354631C, 0x03A2DEF0)
	_eq(N64SaveDb.header_crc_key(rayman), "F3C5BF9B-160F33E2",
		"save_device/n64/a .z64 header reads its CRC pair")
	_eq(N64SaveDb.header_crc_key(_n64_reorder(rayman, [1, 0, 3, 2])), "F3C5BF9B-160F33E2",
		"save_device/n64/so does the same header byte-swapped (.v64)")
	_eq(N64SaveDb.header_crc_key(_n64_reorder(rayman, [3, 2, 1, 0])), "F3C5BF9B-160F33E2",
		"save_device/n64/and word-reversed (.n64)")
	_eq(N64SaveDb.header_crc_key(PS1Card.blank_image()), "",
		"save_device/n64/bytes that are no N64 header read as nothing")

	_ok(N64SaveDb.pak_only_md5("03AA4D09FDE77EED9B95BE68E603D233"),
		"save_device/n64/Rayman 2 saves to a pak alone")
	_ok(N64SaveDb.uses_pak_md5("3a67d9986f54eb282924fca4cd5f6dff")
		and not N64SaveDb.pak_only_md5("3a67d9986f54eb282924fca4cd5f6dff"),
		"save_device/n64/Mario Kart 64 uses a pak beside its cartridge save")
	_ok(N64SaveDb.uses_pak_md5("753437d0d8ada1d12f3f9cf0f0a5171f"),
		"save_device/n64/F-Zero X, which the core's database misses, is added")
	_ok(not N64SaveDb.uses_pak_md5("2a0a8acb61538235bc1094d297fb6556"),
		"save_device/n64/Majora's Mask is not known to use one")

	var dir := "user://__save_device_selftest"
	DirAccess.make_dir_recursive_absolute(dir)
	var rayman_path := dir + "/rayman.v64"
	var majora_path := dir + "/majora.z64"
	_write_bytes(rayman_path, _n64_reorder(rayman, [1, 0, 3, 2]))
	_write_bytes(majora_path, majora)

	var pak := SaveDevice.format_for("n64", rayman_path)
	_eq(pak.id() if pak != null else "", "controller_pak",
		"save_device/a pak-only N64 cartridge points at the Controller Pak")
	_ok(SaveDevice.format_for("n64", majora_path) == null,
		"save_device/one with a save of its own keeps it")
	_ok(SaveDevice.format_for("n64", dir + "/absent.z64") == null,
		"save_device/as does a ROM that cannot be read")
	for pair: Array in [["psx", "playstation"], ["ps2", "playstation2"],
			["gc", "gamecube"], ["dreamcast", "vmu"]]:
		var fmt := SaveDevice.format_for(str(pair[0]), "")
		_eq(fmt.id() if fmt != null else "", pair[1], "save_device/a %s disc saves to its %s" % pair)
	var scd := SaveDevice.format_for("segacd", "")
	_eq(scd.id() if scd != null else "", "sega_cd_memory",
		"save_device/a Sega CD disc saves to the unit's backup memory")
	_ok(SaveDevice.note_for("segacd", "", "Sonic CD").contains("console's Saves tab"),
		"save_device/and its note points at the console's Saves tab, not a device to fit")
	var saturn := SaveDevice.format_for("saturn", "")
	_eq(saturn.id() if saturn != null else "", "sega_saturn_memory",
		"save_device/a Saturn disc saves to the console's System Memory")
	_ok(SaveDevice.note_for("saturn", "", "NiGHTS").contains("console's Saves tab"),
		"save_device/and its note points at the console's Saves tab too")
	var three_do := SaveDevice.format_for("3do", "")
	_eq(three_do.id() if three_do != null else "", "3do_nvram",
		"save_device/a 3DO disc saves to the console's NVRAM")
	_ok(SaveDevice.note_for("3do", "", "Gex").contains("console's Saves tab"),
		"save_device/and its note points at the console's Saves tab")
	_ok(SaveDevice.format_for("wii", "") == null,
		"save_device/a Wii game saves to the console, though a Wii takes GameCube cards")
	_ok(SaveDevice.format_for("snes", "") == null,
		"save_device/a cartridge with a battery of its own keeps its save")

	var vmu_note := SaveDevice.note_for("dreamcast", "", "Crazy Taxi 2 (USA)")
	_ok(vmu_note.begins_with("Crazy Taxi 2 (USA) saves to a Visual Memory Unit, not the disc."),
		"save_device/the note names the game, the device and the disc", vmu_note)
	_ok(vmu_note.contains("in a controller"), "save_device/and puts a VMU in a controller", vmu_note)
	_ok(SaveDevice.note_for("psx", "", "").contains("in the console"),
		"save_device/and a memory card in the console")
	_ok(SaveDevice.note_for("n64", rayman_path, "Rayman 2").contains(
		"Controller Pak, not the cartridge"), "save_device/an N64 game's note says cartridge")
	_eq(SaveDevice.note_for("snes", "", "Zelda"), "",
		"save_device/a game with a save of its own has no note")

	DirAccess.remove_absolute(rayman_path)
	DirAccess.remove_absolute(majora_path)
	DirAccess.remove_absolute(dir)

	var n64 := CardFormats.for_family("controller_pak")
	var note_row := {"file_name": "MARIO KART.note", "rom_id": 2}
	var rayman_row := {"file_name": "Rayman 2.srm", "rom_id": 3,
		"rom_md5": "03aa4d09fde77eed9b95be68e603d233"}
	var majora_row := {"file_name": "Majora.srm", "rom_id": 1,
		"rom_md5": "2a0a8acb61538235bc1094d297fb6556"}
	_eq(n64.restore_group(note_row), CardFormat.RESTORE_ONE_SAVE,
		"save_device/restore/a note is one pak save")
	_eq(n64.restore_group(rayman_row), CardFormat.RESTORE_MAY_HOLD,
		"save_device/restore/a pak game's .srm may hold notes")
	_eq(n64.restore_group(majora_row), CardFormat.RESTORE_UNLIKELY,
		"save_device/restore/one from a game not known to use a pak is unlikely to")
	_eq(n64.restore_group({"file_name": "Unknown.srm", "rom_id": 4, "rom_md5": ""}),
		CardFormat.RESTORE_UNLIKELY, "save_device/restore/as is one RomM has not hashed")
	_eq(CardFormats.for_family("playstation").restore_group({"file_name": "BASCUS.mcs"}),
		CardFormat.RESTORE_ONE_SAVE, "save_device/restore/other families list their saves as before")

	var rows := [majora_row, rayman_row, note_row]
	var idle := CardSaveOps.arrange_restore_rows(n64, rows, 0)
	_eq(_rom_ids(idle["shown"]), [2, 3], "save_device/restore/notes lead, then files that may hold them")
	_eq(_rom_ids(idle["hidden"]), [1], "save_device/restore/and the unlikely wait behind show-all")
	var playing := CardSaveOps.arrange_restore_rows(n64, rows, 1)
	_eq(_rom_ids(playing["shown"]), [1, 2, 3],
		"save_device/restore/the game being played comes first, even an unlikely one")
	_eq((playing["hidden"] as Array).size(), 0, "save_device/restore/leaving nothing hidden")
	_eq(n64.container_row_label(rayman_row), "may hold Controller Pak saves",
		"save_device/restore/a pak game's .srm row says what it may hold")
	_eq(n64.container_row_label(majora_row), "game not known to use a Controller Pak",
		"save_device/restore/and an unlikely one does not claim to")
	_eq(CardSaveOps.show_all_label(n64, 3), "Show all Nintendo 64 save files (3 more)",
		"save_device/restore/show-all counts what it reveals")


## A .z64 header carrying this CRC pair, and nothing else.
func _n64_header(crc1: int, crc2: int) -> PackedByteArray:
	var h := PackedByteArray()
	h.resize(0x40)
	for i in 4:
		h[i] = N64SaveDb.MAGIC_Z64[i]
		h[0x10 + i] = (crc1 >> (24 - 8 * i)) & 0xFF
		h[0x14 + i] = (crc2 >> (24 - 8 * i)) & 0xFF
	return h


## A .z64 image in another byte order: byte i of each word is the .z64 word's
## byte order[i].
func _n64_reorder(z64: PackedByteArray, order: Array) -> PackedByteArray:
	var out := z64.duplicate()
	for w in range(0, z64.size() - 3, 4):
		for i in 4:
			out[w + i] = z64[w + int(order[i])]
	return out


func _write_bytes(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _rom_ids(rows: Array) -> Array:
	var out := []
	for r: Dictionary in rows:
		out.append(int(r["rom_id"]))
	return out


# --- scd/ ---------------------------------------------------------------------

## The Sega CD's backup RAM, against images buram wrote for the same operations
## (buram -c, then -n RAWSAVE -p ECCSAVE -n THIRD, then -d ECCSAVE; and a 16 KB
## image with -p ECCSAVE). A digest match covers the format block, the
## directory's error correction, the protected data and the counters at once, and
## no image has to be committed.
func _test_sega_cd() -> void:
	var blank := SegaCdBram.blank_image(SegaCdBram.INTERNAL_SIZE)
	_eq(_sha256(blank), "92e9da5c5773baa515ca0f87742eaa8ba8f89167e2d83da4e06fde8dbedf5652",
		"scd/a blank 8 KB image matches buram's format byte for byte")
	_ok(SegaCdBram.is_card_image(blank), "scd/and parses")
	_eq(SegaCdBram.free_blocks(blank), 125, "scd/with 125 blocks free")

	var raw := _scd_pattern(100, 7, 3, SegaCdBram.RAW_BLOCK_DATA)
	var ecc := _scd_pattern(40, 13, 5, SegaCdBram.PROTECTED_BLOCK_DATA)
	var third := PackedByteArray()
	for i in 64:
		third.append(255 - i)
	var img := SegaCdBram.write_file(blank, "RAWSAVE____".to_ascii_buffer(), SegaCdBram.MODE_RAW, raw)
	img = SegaCdBram.write_file(img, "ECCSAVE____".to_ascii_buffer(), SegaCdBram.MODE_PROTECTED, ecc)
	img = SegaCdBram.write_file(img, "THIRD______".to_ascii_buffer(), SegaCdBram.MODE_RAW, third)
	_eq(_sha256(img), "c584ba4e9d8f3a65e0dafd002bd89fecee9ecebea30c5db78551319977977630",
		"scd/three saves, one protected, match buram byte for byte")
	var files := SegaCdBram.list_files(img)
	_eq(_scd_listing(files), "RAWSAVE____ 0 1 2|ECCSAVE____ 255 3 2|THIRD______ 0 5 1",
		"scd/listed in directory order with their modes and places")
	_eq(SegaCdBram.free_blocks(img), 119, "scd/leaving 119 free")
	_ok(SegaCdBram.read_file(img, 1) == ecc, "scd/a protected save reads back through its correction")
	_ok(SegaCdBram.read_file(img, 0) == raw, "scd/and a raw one straight off its blocks")

	var deleted := SegaCdBram.delete_file(img, 1)
	_eq(_sha256(deleted), "96e311aa4694a9e464138430519de5cf1d0279fc122da188ad354755e6b8e6ae",
		"scd/deleting the middle save compacts exactly as buram does")
	_eq(_scd_listing(SegaCdBram.list_files(deleted)), "RAWSAVE____ 0 1 2|THIRD______ 0 3 1",
		"scd/the later save moves down")
	_ok(SegaCdBram.read_file(deleted, 1) == third, "scd/with its data")
	_eq(SegaCdBram.free_blocks(deleted), 121, "scd/and the space comes back")

	var cart := SegaCdBram.write_file(SegaCdBram.blank_image(SegaCdBram.CART_SIZE),
		"ECCSAVE____".to_ascii_buffer(), SegaCdBram.MODE_PROTECTED, ecc)
	_eq(_sha256(cart), "ed8f1869ed1a14426ccdbe13f1ca00b032da6bfcdc6c1d52ca2645d121404cc5",
		"scd/a 128 Kbit cartridge matches too")
	_eq(SegaCdBram.free_blocks(cart), 251, "scd/with 251 blocks free")

	# Through the card formats: lift a save off the unit and put it on a cartridge.
	var memory := CardFormats.for_family("sega_cd_memory")
	var cart_fmt := CardFormats.for_family("sega_cd_ram_cart")
	var lifted := memory.extract_save(img, 1)
	_ok(SegaCdBram.is_save(lifted), "scd/a lifted save is a .scds")
	_eq(cart_fmt.save_name(lifted), "ECCSAVE____", "scd/carrying its name")
	_eq(_sha256(cart_fmt.insert_save(cart_fmt.blank_image(), lifted)),
		"ed8f1869ed1a14426ccdbe13f1ca00b032da6bfcdc6c1d52ca2645d121404cc5",
		"scd/and put on a blank cartridge it gives buram's image")
	_ok(cart_fmt.insert_save(cart, lifted).is_empty(), "scd/the same name twice is refused")
	_eq(memory.saves_in_download(img).size(), 3, "scd/a whole uploaded image yields every save")

	# The error correction does its job.
	var one_bad := img.duplicate()
	one_bad[img.size() - 0x80 + 5] ^= 0x10
	_eq(_scd_listing(SegaCdBram.list_files(one_bad)), _scd_listing(files),
		"scd/a flipped bit in the directory is corrected")
	var data_bad := img.duplicate()
	data_bad[3 * SegaCdBram.BLOCK_SIZE + 9] ^= 0x04
	_ok(SegaCdBram.read_file(data_bad, 1) == ecc, "scd/and one in a protected data block")
	var ruined := img.duplicate()
	for i in SegaCdBram.BLOCK_SIZE:
		ruined[3 * SegaCdBram.BLOCK_SIZE + i] ^= 0xA5
	_ok(SegaCdBram.read_file(ruined, 1).is_empty(), "scd/a block past correcting reads nothing")

	var counts := img.duplicate()
	counts[img.size() - SegaCdBram.BLOCK_SIZE + 0x18] = 0x7F
	_eq(SegaCdBram.file_count(counts), 3, "scd/a count survives one bad copy of four")
	counts[img.size() - SegaCdBram.BLOCK_SIZE + 0x1A] = 0x7F
	_ok(not SegaCdBram.is_card_image(counts), "scd/but not two")
	var tail := blank.duplicate()
	tail[tail.size() - 1] = 0
	_ok(not SegaCdBram.is_card_image(tail), "scd/an image whose format block is off is not one")
	var too_big := PackedByteArray()
	too_big.resize(126 * SegaCdBram.RAW_BLOCK_DATA)
	_ok(SegaCdBram.write_file(blank, "TOOBIG_____".to_ascii_buffer(), SegaCdBram.MODE_RAW,
		too_big).is_empty(), "scd/a save larger than the free space is refused")
	_ok(not SegaCdBram.is_save(PackedByteArray([1, 2, 3])), "scd/bytes that are no .scds are not a save")


## The Saturn's backup RAM, laid out as Yabause's HLE BIOS lays it out. A blank
## cartridge is pinned by the digest of one Beetle Saturn formatted itself, the
## one image here that did not come from SaturnBram; what the real BIOS makes of
## the rest is DevTools/cores/saturn_bram_probe's to show.
func _test_saturn() -> void:
	var blank := SaturnBram.blank_image(SaturnBram.INTERNAL_SIZE)
	_ok(SaturnBram.is_card_image(blank), "saturn/a blank System Memory parses")
	_eq(SaturnBram.free_blocks(blank), 510, "saturn/with 510 of its 512 blocks free")
	var blank_cart := SaturnBram.blank_image(SaturnBram.CART_SIZE)
	_eq(_sha256(blank_cart), "4f8250fcab72ad2941f2e3d7410f90d1d1be55b6f3dead9dfced86f2c1063037",
		"saturn/a blank cartridge matches the one Beetle Saturn formats, byte for byte")
	_eq(SaturnBram.free_blocks(blank_cart), 1022, "saturn/with 1022 blocks free")
	_ok(SaturnBram.blank_image(0x10000).is_empty(), "saturn/a size no Saturn memory has is refused")

	# One block, and one long enough that its block list runs off its first block
	# into the next: a 64-byte first block has room for 15 entries.
	var small := _scd_pattern(20, 3, 1, 1)
	var big := _scd_pattern(1500, 7, 5, 1)
	var img := SaturnBram.write_file(blank, "SMALLSAVE01".to_ascii_buffer(), 1,
		"Small".to_ascii_buffer(), 0x12345678, small)
	img = SaturnBram.write_file(img, "BIGSAVE__01".to_ascii_buffer(), 0,
		"Big one".to_ascii_buffer(), 42, big)
	var files := SaturnBram.list_files(img)
	_eq(_saturn_listing(files), "SMALLSAVE01 Small 1 2 20 1|BIGSAVE__01 Big one 0 3 1500 27",
		"saturn/listed in block order with comment, language, place, size and blocks")
	_eq(int(files[0]["date"]) if not files.is_empty() else 0, 0x12345678, "saturn/keeping the date")
	_eq(SaturnBram.free_blocks(img), 482, "saturn/leaving 482 free")
	_ok(SaturnBram.read_file(img, 2) == small, "saturn/a one-block save reads back")
	_ok(SaturnBram.read_file(img, 3) == big, "saturn/and one whose block list crosses a block")

	var deleted := SaturnBram.delete_file(img, 2)
	_eq(_saturn_listing(SaturnBram.list_files(deleted)), "BIGSAVE__01 Big one 0 3 1500 27",
		"saturn/deleting a save leaves the other where it was")
	_ok(SaturnBram.read_file(deleted, 3) == big, "saturn/with its data")
	_eq(SaturnBram.free_blocks(deleted), 483, "saturn/and the block comes back")
	var reused := SaturnBram.write_file(deleted, "AGAIN____01".to_ascii_buffer(), 0,
		PackedByteArray(), 0, small)
	_eq(SaturnBram.index_of(reused, "AGAIN____01"), 2, "saturn/a new save takes the lowest free block")
	_ok(SaturnBram.write_file(img, "SMALLSAVE01".to_ascii_buffer(), 0, PackedByteArray(), 0,
		small).is_empty(), "saturn/the same name twice is refused")
	var too_big := PackedByteArray()
	too_big.resize(483 * 58)
	_ok(SaturnBram.write_file(img, "TOOBIG___01".to_ascii_buffer(), 0, PackedByteArray(), 0,
		too_big).is_empty(), "saturn/a save larger than the free space is refused")

	var table := 3 * SaturnBram.INTERNAL_BLOCK + SaturnBram.OFF_TABLE
	var looped := img.duplicate()
	looped[table] = 0
	looped[table + 1] = 3
	_eq(_saturn_listing(SaturnBram.list_files(looped)), "SMALLSAVE01 Small 1 2 20 1",
		"saturn/a save whose block list names itself is not listed")
	var reserved := img.duplicate()
	reserved[table] = 0
	reserved[table + 1] = 1
	_eq(SaturnBram.list_files(reserved).size(), 1, "saturn/nor one whose list names a reserved block")

	var memory := CardFormats.for_family("sega_saturn_memory")
	var cart_fmt := CardFormats.for_family("sega_saturn_ram_cart")
	var lifted := memory.extract_save(img, 3)
	_ok(SaturnBram.is_save(lifted), "saturn/a lifted save is a .ssav")
	_eq(cart_fmt.save_name(lifted), "BIGSAVE__01", "saturn/carrying its name")
	var on_cart := cart_fmt.insert_save(cart_fmt.blank_image(), lifted)
	_ok(SaturnBram.read_file(on_cart, 2) == big, "saturn/put on a cartridge it reads back")
	var saves := cart_fmt.list_saves(on_cart, false)
	_ok(saves.size() == 1 and int(saves[0]["blocks"]) == 4 and str(saves[0]["title"]) == "Big one",
		"saturn/in the cartridge's larger blocks, titled by its comment")
	_eq(memory.saves_in_download(img).size(), 2, "saturn/a whole uploaded image yields every save")
	var merged := SaturnBram.merge(blank_cart, img)
	_eq(SaturnBram.list_files(merged).size(), 2, "saturn/merging one image into another brings every save")
	_ok(SaturnBram.merge(merged, img) == merged, "saturn/and merging it again brings none twice")
	_ok(not SaturnBram.is_save(PackedByteArray([1, 2, 3])), "saturn/bytes that are no .ssav are not a save")


## Measured with DevTools/cores/three_do_nvram_probe (Opera 1.0.0 5a09dc4, FZ-10 BIOS,
## Gex): the blank is the one Opera formats, Gex's own file laid into it is the
## image the 3DO's OS wrote byte for byte, and the OS's NVRAM check at boot
## repairs a bent link and leaves these layouts alone.
func _test_three_do() -> void:
	var blank := ThreeDoNvram.blank_image()
	_ok(ThreeDoNvram.is_card_image(blank), "3do/a blank NVRAM parses")
	_eq(_sha256(blank), "c7be917c33adf64c212f8e19c2b3f9bb1d085052ccb8883e0c70a39988da004e",
		"3do/and is the one Opera formats, byte for byte")
	_eq(_3do_blocks(blank), "152:free/32616", "3do/one free block after the label and anchor")
	_eq(ThreeDoNvram.free_bytes(blank), 32552, "3do/the OS's free figure leaves a file header out")
	var zeros := PackedByteArray()
	zeros.resize(ThreeDoNvram.IMAGE_SIZE)
	_ok(not ThreeDoNvram.is_card_image(zeros), "3do/unformatted memory is not an image")

	var a := _scd_pattern(300, 3, 1, 1)
	var b := _scd_pattern(1000, 7, 5, 1)
	var c := _scd_pattern(50, 11, 2, 1)
	var img := ThreeDoNvram.write_file(blank, "SAVE.A", 0x41414141, 7, 290, a)
	_eq(_3do_blocks(img), "152:file/364 516:free/32252",
		"3do/a file takes header and data from the first free block, which is split")
	_eq(ThreeDoNvram._text(img, 516 + ThreeDoNvram.OFF_NAME, ThreeDoNvram.NAME_LEN), "SAVE.A",
		"3do/the split-off block keeps the rest of the entry, as the OS leaves it")
	img = ThreeDoNvram.write_file(img, "save.b", ThreeDoNvram.BLANK_TYPE, 0, 1000, b)
	img = ThreeDoNvram.write_file(img, "SAVE.C", ThreeDoNvram.BLANK_TYPE, 0, 50, c)
	_eq(_3do_listing(img), "SAVE.A 41414141 7 290 300 152|save.b 20202020 0 1000 1000 516|SAVE.C 20202020 0 50 50 1580",
		"3do/listed in address order with type, id, end of file, size and place")
	_eq(ThreeDoNvram.free_bytes(img), 31010, "3do/leaving 31010 free")
	_ok(ThreeDoNvram.read_file(img, 516) == b, "3do/a file reads back")
	_eq(ThreeDoNvram.index_of(img, "SAVE.B"), 516, "3do/names are found without case, as the OS finds them")
	_ok(ThreeDoNvram.write_file(img, "SAVE.B", 0, 0, 1, c).is_empty(),
		"3do/so the same name in other case is refused")
	_ok(ThreeDoNvram.write_file(blank, "x".repeat(32), 0, 0, 1, c).is_empty()
		and not ThreeDoNvram.write_file(blank, "x".repeat(31), 0, 0, 1, c).is_empty(),
		"3do/a name must leave room for its terminator")

	var holed := ThreeDoNvram.delete_file(img, 516)
	_eq(_3do_blocks(holed), "152:file/364 516:free/1064 1580:file/114 1694:free/31074",
		"3do/deleting a file between two leaves a hole")
	_ok(ThreeDoNvram.read_file(holed, 1580) == c, "3do/and the file after it where it was")
	var refilled := ThreeDoNvram.write_file(holed, "SAVE.D", 0, 0, 900, _scd_pattern(900, 5, 9, 1))
	_eq(_3do_blocks(refilled), "152:file/364 516:file/964 1480:free/100 1580:file/114 1694:free/31074",
		"3do/a new file takes the first hole that holds it")
	var past := ThreeDoNvram.write_file(holed, "SAVE.E", 0, 0, 1100, _scd_pattern(1100, 5, 9, 1))
	_eq(ThreeDoNvram.index_of(past, "SAVE.E"), 1694, "3do/and one too big for the hole goes past it")
	var merged := ThreeDoNvram.delete_file(holed, 1580)
	_eq(_3do_blocks(merged), "152:file/364 516:free/32252",
		"3do/a delete joins the free blocks either side")
	_eq(_3do_blocks(ThreeDoNvram.delete_file(merged, 152)), "152:free/32616",
		"3do/and the last one gives everything back")

	var whole := ThreeDoNvram.write_file(blank, "WHOLE", 0, 0, 1, _scd_pattern(32457, 1, 0, 1))
	_eq(_3do_blocks(whole), "152:file/32616",
		"3do/a file leaving less than a header and 32 bytes takes the whole block")
	_eq(ThreeDoNvram.free_bytes(whole), 0, "3do/so nothing is free")
	var split := ThreeDoNvram.write_file(blank, "SPLIT", 0, 0, 1, _scd_pattern(32456, 1, 0, 1))
	_eq(_3do_blocks(split), "152:file/32520 32672:free/96", "3do/one byte less and it splits")
	_ok(ThreeDoNvram.write_file(blank, "TOOBIG", 0, 0, 1, _scd_pattern(32553, 1, 0, 1)).is_empty(),
		"3do/a file larger than the free space is refused")

	var bent := img.duplicate()
	ThreeDoNvram._put_u32(bent, 152 + ThreeDoNvram.OFF_FLINK, 520)
	_ok(ThreeDoNvram.blocks(bent).is_empty() and ThreeDoNvram.list_files(bent).is_empty(),
		"3do/a list with a bent forward link reads as broken")
	_ok(ThreeDoNvram.write_file(bent, "NEW", 0, 0, 1, c).is_empty()
		and ThreeDoNvram.delete_file(bent, 516).is_empty(), "3do/and is neither written nor deleted from")
	var backwards := img.duplicate()
	ThreeDoNvram._put_u32(backwards, 1580 + ThreeDoNvram.OFF_BLINK, 152)
	_ok(ThreeDoNvram.blocks(backwards).is_empty(), "3do/as is one whose back link is wrong")

	var fmt := CardFormats.for_family("3do_nvram")
	var saves := fmt.list_saves(img, false)
	_ok(saves.size() == 3 and str(saves[0]["title"]) == "SAVE.A" and int(saves[0]["blocks"]) == 300,
		"3do/a save is titled by its name and counted in the bytes it occupies")
	var lifted := fmt.extract_save(img, 152)
	_ok(ThreeDoNvram.is_save(lifted), "3do/a lifted save is a .3dosav")
	_eq(fmt.save_name(lifted), "SAVE.A", "3do/carrying its name")
	var put := fmt.insert_save(blank, lifted)
	_eq(_3do_listing(put), "SAVE.A 41414141 7 290 300 152", "3do/put back it keeps type, id and end of file")
	_ok(ThreeDoNvram.read_file(put, 152) == a, "3do/and its bytes")
	_ok(fmt.insert_save(put, lifted).is_empty(), "3do/a save already there is refused")
	_eq(fmt.saves_in_download(img).size(), 3, "3do/a whole uploaded image yields every save")
	var both := ThreeDoNvram.merge(blank, img)
	_eq(ThreeDoNvram.list_files(both).size(), 3, "3do/merging one image into another brings every file")
	_ok(ThreeDoNvram.merge(both, img) == both, "3do/and merging it again brings none twice")
	_ok(not ThreeDoNvram.is_save(PackedByteArray([1, 2, 3])), "3do/bytes that are no .3dosav are not a save")


## Every block as at:kind/count.
func _3do_blocks(data: PackedByteArray) -> String:
	var parts: PackedStringArray = []
	for e: Dictionary in ThreeDoNvram.blocks(data):
		parts.append("%d:%s/%d" % [e["at"], "file" if int(e["fingerprint"]) == ThreeDoNvram.FINGERPRINT_FILE
			else "free", e["count"]])
	return " ".join(parts)


func _3do_listing(data: PackedByteArray) -> String:
	var parts: PackedStringArray = []
	for e: Dictionary in ThreeDoNvram.list_files(data):
		parts.append("%s %08x %d %d %d %d" % [e["name"], e["type"], e["unique"], e["bytes"],
			e["blocks"], e["at"]])
	return "|".join(parts)


func _saturn_listing(files: Array[Dictionary]) -> String:
	var parts: PackedStringArray = []
	for e: Dictionary in files:
		parts.append("%s %s %d %d %d %d"
			% [e["name"], e["comment"], e["language"], e["block"], e["size"], e["blocks"]])
	return "|".join(parts)


func _sha256(bytes: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode()


## The payload buram was given: `count` bytes of (i*mul + add), padded with zeros
## to whole blocks of `per_block`, which is what buram does to a file it adds.
func _scd_pattern(count: int, mul: int, add: int, per_block: int) -> PackedByteArray:
	var out := PackedByteArray()
	for i in count:
		out.append((i * mul + add) & 0xFF)
	while out.size() % per_block != 0:
		out.append(0)
	return out


func _scd_listing(files: Array[Dictionary]) -> String:
	var parts: PackedStringArray = []
	for e: Dictionary in files:
		parts.append("%s %d %d %d" % [e["name"], e["mode"], e["start"], e["size"]])
	return "|".join(parts)


func _test_format_contract() -> void:
	if not _wanted("contract"):
		return

	var ps: CardFormat = CardFormats.for_family("playstation")
	var gc: CardFormat = CardFormats.for_family("gamecube")

	# A PlayStation card is always one 128 KB image of 16 blocks with block 0 the
	# directory, so the argument is ignored. A GameCube card's size is a property
	# of the card, and a 59 and a 251 are both ordinary.
	_eq(ps.total_blocks(PackedByteArray()), PS1Card.BLOCK_COUNT - 1,
		"contract/a PlayStation card is fixed at 15 blocks whatever it is handed")
	_eq(ps.total_blocks(ps.blank_image()), PS1Card.BLOCK_COUNT - 1,
		"contract/including its own blank")
	_eq(gc.total_blocks(gc.blank_image()), GCCard.total_blocks(gc.blank_image()),
		"contract/a GameCube card reads its block count from the image")

	# A save smaller than one block still occupies one.
	_eq(ps.blocks_for_size(0), 1, "contract/a PlayStation save never costs 0 blocks")
	_eq(gc.blocks_for_size(0), 1, "contract/nor does a GameCube save")
	_eq(ps.blocks_for_size(PS1Card.FRAME_SIZE + PS1Card.BLOCK_SIZE * 3), 3,
		"contract/a three-block PlayStation save costs three")

	# Each blank is its own format's card and not the other's. This is the pair
	# that catches a blank_image() wired to the wrong helper.
	_ok(ps.is_card_image(ps.blank_image()), "contract/a blank PlayStation card is one")
	_ok(gc.is_card_image(gc.blank_image()), "contract/a blank GameCube card is one")
	_ok(not ps.is_card_image(gc.blank_image()),
		"contract/a GameCube image is not a PlayStation card")
	_ok(not gc.is_card_image(ps.blank_image()),
		"contract/and not the other way round either")

	# Icon rate is a real per-machine number, not a shared default: the
	# PlayStation cycled at 6 Hz, a GameCube frame lasts four VBlanks (15 Hz).
	_eq(ps.icon_fps(), 6.0, "contract/the PlayStation cycles icons at 6 Hz")
	_eq(gc.icon_fps(), 15.0, "contract/the GameCube's fallback is 15 Hz")

	# An empty card has every block free, and the noun the panel prints.
	_eq(ps.free_blocks(ps.blank_image()), ps.total_blocks(ps.blank_image()),
		"contract/a blank PlayStation card is entirely free")
	_eq(gc.free_blocks(gc.blank_image()), gc.total_blocks(gc.blank_image()),
		"contract/and so is a blank GameCube card")
	_eq(ps.unit_noun(), "block", "contract/both machines count in blocks")
	_eq(gc.unit_noun(), "block", "contract/on the GameCube too")


func _unique(items: Array) -> Array:
	var seen: Array = []
	for it: Variant in items:
		if not seen.has(it):
			seen.append(it)
	return seen


## ── disc/ ───────────────────────────────────────────────────────────────
##
## PS1Disc is what lets a memory card save name its game. A save carries only a
## serial (BASCUS-94163 is FF7) and nothing else maps that to a title: gamelist
## has no serial field and RomM does not index one. The disc does, in its
## SYSTEM.CNF boot line.
##
## Every fixture is built here rather than shipped: a real image is a copyrighted
## disc, and the bytes that matter are a few dozen.
func _test_ps1_disc() -> void:
	if not _wanted("disc"):
		return

	var dir := OS.get_user_data_dir().path_join("__ps1disc_selftest")
	DirAccess.make_dir_recursive_absolute(dir)

	# A real boot line, backslash and all. The image around it is NUL, which is
	# the whole reason _read_serial searches BYTES: a disc is mostly zeros, and
	# reading it as text stops dead at the first NUL a few bytes in. A fixture
	# without that padding would pass against a text scan too, and prove nothing.
	var boot := ("BOOT = cdrom:" + char(92) + "SCUS_941.63;1").to_ascii_buffer()
	var img := PackedByteArray()
	img.resize(4096)
	for k in boot.size():
		img[2048 + k] = boot[k]
	var bin_path: String = dir.path_join("game.bin")
	var f := FileAccess.open(bin_path, FileAccess.WRITE)
	f.store_buffer(img)
	f.close()

	_eq(PS1Disc.serial_of(bin_path), "SCUS-94163",
		"disc/a boot line buried in NULs still yields its serial")

	# A .cue names the track that actually holds the data. Reading the .cue
	# itself would find no boot line at all.
	var cue_path: String = dir.path_join("game.cue")
	var c := FileAccess.open(cue_path, FileAccess.WRITE)
	c.store_string('FILE "game.bin" BINARY' + char(10) + "  TRACK 01 MODE2/2352" + char(10))
	c.close()
	_eq(PS1Disc.data_track(cue_path), bin_path,
		"disc/a cue resolves to the track file it names")
	_eq(PS1Disc.serial_of(cue_path), "SCUS-94163",
		"disc/and the serial is read through it")

	# Anything that is not a cue is the image itself; the path is returned even
	# when nothing is there, since a path that will not open now may open later.
	_eq(PS1Disc.data_track(bin_path), bin_path,
		"disc/a raw image is its own data track")
	_eq(PS1Disc.data_track(dir.path_join("missing.cue")), dir.path_join("missing.cue"),
		"disc/an unreadable cue falls back to itself")

	# No boot line, and no path: both answer "" rather than guessing.
	var blank := PackedByteArray()
	blank.resize(4096)
	var b_path: String = dir.path_join("blank.bin")
	var b := FileAccess.open(b_path, FileAccess.WRITE)
	b.store_buffer(blank)
	b.close()
	_eq(PS1Disc.serial_of(b_path), "", "disc/an image with no boot line has no serial")
	_eq(PS1Disc.serial_of(""), "", "disc/no path, no serial")
	_eq(PS1Disc.serial_of(dir.path_join("nope.bin")), "",
		"disc/a file that is not there has no serial")

	for leaf in ["game.bin", "game.cue", "blank.bin"]:
		DirAccess.remove_absolute(dir.path_join(leaf))
	DirAccess.remove_absolute(dir)


# --- ps2/ ---------------------------------------------------------------------
#
# The PlayStation 2's card is the only real FILESYSTEM here — a superblock, a
# doubly-indirect FAT and 512-byte directory entries two to a cluster — so the
# cases below are mostly about the parts of that a specification gets wrong.
#
# Nothing loads a fixture. The .psu and the .icn are BUILT as the inverse of the
# parsers and read back, which proves the decoders do the right thing rather
# than that they still do what they did.
#
# The four bytes this suite CANNOT judge are magic, version, card_type and
# card_flags: PCSX2 never writes a superblock, so those come from the vendored
# specification and only a console's own BIOS can confirm them. The cases here
# check that blank_image() writes what it meant to, not that what it meant to
# write is what Sony wrote.

func _test_ps2_blank() -> void:
	var img := PS2Card.blank_image()
	_eq(img.size(), 8650752, "ps2/blank/an 8 MB card is 8,650,752 bytes with ECC")
	_ok(PS2Card.is_card_image(img), "ps2/blank/it parses as a card")
	_eq(PS2Card.list_saves(img, false).size(), 0, "ps2/blank/holding nothing")
	# One cluster short of the usable count: the root directory occupies one and
	# a save can never have it, which is why total_blocks excludes it too.
	_eq(PS2Card.free_blocks(img), PS2Card.USABLE_CLUSTERS - 1,
		"ps2/blank/with everything but the root directory free")
	_eq(PS2Card.total_blocks(img), PS2Card.free_blocks(img),
		"ps2/blank/so a fresh card reads as wholly empty")

	# The truncated figure, not the 8135 the superblock allows. Both the console
	# and PCSX2 report this, and a card offering the extra 136 clusters would
	# disagree with every number the player is shown.
	_eq(PS2Card.USABLE_CLUSTERS, 7999, "ps2/blank/free space is the BIOS figure")

	# The derived geometry. PCSX2 computes each of these rather than storing
	# them, so they are arithmetic and can be checked as such.
	_eq(PS2Card.ALLOC_OFFSET, 41, "ps2/blank/the first allocatable cluster is 41")
	_eq(PS2Card.ALLOC_END, 8135, "ps2/blank/8135 allocatable clusters")
	_eq(PS2Card.BACKUP_BLOCK1, 1023, "ps2/blank/backup block 1 is the last")
	_eq(PS2Card.BACKUP_BLOCK2, 1022, "ps2/blank/backup block 2 the one before")

	# The superblock as written, read straight back out of page 0.
	var sb := img.slice(0, PS2Card.PAGE_SIZE)
	_eq(sb.slice(0, 28).get_string_from_ascii(), "Sony PS2 Memory Card Format ",
		"ps2/blank/the magic carries its trailing space")
	_eq(sb[PS2Card.SB_CARD_TYPE], 2, "ps2/blank/card_type says PS2")
	_eq(sb.decode_u16(PS2Card.SB_PAGE_LEN), 512, "ps2/blank/a page is 512 bytes of data")
	_eq(sb.decode_u16(PS2Card.SB_PAGES_PER_CLUS), 2, "ps2/blank/two pages to a cluster")
	_eq(sb.decode_u32(PS2Card.SB_CLUSTERS), 8192, "ps2/blank/8192 clusters on the card")
	_eq(sb.decode_u32(PS2Card.SB_ROOTDIR), 0, "ps2/blank/the root is at relative cluster 0")
	_eq(sb.decode_u32(PS2Card.SB_IFC_LIST), 8,
		"ps2/blank/the one indirect FAT cluster is 8")

	# Everything below was MEASURED off a real PCSX2 card backup rather than
	# taken from the specification, which gets the first of them wrong.
	#
	# card_flags 0x2B is CF_USE_ECC | CF_BAD_BLOCK and two undocumented bits. The
	# spec calls 0x52 the default — a value with CF_USE_ECC CLEAR, on a card
	# whose every page carries ECC.
	_eq(sb[PS2Card.SB_CARD_FLAGS], 0x2B, "ps2/blank/card_flags as a real card writes them")
	_eq(sb.slice(PS2Card.SB_VERSION, PS2Card.SB_VERSION + 12),
		"1.2.0.0".to_ascii_buffer() + PackedByteArray([0, 0, 0, 0, 0]),
		"ps2/blank/the version is 1.2.0.0, NUL-padded to twelve")
	# The two 32-entry lists sit side by side and are filled DIFFERENTLY: an
	# unused indirect-FAT slot is zero, an unused bad-block slot is 0xFFFFFFFF.
	_eq(sb.decode_u32(PS2Card.SB_IFC_LIST + 4), 0,
		"ps2/blank/an unused indirect-FAT slot is zero")
	_eq(sb.decode_u32(PS2Card.SB_BAD_BLOCKS), 0xFFFFFFFF,
		"ps2/blank/but an unused bad-block slot is all ones")
	_eq(sb.decode_u16(0x2E), 0xFF00, "ps2/blank/the unused half at 0x2e")
	_eq(sb.decode_u32(0x48), 0, "ps2/blank/and the padding word at 0x48 is zero")
	var tail_clean := true
	for i in range(0x152, PS2Card.PAGE_SIZE):
		if sb[i] != 0:
			tail_clean = false
			break
	_ok(tail_clean, "ps2/blank/the rest of the superblock page is zeroed, not erased")
	# The four bytes after the twelve of ECC are zero, not 0xFF.
	_eq(img.slice(PS2Card.PAGE_SIZE + 12, PS2Card.PAGE_RAW),
		PackedByteArray([0, 0, 0, 0]), "ps2/blank/a page's spare area ends in nulls")

	# THE ONE CASE THAT SETTLES THE FORMAT.
	#
	# A formatted card's superblock does not change as saves come and go, so a
	# blank card's first raw page — 512 bytes of superblock plus the 16 of ECC
	# over them — must equal the same page of ANY console-formatted card. It
	# does: this digest was taken from a real 44-save PCSX2 card backup and
	# matches what blank_image() produces byte for byte.
	#
	# Which makes this one assertion cover magic, version, card_type,
	# card_flags, every geometry field, both fill conventions AND the ECC
	# algorithm at once. A card image cannot be committed here — 8 MB of someone
	# else's saves — so the digest stands in for it.
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(img.slice(0, PS2Card.PAGE_RAW))
	_eq(ctx.finish().hex_encode(),
		"5cf227261ccb146f8fef2990b57f12cce083e06c02c6eccdb18f546791a0be37",
		"ps2/blank/page 0 matches a console-formatted card byte for byte")

	# The root's ".." is the one entry on the card whose mode differs from every
	# other: it drops MODE_READ and carries 0x2000. A reading of the spec alone
	# gets this wrong, and it is invisible until a console reads the card.
	var root_off := (PS2Card.ALLOC_OFFSET * PS2Card.PAGES_PER_CLUSTER) * PS2Card.PAGE_RAW
	var dot := img.slice(root_off, root_off + PS2Card.ENTRY_SIZE)
	var dotdot_off := root_off + PS2Card.PAGE_RAW
	var dotdot := img.slice(dotdot_off, dotdot_off + PS2Card.ENTRY_SIZE)
	_eq(dot.decode_u32(PS2Card.E_MODE), 0x8427,
		"ps2/blank/the root's dot is an ordinary directory")
	_eq(dot.decode_u32(PS2Card.E_LENGTH), 2, "ps2/blank/holding two slots")
	_eq(dotdot.decode_u32(PS2Card.E_MODE), 0xA426,
		"ps2/blank/the root's dotdot is the odd one")


func _test_ps2_ecc() -> void:
	# The spare area is derived, so a page of known bytes has a known answer and
	# a transposed table or a truncated loop shows up here rather than as a card
	# a console quietly refuses.
	var zeros := PackedByteArray()
	zeros.resize(0x80)
	zeros.fill(0)
	var e0 := PS2Card.calculate_ecc(zeros, 0)
	_eq(e0.size(), 3, "ps2/ecc/three bytes per 128-byte chunk")
	_eq("%02x%02x%02x" % [e0[0], e0[1], e0[2]], "777f7f",
		"ps2/ecc/an all-zero chunk is the identity")

	# An all-0xFF chunk has the SAME code as an all-zero one, because the table
	# maps both 0x00 and 0xFF to zero. That is the algorithm, not a bug, and
	# worth pinning so it is not "fixed" later.
	var ones := PackedByteArray()
	ones.resize(0x80)
	ones.fill(0xFF)
	_ok(PS2Card.calculate_ecc(ones, 0) == e0,
		"ps2/ecc/an erased chunk codes the same as a zeroed one")

	# A known vector rather than "it differs": one 0x01 in an otherwise empty
	# chunk has exactly one answer, so a table read at the wrong offset or a
	# mask applied to the wrong byte cannot pass this.
	var single := PackedByteArray()
	single.resize(0x80)
	single.fill(0)
	single[0] = 0x01
	var e2 := PS2Card.calculate_ecc(single, 0)
	_eq("%02x%02x%02x" % [e2[0], e2[1], e2[2]], "70007f",
		"ps2/ecc/a single set byte has one known code")

	# Flipping ONE bit must change the code, or the ECC is not protecting the
	# page at all — which is what a green "it computed something" would hide.
	var one_bit := zeros.duplicate()
	one_bit[7] = 0x01
	_ok(PS2Card.calculate_ecc(one_bit, 0) != e0, "ps2/ecc/one flipped bit changes it")

	# Every page the formatter writes must carry the code its own data implies.
	var img := PS2Card.blank_image()
	var bad := 0
	for page in [0, PS2Card.IFC_CLUSTER * 2, PS2Card.FIRST_FAT_CLUSTER * 2,
			PS2Card.ALLOC_OFFSET * 2]:
		var off: int = int(page) * PS2Card.PAGE_RAW
		for j in 4:
			var want := PS2Card.calculate_ecc(img, off + j * 0x80)
			for k in 3:
				if img[off + PS2Card.PAGE_SIZE + j * 3 + k] != want[k]:
					bad += 1
	_eq(bad, 0, "ps2/ecc/every written page's spare area matches its data")


func _test_ps2_geometry() -> void:
	# One reader serves an ECC image and a no-ECC one, and the stride is measured
	# rather than assumed — get this wrong and every offset past page 0 is off.
	var ecc := PackedByteArray()
	ecc.resize(PS2Card.CARD_SIZE)
	_eq(PS2Card.spare_size(ecc), 16, "ps2/geometry/a .ps2 has a 16-byte spare area")
	var no_ecc := PackedByteArray()
	no_ecc.resize(PS2Card.CARD_SIZE_NO_ECC)
	_eq(PS2Card.spare_size(no_ecc), 0, "ps2/geometry/a no-ECC image has none")
	_eq(PS2Card.spare_size(PackedByteArray()), -1, "ps2/geometry/an empty file is neither")
	var junk := PackedByteArray()
	junk.resize(1024)
	_eq(PS2Card.spare_size(junk), -1, "ps2/geometry/nor is something far too small")


## A .psu built by hand: the directory header, "." and "..", then one header and
## its padded payload per file. The inverse of PS2Card.parse_psu.
func _ps2_psu(dir_name: String, files: Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.append_array(_ps2_psu_entry(0x8427, files.size() + 2, dir_name))
	out.append_array(_ps2_psu_entry(0x8427, 0, "."))
	out.append_array(_ps2_psu_entry(0x8427, 0, ".."))
	for f: Dictionary in files:
		var body: PackedByteArray = f["data"]
		out.append_array(_ps2_psu_entry(0x8497, body.size(), str(f["name"])))
		out.append_array(body)
		var pad := (1024 - (body.size() % 1024)) % 1024
		if pad > 0:
			var filler := PackedByteArray()
			filler.resize(pad)
			filler.fill(0)
			out.append_array(filler)
	return out


func _ps2_psu_entry(flags: int, size: int, entry_name: String) -> PackedByteArray:
	var e := PackedByteArray()
	e.resize(512)
	e.fill(0)
	e.encode_u32(0x00, flags)
	e.encode_u32(0x04, size)
	var raw := entry_name.to_ascii_buffer()
	for i in raw.size():
		e[0x40 + i] = raw[i]
	return e


func _ps2_body(byte: int, size: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(size)
	b.fill(byte)
	return b


func _test_ps2_roundtrip() -> void:
	var blank := PS2Card.blank_image()
	var psu := _ps2_psu("BASLUS-20488SAVE", [
		{"name": "icon.sys", "data": _ps2_body(0x11, 964)},
		{"name": "game.dat", "data": _ps2_body(0x22, 3000)},
	])
	_ok(PS2Card.is_psu(psu), "ps2/roundtrip/the built container is a psu")
	_ok(not PS2Card.is_psu(PackedByteArray()), "ps2/roundtrip/an empty file is not")

	var card := PS2Card.insert_save(blank, psu)
	_ok(not card.is_empty(), "ps2/roundtrip/it goes onto a blank card")
	_ok(PS2Card.is_card_image(card), "ps2/roundtrip/which still parses afterwards")

	var saves := PS2Card.list_saves(card, false)
	_eq(saves.size(), 1, "ps2/roundtrip/and lists one save")
	if saves.size() != 1:
		return
	_eq(str(saves[0]["name"]), "BASLUS-20488SAVE", "ps2/roundtrip/under its own name")
	# A PS2 save directory is the game's serial behind a two-letter region tag,
	# so the code is found by SHAPE and the tag is not mistaken for part of it.
	_eq(str(saves[0]["serial"]), "SLUS-20488", "ps2/roundtrip/with a serial read by shape")

	# Two files of 964 and 3000 bytes are one and three clusters, and the save's
	# own directory of four slots is two more.
	_eq(int(saves[0]["blocks"]), 6, "ps2/roundtrip/sized as its subtree")

	# The card spends SEVEN, not six: the root directory had room for two slots
	# and had to grow a cluster to hold the new entry. Directory overhead is real
	# and a save's own size is not the whole cost of putting it on a card.
	_eq(PS2Card.free_blocks(blank) - PS2Card.free_blocks(card), 7,
		"ps2/roundtrip/costing its six clusters plus the root's growth")

	var handle := PS2Card.block_of(card, "BASLUS-20488SAVE")
	_ok(handle >= 0, "ps2/roundtrip/and has a handle")
	var back := PS2Card.extract_save(card, handle)
	_ok(not back.is_empty(), "ps2/roundtrip/which extracts")
	_eq(back.size(), psu.size(), "ps2/roundtrip/to the same size it went in")
	_ok(back == psu, "ps2/roundtrip/and byte for byte the same container")

	# A save's digest must be a fact about the SAVE, not about where on the card
	# it happened to sit. Putting another save in first moves this one's
	# clusters; what comes back out must not change.
	var other := PS2Card.insert_save(blank, _ps2_psu("BASLUS-99999OTHER", [
		{"name": "x.dat", "data": _ps2_body(0x33, 700)}]))
	var both := PS2Card.insert_save(other, psu)
	_ok(not both.is_empty(), "ps2/roundtrip/a second save fits too")
	var moved := PS2Card.extract_save(both, PS2Card.block_of(both, "BASLUS-20488SAVE"))
	_ok(moved == psu, "ps2/roundtrip/and the first extracts identically from elsewhere")

	# Refusals.
	_ok(PS2Card.insert_save(card, psu).is_empty(),
		"ps2/roundtrip/the same name twice is refused")
	_ok(PS2Card.insert_save(blank, PackedByteArray()).is_empty(),
		"ps2/roundtrip/so is an empty container")
	_ok(PS2Card.insert_save(blank, _ps2_psu("HUGE", [
		{"name": "big.dat", "data": _ps2_body(0x44, 9000000)}])).is_empty(),
		"ps2/roundtrip/and one that cannot fit")


func _test_ps2_delete() -> void:
	var blank := PS2Card.blank_image()
	var psu := _ps2_psu("BASLUS-20488SAVE", [
		{"name": "game.dat", "data": _ps2_body(0x22, 2048)}])
	var card := PS2Card.insert_save(blank, psu)
	var handle := PS2Card.block_of(card, "BASLUS-20488SAVE")
	var after := PS2Card.delete_save(card, handle)
	_ok(not after.is_empty(), "ps2/delete/a save can be removed")
	_ok(PS2Card.is_card_image(after), "ps2/delete/and the card still parses")
	_eq(PS2Card.list_saves(after, false).size(), 0, "ps2/delete/and stops being listed")

	# Every cluster the save held comes back. The one the root grew by does not,
	# and should not: the root keeps the slot so the next save can reuse it.
	_eq(PS2Card.free_blocks(after), PS2Card.free_blocks(blank) - 1,
		"ps2/delete/with every cluster of the save back")

	# The slot itself stays, with MODE_USED cleared. That is what a deleted entry
	# looks like on a real card, and the root's length still counts it — which is
	# why a directory's length is a capacity and never a file count.
	var root_off := (PS2Card.ALLOC_OFFSET * PS2Card.PAGES_PER_CLUSTER) * PS2Card.PAGE_RAW
	var head := after.slice(root_off, root_off + PS2Card.ENTRY_SIZE)
	_eq(head.decode_u32(PS2Card.E_LENGTH), 3,
		"ps2/delete/the root still has three slots")

	# And the room is genuinely reusable, not merely counted as free.
	var again := PS2Card.insert_save(after, psu)
	_ok(not again.is_empty(), "ps2/delete/the freed room takes a save again")
	_eq(PS2Card.list_saves(again, false).size(), 1, "ps2/delete/which lists")
	var head2 := again.slice(root_off, root_off + PS2Card.ENTRY_SIZE)
	_eq(head2.decode_u32(PS2Card.E_LENGTH), 3,
		"ps2/delete/reusing the dead slot rather than growing the root")

	_ok(PS2Card.delete_save(card, 99).is_empty(), "ps2/delete/an absent slot is refused")
	_ok(PS2Card.delete_save(card, 0).is_empty(),
		"ps2/delete/and so is the root's own dot entry")


func _test_ps2_reject() -> void:
	# Cross-family, both ways. A save is just bytes with a name, and splicing a
	# foreign one into a card corrupts the card.
	var ps2 := PS2Card.blank_image()
	var ps1 := PS1Card.blank_image()
	var gc := GCCard.blank_image()
	_ok(not PS2Card.is_card_image(ps1), "ps2/reject/a PlayStation card is not a PS2 card")
	_ok(not PS2Card.is_card_image(gc), "ps2/reject/nor is a GameCube one")
	_ok(not PS1Card.is_card_image(ps2), "ps2/reject/and a PS2 card is not a PlayStation one")
	_ok(not GCCard.is_card_image(ps2), "ps2/reject/nor a GameCube one")

	var psu := _ps2_psu("BASLUS-20488SAVE", [
		{"name": "game.dat", "data": _ps2_body(0x22, 1024)}])
	_ok(not PS1Card.is_mcs(psu), "ps2/reject/a psu is not an mcs")
	_ok(not PS2Card.is_psu(ps1), "ps2/reject/and a card image is not a psu")

	# A card whose magic is right but whose type is not must still be refused.
	var wrong := ps2.duplicate()
	wrong[PS2Card.SB_CARD_TYPE] = 1
	_ok(not PS2Card.is_card_image(wrong), "ps2/reject/a card_type that is not 2")
	var no_magic := ps2.duplicate()
	no_magic[0] = 0x58
	_ok(not PS2Card.is_card_image(no_magic), "ps2/reject/and a broken magic")


func _test_ps2_fat() -> void:
	# The FAT is doubly indirect and its entries sit 256 to a cluster, so a save
	# long enough to cross that boundary walks a different FAT cluster than the
	# one it began in. PCSX2's own code indexes straight through the boundary by
	# exploiting contiguity, which is exactly what a literal transliteration gets
	# wrong — so a save past entry 255 is the case that catches it.
	var blank := PS2Card.blank_image()
	var big := _ps2_psu("BASLUS-30000BIG", [
		{"name": "big.dat", "data": _ps2_body(0x55, 300 * 1024)}])
	var card := PS2Card.insert_save(blank, big)
	_ok(not card.is_empty(), "ps2/fat/a 300-cluster save fits")
	# 300 clusters of payload, two for its own directory, one for the root's.
	_eq(PS2Card.free_blocks(blank) - PS2Card.free_blocks(card), 303,
		"ps2/fat/and costs its 300 clusters plus both directories")
	var back := PS2Card.extract_save(card, PS2Card.block_of(card, "BASLUS-30000BIG"))
	_ok(back == big, "ps2/fat/a chain across the FAT boundary reads back whole")


# --- vmu/ ---------------------------------------------------------------------
#
# The Dreamcast's Visual Memory Unit. It is a memory card that plugs into a
# CONTROLLER, so the console declares no card_family and RetroSystem's own slot
# machinery stays out of it, exactly as the N64's Controller Pak does.
#
# Three things about this format are traps rather than details, and each has a
# case here:
#
#   * The FAT's sentinels are the reverse of most published tables — 0xFFFC is
#     unallocated and 0xFFFA ends a chain. Measured against a card flycast
#     formatted; the descending directory chain is only self-consistent this way.
#   * A GAME's header sits one block into the file, not at its start. Reading it
#     at 0x00 yields plausible garbage rather than an error, so a decoder that
#     ignores the directory's header-offset field fails silently on exactly the
#     files this format exists for.
#   * The layout runs downward: root 255, FAT 254, directory 253 down to 241,
#     and only blocks 0-199 are the player's.
#
# The fixtures are built here rather than loaded, per this file's standing rule.
# The word swap a .dci carries is implemented independently below so that a bug
# in VMUCard's own swap cannot hide behind a test that shares it.


## Reverse every 32-bit word. Deliberately a second implementation.
func _vmu_swap(b: PackedByteArray) -> PackedByteArray:
	var out := b.duplicate()
	var i := 0
	while i + 3 < out.size():
		var t0 := out[i]
		var t1 := out[i + 1]
		out[i] = out[i + 3]
		out[i + 1] = out[i + 2]
		out[i + 2] = t1
		out[i + 3] = t0
		i += 4
	return out


func _vmu_put_ascii(b: PackedByteArray, at: int, s: String) -> void:
	for i in s.length():
		b[at + i] = s.unicode_at(i)


## One save as a .dci: a 32-byte directory entry, then the body word-swapped.
## `hdroff` is where the VMS header goes, in blocks — 1 for a game, 0 for data.
func _vmu_dci(type_byte: int, hdroff: int, blocks: int, name: String,
		desc: String, icons: int) -> PackedByteArray:
	var body := PackedByteArray()
	body.resize(blocks * VMUCard.BLOCK_SIZE)
	body.fill(0)

	var h := hdroff * VMUCard.BLOCK_SIZE
	_vmu_put_ascii(body, h + VMUCard.V_DESC, desc)
	_vmu_put_ascii(body, h + VMUCard.V_DC_DESC, "MENU LINE FOR " + desc)
	_vmu_put_ascii(body, h + VMUCard.V_APP, "RETROXR")
	body[h + VMUCard.V_ICONS] = icons
	body[h + VMUCard.V_ICON_SPEED] = 6

	# Palette entry 1 is opaque red, ARGB4444; everything else transparent.
	body[h + VMUCard.V_PALETTE + 2] = 0x00     # low byte:  G and B nibbles
	body[h + VMUCard.V_PALETTE + 3] = 0xFF     # high byte: A and R nibbles
	# Every pixel of every frame is palette index 1.
	for f in range(icons):
		var at := h + VMUCard.V_ICON_DATA + f * VMUCard.ICON_BYTES
		for i in range(VMUCard.ICON_BYTES):
			body[at + i] = 0x11

	var entry := PackedByteArray()
	entry.resize(VMUCard.DIR_ENTRY_SIZE)
	entry.fill(0)
	entry[VMUCard.E_TYPE] = type_byte
	entry[VMUCard.E_COPY] = VMUCard.COPY_OK
	_vmu_put_ascii(entry, VMUCard.E_NAME, name)
	entry[VMUCard.E_BLOCKS] = blocks & 0xFF
	entry[VMUCard.E_BLOCKS + 1] = (blocks >> 8) & 0xFF
	entry[VMUCard.E_HDROFF] = hdroff

	var out := entry.duplicate()
	out.append_array(_vmu_swap(body))
	return out


func _vmu_u16(d: PackedByteArray, at: int) -> int:
	return d[at] | (d[at + 1] << 8)


func _test_vmu_blank() -> void:
	var blank := VMUCard.blank_image()
	_eq(blank.size(), VMUCard.CARD_SIZE, "vmu/blank/is 128 KB")
	_ok(VMUCard.is_card_image(blank), "vmu/blank/and parses as a card")
	_eq(VMUCard.free_blocks(blank), VMUCard.USER_BLOCKS, "vmu/blank/with 200 blocks free")
	_eq(VMUCard.list_saves(blank, false).size(), 0, "vmu/blank/and nothing on it")

	# The sixteen 0x55 bytes are the whole of "this card is formatted".
	var r := VMUCard.ROOT_BLOCK * VMUCard.BLOCK_SIZE
	var sig := true
	for i in range(16):
		if blank[r + i] != 0x55:
			sig = false
	_ok(sig, "vmu/blank/carries the 0x55 format signature")

	var unsigned_card := blank.duplicate()
	unsigned_card[r] = 0x00
	_ok(not VMUCard.is_card_image(unsigned_card),
		"vmu/blank/an image of the right size without it is not a card")

	# Geometry, read back out of the root block the same way a console would.
	#
	# LITERALS on the right, deliberately. Comparing the image against the very
	# constants it was written from is a check that cannot fail: swapping two of
	# those consts and re-running left this whole group green, because the blank
	# and the assertion moved together. These numbers came off a card flycast
	# formatted, and that is what they are pinned to.
	_eq(_vmu_u16(blank, r + 0x46), 254, "vmu/blank/root names the FAT at 254")
	_eq(_vmu_u16(blank, r + 0x4A), 253, "vmu/blank/and the directory at 253")
	_eq(_vmu_u16(blank, r + 0x4C), 13, "vmu/blank/thirteen blocks of it")
	_eq(_vmu_u16(blank, r + 0x50), 200, "vmu/blank/and 200 for the player")

	# Every user block unallocated — under the MEASURED sentinel, not the
	# published one. This is the case that fails if the two are swapped back.
	var f := 254 * VMUCard.BLOCK_SIZE
	var all_free := true
	for b in range(200):
		if _vmu_u16(blank, f + b * 2) != 0xFFFC:
			all_free = false
	_ok(all_free, "vmu/blank/every user block reads 0xFFFC, not 0xFFFA")

	# The directory is a descending chain, 253 down to 241, ending in 0xFFFA.
	var walked := 0
	var b_at := 253
	while walked < 64:
		walked += 1
		var nxt := _vmu_u16(blank, f + b_at * 2)
		if nxt == 0xFFFA:
			break
		b_at = nxt
	_eq(walked, 13, "vmu/blank/the directory chain is thirteen blocks long")
	_eq(b_at, 241, "vmu/blank/running downward to 241")

	# And the two sentinels are not interchangeable: the value that ends a chain
	# must not be the value that marks a block free, or a full card reads empty.
	_ok(VMUCard.FAT_UNALLOCATED == 0xFFFC and VMUCard.FAT_LAST == 0xFFFA,
		"vmu/blank/the FAT sentinels are the measured way round")


func _test_vmu_header_offset() -> void:
	# The trap: a game's header is one block in. A decoder reading 0x00 sees a
	# string, just not this one, so the wrong answer looks like an answer.
	var game := _vmu_dci(VMUCard.TYPE_GAME, 1, 4, "AGAME__1", "REAL GAME NAME", 1)
	var card := VMUCard.insert_save(VMUCard.blank_image(), game)
	_ok(not card.is_empty(), "vmu/header/a game inserts")
	var saves := VMUCard.list_saves(card, false)
	_eq(saves.size(), 1, "vmu/header/and lists")
	# "MENU LINE FOR " is the prefix _vmu_dci writes into the 32-character
	# console description, which is the one a listing prefers. What this case is
	# really about is WHERE the header was found, and both descriptions live in
	# it -- reading either proves the offset.
	_eq(str(saves[0]["title"]), "MENU LINE FOR REAL GAME NAME",
		"vmu/header/its title comes from the header one block in")
	_ok(bool(saves[0]["is_game"]), "vmu/header/and it reads as a game")

	# A data file puts the header at the very start, and must ALSO work.
	var data := _vmu_dci(VMUCard.TYPE_DATA, 0, 3, "ADATA__1", "REAL DATA NAME", 1)
	var card2 := VMUCard.insert_save(VMUCard.blank_image(), data)
	var saves2 := VMUCard.list_saves(card2, false)
	_eq(saves2.size(), 1, "vmu/header/a data file lists too")
	_eq(str(saves2[0]["title"]), "MENU LINE FOR REAL DATA NAME",
		"vmu/header/its title comes from the start of the file")
	_ok(not bool(saves2[0]["is_game"]), "vmu/header/and it does not read as a game")

	# Both put their description at the same offset WITHIN their own header, so
	# a decoder ignoring hdroff would get exactly one of these two right.
	_ok(str(saves[0]["title"]) != str(saves2[0]["title"]),
		"vmu/header/the two are told apart by their header offset alone")


func _test_vmu_dci() -> void:
	var dci := _vmu_dci(VMUCard.TYPE_GAME, 1, 4, "AGAME__1", "A GAME", 1)
	_ok(VMUCard.is_dci(dci), "vmu/dci/a well-formed .dci is accepted")
	_eq(dci.size(), VMUCard.DCI_HEADER + 4 * VMUCard.BLOCK_SIZE,
		"vmu/dci/32 bytes then the body")

	# The swap is its own inverse, and VMUCard's must agree with an independent
	# implementation rather than only with itself.
	var body := dci.slice(VMUCard.DCI_HEADER)
	_ok(VMUCard._word_swap(body) == _vmu_swap(body),
		"vmu/dci/the word swap matches an independent implementation")
	_ok(VMUCard._word_swap(VMUCard._word_swap(body)) == body,
		"vmu/dci/and is its own inverse")

	var short_file := dci.slice(0, VMUCard.DCI_HEADER)
	_ok(not VMUCard.is_dci(short_file), "vmu/dci/a header with no body is refused")

	var ragged := dci.duplicate()
	ragged.resize(dci.size() - 1)
	_ok(not VMUCard.is_dci(ragged), "vmu/dci/a body that is not whole blocks is refused")

	var bad_type := dci.duplicate()
	bad_type[VMUCard.E_TYPE] = 0x77
	_ok(not VMUCard.is_dci(bad_type), "vmu/dci/an unknown type byte is refused")

	var lying := dci.duplicate()
	lying[VMUCard.E_BLOCKS] = 9
	_ok(not VMUCard.is_dci(lying),
		"vmu/dci/a block count that contradicts the length is refused")

	var far_header := dci.duplicate()
	far_header[VMUCard.E_HDROFF] = 9
	_ok(not VMUCard.is_dci(far_header), "vmu/dci/a header outside the file is refused")

	# And another console's save must not be taken for one of these.
	_ok(not VMUCard.is_dci(PS1Card.blank_image()),
		"vmu/dci/another console's bytes are not a VMU save")


func _test_vmu_roundtrip() -> void:
	var blank := VMUCard.blank_image()
	var dci := _vmu_dci(VMUCard.TYPE_GAME, 1, 6, "SONICADV__VM", "CHAO GARDEN", 3)

	var card := VMUCard.insert_save(blank, dci)
	_ok(not card.is_empty(), "vmu/trip/a save inserts")
	_eq(VMUCard.free_blocks(card), VMUCard.USER_BLOCKS - 6,
		"vmu/trip/costing its six blocks")

	var saves := VMUCard.list_saves(card, false)
	_eq(saves.size(), 1, "vmu/trip/and appears once")
	_eq(str(saves[0]["name"]), "SONICADV__VM", "vmu/trip/under its on-card name")
	_eq(int(saves[0]["blocks"]), 6, "vmu/trip/with its own block count")
	_eq(VMUCard.block_of(card, "SONICADV__VM"), int(saves[0]["block"]),
		"vmu/trip/and is found by name")
	_eq(VMUCard.block_of(card, "NOTHERE"), -1, "vmu/trip/an absent name has no handle")

	# The whole point of lifting a save as a .dci: it comes back identical.
	var back := VMUCard.extract_save(card, int(saves[0]["block"]))
	_ok(back == dci, "vmu/trip/and lifts off byte for byte")

	# A second copy of the same name is a collision, not a second save.
	_ok(VMUCard.insert_save(card, dci).is_empty(),
		"vmu/trip/the same name twice is refused")

	# A different name is fine, and must land on different blocks.
	var other := _vmu_dci(VMUCard.TYPE_DATA, 0, 2, "OTHER__1", "OTHER", 1)
	var two := VMUCard.insert_save(card, other)
	_eq(VMUCard.list_saves(two, false).size(), 2, "vmu/trip/a second save fits beside it")
	_eq(VMUCard.free_blocks(two), VMUCard.USER_BLOCKS - 8,
		"vmu/trip/costing two more blocks")
	_ok(VMUCard.extract_save(two, VMUCard.block_of(two, "SONICADV__VM")) == dci,
		"vmu/trip/and the first still reads back whole")

	var gone := VMUCard.delete_save(two, VMUCard.block_of(two, "SONICADV__VM"))
	_eq(VMUCard.list_saves(gone, false).size(), 1, "vmu/trip/deleting one leaves the other")
	_eq(VMUCard.free_blocks(gone), VMUCard.USER_BLOCKS - 2, "vmu/trip/and frees its blocks")
	_ok(VMUCard.extract_save(gone, VMUCard.block_of(gone, "OTHER__1")) == other,
		"vmu/trip/which still reads back whole")

	# A save larger than the card cannot go on it.
	var huge := _vmu_dci(VMUCard.TYPE_DATA, 0, VMUCard.USER_BLOCKS + 1,
		"HUGE__1", "HUGE", 1)
	_ok(VMUCard.insert_save(blank, huge).is_empty(),
		"vmu/trip/a save bigger than the card is refused")


func _test_vmu_icons() -> void:
	var dci := _vmu_dci(VMUCard.TYPE_GAME, 1, 6, "ICONS__1", "THREE FRAMES", 3)
	var card := VMUCard.insert_save(VMUCard.blank_image(), dci)
	var saves := VMUCard.list_saves(card, true)
	_eq(saves.size(), 1, "vmu/icons/the save lists")

	var icons: Array = saves[0]["icons"]
	_eq(icons.size(), 3, "vmu/icons/with all three frames")
	var img := icons[0] as Image
	_ok(img != null, "vmu/icons/each frame is an image")
	if img != null:
		_eq(img.get_width(), VMUCard.ICON_W, "vmu/icons/32 pixels across")
		_eq(img.get_height(), VMUCard.ICON_H, "vmu/icons/and 32 down")
		# Palette entry 1 was opaque red in ARGB4444, and every pixel used it, so
		# a nibble read the wrong way round or a channel swap shows up here.
		var c := img.get_pixel(5, 7)
		_ok(c.is_equal_approx(Color8(255, 0, 0, 255)),
			"vmu/icons/ARGB4444 decodes to the colour it named", str(c))

	# Asked for no pictures it must decode none — that is the expensive half,
	# and the save list turns it off.
	var cheap := VMUCard.list_saves(card, false)
	_eq((cheap[0]["icons"] as Array).size(), 0,
		"vmu/icons/and are skipped when not wanted")
