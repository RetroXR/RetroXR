## RetroSystemModelArcadeCabinet — the Morphing Arcade Cabinet.
##
## One piece: a screen, coin doors, a control panel per player, front sockets for
## extra controllers and light guns, and a bay behind a lower door where the board (a
## MAME/FBNeo ROM drawn as a JAMMA board) is plugged in. Nothing here is specific to
## one cabinet shape: the model collects the ArcadeModules in its scene by TYPE
## (Scripts/Objects/arcade/, contract version ArcadeProfiles.CONTRACT_VERSION) and
## wires them to the RetroSystem. A different cabinet is a different scene (or a mod's
## row in the registry) honouring the same modules; a new kind of control or bay is a
## new module, not a change to this class. docs/dev/arcade.md has the contract.
##
## In code the cabinet is the machine and the board is its media, the way a handheld
## is its own machine and a cartridge its media: pulling the board powers it off.
class_name RetroSystemModelArcadeCabinet
extends RetroSystemModel

## The cabinet's outer box: width x height x depth to the control panel's front, with
## the origin on the floor at the centre of the base.
const SIZE := Vector3(0.66, 1.80, 0.87)
const SIZE_CENTER := Vector3(0.0, 0.90, 0.035)

## The cabinet's shape, set by its scene (DevTools/gen/gen_arcade_cabinet.gd): the generic upright's numbers
## are the defaults, a wider shooter with a tall straight screen sets its own. Collision, pointer boxes,
## the speakers and the options panel follow them.
@export var cabinet_width := 0.66
@export var cabinet_height := 1.80
## Where the marquee starts (its underside), and how far forward the monitor's glass and the marquee reach.
@export var marquee_bottom := 1.46
@export var glass_back_z := 0.12      # the front of the pointer box that stands behind the glass
@export var marquee_front_z := 0.18   # the front of the pointer box behind the marquee
## The front of the upper cabinet (above the deck): 0.40 on the generic upright, whose collision is one
## box to there; a straight screen stands further back, and the coin face below it then needs a box of its own.
@export var screen_front_z := 0.40

var _modules: Array[ArcadeModule] = []
## The model's own SpeakerL and SpeakerR, looked for once a form (audio_speaker_positions is asked every frame a cabinet
## is heard, and finding there are none is a walk over every node it has). Empty: it has none.
var _speakers: Array[Node3D] = []
var _speakers_known := false
## The monitor's look as the player set it (the machine menu's Monitor tab). Kept here,
## not on the screen module: a morph builds a new monitor, which is handed it again.
var _screen_settings := ScreenSettings.new(screen_defaults(), "arcade cabinet")
## ArcadeScreenModule's own defaults: the TV's scanline strength (the monitor is the TV's tube, arcade_crt.gdshader) and the glass's brightness.
const SCREEN_SCANLINES := 0.6
const SCREEN_GAIN := 1.1
var _screen: ArcadeScreenModule = null
var _bay: ArcadeBayModule = null
var _av_in: ArcadeAvInModule = null
var _sockets: ArcadeSocketModule = null
var _controls: Array[ArcadeControlModule] = []
var _coins: Array[ArcadeCoinModule] = []
var _pedals: Array[ArcadePedalModule] = []
var _services: Array[ArcadeServiceModule] = []
var _input: ArcadeInput = null
var _marquee_mat: StandardMaterial3D = null
## The slots a game's art hangs in (gen_arcade_cabinet.gd `_build_art`); null on a scene baked before them.
var _art_marquee: MeshInstance3D = null
var _art_sides: Array[MeshInstance3D] = []
var _marquee_title: Label3D = null
var _art_marquee_mat: StandardMaterial3D = null
var _lit := false
## The System tab's "Cabinet Art": off leaves the cabinet plain whatever is in its bay. What was
## last hung is kept, so switching it back on needs no second read of the disk.
var _art_enabled := true
var _art_wheel: Texture2D = null
var _art_cover: Texture2D = null
## The pointer slab behind a shut door: off while the door is open.
var _pointer_door: CollisionShape3D = null


func _ready() -> void:
	# The row this scene was baked from: what a game's form is derived from, and what it goes back to.
	var variant := str(get_meta(ArcadeCabinetBuilder.VARIANT_META, ""))
	_base_spec = ArcadeCabinetSpecs.variant(variant)
	if not _base_spec.is_empty():
		_base_spec["variant"] = variant
	_form_spec = _base_spec
	_variant = variant
	# Before the modules are collected: a dressed marquee is the one that lights.
	ArcadeDressing.apply(self, _variant, _form_spec)
	_collect_modules()
	ArcadeShadowBudget.trim(self)


## The row this scene was baked from ("" for a scene that names none), which a mod's dressing picks by.
var _variant := ""
## A generated cabinet's cash box (ArcadeCashBox), made with its first modules; a model cabinet has its own (FromModel).
var _cash: ArcadeCashBox = null


## A generated cabinet (its bay the builder's, BayFloor and all) gets a cash box in a vault behind its coin doors, and every coin
## door it has, after a morph its new ones too, puts its coins in it.
func _ensure_cash_box() -> void:
	if _cash == null:
		if find_child("FromModel", true, false) != null:
			return
		var bay := find_child("Bay", true, false) as Node3D
		if bay == null or bay.get_node_or_null("BayFloor") == null:
			return
		_cash = ArcadeCashBox.new()
		_cash.name = "CashBox"
		add_child(_cash)
	_cash.setup(self, _coins)
	for c in _coins:
		_cash.take_coins(c)


## The coin entry units' slots (ArcadeCoinEntries) behind a generated cabinet's coin doors: each unit's lit entry on its door's plate,
## its slit where the door's slot is, its mechanism through the panel behind; the door's slot follows the slit while one is in. The
## form's currency is its spec's "coin" (ArcadeCoins kind), the RETRO XR token when it names none. A model cabinet builds its own
## (ArcadeCabinetFromModel); none in a preview, whose cabinet keeps its plain doors. After a morph, for the form's new doors.
func _build_coin_entries() -> void:
	if not is_inside_tree() or get_viewport() != get_tree().root or find_child("FromModel", true, false) != null:
		return
	var host := CoverSlots.host_of(self)
	if host == null:
		return
	var entries := ArcadeCoinEntries.on(host)
	var kind := str(_form_spec.get("coin", ArcadeCoins.TOKEN))
	entries.default_kind = kind if ArcadeCoins.has_kind(kind) else ArcadeCoins.TOKEN
	var seat := Transform3D(Basis.IDENTITY, Vector3(-ArcadeCoinEntry.SLIT.x, 0.045, 0.006))
	for door in _coins:
		if is_instance_valid(door) and str(door.name).begins_with("CoinDoor"):
			entries.build(door.player, door, seat, door, true)
	entries.doors_built()


## Find the modules by type and attach the ones not attached yet (all of them on the first call; after a
## morph, the form's new ones: the bay and the composite input stay as they were).
func _collect_modules() -> void:
	var known: Dictionary = {}
	for m in _modules:
		if is_instance_valid(m):
			known[m] = true
	_modules.clear()
	_controls.clear()
	_coins.clear()
	_pedals.clear()
	_services.clear()
	_screen = null
	_sockets = null
	_speakers_known = false
	for n in find_children("*", "ArcadeModule", true, false):
		var m := n as ArcadeModule
		_modules.append(m)
		if not known.has(m):
			m.attach(self)
			if m is ArcadeServiceModule:
				(m as ArcadeServiceModule).pressed.connect(_on_service_pressed)
		match m.kind:
			ArcadeProfiles.KIND_SCREEN:
				_screen = m as ArcadeScreenModule
			ArcadeProfiles.KIND_BAY:
				_bay = m as ArcadeBayModule
			ArcadeProfiles.KIND_AV_IN:
				_av_in = m as ArcadeAvInModule
			ArcadeProfiles.KIND_SOCKETS:
				_sockets = m as ArcadeSocketModule
			ArcadeProfiles.KIND_STICK_BUTTONS:
				_controls.append(m as ArcadeControlModule)
			ArcadeProfiles.KIND_COIN:
				_coins.append(m as ArcadeCoinModule)
			ArcadeProfiles.KIND_PEDAL:
				_pedals.append(m as ArcadePedalModule)
			ArcadeProfiles.KIND_SERVICE:
				_services.append(m as ArcadeServiceModule)
	_controls.sort_custom(func(a: ArcadeControlModule, b: ArcadeControlModule) -> bool: return a.player < b.player)
	_front_cache = NAN
	_ensure_cash_box()
	_apply_screen_look()
	var marquee := find_child("Marquee", true, false) as MeshInstance3D
	_marquee_mat = null
	if marquee != null and marquee.mesh != null:
		var active := marquee.get_active_material(0)
		if active is StandardMaterial3D and not active.has_meta(&"arcade_own_copy"):
			# Its own copy to light: a mod's paint (ArcadeDressing) is shared by the cabinets it dresses, and the stock marquee's
			# material is its mesh's, shared by every cabinet of the scene (lit or put out on one, every copy followed).
			active = (active as StandardMaterial3D).duplicate()
			active.set_meta(&"arcade_own_copy", true)
			if marquee.material_override != null:
				marquee.material_override = active
			else:
				marquee.set_surface_override_material(0, active)
		if active is StandardMaterial3D:
			_marquee_mat = active as StandardMaterial3D
	_art_marquee = find_child("MarqueeArt", true, false) as MeshInstance3D
	if _art_marquee == null:
		_art_marquee = _model_marquee_art()
	_marquee_title = find_child("MarqueeTitle", true, false) as Label3D
	_art_sides.clear()
	for n in ["SideArtL", "SideArtR"]:
		var side := find_child(n, true, false) as MeshInstance3D
		if side != null:
			_art_sides.append(side)


var _far_idle := FarIdle.new()


func _process(delta: float) -> void:
	# Switched off (no core) and nobody within reach: the panel steps ten times a second (FarIdle).
	var host := get_parent()
	delta = _far_idle.step(self, delta, host != null and not bool(host.get("is_powered_on")))
	if delta < 0.0:
		return
	for m in _modules:
		# (a door the morph has just taken down, until the modules are collected again)
		if is_instance_valid(m):
			m.tick(delta)
	_hookup_wait -= delta
	if _hookup_wait <= 0.0:
		_hookup_wait = HOOKUP_POLL
		_poll_hookup()
	if _watch_descriptors:
		_descriptor_wait -= delta
		if _descriptor_wait <= 0.0:
			_descriptor_wait = DESCRIPTOR_POLL
			_poll_descriptors()


