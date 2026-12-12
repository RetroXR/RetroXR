## ArcadeCoinModule — a coin door: the one way to put a credit in the cabinet.
##
## The slot (`CoinSlot`, an ArcadeCoinSlot) takes a token two ways. In a headset a free hand near it has a token pinched at
## its fingertip, and pushing it through the slot's mouth puts it in: the token slides on inside from where the hand had it.
## With a pointer (the desktop reticle, a laser) a click on the slot sends a token flying in from the lower corner of the view,
## turning edge-on to the slot as it comes, and sliding in. Either way you hear it scrape as it enters, and DROP_SECONDS later
## it lands in the cash box with a clunk, and AT THAT MOMENT the module says `coin_inserted(player)`: ArcadeInput turns that
## into the pulse the core reads as a coin. Tokens are infinite and uncounted; nothing is saved, and a token is a plain mesh,
## never a physics body or a `spawned` object. Animation and sound are local; only the pulse is input.
##
## The coin return (`CoinReturn`, a VRButton over the `ReturnButton` cap) does what one does on a
## real door: it gives back a coin the machine has NOT counted. Nothing a game has counted ever comes
## back (no core has a refund input: on real hardware the button is mechanical), so it returns the
## coins ArcadeInput is still holding for a game that is booting or only shown (`return_pressed`),
## and a coin put into a cabinet that cannot take one rolls straight out (`return_coin`). Either way
## the coin drops into `ReturnCup` with a rattle and lies there a moment. While coins are held the
## slot's lamp blinks (`set_held`): the coin is in, the game has not got it yet.
##
## The token is the RETRO XR arcade token (`TOKEN_PATH`, a built-in model); a plain brass disc stands in when it is missing.
## The sounds are synthesised for now (no recorded asset exists): a scrape at the slot, a clunk in the box, and a coin
## rattling down the chute into the cup. Real recordings replace them through the hardware-sfx workflow.
class_name ArcadeCoinModule
extends ArcadeModule

signal coin_inserted(player: int)
## The coin return was pressed on this door.
signal return_pressed(player: int)
## A coin this door took (coin_inserted) came back out into the return cup: it is not the cabinet's any more.
signal coin_returned(player: int)
## The door was taken off the front or put back (set_door_enabled): ArcadeCoinEntries hides its coin entry unit with it.
signal door_toggled(on: bool)

## A token flying in from a click: how fast, and the shortest and longest it takes to reach the slot's mouth.
const FLY_SPEED := 1.4
const FLY_MIN := 0.12
const FLY_MAX := 0.35
## How high the flight rises above the straight line, in metres.
const TOSS_HEIGHT := 0.03
## The slide from the mouth into the slot, and the fall inside from there to the box.
const SLIDE_SECONDS := 0.08
const DROP_SECONDS := 0.25
## The longest from a press to the credit.
const CREDIT_SECONDS := FLY_MAX + SLIDE_SECONDS + DROP_SECONDS
## How far inside the slot the slide ends, out of sight.
const SLIDE_DEPTH := 0.03
## A click's token starts FROM_VIEW_SHARE of the way from the eye to the slot, moved this much right and down in the view.
const FROM_VIEW_SHARE := 0.35
const FROM_VIEW := Vector2(0.06, -0.06)
## Each play of a sound is pitched by up to this much either way.
const PITCH_SPREAD := 0.05
const TOKEN_PATH := "res://imported-assets/arcade/arcade_token.glb"
const COIN_RADIUS := 0.0125
const COIN_THICKNESS := 0.002
const SAMPLE_RATE := 22050
## A returned coin: how long it takes to fall into the cup, and how long it lies there before it goes.
const RETURN_FALL_SECONDS := 0.22
const RETURN_REST_SECONDS := 1.4
## How fast the slot's lamp blinks while coins are held, per second.
const HELD_BLINK_HZ := 2.5

