## PcPartCatalog — the parts a modular PC is built from (docs/dev/pc.md, Phase 3).
##
## A part is a pickable of its own (PcPart) with a row here: the board the case holds, the processor
## and memory the board holds, the cards in its slots and the drives and disks in the case's bays.
## Nothing about a machine is decided by a part's NODE: PcBuild reads these rows off what is seated
## and turns them into the core options (cpu, memory, video, sound) the machine runs with.
##
## Every row is a PRIMITIVE STAND-IN with an estimated size: the real parts' dimensions are close to
## these (an ISA/PCI card, a DIMM, a 3.5 in / 5.25 in drive), and a detailed model replaces one by
## its id (a save names a part by it: NEVER rename).
##
## ── A row ───────────────────────────────────────────────────────────────────────────────────────
##   kind      board | cpu | ram | video | voodoo | sound | cd | floppy35 | floppy525 | hdd
##   label     what the spawn menu calls it.
##   size      the part's box in its own frame, metres (see PcPart's frame notes).
##   color     its body; `accent` its second colour (chip, bracket, label).
##   Per kind:
##   board     era (year), cpu_classes (what its socket takes), ram_kind ("simm"/"dimm"), ram_slots,
##             ram_max_mb (what it addresses), slots (each card slot's bus: "isa" | "pci").
##   cpu       cpu_class ("i386" | "i486" | "p5" | "p6"), cpu_type + cycles (dosbox_pure's own values).
##   ram       ram_kind, mb.
##   video     bus, svga (dosbox_pure_svga) + svgamem (its option value) or machine (cga/ega/hercules),
##             outputs (the connectors on its bracket).
##   voodoo    bus "pci", voodoo_mb: a 3dfx add-on card (dosbox_pure emulates one; it rides ON a 2D card).
##   sound     bus, sblaster (dosbox_pure_sblaster_type), gus, outputs.
##   cd/floppy*/hdd  the drive. hdd has no size of its own: the OS install makes the disk image at the size picked in the core's
##                   menu (PcDisks); `legacy` rows are the sized disks of the first build, loadable and not offered.
class_name PcPartCatalog
extends RefCounted

const KINDS: Array[String] = ["board", "cpu", "ram", "video", "voodoo", "sound", "cd", "floppy35", "floppy525", "hdd"]

## The kinds that go on the board itself (processor, memory), in its slots (cards), in the case's bays.
const ON_BOARD: Array[String] = ["cpu", "ram"]
const CARDS: Array[String] = ["video", "voodoo", "sound"]
const DRIVES: Array[String] = ["cd", "floppy35", "floppy525", "hdd"]

const PCB_GREEN := Color(0.10, 0.36, 0.20)
const PCB_BROWN := Color(0.30, 0.20, 0.10)
const PCB_BLUE := Color(0.10, 0.20, 0.45)
const DRIVE_GREY := Color(0.72, 0.70, 0.64)

