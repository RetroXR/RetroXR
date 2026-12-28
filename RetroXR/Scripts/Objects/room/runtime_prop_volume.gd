class_name RuntimePropVolume
extends Node
## The props' light, BAKED AT RUN TIME, for a room that ships no volume of its own (a mod room).
##
## On a headset PropLighting puts every StandardMaterial3D prop on `pbr_prop_unshaded`, which reads its light from an
## irradiance volume instead of running Godot's light loop -- but only where ShellLighting has a baked volume to
## lend it, and a mod room has none. The Starlight Arcade lights its 242 props with 18 real lights and a reflection
## probe instead, and on a Quest 3 that lit path was the frame: lights and probe off took the eye pass from 53 to
## 27.6 ms (2026-11-13), the number of lights barely mattering.
##
## This builds the volume the props need from the room's OWN lights, as they stand: a grid over the room, each
## texel the sum of every light's diffuse reach (Godot's own omni curve and spot cone, as `bake_shell_gi.gd` uses)
## plus the environment's ambient, and the dominant direction. No occlusion -- the headset casts no shadows either.
## The work runs on the worker pool; the room's lights stay on for whatever is not a prop (cords, plugs, screens).
## A wall switch is followed: the lights' state is fingerprinted twice a second and a change rebuilds the volume.
##
## The state being shown is built ahead of the pool's other jobs, and a loading card that is up when the room arrives
## stays up until the room's light is on its props (HOLD_OWNER). In the ordinary queue one took 7.9 s, against 0.25 s
## another time, and the card came down on six seconds of 9-25 fps (Chicago from the bedroom, Quest 3, 2026-12-23).
##
## A room lit only by directional lights and ambient (passthrough) has the same light at every point, so its volume
## is one value and has no edge: built 2x2x2 and marked `unbounded`, the prop shader never fades it to
## `outside_light`. Fitted to the room's bounds instead it was 1.2 m across (the origin, the one light, padding), and
## a 2 m table spawned in passthrough drew its middle lit and its ends and legs near black (2026-12-18).

const TEXEL := 0.3
const PAD := 0.6
const MAX_TEXELS := 80_000
const POLL_SEC := 0.5
const INTERIOR_LAYER := 1
## A room says how far it reaches: a node under it in this group with `prop_volume_bounds() -> AABB` (world). Without
## one the volume spans only the lights and what was spawned, and a fixture on a wall beyond them (a switch plate, a
## door) is outside it, flat on the prop shader's `outside_light`: the Chicago High-Rise's two lamps span 3 m of a
## 7 m room, and its doors and switches drew dark gray on a headset.
const BOUNDS_GROUP := &"prop_volume_bounds"
## Light states kept once built (a room has a handful: its wall switches' combinations), so a switch thrown back is
## answered at once.
const CACHE_MAX := 32

var room: Node3D
var _prop: PropLighting
var _signature := ""
## A state being shown is being built, and another is wanted after it.
var _busy := false
var _pending := false
## A state is being built ahead: that one never holds up a state to show.
var _busy_ahead := false
var _poll := 0.0
var _bounds := AABB()
var _cache: Dictionary = {}
var _ahead: Array = []
var _asked_states := false


## Whether a room needs one: on a headset, and only where no ShellLighting is there to lend a baked volume.
static func wanted(p_room: Node3D) -> bool:
	return ShellLighting.active() and p_room.find_children("*", "ShellLighting", true, false).is_empty()


## What the loading card is kept up under, and for how long at most once nothing else keeps it up.
const HOLD_OWNER := &"prop_light"
const HOLD_MAX_S := 10.0
var _holding := false
var _held_alone_s := 0.0
var _relit := false


func _ready() -> void:
	_hold_card()
	# The room's set builds its lights in its own _ready, and the restore adds the props over several frames.
	for i in 30:
		if _holding and _held_alone():
			break               # the room is finished, and only its light is waited for
		await get_tree().process_frame
	if not is_instance_valid(room):
		return
	_rebuild()


