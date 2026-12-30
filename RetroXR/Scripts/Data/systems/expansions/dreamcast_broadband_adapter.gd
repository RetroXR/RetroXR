## Broadband Adapter (HIT-0400) — the Dreamcast's 10/100 Ethernet unit, in place of
## the Modem Adapter in the bay at the console's right rear.
##
## One of the expansion units; see ExpansionCatalog for how a unit file is
## assembled into the catalog, and expansion_defs.gd for the MOUNT_* values.
extends RefCounted

const ID := "dreamcast_broadband_adapter"

# The same housing as the modem's (dreamcast_modem.gd), with an RJ45 under LAN where
# the modem has its RJ11: the player takes the modem out of the bay and pushes this
# in. Same socket, same size. (The Japanese box reads HIT-0401; the unit inside is
# labelled HIT-0400, and no difference between the two is known.)
#
# What seating it does is ForcedCoreOptions.ethernet_adapter: flycast emulates the
# Broadband Adapter instead of the modem (reicast_emulate_bba) and its port is the
# frontend's link bus (reicast_bba_link, our fork's), protocol "ethernet" on port 4
# (`ethernet_port`, past the four controller sockets, as on a GameCube): an
# EthernetCable from it to a hub puts the console on a LAN (EthernetBus,
# docs/dev/ethernet-lan.md "The Dreamcast").
#
# `jack` is where the real unit's RJ45 is: in its rear end, under LAN, its face 0.6
# in, the latch slot down -- in the unit's frame, which is the middle of its bounds:
# 4.76 mm outboard of it, 6.5 up, 55.13 behind. +Z out of the mouth (toward the
# console's back), +Y the latch's side (down): half a turn about X.
const ROW := {
	"label": "Broadband Adapter",
	"host": "dreamcast",
	"media": "",
	"mount": ExpansionDefs.MOUNT_ABOVE,
	"socket": "dreamcast_bay",
	"size": Vector3(0.02894, 0.04485, 0.11185),
	"loader": MediaDimensions.LOADER_NONE,
	"shell": "res://imported-assets/consoles/dreamcast/dreamcast_broadband_adapter.glb",
	"ethernet_port": 4,
	"jack": Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, -1)),
		Vector3(0.00476, 0.0065, -0.05513)),
}


const BOOT := {}
