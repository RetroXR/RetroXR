## ArcadeCoinBucket — something to carry coins in (the owner, 2026-12-08: "for coins can you add a coin bucket"; asked which,
## "Do a arcade cup and metal collection pail"): the red token cup an arcade hands out, and an operator's galvanized pail.
## Coins lie in it as loose things, as in a cabinet's cash box, and by the same code (ArcadeCashPhysics, round): they jostle as
## it is carried, pour out over its rim when it is tipped, stay in it where it passes through the room in a hand, and any coin
## dropped or poured into it is its coin (counted and saved with it). It spawns full of a coin, or empty (the row's variant).
##
## Built in code round the models (RetroXR-models generic/coin-cup and generic/coin-pail: Y up, the origin at the middle of
## the outside bottom): the model at three levels, a floor and flat walls to physics, a pointer's shell, and the pail's bail.
class_name ArcadeCoinBucket
extends XRToolsPickable

const SPAWN_PREFIX := "coin_bucket:"
const CUP := "cup"
const PAIL := "pail"
## kind -> its label, its model at each level (near to far) and where each level ends (metres), the body's node in the
## model, its inside to physics (ArcadeCashPhysics._round, from the models' asset_stats.json: the inside radius at the floor
## and at the rim, the inside floor and the rim; and how many flat walls stand for the round one), its mass (kg), and how
## many coins it comes with when it comes full.
const KINDS := {
	CUP: {"label": "Token Cup", "levels": ["res://imported-assets/arcade/buckets/coin_cup.glb",
			"res://imported-assets/arcade/buckets/coin_cup_lod1.glb", "res://imported-assets/arcade/buckets/coin_cup_lod2.glb"],
		"ends": [1.5, 4.0], "body": "Cup", "round": {"r0": 0.0329, "r1": 0.0424, "y0": 0.0032, "y1": 0.105, "sides": 12},
		"mass": 0.08, "full": 30},
	PAIL: {"label": "Coin Pail", "levels": ["res://imported-assets/arcade/buckets/coin_pail.glb",
			"res://imported-assets/arcade/buckets/coin_pail_lod1.glb", "res://imported-assets/arcade/buckets/coin_pail_lod2.glb"],
		"ends": [2.5, 6.0], "body": "Pail", "round": {"r0": 0.0751, "r1": 0.0973, "y0": 0.0068, "y1": 0.175, "sides": 16},
		"mass": 0.7, "full": 60},
}
## The spawn rows' variants: what it comes holding. A row taken as it stands ("") comes full of tokens.
const EMPTY := "empty"
const FILLS: Array = [
	{"id": "token", "label": "Full of RETRO XR tokens"},
	{"id": "us_quarter", "label": "Full of US quarters"},
	{"id": "jp_100yen", "label": "Full of 100 yen coins"},
	{"id": "empty", "label": "Empty"},
]


## The rows' variants with every coin a mod has added (ModApi.add_coin) among them: a bucket comes full of those too.
static func fills() -> Array:
	var out: Array = []
	for row: Dictionary in FILLS:
		if str(row["id"]) == EMPTY:
			for kind: String in ArcadeCoins.mod_kinds():
				out.append({"id": kind, "label": "Full of: %s" % str(ArcadeCoins.spec(kind).get("label", kind))})
		out.append(row)
	return out


## A wall to the room and to coins while it is loose, metres: its inner face the drawn one, thick outward (a cup's wall is
## 1.2 mm and a pail's 0.8: a coin under a pile's weight goes through a sheet that thin).
const WALL := 0.003
## Set on one a save brought back (ScenePersistence): it holds what it was saved holding, and is never filled again.
const LOADED_META := &"bucket_loaded"
## The pail's bail (the model's Handle, turning about its own X on the ears). It is a pail's handle: taken by its upper
## half (the rim, the bail) or from a distance, the pail is CARRIED BY THE BAIL and hangs from the hand, swinging as the
## hand moves (the owner, 2026-12-08: "can you have physics on the handle as thats how its grabed and can swing"); taken by
## its lower half it is held as it stands, as a cup is, and can be tipped out (a pail on its bail cannot be: it hangs).
## Not in a hand, the bail falls to the rim under its weight and lies there, on whichever side the pail leans to.
const HANDLE := "Handle"
const HANDLE_DOWN_DEG := 118.0
## Where a hand has the bail, in the pail's frame with the bail upright: the middle of its grip (coin-pail's Handle: its
## origin on the ears at 154 mm, its grip 120 mm over them).
const GRIP := Vector3(0.0, 0.274, 0.0)
## A hand at or over this height on the pail takes it by the bail (its frame, metres: half way up).
const BAIL_GRAB_OVER := 0.0875
## From the grip to what hangs under it (the pail and its coins: a little under the pail's middle).
const SWING_LENGTH := 0.21
## What a swing loses each tick: it dies away in two or three, as a loaded pail's does.
const SWING_DAMP := 0.012
## How long the grip takes to come to the hand that took the pail, seconds.
const SWING_TAKE := 0.25
## The bail alone: from the ears to its weight, how fast its swing dies, what it keeps of a knock against the rim, and how
## fast a hand stands it up (radians per second).
const BAIL_ARM := 0.08
const BAIL_DRAG := 6.0
const BAIL_BOUNCE := 0.25
const BAIL_RAISE := 14.0
const CASH := preload("res://Scripts/Objects/arcade/arcade_cash_physics.gd")

