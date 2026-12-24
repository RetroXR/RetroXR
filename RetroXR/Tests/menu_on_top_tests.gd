extends "res://Tests/test_suite.gd"

## An open menu is never covered by the room (MenuOnTop): when it goes on top and when
## it does not, that everything it touched is put back, and that the laser and the
## desktop crosshair meet it through what covers it. How it LOOKS is
## DevTools/room/menu_on_top_probe (windowed): headless draws nothing.

const PANEL := preload("res://addons/godot-xr-tools/objects/viewport_2d_in_3d.tscn")
const POINTER := preload("res://addons/godot-xr-tools/functions/function_pointer.tscn")
const PICKUP := preload("res://addons/godot-xr-tools/functions/function_pickup.tscn")
const EYE := Vector3(0.0, 1.6, 0.0)

var _origin: XROrigin3D
var _camera: Camera3D
var _controller: XRController3D
var _pointer: XRToolsFunctionPointer
var _panel: XRToolsViewport2DIn3D
## The page as it was built, before any case put it over the room.
var _screen_was: Array = []


func _ready() -> void:
	suite_tag = "menuontop"
	var pref: bool = AppPrefs.menus_on_top
	AppPrefs.menus_on_top = true
	await _build()
	await _keep_cases()
	await _engage_cases()
	await _dress_cases()
	await _pointer_cases()
	await _two_menu_cases()
	await _option_cases()
	AppPrefs.menus_on_top = pref
	_finish()


func _build() -> void:
	_origin = XROrigin3D.new()
	add_child(_origin)
	_camera = Camera3D.new()
	_camera.position = EYE
	_origin.add_child(_camera)
	_camera.make_current()
	_controller = XRController3D.new()
	_controller.tracker = &"right_hand"
	_origin.add_child(_controller)
	_pointer = POINTER.instantiate() as XRToolsFunctionPointer
	_pointer.name = "FunctionPointer"
	_pointer.laser_material = StandardMaterial3D.new()
	_pointer.laser_hit_material = StandardMaterial3D.new()
	_controller.add_child(_pointer)
	_controller.position = EYE
	_panel = PANEL.instantiate() as XRToolsViewport2DIn3D
	_panel.update_mode = XRToolsViewport2DIn3D.UpdateMode.UPDATE_ONCE
	_panel.screen_size = Vector2(1.1, 0.9)
	_panel.transparent = XRToolsViewport2DIn3D.TransparancyMode.TRANSPARENT
	_panel.position = EYE + Vector3(0.0, 0.0, -0.9)
	_panel.visible = false
	add_child(_panel)
	await _ticks(3)
	_screen_was = _screen_state()


func _box(at: Vector3, size := Vector3(0.3, 0.3, 0.1), layer := 1) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	add_child(body)
	return body


func _ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
	await get_tree().process_frame


## Shown with `body` where it is, and asked in the same breath: the first frame counts.
func _opens_on_top(body: Node) -> bool:
	await _ticks(2)
	_panel.visible = true
	MenuOnTop.watch(_panel)
	var on := MenuOnTop.is_engaged()
	_panel.visible = false
	await _ticks(20)
	if body != null:
		body.free()
	return on


