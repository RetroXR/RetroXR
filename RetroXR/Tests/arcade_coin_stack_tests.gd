## A stack of coins in a hand (ArcadeCoinStack; the spawn menu's "5" and "10" on a coin's tile): made, carried, let go, fed
## into a slot coin after coin, dropped into a pail; and the tile's buttons and the controller's spawn.
##   python Tools/run_tests.py --only arcade_coin_stack_tests
extends "res://Tests/arcade_coin_bucket_tests.gd"

const QUARTER := "us_quarter:bicentennial"


func _ready() -> void:
	suite_tag = "coin-stack"
	show_pass_detail = true
	get_tree().create_timer(300).timeout.connect(func() -> void: get_tree().quit(1))
	var table := StaticBody3D.new()
	var top := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(6, 0.1, 6)
	top.shape = slab
	table.add_child(top)
	table.position = Vector3(0, TABLE_TOP - 0.05, 0)
	add_child(table)
	hand = Hand.new()
	add_child(hand)
	persistence = ScenePersistence.new()
	await _stack()
	_clear_stacks()
	await _fed()
	_clear_stacks()
	await _into_pail()
	_clear_stacks()
	await _tiles()
	await _spawned()
	_finish()


func _coins() -> Array:
	return get_tree().get_nodes_in_group(ArcadeToken.GROUP).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())


func _stacks() -> Array:
	return get_children().filter(func(n: Node) -> bool: return n is ArcadeCoinStack and not n.is_queued_for_deletion())


func _clear_stacks() -> void:
	hand.drop_object()
	for n in _coins():
		n.queue_free()
	_clear()


## `n` of a coin stacked in the hand, the hand at `at`.
func _held_stack(n: int, at: Vector3, key := QUARTER) -> ArcadeCoinStack:
	hand.global_position = at
	var top := ArcadeToken.make(Transform3D(Basis.IDENTITY, at), self, key)
	var stack := ArcadeCoinStack.attach(top, n)
	hand._pick_up_object(top)
	return stack


func _stack() -> void:
	var stack := _held_stack(5, Vector3(0, 1.2, 0))
	await _frames(4)
	var coins := _coins()
	var same := coins.all(func(c: ArcadeToken) -> bool: return c.coin_key() == QUARTER)
	_ok(coins.size() == 5 and same and stack.count() == 5, "a stack of five: five coins of the one asked for", "%d coins, %d in it" % [coins.size(), stack.count()])
	var riding := stack.under.all(func(c: ArcadeToken) -> bool: return c.freeze and c.collision_layer == 0 and c.collision_mask == 0)
	_ok(riding and stack.lead.is_picked_up() and stack.under.size() == 4, "the hand holds the top one, the rest ride under it and meet nothing")
	# Carried and turned: each a coin's thickness further down the top one's axis.
	hand.global_transform = Transform3D(Basis(Vector3(1, 0, 0), 0.9) * Basis(Vector3(0, 0, 1), 0.4), Vector3(0.4, 1.3, 0.2))
	await _frames(30)
	var step := ArcadeCoins.thickness(ArcadeCoins.US_QUARTER)
	var off := 0.0
	var at := stack.lead.global_transform
	for i in stack.under.size():
		var want := at.origin - at.basis.y.normalized() * (step * (i + 1))
		off = maxf(off, stack.under[i].global_position.distance_to(want))
		off = maxf(off, 1.0 - stack.under[i].global_basis.y.normalized().dot(at.basis.y.normalized()))
	_ok(off < 0.0005 and at.origin.distance_to(hand.global_position) < 0.05, "carried and turned, it is a stack: each a thickness under the last, on the top one's axis",
		"%.2f mm off" % (off * 1000.0))
	# Let go: five loose coins, going as the hand was.
	hand.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, TABLE_TOP + 0.08, 0))
	await _frames(10)
	hand.drop_object(Vector3(0.3, 0, 0), Vector3.ZERO)
	await _frames(2)
	coins = _coins()
	var loose := coins.filter(func(c: ArcadeToken) -> bool:
		return not c.freeze and c.collision_layer == c.original_collision_layer and c.collision_mask == c.original_collision_mask and c.linear_velocity.x > 0.1)
	_ok(coins.size() == 5 and loose.size() == 5 and _stacks().is_empty(), "let go, it is five loose coins going as the hand went, and no stack",
		"%d of %d loose, %d stacks" % [loose.size(), coins.size(), _stacks().size()])
	await _frames(240)
	var landed := _coins().filter(func(c: ArcadeToken) -> bool: return c.global_position.y > TABLE_TOP - 0.002 and c.global_position.y < TABLE_TOP + 0.03)
	_eq(landed.size(), 5, "and all five come to lie on the table")


