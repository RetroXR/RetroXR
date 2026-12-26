## Device hand probe: the hands fitted to every held controller (HeldDeviceHand), at rest and with controls in use, as
## sheets of six devices a picture. Windowed. Mod packs (.zip, or a .pck with no .zip beside it) are mounted here from RetroXR/mods, or --packs=<folder>.
##
##   "$godot" --path RetroXR --resolution 320x240 --position 20,20 res://DevTools/models/device_hand_probe.tscn -- \
##       --no-mods --out=<folder> [--only=nes,n64] [--mods] [--authored] [--fresh] [--gl]
##
## --authored draws the scenes' own hands instead (what the option showed before). --fresh ignores fits kept on disk.
extends Node3D

const CELL := Vector2i(380, 320)
const ROWS := 6
## [caption, where the eye is from the device (held frame), what is in use]
const VIEWS := [["player", Vector3(0.0, 0.8, 0.62), ""], ["front", Vector3(-0.25, 0.35, -0.9), ""],
	["below", Vector3(0.1, -0.9, -0.3), ""], ["right", Vector3(0.9, 0.25, 0.1), ""], ["used", Vector3(0.0, 0.8, 0.62), "use"]]
const SHIPPED := ["controllers/retro_controller", "controllers/nes/nes_controller", "controllers/famicom/famicom_controller_i",
	"controllers/famicom/famicom_controller_ii", "controllers/n64/n64_controller", "controllers/playstation/ps1_controller",
	"controllers/playstation/ps1_dualshock", "controllers/vb/vb_controller", "controllers/wii/wiimote", "controllers/wii/nunchuk",
	"controllers/wiiu/wiiu_gamepad", "controllers/wiiu/wiiu_pro_controller", "controllers/atari/atari_2600_cx40",
	"controllers/atari/atari_2600_cx30", "controllers/gamecube/dk_bongos", "controllers/dreamcast/vmu_card",
	"peripherals/light_gun", "peripherals/arcade_light_gun", "peripherals/arcade_light_blaster", "peripherals/arcade_light_rifle",
	"peripherals/arcade_light_stick", "peripherals/retro_mouse", "peripherals/amiga500_mouse", "peripherals/amiga1000_mouse",
	"peripherals/atari_st_mouse", "peripherals/c1351_mouse", "peripherals/n64_mouse", "peripherals/snes_mouse",
	"peripherals/super_scope", "peripherals/menacer", "appliances/tv_remote"]

var _view: SubViewport = null
var _camera: Camera3D = null


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out := "user://"
	var only := PackedStringArray()
	for a in args:
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			only = a.trim_prefix("--only=").split(",")
	if "--fresh" in args:
		for f in DirAccess.get_files_at(HeldDeviceHand.CACHE):
			DirAccess.remove_absolute(HeldDeviceHand.CACHE.path_join(f))
	_stage()
	var paths := PackedStringArray()
	if "--mods" in args:
		paths = _mod_scenes(only)
	else:
		for p: String in SHIPPED:
			if only.is_empty() or Array(only).any(func(o: String) -> bool: return p.contains(o)):
				paths.append("res://Scenes/Objects/%s.tscn" % p)
	var strips: Array[Image] = []
	var sheet := 0
	for path in paths:
		var strip := await _strip(path, "--authored" in args)
		if strip != null:
			strips.append(strip)
		if strips.size() == ROWS or (path == paths[-1] and not strips.is_empty()):
			var all := Image.create_empty(CELL.x * VIEWS.size(), CELL.y * strips.size(), false, Image.FORMAT_RGB8)
			for i in strips.size():
				all.blit_rect(strips[i], Rect2i(Vector2i.ZERO, strips[i].get_size()), Vector2i(0, CELL.y * i))
			var file := "%s/hands_%s%s_%d.png" % [out, "mods_" if "--mods" in args else "", only[0] if not only.is_empty() else "all", sheet]
			all.save_png(file)
			print("[device-hand] wrote %s" % file)
			strips.clear()
			sheet += 1
	get_tree().quit()


