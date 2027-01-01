## ScreenLayer — a screen's picture on a headset layer of its own.
##
## A picture drawn as part of the room is sampled twice: once into the eye image and once
## more by the headset. On a layer the headset samples it once, at
## QualityManager.screen_buffer_scale times the pixels the room would have had there, so small text on a GBA stays readable while the room
## itself is drawn at a lower size.
##
## How: the layer lies BEHIND the room's picture and shows through a hole in it
## (screen_layer_hole.gdshader) drawn on the glass, so hands, cabinets and lasers in front
## of the screen cover it as they always did. The layer's picture is the glass itself, seen
## by a flat camera standing in the same room: whatever material the screen wears, the
## room's light on it and the room's tonemap are all as they were. Nothing else changes for
## the screen's owner, who goes on painting the same mesh.
##
## An open menu stays in the room: a layer for it was measured at 2.5 ms, and what it needed
## was letters made at the size they are drawn at (MenuStyle.fine_text).
##
## Who sees what: a screen is on ScreenCastLight.SCREEN_LAYER and EYE_ONLY. Once a layer is
## in use the player's camera looks at EYE_ONLY and no longer at SCREEN_LAYER, and a screen
## on a layer gives up EYE_ONLY to its hole. Every other camera goes on seeing the screen.
##
## Its size follows the player: 2 to 2.8 of its pixels to each of the panel's that the screen covers, made again as they
## come nearer or go away (steps_for), and the headset samples it with its own better filter (FILTER). Fewer lose detail; more
## than 3.2 lose it too, as the headset goes over to a smaller copy (2026-12-25, performance.md). It was one size for each kind
## of screen, and a GBA held to the face had 208 x 136, less than the game's own 240 x 160.
##
## It is drawn again only when it has to be (_must_draw): never for a screen the player cannot see, and for one whose owner
## says when its glass changed (`offer`'s `stamp`), not between two pictures. The headset goes on showing the last one.
##
## A layer costs a Quest 3 about 0.15 ms, so `most` of them are up at once: the screens that
## are on and look the largest. Needs RetroXR's engine (OpenXRCompositionLayer.mipmap_count);
## without it, off a headset, or for a picture that differs per eye, the screen is drawn in
## the room.
class_name ScreenLayer
extends Node

## Render layer 22: only the player's camera looks at it (a camera's default mask stops at 20).
const EYE_ONLY := 1 << 21
## Sizes the picture is kept in, each half the last. The headset picks between them, which
## is what keeps a screen seen from across the room from shimmering.
const COPIES := 4
## How many screens at once, the ones that look largest: a cabinet's costs a Quest 3 ~0.6 ms.
static var most := 4
## How far away a screen is held or watched: the size its layer's steps are counted from.
const NEAR_HANDHELD := 0.2
const NEAR_SET := 1.0
const NEAR_CABINET := 0.7
## An eyepiece, at the eye.
const NEAR_LENS := 0.15
## A memory card's own little screen is held right up to the eyes.
const NEAR_CARD := 0.2
const LONGEST_SIDE := 2048
## TvDisplay.GLASS_RENDER_PRIORITY, restated: naming that class here loads half the game from
## a script the first autoloads need, and left MenuTheme half loaded (screen_layer_tests).
const GLASS_PRIORITY := -100
const LOOK_S := 0.25
## How often the server is asked whether it still draws each hole. What hides one tells the server, not the node (ArcadeInsides).
const CHECK_S := 1.0
## A screen resized since its layer was made gets a new one past this much.
const RESIZED := 1.25
## Each step nearer is this much, and so are the picture's pixels; a step below 0 is one farther off.
const NEARER := 1.4
const MOST_STEPS := 4
const FEWEST_STEPS := -6
## A layer is made for this much nearer than the player is. Screen Eye Buffer's 200% is 1.6 pixels to each of a Quest 3's
## panel, and the picture is at its best from 2.
const SPARE := 1.25
## How many of its picture's pixels a side a shader takes the mean of: a layer smaller than the picture by more than that
## would skip some, and shimmer. A 1080p video's is 480 pixels for a player across the room; the headset's smaller copies do
## the rest, and a shader that reads ten a side cost more than the pixels it saved (performance.md).
const REACH := {
	"res://Shaders/crt_effect_mobile.gdshader": 4.0,
	"res://Shaders/screen_area.gdshader": 3.0,
	"res://Shaders/screen_area_lit.gdshader": 3.0,
}
const REACH_ELSE := 2.0
## Coming nearer makes a picture no longer than this: about what the panel can show of it, and a television's at 2048 cost a
## Quest 3 3 ms (1.3 at this).
const NEARER_SIDE := 1536
## How far past a step the player must be before the smaller picture is made again.
const BACK_OFF := 1.15
## A screen somebody plays at (`Offer.played`) gets ONE size for as long as they are at it, made for this many steps nearer: a
## head that leans in and out of a game would have it made again at every lean. For a cabinet that is 36 cm, and its picture is
## within what the headset shows best from there to past a meter (performance.md).
const PLAYED_STEPS := 2
## At it: within this many times its offer's `near_m`, and until this many.
const PLAYED_NEAR := 2.2
const PLAYED_KEEP := 2.7
## A screen that has a layer keeps it unless another looks this much larger.
const KEEP := 1.4
## Frames a new layer is drawn before the hole opens on it.
const SETTLE_FRAMES := 3
## A screen whose glass has not changed is drawn again all the same this often, for the room's light on it.
const REFRESH_MSEC := 100
## And when the eye has moved by this much of its distance from the glass: a bulging tube and its sheen look different from there.
const EYE_MOVED := 0.01
## How much wider than an eye's view a screen counts as seen in: a head turns 4 degrees in a frame.
const WIDER := 1.25
## Meta's filter for a layer with more pixels than the panel shows of it, at its best (2). Its sharpening, which the room
## has, was as clear up close and shimmered three times as much from 1.2 m.
const FILTER := "XR_FB_composition_layer_settings/manual/supersampling_mode"
const FILTER_BEST := 2
## On a hole: it is no part of the cabinet it stands in, never hidden with its insides, and one come or gone is nothing new there
## (ArcadeInsides).
const META_HOLE := &"screen_layer_hole"
const HOLE := preload("res://Shaders/screen_layer_hole.gdshader")

