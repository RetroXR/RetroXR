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


## Where the board's keyboard socket stands along its X (case: up); the mouse is 24 mm below it and the game port 57 mm.
const IO_KEYBOARD_X := 0.090
## The board's I/O block along its X: from above the keyboard socket (+17.5 mm over its centre) down past the game port, 14 mm longer than it was
## so the keyboard, mouse and game port are not squeezed (it still clears the highest card's bracket by 3 mm on a five-slot board).
const IO_BLOCK_LENGTH := 0.114
## Its height off the board (Y): three rows of connectors.
const IO_BLOCK_HEIGHT := 0.052
## Where each row of the I/O block starts up the board's Y (a connector's lower face): the PS/2 pair and the game port, then COM1 / COM2,
## then the parallel port.
const IO_ROW_Y := {"ps2_keyboard": 0.002, "serial_1": 0.0215, "serial_2": 0.0215, "parallel": 0.0365}


## Where each connector's middle stands along the board's X, from the keyboard socket's. The parallel port (53 mm) sits 7 mm clear of the
## plate's end (at -0.010 it left 1 mm, and its steel rim read as sticking out past it); COM1 and COM2 START at the same line as it
## (their high ends are level with its), COM2 after COM1 with 7.5 mm between (their label stands in it); the keyboard, mouse and game port are spread over the longer plate, each icon 2.5 mm clear of its socket.
const IO_AT := {"ps2_keyboard": -0.004, "ps2_mouse": -0.033, "game_port": -0.072, "serial_1": -0.0049, "serial_2": -0.0432, "parallel": -0.016}


## The extent of connector `id` along the board's X, as (low, high) from the keyboard socket: the D-sub's own width, a PS/2's 17.5 mm.
static func io_extent(id: String) -> Vector2:
	var width := float((DSUB_SIZES[id] as Vector3).x) if DSUB_SIZES.has(id) else 0.0175
	var at := float(IO_AT[id])
	return Vector2(at - width * 0.5, at + width * 0.5)


