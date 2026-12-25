## PcPartCatalog — the parts a modular PC is built from (docs/dev/pc.md, Phase 3).
##
## A part is a pickable of its own (PcPart) with a row here: the board the case holds, the processor
## and memory the board holds, the cards in its slots and the drives and disks in the case's bays.
## Nothing about a machine is decided by a part's NODE: PcBuild reads these rows off what is seated
## and turns them into the core options (cpu, memory, video, sound) the machine runs with.
##
## A part's model is imported-assets/pc_parts/<id> (PcPartLook), and its size here is the model's own, so an
## id is a folder name as well as what a save names the part by: NEVER rename one.
##
## ── A row ───────────────────────────────────────────────────────────────────────────────────────
##   kind      board | cpu | ram | video | voodoo | sound | cd | floppy35 | floppy525 | hdd
##   label     what the spawn menu calls it.
##   size      the part's box in its own frame, metres (see PcPart's frame notes): what a hand takes and what it
##             rests on. `middle` is where that box's middle is (the origin when absent).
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

## Shipped parts, by id. The id is persisted: never rename.
const _ROWS := {
	# ── boards ─────────────────────────────────────────────────────────────────────────────────
	"board_486": {"kind": "board", "label": "Motherboard: 486 ISA (1993)", "era": 1993,
		"size": Vector3(0.22, 0.020, 0.24),
		"cpu_classes": ["i386", "i486"], "ram_kind": "simm", "ram_slots": 4, "ram_max_mb": 64,
		"slots": ["isa", "isa", "isa", "isa"]},
	"board_p5": {"kind": "board", "label": "Motherboard: Pentium PCI (1996)", "era": 1996,
		"size": Vector3(0.22, 0.020, 0.24),
		"cpu_classes": ["p5"], "ram_kind": "dimm", "ram_slots": 3, "ram_max_mb": 256,
		"slots": ["isa", "isa", "pci", "pci", "pci"]},
	"board_p6": {"kind": "board", "label": "Motherboard: Slot 1 PCI (1998)", "era": 1998,
		"size": Vector3(0.22, 0.020, 0.24),
		"cpu_classes": ["p6"], "ram_kind": "dimm", "ram_slots": 3, "ram_max_mb": 512,
		"slots": ["isa", "pci", "pci", "pci"]},
	# ── processors ─────────────────────────────────────────────────────────────────────────────
	# cpu_type and cycles are dosbox_pure's own values (its options, measured in the core's binary).
	"cpu_386dx33": {"kind": "cpu", "label": "CPU: Intel 386DX-33", "cpu_class": "i386",
		"cpu_type": "386_prefetch", "cycles": "7800", "size": Vector3(0.0368, 0.0073, 0.0368), "middle": Vector3(0.0000, 0.0037, 0.0000)},
	"cpu_486dx33": {"kind": "cpu", "label": "CPU: Intel 486DX-33", "cpu_class": "i486",
		"cpu_type": "486_slow", "cycles": "13400", "size": Vector3(0.0445, 0.0074, 0.0445), "middle": Vector3(0.0000, 0.0037, 0.0000)},
	"cpu_486dx2_66": {"kind": "cpu", "label": "CPU: Intel 486DX2-66", "cpu_class": "i486",
		"cpu_type": "486_slow", "cycles": "26800", "size": Vector3(0.0445, 0.0074, 0.0445), "middle": Vector3(0.0000, 0.0037, 0.0000)},
	"cpu_p5_133": {"kind": "cpu", "label": "CPU: Intel Pentium 133", "cpu_class": "p5",
		"cpu_type": "pentium_slow", "cycles": "77000", "size": Vector3(0.0495, 0.0062, 0.0495), "middle": Vector3(0.0000, 0.0031, 0.0000)},
	"cpu_pii_300": {"kind": "cpu", "label": "CPU: Intel Pentium II 300", "cpu_class": "p6",
		"cpu_type": "auto", "cycles": "200000", "size": Vector3(0.0354, 0.0650, 0.1402), "middle": Vector3(0.0091, 0.0325, 0.0000)},
	"cpu_piii_500": {"kind": "cpu", "label": "CPU: Intel Pentium III 500", "cpu_class": "p6",
		"cpu_type": "auto", "cycles": "500000", "size": Vector3(0.0306, 0.0567, 0.1280), "middle": Vector3(0.0065, 0.0254, 0.0000)},
	# A Slot 1 cartridge stands on its long edge: 16 mm thick, 65 mm tall, 140 mm long.
	# ── memory ─────────────────────────────────────────────────────────────────────────────────
	# Frame: the stick stands up from the board (+Y), its long side along X.
	"ram_simm_1": {"kind": "ram", "label": "RAM: 1 MB SIMM", "ram_kind": "simm", "mb": 1,
		"size": Vector3(0.0889, 0.0171, 0.0050), "middle": Vector3(0.0000, 0.0086, 0.0018)},
	"ram_simm_4": {"kind": "ram", "label": "RAM: 4 MB SIMM", "ram_kind": "simm", "mb": 4,
		"size": Vector3(0.1080, 0.0201, 0.0050), "middle": Vector3(0.0000, 0.0100, 0.0018)},
	"ram_simm_8": {"kind": "ram", "label": "RAM: 8 MB SIMM", "ram_kind": "simm", "mb": 8,
		"size": Vector3(0.1080, 0.0254, 0.0085), "middle": Vector3(0.0000, 0.0127, 0.0000)},
	"ram_simm_16": {"kind": "ram", "label": "RAM: 16 MB SIMM", "ram_kind": "simm", "mb": 16,
		"size": Vector3(0.1080, 0.0219, 0.0050), "middle": Vector3(0.0000, 0.0110, 0.0018)},
	"ram_simm_32": {"kind": "ram", "label": "RAM: 32 MB SIMM", "ram_kind": "simm", "mb": 32,
		"size": Vector3(0.1080, 0.0219, 0.0083), "middle": Vector3(0.0000, 0.0110, 0.0000)},
	"ram_dimm_32": {"kind": "ram", "label": "RAM: 32 MB DIMM", "ram_kind": "dimm", "mb": 32,
		"size": Vector3(0.1333, 0.0292, 0.0050), "middle": Vector3(0.0000, 0.0146, 0.0000)},
	"ram_dimm_64": {"kind": "ram", "label": "RAM: 64 MB DIMM", "ram_kind": "dimm", "mb": 64,
		"size": Vector3(0.1333, 0.0318, 0.0050), "middle": Vector3(0.0000, 0.0159, 0.0003)},
	"ram_dimm_128": {"kind": "ram", "label": "RAM: 128 MB DIMM", "ram_kind": "dimm", "mb": 128,
		"size": Vector3(0.1333, 0.0349, 0.0050), "middle": Vector3(0.0000, 0.0175, 0.0006)},
	"ram_dimm_256": {"kind": "ram", "label": "RAM: 256 MB DIMM", "ram_kind": "dimm", "mb": 256,
		"size": Vector3(0.1333, 0.0286, 0.0050), "middle": Vector3(0.0000, 0.0143, 0.0005)},
	# ── cards ──────────────────────────────────────────────────────────────────────────────────
	# Frame: the card stands up from its slot (+Y), its long side along Z with the bracket at -Z (the
	# case's back panel), its thin side along X.
	"video_cga": {"kind": "video", "label": "Video: CGA card", "bus": "isa", "machine": "cga",
		"size": Vector3(0.0150, 0.1000, 0.1323), "middle": Vector3(0.0067, 0.0500, 0.0058),
		"outputs": ["vga"]},
	"video_hercules": {"kind": "video", "label": "Video: Hercules card", "bus": "isa", "machine": "hercules",
		"size": Vector3(0.0150, 0.0918, 0.1031), "middle": Vector3(0.0067, 0.0459, -0.0091),
		"outputs": ["vga"]},
	"video_ega": {"kind": "video", "label": "Video: EGA card", "bus": "isa", "machine": "ega",
		"size": Vector3(0.0150, 0.1070, 0.1348), "middle": Vector3(0.0067, 0.0535, 0.0069),
		"outputs": ["vga"]},
	"video_et4000": {"kind": "video", "label": "Video: Tseng ET4000 (ISA, 1 MB)", "bus": "isa", "machine": "svga",
		"svga": "svga_et4000", "svgamem": "1", "size": Vector3(0.0145, 0.1070, 0.1639), "middle": Vector3(0.0065, 0.0535, 0.0215), "outputs": ["vga"]},
	"video_s3_trio64": {"kind": "video", "label": "Video: S3 Trio64 (PCI, 2 MB)", "bus": "pci", "machine": "svga",
		"svga": "svga_s3", "svgamem": "2", "size": Vector3(0.0145, 0.0850, 0.1198), "middle": Vector3(-0.0065, 0.0425, -0.0006), "outputs": ["vga"]},
	"voodoo_4mb": {"kind": "voodoo", "label": "3dfx Voodoo (4 MB)", "bus": "pci", "voodoo_mb": 4,
		"size": Vector3(0.0145, 0.1050, 0.1694), "middle": Vector3(-0.0065, 0.0525, 0.0242),
		"outputs": []},
	"voodoo_8mb": {"kind": "voodoo", "label": "3dfx Voodoo (8 MB)", "bus": "pci", "voodoo_mb": 8,
		"size": Vector3(0.0181, 0.1050, 0.1694), "middle": Vector3(-0.0047, 0.0525, 0.0242),
		"outputs": []},
	"voodoo_12mb": {"kind": "voodoo", "label": "3dfx Voodoo (12 MB)", "bus": "pci", "voodoo_mb": 12,
		"size": Vector3(0.0181, 0.1050, 0.1694), "middle": Vector3(-0.0047, 0.0525, 0.0242),
		"outputs": []},
	"sound_gameblaster": {"kind": "sound", "label": "Sound: Game Blaster (ISA)", "bus": "isa", "sblaster": "gb", "gus": false,
		"size": Vector3(0.0187, 0.1067, 0.1353), "middle": Vector3(0.0079, 0.0534, 0.0094),
		"outputs": ["line_out"]},
	"sound_sb2": {"kind": "sound", "label": "Sound: Sound Blaster 2.0 (ISA)", "bus": "isa", "sblaster": "sb2", "gus": false,
		"size": Vector3(0.0150, 0.1067, 0.1776), "middle": Vector3(0.0067, 0.0534, 0.0284),
		"outputs": ["line_out"]},
	"sound_sbpro2": {"kind": "sound", "label": "Sound: Sound Blaster Pro 2 (ISA)", "bus": "isa", "sblaster": "sbpro2",
		"gus": false, "size": Vector3(0.0150, 0.1067, 0.1840), "middle": Vector3(0.0067, 0.0534, 0.0316),
		"outputs": ["line_out"]},
	"sound_sb16": {"kind": "sound", "label": "Sound: Sound Blaster 16 (ISA)", "bus": "isa", "sblaster": "sb16",
		"gus": false, "size": Vector3(0.0150, 0.1067, 0.2464), "middle": Vector3(0.0067, 0.0534, 0.0628),
		"outputs": ["line_out"]},
	"sound_gus": {"kind": "sound", "label": "Sound: Gravis UltraSound (ISA)", "bus": "isa", "sblaster": "none",
		"gus": true, "size": Vector3(0.0150, 0.1067, 0.2720), "middle": Vector3(0.0067, 0.0534, 0.0756),
		"outputs": ["line_out"]},
	# ── drives ─────────────────────────────────────────────────────────────────────────────────
	# Frame: the drive's FRONT is +Z, its top +Y; the box is the drive's body.
	"drive_cd": {"kind": "cd", "label": "Drive: CD-ROM (5.25 in)", "size": Vector3(0.146, 0.041, 0.190)},
	"drive_floppy35": {"kind": "floppy35", "label": "Drive: floppy 3.5 in", "size": Vector3(0.102, 0.026, 0.150)},
	"drive_floppy525": {"kind": "floppy525", "label": "Drive: floppy 5.25 in", "size": Vector3(0.146, 0.041, 0.200)},
	# The disk the OS goes on. Its size is the core's own menu choice when it installs (16 MB to 64 GB): the object has none.
	"hdd_disk": {"kind": "hdd", "label": "Hard disk", "size": Vector3(0.102, 0.026, 0.146)},
	# The five sized disks of the first modular build: still valid in a saved room, no longer offered.
	"hdd_120mb": {"kind": "hdd", "legacy": true, "label": "Hard disk: 120 MB", "mb": 120, "size": Vector3(0.102, 0.026, 0.146)},
	"hdd_540mb": {"kind": "hdd", "legacy": true, "label": "Hard disk: 540 MB", "mb": 540, "size": Vector3(0.102, 0.026, 0.146)},
	"hdd_2gb": {"kind": "hdd", "legacy": true, "label": "Hard disk: 2 GB", "mb": 2048, "size": Vector3(0.102, 0.026, 0.146)},
	"hdd_8gb": {"kind": "hdd", "legacy": true, "label": "Hard disk: 8 GB", "mb": 8192, "size": Vector3(0.102, 0.026, 0.146)},
	"hdd_20gb": {"kind": "hdd", "legacy": true, "label": "Hard disk: 20 GB", "mb": 20480, "size": Vector3(0.102, 0.026, 0.146)},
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
