## Atari SF354 -- the 520ST's single-sided 3.5-inch disk drive, on its 14-pin cable.
##
## The plain 520ST has no drive of its own, so this is the machine's drive A: a disk (.st,
## .msa, .dim, .stx, .ipf: the game's 3.5-inch kind) slides into its slot and its eject button
## (the body's EjectButton, 5 mm straight in) sends it out. Its cable is loose, the same plug
## at both ends: IN on the drive's back to the computer's Floppy Disk. A disk changed while the
## computer runs goes to hatari through its disk control (`swap_live`).
##
## OUT, the socket for a second drive, is drawn (OutAnchor) and takes nothing: hatari's core
## has no way to be given a disk in drive B alone. UNVERIFIED: nothing lights the BUSY lamp;
## the core does not use the libretro LED interface.
extends RefCounted

const ID := "atari_sf354"

const ROW := {
	"label": "Atari SF354 Disk Drive",
	"host": "atarist",
	"media": "atarist",
	"media_kinds": [MediaForm.KIND_FLOPPY],
	"mount": ExpansionDefs.MOUNT_LEAD,
	# RetroXR-models atari/520st/disk-drive: 142 wide, 62.1 high, 248.1 deep.
	"size": Vector3(0.142, 0.0621, 0.2481),
	"loader": MediaDimensions.LOADER_SLOT,
	"lead_connector": "atari_st_floppy",
	"lead_length": 0.9,
	"lead_color": Color(0.58, 0.57, 0.52),
	"media_anchor": "DiskAnchor",
	"led_node": "BusyLED",
	"eject_travel": 0.005,
	"swap_live": true,
	"one_drive": true,
	"body": "atari_sf354",
	"lead_anchor": "InAnchor",
	"lead_sockets": ["InAnchor"],
}


const BOOT := {
	"atarist|atari_sf354": {"roms": ["expansion_media:atari_sf354"]},
}