static func _board(root: Node3D, size: Vector3, color: Color, accent: Color, r: Dictionary) -> void:
	# The PCB is the slab; the sockets stand on it. Its origin is the PCB's middle, components on +Y.
	# 3 mm short of the back edge: the strip that carries the sockets (IoBlock) is what meets the wall, not a line of bare PCB.
	_box(root, "Pcb", Vector3(size.x, 0.0016, size.z - 0.003), Vector3(0, 0, 0.0015), color, 0.5)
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
	# The board's own back edge, at the top of the case (the board's +X): the keyboard and mouse sockets above, then the game port, which
	# leave the case with the board; each with its icon above it on a steel strip like a card's bracket. The card slots are the other end.
	var back := -size.z * 0.5
	# The shield is as long as the first row and three rows deep: the serial ports (COM1, COM2) lie BESIDE the keyboard, mouse and game port
	# (the next row up the board's Y, which is across the back wall in the case), the long parallel port beside them, so the column down the
	# back wall is no longer than before and clears the cards' brackets.
	_box(root, "IoBlock", Vector3(IO_BLOCK_LENGTH, IO_BLOCK_HEIGHT, 0.012), Vector3(IO_KEYBOARD_X + 0.0175 - IO_BLOCK_LENGTH * 0.5, IO_BLOCK_HEIGHT * 0.5, back + 0.006), STEEL, 0.4, 0.8)
	for id: String in IO_AT:
		var x := IO_KEYBOARD_X + float(IO_AT[id])
		var cs := connector(root, id, Vector3(x, float(IO_ROW_Y.get(id, IO_ROW_Y["ps2_keyboard"])), back), false)
		# The connector's length along X: a D-sub lies along the edge (long side), a PS/2 is round.
		var half := (float((DSUB_SIZES[id] as Vector3).x) if DSUB_SIZES.has(id) else cs.x) * 0.5
		glyph(root, id, Vector3(x + half + GLYPH_ROOM * 0.5 + 0.0015, 0.008, back - 0.0004), Color(0.12, 0.12, 0.1))
		if PORT_LABELS.has(id):
			# Its name in silkscreen above it (the side the icons are on), centred across the flange.
			var row_y := float(IO_ROW_Y[id]) + float((DSUB_SIZES[id] as Vector3).y) * 0.5
			label(root, id, str(PORT_LABELS[id]), Vector3(x + half + LABEL_HEIGHT * 0.5 + 0.0015, row_y, back - 0.0004), Color(0.12, 0.12, 0.1))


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
	# The bracket: a plate across the card's back end (normal -Z), a little taller than the board.
	var bracket_y := size.y + 0.012
	var bracket_z := -CARD_CONNECTOR_BACK - 0.001
	_box(root, "Bracket", Vector3(0.018, bracket_y, 0.002), Vector3(0, bracket_y * 0.5 - 0.004, bracket_z), STEEL, 0.4, 0.8)
	var main := accent if kind != "voodoo" else Color(0.85, 0.2, 0.15)
	_box(root, "Chip", Vector3(size.x * 1.6, 0.003, 0.030), c + Vector3(0, size.y * 0.25, size.z * 0.1), BLACK)
	_box(root, "ChipMain", Vector3(size.x * 1.8, 0.004, 0.022), c + Vector3(0, -size.y * 0.1, size.z * 0.2), main if kind == "voodoo" else BLACK)
	# What the bracket carries: each output's connector, stacked up it, standing out of its outer face (so they are the
	# card's own, visible loose or seated, and leave the case with it).
	var outs: Array = r.get("outputs", [])
	var y := 0.004
	for o: Variant in outs:
		var size_o := connector(root, str(o), Vector3(0, y, bracket_z - 0.001))
		# Its icon above it, up the bracket (in the case a bracket lies across, so the icon stands beside the socket and upright).
		glyph(root, str(o), Vector3(0, y + size_o.y + GLYPH_ROOM * 0.5, bracket_z - 0.0014), Color(0.12, 0.12, 0.1))
		y += size_o.y + GLYPH_ROOM + CONNECTOR_GAP


## The connectors a part carries on its own body, drawn whether it is in a case or in a hand. They are the game's own sockets
## (the meshes and scenes the case's back panel and the monitors use), turned so their mouths point -Z, out of the bracket or the
## board's back edge. The case's back panel shows the same connector only while the part that brings it is seated
## (RetroSystemModelPCModular._apply_connectors).
const CONNECTOR_GAP := 0.004
## The silkscreen icon each connector carries (TransportGlyphs keys), on the part itself: a bracket or the board's back edge.
const GLYPHS := {
	"ps2_keyboard": "keyboard", "ps2_mouse": "mouse", "game_port": "gamepad",
	"vga": "vga", "dvi": "vga", "displayport": "vga", "minidisplayport": "vga", "line_out": "speakers",
}
## The icon's height, and the room it takes in a stack of connectors (it stands above its own, in the bracket's length).
const GLYPH_SIZE := 0.006
const GLYPH_ROOM := 0.008
const GLYPH_RASTER := 48
const JACK_MESHES := {
	"vga": "res://Scenes/Objects/cables/vga_jack.res",
	"line_out": "res://Scenes/Objects/cables/trs_jack.res",
	"ps2_keyboard": "res://Scenes/Objects/cables/ps2_jack_keyboard.res",
	"ps2_mouse": "res://Scenes/Objects/cables/ps2_jack_mouse.res",
}
## A D-sub's FLANGE (width, height, depth of what stands out of it): the plate with its two jackscrews, which is the size the standard names
## (DA-15 38.4, DE-9 30.8, DB-25 53.0 mm wide, 12.5 high); the metal shell inside it is narrower (SHELL_NARROWER) and the depth is the
## shell's, 7.5 mm, the jackscrews 5.6.
const DA15_SIZE := Vector3(0.0384, 0.0125, 0.0075)
## COM1 and COM2: a DE-9, MALE (pins) on a PC.
const DE9_SIZE := Vector3(0.0308, 0.0125, 0.0075)
## LPT1, the long one: a DB-25, FEMALE (sockets) on a PC, as is the game port's DA-15.
const DB25_SIZE := Vector3(0.0530, 0.0125, 0.0075)
## The flange is this much wider than the shell it carries (30.8 / 16.9, 38.4 / 24.7 and 53.0 / 38.4 mm: about 14 mm each).
const SHELL_NARROWER := 0.0142
## The D-subs that are male, with pins in the shell; every other is female.
const DSUB_MALE: Array[String] = ["serial_1", "serial_2"]
## The connector ids of the board's two serial ports (PcBuild.BOARD_CONNECTORS), and its parallel port.
const SERIAL_PORTS: Array[String] = ["serial_1", "serial_2"]
const PARALLEL_PORT := "parallel"
## Every D-sub the board's back edge carries, by connector id: its shell (the game port's DA-15, the serial ports' DE-9, the parallel port's DB-25).
const DSUB_ROWS := {"game_port": [8, 7], "serial_1": [5, 4], "serial_2": [5, 4], "parallel": [13, 12]}
const DSUB_SIZES := {"game_port": DA15_SIZE, "serial_1": DE9_SIZE, "serial_2": DE9_SIZE, "parallel": DB25_SIZE}


