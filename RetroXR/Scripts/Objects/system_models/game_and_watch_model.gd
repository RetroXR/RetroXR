## RetroSystemModelGameAndWatch — a Nintendo Game & Watch, any of the sixteen the gw core plays. docs/dev/game-and-watch.md.
##
## One script for all of them: which unit it is (`unit`, set in its scene) names its row of GameAndWatchUnits, and the row
## says which nodes are screens and controls, how it folds, and where the core draws GAME A, GAME B and TIME. With no
## "Shell" in its scene it builds the stand-in (GameAndWatchShell); a mod's scene brings a detailed shell with the same
## node names, and its script says only what is that shell's own (_shell_row).
##
## Frame (every handheld's): lying flat, face up (+Y), the top edge toward -Z. The shells have the player's right on +X,
## the top edge on +Y and the face on +Z (the Table Top stands on its base with its top on +Z), so all four families are
## laid down by the same turn, and what does not fold is centered on this node.
##
## THE PICTURE. The core draws the whole unit, buttons and all. Each screen shows its own part of that (`screens`), on the
## shell's own screen mesh, which moves with the lid. A Panorama and a Table Top have two: the panel, and the mirror it is
## seen in. With nothing running the shell's own blank panel shows.
##
## GAME A, GAME B, TIME. The core has no pad button for them, only its pointer, which it reads on port 2: a held cap is a
## touch where the core draws that button. On a unit that is off any of the three switches it on (a real one is never off
## while it has cells). ACL, the steel pin, is the way to switch it off again.
##
## THE CELLS. The battery door is a removable cover (CoverSlots), and behind it are battery slots (CellSlots) where the
## shell's own two cells lie, which are not drawn. With power simulation on, a unit runs only on both its cells.
class_name RetroSystemModelGameAndWatch
extends RetroSystemModelHandheld

const LIT := preload("res://Shaders/game_and_watch_lcd_lit.gdshader")
const GLOWING := preload("res://Shaders/game_and_watch_lcd.gdshader")
## Families whose panel is a plain reflective LCD. The others' is a color one, lit
## through a frosted window: shown as bright as the core draws it.
const REFLECTIVE := ["wide-screen", "multi-screen"]

const BITS := {
	"UP": ControllerBindings.JOYPAD_UP, "DOWN": ControllerBindings.JOYPAD_DOWN,
	"LEFT": ControllerBindings.JOYPAD_LEFT, "RIGHT": ControllerBindings.JOYPAD_RIGHT,
	"A": ControllerBindings.JOYPAD_A, "B": ControllerBindings.JOYPAD_B, "X": ControllerBindings.JOYPAD_X,
}
## A way a rocker does not go sends this, which the core has no use for.
const NO_WAY := ControllerBindings.JOYPAD_R3
const POINTER_PORT := 2
const TRAVEL := 0.001
const EASE := 0.35
## A tap lasts at least this long for the core, which looks once a frame.
const TAP_S := 0.12
const AUX_REACH := 0.0036        # the caps stand 7.5 mm apart on a Panorama and a Wide Screen
const ACL_REACH := 0.004
const ACL_BOX := Vector3(0.005, 0.005, 0.004)
const PIECE_MARGIN := 0.0005
## A cap on a folding part, or under one, is out of reach until it has opened this far.
const FACE_OPEN_DEG := 30.0
const PANORAMA_OPEN_DEG := 73.2
## The Panorama's two hinges, degrees shut to open: the mirror's, and with it the lid's on the mirror. The lid's pins run in
## straight slots, so they are not in proportion (RetroXR-models nintendo/game-watch/panorama's README).
const MIRROR := [0.0, 4.3, 8.6, 13.0, 17.3, 19.4, 21.6]
const LID := [0.0, 6.4, 13.4, 21.4, 31.9, 39.3, 51.6]

@export var unit := ""

var row := {}
var _fold := ""
var _presses: Array = []         # [node, rest, joypad bit, travel, mask]
var _rockers: Array = []         # [node, rest, up bit, down bit, left bit, right bit, tilt]
var _panels: Array[Dictionary] = []   # {mesh, rect, glow, lit, off}
var _aux: Array[Dictionary] = []      # {key, uv, down, since}
var _driver: Node3D = null       # turned by the hinge about its own X; the shell's pivots follow it
var _hinge: VRHinge = null
var _lid_rest := Transform3D.IDENTITY
var _mirror_rest := Transform3D.IDENTITY
var _posed := INF
var _lid_shapes: Array = []      # [CollisionShape3D, the body it is on]
var _bay := false                 # the door and the cells' places are the game's
var _base := AABB()              # what does not fold, in the shell's frame


