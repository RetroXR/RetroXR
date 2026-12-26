## What a room lets the player change about itself: RoomOptionCatalog, RoomFinishes, RoomTextures, RoomOptions and the SCENE
## tab's Room Options page. The rooms are stand-ins with the shipped ones' node names; the shipped scenes are read beside
## them. The Chicago High-Rise's own half (set_room_option on the real set) is chicago_room_tests `options/`.
##   godot --headless --path RetroXR res://Tests/room_options_tests.tscn [-- --only=<group>]
extends "res://Tests/test_suite.gd"

const SHELL_SHADER := "res://Shaders/pbr_surface.gdshader"
const OWN_TINT := Color(0.93, 0.89, 0.82)
const SCRATCH := "user://room_options_scratch"

var _only := ""


## A session's peer: `host` says which one.
class StubNM extends Node:
	var host := true
	var active := true
	var root: Node = null
	var sent: Array = []
	func is_host() -> bool: return host
	func is_client() -> bool: return not host
	func is_active() -> bool: return active
	func is_accepted_peer(_id: int) -> bool: return true
	func world_root_node() -> Node: return root
	func report_event(kind: int, args: Dictionary) -> void: sent.append([kind, args])


class Listener extends Node:
	var heard: Array = []
	func _init() -> void: add_to_group(RoomOptions.LISTENERS)
	func set_room_option(id: String, value: Variant, finish: Dictionary) -> void: heard.append([id, value, finish])


func _wanted(what: String) -> bool:
	return _only.is_empty() or what.begins_with(_only)


func _ready() -> void:
	suite_tag = "roomoptions"
	quiet_passes = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
	get_tree().create_timer(90.0).timeout.connect(func() -> void:
		push_error("[roomoptions] TIMEOUT")
		get_tree().quit(1))
	RoomTextures.dir_override = SCRATCH + "/none"
	_rows()
	_shipped_scene()
	await _paint()
	await _look()
	await _bake()
	await _switches()
	await _saves()
	await _net()
	await _page()
	await _cards()
	await _mods()
	_names()
	await _files()
	RoomTextures.dir_override = ""
	RoomTextures.forget()
	_finish()


# --- stand-ins ------------------------------------------------------------------

## A room with every mesh and thing the bedroom's options name, in the materials the real one has: one plaster on all the
## walls, one on the ceiling, one carpet.
func _room(with_look := false) -> Node3D:
	var room := Node3D.new()
	var paints := {}
	for kind: String in RoomFinishes.KINDS:
		var mat := ShaderMaterial.new()
		mat.shader = load(SHELL_SHADER)
		mat.set_shader_parameter("shell", true)
		mat.set_shader_parameter("tint", OWN_TINT)
		mat.set_shader_parameter("tiles_per_metre", 0.8)
		paints[kind] = mat
	for r: Dictionary in RoomOptionCatalog.rows_for("bedroom"):
		for path: String in r.get("meshes", []):
			var mi := MeshInstance3D.new()
			mi.mesh = BoxMesh.new()
			mi.set_surface_override_material(0, paints[r["of"]])
			_put(room, path, mi)
		for path: String in r.get("nodes", []):
			_put(room, path, Node3D.new())
	if with_look:
		var globe := OmniLight3D.new()
		_put(room, "FanGlobeLight", globe)
		_put(room, "FanGlobeLight/FloorBounce", OmniLight3D.new())
		var shell := ShellLighting.new()
		shell.gi_bake = "bedroom"
		_put(room, "Shell", shell)
		var look := RoomLook.new()
		look.shell_lighting_path = NodePath("../Shell")
		_put(room, "RoomLook", look)
	add_child(room)
	return room


func _put(root: Node, path: String, node: Node) -> void:
	var at := root
	var steps := path.split("/")
	for step: String in steps.slice(0, -1):
		if not at.has_node(step):
			var holder := Node3D.new()
			holder.name = step
			at.add_child(holder)
		at = at.get_node(step)
	node.name = steps[-1]
	at.add_child(node)


