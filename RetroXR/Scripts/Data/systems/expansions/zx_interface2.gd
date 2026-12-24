## Sinclair ZX Interface 2 -- two joystick ports and a ROM cartridge slot on the ZX
## Spectrum's expansion edge.
##
## It slides onto the mainboard's edge behind the computer (row `socket` "zx_edge":
## RetroSystemModelZxSpectrum places it). On, the computer has the two DE-9 joystick ports
## (RetroSystemModelZxSpectrum.on_units_changed); a 16K cartridge (.rom, MediaForm.KIND_CART)
## stands in its slot, the slot's door up behind it, and replaces the computer's own ROM at
## power-on. Fuse opens no raw cartridge image, so it is handed a snapshot made from one
## (ZxCartridge). A cartridge comes before a tape in the recorder, as on the real one.
extends RefCounted

const ID := "zx_interface2"

const ROW := {
	"label": "ZX Interface 2",
	"host": "zxspectrum",
	"media": "zxspectrum",
	"media_kinds": [MediaForm.KIND_CART],
	"mount": ExpansionDefs.MOUNT_ABOVE,
	"socket": "zx_edge",
	# RetroXR-models sinclair/zx-spectrum/interface-2: its GLB's bounds.
	"size": Vector3(0.1186, 0.02985, 0.08903),
	"loader": MediaDimensions.LOADER_NONE,
	"body": "zx_interface2",
	# The slot's door swings up and back on its hinge while a cartridge is in.
	"lever_node": "DoorPivot",
	"lever_axis": Vector3(1, 0, 0),
	"lever_closed_deg": -100.0,
}


const BOOT := {
	"zxspectrum|zx_interface2": {"roms": ["expansion_media:zx_interface2"]},
	"zxspectrum|zx_interface2|zxspectrum_recorder": {
		"roms": ["expansion_media:zx_interface2", "expansion_media:zxspectrum_recorder"],
	},
}