func _init() -> void:
	cart_size = Vector3(0.024, 0.030, 0.0024)


func _ready() -> void:
	row = GameAndWatchUnits.row(unit)
	if row.is_empty():
		push_error("[GameAndWatch] no unit '%s'" % unit)
	elif get_node_or_null("Shell") == null:
		add_child(GameAndWatchShell.build(row))
	row.merge(_shell_row(), true)
	_fold = str(row.get("fold", ""))
	_reflective_lcd = str(row.get("family", "")) in REFLECTIVE
	_lay_down()
	super()


## What another shell has of its own: `acl`, `plus`, `body`, `pointer` and `lid`, over the stand-in's.
func _shell_row() -> Dictionary:
	return {}


## Lay the shell on its back, the middle of what does not fold on this node.
func _lay_down() -> void:
	var shell := get_node_or_null("Shell") as Node3D
	if shell == null:
		return
	shell.transform = Transform3D.IDENTITY
	var first := true
	for n in shell.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or _folds(mi, shell):
			continue
		var box := _from_shell(mi, shell) * mi.get_aabb()
		_base = box if first else _base.merge(box)
		first = false
	var down := Basis(Vector3.RIGHT, -PI * 0.5)
	shell.transform = Transform3D(down, -(down * _base.get_center()))


func _folds(node: Node, shell: Node) -> bool:
	var n := node
	while n != null and n != shell:
		if str(n.name) in ["LidPivot", "MirrorPivot"]:
			return true
		n = n.get_parent()
	return false


func _from_shell(node: Node3D, shell: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n := node
	while n != null and n != shell:
		xf = n.transform * xf
		n = n.get_parent() as Node3D
	return xf


func _part(node_name: String) -> Node3D:
	return _glb.find_child(node_name, true, false) as Node3D if _glb != null else null


func _on_shell_ready() -> void:
	if _glb == null or row.is_empty():
		return
	body_size = Vector3(_base.size.x, _base.size.z, _base.size.y)
	var caps: Dictionary = row["presses"]
	for cap: String in caps:
		var node := _part(cap)
		if node == null:
			continue
		var mask := 0
		for way: String in caps[cap]:
			mask |= 1 << int(BITS[way])
		_presses.append([node, node.transform, int(BITS[caps[cap][0]]), TRAVEL, mask])
	var rockers: Dictionary = row["rockers"]
	for cap: String in rockers:
		var node := _part(cap)
		if node == null:
			continue
		var ways: Dictionary = rockers[cap]
		var bits := []
		for way: String in ["up", "down", "left", "right"]:
			bits.append(int(BITS[ways[way]]) if ways.has(way) else NO_WAY)
		_rockers.append([node, node.transform, bits[0], bits[1], bits[2], bits[3], float(ways["tilt"])])
	_build_fold()
	_build_panels()
	_build_aux()
	_build_bay()


# ── the picture ──

func _build_panels() -> void:
	var screens: Dictionary = row["screens"]
	for screen: String in screens:
		var mesh := _part(screen) as MeshInstance3D
		if mesh == null:
			continue
		var r: Array = screens[screen]
		var rect := Vector4(r[0], r[1], r[2], r[3])
		var panel := {"mesh": mesh, "rect": rect, "off": mesh.get_surface_override_material(0)}
		for look: Array in [["glow", GLOWING], ["lit", LIT]]:
			var mat := ShaderMaterial.new()
			mat.shader = look[1]
			mat.set_shader_parameter("source_rect", rect)
			panel[look[0]] = mat
		_panels.append(panel)
	if _panels.is_empty() or _screen == null:
		return
	# The game's own quad is not drawn: it lies on the main screen, where the game looks for a handheld's screen, and carries
	# the light the screen throws.
	var main: MeshInstance3D = _panels[0]["mesh"]
	var on := _panel_pose(main)
	_screen.get_parent().remove_child(_screen)
	main.add_child(_screen)
	_screen.transform = on[0]
	_screen.mesh = _screen.mesh.duplicate()
	(_screen.mesh as QuadMesh).size = on[1]
	screen_size = on[1]
	_screen.visible = true
	_screen.layers = 0


## Where a screen mesh's picture lies, read off its own texture coordinates: [a quad's pose on it, its size].
func _panel_pose(mesh: MeshInstance3D) -> Array:
	var arrays := mesh.mesh.surface_get_arrays(0)
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var near := [0, 0, 0]
	var ends := [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)]
	for i in uv.size():
		for k in 3:
			if uv[i].distance_squared_to(ends[k]) < uv[near[k]].distance_squared_to(ends[k]):
				near[k] = i
	var e1: Vector2 = uv[near[1]] - uv[near[0]]
	var e2: Vector2 = uv[near[2]] - uv[near[0]]
	var d1: Vector3 = at[near[1]] - at[near[0]]
	var d2: Vector3 = at[near[2]] - at[near[0]]
	var det := e1.x * e2.y - e1.y * e2.x
	if absf(det) < 1e-6:
		return [Transform3D(Basis.IDENTITY, mesh.get_aabb().get_center()), screen_size]
	var across := (d1 * e2.y - d2 * e1.y) / det
	var down := (d2 * e1.x - d1 * e2.x) / det
	var middle: Vector3 = at[near[0]] + across * (0.5 - uv[near[0]].x) + down * (0.5 - uv[near[0]].y)
	var x := across.normalized()
	var z := x.cross(-down).normalized()
	return [Transform3D(Basis(x, z.cross(x), z), middle), Vector2(across.length(), down.length())]


