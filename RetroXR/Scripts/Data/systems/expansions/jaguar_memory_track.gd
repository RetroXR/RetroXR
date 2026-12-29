## Memory Track (J8911) — save memory for Jaguar CD games, in the cartridge slot on top of the CD unit.
##
## One of the expansion units; see ExpansionCatalog for how a unit file is
## assembled into the catalog, and expansion_defs.gd for the MOUNT_* values.
extends RefCounted

const ID := "jaguar_memory_track"

# It runs nothing, so no BOOT key names it: virtualjaguar is told whether it is there
# (ForcedCoreOptions.jaguar_memory_track). Its 128 KB is in the disc's own save, which
# keeps it while the cartridge is out.
const ROW := {
	"label": "Memory Track",
	"host": "atarijaguar",
	"card": "atarijaguarcd",
	"mount": ExpansionDefs.MOUNT_CARTRIDGE,
	"size": Vector3(0.108, 0.0884, 0.0272),
	"loader": MediaDimensions.LOADER_NONE,
	"label_front": true,
	"label_top": true,
}


const BOOT := {}