## Fed into a slot: the held coin spent (ArcadeCoinSlot.spend: dropped, then freed) leaves the next one in the same hand.
func _fed() -> void:
	var stack := _held_stack(10, Vector3(0, 1.2, 0))
	await _frames(4)
	var ok := true
	var said := ""
	for left in [9, 8, 7, 6, 5, 4, 3, 2, 1]:
		ArcadeCoinSlot.spend(hand.held)
		await _frames(3)
		var coins := _coins()
		var top := hand.held as ArcadeToken
		if coins.size() != left or not is_instance_valid(top) or not top.is_picked_up() or top.get_picked_up_by() != hand \
				or top.global_position.distance_to(hand.global_position) > 0.05:
			ok = false
			said = "with %d left: %d coins, the hand holds %s (held %s, %.0f mm from the hand)" % [left, coins.size(), top,
				is_instance_valid(top) and top.is_picked_up(), top.global_position.distance_to(hand.global_position) * 1000.0 if is_instance_valid(top) else -1.0]
			break
	_ok(ok, "ten fed into a slot one after another: each time the next is in the same hand", said)
	_ok(_stacks().is_empty() or (_stacks()[0] as ArcadeCoinStack).count() == 1, "down to the last coin it is a coin, not a stack")
	ArcadeCoinSlot.spend(hand.held)
	await _frames(3)
	_ok(_coins().is_empty() and _stacks().is_empty(), "the last one spent: no coin and no stack left", "%d coins, %d stacks" % [_coins().size(), _stacks().size()])
	# One of the others taken by a slot (a slot takes any coin that crosses its mouth): the stack closes up.
	stack = _held_stack(5, Vector3(0, 1.2, 0))
	await _frames(4)
	ArcadeCoinSlot.spend(stack.under[1])
	await _frames(4)
	var gap := 0.0
	var live := stack.riding()
	for i in live.size():
		gap = maxf(gap, (live[i] as ArcadeToken).global_position.distance_to(
			stack.lead.global_position - stack.lead.global_basis.y.normalized() * ArcadeCoins.thickness(ArcadeCoins.US_QUARTER) * (i + 1)))
	_ok(stack.count() == 4 and _coins().size() == 4 and gap < 0.0005, "one taken from under the top: four left, closed up", "%d, %.2f mm" % [stack.count(), gap * 1000.0])
	# Deleted in the hand (the menu's trash, Vanish): a stack is one thing to delete.
	(hand.held as XRToolsPickable).drop_and_free()
	await _frames(90)
	_ok(_coins().is_empty() and _stacks().is_empty(), "the held one deleted: the whole stack goes with it",
		"%d coins, %d stacks" % [_coins().size(), _stacks().size()])


## Held in a pail the stack is not the pail's (its coins are held still); let go in it, they are, all five.
func _into_pail() -> void:
	var pail := _make(ArcadeCoinBucket.PAIL, ArcadeCoinBucket.EMPTY, Vector3(0, TABLE_TOP + 0.001, 0))
	await _frames(30)
	_held_stack(5, Vector3(0, TABLE_TOP + 0.09, 0))
	await _frames(60)
	_eq(pail.coin_count(), 0, "a stack held down in a pail is the hand's, not the pail's")
	hand.drop_object()
	await _frames(200)
	_eq(pail.coin_count(), 5, "let go in it, all five are the pail's")
	pail.queue_free()
	await _frames(3)