static var _clink: AudioStreamWAV = null
static var _rattle: AudioStreamWAV = null
static var _scrape: AudioStreamWAV = null
static var _clunk: AudioStreamWAV = null
static var _token_mesh: Mesh = null
## The coins on their way in, in order (ArcadeCoins keys), and the last one in: what a cash box banks and a return gives back.
var _keys: Array = []
var landed_key := ""

var _slot: ArcadeCoinSlot = null
var _return_button: VRButton = null
var _cup: Node3D = null
var _voice: AudioStreamPlayer3D = null
var _scrape_voice: AudioStreamPlayer3D = null
var _return_voice: AudioStreamPlayer3D = null
var _lamp: MeshInstance3D = null
var _lamp_material: StandardMaterial3D = null
var _lamp_energy := 0.0
var _held := 0
var _blink := 0.0
## Coins on their way in, until the credit: for the tests, a press with no tween leaves this at zero.
var in_flight: int = 0
## Coins rolled out into the cup and still lying there, for the tests.
var returned: int = 0
## The tokens lying in the cup, not yet taken (each an ArcadeToken held still where it fell until a hand takes it).
var _cup_tokens: Array[ArcadeToken] = []
## The most tokens left lying in the cup; one more and the oldest goes.
const CUP_MAX := 8
## Whether a coin entry unit is seated behind the slot (ArcadeCoinEntries): the slot takes coins only while one is. True on a door
## no entry slot was built behind (a cabinet in a preview), which takes coins as it always has.
var _has_entry := true
## The door's own slot as built ([transform, slot_long, slot_length]), for a slot that follows its unit's slit (set_entry).
var _slot_home: Array = []


func _init() -> void:
	kind = ArcadeProfiles.KIND_COIN


func attach(p_cabinet: RetroSystemModel) -> void:
	super.attach(p_cabinet)
	_slot = find_child("CoinSlot", true, false) as ArcadeCoinSlot
	_return_button = find_child("CoinReturn", true, false) as VRButton
	_cup = find_child("ReturnCup", true, false) as Node3D
	_voice = _make_voice("CoinVoice", clunk(), -6.0)
	_scrape_voice = _make_voice("ScrapeVoice", scrape(), -10.0)
	_return_voice = _make_voice("ReturnVoice", rattle(), -4.0)
	if _cup != null:
		_return_voice.position = _cup.position
	if _slot != null:
		_scrape_voice.position = _slot.position
		_voice.position = _slot.position + _slot.insert_dir.normalized() * 0.08
		_deal(_slot)
		_slot.clicked.connect(_on_slot_clicked)
		_slot.coin_entered.connect(func(from: Transform3D) -> void:
			insert_coin_from(from, true, _slot.last_key)
			_deal(_slot))
		_lamp = _slot.find_child("ButtonMesh", true, false) as MeshInstance3D
	if _lamp != null and _lamp.mesh != null and _lamp.mesh.surface_get_material(0) is StandardMaterial3D:
		# Its own copy: the blink is this door's, and the baked material is shared by every door.
		_lamp_material = (_lamp.mesh.surface_get_material(0) as StandardMaterial3D).duplicate()
		_lamp.material_override = _lamp_material
		_lamp_energy = _lamp_material.emission_energy_multiplier
	if _return_button != null:
		_return_button.button_pressed.connect(func() -> void: return_pressed.emit(player))


func _make_voice(voice_name: String, stream: AudioStream, db: float) -> AudioStreamPlayer3D:
	var v := AudioStreamPlayer3D.new()
	v.name = voice_name
	v.stream = stream
	v.unit_size = 0.6
	v.max_distance = 6.0
	v.volume_db = db
	add_child(v)
	return v


func _play(v: AudioStreamPlayer3D) -> void:
	if v != null and is_inside_tree():
		v.pitch_scale = randf_range(1.0 - PITCH_SPREAD, 1.0 + PITCH_SPREAD)
		v.play()


