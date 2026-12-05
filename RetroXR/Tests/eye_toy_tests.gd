## EyeToy self-tests: Sony's USB camera for the PlayStation 2, on a real console
## with no core. That its plug in a front USB socket makes the console pin the
## core's option and leaves the pad's port alone, that its lens looks where the
## head points and feeds only its own console's camera, and what a save keeps.
## The other half (a real game showing the room) is
## DevTools/cores/eyetoy_feed_probe, windowed, with a real core and disc.
##
##     "$godot" --headless --path RetroXR res://Tests/eye_toy_tests.tscn [-- --only=plug]
##
## Groups:
##   options/  ForcedCoreOptions.eyetoy for each PS2 core and none other
##   plug/     the lead in a socket: its console, the pinned options, the pad's port
##   eye/      where the lens looks, which camera feeds, a still pushed at a core
##   save/     the console and socket a save keeps, and a load that puts it back
extends "res://Tests/test_suite.gd"

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const EYE_TOY_SCENE := preload("res://Scenes/Objects/peripherals/eye_toy.tscn")

var _only := ""
var _spawned: Array[Node] = []


## Stands in for a core that has started its camera.
class FakeLibretro:
	extends RefCounted
	var active := true
	var size := Vector2i(320, 240)
	var pushes: Array = []

	func IsCameraActive() -> bool:
		return active

	func GetCameraFrameSize() -> Vector2i:
		return size

	func PushCameraFrame(rgba: PackedByteArray, width: int, height: int) -> bool:
		pushes.append({"bytes": rgba.size(), "width": width, "height": height})
		return true


class FakeMachine:
	extends RefCounted
	var lib := FakeLibretro.new()
	var is_powered_on := true

	func get_libretro_node() -> RefCounted:
		return lib


func _ready() -> void:
	suite_tag = "eyetoy"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
	get_tree().create_timer(90.0).timeout.connect(func() -> void:
		print("[eyetoy] TIMED OUT")
		get_tree().quit(1))
	await _run()
	_finish()


func _want(group: String) -> bool:
	return _only.is_empty() or _only == group


func _run() -> void:
	if _want("options"):
		_group_options()
	if _want("plug"):
		await _group_plug()
	if _want("eye"):
		await _group_eye()
	if _want("save"):
		await _group_save()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _clear() -> void:
	for n in _spawned:
		if is_instance_valid(n):
			n.queue_free()
	_spawned.clear()
	await _frames(3)


func _ps2(at: Vector3) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = "ps2"
	sys.position = at
	sys.freeze = true
	add_child(sys)
	_spawned.append(sys)
	await _frames(20)
	return sys


func _camera(at: Vector3) -> EyeToy:
	var cam := EYE_TOY_SCENE.instantiate() as EyeToy
	cam.position = at
	cam.freeze = true
	add_child(cam)
	_spawned.append(cam)
	await _frames(3)
	if is_instance_valid(cam.cable_instance()):
		_spawned.append(cam.cable_instance())
	return cam


func _group_options() -> void:
	var one: Array[bool] = [true, false]
	var two: Array[bool] = [false, true]
	var none: Array[bool] = [false, false]
	_eq(ForcedCoreOptions.eyetoy("pcsx2", "ps2", one), {"pcsx2_usb1": "eyetoy", "pcsx2_usb2": "none"},
		"options/LRPS2: socket 1 holds the camera")
	_eq(ForcedCoreOptions.eyetoy("pcsx2", "ps2", two), {"pcsx2_usb1": "none", "pcsx2_usb2": "eyetoy"},
		"options/LRPS2: socket 2")
	_eq(ForcedCoreOptions.eyetoy("armsx2", "ps2", one), {"armsx2_usb1": "eyetoy", "armsx2_usb2": "none"},
		"options/ARMSX2 names its own keys")
	_eq(ForcedCoreOptions.eyetoy("pcsx2", "ps2", none), {"pcsx2_usb1": "none", "pcsx2_usb2": "none"},
		"options/no camera pins both sockets empty, whatever a last run left")
	_eq(ForcedCoreOptions.eyetoy("pcee2", "ps2", one), {}, "options/a core with no EyeToy is told nothing")
	_eq(ForcedCoreOptions.eyetoy("pcsx2", "psx", one), {}, "options/nor is anything but a PS2")
	var short: Array[bool] = []
	_eq(ForcedCoreOptions.eyetoy("pcsx2", "ps2", short), {"pcsx2_usb1": "none", "pcsx2_usb2": "none"},
		"options/a console with no sockets built is two empty ones")


