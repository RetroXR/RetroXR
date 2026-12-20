## TV remote self-tests — the RETRO XR handset's own keys, headless, with no core, ROM or headset.
##
##     "$godot" --headless --path RetroXR res://Tests/tv_remote_tests.tscn
##     "$godot" --headless --path RetroXR res://Tests/tv_remote_tests.tscn -- --only=ray/
##
## The remote is RetroXR-models' generic/tv-remote: 26 keys, each one of the grid's cells.
##
##   dress/   every model key is a VRButton wearing the key, the tip is on the model's IrTip;
##   shapes/  every shape is what is drawn, no margin: each key's is its own triangles, the
##            laser's the shell's, the body's the shell's hull;
##   ray/     the desktop ray at every key's face takes THAT key, from above and tilted; aimed
##            into the 2 mm gap between two keys, or at the shell, it takes no key (the control:
##            the 3 mm-padded box adopt_button used to give would have taken the gap);
##   touch/   a fingertip on a key is that key's and no other's (the ring's arcs overlap as boxes);
##   keys/    each key does its cell on a set, a VCR, a DVD player and a record player, nothing
##            where the grid would grey the cell or leave it out; PREV/NEXT are a DVD's chapters;
##   aim/     with no grid up, a key acts on what the window points at, and on nothing turned away;
##   press/   a clicked key (the laser and the desktop click are one path) sinks 1.5 mm into the remote along
##            its own -Z and comes back, every one of the 26 and no other with it, and does its cell;
##   poke/    a tracked fingertip (a real XRController3D on a registered tracker: VRButton's own touch path)
##            pushed into a key sinks it 1.5 mm, fires it once and no other key, and lets it back up, with the
##            remote lying on a table and held tilted in the other hand, whose thumb on a key presses nothing;
##   grid/    a cell pressed on the floating grid sinks the matching key on the remote for a moment;
##   stick/   the floating grid is OFF by default: held, the remote lights one of its own keys (the laser's hover
##            outline) and the holding hand's stick walks the light round the keys as they lie on the face, round
##            the ring before off it, past keys that do nothing on the aimed device; the stick's click holds the
##            lit key down and does its cell (a set's volume, a DVD's chapter and menu); a key the device has no
##            use for sinks and does nothing; the arrows and Enter do the same on desktop; switched on in the
##            remote's own menu the grid comes back, the stick and arrows walk it and no key is lit, and the
##            switch is kept in the app's preferences (the player's real file, restored byte for byte).
##   target/  a device the remote has never heard of (a mod's, built here) joins RemoteTarget and is aimed at;
##            its shared ids (POWER) take the handset's keys, a greyed cell and a cell it has not got do nothing,
##            its own remote_key_cell routes NEXT to a cell of its own id, a cell off the 3-column grid is left
##            out, an unknown glyph prints as its key, its face tints and its layout key rebuilds the grid; the
##            controls: the same node out of the group, and in the group without the methods, is no target.
##   bay/     the battery cover is a CoverSlots cover that is the model's own cover, taken by the desktop ray
##            from below; a remote fresh from the spawn menu has two AAA cells in BatteryAAA1/2, shut in
##            while the cover is on; off, the ray from below takes each cell (the shell's laser shape has no
##            cover in it); back on, they are shut in again; a restored remote seeds none.
##   receiver/ a device that names an IR receiver (remote_receiver) is aimed at THERE: pointed at its middle with
##            the window 27° off it takes nothing, pointed at the window takes it; a wall across the line to the
##            window (and not to the middle) blocks it; the window turned away takes nothing; the controls: the
##            same device naming none takes the middle; a device answering no remote_receiver is aimed at an
##            IrReceiver node under it (a GLB empty), live as it turns; the RETRO XR set, VCR, DVD, CD and cassette
##            decks carry one on their fronts facing out, and the record player none.
##   crowd/   a device among 300 other pointable bodies (a room's keys, which share its layer) is still found:
##            the aim walked a physics query capped at 64 shapes, and a room of five sets lost the sets past it.
extends "res://Tests/test_suite.gd"

const REMOTE := preload("res://Scenes/Objects/appliances/tv_remote.tscn")
const TV_SCENE := preload("res://Scenes/Objects/tv.tscn")
const VCR_SCENE := preload("res://Scenes/Objects/appliances/vcr_player.tscn")
const DVD_SCENE := preload("res://Scenes/Objects/appliances/dvd_player.tscn")
const RECORD_PLAYER := preload("res://Scenes/Objects/appliances/record_player.tscn")
const CD_SCENE := preload("res://Scenes/Objects/appliances/cd_player.tscn")
const CASSETTE_SCENE := preload("res://Scenes/Objects/appliances/cassette_player.tscn")

## Written out again here, not read from TVRemote.KEY_CELLS: a key wired to the wrong
## cell must fail against something it was not copied from.
const PRINTED := {
	"KeyPower": "power", "KeySource": "source", "KeyVolDown": "vol_down", "KeyMute": "mute",
	"KeyVolUp": "vol_up", "KeyChDown": "ch_down", "KeyChUp": "ch_up", "KeyAudioMode": "audio_mode",
	"KeyStereo3d": "stereo3d", "KeyAspect": "aspect", "KeyAudioOut": "audio_out", "KeyEject": "eject",
	"KeyPrev": "prev", "KeyPlayPause": "playpause", "KeyNext": "next", "KeyRew": "rew", "KeyStop": "stop",
	"KeyFf": "ff", "KeyUp": "up", "KeyDown": "down", "KeyLeft": "left", "KeyRight": "right", "KeyOk": "ok",
	"KeyMenu": "menu", "KeyAudio": "audio", "KeySubtitle": "subtitle",
}
## A tenth of a millimetre.
const TOLERANCE := 0.0001
## The keys' travel, written out (not TVRemote.KEY_TRAVEL): real rubber keys go 0.8-1.5 mm, these the long end.
const TRAVEL := 0.0015
const FINGER := &"tv_remote_test_finger"
const HOLDER := &"tv_remote_test_holder"

var _spawned: Array[Node] = []
var _hand: Node3D = null


func _ready() -> void:
	suite_tag = "remote"
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[remote] TIMEOUT")
		get_tree().quit(1))
	_run()


func _run() -> void:
	_hand = Node3D.new()
	add_child(_hand)
	for c: Array in [["dress/", _test_dress], ["shapes/", _test_shapes], ["ray/", _test_ray],
			["touch/", _test_touch], ["keys/", _test_keys], ["aim/", _test_aim], ["press/", _test_press],
			["bay/", _test_bay], ["poke/", _test_poke], ["grid/", _test_grid], ["stick/", _test_stick],
			["target/", _test_target], ["receiver/", _test_receiver], ["crowd/", _test_crowd]]:
		if _wanted(str(c[0])):
			await (c[1] as Callable).call()
			await _cleanup()
	_finish()


func _wanted(what: String) -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			return what.begins_with(arg.substr(7)) or arg.substr(7).begins_with(what)
	return true


func _remote(at := Vector3(0, 1, 0)) -> TVRemote:
	var r := REMOTE.instantiate() as TVRemote
	r.freeze = true
	r.position = at
	add_child(r)
	_spawned.append(r)
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	return r


func _spawn(scene: PackedScene, at: Vector3) -> Node3D:
	var n := scene.instantiate() as Node3D
	if n is RigidBody3D:
		(n as RigidBody3D).freeze = true
	n.position = at
	add_child(n)
	_spawned.append(n)
	await get_tree().process_frame
	return n