func _update_screen() -> void:
	var tex := null if host_picture_on_tv() else host_picture()
	var look := "glow" if screen_self_lit() else "lit"
	for panel in _panels:
		var mesh: MeshInstance3D = panel["mesh"]
		var mat: Material = panel["off"]
		if tex != null:
			mat = _fed(panel, look, tex)
		if mesh.get_surface_override_material(0) != mat:
			mesh.set_surface_override_material(0, mat)
			PropLighting.material_changed(mesh)


func _fed(panel: Dictionary, look: String, tex: Texture2D) -> ShaderMaterial:
	var mat: ShaderMaterial = panel[look]
	if mat.get_shader_parameter("source_tex") != tex:
		mat.set_shader_parameter("source_tex", tex)
	# A picture of another size is the core zoomed in on the panels: all of it, then.
	var rect: Vector4 = panel["rect"] if _is_own_face(tex) else Vector4(0, 0, 1, 1)
	if mat.get_shader_parameter("source_rect") != rect:
		mat.set_shader_parameter("source_rect", rect)
	return mat


func _is_own_face(tex: Texture2D) -> bool:
	var size := tex.get_size()
	return absf(size.x - float(row["frame"][0])) < 1.5 and absf(size.y - float(row["frame"][1])) < 1.5


func powered_on_screens(tex: Texture2D) -> Array:
	var out := []
	for panel in _panels:
		for look: String in ["glow", "lit"]:
			out.append([panel["mesh"], _fed(panel, look, tex), "gameandwatch_" + look])
	return out


func _update_screen_light() -> void:
	if _screen_light == null or _panels.is_empty():
		return
	var tex := null if host_picture_on_tv() else host_picture()
	if tex == null or not screen_self_lit():
		_screen_light.turn_off()
		return
	var r: Vector4 = _panels[0]["rect"] if _is_own_face(tex) else Vector4(0, 0, 1, 1)
	_screen_light.show_picture(tex, Rect2(r.x, r.y, r.z, r.w))


# ── the controls ──

## Every transform here is in the control meshes' parent frame, their pivot's, which is turned as the GLB is: +Z out of the face.
func animate_controls(btn: int, _lstick: Vector2, _rstick: Vector2) -> void:
	for e: Array in _presses:
		var rest: Transform3D = e[1]
		_ease(e[0], rest.translated(Vector3(0, 0, -float(e[3]) if btn & int(e[4]) else 0.0)))
	for e: Array in _rockers:
		var up := float((btn >> int(e[2])) & 1) - float((btn >> int(e[3])) & 1)
		var right := float((btn >> int(e[5])) & 1) - float((btn >> int(e[4])) & 1)
		var rest: Transform3D = e[1]
		_ease(e[0], Transform3D(Basis(Vector3.RIGHT, -up * float(e[6])) * Basis(Vector3.UP, right * float(e[6])) * rest.basis, rest.origin))


func _ease(node: Node3D, target: Transform3D) -> void:
	node.transform = node.transform.interpolate_with(target, EASE)


func _extra_poke_targets() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Array in _rockers:
		out.append(ControlPoke.rocker(e[0], e[1], (e[1] as Transform3D).origin, Vector3.FORWARD, Vector3.LEFT, Vector3.UP,
			[e[2], e[3], e[4], e[5]]))
	return out


