## ArcadeCoinSlot — a coin door's slot. Not a button: nothing is pressed, a coin goes in.
##
## IN A HEADSET a free hand that comes within REACH of the slot has a token pinched at its fingertip (the door's coin
## module hands over the mesh). Far out the token sits in the hand's own frame, face across the hand; within ALIGN_NEAR it
## has turned to stand edge-on in the slot's line. Push it through the slot's mouth (its centre crossing the mouth's plane
## going inward, within the opening) and it is in: `coin_entered(from)` with where the token was, and the module slides it on
## inside from there. A hand that holds something (a pad, a gun: PokeTip.is_poking false) has no token.
##
## A TOKEN (ArcadeToken, loose or in any hand) goes in when its centre comes into the slot's own box: the box the pointer
## outlines and shows the coin glyph over, so where a coin is taken is where it is seen to be (the owner, 2026-11-15: "i would
## expect it to be the same area").
##
## WITH A POINTER (the desktop reticle, a laser) the slot is something to click: aimed at, it is outlined and shows the coin
## glyph. Holding a token, it is shown at the slot's mouth hopping in and out, ready (presenting()); a press is `clicked`,
## and the module slides that token in. Holding none, a press flies one in from the corner of the view.
##
## The slot's frame is in its PARENT's frame (the coin door): `insert_dir`, the way a coin goes in; `slot_long`, the slot's
## long side; `slot_length` how long it is. A coin stands in the plane of those two (`slot_basis`).
class_name ArcadeCoinSlot
extends Area3D

## A token went in from a hand, which held it at `from` (world) as it crossed the mouth.
signal coin_entered(from: Transform3D)
## The coin that went in last (ArcadeCoins key; "" for the token a bare hand pinches): set before coin_entered.
var last_key := ""
## The coin a bare hand pinches here: the key of the coin the unit behind the slot is set for ("" the token), so a quarter's slot
## hands a quarter (ArcadeCoinModule.set_entry; the owner, 2026-12-10: "the token should have the token come on your fingertip...
## the us quarter shall have the quarter... same for the yen").
var bare_key := ""
## A pointer pressed the slot.
signal clicked

## Every coin slot: a fingertip is the nearest one's (claims).
const GROUP := &"arcade_coin_slot"

const POINTABLE_LAYER := 1 << 20
## A fingertip this close to the slot has a token in it (metres): loose tokens near it are watched this far round.
const REACH := 0.15
## Where a fingertip has a token in it: a box IN FRONT of the slot's mouth, this far out of it, this far to either side of its
## middle along the slot and across it, and only this far in behind the mouth (the push that takes the coin through). A ball
## round the slot reached through the door, behind it (the owner, 2026-12-10: "should be a box in FRONT of the coin mechanism
## slot, not a sphere around a point").
const HAND_FRONT := 0.15
const HAND_ALONG := 0.06
const HAND_ACROSS := 0.06
const HAND_BEHIND := 0.03
## Within this the token has turned to the slot's line.
const ALIGN_NEAR := 0.05
## How far past the slot's ends, and to either side of its line, a token still goes in.
const OPENING_SLACK := 0.006
const OPENING_ACROSS := 0.012
## After a token goes in, the hand is empty this long.
const REFILL_SECONDS := 0.4
## The token is pinched at the fingertip: its centre this far ahead of the tip.
const PINCH_AHEAD := 0.006
## md-hand_coin (Symbols Nerd Font), shown while a pointer is on the slot.
const COIN_GLYPH := 0xF1890

@export var insert_dir := Vector3(0, 0, -1)
@export var slot_long := Vector3(1, 0, 0)
@export var slot_length := 0.03

var _interactive := true
var _hover := {}
var _outline: WidgetOutline = null
var _glyph: Label3D = null
var _controllers: Array[XRController3D] = []
var _held: MeshInstance3D = null
var _held_by: XRController3D = null
var _side := {}
var _refill := 0.0
# Frames idle so far (PokeWake.tick).
var _poke_idle := 0
## Loose tokens (ArcadeToken) near the slot: instance id -> whether each was in the slot's box last physics frame.
var _token_side := {}
## The token in a hand shown at the mouth while a pointer is on the slot, or null; how far through its hop it is.
var _presenting: ArcadeToken = null
var _hop := 0.0
## How far out of the mouth a presented token hops, at the lowest and the highest (metres), and how fast (hops a second).
const PRESENT_NEAR := 0.004
const PRESENT_FAR := 0.022
const PRESENT_HOPS := 1.6


