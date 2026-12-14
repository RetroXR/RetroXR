## Famicom Disk System — the drive under the console (HVC-022).
##
## One of the eleven expansion units; see ExpansionCatalog for how a unit file
## is assembled into the catalog, and expansion_defs.gd for the MOUNT_* values.
extends RefCounted

const ID := "fds"

# The drive sits under the console, and the RAM adapter goes into the Famicom's
# cartridge slot. Under an NES it is still the whole Disk System on its own (the
# "nes|fds" row), the game's stand-in from before the Famicom was a system of its
# own. Under a Famicom it is the drive only: the machine boots once the RAM
# adapter (fds_ram_adapter, whose file holds that row) is in the console's slot.
const ROW := {
	"label": "Famicom Disk System",
	"host": "nes",
	"hosts": ["famicom"],
	"media": "fds",
	"mount": ExpansionDefs.MOUNT_BELOW,
	"size": Vector3(0.28, 0.06, 0.22),
	"loader": MediaDimensions.LOADER_SLOT,
	# The RAM socket on its back, for the RAM Adapter's cord (fds_ram_adapter's `lead_to`):
	# at a shell's RamAdapterAnchor (RetroXR-models nintendo/nes/disk-system), else in the
	# middle of the box's back face.
	"lead_socket": "fds_ram",
}


const BOOT := {
	# UNVERIFIED.
	"nes|fds": {
		"core": "fceumm",
		"roms": ["expansion:fds"],
	},
}