## Where a cabinet's weight is, up from the floor: the heavy base and the board and PSU in the bay,
## not the marquee. Low, so it resists tipping by itself.
const CENTER_OF_MASS_Y := 0.40
## The modules of one kind (ArcadeProfiles.KIND_*), for the probe and the tests.
func modules_of_kind(kind: StringName) -> Array[ArcadeModule]:
	var out: Array[ArcadeModule] = []
	for m in _modules:
		if m.kind == kind:
			out.append(m)
	return out


func arcade_input() -> ArcadeInput:
	return _input


## Is `ctrl` holding, or reaching for, a control on one of this cabinet's panels (ArcadePanelHands.reaching)? RetroSystem
## does not let such a hand pick the cabinet up: the fist round a stick would fill the carry ring.
func hand_busy(ctrl: XRController3D) -> bool:
	for c in _controls:
		if is_instance_valid(c) and c.hand_reaching(ctrl):
			return true
	return false


# ── what this hardware is ───────────────────────────────────────────────────

func brings_own_body() -> bool:
	return true


## Spawned, a cabinet is handed to the hand that asked for it like any machine, and the player
## stands it where they want it (it used to be set on the floor a stride away).
func spawns_on_floor() -> bool:
	return false


## Notices float in front of the monitor, PARALLEL to it (the tube is tilted back, so is the
## notice), half a metre off the glass and clear of the cabinet, so none of it is inside the
## geometry. Taken from the screen's own transform, so it follows the model if the monitor moves.
const TOAST_DISTANCE := 0.5


func toast_anchor() -> Variant:
	var screen := _screen.get_screen() if _screen != null else null
	if screen == null:
		return Vector3(0.0, 1.30, 0.85)
	var xf: Transform3D = global_transform.affine_inverse() * screen.global_transform
	var basis := xf.basis.orthonormalized()
	# From the middle of the glass, not the node's origin: a model's Screen mesh is drawn where the monitor is with its node at
	# the cabinet's own origin, on the floor, and the notice came up half buried in it (the owner, 2026-11-14).
	var middle := xf * screen.get_aabb().get_center() if screen is MeshInstance3D else xf.origin
	return Transform3D(basis, middle + basis.z * TOAST_DISTANCE)


## The options panel stands IN FRONT of the cabinet, in the middle, at eye height, a step out from its front (the control
## panel's edge): readable where the player stands, not floating above a 1.8 m box where nobody can see it, nor off to its
## side (the owner, 2026-11-17: "can you put it in front of the cabinet instead ... rather than off to the side").
const OPTIONS_PANEL_Y := 1.30
const OPTIONS_PANEL_OUT := 0.40


func options_panel_anchor(_panel_size: Vector2) -> Variant:
	return Vector3(0.0, OPTIONS_PANEL_Y, _front_z() + OPTIONS_PANEL_OUT)


## How far forward the cabinet reaches (its control panel's front edge), in its own frame: what it draws, measured once (the
## cabinet's footprint is its shell's, 0.40, or a form's).
var _front_cache := NAN


func _front_z() -> float:
	if not is_nan(_front_cache):
		return _front_cache
	var front := _footprint_rect().end.y
	var to_me := global_transform.affine_inverse()
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var b := (to_me * mi.global_transform) * mi.get_aabb()
		# (the cabinet's own parts: nothing standing far out in front of it, a cord, a dancer's stage)
		if b.end.z < front + 0.5:
			front = maxf(front, b.end.z)
	_front_cache = front
	return front


## Picked up by HOLDING the grab on it for one second, ring filling: a cabinet is not
## something to carry off with a stray squeeze or click.
## The two speakers of an upright, in the cabinet's own space: a stereo pair low in the
## front, either side of the coin door, facing the player (the apron and kick panel, not the
## monitor's height). Left first. SystemAudio puts the voices here when no TV is connected,
## so the sound comes from the cabinet's front rather than from the middle of its body.
## JAMMA itself carries one mono channel; a stereo board uses this pair, and a mono one
## drives both at once. A 3.1 with a centre is not a cabinet layout, so there is none.
const SPEAKER_L := Vector3(-0.22, 0.34, 0.44)
const SPEAKER_R := Vector3(0.22, 0.34, 0.44)


## A third of the width out of the middle: 0.22 on the 0.66 upright, further out on a wider cabinet.
func audio_speaker_positions() -> PackedVector3Array:
	# A model that says where its speakers are (SpeakerL / SpeakerR anchors: the NAOMI Universal's under its tube) is heard from
	# there, in the machine's frame as the rest are.
	if not _speakers_known or _speakers.any(func(n: Variant) -> bool: return not is_instance_valid(n)):
		_find_speakers()
	var host := get_parent() as Node3D
	if not _speakers.is_empty() and host != null and _speakers[0].is_inside_tree():
		var to_host := host.global_transform.affine_inverse()
		return PackedVector3Array([to_host * _speakers[0].global_position, to_host * _speakers[1].global_position])
	var x := cabinet_width / 3.0
	return PackedVector3Array([Vector3(-x, SPEAKER_L.y, SPEAKER_L.z), Vector3(x, SPEAKER_R.y, SPEAKER_R.z)])


func _find_speakers() -> void:
	_speakers.clear()
	_speakers_known = true
	var l := find_child("SpeakerL", true, false) as Node3D
	var r := find_child("SpeakerR", true, false) as Node3D
	if l != null and r != null:
		_speakers.assign([l, r])


func grab_hold_seconds() -> float:
	return HoldToGrab.DEFAULT_SECONDS


# ── guns in holsters ────────────────────────────────────────────────────────

## The gun a gun cabinet wears (DevTools/gen/gen_arcade_gun.gd), and where its cord leaves it
## in the gun's own frame: the same number the gun scene has, which a test pins.
const GUN_SCENE := "res://Scenes/Objects/peripherals/arcade_light_gun.tscn"
const GUN_CORD_BOSS := Vector3(0.0, -0.098, 0.056)
## The gun's grab point in its own frame. A snap zone seats an object by its grab point, not
## its origin, so the well is put where the holster's marker AND this point meet: that is what
## leaves the gun's origin exactly on the marker.
const GUN_GRAB := Transform3D(Basis.IDENTITY, Vector3(0.0, -0.040, 0.048))


## The guns this cabinet is WIRED to, one per holster marker, or [] for a cabinet with sockets
## instead. RetroSystem builds them with the machine, hangs them in their holsters and locks
## the ports (the Famicom's pads work the same way).
func captive_controllers() -> Array[String]:
	var out: Array[String] = []
	if _sockets != null:
		var scene := _sockets.gun_scene if not _sockets.gun_scene.is_empty() else GUN_SCENE
		for i in _sockets.holster_count():
			out.append(scene)
	return out


## Where each gun's well is, in this model's frame: the holster marker with the gun's grab
## point on it (see GUN_GRAB), which puts the gun itself on the marker.
func captive_controller_rests() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for h in gun_origins():
		out.append(h * GUN_GRAB)
	return out


## The swivel each gun is FIXED to, in the order of the guns: {"pivot": the marker, "local": the pivot's place in the
## gun's own frame, "lever": whether a hand turns it by where it is}, or {} for a gun that hangs in a holster and
## can be carried (an Operation Wolf Uzi or a Silent Scope rifle never leaves the cabinet: RetroSystem fixes it with
## LightGun.fix_to_mount).
func captive_gun_mounts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _sockets == null:
		return out
	for i in _sockets.holster_count():
		var pivot := _sockets.pivot_node(i)
		if pivot == null:
			out.append({})
			continue
		var rest := _sockets.find_child("Holster%d" % (i + 1), true, false) as Node3D
		out.append({"pivot": pivot, "local": rest.global_basis.inverse() * (pivot.global_position - rest.global_position),
			"lever": bool(pivot.get_meta("lever", false))})
	return out


## What this form is wired to besides its guns: hand-held gear on a cord (a Taiko drummer's sticks, a guitar: ArcadeGearRack builds them), one row per `GearRest` marker the form has built:
## `{scene, kind, player, side, rest: where the gear lies, in this model's frame, entry: where its cord goes into the cabinet (the marker's `Entry` child, a node the cord is tied to), cord: its
## length, front: the way the face it goes into looks, in this model's frame (the cord hangs down it)}`. The markers carry the player and the face themselves: a stick's lie on its player's
## panel, a guitar's on the cabinet's front beside the screen.
func captive_gear() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var inv := global_transform.affine_inverse()
	for found: Node in find_children("GearRest*", "Marker3D", true, false):
		var marker := found as Marker3D
		if marker == null or not marker.has_meta(&"scene"):
			continue
		out.append({
			"scene": str(marker.get_meta(&"scene")), "kind": str(marker.get_meta(&"gear")), "player": int(marker.get_meta(&"player", 0)), "side": int(marker.get_meta(&"side")),
			"rest": inv * marker.global_transform, "entry": marker.get_node_or_null("Entry"), "cord": float(marker.get_meta(&"cord", 0.95)),
			"front": marker.get_meta(&"front", Vector3.BACK) as Vector3,
		})
	return out


## Where each gun's origin hangs, in this model's frame: the holster markers.
func gun_origins() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	if _sockets == null:
		return out
	var inv := global_transform.affine_inverse()
	for i in _sockets.holster_count():
		out.append(inv * _sockets.holster_transform(i))
	return out


## Each cord at rest, from the gun's butt to where it goes into the cabinet: down the front,
## round a U near the floor and back up to the entry. A gun hung in its holster is a few
## centimetres from the hole its metre and a half of cord goes into, and the straight line
## between the two would pack the cord into arches; the U spends the length instead. How deep
## it goes is solved against the rope's own length.
func captive_cord_routes(length: float) -> Array:
	var out: Array = []
	if _sockets == null:
		return out
	var inv := global_transform.affine_inverse()
	var origins := gun_origins()
	for i in origins.size():
		var boss: Vector3 = origins[i] * GUN_CORD_BOSS
		var entry: Vector3 = inv * _sockets.cord_entry(i)
		out.append(_gun_route(boss, entry, length))
	return out