func _ready() -> void:
	add_to_group(GROUP)
	collision_layer |= POINTABLE_LAYER
	PokeWake.ensure(self)
	_outline = WidgetOutline.attach(self)
	var lamp := get_node_or_null("ButtonMesh") as MeshInstance3D
	if lamp != null:
		_outline.set_source(lamp)
	await get_tree().process_frame
	if not is_inside_tree():
		return
	for node in XrControllers.all(get_tree()):
		_controllers.append(node as XRController3D)
	# A slot switched off before this frame (no unit behind it, a hidden player's door: set_interactive) stays asleep. It was
	# woken here whatever it had been told, and handed a fingertip the token it was dealt with no unit, on top of the quarter
	# of the slot beside it (the owner, 2026-12-11: "why do i see a retroxr token on my finger ... rather than the coin").
	set_process(_interactive and not _controllers.is_empty())


## The mesh and material a token in the hand wears (the door's coin module's).
func set_token(mesh: Mesh, material: Material) -> void:
	if _held == null:
		_held = MeshInstance3D.new()
		_held.name = "HeldCoin"
		_held.top_level = true
		_held.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_held.visible = false
		add_child(_held)
	_held.mesh = mesh
	_held.material_override = material
	# on a headset the room's bake translated the LAST coin's material onto this node: a quarter in the token's face
	PropLighting.mesh_changed(_held)


func set_interactive(on: bool) -> void:
	_interactive = on
	collision_layer = (collision_layer | POINTABLE_LAYER) if on else 0
	if not on:
		_hover.clear()
		_hide_held()
		_sync_pointer()
	set_process(on and not _controllers.is_empty())


## The way a coin goes in, the slot's long side and the coin's face, in the world.
func insert_dir_world() -> Vector3:
	var p := get_parent() as Node3D
	return ((p.global_basis if p != null else Basis.IDENTITY) * insert_dir).normalized()


## A coin standing in the slot's line: x along the slot, y its face (the cylinder's axis), z = x × y (along the insert).
func slot_basis() -> Basis:
	var p := get_parent() as Node3D
	var b := p.global_basis if p != null else Basis.IDENTITY
	return slot_basis_of((b * insert_dir).normalized(), (b * slot_long).normalized())


static func slot_basis_of(insert: Vector3, long: Vector3) -> Basis:
	var x := (long - insert * long.dot(insert)).normalized()
	var y := insert.cross(x).normalized()
	return Basis(x, y, x.cross(y))


## Where the token goes in: a little out from the slot, against the insert direction.
func mouth() -> Vector3:
	return global_position - insert_dir_world() * 0.015


## Where a token in a hand is: pinched at the tip, in the hand's frame (face across the hand) far from the slot, turned to the
## slot's own within ALIGN_NEAR. Pure.
static func held_coin_pose(tip: Vector3, hand: Basis, slot_pos: Vector3, slot: Basis) -> Transform3D:
	var h := hand.orthonormalized()
	var in_hand := Basis(h.y, h.x, -h.z)
	var d := tip.distance_to(slot_pos)
	var w := 1.0 - smoothstep(ALIGN_NEAR, ALIGN_NEAR * 2.5, d)
	var q := Quaternion(in_hand).slerp(Quaternion(slot.orthonormalized()), w)
	return Transform3D(Basis(q), tip - h.z * PINCH_AHEAD)


## Whether `p` (world) is in the slot's box: its pointable shapes (boxes), the one a token goes in through.
func contains(p: Vector3) -> bool:
	for c in get_children():
		var col := c as CollisionShape3D
		if col == null or not col.shape is BoxShape3D:
			continue
		var l := col.global_transform.affine_inverse() * p
		var h := (col.shape as BoxShape3D).size * 0.5
		if absf(l.x) <= h.x and absf(l.y) <= h.y and absf(l.z) <= h.z:
			return true
	return false


## The token in a hand being shown at the mouth, or null; and where it is shown.
func presenting() -> ArcadeToken:
	return _presenting if is_instance_valid(_presenting) and _presenting.is_picked_up() else null


func presented_pose() -> Transform3D:
	return _held.global_transform if _held != null else Transform3D(slot_basis(), mouth())


## The token it showed has gone in: the hop stops, the hand's token is not shown again.
func end_presenting() -> void:
	_presenting = null
	_hide_held()