## The RETRO XR token's mesh (its materials in it), loaded once; a brass disc when the model is missing.
static func token_mesh() -> Mesh:
	if _token_mesh != null:
		return _token_mesh
	if ResourceLoader.exists(TOKEN_PATH):
		var scene := load(TOKEN_PATH) as PackedScene
		if scene != null:
			var root := scene.instantiate()
			for n in root.find_children("*", "MeshInstance3D", true, false):
				if (n as MeshInstance3D).mesh != null:
					_token_mesh = (n as MeshInstance3D).mesh
					break
			root.free()
	if _token_mesh == null:
		var disc := CylinderMesh.new()
		disc.top_radius = COIN_RADIUS
		disc.bottom_radius = COIN_RADIUS
		disc.height = COIN_THICKNESS
		var brass := StandardMaterial3D.new()
		brass.albedo_color = Color(0.80, 0.62, 0.30)
		brass.metallic = 0.9
		brass.roughness = 0.3
		disc.material = brass
		_token_mesh = disc
	return _token_mesh


## A game with one coin input has one coin door: the other is taken off the front and cannot be aimed at.
func set_door_enabled(on: bool) -> void:
	visible = on
	if _slot != null:
		_slot.set_interactive(on and _has_entry and _shut)
	if _return_button != null:
		_return_button.set_interactive(on)
	door_toggled.emit(on)


## The coin entry unit seated behind the slot (ArcadeCoinEntries), or null for none: with none the slot takes no coin. `seat` is the
## unit's pose; where `move_slot` (the Morphing cabinet's doors, whose slot is the door's own), the slot moves onto the unit's slit,
## upright and as long as it, and the door's own lip and COIN label go, the unit's lit entry and its printed price standing there
## instead; with no unit the plate is bare.
func set_entry(unit: Node3D, seat: Transform3D, slit_length: float, move_slot: bool) -> void:
	_has_entry = unit != null
	_entry_kind = coin_kind_for(unit)
	var s := _slot if _slot != null else find_child("CoinSlot", true, false) as ArcadeCoinSlot
	if s == null:
		return
	# The coin a bare hand pinches, and a click with none in hand sends in, is the one this unit is set for.
	_deal(s)
	if move_slot:
		if _slot_home.is_empty():
			_slot_home = [s.transform, s.slot_long, s.slot_length]
		var entry := unit as ArcadeCoinEntry
		if entry != null:
			s.position = seat * ArcadeCoinEntry.slit_of(entry.coin_kind)
			s.slot_long = (seat.basis * Vector3.UP).normalized()
			s.slot_length = slit_length
		else:
			s.transform = _slot_home[0]
			s.slot_long = _slot_home[1]
			s.slot_length = _slot_home[2]
		for n: Node in [s.get_node_or_null("ButtonMesh"), get_node_or_null("CoinLabel")]:
			if n is Node3D:
				(n as Node3D).visible = false
	s.set_interactive(visible and _has_entry and _shut)


## Whether the door this module is set in is shut (ArcadeCabinetFromModel._coins_ride_doors): an open one's slot takes no coin.
var _shut := true
## The coin the seated unit is set for (ArcadeCoins kind; "" the token): what a bare hand is handed and a click with no coin in
## hand sends in, each time one of its designs at random.
var _entry_kind := ""


## The coin a unit is set for: its kind; "" (the token) for the token or no unit.
static func coin_kind_for(unit: Node3D) -> String:
	var entry := unit as ArcadeCoinEntry
	if entry == null or entry.coin_kind == ArcadeCoins.TOKEN or not ArcadeCoins.has_kind(entry.coin_kind):
		return ""
	return entry.coin_kind


## A coin of the kind this slot is set for, in one of its designs at random (the owner, 2026-12-10: "when it spawns a us quarter
## or a yen, it should choose a variant of the coin at random"); the token, which has one, by its key ("token", as a loose one
## says it: an empty key is "none named" to return_coin, which then gave back the last coin that landed in its place).
func roll_coin_key() -> String:
	# The token has designs only when a mod added some (ArcadeCoins.add_coin_design): then its own is one of them.
	var kind := ArcadeCoins.TOKEN if _entry_kind.is_empty() else _entry_kind
	var designs := ArcadeCoins.variants(kind)
	var design := str((designs.pick_random() as Dictionary).get("id", "")) if not designs.is_empty() \
		else str(ArcadeCoins.spec(kind).get("default", ""))
	return ArcadeCoins.key(kind, design)