var bucket_kind := CUP
## What it came holding (FILLS' ids). Set before it enters the room (the spawn menu, a save); it fills once, then.
var model_variant := ""
var _handles: Array[Node3D] = []
## The bail's turn about the ears (0 upright), its rate, and the side it last lay on.
var _bail := deg_to_rad(HANDLE_DOWN_DEG)
var _bail_w := 0.0
var _bail_side := 1.0
## A hand has it by the bail.
var _by_bail := false
## The swing: where the grip was when it was taken and how far it has come to the hand (0 to 1), and what hangs under the
## grip, now and a tick ago (the room's frame).
var _swing_from := Vector3.ZERO
var _swing_k := 1.0
var _bob := Vector3.ZERO
var _bob_was := Vector3.ZERO
var _swing_axis := Vector3.RIGHT
## Which way the pail stood up a tick ago, and how fast it is turning about the grip (radians per second).
var _up_was := Vector3.ZERO
var _swing_w := 0.0


## A bucket of `kind`, not yet in the tree (the spawn menu places it; its row's variant is set before that).
static func build(kind: String) -> ArcadeCoinBucket:
	if not KINDS.has(kind):
		kind = CUP
	var spec: Dictionary = KINDS[kind]
	var bucket := ArcadeCoinBucket.new()
	bucket.name = "CoinCup" if kind == CUP else "CoinPail"
	bucket.bucket_kind = kind
	bucket.collision_layer = 4
	bucket.collision_mask = 1 | 4
	bucket.mass = float(spec["mass"])
	# The other hand may take it from the one that has it (a pail off its bail by its body, to tip it out).
	bucket.second_hand_grab = XRToolsPickable.SecondHandGrab.SWAP
	var pm := PhysicsMaterial.new()
	pm.friction = 0.6
	pm.bounce = 0.1
	bucket.physics_material_override = pm
	var levels: Array = spec["levels"]
	var ends: Array = spec["ends"]
	for i in levels.size():
		var scene := load(str(levels[i])) as PackedScene
		if scene == null:
			continue
		var level := scene.instantiate() as Node3D
		level.name = "LOD%d" % i
		bucket.add_child(level)
		for n in level.find_children("*", "GeometryInstance3D", true, false):
			var g := n as GeometryInstance3D
			g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			g.visibility_range_begin = 0.0 if i == 0 else float(ends[i - 1])
			g.visibility_range_end = float(ends[i]) if i < ends.size() else 0.0
			g.visibility_range_begin_margin = 0.0
			g.visibility_range_end_margin = 0.0
			# (a hand's-size thing: its shadow costs more than it shows)
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# To the room, and to coins while it is loose: a floor as thick as the model's, and flat walls round it.
	var round: Dictionary = spec["round"]
	var parts := CASH.round_parts(round, WALL, float(round["y0"]))
	var pointer := StaticBody3D.new()
	pointer.name = "PointerArea"
	pointer.collision_layer = ArcadeCoinSlot.POINTABLE_LAYER
	pointer.collision_mask = 0
	for i in parts.size():
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D" if i == 0 else "BucketWall%d" % i
		col.shape = (parts[i] as Array)[0]
		col.transform = (parts[i] as Array)[1]
		bucket.add_child(col)
		# What a pointer's ray meets (the desktop pointer and the laser look on their own layers): the same shell, open at the
		# top, so a ray down into it reaches a coin.
		var pcol := CollisionShape3D.new()
		pcol.shape = col.shape
		pcol.transform = col.transform
		pointer.add_child(pcol)
	bucket.add_child(pointer)
	var highlight := Node3D.new()
	highlight.name = "PickableHighlight"
	highlight.set_script(load("res://Scripts/Objects/highlights/pickable_highlight.gd"))
	bucket.add_child(highlight)
	return bucket


