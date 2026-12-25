## PickableHighlight — add as a child of any XRToolsPickable.
## Draws an outline round every mesh under the parent, each from an overlay node made the
## first time that mesh's outline shows, and manages four visual states:
##   - Ray hovering  → white   (highlight_updated signal on parent pickable)
##   - Ray held      → yellow  (XRTools ray-grab, plus desktop_hand pickup)
##   - Hand held     → blue    (picked_up / dropped signals on parent pickable, XR hand-grab path)
##   - In trash      → red     (set_trash_mode(true) called by StorageBox — highest priority)
##
## Why the two separate paths: godot-xr-tools ray-grab bypasses the pickable's
## picked_up/grabbed signals entirely and only emits has_picked_up on the pickup
## function node. Hand-grab emits picked_up/dropped on the pickable as normal.
##
## Uses a stencil-masked inverted-hull outline (Godot 4.4+ stencil, two passes
## chained via next_pass on a single overlay mesh per source):
##   1. outline_mask.gdshader (priority 1) invisibly stamps the object's screen
##      footprint into the stencil buffer, ignoring depth.
##   2. outline.gdshader (priority 2) draws the normal-inflated hull with depth
##      testing disabled where the stencil is NOT set — the rim outside the
##      footprint. The outline therefore shows through occluders (x-ray) and is
##      never clipped by geometry resting near the object.
## Multiple overlays on complex objects (e.g. NES with 25 sub-meshes) compose
## correctly: all masks stamp the union footprint before any outline draws.
##
## Overlays use a smoothed-normal copy of each source mesh (cached per mesh) so
## hard edges don't tear the inflated hull open at corners. The copy is traced
## after the overlay first shows, using the source geometry in the meantime.
class_name PickableHighlight
extends Node3D

const OUTLINE_SHADER := preload("res://Shaders/outline.gdshader")
const OUTLINE_MASK_SHADER := preload("res://Shaders/outline_mask.gdshader")
## Stand-in for the pair above while foveation is on — see QualityManager.stencil_safe().
## The mask/primer's render_priority (the outline is one above). Nothing that must
## survive under a highlight may sort at or above it: the stencil mask and the depth
## primer both throw away a pass drawn after them (CartridgeColor's clear filter).
## 3, not 1: WidgetOutline's primer sits two below, and it must stay above the
## default 0, where a button cap's blended lettering draws (SNES POWER/RESET).
const MASK_RENDER_PRIORITY := 3
const OUTLINE_HULL_SHADER := preload("res://Shaders/outline_hull.gdshader")
## Depth pass ahead of the hull, so a transparent source still hides its middle.
const OUTLINE_HULL_PRIMER_SHADER := preload("res://Shaders/outline_hull_primer.gdshader")
## The same four with a bend run on the vertex first (outline_flop.gdshaderinc),
## GENERATED from the ones above by Tools/gen/gen_bent_outline_shaders.py. Only for a
## parent that asks (bends_with_parent): everything else keeps exactly the
## shaders it had, which matters — see their headers for what changing their
## shape has done to a Quest.
const OUTLINE_BENT_SHADER := preload("res://Shaders/outline_bent.gdshader")
const OUTLINE_MASK_BENT_SHADER := preload("res://Shaders/outline_mask_bent.gdshader")
const OUTLINE_HULL_BENT_SHADER := preload("res://Shaders/outline_hull_bent.gdshader")
const OUTLINE_HULL_PRIMER_BENT_SHADER := preload("res://Shaders/outline_hull_primer_bent.gdshader")