## The slot's bare-hand coin dealt again: one of this slot's coin's designs at random.
func _deal(s: ArcadeCoinSlot) -> void:
	var coin_key := roll_coin_key()
	s.set_token(ArcadeCoins.mesh_for(coin_key), null)
	s.bare_key = coin_key
	print("[Coin] %s player %d: a bare hand is dealt %s (unit set for %s), drawn as the %s" % [
		s.get_path() if s.is_inside_tree() else str(s.name), player, coin_key,
		_entry_kind if not _entry_kind.is_empty() else "the token or none", ArcadeCoins.describe_mesh(ArcadeCoins.mesh_for(coin_key))])


func set_door_shut(shut: bool) -> void:
	if shut == _shut:
		return
	_shut = shut
	if _slot != null:
		_slot.set_interactive(visible and _has_entry and _shut)


func door_shut() -> bool:
	return _shut


## Whether a coin entry unit stands behind the slot (or none is looked for).
func has_entry() -> bool:
	return _has_entry


func door_enabled() -> bool:
	return visible


## A token from a click (or anything else that inserts one): from the corner of the view when there is a camera, else from
## a little way out in front of the slot.
func insert_coin() -> void:
	if _slot == null or not is_inside_tree():
		_land(roll_coin_key())
		return
	var into := _slot.insert_dir_world()
	var start := Transform3D(_slot.slot_basis(), _slot.mouth() - into * 0.25 + Vector3.UP * 0.05)
	var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
	if cam != null and cam.is_inside_tree():
		# A third of the way from the eye to the slot, low and to the right: always between the two, however near the door
		# the player stands (a fixed distance ahead of the eye put it inside the door from close by).
		var cb := cam.global_basis.orthonormalized()
		var at := cam.global_position.lerp(_slot.mouth(), FROM_VIEW_SHARE) + cb.x * FROM_VIEW.x + cb.y * FROM_VIEW.y
		# Face to the camera at first, as if just let go.
		start = Transform3D(Basis(cam.global_basis.x, -cam.global_basis.z, cam.global_basis.y), at)
	insert_coin_from(start, false, roll_coin_key())


## The slot clicked (the desktop reticle, a laser): the token in a hand it is showing at its mouth slides in from there (the
## owner, 2026-11-15: "can i put them in coin slots"); with none held, one flies in from the corner of the view as always.
func _on_slot_clicked() -> void:
	var shown := _slot.presenting() if _slot != null else null
	if shown == null:
		var held := held_token()
		if held == null:
			insert_coin()
			return
		var from := held.global_transform
		var held_key := held.coin_key()
		ArcadeCoinSlot.spend(held)
		insert_coin_from(from, false, held_key)
		return
	var at := _slot.presented_pose()
	_slot.end_presenting()
	var shown_key := (shown as ArcadeToken).coin_key() if shown is ArcadeToken else ""
	ArcadeCoinSlot.spend(shown)
	insert_coin_from(at, true, shown_key)


## The token in a hand nearest this door's slot, or null.
func held_token() -> ArcadeToken:
	return ArcadeToken.held_near(get_tree(), _slot.global_position if _slot != null else global_position)


