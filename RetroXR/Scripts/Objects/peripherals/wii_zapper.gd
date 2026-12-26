## WiiZapper — the Wii Zapper (RVL-023) as a primitive: a gun a Wii Remote lies in the
## barrel of, with a Nunchuk on the stand behind.
##
## The FRONT grip has the trigger, which presses the remote's B. The hand on it aims and
## works the remote; the hand behind, on the Nunchuk, works its stick, C and Z. One hand
## alone always has the front grip, so it can still aim and fire. The Nunchuk's cord goes
## into the remote, as on the real one: seated without it, it does nothing.
##
## Frame: RetroXR-models nintendo/wii/zapper, which is its remote's: -Z out of the muzzle,
## +Y up. See WiiRemoteShell for what a mod's shell does; this adds `NunchukSeat`.
class_name WiiZapper
extends WiiRemoteShell

## Never renamed, for RemoteSeat's reason.
const NUNCHUK_SEAT := "NunchukSeat"

## The modeled Nunchuk's seat: its stick up and leaned back, its cord down behind the leg.
const NUNCHUK_SEAT_DEG := 22.4
const NUNCHUK_SEAT_AT := Vector3(0.0, -0.05529, 0.18795)
## The modeled Nunchuk's origin and turn (about X), in the game's Nunchuk.
const NUNCHUK_MODEL_DEG := 61.2
const NUNCHUK_MODEL_AT := Vector3(0.0, 0.001, -0.044)
## The game's Nunchuk's GrabPoint (nunchuk.tscn), for REMOTE_GRAB's reason: turned 45
## degrees about X.
const NUNCHUK_GRAB_DEG := 45.0
const NUNCHUK_GRAB_AT := Vector3(0.0, 0.0, 0.012)
## The Nunchuk's own box in the zone's frame, and the reach round it.
const NUNCHUK_CORE := AABB(Vector3(-0.019, -0.04, -0.045), Vector3(0.038, 0.08, 0.08))
const NUNCHUK_REACH := AABB(Vector3(-0.045, -0.06, -0.06), Vector3(0.09, 0.12, 0.12))

## The hand on the front grip, pointing down the barrel.
const FRONT_GRIP := Transform3D(Basis.IDENTITY, Vector3(0.0, -0.045, 0.044))
const TRIGGER_AT := Vector3(0.0, 0.001, -0.0215)
const TRIGGER_PULL_DEG := -6.0

var _nunchuk_seat: XRToolsSnapZone = null
var _nunchuk: Nunchuk = null
## The second hand took the front grip, and the first has gone to the back.
var _second_in_front := false


func _init() -> void:
	super._init()
	_nunchuk_seat = _add_seat(NUNCHUK_SEAT, _rear_grip(), _takes_nunchuk, NUNCHUK_CORE, NUNCHUK_REACH)


func _ready() -> void:
	super._ready()
	_nunchuk_seat.has_picked_up.connect(_on_nunchuk_seated)
	_nunchuk_seat.has_dropped.connect(_on_nunchuk_removed)
	SeatedCollision.follow(self, _nunchuk_seat)


## Where a hand holds the seated Nunchuk, which is also where its zone stands: a hand and a
## zone take hold of it by the same GrabPoint.
static func _rear_grip() -> Transform3D:
	var model := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(NUNCHUK_MODEL_DEG)), NUNCHUK_MODEL_AT)
	var seat := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(NUNCHUK_SEAT_DEG)), NUNCHUK_SEAT_AT)
	return seat * model.affine_inverse() \
		* Transform3D(Basis(Vector3.RIGHT, deg_to_rad(NUNCHUK_GRAB_DEG)), NUNCHUK_GRAB_AT)


func _takes_nunchuk(what: Node3D) -> bool:
	return what is Nunchuk


## The Nunchuk on the stand, or null. Read when saving.
func seated_nunchuk() -> Nunchuk:
	return _nunchuk if is_instance_valid(_nunchuk) else null


func restore_nunchuk(nunchuk: Nunchuk) -> void:
	_restore_into(_nunchuk_seat, nunchuk)


func _on_nunchuk_seated(what: Node3D) -> void:
	_nunchuk = what as Nunchuk
	print("[WiiShell] %s: %s seated" % [name, what.name])
	_share_hands()


func _on_nunchuk_removed() -> void:
	var was := _nunchuk
	_nunchuk = null
	if is_instance_valid(was):
		was.carried_by(null)
	print("[WiiShell] %s: Nunchuk out" % name)
	_share_hands()


# ── Which hand has which grip ─────────────────────────────────────────────────

func _front_hand() -> XRController3D:
	var second := _secondary()
	return second if second != null and _second_in_front else _primary()


func _rear_hand() -> XRController3D:
	var second := _secondary()
	return _primary() if second != null and _second_in_front else second


