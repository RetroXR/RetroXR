## ArcadeCashBox — a generated (morphing) cabinet's cash box: an open metal tray in a vault behind its coin doors, directly under
## the slots as on a real upright, that every coin a player puts in drops into as a token (the owner, 2026-11-17: "add the same
## coin logic and an area for coins to go with a coin tray for the morphing cabinet"; then, asked whether the tray was in a good
## place, "Yes" to moving it there: at the back of the bay it was far from the slots and behind the board).
##
## The coin doors stand on one panel hinged on its left edge (CoinPanel); swung open, the vault behind it is open and the tray
## stands on its floor. Its handle is a strip at the panel's right edge, so the slots and the returns on it are aimed at as
## before; shut, a slab behind it keeps a pointer from reaching the tray through it. The vault's room AND its mouth (the panel's
## thickness) are cut out of the cabinet's collision and pointer boxes (RetroSystemModelArcadeCabinet.CASH_VAULT_META); the
## mouth is shut to coins by a wall of its own (PANEL_WALL) that swings with the panel, and the vault is lined to coins.
##
## It is the model cabinets' cash box, the same code: an ArcadeCabinetFromModel that builds nothing but its CashBoxLiftOff, so
## the tray is a cover in a slot of its own (taken out, carried with its coins, put back, saved with its count), its coins are
## the box's (ArcadeCashPhysics), a coin given back leaves it, and a loose one a load brings back is dressed as the tray. Its
## socket is its own (SOCKET): a model cabinet's box and this one never dress as each other.
class_name ArcadeCashBox
extends ArcadeCabinetFromModel

const SOCKET := "cabinet_generic_cash_box"
## The tray, metres: across, tall, front to back (its pull across the front's top the last CASH_PULL of it).
const TRAY := Vector3(0.17, 0.10, 0.13)
## The panel past the outer coin doors' middles each side, its bottom and top (above the bay's top, under the deck's lip), and
## its thickness; the vault's depth behind it and its walls' inset.
const PANEL_MARGIN := 0.085
const PANEL_Y := Vector2(0.515, 0.775)
const PANEL_T := 0.012
const VAULT_DEPTH := 0.20
const VAULT_WALL := 0.004
const OPEN_DEG := 100.0
## Where the pointer slab behind the shut panel starts (the cabinet's coin-area pointer plate's bottom: 5 cm over the bay's top).
const SLAB_BOTTOM := 0.55
## The cabinet body's collision shape in the vault's mouth: the shut panel, to coins.
const PANEL_WALL := "CashPanelWall"
## How far past the panel's front face the mouth is cut out of the cabinet's collision.
const MOUTH_CLEAR := 0.002

var _vault: Node3D = null
var _tray: MeshInstance3D = null
var _panel_axis: Node3D = null
var _panel_turn: Node3D = null
var _pointer_slab: CollisionShape3D = null
var _panel_wall: CollisionShape3D = null
## The shut panel's wall in the panel's frame: it swings with the panel (_physics_process).
var _panel_wall_rel := Transform3D.IDENTITY
## The vault's lining to coins and trays: its floor, back, sides and top, shapes of the cabinet's body.
var _lining: Array[CollisionShape3D] = []
## The tray seated now, with its exception from the cabinet (cleared from the tray, where it is kept, when it comes out).
var _excepted: PhysicsBody3D = null
## The box last seated in the vault (kept as the slot lets go of it on its way out of the tree).
var _seated: PortCover = null


func _ready() -> void:
	# (no model to build: only the cash box, which setup makes)
	set_physics_process(true)