## Keep a loading card that is already up until the props have their light. It never puts one up. Looked up and not
## named, as in quality_governor.gd: QualityManager loads this script, and naming that autoload here is a load cycle.
func _hold_card() -> void:
	var overlay := get_node_or_null(^"/root/LoadingOverlay")
	if overlay == null or not bool(overlay.call("is_up")):
		return
	_holding = true
	# Next to no weight and nearly done: the bar and the words are the restore's until only this is left.
	overlay.call("begin", HOLD_OWNER, "", 0.01)
	overlay.call("set_phase", HOLD_OWNER, "LIGHTING THE ROOM", 0.99)
	print("[RuntimePropVolume] %s: the loading card stays until its props are lit" % room.name)


func _held_alone() -> bool:
	return (get_node(^"/root/LoadingOverlay").call("owners") as Array).size() <= 1


func _release_card(why: String) -> void:
	if not _holding:
		return
	_holding = false
	print("[RuntimePropVolume] loading card let go: %s" % why)
	var overlay := get_node_or_null(^"/root/LoadingOverlay")
	if overlay != null:
		overlay.call("end", HOLD_OWNER)


## The restore brings lamps of its own, so the light is finished only once nothing else is loading and what is on the
## props was built from the lights as they now stand. Built again for that once at most: a lamp that flickers never
## stands still.
func _watch_card(delta: float) -> void:
	if not _held_alone():
		return
	_held_alone_s += delta
	if _held_alone_s > HOLD_MAX_S:
		push_warning("[RuntimePropVolume] the room's light was not ready in %d s" % int(HOLD_MAX_S))
		_release_card("waited too long")
	elif _prop != null and not _busy:
		if _relit or _fingerprint() == _signature:
			_release_card("props lit, %d ms after the rest" % int(_held_alone_s * 1000.0))
		else:
			_relit = true
			_rebuild()


func _process(delta: float) -> void:
	if _holding:
		_watch_card(delta)
	_poll += delta
	if _poll < POLL_SEC or room == null:
		return
	_poll = 0.0
	if _fingerprint() != _signature:
		_rebuild()


## Every Light3D in the room, kept up to date from the tree's own signals: searching the room for them twice a
## second was 3.4% of a Quest 3's main thread (2026-11-13).
var _all_lights: Array[Light3D] = []
var _lights_dirty := true


func _enter_tree() -> void:
	get_tree().node_added.connect(_on_tree_changed)
	get_tree().node_removed.connect(_on_tree_changed)


func _exit_tree() -> void:
	_release_card("the room is gone")
	get_tree().node_added.disconnect(_on_tree_changed)
	get_tree().node_removed.disconnect(_on_tree_changed)


func _on_tree_changed(node: Node) -> void:
	if node is Light3D:
		_lights_dirty = true


func _lights() -> Array[Light3D]:
	if _lights_dirty:
		_lights_dirty = false
		_all_lights.clear()
		for n in room.find_children("*", "Light3D", true, false):
			if not _of_a_screen(n):
				_all_lights.append(n as Light3D)
	var out: Array[Light3D] = []
	for l in _all_lights:
		if is_instance_valid(l) and l.is_visible_in_tree() and l.light_energy > 0.0 and not l.light_negative \
				and (l.light_cull_mask & INTERIOR_LAYER) != 0:
			out.append(l)
	return out


## A screen's glow (ScreenCastLight, and the two side lights under it) is no part of a room's light: it changes with
## the picture, twice a second here, and has a place. One lit set in passthrough gave the volume an edge 1.2 m across,
## with everything outside it on the prop shader's `outside_light` (2026-12-21).
static func _of_a_screen(light: Node) -> bool:
	return light is ScreenCastLight or light.get_parent() is ScreenCastLight