## The coin rows' "5" and "10": on every coin's row and no other, each its own press (never the row's), asking for the row's
## coin in the design the row shows.
func _tiles() -> void:
	var holder := Control.new()
	add_child(holder)
	var view := SpawnMenuSpawnView.new()
	holder.add_child(view)
	var page := VBoxContainer.new()
	page.size = Vector2(900, 2000)
	holder.add_child(page)
	var single: Array = []
	var stacks: Array = []
	view.spawn_requested.connect(func(t: String) -> void: single.append(t))
	view.spawn_stack_requested.connect(func(t: String, n: int) -> void: stacks.append([t, n]))
	await view._populate_systems_detail("arcade", page)
	await _frames(3)
	var with := 0
	var others := 0
	var quarter: Button = null
	for b: Button in page.find_children("*", "Button", true, false):
		if not b.has_meta(SpawnMenuSpawnView.META_SPAWN_TOKEN):
			continue
		var token := str(b.get_meta(SpawnMenuSpawnView.META_SPAWN_TOKEN))
		var has := b.has_node("Stack5") and b.has_node("Stack10")
		if SpawnCatalog.plain_token(token) in ["arcade_token", "coin_us_quarter", "coin_jp_100yen"]:
			with += 1 if has else 0
			if SpawnCatalog.plain_token(token) == "coin_us_quarter":
				quarter = b
		elif b.has_node("Stack5") or b.has_node("Stack10"):
			others += 1
	_ok(with == 3 and others == 0, "the token's, the quarter's and the 100 yen coin's rows carry a 5 and a 10, and no other row does",
		"%d coin rows with them, %d others" % [with, others])
	if quarter == null:
		_ok(false, "the quarter's row is on the arcade card")
		holder.queue_free()
		return
	var ten := quarter.get_node("Stack10") as Button
	ten.button_down.emit()
	ten.pressed.emit()
	ten.button_up.emit()
	var five := quarter.get_node("Stack5") as Button
	five.pressed.emit()
	var shown := SpawnCatalog.spawn_token("arcade", _row_of("coin_us_quarter"),
		view._row_default(view._default_key("arcade", "coin_us_quarter"), _row_of("coin_us_quarter").get("variants", [])))
	_ok(stacks.size() == 2 and stacks[0] == [shown, 10] and stacks[1] == [shown, 5] and single.is_empty(),
		"the quarter's 10 and 5 ask for a stack of the design its row shows, and the row itself is not pressed", "%s, %s (want %s)" % [stacks, single, shown])
	_ok(ten.mouse_filter == Control.MOUSE_FILTER_STOP and ten.get_parent() == quarter and ten.text == "10" and five.text == "5",
		"they are buttons of their own in the row, labeled 5 and 10")
	# Where a pointer can reach them: inside the row, side by side, big enough to point at; and again as a tile.
	var inside := func() -> bool:
		var box := Rect2(Vector2.ZERO, quarter.size)
		return box.encloses(five.get_rect()) and box.encloses(ten.get_rect()) and not five.get_rect().intersects(ten.get_rect()) \
			and five.size.x >= 40.0 and five.size.y >= 30.0 and ten.size.x >= 40.0 and ten.size.y >= 30.0
	var as_row: bool = inside.call()
	var row_said := "row %s: 5 at %s, 10 at %s" % [quarter.size, five.get_rect(), ten.get_rect()]
	if not quarter.has_node("TileName"):
		view._as_spawn_tile(quarter)
	quarter.size = SpawnMenuSpawnView.SPAWN_TILE
	await _frames(2)
	var name_top := SpawnMenuSpawnView.SPAWN_TILE.y - SpawnMenuSpawnView.SPAWN_TILE_NAME
	_ok(as_row and inside.call() and five.get_rect().end.y <= name_top and ten.get_rect().end.y <= name_top
		and five.get_index() > quarter.get_node("TileName").get_index() and five.position.x < ten.position.x,
		"as a row and as a tile they lie inside it, apart, over the picture's bottom corners and clear of the name",
		"%s; tile %s: 5 at %s, 10 at %s" % [row_said, quarter.size, five.get_rect(), ten.get_rect()])
	holder.queue_free()
	await _frames(2)


