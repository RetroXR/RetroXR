## ArcadeToken — a RETRO XR arcade token as a loose thing: the ones a cash box holds and spills (ArcadeCabinetFromModel), picked up
## by a hand or the desktop pointer like any small object, and put into a coin slot by pushing it through the slot's mouth
## (ArcadeCoinSlot), where it goes in as a coin does (the owner, 2026-11-15: "can you put a physical coin in coin slots").
## Built in code: the token's mesh (ArcadeCoinModule.token_mesh), a coin's disc to physics, its rim beveled to an edge.
class_name ArcadeToken
extends XRToolsPickable

const GROUP := &"arcade_token"
## Loose coins remain solid to a held cash tray, without making other held objects solid.
const TRAY_LAYER := 1 << 24
## A disc thicker to physics than the token is to the eye: a 2 mm disc jitters on a floor and slips through thin sheet.
const DISC_HEIGHT := 0.003
## How far in from the rim each face starts: the rim comes to an edge round the disc's middle. A square rim (a cylinder) is a
## band DISC_HEIGHT wide that a token stood on, steady up to 7 degrees off upright; on an edge it stands only balanced, and
## anything off upright falls flat. Deeper bevels (1 mm and more) make facets a token rests on half over.
const RIM_BEVEL := 0.0006
const MASS := 0.008
## Its inertia, as a multiple of a real 8 g disc's (m r^2 / 4 across, m r^2 / 2 about its axis). Jolt cannot invert one that
## small (a product of the moments under about 1e-19) and quietly gives the body a metre ball's instead (0.4 m: some 10,000
## times too much), so a token never turned under its own weight: let go at a slant it landed on its rim and stayed there,
## standing (measured 2026-11-15: from 30, 60 and 90 degrees it stayed at 30, 60 and 90). Twice a real one's clears it with
## room to spare (1.5 times is the least that does) and every slant then falls flat.
const INERTIA_SCALE := 2.0


## Which coin this is (ArcadeCoins: "token", "us_quarter", "jp_100yen") and its design; a slot takes any of them.
var coin_kind := ArcadeCoins.TOKEN
var quiet_until := 0
var _next_hit := 0
var _rolling_until := 0
var _settling_until := 0
var model_variant := "":
	set(v):
		model_variant = v
		var mesh := get_node_or_null("Mesh") as MeshInstance3D
		if mesh != null:
			mesh.mesh = ArcadeCoins.mesh_for(coin_key())
			PropLighting.mesh_changed(mesh)


## Its key, "<kind>:<variant>" (ArcadeCoins.key): what the slot shows going in and the cash box keeps.
func coin_key() -> String:
	return ArcadeCoins.key(coin_kind, model_variant)


## A coin, by its key (the token when empty or unknown), put in `parent` at `at`.
static func make(at: Transform3D, parent: Node, coin_key := "") -> ArcadeToken:
	var token := build(coin_key)
	parent.add_child(token)
	token.global_transform = at
	return token


## A coin, by its key, not yet in the tree (the spawn menu places it; its row's variant is set after, as model_variant).
static func build(coin_key := "") -> ArcadeToken:
	var kind := ArcadeCoins.kind_of(coin_key)
	var token := ArcadeToken.new()
	token.name = "ArcadeToken" if kind == ArcadeCoins.TOKEN else "Coin"
	token.coin_kind = kind
	token.model_variant = ArcadeCoins.variant_of(coin_key)
	token.collision_layer = 4
	token.collision_mask = 1 | 4 | TRAY_LAYER
	var m := ArcadeCoins.mass(kind)
	var r := ArcadeCoins.radius(kind)
	token.mass = m
	token.inertia = Vector3(0.25, 0.5, 0.25) * m * r * r * INERTIA_SCALE
	token.continuous_cd = true
	var pm := PhysicsMaterial.new()
	pm.friction = 0.6
	pm.bounce = 0.15
	token.physics_material_override = pm
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	col.shape = disc_shape(r)
	token.add_child(col)
	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	mesh.mesh = ArcadeCoins.mesh_for(token.coin_key())
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	token.add_child(mesh)
	var highlight := Node3D.new()
	highlight.name = "PickableHighlight"
	highlight.set_script(load("res://Scripts/Objects/highlights/pickable_highlight.gd"))
	token.add_child(highlight)
	return token


static var _discs := {}