func _fingerprint() -> String:
	var parts := PackedStringArray()
	var lights := _lights()
	for l in lights:
		parts.append("%d:%.3f:%s" % [l.get_instance_id(), l.light_energy, l.light_color.to_html()])
	if RuntimePropVolume._comes_through(lights, _doorway()):
		parts.append("doorway")
	return ",".join(parts)


## The room's lights changed just now. A room that swaps its own baked light on a wall switch says so, and its props
## change with its walls; left to the poll they followed up to half a second later, and a build after that.
func refresh() -> void:
	if not is_instance_valid(room) or not is_inside_tree():
		return
	_poll = 0.0
	if _fingerprint() != _signature:
		_rebuild()


## What a built volume is kept under: the lights that made it and the ambient.
static func _key(lights: Array[Light3D], ambient: Vector3, zones: Array = [], doorway := false) -> String:
	var parts := PackedStringArray()
	for l in lights:
		parts.append("%d:%.3f:%s" % [l.get_instance_id(), l.light_energy, l.light_color.to_html()])
	parts.append("%d/%d/%d" % [roundi(ambient.x * 500.0), roundi(ambient.y * 500.0), roundi(ambient.z * 500.0)])
	for z: Dictionary in zones:
		var a: Vector3 = z["ambient"]
		parts.append("zone %d/%d/%d%s" % [roundi(a.x * 500.0), roundi(a.y * 500.0), roundi(a.z * 500.0),
			" night" if z.has("night") else ""])
	if RuntimePropVolume._comes_through(lights, doorway):
		parts.append("doorway")
	return ",".join(parts)


func _rebuild() -> void:
	if _busy:
		_pending = true
		return
	_signature = _fingerprint()
	var lights := _lights()
	if _bounds.size == Vector3.ZERO:
		_bounds = _room_bounds(lights)
	var ambient := _ambient()
	var zones := _zones()
	var doorway := _doorway()
	var key := RuntimePropVolume._key(lights, ambient, zones, doorway)
	if _cache.has(key):
		_use(_cache[key])       # a state seen before (or built ahead): at once
		return
	_build(key, RuntimePropVolume._snapshot(lights, doorway), ambient, true, zones)


## Where in the room the ambient is another (a node of BOUNDS_GROUP answers `prop_volume_zones()`: for each, a world
## `box` and its `ambient`, linear): the other rooms of a home, each with its own switch. A dark one may add `night`,
## what is left of the light outside deeper into the room: {`ambient`: the part of its ambient that comes in through the
## glass, `glass`: a world Plane facing into the room, `reach`: metres, `floor`: the share left far from it}. The
## directional lights in that box fade the same way.
func _zones() -> Array:
	var out: Array = []
	for n: Node in get_tree().get_nodes_in_group(BOUNDS_GROUP):
		if room.is_ancestor_of(n) and n.has_method("prop_volume_zones"):
			out.append_array(n.call("prop_volume_zones"))
	return out


## Whether the door between the rooms stands open (a node of BOUNDS_GROUP answers `prop_volume_doorway()`): lamps reach
## through it then.
func _doorway() -> bool:
	for n: Node in get_tree().get_nodes_in_group(BOUNDS_GROUP):
		if room.is_ancestor_of(n) and n.has_method("prop_volume_doorway"):
			return bool(n.call("prop_volume_doorway"))
	return false


## A light state is another one with the door open only if a lamp that is on has a doorway to shine through.
static func _comes_through(lights: Array[Light3D], doorway: bool) -> bool:
	return doorway and lights.any(func(l: Light3D) -> bool: return l.has_meta("prop_doorway"))


