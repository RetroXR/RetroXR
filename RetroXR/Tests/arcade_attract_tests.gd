## Arcade attract self-tests -- a switched-on cabinet that shows its game instead of running it.
## Headless: no core, no ROM, no VLC, no headset.
##
##     "$godot" --headless --path RetroXR res://Tests/arcade_attract_tests.tscn
##     "$godot" --headless --path RetroXR res://Tests/arcade_attract_tests.tscn -- --only=use
##
## Exits 0 when everything passes, 1 otherwise.
##
## What a headless run cannot show is the picture and the sound, so none of this proves them:
## DevTools/models/arcade_attract_probe (windowed) is the picture, and a headset the cost.
##
## Groups:
##   rules/    the pure half: when a cabinet attracts, what is in view, who gets a video, how far is heard
##   players/  only a cabinet with a place has a video player; it is paused, then closed, when the place goes
##   media/    the video -> title -> wheel -> cover chain, read from a scratch ROM folder
##   state/    a built cabinet: switched on it shows the game and runs no core; off it behaves as always
##   screen/   the glass takes the attract picture at the picture's own shape
##   use/      a coin, a panel, a gun or pad in hand each start the game, once; the coin counts in it
##   coins/    coins the game cannot count yet are held (lamp), go in when it is up or on START, come back on RETURN
##   service/  TEST or SERVICE pressed while the cabinet only shows its game start it as a coin does, and the press waits for the game
##   idle/     nobody at the cabinet puts the core away; somebody there, or a coin, keeps it
##   leave/    the board pulled, the power button and the cabinet's own override end the attract
##   dirs/      the folders a system's games live under, from one listing of the ROM root that notices a change
##   search/    the attract's media is looked for on a worker, and an answer nobody waits for any more is dropped
##   media_ask/ a cabinet with a game and no video asks the scraper (through its group) for that game only
##   keep/     the cabinet's override is saved when set and left out when it follows the global option
##   switch/   with the option on the power button is a latched ON / OFF switch, left ON it is saved and found on again
##   panel/    the System tab's row, shown for a cabinet only
extends "res://Tests/test_suite.gd"

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const MODEL_ID := "arcade_cabinet_generic"
const TEST_SYSTEM := "__attract_selftest"
const ROM := "/tmp/attract_test_board.zip"

var _only := ""
var _spawned: Array[Node] = []
var _pref_before := false


## A pad or gun for the idle and grab cases: it says whether a hand has it, and where its holster is.
class StubPad extends Node3D:
	var held := false
	var captive_well: Object = null

	func is_picked_up() -> bool:
		return held


## A holster that holds whatever it is told to.
class StubWell extends RefCounted:
	var picked_up_object: Object = null


func _ready() -> void:
	suite_tag = "attract"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[attract] TIMED OUT")
		get_tree().quit(1))
	_pref_before = AppPrefs.arcade_attract_mode
	await _run()
	AppPrefs.arcade_attract_mode = _pref_before
	ArcadeAttract.test_still.clear()
	_remove_tree(RomLibrary.rom_dir_for_system(TEST_SYSTEM))
	_finish()


func _want(group: String) -> bool:
	return _only.is_empty() or _only == group


func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _run() -> void:
	if _want("rules"):
		_group_rules()
	if _want("players"):
		await _group_players()
	if _want("media"):
		_group_media()
	if _want("dirs"):
		await _group_dirs()
	if _want("search"):
		await _group_search()
	if _want("state"):
		await _group_state()
	if _want("screen"):
		await _group_screen()
	if _want("use"):
		await _group_use()
	if _want("coins"):
		await _group_coins()
	if _want("service"):
		await _group_service()
	if _want("idle"):
		await _group_idle()
	if _want("leave"):
		await _group_leave()
	if _want("fail"):
		await _group_fail()
	if _want("media_ask"):
		await _group_media_ask()
	if _want("keep"):
		await _group_keep()
	if _want("switch"):
		await _group_switch()
	if _want("panel"):
		await _group_panel()


# ── fixtures ────────────────────────────────────────────────────────────────

