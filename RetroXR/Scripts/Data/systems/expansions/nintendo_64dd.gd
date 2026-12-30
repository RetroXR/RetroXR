## Nintendo 64DD — the drive the console stands on.
##
## One of the eleven expansion units; see ExpansionCatalog for how a unit file
## is assembled into the catalog, and expansion_defs.gd for the MOUNT_* values.
class_name Nintendo64DD
extends RefCounted

const ID := "nintendo_64dd"

# The one that started this. It bolts to the N64's underside through the
# expansion port behind the hatch in the floor. Cartridge in the N64, disk in
# the drive, and the two are loaded together as one title.
#
# 260 x 190 mm — the SAME footprint as the console, which is the point: the
# drive was built to disappear under an N64 and read as one machine, so a
# flush stack is right and an overhang is not. 81.4 mm tall to the tips of its
# locating pins, a little more than the console's own 73.
#
# It was 300 x 110 x 260 before, sized against the 300 x 100 x 250 placeholder
# box every console used to wear. Once the N64 got a case of its own the drive
# was suddenly 40 mm wider and 70 mm deeper than the thing standing on it.
const ROW := {
	"label": "Nintendo 64DD",
	"host": "n64",
	"media": "n64dd",
	"mount": ExpansionDefs.MOUNT_BELOW,
	"size": SHELL_SIZE,
	"seat_y": DECK_Y,
	"loader": MediaDimensions.LOADER_SLOT,
	"shell": SHELL,
	"shell_lods": SHELL_LODS,
	# The slot's sprung door swings in while a disk is in the drive.
	"lever_node": DOOR_NODE,
	"lever_axis": Vector3.RIGHT,
	"lever_closed_deg": DOOR_IN_DEG,
	"cover_socket": COVER_SOCKET,
	"variants": VARIANTS,
}

## The drive as it comes and the development unit, held on the card (2026-12-14). The
## development unit is the retail drive with the lip round its disk slot in blue (the
## new-in-box kit Rerez photographed in 2021, archive.org/details/N64DD); it was a row of
## its own (nintendo_64dd_dev, still read from saved rooms) until the owner asked for it
## as a variant. Swatches sRGB: the case's charcoal, the lip's blue as photographed.
const VARIANTS: Array = [
	{"id": "retail", "label": "Retail", "color": Color8(48, 49, 51)},
	{"id": DEV_VARIANT, "label": "Development Unit", "color": Color8(40, 58, 160),
		"shell_paint": DEV_PAINT},
]
const DEV_VARIANT := "dev"
## The lip round the slot and its door, and the pad beside it, by the shell's material names.
const DEV_PAINT := {"DD_Fascia": Color8(40, 58, 160), "DD_Pad": Color8(40, 58, 160)}

## The shell's true bounds: the fit is per axis, so a rounded figure stretches it.
const SHELL_SIZE := Vector3(0.260218, 0.0814, 0.190182)
## The drive's deck, where the N64's feet rest: the shell's DeckSeat, 71.09 mm over the
## floor, so 10.3 mm under the top of its box. The box's top is the tips of the four
## locating pins, which go up into the N64's feet as on the real pair.
const DECK_Y := 0.07109 - 0.0814 * 0.5

## The opening in the N64's floor the drive's EXT plug goes up into. It has a
## cover of its own, and the console only stands on the drive once it is off.
const COVER_SOCKET := "n64_ext"

## RetroXR-models' own drive (nintendo/n64/64dd), its three unbranded mobile levels
## (Tools/glb/prepare_n64_hardware.py).
const SHELL := "res://imported-assets/consoles/nintendo_64dd/n64dd_drive.glb"
const SHELL_LODS: Array = [
	["res://imported-assets/consoles/nintendo_64dd/n64dd_drive_lod1.glb", 1.6],
	["res://imported-assets/consoles/nintendo_64dd/n64dd_drive_lod2.glb", 3.2],
]
const DOOR_NODE := "SlotDoorPivot"
const DOOR_IN_DEG := 90.0
## RetroXR-models' disk (nintendo/n64/64dd-disk), its debranded first mobile
## level in the floppy frame (Tools/glb/prepare_64dd_disk.py). It carries the
## retail gray; a development disk is repainted in DISK_DEV_COLORS.
const DISK_MODEL := "res://imported-assets/carts/nintendo_64dd/n64dd_disk.glb"

## The development disk's colors, sRGB, from the model's colors.json (its
## "dev_blue" edition: a blue case, a khaki shutter). Each of the model's
## plastics follows one of the two: the case and its smooth parts (the
## sides, the marks), the shutter and the symbols molded in it.
const DISK_DEV_COLORS := {"shell": Color8(44, 52, 172), "shutter": Color8(100, 84, 60)}
const DISK_PLASTICS := {"DDD_Case": "shell", "DDD_CaseSmooth": "shell", "DDD_Shutter": "shutter",
	"DDD_ShutterMolded": "shutter"}