func _group_plug() -> void:
	var sys := await _ps2(Vector3(0, 0, -1))
	var cam := await _camera(Vector3(0.3, 0, -0.6))
	_ok(Connectors.of(cam.get_plug()) == Connectors.USB_A, "plug/its lead ends in a USB-A plug")
	_eq(int(cam.get_plug().get("device_type")), RetroSystem.RETRO_DEVICE_NONE,
		"plug/and the plug carries no input device")
	await _frames(12)
	_ok(cam.host == null, "plug/loose, it has no console")
	_eq(EyeToy.sockets_on(sys), [false, false] as Array[bool], "plug/the console counts no camera")

	# A disc on disk, so a session would have something to share: the control for
	# the camera's refusal below.
	var disc := OS.get_temp_dir().path_join("eye_toy_tests_%d.iso" % OS.get_process_id())
	var f := FileAccess.open(disc, FileAccess.WRITE)
	f.store_buffer(PackedByteArray([1, 2, 3, 4]))
	f.close()
	sys.rom_path = disc
	_ok(not sys.net_boot_spec("pcsx2").is_empty(), "plug/with no camera, a session would share the disc")

	cam.restore_connection(sys, "UsbPort1")
	await _frames(14)
	_eq(cam.host, sys, "plug/in the PS2's first USB socket, it is that console's")
	_eq(cam.socket_index(), 0, "plug/socket 1, from 0")
	_eq(EyeToy.sockets_on(sys), [true, false] as Array[bool], "plug/the console counts it in socket 1")
	var ports := sys.controller_ports()
	_eq(ports.usb_plugs[0], cam.get_plug(), "plug/the socket holds its plug")
	_ok(ports.usb_plug_at(0) == null,
		"plug/but the core's port 1 is not told about it: the pad there keeps its port")
	var opts := sys.all_forced_options("pcsx2")
	_ok(str(opts.get("pcsx2_usb1", "")) == "eyetoy" and str(opts.get("pcsx2_usb2", "")) == "none",
		"plug/a start pins socket 1's option to the camera", str(opts))
	_ok(cam.feeds_camera(), "plug/its lens is the one the console's core films with")
	_eq(sys.net_boot_spec("pcsx2"), {},
		"plug/a console filming its own room is not shared in a session (runs for the host only)")

	# A second one in socket 2: both are EyeToys to the game, socket 1 is the picture.
	var cam2 := await _camera(Vector3(-0.3, 0, -0.6))
	cam2.restore_connection(sys, "UsbPort2")
	await _frames(14)
	_eq(EyeToy.sockets_on(sys), [true, true] as Array[bool], "plug/two cameras, both sockets counted")
	opts = sys.all_forced_options("pcsx2")
	_ok(str(opts.get("pcsx2_usb2", "")) == "eyetoy", "plug/both sockets pinned", str(opts))
	_ok(cam.feeds_camera() and not cam2.feeds_camera(), "plug/one camera interface: socket 1's lens films")

	(sys.get_node("UsbPort1") as XRToolsSnapZone).drop_object()
	await _frames(14)
	_ok(cam.host == null, "plug/pulled, the first has no console")
	_ok(cam2.feeds_camera(), "plug/and the camera in socket 2 is the picture now")
	opts = sys.all_forced_options("pcsx2")
	_ok(str(opts.get("pcsx2_usb1", "")) == "none", "plug/socket 1 is pinned empty again", str(opts))
	(sys.get_node("UsbPort2") as XRToolsSnapZone).drop_object()
	await _frames(14)
	_ok(not sys.net_boot_spec("pcsx2").is_empty(), "plug/both pulled, it can be shared again")
	sys.rom_path = ""
	DirAccess.remove_absolute(disc)
	await _clear()


