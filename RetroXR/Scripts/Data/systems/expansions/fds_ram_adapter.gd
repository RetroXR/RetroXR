## Famicom Disk System RAM Adapter (HVC-023) -- the half of the Disk System that goes into the
## Family Computer's cartridge slot.
##
## One of the expansion units; see ExpansionCatalog for how a unit file is assembled into the
## catalog, and expansion_defs.gd for the MOUNT_* values.
extends RefCounted

const ID := "fds_ram_adapter"

# The real Disk System is two boxes and a cord: the drive (HVC-022, the `fds` unit) that the
# Famicom stands on, and this adapter, whose leg is the lower end of a Famicom cartridge and goes
# into the console's slot like one. Its body lies over the console's deck; a cord from its back
# goes to the RAM socket on the drive's back. The adapter carries the BIOS, the 32 KiB of RAM a
# disk's program loads into and the extra sound channel; the drive only reads the disk.
#
# So the machine is a Famicom with BOTH: the adapter in its slot and the drive under it. That is
# the BOOT key below, which lives here because this is the unit that makes a Famicom a Disk
# System. A Famicom on the drive alone keeps playing its own cartridges, and the adapter with no
# drive has nothing to read. The cord IS drawn (`lead_to`, UnitLead): from the boot on the
# adapter's back (its CableAnchor) to a plug that seats in the drive's RAM socket (the `fds` row's
# `lead_socket`, at its shell's RamAdapterAnchor). It is only drawn: seating it joins nothing,
# the console standing on the drive with the adapter in its slot is what makes the machine.
#
# An NES on the drive (`fds`'s own "nes|fds" row) stays as it was: it is the game's stand-in for
# the Disk System from before the Famicom was a system of its own, and saves have it.
#
# The cartridge slot takes it as it takes the Super Game Boy (MOUNT_CARTRIDGE), and `connector`
# is where a Famicom cartridge's middle would be on it, in the shell's frame: the console's own
# cartridge seat then puts the leg's tip on the slot's floor, as a game's bottom edge, and the
# body over the deck. The shell's true bounds (FdsRamAdapterPrimitive, after the RetroXR-models
# model): 122 wide, 52.5 tall with the leg, 120 deep from the front face to the cord boot's end;
# the bounds' middle is 26.25 up and 7.6 behind the leg's middle (its front face is 52.4 in front
# of the leg, the boot's end 67.6 behind).
const SIZE := Vector3(0.122, 0.0525, 0.120)
const MIDDLE := Vector3(0.0, 0.02625, -0.0076)
## Half the game's Famicom cartridge (MediaDimensions.CART_SIZES "famicom", 70 tall) up the leg.
const CONNECTOR := Vector3(0.0, 0.035, 0.0) - MIDDLE
const SHELL := "res://Scenes/Objects/expansions/fds_ram_adapter_primitive.tscn"

const ROW := {
	"label": "Disk System RAM Adapter",
	"host": "famicom",
	"mount": ExpansionDefs.MOUNT_CARTRIDGE,
	"size": SIZE,
	"shell": SHELL,
	"connector": CONNECTOR,
	"loader": MediaDimensions.LOADER_NONE,
	# Offered beside the drive, on the Disk System's card: that is where a hand reaches for
	# the half of the Disk System it is missing.
	"card": "fds",
	# Its cord to the drive's back. 0.8 m is an ESTIMATE: no measurement of the cord was found.
	"lead_to": "fds",
	"lead_connector": "fds_ram",
	"lead_length": 0.8,
}


const BOOT := {
	# The Disk System on a Famicom: the disk in the drive is the content, on fceumm as the NES
	# stand-in's row has it (disksys.rom from the system folder). UNVERIFIED as that row is.
	"famicom|fds|fds_ram_adapter": {"core": "fceumm", "roms": ["expansion:fds"]},
}
