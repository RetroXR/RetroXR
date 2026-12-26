## Sony HBD-50's interface cartridge -- the half of the drive that goes in the MSX's slot.
##
## The disk ROM and the controller are in here; the drive (sony_hbd50.gd) is only a mechanism on
## the end of its cord. So this is what makes the machine boot Disk BASIC, and it goes in slot 2,
## the rear one, alone (Slot2Catalog `cart_slot_units`): MsxMachine's profile has the ROM there.
## Its cord joins the drive to the machine (`joined_by` on the drive's row).
##
## It carries no core: which machine the pair makes, and whether the ROM is installed at all, is
## MsxMachine's to say (ExpansionLaunch).
extends RefCounted

const ID := "sony_hbd50_interface"

# RetroXR-models sony/msx/disk-interface: 109 wide, 163.2 up to the cord's boot, 19.78 thick with
# the grip on its back. Its edge is flush with the case's end, 2 further down than a game's, so a
# game's middle (34.7 up) is 32.7 up this one.
const ROW := {
	"label": "Sony HBD-50 Interface",
	"host": "msx",
	"mount": ExpansionDefs.MOUNT_CARTRIDGE,
	"size": Vector3(0.109, 0.1632, 0.01978),
	"connector": Vector3(0.0, -0.0489, 0.00149),
	"loader": MediaDimensions.LOADER_NONE,
	"lead_to": "sony_hbd50",
	"lead_connector": "sony_hbd_drive",
	"lead_length": 0.8,
	"lead_color": Color(0.045, 0.045, 0.05),
	"body": "sony_hbd50_interface",
	"read_at_load": true,
}


# For a core other than blueMSX, which MsxMachine does not run: the first cartridge there is.
const BOOT := {
	"msx|sony_hbd50_interface": {"roms": ["host"]},
}