## The switch (tests and measurements).
static var enabled := true
## Every layer drawn every frame, as they were until 2026-12-31 (measurements).
static var redraw_all := false
static var _offers: Array[Offer] = []
static var _node: ScreenLayer = null
## Shader -> how it treats the two eyes (_eyes_of).
static var _eyes := {}
## Shader -> whether it can round its corners (corners_of).
static var _rounds := {}

var _slots: Array[Slot] = []
var _since_look := LOOK_S
var _since_check := 0.0
var _checking := false
var _said := ""


class Offer:
	var mesh: MeshInstance3D
	var near_m: float
	var showing: Callable
	## Answers with something that differs once what is on the glass does, or null for a glass that never keeps still. Without
	## one the layer is drawn every frame.
	var stamp: Callable
	## Answers whether a game runs on it, for a screen the player stands before (PLAYED_STEPS). Without one its size follows them.
	var played: Callable
	var layers := 0
	## Its glass at the last look, to tell a size that has settled from one being dragged.
	var glass := Vector2.ZERO


class Slot:
	## The player's Screen Eye Buffer when it was made.
	var density := 0.0
	## Steps nearer than its offer's `near_m` that it was made for, below 0 farther.
	var steps := 0
	## How far off it has `density` times the room's pixels: a menu's Debug tab says so.
	var near := 0.0
	var offer: Offer
	## The one it takes over from, on show until this one has been drawn.
	var before: Slot
	## Made at the one size of a game being played.
	var played := false
	## When its hole was found hidden (msec), 0 while it is drawn.
	var gone_msec := 0
	var mesh_was: Mesh
	var box: AABB
	var view: SubViewport
	var camera: Camera3D
	var layer: Node3D
	var hole: MeshInstance3D
	var cut: ShaderMaterial
	var corners := Vector3.INF
	## Frames it has been up.
	var drawn := 0
	## What its glass was, from where it was seen and when, as its picture was last drawn.
	var stamp: Variant = null
	var seen_from := Vector3.INF
	var drawn_msec := 0
	var size := Vector2.ZERO


# ── For the screens ───────────────────────────────────────────────────────────

## Let this screen have a layer whenever `showing` answers true. Once is enough: a freed
## mesh is forgotten. `stamp`: see Offer.
static func offer(mesh: MeshInstance3D, near_m: float, showing: Callable, stamp := Callable(), played := Callable()) -> void:
	if mesh == null or not can_run():
		return
	for o in _offers:
		if o.mesh == mesh:
			o.near_m = near_m
			o.showing = showing
			o.stamp = stamp
			o.played = played
			return
	var o := Offer.new()
	o.mesh = mesh
	o.near_m = near_m
	o.showing = showing
	o.stamp = stamp
	o.played = played
	_offers.append(o)
	if not is_instance_valid(_node):
		_node = ScreenLayer.new()
		_node.name = "ScreenLayer"
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_node)


## `offer` for a screen that shows its picture exactly while it wears one of `mats`.
static func offer_wearing(mesh: MeshInstance3D, near_m: float, mats: Callable, stamp := Callable(), played := Callable()) -> void:
	if mesh == null:
		return
	ScreenCastLight.mark_screen(mesh)
	offer(mesh, near_m, func() -> bool: return mats.is_valid() and (mats.call() as Array).has(mesh.get_active_material(0)), stamp, played)


## Whether this screen is on a layer now, for an owner that draws it differently there.
static func carries(mesh: MeshInstance3D) -> bool:
	if not is_instance_valid(_node):
		return false
	for s in _node._slots:
		if s.offer.mesh == mesh:
			return true
	return false


## What a menu's Debug tab says of this screen: its layer's pixels, and the Screen Eye Buffer they come to at what distance.
static func report(mesh: MeshInstance3D) -> String:
	if is_instance_valid(_node) and mesh != null:
		for s in _node._slots:
			if s.offer.mesh == mesh and s.before == null:
				return "%d × %d (%.0f%% at %.0f cm)" % [s.view.size.x, s.view.size.y, s.density * 100.0, s.near * 100.0]
	return "none, drawn in the room"