func _build_aux() -> void:
	var places: Dictionary = row["aux"]
	for cap: String in places:
		var mesh := _part(cap) as MeshInstance3D
		if mesh == null:
			continue
		var key := VRButton.new()
		key.name = cap + "Key"
		key.trigger_radius = AUX_REACH
		key.depress_depth = TRAVEL
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		col.shape = BoxShape3D.new()
		key.add_child(col)
		var none := MeshInstance3D.new()      # a button looks for one as it enters the tree; the cap is handed over below
		none.name = "ButtonMesh"
		none.visible = false
		key.add_child(none)
		mesh.get_parent().add_child(key)
		key.transform = Transform3D(Basis.IDENTITY, mesh.transform * mesh.get_aabb().get_center())
		key.set_button_mesh(mesh)
		key.depress_axis = Vector3.FORWARD
		key.fit_box_to_mesh()
		if not _fold.is_empty():
			key.press_gate = func(_tip: Vector3) -> bool: return get_lid_angle_deg() > FACE_OPEN_DEG
		var entry := {"key": key, "uv": Vector2(places[cap][0], places[cap][1]), "down": false, "since": 0.0, "woke": false}
		key.button_pressed.connect(_on_aux.bind(entry))
		_aux.append(entry)


func _on_aux(entry: Dictionary) -> void:
	if _host == null:
		return
	if not bool(_host.get("is_powered_on")):
		entry["woke"] = true             # this press only switched it on
		_host.call("toggle_power")
		return
	entry["since"] = Time.get_ticks_msec() / 1000.0
	_touch(entry, true)


func _touch(entry: Dictionary, down: bool) -> void:
	if bool(entry["down"]) == down:
		return
	entry["down"] = down
	if _host != null and _host.has_method("feed_touch_point"):
		_host.call("feed_touch_point", POINTER_PORT, 0, entry["uv"], down)


func _process(delta: float) -> void:
	super(delta)
	_pose_lid()
	var now := Time.get_ticks_msec() / 1000.0
	for entry in _aux:
		if bool(entry["down"]) and not (entry["key"] as VRButton).is_held() and now - float(entry["since"]) >= TAP_S:
			_touch(entry, false)


func on_power_off() -> void:
	super()
	for entry in _aux:
		entry["down"] = false


## The game's power button is the ACL pin: its own cap is not drawn, and its legend is the shell's.
func has_start_stop_button() -> bool:
	return true


func configure_buttons(power_btn: VRButton, _reset_btn: VRButton, _eject_btn: VRButton) -> void:
	if power_btn == null or _glb == null or row.is_empty():
		return
	for part: String in ["ButtonMesh", "ButtonLabel"]:
		var own := power_btn.get_node_or_null(part) as Node3D
		if own != null:
			own.hide()
	var acl: Array = row["acl"]
	power_btn.global_transform = Transform3D(_glb.global_basis.orthonormalized(),
		_glb.global_transform * (Vector3(acl[0], acl[1], acl[2]) * 0.001))
	power_btn.trigger_radius = ACL_REACH
	power_btn.depress_depth = 0.0
	power_btn.set_depress_axis_world(-_glb.global_basis.z)
	var col := power_btn.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null and col.shape is BoxShape3D:
		col.shape = col.shape.duplicate()       # the scene's shape is every console's
		(col.shape as BoxShape3D).size = ACL_BOX
		col.transform = Transform3D.IDENTITY
	if not _fold.is_empty():
		power_btn.press_gate = func(_tip: Vector3) -> bool: return get_lid_angle_deg() > FACE_OPEN_DEG


# ── the cells ──

## The door's socket, a unit's own: its door is its own shell's.
static func cover_socket(unit_id: String) -> String:
	return "game_and_watch_%s_battery_cover" % unit_id