## Build (again, after a morph: the coin doors are the form's) the panel and the vault behind `coins`, and the tray in it once.
func setup(cabinet: Node3D, coins: Array) -> void:
	var doors: Array[Node3D] = []
	for c in coins:
		if is_instance_valid(c) and (c as Node3D).is_inside_tree():
			doors.append(c as Node3D)
	if doors.is_empty():
		return
	var x0 := INF
	var x1 := -INF
	var face := -INF
	for d in doors:
		var at := cabinet.to_local(d.global_position)
		x0 = minf(x0, at.x)
		x1 = maxf(x1, at.x)
		face = maxf(face, at.z)
	x0 -= PANEL_MARGIN
	x1 += PANEL_MARGIN
	if _vault == null:
		_vault = Node3D.new()
		_vault.name = "CashVault"
		cabinet.add_child(_vault)
	# the vault's frame: its origin on the panel's back face, at the bottom, across the middle
	_vault.position = Vector3((x0 + x1) * 0.5, PANEL_Y.x, face - PANEL_T)
	var w := x1 - x0
	var h := PANEL_Y.y - PANEL_Y.x
	_open_face(cabinet, x0, x1)
	# (a deep deck's coin doors stood forward on blocks: the panel stands there now, the blocks would fill the vault)
	for blk in cabinet.find_children("CoinDoorBlock*", "MeshInstance3D", true, false):
		(blk as Node3D).visible = false
	_build_walls(w, h)
	_build_coin_panel(cabinet, doors, w, h)
	if _tray == null:
		_tray = MeshInstance3D.new()
		_tray.name = CASH_BOX
		if _tray_drawn == null:
			_tray_drawn = tray_mesh(TRAY)
		_tray.mesh = _tray_drawn
		_tray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vault.add_child(_tray)
		_tray.position = Vector3(0.0, VAULT_WALL + 0.001, -VAULT_DEPTH * 0.5)
		_make_slot.call_deferred(_tray)
	# the vault's room out of the cabinet's collision and pointer boxes, and its mouth with it, through the panel's thickness
	# A shut panel holds coins in by a wall of its own in the mouth (_add_panel_wall), gone while the panel is open. The
	# cut stopped at the panel's back face at first, so the cabinet stayed solid across the OPEN mouth too: a held tray
	# passes through the cabinet, its coins do not, and a loaded tray pulled out drove them into that unseen wall and
	# dragged the cabinet with them (63 mm with thirty coins; the owner, 2026-11-17: "as i pull the coin box out, it can
	# collide with the cabinet and it moves a bit there").
	var room := AABB(_vault.position + Vector3(-w * 0.5, 0.0, -VAULT_DEPTH), Vector3(w, h, VAULT_DEPTH))
	cabinet.set_meta(RetroSystemModelArcadeCabinet.CASH_VAULT_META, AABB(room.position, room.size + Vector3(0.0, 0.0, PANEL_T + MOUTH_CLEAR)))
	var host := cabinet.get_parent() as Node3D
	if host != null and cabinet.has_method("configure_collision"):
		cabinet.call_deferred("configure_collision", host)
		_add_pointer_slab.call_deferred(host, AABB(room.position, room.size + Vector3(0.0, 0.0, PANEL_T + 0.01)))
		_add_panel_wall.call_deferred(host, room)


## The coin face (the builder's CoinFace: the front between the bay's door and the control panel) with the panel's opening in
## it: the face hidden, four strips of it round the opening in its place (beside the face, so a morph that builds another face
## takes them with the old one).
func _open_face(cabinet: Node3D, x0: float, x1: float) -> void:
	var face := cabinet.find_child("CoinFace", true, false) as MeshInstance3D
	if face == null or not face.mesh is BoxMesh:
		return
	var parent := face.get_parent() as Node3D
	# By a mark, not the name: siblings of one name get names of Godot's own, and the strips of a wider form were left
	for c in parent.get_children():
		if c.has_meta(&"coin_face_around"):
			parent.remove_child(c)
			c.queue_free()
	face.visible = false
	var fs := (face.mesh as BoxMesh).size
	var fc := face.position
	var fx0 := fc.x - fs.x * 0.5
	var fx1 := fc.x + fs.x * 0.5
	var fy0 := fc.y - fs.y * 0.5
	var fy1 := fc.y + fs.y * 0.5
	var mat := face.get_active_material(0)
	# (left, right, below, above), each [x0, x1, y0, y1] in the face's parent's frame
	for r: Array in [[fx0, x0, fy0, fy1], [x1, fx1, fy0, fy1], [x0, x1, fy0, PANEL_Y.x], [x0, x1, PANEL_Y.y, fy1]]:
		if r[1] - r[0] <= 0.0005 or r[3] - r[2] <= 0.0005:
			continue
		var mi := MeshInstance3D.new()
		mi.name = "CoinFaceAround%d" % parent.get_child_count()
		mi.set_meta(&"coin_face_around", true)
		var bm := BoxMesh.new()
		bm.size = Vector3(r[1] - r[0], r[3] - r[2], fs.z)
		mi.mesh = bm
		mi.material_override = mat
		parent.add_child(mi)
		mi.position = Vector3((r[0] + r[1]) * 0.5, (r[2] + r[3]) * 0.5, fc.z)


