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
	var width := dsub_flange(id).x if DSUBS.has(id) else 0.0175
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
		var half := (dsub_flange(id).x if DSUBS.has(id) else cs.x) * 0.5
		glyph(root, id, Vector3(x + half + GLYPH_ROOM * 0.5 + 0.0015, 0.008, back - 0.0004), PRINT_COLOR)
		if PORT_LABELS.has(id):
			# Its name in silkscreen above it (the side the icons are on), centred across the flange.
			var row_y := float(IO_ROW_Y[id]) + dsub_flange(id).y * 0.5
			label(root, id, str(PORT_LABELS[id]), Vector3(x + half + LABEL_HEIGHT * 0.5 + 0.0015, row_y, back - 0.0004), PRINT_COLOR)


## The sockets a card's bracket carries are in its model, each marked with an `Out_<what the real card called it>`; the ones the machine
## uses get the holder the case's zones follow (`Port_<connector>`) and an icon: a D-sub's stands up the bracket from it, a jack's beside it.
const CARD_OUTPUTS := {"vga": ["Out_vga", "Out_rgb", "Out_ega", "Out_mono"], "line_out": ["Out_line_out"]}
const CARD_GLYPH_AT := {"vga": Vector3(0.0, 0.0205, 0.0), "line_out": Vector3(0.0062, 0.0, 0.0)}


## In a case's slot the edge of the opening cuts a jack's icon off, so it is printed on the sheet between this slot and the next: `side` 1
## above it, -1 below (the highest slot, which has the board's sockets over it), 0 back on the bracket of a card taken out.
const SLOT_GLYPH_AT := Vector3(0.0099, 0.0, -0.0017)


static func set_slot_glyphs(root: Node3D, side: int) -> void:
	var lbl := root.get_node_or_null("Glyph_line_out") as Label3D
	var holder := root.get_node_or_null("Port_line_out") as Node3D
	if lbl == null or holder == null:
		return
	var at: Vector3 = CARD_GLYPH_AT["line_out"] if side == 0 else Vector3(SLOT_GLYPH_AT.x * side, 0.0, SLOT_GLYPH_AT.z)
	lbl.position = holder.position + at + Vector3(0, 0, -0.0006)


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
		# A holder's +Y is its connector's up (the machine turns the plug to it): a card's D-sub lies along the bracket, its up the card's +X.
		holder.basis = Basis(Vector3.BACK, -PI * 0.5)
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
## The D-subs a board's back edge carries, by connector id: [shell size (ConnectorShapes.DSUB), male]. The game port is a DA-15 and the
## parallel port a DB-25, both FEMALE on a PC; COM1 and COM2 are DE-9s with pins.
const DSUBS := {"game_port": ["A", false], "serial_1": ["E", true], "serial_2": ["E", true], "parallel": ["B", false]}
## How far a D-sub's shell stands out of the board's edge, mm: the flange lies on the edge.
const DSUB_DEPTH := 7.5
## The connector ids of the board's two serial ports (PcBuild.BOARD_CONNECTORS), and its parallel port.
const SERIAL_PORTS: Array[String] = ["serial_1", "serial_2"]
const PARALLEL_PORT := "parallel"
## One mesh a kind, shared by every board.
static var _dsub_meshes := {}


## The flange of board connector `id` (width, height), metres; zero for one that is no D-sub.
static func dsub_flange(id: String) -> Vector2:
	if not DSUBS.has(id):
		return Vector2.ZERO
	var fl: Array = (ConnectorShapes.DSUB[str((DSUBS[id] as Array)[0])] as Dictionary)["flange"]
	return Vector2(float(fl[0]), float(fl[1])) * ConnectorShapes.MM


## The game's shared D-sub (ConnectorShapes.dsub_socket) for connector `id`: the mouth on +Z, the flange's back at z 0.
static func dsub_mesh(id: String) -> Mesh:
	var spec: Array = DSUBS[id]
	var key := "%s%s" % spec
	if not _dsub_meshes.has(key):
		var draw := func(s: ConnectorShapes.Sink) -> Dictionary:
			ConnectorShapes.dsub_socket(s, str(spec[0]), bool(spec[1]), -(DSUB_DEPTH - ConnectorShapes.FLANGE_T), true)
			return {}
		var frame := Transform3D(Basis.IDENTITY, Vector3(0, 0, DSUB_DEPTH * ConnectorShapes.MM))
		_dsub_meshes[key] = ConnectorShapes.mesh_of(draw, {"pin": Color(0.83, 0.69, 0.35)}, frame)["mesh"]
	return _dsub_meshes[key] as Mesh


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


## One connector of a board at `at` (its flange face; its lower edge), the mouth toward -Z, its up off the board, a D-sub flat along the edge. Returns its size.
static func connector(root: Node3D, connector_id: String, at: Vector3) -> Vector3:
	var holder := Node3D.new()
	holder.name = "Port_%s" % connector_id
	root.add_child(holder)
	var jack: Node3D = null
	var box := AABB(Vector3(-0.005, -0.005, 0), Vector3(0.010, 0.010, 0.008))
	if DSUBS.has(connector_id):
		var mi := MeshInstance3D.new()
		mi.mesh = dsub_mesh(connector_id)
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
## Where a floppy drive's front face stands, from its middle (its model's Face).
const FLOPPY_FACE_Z := {"floppy35": 0.078, "floppy525": 0.103}


## A drive's activity lamp, unlit (PcSfx lights it): a material of its own, so one drive's lamp is not every drive's.
static func _lens() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.16, 0.15, 0.14)
	mat.roughness = 0.15
	return mat
