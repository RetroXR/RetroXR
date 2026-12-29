## ConsoleKeyboard -- the console makers' own keyboards: Sega's five for the Dreamcast and two for the Saturn, Sony's two
## for the PlayStation 2 (USB).
##
## A RetroKeyboard in every way but its keys, its case and its plug. `kind` (set before _ready) picks the row of
## KINDS; every key's place is the real board's (ConsoleKeyboardLayouts). docs/dev/console-keyboards.md.
##
## A mod dresses one through ModApi.dress(&"ConsoleKeyboard", ...) and returns unless `kind` is its own: it puts its
## model under Shell in place of what is there. A cap there named as the layout names it ("Key_A") is the key.
class_name ConsoleKeyboard
extends RetroKeyboard

const MM := 0.001
## The spawn token: this + a kind.
const SPAWN_PREFIX := "console_keyboard:"
## The case stands this far under the caps' tops (mm).
const DECK_UNDER := 5.0
## The stand-in caps, one scene a kind (DevTools/gen/gen_console_keycaps.gd): a cap's legend is in its own surface.
const CAPS := "res://imported-assets/peripherals/console_keyboards/keycaps_%s.scn"
const CORD := Color8(52, 52, 54)
const _WHITE := {"case": Color8(214, 214, 208), "cap": Color8(222, 222, 216), "legend": Color8(70, 72, 76)}
const _CLEAR := {"case": Color8(168, 176, 180), "cap": Color8(196, 202, 204), "legend": Color8(60, 62, 66)}
const _GRAY := {"case": Color8(196, 197, 195), "cap": Color8(208, 209, 207), "legend": Color8(62, 64, 68)}
const _BLACK := {"case": Color8(34, 34, 36), "cap": Color8(42, 42, 45), "legend": Color8(206, 206, 204)}

## The Net Link Keyboard Adaptor (MK-80120) from its own plug's shoulder, mm: its case, its insert, and the mouth of its
## PS/2 socket (RetroXR-models sega/saturn/keyboard, adaptor).
const ADAPTOR_CASE := AABB(Vector3(-24.0, -22.7, -55.8), Vector3(48.0, 34.0, 55.8))
const ADAPTOR_INSERT := Vector3(24.0, 8.0, 14.0)
const ADAPTOR_SOCKET := Vector3(0.0, 2.1, -50.0)

## travel: how far a key goes in, mm. plug: ConsoleMouse._own_plug's insert, "usb", or "adaptor". by_port: the core polls
## the keys on the port the keyboard is in.
const KINDS := {
	"dc_us": {"label": "Dreamcast Keyboard (HKT-7620)", "systemid": "dreamcast", "travel": 3.8, "paint": _WHITE, "plug": [22.0, 11.5, 11.0]},
	"dc_uk": {"label": "Dreamcast Keyboard (HKT-7630, UK)", "systemid": "dreamcast", "travel": 3.8, "paint": _WHITE, "plug": [22.0, 11.5, 11.0]},
	"dc_de": {"label": "Dreamcast Keyboard (HKT-7632, German)", "systemid": "dreamcast", "travel": 3.8, "paint": _WHITE, "plug": [22.0, 11.5, 11.0]},
	"dc_jp": {"label": "Dreamcast Keyboard (HKT-7600, Japan)", "systemid": "dreamcast", "travel": 3.8, "paint": _WHITE, "plug": [22.0, 11.5, 11.0]},
	"dc_clear": {"label": "Dreamcast Keyboard (HKT-4000, clear)", "systemid": "dreamcast", "travel": 3.0, "paint": _CLEAR, "plug": [22.0, 11.5, 11.0]},
	"ps2_en": {"label": "USB Keyboard (SCPH-10240, English)", "systemid": "ps2", "usb": true, "travel": 3.8, "paint": _BLACK, "plug": "usb"},
	"ps2_jp": {"label": "USB Keyboard (SCPH-10240, Japan)", "systemid": "ps2", "usb": true, "travel": 3.8, "paint": _BLACK, "plug": "usb"},
	"saturn_jp": {"label": "Saturn Keyboard (HSS-0129)", "systemid": "saturn", "by_port": true, "travel": 3.6, "paint": _GRAY, "plug": [24.0, 8.0, 12.0]},
	"saturn_us": {"label": "Net Link Keyboard (with MK-80120)", "systemid": "saturn", "by_port": true, "travel": 3.6, "paint": _BLACK, "plug": "adaptor"},
}

@export var kind := "dc_us"
## A mod's plug, else the kind's own.
@export var plug_mesh_path := ""