## The spawn string of a kind's row.
static func spawn_id(kind: String) -> String:
	return SPAWN_PREFIX + kind


func _ready() -> void:
	super()
	for n in find_children(HANDLE, "Node3D", true, false):
		_handles.append(n as Node3D)
		(n as Node3D).rotation.x = _bail
	picked_up.connect(_taken)
	dropped.connect(_let_go)
	set_physics_process(not _handles.is_empty())
	var spec: Dictionary = KINDS[bucket_kind]
	var tray := find_child(str(spec["body"]), true, false) as MeshInstance3D
	if tray == null or tray.mesh == null:
		push_warning("[CoinBucket] %s has no model: it holds no coins" % name)
		return
	var round: Dictionary = spec["round"]
	# What it comes holding, once: a save's coins as they were, a spawned one's by its variant.
	if not has_meta(LOADED_META):
		var coin := "token" if model_variant.is_empty() else model_variant
		if coin != EMPTY and ArcadeCoins.has_kind(coin):
			# Of every design the coin has, at random (the owner, 2026-12-08: "have it be a random vary of the variants for
			# yen and quarters or if any mods have variants"): a pail of quarters is not sixty of one year's.
			var n := int(spec["full"])
			var designs: Array = ArcadeCoins.variants(coin)
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			var kinds: Array[String] = []
			for i in n:
				var design := str(ArcadeCoins.spec(coin).get("default", ""))
				if not designs.is_empty():
					design = str((designs[rng.randi() % designs.size()] as Dictionary).get("id", design))
				kinds.append(ArcadeCoins.key(coin, design))
			set_meta(CASH.COUNT_META, n)
			set_meta(CASH.KINDS_META, kinds)
		set_meta(LOADED_META, true)
	var cash := Node.new()
	cash.name = "CashPhysics"
	cash.set_script(CASH)
	add_child(cash)
	cash.call("configure", tray, AABB(), round, false)
	var kinds_now: Array = get_meta(CASH.KINDS_META, [])
	var r := ArcadeCoins.radius(ArcadeCoins.kind_of(str(kinds_now[0]))) if not kinds_now.is_empty() else ArcadeCoinModule.COIN_RADIUS
	cash.call("restore", round_places(round, mini(int(get_meta(CASH.COUNT_META, 0)), CASH.LIMIT), r))


## How many coins lie in it now.
func coin_count() -> int:
	var cash := get_node_or_null("CashPhysics")
	if cash == null:
		return 0
	cash.call("watch")
	return (cash.get("tokens") as Array).size()


## Where `n` coins of radius `r` lie in a round container (its frame): flat, in rings round its middle that touch neither
## each other nor the wall, layer on layer, each layer turned from the one under it. Pure.
static func round_places(round: Dictionary, n: int, r: float) -> Array[Transform3D]:
	var pitch := 2.0 * r + 0.002
	var reach := float(round["r0"]) * cos(PI / int(round["sides"])) - r - 0.002
	# One layer: the middle and every ring that fits; too narrow for a ring, two side by side if they fit, or one.
	var layer: Array[Vector2] = []
	if reach >= pitch:
		layer.append(Vector2.ZERO)
		var k := 1
		while k * pitch <= reach:
			for i in 6 * k:
				layer.append(Vector2.from_angle(TAU * i / (6.0 * k)) * (k * pitch))
			k += 1
	elif reach >= pitch * 0.5:
		layer.append(Vector2(pitch * 0.5, 0.0))
		layer.append(Vector2(-pitch * 0.5, 0.0))
	else:
		layer.append(Vector2.ZERO)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6173
	var out: Array[Transform3D] = []
	for i in n:
		var level := i / layer.size()
		var at := layer[i % layer.size()].rotated(level * 1.1)
		out.append(Transform3D(Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)),
			Vector3(at.x, float(round["y0"]) + 0.002 + 0.004 * level, at.y)))
	return out