## Whether this build and headset can show a screen on a layer at all.
static func can_run() -> bool:
	return ScreenCastLight.screens_on_own_layer() and engine_ready()


## RetroXR's engine: smaller copies of a layer, and layers placed by the room's scale.
static func engine_ready() -> bool:
	for p in ClassDB.class_get_property_list(&"OpenXRCompositionLayer", true):
		if p["name"] == "mipmap_count":
			return true
	return false


## A camera's mask that is a copy of the player's, made to see the screens themselves.
static func room_mask(eye_mask: int) -> int:
	if eye_mask & EYE_ONLY == 0:
		return eye_mask
	return (eye_mask & ~EYE_ONLY) | ScreenCastLight.SCREEN_LAYER


static func eye_mask(room: int) -> int:
	return (room & ~ScreenCastLight.SCREEN_LAYER) | EYE_ONLY


# ── Sums, apart so a test can hold them ───────────────────────────────────────

## The picture's size for a glass of `size_m` watched from `near_m`, at `density` times the
## `per_radian` room pixels to a radian. Even at every smaller copy.
static func pixels_for(size_m: Vector2, near_m: float, per_radian: Vector2, density: float, longest := LONGEST_SIDE) -> Vector2i:
	var px := size_m / maxf(near_m, 0.05) * per_radian * density
	px *= minf(1.0, longest / maxf(maxf(px.x, px.y), 1.0))
	var step := 1 << (COPIES - 1)
	return Vector2i(maxi(ceili(px.x / step), 4) * step, maxi(ceili(px.y / step), 4) * step)


## The same for a player `steps` nearer than `near_m`, its longer side no smaller than `least` for one farther off (least_of;
## 0: not known, and then never smaller than at `near_m`).
static func pixels_at(size_m: Vector2, near_m: float, steps: int, per_radian: Vector2, density: float, least: int) -> Vector2i:
	var from := pixels_for(size_m, near_m, per_radian, density)
	var near := near_m / pow(NEARER, steps)
	if steps >= 0:
		return pixels_for(size_m, near, per_radian, density, maxi(NEARER_SIDE, maxi(from.x, from.y)))
	if least <= 0:
		return from
	var side := maxf(size_m.x * per_radian.x, size_m.y * per_radian.y) * density
	return pixels_for(size_m, clampf(side / least, near_m, near), per_radian, density)


## How many steps nearer than `near_m` a layer is made for, for a player `away` from its glass who has one made for `was`.
## Nearer at once, farther only when well past the step: a head that sways at the edge must not remake it.
static func steps_for(away: float, near_m: float, was := FEWEST_STEPS) -> int:
	var at := maxf(away, 0.01) / SPARE
	var want := clampi(ceili(log(near_m / at) / log(NEARER) - 0.001), FEWEST_STEPS, MOST_STEPS)
	if want < was and at < near_m / pow(NEARER, was - 1) * BACK_OFF:
		return was
	return want


## Is a player `away` from this screen playing at it? `was`: they were at the last look.
static func plays_at(o: Offer, away: float, was: bool) -> bool:
	return o.played.is_valid() and away < o.near_m * (PLAYED_KEEP if was else PLAYED_NEAR) and bool(o.played.call())


## The fewest pixels a layer's longer side can have and still show every pixel of the picture its screen wears, a game's
## frame or a video's. 0 when its material does not say.
static func least_of(mat: Material) -> int:
	var tex: Texture2D = null
	var reach := REACH_ELSE
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
		reach = REACH.get((mat as ShaderMaterial).shader.resource_path, REACH_ELSE)
		tex = (mat as ShaderMaterial).get_shader_parameter("source_tex") as Texture2D
	elif mat is BaseMaterial3D:
		tex = (mat as BaseMaterial3D).albedo_texture
	return ceili(maxi(tex.get_width(), tex.get_height()) / reach) if tex != null else 0


## How large a screen looks from `eye` (radians across its longer side), 0 from behind it.
## Out of view counts for less, not for nothing: a glance away must not rebuild a layer.
static func looks(eye: Transform3D, glass: Transform3D, size_m: Vector2) -> float:
	var to := glass.origin - eye.origin
	var dist := maxf(to.length(), 0.05)
	var dir := to / dist
	if glass.basis.z.normalized().dot(-dir) < 0.05:
		return 0.0
	var angle := maxf(size_m.x, size_m.y) / dist
	return angle if dir.dot(-eye.basis.z.normalized()) > 0.4 else angle * 0.25


## What the player looks through: [where it is, its projection] for each eye of a headset, or the camera's own.
static func views_of(viewport: Viewport) -> Array:
	var out: Array = []
	var xr := XRServer.primary_interface
	if viewport.use_xr and xr != null and xr.is_initialized():
		for v in xr.get_view_count():
			out.append([xr.get_transform_for_view(v, XRServer.world_origin), xr.get_projection_for_view(v, 1.0, 0.05, 100.0)])
		return out
	var cam := viewport.get_camera_3d()
	if cam != null:
		out.append([cam.global_transform, cam.get_camera_projection()])
	return out


