## RetroVDisc -- a V.Flash game: a 120 mm CD sealed for good in a caddy with a clear face (V.Disc), at the
## sizes of RetroXR-models' vtech/vflash/disc (docs/dev/vflash.md).
##
## The caddy is the child "Shell", drawn here unless a mod has put its own in first (xenu.vdisc). It is
## seated as it stands, square to the tray, and never turned; the platter inside turns alone
## (turn_platter). The game's name is on the caddy's label, its art on the platter under the clear face.
class_name RetroVDisc
extends RetroDisc

const MM := 0.001
## The caddy's own frame (its GLB's): the clear label side +Z, the round end +Y. In the disc's: the label
## side +Y, the wavy edge +Z, toward the player.
const CASE_BASIS := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
## The disc's middle in the caddy's frame, mm.
const MIDDLE := Vector3(0.0, 84.5, -0.6)
const CASE_BOX := AABB(Vector3(-75.2, 0.0, -4.7), Vector3(141.8, 156.5, 9.9))
## The label: its middle and its size in the caddy's frame, mm.
const LABEL_AT := Vector3(0.85, 34.85, 4.7)
const LABEL_MM := Vector2(119.7, 43.3)
## Renamed, the game's resizing of a cartridge's boxes by name passes them by (as xenu.umd's).
const BODY_BOX := "CaseBox"

const CLEAR := Color8(30, 100, 250, 180)
const WHITE := Color8(225, 227, 226)
const TAB := Color8(123, 162, 253)


func _ready() -> void:
	if not has_node("Shell"):
		add_child(_build_caddy())
	(get_node("Shell") as Node3D).transform = case_pose()
	_box("CollisionShape3D")
	_box("PointerArea/CollisionShape3D")
	super._ready()
	remove_from_group("case_disc")


## The caddy's frame in the disc's.
static func case_pose() -> Transform3D:
	return Transform3D(CASE_BASIS, -(CASE_BASIS * MIDDLE) * MM)


func can_visually_spin() -> bool:
	return false


func turn_platter(radians: float) -> void:
	var platter := get_node_or_null("DiscMesh") as Node3D
	if platter != null:
		platter.rotate_object_local(Vector3.UP, radians)


## A fresh shape: the scene's is every disc's.
func _box(path: String) -> void:
	var col := get_node_or_null(path) as CollisionShape3D
	if col == null:
		return
	var in_case := case_pose() * AABB(CASE_BOX.position * MM, CASE_BOX.size * MM)
	var shape := BoxShape3D.new()
	shape.size = in_case.size
	col.shape = shape
	col.transform = Transform3D(Basis.IDENTITY, in_case.get_center())
	col.name = BODY_BOX


func _apply_system_size() -> void:
	super()
	var title := get_node_or_null("GameLabel") as Label3D
	if title == null:
		return
	title.position = case_pose() * ((LABEL_AT + Vector3(0.0, 0.0, 0.5)) * MM)
	title.outline_size = 0
	fit_title(title, (LABEL_MM - Vector2(10.0, 12.0)) * MM)


## The name is the caddy's label: it stays whatever the platter wears.
func _show_label_art(tex: Texture2D) -> void:
	super(tex)
	var title := get_node_or_null("GameLabel") as Label3D
	if title != null:
		title.visible = true


# ── the stand-in's caddy ─────────────────────────────────────────────────────

static func _outline() -> PackedVector2Array:
	var out := PackedVector2Array()
	# The wavy edge, left to right, then the sides and the round end.
	for i in 25:
		var x := lerpf(-60.0, 52.0, i / 24.0)
		out.append(Vector2(x, 3.6 - 3.6 * cos(TAU * (x + 40.0) / 52.0)))
	out.append_array([Vector2(60.0, 4.0), Vector2(66.0, 13.0), Vector2(66.6, 24.0), Vector2(66.6, 104.0)])
	for i in 13:
		var a := PI * i / 12.0
		out.append(Vector2(-3.0 + 69.6 * signf(cos(a)) * pow(absf(cos(a)), 0.72), 104.0 + 52.5 * pow(sin(a), 0.72)))
	out.append_array([Vector2(-72.6, 24.0), Vector2(-69.0, 10.0)])
	return out


static func _build_caddy() -> Node3D:
	var shell := Node3D.new()
	shell.name = "Shell"
	var clear := StandInSolids.paint(CLEAR, 0.08)
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var white := StandInSolids.paint(WHITE, 0.5)
	var plan := _outline()
	var hub := ConnectorShapes.circle(20.0, 28, Vector2(0.0, 84.5))
	var s := StandInSolids.new()
	s.slab(white, plan, -4.7, -1.6)
	s.ring(clear, plan, hub, Vector2(0.0, 84.5), 0.6, 5.0)
	# The shutter's side and its tab.
	s.box(white, Vector3(-75.0, 62.5, -4.9), Vector3(-72.0, 106.7, -0.5))
	s.box(StandInSolids.paint(TAB, 0.3), Vector3(-76.2, 62.5, -0.5), Vector3(-67.0, 106.7, 5.2))
	s.commit(shell, "Case")
	var l := StandInSolids.new()
	l.slab(StandInSolids.paint(Color8(236, 236, 232), 0.6), ConnectorShapes.rrect(LABEL_MM.x, LABEL_MM.y, 5.0, 4, Vector2(LABEL_AT.x, LABEL_AT.y)), 4.9, 5.1)
	l.commit(shell, "CaseLabel")
	return shell