func _mod_scenes(only: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	var from := ProjectSettings.globalize_path("res://mods")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--packs="):
			from = a.trim_prefix("--packs=")
	for pack in DirAccess.get_files_at(from):
		var id := pack.get_basename()
		if pack.get_extension() not in ["zip", "pck"] or (pack.ends_with(".pck") and FileAccess.file_exists(from.path_join(id + ".zip"))):
			continue
		if not only.is_empty() and not Array(only).any(func(o: String) -> bool: return id.contains(o)):
			continue
		if not ProjectSettings.load_resource_pack(from.path_join(pack), false):
			print("[device-hand] %s will not mount" % pack)
			continue
		var scenes := PackedStringArray()
		for f in DirAccess.get_files_at("res://mods/" + id):
			if f.trim_suffix(".remap").ends_with(".tscn"):
				scenes.append("res://mods/%s/%s" % [id, f.trim_suffix(".remap")])
		for s in scenes:
			var state := (load(s) as PackedScene).get_state() if ResourceLoader.exists(s) else null
			if state != null and state.get_node_count() > 1:
				for i in state.get_node_count():
					if state.get_node_name(i) == &"HandRight":
						out.append(s)
	return out


func _stage() -> void:
	_view = SubViewport.new()
	_view.size = CELL
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.32, 0.36, 0.42)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	world.environment.ambient_light_energy = 0.55
	_view.add_child(world)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.near = 0.01
	_view.add_child(_camera)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.5, 0.45, 0.0)
	_camera.add_child(sun)


func _strip(path: String, authored: bool) -> Image:
	var scene := load(path) as PackedScene
	if scene == null:
		print("[device-hand] no %s" % path)
		return null
	var device := scene.instantiate() as Node3D
	if device is RigidBody3D:
		(device as RigidBody3D).freeze = true
	_view.add_child(device)
	for k in 6:
		await get_tree().process_frame
	device.transform = Transform3D.IDENTITY
	device.process_mode = Node.PROCESS_MODE_DISABLED
	var hands: Array[HeldDeviceHand] = []
	for left: bool in [true, false]:
		var anchor := HeldDeviceHand.anchor_of(device, left)
		if anchor == null:
			continue
		if authored:
			anchor.visible = true
			continue
		if not left and _one_handed(device):
			pass
		elif left and _one_handed(device):
			continue
		var hand := HeldDeviceHand.show_on(device, anchor, left)
		hand.process_mode = Node.PROCESS_MODE_ALWAYS
		hands.append(hand)
	for wait in 600:
		if hands.all(func(h: HeldDeviceHand) -> bool: return not h.fit.is_empty() or h.controls.is_empty() or h._asked.is_empty()):
			break
		await get_tree().create_timer(0.02).timeout
	for hand in hands:
		_say(path, hand)
	var frame := hands[0]._frame.basis if not hands.is_empty() else Basis.IDENTITY
	var strip := Image.create_empty(CELL.x * VIEWS.size(), CELL.y, false, Image.FORMAT_RGB8)
	var tag := Label3D.new()
	tag.text = path.get_file().get_basename()
	tag.font_size = 40
	tag.pixel_size = 0.0003
	tag.no_depth_test = true
	_camera.add_child(tag)
	for i in VIEWS.size():
		var eye := frame * (VIEWS[i][1] as Vector3)
		_camera.size = 0.27
		tag.position = Vector3(0.0, -0.125, -0.3)
		_camera.look_at_from_position(frame * Vector3(0.0, -0.01, 0.02) + eye.normalized() * 0.8, frame * Vector3(0.0, -0.01, 0.02), frame.y)
		if VIEWS[i][2] == "use":
			for hand in hands:
				_use(hand)
		for k in 30 if VIEWS[i][2] == "use" else 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var shot := _view.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		strip.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i(CELL.x * i, 0))
	_each_alone(path, hands)
	for hand in hands:
		for finger: StringName in hand._fingers:
			var on := hand.control_under(finger)
			if on >= 0:
				print("[device-hand]   used %s %s on %s, %.1f mm off" % ["L" if hand.left else "R", finger, hand.controls[on]["name"],
					hand.pad_of(finger).distance_to(HandControls.touched(device, hand.controls[on])) * 1000.0])
	tag.queue_free()
	device.queue_free()
	await get_tree().process_frame
	return strip


