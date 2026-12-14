extends Node3D
## What the desktop ray meets on three mod consoles where it used to meet the console instead of the part meant:
## the TurboExpress's battery cover, the Saturn's battery door over its Video CD Card bay, and a ColecoVision hand
## controller lying in the console's well. Casts InteractionResolver.resolve_desktop from several realistic eye
## points at each (a miss prints every hit along the ray), then presses on it as the desktop hand does
## (DesktopPickup._grab_target on what the ray resolved to), carries it out of its slot and photographs it.
## Needs the installed packs (xenu.pcengine, xenu.saturn, xenu.classics); windowed only:
##
##     godot --path RetroXR res://DevTools/room/desktop_reach_probe.tscn --resolution 640x480 --position 20,20 -- --out=<dir> [--only=turbo|saturn|coleco] [--saturn-model=<row id>]

const SYSTEM := preload("res://Scenes/Objects/system.tscn")
const PAD_SCENE := "res://mods/xenu.colecopad/colecovision_pad.tscn"

var _vp: SubViewport
var _cam: Camera3D
var _out := "user://desktop_reach_probe"
var _only := ""
var _fails := 0
## --saturn-model=xenu.saturn:hst3220: the Japanese console's own (unlisted) row, whose door is its market's.
var _saturn_model := "xenu.saturn:mk80000a"
var _grabber: Node3D


func _ready() -> void:
	get_tree().create_timer(300.0).timeout.connect(func(): print("[reach] timeout"); get_tree().quit(1))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--only="):
			_only = a.substr(7)
		elif a.begins_with("--saturn-model="):
			_saturn_model = a.substr(15)
	DirAccess.make_dir_recursive_absolute(_out)
	_stage()
	_grabber = Node3D.new()
	add_child(_grabber)
	await _frames(5)
	if _only.is_empty() or _only == "turbo":
		await _turbo()
	if _only.is_empty() or _only == "saturn":
		await _saturn()
	if _only.is_empty() or _only == "coleco":
		await _coleco()
	print("[reach] ---- %d failed ----" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)


func _spawn(systemid: String, model_id: String, at: Transform3D) -> RetroSystem:
	var sys := SYSTEM.instantiate() as RetroSystem
	sys.systemid = systemid
	sys.model_id = model_id
	sys.freeze = true
	sys.transform = at
	add_child(sys)
	sys.add_to_group("spawned")
	await _frames(20)
	print("[reach] %s wears %s" % [systemid, sys.model_id])
	return sys


## The ray from each eye point to `aim` (InteractionResolver.resolve_desktop, the desktop pointer's own walk). True
## when every ray resolved to the thing marked `reach_want` (or the snap zone holding it). A miss prints every hit along
## the ray and what each one is.
func _rays(what: String, aim: Vector3, eyes: Array, quiet := false) -> bool:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	var all := true
	var hits := 0
	for eye: Vector3 in eyes:
		var to := aim + (aim - eye).normalized() * 0.3
		var t := InteractionResolver.resolve_desktop(space, eye, to, _grabber)
		var took: Node3D = t.action_node if t != null else null
		var held: Node3D = InteractionResolver.held_pickable(took as XRToolsSnapZone) if took is XRToolsSnapZone else took
		var ok := held != null and held.has_meta(&"reach_want")
		all = all and ok
		hits += 1 if ok else 0
		if ok and quiet:
			continue
		print("[reach]   %s from %s -> %s (%s) %s" % [what, eye, _path(held), t.kind if t != null else "-", "OK" if ok else "MISS"])
		if not ok:
			print("[reach]     along the ray:%s" % _walk(space, eye, to, aim))
	if quiet:
		print("[reach]   %s: %d of %d rays take it" % [what, hits, eyes.size()])
	return all


## Every hit along the ray, with how far before `aim` (mm) and what the resolver makes of it.
func _walk(space: PhysicsDirectSpaceState3D, eye: Vector3, to: Vector3, aim: Vector3) -> String:
	var q := PhysicsRayQueryParameters3D.create(eye, to, InteractionResolver.QUERY_MASK)
	q.collide_with_areas = true
	var out := ""
	var ex: Array[RID] = []
	var raw := space.intersect_ray(q)
	while not raw.is_empty() and ex.size() < 14:
		var c := InteractionResolver._classify(raw, eye, _grabber)
		out += " | %s @%.1f [%s]" % [_path(raw.collider as Node),
			(eye.distance_to(aim) - eye.distance_to(raw.position)) * 1000.0, c.kind]
		ex.append(raw.rid)
		q.exclude = ex
		raw = space.intersect_ray(q)
	return out