## The printed names of the D-subs the icons do not cover.
const PORT_LABELS := {"serial_1": "COM1", "serial_2": "COM2", "parallel": "LPT1"}
## The cap height of those names, and the pixel size of the Label3D that draws them (a 32 px font).
const LABEL_HEIGHT := 0.0028
const LABEL_FONT := 32


## A connector's printed name, a Label3D at `at` laid like glyph(): facing -Z, its up along the part's +X, reading along +Y.
static func label(root: Node3D, connector_id: String, text: String, at: Vector3, color: Color) -> void:
	var lbl := Label3D.new()
	lbl.name = "Label_%s" % connector_id
	lbl.font_size = LABEL_FONT
	lbl.pixel_size = LABEL_HEIGHT / float(LABEL_FONT) * 1.35
	lbl.text = text
	lbl.outline_size = 0
	lbl.modulate = color
	lbl.shaded = false
	lbl.transform = Transform3D(Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)), at)
	root.add_child(lbl)


## The icon of a connector, a Label3D at `at` on the part, facing -Z with its up along the part's +X (the case's up once seated: a board
## and its cards stand with X up). Nothing for a connector with no icon.
static func glyph(root: Node3D, connector_id: String, at: Vector3, color: Color) -> void:
	if not GLYPHS.has(connector_id):
		return
	var lbl := Label3D.new()
	lbl.name = "Glyph_%s" % connector_id
	lbl.font = TransportGlyphs.font()
	lbl.font_size = GLYPH_RASTER
	lbl.pixel_size = GLYPH_SIZE / float(GLYPH_RASTER)
	lbl.text = TransportGlyphs.glyph(str(GLYPHS[connector_id]))
	lbl.outline_size = 0
	lbl.modulate = color
	lbl.transform = Transform3D(Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)), at)
	root.add_child(lbl)