func _build_bay() -> void:
	var door := _part("BatteryCover") as MeshInstance3D
	if _bay or door == null or CoverSlots.host_of(self) == null:
		return
	_bay = true
	_paint_door(CoverSlots.shell_cover(door, cover_socket(unit), Vector3.FORWARD), door)
	var plus: Array = row["plus"]
	var size := str(row["cells"])
	for i in plus.size():
		var pivot := _part("Cell%dPivot" % (i + 1))
		var drawn := _part("Cell%d" % (i + 1))
		if drawn != null:
			drawn.hide()
		# A seat's +Z is toward the + end, its +Y out of the bay; a button cell lies + face out, and its +Y is any way across it.
		var z := Vector3(plus[i][0], plus[i][1], plus[i][2])
		var y := Vector3.FORWARD if absf(z.z) < 0.5 else Vector3.UP
		var seat := Node3D.new()
		seat.name = "Battery%s_%d" % [size, i + 1]
		pivot.get_parent().add_child(seat)
		seat.transform = Transform3D(Basis(y.cross(z), y, z), pivot.position)
	CellSlots.build_seats(_glb)


## The stand-in's door is its case's color, wherever it is; a mod dresses it in its own (the "PortCover" hook).
func _paint_door(zone: XRToolsSnapZone, door: MeshInstance3D) -> void:
	var paint := door.get_active_material(0)
	if zone == null or paint == null:
		return
	var put_on := func(cover: Node3D) -> void:
		var mesh := cover.get_node_or_null("Mesh") as MeshInstance3D
		if mesh != null and mesh.material_override == null:
			mesh.material_override = paint
	zone.has_picked_up.connect(put_on)
	if zone.picked_up_object != null:
		put_on.call(zone.picked_up_object)


# ── the lid ──

## A hinge turns a node about that node's own X. The two Multi Screen shapes fold about different edges, and a Panorama's lid
## and mirror go together, so the hinge turns a node of its own on the lid's axis and the shell's pivots are posed after it:
## X along the axis, Y from the axis to the lid's free edge, a positive turn toward the player.
func _build_fold() -> void:
	var lid := _part("LidPivot")
	if _fold.is_empty() or lid == null:
		return
	var panorama := _fold == "panorama"
	_lid_rest = lid.transform
	var mirror := _part("MirrorPivot")
	if mirror != null:
		_mirror_rest = mirror.transform
	var root := lid.get_parent() as Node3D if not panorama else mirror.get_parent() as Node3D
	var frame := Node3D.new()
	frame.name = "LidAxis"
	root.add_child(frame)
	var turn := Basis(Vector3.DOWN, Vector3.RIGHT, Vector3.BACK) if _fold == "s" else Basis.IDENTITY
	frame.transform = Transform3D(turn, (_mirror_rest * _lid_rest.origin) if panorama else _lid_rest.origin)
	_driver = Node3D.new()
	_driver.name = "LidDriver"
	frame.add_child(_driver)

	# The grip is the lid's free edge, and goes with it.
	var mesh := _part("Lid") as MeshInstance3D
	var box := mesh.transform * mesh.get_aabb()
	var grip := box
	if _fold == "v":
		grip = AABB(Vector3(box.position.x, box.end.y - 0.012, box.position.z), Vector3(box.size.x, 0.018, box.size.z))
	elif _fold == "s":
		grip = AABB(Vector3(box.end.x - 0.012, box.position.y, box.position.z), Vector3(0.018, box.size.y, box.size.z))
	else:
		grip = AABB(Vector3(box.position.x, box.position.y - 0.004, box.position.z), Vector3(box.size.x, 0.014, box.size.z))
	_hinge = VRHinge.new()
	_hinge.name = "LidHinge"
	_hinge.target = _driver
	_hinge.min_deg = -PANORAMA_OPEN_DEG if panorama else 0.0
	_hinge.max_deg = 0.0 if panorama else 180.0
	_hinge.engage_radius = 0.03
	_hinge.box_engages = true
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	col.shape = BoxShape3D.new()
	(col.shape as BoxShape3D).size = grip.size
	_hinge.add_child(col)
	lid.add_child(_hinge)
	_hinge.transform = Transform3D(Basis.IDENTITY, grip.get_center())
	set_lid_angle_deg(180.0)


## Pose the shell's own pivots, and the lid's collision, after the hinge.
func _pose_lid() -> void:
	if _driver == null:
		return
	var turn := _driver.rotation.x
	if is_equal_approx(turn, _posed):
		return
	_posed = turn
	var lid := _part("LidPivot")
	if _fold == "panorama":
		var at := _panorama(-rad_to_deg(turn))
		var mirror := _part("MirrorPivot")
		mirror.transform = Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(at.x)) * _mirror_rest.basis, _mirror_rest.origin)
		lid.transform = Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(at.y)) * _lid_rest.basis, _lid_rest.origin)
	else:
		var about := Vector3.UP if _fold == "s" else Vector3.RIGHT
		lid.transform = Transform3D(Basis(about, -turn if _fold == "s" else turn) * _lid_rest.basis, _lid_rest.origin)
	for e: Array in _lid_shapes:
		_follow_lid(e[0], e[1])