func _cap(b: VRButton) -> MeshInstance3D:
	return b.get_node("ButtonMesh") as MeshInstance3D


## The middle of a key's face in world space (a key's origin is its face's middle).
func _face(b: VRButton) -> Vector3:
	return _cap(b).global_transform.origin


func _faces_box(shape: Shape3D) -> AABB:
	var faces := (shape as ConcavePolygonShape3D).get_faces()
	var box := AABB(faces[0], Vector3.ZERO)
	for p in faces:
		box = box.expand(p)
	return box


func _same(a: AABB, b: AABB) -> bool:
	return a.position.distance_to(b.position) < TOLERANCE and a.end.distance_to(b.end) < TOLERANCE


# ── dress/ ────────────────────────────────────────────────────────────────────

func _test_dress() -> void:
	var r := await _remote()
	_eq(r.get_node("Keys").get_child_count(), 26, "dress/26 keys, one VRButton each")
	var missing: Array[String] = []
	for key: String in PRINTED:
		var b := r.key_button(key)
		var model_key := r.get_node("Model").call("part", key) as MeshInstance3D
		if b == null or model_key == null or _cap(b).mesh != model_key.mesh or not _cap(b).visible \
				or model_key.visible:
			missing.append(key)
	_ok(missing.is_empty(), "dress/every key wears the model's key, the model's own one hidden", str(missing))
	var tip := r.get_node("Tip") as Marker3D
	var want: Transform3D = r.get_node("Model").call("part_transform", "IrTip", r)
	_ok(tip.transform.is_equal_approx(want) and tip.position.distance_to(Vector3(0, 0.003, -0.1)) < TOLERANCE
		and tip.transform.basis.z.is_equal_approx(Vector3.BACK),
		"dress/the tip is on the model's IrTip, aiming along -Z", str(tip.transform))


# ── shapes/ ───────────────────────────────────────────────────────────────────

func _test_shapes() -> void:
	var r := await _remote()
	var model := r.get_node("Model") as ApplianceModel
	var except: Array[String] = ["BodyPrint"]
	except.append_array(PRINTED.keys())
	var drawn := ApplianceModel.node_bounds(model.levels[0], r, except)
	var body := (r.get_node("CollisionShape3D") as CollisionShape3D)
	var hull := body.shape as ConvexPolygonShape3D
	_ok(hull != null, "shapes/the body is a convex hull")
	if hull != null:
		var hb := AABB(hull.points[0], Vector3.ZERO)
		for p in hull.points:
			hb = hb.expand(p)
		_ok(_same(body.transform * hb, drawn), "shapes/the body's hull is the shell's bounds, no margin",
			"%s vs %s" % [body.transform * hb, drawn])
	var laser := r.get_node("PointerArea/CollisionShape3D") as CollisionShape3D
	_ok(laser.shape is ConcavePolygonShape3D and _same(laser.transform * _faces_box(laser.shape), drawn),
		"shapes/the laser's shape is the shell's own triangles")
	var padded: Array[String] = []
	for key: String in PRINTED:
		var b := r.key_button(key)
		var shape := b.get_node("CollisionShape3D") as CollisionShape3D
		if not shape.shape is ConcavePolygonShape3D \
				or not _same(shape.transform * _faces_box(shape.shape), _cap(b).transform * _cap(b).mesh.get_aabb()):
			padded.append(key)
	_ok(padded.is_empty(), "shapes/every key's shape is its own triangles, no margin", str(padded))


# ── ray/ ──────────────────────────────────────────────────────────────────────

func _resolve(from: Vector3, to: Vector3) -> InteractionTarget:
	return InteractionResolver.resolve_desktop(get_viewport().world_3d.direct_space_state, from, to, _hand)


## Desktop rays from 0.6 m at `at`: straight down onto the face, and tilted 30 degrees
## toward the window, the grip end and either side.
func _rays_at(r: TVRemote, at: Vector3) -> Array[InteractionTarget]:
	var out: Array[InteractionTarget] = []
	for d: Vector3 in [Vector3(0, 1, 0), Vector3(0, 0.866, -0.5), Vector3(0, 0.866, 0.5),
			Vector3(0.5, 0.866, 0), Vector3(-0.5, 0.866, 0)]:
		var dir := r.global_transform.basis * d
		out.append(_resolve(at + dir * 0.6, at - dir * 0.01))
	return out


func _test_ray() -> void:
	var r := await _remote()
	var blocked: Array[String] = []
	for key: String in PRINTED:
		var b := r.key_button(key)
		for t in _rays_at(r, _face(b) - r.global_transform.basis.y * 0.0002):
			if t.kind != InteractionTarget.KIND_BUTTON or t.action_node != b:
				blocked.append("%s (%s %s)" % [key, t.kind, t.action_node.name if t.action_node else "-"])
	_ok(blocked.is_empty(), "ray/every key's face takes that key, from above and tilted", ", ".join(blocked))
	# The control: the middle of the 2 mm gap between VOL - and MUTE takes no key. Each key's
	# box used to be 3 mm larger than the key, and that box reached 0.25 mm past this point.
	var mute := _face(r.key_button("KeyMute"))
	var gap := mute - r.global_transform.basis.x * 0.00725
	var t := _resolve(gap + Vector3.UP * 0.6, gap - Vector3.UP * 0.02)
	_ok(t.kind != InteractionTarget.KIND_BUTTON, "ray/the gap between two keys takes no key",
		"%s %s" % [t.kind, t.action_node.name if t.action_node else "-"])
	# …and the shell itself (RETRO XR, over the battery end) is the remote's, to pick up.
	var shell := r.global_transform * Vector3(0, 0.0112, 0.07)
	var s := _resolve(shell + Vector3.UP * 0.6, shell - Vector3.UP * 0.02)
	_ok(s.kind != InteractionTarget.KIND_BUTTON and s.action_node == r,
		"ray/the shell between the keys is the remote's", "%s %s" % [s.kind, s.action_node])


# ── touch/ ────────────────────────────────────────────────────────────────────

## A fingertip resting on one key's face (1 mm over it) is that key's, and every
## other key's gate refuses it — the ring's arcs and OK most of all, whose boxes overlap.
func _test_touch() -> void:
	var r := await _remote()
	var wrong: Array[String] = []
	for key: String in PRINTED:
		var tip := _face(r.key_button(key)) + r.global_transform.basis.y * 0.001
		for other: String in PRINTED:
			var takes: bool = r.key_button(other).press_gate.call(tip)
			if takes != (other == key):
				wrong.append("%s's face %s %s" % [key, "taken by" if takes else "refused by", other])
	_ok(wrong.is_empty(), "touch/a fingertip on a key is that key's alone", ", ".join(wrong))
	# Over the key and not on it: 5 mm up is a hover, not a press.
	var high := _face(r.key_button("KeyOk")) + r.global_transform.basis.y * 0.005
	_ok(not r.key_button("KeyOk").press_gate.call(high), "touch/5 mm over a key does not press it")


# ── keys/ ─────────────────────────────────────────────────────────────────────