## Whether a glass (its middle, +Z in front) is in any of `views`, or within WIDER of being. True with nothing to look through.
static func in_view(views: Array, glass: Transform3D, size: Vector2) -> bool:
	for view: Array in views:
		var from := (view[0] as Transform3D).affine_inverse() * glass
		var across := from.basis.x.normalized() * size.x * 0.5
		var up := from.basis.y.normalized() * size.y * 0.5
		var p: Projection = view[1]
		# How many of its corners are past each side of the view, and behind the eye: all four past one is out of it.
		var left := 0
		var right := 0
		var below := 0
		var above := 0
		var behind := 0
		for corner: Vector3 in [from.origin - across - up, from.origin + across - up, from.origin - across + up, from.origin + across + up]:
			var at := p * Vector4(corner.x, corner.y, corner.z, 1.0)
			var edge := at.w * WIDER
			left += int(at.x < -edge)
			right += int(at.x > edge)
			below += int(at.y < -edge)
			above += int(at.y > edge)
			behind += int(at.w <= 0.0)
		if maxi(maxi(maxi(left, right), maxi(below, above)), behind) < 4:
			return true
	return views.is_empty()


## The same for a screen of the room as the player sees it now.
static func sees(mesh: MeshInstance3D) -> bool:
	if mesh == null or mesh.mesh == null or not mesh.is_inside_tree():
		return false
	var box: AABB = glass_of(mesh.mesh)[1]
	var glass := _front_of(mesh)
	return in_view(views_of(mesh.get_viewport()), Transform3D(glass.basis, glass * box.get_center()), _size_of(glass, box))


## `size` with as much added at the sides, or above and below, as gives it the shape of `px`:
## what the layer shows. Its pixels are rounded, and the headset has not as many to the
## degree across as up, so a layer the size of the glass itself drew its picture 3% narrow.
static func cover(size: Vector2, px: Vector2i) -> Vector2:
	var shape := float(px.x) / float(maxi(px.y, 1))
	return Vector2(size.y * shape, size.y) if size.x <= size.y * shape else Vector2(size.x, size.x / shape)


## The off-center view of a glass from `from` (in its own frame, metres from its middle, +Z in
## front): [where the camera stands, near, far, size, frustum_offset]. The rectangle it draws
## is the glass's own at its middle depth, wherever it is seen from.
static func window_from(from: Vector3, size: Vector2, deep: float) -> Array:
	var away := maxf(from.z, deep * 0.5 + 0.05)
	var near := away - deep * 0.5 - 0.01
	var by := near / away
	return [Vector3(from.x, from.y, away), near, away + deep * 0.5 + 0.01, size.y * by, Vector2(-from.x, -from.y) * by]


## Whether both eyes see the same picture on this material: a layer has one.
static func same_for_both_eyes(mat: Material) -> bool:
	var sm := mat as ShaderMaterial
	if sm == null or sm.shader == null:
		return true
	match _eyes_of(sm.shader):
		0:
			return true
		1:
			var shift: Variant = sm.get_shader_parameter("eye_shift")
			var mode: Variant = sm.get_shader_parameter("stereo_mode")
			return shift == null or is_zero_approx(float(shift)) or (mode != null and int(mode) != 0)
	return false


## How a screen's shader rounds its glass: x its corner radius, y its curvature, z 1 when it
## rounds at all.
static func corners_of(mat: Material) -> Vector3:
	var sm := mat as ShaderMaterial
	if sm == null or sm.shader == null:
		return Vector3.ZERO
	if not _rounds.has(sm.shader):
		var has := false
		for u in sm.shader.get_shader_uniform_list():
			has = has or u["name"] == "crt_corner_radius"
		_rounds[sm.shader] = has
	if not _rounds[sm.shader] or not bool(_param(sm, "crt_enabled", true)):
		return Vector3.ZERO
	return Vector3(float(_param(sm, "crt_corner_radius", 0.04)), float(_param(sm, "crt_curvature", 0.0)), 1.0)


## `fallback` is the shader's own default, for the headless renderer, which knows none.
static func _param(sm: ShaderMaterial, key: String, fallback: Variant) -> Variant:
	var v: Variant = sm.get_shader_parameter(key)
	if v == null:
		v = RenderingServer.shader_get_parameter_default(sm.shader.get_rid(), key)
	return v if v != null else fallback


## 0: no difference. 1: screen_window, by its eye_shift. 2: always different.
static func _eyes_of(shader: Shader) -> int:
	if not _eyes.has(shader):
		var kind := 0
		if shader.code.contains("screen_window_surface.gdshaderinc"):
			kind = 1
		elif shader.code.contains("VIEW_INDEX"):
			kind = 2
		_eyes[shader] = kind
	return _eyes[shader]


# ── The layers ────────────────────────────────────────────────────────────────

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# After everything that moves a screen this frame.
	process_priority = 1000