## The retail shutter's gray, sRGB: what the symbols' texture is drawn in, their floors darker.
const DISK_RETAIL_SHUTTER := Color8(110, 110, 112)

## Development disks were blue; retail ones grey. Dumps of the dev disks are
## named by their system-area strings (DDDiskD-DMTJ0-0, NUD-TEST-JPN) rather
## than by a title, which is what these match. "Randnet" alone is retail.
const _DEV_DISK_MARKS: Array[String] = [
	"dddiskd", "nud-", "drdj", "dmtj", "(dev)", "development", "blue disk", "devkit", "dev kit",
]


static func is_dev_disk(rom_path: String) -> bool:
	var stem := rom_path.get_file().get_basename().to_lower()
	for mark in _DEV_DISK_MARKS:
		if stem.contains(mark):
			return true
	return false


## Paints a disk model in the development disk's colors: each of its plastics
## gets its own copy of its material, recolored, so the shared imported one (and
## every retail disk) keeps the gray. Returns how many surfaces were painted.
static func paint_dev_disk(model: Node) -> int:
	var painted := 0
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s) as BaseMaterial3D
			if mat == null or not DISK_PLASTICS.has(mat.resource_name):
				continue
			var own := mat.duplicate() as BaseMaterial3D
			var color: Color = DISK_DEV_COLORS[DISK_PLASTICS[mat.resource_name]]
			if own.albedo_texture != null:
				# The texture already holds the retail gray, so only the difference is painted on.
				color = (color.srgb_to_linear() / DISK_RETAIL_SHUTTER.srgb_to_linear()).linear_to_srgb()
			own.albedo_color = color
			mi.set_surface_override_material(s, own)
			painted += 1
	return painted


# VERIFIED against mupen64plus-libretro-nx source. Two quite different cases,
# which is why this row is the only one with a second core:
#
#   CART + EXPANSION DISK (F-Zero X Expansion Kit) — NOT PROPERLY SUPPORTED
#   YET, and the reason the `subsystem` entry below exists. The core is handed
#   the CARTRIDGE and looks for the disk itself, by the cart's FULL filename
#   plus ".ndd" in the SAME directory ("F-Zero X (Japan).z64.ndd", not
#   "F-Zero X (Japan).ndd"). That only works if the two files were arranged
#   for it in advance. A real library has the cart in the n64 roms dir and the
#   disk in the n64dd one, under its own name, and no arrangement of physical
#   objects in the room can change where a file lives. Staging a copy is not
#   the answer either: the rule needs file A and file A+".ndd" side by side,
#   so whichever directory you pick, a 64 MB disk gets copied per launch — on
#   Quest, before the game starts — and DirAccess has no hardlink API to make
#   it free. The core's own comment calls the sidecar "Workaround for broken
#   subsystem on static platforms"; a second workaround stacked on it is the
#   wrong direction. So this case boots the cartridge and RetroSystem WARNS,
#   by name, that the drive will be ignored — which beats a cart that boots
#   fine and looks correct, where the only tell is a missing 64DD line on the
#   title screen. retro_load_game_special is sound in the core for num_info==2
#   and is the mechanism this wants.
#
#   DISK ONLY (Mario Artist, Kyojin no Doshin) — the core is handed the .ndd
#   and no cartridge. The row names no core for that case (see
#   core_only_with_host): the machine takes whichever N64 core the player is
#   on, and both take a bare disk. parallel_n64 always could; mupen64plus_next
#   does as of the retroXR fork in core_sources.gd (tag
#   retroxr-mupen64plus-next-libretro-v1, plain and _gles3), which detects a
#   disk at load and issues DISK_OPEN rather than the M64CMD_ROM_OPEN that
#   made is_valid_rom() refuse one. Measured on the fork 2026-09-03 with
#   Mario Artist - Paint Studio: 1222 frames, IPL animation to 64DD logo to
#   title to gallery. The stock build refuses the same disk at 0 frames.
#
# Either way the IPL is the core's business: it ignores any path handed to it
# and reads <system>/Mupen64plus/IPL.n64 unconditionally.
const BOOT := {
	"n64|nintendo_64dd": {
	"core": "mupen64plus_next",
	# The buildbot names this core differently per platform -- plain for Windows,
	# only _gles2/_gles3 for Android -- so the desktop name does not exist on a
	# Quest at all, and pinning it there resolved a machine to a core that could
	# never be installed. Same `android` override CoreRecommendations uses.
	"android": "mupen64plus_next_gles3",
	"core_only_with_host": true,
	"roms": ["host", "expansion:nintendo_64dd"],
	"sidecar": ".ndd",
	# Verified at source: libretro.c declares dd_roms[] as { "Disk", "Cartridge" }
	# with ident "ndd" (the desc is "N64 Disk Drive"). Disk FIRST — the reverse
	# of `roms` above, which is a preference order and not a pairing.
	"subsystem": {"ident": "ndd",
		"roms": ["expansion:nintendo_64dd", "host"]},
},
}