## The mirror's and the lid's own turns, degrees, for the lid turned `total` in all.
func _panorama(total: float) -> Vector2:
	for i in range(1, MIRROR.size()):
		var a: float = MIRROR[i - 1] + LID[i - 1]
		var b: float = MIRROR[i] + LID[i]
		if total <= b or i == MIRROR.size() - 1:
			var t := clampf((total - a) / (b - a), 0.0, 1.0)
			return Vector2(lerpf(MIRROR[i - 1], MIRROR[i], t), lerpf(LID[i - 1], LID[i], t))
	return Vector2.ZERO


## How far open, in degrees: 0 shut; 180 a Multi Screen opened flat, 73.2 a Panorama. -1 for a unit that does not fold.
func get_lid_angle_deg() -> float:
	if _driver == null:
		return -1.0
	var turn := rad_to_deg(_driver.rotation.x)
	return -turn if _fold == "panorama" else 180.0 - turn


func set_lid_angle_deg(open_deg: float) -> void:
	if _hinge == null:
		return
	if _fold == "panorama":
		_hinge.set_rotation_deg_no_signal(-clampf(open_deg, 0.0, PANORAMA_OPEN_DEG))
	else:
		_hinge.set_rotation_deg_no_signal(180.0 - clampf(open_deg, 0.0, 180.0))
	_pose_lid()


## The name label is laid on what does not move.
func name_label_body() -> Node3D:
	return _glb.find_child("Shell", true, false) as Node3D if _glb != null else null


# ── the body ──

## Collision and the pointer's target: the shell's convex pieces, and the lid's, which go with the lid. The pointer's leave the
## battery bay open, for the door and the cells to be pointed at.
func configure_handheld_body(host: Node3D) -> void:
	super(host)
	if _glb == null or row.is_empty():
		return
	_lid_shapes.clear()
	for body: Node3D in [host, host.get_node_or_null("PointerArea") as Node3D]:
		if body == null:
			continue
		var first := body.get_node_or_null("CollisionShape3D") as CollisionShape3D
		var pieces := []
		for piece: Array in row["body" if body == host else "pointer"]:
			pieces.append([piece, false])
		for piece: Array in row["lid"]:
			pieces.append([piece, true])
		for i in pieces.size():
			var col := first if i == 0 and first != null else CollisionShape3D.new()
			if col != first:
				col.name = "ShellPiece%d" % i
				body.add_child(col)
			var points := PackedVector3Array()
			for p: Array in pieces[i][0]:
				points.append(Vector3(p[0], p[1], p[2]) * 0.001)
			var shape := ConvexPolygonShape3D.new()
			shape.points = points
			shape.margin = PIECE_MARGIN
			col.shape = shape
			if pieces[i][1]:
				_lid_shapes.append([col, body])
				_follow_lid(col, body)
			else:
				var part := _part("Shell")
				col.transform = body.global_transform.affine_inverse() * part.global_transform
	if host is RigidBody3D:
		(host as RigidBody3D).max_contacts_reported = maxi((host as RigidBody3D).max_contacts_reported, 1)


func _follow_lid(col: CollisionShape3D, body: Node3D) -> void:
	var lid := _part("Lid")
	if lid != null and is_instance_valid(col) and is_instance_valid(body):
		col.transform = body.global_transform.affine_inverse() * lid.global_transform


## The hands: at the sides of the whole unit as it stands, so an open Mario Bros. is held by both halves.
func get_grip_anchor(is_left: bool) -> Transform3D:
	var at := super(is_left)
	if _fold == "s" and not is_left:
		at.origin.x += body_size.x * clampf((get_lid_angle_deg() - 90.0) / 90.0, 0.0, 1.0)
	return at


## The unit's own game is sealed in it (OwnGame), so its slot is inside the case, where nothing reaches it: the real one has none.
func configure_cartridge_slot(slot: Node3D) -> void:
	super(slot)
	slot.position = Vector3.ZERO


## The video lead leaves the back edge; a Donkey Kong's, its left side.
func configure_cable_attach(attach_point: Node3D) -> void:
	super(attach_point)
	if _fold == "v":
		attach_point.position = Vector3(-body_size.x / 2.0 - 0.002, 0, 0)
		aim_cable_exit(attach_point, Vector3(-1, 0, 0))