func _exit_tree() -> void:
	for s in _slots.duplicate():
		_take_down(s, "the game closes")


func _process(delta: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if not enabled or eye == null or not eye.get_parent() is XROrigin3D or not get_viewport().use_xr:
		for s in _slots.duplicate():
			_take_down(s, "no headset view")
		return
	for s in _slots.duplicate():
		var why := _why_down(s)
		if not why.is_empty():
			_take_down(s, why)
		elif s.density != QualityManager.screen_buffer_scale:
			_take_down(s, "the player changed its size")
			_since_look = LOOK_S
	_since_look += delta
	if _since_look >= LOOK_S:
		_since_look = 0.0
		_choose(eye)
	if _slots.is_empty():
		return
	_since_check += delta
	if _since_check >= CHECK_S:
		_since_check = 0.0
		_check_holes()
	var views := views_of(get_viewport())
	for s in _slots.duplicate():
		_follow(s, eye, views)


static func _wants(o: Offer) -> bool:
	return _why_not(o).is_empty()


## Why this screen can have no layer now, "" when it can.
static func _why_not(o: Offer) -> String:
	if not is_instance_valid(o.mesh) or not o.mesh.is_inside_tree() or o.mesh.mesh == null:
		return "the screen is gone"
	if not o.mesh.is_visible_in_tree():
		return "the screen is hidden"
	if o.mesh.get_viewport() != o.mesh.get_tree().root:
		return "the screen left the room"
	if QualityManager.screen_buffer_scale <= 0.0:
		return "the player switched layers off"
	if not (o.showing.is_valid() and o.showing.call()):
		return "no picture on it"
	var mat := o.mesh.get_active_material(0)
	return "" if mat != null and same_for_both_eyes(mat) else "each eye sees its own picture"


static func _why_down(s: Slot) -> String:
	if not is_instance_valid(s.layer):
		return "its layer is gone"
	var why := _why_not(s.offer)
	return "its glass was changed" if why.is_empty() and s.offer.mesh.mesh != s.mesh_was else why


## Asks the server whether it draws each hole. On a worker: the server has a thread of its own, and waiting for its answer cost the
## main one 1 to 5.9 ms on a Quest.
func _check_holes() -> void:
	if _checking:
		return
	var holes := {}
	var scenario := RID()
	for s in _slots:
		if is_instance_valid(s.hole) and s.hole.visible and s.hole.mesh != null:
			holes[s.hole.get_instance_id()] = AABB(s.hole.global_transform * s.hole.get_aabb().get_center(), Vector3.ZERO).grow(0.005)
			scenario = s.hole.get_world_3d().scenario
	if holes.is_empty():
		return
	_checking = true
	var me := get_instance_id()
	BackgroundTask.start(func() -> void:
		var drawn := {}
		for id: int in holes:
			drawn[id] = RenderingServer.instances_cull_aabb(holes[id], scenario).has(id)
		ScreenLayer._checked.call_deferred(me, drawn), true, "screen holes")


static func _checked(me: int, drawn: Dictionary) -> void:
	var it := instance_from_id(me) as ScreenLayer
	if it == null:
		return
	it._checking = false
	for s in it._slots:
		if is_instance_valid(s.hole) and drawn.has(s.hole.get_instance_id()):
			it._note_hole(s, drawn[s.hole.get_instance_id()])


## A hole the server does not draw is a screen with no picture, whatever its node says: said once as it goes, and once it is back.
func _note_hole(s: Slot, drawn: bool) -> void:
	if not drawn and s.gone_msec == 0:
		s.gone_msec = Time.get_ticks_msec()
		push_warning("[ScreenLayer] %s has NO PICTURE: something hid the hole its layer shows through" % _who(s.offer))
	elif drawn and s.gone_msec != 0:
		print("[ScreenLayer] %s has its picture again, after %.1f s" % [_who(s.offer), (Time.get_ticks_msec() - s.gone_msec) / 1000.0])
		s.gone_msec = 0


func _choose(eye: Camera3D) -> void:
	_offers = _offers.filter(func(o: Offer) -> bool: return is_instance_valid(o.mesh))
	var at := eye.get_global_transform_interpolated()
	var remake: Slot = null
	for s in _slots:
		if s.before != null:
			remake = null
			break
		if remake == null and _outgrown(s, at.origin):
			remake = s
	if remake != null:
		_put_up(remake.offer, eye, remake)
	var ranked: Array = []
	for o in _offers:
		if not _wants(o):
			continue
		var glass := _front_of(o.mesh)
		var box: AABB = glass_of(o.mesh.mesh)[1]
		var score := looks(at, glass * Transform3D(Basis(), box.get_center()), _size_of(glass, box))
		if carries(o.mesh):
			score = maxf(score * KEEP, 0.001)
		# The game being played comes before all that is only on show about it.
		if plays_at(o, at.origin.distance_to(glass * box.get_center()), _is_played(o)):
			score += 1000.0
		if score > 0.0:
			ranked.append([score, o])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	ranked.resize(mini(ranked.size(), most))
	var chosen: Array = ranked.map(func(r: Array) -> Offer: return r[1])
	for s in _slots.duplicate():
		if not chosen.has(s.offer):
			_take_down(s, "others look larger")
	for o: Offer in chosen:
		if not carries(o.mesh):
			_put_up(o, eye)
			break  # one a look: each makes the headset a set of images
	# Nearest in front, should two overlap; one not drawn yet behind them all, the one it takes over from still on show.
	_slots.sort_custom(func(a: Slot, b: Slot) -> bool:
		if (a.before != null) != (b.before != null):
			return a.before != null
		return at.origin.distance_squared_to(a.offer.mesh.global_position) > at.origin.distance_squared_to(b.offer.mesh.global_position))
	for i in _slots.size():
		var order := i - most - 1
		if int(_slots[i].layer.get("sort_order")) != order:
			_slots[i].layer.set("sort_order", order)


## How many steps nearer this layer should be made for a player `away`, who had it made for `was`.
static func _steps_from(s: Slot, away: float, was: int, was_played: bool) -> int:
	s.played = plays_at(s.offer, away, was_played)
	return PLAYED_STEPS if s.played else steps_for(away, s.offer.near_m, was)


func _is_played(o: Offer) -> bool:
	return _slots.any(func(s: Slot) -> bool: return s.offer == o and s.played)


## Whether this layer wants another size: the glass was resized, or the player came nearer or went away. Not for where the
## player's head is while they play at it.
func _outgrown(s: Slot, eye: Vector3) -> bool:
	var glass := _front_of(s.offer.mesh)
	var now := _size_of(glass, glass_of(s.offer.mesh.mesh)[1])
	var settled := now.is_equal_approx(s.offer.glass)
	s.offer.glass = now
	var steps := _steps_from(s, eye.distance_to(glass * s.box.get_center()), s.steps, s.played)
	return settled and outgrown(s.view.size, pixels_at(now, s.offer.near_m, steps, _per_radian(), s.density, least_of(s.offer.mesh.get_active_material(0))))


static func outgrown(has: Vector2i, wants: Vector2i) -> bool:
	var by := Vector2(wants) / Vector2(has)
	return maxf(by.x, by.y) > RESIZED or minf(by.x, by.y) < 1.0 / RESIZED


## A glass leaning less than this in its own mesh is taken to stand along its box.
const LEAN_DEG := 0.5
## Kept on a mesh: [its box, the turn that puts its front along +Z, its box turned so] (glass_of).
const GLASS_META := &"screen_layer_glass"


## [the turn that puts a glass's front along +Z, the glass's own box turned so].
##
## Asked of its triangles, not of its box alone: an arcade cabinet's model has the tube's lean in its vertices (TMNT's 42
## degrees), its box is then nearly as deep as it is tall, and a layer laid along that box stood upright through a leaning
## hole. The picture stuck out of the cabinet from the side and the two eyes disagreed about it from the front.
static func glass_of(mesh: Mesh) -> Array:
	var box := mesh.get_aabb()
	var kept: Array = mesh.get_meta(GLASS_META, [])
	if not kept.is_empty() and kept[0] == box:
		return [kept[1], kept[2]]
	var turn := front(box)
	var lies := lying(box)
	# A box with no depth can hold no lean: nothing to read back.
	if box.get_shortest_axis_size() > box.get_longest_axis_size() * 0.001:
		var n := facing(MeshArraysCache.faces(mesh))
		if n != Vector3.ZERO and rad_to_deg(n.angle_to(turn.z)) > LEAN_DEG:
			var up := Vector3.UP if absf(n.y) < 0.95 else Vector3.FORWARD
			var x := up.cross(n).normalized()
			turn = Basis(x, n.cross(x), n)
			lies = MeshArraysCache.bounds(mesh, Transform3D(turn.inverse(), Vector3.ZERO))
			print("[ScreenLayer] a glass leans %.1f degrees in its mesh: %.0f x %.0f mm, %.0f deep" % [
				rad_to_deg(n.angle_to(front(box).z)), lies.size.x * 1000.0, lies.size.y * 1000.0, lies.size.z * 1000.0])
	mesh.set_meta(GLASS_META, [box, turn, lies])
	return [turn, lies]


## The way a glass's triangles look, taken together (the side that is drawn), or ZERO for a closed body, which looks every way.
static func facing(faces: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	var area := 0.0
	for i in range(0, faces.size() - 2, 3):
		var n := (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i])
		sum += n
		area += n.length()
	return sum.normalized() if area > 0.0 and sum.length() > area * 0.5 else Vector3.ZERO


## The same by its box alone: a flat glass's front is along the thinnest side, Z for nearly all, Y for a PlaneMesh
## (the PocketStation's).
static func front(box: AABB) -> Basis:
	match box.size.min_axis_index():
		Vector3.AXIS_X:
			return Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)
		Vector3.AXIS_Y:
			return Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
	return Basis.IDENTITY