func _remove_tree(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	d.list_dir_begin()
	var name := d.get_next()
	while not name.is_empty():
		var full := path.path_join(name)
		if d.current_is_dir():
			_remove_tree(full)
		else:
			DirAccess.remove_absolute(full)
		name = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(path)


func _touch(path: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("x")
	f.close()


func _png(path: String, color: Color = Color(1, 0, 0)) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var img := Image.create(8, 6, false, Image.FORMAT_RGBA8)
	img.fill(color)
	img.save_png(path)


## The colour of a still (each folder's picture is painted its own colour), or clear for none.
func _still_color(systemid: String, rom: String) -> Color:
	var tex := ArcadeAttract.load_still(systemid, rom)
	return tex.get_image().get_pixel(0, 0) if tex != null else Color(0, 0, 0, 0)


func _cabinet(wake: bool = true) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.model_id = MODEL_ID
	sys.systemid = "arcade"
	sys.position = Vector3(_spawned.size() * 2.0, 0, 0)
	sys.freeze = true
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	await _wait(6)
	return sys


## A cabinet with a board in its bay, the way the room has one.
func _cabinet_with_board(rom: String = ROM) -> RetroSystem:
	var sys := await _cabinet()
	var model := sys.get_model() as RetroSystemModelArcadeCabinet
	model.set_lid_angle_deg(90.0)
	var cart := CART_SCENE.instantiate() as Node3D
	cart.systemid = "arcade"
	cart.rom_path = rom
	cart.position = Vector3(0, 3, 0)
	cart.freeze = true
	add_child(cart)
	_spawned.append(cart)
	await _wait(8)
	_slot_of(sys).pick_up_object(cart)
	await _wait(6)
	return sys


func _slot_of(sys: RetroSystem) -> XRToolsSnapZone:
	var bay := sys.get_bay()
	return bay.slot if bay != null else sys.get_node("CartridgeSlot") as XRToolsSnapZone


func _clear() -> void:
	for n in _spawned:
		if is_instance_valid(n):
			n.queue_free()
	for bay in get_tree().get_nodes_in_group(ArcadeBayUnit.GROUP):
		bay.queue_free()
	_spawned.clear()
	await _wait(6)


## Switch the option on (without saving it) and a cabinet on: it should now be attracting.
func _attracting_cabinet() -> RetroSystem:
	AppPrefs.arcade_attract_mode = true
	var sys := await _cabinet_with_board()
	# A made-up ROM makes the core refuse it a moment after the start, and the refusal powers the machine
	# off: that is the machine's business, and not what these cases are about.
	sys._libretro.content_load_failed.disconnect(sys._on_content_load_failed)
	# And a suite has no core installed: the use of the cabinet that starts the game starts a stand-in, so
	# what follows a start is the same here as on a machine with the arcade cores.
	sys.core_start_stand_in = func() -> void: pass
	sys.power_on()
	return sys


## Did the coin bit reach the core on `port` in what the input last sent?
func _coin_sent(input: ArcadeInput, port: int) -> bool:
	return (int(input.last_sent.get(port, 0)) & (1 << ArcadeProfiles.COIN_BIT)) != 0


# ── rules ───────────────────────────────────────────────────────────────────

func _group_rules() -> void:
	var F := ArcadeAttract.OVERRIDE_FOLLOW
	var ON := ArcadeAttract.OVERRIDE_ON
	var OFF := ArcadeAttract.OVERRIDE_OFF
	_ok(ArcadeAttract.effective_pref(false, F) == false and ArcadeAttract.effective_pref(true, F) == true,
		"rules: a cabinet that follows the global option does as it says")
	_ok(ArcadeAttract.effective_pref(false, ON) and not ArcadeAttract.effective_pref(true, OFF),
		"rules: its own override beats the global option, either way")
	# wanted(pref, override, has_game, external, netplay)
	_ok(not ArcadeAttract.wanted(false, F, true, false, false), "rules: with the option off, a cabinet runs its game as ever")
	_ok(ArcadeAttract.wanted(true, F, true, false, false), "rules: on, with a game in it, it attracts")
	_ok(not ArcadeAttract.wanted(true, F, false, false, false), "rules: with no game or bay there is nothing to show")
	_ok(not ArcadeAttract.wanted(true, F, true, true, false), "rules: a console cabled to the A/V input owns the screen")
	_ok(not ArcadeAttract.wanted(true, F, true, false, true), "rules: a netplay session runs the real core")
	_ok(ArcadeAttract.wanted(false, ON, true, false, false), "rules: forced on, it attracts with the global option off")
	_ok(not ArcadeAttract.wanted(true, OFF, true, false, false), "rules: forced off, it does not")
	_ok(not ArcadeAttract.wanted(false, ON, false, false, false), "rules: and forced on still needs a game")

	# In view. A desktop camera: 70 deg up and down, 16:9. A headset eye: wide and not symmetric (Quest 3 is
	# about 110 deg across and 96 up and down, an eye turned a few degrees outward).
	var size := ArcadeAttract.GLASS_SIZE
	var desk := Projection.create_perspective(70.0, 16.0 / 9.0, 0.05, 100.0)
	var n := 0.05
	var hmd := Projection.create_frustum(-1.33 * n, 1.0 * n, -0.95 * n, 1.05 * n, n, 100.0)    # an eye: -53 to +45 deg across
	var eye := Transform3D.IDENTITY
	var ahead := Transform3D(Basis.IDENTITY, Vector3(0, 0, -2))
	_ok(ArcadeAttract.screen_in_view([{"xf": eye, "proj": desk}], ahead, size), "rules: a screen straight ahead is in view")
	_ok(not ArcadeAttract.screen_in_view([{"xf": eye, "proj": desk}], Transform3D(Basis.IDENTITY, Vector3(0, 0, 2)), size),
		"rules: one behind the head is not")
	_ok(not ArcadeAttract.screen_in_view([{"xf": eye, "proj": desk}], Transform3D(Basis.IDENTITY, Vector3(8, 0, -2)), size),
		"rules: one far off to the side is not")
	_ok(not ArcadeAttract.screen_in_view([{"xf": eye, "proj": desk}], Transform3D(Basis.IDENTITY, Vector3(0, 8, -2)), size),
		"rules: nor one far above")
	# The point of reading the real projection: 50 deg to the side is outside a narrow view and inside a
	# headset eye, whose field of view is the runtime's and not a number of ours.
	var wide := Transform3D(Basis.IDENTITY, Vector3(-3.6, 0, -3.0))                  # 50 deg to the left
	var narrow := Projection.create_perspective(40.0, 16.0 / 9.0, 0.05, 100.0)       # a 40 deg desktop view
	_ok(not ArcadeAttract.screen_in_view([{"xf": eye, "proj": narrow}], wide, size),
		"rules: 50 deg to the side is outside a narrow desktop view")
	_ok(ArcadeAttract.screen_in_view([{"xf": eye, "proj": hmd}], wide, size),
		"rules: and inside a headset eye, which sees that far across")
	var past := Transform3D(Basis.IDENTITY, Vector3(-6.0, 0, -3.0))                  # 63 deg left: past the eye's -53
	_ok(not ArcadeAttract.screen_in_view([{"xf": eye, "proj": hmd}], past, size),
		"rules: but not past the eye's own edge")
	# Two eyes: seen by either counts. The right eye turned outward sees what the left does not.
	var left := {"xf": Transform3D(Basis(Vector3.UP, deg_to_rad(4.0)), Vector3(-0.032, 0, 0)), "proj": hmd}
	var right := {"xf": Transform3D(Basis(Vector3.UP, deg_to_rad(-4.0)), Vector3(0.032, 0, 0)), "proj": hmd}
	var far_right := Transform3D(Basis.IDENTITY, Vector3(3.6, 0, -3.0))              # 50 deg to the right
	_ok(ArcadeAttract.screen_in_view([left, right], far_right, size) \
		and ArcadeAttract.screen_in_view([right], far_right, size) \
		and not ArcadeAttract.screen_in_view([left], far_right, size),
		"rules: with two eyes a screen only the outer eye reaches is in view")
	# A rectangle, not a point: through a 10 deg view at 2 m the glass is wider than the picture, so every
	# corner is outside it and the centre is inside; a corner test would call it unseen.
	var tiny := Projection.create_perspective(10.0, 1.0, 0.05, 100.0)
	_ok(ArcadeAttract.screen_in_view([{"xf": eye, "proj": tiny}], ahead, size),
		"rules: a glass wider than the picture, every corner outside it, is in view")
	# Its centre 18% past the picture's edge (past the margin), the glass's near side only 8% past it.
	var edge_x := 2.0 * tan(deg_to_rad(35.0)) * 16.0 / 9.0
	var half_out := Transform3D(Basis.IDENTITY, Vector3(edge_x * 1.18, 0, -2.0))
	_ok(ArcadeAttract.screen_in_view([{"xf": eye, "proj": desk}], half_out, size),
		"rules: a screen whose centre is out of the picture but whose glass reaches it counts")
	_ok(not ArcadeAttract.screen_in_view([{"xf": eye, "proj": desk}], Transform3D(Basis.IDENTITY, Vector3(edge_x * 1.6, 0, -2.0)), size),
		"rules: and one wholly past the edge does not")
	# Facing away is not the glass, however centred.
	var turned := Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -2))
	_ok(not ArcadeAttract.screen_in_view([{"xf": eye, "proj": desk}], turned, size),
		"rules: a screen facing away is not in view, however centred")
	_ok(ArcadeAttract.screen_in_view([{"xf": eye, "proj": desk}], Transform3D(Basis.IDENTITY, Vector3(0.0, 0, -0.1)), size),
		"rules: and one right at the face still is")
	# Against the plain way, corner by corner: a thousand glasses about a head, the same answer for each.
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261231
	var wrong := 0
	var in_view := 0
	for i in 1000:
		var way := Basis.from_euler(Vector3(rng.randf_range(-1.2, 1.2), rng.randf_range(-PI, PI), rng.randf_range(-0.4, 0.4)))
		var glass := Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-PI, PI), 0.0)),
			way * Vector3(0, 0, -rng.randf_range(0.05, 6.0)) + Vector3(3, 1.6, -2))
		var eyes: Array = []
		for side: float in [-1.0, 1.0]:
			eyes.append({"xf": Transform3D(Basis(Vector3.UP, 0.7 - side * 0.07), Vector3(3, 1.6, -2) + Vector3(side * 0.032, 0, 0)), "proj": hmd})
		var want := _plain_in_view(eyes, glass, size)
		in_view += int(want)
		wrong += int(ArcadeAttract.screen_in_view(eyes, glass, size) != want)
	_ok(wrong == 0 and in_view > 100 and in_view < 900, "rules: a thousand glasses judged as corner by corner (%d differ, %d in view)" % [wrong, in_view])
	_ok(not ArcadeAttract.screen_in_view([], ahead, size), "rules: with nothing to look through, nothing is seen (the cabinet decides what that means)")

	# Who gets a video: the nearest, ties to the lower index.
	var picked := ArcadeAttract.pick_budget(PackedFloat32Array([5.0, 1.0, 9.0, 2.0]), 2)
	_ok(picked.size() == 2 and picked.has(1) and picked.has(3), "rules: the two nearest cabinets get the video (%s)" % str(picked))
	_ok(ArcadeAttract.pick_budget(PackedFloat32Array([3.0, 3.0, 3.0]), 1) == PackedInt32Array([0]),
		"rules: a tie goes to the lower index, so it does not flicker")
	_ok(ArcadeAttract.pick_budget(PackedFloat32Array([1.0]), 4).size() == 1 and ArcadeAttract.pick_budget(PackedFloat32Array(), 4).is_empty(),
		"rules: a budget larger than the room hands out what there is")
	_ok(ArcadeAttract.pick_budget(PackedFloat32Array([1.0, 2.0]), 0).is_empty(), "rules: a budget of none hands out none")
	var choice := AppPrefs.arcade_attract_videos
	AppPrefs.arcade_attract_videos = AppPrefs.ATTRACT_NO_LIMIT
	var crowd := PackedFloat32Array()
	crowd.resize(200)
	crowd.fill(2.0)
	var every: Array = []
	every.resize(200)
	every.fill(true)
	_ok(ArcadeAttract.plan(crowd, every, every, ArcadeAttract.video_cap(), 4).size() == 200, "rules: with no limit, every cabinet in view plays")
	AppPrefs.arcade_attract_videos = 2
	_ok(ArcadeAttract.video_cap() == 2, "rules: the player's number is the number")
	AppPrefs.arcade_attract_videos = 0
	_ok(ArcadeAttract.video_cap() == 0, "rules: and none is none, not no limit")
	AppPrefs.arcade_attract_videos = choice

	# What is typed in the menu's number fields.
	var view: GDScript = load("res://Scripts/UI/spawn_menu/views/options_view.gd")
	_ok(view.parse_limit("", 0) == AppPrefs.ATTRACT_NO_LIMIT and view.limit_text(AppPrefs.ATTRACT_NO_LIMIT) == "", "rules: an empty field is no limit, and no limit an empty field")
	_ok(view.parse_limit("12", 0) == 12 and view.parse_limit("0", 0) == 0, "rules: a typed number is that number, and 0 videos is none, not no limit")
	_ok(view.parse_limit("0", 1) == 1 and view.parse_limit("99999", 0) == AppPrefs.ATTRACT_MOST, "rules: a number out of reach is the nearest one that is not")

	# How near one must be to play at all, by the player's own limit.
	_ok(ArcadeAttract.in_range(500.0, AppPrefs.ATTRACT_NO_LIMIT, false), "rules: with no limit set, a cabinet plays from any distance")
	_ok(ArcadeAttract.in_range(3.0, 3.0, false) and not ArcadeAttract.in_range(3.1, 3.0, false), "rules: with a limit, only within it")
	_ok(ArcadeAttract.in_range(3.1, 3.0, true) and not ArcadeAttract.in_range(3.0 + ArcadeAttract.RANGE_SLACK + 0.1, 3.0, true),
		"rules: one that plays keeps on a little past the limit, so a step at the edge does not stop it")

	# How far a cabinet counts as being: the one looked at beats a nearer one at the edge of the view.
	_ok(ArcadeAttract.weight(3.0, 1.0, false) == 3.0, "rules: a cabinet straight ahead is as far as it is")
	_ok(ArcadeAttract.weight(3.0, 1.0, false) < ArcadeAttract.weight(2.4, cos(deg_to_rad(50.0)), false),
		"rules: one looked at from 3 m goes before one 2.4 m off at the edge of the view")
	_ok(ArcadeAttract.weight(1.0, cos(deg_to_rad(50.0)), false) < ArcadeAttract.weight(3.0, 1.0, false),
		"rules: but not before one right beside the player")
	_ok(ArcadeAttract.weight(3.2, 1.0, true) < ArcadeAttract.weight(3.0, 1.0, false) \
		and ArcadeAttract.weight(5.0, 1.0, true) > ArcadeAttract.weight(3.0, 1.0, false),
		"rules: the one that plays keeps its place against one about as near, not against one much nearer")

	# The plan: every cabinet in view plays, whatever its distance; those out of view play only while heard.
	# Seven cabinets in a row, as in the room: the player looks at four of them, three are behind or aside.
	var d7 := PackedFloat32Array([3.0, 3.2, 3.5, 4.0, 5.0, 6.0, 20.0])
	var v7: Array = [true, true, true, true, false, false, false]
	var s7: Array = [false, false, false, false, false, false, true]
	var all := ArcadeAttract.plan(d7, v7, s7, 16, 4)
	_ok(all.has(0) and all.has(1) and all.has(2) and all.has(3),
		"rules: every screen that is in view plays (%s)" % str(all))
	_ok(all.has(4) and all.has(5), "rules: and those out of view but heard keep playing for their sound")
	_ok(not all.has(6), "rules: one out of view and out of hearing does not")
	_ok(all.size() == 6, "rules: six play, none of the four in view left on its still")
	# Fewer places than cabinets: those in view first, the nearest of them, and nothing for the ones only heard.
	var capped := ArcadeAttract.plan(d7, v7, s7, 3, 1)
	_ok(capped == PackedInt32Array([0, 1, 2]), "rules: three places go to the three nearest in view, and no more than three play (%s)" % str(capped))
	var turned_away := ArcadeAttract.plan(d7, [false, false, false, false, false, false, false], s7, 3, 1)
	_ok(turned_away == PackedInt32Array([0]), "rules: with the back to them only the nearest is kept for its sound (%s)" % str(turned_away))
	var one_seen := ArcadeAttract.plan(d7, [false, false, false, true, false, false, false], s7, 3, 1)
	_ok(one_seen == PackedInt32Array([3, 0]), "rules: a place left over goes to one that is heard (%s)" % str(one_seen))
	var behind := ArcadeAttract.plan(d7, v7, s7, 3, 1, [true, false, false, false, false, false, false])
	_ok(behind == PackedInt32Array([1, 2, 3]), "rules: a nearer one with something in front of it comes after those in plain sight (%s)" % str(behind))
	var behind_room := ArcadeAttract.plan(d7, v7, s7, 5, 1, [true, false, false, false, false, false, false])
	_ok(behind_room == PackedInt32Array([1, 2, 3, 0, 4]), "rules: but plays where there is a place left, before one only heard (%s)" % str(behind_room))
	_ok(ArcadeAttract.plan(d7, v7, s7, 0, 1).is_empty(), "rules: with no places at all, none plays, heard or seen")
	# A place is not lost to a glance: 0, 1 and 2 play, the plan would have 0, 1 and 3, then 2 again.
	var w4 := PackedFloat32Array([1.0, 2.0, 3.0, 2.5])
	var playing4: Array = [true, true, true, false]
	var stay4: Array = [true, true, true, true]
	var lost4 := PackedInt64Array([0, 0, 0, 0])
	var hold_ms := ArcadeAttract.HOLD_MSEC
	_ok(ArcadeAttract.keep_places(PackedInt32Array([0, 1, 3]), w4, playing4, stay4, lost4, 1000, 3) == PackedInt32Array([0, 1, 2])
		and lost4[2] == 1000, "rules: one that plays keeps its place at first, and the next one waits")
	ArcadeAttract.keep_places(PackedInt32Array([0, 1, 2]), w4, playing4, stay4, lost4, 2000, 3)
	_ok(lost4[2] == 0, "rules: with its place back the wait begins anew")
	ArcadeAttract.keep_places(PackedInt32Array([0, 1, 3]), w4, playing4, stay4, lost4, 3000, 3)
	_ok(ArcadeAttract.keep_places(PackedInt32Array([0, 1, 3]), w4, playing4, stay4, lost4, 2999 + hold_ms, 3) == PackedInt32Array([0, 1, 2])
		and ArcadeAttract.keep_places(PackedInt32Array([0, 1, 3]), w4, playing4, stay4, lost4, 3000 + hold_ms, 3) == PackedInt32Array([0, 1, 3]),
		"rules: and it is over once the other has been ahead for the whole of it")
	lost4.fill(0)
	_ok(ArcadeAttract.keep_places(PackedInt32Array([0, 1, 3]), w4, playing4, stay4, lost4, 1000, 4) == PackedInt32Array([0, 1, 3, 2]), "rules: with room for both, both play")
	lost4.fill(0)
	_ok(ArcadeAttract.keep_places(PackedInt32Array([0]), w4, playing4, stay4, lost4, 1000, 1) == PackedInt32Array([0]), "rules: a limit turned down counts at once")
	lost4.fill(0)
	_ok(ArcadeAttract.keep_places(PackedInt32Array([0, 1]), w4, playing4, [true, true, false, true], lost4, 1000, 3) == PackedInt32Array([0, 1]),
		"rules: so does walking out of its range")
	# In view and past hearing: seen, so it plays (silently).
	var far_seen := ArcadeAttract.plan(PackedFloat32Array([30.0]), [true], [true], 16, 4)
	_ok(far_seen == PackedInt32Array([0]), "rules: a far screen that is in view still plays")
	_ok(ArcadeAttract.plan(PackedFloat32Array(), [], [], 16, 4).is_empty(), "rules: no cabinets, nothing to play")

	_ok(ArcadeAttract.VIDEO_VOLUME >= 50 and ArcadeAttract.VIDEO_VOLUME <= 85,
		"rules: the attract video plays a touch under its own level, so it does not cover the cabinets that are running (%d%%)" % ArcadeAttract.VIDEO_VOLUME)
	_ok(ArcadeAttract.audio_tier(1.0) == ArcadeAttract.Tier.NEAR and ArcadeAttract.audio_tier(ArcadeAttract.MAX_AUDIO - 0.5) == ArcadeAttract.Tier.NEAR,
		"rules: within hearing the sound is served in full, at every distance (no gulps)")
	_ok(ArcadeAttract.audio_tier(ArcadeAttract.MAX_AUDIO) == ArcadeAttract.Tier.SILENT and ArcadeAttract.audio_tier(100.0) == ArcadeAttract.Tier.SILENT,
		"rules: past hearing it is not served at all")
	_ok(ArcadeAttract.audio_tier(ArcadeAttract.MAX_AUDIO - 0.5, true) == ArcadeAttract.Tier.SILENT
		and ArcadeAttract.audio_tier(ArcadeAttract.MAX_AUDIO - ArcadeAttract.AUDIO_HYSTERESIS - 0.1, true) == ArcadeAttract.Tier.NEAR,
		"rules: a cabinet at the edge of hearing comes back a metre inside, not with every step")

	# Who is at the cabinet: a pad in a hand, not in its holster.
	var pad := StubPad.new()
	_ok(not ArcadeInput.held_by_hand(pad), "rules: a pad nobody holds is nobody's")
	pad.held = true
	_ok(ArcadeInput.held_by_hand(pad), "rules: a pad in a hand is somebody's")
	var well := StubWell.new()
	pad.captive_well = well
	well.picked_up_object = pad
	_ok(not ArcadeInput.held_by_hand(pad), "rules: a gun lying in its holster is picked up by the zone, not by a hand")
	well.picked_up_object = null
	_ok(ArcadeInput.held_by_hand(pad), "rules: and out of it, in a hand, it is")
	pad.free()