## Color shown while the pointer ray is hovering over the object.
@export var hover_color: Color = Color(1.0, 1.0, 1.0, 1.0)
## Color shown while the object is held by the ray (ranged grab).
@export var ray_color:   Color = Color(1.0, 0.85, 0.0, 1.0)
## Color shown while the object is held by a physical hand grab.
@export var held_color:  Color = Color(0.25, 0.6, 1.0, 1.0)
## Color shown while the object is inside a StorageBox detection area (overrides held colour).
@export var trash_color: Color = Color(1.0, 0.15, 0.15, 1.0)
## Color shown while a held TV remote is pointing at the object.
@export var remote_color: Color = Color(0.5, 0.0, 0.13, 1.0)
## Color shown while the held object is snapping onto a socket (about to slot in).
@export var snap_preview_color: Color = Color(1.0, 0.5, 0.0, 1.0)
## Color shown while the SCENE menu's Locate is pointing the player at the object.
## Not the trash red: that one means "this is about to be deleted".
@export var locate_color: Color = Color(0.2, 0.9, 1.0, 1.0)

## The parent deforms its meshes in the VERTEX stage (a book hanging from its
## binding), so a flat copy of them is not where the object is: the outline
## floated in the air as an empty rectangle while the book drooped away under it.
## With this on, the overlays run the same bend, fed per source mesh through
## set_source_param().
@export var bends_with_parent: bool = false
## Probes only: draw the depth-carved hull a foveated Quest session gets, on a
## desktop where the stencil pair would otherwise be chosen.
@export var force_hull: bool = false

@export_range(0.0, 8.0, 0.1)  var outline_width: float = 1.0
@export_range(0.0, 8.0, 0.1)  var glow_strength: float = 2.0
@export_range(0.0, 10.0, 0.1) var fade_start: float = 0.0
@export_range(0.1, 50.0, 0.1) var fade_end: float = 10.0

var _suppressed := false
var _overlays: Array[MeshInstance3D] = []         # null until that source's outline first shows
var _overlay_sources: Array[MeshInstance3D] = []  # parallel to _overlays
var _outline_material: ShaderMaterial = null      # shared — all overlays use the same instance
var _mask_material: ShaderMaterial = null         # stencil footprint pass, next_pass = outline
## Per-instance shader parameters by source mesh: {instance id: {name: value}}.
## Kept, not just forwarded, because overlays are rebuilt from scratch whenever
## the parent's meshes change and a rebuilt overlay starts with none.
var _source_params: Dictionary = {}

# Smoothed-normal outline meshes, keyed by source mesh RID. Static so identical
# meshes across many pickables (e.g. spawned cartridges) share one copy.
static var _outline_mesh_cache: Dictionary = {}
# One build across all visible pickables and widgets bounds the work per frame.
static var _building: Mesh
static var _build_stale := false

var _is_highlighted:   bool = false
var _is_ray_held:      bool = false
var _is_hand_held:     bool = false
var _is_in_trash:      bool = false
var _is_remote_target: bool = false
var _is_snap_preview:  bool = false
var _is_located:       bool = false
var _ray_grabber:      Node = null


## The shaders an outline made now is drawn with, the bent ones too: what OutlineShaders compiles ahead.
static func shaders_drawn() -> Array[Shader]:
	if QualityManager.stencil_safe():
		return [OUTLINE_MASK_SHADER, OUTLINE_SHADER, OUTLINE_MASK_BENT_SHADER, OUTLINE_BENT_SHADER]
	return [OUTLINE_HULL_PRIMER_SHADER, OUTLINE_HULL_SHADER, OUTLINE_HULL_PRIMER_BENT_SHADER, OUTLINE_HULL_BENT_SHADER]


