## The arcade cabinet's coin, cash box and swap fixes of 2026-12-08 (sixteen reported problems, checked against the code first),
## each on the real Morphing Arcade Cabinet standing on a floor (the room's own system scene, no mod): the vault's lining and its
## panel's wall, the tray's collision exception, refunds from where a coin went, held coins given back as the coins they were,
## tokens in a return cup riding with the cabinet, coins still going in when their door is taken down, the marquee's own light.
extends "res://Tests/test_suite.gd"

class Hand extends Node3D:
	var picked_up_ranged := false
	var held: XRToolsPickable
	func drop_object(v := Vector3.ZERO, w := Vector3.ZERO) -> void:
		if is_instance_valid(held):
			held.let_go(self, v, w)
			held = null
	func _pick_up_object(obj: XRToolsPickable) -> void:
		if obj.is_picked_up():
			obj.drop()
		held = obj
		obj.pick_up(self)

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")


func _ready() -> void:
	suite_tag = "arcade-fix"
	show_pass_detail = true
	get_tree().create_timer(150).timeout.connect(func() -> void: get_tree().quit(1))
	_escrow_keys()
	var floor_body := StaticBody3D.new()
	var floor_col := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(10, 0.1, 10)
	floor_col.shape = floor_shape
	floor_col.position.y = -0.05
	floor_body.add_child(floor_col)
	add_child(floor_body)
	var sys := _spawn(Vector3.ZERO)
	var other := _spawn(Vector3(2.0, 0.0, 0.0))
	await _wait(120)
	var cash := _find_cash(sys)
	var box := cash.get("_seated") as PortCover if cash != null else null
	_ok(cash != null and box != null, "the cabinet stands with its tray seated in its vault")
	if box == null:
		_finish()
		return
	_marquees(sys, other)
	_vault(sys, cash)
	await _panel_wall(sys, cash)
	await _refunds(sys, cash, box)
	await _cup_rides(sys, cash)
	await _door_taken_down(sys, cash)
	_finish()


func _spawn(at: Vector3) -> RigidBody3D:
	var sys := SYSTEM_SCENE.instantiate() as RigidBody3D
	sys.set("model_id", "arcade_cabinet_generic")
	sys.set("systemid", "arcade")
	add_child(sys)
	sys.global_position = at
	sys.add_to_group("spawned")
	return sys


## A coin given back is the newest held, as the coin it was; the game takes the oldest; take_all says which coins it emptied.
func _escrow_keys() -> void:
	var e := ArcadeInputState.CoinEscrow.new()
	e.hold(0, "us_quarter")
	e.hold(0, "token")
	e.hold(0, "jp_100yen")
	_ok(e.take_back(0) and e.taken_key() == "jp_100yen", "a coin return gives back the newest held, as that coin", e.taken_key())
	_eq(e.next(10.0, true), 0, "the game takes a held coin")
	_ok(e.take_back(0) and e.taken_key() == "token", "the game took the oldest: the next return is the middle coin", e.taken_key())
	e.hold(1, "us_quarter")
	e.hold(1, "token")
	var all := e.take_all()
	_ok(int(all.get(1, 0)) == 2 and e.taken_all_keys().get(1, []) == ["us_quarter", "token"], "take_all says which coins it emptied",
		str(e.taken_all_keys()))


## Two cabinets of one scene: putting one's marquee out leaves the other's lit.
func _marquees(a: Node, b: Node) -> void:
	var ma := a.find_child("Marquee", true, false) as MeshInstance3D
	var mb := b.find_child("Marquee", true, false) as MeshInstance3D
	if ma == null or mb == null:
		_ok(false, "both cabinets have a marquee")
		return
	_ok(ma.get_active_material(0) != mb.get_active_material(0), "each cabinet lights its own marquee material")


## The vault's lining: five walls, built again without leaving the old ones, and solid as five shapes of the cabinet.
func _vault(sys: Node, cash: ArcadeCashBox) -> void:
	var vault := cash.get("_vault") as Node3D
	var walls := vault.get_children().filter(func(c: Node) -> bool: return c.has_meta(&"vault_wall"))
	_eq(walls.size(), 5, "the vault has five lining sheets")
	var doors: Array = []
	for c in (cash.get("_panel_turn") as Node).get_children():
		if c is ArcadeCoinModule:
			doors.append(c)
	cash.setup(cash.get_parent() as Node3D, doors)
	walls = vault.get_children().filter(func(c: Node) -> bool: return c.has_meta(&"vault_wall") and not c.is_queued_for_deletion())
	_eq(walls.size(), 5, "built again (a morph), the vault still has five: none of the old ones left")
	var lining := sys.get_children().filter(func(c: Node) -> bool: return str(c.name).begins_with("CashVaultLining"))
	_ok(lining.size() >= 5, "the lining is solid: shapes of the cabinet's body", "%d" % lining.size())
	_ok(cash.get("_coin_modules").size() >= 2, "the cash box knows its doors by player (a coin's kind reaches the box)",
		"%d" % cash.get("_coin_modules").size())


## Opened 10 degrees, the panel's wall stands and has swung with the plate.
func _panel_wall(sys: Node, cash: ArcadeCashBox) -> void:
	await _wait(4)
	var wall := sys.get_node_or_null(ArcadeCashBox.PANEL_WALL) as CollisionShape3D
	var turn := cash.get("_panel_turn") as Node3D
	if wall == null or turn == null:
		_ok(false, "the panel and its wall are there")
		return
	var shut := wall.global_transform
	turn.rotation.x = deg_to_rad(10.0)
	await _wait(3)
	_ok(not wall.disabled, "10 degrees open, the panel's wall still stands")
	_ok(wall.global_position.distance_to(shut.origin) > 0.005, "and has swung with the plate",
		"%.4f m" % wall.global_position.distance_to(shut.origin))
	turn.rotation.x = 0.0
	await _wait(3)
	_ok(wall.global_position.distance_to(shut.origin) < 0.0005, "shut again, it is back in the mouth")


