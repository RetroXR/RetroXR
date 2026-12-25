## A headset on a captive cord to a plug of its own: what the RETRO XR headphones (Headphones) and the N-Gages'
## earbuds (Earphones) share. The captive end, the sink a host plays into, wearing it, and saving it.
##
## ── Why it IS a CompositeCable ───────────────────────────────────────────────
## For the reasons the Antenna gives: binning, saving and the netplay seat events all key on `is CompositeCable`.
## Unlike the aerial's, this lead's captive end has a plug: PlugA0 sits for good in the headset's own hidden IN jack
## (Body/LineIn), so the jack's lead resolves to the headset as a SINK exactly as a 3.5 mm cable into SpeakerPair's
## line-in does — AvSource.resolve walks OUT jack -> lead -> LineIn -> get_device() == this node. Nothing in the
## routing is new: the host cuts its own speaker because its jack's lead reaches a sink (phones_carry_sound), and it
## places its two voices where get_speaker_positions() says, every frame.
##
## ── Worn ────────────────────────────────────────────────────────────────────
## Only a placement: the headset rides the wearer's camera (_worn_offset). It changes no routing. VR: let go of it
## within WEAR_REACH of the view point; take it off by grabbing it. Desktop: "On your head" in its menu (the
## headset's, or its plug's). Saved; not sent to other players — a worn flag on the wire would put the headset on
## THEIR heads. They see it wherever the body's synced pose is.
class_name WornHeadset
extends CompositeCable

## The one level a headset plays the host at (the host's volume, pushed as a SpeakerPair's knob is).
const LEVEL := 0.7
## Full level within this of the listener, 1/d past it (SystemAudio / media_transport read get_audio_unit_size).
const UNIT_SIZE := 0.12
## VR: let go of the headset within this of the view point and it goes on the head.
const WEAR_REACH := 0.28

@onready var _body: HeadphonesBody = $Body
@onready var _line_in: TrsPort = $Body/LineIn

## What its log lines are tagged with.
var log_tag := "Headset"
var worn := false
var _wearer: Node3D = null
var _source: Node3D = null


func _ready() -> void:
	super._ready()
	var captive := $PlugA0 as RcaPlug
	# The captive end: seated in the headset's own jack for good, and nothing else can take it or reach it.
	_line_in.pick_up_object(captive)
	captive.enabled = false
	captive.visible = false
	captive.collision_layer = 0
	captive.collision_mask = 0
	# The cord leaves the headset at the relief's tip, which is where the captive plug's mating face sits: a hidden
	# plug's handle would otherwise start the rope 30 mm off it, in the air.
	captive.cable_anchor = Vector3.ZERO
	_line_in.enabled = false
	_line_in.collision_layer = 0
	_line_in.visible = false
	for plug: RcaPlug in _end_plugs(End.B):
		plug.add_collision_exception_with(_body)
	_body.dropped.connect(_on_body_dropped.unbind(1))
	_body.grabbed.connect(_on_body_grabbed.unbind(2))


func _process(_delta: float) -> void:
	if worn:
		if not is_instance_valid(_wearer):
			take_off()
			return
		_body.global_transform = _wearer.global_transform * _worn_offset()


# ── what each headset says ───────────────────────────────────────────────────

## The left ear piece, then the right, in the body's frame.
func _ear_points() -> PackedVector3Array:
	return PackedVector3Array([Vector3.ZERO, Vector3.ZERO])


## The body on the wearer's camera.
func _worn_offset() -> Transform3D:
	return Transform3D.IDENTITY


## Called when it has just been put on or taken off.
func _on_worn_changed() -> void:
	pass


# ── the sink contract (SpeakerPair's, read by SystemAudio, media_transport and RetroTV) ──────────────────────

func on_av_topology_changed(_links: Array) -> void:
	pass


## Left ear first, then right: where the host's two channels play.
func get_speaker_positions() -> PackedVector3Array:
	var ears := _ear_points()
	return PackedVector3Array([_body.global_transform * ears[0], _body.global_transform * ears[1]])


func get_audio_unit_size() -> float:
	return UNIT_SIZE


func get_volume() -> float:
	return LEVEL