func _ready() -> void:
	set_process(false)
	OutlineShaders.prepare()

	_outline_material = ShaderMaterial.new()
	_outline_material.render_priority = MASK_RENDER_PRIORITY + 1

	if QualityManager.stencil_safe() and not force_hull:
		_outline_material.shader = OUTLINE_BENT_SHADER if bends_with_parent else OUTLINE_SHADER
		_mask_material = ShaderMaterial.new()
		_mask_material.shader = OUTLINE_MASK_BENT_SHADER if bends_with_parent else OUTLINE_MASK_SHADER
		_mask_material.render_priority = MASK_RENDER_PRIORITY
		_mask_material.next_pass = _outline_material
	else:
		# Foveation is on, so the stencil pair would take the GPU down with it.
		# The hull carves its middle out with the DEPTH buffer rather than the
		# stencil, which needs the object's own material to have written depth
		# there. A transparent source (a disc's clear polycarbonate) never does,
		# and the hull then fills the whole object, so a depth primer goes in
		# front of it — chained, because pass order within one instance is the
		# only ordering this can rely on.
		_outline_material.shader = OUTLINE_HULL_BENT_SHADER if bends_with_parent else OUTLINE_HULL_SHADER
		_mask_material = ShaderMaterial.new()
		_mask_material.shader = OUTLINE_HULL_PRIMER_BENT_SHADER if bends_with_parent else OUTLINE_HULL_PRIMER_SHADER
		_mask_material.render_priority = MASK_RENDER_PRIORITY
		_mask_material.next_pass = _outline_material
	_sync_material_params()

	var parent := get_parent()
	if parent and parent.has_signal("highlight_updated"):
		parent.highlight_updated.connect(_on_highlight_updated)
	else:
		push_warning("[PickableHighlight] parent has no highlight_updated signal")
		return

	if parent.has_signal("grabbed"):
		parent.grabbed.connect(_on_grabbed)
	if parent.has_signal("dropped"):
		parent.dropped.connect(_on_hand_dropped)

	AppPrefs.held_outline_changed.connect(_on_held_outline_changed)
	_connect_pickup_nodes.call_deferred()
	rebuild_overlays.call_deferred()


func _on_held_outline_changed(_on: bool) -> void:
	if _is_hand_held:
		_update_state()


## On the root of a thing built to be LOOKED AT (a spawn-menu tile's picture or its 3D copy,
## MenuThumbBaker): nothing points at it or picks it up, so it gets no outline overlays. A real
## build of one console made 410 of them, 70 ms of the frame it was built in, for a thing that
## is frozen, stripped of its layers and never highlighted (performance.md, 2026-12-05).
const META_PICTURE := &"_menu_picture"


## Is this highlight's object (or what it is part of) a picture's subject?
func _for_picture() -> bool:
	var node: Node = get_parent()
	for i in 8:
		if node == null:
			return false
		if node.has_meta(META_PICTURE):
			return true
		node = node.get_parent()
	return false


## Rebuild overlays from scratch — call this after the parent's meshes change.
func rebuild_overlays() -> void:
	for overlay in _overlays:
		if is_instance_valid(overlay):
			overlay.queue_free()
	_overlays.clear()
	_overlay_sources.clear()
	if _for_picture():
		return

	var parent := get_parent()
	if parent:
		_collect_sources(parent)
	_overlays.resize(_overlay_sources.size())


func _collect_sources(node: Node) -> void:
	for child in node.get_children():
		if child == self:
			continue
		if child is MeshInstance3D and not child.is_in_group("outline_exclude"):
			_overlay_sources.append(child as MeshInstance3D)
		_collect_sources(child)


## The overlay node of source `at`, made now if this is the first its outline is seen. Making one for every mesh as
## the object was built cost a console 10-22 ms of the frame it was spawned in on a Quest 3 (2026-12-22), and a room
## of them thousands of nodes, nearly all for parts that never show an outline: the other levels of detail, a module
## that is not there, a thing nobody points at.
func _overlay_at(at: int) -> MeshInstance3D:
	if is_instance_valid(_overlays[at]):
		return _overlays[at]
	var src := _overlay_sources[at]
	var overlay := MeshInstance3D.new()
	overlay.material_override = _mask_material
	overlay.visible = false
	overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Its own render layer, so a temporal upscaler's view can leave it to OutlineOverlayView.
	overlay.layers = OutlineOverlayView.LAYER
	overlay.extra_cull_margin = 16.0
	var params: Dictionary = _source_params.get(src.get_instance_id(), {})
	for param: StringName in params:
		overlay.set_instance_shader_parameter(param, params[param])
	add_child(overlay)
	_overlays[at] = overlay
	return overlay