## The vault's lining: back, sides, floor and top, dark sheet.
func _build_walls(w: float, h: float) -> void:
	# By a mark, not the name: the five walls all asked for "VaultWall", Godot named four of them its own way, and a morph
	# cleared only one: the four-player form's wide lining stuck through a narrower cabinet after it.
	for c in _vault.get_children():
		if c.has_meta(&"vault_wall"):
			_vault.remove_child(c)
			c.queue_free()
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.07, 0.07, 0.08)
	dark.roughness = 0.8
	var t := VAULT_WALL
	var d := VAULT_DEPTH
	for spec: Array in [[Vector3(w, h, t), Vector3(0, h * 0.5, -d + t * 0.5)], [Vector3(t, h, d), Vector3(-w * 0.5 + t * 0.5, h * 0.5, -d * 0.5)],
			[Vector3(t, h, d), Vector3(w * 0.5 - t * 0.5, h * 0.5, -d * 0.5)], [Vector3(w, t, d), Vector3(0, t * 0.5, -d * 0.5)],
			[Vector3(w, t, d), Vector3(0, h - t * 0.5, -d * 0.5)]]:
		var mi := MeshInstance3D.new()
		mi.name = "VaultWall%d" % _vault.get_child_count()
		mi.set_meta(&"vault_wall", true)
		var bm := BoxMesh.new()
		bm.size = spec[0]
		mi.mesh = bm
		mi.material_override = dark
		_vault.add_child(mi)
		mi.position = spec[1]


## The panel the coin doors stand on, hinged on its left edge, its handle a strip at its right.
func _build_coin_panel(cabinet: Node3D, doors: Array[Node3D], w: float, h: float) -> void:
	if _panel_axis == null:
		_panel_axis = Node3D.new()
		_panel_axis.name = "CoinPanelAxis"
		_vault.add_child(_panel_axis)
		# VRHinge turns its target about the target's own X: X down the hinge (-Y: the left edge opens outward at + angles)
		_panel_axis.transform = Transform3D(Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)), Vector3(-w * 0.5, 0.0, 0.0))
		_panel_turn = Node3D.new()
		_panel_turn.name = "CoinPanel"
		_panel_axis.add_child(_panel_turn)
	else:
		# rebuilt shut (a morph while it stood open built it crooked: its parts are laid at the shut pose)
		_panel_turn.rotation = Vector3.ZERO
		_panel_axis.position = Vector3(-w * 0.5, 0.0, 0.0)
		for c in _panel_turn.get_children():
			if not c is ArcadeCoinModule:
				_panel_turn.remove_child(c)
				c.queue_free()
	var body := StandardMaterial3D.new()
	body.albedo_color = Color(0.13, 0.13, 0.15)
	body.metallic = 0.4
	body.roughness = 0.45
	var plate := MeshInstance3D.new()
	plate.name = "PanelPlate"
	var bm := BoxMesh.new()
	bm.size = Vector3(w, h, PANEL_T)
	plate.mesh = bm
	plate.material_override = body
	_panel_turn.add_child(plate)
	plate.global_transform = _vault.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, h * 0.5, PANEL_T * 0.5))
	var handle := MeshInstance3D.new()
	handle.name = "PanelHandle"
	var hm := BoxMesh.new()
	hm.size = Vector3(0.016, 0.08, 0.014)
	handle.mesh = hm
	handle.material_override = steel()
	_panel_turn.add_child(handle)
	handle.global_transform = _vault.global_transform * Transform3D(Basis.IDENTITY, Vector3(w * 0.5 - 0.022, h * 0.5, PANEL_T + 0.007))
	# the coin doors go with the panel
	for d in doors:
		if d.get_parent() != _panel_turn:
			d.reparent(_panel_turn, true)
	var grab := Area3D.new()
	grab.name = "CoinPanelGrab"
	grab.set_script(load(SCRIPT_HINGE))
	grab.collision_layer = 0
	grab.collision_mask = 0
	grab.set("engage_radius", 0.10)
	grab.set("target", _panel_turn)
	grab.set("min_deg", 0.0)
	grab.set("max_deg", OPEN_DEG)
	grab.set("grip_engages", true)
	grab.set("box_engages", true)
	_panel_turn.add_child(grab)
	grab.global_transform = _vault.global_transform * Transform3D(Basis.IDENTITY, Vector3(w * 0.5 - 0.022, h * 0.5, PANEL_T + 0.01))
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.04, h * 0.8, 0.03)
	col.shape = shape
	grab.add_child(col)