func _gun_route(boss: Vector3, entry: Vector3, length: float) -> PackedVector3Array:
	var lo := 0.03                       # lowest the U may go: just off the floor
	var hi := minf(boss.y - 0.25, 0.55)
	if CaptiveCord.polyline_length(_gun_route_at(boss, entry, lo)) <= length:
		return _gun_route_at(boss, entry, lo)
	if CaptiveCord.polyline_length(_gun_route_at(boss, entry, hi)) >= length:
		return _gun_route_at(boss, entry, hi)
	for _i in 24:
		var mid := (lo + hi) * 0.5
		# The higher the bottom of the U, the shorter the cord it uses.
		if CaptiveCord.polyline_length(_gun_route_at(boss, entry, mid)) > length:
			lo = mid
		else:
			hi = mid
	return _gun_route_at(boss, entry, (lo + hi) * 0.5)


func _gun_route_at(boss: Vector3, entry: Vector3, bottom: float) -> PackedVector3Array:
	var x := boss.x
	var down_z := boss.z + 0.06
	var up_z := boss.z - 0.045
	return PackedVector3Array([
		boss,
		Vector3(x, boss.y - 0.03, boss.z + 0.03),
		Vector3(x, boss.y - 0.09, down_z),
		Vector3(x, bottom + 0.06, down_z),
		Vector3(x, bottom, (down_z + up_z) * 0.5),
		Vector3(x, bottom + 0.06, up_z),
		Vector3(x, 0.45, up_z - 0.12),
		Vector3(entry.x, 0.50, entry.z + 0.07),
		Vector3(entry.x, entry.y - 0.05, entry.z + 0.025),
		Vector3(entry.x, entry.y - 0.012, entry.z + 0.006),
		entry,
	])


func get_builtin_screen() -> MeshInstance3D:
	return _screen.get_screen() if _screen != null else null


func channel_screens() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if _screen != null and _screen.get_screen() != null:
		out.append(_screen.get_screen())
	return out


## The cabinet says how many sockets it has; SystemInfo's native_ports is the
## console's and does not get a vote.
## The monitor for F11 on a desk and focus mode in a headset (TvFullscreen.panels_for asks a system's model
## first): one panel, or none on a form that has no tube. A cabinet is not a handheld, so without this it had
## no picture to take and both did nothing.
func fullscreen_panels() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var panel := _screen.fullscreen_panel() if _screen != null else {}
	if not panel.is_empty():
		out.append(panel)
	return out


func get_controller_port_count() -> int:
	return _sockets.seat_count() if _sockets != null else 0


func port_count_is_fixed() -> bool:
	return true


func configure_controller_ports(port_zones: Array) -> void:
	if _sockets != null:
		_sockets.seat_zones(port_zones)
	hide_port_placeholders(port_zones)


## The base the cabinet stands on: the
## shell's width by its 0.80 m depth, origin in the middle on the floor, or the rectangle its form covers
## (a cockpit, a stage: ArcadeCabinetBuilder.FOOTPRINT_META).
func ground_footprint() -> Vector2:
	return _footprint_rect().size


## Where the middle of that rectangle is, (x, z) in the cabinet's frame: the origin for the shell alone.
func ground_footprint_center() -> Vector2:
	return _footprint_rect().get_center()


func _footprint_rect() -> Rect2:
	var shell := Rect2(Vector2(-cabinet_width * 0.5, -0.40), Vector2(cabinet_width, 0.80))
	return get_meta(ArcadeCabinetBuilder.FOOTPRINT_META, shell) as Rect2


func configure_cartridge_slot(slot: Node3D) -> void:
	if _bay != null:
		_bay.configure_slot(slot)
		var marker := _bay.mount_marker()
		if marker != null:
			_build_bay_mount(marker)
		elif find_child(NaomiHookup.BOARD_JAMMA_EDGE, true, false) != null:
			# Its JAMMA board is part of the model: a fresh one comes with the harness on the board's edge.
			var sys := get_parent()
			if sys != null and not bool(sys.get("_restoring_from_save")):
				_seed_board_harness.call_deferred()


func _seed_board_harness() -> void:
	var sys := get_parent() as Node3D
	if sys == null or not sys.is_inside_tree():
		return
	var home: Node = sys.get_tree().current_scene
	NaomiHookup.seed_board_harness(self, home if home != null else sys.get_parent())


# ── the bay is a separate object ─────────────────────────────────────────────

const SNAP_ZONE_SCENE := preload("res://addons/godot-xr-tools/objects/snap_zone.tscn")

## The compartment's mount: a snap zone that takes an ArcadeBayUnit and holds it rigid, the way the
## 32X's accessory mount holds a spacer. Null on a cabinet whose scene has no `BayMount`.
var _mount: XRToolsSnapZone = null
## The bay clipped in, kept so its collision exception can be undone after it is gone.
var _docked: ArcadeBayUnit = null


## A snap zone at the mount marker. 12 cm of reach: the bay is a box a hand brings, and the zone
## sits in a compartment whose door is the only way to it.
func _build_bay_mount(marker: Node3D) -> void:
	_mount = SNAP_ZONE_SCENE.instantiate() as XRToolsSnapZone
	_mount.name = "BayMountZone"
	_mount.snap_require = ArcadeBayUnit.GROUP
	_mount.grab_distance = 0.12
	_mount.snap_filter = _accepts_bay
	marker.add_child(_mount)
	_mount.has_picked_up.connect(_on_bay_docked)
	_mount.has_dropped.connect(_on_bay_undocked)
	var sys := get_parent()
	if sys != null and not bool(sys.get("_restoring_from_save")):
		_seed_default_bay.call_deferred()


## One bay in the mount, and only one this cabinet could be playing: not one a cable already gives
## to another cabinet.
func _accepts_bay(obj: Node3D) -> bool:
	var unit := obj as ArcadeBayUnit
	if unit == null:
		return false
	var host := unit.get_host()
	return host == null or host == get_parent()


## A fresh cabinet comes with its own kind of bay already in the mount -- never on a restore, which
## is the whole truth about what is in there (the saved bay, a different one, or none).
func _seed_default_bay() -> void:
	if _mount == null or not is_instance_valid(_mount) or _mount.has_snapped_object():
		return
	var kind := _bay.bay_kind if _bay != null else ArcadeProfiles.BAY_JAMMA
	var packed := ArcadeBayUnit.scene_for(kind)
	var sys := get_parent() as Node3D
	if packed == null or sys == null or not sys.is_inside_tree():
		push_warning("[ArcadeCabinet] no default %s bay seeded (scene=%s, system=%s, in tree=%s)" % [kind,
				str(packed != null), str(sys != null), str(sys != null and sys.is_inside_tree())])
		return
	var unit := packed.instantiate() as ArcadeBayUnit
	# Where an expansion's default occupant goes: the room. A test builds its machines under a root of
	# its own, so the machine's own parent is the fallback.
	var home: Node = sys.get_tree().current_scene
	if home == null:
		home = sys.get_parent()
	home.add_child(unit)
	unit.global_position = sys.global_position
	_mount.pick_up_object(unit)
	# A NAOMI in a cabinet with its leads comes wired (NaomiHookup.seed_cords).
	if ArcadeProfiles.is_naomi_bay(kind):
		NaomiHookup.seed_cords.call_deferred(self, unit, home)


## Put a saved bay back in the mount (RetroSystem.restore_bay), bypassing the reach.
func restore_bay_mount(unit: ArcadeBayUnit) -> void:
	if _mount != null and unit != null:
		_mount.pick_up_object(unit)


## The bay in the mount, or null.
func docked_bay() -> ArcadeBayUnit:
	return _docked if is_instance_valid(_docked) else null


func _on_bay_docked(what: Node3D) -> void:
	var unit := what as ArcadeBayUnit
	var sys := get_parent() as RetroSystem
	if unit == null or sys == null:
		return
	_docked = unit
	# It stands inside the cabinet's own box: neither pushes the other.
	sys.add_collision_exception_with(unit)
	sys.link_bay(unit, ArcadeBayUnit.DOCK)


func _on_bay_undocked() -> void:
	var unit := _docked
	_docked = null
	var sys := get_parent() as RetroSystem
	if sys == null:
		return
	if is_instance_valid(unit):
		sys.remove_collision_exception_with(unit)
	if sys.bay_link_kind() == ArcadeBayUnit.DOCK:
		sys.unlink_bay(null)


## RetroSystem told us a bay is the one now in use: the door gates a docked bay's slot (a cabled
## one stands open to whoever reaches it).
func on_bay_linked(bay: ArcadeBayUnit, how: String) -> void:
	if _bay == null:
		return
	if how == ArcadeBayUnit.DOCK:
		_bay.set_gated_slot(bay.slot)
	else:
		_bay.set_gated_slot(null)
		bay.slot.enabled = true


func on_bay_unlinked(_bay_unit: ArcadeBayUnit) -> void:
	if _bay != null:
		_bay.set_gated_slot(null)


## The system this cabinet plays with no bay in it: its own bay kind's first (the generic cabinet's JAMMA is `arcade`, the MVS cabinet's `neogeo`).
## Read from the cabinet's scene, never remembered, so a cabinet saved while another kind of bay was in it cannot bring that system back as its own.
func own_system() -> String:
	var systems := bay_kind_systems()
	return str(systems[0]) if not systems.is_empty() else ""


## Every system this cabinet's bay takes (its bay kind's list): a cabinet whose bay takes JAMMA boards and NAOMI
## carts plays whichever is in it (RetroSystem follows the seated board's system: docs/dev/naomi-jvs.md, phase 1).
func bay_kind_systems() -> Array:
	var kind := _bay.bay_kind if _bay != null else ArcadeProfiles.BAY_JAMMA
	return ArcadeProfiles.bay_kinds().get(kind, {}).get("systems", [])


## What the screen shows: the board's picture, or -- while the compartment holds no unit -- whatever machine is
## cabled to the cabinet's composite input (ArcadeAvInModule.external_picture). Nothing cabled, nothing in
## the bay: the dark tube, as before.
## How often the cords of a NAOMI in the bay are looked at (seconds): a plug going in shows within that.
const HOOKUP_POLL := 0.25
var _hookup_wait := 0.0
## What the cabinet gets from a NAOMI in its bay (NaomiHookup.state): all true for any other board, and in a
## cabinet without the NAOMI leads.
var _hookup: Dictionary = {}


func _poll_hookup() -> void:
	var sys := get_parent()
	var bay: Node = sys.call("get_bay") if sys != null and sys.has_method("get_bay") else null
	var now := NaomiHookup.state(self, bay)
	if now == _hookup:
		return
	_hookup = now
	var missing: Array = now.get("missing", [])
	if missing.is_empty():
		print("[Arcade] NAOMI hookup: everything plugged in")
	else:
		print("[Arcade] NAOMI hookup: missing %s" % ", ".join(PackedStringArray(missing)))


