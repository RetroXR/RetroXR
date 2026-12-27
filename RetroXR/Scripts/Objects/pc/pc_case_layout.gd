## PcCaseLayout — where the parts of a modular PC sit: the seats on the case, and the sockets on a board.
##
## All of it is ARITHMETIC in two frames, kept here so it can be tested and so a detailed model
## changes numbers, not logic:
##
##   case  the tower's own (docs/dev/pc.md): x across (the removable panel is on -X), y up from the
##         floor 0..0.42, z front-to-back with the FRONT at +Z, the back panel at z = -0.22.
##   board the board's own: its PCB is the XZ plane with the components on +Y; X is its long side
##         (0.22 m), Z its depth (0.24 m, the back panel's side is -Z).
##
## The board stands against the case's +X wall, its components facing -X, the open side: board +Y is
## case -X, board X is case up, board Z stays case Z. The processor and the memory fill its +X half
## (case: the top), the card slots its -X half, so the cards' brackets line up down the back panel.
class_name PcCaseLayout
extends RefCounted

# ── the case ────────────────────────────────────────────────────────────────────────────────

const CASE_HALF_X := 0.095
const CASE_HEIGHT := 0.42
const CASE_BACK_Z := -0.22
const CASE_FRONT_Z := 0.229

## Where the board's middle stands, and the turn that stands it up on the +X wall.
## z: the board stands 14 mm IN from the back wall (its outer face is -0.22), and its connectors and the cards' brackets are at the floor of a
## pocket in the back (RetroXR-models generic/pc-case, SLOTS and IO), as on a real case: a bracket's folded end, screwed to a ledge in there,
## then ends level with the back. The board is 0.24 deep, its middle 0.12 in from its back edge.
const BOARD_AT := Vector3(0.083, 0.20, -0.0875)
const BOARD_BASIS := Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1))

## The removable side panel's box, in the panel's own frame (a PortCover: outer face +Y), and where its
## middle is in the case with its outer face toward -X.
const PANEL_SIZE := Vector3(0.435, 0.004, 0.415)
const PANEL_AT := Vector3(-0.0965, 0.21, 0.0)
const PANEL_BASIS := Basis(Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, -1, 0))

## Bay seats (the drive's middle; its front is +Z). A drive's own faceplate stands 1 mm PROUD of the case's front (0.229), as a card's
## bracket stands out of the back: flush with it (the seats used to put the front plate exactly on 0.229) the two faces z-fought.
const BAYS := {
	"cd": Vector3(0.0, 0.3635, 0.132),
	"floppy525": Vector3(0.0, 0.322, 0.130),
	"floppy35": Vector3(0.0, 0.242, 0.1525),
}
## The spare bay in the front's gap between the 5.25 inch bay and the 3.5 inch one: a second CD-ROM or floppy drive. A drive's front
## stands EXTRA_FRONT_Z (a little proud of the case's fascia, which is solid there), so its seat's depth follows the drive's own.
const EXTRA_BAY_Y := 0.278
const EXTRA_FRONT_Z := 0.2315
const EXTRA_KINDS: Array[String] = ["cd", "floppy35", "floppy525"]

## The two hard disk bays, low in the case under the board's front edge.
const HDD_BAYS: Array[Vector3] = [Vector3(0, 0.030, 0.150), Vector3(0, 0.062, 0.150)]


## Where the spare bay's seat is for a drive `depth` metres deep (its middle; the front plate is 3 mm thick).
static func extra_bay_at(depth: float) -> Vector3:
	return Vector3(0.0, EXTRA_BAY_Y, EXTRA_FRONT_Z - 0.003 - depth * 0.5)


static func board_transform() -> Transform3D:
	return Transform3D(BOARD_BASIS, BOARD_AT)


static func panel_transform() -> Transform3D:
	return Transform3D(PANEL_BASIS, PANEL_AT)


# ── a board ─────────────────────────────────────────────────────────────────────────────────

## The top of a board's PCB, where a socket stands.
const PCB_TOP := 0.0008
## Card slots: pitch along the board's X, at this depth (the connector's middle; the bracket is 0.06 behind it).
const SLOT_PITCH := 0.0203
const SLOT_X0 := -0.105
## An ISA card's parts are on its +X side and a PCI card's on its -X side, so a PCI slot stands over from where an ISA one would,
## as on a real board: both brackets then fill their own place in the back wall, and an ISA card beside a PCI one clears it.
const PCI_SHIFT := 0.0136
const SLOT_Z := -0.06
## Memory slots, in the +X half: pitch along X, the stick's long side along Z.
const RAM_PITCH := 0.013
const RAM_X0 := 0.098
const RAM_Z := 0.0
## The processor socket, between the two.
const CPU_AT := Vector3(0.020, 0.0, -0.030)


static func cpu_socket_at() -> Vector3:
	return Vector3(CPU_AT.x, PCB_TOP, CPU_AT.z)


static func card_slot_at(i: int, bus: String) -> Vector3:
	return Vector3(SLOT_X0 + SLOT_PITCH * float(i) + (PCI_SHIFT if bus == "pci" else 0.0), PCB_TOP, SLOT_Z)


static func ram_slot_at(i: int) -> Vector3:
	return Vector3(RAM_X0 - RAM_PITCH * float(i), PCB_TOP, RAM_Z)


## A memory stick's long side is X in its own frame and a slot's is Z: a quarter turn about Y.
static func ram_basis() -> Basis:
	return Basis(Vector3.UP, PI * 0.5)