func _test_keys() -> void:
	var r := await _remote()
	var tv := await _spawn(TV_SCENE, Vector3(3, 1, 0)) as RetroTV
	r._target = tv
	# A set: each of its keys acts on it; the transport keys are no keys of a set's.
	var on := tv.is_on()
	_eq(r.press_key("KeyPower"), "power", "keys/tv POWER is the set's power cell")
	_ok(tv.is_on() != on, "keys/tv POWER switched the set")
	var muted := tv.is_muted()
	_eq(r.press_key("KeyMute"), "mute", "keys/tv MUTE is the set's mute cell")
	_ok(tv.is_muted() != muted, "keys/tv MUTE muted the set")
	var wide := tv.widescreen
	_eq(r.press_key("KeyAspect"), "aspect", "keys/tv ASPECT is the set's aspect cell")
	_ok(tv.widescreen != wide, "keys/tv ASPECT changed the picture's shape")
	for key: String in ["KeyVolUp", "KeyVolDown", "KeySource", "KeyAudioMode", "KeyAudioOut"]:
		_eq(r.press_key(key), PRINTED[key], "keys/tv %s is its cell" % key)
	for key: String in ["KeyStop", "KeyPlayPause", "KeyEject", "KeyOk", "KeyMenu", "KeyPrev"]:
		_eq(r.press_key(key), "", "keys/tv %s does nothing to a set" % key)
	var vcr := await _spawn(VCR_SCENE, Vector3(5, 1, 0))
	r._target = vcr
	_eq(r.press_key("KeyStop"), "stop", "keys/vcr STOP")
	_eq(r.press_key("KeyFf"), "ff", "keys/vcr FF")
	_eq(r.press_key("KeyPrev"), "", "keys/vcr PREV is greyed on a tape")
	_eq(r.press_key("KeyEject"), "", "keys/vcr EJECT is greyed with no tape")
	_eq(r.press_key("KeyPower"), "", "keys/vcr POWER is no deck key")
	var dvd := await _spawn(DVD_SCENE, Vector3(7, 1, 0))
	r._target = dvd
	_eq(r.cell_for_key("KeyPrev"), "prev_ch", "keys/dvd PREV is the chapter key")
	_eq(r.cell_for_key("KeyNext"), "next_ch", "keys/dvd NEXT is the chapter key")
	_eq(r.press_key("KeyNext"), "next_ch", "keys/dvd NEXT skips a chapter")
	_eq(r.press_key("KeyUp"), "", "keys/dvd the ring is greyed outside a disc menu")
	_eq(r.press_key("KeyMenu"), "menu", "keys/dvd MENU is always live")
	r._target = dvd
	_ok(not dvd.has_media() and not bool(dvd.get("_tray_open")), "keys/dvd starts empty and shut")
	_eq(r.press_key("KeyEject"), "eject", "keys/dvd EJECT is live with no disc in (OPEN/CLOSE, as the front key)")
	await get_tree().create_timer(2.0).timeout
	_ok(bool(dvd.get("_tray_open")), "keys/dvd EJECT opened the empty tray")
	var rp := await _spawn(RECORD_PLAYER, Vector3(9, 1, 0))
	r._target = rp
	_eq(r.cell_for_key("KeyPrev"), "prev", "keys/record PREV is plain prev off a DVD")
	_eq(r.press_key("KeyStop"), "stop", "keys/record STOP")
	_eq(r.press_key("KeyFf"), "", "keys/record FF is greyed (a turntable has no scan)")
	_eq(r.press_key("KeyEject"), "", "keys/record EJECT is no key of a turntable's")
	_eq(r.press_key("KeyVolUp"), "", "keys/record VOL+ is no key of a turntable's (it has no knob)")
	# The CD player and cassette deck: EJECT is their open key, VOL-/VOL+ turn their own level knob (the CD's
	# PHONES LEVEL, the cassette's VOLUME) a step, which turns the cap and sets the deck's level.
	var x := 11.0
	for row: Array in [["cd", CD_SCENE, "phones_level"], ["cassette", CASSETTE_SCENE, "output_level"]]:
		var deck := await _spawn(row[1] as PackedScene, Vector3(x, 1, 0)) as RetroAudioPlayer
		x += 1.0
		r._target = deck
		var knob := deck.get_node("LevelKnob") as VRKnob
		var pivot := knob.get_node("KnobPivot") as Node3D
		knob.set_value(0.5)
		var turned := pivot.rotation.z
		_eq(r.press_key("KeyVolUp"), "vol_up", "keys/%s VOL+ is its cell" % row[0])
		await get_tree().create_timer(RetroAudioPlayer.REMOTE_KNOB_TURN_SEC + 0.1).timeout
		_ok(is_equal_approx(knob.get_value(), 0.5 + RetroAudioPlayer.REMOTE_VOLUME_STEP),
			"keys/%s VOL+ turned the knob up a step" % row[0], str(knob.get_value()))
		_ok(not is_equal_approx(pivot.rotation.z, turned), "keys/%s VOL+ turned the cap that is drawn" % row[0],
			"%.3f -> %.3f" % [turned, pivot.rotation.z])
		_ok(is_equal_approx(float(deck.get(row[2])), knob.get_value()),
			"keys/%s VOL+ set the deck's %s" % [row[0], row[2]], str(deck.get(row[2])))
		# The remote re-scans what it is aimed at as frames pass: aim it again after every wait.
		r._target = deck
		r.press_key("KeyVolDown")
		r.press_key("KeyVolDown")
		await get_tree().create_timer(RetroAudioPlayer.REMOTE_KNOB_TURN_SEC + 0.1).timeout
		_ok(is_equal_approx(knob.get_value(), 0.5 - RetroAudioPlayer.REMOTE_VOLUME_STEP),
			"keys/%s two VOL- while it turns step on from where it is going" % row[0], str(knob.get_value()))
		knob.set_value(1.0)
		r._target = deck
		_eq(r.press_key("KeyVolUp"), "", "keys/%s VOL+ is greyed with the knob all the way up" % row[0])
		var drawer := deck.get_node(("Tray" if row[0] == "cd" else "Door")) as DeckDrawer
		_ok(not drawer.is_open(), "keys/%s starts shut" % row[0])
		_eq(r.press_key("KeyEject"), "eject", "keys/%s EJECT is its cell" % row[0])
		_ok(drawer.is_open(), "keys/%s EJECT opened it" % row[0])
	var wrong: Array[String] = []
	for key: String in PRINTED:
		if r.cell_for_key(key) != PRINTED[key]:
			wrong.append(key)
	_ok(wrong.is_empty(), "keys/every key is the cell printed on it", str(wrong))
	r._target = null


# ── aim/ ──────────────────────────────────────────────────────────────────────

func _test_aim() -> void:
	# The remote at the origin points along -Z; the set stands 1.5 m off that way.
	var tv := await _spawn(TV_SCENE, Vector3(0, 1, -1.5)) as RetroTV
	var r := await _remote(Vector3(0, 1.1, 0))
	var on := tv.is_on()
	_eq(r.press_key("KeyPower"), "power", "aim/a key on a remote lying pointed at a set acts on it")
	_ok(tv.is_on() != on, "aim/…and the set switched")
	r.rotate_y(PI)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_eq(r.press_key("KeyPower"), "", "aim/turned away from it, the same key acts on nothing")
	# Desktop: aimed at the set, it asks to point at the spot looked at, keys up; not held, it asks nothing.
	_eq(r.desktop_aim_basis(), null, "aim/not held at a desk, it asks for no pose")
	r._desktop_held = true
	r._target = tv
	r._aim_point = tv.global_position
	var want: Variant = r.desktop_aim_basis()
	_ok(want is Basis and (-(want as Basis).z).dot((tv.global_position - r.global_position).normalized()) > cos(deg_to_rad(TVRemote.AIM_TILT_DEG + 0.5)),
		"aim/held at a desk and aimed at the set, it points its window at it (nose a little up)")
	_ok(want is Basis and (want as Basis).y.dot(Vector3.UP) > 0.75, "aim/…keys up, as a remote is held")
	r._target = null
	_eq(r.desktop_aim_basis(), null, "aim/aimed at nothing, it asks for no pose: it goes back to its own")
	r._desktop_held = false