# ── players ─────────────────────────────────────────────────────────────────

## A stand-in for VlcPlayer that counts what is asked of it.
class StubPlayer extends RefCounted:
	signal finished
	static var made := 0
	static var opened := 0
	static var closed := 0
	static var refuse := false
	## How long an open takes, on its worker.
	static var slow_msec := 0
	## Two workers count at once: a bare += loses one now and then.
	static var counting := Mutex.new()
	var paused := false
	var options := PackedStringArray()
	var decodes := true

	func set_video_enabled(on: bool) -> void: decodes = on
	func warm_up() -> void: pass
	func set_media_options(o: PackedStringArray) -> void: options = o
	func open(_p: String, _dvd: bool) -> bool:
		if slow_msec > 0:
			OS.delay_msec(slow_msec)
		counting.lock()
		opened += 1
		counting.unlock()
		return not refuse
	func set_volume(_v: int) -> void: pass
	func play() -> void: pass
	func set_paused(p: bool) -> void: paused = p
	func shutdown() -> void:
		counting.lock()
		closed += 1
		counting.unlock()
	func get_frame_count() -> int: return 0
	func get_shown_count() -> int: return 0
	func get_texture() -> Texture2D: return null
	func update_frame() -> void: pass
	func read_audio(_n: int) -> PackedVector2Array: return PackedVector2Array()


class StubHost extends Node3D:
	var rom_path := ROM
	var systemid := "arcade"
	var attract_session := false
	var is_powered_on := false


## Until every player given to a worker is back. By the clock: headless, sixty frames can pass before a busy machine's worker runs.
func _workers_done() -> void:
	var until := Time.get_ticks_msec() + 10000
	var quiet := 0
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		# A cabinet switched off no longer knows of its player on the way, which is then closed by a second job.
		var busy := BackgroundTask.pending() > 0 or not ArcadeAttract._closing.is_empty() or get_tree().get_nodes_in_group(
				ArcadeAttract.GROUP).any(func(a: Node) -> bool: return not (a as ArcadeAttract)._coming.is_empty())
		quiet = 0 if busy else quiet + 1
		if quiet >= 3:
			return
	push_warning("[attract] a worker was still busy after 10 s")


## Rank the room now as if time went by between: one that plays is without a place for a while before it stops, and a cabinet
## is wanted for a moment before a player is opened for it.
func _rank_now() -> void:
	for i in 3:
		ArcadeAttract._rank_msec = -100000
		ArcadeAttract._rank_room(get_tree())
		for a in get_tree().get_nodes_in_group(ArcadeAttract.GROUP):
			if (a as ArcadeAttract)._wanted_msec > 0:
				(a as ArcadeAttract)._wanted_msec -= ArcadeAttract.SETTLE_MSEC
			if (a as ArcadeAttract)._lost_msec > 0:
				(a as ArcadeAttract)._lost_msec -= ArcadeAttract.HOLD_MSEC
	await _workers_done()


func _playing_now(cabs: Array[ArcadeAttract]) -> Array[int]:
	var out: Array[int] = []
	for i in cabs.size():
		if cabs[i].is_video_playing():
			out.append(i)
	return out


## Whether a glass is in view, worked out the long way: each corner to the eye and then onto the picture.
func _plain_in_view(views: Array, glass: Transform3D, size: Vector2) -> bool:
	for view: Dictionary in views:
		var xf: Transform3D = view["xf"]
		if glass.basis.z.dot(xf.origin - glass.origin) <= 0.0:
			continue
		var box := Rect2()
		var front := 0
		for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
			var half := corner * size * 0.5 * ArcadeAttract.GLASS_GROW
			var e := xf.affine_inverse() * (glass * Vector3(half.x, half.y, 0.0))
			var clip: Vector4 = (view["proj"] as Projection) * Vector4(e.x, e.y, e.z, 1.0)
			if clip.w > 0.0001:
				var at := Vector2(clip.x, clip.y) / clip.w
				box = Rect2(at, Vector2.ZERO) if front == 0 else box.expand(at)
				front += 1
		var edge := 1.0 + ArcadeAttract.VIEW_MARGIN
		if front > 0 and (front < 4 or (box.end.x >= -edge and box.position.x <= edge and box.end.y >= -edge and box.position.y <= edge)):
			return true
	return false


## A wall in front of a cabinet, through real rays.
func _check_sight(room: Node3D) -> void:
	var cam := Camera3D.new()
	room.add_child(cam)
	cam.make_current()
	var host := StubHost.new()
	host.position = Vector3(20, 0, -3)
	cam.position = Vector3(20, 0, 0)
	room.add_child(host)
	var a := ArcadeAttract.new()
	a.set_process(false)
	host.add_child(a)
	a.set_process(false)
	a._host = host
	var body := _box(Vector3(0.8, 1.8, 0.8))
	host.add_child(body)
	ArcadeAttract._views_frame = -1
	await get_tree().physics_frame
	await get_tree().physics_frame
	_ok(a._screen_in_view() and not a._is_covered(), "sight: a cabinet's own body does not cover its glass")
	var wall := _box(Vector3(2, 3, 0.1))
	wall.position = Vector3(20, 0, -1.5)
	room.add_child(wall)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_ok(a._screen_in_view() and a._is_covered(), "sight: a wall in front of it does, though it is where the player looks")
	wall.position.x = 21.05
	await get_tree().physics_frame
	await get_tree().physics_frame
	_ok(not a._is_covered(), "sight: with an edge of the glass past the wall it is seen")
	wall.free()
	host.free()
	cam.free()
	ArcadeAttract._views_frame = -1