## A glass's box as `front` turns it.
static func lying(box: AABB) -> AABB:
	return Transform3D(front(box).inverse(), Vector3.ZERO) * box


static func _front_of(mesh: MeshInstance3D) -> Transform3D:
	return mesh.get_global_transform_interpolated() * Transform3D(glass_of(mesh.mesh)[0] as Basis, Vector3.ZERO)


static func _size_of(glass: Transform3D, box: AABB) -> Vector2:
	var by := glass.basis.get_scale()
	return Vector2(box.size.x * absf(by.x), box.size.y * absf(by.y))


## A layer for this screen, or a new one in place of `before`, which stays until this one has a picture.
func _put_up(o: Offer, eye: Camera3D, before: Slot = null) -> void:
	var from := Time.get_ticks_usec()
	var s := Slot.new()
	s.offer = o
	s.density = QualityManager.screen_buffer_scale
	s.mesh_was = o.mesh.mesh
	s.box = glass_of(o.mesh.mesh)[1]
	var glass := _front_of(o.mesh)
	var size := _size_of(glass, s.box)
	s.before = before
	s.steps = _steps_from(s, eye.global_position.distance_to(glass * s.box.get_center()), before.steps if before != null else FEWEST_STEPS,
		before != null and before.played)
	s.view = SubViewport.new()
	s.view.name = "Picture"
	var per := _per_radian()
	s.view.size = pixels_at(size, o.near_m, s.steps, per, s.density, least_of(o.mesh.get_active_material(0)))
	s.near = size.x * per.x * s.density / s.view.size.x
	s.view.transparent_bg = true
	s.view.msaa_3d = Viewport.MSAA_DISABLED
	s.view.positional_shadow_atlas_size = 0
	s.view.gui_disable_input = true
	s.view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(s.view)
	s.camera = Camera3D.new()
	s.camera.projection = Camera3D.PROJECTION_FRUSTUM
	s.camera.keep_aspect = Camera3D.KEEP_HEIGHT
	s.camera.near = 0.001
	s.camera.cull_mask = ScreenCastLight.SCREEN_LAYER
	s.camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	s.view.add_child(s.camera)
	s.camera.current = true
	if not _make_layer(s, eye.get_parent()):
		push_warning("[ScreenLayer] this headset shows no layers; screens stay in the room")
		s.layer.queue_free()
		s.view.queue_free()
		enabled = false
		return
	s.hole = hole_over(s.mesh_was)
	s.cut = s.hole.get_surface_override_material(0) as ShaderMaterial
	add_child(s.hole, true)
	_slots.append(s)
	print("[ScreenLayer] %s %s: %d x %d px for %.0f x %.0f mm from %.0f cm, %d of %d, %.1f ms%s" % [_who(o),
		"up" if before == null else "made again", s.view.size.x, s.view.size.y, size.x * 1000.0, size.y * 1000.0,
		s.near * 100.0, _slots.size() - (0 if before == null else 1), most, (Time.get_ticks_usec() - from) / 1000.0, ", played" if s.played else ""])