var systemid := ""
## The name flycast and pcsx2 list one by ("Keyboard", "USB Keyboard").
var device_names := PackedStringArray(["keyboard"])
## The plug's fit where it is not the platform's controller port.
var connector := ""

static func kinds() -> Array:
	return KINDS.keys()


func spec() -> Dictionary:
	return KINDS[kind]


func layout() -> Dictionary:
	return ConsoleKeyboardLayouts.KINDS[kind]


func label() -> String:
	return str(spec()["label"])


func _ready() -> void:
	if not KINDS.has(kind):
		push_warning("[ConsoleKeyboard] no kind %s: the Dreamcast's instead" % kind)
		kind = "dc_us"
	systemid = str(spec()["systemid"])
	if spec().get("usb", false):
		connector = Connectors.USB_A
	super._ready()


## pcsx2 and Beetle Saturn read a keyboard on the port it is announced on; flycast takes the keyboard callback, which
## has none.
func _key_port() -> int:
	return _port_index if spec().get("usb", false) or spec().get("by_port", false) else -1


## A key no libretro code exists for moves and sends nothing.
func _send_key(keycode: int, down: bool) -> void:
	if keycode != 0:
		super._send_key(keycode, down)


func _set_cap_pressed(key: Dictionary, down: bool) -> void:
	var cap := key["mesh"] as MeshInstance3D
	if down and not bool(key.get("down", false)):
		PcSfx.of(self).key(int(key["keycode"]) == RK.space)
	key["down"] = down
	cap.position = (key["rest"] as Vector3) + ((key["into"] as Vector3) if down else Vector3.ZERO)


func _dress_plug(plug: ControllerPlug) -> void:
	_cable_rope.rope_color = CORD
	if spec()["plug"] is String and spec()["plug"] == "adaptor":
		_dress_adaptor(plug)
	elif not plug_mesh_path.is_empty():
		plug.set_plug_mesh(plug_mesh_path)
	elif spec()["plug"] is String:
		plug.set_plug_mesh(ConsoleMouse.USB_PLUG)
	else:
		var shape := ConsoleMouse._own_plug(spec()["plug"])
		plug.set_plug_shape(shape["mesh"], shape["exit"])


## The US keyboard is a PS/2 one: its cord ends in the adaptor it was sold with. A mod's adaptor (plug_mesh_path) has a
## PlugAnchor at its plug's shoulder and a SocketAnchor in its socket.
func _dress_adaptor(plug: ControllerPlug) -> void:
	var socket := ADAPTOR_SOCKET * MM
	if plug_mesh_path.is_empty():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		C1351Mouse._box(st, ADAPTOR_CASE.size * MM, ADAPTOR_CASE.get_center() * MM)
		C1351Mouse._box(st, ADAPTOR_INSERT * MM, Vector3(0.0, 0.0, ADAPTOR_INSERT.z * 0.5) * MM)
		var mesh := st.commit()
		mesh.surface_set_material(0, AtariStMouse._paint(CORD, 0.55))
		plug.set_plug_shape(mesh, Transform3D.IDENTITY)
	else:
		plug.set_plug_mesh(plug_mesh_path)
		var model := (load(plug_mesh_path) as PackedScene).instantiate()
		var shoulder := (model.find_child("PlugAnchor", true, false) as Node3D).position
		socket = (model.find_child("SocketAnchor", true, false) as Node3D).position - shoulder
		model.free()
		(plug.get_node("PlugModel") as Node3D).position = -shoulder
	# Under PlugModel, so whatever dresses the plug anew takes it along.
	var cord := (load(PLUG_MESH) as PackedScene).instantiate() as Node3D
	cord.name = "CordPlug"
	var holder := plug.get_node("PlugModel") as Node3D
	holder.add_child(cord)
	cord.position = socket - holder.position
	plug.cable_anchor = socket + (cord.find_child("CordExit", true, false) as Node3D).position


# ── Keys and case ─────────────────────────────────────────────────────────────

func _build_layout() -> void:
	pass          # ConsoleKeyboardLayouts