func _box(size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1 << 2
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	return body


func _group_players() -> void:
	ArcadeAttract.test_player = func() -> RefCounted:
		StubPlayer.made += 1
		return StubPlayer.new()
	ArcadeAttract.videos_override = 2
	var room := Node3D.new()
	add_child(room)
	var cabs: Array[ArcadeAttract] = []
	for i in 6:
		var host := StubHost.new()
		host.position = Vector3(0, 0, -2.0 - i)
		room.add_child(host)
		var a := ArcadeAttract.new()
		a.set_process(false)
		host.add_child(a)
		a.set_process(false)
		a.start(host)
		await _workers_done()
		a._has_video = true
		a._video_path = "game%d.mp4" % i
		cabs.append(a)
	_ok(StubPlayer.made == 0, "players: switching six cabinets on makes no player by itself")
	for i in 2:
		ArcadeAttract._rank_msec = -100000
		ArcadeAttract._rank_room(get_tree())
	_ok(StubPlayer.made == 0 and cabs[0]._wanted_msec > 0, "players: nor does a place only just won, by a head going past")
	await _rank_now()
	_ok(StubPlayer.made == 2 and StubPlayer.opened == 2, "players: two places, two players, however many cabinets are on (%d made)" % StubPlayer.made)
	_ok(_playing_now(cabs) == [0, 1], "players: and they are the nearest two (%s)" % str(_playing_now(cabs)))
	_ok((cabs[0]._vlc as StubPlayer).options.has("input-repeat=65535"), "players: a video is asked to go round by itself, not to be opened again")
	await _rank_now()
	_ok(StubPlayer.made == 2, "players: nothing more is made while the places stay as they are")
	# Only heard: its picture is let go of once nobody has seen it for a while, and is back as it is seen.
	var heard := cabs[0]
	var player := heard._vlc as StubPlayer
	heard._in_view = false
	heard._drop_unseen_picture(1000)
	heard._drop_unseen_picture(999 + ArcadeAttract.LINGER_MSEC)
	_ok(player.decodes, "players: a look away does not cost a video its picture")
	heard._in_view = true
	heard._drop_unseen_picture(1000 + ArcadeAttract.LINGER_MSEC)
	heard._in_view = false
	heard._drop_unseen_picture(1001 + ArcadeAttract.LINGER_MSEC)
	_ok(player.decodes, "players: and a look back begins the wait anew")
	heard._drop_unseen_picture(1001 + 2 * ArcadeAttract.LINGER_MSEC)
	_ok(not player.decodes and not player.paused and heard.is_video_playing(), "players: one only heard plays on with no picture decoded")
	heard._in_view = true
	heard._process(0.01)
	_ok(player.decodes, "players: seen again, its picture is decoded in that frame")
	# The far end of the row comes near.
	cabs[5]._host.position.z = -0.5
	cabs[4]._host.position.z = -0.6
	var made_then := StubPlayer.made
	for i in 3:
		ArcadeAttract._rank_msec = -100000
		ArcadeAttract._rank_room(get_tree())
	_ok(_playing_now(cabs) == [0, 1] and StubPlayer.made == made_then and cabs[0]._lost_msec > 0,
		"players: nobody stops for a cabinet that is nearer for a moment (%s)" % str(_playing_now(cabs)))
	await _rank_now()
	_ok(_playing_now(cabs) == [4, 5], "players: the places follow the player (%s)" % str(_playing_now(cabs)))
	_ok(cabs[0]._vlc != null and (cabs[0]._vlc as StubPlayer).paused and StubPlayer.closed == 0,
		"players: a cabinet that lost its place is paused first, for a head that turns back")
	var before := StubPlayer.made
	cabs[5]._host.position.z = -7.0
	cabs[4]._host.position.z = -6.0
	await _rank_now()
	_ok(_playing_now(cabs) == [0, 1] and StubPlayer.made == before and not (cabs[0]._vlc as StubPlayer).paused,
		"players: and it goes on with the player it had")
	cabs[4]._paused_msec -= ArcadeAttract.LINGER_MSEC
	cabs[5]._paused_msec -= ArcadeAttract.LINGER_MSEC
	await _rank_now()
	_ok(cabs[4]._vlc == null and cabs[5]._vlc == null and StubPlayer.closed == 2,
		"players: one that does not get its place back is closed (%d)" % StubPlayer.closed)
	_ok(cabs[4]._has_video, "players: its video is still known, for the next time")
	# Decoders: a paused player holds one, and may not where those that play need it.
	ArcadeAttract.decoders_override = 3
	cabs[5]._host.position.z = -0.5
	cabs[4]._host.position.z = -0.6
	var had_closed := StubPlayer.closed
	await _rank_now()
	_ok(_playing_now(cabs).size() == 1, "players: with three decoders the second one opened waits for the one let go of (%s)" % str(_playing_now(cabs)))
	await _rank_now()
	_ok(_playing_now(cabs) == [4, 5] and int(cabs[0]._vlc != null) + int(cabs[1]._vlc != null) == 1 and StubPlayer.closed == had_closed + 1,
		"players: with three decoders and two that play, one paused player is kept and not two")
	cabs[3]._wanted_msec = 1
	ArcadeAttract._closing.append({})
	cabs[3].apply_rank(true, 1.0)
	_ok(cabs[3]._coming.is_empty() and cabs[3]._wanted_msec == 1, "players: the next one waits while the decoder it would take is still being let go of")
	ArcadeAttract.decoders_override = 5
	cabs[3].apply_rank(true, 1.0)
	_ok(not cabs[3]._coming.is_empty(), "players: and not where there is one free besides")
	ArcadeAttract._closing.erase({})
	await _workers_done()
	cabs[3]._give_up_player()
	ArcadeAttract.decoders_override = -1
	cabs[5]._host.position.z = -7.0
	cabs[4]._host.position.z = -6.0
	await _rank_now()
	for i in [4, 5]:
		cabs[i]._paused_msec -= ArcadeAttract.LINGER_MSEC
	await _rank_now()
	StubPlayer.made -= StubPlayer.closed - had_closed    # the checks below count from where this began
	StubPlayer.closed = had_closed
	_ok(_playing_now(cabs) == [0, 1], "players: (the nearest two again)")
	await _check_sight(room)
	# The player's own distance: with every cabinet past it none plays, though there are places and they are in reach of hearing.
	var reach := AppPrefs.arcade_attract_range
	AppPrefs.arcade_attract_range = 1
	await _rank_now()
	_ok(_playing_now(cabs).is_empty() and (cabs[0]._vlc as StubPlayer).paused, "players: none plays past the player's distance (%s)" % str(_playing_now(cabs)))
	AppPrefs.arcade_attract_range = AppPrefs.ATTRACT_NO_LIMIT
	await _rank_now()
	_ok(_playing_now(cabs) == [0, 1], "players: and with no limit the nearest two do again")
	AppPrefs.arcade_attract_range = reach
	ArcadeAttract.videos_override = 0
	await _rank_now()
	_ok(_playing_now(cabs).is_empty() and cabs[0]._vlc == null and cabs[1]._vlc == null and StubPlayer.closed == 4,
		"players: with no videos wanted every player goes at once")
	ArcadeAttract.videos_override = 1
	await _rank_now()
	_ok(_playing_now(cabs) == [0], "players: (one plays again)")
	cabs[0]._vlc.emit_signal("finished")
	cabs[0]._opened_msec -= 1000
	cabs[0]._vlc.emit_signal("finished")
	var opened := StubPlayer.opened
	await _rank_now()
	_ok(StubPlayer.opened == opened + 1 and cabs[0].is_video_playing(), "players: a snap that ends is opened again, once, in the same player")
	var closed := StubPlayer.closed
	cabs[0].stop()
	await _workers_done()
	_ok(StubPlayer.closed == closed + 1, "players: a cabinet switched off closes its player")
	# Switched off while its player is still being opened: the player is closed as it arrives.
	ArcadeAttract._rank_msec = -100000
	ArcadeAttract._rank_room(get_tree())
	cabs[1]._wanted_msec -= ArcadeAttract.SETTLE_MSEC
	ArcadeAttract._rank_msec = -100000
	ArcadeAttract._rank_room(get_tree())
	_ok(not cabs[1]._coming.is_empty(), "players: (the next cabinet's is on its way)")
	cabs[1].stop()
	await _workers_done()
	_ok(cabs[1]._vlc == null and StubPlayer.closed == closed + 2, "players: one that arrives at a cabinet switched off meanwhile is closed")
	StubPlayer.refuse = true
	await _rank_now()
	_ok(not cabs[2]._has_video and cabs[2]._vlc == null, "players: a video that will not open leaves the still, and is not asked for again")
	StubPlayer.refuse = false
	await _rank_now()
	# One plays, and another's is still being opened as the room goes.
	StubPlayer.slow_msec = 150
	ArcadeAttract.videos_override = 2
	for i in 2:
		ArcadeAttract._rank_msec = -100000
		ArcadeAttract._rank_room(get_tree())
		for a in cabs:
			if a._wanted_msec > 0:
				a._wanted_msec -= ArcadeAttract.SETTLE_MSEC
	var on_way := cabs.filter(func(a: ArcadeAttract) -> bool: return not a._coming.is_empty()).size()
	_ok(on_way == 1, "players: (one is on its way as the room goes: %d)" % on_way)
	var made := StubPlayer.made
	room.free()
	_ok(StubPlayer.closed == made, "players: a room that goes takes every player with it before it is gone (%d of %d)" % [StubPlayer.closed, made])
	StubPlayer.slow_msec = 0
	ArcadeAttract.test_player = Callable()
	ArcadeAttract.videos_override = -1


# ── media ───────────────────────────────────────────────────────────────────

func _group_media() -> void:
	var dir := RomLibrary.rom_dir_for_system(TEST_SYSTEM)
	_remove_tree(dir)
	var rom := dir.path_join("sf2.zip")
	var media := dir.path_join("media")
	_ok(ArcadeAttract.resolve_media(TEST_SYSTEM, rom)["kind"] == "", "media: a game with nothing scraped has nothing to show")
	var red := Color(1, 0, 0)
	var green := Color(0, 1, 0)
	var blue := Color(0, 0, 1)
	_ok(ArcadeAttract.missing_media(TEST_SYSTEM, rom) == [ArcadeAttract.VIDEO, ArcadeAttract.TITLE],
		"media: a game with nothing is missing its video and its title")
	_png(media.path_join("box/sf2.png"), blue)
	var r: Dictionary = ArcadeAttract.resolve_media(TEST_SYSTEM, rom)
	_ok(r["kind"] == "image" and r["folder"] == "box", "media: the cover when it is all there is")
	_png(media.path_join("wheel/sf2.png"), green)
	r = ArcadeAttract.resolve_media(TEST_SYSTEM, rom)
	_ok(r["kind"] == "image" and r["folder"] == "wheel", "media: the wheel before the cover")
	_png(media.path_join("title/sf2.png"), red)
	r = ArcadeAttract.resolve_media(TEST_SYSTEM, rom)
	_ok(r["kind"] == "image" and r["folder"] == "title", "media: the title screen before the wheel")
	_touch(media.path_join("video/sf2.mp4"))
	r = ArcadeAttract.resolve_media(TEST_SYSTEM, rom)
	_ok(r["kind"] == "video" and str(r["path"]).ends_with("video/sf2.mp4"), "media: and the video before them all")
	_ok(ArcadeAttract.missing_media(TEST_SYSTEM, rom).is_empty(), "media: with both, nothing is missing")
	_ok(ArcadeAttract.has_video(TEST_SYSTEM, rom), "media: the cabinet can tell a game has its video")
	_ok(not ArcadeAttract.has_video(TEST_SYSTEM, dir.path_join("other.zip")), "media: and that another has not")
	# A build with no video player (macOS has no libVLC yet): the video is as good as none.
	ArcadeAttract.video_support_override = 0
	r = ArcadeAttract.resolve_media(TEST_SYSTEM, rom)
	_ok(r["kind"] == "image" and r["folder"] == "title", "media: a build that cannot play a video shows the title screen")
	_ok(ArcadeAttract.missing_media(TEST_SYSTEM, dir.path_join("other.zip")) == [ArcadeAttract.TITLE],
		"media: and asks only for a title, never a video it could not play")
	ArcadeAttract.video_support_override = 1
	ArcadeAttract.videos_override = 0
	_ok(ArcadeAttract.missing_media(TEST_SYSTEM, dir.path_join("other.zip")) == [ArcadeAttract.TITLE],
		"media: nor one the player has switched off")
	ArcadeAttract.videos_override = -1
	ArcadeAttract.video_support_override = 1
	DirAccess.remove_absolute(media.path_join("video/sf2.mp4"))
	_touch(media.path_join("video/sf2.mkv"))
	_ok(ArcadeAttract.resolve_media(TEST_SYSTEM, rom)["kind"] == "video", "media: a video in another container counts")
	_ok(_still_color(TEST_SYSTEM, rom).is_equal_approx(red), "media: the still that holds the place of the video is the title")
	DirAccess.remove_absolute(media.path_join("title/sf2.png"))
	_ok(ArcadeAttract.missing_media(TEST_SYSTEM, rom) == [ArcadeAttract.TITLE],
		"media: a game with its video and no title is still missing the title (the picture before the video, and when it cannot play)")
	_ok(_still_color(TEST_SYSTEM, rom).is_equal_approx(green), "media: with no title the wheel stands in")
	DirAccess.remove_absolute(media.path_join("wheel/sf2.png"))
	_ok(_still_color(TEST_SYSTEM, rom).is_equal_approx(blue), "media: with no wheel the cover")
	DirAccess.remove_absolute(media.path_join("box/sf2.png"))
	_ok(ArcadeAttract.load_still(TEST_SYSTEM, rom) == null, "media: and with none, nothing")
	ArcadeAttract.video_support_override = -1
	_remove_tree(dir)


# ── dirs ────────────────────────────────────────────────────────────────────

func _group_dirs() -> void:
	var root := RomLibrary.default_roms_root()
	var extra := root.path_join("cps3")
	var had := DirAccess.dir_exists_absolute(extra)
	if had:
		_ok(RomLibrary.rom_dirs_for_system("arcade").has(extra), "dirs: another name's folder is one of the system's")
		return
	RomLibrary.forget_rom_dirs()
	DirAccess.make_dir_recursive_absolute(root)
	var before := RomLibrary.rom_dirs_for_system("arcade")
	_ok(before[0] == RomLibrary.rom_dir_for_system("arcade") and not before.has(extra), "dirs: a name with no folder is not one of them")
	DirAccess.make_dir_absolute(extra)
	_ok(RomLibrary.rom_dirs_for_system("arcade").has(extra), "dirs: a folder made a moment later is, at once")
	DirAccess.remove_absolute(extra)
	_ok(not RomLibrary.rom_dirs_for_system("arcade").has(extra), "dirs: and gone again as soon as it is gone")
	# A root nothing has touched for a while: listed once and not again.
	await get_tree().create_timer(RomLibrary.LISTING_SETTLED_SEC + 1.2).timeout
	RomLibrary.rom_dirs_for_system("arcade")
	var kept := RomLibrary._root_listing
	RomLibrary.rom_dirs_for_system("arcade")
	RomLibrary.rom_dirs_for_system("genesis")
	_ok(not kept.is_empty() and is_same(kept, RomLibrary._root_listing), "dirs: a root at rest is listed once for every system")
	DirAccess.make_dir_absolute(extra)
	_ok(RomLibrary.rom_dirs_for_system("arcade").has(extra), "dirs: and a folder that comes then is seen at once")
	DirAccess.remove_absolute(extra)
	_ok(not RomLibrary.rom_dirs_for_system("arcade").has(extra), "dirs: and one that goes")
	# Another case: whatever the disk itself says.
	DirAccess.make_dir_absolute(root.path_join("CPS3"))
	_ok(RomLibrary.rom_dirs_for_system("arcade").has(extra) == DirAccess.dir_exists_absolute(extra),
		"dirs: a name in capitals counts where the disk says it is the same")
	DirAccess.remove_absolute(root.path_join("CPS3"))
	RomLibrary.forget_rom_dirs()


# ── search ──────────────────────────────────────────────────────────────────

func _group_search() -> void:
	var dir := RomLibrary.rom_dir_for_system(TEST_SYSTEM)
	_remove_tree(dir)
	var red := Color(1, 0, 0)
	var green := Color(0, 1, 0)
	var rom := dir.path_join("sf2.zip")
	_png(dir.path_join("media/title/sf2.png"), red)
	_png(dir.path_join("media/wheel/dkong.png"), green)
	ArcadeAttract.video_support_override = 1
	var host := StubHost.new()
	host.rom_path = rom
	host.systemid = TEST_SYSTEM
	add_child(host)
	var a := ArcadeAttract.new()
	host.add_child(a)
	a.set_process(false)
	a.start(host)
	_ok(a.picture() == null and a._media_key.is_empty(), "search: switching on does not wait for the files")
	await _workers_done()
	_ok(_picture_color(a).is_equal_approx(red), "search: the title is up once the worker has found it")
	var shown := a.picture()
	a.load_media()
	_ok(a.picture() == shown, "search: looking again leaves up what is showing")
	await _workers_done()
	_ok(a.picture() == shown, "search: and the same file is the same texture")
	# The scraper lands a video: it is noted, and the title stays its still.
	_touch(dir.path_join("media/video/sf2.mp4"))
	a.on_media_arrived(rom)
	await _workers_done()
	_ok(a._has_video and a._video_path.ends_with("sf2.mp4") and a.picture() == shown, "search: a video that lands is found, its title still up")
	# And a new title under a video that is known: the still changes, the video is left alone.
	DirAccess.remove_absolute(dir.path_join("media/title/sf2.png"))
	var img := Image.create(8, 6, false, Image.FORMAT_RGBA8)
	img.fill(green)
	img.save_webp(dir.path_join("media/title/sf2.webp"))
	a.on_media_arrived(rom)
	await _workers_done()
	_ok(a._has_video and _picture_color(a).is_equal_approx(green), "search: a title that lands under a video becomes its still")
	# Asked twice, the board changed in between: the last one counts.
	a.load_media()
	host.rom_path = dir.path_join("dkong.zip")
	a.load_media()
	await _workers_done()
	_ok(not a._has_video and a._media_key.ends_with("wheel/dkong.png"), "search: only the last question is listened to (%s)" % a._media_key)
	ArcadeAttract._searched({"owner": a.get_instance_id(), "look": a._look - 1, "systemid": TEST_SYSTEM, "rom": rom,
		"found": {"kind": "video", "path": "old.mp4", "folder": "video"}, "still": {"key": "", "tex": null, "img": null}})
	_ok(not a._has_video and a.picture() != null, "search: and an answer to an earlier one, landing late, is dropped")
	# Switched off before the answer.
	a.stop()
	a.start(host)
	a.stop()
	await _workers_done()
	_ok(a.picture() == null and a._media_key.is_empty(), "search: switched off before the answer, it stays dark")
	# Gone before the answer.
	a.start(host)
	host.free()
	await _workers_done()
	_ok(BackgroundTask.pending() == 0, "search: a cabinet that left before the answer is no trouble")
	ArcadeAttract.video_support_override = -1
	_remove_tree(dir)


func _picture_color(a: ArcadeAttract) -> Color:
	var tex := a.picture()
	return tex.get_image().get_pixel(0, 0) if tex != null else Color(0, 0, 0, 0)


# ── state ───────────────────────────────────────────────────────────────────

func _group_state() -> void:
	AppPrefs.arcade_attract_mode = false
	var sys := await _cabinet_with_board()
	_ok(sys.rom_path == ROM, "state: the board is the cabinet's game")
	_ok(not sys.attract_applies(), "state: with the option off, a cabinet does not attract")
	AppPrefs.arcade_attract_mode = true
	_ok(sys.attract_applies(), "state: on, with a game in it, it does")
	sys.attract_override = ArcadeAttract.OVERRIDE_OFF
	_ok(not sys.attract_applies(), "state: the cabinet's own 'off' beats the global 'on'")
	sys.attract_override = ArcadeAttract.OVERRIDE_FOLLOW
	_ok(not sys.attracting and not sys.is_powered_on, "state: nothing is attracting before it is switched on")
	sys.power_on()
	_ok(sys.attracting, "state: switched on, it attracts")
	_ok(not sys.is_powered_on, "state: and no core runs")
	_ok(not sys.attract_session, "state: (no core is the attract's to put away)")
	_ok(sys.get_node_or_null("ArcadeAttract") != null, "state: the attract is a node of the cabinet")
	var lbl := sys.get_node_or_null("PowerButton/ButtonLabel") as Label3D
	_ok(lbl == null or lbl.text == "ON", "state: the power button is a switch and reads ON, as the machine is on")
	sys.power_on()
	_ok(sys.attracting and not sys.is_powered_on, "state: switching on again changes nothing")
	sys.toggle_power()
	_ok(not sys.attracting, "state: the power button, pressed, switches it off")
	_ok(not sys.is_powered_on, "state: and it is off")
	sys.toggle_power()
	_ok(sys.attracting, "state: and on again, it attracts again")
	await _clear()

	# No game in it: nothing to show, so it is no different from before.
	AppPrefs.arcade_attract_mode = true
	var empty := await _cabinet()
	_ok(not empty.attract_applies(), "state: a cabinet with no board does not attract")
	_ok(not empty.attracting, "state: and is not attracting")
	await _clear()

	# A machine that is not a cabinet never attracts.
	var console := SYSTEM_SCENE.instantiate() as RetroSystem
	console.systemid = "snes"
	console.freeze = true
	add_child(console)
	_spawned.append(console)
	await _wait(6)
	_ok(not console.attract_applies(), "state: a console never attracts, whatever the option")
	await _clear()


# ── screen ──────────────────────────────────────────────────────────────────

func _group_screen() -> void:
	AppPrefs.arcade_attract_mode = true
	var rom := ROM
	var tex := ImageTexture.create_from_image(Image.create(16, 9, false, Image.FORMAT_RGBA8))
	ArcadeAttract.test_still[rom] = tex
	var sys := await _cabinet_with_board(rom)
	var model := sys.get_model() as RetroSystemModelArcadeCabinet
	_ok(model.host_picture() == null and not model.attract_picture_active(),
		"screen: before it is switched on the glass shows no attract picture")
	sys.power_on()
	await _wait(3)
	_ok(sys.attracting and model.attract_picture_active(), "screen: attracting, the glass shows the attract's picture")
	_ok(model.host_picture() == tex, "screen: and it is the game's still")
	var screen := model.modules_of_kind(ArcadeProfiles.KIND_SCREEN)[0] as ArcadeScreenModule
	_ok(absf(screen.current_aspect() - 16.0 / 9.0) < 0.01, "screen: at the picture's own shape (%f)" % screen.current_aspect())
	_ok(screen.get_screen().get_surface_override_material(0) != null, "screen: the tube is lit with it")
	# Up and unchanged it is not written again; anything about it changed is.
	var worn := screen.get_screen().get_surface_override_material(0) as ShaderMaterial
	worn.set_shader_parameter("source_tex", null)
	screen.tick(0.1)
	_ok(worn.get_shader_parameter("source_tex") == null, "screen: a still that is up already is not set again on every tick")
	var tall := ImageTexture.create_from_image(Image.create(9, 16, false, Image.FORMAT_RGBA8))
	screen.present(tall, false, true, 0.1)
	_ok(worn.get_shader_parameter("source_tex") == tall and screen.current_aspect() < 1.0, "screen: another picture is, with its own shape")
	tall.set_image(Image.create(32, 16, false, Image.FORMAT_RGBA8))
	screen.present(tall, false, true, 0.1)
	_ok(absf(screen.current_aspect() - 2.0) < 0.01, "screen: and the same one grown to another shape")
	screen.tick(0.1)
	screen.get_screen().set_surface_override_material(0, null)
	screen.tick(0.1)
	_ok(screen.get_screen().get_surface_override_material(0) == worn and worn.get_shader_parameter("source_tex") == tex,
		"screen: a tube that wears something else gets its picture back")
	screen.present(tex, false, false, 0.1)
	worn.set_shader_parameter("source_tex", null)
	screen.present(tex, false, true, 0.1)
	_ok(worn.get_shader_parameter("source_tex") == tex, "screen: the show after a game that ran is set anew")
	# A headset layer (ScreenLayer) is for the cabinet somebody stands at: it is offered what the tube wears, or nothing.
	var glass := screen.get_screen().global_transform * screen.get_screen().get_aabb().get_center()
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.global_position = glass + Vector3(0, 0, 1.0)
	_ok(screen._picture_materials().has(screen.get_screen().get_surface_override_material(0)), "screen: from a metre its picture may have a headset layer")
	cam.global_position = glass + Vector3(0, 0, 4.0)
	_ok(screen._picture_materials().is_empty(), "screen: from across the room it takes none")
	var glass_mat := screen.get_screen().get_surface_override_material(0) as ShaderMaterial
	var was_shader := glass_mat.shader
	glass_mat.shader = ArcadeScreenModule.CRT_MOBILE_SHADER
	_ok(screen._glass_stamp(glass_mat) != null and screen._glass_stamp(glass_mat) == screen._glass_stamp(glass_mat),
		"screen: the same picture has the same stamp, and its layer need not be drawn again")
	var first: Variant = screen._glass_stamp(glass_mat)
	glass_mat.set_shader_parameter("source_tex", ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGBA8)))
	_ok(screen._glass_stamp(glass_mat) != first, "screen: another picture has another")
	glass_mat.set_shader_parameter("source_tex", tex)
	glass_mat.shader = ArcadeScreenModule.CRT_SHADER
	_ok(screen._glass_stamp(glass_mat) == null, "screen: a tube with noise of its own is drawn every frame")
	glass_mat.shader = was_shader
	screen.present(tex, false, false, 0.0)
	_ok(not screen._picture_materials().is_empty(), "screen: a game that really runs may have one from anywhere")
	cam.free()
	sys.power_off()
	await _wait(3)
	_ok(not model.attract_picture_active() and model.host_picture() == null, "screen: switched off, the glass is dark again")
	ArcadeAttract.test_still.erase(rom)
	# A game with nothing to show leaves the tube dark rather than lit with nothing.
	sys.power_on()
	await _wait(3)
	_ok(sys.attracting and not model.attract_picture_active(), "screen: a game with nothing scraped attracts to a dark tube")
	await _clear()