## A coin banked with the tray out drops loose; given back, that token goes (no second coin). A coin banked in the tray and
## given back after the tray came out still leaves that tray. Out of its slot, the tray collides with its cabinet again.
func _refunds(sys: RigidBody3D, cash: ArcadeCashBox, box: PortCover) -> void:
	_ok(box.get_collision_exceptions().has(sys), "seated, the tray does not collide with its cabinet")
	cash._bank_coin(0)
	var count := int(box.get_meta(ArcadeCabinetFromModel.CASH_COINS_META, 0))
	var hand := Hand.new()
	add_child(hand)
	hand.global_transform = box.global_transform
	hand._pick_up_object(box)
	for i in 40:
		hand.global_position += Vector3(0, 0, 0.01)
		await get_tree().physics_frame
	_ok((cash.get("_cash_zone") as XRToolsSnapZone).picked_up_object == null, "the tray is out of its slot")
	_ok(not box.get_collision_exceptions().has(sys), "out of its slot, the tray collides with its cabinet again")
	var before := get_tree().get_nodes_in_group(ArcadeToken.GROUP).size()
	cash._bank_coin(1)
	_eq(get_tree().get_nodes_in_group(ArcadeToken.GROUP).size(), before + 1, "a coin banked with no tray drops as one token")
	cash._unbank_coin(1)
	await get_tree().process_frame
	var live := get_tree().get_nodes_in_group(ArcadeToken.GROUP).filter(func(t: Node) -> bool: return not t.is_queued_for_deletion())
	_eq(live.size(), before, "given back, that token goes: one coin, not two")
	cash._unbank_coin(0)
	_eq(int(box.get_meta(ArcadeCabinetFromModel.CASH_COINS_META, 0)), count - 1,
		"a coin banked in the tray comes back out of that tray, though it is out of its slot")
	hand.drop_object()
	(cash.get("_cash_zone") as XRToolsSnapZone).pick_up_object(box)
	await _wait(10)


## A coin given back lies in its door's cup; carried, the cabinet takes it along.
func _cup_rides(sys: RigidBody3D, cash: ArcadeCashBox) -> void:
	var door := (cash.get("_coin_modules") as Dictionary).get(0) as ArcadeCoinModule
	if door == null:
		_ok(false, "player 1 has a door")
		return
	door.return_coin("us_quarter")
	await get_tree().create_timer(ArcadeCoinModule.RETURN_FALL_SECONDS + 0.3).timeout
	var cup: Array = door.get("_cup_tokens")
	var token := cup.back() as ArcadeToken if not cup.is_empty() else null
	_ok(token != null and token.coin_key() == "us_quarter", "the coin given back lies in the cup as the coin it was",
		token.coin_key() if token != null else "none")
	if token == null:
		return
	var rel := door.global_transform.affine_inverse() * token.global_position
	sys.freeze = true
	sys.global_position += Vector3(0.6, 0.0, 0.3)
	await _wait(4)
	var now := door.global_transform.affine_inverse() * token.global_position
	_ok(now.distance_to(rel) < 0.002, "carried, the cabinet takes the token in its cup along", "%.4f m" % now.distance_to(rel))
	sys.global_position -= Vector3(0.6, 0.0, 0.3)
	await _wait(4)
	sys.freeze = false
	# Grabbed on a ray (the desktop pointer: is_picked_up() does not count it), it comes out of the cup with the ray.
	var holder := Node3D.new()
	add_child(holder)
	token.ray_holder = holder
	token.ray_grabbed.emit(token, holder)
	var away := token.global_position + Vector3(0.0, 0.25, 0.30)
	for i in 10:
		token.global_position = away
		await get_tree().physics_frame
	_ok(token.global_position.distance_to(away) < 0.001 and not cup.has(token), "grabbed on a ray, the coin comes out of the cup",
		"%.3f m from the ray's point" % token.global_position.distance_to(away))
	token.ray_holder = null
	holder.queue_free()


## A door taken down (a morph) with a coin still on its way in: the coin comes back out in front of the cabinet.
func _door_taken_down(sys: RigidBody3D, cash: ArcadeCashBox) -> void:
	var door := (cash.get("_coin_modules") as Dictionary).get(1) as ArcadeCoinModule
	if door == null:
		_ok(false, "player 2 has a door")
		return
	(door.get("_keys") as Array).append("jp_100yen")
	var before := get_tree().get_nodes_in_group(ArcadeToken.GROUP).size()
	door.get_parent().remove_child(door)
	door.queue_free()
	await _wait(3)
	var after := get_tree().get_nodes_in_group(ArcadeToken.GROUP)
	var back := after.filter(func(t: Node) -> bool: return (t as ArcadeToken).coin_key() == "jp_100yen")
	_ok(after.size() >= before + 1 and not back.is_empty(), "the coin still going in comes back out, as the coin it was",
		"%d -> %d tokens" % [before, after.size()])


func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _find_cash(n: Node) -> ArcadeCashBox:
	if n is ArcadeCashBox:
		return n as ArcadeCashBox
	for c in n.get_children():
		var got := _find_cash(c)
		if got != null:
			return got
	return null