## One connector at `at` (its flange face; its bottom edge up the bracket), the mouth toward -Z. Returns its size. `long_up`:
## a D-sub stands with its long side up (on a card's bracket); a board's lies flat along its back edge.
static func connector(root: Node3D, connector_id: String, at: Vector3, long_up: bool = true) -> Vector3:
	var holder := Node3D.new()
	holder.name = "Port_%s" % connector_id
	root.add_child(holder)
	var jack: Node3D = null
	var box := AABB(Vector3(-0.005, -0.005, 0), Vector3(0.010, 0.010, 0.008))
	if DSUB_SIZES.has(connector_id):
		var mi := MeshInstance3D.new()
		mi.mesh = _dsub_mesh(DSUB_SIZES[connector_id] as Vector3, DSUB_ROWS[connector_id], DSUB_MALE.has(connector_id))
		jack = mi
		box = mi.mesh.get_aabb()
	elif JACK_MESHES.has(connector_id) and ResourceLoader.exists(str(JACK_MESHES[connector_id])):
		var mi := MeshInstance3D.new()
		mi.mesh = load(str(JACK_MESHES[connector_id])) as Mesh
		jack = mi
		box = mi.mesh.get_aabb()
	else:
		push_warning("[PcPart] no model for connector '%s': drawn as a plain box" % connector_id)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.010, 0.010, 0.008)
		mi.mesh = bm
		mi.position = Vector3(0, 0, 0.004)
		jack = mi
	# Socket on +Z of the model; half a turn about Y puts its mouth on -Z with up kept. Centred across the bracket.
	# A D-sub (VGA, the game port) is wider than it is tall as the game models it, but on a card it stands with its long axis
	# UP the bracket, as a real one does: a further quarter turn about Z, which swaps the box's two sides.
	var centre := box.get_center()
	var turn_up := long_up and box.size.x > box.size.y * 1.3
	jack.name = "Jack"
	if turn_up:
		jack.transform = Transform3D(Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.UP, PI), Vector3(centre.y, centre.x, 0))
		box = AABB(Vector3.ZERO, Vector3(box.size.y, box.size.x, box.size.z))
	else:
		jack.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(centre.x, -centre.y, 0))
	holder.add_child(jack)
	holder.position = at + Vector3(0, box.size.y * 0.5, 0)
	return box.size


## A D-sub of `size` (the flange's width and height, the shell's depth), drawn as the real part is: the flange, its two hex jackscrews, the
## trapezoid shell (narrower, wider at the top) and, in it, `row_pins` a row at the standard 2.77 mm pitch (a DA-15 is 8 over 7, a DE-9 5 over 4,
## a DB-25 13 over 12): pins standing out of the insulator when `male`, sockets (a ring round a dark hole) when not. The mouth is on +Z, the
## flange at z 0. Surfaces: 0 the metal, 1 the insulator and the holes, 2 the contacts.
static func _dsub_mesh(size: Vector3, row_pins: Array, male: bool) -> ArrayMesh:
	var w := size.x
	var h := size.y
	var d := size.z
	var fl := 0.0009
	var sw := w - SHELL_NARROWER
	var sh := 0.0083
	var inset := 0.0015
	var t := 0.0004
	var outer: Array[Vector2] = [Vector2(-sw * 0.5, sh * 0.5), Vector2(sw * 0.5, sh * 0.5), Vector2(sw * 0.5 - inset, -sh * 0.5), Vector2(-sw * 0.5 + inset, -sh * 0.5)]
	var inner: Array[Vector2] = [Vector2(-sw * 0.5 + t, sh * 0.5 - t), Vector2(sw * 0.5 - t, sh * 0.5 - t), Vector2(sw * 0.5 - inset - t * 0.6, -sh * 0.5 + t), Vector2(-sw * 0.5 + inset + t * 0.6, -sh * 0.5 + t)]
	var metal := SurfaceTool.new()
	metal.begin(Mesh.PRIMITIVE_TRIANGLES)
	_slab(metal, Vector3(0, 0, fl * 0.5), Vector3(w, h, fl))
	# The jackscrews: a hex standoff each side, 2.9 mm in from the flange's end, with a dark socket in its end.
	for sx in [-1.0, 1.0]:
		_hex(metal, Vector2(sx * (w * 0.5 - 0.0029), 0.0), 0.0027, fl, 0.0056)
	for i in 4:
		var j := (i + 1) % 4
		_quad(metal, Vector3(outer[i].x, outer[i].y, fl), Vector3(outer[j].x, outer[j].y, fl), Vector3(outer[j].x, outer[j].y, d), Vector3(outer[i].x, outer[i].y, d))
		_quad(metal, Vector3(inner[j].x, inner[j].y, fl), Vector3(inner[i].x, inner[i].y, fl), Vector3(inner[i].x, inner[i].y, d), Vector3(inner[j].x, inner[j].y, d))
		_quad(metal, Vector3(outer[i].x, outer[i].y, d), Vector3(outer[j].x, outer[j].y, d), Vector3(inner[j].x, inner[j].y, d), Vector3(inner[i].x, inner[i].y, d))
	metal.generate_normals()
	var mesh := metal.commit()
	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = Color(0.74, 0.75, 0.78)
	metal_mat.metallic = 0.35
	metal_mat.roughness = 0.62
	metal_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, metal_mat)
	# The insulator closes the shell: deeper in a female (the plug's shell goes round the sockets), a thin block in a male.
	var face_z := 0.0024 if male else 0.0042
	var dark := SurfaceTool.new()
	dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(dark, Vector3(inner[1].x, inner[1].y, face_z), Vector3(inner[0].x, inner[0].y, face_z), Vector3(inner[3].x, inner[3].y, face_z), Vector3(inner[2].x, inner[2].y, face_z))
	var gold := SurfaceTool.new()
	gold.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 2:
		var cols := int(row_pins[row])
		for c in cols:
			var px := (float(c) - (cols - 1) * 0.5) * 0.00277
			var py := 0.00142 * (1.0 if row == 0 else -1.0)
			if male:
				# A pin: a slim post from the insulator to 1 mm short of the shell's rim.
				var top := d - 0.0011
				_slab(gold, Vector3(px, py, (face_z + top) * 0.5), Vector3(0.0009, 0.0009, top - face_z))
			else:
				# A socket: a ring of contact with a dark hole in it.
				_slab(gold, Vector3(px, py, face_z + 0.0002), Vector3(0.0019, 0.0019, 0.0004))
				_slab(dark, Vector3(px, py, face_z + 0.0005), Vector3(0.0011, 0.0011, 0.0004))
	dark.generate_normals()
	dark.commit(mesh)
	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.05, 0.05, 0.055)
	dark_mat.roughness = 0.7
	dark_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(1, dark_mat)
	gold.generate_normals()
	gold.commit(mesh)
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(0.9, 0.74, 0.3) if male else Color(0.8, 0.8, 0.82)
	gold_mat.metallic = 0.7
	gold_mat.roughness = 0.45
	gold_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(2, gold_mat)
	return mesh