func _row_of(spawn: String) -> Dictionary:
	for item: Dictionary in SpawnCatalog.items_for("arcade"):
		if str(item.get("spawn", "")) == spawn:
			return item
	return {}


class FakeGrabber extends Node3D:
	var given: XRToolsPickable = null
	func grab_spawned(obj: Node, _spawned_at: Vector3 = Vector3.INF) -> void:
		given = obj as XRToolsPickable
		given.pick_up(get_parent())
	func is_holding() -> bool:
		return is_instance_valid(given) and given.is_picked_up()


class FakeHand extends Node3D:
	var picked_up_ranged := false
	var grabber := FakeGrabber.new()
	func owner_pickup() -> Node:
		return grabber
	func drop_object(v := Vector3.ZERO, w := Vector3.ZERO) -> void:
		if is_instance_valid(grabber.given):
			grabber.given.let_go(self, v, w)
		grabber.given = null


## The real controller and its menu (as power_tests builds them): "10" on the quarter makes ten quarters of the design asked
## for, the top one in the hand that asked; a full hand makes none.
func _spawned() -> void:
	for n in _coins():
		n.queue_free()
	await _frames(3)
	var desk := FakeHand.new()
	desk.add_to_group("desktop_hand")
	add_child(desk)
	desk.add_child(desk.grabber)
	desk.position = Vector3(0.2, 1.0, -0.4)
	var scene_before := str(SceneManager.current_scene_id)
	SceneManager.current_scene_id = "test"
	var ctl := Node3D.new()
	ctl.position = Vector3(0, 1.2, 0)
	ctl.name = "SpawnMenuController"
	ctl.set_script(load("res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"))
	var menu_viewport := (load("res://addons/godot-xr-tools/objects/viewport_2d_in_3d.tscn") as PackedScene).instantiate() as XRToolsViewport2DIn3D
	menu_viewport.name = "SpawnMenuViewport"
	menu_viewport.scene = load("res://Scenes/UI/spawn_menu.tscn")
	ctl.add_child(menu_viewport)
	add_child(ctl)
	await _frames(4)
	var asked := SpawnCatalog.spawn_token("arcade", _row_of("coin_us_quarter"), "bicentennial")
	await ctl.call("_on_spawn_stack_requested", asked, 10)
	await _frames(4)
	var coins := _coins()
	var same := coins.all(func(c: ArcadeToken) -> bool: return c.coin_key() == QUARTER)
	var top := desk.grabber.given as ArcadeToken
	var stack := ArcadeCoinStack.of(top) if is_instance_valid(top) else null
	_ok(coins.size() == 10 and same and is_instance_valid(top) and top.is_picked_up() and stack != null and stack.count() == 10,
		"the menu's 10 on the quarter: ten bicentennial quarters, the top one in the hand that asked", "%d coins (the one asked for: %s), held %s, stack of %d" % [coins.size(), same,
		is_instance_valid(top) and top.is_picked_up(), stack.count() if stack != null else -1])
	# The hand full: a second press makes nothing (as any spawn into a full hand).
	await ctl.call("_on_spawn_stack_requested", asked, 5)
	await _frames(4)
	_eq(_coins().size(), 10, "pressed again with the hand full: no more coins")
	# And an ordinary press after a stack is one coin.
	desk.drop_object()
	await _frames(4)
	for n in _coins():
		n.queue_free()
	await _frames(3)
	await ctl.call("_on_spawn_requested", asked)
	await _frames(4)
	_ok(_coins().size() == 1 and get_tree().get_nodes_in_group(ArcadeToken.GROUP).size() >= 1 and ArcadeCoinStack.of(desk.grabber.given) == null,
		"the row itself, pressed after a stack, is one coin", "%d coins" % _coins().size())
	SceneManager.current_scene_id = scene_before
	desk.drop_object()
	ctl.queue_free()
	desk.queue_free()
	for n in _coins():
		n.queue_free()
	await _frames(3)