func _present(delta: float) -> bool:
	var token: ArcadeToken = ArcadeToken.held_near(get_tree(), global_position) if not _hover.is_empty() else null
	# The coin it was showing may have gone in since (spent: freed), and a freed coin passed as an ArcadeToken stopped the game
	# (the owner, 2026-12-08, putting a yen in)
	if not is_instance_valid(_presenting):
		_presenting = null
	if token != _presenting:
		_show_token(_presenting, true)
		_presenting = token
		_hop = 0.0
	if token == null:
		return false
	_show_token(token, false)
	_hop += delta
	var into := insert_dir_world()
	var out := lerpf(PRESENT_NEAR, PRESENT_FAR, absf(sin(_hop * PI * PRESENT_HOPS)))
	_held.global_transform = Transform3D(slot_basis(), mouth() - into * out)
	_held.visible = true
	return true


## (untyped: a freed token passed as an ArcadeToken fails the call itself, before the check here)
static func _show_token(token, on: bool) -> void:
	if is_instance_valid(token) and (token as Node).has_node("Mesh"):
		(token.get_node("Mesh") as Node3D).visible = on


func _process(delta: float) -> void:
	if _held != null and _present(delta):
		return
	if _controllers.is_empty():
		if _held_by == null:
			_hide_held()
		return
	_refill = maxf(0.0, _refill - delta)
	var slot_pos := global_position
	var best: XRController3D = null
	var best_d := INF
	for c in _controllers:
		if not is_instance_valid(c) or not c.get_is_active() or not PokeTip.is_poking(c):
			continue
		var tip := PokeTip.tip_of(c)
		if not claims(tip):
			continue
		var d := tip.distance_to(slot_pos)
		if d < best_d:
			best_d = d
			best = c
	if best == null or _held == null or _held.mesh == null:
		if best == null:
			_side.clear()
		_hide_held()
		_poke_idle = PokeWake.tick(self, _refill > 0.0 or not _hover.is_empty()
			or PokeTip.any_tip_within(_controllers, slot_pos, PokeTip.WIDGET_NEAR), _poke_idle)
		return
	_poke_idle = 0
	var pose := held_coin_pose(PokeTip.tip_of(best), best.global_basis, slot_pos, slot_basis())
	var went_in := hand_step(best.get_instance_id(), pose.origin, _refill <= 0.0)
	if _refill > 0.0:
		_hide_held()
		return
	_held.global_transform = pose
	if not _held.visible or _held_by != best:
		# Once per hand arriving, never per frame: which slot draws a coin at this fingertip, and which coin.
		print("[Coin] %s shows %s at %s's fingertip, drawn as the %s; %.0f mm from its mouth, interactive %s" % [
			get_path(), bare_key if not bare_key.is_empty() else "the token", best.name,
			ArcadeCoins.describe_mesh(_held.mesh), PokeTip.tip_of(best).distance_to(mouth()) * 1000.0, _interactive])
	_held.visible = true
	_held_by = best
	if went_in:
		_refill = REFILL_SECONDS
		_hide_held()
		Haptics.click(best, true, &"coin_slot")
		last_key = bare_key
		coin_entered.emit(pose)


## Whether a fingertip at `tip` (world) has this slot's coin: in its box (in_hand_box) and nearer this slot's mouth than any other
## slot's whose box it is in too. A cabinet's coin entries stand in pairs a few centimetres apart, and each slot handed the same
## fingertip its own coin: in front of a quarter slot the token of the one beside it showed (the owner, 2026-12-11: "i still see
## a retroxr token show up on my finger when i get near the now replaced box").
func claims(tip: Vector3) -> bool:
	if not _interactive or not in_hand_box(tip):
		return false
	var mine := tip.distance_to(mouth())
	for n in get_tree().get_nodes_in_group(GROUP):
		var other := n as ArcadeCoinSlot
		if other == null or other == self or not other._interactive or not other.is_visible_in_tree() or not other.in_hand_box(tip):
			continue
		var theirs := tip.distance_to(other.mouth())
		if theirs < mine or (is_equal_approx(theirs, mine) and other.get_instance_id() < get_instance_id()):
			return false
	return true


## Whether a fingertip at `tip` (world) is where a hand has a token: in the box in front of the mouth (HAND_FRONT etc.).
func in_hand_box(tip: Vector3) -> bool:
	var rel := tip - mouth()
	var out := -rel.dot(insert_dir_world())
	var sb := slot_basis()
	return out >= -HAND_BEHIND and out <= HAND_FRONT \
		and absf(rel.dot(sb.x)) <= slot_length * 0.5 + HAND_ALONG and absf(rel.dot(sb.y)) <= HAND_ACROSS