## A box of `size` centred on `at`, into `st` (the winding does not matter to the double-sided materials the D-sub wears).
static func _slab(st: SurfaceTool, at: Vector3, size: Vector3) -> void:
	var a := at - size * 0.5
	var b := at + size * 0.5
	_quad(st, Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z))
	_quad(st, Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z))
	_quad(st, Vector3(a.x, a.y, a.z), Vector3(a.x, a.y, b.z), Vector3(a.x, b.y, b.z), Vector3(a.x, b.y, a.z))
	_quad(st, Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z))
	_quad(st, Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z))
	_quad(st, Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z))


## A hexagonal prism of corner radius `r` centred on `c` in x/y, from z0 to z1.
static func _hex(st: SurfaceTool, c: Vector2, r: float, z0: float, z1: float) -> void:
	var p: Array[Vector2] = []
	for i in 6:
		p.append(c + Vector2(cos(float(i) * PI / 3.0), sin(float(i) * PI / 3.0)) * r)
	for i in 6:
		var j := (i + 1) % 6
		_quad(st, Vector3(p[i].x, p[i].y, z0), Vector3(p[j].x, p[j].y, z0), Vector3(p[j].x, p[j].y, z1), Vector3(p[i].x, p[i].y, z1))
	_quad(st, Vector3(p[0].x, p[0].y, z1), Vector3(p[1].x, p[1].y, z1), Vector3(p[2].x, p[2].y, z1), Vector3(p[3].x, p[3].y, z1))
	_quad(st, Vector3(p[0].x, p[0].y, z1), Vector3(p[3].x, p[3].y, z1), Vector3(p[4].x, p[4].y, z1), Vector3(p[5].x, p[5].y, z1))