# ── use ─────────────────────────────────────────────────────────────────────

## What the cabinet looked like the moment ArcadeInput said somebody used it, after RetroSystem had
## answered: it had left the attract and asked for the real game (attract_session is set by that power-on;
## a core that cannot load a made-up ROM takes it away again a moment later, so it is read here).
func _log_uses(sys: RetroSystem) -> Array[Dictionary]:
	var log: Array[Dictionary] = []
	var input := (sys.get_model() as RetroSystemModelArcadeCabinet).arcade_input()
	input.first_use.connect(func(k: StringName) -> void:
		log.append({"kind": k, "attracting": sys.attracting, "session": sys.attract_session,
			"released": sys._attract_released}))
	return log


func _started(log: Array[Dictionary], kind: StringName) -> bool:
	for e in log:
		if e["kind"] == kind and not e["attracting"] and e["session"] and not e["released"]:
			return true
	return false


func _group_use() -> void:
	var sys := await _attracting_cabinet()
	var model := sys.get_model() as RetroSystemModelArcadeCabinet
	var input := model.arcade_input()
	var log := _log_uses(sys)
	_ok(sys.attracting, "use: the cabinet is attracting")
	await _wait(10)
	_ok(sys.attracting and log.is_empty(), "use: left alone it stays so")

	# A coin. The core's frame counter is the suite's: no frames run until it says so.
	var door := model.modules_of_kind(ArcadeProfiles.KIND_COIN)[0] as ArcadeCoinModule
	input.frame_override = 0
	door.insert_coin()
	_ok(sys.attracting, "use: a coin in the air has not started the game yet")
	await get_tree().create_timer(ArcadeCoinModule.CREDIT_SECONDS + 0.2).timeout
	_ok(_started(log, &"coin"), "use: a coin that lands starts the real game")
	_ok(log.size() == 1, "use: once (%d)" % log.size())
	_ok(input.held_coins(0) == 1, "use: the coin that started it is held for the game, not dropped into its boot")
	await _wait(10)
	_ok(not _coin_sent(input, 0) and input.held_coins(0) == 1,
		"use: nothing reaches the core while the game is still coming up, however long its load takes")
	input.frame_override = input.wait_frames() - 1
	await _wait(4)
	_ok(not _coin_sent(input, 0), "use: not a frame before the wait is through (%d frames)" % input.wait_frames())
	input.frame_override = input.wait_frames()
	var seen := false
	var until := Time.get_ticks_msec() + 500
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		seen = seen or _coin_sent(input, 0)
	_ok(seen and input.held_coins(0) == 0, "use: and once the game has run its boot, the coin is in it")
	sys.is_powered_on = false
	await _clear()

	# A panel pressed.
	sys = await _attracting_cabinet()
	model = sys.get_model() as RetroSystemModelArcadeCabinet
	log = _log_uses(sys)
	var panel := model.modules_of_kind(ArcadeProfiles.KIND_STICK_BUTTONS)[0] as ArcadeControlModule
	panel.set_attached(true)
	await _wait(2)
	_ok(_started(log, &"panel"), "use: attaching to a panel starts the game")
	_ok(panel.is_attached(), "use: and the panel stays attached (the player is still on it)")
	await _clear()

	# A gun or pad taken in hand.
	sys = await _attracting_cabinet()
	log = _log_uses(sys)
	var pad := StubPad.new()
	add_child(pad)
	sys.get_port_controllers()[0] = pad
	await _wait(4)
	_ok(sys.attracting, "use: a pad plugged in and left alone is nobody at the cabinet")
	var well := StubWell.new()
	pad.captive_well = well
	well.picked_up_object = pad
	pad.held = true
	await _wait(4)
	_ok(sys.attracting, "use: nor a gun in its holster")
	well.picked_up_object = null
	await _wait(4)
	_ok(_started(log, &"grab"), "use: taken in hand, it starts the game")
	sys.get_port_controllers()[0] = null
	pad.queue_free()
	await _clear()

	# More than one use at a time starts the game once.
	sys = await _attracting_cabinet()
	log = _log_uses(sys)
	sys.attract_first_use(&"coin")
	_ok(not sys.attracting and sys.attract_session, "use: the first use leaves the attract")
	sys.attract_first_use(&"panel")
	_ok(not sys.attracting and not sys._attract_released, "use: a second, late one does nothing and leaves nothing set")
	await _clear()