## A slab behind the shut panel in the cabinet's pointer area, so a pointer at the panel finds the cabinet, not the tray.
func _add_pointer_slab(host: Node3D, room: AABB) -> void:
	var area := host.find_child("PointerArea", true, false) as Node3D
	if area == null:
		return
	if is_instance_valid(_pointer_slab):
		# (out of the tree at once: still there, the new one would get a name of Godot's own)
		_pointer_slab.get_parent().remove_child(_pointer_slab)
		_pointer_slab.queue_free()
	_pointer_slab = CollisionShape3D.new()
	_pointer_slab.name = "PointerCashPanel"
	var slab := BoxShape3D.new()
	# from SLAB_BOTTOM up, as the cabinet's own coin-area plate: a ray aimed down at the board in the open bay passes under it
	var y0 := maxf(room.position.y, SLAB_BOTTOM)
	slab.size = Vector3(room.size.x, room.end.y - y0, 0.02)
	_pointer_slab.shape = slab
	area.add_child(_pointer_slab)
	var cab := get_parent() as Node3D
	_pointer_slab.global_position = cab.to_global(Vector3(room.get_center().x, (y0 + room.end.y) * 0.5, room.end.z - PANEL_T - 0.015))


## The shut panel to coins: a box of the cabinet's own body filling the vault's mouth (`room`'s front, the panel's thickness),
## switched off while the panel is open (_physics_process).
func _add_panel_wall(host: Node3D, room: AABB) -> void:
	if not host is CollisionObject3D:
		return
	if is_instance_valid(_panel_wall):
		# (out of the tree at once: still there, the new one was named CashPanelWall2 and found by name by no one)
		_panel_wall.get_parent().remove_child(_panel_wall)
		_panel_wall.queue_free()
	_panel_wall = CollisionShape3D.new()
	_panel_wall.name = PANEL_WALL
	var wall := BoxShape3D.new()
	wall.size = Vector3(room.size.x, room.size.y, PANEL_T)
	_panel_wall.shape = wall
	host.add_child(_panel_wall)
	var cab := get_parent() as Node3D
	var shut := Transform3D(cab.global_basis.orthonormalized(),
		cab.to_global(Vector3(room.get_center().x, room.get_center().y, room.end.z + PANEL_T * 0.5)))
	# kept in the panel's frame as it stands shut: open, the wall goes where the plate is (switched off at 4 degrees, the
	# mouth was open to coins while the plate still covered most of it)
	var turn_shut := _panel_turn.global_transform if is_instance_valid(_panel_turn) else shut
	if is_instance_valid(_panel_turn):
		var r := _panel_turn.rotation
		_panel_turn.rotation = Vector3.ZERO
		turn_shut = _panel_turn.global_transform
		_panel_turn.rotation = r
	_panel_wall_rel = turn_shut.affine_inverse() * shut
	_panel_wall.global_transform = shut
	_add_lining(host, cab, room)