# ── press/ ────────────────────────────────────────────────────────────────────

func _test_press() -> void:
	var tv := await _spawn(TV_SCENE, Vector3(0, 1, -1.5)) as RetroTV
	var r := await _remote(Vector3(0, 1.1, 0))
	var b := r.key_button("KeyMute")
	var rest := _cap(b).global_position
	var muted := tv.is_muted()
	var at := _face(b)
	b.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.PRESSED, null, b, at, at))
	var sunk := rest - _cap(b).global_position
	_ok(absf(sunk.length() - TRAVEL) < 0.00005 and sunk.normalized().dot(r.global_transform.basis.y) > 0.999,
		"press/a clicked key sinks 1.5 mm into the remote", str(sunk))
	_ok(tv.is_muted() != muted, "press/…and does its cell on the set it points at")
	b.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.RELEASED, null, b, at, at))
	_ok(_cap(b).global_position.distance_to(rest) < 0.00001, "press/let go, it comes back up")
	# Every key, each ring arc and OK on its own: down along its own -Z by the travel, no other cap moving.
	var wrong: Array[String] = []
	var rests := _cap_rests(r)
	for key: String in PRINTED:
		var k := r.key_button(key)
		var f := _face(k)
		k.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.PRESSED, null, k, f, f))
		var bad := _sunk_wrong(r, rests, key)
		k.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.RELEASED, null, k, f, f))
		if not bad.is_empty() or _cap(k).global_position.distance_to(rests[key]) > 0.00001:
			wrong.append("%s %s" % [key, bad])
	_ok(wrong.is_empty(), "press/every key sinks alone, along its own -Z, and comes back", ", ".join(wrong))


## Every key's cap position at rest.
func _cap_rests(r: TVRemote) -> Dictionary:
	var out := {}
	for key: String in PRINTED:
		out[key] = _cap(r.key_button(key)).global_position
	return out


## "" when `down` is sunk by the travel into the remote along its own -Z and every other cap is at rest; else what
## is wrong.
func _sunk_wrong(r: TVRemote, rests: Dictionary, down: String) -> String:
	var b := r.key_button(down)
	var sunk: Vector3 = rests[down] - _cap(b).global_position
	var out := b.global_transform.basis.z.normalized()
	if absf(sunk.length() - TRAVEL) > 0.00005 or sunk.normalized().dot(out) < 0.999 \
			or sunk.normalized().dot(r.global_transform.basis.y) < 0.999:
		return "sank %s" % sunk
	for key: String in PRINTED:
		if key != down and _cap(r.key_button(key)).global_position.distance_to(rests[key]) > 0.00001:
			return "%s moved too" % key
	return ""


# ── bay/ ──────────────────────────────────────────────────────────────────────

## The desktop ray from 0.6 m below the remote straight up at `at`.
func _from_below(r: TVRemote, at: Vector3) -> InteractionTarget:
	var up := r.global_transform.basis.y
	return _resolve(at - up * 0.6, at + up * 0.005)


func _test_bay() -> void:
	var r := await _remote()
	for i in 4:
		await get_tree().process_frame
	var covers := CoverSlots.of(r)
	var zone := covers.slot(TVRemote.BATTERY_COVER) if covers else null
	_ok(zone != null and r.battery_cover_on(), "bay/the battery cover is on, in its CoverSlots slot")
	if zone == null:
		return
	var cover := zone.picked_up_object as PortCover
	var model := r.get_node("Model") as ApplianceModel
	var part := model.part("BatteryCover") as MeshInstance3D
	var drawn := part.global_transform * part.get_aabb()
	var worn := cover.get_node_or_null("Shell/" + String(part.name)) as MeshInstance3D if cover else null
	if worn == null and cover != null and cover.has_node("Shell"):
		worn = cover.get_node("Shell").get_child(0) as MeshInstance3D
	_ok(worn != null and _same(worn.global_transform * worn.get_aabb(), drawn) and not part.visible,
		"bay/the cover wears the model's cover, where the model has it, and the model's own is hidden",
		"%s vs %s" % [worn.global_transform * worn.get_aabb() if worn else AABB(), drawn])
	var hidden := true
	for p in model.parts("BatteryCover"):
		hidden = hidden and not p.visible
	_ok(hidden, "bay/no level draws a cover of its own (the slot's cover is drawn at every distance)")
	var t := _from_below(r, drawn.get_center())
	_ok(t.kind == InteractionTarget.KIND_SNAP_PICKABLE and t.highlight_node == cover,
		"bay/the desktop ray from below takes the cover", "%s %s" % [t.kind, t.highlight_node])
	var slots := CellSlots.of(r)
	var cells := slots.cells() if slots else {}
	var seated: Array[String] = []
	for seat: String in ["BatteryAAA1", "BatteryAAA2"]:
		var rec: Variant = cells.get(seat)
		var cell := (rec as Array)[0] as BatteryCell if rec is Array else null
		var marker := model.part(seat)
		if cell != null and cell.size == "AAA" and marker != null 				and cell.global_position.distance_to(marker.global_position) < 0.0005 and not cell.enabled:
			seated.append(seat)
	_eq(seated.size(), 2, "bay/two AAA cells are in BatteryAAA1 and 2, on their markers, shut in by the cover")
	# Off: the bay opens.
	zone.drop_object()
	cover.global_position += Vector3(0.3, 0, 0)
	for i in 4:
		await get_tree().physics_frame
	_ok(not r.battery_cover_on(), "bay/the cover comes off")
	var taken: Array[String] = []
	for seat: String in cells:
		var cell := (cells[seat] as Array)[0] as BatteryCell
		var c := _from_below(r, cell.global_position)
		if cell.enabled and c.kind == InteractionTarget.KIND_SNAP_PICKABLE and c.highlight_node == cell:
			taken.append(seat)
	_eq(taken.size(), 2, "bay/with the cover off, the ray from below takes each cell")
	# The remote's own laser shape is open over the bay: from below, between the cells, it is first met at the
	# divider's foot 6 mm in, not at the plane the cover closed (the shell's triangles with the cover in them).
	var laser := r.get_node("PointerArea") as CollisionObject3D
	var up := r.global_transform.basis.y
	var mid := drawn.get_center()
	var q := PhysicsRayQueryParameters3D.create(mid - up * 0.6, mid + up * 0.03, laser.collision_layer)
	q.collide_with_areas = false
	var ex: Array[RID] = []
	var depth := -1.0
	for k in 6:
		q.exclude = ex
		var h := get_viewport().world_3d.direct_space_state.intersect_ray(q)
		if h.is_empty():
			break
		if h.collider == laser:
			depth = (h.position - mid).dot(up)
			break
		ex.append(h.rid)
	_ok(depth > 0.004, "bay/with the cover off, the remote's laser shape is open over the bay",
		"met %.1f mm in" % (depth * 1000.0))
	# Back on: shut in again.
	zone.pick_up_object(cover)
	for i in 4:
		await get_tree().physics_frame
	var shut := 0
	for seat: String in cells:
		if not ((cells[seat] as Array)[0] as BatteryCell).enabled:
			shut += 1
	_ok(r.battery_cover_on() and shut == 2, "bay/the cover goes back on and the cells are shut in again")
	# A restored remote's cells are its save's: it seeds none.
	var restored := REMOTE.instantiate() as TVRemote
	restored.freeze = true
	restored.position = Vector3(0.5, 1, 0)
	restored.set_meta(CoverSlots.RESTORING, true)
	add_child(restored)
	_spawned.append(restored)
	for i in 4:
		await get_tree().process_frame
	var none := CellSlots.of(restored)
	_ok(none != null and none.seats().size() == 2 and none.cells().is_empty(),
		"bay/a restored remote has its two seats and seeds no cells")