func _worn(room: Node, path: String) -> ShaderMaterial:
	return (room.get_node(path) as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial


func _param(room: Node, path: String, param: String) -> Variant:
	return _worn(room, path).get_shader_parameter(param)


func _gone(node: Node) -> void:
	node.queue_free()
	await get_tree().process_frame


# --- rows/ ----------------------------------------------------------------------

func _rows() -> void:
	if not _wanted("rows/"):
		return
	_ok(["bedroom", "chicago", "arcade"].all(RoomOptionCatalog.has_options), "rows/the bedroom, the high-rise and the arcade have options")
	for bare: String in ["passthrough", "no_such_room"]:
		_ok(not RoomOptionCatalog.has_options(bare), "rows/%s has none" % bare)
	var bad: Array = []
	for room_id: String in ["bedroom", "chicago", "arcade"]:
		var seen := {}
		for r: Dictionary in RoomOptionCatalog.rows_for(room_id):
			if not RoomOptionCatalog.TYPES.has(r["type"]) or str(r.get("label", "")).is_empty() or str(r.get("group", "")).is_empty():
				bad.append([room_id, r["id"]])
			if not RoomOptionCatalog.allows(r, RoomOptionCatalog.default_of(r)):
				bad.append([room_id, r["id"], "its default is not one of its values"])
			for path: String in r.get("meshes", []):
				if seen.has(path):
					bad.append([path, "in two options"])
				seen[path] = true
	_eq(bad, [], "rows/every option is whole, and no mesh is in two")
	var broken: Array = []
	var labels := {}
	for id: String in RoomFinishes.shipped_ids():
		var r := RoomFinishes.row(id)
		if labels.has(r["label"]):
			broken.append([id, "is called what %s is" % labels[r["label"]]])
		labels[r["label"]] = id
		for key: String in ["texture", "normal", "roughness_tex", "ao", "swatch"]:
			if r.has(key) and not ResourceLoader.exists(r[key]):
				broken.append([id, key, r[key]])
		if RoomFinishes.fit(id, Color.WHITE).is_empty() or RoomFinishes.swatch(id) == null:
			broken.append([id, "nothing to draw"])
		if r.has("texture") and r.has("color") and not r.has("mean"):
			broken.append([id, "dyed with no mean"])
		if (r["for"] as Array).any(func(k: String) -> bool: return not RoomFinishes.KINDS.has(k)):
			broken.append([id, r["for"]])
	_eq(broken, [], "rows/every finish has its files, its picture and a name of its own")
	for kind: String in RoomFinishes.KINDS:
		_ok(RoomFinishes.ids_for(kind).size() >= 8, "rows/there is a choice of finishes for a %s" % kind)
	_ok(RoomFinishes.fit("carpet_lasers", Color.WHITE)["glow"] == true and RoomFinishes.fit("carpet_blue", Color.WHITE)["glow"] == false,
		"rows/an arcade carpet is said to glow, and a plain one not to")
	_ok(not RoomFinishes.ids_for("floor").has("brick_red") and not RoomFinishes.ids_for("wall").has("carpet_blue"),
		"rows/a wall is not offered a carpet, nor a floor a brick wall")
	# Tinted, a surface averages the color asked for: worked out in linear light, as the shader multiplies.
	var mean := RoomFinishes.MEAN_PLASTER
	var want := Color(0.31, 0.39, 0.51)
	var tint := RoomFinishes.tint_to(want, mean).srgb_to_linear()
	var got := Color(tint.r * mean.srgb_to_linear().r, tint.g * mean.srgb_to_linear().g, tint.b * mean.srgb_to_linear().b)
	_ok(got.linear_to_srgb().is_equal_approx(want), "rows/paint comes out the color it says", str(got.linear_to_srgb()))
	_ok(RoomOptionCatalog.same(2, 2.0) and not RoomOptionCatalog.same(2, "2") and not RoomOptionCatalog.same(true, "x"),
		"rows/a value that has been through JSON is the same value, and one of another type is not")


## What the options name is in the shipped bedroom, and can take a finish.
func _shipped_scene() -> void:
	if not _wanted("rows/"):
		return
	var shipped := (load(RoomCatalog.path_of("bedroom")) as PackedScene).instantiate()
	var missing: Array = []
	for r: Dictionary in RoomOptionCatalog.rows_for("bedroom"):
		for path: String in r.get("nodes", []):
			if not shipped.has_node(path):
				missing.append(path)
		for path: String in r.get("meshes", []):
			var mi := shipped.get_node_or_null(path) as MeshInstance3D
			if mi == null or RoomOptions.dress(mi.get_active_material(0), RoomFinishes.fit("brick_red", Color.WHITE),
					Vector2.ONE) == null:
				missing.append(path)
	_eq(missing, [], "rows/the bedroom has every mesh and thing its options name")
	# The way a picture runs along each wall: right along +X seen from inside on the north wall, -X on the south one, and
	# along +Z on the east, -Z on the west.
	var sense_of := {}
	for r: Dictionary in RoomOptionCatalog.rows_for("bedroom"):
		if r["type"] == "surface" and r["of"] == "wall":
			var at := (shipped.get_node(r["meshes"][0]) as Node3D).position
			var inward := Vector3(-signf(at.x), 0, 0) if absf(at.x) > 2.4 else Vector3(0, 0, -signf(at.z))
			var right := Vector3.UP.cross(inward)
			sense_of[r["id"]] = [r["sense"].x, right.x + right.z, r["sense"].y]
	for id: String in sense_of:
		_ok(is_equal_approx(sense_of[id][0], sense_of[id][1]) and sense_of[id][2] == -1.0,
			"rows/a picture on %s is the right way round and up" % id, str(sense_of[id]))
	_eq(sense_of.size(), 4, "rows/the bedroom has four walls")
	shipped.free()


# --- paint/ ---------------------------------------------------------------------

func _paint() -> void:
	if not _wanted("paint/"):
		return
	var room := _room()
	var own := _worn(room, "Room/EastWall")
	var carpet := _worn(room, "Floor/MeshInstance3D")
	_ok(RoomOptions.in_room(room) == null, "paint/a room nobody has changed has no options node")
	var options := RoomOptions.ensure(room, "bedroom")
	_ok(RoomOptions.ensure(room, "bedroom") == options, "paint/and has one once asked for")
	options.pick("wall_window", "paint_slate")
	var north := _worn(room, "Room/NorthWallW")
	_ok(north != own and north == _worn(room, "Room/NorthWallSill"), "paint/one wall, all its pieces, wears a copy")
	_eq(_param(room, "Room/NorthWallW", "tint"), RoomFinishes.fit("paint_slate", RoomFinishes.MEAN_PLASTER)["tint"],
		"paint/in the paint picked")
	_eq(_param(room, "Room/NorthWallW", "tiles_per_metre"), 0.8, "paint/over the room's own plaster")
	_ok(_worn(room, "Room/EastWall") == own and _worn(room, "Room/SouthWallE") == own, "paint/the other walls are left alone")
	_eq(own.get_shader_parameter("tint"), OWN_TINT, "paint/and the room's own material is not written to: it outlives the room")

	options.pick("wall_door", "paper_stripes")
	_eq(_param(room, "Room/WestWallN", "albedo_tex"), load(RoomFinishes.row("paper_stripes")["texture"]),
		"paint/a wallpaper brings its picture")
	_eq(_param(room, "Room/WestWallN", "uv_sense"), RoomOptionCatalog.LEFT, "paint/laid the way that wall runs")
	_eq(_param(room, "Room/WestWallN", "tint"), Color.WHITE, "paint/and is not tinted by the paint under it")
	_ok(is_equal_approx(float(_param(room, "Room/WestWallN", "tiles_per_metre")), 1.0 / 0.6), "paint/at its own size")
	options.pick("floor", "carpet_blue")
	_ok(_worn(room, "Closet/Base") != carpet and _worn(room, "Closet/Base") == _worn(room, "Floor/MeshInstance3D"),
		"paint/the closet's floor goes with the floor")
	_ok(bool(_param(room, "Floor/MeshInstance3D", "ao_enabled")) and not bool(_param(room, "Room/WestWallN", "ao_enabled")),
		"paint/a carpet has its own shading and a wallpaper none")

	options.pick("wall_window", "")
	_ok(_worn(room, "Room/NorthWallW") == own, "paint/put back, a wall wears the room's own material itself")
	_ok(_worn(room, "Room/WestWallN") != own, "paint/and the other wall keeps its paper")
	_eq(options.values().keys(), ["wall_door", "floor"], "paint/only what differs from the room is kept")
	options.pick("wall_door", "carpet_blue")
	_ok(_worn(room, "Room/WestWallN") == own, "paint/a carpet is no wallpaper: the wall has the room's own")
	options.reset()
	_ok(options.values().is_empty() and _worn(room, "Floor/MeshInstance3D") == carpet, "paint/reset puts everything back")

	# A mod's room is likely in Godot's own materials.
	var plain := StandardMaterial3D.new()
	var brick := RoomFinishes.fit("brick_red", Color.WHITE)
	var laid := RoomOptions.dress(plain, brick, Vector2.ONE) as StandardMaterial3D
	_ok(laid != plain and laid.uv1_world_triplanar and laid.albedo_texture == brick["texture"] and laid.normal_enabled,
		"paint/a Godot material takes a finish by world position")
	_ok(is_equal_approx(laid.uv1_scale.x, 1.0 / 0.8128) and plain.albedo_texture == null, "paint/at its size, on a copy")
	var deaf := ShaderMaterial.new()
	deaf.shader = Shader.new()
	deaf.shader.code = "shader_type spatial;\nuniform float glow;\n"
	_ok(RoomOptions.dress(deaf, brick, Vector2.ONE) == null, "paint/a shader with nowhere to put one is left alone")
	await _gone(room)


# --- look/ ----------------------------------------------------------------------

func _look() -> void:
	if not _wanted("look/"):
		return
	var room := _room(true)
	var look := room.get_node("RoomLook") as RoomLook
	var options := RoomOptions.ensure(room, "bedroom")
	var spec: Dictionary = RoomLook.LOOKS["bedroom_blue"]
	var own := _worn(room, "Room/EastWall")
	var above := _worn(room, "Room/Ceiling")
	options.pick("wall_far", "paper_plaid")
	options.pick("window_lights", false)
	look.set_look("bedroom_blue")
	_eq(_param(room, "Room/EastWall", "albedo_tex"), load(RoomFinishes.row("paper_plaid")["texture"]),
		"look/a wallpaper stays up when the look under it changes")
	_eq(_param(room, "Room/NorthWallW", "tint"), spec["paint"]["Room/WestWallN"], "look/a wall with none wears the look")
	options.pick("wall_far", "")
	_eq(_param(room, "Room/EastWall", "tint"), spec["own"]["Room/EastWall"], "look/and what is under the paper is the look's paint")
	options.pick("wall_far", "paint_white")
	options.pick_style("")
	_ok(look.look.is_empty() and _worn(room, "Room/EastWall") == own, "look/another style puts the walls back to its own")
	_eq(options.values(), {"window_lights": false}, "look/and leaves what is in the room as it was")
	options.pick_style("bedroom_blue")
	options.pick("ceiling", "paint_cream")
	options.reset()
	_ok(look.look.is_empty() and options.values().is_empty() and _worn(room, "Room/Ceiling") == above, "look/reset is the room as made")
	await _gone(room)


# --- bake/ ----------------------------------------------------------------------

## On the bake (a headset, a desktop with Shadows off) the walls wear the shell's own materials, lightmaps among them.
func _bake() -> void:
	if not _wanted("bake/"):
		return
	var room := _room(true)
	var shell := room.get_node("Shell") as ShellLighting
	await get_tree().process_frame
	shell._on_baked_walls_changed(true)
	_ok(shell._on_bake, "bake/the walls are on the bake")
	var was := shell._volumes
	var options := RoomOptions.ensure(room, "bedroom")
	options.pick("wall_far", "paint_sage")
	var sage := _worn(room, "Room/EastWall")
	_ok(shell._on_bake and shell._materials.has(sage) and sage.shader.resource_path != SHELL_SHADER,
		"bake/a wall painted there is converted with the rest")
	_ok(is_same(shell._volumes, was), "bake/on the bake the room already has, which is not read again")
	shell._on_baked_walls_changed(false)
	_eq(_worn(room, "Room/EastWall").shader.resource_path, SHELL_SHADER, "bake/and is itself again off it")
	await _gone(room)

	# The real walls, whose lightmaps are matched mesh by mesh: repainting on the same bake lost every one of them.
	var shipped := (load(RoomCatalog.path_of("bedroom")) as PackedScene).instantiate()
	var real := Node3D.new()
	for path: String in ["Room", "Floor", "Closet"]:
		var part := shipped.get_node(path)
		part.owner = null
		shipped.remove_child(part)
		real.add_child(part)
	shipped.free()
	var real_shell := ShellLighting.new()
	real_shell.gi_bake = "bedroom"
	_put(real, "Shell", real_shell)
	add_child(real)
	await get_tree().process_frame
	real_shell._on_baked_walls_changed(true)
	var mapped := real_shell._mapped_meshes.size()
	_ok(mapped > 5, "bake/the bedroom's walls have lightmaps", str(mapped))
	var maps := real_shell._maps
	RoomOptions.ensure(real, "bedroom").pick("wall_far", "paper_diamonds")
	_eq(real_shell._mapped_meshes.size(), mapped, "bake/and all still have them once one is papered")
	_ok(is_same(real_shell._maps, maps), "bake/the same two pictures, not read again")
	_eq(_param(real, "Room/EastWall", "albedo_tex"), load(RoomFinishes.row("paper_diamonds")["texture"]),
		"bake/the paper is on the lightmapped wall")
	real_shell._on_baked_walls_changed(false)
	await _gone(real)


# --- switch/ --------------------------------------------------------------------

func _switches() -> void:
	if not _wanted("switch/"):
		return
	var room := _room()
	var ear := Listener.new()
	room.add_child(ear)
	var outside := Listener.new()
	add_child(outside)
	var lights := room.get_node("WindowLights") as Node3D
	var lever := room.get_node("Furniture/TimeLever") as Node3D
	lever.process_mode = Node.PROCESS_MODE_ALWAYS
	var options := RoomOptions.ensure(room, "bedroom")
	options.pick("window_lights", false)
	options.pick("time_lever", false)
	_ok(not lights.visible and lights.process_mode == Node.PROCESS_MODE_DISABLED,
		"switch/a thing switched off is out of sight and out of reach")
	options.pick("window_lights", true)
	options.pick("time_lever", true)
	_ok(lights.visible and lights.process_mode == Node.PROCESS_MODE_INHERIT, "switch/and back")
	_eq(lever.process_mode, Node.PROCESS_MODE_ALWAYS, "switch/the way the room had it")
	_ok(options.values().is_empty(), "switch/which is nothing to keep")
	_eq(ear.heard.slice(0, 2), [["window_lights", false, {}], ["time_lever", false, {}]], "switch/the room's own scripts are told")
	_eq(outside.heard, [], "switch/and nothing outside the room")
	ear.heard.clear()
	options.pick("sun_dust", false)
	var late := Listener.new()
	ear.add_child(late)
	RoomOptions.tell(late)
	_eq(late.heard.size(), RoomOptionCatalog.rows_for("bedroom").size(), "switch/one that comes late can ask for all of it")
	_ok(late.heard.has(["sun_dust", false, {}]), "switch/as it is now")
	outside.queue_free()
	await _gone(room)


# --- save/ ----------------------------------------------------------------------

func _saves() -> void:
	if not _wanted("save/"):
		return
	var sp := ScenePersistence.new("bedroom")
	var room := _room(true)
	await get_tree().process_frame
	_ok(not sp._snapshot(room).has("room_options"), "save/a room as made writes nothing")
	var options := RoomOptions.ensure(room, "bedroom")
	_ok(not sp._snapshot(room).has("room_options"), "save/nor does one whose page was only opened")
	options.pick("wall_closet", "wood_panel")
	options.pick("sun_dust", false)
	var snap: Dictionary = JSON.parse_string(JSON.stringify(sp._snapshot(room)))
	_eq(snap.get("room_options"), {"wall_closet": "wood_panel", "sun_dust": false}, "save/a slot has what was changed")
	_ok(await sp.load_slot_async(room, "clean"), "save/Clean Room loads")
	_ok(options.values().is_empty() and (room.get_node("SunDust") as Node3D).visible, "save/and is the room as made")
	sp._restore_options(room, snap["room_options"])
	_ok(_param(room, "Room/SouthWallE", "albedo_tex") != null and not (room.get_node("SunDust") as Node3D).visible,
		"save/a slot brings it back")

	# A mod that is off: its wallpaper cannot be shown, and must not be lost by saving the room without it.
	sp._restore_options(room, {"wall_far": "some.mod:roses", "some.mod:lamp": 3.0, "ceiling": "paint_rose"})
	_ok(_worn(room, "Room/EastWall") == _worn(room, "Room/NorthWallW"), "save/a finish that is not here leaves the room's own wall")
	_eq(options.missing("wall_far"), "some.mod:roses", "save/and is known to be missing")
	_eq(sp._snapshot(room).get("room_options"), {"wall_far": "some.mod:roses", "some.mod:lamp": 3.0, "ceiling": "paint_rose"},
		"save/and all of it is saved again as it came")
	for junk: Variant in [7, "x", [1], {"wall_far": {"a": 1}, 4: "paint_rose", "": "paint_rose", "ceiling": INF, "x".repeat(300): 1}]:
		sp._restore_options(room, junk)
		_ok(options.values().is_empty(), "save/junk is nothing (%s)" % str(junk).left(24), str(options.values()))
	var many := {}
	for i in RoomOptions.MAX_VALUES + 50:
		many["m:%d" % i] = 1
	sp._restore_options(room, many)
	_eq(options.values().size(), RoomOptions.MAX_VALUES, "save/a slot cannot carry more than any room has")
	await _gone(room)
	var fresh := _room()
	sp._restore_options(fresh, {})
	_ok(RoomOptions.in_room(fresh) == null, "save/a slot with none adds nothing to the room")
	await _gone(fresh)


# --- net/ -----------------------------------------------------------------------

func _net() -> void:
	if not _wanted("net/"):
		return
	var host_room := _room(true)
	var guest_room := _room(true)
	await get_tree().process_frame
	var real := get_node("/root/NetworkManager")
	real.name = "NetworkManagerAside"
	var nm := StubNM.new()
	nm.name = "NetworkManager"
	get_tree().root.add_child(nm)
	nm.root = guest_room
	var sync := NetObjectSync.new()
	nm.add_child(sync)
	sync.set_process(false)

	var host := RoomOptions.ensure(host_room, "bedroom")
	var guest := RoomOptions.ensure(guest_room, "bedroom")
	host.pick_style("bedroom_blue")
	host.pick("wall_far", "brick_white")
	_eq(nm.sent.size(), 2, "net/each of the host's picks is sent")
	var event: Array = nm.sent.back()
	_eq(event, [NetEvents.Event.EV_ROOM_OPTIONS, {"room": "bedroom", "look": "bedroom_blue", "values": {"wall_far": "brick_white"}}],
		"net/the whole room as it now is")
	sync._dispatch_event(event[0], event[1])
	_eq([guest.style(), guest.values()], ["bedroom_blue", {"wall_far": "brick_white"}], "net/another player's room follows")
	_eq(nm.sent.size(), 2, "net/without sending it on")
	sync._dispatch_event(event[0], {"room": "chicago", "look": 4, "values": {"wall_far": "brick_red"}})
	_eq(guest.values(), {"wall_far": "brick_white"}, "net/one for another room is not this one's")

	sync._event_req(NetEvents.Event.EV_ROOM_OPTIONS, {"room": "bedroom", "look": "", "values": {}})
	_eq(guest.values(), {"wall_far": "brick_white"}, "net/a guest who asks to change the room is refused")
	nm.host = false
	guest.pick("wall_far", "")
	_eq([guest.values(), nm.sent.size()], [{"wall_far": "brick_white"}, 2], "net/and so is a guest's own pick")
	_ok(not RoomOptions.may_change(get_tree()), "net/the room is the host's")

	# A guest's page: everything can be read and nothing pressed.
	var page := RoomOptionsPage.create()
	page.root_override = guest_room
	page.room_override = "bedroom"
	add_child(page)
	_ok(page.refresh(), "net/a guest has the page")
	var drop := page.control_of("wall_far") as VRDropdown
	_ok(drop.get_selected_id() == "brick_white" and drop.is_id_disabled("paint_white")
		and (page.control_of("sun_dust") as VRToggle).disabled and page.reset_button().disabled, "net/with nothing on it to press")
	nm.host = true
	page.refresh()
	_ok(not (page.control_of("wall_far") as VRDropdown).is_id_disabled("paint_white"), "net/which can be, once the room is their own")
	page.queue_free()

	# Someone who joins later, whose own room had been changed.
	guest.apply({"ceiling": "paint_plum"})
	var told := sync._capture_room_state(host_room)
	sync._apply_room_state(guest_room, told)
	_eq([guest.style(), guest.values()], ["bedroom_blue", {"wall_far": "brick_white"}], "net/a late joiner stands in the host's room")
	host.reset()
	sync._apply_room_state(guest_room, sync._capture_room_state(host_room))
	_ok(guest.values().is_empty() and guest.style().is_empty(), "net/also when the host has changed nothing")
	get_tree().root.remove_child(nm)
	nm.queue_free()
	real.name = "NetworkManager"
	host_room.queue_free()
	await _gone(guest_room)


# --- page/ ----------------------------------------------------------------------

## The room cards settle at every size of the menu. Their height came from their own width, which the scroll bar takes
## some of, and the bar comes and goes with their height: at some sizes the two went round for ever inside one frame and
## Godot aborted with its message queue full (the SCENE tab, 2026-12-26).
func _cards() -> void:
	if not _wanted("cards/"):
		return
	for width: int in [760, 1000, 1240, 1500]:
		var holder := Control.new()
		add_child(holder)
		holder.size = Vector2(width, 1300)
		var view := SpawnMenuSceneView.create()
		holder.add_child(view)
		view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		view.show_rooms()
		await get_tree().process_frame
		var card := view._rooms_grid.get_child(0) as Control
		var seen := {"now": 0, "worst": 0, "at": 0, "bar": 0, "bare": 0}
		card.resized.connect(func() -> void:
			seen["now"] += 1
			if seen["now"] > 100:
				view.hide())      # the only way out of the loop short of the abort
		for height in range(1300, 392, -8):
			seen["now"] = 0
			holder.size.y = height
			await get_tree().process_frame
			seen["bar" if view._rooms_scroll.get_v_scroll_bar().visible else "bare"] += 1
			if seen["now"] > seen["worst"]:
				seen["worst"] = seen["now"]
				seen["at"] = height
			if not view.visible:
				break
		_ok(seen["worst"] <= 4, "cards/%d wide: they settle at every height" % width,
			"%d resizes at %d high" % [seen["worst"], seen["at"]])
		_ok(seen["bar"] > 0 and seen["bare"] > 0, "cards/%d wide: with the bar and without it" % width, str(seen))
		var picture := card.size.y - 46.0
		_ok(absf(picture - (view._rooms_scroll.size.x - 34.0 - 12.0) / 2.0 * 9.0 / 16.0) < 2.0,
			"cards/%d wide: a picture is 16:9" % width, "%.0f x %.0f" % [card.size.x, picture])
		holder.queue_free()


func _page() -> void:
	if not _wanted("page/"):
		return
	var room := _room(true)
	await get_tree().process_frame
	for theme_id: String in [MenuThemeTokens.DARK_ID, MenuThemeTokens.CLASSIC_ID]:
		MenuTheme.use(theme_id)
		var view := SpawnMenuSceneView.create()
		add_child(view)
		var page := view.options_page()
		var bar := view._ribbon.get_child(0)
		var tab := func() -> Button:
			return (bar as TabStrip)._buttons[2] if bar is TabStrip else (bar as ChipBar).chip_of(RoomOptionsPage.TITLE)
		_ok(not (tab.call() as Button).visible, "page/%s: no tab before a room is there" % theme_id)
		page.root_override = room
		page.room_override = "bedroom"
		view.show_rooms()
		_ok((tab.call() as Button).visible and not view._tabs.is_tab_hidden(2), "page/%s: a room with options has the tab" % theme_id)
		_eq((tab.call() as Button).text, "Room Options", "page/%s: under its name" % theme_id)
		view._tabs.current_tab = SpawnMenuSceneView.OPTIONS_TAB
		_ok(view.active_scroll() != null and view.active_scroll() == page.active_scroll(), "page/%s: the stick scrolls it" % theme_id)
		page.room_override = "passthrough"
		view.show_rooms()
		_ok(not (tab.call() as Button).visible and view._tabs.is_tab_hidden(2), "page/%s: a room with none has no tab" % theme_id)
		_eq(view._tabs.current_tab, SpawnMenuSceneView.ROOMS_TAB, "page/%s: and is not left standing on it" % theme_id)
		view.queue_free()
	MenuTheme.use(MenuThemeTokens.DEFAULT_ID)

	var page := RoomOptionsPage.create()
	page.root_override = room
	page.room_override = "bedroom"
	add_child(page)
	page.refresh()
	var options := RoomOptions.in_room(room)
	for r: Dictionary in RoomOptionCatalog.rows_for("bedroom"):
		var control := page.control_of(r["id"])
		_ok(control is VRToggle if r["type"] == "switch" else control is VRDropdown, "page/%s has its control" % r["id"])
	var wall := page.control_of("wall_far") as VRDropdown
	wall._on_item_pressed("paint_terracotta")
	await get_tree().process_frame
	_eq(options.value("wall_far"), "paint_terracotta", "page/a press on a list is the wall's new paint")
	var lights := page.control_of("window_lights") as VRToggle
	lights.button_pressed = false
	_eq(options.value("window_lights"), false, "page/a press on a switch switches")
	page.style_control()._on_item_pressed("bedroom_blue")
	await get_tree().process_frame
	_eq([options.style(), wall.get_selected_id(), lights.button_pressed], ["bedroom_blue", "", false],
		"page/another style takes the paint off, and the page says so")
	var kept := page.active_scroll()
	page.refresh()
	_ok(page.active_scroll() == kept, "page/opened again on the same room it is the same page")
	options.apply({"wall_far": "gone.mod:roses"})
	page.refresh()
	_eq([wall.get_selected_id(), wall._current_label()], ["gone.mod:roses", "Not Found"], "page/a finish whose mod is off is said to be missing")
	page.reset_button().pressed.emit()
	_eq([options.style(), options.values(), page.style_control().get_selected_id(), wall.get_selected_id(), lights.button_pressed],
		["", {}, "", "", true], "page/the last button is the room as it was, on the page too")
	page.queue_free()
	await _gone(room)


# --- mods/ ----------------------------------------------------------------------

func _mod_api(mod_id: String) -> ModApi:
	return ModApi.new(ModManifest.parse({"id": mod_id, "api_version": 1,
		"entry": "res://mods/%s/m.gd" % mod_id, "name": mod_id, "version": "1.0.0"}), ModHooks.new(get_tree()))


func _mods() -> void:
	if not _wanted("mods/"):
		return
	var api := _mod_api("t.walls")
	var good := {"label": "Roses", "for": ["wall"], "texture": RoomFinishes.DIR + "paper_plaid.jpg", "meters": 0.4}
	_ok(api.register_room_finish("t.walls:roses", good), "mods/a mod adds a wallpaper")
	_ok(api.register_room_finish("t.walls:lime", {"label": "Lime", "for": "wall", "color": Color(0.6, 0.8, 0.2)}), "mods/and a paint")
	_ok(RoomFinishes.ids_for("wall").has("t.walls:roses") and not RoomFinishes.ids_for("floor").has("t.walls:roses"),
		"mods/which every room's walls are offered")
	var refused := {
		"roses": good, "t.walls:roses": good,
		"t.walls:a": {"for": ["wall"], "color": Color.RED}, "t.walls:b": {"label": "B", "color": Color.RED},
		"t.walls:c": {"label": "C", "for": ["door"], "color": Color.RED}, "t.walls:d": {"label": "D", "for": ["wall"]},
		"t.walls:e": {"label": "E", "for": ["wall"], "texture": "res://nowhere.png", "meters": 1.0},
		"t.walls:f": {"label": "F", "for": ["wall"], "texture": good["texture"]},
		"t.walls:g": {"label": "G", "for": ["wall"], "texture": good["texture"], "meters": 1.0, "color": Color.RED},
		"t.walls:h": {"label": "H", "for": ["wall"], "color": "red"},
		"t.walls:i": {"label": "I", "for": ["wall"], "color": Color.RED, "glow": "yes"},
	}
	var let_in: Array = []
	for id: String in refused:
		if _mod_api("t.walls").register_room_finish(id, refused[id]):
			let_in.append(id)
	_eq(let_in, [], "mods/a finish that could not be drawn is refused")

	var rows := [
		{"id": "t.walls:lamp", "type": "switch", "label": "Lava Lamp", "nodes": ["SunDust"], "group": "Things in the Room"},
		{"id": "t.walls:mood", "type": "choice", "label": "Mood", "choices": [["Calm", 1], ["Loud", 2]]},
		{"id": "t.walls:door", "type": "surface", "of": "wall", "label": "Door", "meshes": ["Room/EastWall"]},
	]
	_ok(api.register_room_options("bedroom", rows), "mods/a mod adds options to one of the game's rooms")
	_ok(api.register_room_options("passthrough", [rows[1]]) and RoomOptionCatalog.has_options("passthrough"),
		"mods/also to one that had none, which then has the page")
	var why := {}
	for bad: Dictionary in [{"id": "lamp", "type": "switch", "label": "L"}, {"id": "t.walls:x", "type": "knob", "label": "L"},
			{"id": "t.walls:x", "type": "switch"}, {"id": "t.walls:x", "type": "surface", "label": "L", "of": "roof"},
			{"id": "t.walls:x", "type": "choice", "label": "L", "choices": [["One", 1]]},
			{"id": "t.walls:x", "type": "choice", "label": "L", "choices": [["A", 1], ["B", []]]},
			{"id": "t.walls:x", "type": "choice", "label": "L", "choices": [["A", 1], ["B", 2]], "default": 3},
			{"id": "t.walls:x", "type": "switch", "label": "L", "nodes": "SunDust"}, rows[0]]:
		if _mod_api("t.walls").register_room_options("bedroom", [bad]):
			why[str(bad)] = "let in"
	_eq(why, {}, "mods/an option that could not work is refused")
	_ok(not _mod_api("t.walls").register_room_options("t.walls:nowhere", [rows[0]]), "mods/and one for a room there is not")
	_ok((api.contributions().get("room_finish", []) as Array).has("Roses") and api.contributions().has("room_option"),
		"mods/the Mods page lists both")

	var room := _room()
	var ear := Listener.new()
	room.add_child(ear)
	var options := RoomOptions.ensure(room, "bedroom")
	var page := RoomOptionsPage.create()
	page.root_override = room
	page.room_override = "bedroom"
	add_child(page)
	page.refresh()
	_ok(page.control_of("t.walls:lamp") is VRToggle and page.control_of("t.walls:mood") is VRDropdown, "mods/they are on the page")
	options.apply(JSON.parse_string('{"wall_window": "t.walls:roses", "t.walls:mood": 2}'))
	_ok(options.value("t.walls:mood") is int and ear.heard.has(["t.walls:mood", 2, {}]), "mods/a saved choice comes back as the mod wrote it")
	_ok(_param(room, "Room/NorthWallE", "albedo_tex") != null, "mods/and its wallpaper goes up")
	api.withdraw()
	_ok(not RoomFinishes.has("t.walls:roses") and RoomOptionCatalog.row("bedroom", "t.walls:mood").is_empty()
		and not RoomOptionCatalog.has_options("passthrough"), "mods/a mod that is taken away takes all of it with it")
	page.refresh()
	_ok(page.control_of("t.walls:lamp") == null and page.control_of("wall_window") != null, "mods/also from the page")
	var saved := options.values()
	options.apply({})
	options.apply(saved)
	_ok(_worn(room, "Room/NorthWallE") == _worn(room, "Room/EastWall"), "mods/the wall is the room's own again")
	_eq(options.values(), {"wall_window": "t.walls:roses", "t.walls:mood": 2}, "mods/and what was picked waits for the mod")
	page.queue_free()
	await _gone(room)
	RoomFinishes.clear_mods()
	RoomOptionCatalog.clear_mods()


# --- names/, files/ -------------------------------------------------------------

func _names() -> void:
	if not _wanted("names/"):
		return
	for row: Array in [
			# stem, name, role, meters
			["red brick", "red brick", "none", 1.0], ["red_brick_80cm", "red brick", "none", 0.8],
			["red brick 80 cm", "red brick", "none", 0.8], ["tiles 24in", "tiles", "none", 0.6096],
			["planks-1.5m", "planks", "none", 1.5], ["stone 3ft_normal", "stone", "normal", 0.9144],
			["Bricks001_1K-JPG_Color", "Bricks001", "picture", 1.0], ["Bricks001_1K-JPG_NormalGL", "Bricks001", "normal", 1.0],
			["Bricks001_1K-JPG_NormalDX", "Bricks001", "", 1.0], ["Bricks001_1K-JPG_AmbientOcclusion", "Bricks001", "ao", 1.0],
			["brick_wall_diff_2k", "brick wall", "picture", 1.0], ["brick_wall_nor_gl_2k", "brick wall", "normal", 1.0],
			["brick_wall_rough_2k", "brick wall", "roughness_tex", 1.0], ["wall_base_color", "wall", "picture", 1.0],
			["Room 101", "Room 101", "none", 1.0], ["80cm", "80cm", "none", 0.8], ["ao", "ao", "none", 1.0], ["9mice", "9mice", "none", 1.0]]:
		var said := RoomTextures.parse_name(row[0])
		_ok(said["name"] == row[1] and said["role"] == row[2] and is_equal_approx(said["meters"], row[3]),
			"names/%s" % row[0], str(said))
	var set := RoomTextures.describe("/t", "", PackedStringArray(["Bricks001.png", "Bricks001_1K-JPG_Color.jpg",
		"Bricks001_1K-JPG_NormalGL.jpg", "Bricks001_1K-JPG_NormalDX.jpg", "Bricks001_1K-JPG_Roughness.jpg", "Bricks001_1K-JPG_Displacement.jpg"]))
	_eq(set.keys(), ["file:Bricks001_1K-JPG_Color.jpg"], "names/a downloaded set is one finish, not six")
	var one: Dictionary = set.values()[0]
	_eq([one["label"], one["normal"], one["roughness_tex"], one.has("ao")],
		["Bricks001", "/t/Bricks001_1K-JPG_NormalGL.jpg", "/t/Bricks001_1K-JPG_Roughness.jpg", false], "names/with its maps")
	set = RoomTextures.describe("/t", "in", PackedStringArray(["a.png", "a.jpg", "speed bump.jpg", "sky 2m.jpg", "sky_normal.png"]))
	_eq(set.keys(), ["file:in/a.png", "file:in/a.jpg", "file:in/speed bump.jpg", "file:in/sky 2m.jpg"], "names/two of one name are both there")
	_eq([set["file:in/a.png"]["label"], set["file:in/speed bump.jpg"]["label"]], ["a (png)", "speed bump"],
		"names/told apart, and a map of nothing is a picture")
	_eq([set["file:in/sky 2m.jpg"]["meters"], set["file:in/sky 2m.jpg"].get("normal")], [2.0, "/t/in/sky_normal.png"],
		"names/a set's maps need not repeat its size")


func _picture(path: String, size: Vector2i, color: Color, as_type := "png") -> void:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	img.fill(color)
	var bytes := img.save_png_to_buffer() if as_type == "png" else (img.save_jpg_to_buffer() if as_type == "jpg" else img.save_webp_to_buffer())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _files() -> void:
	if not _wanted("files/"):
		return
	_ok(RoomTextures.folder() == SCRATCH + "/none" and RoomTextures.rows().is_empty(), "files/no folder is no pictures")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SCRATCH + "/set"))
	RoomTextures.dir_override = SCRATCH
	RoomTextures.forget()
	_picture(SCRATCH + "/wide 2m.png", Vector2i(400, 100), Color.RED)
	_picture(SCRATCH + "/really a jpg.png", Vector2i(64, 64), Color.GREEN, "jpg")
	_picture(SCRATCH + "/set/moss.webp", Vector2i(30, 50), Color.BLUE, "webp")
	_picture(SCRATCH + "/set/moss_normal.png", Vector2i(32, 32), Color(0.5, 0.5, 1.0))
	_picture(SCRATCH + "/._wide 2m.png", Vector2i(8, 8), Color.RED)
	for name: String in ["broken.png", "notes.txt"]:
		var f := FileAccess.open(SCRATCH + "/" + name, FileAccess.WRITE)
		f.store_string("this is not a picture at all")
		f.close()
	RoomTextures.scan()
	var ids := RoomTextures.rows().keys()
	ids.sort()
	_eq(ids, ["file:broken.png", "file:really a jpg.png", "file:set/moss.webp", "file:wide 2m.png"], "files/the pictures in the folder and one folder in")
	for kind: String in RoomFinishes.KINDS:
		_ok(RoomFinishes.ids_for(kind).has("file:wide 2m.png"), "files/offered for a %s" % kind)

	var room := _room()
	var ear := Listener.new()
	room.add_child(ear)
	var options := RoomOptions.ensure(room, "bedroom")
	var own := _worn(room, "Room/EastWall")
	var above := _worn(room, "Room/Ceiling")
	options.pick("wall_far", "file:wide 2m.png")
	_ok(_worn(room, "Room/EastWall") == own, "files/a wall keeps the room's own while the picture is read")
	_ok(await _wait_until(func() -> bool: return _worn(room, "Room/EastWall") != own), "files/and then wears it")
	var tex := _param(room, "Room/EastWall", "albedo_tex") as Texture2D
	_ok(tex != null and tex.get_size() == Vector2(400, 100) and tex.get_image().has_mipmaps(), "files/with its small copies for a distance")
	_eq([_param(room, "Room/EastWall", "tiles_per_metre"), _param(room, "Room/EastWall", "uv_sense")], [0.5, Vector2(1, -4)],
		"files/two meters wide as its name says, and not stretched")
	_ok(ear.heard.size() == 2 and not (ear.heard[1][2] as Dictionary).is_empty(), "files/the room's scripts are told again when it is there")
	options.pick("wall_door", "file:really a jpg.png")
	_ok(await _wait_until(func() -> bool: return _worn(room, "Room/WestWallN") != own), "files/what a file is comes from what is in it")
	options.pick("floor", "file:set/moss.webp")
	_ok(await _wait_until(func() -> bool: return _param(room, "Closet/Base", "normal_tex") != null), "files/a WebP, with its normal map")
	options.pick("ceiling", "file:broken.png")
	await _wait_until(func() -> bool: return RoomTextures._read.has("file:broken.png"))
	_ok(_worn(room, "Room/Ceiling") == above, "files/one that cannot be read leaves the room's own")

	# Drawn over and saved again, as someone making a wallpaper does.
	RoomTextures._rows["file:wide 2m.png"]["stamp"] = "older"
	_picture(SCRATCH + "/wide 2m.png", Vector2i(128, 128), Color.YELLOW)
	RoomTextures.scan()
	_ok(await _wait_until(func() -> bool: return (_param(room, "Room/EastWall", "albedo_tex") as Texture2D).get_size() == Vector2(128, 128)),
		"files/a picture changed on disk changes on the wall")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH + "/wide 2m.png"))
	RoomTextures.scan()
	_eq([options.missing("wall_far"), options.value("wall_far")], ["file:wide 2m.png", ""], "files/one that was deleted is missing, and still remembered")
	_ok(not RoomFinishes.has("file:../secret.png"), "files/a name that climbs out of the folder is no picture")

	var big := SCRATCH + "/big.png"
	_picture(big, Vector2i(3000, 1500), Color.WHITE)
	var shrunk := RoomTextures.read_picture(big, 1024, false, false)
	_eq(shrunk.get_size(), Vector2i(1024, 512), "files/a big picture is shrunk to what the machine draws")
	await _gone(room)
	_ok(await _wait_until(func() -> bool: return BackgroundTask.pending() == 0), "files/no read is left running")
	for path: String in ["", "/set"]:
		for file: String in DirAccess.get_files_at(SCRATCH + path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH + path + "/" + file))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH + "/set"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH))