# ── coins ───────────────────────────────────────────────────────────────────

## How many times the coin bit went up on `port` over `seconds` of the room's time.
func _coin_edges(input: ArcadeInput, port: int, seconds: float) -> int:
	var edges := 0
	var was := _coin_sent(input, port)
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		var now := _coin_sent(input, port)
		if now and not was:
			edges += 1
		was = now
	return edges


func _group_coins() -> void:
	AppPrefs.arcade_attract_mode = false
	var sys := await _cabinet_with_board()
	sys._libretro.content_load_failed.disconnect(sys._on_content_load_failed)
	sys.core_start_stand_in = func() -> void: pass
	var model := sys.get_model() as RetroSystemModelArcadeCabinet
	var input := model.arcade_input()
	var door: ArcadeCoinModule = null
	for m in model.modules_of_kind(ArcadeProfiles.KIND_COIN):
		if (m as ArcadeCoinModule).player == 0:
			door = m as ArcadeCoinModule
	var ret := door.find_child("CoinReturn", true, false) as VRButton
	_ok(ret != null, "coins: the coin door has a coin return to press")
	var flight := ArcadeCoinModule.CREDIT_SECONDS + 0.15

	# A switched-off cabinet cannot take a coin: it goes through and out into the cup.
	door.insert_coin()
	await get_tree().create_timer(flight).timeout
	_ok(door.returned == 1 and input.held_coins() == 0 and not input.last_sent.has(0),
		"coins: a coin into a switched-off cabinet rolls out into the return cup, and nothing is sent")
	await get_tree().create_timer(ArcadeCoinModule.RETURN_FALL_SECONDS + ArcadeCoinModule.RETURN_REST_SECONDS + 0.2).timeout
	var lying: Array[Node] = get_tree().get_nodes_in_group(ArcadeToken.GROUP).filter(func(t: Node) -> bool:
		return t is ArcadeToken and (t as ArcadeToken).freeze and (t as Node3D).global_position.distance_to(door.find_child("ReturnCup", true, false).global_position) < 0.03)
	_ok(door.returned == 0 and door.find_child("ReturnedCoin", false, false) == null and lying.size() == 1,
		"coins: and it lies in the cup as a token to pick up (%d there)" % lying.size())
	_ok(lying.size() == 1 and (lying[0] as ArcadeToken).release_mode == XRToolsPickable.ReleaseMode.UNFROZEN,
		"coins: held still where it lies until taken, loose once let go")
	for t in lying:
		t.queue_free()
	var rattle := ArcadeCoinModule.rattle()
	_ok(rattle.data.size() > 4000 and rattle == ArcadeCoinModule.rattle() and rattle != ArcadeCoinModule.clink(),
		"coins: the return has its own shared sound")

	# Switched on, the game still coming up: a coin is held, and the slot's lamp says so.
	input.frame_override = 0
	sys.power_on()
	await _wait(2)
	_ok(sys.is_powered_on, "coins: the cabinet is on (the suite's stand-in for a core)")
	door.insert_coin()
	await get_tree().create_timer(flight).timeout
	_ok(input.held_coins(0) == 1 and not _coin_sent(input, 0),
		"coins: a coin into a game that is still coming up is held, not lost in its boot")
	_ok(door.held() == 1, "coins: the door knows a coin is held for its player")
	var lo := 1.0
	var hi := 0.0
	var blink_until := Time.get_ticks_msec() + 900
	while Time.get_ticks_msec() < blink_until:
		await get_tree().process_frame
		lo = minf(lo, door.lamp_level())
		hi = maxf(hi, door.lamp_level())
	_ok(lo < 0.5 and hi > 0.9, "coins: and its lamp blinks while it is (%.2f..%.2f)" % [lo, hi])

	# The coin return gives a held coin back; with none held, it gives nothing.
	ret.button_pressed.emit()
	_ok(input.held_coins(0) == 0 and door.returned == 1, "coins: RETURN gives the held coin back, into the cup")
	_ok(door.held() == 0 and is_equal_approx(door.lamp_level(), 1.0), "coins: and the lamp is steady again")
	ret.button_pressed.emit()
	_ok(door.returned == 1, "coins: with nothing held, RETURN gives nothing back (a counted coin never comes back)")

	# Two coins held go in as two, once the game is up.
	door.insert_coin()
	await get_tree().create_timer(0.1).timeout
	door.insert_coin()
	await get_tree().create_timer(flight).timeout
	_ok(input.held_coins(0) == 2, "coins: two coins are held")
	input.frame_override = input.wait_frames()
	var edges: int = await _coin_edges(input, 0, 1.5)
	_ok(edges == 2 and input.held_coins(0) == 0, "coins: they go in as two separate coins (%d)" % edges)
	# Into a game that is up, a coin goes straight in.
	door.insert_coin()
	var straight: int = await _coin_edges(input, 0, ArcadeCoinModule.CREDIT_SECONDS + 0.4)
	_ok(straight == 1 and input.held_coins(0) == 0, "coins: a coin into a game that is up goes straight in")
	# Two landing together are still two: the second waits out the first one's pulse and gap (run together they were one).
	await get_tree().create_timer(0.6).timeout
	door.coin_inserted.emit(0)
	door.coin_inserted.emit(0)
	var together: int = await _coin_edges(input, 0, 1.5)
	_ok(together == 2 and input.held_coins(0) == 0, "coins: two coins landing together are two credits (%d)" % together)

	# Nobody at the cabinet: the run ends straight into the attract (never "off"), and the bridge's frame count runs on.
	# The next game starts its own count: its coin waits for ITS boot, not read as up from the last run's frames.
	input.frame_override = 5000
	await _wait(2)
	sys.is_powered_on = false
	sys.attracting = true
	await get_tree().create_timer(0.35).timeout
	sys.attracting = false
	sys.is_powered_on = true
	await _wait(3)
	_ok(input.frames_run() == 0 and not input.game_ready(),
		"coins: a game started after a return to the attract counts its own frames (%d run)" % input.frames_run())
	door.coin_inserted.emit(0)
	await _wait(3)
	_ok(input.held_coins(0) == 1 and not _coin_sent(input, 0), "coins: and its coin is held through its boot, not sent into it")
	ret.button_pressed.emit()

	# START on a game that has started lets a held coin in at once, and itself only after it.
	sys.is_powered_on = false
	await _wait(2)
	input.frame_override = 0
	sys.power_on()
	await _wait(2)
	door.insert_coin()
	await get_tree().create_timer(flight).timeout
	input.frame_override = ArcadeProfiles.COIN_MIN_FRAMES
	var panel: ArcadeControlModule = null
	for m in model.modules_of_kind(ArcadeProfiles.KIND_STICK_BUTTONS):
		if (m as ArcadeControlModule).player == 0:
			panel = m as ArcadeControlModule
	panel.set_attached(true)
	# The keys are the cabinet's once its key map is in (a frame or more after the attach). Rewriting the InputMap RELEASES an
	# action that is down (InputMap.action_erase_events), so a START pressed before that was let go again and never read.
	var mapped := 0
	while not input._owns_desktop_scope and mapped < 60:
		await get_tree().process_frame
		mapped += 1
	_ok(input._owns_desktop_scope, "coins: attached, the cabinet's key map is in (%d frames)" % mapped)
	_ok(input.held_coins(0) == 1 and not input.game_ready(), "coins: a coin held, the game not yet through its boot")
	Input.action_press("RETRO_JOYPAD_START")
	var start_bit := 1 << ArcadeProfiles.START_BIT
	var t0 := Time.get_ticks_msec()
	var coin_at := -1
	var start_at := -1
	var released := false
	while Time.get_ticks_msec() - t0 < 1500:
		await get_tree().process_frame
		var ms := Time.get_ticks_msec() - t0
		var sent := int(input.last_sent.get(0, 0))
		if coin_at < 0 and (sent & (1 << ArcadeProfiles.COIN_BIT)) != 0:
			coin_at = ms
		if start_at < 0 and (sent & start_bit) != 0:
			start_at = ms
		# A tap: let go well before the coin is through, so only the queued START can reach the game.
		if not released and ms > 50:
			released = true
			Input.action_release("RETRO_JOYPAD_START")
	_ok(coin_at >= 0 and coin_at < 200 and input.held_coins(0) == 0,
		"coins: START lets the held coin in at once (%d ms)" % coin_at)
	_ok(start_at > coin_at + int(ArcadeProfiles.START_AFTER_COIN_SECONDS * 1000.0) - 50,
		"coins: and the START tapped meanwhile reaches the game after the credit (%d ms)" % start_at)
	panel.set_attached(false)

	# Switched off with coins held: they all roll out.
	door.insert_coin()
	await get_tree().create_timer(0.1).timeout
	door.insert_coin()
	input.frame_override = 0
	await get_tree().create_timer(flight).timeout
	sys.is_powered_on = false
	await _wait(3)
	_ok(input.held_coins() == 0 and door.returned >= 2, "coins: switched off with coins held, they roll out into the cup")
	await _clear()


# ── service ─────────────────────────────────────────────────────────────────

