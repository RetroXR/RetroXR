## PcPartLook — the primitive bodies of the PC parts, built from their catalog rows.
##
## Boxes only, in the part's own frame (PcPart's notes): a board's PCB with its sockets drawn, a
## chip with its pins, a memory stick with its chips, a card with its bracket and edge connector, a
## drive with its face. A detailed model replaces one by id with the same frame. Every box is named
## so a probe (and a model that dresses it) can find them.
class_name PcPartLook
extends RefCounted

const GOLD := Color(0.85, 0.7, 0.25)
const STEEL := Color(0.78, 0.78, 0.8)
const BLACK := Color(0.07, 0.07, 0.08)

## Where a card's connector stands from its bracket end, along Z: the card's origin is the middle of its edge connector.
const CARD_CONNECTOR_BACK := 0.06


## The middle of a part's BODY in its own frame (its origin is where it seats, which is not always its middle).
static func body_center(kind: String, size: Vector3) -> Vector3:
	match kind:
		"video", "voodoo", "sound":
			# The origin is the middle of the edge connector; the bracket end is CARD_CONNECTOR_BACK behind it.
			return Vector3(0.0, size.y * 0.5, -CARD_CONNECTOR_BACK + size.z * 0.5)
		"ram", "cpu":
			return Vector3(0.0, size.y * 0.5, 0.0)
		_:
			return Vector3.ZERO


## Build the part's meshes under `root`. Returns the main body's box (for the collision).
static func build(root: Node3D, part_id: String) -> Vector3:
	var r := PcPartCatalog.row(part_id)
	if r.is_empty():
		return Vector3(0.05, 0.02, 0.05)
	var size: Vector3 = r["size"]
	var kind := str(r["kind"])
	var color: Color = r["color"]
	var accent: Color = r.get("accent", STEEL)
	var c := body_center(kind, size)
	match kind:
		"board":
			_board(root, size, color, accent, r)
		"cpu":
			_cpu(root, size, color, accent, c, str(r.get("cpu_class", "")))
		"ram":
			_ram(root, size, color, accent, c)
		"video", "voodoo", "sound":
			_card(root, size, color, accent, c, kind, r)
		_:
			_drive(root, size, color, accent, kind)
	return size