## Shipped parts, by id. The id is persisted: never rename.
const _ROWS := {
	# ── boards ─────────────────────────────────────────────────────────────────────────────────
	"board_486": {"kind": "board", "label": "Motherboard: 486 ISA (1993)", "era": 1993,
		"size": Vector3(0.22, 0.020, 0.24), "color": PCB_BROWN, "accent": Color(0.8, 0.8, 0.82),
		"cpu_classes": ["i386", "i486"], "ram_kind": "simm", "ram_slots": 4, "ram_max_mb": 64,
		"slots": ["isa", "isa", "isa", "isa"]},
	"board_p5": {"kind": "board", "label": "Motherboard: Pentium PCI (1996)", "era": 1996,
		"size": Vector3(0.22, 0.020, 0.24), "color": PCB_GREEN, "accent": Color(0.8, 0.8, 0.82),
		"cpu_classes": ["p5"], "ram_kind": "dimm", "ram_slots": 3, "ram_max_mb": 256,
		"slots": ["isa", "isa", "pci", "pci", "pci"]},
	"board_p6": {"kind": "board", "label": "Motherboard: Slot 1 PCI (1998)", "era": 1998,
		"size": Vector3(0.22, 0.020, 0.24), "color": PCB_BLUE, "accent": Color(0.8, 0.8, 0.82),
		"cpu_classes": ["p6"], "ram_kind": "dimm", "ram_slots": 3, "ram_max_mb": 512,
		"slots": ["isa", "pci", "pci", "pci"]},
	# ── processors ─────────────────────────────────────────────────────────────────────────────
	# cpu_type and cycles are dosbox_pure's own values (its options, measured in the core's binary).
	"cpu_386dx33": {"kind": "cpu", "label": "CPU: Intel 386DX-33", "cpu_class": "i386",
		"cpu_type": "386_prefetch", "cycles": "7800", "size": Vector3(0.045, 0.006, 0.045),
		"color": Color(0.16, 0.16, 0.18), "accent": Color(0.85, 0.75, 0.3)},
	"cpu_486dx33": {"kind": "cpu", "label": "CPU: Intel 486DX-33", "cpu_class": "i486",
		"cpu_type": "486_slow", "cycles": "13400", "size": Vector3(0.045, 0.006, 0.045),
		"color": Color(0.16, 0.16, 0.18), "accent": Color(0.85, 0.75, 0.3)},
	"cpu_486dx2_66": {"kind": "cpu", "label": "CPU: Intel 486DX2-66", "cpu_class": "i486",
		"cpu_type": "486_slow", "cycles": "26800", "size": Vector3(0.045, 0.006, 0.045),
		"color": Color(0.16, 0.16, 0.18), "accent": Color(0.85, 0.75, 0.3)},
	"cpu_p5_133": {"kind": "cpu", "label": "CPU: Intel Pentium 133", "cpu_class": "p5",
		"cpu_type": "pentium_slow", "cycles": "77000", "size": Vector3(0.050, 0.007, 0.050),
		"color": Color(0.2, 0.2, 0.22), "accent": Color(0.85, 0.75, 0.3)},
	"cpu_pii_300": {"kind": "cpu", "label": "CPU: Intel Pentium II 300", "cpu_class": "p6",
		"cpu_type": "auto", "cycles": "200000", "size": Vector3(0.016, 0.065, 0.140),
		"color": Color(0.12, 0.12, 0.14), "accent": Color(0.7, 0.7, 0.75)},
	"cpu_piii_500": {"kind": "cpu", "label": "CPU: Intel Pentium III 500", "cpu_class": "p6",
		"cpu_type": "auto", "cycles": "500000", "size": Vector3(0.016, 0.065, 0.140),
		"color": Color(0.12, 0.12, 0.14), "accent": Color(0.7, 0.7, 0.75)},
	# A Slot 1 cartridge stands on its long edge: 16 mm thick, 65 mm tall, 140 mm long.
	# ── memory ─────────────────────────────────────────────────────────────────────────────────
	# Frame: the stick stands up from the board (+Y), its long side along X.
	"ram_simm_1": {"kind": "ram", "label": "RAM: 1 MB SIMM", "ram_kind": "simm", "mb": 1,
		"size": Vector3(0.090, 0.025, 0.008), "color": PCB_GREEN, "accent": Color(0.1, 0.1, 0.12)},
	"ram_simm_4": {"kind": "ram", "label": "RAM: 4 MB SIMM", "ram_kind": "simm", "mb": 4,
		"size": Vector3(0.108, 0.025, 0.008), "color": PCB_GREEN, "accent": Color(0.1, 0.1, 0.12)},
	"ram_simm_8": {"kind": "ram", "label": "RAM: 8 MB SIMM", "ram_kind": "simm", "mb": 8,
		"size": Vector3(0.108, 0.025, 0.008), "color": PCB_GREEN, "accent": Color(0.1, 0.1, 0.12)},
	"ram_simm_16": {"kind": "ram", "label": "RAM: 16 MB SIMM", "ram_kind": "simm", "mb": 16,
		"size": Vector3(0.108, 0.030, 0.008), "color": PCB_GREEN, "accent": Color(0.1, 0.1, 0.12)},
	"ram_simm_32": {"kind": "ram", "label": "RAM: 32 MB SIMM", "ram_kind": "simm", "mb": 32,
		"size": Vector3(0.108, 0.030, 0.008), "color": PCB_GREEN, "accent": Color(0.1, 0.1, 0.12)},
	"ram_dimm_32": {"kind": "ram", "label": "RAM: 32 MB DIMM", "ram_kind": "dimm", "mb": 32,
		"size": Vector3(0.133, 0.034, 0.005), "color": PCB_GREEN, "accent": Color(0.1, 0.1, 0.12)},
	"ram_dimm_64": {"kind": "ram", "label": "RAM: 64 MB DIMM", "ram_kind": "dimm", "mb": 64,
		"size": Vector3(0.133, 0.034, 0.005), "color": PCB_GREEN, "accent": Color(0.1, 0.1, 0.12)},
	"ram_dimm_128": {"kind": "ram", "label": "RAM: 128 MB DIMM", "ram_kind": "dimm", "mb": 128,
		"size": Vector3(0.133, 0.034, 0.005), "color": PCB_BLUE, "accent": Color(0.1, 0.1, 0.12)},
	"ram_dimm_256": {"kind": "ram", "label": "RAM: 256 MB DIMM", "ram_kind": "dimm", "mb": 256,
		"size": Vector3(0.133, 0.034, 0.005), "color": PCB_BLUE, "accent": Color(0.1, 0.1, 0.12)},
	# ── cards ──────────────────────────────────────────────────────────────────────────────────
	# Frame: the card stands up from its slot (+Y), its long side along Z with the bracket at -Z (the
	# case's back panel), its thin side along X.
	"video_cga": {"kind": "video", "label": "Video: CGA card", "bus": "isa", "machine": "cga",
		"size": Vector3(0.014, 0.100, 0.170), "color": PCB_BROWN, "accent": Color(0.8, 0.8, 0.82),
		"outputs": ["composite_out"]},
	"video_hercules": {"kind": "video", "label": "Video: Hercules card", "bus": "isa", "machine": "hercules",
		"size": Vector3(0.014, 0.100, 0.170), "color": PCB_BROWN, "accent": Color(0.8, 0.8, 0.82),
		"outputs": ["composite_out"]},
	"video_ega": {"kind": "video", "label": "Video: EGA card", "bus": "isa", "machine": "ega",
		"size": Vector3(0.014, 0.100, 0.200), "color": PCB_GREEN, "accent": Color(0.8, 0.8, 0.82),
		"outputs": ["composite_out"]},
	"video_et4000": {"kind": "video", "label": "Video: Tseng ET4000 (ISA, 1 MB)", "bus": "isa", "machine": "svga",
		"svga": "svga_et4000", "svgamem": "1", "size": Vector3(0.014, 0.100, 0.220),
		"color": PCB_GREEN, "accent": Color(0.8, 0.8, 0.82), "outputs": ["vga", "composite_out"]},
	"video_s3_trio64": {"kind": "video", "label": "Video: S3 Trio64 (PCI, 2 MB)", "bus": "pci", "machine": "svga",
		"svga": "svga_s3", "svgamem": "2", "size": Vector3(0.014, 0.100, 0.175),
		"color": PCB_BLUE, "accent": Color(0.8, 0.8, 0.82), "outputs": ["vga", "composite_out"]},
	"voodoo_4mb": {"kind": "voodoo", "label": "3dfx Voodoo (4 MB)", "bus": "pci", "voodoo_mb": 4,
		"size": Vector3(0.014, 0.100, 0.215), "color": Color(0.12, 0.12, 0.14), "accent": Color(0.85, 0.2, 0.15),
		"outputs": []},
	"voodoo_8mb": {"kind": "voodoo", "label": "3dfx Voodoo (8 MB)", "bus": "pci", "voodoo_mb": 8,
		"size": Vector3(0.014, 0.100, 0.215), "color": Color(0.12, 0.12, 0.14), "accent": Color(0.85, 0.2, 0.15),
		"outputs": []},
	"voodoo_12mb": {"kind": "voodoo", "label": "3dfx Voodoo (12 MB)", "bus": "pci", "voodoo_mb": 12,
		"size": Vector3(0.014, 0.100, 0.215), "color": Color(0.12, 0.12, 0.14), "accent": Color(0.85, 0.2, 0.15),
		"outputs": []},
	"sound_gameblaster": {"kind": "sound", "label": "Sound: Game Blaster (ISA)", "bus": "isa", "sblaster": "gb", "gus": false,
		"size": Vector3(0.014, 0.090, 0.150), "color": PCB_GREEN, "accent": Color(0.8, 0.8, 0.82),
		"outputs": ["line_out"]},
	"sound_sb2": {"kind": "sound", "label": "Sound: Sound Blaster 2.0 (ISA)", "bus": "isa", "sblaster": "sb2", "gus": false,
		"size": Vector3(0.014, 0.100, 0.200), "color": PCB_GREEN, "accent": Color(0.8, 0.8, 0.82),
		"outputs": ["line_out", "game_port"]},
	"sound_sbpro2": {"kind": "sound", "label": "Sound: Sound Blaster Pro 2 (ISA)", "bus": "isa", "sblaster": "sbpro2",
		"gus": false, "size": Vector3(0.014, 0.100, 0.210), "color": PCB_GREEN, "accent": Color(0.8, 0.8, 0.82),
		"outputs": ["line_out", "game_port"]},
	"sound_sb16": {"kind": "sound", "label": "Sound: Sound Blaster 16 (ISA)", "bus": "isa", "sblaster": "sb16",
		"gus": false, "size": Vector3(0.014, 0.100, 0.215), "color": PCB_BLUE, "accent": Color(0.8, 0.8, 0.82),
		"outputs": ["line_out", "game_port"]},
	"sound_gus": {"kind": "sound", "label": "Sound: Gravis UltraSound (ISA)", "bus": "isa", "sblaster": "none",
		"gus": true, "size": Vector3(0.014, 0.100, 0.215), "color": PCB_GREEN, "accent": Color(0.85, 0.5, 0.1),
		"outputs": ["line_out", "game_port"]},
	# ── drives ─────────────────────────────────────────────────────────────────────────────────
	# Frame: the drive's FRONT is +Z, its top +Y; the box is the drive's body.
	"drive_cd": {"kind": "cd", "label": "Drive: CD-ROM (5.25 in)", "size": Vector3(0.146, 0.041, 0.190),
		"color": DRIVE_GREY, "accent": Color(0.1, 0.1, 0.12)},
	"drive_floppy35": {"kind": "floppy35", "label": "Drive: floppy 3.5 in", "size": Vector3(0.102, 0.026, 0.150),
		"color": DRIVE_GREY, "accent": Color(0.1, 0.1, 0.12)},
	"drive_floppy525": {"kind": "floppy525", "label": "Drive: floppy 5.25 in", "size": Vector3(0.146, 0.041, 0.200),
		"color": DRIVE_GREY, "accent": Color(0.1, 0.1, 0.12)},
	# The disk the OS goes on. Its size is the core's own menu choice when it installs (16 MB to 64 GB): the object has none.
	"hdd_disk": {"kind": "hdd", "label": "Hard disk (the OS is installed on it)", "size": Vector3(0.102, 0.026, 0.146),
		"color": Color(0.55, 0.55, 0.58), "accent": Color(0.85, 0.85, 0.88)},
	# The five sized disks of the first modular build: still valid in a saved room, no longer offered.
	"hdd_120mb": {"kind": "hdd", "legacy": true, "label": "Hard disk: 120 MB", "mb": 120, "size": Vector3(0.102, 0.026, 0.146),
		"color": Color(0.55, 0.55, 0.58), "accent": Color(0.85, 0.85, 0.88)},
	"hdd_540mb": {"kind": "hdd", "legacy": true, "label": "Hard disk: 540 MB", "mb": 540, "size": Vector3(0.102, 0.026, 0.146),
		"color": Color(0.55, 0.55, 0.58), "accent": Color(0.85, 0.85, 0.88)},
	"hdd_2gb": {"kind": "hdd", "legacy": true, "label": "Hard disk: 2 GB", "mb": 2048, "size": Vector3(0.102, 0.026, 0.146),
		"color": Color(0.55, 0.55, 0.58), "accent": Color(0.85, 0.85, 0.88)},
	"hdd_8gb": {"kind": "hdd", "legacy": true, "label": "Hard disk: 8 GB", "mb": 8192, "size": Vector3(0.102, 0.026, 0.146),
		"color": Color(0.55, 0.55, 0.58), "accent": Color(0.85, 0.85, 0.88)},
	"hdd_20gb": {"kind": "hdd", "legacy": true, "label": "Hard disk: 20 GB", "mb": 20480, "size": Vector3(0.102, 0.026, 0.146),
		"color": Color(0.55, 0.55, 0.58), "accent": Color(0.85, 0.85, 0.88)},
}


static func ids() -> Array[String]:
	var out: Array[String] = []
	for id: String in _ROWS:
		out.append(id)
	return out


static func has(id: String) -> bool:
	return _ROWS.has(id)


static func row(id: String) -> Dictionary:
	return (_ROWS.get(id, {}) as Dictionary).duplicate()


static func kind_of(id: String) -> String:
	return str((_ROWS.get(id, {}) as Dictionary).get("kind", ""))


static func label_of(id: String) -> String:
	return str((_ROWS.get(id, {}) as Dictionary).get("label", id))


## Every id of one kind, in catalog order: what a menu offers (a legacy row is still `has`, so an old save loads).
static func of_kind(kind: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in _ROWS:
		if str((_ROWS[id] as Dictionary).get("kind", "")) == kind and not bool((_ROWS[id] as Dictionary).get("legacy", false)):
			out.append(id)
	return out


## A row's field, with a default for the kinds that do not carry it.
static func field(id: String, key: String, fallback: Variant = null) -> Variant:
	return (_ROWS.get(id, {}) as Dictionary).get(key, fallback)