## A token from `from` (world): it flies to the slot's mouth turning edge-on (unless `slide_only`: a hand put it there), then
## slides in, and after the drop the credit is said.
func insert_coin_from(from: Transform3D, slide_only := false, coin_key := "") -> void:
	if _slot == null or not is_inside_tree():
		_land(coin_key)
		return
	# on its way in until it lands (_arrived): a door taken down meanwhile gives it back (_exit_tree)
	_keys.append(coin_key)
	var coin := MeshInstance3D.new()
	coin.name = "Coin"
	coin.mesh = ArcadeCoins.mesh_for(coin_key)
	coin.top_level = true
	coin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(coin)
	coin.global_transform = from
	in_flight += 1
	var tween := create_tween()
	if not slide_only:
		var t := clampf(from.origin.distance_to(_slot.mouth()) / FLY_SPEED, FLY_MIN, FLY_MAX)
		tween.tween_method(_fly.bind(coin, from), 0.0, 1.0, t)
	var at_mouth := from if slide_only else Transform3D(_slot.slot_basis(), _slot.mouth())
	tween.tween_callback(_play.bind(_scrape_voice))
	tween.tween_method(_slide.bind(coin, at_mouth, slide_only), 0.0, 1.0, SLIDE_SECONDS)
	tween.tween_callback(func() -> void:
		if is_instance_valid(coin):
			coin.queue_free())
	tween.tween_interval(DROP_SECONDS)
	# Its own key with it: popped off one queue, a coin flying in that landed after a second one slid in by hand took that
	# one's key, and the door reported the two kinds the wrong way round.
	tween.tween_callback(_arrived.bind(coin_key))


## Start → the slot's mouth on a small arc, turning from how it started to edge-on in the slot's line. No spin.
func _fly(t: float, coin: MeshInstance3D, from: Transform3D) -> void:
	if not is_instance_valid(coin) or _slot == null:
		return
	var e := smoothstep(0.0, 1.0, t)
	var pos := from.origin.lerp(_slot.mouth(), e)
	pos += Vector3.UP * TOSS_HEIGHT * 4.0 * t * (1.0 - t)
	var q := Quaternion(from.basis.orthonormalized()).slerp(Quaternion(_slot.slot_basis()), minf(t * 1.4, 1.0))
	coin.global_transform = Transform3D(Basis(q), pos)


## The mouth → SLIDE_DEPTH inside, straight along the slot. A token from a hand turns the rest of the way to the slot's line
## as it goes in (the hand had it nearly there).
func _slide(t: float, coin: MeshInstance3D, at_mouth: Transform3D, from_hand: bool) -> void:
	if not is_instance_valid(coin) or _slot == null:
		return
	var into := _slot.insert_dir_world()
	var end := _slot.global_position + into * SLIDE_DEPTH
	var b := _slot.slot_basis()
	if from_hand:
		b = Basis(Quaternion(at_mouth.basis.orthonormalized()).slerp(Quaternion(b), minf(t * 2.0, 1.0)))
	coin.global_transform = Transform3D(b, at_mouth.origin.lerp(end, t))


func _arrived(coin_key: String) -> void:
	in_flight = maxi(in_flight - 1, 0)
	_keys.erase(coin_key)
	_land(coin_key)


## The coin is in the box: the clunk, then the credit. landed_key is which coin it was (ArcadeCoins), for the cash box.
func _land(coin_key: String) -> void:
	landed_key = coin_key
	_play(_voice)
	coin_inserted.emit(player)


## A coin comes back out: it drops from inside the door into the return cup, rattles, and lies there as a token to pick up
## (an ArcadeToken, held still where it fell until a hand takes it; the owner, 2026-11-15: "if they go to the return box, it
## should be pickable there and not the coin box"). For a coin the escrow gives back, and for one the cabinet could not take:
## either way one the door took, so coin_returned tells the cabinet it is not in its cash box.
func return_coin(coin_key := "") -> void:
	# the coin given back: the one named (the escrow's, ArcadeInput), else the one that just landed (one the cabinet refused)
	var key := coin_key if not coin_key.is_empty() else landed_key
	returned += 1
	_play(_return_voice)
	coin_returned.emit(player)
	if _cup == null or not is_inside_tree():
		returned = maxi(returned - 1, 0)
		return
	var coin := MeshInstance3D.new()
	coin.name = "ReturnedCoin"
	coin.set_meta(&"coin_key", key)
	coin.mesh = ArcadeCoins.mesh_for(key)
	add_child(coin)
	# From behind the plate above the cup, down into it, leaning in the cup; each one still lying there puts the next a
	# little further forward, against it.
	_cup_tokens.assign(_cup_tokens.filter(func(t: ArcadeToken) -> bool: return is_instance_valid(t) and t.freeze and not t.is_picked_up()))
	var rest := _cup.position + Vector3(0.0, -0.006, 0.004 + 0.003 * mini(_cup_tokens.size(), CUP_MAX - 1))
	var from := rest + Vector3(0.0, 0.05, -0.012)
	coin.position = from
	var tween := create_tween()
	tween.tween_method(_fall.bind(coin, from, rest), 0.0, 1.0, RETURN_FALL_SECONDS)
	tween.tween_callback(_lie_in_cup.bind(coin))
	tween.tween_interval(RETURN_REST_SECONDS)
	tween.tween_callback(func() -> void: returned = maxi(returned - 1, 0))