# ── poke/ ─────────────────────────────────────────────────────────────────────

## A tracked hand: an XRController3D on a tracker of our own, its PokeTip at the controller's origin. Made before
## a remote, so its keys find it as they gather their controllers. `holding` gives it a pickup holding that object.
func _tracked_hand(tracker_name: StringName, holding: Node3D = null) -> XRPositionalTracker:
	var tr := XRPositionalTracker.new()
	tr.name = tracker_name
	tr.type = XRServer.TRACKER_CONTROLLER
	XRServer.add_tracker(tr)
	var origin := get_node_or_null("TestOrigin") as XROrigin3D
	if origin == null:
		origin = XROrigin3D.new()
		origin.name = "TestOrigin"
		add_child(origin)
	var ctrl := XRController3D.new()
	ctrl.name = String(tracker_name)
	ctrl.tracker = tracker_name
	origin.add_child(ctrl)
	var tip := Node3D.new()
	tip.name = "PokeTip"
	ctrl.add_child(tip)
	if holding != null:
		var pickup := Node.new()
		pickup.set_script(_holding_script())
		pickup.name = "FunctionPickup"
		pickup.set("picked_up_object", holding)
		ctrl.add_child(pickup)
	_place(tr, Vector3(0, 3, 0))
	return tr


## A stand-in for XRToolsFunctionPickup: all PokeTip asks of one is what it holds.
func _holding_script() -> GDScript:
	var gs := GDScript.new()
	gs.source_code = "extends Node\nvar picked_up_object: Node3D = null\n"
	gs.reload()
	return gs


func _place(tr: XRPositionalTracker, at: Vector3) -> void:
	tr.set_pose(&"default", Transform3D(Basis(), at), Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)


func _drop_hands() -> void:
	for t: StringName in [FINGER, HOLDER]:
		var tr := XRServer.get_tracker(t)
		if tr != null:
			XRServer.remove_tracker(tr)
	var origin := get_node_or_null("TestOrigin")
	if origin:
		remove_child(origin)
		origin.free()


func _ticks(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Push the fingertip into each of `keys` along the face's normal and out again, a few frames each step, and check
## each sank by the travel, fired once and nothing else fired, and came back up.
func _poke_keys(r: TVRemote, finger: XRPositionalTracker, keys: Array, label: String) -> void:
	var fired := {}
	for key: String in PRINTED:
		fired[key] = 0
		r.key_button(key).button_pressed.connect(func() -> void: fired[key] += 1)
	var rests := _cap_rests(r)
	var wrong: Array[String] = []
	var out := r.global_transform.basis.y.normalized()
	for key: String in keys:
		var b := r.key_button(key)
		var face: Vector3 = rests[key]
		for k in fired:
			fired[k] = 0
		for d: float in [0.03, 0.012, 0.004, 0.001, -TRAVEL, -TRAVEL, -TRAVEL]:
			_place(finger, face + out * d)
			await _ticks(2)
		var bad := _sunk_wrong(r, rests, key)
		var others := 0
		for k in fired:
			if k != key:
				others += int(fired[k])
		var once := int(fired[key])
		for d: float in [0.002, 0.012, 0.03]:
			_place(finger, face + out * d)
			await _ticks(2)
		if not bad.is_empty() or once != 1 or others != 0 \
				or _cap(b).global_position.distance_to(rests[key]) > 0.00001:
			wrong.append("%s (%s, fired %d, others %d)" % [key, bad, once, others])
	_ok(wrong.is_empty(), "poke/%s: each key sinks 1.5 mm under the fingertip, fires once, alone, and comes back up"
		% label, ", ".join(wrong))


func _test_poke() -> void:
	var finger := _tracked_hand(FINGER)
	# Lying on a table, keys up: every key.
	var r := await _remote(Vector3(0, 1, 0))
	await _ticks(2)
	await _poke_keys(r, finger, PRINTED.keys(), "lying on a table")
	# Held in the other hand, tilted the way a hand holds one, its thumb resting on STOP.
	var held := REMOTE.instantiate() as TVRemote
	var holder := _tracked_hand(HOLDER, held)
	held.freeze = true
	held.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(28), deg_to_rad(-15), deg_to_rad(12))),
		Vector3(0.6, 1.2, 0.2))
	add_child(held)
	_spawned.append(held)
	await _ticks(4)
	var holder_ctrl := get_node("TestOrigin/" + String(HOLDER)) as XRController3D
	held._holding_ctrl = holder_ctrl
	var stop := held.key_button("KeyStop")
	var stop_fired := [0]
	stop.button_pressed.connect(func() -> void: stop_fired[0] += 1)
	_place(holder, _face(stop) - held.global_transform.basis.y * 0.001)
	await _ticks(3)
	_ok(holder_ctrl.get_is_active() and stop_fired[0] == 0 and not stop.is_held(),
		"poke/the hand holding the remote presses nothing, its thumb on STOP")
	_place(holder, Vector3(0.6, 3, 0.2))
	await _ticks(2)
	await _poke_keys(held, finger, ["KeyPower", "KeyMute", "KeyUp", "KeyOk", "KeyLeft", "KeyMenu", "KeySubtitle"],
		"held tilted in the other hand")
	held._holding_ctrl = null
	_drop_hands()


# ── grid/ ─────────────────────────────────────────────────────────────────────

func _test_grid() -> void:
	var tv := await _spawn(TV_SCENE, Vector3(0, 1, -1.5)) as RetroTV
	var r := await _remote(Vector3(0, 1.1, 0))
	r._target = tv
	r._rebuild_grid()
	var rests := _cap_rests(r)
	var cell := -1
	for i in r._cells.size():
		if str(r._cells[i]["id"]) == "mute":
			cell = i
	_ok(cell >= 0, "grid/the set's grid has a MUTE cell")
	if cell < 0:
		return
	var muted := tv.is_muted()
	r._selection = cell
	r._activate_selected()
	_ok(tv.is_muted() != muted and _sunk_wrong(r, rests, "KeyMute").is_empty(),
		"grid/MUTE pressed on the grid mutes the set and sinks the remote's MUTE key, alone",
		_sunk_wrong(r, rests, "KeyMute"))
	await get_tree().create_timer(0.25).timeout
	_ok(_cap(r.key_button("KeyMute")).global_position.distance_to(rests["KeyMute"]) < 0.00001,
		"grid/…and lets it back up")
	# On a DVD player the grid's PREV is the chapter cell; it is still the remote's PREV that sinks.
	var dvd := await _spawn(DVD_SCENE, Vector3(1.5, 1, -1.5))
	r._target = dvd
	r._flash_key("prev_ch")
	_ok(_sunk_wrong(r, rests, "KeyPrev").is_empty(), "grid/the DVD's chapter cell sinks the remote's PREV key",
		_sunk_wrong(r, rests, "KeyPrev"))
	await get_tree().create_timer(0.25).timeout


# ── stick/ ────────────────────────────────────────────────────────────────────

## Which key is lit (VRButton.is_selected), "" none, "+" more than one.
func _lit(r: TVRemote) -> String:
	var out := ""
	for key: String in PRINTED:
		if r.key_button(key).is_selected():
			out = key if out.is_empty() else "+"
	return out