## The hole for a glass, not shown yet. It lies on the glass, so whoever asks what is shut in behind a cabinet's walls must be told
## it is not (META_HOLE): with the glass for a wall the hole was "inside", was hidden, and a game being played had no screen.
static func hole_over(mesh: Mesh) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = HOLE
	mat.render_priority = GLASS_PRIORITY
	var hole := MeshInstance3D.new()
	hole.name = "Hole"
	hole.set_meta(META_HOLE, true)
	hole.mesh = mesh
	hole.layers = EYE_ONLY
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hole.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	hole.visible = false
	hole.set_surface_override_material(0, mat)
	return hole


func _make_layer(s: Slot, origin: Node) -> bool:
	s.layer = ClassDB.instantiate(&"OpenXRCompositionLayerQuad") as Node3D
	s.layer.name = "ScreenLayerPiece"
	s.layer.set("sort_order", -1)
	s.layer.set("mipmap_count", COPIES)
	s.layer.set(FILTER, FILTER_BEST)
	origin.add_child(s.layer)
	s.layer.set("layer_viewport", s.view)
	return s.layer.call("is_natively_supported")


func _take_down(s: Slot, why: String) -> void:
	_slots.erase(s)
	if is_instance_valid(s.offer.mesh) and s.offer.layers != 0:
		s.offer.mesh.layers = s.offer.layers
	s.offer.layers = 0
	_free(s)
	print("[ScreenLayer] %s down: %s%s" % [_who(s.offer), why, "" if s.gone_msec == 0 else
		" (it had had no picture for %.1f s)" % ((Time.get_ticks_msec() - s.gone_msec) / 1000.0)])


func _free(s: Slot) -> void:
	for n: Node in [s.hole, s.layer, s.view]:
		if is_instance_valid(n):
			n.queue_free()