static func _box(root: Node3D, node_name: String, size: Vector3, at: Vector3, color: Color,
		rough := 0.6, metal := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	mat.metallic = metal
	mi.material_override = mat
	mi.position = at
	root.add_child(mi)
	return mi


static func _board(root: Node3D, size: Vector3, color: Color, accent: Color, r: Dictionary) -> void:
	# The PCB is the slab; the sockets stand on it. Its origin is the PCB's middle, components on +Y.
	_box(root, "Pcb", Vector3(size.x, 0.0016, size.z), Vector3.ZERO, color, 0.5)
	var layout := PcCaseLayout
	_box(root, "CpuSocket", Vector3(0.052, 0.006, 0.052), layout.cpu_socket_at() + Vector3(0, 0.003, 0), BLACK)
	for i in int(r["ram_slots"]):
		_box(root, "RamSlot%d" % i, Vector3(0.006, 0.006, 0.100), layout.ram_slot_at(i) + Vector3(0, 0.003, 0), BLACK)
	var slots: Array = r["slots"]
	for i in slots.size():
		var pci := str(slots[i]) == "pci"
		_box(root, "CardSlot%d" % i, Vector3(0.006, 0.008, 0.085 if pci else 0.098),
			layout.card_slot_at(i) + Vector3(0, 0.004, 0), Color(0.93, 0.93, 0.88) if pci else BLACK)
	# A battery and a few chips: a board that is only slots reads as a plate.
	_box(root, "Battery", Vector3(0.020, 0.004, 0.020), Vector3(-0.09, 0.0028, 0.095), STEEL, 0.4, 0.8)
	_box(root, "Chipset", Vector3(0.030, 0.003, 0.030), Vector3(0.0, 0.0023, 0.075), BLACK)
	_box(root, "BiosChip", Vector3(0.012, 0.004, 0.025), Vector3(-0.045, 0.0028, 0.08), accent, 0.5)


static func _cpu(root: Node3D, size: Vector3, color: Color, accent: Color, c: Vector3, cpu_class: String) -> void:
	_box(root, "Package", size, c, color, 0.45)
	if cpu_class == "p6":
		# A Slot 1 cartridge: the edge connector under it and the cooler across its face.
		_box(root, "SlotEdge", Vector3(size.x * 0.6, 0.004, size.z * 0.7), Vector3(0, 0.002, 0), GOLD, 0.35, 0.9)
		_box(root, "Heatsink", Vector3(0.004, size.y * 0.8, size.z * 0.8), c + Vector3(size.x * 0.5 + 0.002, 0, 0), STEEL, 0.4, 0.7)
	else:
		_box(root, "Pins", Vector3(size.x * 0.92, 0.002, size.z * 0.92), Vector3(0, 0.001, 0), GOLD, 0.35, 0.9)
		_box(root, "Die", Vector3(size.x * 0.5, 0.001, size.z * 0.5), c + Vector3(0, size.y * 0.5 + 0.0005, 0), accent, 0.4, 0.6)


static func _ram(root: Node3D, size: Vector3, color: Color, accent: Color, c: Vector3) -> void:
	_box(root, "Pcb", size, c, color, 0.5)
	_box(root, "Edge", Vector3(size.x * 0.9, 0.004, size.z * 1.05), Vector3(0, 0.002, 0), GOLD, 0.35, 0.9)
	var chips := 4
	for i in chips:
		_box(root, "Chip%d" % i, Vector3(size.x / float(chips + 1), size.y * 0.5, size.z * 1.6),
			c + Vector3((float(i) - (chips - 1) * 0.5) * size.x / float(chips), size.y * 0.1, 0), accent, 0.5)


static func _card(root: Node3D, size: Vector3, color: Color, accent: Color, c: Vector3, kind: String, r: Dictionary) -> void:
	_box(root, "Pcb", size, c, color, 0.5)
	# The edge connector, under the card at its origin.
	_box(root, "Edge", Vector3(size.x * 1.1, 0.008, 0.085), Vector3(0, 0.004, 0), GOLD, 0.35, 0.9)
	# The bracket, at the bracket end (-Z), standing a little taller than the board.
	_box(root, "Bracket", Vector3(0.002, size.y + 0.012, 0.020), Vector3(0, (size.y + 0.012) * 0.5 - 0.004, -CARD_CONNECTOR_BACK - 0.005),
		STEEL, 0.4, 0.8)
	var main := accent if kind != "voodoo" else Color(0.85, 0.2, 0.15)
	_box(root, "Chip", Vector3(size.x * 1.6, 0.003, 0.030), c + Vector3(0, size.y * 0.25, size.z * 0.1), BLACK)
	_box(root, "ChipMain", Vector3(size.x * 1.8, 0.004, 0.022), c + Vector3(0, -size.y * 0.1, size.z * 0.2), main if kind == "voodoo" else BLACK)
	# What the bracket carries: a port block per output, so the connectors on the case read as the card's.
	var outs: Array = r.get("outputs", [])
	for i in outs.size():
		_box(root, "Port%d" % i, Vector3(0.006, 0.012, 0.010),
			Vector3(0.0, 0.012 + 0.02 * float(i), -CARD_CONNECTOR_BACK - 0.012), Color(0.1, 0.35, 0.8) if str(outs[i]) == "vga" else BLACK)


static func _drive(root: Node3D, size: Vector3, color: Color, accent: Color, kind: String) -> void:
	_box(root, "Body", size, Vector3.ZERO, color, 0.55, 0.15)
	if kind == "hdd":
		_box(root, "Label", Vector3(size.x * 0.7, 0.001, size.z * 0.6), Vector3(0, size.y * 0.5 + 0.0005, 0), accent, 0.8)
		_box(root, "Pcb", Vector3(size.x * 0.9, 0.001, size.z * 0.85), Vector3(0, -size.y * 0.5 - 0.0005, 0), Color(0.1, 0.4, 0.2))
		return
	# A front plate (the case's own bezel is drawn over it), and the slot or tray it has.
	_box(root, "Front", Vector3(size.x, size.y, 0.003), Vector3(0, 0, size.z * 0.5 + 0.0015), color.lightened(0.05), 0.5)
	var slot_h := 0.004 if kind != "cd" else 0.012
	_box(root, "Opening", Vector3(size.x * 0.78, slot_h, 0.001), Vector3(0, size.y * 0.1, size.z * 0.5 + 0.0033), accent)
