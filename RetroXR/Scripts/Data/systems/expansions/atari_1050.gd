## Atari 1050 -- the 800XL's 5.25-inch disk drive, on a cable of Atari's serial bus (SIO).
##
## Its cable is loose: a 13-pin plug at both ends, into either of the drive's two I/O sockets
## and the computer's PERIPHERAL, or another unit's free socket (`lead_chain`): the 1010 behind
## it and a second 1050 daisy-chain, as they did.
##
## A disk (MediaForm.KIND_FLOPPY_525: .atr, .xfd, .dcm, .atx, and a bare .xex or .com, which
## came on one) goes in its slot and the latch turns shut. The core has ONE drive, D1:, and
## its disk control holds a disk or a cassette, never both (`one_drive`): the machine boots
## the cartridge, else the disk, else the tape, and what is put in while it runs takes the
## drive over. A second 1050's disk is used only where the first is empty.
##
## BOOT's rows for the 800XL with its units are here. UNVERIFIED: nothing lights the BUSY
## lamp; the core does not use the libretro LED interface.
extends RefCounted

const ID := "atari_1050"

const ROW := {
	"label": "Atari 1050 Disk Drive",
	"host": "atari800",
	"media": "atari800",
	"media_kinds": [MediaForm.KIND_FLOPPY_525],
	"mount": ExpansionDefs.MOUNT_LEAD,
	# RetroXR-models atari/800xl/disk-drive: 188.3 wide, 87.5 high, 314.2 deep.
	"size": Vector3(0.18834, 0.08745, 0.31422),
	"loader": MediaDimensions.LOADER_SLOT,
	"lead_connector": "atari_sio",
	"lead_length": 1.2,
	"media_anchor": "DiskAnchor",
	"lever_node": "DoorLatchPivot",
	"lever_axis": Vector3(0, 0, 1),
	"lever_closed_deg": -90.0,
	"led_node": "ActivityLED",
	"swap_live": true,
	"one_drive": true,
	"body": "atari_1050",
	"lead_anchor": "SioAnchor1",
	"lead_sockets": ["SioAnchor1", "SioAnchor2"],
	"lead_chain": true,
}


const BOOT := {
	"atari800|atari_1050": {
		"roms": ["host", "expansion_media:atari_1050"],
	},
	"atari800|atari_1010": {
		"roms": ["host", "expansion_media:atari_1010"],
	},
	"atari800|atari_1050|atari_1010": {
		"roms": ["host", "expansion_media:atari_1050", "expansion_media:atari_1010"],
	},
}
