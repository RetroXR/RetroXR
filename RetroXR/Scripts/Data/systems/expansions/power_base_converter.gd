## Power Base Converter — lets a Genesis take a Master System cartridge.
##
## Sega's MODEL No. 1620 (North America, 1989; molded on its underside), the
## Mega Adaptor in Japan and the Master System Converter in Europe. The real one
## sits on the Genesis Model 1's dome, its tongue in the cartridge slot, with a
## Master System cartridge slot under a dust flap on its roof, a Sega Card slot
## in its front and a PAUSE key. The row's box is a stand-in that stands on the
## console's roof; the xenu.powerbase mod dresses it in the real shell
## (RetroXR-models sega/genesis/power-base-converter: 186 x 63 x 183 mm) and
## gives it a `connector`, so the tongue goes into the slot as a cartridge does.
## The card slot and PAUSE are drawn, not wired (docs/dev/expansion-carts.md).
##
## One of the expansion units; see ExpansionCatalog for how a unit file is
## assembled into the catalog, and expansion_defs.gd for the MOUNT_* values.
extends RefCounted

const ID := "power_base_converter"

# Also into the cartridge slot, on top -- but unlike the 32X it runs no
# program of its own. It exists so a Master System cartridge fits a Genesis
# slot at all; the core sees the cartridge the same way it would if the
# console had booted straight into Master System mode, so no launch recipe
# is needed beyond naming the core. card must be forced to genesis: the
# default fallback in card_systemid is the unit's OWN media systemid, which
# is mastersystem, and a player who owns a Genesis is not looking on the
# Master System card for the thing that lets a Genesis take a Master System
# cartridge.
const ROW := {
	"label": "Power Base Converter",
	"host": "genesis",
	"media": "mastersystem",
	"mount": ExpansionDefs.MOUNT_CARTRIDGE,
	"size": Vector3(0.17, 0.045, 0.125),
	"loader": MediaDimensions.LOADER_NONE,
	"card": "genesis",
}


const BOOT := {
	# UNVERIFIED. The converter passes the cartridge through unmodified; the
	# same core that already runs a bare Master System sees the same cartridge.
	"genesis|power_base_converter": {
		"core": "genesis_plus_gx",
		"roms": ["expansion:power_base_converter"],
	},
}