func _engage_cases() -> void:
	_ok(not await _opens_on_top(null), "engage/nothing in the way: left alone")
	for layer: Array in [[1, "a wall"], [4, "a pickable"], [1 << 20, "a pointer body"]]:
		_ok(await _opens_on_top(_box(EYE + Vector3(0, 0, -0.5), Vector3(0.3, 0.3, 0.1), layer[0])),
			"engage/%s between the eye and the menu, on the first frame" % layer[1])
	_ok(await _opens_on_top(_box(EYE + Vector3(0.24, 0.2, -0.5), Vector3(0.05, 0.05, 0.05))),
		"engage/a small thing over one corner")
	_ok(not await _opens_on_top(_box(EYE + Vector3(0, 0, -1.0))), "engage/not for what is behind the menu")
	_ok(not await _opens_on_top(_box(EYE + Vector3(0, 0, -0.95))), "engage/not for a wall the menu lies against")
	_ok(not await _opens_on_top(_box(EYE + Vector3(0.7, 0, -0.5))), "engage/not for what is beside it")
	var hidden := _box(EYE + Vector3(0, 0, -0.5))
	hidden.visible = false
	_ok(not await _opens_on_top(hidden), "engage/not for a hidden thing")
	var seat := _box(EYE + Vector3(0, 0, -0.5))
	MenuOnTop.ignored = func() -> Node: return seat
	_ok(not await _opens_on_top(seat), "engage/not for the seat sat on")
	MenuOnTop.ignored = Callable()

	# In a hand, and let go again.
	var pickup := PICKUP.instantiate() as XRToolsFunctionPickup
	_controller.add_child(pickup)
	var thing := XRToolsPickable.new()
	thing.freeze = true
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(0.2, 0.2, 0.05)
	thing.add_child(shape)
	thing.collision_layer = 4
	thing.picked_up_layer = 4   # so only "held" can be what leaves it out
	thing.position = EYE + Vector3(0, 0, -0.5)
	add_child(thing)
	await _ticks(2)
	_ok(MenuOnTop.cover_of(_panel, _camera) == thing, "engage/a loose thing counts")
	thing.pick_up(pickup)
	await _ticks(1)
	thing.global_position = EYE + Vector3(0, 0, -0.5)
	_ok(thing.is_picked_up() and MenuOnTop.cover_of(_panel, _camera) == null, "engage/not for what a hand holds")
	thing.free()
	pickup.free()

	# Something carried in later, and away again.
	_panel.visible = true
	MenuOnTop.watch(_panel)
	var box := _box(EYE + Vector3(0, 0, -0.5))
	await _ticks(12)
	_ok(MenuOnTop.is_engaged(), "engage/something put in front later")
	box.position.x = 3.0
	await _ticks(10)
	_ok(MenuOnTop.is_engaged(), "engage/kept a moment after the way clears")
	await _ticks(40)
	_ok(not MenuOnTop.is_engaged(), "engage/then let go")
	box.position.x = 0.0
	await _ticks(12)
	_panel.visible = false
	await _ticks(12)
	_ok(not MenuOnTop.is_engaged(), "engage/over when the menu closes, though the thing is still there")
	box.free()


func _screen_material() -> StandardMaterial3D:
	return (_panel.get_node("Screen") as MeshInstance3D).get_surface_override_material(0) as StandardMaterial3D


func _screen_state() -> Array:
	var screen := _screen_material()
	return [screen.use_z_clip_scale, screen.z_clip_scale, screen.depth_draw_mode]


## The copies that hold the shaders: [in the room, over it] of each kind of material.
func _kept_states(material: BaseMaterial3D) -> Array:
	var out := []
	for holder: Node in MenuOnTop._node.get_children():
		var copy := (holder as MeshInstance3D).material_override as BaseMaterial3D
		if copy.transparency == material.transparency and copy.shading_mode == material.shading_mode:
			out.append([copy.use_z_clip_scale, copy.depth_draw_mode, holder.visible, copy.albedo_texture == null])
	return out


## Going over the room must find its shaders made: Godot frees one with the last material
## that uses it, and each covered opening compiled them all again (36-44 pipelines).
func _keep_cases() -> void:
	MenuOnTop.prepare(_panel)
	await _ticks(2)
	var screen := _screen_material()
	var states := _kept_states(screen)
	_ok([false, screen.depth_draw_mode, false, true] in states, "keep/the page's shader in the room, hidden", str(states))
	_ok([true, BaseMaterial3D.DEPTH_DRAW_ALWAYS, false, true] in states, "keep/and the one over it", str(states))
	_eq(_screen_state(), _screen_was, "keep/the page itself is not touched")
	_ok(_pointer.laser_material.has_meta(MenuOnTop.KEPT) and _pointer.laser_hit_material.has_meta(MenuOnTop.KEPT),
		"keep/the laser's too")
	var had := MenuOnTop._node.get_child_count()
	MenuOnTop.prepare(_panel)
	_eq(MenuOnTop._node.get_child_count(), had, "keep/asked again, nothing is made twice")
	# A kind first met while over the room is held from then on, once.
	var box := _box(EYE + Vector3(0, 0, -0.5))
	var late := MeshInstance3D.new()
	late.mesh = BoxMesh.new()
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
	late.material_override = glass
	_panel.add_child(late)
	for i in 2:
		await _ticks(2)
		_panel.visible = true
		MenuOnTop.watch(_panel)
		_panel.visible = false
		await _ticks(12)
	_eq(_kept_states(glass).size(), 2, "keep/a kind met late is held, in both states, once")
	late.free()
	box.free()