## The fallen coin becomes a token of the room's where it lies, held still (the cup has no floor to physics) until it is
## picked up, and loose after that.
func _lie_in_cup(coin: MeshInstance3D) -> void:
	if not is_instance_valid(coin):
		return
	var at := coin.global_transform
	remove_child(coin)
	coin.queue_free()
	var room := get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	var token := ArcadeToken.make(at, room, str(coin.get_meta(&"coin_key", "")))
	token.name = "ReturnedToken"
	token.freeze = true
	token.release_mode = XRToolsPickable.ReleaseMode.UNFROZEN
	# It lies inside the cabinet's own collision (the cup is a pocket in it): held still there and touching it, it pushed the
	# cabinet off itself for as long as it lay there, and a cabinet standing on the floor slid and rose (the owner, 2026-12-08:
	# "sometimes the cabinet rather floats around"). Not against the cabinet it lies in until a hand takes it out.
	var machine: Node = self
	while machine != null and not machine is PhysicsBody3D:
		machine = machine.get_parent()
	if machine != null:
		token.add_collision_exception_with(machine)
	# Taken out (by a hand, or on a ray: the desktop pointer's grab, which is_picked_up() does not count), it is the hand's: no
	# longer the cup's to keep in place (kept there, a coin grabbed on a ray was put back in the cup every tick and could not
	# be taken out; the owner, 2026-12-08: "I can't seem to grab the coin out of the return tray"), and solid to its cabinet.
	var taken := func(_a: Variant = null, _b: Variant = null) -> void:
		if not is_instance_valid(token):
			return
		token.remove_meta(&"cup_rel")
		_cup_tokens.erase(token)
		if is_instance_valid(machine):
			token.remove_collision_exception_with(machine)
	token.picked_up.connect(taken, CONNECT_ONE_SHOT)
	token.ray_grabbed.connect(taken, CONNECT_ONE_SHOT)
	# Held where it lies in the cup as the cup moves: the room's, it stayed in the air where the cabinet had been when the
	# cabinet was carried or morphed (_physics_process keeps it there).
	token.set_meta(&"cup_rel", global_transform.affine_inverse() * token.global_transform)
	_cup_tokens.append(token)
	while _cup_tokens.size() > CUP_MAX:
		var old: ArcadeToken = _cup_tokens.pop_front()
		if is_instance_valid(old):
			old.queue_free()