## A per-instance shader parameter for the overlay drawn from `src` (and for every
## overlay rebuilt from it later). The highlight shares ONE material across all of
## an object's overlays, so anything that differs between them — which side of a
## book a block hangs from — has to be an instance uniform.
func set_source_param(src: MeshInstance3D, param: StringName, value: Variant) -> void:
	if src == null:
		return
	var key := src.get_instance_id()
	if not _source_params.has(key):
		_source_params[key] = {}
	_source_params[key][param] = value
	var at := _overlay_sources.find(src)
	if at >= 0 and at < _overlays.size() and is_instance_valid(_overlays[at]):
		_overlays[at].set_instance_shader_parameter(param, value)


## The overlay `src`'s outline is drawn with, made if it has not shown yet, or null (the source is excluded).
func overlay_of(src: MeshInstance3D) -> MeshInstance3D:
	var at := _overlay_sources.find(src)
	return _overlay_at(at) if at >= 0 else null


func _connect_pickup_nodes() -> void:
	for node in get_tree().get_nodes_in_group(XRToolsFunctionPickup.PICKUP_GROUP):
		node.has_picked_up.connect(_on_ray_picked_up.bind(node))
		node.has_dropped.connect(_on_ray_dropped.bind(node))


# --- Signal handlers ---

func _on_highlight_updated(_object: Node, highlighted: bool) -> void:
	_is_highlighted = highlighted
	_update_state()


func _on_grabbed(_pickable, by: Node) -> void:
	if by is XRToolsFunctionPickup:
		_is_hand_held = true
	elif by.is_in_group("desktop_hand"):
		_is_ray_held = true
		_ray_grabber = by
	_update_state()


func _on_hand_dropped(_pickable) -> void:
	_is_hand_held = false
	if is_instance_valid(_ray_grabber) and _ray_grabber.is_in_group("desktop_hand"):
		_is_ray_held = false
		_ray_grabber = null
	_update_state()


func _on_ray_picked_up(what: Node3D, pickup: Node) -> void:
	if what != get_parent():
		return
	_is_ray_held = true
	_ray_grabber = pickup
	_update_state()


func _on_ray_dropped(pickup: Node) -> void:
	if pickup != _ray_grabber:
		return
	_is_ray_held = false
	_ray_grabber = null
	_update_state()


# --- State machine ---

func _update_state() -> void:
	if _suppressed and not _is_in_trash and not _is_snap_preview:
		_set_overlays_visible(false)
	elif _is_in_trash:
		_set_color(trash_color)
		_set_overlays_visible(true)
	elif _is_snap_preview:
		_set_color(snap_preview_color)
		_set_overlays_visible(true)
	elif _is_remote_target:
		_set_color(remote_color)
		_set_overlays_visible(true)
	elif _is_located:
		_set_color(locate_color)
		_set_overlays_visible(true)
	elif _is_hand_held:
		# Options > General > "Outline Held Objects" (AppPrefs.held_outline, default off).
		if AppPrefs.held_outline:
			_set_color(held_color)
		_set_overlays_visible(AppPrefs.held_outline)
	elif _is_ray_held:
		_set_color(ray_color)
		_set_overlays_visible(true)
	elif _is_highlighted:
		_set_color(hover_color)
		_set_overlays_visible(true)
	else:
		_set_overlays_visible(false)


## The desktop hand turns the held object's outline OFF while the crosshair is on one of its
## controls, so the control is the one thing lit (a console's power switch under a yellow console
## outline read as "the console is what I am aiming at"). Trash and snap warnings still show.
func set_suppressed(on: bool) -> void:
	if _suppressed == on:
		return
	_suppressed = on
	_update_state()


## Called by StorageBox when this object enters or exits the trash detection area.
func set_trash_mode(in_trash: bool) -> void:
	_is_in_trash = in_trash
	_update_state()