func _group_service() -> void:
	var K := ArcadeServiceKeys
	var sys := await _attracting_cabinet()
	var model := sys.get_model() as RetroSystemModelArcadeCabinet
	var input := model.arcade_input()
	var keys: Array = []
	sys.core_key_sink = func(code: int, down: bool) -> void: keys.append([code, down])
	sys.core_descriptors_override = []
	_ok(sys.attracting and not sys.is_powered_on, "service: the cabinet shows its game and runs no core")
	# The selector starts nothing: no menu is open to work.
	_ok(not sys.press_core_service(K.UP) and sys.attracting and input.held_service().is_empty(),
		"service: the selector does not start the game, and nothing waits")
	# TEST starts the game, as a coin does.
	_ok(sys.press_core_service(K.TEST) and not sys.attracting and sys.attract_session,
		"service: TEST starts the game as a coin does")
	_ok(input.held_service() == [K.TEST] and keys.is_empty(), "service: and the press waits for the game (nothing sent yet)")
	# The core is up but has not run its wait: a board still testing its RAM reads no switch.
	sys.is_powered_on = true
	input.frame_override = 0
	input._process(0.016)
	input.frame_override = 3
	input._process(0.016)
	_ok(input.held_service() == [K.TEST] and keys.is_empty(), "service: a game still coming up is not pressed yet (3 frames)")
	input.frame_override = input.wait_frames() + 10
	input._process(0.016)
	await get_tree().create_timer(0.5).timeout
	_ok(input.held_service().is_empty() and keys == [[283, true], [283, false]],
		"service: once the game has run its wait the press is made: TEST taps F2 (%s)" % str(keys))
	# SERVICE (a credit) the same, and two presses go in order, a rest apart.
	keys.clear()
	sys.is_powered_on = false
	await _wait(2)
	sys.attracting = true
	sys.attract_session = false
	_ok(sys.press_core_service(K.SERVICE) and not sys.attracting, "service: SERVICE starts it as well")
	input.hold_service(K.TEST)
	_ok(input.held_service() == [K.SERVICE, K.TEST], "service: two presses wait in the order they came")
	sys.is_powered_on = true
	input.frame_override = 0
	input._process(0.016)
	input.frame_override = input.wait_frames() + 10
	input._process(0.016)
	await get_tree().create_timer(0.45).timeout
	_ok(keys == [[57, true], [57, false]] and input.held_service() == [K.TEST],
		"service: SERVICE taps 9 first, and TEST waits for the rest (%s)" % str(keys))
	input._process(ArcadeInput.SERVICE_REST)
	input._process(0.016)
	await get_tree().create_timer(0.45).timeout
	_ok(keys == [[57, true], [57, false], [283, true], [283, false]] and input.held_service().is_empty(), "service: and then TEST (%s)" % str(keys))
	# A press that waited for a game that has stopped since is let go with the run, not made in the next.
	input.hold_service(K.TEST)
	input.frame_override = 0
	sys.is_powered_on = true
	input._process(0.016)
	_ok(input.held_service() == [K.TEST], "service: a press waiting on a game that is up but not ready")
	sys.is_powered_on = false
	input._process(0.016)
	_ok(input.held_service().is_empty(), "service: the core stops with it waiting: it is let go")
	# A game that did not start leaves no press behind for the next one.
	input.hold_service(K.TEST)
	sys.is_powered_on = false
	sys.attracting = true
	input._process(0.016)
	_ok(input.held_service().is_empty(), "service: a press that waited for a game the core refused is let go, not made in the next")
	# A cabinet that is off starts nothing.
	sys.attracting = false
	_ok(not sys.press_core_service(K.TEST) and not sys.attracting, "service: a cabinet that is off is not started by it")
	input.frame_override = -1
	await _clear()


# ── idle ────────────────────────────────────────────────────────────────────

func _group_idle() -> void:
	var sys := await _attracting_cabinet()
	var attract := sys.get_node("ArcadeAttract") as ArcadeAttract
	_ok(is_equal_approx(ArcadeAttract.IDLE_SECONDS, 120.0), "idle: two minutes of nobody put the core away")
	# The core runs on behalf of an attract start.
	sys.attract_first_use(&"coin")
	sys.is_powered_on = true
	sys.attract_session = true
	_ok(sys.attract_session and not sys.attracting, "idle: the game is running, started by the attract")
	attract._watch_idle(30.0)
	_ok(is_equal_approx(attract.idle_seconds(), 30.0), "idle: nobody there, the clock runs")
	attract.touch()
	_ok(attract.idle_seconds() == 0.0, "idle: a coin or a press starts it over")
	attract._watch_idle(30.0)
	# Somebody picks a pad up.
	var pad := StubPad.new()
	add_child(pad)
	sys.get_port_controllers()[0] = pad
	pad.held = true
	attract._watch_idle(30.0)
	_ok(attract.idle_seconds() == 0.0, "idle: somebody holding a pad keeps it from running")
	pad.held = false
	sys.get_port_controllers()[0] = null
	pad.queue_free()
	var panel := (sys.get_model() as RetroSystemModelArcadeCabinet).modules_of_kind(ArcadeProfiles.KIND_STICK_BUTTONS)[0] as ArcadeControlModule
	panel.set_attached(true)
	attract._watch_idle(30.0)
	_ok(attract.idle_seconds() == 0.0, "idle: so does a panel attached")
	panel.set_attached(false)
	attract._watch_idle(ArcadeAttract.IDLE_SECONDS - 1.0)
	_ok(sys.is_powered_on and sys.attract_session, "idle: just short of the time the game is still there")
	attract._watch_idle(2.0)
	_ok(not sys.is_powered_on, "idle: at the time the core is put away")
	_ok(sys.attracting, "idle: and the cabinet shows its game again")
	_ok(not sys.attract_session, "idle: with no core to put away")
	await _clear()

	# A game the player started the ordinary way is never put away: nobody asked for an attract.
	AppPrefs.arcade_attract_mode = false
	var plain := await _cabinet_with_board()
	var pa := ArcadeAttract.new()
	plain.add_child(pa)
	pa._host = plain
	plain.is_powered_on = true
	plain.attract_session = false
	pa._watch_idle(ArcadeAttract.IDLE_SECONDS * 3.0)
	_ok(plain.is_powered_on and pa.idle_seconds() == 0.0, "idle: a game not started by the attract is left alone")
	plain.is_powered_on = false
	await _clear()


# ── leave ───────────────────────────────────────────────────────────────────

func _group_leave() -> void:
	var sys := await _attracting_cabinet()
	_ok(sys.attracting, "leave: attracting")
	_slot_of(sys).drop_object()
	await _wait(6)
	_ok(not sys.attracting and sys.rom_path.is_empty(), "leave: pulling the board ends it, the game gone")
	await _clear()

	sys = await _attracting_cabinet()
	sys.power_off()
	_ok(not sys.attracting and not sys.is_powered_on, "leave: power off ends it")
	await _clear()

	sys = await _attracting_cabinet()
	sys.attract_override = ArcadeAttract.OVERRIDE_OFF
	sys.set_attract_override(ArcadeAttract.OVERRIDE_OFF)
	_ok(not sys.attracting, "leave: forcing the cabinet's attract off ends it")
	await _clear()

	# A cabinet with a console on its A/V input: attract gives way.
	sys = await _attracting_cabinet()
	var model := sys.get_model() as RetroSystemModelArcadeCabinet
	_ok(not model.external_picture_active(), "leave: nothing is cabled to the cabinet")
	_ok(not ArcadeAttract.wanted(true, ArcadeAttract.OVERRIDE_FOLLOW, true, true, false),
		"leave: a console cabled to its input means no attract")
	await _clear()


# ── fail ────────────────────────────────────────────────────────────────────

## A game that will not start puts the cabinet back to showing it. Two ways it can not start: refused at
## once by the cabinet (a disc game with no disc in its bay) and refused by the core a moment later
## (`content_load_failed`).
func _group_fail() -> void:
	AppPrefs.arcade_attract_mode = true
	var dir := ProjectSettings.globalize_path("user://arcade_attract_fail")
	DirAccess.make_dir_recursive_absolute(dir.path_join("needsdisc"))
	for f: String in ["needsdisc.zip", "needsdisc/a.chd"]:
		var h := FileAccess.open(dir.path_join(f), FileAccess.WRITE)
		h.store_8(1)
		h.close()

	# Refused at once: the game has a disc and the bay has none.
	var sys := await _cabinet_with_board(dir.path_join("needsdisc.zip"))
	sys._libretro.content_load_failed.disconnect(sys._on_content_load_failed)
	sys.power_on()
	_ok(sys.attracting, "fail: switched on it shows the game")
	sys.attract_first_use(&"coin")
	_ok(sys.attracting and not sys.is_powered_on,
		"fail: a coin on a game that cannot start (no disc) puts it back to showing the game")
	await _clear()

	# Refused by the core: the handler runs as it would from the core's own signal.
	sys = await _cabinet_with_board()
	sys._libretro.content_load_failed.disconnect(sys._on_content_load_failed)
	sys.power_on()
	sys.attract_first_use(&"coin")
	sys.is_powered_on = true
	sys._on_content_load_failed("could not open the game")
	_ok(sys.attracting and not sys.is_powered_on, "fail: a core that refuses the game puts it back too")
	await _clear()

	# The core threw in the middle of the game: the cabinet goes off, says so, and shows the game again.
	sys = await _attracting_cabinet()
	_ok(sys._libretro.has_signal("core_failed") and sys._libretro.is_connected("core_failed", sys._on_core_failed),
		"fail: the machine hears of a core that failed")
	sys.attract_first_use(&"coin")
	_ok(sys.is_powered_on and not sys.attracting, "fail: (the game is being played)")
	sys._on_core_failed("SEGA 3D: Max polygon limit exceeded")
	_ok(sys.attracting and not sys.is_powered_on, "fail: a core that fails in play puts it back too")
	var card := sys._machine_toast()
	_ok(card != null and card.visible, "fail: and the cabinet says why")
	sys._on_core_failed("again")
	_ok(sys.attracting, "fail: word of it coming twice changes nothing")
	await _clear()
	_ok(RetroSystem.core_failed_detail("SEGA 3D: Max polygon limit exceeded").begins_with("SEGA 3D: Max polygon limit exceeded\n"),
		"fail: the card carries the core's own words")
	var long_detail := RetroSystem.core_failed_detail("word ".repeat(200) + "x".repeat(200))
	_ok(long_detail.count("\n") == 3 and Array(long_detail.split("\n")).all(func(l: String) -> bool: return l.length() <= 52),
		"fail: a long message still fits the card")

	# Control: with the option off nothing attracts, so a refusal leaves a dark cabinet as it always did.
	AppPrefs.arcade_attract_mode = false
	sys = await _cabinet_with_board()
	sys._libretro.content_load_failed.disconnect(sys._on_content_load_failed)
	sys.is_powered_on = true
	sys._on_content_load_failed("could not open the game")
	_ok(not sys.attracting, "fail: with the attract off a refusal shows nothing")
	await _clear()
	for f: String in ["needsdisc/a.chd", "needsdisc.zip"]:
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir.path_join("needsdisc"))
	DirAccess.remove_absolute(dir)


# ── media_ask ───────────────────────────────────────────────────────────────

## A stand-in for the spawn menu: the node in the `attract_media_listener` group that the cabinet calls.
class StubListener extends Node:
	var asked: Array[Array] = []

	func request_attract_media(rom_path: String, systemid: String, missing: Array = []) -> void:
		asked.append([rom_path, systemid, missing])


