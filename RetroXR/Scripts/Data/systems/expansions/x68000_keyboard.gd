## Sharp X68000 keyboard -- the computer's own flat keyboard, a unit on its captive coiled lead.
##
## The lead's 7-pin mini-DIN goes in KEYBOARD at the computer's foot (connector
## "x68000_keyboard_plug", RetroSystemModelSharpX68000's KeyboardAnchor). Each cap is a key
## (UnitKeyboard, row `keyboard`): typed, it goes to the computer the lead is plugged into and only
## while that computer is on. Seven keys carry a lamp.
##
## It is spawned from the X68000 card: the computer does not come with one.
extends RefCounted

const ID := "x68000_keyboard"

const ROW := {
	"label": "X68000 Keyboard",
	"host": "x68000",
	"mount": ExpansionDefs.MOUNT_LEAD,
	# RetroXR-models sharp/x68000/keyboard: Sharp's own 463 x 196, its caps' tops 34 over the table.
	"size": Vector3(0.463, 0.034, 0.196),
	"loader": MediaDimensions.LOADER_NONE,
	"lead_connector": "x68000_keyboard_plug",
	"lead_length": 1.2,
	"lead_anchor": "CableAnchor",
	"lead_color": Color8(126, 121, 110),
	"body": "x68000_keyboard",
	"keyboard": "x68000",
}


const BOOT := {}
