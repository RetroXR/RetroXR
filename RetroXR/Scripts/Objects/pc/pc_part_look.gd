## PcPartLook — what the PC parts look like: the RETRO XR models of RetroXR-models' generic/pc-* (imported-assets/pc_parts/<id>/, brought
## here by that repo's common/boardkit/export_retroxr.py: never edit a file of theirs), dressed with what the game adds.
##
## A model has three levels, shown by distance. Its nodes are the part's own (PcPart's frame), named for what they are:
##   INSIDE  Board, Card, Processor, Module, Body, Sticker: hidden by the case while it is shut (PcPart.set_shut_in);
##   seen from outside a shut case: a card's `Bracket`, a board's `IoBlock`, a drive's `Face`;
##   MOVING  Eject, Latch, Led, Opening, Tray: taken from the closest level and drawn at every distance, one mesh each.
## A model draws its own sockets on a card's bracket; a motherboard's are the game's (connector()), which its plugs fit.
class_name PcPartLook
extends RefCounted


## Where a card's connector stands from its bracket end, along Z: the card's origin is the middle of its edge connector.
const CARD_CONNECTOR_BACK := 0.06


## Where the models are, and how far each of the first two levels is drawn (m).
const MODELS := "res://imported-assets/pc_parts/%s/%s_lod%d.glb"
const LEVEL_ENDS: Array[float] = [1.2, 2.6, 0.0]
const INSIDE: Array[String] = ["Board", "Card", "Processor", "Module", "Body", "Sticker"]
const MOVING: Array[String] = ["Eject", "Latch", "Led", "Opening", "Tray"]
## The group of what a shut case hides, StickerTitle and StickerSize among it.
const INSIDE_GROUP := &"pc_part_inside"


## The middle of a part's BODY in its own frame (its origin is where it seats, which is not always its middle).
static func body_center(part_id: String) -> Vector3:
	return PcPartCatalog.field(part_id, "middle", Vector3.ZERO)


## Build the part's meshes under `root`.
static func build(root: Node3D, part_id: String) -> void:
	var r := PcPartCatalog.row(part_id)
	if r.is_empty():
		return
	var kind := str(r["kind"])
	# The sized disks of the first build are the one disk there is now, under an older name.
	var model := "hdd_disk" if kind == "hdd" else part_id
	for level in LEVEL_ENDS.size():
		add_level(root, model, level)
	match kind:
		"board":
			_board_sockets(root)
		"video", "sound":
			_card_sockets(root, r)
		"cd":
			_cd_rig(root)
		"hdd":
			_sticker_text(root)
	var led := root.get_node_or_null("Led") as MeshInstance3D
	if led != null:
		led.material_override = _lens()


## One level of a model, under `root` (the case's own insides are built by it too, PcCaseInsides).
static func add_level(root: Node3D, model: String, level: int) -> void:
	var path := MODELS % [model, model, level]
	var scene := load(path) as PackedScene if ResourceLoader.exists(path) else null
	if scene == null:
		push_warning("[PcPartLook] no model at %s: the part has nothing to show at that distance" % path)
		return
	var from := scene.instantiate()
	for n: Node in from.get_children():
		var part_name := str(n.name)
		var moving := MOVING.has(part_name)
		if level > 0 and (moving or not n is MeshInstance3D):
			continue
		from.remove_child(n)
		n.owner = null
		if level > 0:
			n.name = "%s_%d" % [part_name, level]
		root.add_child(n)
		var mi := n as MeshInstance3D
		if mi == null or moving:
			continue
		mi.visibility_range_begin = 0.0 if level == 0 else LEVEL_ENDS[level - 1]
		mi.visibility_range_end = LEVEL_ENDS[level]
		if INSIDE.has(part_name):
			mi.add_to_group(INSIDE_GROUP)
	from.free()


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


## A board's own back edge, at the top of the case (the board's +X): the keyboard and mouse sockets above, then the game port, which leave
## the case with the board; each with its icon above it on the model's plate (IoBlock). The card slots are the other end. The serial ports
## (COM1, COM2) lie BESIDE the first row (the next row up the board's Y, which is across the back wall in the case) and the long parallel
## port beside them, so the column down the back wall clears the cards' brackets.
static func _board_sockets(root: Node3D) -> void:
	var back := BOARD_BACK_Z
	for id: String in IO_AT:
		var x := IO_KEYBOARD_X + float(IO_AT[id])
		var cs := connector(root, id, Vector3(x, float(IO_ROW_Y.get(id, IO_ROW_Y["ps2_keyboard"])), back))
		# The connector's length along X: a D-sub lies along the edge (long side), a PS/2 is round.
		var half := (float((DSUB_SIZES[id] as Vector3).x) if DSUB_SIZES.has(id) else cs.x) * 0.5
		glyph(root, id, Vector3(x + half + GLYPH_ROOM * 0.5 + 0.0015, 0.008, back - 0.0004), PRINT_COLOR)
		if PORT_LABELS.has(id):
			# Its name in silkscreen above it (the side the icons are on), centred across the flange.
			var row_y := float(IO_ROW_Y[id]) + float((DSUB_SIZES[id] as Vector3).y) * 0.5
			label(root, id, str(PORT_LABELS[id]), Vector3(x + half + LABEL_HEIGHT * 0.5 + 0.0015, row_y, back - 0.0004), PRINT_COLOR)


