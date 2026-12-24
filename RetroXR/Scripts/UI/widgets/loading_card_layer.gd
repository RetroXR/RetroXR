## LoadingCardLayer — the loading card on a headset layer of its own, drawn by a thread of its own.
##
## A room's restore holds the main thread or the render thread for up to seconds at a time, and nothing the game draws
## moves while either is held: not the card, and not its place in front of a head that turns. A layer with an Android
## surface needs neither. The headset puts it into every picture it shows, at the place it was last given, and
## what is ON it is whatever this thread last drew. Measured on a Quest 3 (2026-12-24): through 3 s of a stuck main
## thread, 3 s of a stuck render thread and ten stalls of 0.4 s, a new picture every 20-34 ms.
##
## LoadingPanel hands over what the card says (`hold`) as often as it can; the dots, the bar's sheen and the robot are
## this thread's from the clock. The card in the room stands in until the first picture is up, and for good wherever a
## layer cannot be had, which is everywhere but Android with OpenXR. There is one of these for every loading panel, so
## the layer lasts through a room change, from the overlay's panel to the rig's and back.
##
## A layer has no depth: it covers the menu. So a load that FAILED goes back to the card in the room, which the player
## picks another room in front of.
class_name LoadingCardLayer
extends Node

## `vrsprobe.cfg` "no_loading_card_layer": true is the control arm.
static var enabled := true
## A suite's stand-in for Headset, below.
static var stand_in: Object = null
static var _shared: LoadingCardLayer = null

## Over the eye picture and every ScreenLayer.
const SORT_ORDER := 10
const FRAME_MS := 28
## The surface is there once the layer has been through a few frames.
const SETTLE_FRAMES := 5
const SURFACE_TRIES := 300
## Kept this long after the card has gone, for the next one.
const LINGER_S := 2.0
## A drawing thread that has been silent this long has lost its surface: the card in the room is shown again.
const SILENT_MS := 3000
## At most this long is waited for a picture being drawn as the layer is freed. A layer nobody shows may take no more
## pictures, and then the thread is let out by freeing it.
const STOP_WAIT_MS := 500

var _headset: Object = null
var _layer: Node3D = null
var _why_not := ""
var _holder := 0
var _idle_s := 0.0
var _frames := 0
var _asked_ms := 0
var _stopping_s := 0.0
var _stuck := false
var _thread: Thread = null

var _lock := Mutex.new()
# Under _lock from here.
var _state := {}
var _held := false
var _stop := false
var _broken := ""
var _posts := 0
var _first_post := 0
var _last_post := 0
var _longest := 0


## The one layer, or null where there can be none.
static func shared() -> LoadingCardLayer:
	if not enabled:
		return null
	if not is_instance_valid(_shared):
		if stand_in == null and not Headset.can_run():
			return null
		_shared = LoadingCardLayer.new()
		_shared.name = "LoadingCardLayer"
		_shared.process_mode = Node.PROCESS_MODE_ALWAYS
		_shared._headset = stand_in if stand_in != null else Headset.new()
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_shared)
	return _shared


## What it needs of the headset.
class Headset:
	static func can_run() -> bool:
		if not OS.has_feature("android") or not ClassDB.class_exists(&"OpenXRCompositionLayerQuad") \
				or not Engine.has_singleton("JavaClassWrapper"):
			return false
		var xr := XRServer.find_interface("OpenXR")
		return xr != null and xr.is_initialized()

	func make_layer() -> Node3D:
		var layer := ClassDB.instantiate(&"OpenXRCompositionLayerQuad") as Node3D
		layer.set("use_android_surface", true)
		layer.set("android_surface_size", LoadingCardCanvas.surface_size())
		layer.set("quad_size", LoadingCardArt.size_m())
		layer.set("alpha_blend", true)
		layer.set("sort_order", SORT_ORDER)
		return layer

	## Null while there is none yet.
	func surface_of(layer: Node3D) -> Object:
		return layer.call("get_android_surface") if layer.call("is_natively_supported") else null

	func make_canvas() -> Object:
		return LoadingCardCanvas.new()


## Says when the layer is about to be freed, whoever frees it (a room, a rig, the quit): its surface goes with it, and
## must not be drawn on then. A child is told before its parent is taken apart.
class Guard extends Node:
	var gone := Callable()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE and gone.is_valid():
			gone.call()


## Show `state` for `panel`, standing at `at` in `origin`. True while the layer is showing the card, so the panel need
## not. `state` is not to be changed afterwards.
func hold(panel: Node, origin: Node3D, at: Transform3D, state: Dictionary) -> bool:
	if not _why_not.is_empty():
		return false
	var new_holder := _holder != panel.get_instance_id()
	_holder = panel.get_instance_id()
	_idle_s = 0.0
	if _stopping():
		return false        # the last one's thread is finishing; the next frame makes another
	if not is_instance_valid(_layer):
		_make(origin)
	var parent := _layer.get_parent()
	if parent != origin:
		if parent != null:
			parent.remove_child(_layer)
		origin.add_child(_layer)
	_layer.transform = at * Transform3D(Basis.IDENTITY, LoadingCardArt.middle_m())
	_layer.visible = true
	var now := Time.get_ticks_msec()
	_lock.lock()
	_state = state
	if not _held:
		_held = true
		_last_post = now
	var broken := _broken
	var up := _posts > 0 and now - _last_post < SILENT_MS
	_lock.unlock()
	if not broken.is_empty():
		_give_up(broken)
		return false
	if new_holder:
		print("[LoadingCard] layer held by %s, %s" % [panel.get_path() if panel.is_inside_tree() else panel.name,
			"its picture is up" if up else "no picture yet"])
	return up