## The sticker's two lines, on the white label (written by write_sticker once the part knows its name and size).
const STICKER_PIXEL := 0.0004


static func _sticker_text(root: Node3D, size: Vector3) -> void:
	var top := size.y * 0.5 + 0.0012
	var width := size.x * 0.7 * 0.92
	for line: String in ["StickerTitle", "StickerSize"]:
		var t := Label3D.new()
		t.name = line
		t.pixel_size = STICKER_PIXEL
		t.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		t.position = Vector3(0, top, -size.z * 0.12 if line == "StickerTitle" else size.z * 0.14)
		t.modulate = Color(0.08, 0.08, 0.1)
		t.outline_size = 0
		t.shaded = false
		t.double_sided = false
		t.width = width / STICKER_PIXEL
		t.autowrap_mode = TextServer.AUTOWRAP_OFF
		t.set_meta("sticker_width_px", width / STICKER_PIXEL)
		root.add_child(t)


## A font size that fits `chars` characters in `width_px` (a Label3D has no shrink-to-fit), within [min_px, max_px].
static func sticker_font(chars: int, width_px: float, max_px: int, min_px: int = 12) -> int:
	if chars <= 0:
		return max_px
	return clampi(int(floorf(width_px / (0.62 * float(chars)))), min_px, max_px)


## Put `title` and `size_line` on a hard disk's sticker; false with no sticker under `root`.
static func write_sticker(root: Node3D, title: String, size_line: String) -> bool:
	if root == null:
		return false
	var t := root.get_node_or_null("StickerTitle") as Label3D
	var s := root.get_node_or_null("StickerSize") as Label3D
	if t == null or s == null:
		return false
	var width_px := float(t.get_meta("sticker_width_px", 150.0))
	t.text = title
	t.font_size = sticker_font(title.length(), width_px, 40)
	s.text = size_line
	s.font_size = sticker_font(size_line.length(), width_px, 28)
	return true


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v: Vector3 in [a, b, c, a, c, d]:
		st.add_vertex(v)


static func _drive(root: Node3D, size: Vector3, color: Color, accent: Color, kind: String) -> void:
	if kind == "cd":
		_cd_drive(root, size, color, accent)
		return
	_box(root, "Body", size, Vector3.ZERO, color, 0.55, 0.15)
	if kind == "hdd":
		_box(root, "Label", Vector3(size.x * 0.7, 0.001, size.z * 0.6), Vector3(0, size.y * 0.5 + 0.0005, 0), accent, 0.8)
		_sticker_text(root, size)
		_box(root, "Pcb", Vector3(size.x * 0.9, 0.001, size.z * 0.85), Vector3(0, -size.y * 0.5 - 0.0005, 0), Color(0.1, 0.4, 0.2))
		return
	# The faceplate is the beige of the case's own drive faces (the shell's CD-ROM), whatever the body's metal; what it carries by kind.
	var front_z := size.z * 0.5 + 0.003
	_box(root, "Front", Vector3(size.x, size.y, 0.003), Vector3(0, 0, size.z * 0.5 + 0.0015), FACE_BEIGE, 0.5)
	match kind:
		"floppy525":
			_floppy525_face(root, size, front_z, accent)
		"floppy35":
			_floppy35_face(root, size, front_z, accent)
		_:
			pass

## Where the CD drive's tray stands at rest in the DRIVE's frame (middle, front +Z): the tray model's own pivot, 17.6 mm above the middle and
## 28 mm forward, which puts its fascia flush with the faceplate. The case slides a carrier of its own (its TrayPivot) and this rig follows it.
const CD_TRAY_REST := Vector3(0.0, 0.0176, 0.028)
## The opening the tray's fascia shows through: 135 x 19.5 mm, from 5 mm under the drive's middle.
const CD_HOLE_X := 0.0675
const CD_HOLE_Y0 := -0.005
const CD_HOLE_Y1 := 0.0145
const TRAY_MODEL := "res://imported-assets/consoles/pc_tower/tray_mobile.glb"


