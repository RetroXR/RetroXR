## NEC PC-9800 series keyboard -- the PC-9801RX2's own keyboard, a unit on its lead.
##
## 106 keys, 435 x 34 x 180 mm (RetroXR-models nec/pc98/keyboard). Its cord is fixed to it and ends in an
## 8-pin mini-DIN that goes in the KEYBOARD jack on the computer's front (connector
## "pc98_keyboard_plug", RetroSystemModelPc9801Rx2's KeyboardAnchor). Each cap is a key (UnitKeyboard,
## row `keyboard`). CAPS locks down with its lamp lit.
##
## The coiled cord is drawn as the game's straight lead, 1.2 m (assumed).
extends RefCounted

const ID := "pc98_keyboard"

const ROW := {
	"label": "PC-9800 Series Keyboard",
	"host": "pc98",
	"mount": ExpansionDefs.MOUNT_LEAD,
	"size": Vector3(0.435, 0.034, 0.18),
	"loader": MediaDimensions.LOADER_NONE,
	"lead_connector": "pc98_keyboard_plug",
	"lead_length": 1.2,
	"lead_anchor": "CordAnchor",
	"lead_color": Color8(138, 140, 140),
	"body": "pc98_keyboard",
	"keyboard": "pc98",
}


const BOOT := {}