## What is not plugged in for the NAOMI in the bay, in words ([] when it all is, or it is not a NAOMI).
func hookup_missing() -> Array:
	return _hookup.get("missing", []) as Array


## True while the NAOMI's JVS is not reaching the cabinet's I/O board: the panel and the coins do nothing.
func input_cut() -> bool:
	return not bool(_hookup.get("input", true))


## Which of the NAOMI's two channels reach the amplifier: {"gated": the cabinet is wired and holds a NAOMI,
## "left", "right"}.
func audio_gate() -> Dictionary:
	if _hookup.is_empty() or (_hookup.get("missing", []) as Array).is_empty():
		return {"gated": false, "left": true, "right": true}
	return {"gated": true, "left": bool(_hookup.get("audio_l", true)), "right": bool(_hookup.get("audio_r", true))}


func host_picture() -> Texture2D:
	# A NAOMI whose VGA is not on the monitor (or which has no power) shows nothing.
	if not bool(_hookup.get("video", true)):
		return null
	if _attracting():
		return get_parent().call("attract_picture") as Texture2D
	var own := super.host_picture()
	if _av_in == null:
		return own
	var ext := _av_in.external_picture()
	return ext if ext != null else own


## The cabinet is on and only SHOWING its game (RetroSystem.attracting): no core runs, the glass shows the
## game's video or its still.
func _attracting() -> bool:
	var host := get_parent()
	return host != null and bool(host.get("attracting")) and host.has_method("attract_picture")


## True while the glass shows the attract's picture (its aspect is the picture's own).
func attract_picture_active() -> bool:
	return _attracting() and get_parent().call("attract_picture") != null


## True while the screen is showing a cabled machine rather than the board (its aspect is the picture's own).
func external_picture_active() -> bool:
	return _av_in != null and _av_in.external_picture() != null


## The cabinet's composite input block, or null on a cabinet that has none.
func av_in() -> ArcadeAvInModule:
	return _av_in


## RetroSystem told us a cord moved on one of the cabinet's A/V sockets.
func on_av_in_changed() -> void:
	if _av_in != null:
		_av_in.refresh()


## The cabinet is playing a different system now (RetroSystem.link_bay): the panels read their key
## and button maps by system, so they are read again.
func on_machine_system_changed() -> void:
	if _input != null:
		_input.reload_bindings()


func configure_cable_attach(attach_point: Node3D) -> void:
	# A cabinet has no video-out cord: its monitor is part of it.
	attach_point.visible = false


## The generic power button goes inside the bay, beside the board, where the switch
## is on a real cabinet. Reset and open have nothing to do here.
func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	reset_btn.set_active(false)
	reset_btn.hide()
	eject_btn.set_active(false)
	eject_btn.hide()
	var seat: Node3D = _bay.power_switch_seat() if _bay != null else null
	var switch_at: Variant = _meta_or_null(POWER_SWITCH_META)
	if switch_at is Transform3D:
		power_btn.global_transform = global_transform * (switch_at as Transform3D)
		var face := power_btn.get_node_or_null("ButtonMesh") as Node3D
		if face != null:
			face.hide()
		var cap: Variant = _meta_or_null(POWER_SWITCH_MESH_META)
		if cap is MeshInstance3D and is_instance_valid(cap):
			power_btn.set_button_mesh(cap as MeshInstance3D)
			if str((cap as Node).name).contains("Rocker"):
				# A rocker rocks: it stays over to one side while the machine is on and to the other while it is off, and is not
				# pushed in and let back out as a button is (the owner, 2026-12-08: "acts more like a button than a switch").
				power_btn.depress_depth = 0.0
				_rocker_hold(power_btn, cap as MeshInstance3D)
			else:
				power_btn.depress_depth = POWER_SWITCH_TRAVEL
				power_btn.set_depress_axis_world(-power_btn.global_basis.y)
	elif seat != null:
		power_btn.global_transform = seat.global_transform
	var lbl := power_btn.get_node_or_null("ButtonLabel") as Label3D
	if lbl != null:
		lbl.hide()


## Half the rocker's throw, degrees. Every model draws it OFF (sega/arcade/common/rocker.py:
## its top half thrown out, the faces about 20 and 9 degrees off the panel), so OFF is as
## drawn and ON is twice this on: the lower half then stands out as the upper did (it was
## 7 either way of the drawn pose, which left ON nearly flush: "they don't move far enough").
const ROCKER_DEG := 8.0


## Take the model's rocker as the power switch (RetroSystemModel.build_power_rocker, a
## RockerSwitch on the cap): it rocks about the switch's long axis, square to `button`'s +Y
## (out of the switch) and the cabinet's up, round the middle of its own mesh, and stays
## where it is thrown. Every rocker a model draws has its I on the UPPER half (sega/arcade/
## common/rocker.py, used by every candy and Konami cabinet), and a rocker is on with its
## I half in (the owner, 2026-12-14: "the power rocker switch seems to go in on the wrong
## side when it is turned on"). The cabinet's attract ON counts as ON
## (RetroSystem._update_power_button_visual moves it).
func _rocker_hold(button: VRButton, cap: MeshInstance3D) -> void:
	if power_rocker() != null:
		_set_rocker(_powered())
		return
	var out := (global_basis.inverse() * button.global_basis.y).normalized()
	build_power_rocker(button, cap, out, Vector3.UP, ROCKER_DEG, -ROCKER_DEG)
	button.hide()
	print("[ArcadeCabinet] %s: the power rocker's I half (the upper) goes in for on" % name)
	_set_rocker(_powered())


func _powered() -> bool:
	var host := get_parent()
	return host != null and (host.get("is_powered_on") == true or host.get("attracting") == true)


## The rocker over to its on side or its off side.
func _set_rocker(on: bool) -> void:
	var sw := power_rocker()
	if sw != null:
		sw.set_on(on, false)


## The rocker's side for the tests: true when it stands on.
func rocker_on() -> bool:
	var sw := power_rocker()
	return sw != null and sw.is_on()


## On the cabinet: the model's mesh (a MeshInstance3D) its pointer area takes instead of the generic boxes
## (ArcadeCabinetFromModel sets it).
const POINTER_MESH_META := &"arcade_pointer_mesh"
## On the cabinet: its whole collision as boxes (an Array of AABB, the cabinet's frame), in place of the generic shell's
## (ArcadeCabinetFromModel.solid_boxes).
const SHELL_BOXES_META := &"arcade_shell_boxes"
## On the cabinet: its whole collision as convex pieces (an Array of PackedVector3Array, the cabinet's frame), in place of any
## boxes (ArcadeCabinetFromModel.solid_hulls).
const SHELL_HULLS_META := &"arcade_shell_hulls"
## On the cabinet: where its main switch is (a Transform3D in the cabinet's frame, the button's +Y out of the switch):
## the power button goes there with its own look hidden, so the model's switch is what is seen and pressed.
const POWER_SWITCH_META := &"arcade_power_switch"
## On the cabinet: the model's own switch mesh (a MeshInstance3D), taken as the power button's cap: outlined when aimed at, pushed
## in POWER_SWITCH_TRAVEL along the button's -Y when pressed.
const POWER_SWITCH_MESH_META := &"arcade_power_switch_mesh"
const POWER_SWITCH_TRAVEL := 0.0025


## On the cabinet: a generated cabinet's cash vault (an AABB, the cabinet's frame), cut out of its collision and its pointer
## boxes (ArcadeCashBox).
const CASH_VAULT_META := &"arcade_cash_vault"


## A meta value, or null when the cabinet has none. `get_meta(key, null)` still warns on a missing key: Godot takes a
## null default as no default.
func _meta_or_null(key: StringName) -> Variant:
	return get_meta(key) if has_meta(key) else null


## `boxes` with `hole` cut out of each that meets it: the part of each below the hole, above it, then (at its height) behind
## and in front of it, then (at its height and depth) left and right of it. Pure.
static func carve(boxes: Array[AABB], hole: AABB) -> Array[AABB]:
	var out: Array[AABB] = []
	for b in boxes:
		var i := b.intersection(hole)
		if i.size.x <= 0.0 or i.size.y <= 0.0 or i.size.z <= 0.0:
			out.append(b)
			continue
		var lo := b.position
		var hi := b.end
		var cuts: Array[AABB] = [
			AABB(lo, Vector3(hi.x - lo.x, i.position.y - lo.y, hi.z - lo.z)),
			AABB(Vector3(lo.x, i.end.y, lo.z), Vector3(hi.x - lo.x, hi.y - i.end.y, hi.z - lo.z)),
			AABB(Vector3(lo.x, i.position.y, lo.z), Vector3(hi.x - lo.x, i.size.y, i.position.z - lo.z)),
			AABB(Vector3(lo.x, i.position.y, i.end.z), Vector3(hi.x - lo.x, i.size.y, hi.z - i.end.z)),
			AABB(Vector3(lo.x, i.position.y, i.position.z), Vector3(i.position.x - lo.x, i.size.y, i.size.z)),
			AABB(Vector3(i.end.x, i.position.y, i.position.z), Vector3(hi.x - i.end.x, i.size.y, i.size.z)),
		]
		for c in cuts:
			if c.size.x > 0.0005 and c.size.y > 0.0005 and c.size.z > 0.0005:
				out.append(c)
	return out