## From `start`, one step of the stick `dir` (x right, y towards the window): where the light lands.
func _step(r: TVRemote, start: String, dir: Vector2) -> String:
	r._key_sel = start
	r.move_key(dir)
	return r.selected_key()


func _test_stick() -> void:
	var was: int = AppPrefs._remote_button_menu
	var fresh: Node = (load("res://Scripts/Data/app_prefs.gd") as GDScript).new()
	_eq(fresh.get("remote_button_menu"), not MenuStyle.is_vr_mode(),
		"stick/never chosen, the floating button menu is on at a desk and off in a headset")
	_ok(not fresh.call("_prefs_dict").has("remote_button_menu_choice"),
		"stick/…and an automatic setting is not saved as a choice")
	fresh.set("remote_button_menu", false)
	_eq(fresh.get("remote_button_menu"), false, "stick/chosen off, it stays off at a desk")
	_eq(fresh.call("_prefs_dict").get("remote_button_menu_choice"), false, "stick/…and that choice is saved")
	fresh.free()
	AppPrefs.remote_button_menu = false
	# The set 1.5 m off along the remote's -Z, a DVD player far off to the side for the second target.
	var tv := await _spawn(TV_SCENE, Vector3(0, 1, -1.5)) as RetroTV
	var dvd := await _spawn(DVD_SCENE, Vector3(6, 1, 6)) as DVDPlayer
	var r := REMOTE.instantiate() as TVRemote
	var holder := _tracked_hand(HOLDER, r)
	r.freeze = true
	r.position = Vector3(0, 1.1, 0)
	add_child(r)
	_spawned.append(r)
	await _ticks(3)
	var hand := get_node("TestOrigin/" + String(HOLDER)) as XRController3D
	r._holding_ctrl = hand
	await _ticks(3)
	_ok(r._target == tv and not r._menu.visible and _lit(r) == "KeyOk",
		"stick/held at a set: no floating menu, and the remote's OK key is lit",
		"target %s, menu %s, lit %s" % [r._target, r._menu.visible, _lit(r)])

	var ok_outline := r.key_button("KeyOk").get("_outline") as Node3D
	var up_outline := r.key_button("KeyUp").get("_outline") as Node3D
	_ok(ok_outline != null and ok_outline.visible and up_outline != null and not up_outline.visible,
		"stick/the lit key wears the laser's hover outline, and the next key none")
	# Where the stick goes, with nothing aimed at (every key as good as another).
	var aimed: Node3D = r._target
	r._target = null
	_eq(_step(r, "KeyOk", Vector2(0, 1)), "KeyUp", "stick/from OK, up is the ring's up arc")
	_eq(_step(r, "KeyOk", Vector2(-1, 0)), "KeyLeft", "stick/from OK, left is the left arc")
	_eq(_step(r, "KeyUp", Vector2(-1, 0)), "KeyLeft", "stick/from the up arc, left goes round the ring (not to REW)")
	_eq(_step(r, "KeyLeft", Vector2(1, 0)), "KeyOk", "stick/from the left arc, right is OK")
	_eq(_step(r, "KeyUp", Vector2(0, 1)), "KeyStop", "stick/from the up arc, up leaves the ring for STOP")
	_eq(_step(r, "KeyDown", Vector2(0, -1)), "KeyAudio", "stick/from the down arc, down leaves it for AUDIO")
	_eq(_step(r, "KeyMute", Vector2(-1, 0)), "KeyVolDown", "stick/from MUTE, left is VOL-")
	_eq(_step(r, "KeyPlayPause", Vector2(0, 1)), "KeyEject", "stick/from PLAY/PAUSE, up is EJECT")
	_eq(_step(r, "KeyPower", Vector2(0, 1)), "KeyPower", "stick/from POWER, up goes nowhere (no wrapping round)")
	_eq(_step(r, "KeyAspect", Vector2(0, -1)), "KeyPrev", "stick/aimed at nothing, down from ASPECT is PREV, down its column")
	# Aimed at the set, every key below ASPECT does nothing to it: the light stays.
	r._target = aimed
	_eq(_step(r, "KeyAspect", Vector2(0, -1)), "KeyAspect",
		"stick/aimed at a set, down from ASPECT passes the keys it has no use for (none left: it stays)")
	_eq(_step(r, "KeyAspect", Vector2(0, 1)), "KeyAudioMode", "stick/aimed at a set, up from ASPECT is SPEAKER")
	# CH- does nothing to a set that is not on its tuner: up from SPEAKER passes it for VOL-.
	_ok(not r.key_live("KeyChDown"), "stick/(the set is not on its tuner: CH- is greyed)")
	_eq(_step(r, "KeyAudioMode", Vector2(0, 1)), "KeyVolDown", "stick/…so up from SPEAKER passes CH- for VOL-")

	# The holding hand's stick: pushed up and let go, the light moves one key, and the light moves with it.
	r._key_sel = "KeyAudioMode"
	await _ticks(2)
	holder.set_input("primary", Vector2(0, 1))
	await _ticks(2)
	holder.set_input("primary", Vector2.ZERO)
	await _ticks(2)
	holder.set_input("primary", Vector2(1, 0))
	await _ticks(2)
	holder.set_input("primary", Vector2.ZERO)
	await _ticks(2)
	_ok(r.selected_key() == "KeyMute" and _lit(r) == "KeyMute",
		"stick/the holding hand's stick, up then right from SPEAKER: VOL- then MUTE, the key lit", _lit(r))

	# Its click on VOL-: the set's volume goes one step down, the key sinks while the click is held, alone.
	r._key_sel = "KeyVolDown"
	await _ticks(2)
	var rests := _cap_rests(r)
	var vol := tv.volume()
	holder.set_input("primary_click", 1.0)
	await _ticks(3)
	_ok(is_equal_approx(tv.volume(), vol - 0.05) and _sunk_wrong(r, rests, "KeyVolDown").is_empty(),
		"stick/the stick's click on VOL- turns the set down one step and sinks VOL-, alone",
		"volume %.2f -> %.2f, %s" % [vol, tv.volume(), _sunk_wrong(r, rests, "KeyVolDown")])
	await _ticks(10)
	_ok(is_equal_approx(tv.volume(), vol - 0.05) and _sunk_wrong(r, rests, "KeyVolDown").is_empty(),
		"stick/…held, it stays down and fires once")
	holder.set_input("primary_click", 0.0)
	await get_tree().create_timer(0.25).timeout
	_ok(_cap(r.key_button("KeyVolDown")).global_position.distance_to(rests["KeyVolDown"]) < 0.00001,
		"stick/…let go, it comes back up")

	# A key the set has no use for: it sinks (it is a key) and does nothing.
	r._key_sel = "KeyStop"
	_eq(r.key_press_down(), "", "stick/STOP clicked at a set does nothing")
	_ok(_sunk_wrong(r, rests, "KeyStop").is_empty(), "stick/…but the key still goes down", _sunk_wrong(r, rests, "KeyStop"))
	r.key_press_up()
	await get_tree().create_timer(0.25).timeout

	# At a DVD player: PREV is its chapter key, MENU its menu.
	r._target = dvd
	r._rebuild_grid()
	r._key_sel = "KeyPrev"
	_eq(r.key_press_down(), "prev_ch", "stick/at a DVD player the stick's click on PREV is the chapter key")
	r.key_press_up()
	r._key_sel = "KeyMenu"
	_eq(r.key_press_down(), "menu", "stick/…and on MENU its menu")
	r.key_press_up()
	await get_tree().create_timer(0.25).timeout
	r._target = tv
	r._rebuild_grid()

	# Desktop: the arrows walk the light, Enter holds the lit key down.
	r._holding_ctrl = null
	r._desktop_held = true
	r._key_sel = "KeyMute"
	r._unhandled_input(_key(KEY_RIGHT, true))
	_eq(r.selected_key(), "KeyVolUp", "stick/desktop: the right arrow walks the light (MUTE to VOL+)")
	r._key_sel = "KeyMute"
	var muted := tv.is_muted()
	r._unhandled_input(_key(KEY_ENTER, true))
	_ok(tv.is_muted() != muted and _sunk_wrong(r, rests, "KeyMute").is_empty(),
		"stick/desktop: Enter on MUTE mutes the set and sinks MUTE", _sunk_wrong(r, rests, "KeyMute"))
	r._unhandled_input(_key(KEY_ENTER, false))
	await get_tree().create_timer(0.25).timeout
	r._desktop_held = false
	r._holding_ctrl = hand

	# The remote's own menu switches the grid back on: shown at the set, no key lit, the stick walks the grid.
	var prefs_bytes := FileAccess.get_file_as_bytes(AppPrefs.PREFS_PATH)
	var had_prefs := FileAccess.file_exists(AppPrefs.PREFS_PATH)
	var row: Dictionary = r.options_choices()[0]
	_ok(int(row["selected"]) == 0 and (row["items"] as Array).size() == 2,
		"stick/the remote's menu offers the floating button menu, showing off")
	r.options_choose(0, 1)
	_ok(AppPrefs.remote_button_menu and bool(JsonStore.read_dict(AppPrefs.PREFS_PATH).get("remote_button_menu_choice", false)),
		"stick/switched on there, it is kept in the app's preferences")
	r._target = tv
	r._rebuild_grid()
	await _ticks(3)
	_ok(r._menu.visible and _lit(r).is_empty(), "stick/…and the floating menu is back at the set, no key lit",
		"menu %s, lit %s" % [r._menu.visible, _lit(r)])
	var sel_before: int = r._selection
	var key_before := r.selected_key()
	holder.set_input("primary", Vector2(0, -1))
	await _ticks(2)
	holder.set_input("primary", Vector2.ZERO)
	await _ticks(2)
	_ok(r._selection != sel_before and r.selected_key() == key_before,
		"stick/…where the stick walks the grid and not the keys", "cell %d -> %d" % [sel_before, r._selection])
	r.options_choose(0, 0)
	await _ticks(3)
	_ok(not r._menu.visible and not _lit(r).is_empty(), "stick/switched off again: no menu, a key lit")

	# Let go: no key lit.
	r._holding_ctrl = null
	await _ticks(2)
	_eq(_lit(r), "", "stick/let go, no key is lit")
	if had_prefs:
		var f := FileAccess.open(AppPrefs.PREFS_PATH, FileAccess.WRITE)
		f.store_buffer(prefs_bytes)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(AppPrefs.PREFS_PATH))
	AppPrefs._remote_button_menu = was
	_drop_hands()