## Called by the grab driver while the held object is snapping onto a socket
## (cartridge/disc/plug hovering in a slot's range) — turns the outline orange.
func set_snap_preview(on: bool) -> void:
	if _is_snap_preview == on:
		return
	_is_snap_preview = on
	_update_state()


## Called by a held TVRemote when it starts/stops pointing at this object.
func set_remote_target(active: bool) -> void:
	_is_remote_target = active
	_update_state()


## Called by LocateArrow while the SCENE menu's Locate is pointing at this object.
func set_located(on: bool) -> void:
	if _is_located == on:
		return
	_is_located = on
	_update_state()


func is_located() -> bool:
	return _is_located


func _set_overlays_visible(shown: bool) -> void:
	# Out of the tree (a room tearing down drops whatever its snap zones held)
	# there is no global transform to place an outline by: hide them all.
	if not is_inside_tree():
		shown = false
	set_process(shown)
	var parent_inv := Transform3D.IDENTITY
	if shown:
		parent_inv = (get_parent() as Node3D).global_transform.affine_inverse()
	for i in range(_overlays.size()):
		if shown and is_instance_valid(_overlay_sources[i]) and _overlay_sources[i].is_visible_in_tree():
			var src := _overlay_sources[i]
			var overlay := _overlay_at(i)
			var was_hidden := not overlay.visible
			var outline_mesh := _get_outline_mesh(src.mesh)
			if overlay.mesh != outline_mesh:
				overlay.mesh = outline_mesh
			overlay.transform = parent_inv * src.global_transform
			if was_hidden:
				# _process is off while hidden, so this offset has been frozen since
				# the last time the outline was up — and a source that moved in the
				# meantime (a TV re-seats every bezel button, speaker and port the
				# moment its shell model lands) leaves it pointing somewhere else.
				# Correcting it here is not enough on its own: physics interpolation
				# then spends the first frame sliding the overlay in from the stale
				# pose, which is the frame the player sees.
				overlay.reset_physics_interpolation()
			overlay.visible = true
		elif is_instance_valid(_overlays[i]):
			_overlays[i].visible = false


func _process(_delta: float) -> void:
	var parent_inv := (get_parent() as Node3D).global_transform.affine_inverse()
	for i in range(mini(_overlays.size(), _overlay_sources.size())):
		if is_instance_valid(_overlay_sources[i]) and _overlay_sources[i].is_visible_in_tree():
			var src := _overlay_sources[i]
			var overlay := _overlay_at(i)
			var outline_mesh := _get_outline_mesh(src.mesh)
			if overlay.mesh != outline_mesh:
				overlay.mesh = outline_mesh
			overlay.transform = parent_inv * src.global_transform
			if not overlay.visible:
				overlay.reset_physics_interpolation()    # shown now for the first time: not slid in from where it was made
			overlay.visible = true
		elif is_instance_valid(_overlays[i]):
			_overlays[i].visible = false


func _set_color(color: Color) -> void:
	if _outline_material:
		_outline_material.set_shader_parameter("outline_color", color)


func _sync_material_params() -> void:
	if not _outline_material:
		return
	_outline_material.set_shader_parameter("outline_color", hover_color)
	_outline_material.set_shader_parameter("outline_width", outline_width)
	_outline_material.set_shader_parameter("glow_strength", glow_strength)
	_outline_material.set_shader_parameter("fade_start", fade_start)
	_outline_material.set_shader_parameter("fade_end", fade_end)


# --- Outline mesh construction ---

## Drop the copy traced from `src_mesh`, whose geometry changed in place: the next
## overlay asking for it traces it again.
static func forget_outline_mesh(src_mesh: Mesh) -> void:
	if src_mesh != null:
		if _building == src_mesh:
			_build_stale = true
		_outline_mesh_cache.erase(src_mesh.get_rid())
		MeshArraysCache.forget(src_mesh)