func _group_media_ask() -> void:
	var listener := StubListener.new()
	listener.add_to_group(&"attract_media_listener")
	add_child(listener)
	var dir := RomLibrary.rom_dir_for_system(TEST_SYSTEM)
	_remove_tree(dir)
	DirAccess.make_dir_recursive_absolute(dir)
	var rom := dir.path_join("ask.zip")

	# Option off: nothing is asked, whatever is in the bay.
	AppPrefs.arcade_attract_mode = false
	var sys := await _cabinet_with_board(rom)
	_ok(listener.asked.is_empty(), "media_ask: with the option off a board put in the bay asks for nothing")
	AppPrefs.arcade_attract_mode = true
	sys.power_on()
	await _workers_done()
	_ok(sys.attracting and listener.asked.size() == 1 and listener.asked[0][0] == rom,
		"media_ask: switched on to attract, the cabinet asks for its game's video (%s)" % str(listener.asked))
	_ok(listener.asked[0][1] == "arcade", "media_ask: naming the board's system (%s)" % str(listener.asked[0][1]))
	sys.power_off()
	await _clear()

	# A board put in with the option on asks as it lands.
	listener.asked.clear()
	AppPrefs.arcade_attract_mode = true
	sys = await _cabinet_with_board(rom)
	await _workers_done()
	_ok(listener.asked.size() == 1 and listener.asked[0][0] == rom, "media_ask: a board put in with it on asks at once")
	await _clear()

	# A game that has its video is not asked for again. The board's system is `arcade`, so its media is
	# looked for under the arcade folder; a name nothing else uses keeps the player's files out of it.
	listener.asked.clear()
	var real_rom := RomLibrary.rom_dir_for_system("arcade").path_join("__attract_selftest_ask.zip")
	var real_video := RomLibrary.rom_dir_for_system("arcade").path_join("media/video/__attract_selftest_ask.mp4")
	var had_video_dir := DirAccess.dir_exists_absolute(real_video.get_base_dir())
	var real_title := RomLibrary.rom_dir_for_system("arcade").path_join("media/title/__attract_selftest_ask.png")
	var had_title_dir := DirAccess.dir_exists_absolute(real_title.get_base_dir())
	_touch(real_video)
	ArcadeAttract.video_support_override = 1
	sys = await _cabinet_with_board(real_rom)
	await _workers_done()
	_ok(listener.asked[0][2] == [ArcadeAttract.TITLE], "media_ask: and says what is missing, so that nobody looks again (%s)" % str(listener.asked))
	_ok(listener.asked.size() == 1, "media_ask: a game with its video and no title still asks (for the title) (%s)" % str(listener.asked))
	await _clear()
	listener.asked.clear()
	_png(real_title)
	sys = await _cabinet_with_board(real_rom)
	await _workers_done()
	_ok(listener.asked.is_empty(), "media_ask: a game with its video and its title asks for nothing (%s)" % str(listener.asked))
	await _clear()
	ArcadeAttract.video_support_override = -1
	DirAccess.remove_absolute(real_video)
	DirAccess.remove_absolute(real_title)
	if not had_video_dir:
		DirAccess.remove_absolute(real_video.get_base_dir())
	if not had_title_dir:
		DirAccess.remove_absolute(real_title.get_base_dir())

	# With nobody to ask yet (the menu that holds the scraper is not up), the want is kept for it.
	listener.remove_from_group(&"attract_media_listener")
	ArcadeAttract.pending_media.clear()
	listener.asked.clear()
	sys = await _cabinet_with_board(rom)
	await _workers_done()
	_ok(listener.asked.is_empty() and ArcadeAttract.pending_media.get(rom, "") == "arcade",
		"media_ask: with no scraper up yet the want is kept (%s)" % str(ArcadeAttract.pending_media))
	await _clear()
	ArcadeAttract.pending_media.clear()
	listener.add_to_group(&"attract_media_listener")

	# The cabinet's own 'off' stops the ask even with the global option on.
	listener.asked.clear()
	_remove_tree(dir.path_join("media"))
	sys = await _cabinet()
	sys.attract_override = ArcadeAttract.OVERRIDE_OFF
	var cart := CART_SCENE.instantiate() as Node3D
	cart.systemid = "arcade"
	cart.rom_path = rom
	cart.position = Vector3(0, 3, 0)
	cart.freeze = true
	add_child(cart)
	_spawned.append(cart)
	await _wait(8)
	(sys.get_model() as RetroSystemModelArcadeCabinet).set_lid_angle_deg(90.0)
	_slot_of(sys).pick_up_object(cart)
	await _wait(6)
	await _workers_done()
	_ok(listener.asked.is_empty(), "media_ask: a cabinet told 'always off' asks for nothing")
	await _clear()
	listener.queue_free()
	_remove_tree(dir)


# ── keep ────────────────────────────────────────────────────────────────────

func _group_keep() -> void:
	AppPrefs.arcade_attract_mode = false
	var sys := await _cabinet()
	var sp := ScenePersistence.new("arcade_attract_tests")
	var entry := _saved(sp)
	_ok(not entry.has("attract"), "keep: a cabinet that follows the global option adds nothing to the room file")
	sys.attract_override = ArcadeAttract.OVERRIDE_ON
	entry = _saved(sp)
	_ok(int(entry.get("attract", -1)) == ArcadeAttract.OVERRIDE_ON, "keep: one forced on is saved as such")
	sys.attract_override = ArcadeAttract.OVERRIDE_OFF
	entry = _saved(sp)
	_ok(int(entry.get("attract", -1)) == ArcadeAttract.OVERRIDE_OFF, "keep: and one forced off")
	var keep: Array[Dictionary] = []
	for o in sp._collect_objects(self):
		if o.get("type") == "system" or str(o.get("type", "")).begins_with("arcade_bay_"):
			keep.append(o)
	await _clear()
	var made := sp.instantiate_objects(self, keep)
	var back: RetroSystem = null
	for k in made:
		if made[k] is RetroSystem:
			back = made[k]
			_spawned.append(back)
	await _wait(6)
	_ok(back != null and back.attract_override == ArcadeAttract.OVERRIDE_OFF, "keep: and it comes back as it was left")
	await _clear()


# ── switch ──────────────────────────────────────────────────────────────────

func _latched(sys: RetroSystem) -> bool:
	return sys._power_button._latched_pressed


func _group_switch() -> void:
	# The option off: the button is what it always was, a start button.
	AppPrefs.arcade_attract_mode = false
	var sys := await _cabinet_with_board()
	_ok(not sys.power_is_switch() and not _latched(sys), "switch: with the option off the button is no switch")
	sys._libretro.content_load_failed.disconnect(sys._on_content_load_failed)
	sys.power_on()
	_ok(not _latched(sys), "switch: and it is not latched while the game runs")
	sys.power_off()
	await _clear()

	# The option on: an ON / OFF switch that stays down while the cabinet is on.
	AppPrefs.arcade_attract_mode = true
	sys = await _cabinet()
	_ok(not sys.power_is_switch(), "switch: a cabinet with no game in has nothing to show: no switch yet")
	await _clear()
	sys = await _cabinet_with_board()
	_ok(sys.power_is_switch() and not _latched(sys), "switch: with a game in and the option on it is a switch, up")
	_ok(not sys.attract_switched_on(), "switch: ... and off")
	sys._libretro.content_load_failed.disconnect(sys._on_content_load_failed)
	sys.toggle_power()
	_ok(sys.attracting and _latched(sys) and sys.attract_switched_on(), "switch: pressed it goes ON and stays down")
	var lbl := sys._power_button.get_node_or_null("ButtonLabel") as Label3D
	if lbl != null:
		_ok(lbl.text == "ON", "switch: reading ON (%s)" % lbl.text)
	sys.toggle_power()
	_ok(not sys.attracting and not _latched(sys) and not sys.attract_switched_on(), "switch: pressed again it goes OFF and comes up")
	if lbl != null:
		_ok(lbl.text == "OFF", "switch: reading OFF (%s)" % lbl.text)
	# What decides it is redrawn at once.
	sys.toggle_power()
	sys.set_attract_override(ArcadeAttract.OVERRIDE_OFF)
	_ok(not sys.power_is_switch() and not _latched(sys), "switch: forcing the cabinet's attract off turns the switch back into a button")
	sys.set_attract_override(ArcadeAttract.OVERRIDE_FOLLOW)
	_ok(sys.power_is_switch(), "switch: and following the option again makes it a switch")
	AppPrefs.arcade_attract_mode = false
	sys.refresh_power_switch()
	_ok(not sys.power_is_switch() and not _latched(sys), "switch: the Options toggle redraws it (through the spawned group)")
	AppPrefs.arcade_attract_mode = true
	sys.refresh_power_switch()
	_slot_of(sys).drop_object()
	await _wait(6)
	_ok(not sys.power_is_switch(), "switch: pulling the board leaves nothing to switch on")
	await _clear()

	# A cabinet left ON is saved so, an OFF one is not, and the room finds it on again.
	sys = await _attracting_cabinet()
	var off := await _cabinet_with_board("/tmp/attract_test_board_2.zip")
	# The boards are spawned objects in a room: they are saved with it.
	for n in _spawned:
		if n is RetroCartridge:
			n.add_to_group("spawned")
	var sp := ScenePersistence.new("arcade_attract_tests")
	var on_entries := 0
	var off_entries := 0
	for o in sp._collect_objects(self):
		if o.get("type") != "system":
			continue
		if bool(o.get("attract_on", false)):
			on_entries += 1
		else:
			off_entries += 1
	_ok(on_entries == 1 and off_entries == 1, "switch: only the cabinet left on is saved as on (%d on, %d off)" % [on_entries, off_entries])
	var objects: Array[Dictionary] = sp._collect_objects(self)
	await _clear()
	var finished := [false]
	var run := func() -> void:
		await sp.instantiate_objects_async(self, objects)
		finished[0] = true
	run.call()
	var waited := 0
	while not finished[0] and waited < 600:
		await get_tree().process_frame
		waited += 1
	await _wait(10)
	var attracting_back := 0
	var dark_back := 0
	for n in get_children():
		if n is RetroSystem:
			_spawned.append(n)
			if (n as RetroSystem).attracting:
				attracting_back += 1
			else:
				dark_back += 1
		elif n is RetroCartridge:
			_spawned.append(n)
	_ok(attracting_back == 1 and dark_back == 1, "switch: the room finds the one left on on again, and the other off (%d on, %d off)" % [attracting_back, dark_back])
	await _clear()
	AppPrefs.arcade_attract_mode = _pref_before


func _saved(sp: ScenePersistence) -> Dictionary:
	for o in sp._collect_objects(self):
		if o.get("type") == "system":
			return o
	return {}


# ── panel ───────────────────────────────────────────────────────────────────

func _group_panel() -> void:
	var opts := preload("res://Scenes/UI/core_options_2d.tscn").instantiate() as CoreOptions2D
	add_child(opts)
	await get_tree().process_frame
	opts.populate_system(false, false, false, "", 0, -1.0, true, true, ArcadeAttract.OVERRIDE_ON)
	_ok(opts._attract_row.visible, "panel: the System tab shows the Attract Mode row for a cabinet")
	_ok(opts._attract_button.text == "Always on", "panel: reading what the cabinet has (%s)" % opts._attract_button.text)
	opts.populate_system(false, false, false, "", 0, -1.0, true, true, ArcadeAttract.OVERRIDE_FOLLOW)
	_ok(opts._attract_button.text == "Follow global", "panel: or that it follows the global option")
	var asked: Array[int] = []
	opts.attract_override_changed.connect(func(m: int) -> void: asked.append(m))
	opts._attract_button.pressed.emit()
	opts._attract_button.pressed.emit()
	opts._attract_button.pressed.emit()
	_ok(asked == [ArcadeAttract.OVERRIDE_ON, ArcadeAttract.OVERRIDE_OFF, ArcadeAttract.OVERRIDE_FOLLOW],
		"panel: pressing steps follow, on, off, follow (%s)" % str(asked))
	opts.populate_system(false, false, false)
	_ok(not opts._attract_row.visible, "panel: a machine that is not a cabinet has no such row")
	opts.queue_free()
	# The panel's signal reaches the machine.
	var sys := await _cabinet()
	sys.set_attract_override(ArcadeAttract.OVERRIDE_ON)
	_ok(sys.attract_override == ArcadeAttract.OVERRIDE_ON, "panel: the machine takes the override")
	sys.set_attract_override(99)
	_ok(sys.attract_override == ArcadeAttract.OVERRIDE_OFF, "panel: and keeps it to a value it knows")
	await _clear()