## The layer, its camera and the hole, all from the one pose the glass is drawn at.
func _follow(s: Slot, eye: Camera3D, views: Array) -> void:
	_place(s, eye)
	# Never UPDATE_ONCE, for which the engine makes the headset a new set of images each time.
	s.view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _must_draw(s, eye, views) else SubViewport.UPDATE_DISABLED
	s.drawn += 1
	if s.drawn == SETTLE_FRAMES:
		s.hole.visible = true
		if s.before != null:
			if s.before.gone_msec != 0:
				print("[ScreenLayer] %s has its picture again with a new layer, after %.1f s" % [
					_who(s.offer), (Time.get_ticks_msec() - s.before.gone_msec) / 1000.0])
			_slots.erase(s.before)
			_free(s.before)
			s.before = null
		if s.offer.layers == 0:
			s.offer.layers = s.offer.mesh.layers
			s.offer.mesh.layers = ScreenCastLight.SCREEN_LAYER
		var mask := eye_mask(eye.cull_mask)
		if eye.cull_mask != mask:
			eye.cull_mask = mask


## Whether this layer's picture is drawn this frame. One that is not shows what it last had.
func _must_draw(s: Slot, eye: Camera3D, views: Array) -> bool:
	if s.drawn <= SETTLE_FRAMES or redraw_all:
		return true
	var glass := s.layer.global_transform
	if not in_view(views, glass, s.size):
		s.stamp = null
		return false
	var stamp: Variant = s.offer.stamp.call() if s.offer.stamp.is_valid() else null
	var from := glass.affine_inverse() * eye.global_position
	var now := Time.get_ticks_msec()
	if stamp != null and stamp == s.stamp and now - s.drawn_msec < REFRESH_MSEC and from.distance_to(s.seen_from) < EYE_MOVED * from.length():
		return false
	s.stamp = stamp
	s.seen_from = from
	s.drawn_msec = now
	return true


## The camera stands where the player's head is, looking straight at the glass through a
## window the size of it: the picture is still a flat one, and what the glass does by the
## angle it is seen at (its sheen, a lit LCD) comes out as it does in the room.
func _place(s: Slot, eye: Camera3D) -> void:
	s.box = glass_of(s.offer.mesh.mesh)[1]
	var glass := _front_of(s.offer.mesh)
	var size := _size_of(glass, s.box)
	var flat := glass.basis.orthonormalized()
	var deep := s.box.size.z * absf(glass.basis.get_scale().z)
	var middle := glass * s.box.get_center()
	s.hole.global_transform = s.offer.mesh.get_global_transform_interpolated()
	var shown := cover(size, s.view.size)
	var window := window_from(flat.inverse() * (eye.global_position - middle), shown, deep)
	s.camera.global_transform = Transform3D(flat, middle + flat * (window[0] as Vector3))
	s.camera.near = window[1]
	s.camera.far = window[2]
	s.camera.size = float(window[3]) * overfill(s.view.size)
	s.camera.frustum_offset = window[4]
	# A bulging tube's picture is laid a quarter of the way back from its middle's front.
	s.layer.transform = XRServer.world_origin.affine_inverse() * Transform3D(flat, middle + flat.z * deep * 0.25)
	if not shown.is_equal_approx(s.size):
		s.size = shown
		s.layer.set("quad_size", shown)
	var corners := corners_of(s.offer.mesh.get_active_material(0))
	if corners != s.corners:
		s.corners = corners
		s.cut.set_shader_parameter("rounded", corners.z > 0.0)
		s.cut.set_shader_parameter("crt_corner_radius", maxf(corners.x, 0.001))
		s.cut.set_shader_parameter("crt_curvature", corners.y)


## How much smaller than the layer the window is cut, so the picture runs a pixel past the
## glass all round. Cut to the glass, its outermost pixels are half empty, and the headset
## draws them as a dotted dark line round a bright screen.
static func overfill(px: Vector2i) -> float:
	return 1.0 - 2.0 / mini(px.x, px.y)


## Room pixels to a radian at the headset's own recommended size.
static func _per_radian() -> Vector2:
	var xr := XRServer.primary_interface
	var full := full_size(xr)
	var p := xr.get_projection_for_view(0, full.x / full.y, 0.05, 100.0)
	return Vector2(full.x * p.x.x, full.y * p.y.y) * 0.5


## An eye's size at 100%. Never from get_render_target_size() where there is another way: that is the picture the engine has,
## and it keeps the larger one when Eye Buffer is lowered (200% to 125% made every layer 1.6x what was asked for).
static func full_size(xr: Object) -> Vector2:
	var size: Vector2 = xr.call("get_recommended_target_size" if xr.has_method("get_recommended_target_size") else "get_render_target_size")
	var by: Variant = xr.get("render_target_size_multiplier")
	return size / float(by) if by != null and float(by) > 0.0 else size


static func _who(o: Offer) -> String:
	if not is_instance_valid(o.mesh):
		return "a freed screen"
	var owner_node := o.mesh.owner if o.mesh.owner != null else o.mesh.get_parent()
	return whose(o.mesh, String(owner_node.name) if owner_node != null else String(o.mesh.name))


## `who`, a part of a machine, as a log names it: thirty cabinets have parts of the same name. Whose, and with which game.
static func whose(part: Node, who: String) -> String:
	var n: Node = part
	while n != null and not n.has_method(&"get_libretro_node"):    # a RetroSystem; named here it loads in a circle
		n = n.get_parent()
	return who if n == null else "%s of %s (%s)" % [who, n.name, String(n.get("rom_path")).get_file()]
