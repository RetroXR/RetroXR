## Nintendo 64DD development unit -- the retail drive in the dev kit's shell.
##
## Same footprint, same bay, same launch: the difference is the case a
## developer's unit came in, so this row shares the retail unit's geometry and
## boot recipe and paints only the lip round the slot. See nintendo_64dd.gd.
##
## Now the retail row's "dev" VARIANT (2026-12-14): this row stays only so the rooms
## that saved one still find it, and is offered on no card (`unlisted`).
extends RefCounted

const ID := "nintendo_64dd_dev"

const _RETAIL := preload("res://Scripts/Data/systems/expansions/nintendo_64dd.gd")

const ROW := {
	"label": "Nintendo 64DD (Development Unit)",
	"host": "n64",
	"media": "n64dd",
	"mount": ExpansionDefs.MOUNT_BELOW,
	"size": _RETAIL.SHELL_SIZE,
	"seat_y": _RETAIL.DECK_Y,
	"loader": MediaDimensions.LOADER_SLOT,
	"shell": _RETAIL.SHELL,
	"shell_lods": _RETAIL.SHELL_LODS,
	"lever_node": _RETAIL.DOOR_NODE,
	"lever_axis": Vector3.RIGHT,
	"lever_closed_deg": _RETAIL.DOOR_IN_DEG,
	"cover_socket": _RETAIL.COVER_SOCKET,
	"shell_paint": _RETAIL.DEV_PAINT,
	"unlisted": true,
}

const BOOT := {
	"n64|nintendo_64dd_dev": _RETAIL.BOOT["n64|nintendo_64dd"],
}