## `panel` has no more to show. The card is gone from the next frame on, unless another panel takes the layer within
## this one: a room change goes from one to the next and must not blink.
static func let_go(panel: Node) -> void:
	if is_instance_valid(_shared) and _shared._holder == panel.get_instance_id():
		_shared._holder = 0
		_shared._hide_if_free.call_deferred()


func _hide_if_free() -> void:
	if _holder == 0:
		_hide()


func _hide() -> void:
	_holder = 0
	_lock.lock()
	_held = false
	_lock.unlock()
	if is_instance_valid(_layer):
		_layer.visible = false


func _make(origin: Node3D) -> void:
	_layer = _headset.call("make_layer")
	_layer.name = "LoadingCard"
	var guard := Guard.new()
	guard.gone = _on_layer_freed
	_layer.add_child(guard)
	origin.add_child(_layer)
	_frames = 0
	_asked_ms = Time.get_ticks_msec()
	_lock.lock()
	_posts = 0
	_longest = 0
	_held = false
	_lock.unlock()


func _process(delta: float) -> void:
	if _stopping():
		_stopping_s += delta
		if not _thread.is_alive():
			_finish_thread()
			_take_down()
		elif _stopping_s * 1000.0 > STOP_WAIT_MS and not _stuck:
			push_warning("[LoadingCard] the thread waits on the surface; freeing the layer lets it out")
			_stuck = true
			_take_down()
		return
	if _holder != 0 and not is_instance_id_valid(_holder):
		_hide()
	if not is_instance_valid(_layer):
		return
	if _holder == 0:
		_idle_s += delta
		if _idle_s > LINGER_S:
			_retire()
	elif _thread == null:
		_frames += 1
		if _frames > SETTLE_FRAMES:
			_begin_drawing()


func _begin_drawing() -> void:
	var surface: Object = _headset.call("surface_of", _layer)
	if surface == null:
		if _frames > SURFACE_TRIES:
			_give_up("the headset gives it no surface")
		return
	_thread = Thread.new()
	_stopping_s = 0.0
	_stuck = false
	var err := _thread.start(_draw.bind(surface, _headset.call("make_canvas"), _state["font"], _asked_ms))
	if err != OK:
		_thread = null
		_give_up("no thread to draw it (%s)" % error_string(err))


## It cannot be had here. The cards stay in the room from now on.
func _give_up(why: String) -> void:
	_why_not = why
	push_warning("[LoadingCard] no layer, the card is drawn in the room: %s" % why)
	_hide()
	_retire()


func _stopping() -> bool:
	_lock.lock()
	var stop := _stop
	_lock.unlock()
	return stop


func _retire() -> void:
	if _thread == null:
		_take_down()
		return
	_lock.lock()
	_stop = true
	_lock.unlock()


func _take_down() -> void:
	if is_instance_valid(_layer):
		_layer.queue_free()
	_layer = null


func _finish_thread() -> void:
	_thread.wait_to_finish()
	_thread = null
	_lock.lock()
	_stop = false
	_state = {}
	var posts := _posts
	var seconds := (_last_post - _first_post) / 1000.0
	var longest := _longest
	_posts = 0
	_lock.unlock()
	if posts > 0:
		print("[LoadingCard] layer down: %d pictures in %.1f s, the longest wait for one %d ms" % [posts, seconds, longest])


func _on_layer_freed() -> void:
	if _thread == null or _stuck:
		return
	_lock.lock()
	_stop = true
	_lock.unlock()
	var until := Time.get_ticks_msec() + STOP_WAIT_MS
	while _thread.is_alive() and Time.get_ticks_msec() < until:
		OS.delay_msec(1)
	if _thread.is_alive():
		push_warning("[LoadingCard] the layer was freed while its thread was still drawing")
		return
	_finish_thread()


func _exit_tree() -> void:
	_on_layer_freed()


## The drawing thread. Nothing here waits for the main or the render thread but the pictures' pixels, once.
func _draw(surface: Object, canvas: Object, font: FontFile, asked_ms: int) -> void:
	var why: String = canvas.call("start", surface, font)
	if not why.is_empty():
		_break(why)
		return
	var refused_since := 0
	while true:
		_lock.lock()
		var stop := _stop
		var held := _held
		var state := _state
		_lock.unlock()
		if stop:
			return
		if not held or state.is_empty():
			OS.delay_msec(8)
			continue
		var now := Time.get_ticks_msec()
		canvas.set("behind", (state["tones"] as Dictionary)["curtain"])
		if not canvas.call("begin"):
			refused_since = refused_since if refused_since > 0 else now
			if now - refused_since > SILENT_MS:
				_break("its surface takes no more pictures")
				return
			OS.delay_msec(50)
			continue
		refused_since = 0
		LoadingCardArt.paint(canvas, state, now)
		canvas.call("end")
		var posted := Time.get_ticks_msec()
		_lock.lock()
		if _posts == 0:
			_first_post = posted
			print("[LoadingCard] on a layer of its own: %s px%s, first picture %d ms after it was asked for" % [
				LoadingCardCanvas.surface_size(), " (no alpha)" if canvas.get("opaque") else "", posted - asked_ms])
		elif held:
			_longest = maxi(_longest, posted - _last_post)
		_posts += 1
		_last_post = posted
		_lock.unlock()
		OS.delay_msec(maxi(4, FRAME_MS - (posted - now)))


func _break(why: String) -> void:
	_lock.lock()
	_broken = why
	_lock.unlock()