## The vault's lining as shapes of the cabinet's body (its meshes alone were not solid: with the tray out, a coin dropped where
## the tray had been fell through the vault's floor into the cabinet): floor, back, sides and top, each a sheet as drawn.
func _add_lining(host: Node3D, cab: Node3D, room: AABB) -> void:
	for c in _lining:
		if is_instance_valid(c):
			c.get_parent().remove_child(c)
			c.queue_free()
	_lining.clear()
	var t := VAULT_WALL
	var c0 := room.get_center()
	for spec: Array in [
			[Vector3(room.size.x, t, room.size.z), Vector3(c0.x, room.position.y + t * 0.5, c0.z)],
			[Vector3(room.size.x, t, room.size.z), Vector3(c0.x, room.end.y - t * 0.5, c0.z)],
			[Vector3(room.size.x, room.size.y, t), Vector3(c0.x, c0.y, room.position.z + t * 0.5)],
			[Vector3(t, room.size.y, room.size.z), Vector3(room.position.x + t * 0.5, c0.y, c0.z)],
			[Vector3(t, room.size.y, room.size.z), Vector3(room.end.x - t * 0.5, c0.y, c0.z)]]:
		var col := CollisionShape3D.new()
		col.name = "CashVaultLining%d" % _lining.size()
		var box := BoxShape3D.new()
		box.size = spec[0]
		col.shape = box
		host.add_child(col)
		col.global_transform = Transform3D(cab.global_basis.orthonormalized(), cab.to_global(spec[1]))
		_lining.append(col)


## Shut (within a few degrees), the slab and the wall stand; open, they are gone, and a token lying in a return cup (held still
## there, the cup's) drops: the cup has swung away with the panel.
var _was_open := false


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_panel_turn):
		return
	var open := absf(_panel_turn.rotation.x) >= deg_to_rad(4.0)
	if is_instance_valid(_pointer_slab) and _pointer_slab.disabled != open:
		_pointer_slab.disabled = open
	if is_instance_valid(_panel_wall):
		var at := _panel_turn.global_transform * _panel_wall_rel
		if not at.is_equal_approx(_panel_wall.global_transform):
			_panel_wall.global_transform = at
	if open and not _was_open:
		for c in _panel_turn.get_children():
			if c is ArcadeCoinModule:
				for t: Variant in (c as Node).get("_cup_tokens"):
					if is_instance_valid(t) and (t as RigidBody3D).freeze:
						(t as RigidBody3D).freeze = false
						(t as RigidBody3D).sleeping = false
	_was_open = open


## The cabinet going (deleted, or the room cleared): the tray in its vault goes with it, and the coins in that tray. Left, it was
## a loose box where the cabinet had stood, inside the next one put there.
func _exit_tree() -> void:
	# (the slot has let go of it on its own way out by now: the box last seated is remembered)
	# Asked before the cast: casting a freed object is an error of its own.
	if not is_instance_valid(_seated):
		return
	var box := _seated as Node
	if box == null or box.is_queued_for_deletion():
		return
	if (box as XRToolsPickable).is_picked_up() and not (box as XRToolsPickable).get_picked_up_by() is XRToolsSnapZone:
		return
	var state := _cash_state(box as PortCover)
	if state != null:
		for t: Variant in state.get("tokens"):
			if is_instance_valid(t):
				(t as Node).queue_free()
	box.queue_free()


## The cabinet is being built again as another model (ScenePersistence.rebuild_system): the tray is the room's and
## goes into the new cabinet's vault, so it does not go with this one (_exit_tree).
func before_rebuild() -> void:
	_seated = null


func _forget_seated() -> void:
	if is_instance_valid(_cash_zone) and _cash_zone.picked_up_object == null:
		_seated = null


## A morph: the form's coin doors on the panel go with their form (morph_to frees the cabinet's own form children; these were
## moved onto the panel, and kept, a set more each morph, all taking every coin), and the panel is put back shut.
func drop_form_doors() -> void:
	if not is_instance_valid(_panel_turn):
		return
	_panel_turn.rotation = Vector3.ZERO
	for c in _panel_turn.get_children():
		if c.has_meta(ArcadeCabinetBuilder.FORM_META):
			_panel_turn.remove_child(c)
			c.queue_free()


## Whether the coin panel is open (the vault reachable).
func is_open() -> bool:
	return is_instance_valid(_panel_turn) and absf(_panel_turn.rotation.x) >= deg_to_rad(4.0)