## The sockets a card's bracket carries are in its model, each marked with an `Out_<what the real card called it>`; the ones the machine
## uses get the holder the case's zones follow (`Port_<connector>`) and an icon: a D-sub's stands up the bracket from it, a jack's beside it.
const CARD_OUTPUTS := {"vga": ["Out_vga", "Out_rgb", "Out_ega", "Out_mono"], "line_out": ["Out_line_out"]}
const CARD_GLYPH_AT := {"vga": Vector3(0.0, 0.0205, 0.0), "line_out": Vector3(0.0062, 0.0, 0.0)}


static func _card_sockets(root: Node3D, r: Dictionary) -> void:
	for o: Variant in r.get("outputs", []):
		var id := str(o)
		var marker: Node3D = null
		for out_name: String in CARD_OUTPUTS.get(id, []):
			if marker == null:
				marker = root.get_node_or_null(out_name) as Node3D
		if marker == null:
			push_warning("[PcPartLook] %s: its model marks no socket for '%s', so no plug finds it" % [r.get("label", ""), id])
			continue
		var holder := Node3D.new()
		holder.name = "Port_%s" % id
		holder.position = Vector3(marker.position.x, marker.position.y, CARD_BRACKET_Z)
		root.add_child(holder)
		glyph(root, id, holder.position + (CARD_GLYPH_AT[id] as Vector3) + Vector3(0, 0, -0.0006), PRINT_COLOR)


## The connectors a part carries on its own body, drawn whether it is in a case or in a hand. They are the game's own sockets
## (the meshes and scenes the case's back panel and the monitors use), turned so their mouths point -Z, out of the bracket or the
## board's back edge. The case's back panel shows the same connector only while the part that brings it is seated
## (RetroSystemModelPCModular._apply_connectors).
## A card's bracket (its outer face, in the card's frame) and a board's back edge: where a connector's flange stands.
const CARD_BRACKET_Z := -0.0615
const BOARD_BACK_Z := -0.12
const PRINT_COLOR := Color(0.12, 0.12, 0.1)
## The silkscreen icon each connector carries (TransportGlyphs keys), on the part itself: a bracket or the board's back edge.
const GLYPHS := {
	"ps2_keyboard": "keyboard", "ps2_mouse": "mouse", "game_port": "gamepad",
	"vga": "vga", "dvi": "vga", "displayport": "vga", "minidisplayport": "vga", "line_out": "speakers",
}
## The icon's height, and the room it takes above its connector.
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


## One connector of a board at `at` (its flange face; its lower edge), the mouth toward -Z, a D-sub flat along the edge. Returns its size.
static func connector(root: Node3D, connector_id: String, at: Vector3) -> Vector3:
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
	# Socket on +Z of the model; half a turn about Y puts its mouth on -Z with up kept.
	var centre := box.get_center()
	jack.name = "Jack"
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


## The disk's name and size, on the model's own white label (written by write_sticker once the part knows them). The label is longer
## front to back, so the lines run along it: read from the disk's left side, the name on the line farther in.
const STICKER_PIXEL := 0.0003
const STICKER_LENGTH := 0.044


static func _sticker_text(root: Node3D) -> void:
	var paper := root.get_node_or_null("Sticker") as Node3D
	if paper == null:
		push_warning("[PcPartLook] the hard disk's model has no label to write on")
		return
	for line: String in ["StickerTitle", "StickerSize"]:
		var t := Label3D.new()
		t.name = line
		t.pixel_size = STICKER_PIXEL
		t.rotation_degrees = Vector3(-90.0, -90.0, 0.0)
		t.position = paper.position + Vector3(0.0045 if line == "StickerTitle" else -0.0060, 0.0004, 0.0)
		t.modulate = Color(0.08, 0.08, 0.1)
		t.outline_size = 0
		t.shaded = false
		t.double_sided = false
		t.width = STICKER_LENGTH / STICKER_PIXEL
		t.autowrap_mode = TextServer.AUTOWRAP_OFF
		t.visibility_range_end = LEVEL_ENDS[1]
		t.set_meta("sticker_width_px", STICKER_LENGTH / STICKER_PIXEL)
		t.add_to_group(INSIDE_GROUP)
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


## Where the CD drive's tray stands at rest in the DRIVE's frame (middle, front +Z): the tray model's own pivot, 17.6 mm above the middle and
## 28 mm forward. The case slides a carrier of its own (its TrayPivot) and this rig follows it.
const CD_TRAY_REST := Vector3(0.0, 0.0176, 0.028)


## A CD-ROM drive's tray stands in a rig of its own, which the case's carrier moves. (The machine's EJECT stands where the drive's `Eject` is.)
static func _cd_rig(root: Node3D) -> void:
	var tray := root.get_node_or_null("Tray") as Node3D
	if tray == null:
		push_warning("[PcPartLook] the CD-ROM drive's model has no tray")
		return
	var rig := Node3D.new()
	rig.name = "TrayRig"
	rig.position = CD_TRAY_REST
	root.add_child(rig)
	tray.reparent(rig, false)
	tray.position -= CD_TRAY_REST


## How far above the drive's middle each floppy drive's slot is: the disk lies in it.
const FLOPPY_MOUTH_Y := {"floppy35": 0.00446, "floppy525": 0.00965}


## A drive's activity lamp, unlit (PcSfx lights it): a material of its own, so one drive's lamp is not every drive's.
static func _lens() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.16, 0.15, 0.14)
	mat.roughness = 0.15
	return mat