## One box per solid part, leaving the bay open so a board can be carried into it.
## A single box would have kept every hand and board out of the cabinet it plugs into. Run again after a
## morph (the shape may be another): the boxes it added the last time go first.
func configure_collision(host: Node3D) -> void:
	for child in host.get_children():
		if child is CollisionShape3D and str(child.name).begins_with("CabinetBox"):
			host.remove_child(child)
			child.queue_free()
	var w := cabinet_width
	var hw := w * 0.5
	var boxes: Array[AABB] = [
		AABB(Vector3(-hw, 0.00, -0.40), Vector3(w, 0.10, 0.80)),      # base
		AABB(Vector3(-hw, 0.10, -0.40), Vector3(0.02, 0.40, 0.80)),      # left of the bay
		AABB(Vector3(hw - 0.02, 0.10, -0.40), Vector3(0.02, 0.40, 0.80)),       # right of the bay
		AABB(Vector3(-hw, 0.10, -0.40), Vector3(w, 0.40, 0.02)),      # behind the bay
		# The upper body is a HOLLOW shell, not a block: a player leaning into the cabinet reaches the bay
		# from above (the compartment has no ceiling), and a solid block over it was an invisible wall.
		AABB(Vector3(-hw, 0.50, -0.40), Vector3(0.02, cabinet_height - 0.50, screen_front_z + 0.40)),      # left wall
		AABB(Vector3(hw - 0.02, 0.50, -0.40), Vector3(0.02, cabinet_height - 0.50, screen_front_z + 0.40)),      # right wall
		AABB(Vector3(-hw, 0.50, -0.40), Vector3(w, cabinet_height - 0.50, 0.02)),      # back wall
		AABB(Vector3(-hw, 0.50, screen_front_z - 0.05), Vector3(w, cabinet_height - 0.50, 0.05)),      # front wall
		AABB(Vector3(-hw, cabinet_height - 0.02, -0.40), Vector3(w, 0.02, screen_front_z + 0.40)),      # roof
		AABB(Vector3(-hw, 0.78, 0.40), Vector3(w, 0.14, 0.07)),       # control panel overhang
	]
	# A straight screen stands back from the coin face: the front between them needs its own box.
	if screen_front_z < 0.40:
		boxes.append(AABB(Vector3(-hw, 0.50, screen_front_z), Vector3(w, 0.50, 0.40 - screen_front_z)))
	# What the shape adds to the shell: a sit-down cabinet's hood over the door's swing and the wedge of glass in front of its housing.
	var solid: Array = get_meta(ArcadeCabinetBuilder.SOLID_BOXES_META, [])
	for k in solid.size():
		boxes.append(solid[k] as AABB)
	# A cabinet from a model brings its own, the whole of it.
	var shell: Array = get_meta(SHELL_BOXES_META, [])
	if not shell.is_empty():
		boxes.clear()
		for k in shell.size():
			boxes.append(shell[k] as AABB)
	# A generated cabinet's cash vault behind its coin panel (ArcadeCashBox): its room is open, cut out of what it stands in.
	var vault: Variant = _meta_or_null(CASH_VAULT_META)
	if vault is AABB:
		boxes = carve(boxes, vault as AABB)
	# [shape, position] for each piece: a cabinet from a model with convex pieces takes those, the whole of it, following its
	# surfaces; else the boxes.
	var pieces: Array = []
	var hulls: Array = get_meta(SHELL_HULLS_META, [])
	# Both from a model whose boxes were cut to its deck's slope (ArcadeCabinetFromModel._tilt_shell): the boxes left, then the
	# cut pieces.
	if hulls.is_empty() or not shell.is_empty():
		for bx: AABB in boxes:
			var shape := BoxShape3D.new()
			shape.size = bx.size
			pieces.append([shape, bx.get_center()])
	for h in hulls:
		var cshape := ConvexPolygonShape3D.new()
		cshape.points = h as PackedVector3Array
		pieces.append([cshape, Vector3.ZERO])
	var first := host.get_node_or_null("CollisionShape3D") as CollisionShape3D
	for i in pieces.size():
		var col: CollisionShape3D = first if i == 0 else CollisionShape3D.new()
		if col == null:
			continue
		col.shape = pieces[i][0] as Shape3D
		col.position = pieces[i][1] as Vector3
		if i > 0:
			col.name = "CabinetBox%d" % i
			host.add_child(col)
	_build_pointer_shapes(host)


## What a pointer (the desktop reticle, a laser) hits when it is aimed at the cabinet
## itself. One box over the whole cabinet would hit FIRST, and hide behind its front face
## every door, button and coin slot on it: a ray stops at the nearest thing, and the
## widgets are on the same layer. So these boxes stand BEHIND everything that can be
## operated: the lower block behind the door's back face, the apron behind the sockets,
## the deck and monitor behind the deck's back edge. Pointing at plain panel still
## reaches the cabinet, and pointing at a control reaches the control.
func _build_pointer_shapes(host: Node3D) -> void:
	var area := host.get_node_or_null("PointerArea") as Node3D
	if area == null:
		return
	for child in area.get_children():
		var n := str(child.name)
		if child is CollisionShape3D and (n.begins_with("PointerBox") or n.begins_with("FormBox") or n == "PointerDoor" or n == "PointerMesh"):
			area.remove_child(child)
			child.queue_free()
	# A cabinet built from a model is aimed at by the model itself: the pointer meets the surfaces it draws, through
	# its door openings, into its bay and a hatch's hollow, where these boxes (made for the generic shell) stood in front
	# of every one of them. Its body's own collision boxes are then not what a pointer meets (POINTER_BY_AREA).
	var pm := _meta_or_null(POINTER_MESH_META) as MeshInstance3D
	if is_instance_valid(pm) and pm.mesh != null:
		var base := area.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if base != null:
			base.disabled = true
		var col := CollisionShape3D.new()
		col.name = "PointerMesh"
		col.shape = pm.mesh.create_trimesh_shape()
		area.add_child(col)
		col.global_transform = pm.global_transform
		host.set_meta(InteractionResolver.POINTER_BY_AREA, true)
		_pointer_door = null
		return
	var first := area.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var w := cabinet_width
	var hw := w * 0.5
	var boxes: Array[AABB] = [
		AABB(Vector3(-hw, 0.00, -0.40), Vector3(w, 0.10, 0.77)),   # base, under the bay
		AABB(Vector3(-hw, 0.10, -0.40), Vector3(0.03, 0.40, 0.77)),   # left of the bay
		AABB(Vector3(hw - 0.03, 0.10, -0.40), Vector3(0.03, 0.40, 0.77)),    # right of the bay
		AABB(Vector3(-hw, 0.10, -0.40), Vector3(w, 0.40, 0.03)),   # behind the bay
		# The upper body is a hollow shell for a pointer too (the compartment is open to the top, and a
		# player leaning in aims down into it): both side walls, the back (which a ray from the front, past
		# every control, still ends on, so pointing at plain panel reaches the cabinet as before) and the roof.
		AABB(Vector3(-hw, 0.50, -0.40), Vector3(0.03, cabinet_height - 0.50, 0.84)),   # left wall
		AABB(Vector3(hw - 0.03, 0.50, -0.40), Vector3(0.03, cabinet_height - 0.50, 0.84)),   # right wall
		AABB(Vector3(-hw, 0.50, -0.40), Vector3(w, cabinet_height - 0.50, 0.03)),   # back wall
		AABB(Vector3(-hw, cabinet_height - 0.03, -0.40), Vector3(w, 0.03, 0.84)),   # roof
		# The front, as thin plates BEHIND everything that can be operated (the coin face, the apron, the
		# glass, the marquee), so a ray from the front still ends on the cabinet where it is aimed at plain
		# panel, and a ray from inside, aimed down into the bay, is not stopped by any of them.
		# Starts 5 cm above the compartment's top: the bay is a JAMMA shelf on a CD-ROM bay (DRIVE_H), so the
		# board stands that much higher and a ray aimed down at it from the front passes just under this plate.
		AABB(Vector3(-hw, 0.55, 0.30), Vector3(w, 0.23, 0.08)),   # coin area
		AABB(Vector3(-hw, 0.78, 0.30), Vector3(w, 0.14, 0.14)),   # apron
		AABB(Vector3(-hw, 0.92, glass_back_z - 0.05), Vector3(w, marquee_bottom - 0.92, 0.05)),   # behind the glass
		AABB(Vector3(-hw, marquee_bottom, marquee_front_z - 0.05), Vector3(w, cabinet_height - marquee_bottom, 0.05)),   # marquee
	]
	var vault: Variant = _meta_or_null(CASH_VAULT_META)
	if vault is AABB:
		# (through the panel's thickness: a pointer reaches the tray when it is open; the slab behind it stands while shut)
		boxes = carve(boxes, AABB((vault as AABB).position, (vault as AABB).size + Vector3(0.0, 0.0, 0.03)))
	for i in boxes.size():
		var col: CollisionShape3D = first if i == 0 else CollisionShape3D.new()
		if col == null:
			continue
		var shape := BoxShape3D.new()
		shape.size = boxes[i].size
		col.shape = shape
		col.position = boxes[i].get_center()
		if i > 0:
			col.name = "PointerBox%d" % i
			area.add_child(col)
	# What the form adds beyond the shell (a cockpit's seat and dash, a stage, deck wings): aimed at, the
	# cabinet. No collision for them (configure_collision): a player walks into a cockpit or onto a stage.
	var form_boxes: Array = get_meta(ArcadeCabinetBuilder.FORM_BOXES_META, [])
	for k in form_boxes.size():
		var fb: AABB = form_boxes[k]
		var fcol := CollisionShape3D.new()
		fcol.name = "FormBox%d" % (k + 1)
		var fshape := BoxShape3D.new()
		fshape.size = fb.size
		fcol.shape = fshape
		fcol.position = fb.get_center()
		area.add_child(fcol)
	# A slab behind the SHUT door, so a pointer aimed at it finds the cabinet (to pick it
	# up) and not the board standing in the bay behind it. Out of the way once it is open.
	_pointer_door = CollisionShape3D.new()
	_pointer_door.name = "PointerDoor"
	var slab := BoxShape3D.new()
	slab.size = Vector3(0.60, 0.40, 0.04)
	_pointer_door.shape = slab
	_pointer_door.position = Vector3(0.0, 0.30, 0.35)
	_pointer_door.disabled = is_lid_open()
	area.add_child(_pointer_door)
	if _bay != null and not _bay.door_changed.is_connected(_on_door_changed):
		_bay.door_changed.connect(_on_door_changed)


func _on_door_changed(open: bool) -> void:
	if is_instance_valid(_pointer_door):
		_pointer_door.disabled = open


## What is inside it is not drawn while it is shut (ArcadeInsides). None in a preview.
func _watch_insides() -> void:
	if is_inside_tree() and get_viewport() == get_tree().root and get_node_or_null("ArcadeInsides") == null:
		form_changed.connect(ArcadeInsides.on(self).again)


## Called by RetroSystem once the cabinet is parented and built: the input node lives
## on the system (the model cannot add a sibling of itself from its own _ready), and
## the cabinet stays where it was put once it comes to rest.
func attach_to_host(host: Node3D) -> void:
	_watch_insides.call_deferred()
	# The console's floating name tag has nowhere sensible to hang on a 1.8 m cabinet;
	# the marquee is where a cabinet says what it is.
	var tag := host.get_node_or_null("SystemNameLabel") as Node3D
	if tag != null:
		tag.hide()
	_input = ArcadeInput.new()
	_input.name = "ArcadeInput"
	host.add_child(_input)
	_build_coin_entries.call_deferred()
	var coins: Array = []
	for c in _coins:
		coins.append(c)
	var controls: Array = []
	for c in _controls:
		controls.append(c)
	_input.setup(host, self, controls, coins, _pedals.duplicate())
	_input.first_use.connect(func(kind: StringName) -> void:
		if is_instance_valid(host) and host.has_method("attract_first_use"):
			host.call("attract_first_use", kind))
	# The heavy base keeps the center of mass low during ordinary rigid-body motion.
	if host is RigidBody3D:
		var body := host as RigidBody3D
		body.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
		body.center_of_mass = Vector3(0.0, CENTER_OF_MASS_Y, 0.0)
		body.angular_damp = maxf(body.angular_damp, 2.0)