func _build_keys() -> void:
	var rows := layout()
	var deck: Array = rows["deck"]
	var tilt := Basis(Vector3.RIGHT, atan(-float(deck[1])))
	_key_root.transform = Transform3D(tilt, Vector3(0.0, float(deck[0]) * MM, 0.0) - tilt.y * KEY_TOP_Y)
	var shell := get_node("Shell") as Node3D
	var own := shell.get_child_count() == 0
	var caps := (load(CAPS % kind) as PackedScene).instantiate() if own else null
	var low := Vector2(INF, INF)
	var high := -low
	for k: Array in rows["keys"]:
		var at := Vector2(float(k[3]), float(k[4])) * MM
		var size := Vector2(float(k[5]), float(k[6])) * MM
		var rect := Rect2(at - size * 0.5, size).grow(0.5 * MM)
		low = low.min(rect.position)
		high = high.max(rect.end)
		var cap: MeshInstance3D = null
		if own:
			cap = caps.get_node(str(k[0])) as MeshInstance3D
			cap.owner = null
			caps.remove_child(cap)
			cap.position = Vector3(at.x, KEY_TOP_Y + float(k[7]) * MM, at.y)
			_key_root.add_child(cap)
		else:
			cap = shell.find_child(str(k[0]), true, false) as MeshInstance3D
			if cap == null:
				push_warning("[ConsoleKeyboard] %s: the model has no %s" % [kind, k[0]])
				continue
			_sort_legends_under_outline(cap)
		# Straight into the deck, in whatever frame the cap is in.
		var parent := _to_board(cap.get_parent() as Node3D)
		_keys.append({"rect": rect, "keycode": int(k[2]), "mesh": cap, "label": null, "base_text": str(k[1]),
			"shift_text": str(k[1]), "base_y": cap.position.y, "label_base_y": 0.0, "rest": cap.position,
			"into": parent.basis.inverse() * (-tilt.y * float(spec()["travel"]) * MM)})
		if int(k[2]) != 0 and not _key_index_by_code.has(int(k[2])):
			_key_index_by_code[int(k[2])] = _keys.size() - 1
	if caps != null:
		caps.free()
	_build_case(rows, shell if own else null)
	var mid := (low + high) * 0.5
	_key_root.add_child(KeyboardKeyField.create(self, Vector3(mid.x, KEY_TOP_Y + 0.002, mid.y),
		Vector3(high.x - low.x, 0.006, high.y - low.y)))
	var body: Array = rows["body"]
	_add_laser_body((float(body[1]) - float(body[0])) * MM, (float(body[3]) - float(body[2])) * MM)
	(get_node("PointerArea") as Node3D).position += Vector3(float(body[0]) + float(body[1]), 0.0, float(body[2]) + float(body[3])) * 0.5 * MM


func _to_board(node: Node3D) -> Transform3D:
	var out := Transform3D.IDENTITY
	while node != null and node != self:
		out = node.transform * out
		node = node.get_parent() as Node3D
	return out


## The case: a wedge under the deck, level behind the keys where the real one is. Its collision is the same solid.
func _build_case(rows: Dictionary, shell: Node3D) -> void:
	var body: Array = rows["body"]
	var deck: Array = rows["deck"]
	var top := float(body[4])
	var level := float(deck[0]) - DECK_UNDER
	var front := level + float(deck[1]) * float(body[3])
	var side: Array[Vector2] = [Vector2(float(body[3]), 0.0), Vector2(float(body[3]), front)]
	var bend := (top - level) / float(deck[1])
	if bend > float(body[2]) + 1.0:
		side.append_array([Vector2(bend, top), Vector2(float(body[2]), top)])
	else:
		side.append(Vector2(float(body[2]), level + float(deck[1]) * float(body[2])))
	side.append(Vector2(float(body[2]), 0.0))
	var points := PackedVector3Array()
	for x: float in [float(body[0]), float(body[1])]:
		for p in side:
			points.append(Vector3(x, p.y, p.x) * MM)
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	var col := get_node("CollisionShape3D") as CollisionShape3D
	col.shape = hull
	col.position = Vector3.ZERO
	var out: Array = rows["exit"]
	(get_node("CableAttachPoint") as Node3D).position = Vector3(float(out[0]), float(out[1]), float(out[2])) * MM
	(get_node("HandRight") as Node3D).position.x = float(body[1]) * MM - 0.02
	(get_node("HandLeft") as Node3D).position.x = float(body[0]) * MM + 0.02
	if shell == null:
		return
	var n := side.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid := Vector3(float(body[0]) + float(body[1]), 10.0, float(body[2]) + float(body[3])) * 0.5 * MM
	for i in n:
		var j := (i + 1) % n
		AmigaMouse._face(st, [points[i], points[j], points[n + j], points[n + i]], mid)
	for end in 2:
		for i in range(1, n - 1):
			AmigaMouse._face(st, [points[end * n], points[end * n + i], points[end * n + i + 1], points[end * n + i + 1]], mid)
	ConsoleMouse._mesh(shell, "Body", st.commit(), (spec()["paint"] as Dictionary)["case"], 0.5)
