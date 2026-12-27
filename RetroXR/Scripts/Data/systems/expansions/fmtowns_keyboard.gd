## Fujitsu FMT-KB105 -- the FM TOWNS' keyboard, a unit on its lead.
##
## 117 keys, 466 x 37 x 204 mm (RetroXR-models fujitsu/fmtowns/keyboard). Its cord is fixed to it and ends in
## a round 8-way plug that goes in KEYBOARD on the computer's front (connector "fmtowns_keyboard_plug",
## RetroSystemModelFmTowns20F). Each cap is a key (UnitKeyboard, row `keyboard`). None locks down.
##
## The cord's length is assumed, 1.2 m.
extends RefCounted

const ID := "fmtowns_keyboard"

const ROW := {
	"label": "FM TOWNS Keyboard (FMT-KB105)",
	"host": "fmtowns",
	"mount": ExpansionDefs.MOUNT_LEAD,
	"size": Vector3(0.466, 0.037, 0.204),
	"loader": MediaDimensions.LOADER_NONE,
	"lead_connector": "fmtowns_keyboard_plug",
	"lead_length": 1.2,
	"lead_anchor": "CordAnchor",
	"lead_color": Color8(38, 39, 41),
	"body": "fmtowns_keyboard",
	"keyboard": "fmtowns",
}


const BOOT := {}