# ── door, saved as the lid angle ────────────────────────────────────────────

func get_lid_angle_deg() -> float:
	return _bay.get_open_deg() if _bay != null else -1.0


func set_lid_angle_deg(open_deg: float) -> void:
	if _bay != null:
		_bay.set_open_deg(open_deg)


func is_lid_open() -> bool:
	return _bay != null and _bay.is_open()


# ── the game's art ──────────────────────────────────────────────────────────

## The board (or cassette) went into the bay: dress the cabinet in its art (system.gd
## `_on_cartridge_inserted`, which every drop, restore and re-dock reaches).
func on_media_inserted(cart: Node) -> void:
	_pending_swap = ""
	var swap := _swap_target(cart)
	if not swap.is_empty():
		var host := get_parent()
		if host != null and bool(host.get("is_powered_on")):
			# Never under a running core, as a form: when the machine goes off (on_power_off).
			_pending_swap = swap
			print("[ArcadeCabinet] becoming '%s' waits: a core is running" % swap)
		else:
			_swap_to.call_deferred(swap)
			return
	_strip_game()
	if cart == null or not cart.has_method("get_rom_path"):
		print("[ArcadeCabinet] media inserted with no ROM path (%s): the cabinet's own form" % str(cart))
		_request_form(_own_form())
		return
	dress_for(str(cart.get("systemid")), str(cart.call("get_rom_path")))


## The cabinet as it stands for this game: the game's form, its art and its panels' profile. What a board seated in
## it does, and what the spawn menu's simple mode pictures a game's tile with, no board in it (CabinetAssembly).
func dress_for(systemid: String, rom_path: String) -> void:
	var art := ArcadeCabinetArt.for_rom(systemid, rom_path)
	# The generic cabinet follows the game: only a MAME-style romset has a profile (the Neo Geo,
	# Daphne and DICE cabinets keep their own panels).
	var profile: ArcadeGameProfile = null
	if ArcadeProfiles.is_arcade_system(systemid):
		profile = ArcadeGameProfile.for_rom_path(rom_path)
	if profile != null:
		print("[ArcadeCabinet] game profile for %s: %s" % [rom_path.get_file(), profile.summary()])
	else:
		print("[ArcadeCabinet] %s (%s) is not a MAME romset: no game profile" % [rom_path.get_file(), systemid])
	# The form first (it builds the slots the art hangs in and the panels the profile dresses).
	_request_form(form_for(profile))
	apply_art(art["wheel"] as Texture2D, art["cover"] as Texture2D)
	if profile != null:
		apply_game_profile(profile)
		_watch_descriptors = true
		_descriptor_wait = 0.0
		_ask_bezel(rom_path)


## The board left: the plain cabinet again, with its title, in its own form.
func on_media_cleared() -> void:
	_pending_swap = ""
	_strip_game()
	_request_form(_own_form())


func _strip_game() -> void:
	_art_wheel = null
	_art_cover = null
	_bezel_for = ""
	_bezel_texture = null
	_hang_bezel()
	_strip_art()
	_watch_descriptors = false
	apply_game_profile(null)


# ── a cabinet built for the game ─────────────────────────────────────────────

## A cabinet asked for while a core ran (on_media_inserted): the machine becomes it when it goes off.
var _pending_swap := ""


## The model this machine becomes for the board `cart`, or "" to stay. The Morphing Arcade Cabinet becomes the
## cabinet a mod built for the game (a row's `romsets`, SystemModelRegistry.cabinet_for_romset); a cabinet it
## became turns into the one built for the next game, or back into what it was (RetroSystem.morph_origin) for a
## game no cabinet claims. A cabinet spawned as itself keeps its form whatever goes in, and so does a Morphing
## Cabinet the player picked the shape of. Only where the room is
## decided: alone, or the host of a shared one, whose new machine reaches the others as a spawn.
func _swap_target(cart: Node) -> String:
	var host := get_parent() as RetroSystem
	if host == null or cart == null or not cart.has_method("get_rom_path") or not _shape_id.is_empty():
		return ""
	if NetworkManager.is_active() and not NetworkManager.is_host():
		return ""
	if not ArcadeProfiles.is_arcade_system(str(cart.get("systemid"))):
		return ""
	var claimant := SystemModelRegistry.cabinet_for_romset(str(cart.call("get_rom_path")))
	var mine := str(SystemModelRegistry.resolve(host.model_id, host.systemid).get("id", host.model_id))
	if claimant == mine:
		return ""
	if mine == SystemModelRegistry.MORPHING_CABINET:
		return claimant
	if not host.morph_origin.is_empty():
		return claimant if not claimant.is_empty() else host.morph_origin
	return ""


## Become `model_id` (ScenePersistence.rebuild_system), its assets loaded first so the frame does not wait on them.
func _swap_to(model_id: String) -> void:
	var host := get_parent() as RetroSystem
	if host == null or not host.is_inside_tree() or bool(host.get("is_powered_on")):
		return
	var mine := str(SystemModelRegistry.resolve(host.model_id, host.systemid).get("id", host.model_id))
	# Back to where it came from: it is that again. Otherwise it remembers the Morphing Cabinet it started as.
	var origin := "" if model_id == host.morph_origin else (host.morph_origin if not host.morph_origin.is_empty() else mine)
	await SpawnAssets.acquire_system(model_id, host.systemid, model_id)
	if not is_instance_valid(host) or not host.is_inside_tree() or bool(host.get("is_powered_on")):
		return
	# the board that asked may have come out, or another gone in, while the model loaded
	var now := _swap_target(host.get("_snapped_cartridge") as Node)
	if now != model_id:
		print("[ArcadeCabinet] not becoming '%s': the board that asked for it is no longer in the bay" % model_id)
		return
	print("[ArcadeCabinet] '%s' becomes '%s' for the game in its bay" % [mine, model_id])
	var made := ScenePersistence.new().rebuild_system(host, model_id, origin)
	if made != null:
		NetworkManager.on_local_spawn(made)


# ── the form follows the game ────────────────────────────────────────────────

## The row this cabinet was baked from (ArcadeCabinetSpecs.variants, named on the scene's root), or {} for a
## scene that names none (a mod's cabinet, an old bake): such a cabinet keeps the form it has.
var _base_spec: Dictionary = {}
## The spec the standing form was built from.
var _form_spec: Dictionary = {}
## Whether the cabinet takes the shape of the game in its bay. Always, for a player: it is a seam for the tests
## and the probes, which keep a cabinet's own form to look at what the profile alone hides.
var _morph_enabled := true
## A form asked for while a core runs on this one: built when the machine goes off.
var _pending_form: Variant = null


## The shape the player spawned it as (ArcadeCabinetShapes), "" for the cabinet that follows its game; and its spec.
var _shape_id := ""
var _shape_spec: Dictionary = {}


## The machine's variant is the shape it was spawned as. Called before the machine is wired to the model
## (RetroSystem._load_system_model), so the shape is built here and now, and its ports, guns and collision are
## made for it as they are for a baked cabinet.
func apply_variant(variant: String) -> void:
	if ArcadeCabinetShapes.row(variant).is_empty():
		if variant != ArcadeCabinetShapes.FOLLOW:
			print("[ArcadeCabinet] '%s' is no cabinet shape: it follows its game" % variant)
		return
	var spec := ArcadeCabinetShapes.spec(_base_spec, variant)
	if spec.is_empty():
		push_warning("[ArcadeCabinet] shape '%s' cannot be built on this cabinet (row '%s')" % [variant, _variant])
		return
	_shape_id = variant
	_shape_spec = spec
	print("[ArcadeCabinet] spawned as '%s': %s" % [variant, _form_label(spec)])
	if not ArcadeCabinetSpecs._same_form(spec, _form_spec):
		_stand_form(spec)


## The form it has with no game in it: the shape it was spawned as, else its own row.
func _own_form() -> Dictionary:
	return _base_spec if _shape_spec.is_empty() else _shape_spec


## Does it stand in the shape the player picked and not in the game's own? Its parts are then not cut down to
## what the game uses.
func _keeps_shape() -> bool:
	return not _shape_id.is_empty() and not ArcadeCabinetShapes.own_version(_shape_id, _game)


## The spec this cabinet takes for a game (ArcadeCabinetSpecs.for_game), or its own form when it does not
## follow the game (no row, following switched off by a test, no profile, a shape picked for it that is not
## the game's kind of cabinet).
func form_for(profile: ArcadeGameProfile) -> Dictionary:
	if _base_spec.is_empty() or not _morph_enabled or profile == null:
		return _own_form()
	if not _shape_id.is_empty() and not ArcadeCabinetShapes.own_version(_shape_id, profile):
		print("[ArcadeCabinet] spawned as '%s': it keeps that shape for %s" % [_shape_id, profile.romset])
		return _shape_spec
	return ArcadeCabinetSpecs.for_game(_base_spec, profile)


## The spec the standing form was built from ({} for a cabinet that has no row), for the tests and the probe.
func form_spec() -> Dictionary:
	return _form_spec


## Turn following the game on or off (tests and probes); what is standing changes at once.
func set_morph_enabled(on: bool) -> void:
	if on == _morph_enabled:
		return
	_morph_enabled = on
	_request_form(form_for(_game))


func is_morph_enabled() -> bool:
	return _morph_enabled


## Ask for a form: built at the end of the frame, once (a board pulled and another seated in one frame builds
## one form), and never inside the callback that asked, which is often a snap zone handing over a board while
## the tree is busy with the nodes it moves.
func _request_form(spec: Dictionary) -> void:
	if spec.is_empty():
		print("[ArcadeCabinet] no form row for this cabinet: it keeps the form it has")
		return
	_pending_form = null
	var queued := _wanted_form != null
	_wanted_form = spec
	if not queued:
		_build_wanted_form.call_deferred()


## The form last asked for and not yet built, or null.
var _wanted_form: Variant = null