## A CD-ROM drive as a part of its own: the beige faceplate round the tray's opening, the lamp, the headphone jack and the volume
## wheel, the tray itself (the RETRO XR tray model, in a rig the case's carrier moves) and the anchor the EJECT key stands at. The
## case draws none of it.
static func _cd_drive(root: Node3D, size: Vector3, color: Color, accent: Color) -> void:
	var front := size.z * 0.5
	var depth_open := 0.035          # the part of the body behind the faceplate that is open round the tray's mouth
	# The body: solid at the back, a frame round the mouth at the front.
	var solid := size.z - depth_open
	_box(root, "Body", Vector3(size.x, size.y, solid), Vector3(0, 0, -size.z * 0.5 + solid * 0.5), color, 0.55, 0.15)
	_mouth_frame(root, "BodyFront", size, front - depth_open * 0.5, depth_open, color, 0.55, 0.15)
	# The faceplate, 3 mm, with the opening cut.
	_mouth_frame(root, "Front", size, front + 0.0015, 0.003, FACE_BEIGE, 0.5, 0.0)
	var front_z := front + 0.003
	# Lamp, headphone jack, volume wheel and vents on the strip under the opening (measured off the shell's own drive face).
	_box(root, "Busy", Vector3(0.006, 0.0022, 0.0011), Vector3(0.040, -0.0142 + 0.0011, front_z + 0.0005), Color(0.16, 0.15, 0.14), 0.15)
	_round(root, "Jack", 0.0032, 0.0023, Vector3(-0.0620, -0.0127, front_z), accent)
	_round(root, "Volume", 0.0030, 0.0021, Vector3(-0.0478, -0.0127, front_z), FACE_BEIGE.darkened(0.12))
	for i in 8:
		_box(root, "Vent%d" % i, Vector3(0.0009, 0.0095, 0.0006), Vector3(0.0035 + float(i) * 0.0021 - 0.0075, -0.0130, front_z + 0.0003), accent.lightened(0.1))
	# Where the machine's EJECT key stands, proud of the plate.
	var anchor := Marker3D.new()
	anchor.name = "EjectButtonAnchor"
	anchor.position = Vector3(0.062, -0.01315, front_z + 0.002)
	root.add_child(anchor)
	# The tray, at rest, in a rig of its own.
	var rig := Node3D.new()
	rig.name = "TrayRig"
	rig.position = CD_TRAY_REST
	root.add_child(rig)
	if ResourceLoader.exists(TRAY_MODEL):
		var tray := (load(TRAY_MODEL) as PackedScene).instantiate()
		tray.name = "Tray"
		rig.add_child(tray)
	else:
		push_warning("[PcPartLook] no tray model at %s: the CD drive has no tray to show" % TRAY_MODEL)


## A slab of the drive's front with the tray's opening cut out of it (four boxes round the hole), `depth` thick, centred on z `at`.
static func _mouth_frame(root: Node3D, node_name: String, size: Vector3, at: float, depth: float, color: Color, rough: float, metal: float) -> void:
	var w := size.x
	var hy := size.y * 0.5
	var y0 := CD_HOLE_Y0
	var y1 := CD_HOLE_Y1
	_box(root, node_name + "Top", Vector3(w, hy - y1, depth), Vector3(0, (hy + y1) * 0.5, at), color, rough, metal)
	_box(root, node_name + "Bottom", Vector3(w, y0 + hy, depth), Vector3(0, (y0 - hy) * 0.5, at), color, rough, metal)
	var side := (w * 0.5 - CD_HOLE_X)
	for sgn: float in [-1.0, 1.0]:
		_box(root, "%sSide%s" % [node_name, "L" if sgn < 0.0 else "R"], Vector3(side, y1 - y0, depth),
			Vector3(sgn * (CD_HOLE_X + side * 0.5), (y0 + y1) * 0.5, at), color, rough, metal)