func _make_slot(part: MeshInstance3D) -> void:
	if not is_instance_valid(part) or not part.is_inside_tree():
		return
	var out := LIFT_OFF_OUT
	var zone := CoverSlots.shell_cover(part, SOCKET, out)
	if zone == null:
		return
	_loose_lift_offs[SOCKET] = [part, out]
	zone.has_picked_up.connect(_dress_lift_off.bind(part, out))
	# Seated, the tray is part of the machine: it and the cabinet do not collide (its floor and walls, solid to its coins, stood
	# against the vault's sides and turned a cabinet let go leaning off its feet); taken out, it is a thing in the room again.
	var host := CoverSlots.host_of(part) as PhysicsBody3D
	if host != null:
		zone.has_picked_up.connect(func(b: Node3D) -> void:
			_seated = b as PortCover
			if b is PhysicsBody3D:
				_except(b as PhysicsBody3D, host))
		zone.has_dropped.connect(func() -> void:
			# forgotten a moment later: on the cabinet's way out the slot lets go first, and _exit_tree still needs it
			_forget_seated.call_deferred()
			# from the tray, where it was put: cleared from the cabinet's list, which never held it, a tray taken out went on
			# passing through its cabinet
			if is_instance_valid(_excepted) and is_instance_valid(host):
				_excepted.remove_collision_exception_with(host)
			_excepted = null)
	_cash_zone = zone
	_cash_source = part
	zone.preview_rail = CASH_RAIL
	if zone.picked_up_object != null:
		_seated = zone.picked_up_object as PortCover
		_dress_lift_off(zone.picked_up_object, part, out)
		if host != null and zone.picked_up_object is PhysicsBody3D:
			_except(zone.picked_up_object as PhysicsBody3D, host)
	for c in get_tree().get_nodes_in_group(PortCover.group_for(SOCKET)):
		_dress_loose(c)
	if not get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.connect(_on_node_added)


func _except(b: PhysicsBody3D, host: PhysicsBody3D) -> void:
	if is_instance_valid(_excepted) and _excepted != b:
		_excepted.remove_collision_exception_with(host)
	b.add_collision_exception_with(host)
	_excepted = b


## A coin door of the cabinet: its coins go into the box, and one it gives back comes out of it.
func take_coins(coin: ArcadeCoinModule) -> void:
	# known by its player, as a model cabinet's doors are (_build_coin): the box banks the coin that landed there (without it,
	# every coin went in as the token)
	_coin_modules[coin.player] = coin
	if not coin.coin_inserted.is_connected(_bank_coin):
		coin.coin_inserted.connect(_bank_coin)
	if not coin.coin_returned.is_connected(_unbank_coin):
		coin.coin_returned.connect(_unbank_coin)


static var _steel: StandardMaterial3D = null


## A cash box's sheet steel, brushed (the owner, 2026-11-17: "give the coin box a material, it looks so flat"): galvanized gray,
## metallic, its roughness and its normal a noise stretched one way into fine streaks, laid on every face at one scale
## (triplanar). One shared by every cash box, the model cabinets' too (ArcadeCashPhysics.configure wears it on the tray).
static func steel() -> StandardMaterial3D:
	if _steel == null:
		_steel = _make_steel()
	return _steel


## Touches nothing shared: prepare() has a worker call it.
static func _make_steel() -> StandardMaterial3D:
	var grain := FastNoiseLite.new()
	grain.noise_type = FastNoiseLite.TYPE_VALUE_CUBIC
	grain.frequency = 0.08
	grain.fractal_octaves = 3
	var rough := NoiseTexture2D.new()
	rough.noise = grain
	rough.width = 256
	rough.height = 8
	rough.seamless = true
	var bump := NoiseTexture2D.new()
	bump.noise = grain
	bump.width = 256
	bump.height = 8
	bump.seamless = true
	bump.as_normal_map = true
	bump.bump_strength = 1.6
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.60, 0.62, 0.65)
	m.metallic = 0.72
	m.roughness = 0.55
	m.roughness_texture = rough
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.normal_enabled = true
	m.normal_texture = bump
	m.normal_scale = 0.35
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(12.0, 12.0, 12.0)
	return m


## The one cash box every cabinet draws: made in code it has no name to be known by, so a tray of its own had its hull
## worked out again on each cabinet spawned (MeshArraysCache.answer), 75 ms of a desktop frame.
static var _tray_drawn: ArrayMesh = null
## The steel as a room on the bake draws it (prepare). Worn by nothing: the engine shares one shader between materials
## alike, and drops it with the last of them.
static var _steel_unshaded: StandardMaterial3D = null
## A worker is making the tray (prepare).
static var _preparing := false