## Press on `aim` from `eye` as the desktop hand does: resolve the target, then DesktopPickup._grab_target on it (what
## _try_grab does with a plain click). True when the thing marked `reach_want` ends up in the hand, out of its slot.
func _desk_grab(what: String, eye: Vector3, aim: Vector3, park: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var t := InteractionResolver.resolve_desktop(space, eye, aim + (aim - eye).normalized() * 0.3, _grabber)
	var rig := Node3D.new()
	add_child(rig)
	rig.look_at_from_position(eye, aim)
	var hand := Node3D.new()
	hand.set_script(load("res://Scripts/Desktop/desktop_pickup.gd"))
	rig.add_child(hand)
	await _frames(2)
	if t == null or not t.can_grab:
		_check(false, "%s: the press finds something to grab" % what)
		return false
	var want := InteractionResolver.held_pickable(t.action_node as XRToolsSnapZone) if t.action_node is XRToolsSnapZone \
		else t.action_node as XRToolsPickable
	var was := want.global_position if want != null else Vector3.ZERO
	hand.call("_grab_target", t.action_node)
	await _frames(20)
	var ok := want != null and want.has_meta(&"reach_want") and want.is_picked_up() \
		and want.get_picked_up_by() != null and want.get_picked_up_by().is_in_group("desktop_hand")
	print("[reach]   %s: the desktop hand holds %s, %.0f mm from where it lay" % [what, _path(want),
		want.global_position.distance_to(was) * 1000.0 if want != null else -1.0])
	_check(ok, "%s: a click takes it into the desktop hand" % what)
	# Carried to `park` in the hand, the eye stepping back with it, for the photograph (the hand is the probe's until
	# _clear frees it): let go where it was taken, its slot would take it straight back, and held within its slot's
	# reach it is drawn in the slot (the zone's preview).
	rig.global_position += park - was
	rig.add_to_group("spawned")
	await _frames(10)
	print("[reach]   %s: carried %.0f mm out" % [what, want.global_position.distance_to(was) * 1000.0 if want != null else -1.0])
	await _frames(3)
	return ok


func _path(n: Node) -> String:
	if n == null:
		return "-"
	var parts: Array[String] = []
	var x := n
	while x != null and x != self and parts.size() < 4:
		parts.push_front(str(x.name))
		x = x.get_parent()
	return "/".join(parts)


## Eye points round `aim` on the side `out` faces: straight on and tilted 35 deg four ways, 45 cm off.
func _eyes(aim: Vector3, out: Vector3) -> Array:
	var side := out.cross(Vector3.UP if absf(out.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(out).normalized()
	var eyes := [aim + out * 0.45]
	for axis: Vector3 in [side, -side, up, -up]:
		eyes.append(aim + out.rotated(axis.cross(out).normalized(), deg_to_rad(35.0)) * 0.45)
	return eyes


func _turbo() -> void:
	# Lying face down on a table, its back up, as it is when the cover is wanted.
	var sys := await _spawn("tg16", "xenu.turboexpress:hes_exp_01",
		Transform3D(Basis(Vector3.FORWARD, PI) * Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 0.02, 0)))
	var covers := CoverSlots.of(sys)
	var zone := covers.slot("turboexpress_battery_cover") if covers != null else null
	var lid := zone.picked_up_object as Node3D if zone != null else null
	_check(lid != null, "turbo: the battery cover is on")
	if lid == null:
		await _clear()
		return
	lid.set_meta(&"reach_want", true)
	var out := lid.global_basis.y.normalized()
	print("[reach] turbo cover at %s out %s" % [lid.global_position, out])
	var aim := lid.global_position
	_check(await _rays("turbo cover", aim, _eyes(aim, out)), "turbo: every ray at the cover takes the cover")
	_cam.look_at_from_position(sys.global_position + Vector3(0.12, 0.3, 0.22), sys.global_position)
	await _shot("turbo_cover_on")
	await _desk_grab("turbo cover", aim + out * 0.45, aim, sys.global_position + Vector3(0.12, 0.0, 0.0))
	_check(zone.picked_up_object == null, "turbo: the cover is off its slot")
	await _shot("turbo_cover_off")
	await _clear()


func _saturn() -> void:
	# Its back toward the camera, as one turns a console round to reach its rear.
	var sys := await _spawn("saturn", _saturn_model, Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
	var covers := CoverSlots.of(sys)
	var zone: XRToolsSnapZone = null
	if covers != null:
		for s: String in covers.sockets():
			print("[reach] saturn cover slot %s" % s)
			zone = covers.slot(s)
	var door := zone.picked_up_object as Node3D if zone != null else null
	var shell_door := sys.find_child("BatteryCover", true, false) as Node3D
	var aim: Vector3
	var out := -sys.global_basis.z
	if door != null:
		door.set_meta(&"reach_want", true)
		aim = door.global_position
		out = door.global_basis.y.normalized()
	elif shell_door != null:
		aim = (shell_door as MeshInstance3D).global_transform * (shell_door as MeshInstance3D).get_aabb().get_center()
	_check(door != null, "saturn: the battery door is a cover that comes off")
	_check(await _rays("saturn door", aim, _eyes(aim, out)), "saturn: every ray at the door takes the door")
	var eye := aim + out * 0.5 + Vector3(0.12, 0.16, 0.0)
	_cam.look_at_from_position(eye, aim + out * 0.08 + Vector3(0.04, 0.0, 0.0))
	await _shot("saturn_door_on")
	var card_zone := sys.find_child("MpegCardSocket", true, false) as XRToolsSnapZone
	_check(card_zone != null and not card_zone.enabled, "saturn: with the door on, the bay takes no card")
	if zone != null and door != null:
		await _desk_grab("saturn door", aim + out * 0.4 + Vector3(0.0, 0.15, 0.0), aim, aim + out * 0.16 + Vector3(0.07, -0.01, 0.0))
		_check(zone.picked_up_object == null, "saturn: the door is off its slot")
		await _frames(4)
		_check(card_zone != null and card_zone.enabled, "saturn: the door off, the card socket takes a card")
		await _shot("saturn_door_off")
	await _clear()


func _coleco() -> void:
	var sys := await _spawn("colecovision", "xenu.colecovision:console", Transform3D.IDENTITY)
	var rest := sys.find_child("PadRest1", true, false) as XRToolsSnapZone
	if rest == null or not ResourceLoader.exists(PAD_SCENE):
		_check(false, "coleco: a tray and the pad")
		await _clear()
		return
	for i in 2:
		var pad := (load(PAD_SCENE) as PackedScene).instantiate() as Node3D
		add_child(pad)
		pad.add_to_group("spawned")
		var z := sys.find_child("PadRest%d" % (i + 1), true, false) as XRToolsSnapZone
		pad.global_transform = z.global_transform
		z.pick_up_object(pad)
	await _frames(20)
	var pad1 := rest.picked_up_object as Node3D
	_check(pad1 != null, "coleco: the pad lies in the rear tray")
	if pad1 == null:
		await _clear()
		return
	pad1.set_meta(&"reach_want", true)
	# Over the pad's drawn top, a grid of aim points (its own frame: long along Z, keypad up +Y).
	var box := _drawn(pad1)
	var all := true
	for fx in [0.2, 0.5, 0.8]:
		for fz in [0.15, 0.4, 0.65, 0.9]:
			# Aimed at the pad's own top there: straight down onto it, its first own surface.
			var local := box.position + Vector3(box.size.x * fx, box.size.y + 0.05, box.size.z * fz)
			var aim := _surface_of(pad1, pad1.global_transform * local,
				pad1.global_transform * (local - Vector3(0.0, box.size.y + 0.05, 0.0)))
			if not aim.is_finite():
				continue
			# A seated player looks down into the well from in front, from the left end, and from low at a desk; one
			# stands over it.
			var eyes := [aim + Vector3(0.0, 0.45, 0.25), aim + Vector3(-0.25, 0.4, 0.2), aim + Vector3(0.0, 0.45, 0.0),
				aim + Vector3(0.15, 0.35, 0.3), aim + Vector3(-0.3, 0.3, 0.0), aim + Vector3(0.0, 0.25, 0.55),
				aim + Vector3(-0.1, 0.3, 0.6)]
			all = (await _rays("coleco pad %.1f/%.2f" % [fx, fz], aim, eyes, true)) and all
	_check(all, "coleco: every ray at the pad in the well takes the pad")
	_cam.look_at_from_position(sys.global_position + Vector3(-0.15, 0.45, 0.4), sys.global_position + Vector3(-0.05, 0.03, 0))
	await _shot("coleco_pads_in")
	var aim1 := pad1.global_transform * (box.get_center() + Vector3(0.0, box.size.y * 0.42, 0.0))
	await _desk_grab("coleco pad", aim1 + Vector3(0.0, 0.3, 0.5), aim1, rest.global_position + Vector3(0.0, 0.2, 0.14))
	_check(rest.picked_up_object == null, "coleco: the pad is out of its tray")
	_cam.look_at_from_position(sys.global_position + Vector3(-0.25, 0.6, 0.65), sys.global_position + Vector3(-0.06, 0.12, 0))
	await _shot("coleco_pad_out")
	await _clear()


## Where a ray from `from` to `to` first meets `node`'s own shapes, a millimetre in front of it, or INF.
func _surface_of(node: Node3D, from: Vector3, to: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to, InteractionResolver.QUERY_MASK)
	q.collide_with_areas = true
	var ex: Array[RID] = []
	for i in 16:
		q.exclude = ex
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			break
		var c := hit.collider as Node
		if c == node or node.is_ancestor_of(c):
			return (hit.position as Vector3) + (from - to).normalized() * 0.001
		ex.append(hit.rid)
	return Vector3.INF


## The bounds of what `node` draws, in its own frame.
func _drawn(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for n in node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var b := (node.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func _clear() -> void:
	for n in get_tree().get_nodes_in_group("spawned"):
		n.queue_free()
	await _frames(6)


func _stage() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.3, 0.31, 0.33)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.62)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, -30, 0)
	sun.light_energy = 1.8
	sun.shadow_enabled = true
	add_child(sun)
	_vp = SubViewport.new()
	_vp.size = Vector2i(640, 480)
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	_cam = Camera3D.new()
	_cam.fov = 35
	_cam.near = 0.005
	_vp.add_child(_cam)


func _check(ok: bool, what: String) -> void:
	print("[reach] %s: %s" % ["OK" if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _frames(k: int) -> void:
	for i in k:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	await _frames(8)
	var path := _out.path_join(shot_name + ".png")
	_vp.get_texture().get_image().save_png(path)
	print("[reach] wrote ", path)