## Taken: by the bail, or as it stands (see HANDLE). A seat (a snap zone) holds it as it stands.
func _taken(_what: Variant = null) -> void:
	var by := get_picked_up_by()
	_by_bail = false
	if _handles.is_empty() or by == null or by is XRToolsSnapZone:
		return
	var at := global_transform.affine_inverse() * by.global_position
	_by_bail = bool(by.get("picked_up_ranged")) or at.y >= BAIL_GRAB_OVER
	if not _by_bail:
		return
	_swing_from = global_transform * GRIP
	_swing_k = 0.0
	_bob = _swing_from - global_basis.y.normalized() * SWING_LENGTH
	_bob_was = _bob
	_swing_axis = global_basis.x.normalized()
	_up_was = Vector3.ZERO
	_swing_w = 0.0


## Let go off its bail, it keeps the swing it had: what hangs under the grip goes on as it was going.
func _let_go(_what: Variant = null) -> void:
	if not _by_bail:
		return
	_by_bail = false
	if is_picked_up() or freeze:
		return
	# (about the grip, which has the hand's speed: the pail's own origin, GRIP under it, goes round it)
	var turn := _swing_axis * _swing_w
	angular_velocity += turn
	linear_velocity += turn.cross(global_position - (global_transform * GRIP))
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, linear_velocity)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, angular_velocity)


## Where a hold really puts it (XRToolsGrabDriver's hook, each tick it is held): by the bail, its grip is in the hand and
## the pail HANGS from it, a pendulum about the grip's own axis (the pail's X, as the hand turns it): the hand's moves swing
## it, turning the wrist about the grip does nothing (the grip turns on its wire), and rolling it tips the pail sideways.
## Verlet, so the hand's own motion is the only push it needs.
func constrain_grab(destination: Transform3D, _holder: Node3D = null) -> Transform3D:
	var by := get_picked_up_by()
	if not _by_bail or by == null:
		return destination
	var dt := get_physics_process_delta_time()
	_swing_k = minf(1.0, _swing_k + dt / SWING_TAKE)
	var pivot := _swing_from.lerp(by.global_position, smoothstep(0.0, 1.0, _swing_k))
	var axis := destination.basis.x.normalized()
	var next := _bob + (_bob - _bob_was) * (1.0 - SWING_DAMP) + Vector3.DOWN * (9.8 * dt * dt)
	var arm := next - pivot
	arm -= axis * arm.dot(axis)
	if arm.length_squared() < 0.00000001:
		arm = -destination.basis.y
		arm -= axis * arm.dot(axis)
	arm = arm.normalized()
	_bob_was = _bob
	_bob = pivot + arm * SWING_LENGTH
	var up := -arm
	_swing_w = _up_was.signed_angle_to(up, axis) / dt if _up_was != Vector3.ZERO and dt > 0.0 else 0.0
	_up_was = up
	_swing_axis = axis
	var basis := Basis(axis, up, axis.cross(up).normalized())
	return Transform3D(basis, pivot - basis * GRIP)


## The bail: upright while a hand has it, and otherwise a weight on the ears' axis that falls to the rim, by the pail's own
## lean (tipped, it flops across).
func _physics_process(delta: float) -> void:
	if _handles.is_empty():
		return
	if _by_bail:
		_bail = move_toward(_bail, 0.0, BAIL_RAISE * delta)
		_bail_w = 0.0
	else:
		if sleeping and _bail_w == 0.0 and absf(absf(_bail) - deg_to_rad(HANDLE_DOWN_DEG)) < 0.0001:
			return
		var limit := deg_to_rad(HANDLE_DOWN_DEG)
		var g := global_basis.orthonormalized().inverse() * (Vector3.DOWN * 9.8)
		# (the bail stands along (0, cos, sin) in the pail's frame; its weight's turn about the ears)
		var pull := (cos(_bail) * g.z - sin(_bail) * g.y) / BAIL_ARM
		# Stood dead upright with nothing to tip it, it goes the way it last lay.
		if absf(_bail) < 0.02 and absf(_bail_w) < 0.05 and absf(pull) < 3.0:
			_bail_w = 0.8 * _bail_side
		_bail_w += (pull - BAIL_DRAG * _bail_w) * delta
		_bail += _bail_w * delta
		if absf(_bail) >= limit:
			_bail = signf(_bail) * limit
			_bail_side = signf(_bail)
			# against the rim: a knock, then it lies there while its weight holds it
			_bail_w = -_bail_w * BAIL_BOUNCE if absf(_bail_w) > 1.0 else 0.0
	for h in _handles:
		h.rotation.x = _bail