## A lamp with a `prop_box` meta (a world AABB) lights nothing outside it: the wall between two rooms, which this
## arithmetic does not otherwise see. With `doorway` (the door stands open) it also lights what it sees through its
## `prop_doorway`, a world AABB filling the opening in that wall.
static func _snapshot(lights: Array[Light3D], doorway := false) -> Array:
	var snap: Array = []
	for l in lights:
		var col := l.light_color.srgb_to_linear()
		var row := {"col": Vector3(col.r, col.g, col.b) * l.light_energy}
		if l.has_meta("prop_box"):
			row["box"] = l.get_meta("prop_box")
			if doorway and l.has_meta("prop_doorway"):
				row["doorway"] = l.get_meta("prop_doorway")
		if l is DirectionalLight3D:
			row["kind"] = 2
			row["dir"] = l.global_transform.basis.z.normalized()
		else:
			row["pos"] = l.global_position
			var spot := l as SpotLight3D
			if spot != null:
				row["kind"] = 1
				row["range"] = spot.spot_range
				row["decay"] = spot.spot_attenuation
				row["axis"] = -spot.global_transform.basis.z.normalized()
				row["cone"] = cos(deg_to_rad(spot.spot_angle))
				row["cone_att"] = spot.spot_angle_attenuation
			else:
				var omni := l as OmniLight3D
				row["kind"] = 0
				row["range"] = omni.omni_range
				row["decay"] = omni.omni_attenuation
		snap.append(row)
	return snap


## Build one light state on a worker. `show` puts it on the props when it is done; without, it is only kept (a state
## built ahead).
func _build(key: String, snap: Array, ambient: Vector3, show: bool, zones: Array = []) -> void:
	var uniform := RuntimePropVolume.is_uniform(snap) and zones.all(func(z: Dictionary) -> bool:
		return not z.has("night") and (z["ambient"] as Vector3).is_equal_approx(ambient))
	var dims := Vector3i(2, 2, 2) if uniform else Vector3i((_bounds.size / TEXEL).ceil())
	dims = dims.max(Vector3i(2, 2, 2))
	if dims.x * dims.y * dims.z > MAX_TEXELS:
		var f := pow(float(MAX_TEXELS) / float(dims.x * dims.y * dims.z), 1.0 / 3.0)
		dims = Vector3i((Vector3(dims) * f).floor()).max(Vector3i(2, 2, 2))
	var bounds := _bounds
	if show:
		_busy = true
	else:
		_busy_ahead = true
	var t0 := Time.get_ticks_msec()
	BackgroundTask.start(func() -> void:
		var out := RuntimePropVolume.compute(snap, bounds, dims, ambient, zones)
		_apply.call_deferred(out, bounds, dims, snap.size(), t0, key, show, uniform, not zones.is_empty()),
		show, "RuntimePropVolume" if show else "RuntimePropVolume (ahead)")


## Whether these lights give every point the same light: none but directional ones (a directional light has no
## position and no falloff, and the ambient is a constant). Such a volume is built unbounded.
static func is_uniform(snap: Array) -> bool:
	for row: Dictionary in snap:
		if int(row["kind"]) != 2:
			return false
	return true


func _room_bounds(lights: Array[Light3D]) -> AABB:
	var box := AABB(room.global_position, Vector3.ZERO)
	for l in lights:
		box = box.expand(l.global_position)
	for n in room.get_children():
		if n is Node3D and n.is_in_group("spawned"):
			box = box.expand((n as Node3D).global_position)
	for n: Node in get_tree().get_nodes_in_group(BOUNDS_GROUP):
		if room.is_ancestor_of(n) and n.has_method("prop_volume_bounds"):
			box = box.merge(n.call("prop_volume_bounds") as AABB)
	box.position.y = minf(box.position.y, room.global_position.y)
	return box.grow(PAD)


func _ambient() -> Vector3:
	var found := room.find_children("*", "WorldEnvironment", true, false)
	if found.is_empty() or (found[0] as WorldEnvironment).environment == null:
		return Vector3(0.05, 0.05, 0.05)
	var env: Environment = (found[0] as WorldEnvironment).environment
	var amb := env.ambient_light_color.srgb_to_linear() * env.ambient_light_energy
	return Vector3(amb.r, amb.g, amb.b)


## How much of the light outside is left at `p` in a dark room (a zone's `night`): all of it at the glass, `floor` deep in.
static func night_share(night: Dictionary, p: Vector3) -> float:
	var depth := maxf((night["glass"] as Plane).distance_to(p), 0.0)
	return lerpf(float(night["floor"]), 1.0, exp(-depth / float(night["reach"])))


