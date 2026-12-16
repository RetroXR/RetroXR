## Commodore Amiga 1000 keyboard -- the A1000's own keyboard, a unit on its coiled lead.
##
## The A1000's keyboard is not in its case: it lives in the garage under the computer's
## front and plugs into KYBD, the 4P4C jack at the right of the back panel (connector
## "amiga1000_keyboard_plug", RetroSystemModelAmiga1000's KeyboardAnchor, where
## RetroXR-models commodore/amiga1000/console puts it). Each cap is a key (UnitKeyboard,
## row `keyboard`): typed, it goes to the computer the lead is plugged into, as the desk's
## own keyboard does, and only while that computer is on. CAPS LOCK latches with its lamp
## lit, as PUAE flips it. Its legs (LegLeftPivot / LegRightPivot) are drawn folded.
##
## The coiled cord is drawn as the game's straight lead, 1.2 m (the real one's stretch).
## The A1000 does not come with one: it is spawned from the Amiga card.
extends RefCounted

const ID := "amiga1000_keyboard"

const ROW := {
	"label": "Amiga 1000 Keyboard",
	"host": "amiga",
	"mount": ExpansionDefs.MOUNT_LEAD,
	# RetroXR-models commodore/amiga1000/keyboard: its GLB's bounds, 406 x 38.8 x 158.
	"size": Vector3(0.406, 0.0388, 0.158),
	"loader": MediaDimensions.LOADER_NONE,
	"lead_connector": "amiga1000_keyboard_plug",
	"lead_length": 1.2,
	"lead_anchor": "KeyboardJackAnchor",
	# The coiled cord comes off at both ends (a 4P4C at each): the keyboard's own jack takes
	# one, KYBD the other (UnitLead's cable). The jack's latch slot is under its opening.
	"lead_sockets": ["KeyboardJackAnchor"],
	"lead_socket_roll_deg": 180.0,
	"body": "amiga1000_keyboard",
	"keyboard": "amiga1000",
}


const BOOT := {}
