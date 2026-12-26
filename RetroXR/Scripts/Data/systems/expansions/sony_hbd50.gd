## Sony HBD-50 -- the MSX's 3.5-inch disk drive, on its interface cartridge's cord.
##
## Its own box and its own mains cord (PowerProfiles "sony_hbd50"); the 34-pin plug of the
## interface's cord goes in its back, and joins it to the computer that cartridge is in
## (`joined_by`). A disk (.dsk, or an .m3u of them) changed while the machine runs reaches the
## core (SystemTray._msx_disk_op), when the machine was switched on with the interface in.
##
## EXT DRIVE, a second drive's socket, is drawn and takes nothing. The IN USE lamp stays dark: the
## core reports none (MsxCoreLimits.LED_DRIVE).
extends RefCounted

const ID := "sony_hbd50"

const ROW := {
	"label": "Sony HBD-50 Disk Drive",
	"host": "msx",
	"media": "msx",
	"media_kinds": [MediaForm.KIND_FLOPPY],
	"mount": ExpansionDefs.MOUNT_LEAD,
	# RetroXR-models sony/msx/disk-drive: 160 wide, 67 high, 260 with the button and the plug.
	"size": Vector3(0.160, 0.067, 0.260),
	"loader": MediaDimensions.LOADER_SLOT,
	"joined_by": "sony_hbd50_interface",
	"lead_socket": "sony_hbd_drive",
	"lead_socket_anchor": "ComputerAnchor",
	"media_anchor": "DiskAnchor",
	"led_node": "InUseLED",
	"access_led": MsxCoreLimits.LED_DRIVE,
	"eject_axis": Vector3(0.0, 0.119, -0.993),
	"eject_travel": 0.005,
	"swap_live": true,
	"body": "sony_hbd50",
}


const BOOT := {
	"msx|sony_hbd50_interface|sony_hbd50": {"roms": ["expansion_media:sony_hbd50", "host"]},
	"msx|sony_hbd50_interface|sony_hbd50|sony_sdc500": {"roms": ["expansion_media:sony_hbd50", "host", "expansion_media:sony_sdc500"]},
}