## Pure arithmetic, run on a worker: [irr bytes RGBAH, dir bytes RGBA8], z-major slices of y rows of x.
static func compute(snap: Array, bounds: AABB, dims: Vector3i, ambient: Vector3, zones: Array = []) -> Array:
	var step := bounds.size / Vector3(dims)
	var irr := PackedByteArray()
	irr.resize(dims.x * dims.y * dims.z * 8)
	var dir := PackedByteArray()
	dir.resize(dims.x * dims.y * dims.z * 4)
	var i := 0
	for z in dims.z:
		for y in dims.y:
			for x in dims.x:
				var p := bounds.position + (Vector3(x, y, z) + Vector3(0.5, 0.5, 0.5)) * step
				var sum := ambient
				var outside := 1.0
				for z_row: Dictionary in zones:
					if (z_row["box"] as AABB).has_point(p):
						sum = z_row["ambient"]
						outside = 1.0
						if z_row.has("night"):
							var night: Dictionary = z_row["night"]
							outside = night_share(night, p)
							sum -= (night["ambient"] as Vector3) * (1.0 - outside)
				var axis := Vector3.ZERO
				for row: Dictionary in snap:
					if row.has("box") and not (row["box"] as AABB).has_point(p):
						if not row.has("doorway") or (row["doorway"] as AABB).intersects_segment(row["pos"], p) == null:
							continue
					var kind: int = row["kind"]
					var to_light: Vector3
					var atten := 1.0
					if kind == 2:
						to_light = row["dir"]
						atten = outside
					else:
						var d: Vector3 = (row["pos"] as Vector3) - p
						var dist := d.length()
						var range_m: float = row["range"]
						if dist >= range_m:
							continue
						to_light = d / maxf(dist, 0.0001)
						var nd := dist / range_m
						nd = nd * nd
						nd = nd * nd
						nd = maxf(1.0 - nd, 0.0)
						atten = nd * nd * pow(maxf(dist, 0.0001), -maxf(float(row["decay"]), 0.0001))
						if kind == 1:
							var cone: float = row["cone"]
							var scos := maxf((-to_light).dot(row["axis"]), cone)
							var rim := (1.0 - scos) / maxf(1.0 - cone, 0.0001)
							atten *= 1.0 - pow(rim, maxf(float(row["cone_att"]), 0.0001))
					if atten <= 0.0:
						continue
					var e: Vector3 = (row["col"] as Vector3) * atten
					sum += e
					axis += to_light * (e.x * 0.2126 + e.y * 0.7152 + e.z * 0.0722)
				var lum := sum.x * 0.2126 + sum.y * 0.7152 + sum.z * 0.0722
				var frac := clampf(axis.length() / maxf(lum, 0.0001), 0.0, 1.0)
				var n := axis.normalized() if axis.length() > 0.0001 else Vector3.UP
				irr.encode_half(i * 8, sum.x)
				irr.encode_half(i * 8 + 2, sum.y)
				irr.encode_half(i * 8 + 4, sum.z)
				irr.encode_half(i * 8 + 6, 1.0)
				dir[i * 4] = int(clampf(n.x * 0.5 + 0.5, 0.0, 1.0) * 255.0)
				dir[i * 4 + 1] = int(clampf(n.y * 0.5 + 0.5, 0.0, 1.0) * 255.0)
				dir[i * 4 + 2] = int(clampf(n.z * 0.5 + 0.5, 0.0, 1.0) * 255.0)
				dir[i * 4 + 3] = int(frac * 255.0)
				i += 1
	return [irr, dir]


## How far in front of itself a surface reads a volume of two rooms (`gi_ahead`): one of its texels, the least that keeps
## both texels it blends on its own side of the wall.
static func reads_ahead(size: Vector3, dims: Vector3i) -> float:
	var texel := size / Vector3(dims)
	return texel[texel.max_axis_index()]