func _fall(t: float, coin: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	if not is_instance_valid(coin):
		return
	# Falls (t squared), with a small bounce at the bottom, and tips from on edge to leaning in the cup with
	# its face to the player (lying flat it showed only its rim from where a player stands).
	var fall := minf(t * t * 1.15, 1.0)
	var pos := from.lerp(to, fall)
	if t > 0.85:
		pos.y += 0.004 * sin((t - 0.85) / 0.15 * PI)
	coin.position = pos
	coin.basis = Basis(Vector3.RIGHT, lerpf(PI * 0.5, deg_to_rad(50.0), t))


## How many coins the cabinet holds for this door's player that the game has not had yet: the slot's
## lamp blinks while there are any.
func set_held(count: int) -> void:
	if count == _held:
		return
	_held = count
	if count == 0:
		_set_lamp(1.0)


func held() -> int:
	return _held


func tick(delta: float) -> void:
	if _held <= 0:
		return
	_blink = fmod(_blink + delta * HELD_BLINK_HZ, 1.0)
	_set_lamp(1.0 if _blink < 0.5 else 0.15)


func _set_lamp(level: float) -> void:
	if _lamp_material != null:
		_lamp_material.emission_energy_multiplier = _lamp_energy * level


## The lamp's emission now, as a share of its own, for the tests.
func lamp_level() -> float:
	if _lamp_material == null or _lamp_energy <= 0.0:
		return 1.0
	return _lamp_material.emission_energy_multiplier / _lamp_energy


## A metal coin dropped on a tray: a bright ring that decays, and a quieter, lower
## second bounce. Built once and shared by every coin door.
static func clink() -> AudioStreamWAV:
	if _clink != null:
		return _clink
	var seconds := 0.32
	var n := int(SAMPLE_RATE * seconds)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var partials := [[2640.0, 1.0, 24.0], [4180.0, 0.6, 30.0], [6350.0, 0.35, 42.0]]
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var v := 0.0
		for p: Array in partials:
			v += float(p[1]) * sin(TAU * float(p[0]) * t) * exp(-float(p[2]) * t)
		var t2 := t - 0.085
		if t2 > 0.0:
			for p: Array in partials:
				v += 0.4 * float(p[1]) * sin(TAU * float(p[0]) * 0.86 * t2) * exp(-float(p[2]) * 1.4 * t2)
		bytes.encode_s16(i * 2, int(clampf(v * 0.28, -1.0, 1.0) * 32767.0))
	_clink = _wav(bytes)
	return _clink


## A token going into the slot: a short metal scrape (noise, roughened, swelling and gone in about a tenth of a second) with a
## faint ring from the slot's edge. Built once and shared by every coin door.
static func scrape() -> AudioStreamWAV:
	if _scrape != null:
		return _scrape
	var seconds := 0.14
	var n := int(SAMPLE_RATE * seconds)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var state := 24680
	var prev := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		state = (state * 1103515245 + 12345) & 0x7fffffff
		var noise := float(state % 2001) / 1000.0 - 1.0
		# A difference of the noise takes the low end off: a scrape, not a hiss.
		var hp := noise - prev
		prev = noise
		var env := sin(PI * minf(t / 0.11, 1.0)) * (0.6 + 0.4 * sin(TAU * 90.0 * t))
		var ring := 0.25 * sin(TAU * 3300.0 * t) * exp(-30.0 * t)
		bytes.encode_s16(i * 2, int(clampf((hp * 0.35 * env + ring) * 0.6, -1.0, 1.0) * 32767.0))
	_scrape = _wav(bytes)
	return _scrape


## A token landing in the cash box: a dull low thud and the box's ring, then a smaller second bounce. Lower and duller than the
## clink of a coin on a tray. Built once and shared by every coin door.
static func clunk() -> AudioStreamWAV:
	if _clunk != null:
		return _clunk
	var seconds := 0.36
	var n := int(SAMPLE_RATE * seconds)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var partials := [[930.0, 1.0, 34.0], [1520.0, 0.6, 44.0], [2310.0, 0.35, 60.0]]
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var v := 0.9 * sin(TAU * 120.0 * t) * exp(-45.0 * t)
		for p: Array in partials:
			v += float(p[1]) * sin(TAU * float(p[0]) * t) * exp(-float(p[2]) * t)
		var t2 := t - 0.07
		if t2 > 0.0:
			for p: Array in partials:
				v += 0.3 * float(p[1]) * sin(TAU * float(p[0]) * 1.04 * t2) * exp(-float(p[2]) * 1.6 * t2)
		bytes.encode_s16(i * 2, int(clampf(v * 0.30, -1.0, 1.0) * 32767.0))
	_clunk = _wav(bytes)
	return _clunk


## A coin coming back: a short slide down the chute (a soft scrape), then four bounces in the steel cup,
## each quicker and quieter than the last, the cup lower and duller than the tray the clink is. Built once
## and shared by every coin door.
static func rattle() -> AudioStreamWAV:
	if _rattle != null:
		return _rattle
	var seconds := 0.55
	var n := int(SAMPLE_RATE * seconds)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var partials := [[1870.0, 1.0, 34.0], [3110.0, 0.55, 46.0], [4730.0, 0.3, 60.0]]
	var hits := [[0.12, 1.0], [0.21, 0.6], [0.27, 0.36], [0.31, 0.2]]
	var noise_state := 12345
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var v := 0.0
		# The slide: a little filtered noise, fading in and out over the first tenth of a second.
		if t < 0.11:
			noise_state = (noise_state * 1103515245 + 12345) & 0x7fffffff
			var noise := float(noise_state % 2001) / 1000.0 - 1.0
			v += 0.07 * noise * sin(PI * t / 0.11)
		for h: Array in hits:
			var th := t - float(h[0])
			if th < 0.0:
				continue
			for p: Array in partials:
				v += float(h[1]) * float(p[1]) * sin(TAU * float(p[0]) * th) * exp(-float(p[2]) * th)
		bytes.encode_s16(i * 2, int(clampf(v * 0.26, -1.0, 1.0) * 32767.0))
	_rattle = _wav(bytes)
	return _rattle


static func _wav(bytes: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


## The tokens lying in the cup go where the cup goes (the cabinet carried, its door swung): frozen in the room, they were left
## in the air.
func _physics_process(_delta: float) -> void:
	if _cup_tokens.is_empty():
		return
	for t: ArcadeToken in _cup_tokens:
		if is_instance_valid(t) and t.freeze and not t.is_picked_up() and t.ray_holder == null and t.has_meta(&"cup_rel"):
			t.global_transform = global_transform * (t.get_meta(&"cup_rel") as Transform3D)


## The door taken out of the tree. A morph takes the form's doors out and frees them (remove_child, then queue_free: at this
## point nothing says which), the coin panel moves them (reparent: back at once), the machine goes. Decided a moment later
## (_settle): a door gone with its machine still standing gives back the coins it had been given and not yet credited (spent
## at the slot, they were lost with their tween) in front of where it stood, and lets the tokens lying in its cup fall loose;
## a machine gone takes them with it; a door back in the tree keeps everything.
func _exit_tree() -> void:
	if _keys.is_empty() and _cup_tokens.is_empty():
		return
	var machine: Node = get_parent()
	while machine != null and not machine is PhysicsBody3D:
		machine = machine.get_parent()
	var tree := get_tree()
	var room: Node = tree.current_scene if tree != null else null
	var out := (machine as Node3D).global_basis.z.normalized() if machine is Node3D else Vector3.FORWARD
	var at := (_slot.global_position if _slot != null and _slot.is_inside_tree() else global_position) + out * 0.10
	ArcadeCoinModule._settle.call_deferred(get_instance_id(), room, machine, _keys.duplicate(), _cup_tokens.duplicate(), at)


static func _settle(door_id: int, room: Node, machine: Node, keys: Array, tokens: Array, at: Vector3) -> void:
	var door := instance_from_id(door_id) as ArcadeCoinModule
	if door != null and is_instance_valid(door) and door.is_inside_tree() and not door.is_queued_for_deletion():
		return
	var gone := machine == null or not is_instance_valid(machine) or machine.is_queued_for_deletion() 			or not machine.is_inside_tree() or room == null or not is_instance_valid(room) or room.is_queued_for_deletion()
	for t: Variant in tokens:
		if not is_instance_valid(t):
			continue
		var tok := t as ArcadeToken
		if not tok.freeze or tok.is_picked_up():
			continue
		if gone:
			tok.queue_free()
			continue
		tok.remove_meta(&"cup_rel")
		tok.remove_collision_exception_with(machine)
		tok.global_position = at
		tok.freeze = false
		tok.sleeping = false
		at += Vector3.UP * 0.01
	if gone:
		return
	for key: Variant in keys:
		var made := ArcadeToken.make(Transform3D(Basis.IDENTITY, at), room, str(key))
		made.freeze = false
		at += Vector3.UP * 0.01
	if not keys.is_empty():
		print("[Arcade] %d coin(s) on their way into a door taken down: given back in front of the cabinet" % keys.size())
