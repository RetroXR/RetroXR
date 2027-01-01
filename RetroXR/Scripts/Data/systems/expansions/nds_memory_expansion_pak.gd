## Nintendo DS Memory Expansion Pak (NTR-011), 8 MB in the DS's SLOT-2: what the Nintendo DS Browser will not start without.
##
## One of the expansion units; see ExpansionCatalog for how a unit file is
## assembled into the catalog, and expansion_defs.gd for the MOUNT_* values.
extends RefCounted

const ID := "nds_memory_expansion_pak"

# A cartridge for the second slot (Slot2Catalog `cart_slot_units`), in the Rumble Pak's shell (nds_rumble_pak.gd says
# what the figures are): RetroXR-models nintendo/ds/memory-expansion-pak. It keeps nothing.
const ROW := {
	"label": "DS Memory Expansion Pak",
	"host": "nds",
	"mount": ExpansionDefs.MOUNT_CARTRIDGE,
	"size": Vector3(0.060, 0.0345, 0.0093),
	"connector": Vector3(0.0, 0.00025, -0.00095),
	"loader": MediaDimensions.LOADER_NONE,
	"body": "nds_memory_expansion_pak",
	"read_at_load": true,
}


const BOOT := {
	"nds|nds_memory_expansion_pak": {"core": "melondsds", "roms": ["host"]},
}