func _apply(out: Array, bounds: AABB, dims: Vector3i, lights: int, t0: int, key: String, show: bool,
		unbounded := false, two_rooms := false) -> void:
	if show:
		_busy = false
	else:
		_busy_ahead = false
	if not is_instance_valid(room) or not is_inside_tree():
		return
	var volume := {
		"irr": _texture(out[0], Image.FORMAT_RGBAH, dims),
		"dir": _texture(out[1], Image.FORMAT_RGBA8, dims),
		"min": bounds.position, "size": bounds.size, "tint": Vector3.ONE,
		"unbounded": unbounded,
		"ahead": RuntimePropVolume.reads_ahead(bounds.size, dims) if two_rooms else 0.0,
	}
	if _cache.size() >= CACHE_MAX:
		_cache.clear()
	_cache[key] = volume
	print("[RuntimePropVolume] %s: %d light(s) into %dx%dx%d texels over %s in %d ms%s" % [
		room.name, lights, dims.x, dims.y, dims.z,
		"everywhere (directional only, no edge)" if unbounded else str(bounds.size.snapped(Vector3.ONE * 0.1)) + " m",
		Time.get_ticks_msec() - t0, "" if show else " (built ahead)"])
	if show:
		_use(volume)
	if _pending and not _busy:
		_pending = false
		_rebuild()
	if not _busy and not _busy_ahead:
		_build_ahead()


func _use(volume: Dictionary) -> void:
	if _prop == null:
		_prop = PropLighting.new()
		_prop.name = "RuntimePropLighting"
		add_child(_prop)
		var shader: Shader = load(PropLighting.PROP_SHADER)
		_prop.call("_start", room, shader, volume)
	else:
		_prop.call("_on_volume_changed", volume)


## The room's other light states, one at a time while nothing else is being built, so the first throw of a wall
## switch is answered from the cache as every later one is. A room names them (`prop_volume_states()` on a node of
## BOUNDS_GROUP: for each, its own lights that are on and off in it, and the ambient); any other light in the room
## (one the player brought) counts as it stands.
func _build_ahead() -> void:
	if not _asked_states:
		_asked_states = true
		for n: Node in get_tree().get_nodes_in_group(BOUNDS_GROUP):
			if room.is_ancestor_of(n) and n.has_method("prop_volume_states"):
				for s: Dictionary in n.call("prop_volume_states"):
					_ahead.append(s)
	while not _ahead.is_empty():
		var s: Dictionary = _ahead.pop_back()
		var on: Array = s["on"]
		var off: Array = s["off"]
		_lights()               # refreshes _all_lights
		var lights: Array[Light3D] = []
		for l in _all_lights:
			if not is_instance_valid(l) or l.light_energy <= 0.0 or l.light_negative or (l.light_cull_mask & INTERIOR_LAYER) == 0:
				continue
			if on.has(l) or (not off.has(l) and l.is_visible_in_tree()):
				lights.append(l)
		var ambient: Vector3 = s["ambient"]
		var zones: Array = s.get("zones", [])
		var doorway := bool(s.get("doorway", false))
		var key := RuntimePropVolume._key(lights, ambient, zones, doorway)
		if not _cache.has(key):
			_build(key, RuntimePropVolume._snapshot(lights, doorway), ambient, false, zones)
			return


static func _texture(bytes: PackedByteArray, format: Image.Format, dims: Vector3i) -> ImageTexture3D:
	var px := 8 if format == Image.FORMAT_RGBAH else 4
	var slices: Array[Image] = []
	var slice_bytes := dims.x * dims.y * px
	for z in dims.z:
		slices.append(Image.create_from_data(dims.x, dims.y, false, format, bytes.slice(z * slice_bytes, (z + 1) * slice_bytes)))
	var tex := ImageTexture3D.new()
	tex.create(format, dims.x, dims.y, dims.z, false, slices)
	return tex
