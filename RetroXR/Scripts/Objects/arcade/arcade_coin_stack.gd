## A stack of coins in a hand (the spawn menu's 5 and 10 on a coin's tile; the owner, 2026-12-08: "a button label 5 and 10 on
## the bottom of coins to spawn 5 or 10 coins in stack thag are held"). Every coin of it is a real ArcadeToken. The hand holds
## the TOP one, as it holds any coin; the rest ride under it, stacked along its axis, frozen and touching nothing. Then:
##
##   - let go, the stack is that many loose coins, standing as they stood and going as the hand was going;
##   - the held coin put in a slot (ArcadeCoinSlot.spend: dropped, then freed) leaves the next one in the same hand, so a
##     stack is fed in coin after coin; one of the others carried through a slot's mouth goes in too (a slot takes any coin
##     that crosses it), and the stack closes up.
##
## A node of the room's beside the coins (not the held coin's child: that coin is the first to go). It ends with its stack.
class_name ArcadeCoinStack
extends Node

const MOST := 20

## The coin in the hand, and the ones under it, top to bottom.
var lead: ArcadeToken
var under: Array[ArcadeToken] = []
## What holds the lead (a hand's pickup, a snap zone), while it is held.
var _by: Node3D = null


## The stack `top` is the top of, `n` coins with it: the others made like it, under it. `top` is in the room.
static func attach(top: ArcadeToken, n: int) -> ArcadeCoinStack:
	var stack := ArcadeCoinStack.new()
	stack.name = "CoinStack"
	stack.lead = top
	var room := top.get_parent()
	for i in clampi(n, 1, MOST) - 1:
		var coin := ArcadeToken.build(top.coin_key())
		coin.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		coin.freeze = true
		room.add_child(coin)
		coin.global_transform = top.global_transform
		stack.under.append(coin)
	room.add_child(stack)
	return stack


## The stack a coin is the top of, or null.
static func of(coin: Node) -> ArcadeCoinStack:
	if coin == null or coin.get_parent() == null:
		return null
	for n in coin.get_parent().get_children():
		if n is ArcadeCoinStack and (n as ArcadeCoinStack).lead == coin:
			return n
	return null


func _ready() -> void:
	# After the hand has put the held coin where it is this tick.
	process_physics_priority = 200
	_lead_is(lead)
	for coin in under:
		_carry(coin)
	_place()


## How many coins it is now.
func count() -> int:
	return riding().size() + (1 if is_instance_valid(lead) and not lead.is_queued_for_deletion() else 0)


## The coins under the top one that are still there, top to bottom (one a slot took is gone: untyped as it is looked at,
## a freed coin handed to a typed parameter is an error).
func riding() -> Array[ArcadeToken]:
	var out: Array[ArcadeToken] = []
	for i in under.size():
		var coin: Variant = under[i]
		if is_instance_valid(coin) and not (coin as Node).is_queued_for_deletion():
			out.append(coin as ArcadeToken)
	return out


func _lead_is(coin: ArcadeToken) -> void:
	lead = coin
	if not coin.picked_up.is_connected(_taken):
		coin.picked_up.connect(_taken)
		coin.dropped.connect(_dropped)
	if coin.is_picked_up():
		_by = coin.get_picked_up_by()


func _taken(_what: Variant = null) -> void:
	if is_instance_valid(lead):
		_by = lead.get_picked_up_by()
		# Stood in a zone (a return cup): a stack does not hang under a seated coin.
		if _by is XRToolsSnapZone:
			_loose(Vector3.ZERO, Vector3.ZERO)


## The held coin has left the hand: let go (the stack is loose coins), or spent in a slot (the next one is the hand's). Which
## is known a moment later: a slot drops a coin and THEN frees it.
func _dropped(_what: Variant = null) -> void:
	_settle.call_deferred()


func _settle() -> void:
	if not is_inside_tree():
		return
	if is_instance_valid(lead) and not lead.is_queued_for_deletion():
		if lead.is_picked_up():
			return
		# Deleted (the menu's trash: Vanish shrinks it away): a stack is one thing to delete, so the rest go with it.
		if lead.has_meta(Vanish.META):
			for coin in riding():
				Vanish.free_node(coin)
			under.clear()
			queue_free()
			return
		_loose(lead.linear_velocity, lead.angular_velocity)
		return
	_next()


## The top coin is gone (into a slot, deleted): the one under it is the top, in the hand that had it.
func _next() -> void:
	under = riding()
	if under.is_empty():
		queue_free()
		return
	var coin: ArcadeToken = under.pop_front()
	_free_coin(coin)
	_lead_is(coin)
	var by := _by
	if is_instance_valid(by) and not (by is XRToolsSnapZone):
		# (taken as the hand takes anything, so the hold is the hand's own: a headset's pickup, the desktop's hand)
		if by.has_method("_pick_up_object"):
			by.call("_pick_up_object", coin)
		elif by.has_method("owner_pickup"):
			by.call("owner_pickup").call("grab_spawned", coin)
		else:
			coin.pick_up(by)
	if not coin.is_picked_up():
		_loose(Vector3.ZERO, Vector3.ZERO)
	elif under.is_empty():
		queue_free()


## Every coin under the top one is a loose coin of the room's, where it rides, going as the top one goes.
func _loose(v: Vector3, w: Vector3) -> void:
	for coin in riding():
		_free_coin(coin)
		coin.linear_velocity = v
		coin.angular_velocity = w
		coin.sleeping = false
	under.clear()
	queue_free()


## A coin riding under the top one: frozen, meeting nothing and met by nothing (a hand cannot take one out of the middle), still
## a coin to a slot (ArcadeToken.GROUP: a slot takes what crosses its mouth).
func _carry(coin: ArcadeToken) -> void:
	coin.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	coin.freeze = true
	coin.collision_layer = 0
	coin.collision_mask = 0


func _free_coin(coin: ArcadeToken) -> void:
	coin.freeze = false
	coin.collision_layer = coin.original_collision_layer
	coin.collision_mask = coin.original_collision_mask
	coin.reset_physics_interpolation()


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(lead) or lead.is_queued_for_deletion():
		# (freed with no drop: deleted in the hand)
		_next()
		return
	_place()


## Each coin under the top one, a coin's thickness further down its axis.
func _place() -> void:
	if not is_instance_valid(lead) or not lead.is_inside_tree():
		return
	var step := ArcadeCoins.thickness(lead.coin_kind)
	var at := lead.global_transform
	var i := 0
	for coin in riding():
		if not coin.is_inside_tree():
			continue
		i += 1
		coin.global_transform = Transform3D(at.basis, at.origin - at.basis.y.normalized() * (step * i))