func _build_wanted_form() -> void:
	if _wanted_form == null:
		return
	var spec: Dictionary = _wanted_form
	_wanted_form = null
	var host := get_parent()
	if host != null and bool(host.get("is_powered_on")):
		# Never under a running core: its ports and the guns on them are in use. When it goes off.
		_pending_form = spec
		print("[ArcadeCabinet] form %s waits: a core is running" % _form_label(spec))
		return
	morph_to(spec)


## Build the form `spec` asks for in place of the one standing (ArcadeCabinetBuilder.build_form): every part a
## form owns is taken away and built again, the modules are found again, and what hangs on them (the input,
## the guns and their cords, the port zones, the collision and pointer boxes, the art, the profile) is wired
## to the new ones. Nothing happens when the spec builds what is standing.
func morph_to(spec: Dictionary) -> void:
	if spec.is_empty():
		return
	if not _form_spec.is_empty() and ArcadeCabinetSpecs._same_form(spec, _form_spec):
		print("[ArcadeCabinet] same form (%s), not rebuilt" % _form_label(spec))
		return
	var host := get_parent()
	print("[ArcadeCabinet] form %s -> %s (game %s)" % [_form_label(_form_spec), _form_label(spec),
			_game.romset if _game != null else "none"])
	for c in _controls:
		if is_instance_valid(c):
			c.set_attached(false)
	if host != null and host.has_method("before_cabinet_form"):
		host.call("before_cabinet_form")
	# The coin entry units on the doors about to go are held, for the doors built again (ArcadeCoinEntries).
	var entries := ArcadeCoinEntries.of(host)
	if entries != null:
		entries.hold_units()
	_stand_form(spec)
	_build_coin_entries()
	if entries != null:
		entries.release_held()
	if host != null and host.has_method("after_cabinet_form"):
		host.call("after_cabinet_form")
	if _input != null:
		_input.rewire(_controls, _coins, _pedals.duplicate())
	form_changed.emit()


## The model's half of a new form: the old one's parts away, `spec`'s built and dressed, the modules found again.
func _stand_form(spec: Dictionary) -> void:
	for child in get_children():
		if child.has_meta(ArcadeCabinetBuilder.FORM_META):
			remove_child(child)
			child.queue_free()
	# the form's coin doors stand on the cash vault's panel, not on the cabinet: they go with their form too
	if _cash != null:
		_cash.drop_form_doors()
	ArcadeCabinetBuilder.new(spec, self).build_form()
	_form_spec = spec
	ArcadeDressing.apply(self, _variant, _form_spec)
	_collect_modules()
	_wire_stage_seats()
	ArcadeShadowBudget.trim(self)
	_light_marquee(_lit)
	_strip_art()
	_hang_art()
	_hang_bezel()
	for c in _controls:
		c.apply_profile(_game, _keeps_shape())
	for door in _coins:
		door.set_door_enabled(_door_open(door, _game))


## Does a coin door stand on the cabinet for this game?
func _door_open(door: ArcadeCoinModule, profile: ArcadeGameProfile) -> bool:
	return profile == null or _keeps_shape() or door.player < profile.coin_doors()


## A spec in a log line: its shape and the parts that tell one form from another.
func _form_label(spec: Dictionary) -> String:
	if spec.is_empty():
		return "(none)"
	var players: Variant = spec.get("players", [])
	return "%s panels=%d guns=%s%s%s%s" % [str(spec.get("shape", "upright")),
			(players as Array).size() if players is Array else 0, str(spec.get("guns", 0)),
			" cockpit=%s" % str(spec["cockpit"]) if spec.get("cockpit") else "",
			" stage" if spec.get("stage") else "", " bike" if spec.get("bike") else ""]


## The cabinet's form was built again (morph_to): for the probe, the tests and whatever hangs on its parts.
signal form_changed


## A dancer's standing seat (ArcadeCabinetBuilder._build_stage_seat, `StageSeat<n>`, one a square, the squares in the order of the players): while the
## player stands up on the platform their own controller plays that player (the panel is attached, so the keys, the pad and a headset's sticks press
## the arrows), and when they step down it does not. The seats are the form's own and go with it: freed with the player on one, it lets them down.
func _wire_stage_seats() -> void:
	for i in _controls.size():
		var seat := find_child("StageSeat%d" % (i + 1), true, false) as CockpitSeat
		if seat != null:
			seat.seated_changed.connect(_on_stage_seat.bind(i))


func _on_stage_seat(on: bool, index: int) -> void:
	print("[ArcadeCabinet] dancer %d %s the platform" % [index + 1, "stood up on" if on else "stepped down from"])
	if index < _controls.size() and is_instance_valid(_controls[index]):
		_controls[index].set_attached(on)


## Is a player standing up on dancer `index`'s platform?
func stage_seat_occupied(index: int) -> bool:
	var seat := find_child("StageSeat%d" % (index + 1), true, false) as CockpitSeat
	return seat != null and seat.is_occupied()


# ── the game's needs ────────────────────────────────────────────────────────

## How often, while the machine runs, to ask the core whether it has described its inputs yet.
const DESCRIPTOR_POLL := 0.5

var _game: ArcadeGameProfile = null
var _watch_descriptors := false
var _descriptor_wait := 0.0


## The profile the cabinet is dressed for, or null when it shows the whole panel.
func game_profile() -> ArcadeGameProfile:
	return _game


## Show what this game uses and no more (ArcadeGameProfile): each panel, its stick and caps and the
## words on them, and the coin doors. Null puts everything back. Only what is DRAWN follows the
## game; the input is never filtered, so a cap hidden by a wrong guess still plays from a
## controller or the keyboard.
func apply_game_profile(profile: ArcadeGameProfile) -> void:
	_game = profile
	for c in _controls:
		c.apply_profile(profile, _keeps_shape())
	for door in _coins:
		door.set_door_enabled(_door_open(door, profile))
	# The TEST and SERVICE switches are there when MAME says the game reads one (or nothing is known of it).
	for service in _services:
		service.set_enabled(profile == null or not profile.known or profile.has_service())


## A TEST or SERVICE switch was pressed in the compartment: the machine presses what the core calls it.
func _on_service_pressed(which: StringName) -> void:
	var host := get_parent()
	if host != null and host.has_method("press_core_service"):
		host.call("press_core_service", which)


## Ask the running core for its descriptors; the first answer settles it (they arrive during load).
func _poll_descriptors() -> void:
	var sys := get_parent()
	if _game == null or sys == null or not bool(sys.get("is_powered_on")) or not sys.has_method("get_libretro_node"):
		return
	var lib := sys.call("get_libretro_node") as Libretro
	if lib == null:
		return
	var described: Array = lib.GetInputDescriptors()
	if described.is_empty():
		return
	_watch_descriptors = false
	_game.apply_descriptors(described)
	print("[ArcadeCabinet] core described %d inputs: %s" % [described.size(), _game.summary()])
	apply_game_profile(_game)


func _strip_art() -> void:
	for slot in [_art_marquee] + _art_sides:
		if slot != null:
			slot.visible = false
			slot.material_override = null
	_art_marquee_mat = null
	if _marquee_title != null:
		_marquee_title.visible = true


## The System tab's toggle: the art comes off (or goes back on) at once, the game staying in the bay.
func set_art_enabled(on: bool) -> void:
	if on == _art_enabled:
		return
	_art_enabled = on
	_strip_art()
	if on:
		_hang_art()
	_hang_bezel()


# ── the game's bezel ────────────────────────────────────────────────────────

## The game's own bezel round the tube (ArcadeBezel: the player's MAME artwork), or null; and where the screen is
## in it. Loaded off the main thread when the board goes in.
var _bezel_texture: Texture2D = null
var _bezel_hole := Rect2()
## The ROM the bezel was asked for: an answer for a board pulled since is dropped.
var _bezel_for := ""


func _ask_bezel(rom_path: String) -> void:
	_bezel_for = rom_path
	ArcadeBezel.load_for_rom_async(rom_path, RetroSystemModelArcadeCabinet._bezel_arrived.bind(get_instance_id(), rom_path))


## The loader's answer, on the main thread. Static and by id: the cabinet may be gone by the time it lands.
static func _bezel_arrived(found: Dictionary, cabinet_id: int, rom_path: String) -> void:
	var cabinet := instance_from_id(cabinet_id) as RetroSystemModelArcadeCabinet
	if cabinet != null and is_instance_valid(cabinet):
		cabinet.apply_bezel(found, rom_path)


## Hang what ArcadeBezel found for `rom_path` ({} for nothing), if that is still the board in the bay.
func apply_bezel(found: Dictionary, rom_path: String) -> void:
	if rom_path != _bezel_for:
		return
	_bezel_texture = null
	if not found.is_empty() and found.get("image") is Image:
		_bezel_texture = ImageTexture.create_from_image(found["image"] as Image)
		_bezel_hole = found["hole"]
		print("[ArcadeCabinet] bezel for %s from the %s artwork%s" % [rom_path.get_file(), str(found.get("set", "")),
			(" (" + str(found.get("credit", "")).get_slice("\n", 0).strip_edges() + ")") if not str(found.get("credit", "")).is_empty() else ""])
	_hang_bezel()


## The bezel on the tube while the art is on and there is one; the plain black frame otherwise.
func _hang_bezel() -> void:
	if _screen != null:
		_screen.set_bezel(_bezel_texture if _art_enabled else null, _bezel_hole)


## The bezel hanging on the tube now, or null (the tests).
func bezel_texture() -> Texture2D:
	return _bezel_texture


func is_art_enabled() -> bool:
	return _art_enabled


## Hang the pictures: the marquee shows the wheel, else the cover, else keeps its title; the sides
## show the cover. Each fits its slot at its own proportions.
func apply_art(wheel: Texture2D, cover: Texture2D) -> void:
	_art_wheel = wheel
	_art_cover = cover
	_strip_art()
	_hang_art()