func _key(code: Key, down: bool) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	return e


# ── target/ ───────────────────────────────────────────────────────────────────

## What a mod's object would be: a Node3D with a pointable body, joined in _init.
class ModDevice extends Node3D:
	var pressed: Array[String] = []
	var on := false
	var extra := false
	## Its IR receiver in its own frame; null names none.
	var rx_local: Variant = null

	func _init(join := true) -> void:
		if join:
			RemoteTarget.join(self)
		var body := StaticBody3D.new()
		body.name = "PointerArea"
		body.collision_layer = 1 << 20
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.3, 0.3, 0.3)
		shape.shape = box
		body.add_child(shape)
		add_child(body)

	func remote_layout() -> Array:
		var cells: Array = [
			{"id": "power", "glyph": "power", "col": 0, "row": 0, "span": 3},
			{"id": "fan", "text": "FAN", "col": 0, "row": 1},
			{"id": "stop", "glyph": "stop", "col": 1, "row": 1},
			{"id": "odd", "glyph": "no_such_glyph", "col": 2, "row": 1},
			{"id": "wide", "text": "X", "col": 2, "row": 2, "span": 2},
		]
		if extra:
			cells.append({"id": "boost", "text": "B", "col": 0, "row": 3})
		return cells

	func remote_cell_enabled(id: String) -> bool:
		return id != "stop"

	func remote_cell_face(id: String) -> Dictionary:
		return {"tint": RemoteTarget.TINT_ON} if id == "power" and on else {}

	func remote_key_cell(cell: String) -> String:
		return "fan" if cell == "next" else cell

	func remote_layout_key() -> Variant:
		return extra

	func remote_activate(id: String) -> void:
		pressed.append(id)

	func remote_receiver() -> Variant:
		return null if rx_local == null else global_transform * (rx_local as Transform3D)


## A device that answers no remote_receiver: its window is an IrReceiver node nested in a
## "model", the way a GLB empty lands, 0.7 m right of its middle on its front.
class MarkedDevice extends Node3D:
	func _init() -> void:
		RemoteTarget.join(self)
		var body := StaticBody3D.new()
		body.name = "PointerArea"
		body.collision_layer = 1 << 20
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.3, 0.3, 0.3)
		shape.shape = box
		body.add_child(shape)
		add_child(body)
		var model := Node3D.new()
		model.name = "Model"
		add_child(model)
		var rx := Node3D.new()
		rx.name = "IrReceiver"
		rx.position = Vector3(0.7, 0, 0.15)
		model.add_child(rx)

	func remote_layout() -> Array:
		return [{"id": "power", "glyph": "power", "col": 0, "row": 0, "span": 3}]

	func remote_activate(_id: String) -> void:
		pass


func _test_target() -> void:
	var dev := ModDevice.new()
	dev.position = Vector3(0, 1, -1.5)
	add_child(dev)
	_spawned.append(dev)
	var r := await _remote(Vector3(0, 1.1, 0))
	await get_tree().physics_frame
	_ok(RemoteTarget.of(dev.get_node("PointerArea")) == dev, "target/its pointable body walks up to the device")
	_eq(r.press_key("KeyPower"), "power", "target/POWER aimed at a mod device is its power cell")
	_eq(str(dev.pressed), str(["power"]), "target/…and the device was told")
	_eq(r.press_key("KeyStop"), "", "target/a cell it greys does nothing")
	_eq(r.press_key("KeyEject"), "", "target/a key it has no cell for does nothing")
	_eq(r.press_key("KeyNext"), "fan", "target/its remote_key_cell routes NEXT to a cell of its own")
	_eq(str(dev.pressed), str(["power", "fan"]), "target/…and only those two reached it")
	# The grid, as the floating menu builds it.
	r._target = dev
	r._rebuild_grid()
	var ids: Array[String] = []
	var texts := {}
	for c: Dictionary in r._cells:
		ids.append(str(c["id"]))
		texts[str(c["id"])] = (c["label"] as Label3D).text
	_eq(str(ids), str(["power", "fan", "stop", "odd"]), "target/the grid is its layout, the cell off the grid left out")
	_eq(str(texts.get("fan", "")), "FAN", "target/a text cell prints its text")
	_eq(str(texts.get("odd", "")), "no_such_glyph", "target/an unknown glyph prints as its key")
	dev.on = true
	r._selection = 1
	r._refresh_states()
	_ok((r._cells[0]["label"] as Label3D).modulate == RemoteTarget.TINT_ON, "target/its face tints the power cell")
	_ok(not bool(r._cells[2]["enabled"]), "target/the greyed cell is disabled on the grid")
	r._activate_selected()
	_eq(dev.pressed.back(), "fan", "target/the grid's selected cell is pressed on it")
	dev.extra = true
	r._refresh_states()
	_ok(r._cells.size() == 5 and str(r._cells[4]["id"]) == "boost",
		"target/a changed layout key rebuilds the grid", str(r._cells.size()))
	r._target = null
	# Controls: the same device with the same methods out of the group, and a node in the group without them.
	var loose := ModDevice.new(false)
	add_child(loose)
	_spawned.append(loose)
	_ok(RemoteTarget.of(loose.get_node("PointerArea")) == null, "target/out of the group it is no target")
	var bare := Node3D.new()
	RemoteTarget.join(bare)
	var body := StaticBody3D.new()
	bare.add_child(body)
	add_child(bare)
	_spawned.append(bare)
	_ok(RemoteTarget.of(body) == null, "target/in the group without the methods it is no target")