func _dress_cases() -> void:
	var grip := PanelResizeGrip.create(self, Vector3(0.05, 0.05, 0.02))
	_panel.add_child(grip)
	var hand := MeshInstance3D.new()
	var shared := preload("res://Scenes/Objects/hand_poses/held_hand_material.tres")
	hand.mesh = BoxMesh.new()
	hand.material_override = shared
	_controller.add_child(hand)
	var screen := _screen_material()
	var body := _panel.get_node("StaticBody3D") as StaticBody3D
	var before := [body.collision_layer, grip.collision_layer]
	var box := _box(EYE + Vector3(0, 0, -0.5))
	await _ticks(2)
	_panel.visible = true
	MenuOnTop.watch(_panel)
	await _ticks(12)
	_ok(screen.use_z_clip_scale and is_equal_approx(screen.z_clip_scale, MenuOnTop.DEPTH_SCALE)
		and screen.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_ALWAYS, "dress/the page wins the depth test and writes it")
	_ok(not screen.no_depth_test, "dress/and still sorts against its own cards")
	_ok(body.collision_layer & MenuOnTop.LAYER and grip.collision_layer & MenuOnTop.LAYER,
		"dress/its page and its grip are on the menus' layer")
	_ok(_pointer.laser_material.use_z_clip_scale and _pointer.laser_hit_material.use_z_clip_scale,
		"dress/the laser stays in front of it")
	var worn := hand.material_override as BaseMaterial3D
	_ok(worn != shared and worn.use_z_clip_scale and not shared.use_z_clip_scale,
		"dress/an empty hand does too, on a copy: the shared hand material is not touched")

	# A card opened while the menu is on top.
	var card := DropdownPanel.new()
	_panel.add_child(card)
	card.show_for(_panel, Rect2(20, 20, 200, 40), [["One", 1], ["Two", 2]], 1)
	var card_mesh := card.screen().get_node("Screen") as MeshInstance3D
	var card_mat := card_mesh.get_surface_override_material(0) as BaseMaterial3D
	_ok(card_mat.use_z_clip_scale, "dress/a card opened on it is over the room at once")
	_ok(MenuOnTop.is_on_top(card.screen()), "dress/and answers so, for the 3D choices standing on it")
	card.free()

	box.free()
	await _ticks(50)
	_eq(_screen_state(), _screen_was, "dress/the page's material is put back exactly")
	_eq([body.collision_layer, grip.collision_layer], before, "dress/and the layers of its page and grip")
	_ok(hand.material_override == shared, "dress/the hand wears its own material again")
	_ok(not _pointer.laser_material.use_z_clip_scale, "dress/and the laser")
	hand.free()
	grip.free()
	_panel.visible = false
	await _ticks(12)


func _pointer_cases() -> void:
	# What covers it takes a laser itself (a console's pointer box), and is smaller than the menu.
	var box := _box(EYE + Vector3(0, 0, -0.5), Vector3(0.3, 0.3, 0.1), 1 | (1 << 20))
	var aside := _box(EYE + Vector3(1.0, 0, -0.5), Vector3(0.3, 0.3, 0.1), 1 | (1 << 20))
	_panel.visible = true
	MenuOnTop.watch(_panel)
	await _ticks(12)
	var page := _panel.get_node("StaticBody3D")
	_ok(_pointer.last_target == page, "pointer/the laser meets the menu through what covers it",
		str(_pointer.last_target))
	var space := _panel.get_world_3d().direct_space_state
	var target := InteractionResolver.resolve_desktop(space, EYE, EYE + Vector3(0, 0, -5), null)
	_ok(target.is_valid() and target.hit_node == page, "pointer/and so does the crosshair")
	# A thing with a menu of its own, in the box's place.
	var thing := XRToolsPickable.new()
	thing.freeze = true
	thing.collision_layer = 4
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(0.2, 0.2, 0.1)
	thing.add_child(shape)
	thing.position = EYE + Vector3(0, 0, -0.35)
	add_child(thing)
	await _ticks(2)
	_ok(InteractionResolver.options_host(space, EYE, EYE + Vector3(0, 0, -5)) == null,
		"pointer/Tab over the menu is the menu's, not the covered thing's")
	thing.free()
	_controller.look_at_from_position(EYE, aside.position)
	await _ticks(6)
	_ok(_pointer.last_target == aside, "pointer/off the menu the laser is the room's", str(_pointer.last_target))
	_controller.transform = Transform3D(Basis.IDENTITY, EYE)
	aside.free()
	_panel.visible = false
	await _ticks(12)
	_ok(_pointer.last_target == box, "pointer/with the menu shut the laser meets the thing again",
		str(_pointer.last_target))
	box.free()