func grip_anchor(is_left: bool) -> Transform3D:
	var rear := _rear_hand()
	if rear != null and (rear.tracker == &"left_hand") == is_left:
		return _rear_grip()
	return FRONT_GRIP


## The second hand has whichever grip it closed on, judged before the hold is re-anchored.
func _on_grabbed_signal(what: Node3D, by: Node3D) -> void:
	if _primary() != null and is_instance_valid(by) and by.is_inside_tree() \
			and _grab_driver != null and _grab_driver.secondary != null and _grab_driver.secondary.by == by:
		var hand := global_transform.affine_inverse() * by.global_position
		_second_in_front = hand.distance_to(FRONT_GRIP.origin) < hand.distance_to(_rear_grip().origin)
	super._on_grabbed_signal(what, by)


## The front hand aims alone. The one behind is carried with the gun: sharing the pose with
## it would let a thumb on the Nunchuk's stick move the aim.
func _weigh_hands(first: Grab, second: Grab) -> void:
	_drive(first, 0.0 if _second_in_front else 1.0, 0.0 if _second_in_front else 1.0)
	_drive(second, 1.0 if _second_in_front else 0.0, 1.0 if _second_in_front else 0.0)


func _share_hands() -> void:
	if _secondary() == null:
		_second_in_front = false
	if is_instance_valid(_remote):
		_remote.carried_by(self, _front_hand(), null, _plays_on_desktop())
	if is_instance_valid(_nunchuk):
		_nunchuk.carried_by(self, _rear_hand(), _plays_on_desktop())


func _animate() -> void:
	_turn_part(get_node(^"TriggerPivot") as Node3D, Vector3.RIGHT, TRIGGER_PULL_DEG, "b")


# ── Building ──────────────────────────────────────────────────────────────────

func _build() -> void:
	var white := _plastic(SHELL_COLOR)
	var gray := _plastic(TRIM_COLOR)
	# The barrel: walls either side of the remote, a lip under its lens, and a floor with
	# two holes in it, for the remote's own B and under its SYNC.
	_box("WallLeft", Vector3(-20.5, -5, -48), Vector3(-18.7, 28.5, 101), white)
	_box("WallRight", Vector3(18.7, -5, -48), Vector3(20.5, 28.5, 101), white)
	_box("Muzzle", Vector3(-20.1, -4.1, -51), Vector3(20.1, 9, -47.2), white)
	_box("FloorFront", Vector3(-19, -4.6, -48), Vector3(19, -0.4, -26), white)
	_box("FloorMiddle", Vector3(-19, -4.6, 4), Vector3(19, -0.4, 72), white)
	_box("FloorRear", Vector3(-18.3, -13, 95), Vector3(18.3, -0.4, 100.4), white)
	# The two hooks that hold the remote's tail.
	for x: float in [-1.0, 1.0]:
		_box("Hook", Vector3(x * 21.4 - 1.2, 9, 90), Vector3(x * 21.4 + 1.2, 25, 97), gray)
	# The pistol grip, raked.
	_slab("Grip", Vector2(37, -8), Vector2(55, -96), 34, 30, white)
	# The slope and the tail under the stand.
	_slab("Slope", Vector2(94, -12), Vector2(186, -104), 24, 38, white)
	_box("Tail", Vector3(-18.4, -112.6, 172), Vector3(18.4, -97, 265.9), white)
	# The Nunchuk's stand: a strip out of the slope, and the leg the Nunchuk leans on.
	_box("Strip", Vector3(-16, -37, 110), Vector3(16, -28.5, 194), white)
	_slab("Leg", Vector2(186, -34), Vector2(238, -99), 13, 22, white)

	# Where a wrist strap leaves: round the side behind the remote's tail, clear of the stock
	# and the Nunchuk's stand under it (WiiWristStrap).
	var way_out := Marker3D.new()
	way_out.name = "StrapExit"
	way_out.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.0225, 0.0066, 0.1045))
	add_child(way_out)

	var pivot := Node3D.new()
	pivot.name = "TriggerPivot"
	pivot.position = TRIGGER_AT
	add_child(pivot)
	var blade := BoxMesh.new()
	blade.size = Vector3(0.009, 0.024, 0.007)
	_part("Trigger", blade, Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-14.0)), Vector3(0.0, -0.0165, 0.023)),
		gray, pivot)


## A slab along a line in the gun's side view, (z, y) in millimeters, `thick` across it.
func _slab(part_name: String, from: Vector2, to: Vector2, thick: float, wide: float, mat: Material) -> void:
	var along := to - from
	var mid := (from + to) * 0.5
	var half := Vector3(wide, thick, along.length()) * 0.5
	var centre := Vector3(0.0, mid.y, mid.x)
	_box(part_name, centre - half, centre + half, mat, rad_to_deg(-atan2(along.y, along.x)))