static func _get_outline_mesh(src_mesh: Mesh) -> Mesh:
	if src_mesh == null:
		return null
	var key: RID = src_mesh.get_rid()
	var cached: Mesh = _outline_mesh_cache.get(key)
	if cached:
		return cached
	if _building == null:
		_building = src_mesh
		_build_stale = false
		_prepare_outline(src_mesh)
	return src_mesh


## Only the source mesh is needed to draw the first frame. Read and upload at most
## one surface per frame, and give the vertex loop immutable arrays on a worker.
static func _prepare_outline(src_mesh: Mesh) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var count := src_mesh.get_surface_count()
	var surfs: Array = []
	for s in count:
		await tree.process_frame
		if _build_stale:
			_building = null
			return
		surfs.append(MeshArraysCache.surface(src_mesh, s).duplicate())
	var smoothed_all: Variant = MeshArraysCache.derived(src_mesh, OUTLINE_NORMALS_TAG)
	if _fits(smoothed_all, surfs):
		_upload_outline(src_mesh, surfs, smoothed_all)
	else:
		BackgroundTask.start(func() -> void:
			var normals := _smooth_normals(surfs)
			_upload_outline.call_deferred(src_mesh, surfs, normals, true), false, "smooth outline normals")


static func _upload_outline(src_mesh: Mesh, surfs: Array, normals: Array, save_normals := false) -> void:
	if _build_stale:
		_building = null
		return
	if save_normals:
		MeshArraysCache.keep_derived(src_mesh, OUTLINE_NORMALS_TAG, normals)
	var tree := Engine.get_main_loop() as SceneTree
	var out := ArrayMesh.new()
	for s in surfs.size():
		await tree.process_frame
		if _build_stale:
			_building = null
			return
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = (surfs[s] as Array)[1]
		arrays[Mesh.ARRAY_NORMAL] = normals[s]
		arrays[Mesh.ARRAY_INDEX] = (surfs[s] as Array)[3]
		# surface_get_primitive_type is only exposed on ArrayMesh; PrimitiveMesh
		# surfaces are always triangles.
		var primitive := Mesh.PRIMITIVE_TRIANGLES
		if src_mesh is ArrayMesh:
			primitive = (src_mesh as ArrayMesh).surface_get_primitive_type(s)
		out.add_surface_from_arrays(primitive, arrays)
	_outline_mesh_cache[src_mesh.get_rid()] = out
	_building = null


const OUTLINE_NORMALS_TAG := "outline_normals"


## Smoothed normals kept on disk still match these surfaces (one array a surface, one normal a vertex).
static func _fits(kept: Variant, surfs: Array) -> bool:
	if not (kept is Array) or (kept as Array).size() != surfs.size():
		return false
	for s in surfs.size():
		var n: Variant = (kept as Array)[s]
		if not (n is PackedVector3Array) or (n as PackedVector3Array).size() != ((surfs[s] as Array)[1] as PackedVector3Array).size():
			return false
	return true


## Each vertex's normal summed with every other at the same (snapped) position, across all surfaces.
static func _smooth_normals(surfs: Array) -> Array:
	var snap := Vector3(1e-4, 1e-4, 1e-4)
	var accum: Dictionary = {}
	var keys: Array = []
	for arr: Array in surfs:
		var verts: PackedVector3Array = arr[1]
		var normals: PackedVector3Array = arr[2]
		var surf_keys := PackedVector3Array()
		surf_keys.resize(verts.size())
		for i in verts.size():
			var k := verts[i].snapped(snap)
			surf_keys[i] = k
			accum[k] = accum.get(k, Vector3.ZERO) + normals[i]
		keys.append(surf_keys)
	var out: Array = []
	for s in surfs.size():
		var normals: PackedVector3Array = (surfs[s] as Array)[2]
		var surf_keys: PackedVector3Array = keys[s]
		var smoothed := PackedVector3Array()
		smoothed.resize(surf_keys.size())
		for i in surf_keys.size():
			var n: Vector3 = accum[surf_keys[i]]
			smoothed[i] = n.normalized() if n.length_squared() > 1e-12 else normals[i]
		out.append(smoothed)
	return out