# ── crowd/ ────────────────────────────────────────────────────────────────────

func _test_crowd() -> void:
	# 300 pointable bodies that are no device, round the remote, nearer than the device it points at.
	var crowd := Node3D.new()
	add_child(crowd)
	_spawned.append(crowd)
	for i in 300:
		var body := StaticBody3D.new()
		body.collision_layer = 1 << 20
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.01, 0.01, 0.01)
		shape.shape = box
		body.add_child(shape)
		body.position = Vector3(0.4 + 0.02 * (i % 20), 1 + 0.02 * (i / 20), -0.3)
		crowd.add_child(body)
	var dev := ModDevice.new()
	dev.position = Vector3(0, 1, -3)
	add_child(dev)
	_spawned.append(dev)
	var r := await _remote(Vector3(0, 1.1, 0))
	await get_tree().physics_frame
	_eq(r.press_key("KeyPower"), "power", "crowd/a device behind 300 other pointable bodies is still aimed at")
	r.rotate_y(PI)
	await get_tree().physics_frame
	_eq(r.press_key("KeyPower"), "", "crowd/…and turned away, nothing (control)")


# ── receiver/ ─────────────────────────────────────────────────────────────────

func _test_receiver() -> void:
	# The device 1.5 m down the remote's -Z; its window 0.7 m to its right on its front face,
	# 27° off the line to its middle (the cone is 20°).
	var dev := ModDevice.new()
	dev.position = Vector3(0, 1, -1.5)
	add_child(dev)
	_spawned.append(dev)
	var r := await _remote(Vector3(0, 1.1, 0))
	await get_tree().physics_frame
	_eq(r.press_key("KeyPower"), "power", "receiver/naming none, aimed at its middle it takes the device (control)")
	dev.rx_local = Transform3D(Basis.IDENTITY, Vector3(0.7, 0, 0.15))
	var window := (RemoteTarget.receiver(dev) as Transform3D).origin
	_ok(window.is_equal_approx(Vector3(0.7, 1, -1.35)), "receiver/RemoteTarget.receiver is the device's world pose", str(window))
	_eq(r.press_key("KeyPower"), "", "receiver/aimed at its middle with the window 27° off, nothing")
	r.look_at(window, Vector3.UP)
	await get_tree().physics_frame
	_eq(r.press_key("KeyPower"), "power", "receiver/aimed at the window it takes the device")
	# A wall (layer 1) across the line to the window, clear of the line to the middle.
	var from := r.get_node("Tip").global_position as Vector3
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.12, 0.12, 0.04)
	shape.shape = box
	wall.add_child(shape)
	wall.position = from.lerp(window, 0.8)
	add_child(wall)
	_spawned.append(wall)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_eq(r.press_key("KeyPower"), "", "receiver/a wall across the line to the window blocks it")
	wall.position += Vector3(0, 2, 0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_eq(r.press_key("KeyPower"), "power", "receiver/…and moved off the line, the window is reached again")
	# The window turned to face away: the remote is behind it.
	dev.rx_local = Transform3D(Basis(Vector3.UP, PI), Vector3(0.7, 0, 0.15))
	_eq(r.press_key("KeyPower"), "", "receiver/the window facing away takes nothing")
	# A device with no remote_receiver: an IrReceiver node under it is the window.
	dev.rx_local = null
	var marked := MarkedDevice.new()
	marked.position = Vector3(0, 1, -1.5)
	add_child(marked)
	_spawned.append(marked)
	dev.position += Vector3(0, -50, 0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var mw: Variant = RemoteTarget.receiver(marked)
	_ok(mw is Transform3D and (mw as Transform3D).origin.is_equal_approx(window),
		"receiver/an IrReceiver node under a device is its window", str(mw))
	_eq(r.press_key("KeyPower"), "power", "receiver/…and a remote aimed at it takes the device")
	marked.get_node("Model/IrReceiver").basis = Basis(Vector3.UP, PI)
	_eq(r.press_key("KeyPower"), "", "receiver/…turned away, nothing (the cached node is the live one)")
	# The RETRO XR set and decks carry their windows in their models (IrReceiver), on the front, facing out;
	# the record player has none and is aimed at in its middle.
	var stock := await _spawn(TV_SCENE, Vector3(4, 1, 0)) as RetroTV
	_ok(stock.remote_receiver() == null, "receiver/the bare stock body (no cabinet model) names none: its middle")
	var x := 5.0
	for row: Array in [["the RETRO XR set", TV_SCENE], ["the VCR", VCR_SCENE], ["the DVD player", DVD_SCENE],
			["the CD player", CD_SCENE], ["the cassette deck", CASSETTE_SCENE]]:
		var d: Node3D
		if row[1] == TV_SCENE:
			var set_ := TV_SCENE.instantiate() as RetroTV
			set_.tv_model = "retroxr_crt"
			set_.freeze = true
			set_.position = Vector3(x, 1, 0)
			add_child(set_)
			_spawned.append(set_)
			await get_tree().process_frame
			d = set_
		else:
			d = await _spawn(row[1] as PackedScene, Vector3(x, 1, 0))
		x += 1.0
		var w: Variant = RemoteTarget.receiver(d)
		if not w is Transform3D:
			_ok(false, "receiver/%s names its IR window" % row[0])
			continue
		var wt := w as Transform3D
		var local := d.to_local(wt.origin)
		_ok(wt.basis.z.normalized().dot(d.global_basis.z.normalized()) > 0.999 and local.z > 0.05,
			"receiver/%s names its IR window, on its front facing out" % row[0], "%s %s" % [local, wt.basis.z])
	var rp := await _spawn(RECORD_PLAYER, Vector3(x, 1, 0))
	_ok(RemoteTarget.receiver(rp) == null, "receiver/the record player names none: its middle, as before")


## remove_child then free, as deck_tests does: a set's or deck's audio emitter still
## alive at quit segfaults the exit.
func _cleanup() -> void:
	# What a remote put in the room, its battery cover and the two cells it came with, goes first and at the
	# frame's end: their slots still have deferred calls queued for them.
	for n in get_tree().get_nodes_in_group("spawned"):
		if n is BatteryCell or n is PortCover:
			n.queue_free()
	for i in 3:
		await get_tree().process_frame
	for n in _spawned:
		if not is_instance_valid(n):
			continue
		var parent := n.get_parent()
		if parent:
			parent.remove_child(n)
		n.free()
	_spawned.clear()
	for i in 3:
		await get_tree().process_frame