## Where hand `id`'s token is now (`at`, world): true when it has just gone in, its centre crossing the mouth's plane going
## inward inside the opening, or coming into the slot's box. Which side it is on is kept up whether or not the hand has a
## token (`armed` false: the refill after one went in). It was not, and the fingertip that pushed a coin in and stayed there
## was read 0.4 s later against where it had been BEFORE the push: a second coin from the one push.
func hand_step(id: int, at: Vector3, armed: bool) -> bool:
	var rel := at - mouth()
	var depth := rel.dot(insert_dir_world())
	var sb := slot_basis()
	var along := absf(rel.dot(sb.x))
	var across := absf(rel.dot(sb.y))
	var was: float = _side.get(id, -1.0)
	_side[id] = depth
	var through := was < 0.0 and depth >= 0.0 and along <= slot_length * 0.5 + OPENING_SLACK and across <= OPENING_ACROSS
	var was_in: bool = _side.get(-id, false)
	var now_in := contains(at)
	_side[-id] = now_in
	return armed and (through or (now_in and not was_in))


## A loose token (ArcadeToken: one off a cash box, in a hand or not) pushed through the mouth goes in as a hand's does: its
## centre crossing the mouth's plane going inward, inside the opening. It leaves the room, and the module slides a coin in from
## where it was. Physics frames, so it works on the desktop too; nothing to do when no token is about.
func _physics_process(_delta: float) -> void:
	if not _interactive:
		return
	var tokens := get_tree().get_nodes_in_group(ArcadeToken.GROUP)
	if tokens.is_empty():
		if not _token_side.is_empty():
			_token_side.clear()
		return
	for n in tokens:
		var token := n as Node3D
		var id := token.get_instance_id()
		if token == _presenting or token.global_position.distance_to(global_position) > REACH:
			_token_side.erase(id)
			continue
		var now_in := contains(token.global_position)
		var was_in: bool = _token_side.get(id, false)
		_token_side[id] = now_in
		if now_in and not was_in:
			var from := token.global_transform
			_token_side.erase(id)
			last_key = (token as ArcadeToken).coin_key() if token is ArcadeToken else ""
			spend(token)
			coin_entered.emit(from)


## A token goes into a slot: out of whatever hand holds it first (a hand left holding a freed body), then out of the room.
static func spend(token: Node3D) -> void:
	if token is XRToolsPickable and (token as XRToolsPickable).is_picked_up():
		(token as XRToolsPickable).drop()
	token.queue_free()


func _hide_held() -> void:
	if _held != null:
		_held.visible = false
	_held_by = null


## The hand holding a token now, if any (for the tests and the module).
func held_by() -> XRController3D:
	return _held_by if _held != null and _held.visible else null


func pointer_event(event: XRToolsPointerEvent) -> void:
	if not _interactive:
		return
	match event.event_type:
		XRToolsPointerEvent.Type.ENTERED:
			_hover[event.pointer] = true
		XRToolsPointerEvent.Type.EXITED:
			_hover.erase(event.pointer)
		XRToolsPointerEvent.Type.PRESSED:
			_hover[event.pointer] = true
			Haptics.click(Haptics.controller_of(event.pointer), true, &"coin_slot")
			clicked.emit()
	_sync_pointer()


func _sync_pointer() -> void:
	var on := not _hover.is_empty()
	if on:
		set_process(true)
	elif _presenting != null:
		_show_token(_presenting, true)
		_presenting = null
		_hide_held()
	if _outline != null:
		_outline.sync(on)
	if on and _glyph == null:
		_glyph = Label3D.new()
		_glyph.name = "HoverGlyph"
		var fv := FontVariation.new()
		fv.base_font = ThemeDB.fallback_font
		var symbols: Font = load(VRHinge.SYMBOL_FONT_PATH)
		if symbols != null:
			fv.fallbacks = [symbols]
		_glyph.font = fv
		_glyph.font_size = 96
		_glyph.pixel_size = 0.03 / 96.0
		_glyph.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_glyph.no_depth_test = true
		_glyph.render_priority = 2
		_glyph.outline_size = 18
		_glyph.outline_modulate = Color(0.0, 0.0, 0.0, 0.7)
		_glyph.text = String.chr(COIN_GLYPH)
		add_child(_glyph)
		_glyph.position = -insert_dir.normalized() * 0.03 + Vector3(0, 0.03, 0)
	if _glyph != null:
		_glyph.visible = on
