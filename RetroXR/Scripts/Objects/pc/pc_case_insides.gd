## PcCaseInsides — what a modular PC's case holds of its own: the bare steel chassis with its drive cage, the power supply, and the cables.
##
## Three models of RetroXR-models' generic/pc-case (imported-assets/pc_parts/pc_chassis, pc_power_supply, pc_cables: brought here by that
## repo's common/boardkit/export_retroxr.py, never edited here), all in the CASE's own frame, so nothing is placed: a node stands where the
## seats of PcCaseLayout and the headers of the boards need it.
##
## The cables are one node each and are drawn with what they join: a drive's ribbon and power lead are there while it and a board are
## seated. They are models, not the room's VerletRope cords: nothing in the case moves them, and nobody plugs them.
## None of it is seen while the case is shut, so none of it is drawn then (set_shut).
class_name PcCaseInsides
extends Node3D

const CHASSIS := "pc_chassis"
const SUPPLY := "pc_power_supply"
const CABLES := "pc_cables"
## The leads that hang in the case whatever is in it: the supply's spare ones and the fan's.
const ALWAYS: Array[String] = ["Spare"]
## The board's power lead, by the board: the two six-way plugs of an AT supply, or an ATX one's twenty.
const BOARD_POWER := {"board_486": "PowerBoard486", "board_p5": "PowerBoardP5", "board_p6": "PowerBoardP6"}
## The boards an ATX supply starts; any other is an AT machine, whose mains switch is on the front at the end of a cable.
const ATX_BOARDS: Array[String] = ["board_p6"]
## The floppy bays in the order the cable meets them, top to bottom: seat -> what its place is called in a cable's name. The spare bay's
## place depends on the drive in it (floppy_place).
const FLOPPY_SEATS: Array[String] = ["Floppy525Bay", "ExtraBay", "Floppy35Bay"]

var _cables: Dictionary = {}             # cable -> its three levels
var _drawn: Array[String] = []


func _init() -> void:
	name = "Insides"


func _ready() -> void:
	for model: String in [CHASSIS, SUPPLY, CABLES]:
		var root := Node3D.new()
		root.name = {CHASSIS: "Steel", SUPPLY: "PowerSupply", CABLES: "Cables"}[model]
		add_child(root)
		for level in PcPartLook.LEVEL_ENDS.size():
			PcPartLook.add_level(root, model, level)
		if model != CABLES:
			continue
		for n: Node in root.get_children():
			var mi := n as MeshInstance3D
			if mi == null:
				continue
			var cable := base_name(str(mi.name))
			mi.visible = false
			if not _cables.has(cable):
				_cables[cable] = []
			(_cables[cable] as Array).append(mi)
	print("[PcModular] the case's insides: %d cables to draw from" % _cables.size())


## A level's mesh is called `<cable>_<level>` past the closest one.
static func base_name(node_name: String) -> String:
	for level in range(1, PcPartLook.LEVEL_ENDS.size()):
		if node_name.ends_with("_%d" % level):
			return node_name.left(-2)
	return node_name


func set_shut(shut: bool) -> void:
	visible = not shut


func has_cable(cable: String) -> bool:
	return _cables.has(cable)


## The cables drawn now, in name order.
func drawn() -> Array[String]:
	return _drawn


## Draw the cables what is seated needs. `seated`: seat name -> part id.
func show_for(seated: Dictionary) -> void:
	var want := cables_for(seated)
	for cable: String in want:
		if not _cables.has(cable):
			push_warning("[PcModular] no cable %s in the model: %s has none" % [cable, seated])
	want = want.filter(func(c: String) -> bool: return _cables.has(c))
	if want == _drawn:
		return
	for cable: String in _cables:
		for mi: MeshInstance3D in _cables[cable]:
			mi.visible = want.has(cable)
	_drawn = want
	print("[PcModular] cables: %s" % ", ".join(want))


## Which cables a set of seated parts has, by name. A drive with no board has nothing to be joined to, and no power lead either: the
## supply's leads are put on once there is a machine.
static func cables_for(seated: Dictionary) -> Array[String]:
	var out: Array[String] = []
	out.append_array(ALWAYS)
	var board := str(seated.get("BoardSeat", ""))
	if board.is_empty():
		return out
	out.append("PanelLeads")
	if BOARD_POWER.has(board):
		out.append(BOARD_POWER[board])
	if not ATX_BOARDS.has(board):
		out.append("MainsSwitch")
	var kind := func(seat: String) -> String:
		return str(PcPartCatalog.field(str(seated.get(seat, "")), "kind", ""))
	# The CD-ROMs are on the second IDE header, the disks on the first; a second drive hangs on the same ribbon.
	var cd: bool = kind.call("CdBay") == "cd"
	var cd2: bool = kind.call("ExtraBay") == "cd"
	if cd:
		out.append_array(["IdeCd", "PowerCd"])
	if cd2:
		out.append_array(["IdeHopCdX" if cd else "IdeCdX", "PowerCdX"])
	var low: bool = kind.call("HddBay0") == "hdd"
	var high: bool = kind.call("HddBay1") == "hdd"
	if high:
		out.append_array(["IdeHdd1", "PowerHdd1"])
	if low:
		out.append_array(["IdeHopHdd" if high else "IdeHdd0", "PowerHdd0"])
	# One floppy cable for all: straight to the first drive, on from each to the next. The crossed wires are before the last one.
	var places: Array[String] = []
	for seat: String in FLOPPY_SEATS:
		var place := floppy_place(seat, kind.call(seat))
		if not place.is_empty():
			places.append(place)
			out.append("Power" + place)
	for i in places.size():
		if i == 0:
			out.append(("Fdd" if places.size() == 1 else "FddMid") + places[0])
		else:
			out.append("FddHop%s_%s" % [places[i - 1], places[i]])
	out.sort()
	return out


## What a floppy drive's place is called in the cables' names ("" = no floppy drive there).
static func floppy_place(seat: String, kind: String) -> String:
	if kind != "floppy35" and kind != "floppy525":
		return ""
	return kind.replace("floppy", "F") + ("X" if seat == "ExtraBay" else "")