## Two menus open: something in the way of one says nothing about the other (2026-12-24: an
## object's menu in a wall left the spawn menu's 3D tiles flat for eleven minutes).
func _two_menu_cases() -> void:
	var other := PANEL.instantiate() as XRToolsViewport2DIn3D
	other.update_mode = XRToolsViewport2DIn3D.UpdateMode.UPDATE_ONCE
	other.screen_size = Vector2(0.4, 0.3)
	other.position = EYE + Vector3(2.0, 0.0, -0.9)
	add_child(other)
	var stage := MenuTileStage.new()
	stage._host = _panel
	stage._list = Control.new()
	add_child(stage._list)
	var page := _panel.get_node("StaticBody3D") as StaticBody3D
	var other_page := other.get_node("StaticBody3D") as StaticBody3D
	_panel.visible = true
	MenuOnTop.watch(_panel)
	MenuOnTop.watch(other)
	var box := _box(EYE + Vector3(1.1, 0, -0.5), Vector3(0.1, 0.3, 0.1))
	await _ticks(12)
	_ok(MenuOnTop.is_on_top(other) and not MenuOnTop.is_on_top(_panel), "two/only the covered one goes over the room")
	_eq(_screen_state(), _screen_was, "two/the other is not touched")
	_ok(stage._hidden_reason() != "this menu is drawn over the room", "two/and keeps its 3D tiles", stage._hidden_reason())
	_ok(page.collision_layer & MenuOnTop.LAYER and other_page.collision_layer & MenuOnTop.LAYER,
		"two/a laser may meet either")

	# The covered one straight behind the other: the nearer must not be drawn over by it.
	other.position = EYE + Vector3(0.3, 0.0, -1.6)
	box.position = EYE + Vector3(0.25, 0.0, -1.3)
	await _ticks(40)
	_ok(MenuOnTop.cover_of(_panel, _camera) == null and MenuOnTop.cover_of(other, _camera) == box,
		"two/the thing stands between them")
	_ok(MenuOnTop.is_on_top(other) and MenuOnTop.is_on_top(_panel), "two/the one in front goes over the room with it")
	_ok(_screen_material().use_z_clip_scale, "two/and is drawn so")
	_ok(stage._hidden_reason() == "this menu is drawn over the room", "two/so its 3D tiles go flat", stage._hidden_reason())
	_ok(_pointer.last_target == page, "two/the laser meets the nearer one", str(_pointer.last_target))

	box.position.x = -3.0
	await _ticks(50)
	_ok(not MenuOnTop.is_engaged(), "two/neither holds the other up once the way is clear")
	_eq(_screen_state(), _screen_was, "two/the nearer one is put back")
	_ok(not page.collision_layer & MenuOnTop.LAYER, "two/and off the menus' layer")

	# The covered one closed, the thing still there.
	box.position = EYE + Vector3(0.25, 0.0, -1.3)
	await _ticks(12)
	other.visible = false
	await _ticks(40)
	_ok(not MenuOnTop.is_on_top(_panel) and not MenuOnTop.is_engaged(), "two/over for both when the covered one closes")
	stage._list.free()
	stage.free()
	other.free()
	box.free()
	_panel.visible = false
	await _ticks(12)


func _option_cases() -> void:
	_ok(_app_prefs_default("menus_on_top"), "option/on until the player says otherwise")
	_eq(_app_prefs_round_trip({"menus_on_top": false}).get("menus_on_top"), false,
		"option/switched off survives a save and a load")
	await _row_case()
	var box := _box(EYE + Vector3(0, 0, -0.5), Vector3(0.3, 0.3, 0.1), 1 | (1 << 20))
	await _ticks(2)
	AppPrefs.menus_on_top = false
	_panel.visible = true
	MenuOnTop.watch(_panel)
	await _ticks(12)
	_ok(not MenuOnTop.is_engaged() and _pointer.last_target == box, "option/off: covered as it always was")
	AppPrefs.menus_on_top = true
	await _ticks(12)
	_ok(MenuOnTop.is_engaged(), "option/on takes at once, with the menu open")
	AppPrefs.menus_on_top = false
	await _ticks(12)
	_ok(not MenuOnTop.is_engaged() and not _screen_material().use_z_clip_scale, "option/and so does off")
	box.free()
	_panel.visible = false


## The row is in OPTIONS, and shows what is saved. Not pressed: that writes the player's file.
func _row_case() -> void:
	var was: bool = AppPrefs.menus_on_top
	for on: bool in [true, false]:
		AppPrefs.menus_on_top = on
		var menu := (load("res://Scenes/UI/spawn_menu.tscn") as PackedScene).instantiate()
		add_child(menu)
		await _ticks(5)
		var shown: Variant = null
		for label: Label in menu.find_children("*", "Label", true, false):
			if label.text != "Keep Menus in Front":
				continue
			var row: Node = label.get_parent()
			while row != menu and shown == null:
				for button: Node in row.find_children("*", "", true, false):
					if button is VRToggle:
						shown = (button as VRToggle).button_pressed
						break
				row = row.get_parent()
		_eq(shown, on, "option/its row in OPTIONS shows %s" % ("on" if on else "off"))
		menu.queue_free()
		await _ticks(2)
	AppPrefs.menus_on_top = was
