## PcPresets — the prebuilt PCs the card offers (docs/dev/pc.md, Phase 4): a modular tower spawned with its parts already
## seated, so a player who wants to play does not have to build one.
##
## Rows hold part ids only (PcPartCatalog) and the machine each is for, never a core option: the options are what the build
## adds up to (PcBuild.options), so a preset and a hand-built PC that hold the same parts run the same. The numbers are the
## ones dosbox_pure runs with today when nothing is pinned (cpu auto / cycles auto, 16 MB, S3 SVGA 2 MB, Sound Blaster 16,
## Voodoo 8 MB) turned into parts that give exactly those values, then lifted where the era needs it:
##
##   dos    a 486DX2-66 with 16 MB, an ISA Tseng ET4000, a Sound Blaster 16, a CD-ROM and a 3.5 inch drive: what DOS games were
##          played on.
##   win3x  the same machine, its 3.5 inch drive first: Windows 3.x on a 486.
##   win9x  a Slot 1 Pentium III 500 with 128 MB, an S3 Trio64, a Voodoo with 8 MB, a Sound Blaster 16, a CD-ROM and a
##          3.5 inch drive: Windows 95/98/ME, 3dfx games included.
##   *_pc   the same machine with a hard disk in it: a real PC, where the operating system is installed and stays (PcDisks). THESE
##          are what the cards offer and what a PC spawned bare is (2026-12-11): the startup menu (docs/dev/pc.md) makes the
##          separate "consolized" PC unnecessary, and with a disk that has no system a floppy or a disc still boots directly.
##          The rows without a disk stay for suites and old rooms, and a player gets the same by taking the disk out.
##   bare   the case, opened, with nothing in it: what the card's own tower row spawns ("Empty PC Tower"), so the card does not
##          offer it again as a row of its own (2026-12-20).
##
## Every preset is only a shortcut: its parts are the ordinary ones and come out like any others.
##
## Pure data: no node, nothing in the tree.
class_name PcPresets
extends RefCounted

const PREFIX := "pc_preset:"

const ROWS := {
	"dos": {"hidden": true, "label": "Prebuilt: DOS PC (486, 16 MB, no hard disk)",
		"board": "board_486", "cpu": "cpu_486dx2_66", "ram": ["ram_simm_8", "ram_simm_8"],
		"cards": ["video_et4000", "sound_sb16"],
		"drives": ["drive_cd", "drive_floppy35"]},
	"dos_pc": {"label": "Prebuilt: DOS PC (486, 16 MB)",
		"board": "board_486", "cpu": "cpu_486dx2_66", "ram": ["ram_simm_8", "ram_simm_8"],
		"cards": ["video_et4000", "sound_sb16"],
		"drives": ["drive_cd", "drive_floppy35", "hdd_disk"]},
	"win3x": {"hidden": true, "label": "Prebuilt: Windows 3.x PC (486, 16 MB, no hard disk)",
		"board": "board_486", "cpu": "cpu_486dx2_66", "ram": ["ram_simm_8", "ram_simm_8"],
		"cards": ["video_et4000", "sound_sb16"],
		"drives": ["drive_floppy35", "drive_cd"]},
	"win3x_pc": {"label": "Prebuilt: Windows 3.x PC (486, 16 MB)",
		"board": "board_486", "cpu": "cpu_486dx2_66", "ram": ["ram_simm_8", "ram_simm_8"],
		"cards": ["video_et4000", "sound_sb16"],
		"drives": ["drive_floppy35", "drive_cd", "hdd_disk"]},
	"win9x": {"hidden": true, "label": "Prebuilt: Windows 9x PC (Pentium III, 128 MB, Voodoo, no hard disk)",
		"board": "board_p6", "cpu": "cpu_piii_500", "ram": ["ram_dimm_128"],
		"cards": ["video_s3_trio64", "voodoo_8mb", "sound_sb16"],
		"drives": ["drive_cd", "drive_floppy35"]},
	"win9x_pc": {"label": "Prebuilt: Windows 9x PC (Pentium III, 128 MB, Voodoo)",
		"board": "board_p6", "cpu": "cpu_piii_500", "ram": ["ram_dimm_128"],
		"cards": ["video_s3_trio64", "voodoo_8mb", "sound_sb16"],
		"drives": ["drive_cd", "drive_floppy35", "hdd_disk"]},
	"bare": {"hidden": true, "label": "Empty PC Tower",
		"board": "", "cpu": "", "ram": [], "cards": [], "drives": []},
}


static func ids() -> Array[String]:
	var out: Array[String] = []
	for id: String in ROWS:
		out.append(id)
	return out


## The presets a card offers: every one but the hidden ones (the consolized rows, kept for suites and rooms that name them, and
## the empty case, which is the card's tower row).
static func offered_ids() -> Array[String]:
	var out: Array[String] = []
	for id: String in ROWS:
		if not bool((ROWS[id] as Dictionary).get("hidden", false)):
			out.append(id)
	return out


static func has(id: String) -> bool:
	return ROWS.has(id)


static func label_of(id: String) -> String:
	return str((ROWS.get(id, {}) as Dictionary).get("label", id))


## The build a preset is, as PcBuild.make's dictionary.
static func build_of(id: String) -> Dictionary:
	var r: Dictionary = ROWS.get(id, {})
	return PcBuild.make(str(r.get("board", "")), str(r.get("cpu", "")), r.get("ram", []), r.get("cards", []), r.get("drives", []))


## The preset a card's machine starts from (a DOS card the DOS PC, Windows 3.x its own, the Windows cards the 9x one), each with a disk.
static func default_for(systemid: String) -> String:
	match systemid:
		"win3x":
			return "win3x_pc"
		"win", "win9x":
			return "win9x_pc"
		_:
			return "dos_pc"


## The spawn token of a preset on a card.
static func token(id: String, systemid: String) -> String:
	return "%s%s:%s" % [PREFIX, id, systemid]