## Coroutine. The tray and its steel made on a worker, and what they are drawn with compiled there, before a cabinet is
## built: awaited by SpawnAssets.acquire_system. Made in setup(), the steel's shader was compiled where it stood the first
## time after an install, and each reading of the new mesh waited for the renderer to be done with it too: 574 + 181 + 141 ms
## of one frame on a Quest 3 (2026-12-25). In a room on the bake the steel is a kept material the prop shader cannot draw
## (triplanar), so PropLighting has it unshaded before the first frame: that is the one compiled there, the lit one is
## never drawn. Nothing is drawn headless, where only the main thread may make a mesh: setup()
## makes it there, as it does for a cabinet nobody prepared for.
static func prepare() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if _tray_drawn != null or tree == null or not ModelWarmer.loads_threaded():
		return
	if _preparing:
		while _preparing:
			await tree.process_frame
		return
	_preparing = true
	var began := Time.get_ticks_msec()
	var kept := _steel
	var baked := PropLighting.converting()
	var made := {}
	var land := func(mesh: ArrayMesh, mat: StandardMaterial3D, unshaded: StandardMaterial3D) -> void:
		made["mesh"] = mesh
		made["steel"] = mat
		made["unshaded"] = unshaded
	BackgroundTask.start(func() -> void:
		var mat := kept if kept != null else _make_steel()
		var mesh := tray_mesh(TRAY, mat)
		var unshaded: StandardMaterial3D = null
		if baked:
			unshaded = mat.duplicate() as StandardMaterial3D
			unshaded.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var drawn := unshaded if baked else mat
		if RenderingServer.has_method(&"mesh_prepare_materials"):
			RenderingServer.call(&"mesh_prepare_materials", mesh.get_rid(), [drawn.get_rid()])
		land.call_deferred(mesh, mat, unshaded), true, "arcade cash box")
	while made.is_empty():
		await tree.process_frame
	# A cabinet built meanwhile made its own: that one stays.
	if _steel == null:
		_steel = made["steel"]
	if _tray_drawn == null:
		_tray_drawn = made["mesh"]
	_steel_unshaded = made["unshaded"]
	_preparing = false
	print("[Arcade] the cash box and its shaders made in %d ms, off the main thread (steel %s)" % [
		Time.get_ticks_msec() - began, "unshaded, for the room's bake" if baked else "lit"])


## An open tray of 1.5 mm sheet in its own frame, its middle at the origin's x and z and its floor at y 0: the floor, four walls
## and a pull (a lip) across the top of its front. Pure.
static func tray_mesh(size: Vector3, mat: StandardMaterial3D = null) -> ArrayMesh:
	if mat == null:
		mat = steel()
	var t := CASH_SHEET
	var front := size.z * 0.5 - CASH_PULL
	var back := -size.z * 0.5
	var d := front - back
	var zc := (front + back) * 0.5
	# (the walls stand on the floor, the sides between the front and the back: no two sheets share a face)
	var parts := [
		AABB(Vector3(-size.x * 0.5, 0.0, back), Vector3(size.x, t, d)),
		AABB(Vector3(-size.x * 0.5, t, back), Vector3(size.x, size.y - t, t)),
		AABB(Vector3(-size.x * 0.5, t, front - t), Vector3(size.x, size.y - t, t)),
		AABB(Vector3(-size.x * 0.5, t, back + t), Vector3(t, size.y - t, d - 2.0 * t)),
		AABB(Vector3(size.x * 0.5 - t, t, back + t), Vector3(t, size.y - t, d - 2.0 * t)),
		# the pull: a lip across the front's top, the box's last CASH_PULL
		AABB(Vector3(-size.x * 0.25, size.y - 0.004, front), Vector3(size.x * 0.5, 0.004, CASH_PULL)),
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b: AABB in parts:
		var bm := BoxMesh.new()
		bm.size = b.size
		st.append_from(bm, 0, Transform3D(Basis.IDENTITY, b.get_center()))
	st.set_material(mat)
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	return mesh
