## Nintendo DS Rumble Pak (NTR-008), in the DS's SLOT-2.
##
## One of the expansion units; see ExpansionCatalog for how a unit file is
## assembled into the catalog, and expansion_defs.gd for the MOUNT_* values.
extends RefCounted

const ID := "nds_rumble_pak"

# A cartridge for the second slot (Slot2Catalog `cart_slot_units`): melonDS DS is told it is there
# (ForcedCoreOptions.ds_slot2) and drives the motor through the rumble interface, which reaches the hands holding the
# DS; the Pak is seen to shake (UnitShake).
#
# RetroXR-models nintendo/ds/rumble-pak: 60 x 34.5 x 9.3, the last 1.9 of the thickness its grip's ridge. Its edge stops
# where a Game Boy Advance cartridge's does, so the seat takes the point 17.5 up from it, in the middle of the 7.4 body.
const ROW := {
	"label": "DS Rumble Pak",
	"host": "nds",
	"mount": ExpansionDefs.MOUNT_CARTRIDGE,
	"size": Vector3(0.060, 0.0345, 0.0093),
	"connector": Vector3(0.0, 0.00025, -0.00095),
	"loader": MediaDimensions.LOADER_NONE,
	"body": "nds_rumble_pak",
	"read_at_load": true,
}


# The core that has one. The DS card in SLOT-1 is what boots.
const BOOT := {
	"nds|nds_rumble_pak": {"core": "melondsds", "roms": ["host"]},
}