func _group_eye() -> void:
	var cam := await _camera(Vector3(2, 0, 0))
	var eye := cam.eye()
	_ok(eye != null, "eye/the camera has a lens")
	_ok((-eye.global_basis.z).is_equal_approx(cam.global_basis.z),
		"eye/it looks out of the front, along the camera's +Z", str(-eye.global_basis.z))
	_ok(eye.global_basis.y.is_equal_approx(Vector3.UP), "eye/the right way up")
	_ok(eye.global_basis.x.is_equal_approx(-cam.global_basis.x),
		"eye/its right is the camera's -X: the right of someone behind it", str(eye.global_basis.x))
	# Turned round, it looks the other way: the lens follows the body, not the world.
	cam.global_basis = Basis(Vector3.UP, PI)
	_ok((-eye.global_basis.z).is_equal_approx(Vector3.BACK * -1.0),
		"eye/the camera turned round, the lens looks along -Z", str(-eye.global_basis.z))
	cam.global_basis = Basis.IDENTITY
	cam.set_tilt_degrees(EyeToy.TILT_UP_DEG)
	var up := -eye.global_basis.z
	_ok(up.y > 0.3 and up.z > 0.8, "eye/the head tilted up, the lens looks up", str(up))
	cam.set_tilt_degrees(-90.0)
	_ok(is_equal_approx(cam.tilt_degrees(), EyeToy.TILT_UP_DEG), "eye/no further than the stand allows")
	cam.set_tilt_degrees(0.0)
	_ok(is_equal_approx(eye.lens_fov(), EyeToyEye.FOV_DEGREES), "eye/its own angle of view, not the Game Boy's")
	_ok(eye._machine() == null, "eye/plugged into nothing, it feeds nothing")

	# A core that has started its camera is handed a picture of the size it asked.
	var machine := FakeMachine.new()
	eye.machine_source = func() -> Object: return machine
	eye.picture_source = func(size: Vector2i) -> Image:
		return Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	eye.set("_wait", 0.0)
	eye._process(0.0)
	var lib := machine.lib
	_ok(eye.is_filming(), "eye/a core with its camera on is fed")
	_ok(lib.pushes.size() == 1 and int(lib.pushes[0]["width"]) == 320 and int(lib.pushes[0]["height"]) == 240
		and int(lib.pushes[0]["bytes"]) == 320 * 240 * 4, "eye/one 320x240 picture, as the EyeToy asks", str(lib.pushes))
	lib.active = false
	eye._process(0.0)
	_ok(not eye.is_filming(), "eye/the game closes its camera: the lens stops")
	eye.machine_source = Callable()
	eye.picture_source = Callable()
	await _clear()


func _group_save() -> void:
	var sys := await _ps2(Vector3(0, 0, 2))
	sys.name = "SaveConsole"
	var cam := await _camera(Vector3(0.3, 0, 2.4))
	cam.restore_connection(sys, "UsbPort2")
	await _frames(14)
	var sp := ScenePersistence.new()
	var entry := sp.serialize_node(cam, 1, {cam: 1, sys: 2})
	_eq(str(entry.get("type", "")), "eye_toy", "save/saved as an EyeToy")
	_ok(entry.get("system") == 2 and str(entry.get("socket", "")) == "UsbPort2",
		"save/with its console and socket", str(entry))
	_ok(ScenePersistence.PLAIN_SCENES.has("eye_toy"), "save/a type a load can build")
	_eq(str(ScenePersistence.PLAIN_SCENES["eye_toy"]), EYE_TOY_SCENE.resource_path,
		"save/from the camera's own scene")

	# Loose, a save names no console.
	(sys.get_node("UsbPort2") as XRToolsSnapZone).drop_object()
	await _frames(14)
	entry = sp.serialize_node(cam, 1, {cam: 1, sys: 2})
	_ok(not entry.has("system") and not entry.has("socket"), "save/unplugged, it names no console", str(entry))

	# A load: a fresh camera and the record put its lead back in the socket.
	var fresh := await _camera(Vector3(-0.3, 0, 2.4))
	sp.call("_restore_eye_toy", self, 7, fresh, {2: sys}, {"system": 2, "socket": "UsbPort2"})
	await _frames(14)
	_eq(fresh.host, sys, "save/a load plugs it back into its console")
	_eq(fresh.socket_name(), "UsbPort2", "save/in the socket it was saved in")
	await _clear()