## The token in a hand nearest `at`, or null.
static func held_near(tree: SceneTree, at: Vector3) -> ArcadeToken:
	var best: ArcadeToken = null
	var best_d := INF
	for n in tree.get_nodes_in_group(GROUP):
		var t := n as ArcadeToken
		if t == null or t.is_queued_for_deletion() or not t.is_picked_up():
			continue
		var d := t.global_position.distance_squared_to(at)
		if d < best_d:
			best_d = d
			best = t
	return best


## The physics disc, one shared by every coin of a size: a ring of points at the rim on its middle plane, and each face's ring
## RIM_BEVEL in.
static func disc_shape(r := ArcadeCoinModule.COIN_RADIUS) -> ConvexPolygonShape3D:
	var k := snappedf(r, 0.00001)
	if not _discs.has(k):
		var pts := PackedVector3Array()
		var half := Vector3(0.0, DISC_HEIGHT * 0.5, 0.0)
		for i in 32:
			var a := TAU * i / 32.0
			var c := Vector3(cos(a), 0.0, sin(a))
			pts.append(c * r)
			pts.append(c * (r - RIM_BEVEL) + half)
			pts.append(c * (r - RIM_BEVEL) - half)
		var disc := ConvexPolygonShape3D.new()
		disc.points = pts
		_discs[k] = disc
	return _discs[k]


func _ready() -> void:
	super()
	add_to_group(GROUP)
	# Jolt reports pre-solve point velocities, even for a coin that stops dead.
	max_contacts_reported = 3
	quiet_until = Engine.get_physics_frames() + 3


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var frame := Engine.get_physics_frames()
	if state.get_contact_count() == 0 or frame < quiet_until or freeze or is_picked_up():
		return
	var strongest := 0.0
	var hit := 0
	var floor_contact := -1
	for i in state.get_contact_count():
		var normal := state.get_contact_local_normal(i)
		var other_v := state.get_contact_collider_velocity_at_position(i)
		var speed := -(state.get_contact_local_velocity_at_position(i) - other_v).dot(normal)
		if speed > strongest:
			strongest = speed
			hit = i
		if normal.y > 0.65:
			floor_contact = i
	if strongest > 0.28 and frame >= _next_hit:
		var other := state.get_contact_collider_object(hit)
		var family := &"edge"
		var pitch := CoinAudio.pitch_for(coin_kind)
		if other is ArcadeToken:
			family = &"clink"
		elif other is Node and other.has_meta(&"coin_surface"):
			family = other.get_meta(&"coin_surface")
			pitch *= float(other.get_meta(&"coin_pitch"))
		elif absf(state.transform.basis.y.dot(state.get_contact_local_normal(hit))) > 0.94:
			family = &"flat"
		# A tipping coin makes its own final tap in the wobble take.
		if frame >= _settling_until or strongest > 0.9:
			CoinAudio.impact(family, state.transform.origin, clampf(strongest * 0.17, 0.065, 0.62), pitch)
			_next_hit = frame + 4
	if floor_contact < 0:
		return
	var support := state.get_contact_collider_object(floor_contact)
	if support is ArcadeToken or (support is Node and support.has_meta(&"coin_surface")):
		return
	var normal := state.get_contact_local_normal(floor_contact)
	var velocity := state.linear_velocity - state.get_contact_collider_velocity_at_position(floor_contact)
	var speed := velocity.slide(normal).length()
	var tilt := absf(state.transform.basis.y.dot(normal))
	var spin := state.angular_velocity.length()
	var pitch := CoinAudio.pitch_for(coin_kind)
	if tilt < 0.58 and speed > 0.065 and spin > 3.0:
		_rolling_until = frame + 12
		CoinAudio.motion(get_instance_id(), &"roll", state.transform.origin,
				clampf(speed * 0.36, 0.065, 0.46), pitch * clampf(0.64 + speed * 0.59, 0.65, 1.65))
	elif frame >= _settling_until and tilt > 0.58 and speed < 0.42 and (
			frame < _rolling_until or (spin > 9.0 and tilt < 0.999)):
		CoinAudio.impact(&"wobble", state.transform.origin, clampf(spin * 0.022, 0.15, 0.39), pitch)
		_settling_until = frame + roundi(0.5 * Engine.physics_ticks_per_second)
		_rolling_until = 0
	elif speed > 0.095 and tilt > 0.74:
		CoinAudio.motion(get_instance_id(), &"slide", state.transform.origin,
				clampf(speed * 0.26, 0.05, 0.35), pitch * clampf(0.76 + speed * 0.32, 0.8, 1.5))