func _hang_art() -> void:
	if not _art_enabled:
		return
	var wheel := _art_wheel
	var cover := _art_cover
	var marquee_tex: Texture2D = wheel if wheel != null else cover
	if _art_marquee != null and marquee_tex != null and _art_marquee.has_meta(SHEET_META):
		# a model's marquee sheet: the picture made to the sheet's shape, lit as the sheet is
		var sheet := _sheet_texture(marquee_tex, float(_art_marquee.get_meta(SHEET_META)), wheel != null)
		_art_marquee_mat = _art_material(sheet, false)
		_art_marquee_mat.emission_enabled = _lit
		_art_marquee_mat.emission_texture = sheet
		_art_marquee_mat.emission_energy_multiplier = 0.9
		_art_marquee.material_override = _art_marquee_mat
		_art_marquee.visible = true
	elif _art_marquee != null and marquee_tex != null:
		_art_marquee_mat = _art_material(marquee_tex, wheel != null)
		_art_marquee_mat.emission_enabled = _lit
		_art_marquee_mat.emission_texture = marquee_tex
		_art_marquee_mat.emission_energy_multiplier = 0.9
		_hang(_art_marquee, marquee_tex, _art_marquee_mat)
		if _marquee_title != null:
			_marquee_title.visible = false
	if cover != null:
		for side in _art_sides:
			_fill(side, cover, _art_material(cover, false))


## A side's art fills the whole flank (its mesh is the silhouette, UV 0..1) and the picture is cropped to
## the flank's proportions, centred: what does not fit is cut, never stretched.
func _fill(slot: MeshInstance3D, tex: Texture2D, mat: StandardMaterial3D) -> void:
	var flank: float = slot.get_meta("aspect", 1.0)
	var size := tex.get_size()
	var pic := size.x / maxf(size.y, 1.0)
	var keep := Vector2.ONE
	if pic > flank:
		keep.x = flank / pic
	else:
		keep.y = pic / flank
	mat.uv1_scale = Vector3(keep.x, keep.y, 1.0)
	mat.uv1_offset = Vector3((1.0 - keep.x) * 0.5, (1.0 - keep.y) * 0.5, 0.0)
	slot.material_override = mat
	slot.visible = true


func _hang(slot: MeshInstance3D, tex: Texture2D, mat: StandardMaterial3D) -> void:
	var box: Vector2 = slot.get_meta("box", Vector2.ONE)
	var size := ArcadeCabinetArt.fit(tex.get_size(), box)
	slot.scale = Vector3(size.x, size.y, 1.0)
	slot.material_override = mat
	slot.visible = true


## On a model's marquee art layer (_model_marquee_art): the sheet's width over its height.
const SHEET_META := &"arcade_marquee_sheet_aspect"
## On a model's Marquee sheet: it is the game's own print, never covered by downloaded art (ArcadeCabinetFromModel.own_marquee).
const OWN_MARQUEE_META := &"arcade_own_marquee"
## A wheel on a marquee sheet: how much of the sheet's height and width it may fill.
const SHEET_WHEEL_FILL := Vector2(0.86, 0.72)


## A cabinet from a model has no MarqueeArt quad: its marquee is the model's own sheet (Marquee: UVs 0..1 across it). The art goes
## on a copy of that sheet a hair in front of it, which is hidden again when the art comes off, so the sheet's own look comes back
## (the owner, 2026-11-17: "i don't see the marquee at the top being replaced by the game scrape data"). Null without a sheet.
func _model_marquee_art() -> MeshInstance3D:
	var mq := find_child("Marquee", true, false) as MeshInstance3D
	if mq == null or mq.mesh == null or mq.mesh is QuadMesh or mq.has_meta(OWN_MARQUEE_META):
		return null
	var art := MeshInstance3D.new()
	art.name = "MarqueeArt"
	art.mesh = mq.mesh
	art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	art.visible = false
	mq.get_parent().add_child(art)
	# a hair toward the front (the model faces +Z), so it is drawn over the sheet and not into it
	art.transform = mq.transform.translated(Vector3(0.0, 0.0, 0.0008))
	var b := mq.get_aabb()
	var across := b.size.x
	var tall := Vector2(b.size.y, b.size.z).length()
	art.set_meta(SHEET_META, across / maxf(tall, 0.001))
	return art


## The picture made to a sheet of `aspect` (width over height): a wheel (a logo with alpha) fitted in the middle of black, as a
## lit marquee shows a title; a cover cut to the sheet's shape round its middle. Never stretched.
static func _sheet_texture(tex: Texture2D, aspect: float, wheel: bool) -> Texture2D:
	var src := tex.get_image()
	if src == null or src.is_empty():
		return tex
	src = src.duplicate() as Image
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	var w := 1024
	var h := maxi(16, int(round(w / maxf(aspect, 0.05))))
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.0, 0.0, 0.0, 1.0))
	var sw := float(src.get_width())
	var sh := float(src.get_height())
	if wheel:
		var k := minf(w * SHEET_WHEEL_FILL.x / sw, h * SHEET_WHEEL_FILL.y / sh)
		var size := Vector2i(maxi(1, int(sw * k)), maxi(1, int(sh * k)))
		src.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
		out.blend_rect(src, Rect2i(Vector2i.ZERO, size), Vector2i((w - size.x) / 2, (h - size.y) / 2))
	else:
		var k := maxf(w / sw, h / sh)
		var size := Vector2i(maxi(w, int(sw * k)), maxi(h, int(sh * k)))
		src.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
		out.blit_rect(src, Rect2i((size.x - w) / 2, (size.y - h) / 2, w, h), Vector2i.ZERO)
	out.generate_mipmaps()
	return ImageTexture.create_from_image(out)


## A StandardMaterial3D. A wheel has alpha, a cover does not.
func _art_material(tex: Texture2D, alpha: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.6
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


# ── power ───────────────────────────────────────────────────────────────────

func on_power_on() -> void:
	super()
	_light_marquee(true)
	_watch_descriptors = _game != null
	_descriptor_wait = 0.0
	# A dancer who stood up on the platform before the machine was on: a panel attached to a machine that is off lets go, so it is taken again now.
	for i in _controls.size():
		if stage_seat_occupied(i) and is_instance_valid(_controls[i]):
			_controls[i].set_attached(true)


func on_power_off() -> void:
	super()
	_light_marquee(false)
	if not _pending_swap.is_empty():
		var swap := _pending_swap
		_pending_swap = ""
		print("[ArcadeCabinet] powered off: becoming '%s'" % swap)
		_swap_to.call_deferred(swap)
		return
	if _pending_form != null:
		var spec: Dictionary = _pending_form
		_pending_form = null
		print("[ArcadeCabinet] powered off: building the waiting form %s" % _form_label(spec))
		_request_form(spec)
	# The core's words are about the run that just ended; the table alone stands.
	if _game != null and _game.is_described():
		_game.clear_descriptors()
		apply_game_profile(_game)
	_watch_descriptors = false


func _light_marquee(on: bool) -> void:
	_lit = on
	if _art_marquee_mat != null:
		_art_marquee_mat.emission_enabled = on
	if _marquee_mat == null:
		return
	_marquee_mat.emission_enabled = on
	_marquee_mat.emission_energy_multiplier = 0.9 if on else 0.0


# ── The monitor's look (the machine menu's Monitor tab) ───────────────────────

## The monitor's settings and what they start at: `scanlines` and `gain` (Brightness, as first saved), the CRT filter switch and
## the TV's CRT tab's tube settings at ArcadeScreenModule.TUBE's values. The cabinet is the TV's tube (the owner, 2026-12-10:
## "the arcade cabinets should show the crt filter effects sliders just like the tv does as they use it"). Left out, as they
## do nothing here: the TV's Persistence (no phosphor accumulator on a cabinet), Composite blend and Smear (RGB input: 0),
## and its own Brightness (`gain` is the monitor's).
static func screen_defaults() -> Dictionary:
	var out := {"scanlines": SCREEN_SCANLINES, "gain": SCREEN_GAIN, "crt_enabled": 1}
	for key: String in TUBE_KEYS:
		out[key] = ArcadeScreenModule.TUBE[key]
	return out


## The TV's CRT tab's tube rows a cabinet's Monitor tab offers too, with the TV's labels, ranges and steps (TVOptions2D).
const TUBE_KEYS := ["crt_mask_mode", "crt_mask_strength", "crt_beam_min", "crt_beam_max", "crt_gamma", "crt_halation",
	"crt_curvature", "crt_grain", "crt_wiggle", "crt_vignette", "crt_glass_reflection", "crt_glass_roughness",
	"crt_glass_wear", "crt_character"]


## The rows the machine menu's screen tab shows (see RetroSystemModelHandheld's), in the TV's CRT tab's order.
func screen_param_specs() -> Array:
	return [
		{"key": "crt_enabled", "label": "CRT filter", "options": [["On", 1], ["Off", 0]]},
		{"key": "crt_mask_mode", "label": "RGB mask", "options": [["Off", 0], ["Grille", 1], ["Slot", 2], ["Shadow", 3]]},
		_row("crt_mask_strength", "Mask strength", 0.0, 1.0, 0.05),
		_row("scanlines", "Scanlines", 0.0, 1.0, 0.02),
		_row("crt_beam_min", "Beam (dark)", 0.05, 0.5, 0.01),
		_row("crt_beam_max", "Beam (bright)", 0.05, 0.8, 0.01),
		_row("crt_gamma", "Tube gamma", 0.8, 1.4, 0.01),
		_row("crt_halation", "Halation", 0.0, 0.5, 0.01),
		_row("crt_curvature", "Extra curvature", 0.0, 0.3, 0.01),
		_row("crt_grain", "Grain", 0.0, 1.0, 0.02),
		_row("crt_wiggle", "Wiggle", 0.0, 0.2, 0.02),
		_row("crt_vignette", "Vignette", 0.0, 1.0, 0.05),
		_row("gain", "Brightness", 0.5, 2.0, 0.05),
		_row("crt_glass_reflection", "Glass reflection", 0.0, 1.0, 0.05),
		_row("crt_glass_roughness", "Glass roughness", 0.02, 0.6, 0.02),
		_row("crt_glass_wear", "Glass wear", 0.0, 3.0, 0.05, "%.2f×"),
		_row("crt_character", "CRT character", 0.0, 1.0, 0.05),
	]


static func _row(key: String, label: String, lo: float, hi: float, step: float, fmt := "%.2f") -> Dictionary:
	return {"key": key, "label": label, "min": lo, "max": hi, "step": step, "fmt": fmt}


func screen_settings_title() -> String:
	return "Monitor"


func get_screen_params() -> Dictionary:
	return _screen_settings.values()


func get_screen_param_overrides() -> Dictionary:
	return _screen_settings.overrides()


func set_screen_param(key: String, value: Variant) -> void:
	if _screen_settings.set_value(key, value):
		_apply_screen_look()


func set_screen_params(values: Dictionary) -> void:
	_screen_settings.set_values(values)
	_apply_screen_look()


func _apply_screen_look() -> void:
	if _screen == null or not is_instance_valid(_screen):
		return
	_screen.set_crt_look(_screen_settings.values())