## A round knob or socket standing off the plate, axis along Z.
static func _round(root: Node3D, node_name: String, radius: float, height: float, at: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 16
	mi.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.4
	mi.material_override = mat
	mi.position = at + Vector3(0, 0, height * 0.5)
	mi.rotation = Vector3(PI * 0.5, 0, 0)
	root.add_child(mi)


## The beige of the shell's drive faces (tower_mobile.glb's DriveCD / Drive525 / Drive35 material).
const FACE_BEIGE := Color(0.8471, 0.8078, 0.7137)


## A 5.25 in floppy drive's face, after the real ones: the long disk slot, the stepped moulding round the latch, a recess above
## it, the turning latch across the slot and the activity lamp. x is read as a fraction of the width from the left.
static func _floppy525_face(root: Node3D, size: Vector3, front_z: float, accent: Color) -> void:
	var w := size.x
	var h := size.y
	var relief := FACE_BEIGE.darkened(0.13)
	# The slot, a little above the middle, nearly the whole width. Kept as "Opening": the loose part's disk mouth.
	_box(root, "Opening", Vector3(w * 0.84, h * 0.085, 0.001), Vector3(0.0, h * 0.075, front_z + 0.0003), accent)
	# Above the slot: the housing the latch turns in, a raised block with a recess along its top edge.
	_step(root, "LatchHousing", w, h, 0.22, 0.66, 0.145, 0.45, front_z, relief)
	_box(root, "Groove", Vector3(w * 0.40, h * 0.045, 0.0006), Vector3((0.44 - 0.5) * w, h * 0.405, front_z + 0.0013), accent.lightened(0.2))
	# Below it: the stepped moulding, a low pad and a taller block at its right.
	_step(root, "StepPad", w, h, 0.22, 0.50, -0.40, 0.0, front_z, relief)
	_step(root, "StepBlock", w, h, 0.50, 0.66, -0.47, 0.0, front_z, relief)
	# The latch: a lever across the housing, shut. (The case's own 5.25 bay turns the shell's lever; this one is the part's face.)
	_box(root, "Latch", Vector3(w * 0.19, h * 0.21, 0.0022), Vector3((0.365 - 0.5) * w, h * 0.27, front_z + 0.0024), FACE_BEIGE.lightened(0.05), 0.5)
	# The activity lamp, a round lens at the left.
	_lamp(root, "Led", Vector3((0.07 - 0.5) * w, h * 0.32, front_z), 0.0022)


## A raised block of the face between two fractions of its width (from the left) and two of its height (from the middle, up).
static func _step(root: Node3D, node_name: String, w: float, h: float, x0: float, x1: float, y0: float, y1: float,
		front_z: float, color: Color) -> void:
	_box(root, node_name, Vector3(w * (x1 - x0), h * (y1 - y0), 0.0012),
		Vector3((0.5 * (x0 + x1) - 0.5) * w, h * 0.5 * (y0 + y1), front_z + 0.0006), color, 0.55)


## A 3.5 in floppy drive's face: the slot, the push-button eject at the right and the lamp at the left.
static func _floppy35_face(root: Node3D, size: Vector3, front_z: float, accent: Color) -> void:
	var w := size.x
	var h := size.y
	_box(root, "Opening", Vector3(w * 0.70, h * 0.13, 0.001), Vector3(0.0, h * 0.14, front_z + 0.0003), accent)
	_box(root, "Eject", Vector3(w * 0.15, h * 0.22, 0.0018), Vector3(w * 0.26, -h * 0.26, front_z + 0.0009), FACE_BEIGE.darkened(0.06), 0.5)
	_lamp(root, "Led", Vector3(-w * 0.30, -h * 0.26, front_z), 0.0018)


## A small round indicator lens standing a hair off the plate, unlit grey.
static func _lamp(root: Node3D, node_name: String, at: Vector3, radius: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.0012
	cm.radial_segments = 16
	mi.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.16, 0.15, 0.14)
	mat.roughness = 0.15
	mi.material_override = mat
	mi.position = at + Vector3(0, 0, 0.0006)
	mi.rotation = Vector3(PI * 0.5, 0, 0)
	root.add_child(mi)