static func _one_handed(device: Node) -> bool:
	return device is LightGun or device is RetroMouse or device is Wiimote or device is Nunchuk or device is TVRemote


func _say(path: String, hand: HeldDeviceHand) -> void:
	if hand.fit.is_empty():
		print("[device-hand] %s %s: own hand kept" % [path.get_file(), "L" if hand.left else "R"])
		return
	var line := PackedStringArray()
	for id: int in hand.fit["finger"]:
		line.append("%s:%s %.1f%s" % [hand.controls[id]["name"], str(hand.fit["finger"][id]).left(2), float(hand.fit["miss"][id]) * 1000.0,
			"*" if hand.fit["home"].values().has(id) else ""])
	print("[device-hand] %s %s %s | %s" % [path.get_file().get_basename(), "L" if hand.left else "R", hand.fit["style"], ", ".join(line)])
	var bends := PackedStringArray()
	for finger: StringName in hand.fit["rest"]:
		bends.append("%s %s" % [finger, (hand.fit["rest"][finger] as Array).map(func(d: float) -> int: return roundi(d))])
	print("[device-hand]   bends %s" % ", ".join(bends))


## Put a control of each finger's in use, not the one it rests on where there is another.
## Every control pressed by itself, the hand settled on it: the ones a finger ends more than 4 mm from.
func _each_alone(path: String, hands: Array) -> void:
	var tried := 0
	var far := PackedStringArray()
	for hand: HeldDeviceHand in hands:
		var were := []
		for e in hand.controls:
			were.append((e["node"] as Node3D).transform)
			(e["node"] as Node3D).transform = e["rest"]
		for id: int in hand.fit.get("finger", {}):
			var e := hand.controls[id]
			var node: Node3D = e["node"]
			var rest: Transform3D = e["rest"]
			hand._slid_for = [-1, 0]
			hand._process(0.014)
			node.transform = Transform3D(Basis((e["dir"] as Vector3).cross(Vector3.RIGHT if absf((e["dir"] as Vector3).normalized().x) < 0.7 else Vector3.UP).normalized(), 0.12) * rest.basis, rest.origin) \
				if int(e["kind"]) in [HandControls.ROCKER, HandControls.STICK] else Transform3D(rest.basis, rest.origin + (e["dir"] as Vector3) * 0.0015)
			for k in 60:
				hand._process(0.014)
			var finger: StringName = hand.fit["finger"][id]
			var off := hand.pad_of(finger).distance_to(HandControls.touched(hand._device, e)) * 1000.0
			tried += 1
			if off > 4.0:
				far.append("%s %s %s %.1f" % ["L" if hand.left else "R", finger, e["name"], off])
			node.transform = rest
		for k in were.size():
			(hand.controls[k]["node"] as Node3D).transform = were[k]
		hand._process(0.014)
	print("[device-hand]   alone %s: %d pressed, %d over 4 mm: %s" % [path.get_file().get_basename(), tried, far.size(), ", ".join(far)])


func _use(hand: HeldDeviceHand) -> void:
	if hand.fit.is_empty():
		return
	for finger: StringName in [HandRig.THUMB, HandRig.INDEX, HandRig.MIDDLE]:
		var pick := -1
		for id: int in hand.fit["finger"]:
			if hand.fit["finger"][id] == finger and float(hand.fit["miss"][id]) < 0.05 and (pick < 0 or hand.fit["home"].get(finger, -1) != id):
				pick = id
		if pick < 0:
			continue
		var e := hand.controls[pick]
		var node: Node3D = e["node"]
		var rest: Transform3D = e["rest"]
		if int(e["kind"]) in [HandControls.ROCKER, HandControls.STICK]:
			var axis := Vector3.RIGHT.cross(e["dir"]).normalized()
			if axis.length() < 0.5:
				axis = Vector3.UP.cross(e["dir"]).normalized()
			node.transform = Transform3D(Basis(axis, 0.12 if int(e["kind"]) == HandControls.ROCKER else 0.3) * rest.basis, rest.origin)
		else:
			node.transform = Transform3D(rest.basis, rest.origin + (e["dir"] as Vector3) * 0.0015)