func on_av_source_found(source: Node3D) -> void:
	_source = source
	print("[%s] %s: carrying %s" % [log_tag, name, source.name])
	_push_level()


func on_av_source_lost(source: Node3D) -> void:
	if _source != source:
		return
	_source = null
	print("[%s] %s: %s no longer plays through them" % [log_tag, name, source.name])


func get_screen_mesh() -> MeshInstance3D:
	return null


func show_osd_timed(_text: String, _seconds: float = 2.0) -> void:
	pass


func hide_osd() -> void:
	pass


func _push_level() -> void:
	if not is_instance_valid(_source):
		return
	if _source.has_method("on_line_out_level_changed"):
		_source.on_line_out_level_changed()       # a set folds get_volume() into its own level
	else:
		AvSourceContract.push_volume(_source, LEVEL)


## Who is playing through them, or null.
func source() -> Node3D:
	return _source if is_instance_valid(_source) else null


# ── wearing ──────────────────────────────────────────────────────────────────

## Put the headset on `camera`'s head.
func put_on(camera: Node3D) -> void:
	if camera == null:
		push_warning("[%s] %s: no camera to put them on" % [log_tag, name])
		return
	if _body.is_picked_up():
		_body.drop()
	worn = true
	_wearer = camera
	_body.freeze = true
	_on_worn_changed()
	_body.global_transform = camera.global_transform * _worn_offset()
	call_deferred("_build_rope")
	print("[%s] %s: put on (%s)" % [log_tag, name, camera.name])


func take_off() -> void:
	if not worn:
		return
	worn = false
	var cam := _wearer
	_wearer = null
	_on_worn_changed()
	if _body.is_picked_up():
		# Grabbed off the head: XR-tools captured restore_freeze = true from the worn (frozen) body at pick-up and
		# would hand it back on release, leaving the headset hanging in the air (MediaSlot/MediaTray do the same).
		_body.restore_freeze = false
	else:
		_body.freeze = false
		if is_instance_valid(cam):
			# Down in front of the face, where a hand would put them.
			_body.global_transform = Transform3D(cam.global_basis.orthonormalized(),
				cam.global_position - cam.global_basis.z * 0.35 + Vector3(0, -0.15, 0))
	print("[%s] %s: taken off" % [log_tag, name])


func _view_camera() -> Node3D:
	var vp := get_viewport()
	return vp.get_camera_3d() if vp != null else null


func _on_body_dropped() -> void:
	if worn:
		return
	var cam := _view_camera()
	if cam == null or not get_viewport().use_xr:
		return
	var d := _body.global_position.distance_to(cam.global_position)
	if d <= WEAR_REACH:
		put_on(cam)


func _on_body_grabbed() -> void:
	if worn:
		take_off()


# ── its menu (ObjectOptionsPanel, through the body or the plug) ──────────────

func options_choices() -> Array:
	return [{"caption": "On your head", "items": ["Off", "On"], "selected": 1 if worn else 0}]


func options_choose(row: int, item: int) -> void:
	if row != 0:
		return
	if item == 1 and not worn:
		put_on(_view_camera())
	elif item == 0 and worn:
		take_off()


# ── save / restore ───────────────────────────────────────────────────────────

func carried_body_pose() -> Dictionary:
	if not is_instance_valid(_body):
		return {}
	var p := _body.global_position
	var r := _body.global_rotation_degrees
	return {"position": [p.x, p.y, p.z], "rotation": [r.x, r.y, r.z], "worn": worn}


func restore_carried_body(data: Dictionary) -> void:
	if not is_instance_valid(_body) or data.is_empty():
		return
	var pos: Array = data.get("position", [])
	var rot: Array = data.get("rotation", [])
	if pos.size() == 3:
		_body.global_position = Vector3(pos[0], pos[1], pos[2])
	if rot.size() == 3:
		_body.global_rotation_degrees = Vector3(rot[0], rot[1], rot[2])
	call_deferred("_build_rope")
	if bool(data.get("worn", false)):
		call_deferred("_restore_worn")


func _restore_worn() -> void:
	var cam := _view_camera()
	if cam != null:
		put_on(cam)
	else:
		print("[%s] %s: saved worn, but there is no camera to put them on" % [log_tag, name])
