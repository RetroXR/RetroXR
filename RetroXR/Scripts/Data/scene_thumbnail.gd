## SceneThumbnail — the picture on a SCENE tab card.
##
## A save slot's picture is the room as the player sees it when the picture is
## wanted: one frame drawn from their eyes into a viewport of its own, written
## beside the slot's file as <slot id>.png. It is wanted when a slot is saved by
## hand, and when the SCENE tab's cards come up with the active slot saved since
## its last picture (SpawnMenuController._refresh_room_picture). NEVER on the
## periodic autosave: a mono view of the whole room is a second set of pipelines
## for every material in it, and a Quest dropped 5 or 6 frames in the middle of
## play for the first one after each launch (2026-12-23, performance.md). A room card shows its active slot's picture, else
## the newest any of its slots has, else the room's stock image (RoomCatalog's
## `thumbnail`: a mod's register_room may give one, else its pack's
## thumbnail.png), else its colour.
##
## The viewport is GbCameraEye's arrangement: it shares the room's world, its
## Camera3D goes UNDER it (anywhere else it would become the player's camera) and
## it draws ONCE, never UPDATE_ALWAYS. Nodes in HIDDEN_GROUP (the spawn menu's
## screen) are moved to a render layer this camera does not draw until it has, so
## the player's own view of them never changes.
class_name SceneThumbnail
extends RefCounted

## 16:9. A room card is half the 2200 px menu wide, and 384 read soft across it.
const SIZE := Vector2i(640, 360)
## Narrower than a headset's: the edges of a VR view are mostly the player's hands.
const FOV_DEGREES := 65.0
const HIDDEN_GROUP := "snapshot_hidden"
## The render layer the HIDDEN_GROUP is on while a picture is taken. Every eye
## draws it (a camera's mask is all twenty unless told otherwise); this one's not.
const HIDDEN_LAYER := 1 << 16
## Frames to wait for the pixels before giving the picture up.
const READ_FRAMES := 120

## path -> [modified time, Texture2D]. A card is rebuilt every time the grid is,
## and decoding the same PNG again each time is waste.
static var _cache: Dictionary = {}
static var _busy := false
## Pictures asked for so far, whether or not one could be drawn (scene_tests).
static var asked := 0


## Who the pixels are handed to: AsyncTextureRead calls an object's method.
class Pixels extends RefCounted:
	var image: Image = null
	var arrived := false

	func take(data: PackedByteArray, width: int, height: int, format: int) -> void:
		image = AsyncTextureRead.image_from(data, width, height, format)
		arrived = true


## Draw the room from the player's eyes and write it to `path`. A coroutine:
## await it for the answer, true once the PNG is on disk.
static func capture(path: String) -> bool:
	asked += 1
	if DisplayServer.get_name() == "headless":
		# The dummy renderer hands back a correctly sized BLANK image, which would
		# be written as a black picture and shown as one.
		print("[SceneThumbnail] headless, no picture for %s" % path)
		return false
	if _busy:
		print("[SceneThumbnail] a capture is already running, skipped %s" % path)
		return false
	var tree := Engine.get_main_loop() as SceneTree
	var room := tree.current_scene if tree != null else null
	var eye := tree.root.get_camera_3d() if tree != null else null
	if room == null or eye == null:
		print("[SceneThumbnail] no room or no camera (room=%s eye=%s), skipped %s"
			% [room != null, eye != null, path])
		return false

	_busy = true
	var hidden := _set_aside(tree)
	var vp := SubViewport.new()
	vp.name = "SceneThumbnail"
	vp.size = SIZE
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.msaa_3d = Viewport.MSAA_4X
	# The room's omni and spot lights shadow through this atlas; a quarter of the
	# default is plenty at this size and is all the memory the frame borrows.
	vp.positional_shadow_atlas_size = 1024
	vp.gui_disable_input = true
	var cam := Camera3D.new()
	cam.fov = FOV_DEGREES
	cam.near = 0.05
	cam.far = maxf(eye.far, 50.0)
	# room_mask: this camera must see a screen the player sees through a headset layer.
	cam.cull_mask = ScreenLayer.room_mask(eye.cull_mask) & ~HIDDEN_LAYER
	cam.environment = eye.environment
	cam.attributes = eye.attributes
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	vp.add_child(cam)
	room.add_child(vp)
	# The flag: make_current() does not work inside a SubViewport.
	cam.current = true
	cam.global_transform = _level(eye.global_transform)

	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var drawn := false
	# With threaded rendering, a previous frame's post_draw can arrive after we
	# arm this viewport. Only the render server knows when its one draw was
	# consumed. Reading sooner can copy old GPU memory into an otherwise valid PNG.
	for attempt in range(4):
		await RenderingServer.frame_post_draw
		if not is_instance_valid(vp) or not vp.is_inside_tree():
			break
		if RenderingServer.viewport_get_update_mode(vp.get_viewport_rid()) == RenderingServer.VIEWPORT_UPDATE_DISABLED:
			drawn = true
			break
	_put_back(hidden)
	# Not get_image(): that stops the main thread until the GPU is done with the
	# frame (5 ms on a Quest). The viewport stays until its pixels are here.
	var pixels := Pixels.new()
	if drawn:
		AsyncTextureRead.request(vp.get_texture(), pixels, &"take")
		for frame in READ_FRAMES:
			if pixels.arrived:
				break
			await tree.process_frame
		if not pixels.arrived:
			push_warning("[SceneThumbnail] no pixels after %d frames for %s" % [READ_FRAMES, path])
	var img := pixels.image
	if is_instance_valid(vp):
		vp.queue_free()
	if img == null or img.is_empty():
		_busy = false
		print("[SceneThumbnail] nothing was drawn (the room left mid-capture?), skipped %s" % path)
		return false

	# Encoding is the slow part; off the main thread, as the slot's own JSON is.
	# Written aside and renamed, so a card never reads half a PNG.
	var tmp := path + ".tmp"
	var result := [ERR_BUG]
	var job := func() -> void:
		result[0] = img.save_png(tmp)
		if result[0] == OK:
			result[0] = DirAccess.rename_absolute(tmp, path)
	var task := BackgroundTask.add(job, false, "scene thumbnail")
	while not WorkerThreadPool.is_task_completed(task):
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	_busy = false
	_cache.erase(path)
	if result[0] != OK:
		print("[SceneThumbnail] write failed (%s): %s" % [error_string(result[0]), path])
		DirAccess.remove_absolute(tmp)
		return false
	print("[SceneThumbnail] wrote %s (%dx%d, left out %d)" % [path, img.get_width(), img.get_height(),
		hidden.size()])
	return true


## Everything drawn under a shown HIDDEN_GROUP node, onto HIDDEN_LAYER alone.
## Returns what each was on, for _put_back(), by instance id: a panel can be freed
## while the picture is taken, and a typed Dictionary with a freed object for a key
## stops its loop there (a release build reads the freed object instead).
static func _set_aside(tree: SceneTree) -> Dictionary[int, int]:
	var was: Dictionary[int, int] = {}
	for node: Node in tree.get_nodes_in_group(HIDDEN_GROUP):
		var n3 := node as Node3D
		if n3 == null or not n3.is_visible_in_tree():
			continue
		for part: Node in [n3] + n3.find_children("*", "VisualInstance3D", true, false):
			var drawn := part as VisualInstance3D
			if drawn != null and not was.has(drawn.get_instance_id()):
				was[drawn.get_instance_id()] = drawn.layers
				drawn.layers = HIDDEN_LAYER
	return was


static func _put_back(was: Dictionary[int, int]) -> void:
	var gone := 0
	for id in was:
		var part := instance_from_id(id) as VisualInstance3D
		if part != null:
			part.layers = was[id]
		else:
			gone += 1
	if gone > 0:
		print("[SceneThumbnail] %d of %d left out were freed while the picture was taken" % [gone, was.size()])


## Whether a slot's picture is missing or older than the slot's own file beside
## it, i.e. the room was saved since the picture was taken.
static func is_stale(picture_path: String) -> bool:
	var slot_file := picture_path.get_basename() + ".json"
	if not FileAccess.file_exists(slot_file):
		return false
	if not FileAccess.file_exists(picture_path):
		return true
	return FileAccess.get_modified_time(picture_path) < FileAccess.get_modified_time(slot_file)


## The head's pose without its roll, so a tilted head does not give a tilted
## picture. Straight up or down there is no level to find, and it is kept as is.
static func _level(head: Transform3D) -> Transform3D:
	var forward := -head.basis.z.normalized()
	if absf(forward.dot(Vector3.UP)) > 0.98:
		return Transform3D(head.basis.orthonormalized(), head.origin)
	return Transform3D(Basis.looking_at(forward, Vector3.UP), head.origin)


## A picture, from res:// (shipped, a mod's) or from a slot's PNG, or null.
static func load_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if path.begins_with("res://") and ResourceLoader.exists(path):
		return load(path) as Texture2D
	if not FileAccess.file_exists(path):
		_cache.erase(path)
		return null
	var mtime := FileAccess.get_modified_time(path)
	var hit: Array = _cache.get(path, [])
	if not hit.is_empty() and hit[0] == mtime:
		return hit[1]
	# From bytes, not Image.load_from_file: this is also a mod pack's raw PNG
	# under res://, which has no import and which load() will not open.
	var img := Image.new()
	if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK or img.is_empty():
		print("[SceneThumbnail] could not read %s" % path)
		return null
	var tex := ImageTexture.create_from_image(img)
	_cache[path] = [mtime, tex]
	return tex


## Whether `path` names a picture load_texture can show: an imported resource,
## or a raw PNG (a slot's, or one inside a mod pack).
static func picture_exists(path: String) -> bool:
	return ResourceLoader.exists(path) or FileAccess.file_exists(path)


## A slot's picture: its own PNG, or for Clean Room (the room as it ships) the
## room's stock image.
static func for_slot(room_id: String, slot_id: String) -> Texture2D:
	if slot_id == "clean":
		return load_texture(RoomCatalog.thumbnail_of(room_id))
	if RoomLayouts.is_layout_slot(slot_id):
		return load_texture(RoomLayouts.thumbnail_of_slot(slot_id))
	return load_texture(ScenePersistence.new(room_id).thumbnail_path(slot_id))


## A room card's picture: the active slot's, else the newest any slot has, else
## the room's stock image, else null (the card keeps its colour).
static func for_room(room_id: String, active_slot: String) -> Texture2D:
	if RoomCatalog.has_slots(room_id):
		var persistence := ScenePersistence.new(room_id)
		if active_slot != "clean":
			var own := for_slot(room_id, active_slot)
			if own != null:
				return own
		var newest := ""
		var newest_time := -1
		for slot: Dictionary in persistence.get_slots():
			var p := persistence.thumbnail_path(str(slot.get("id", "")))
			if slot.get("readonly", false) or not FileAccess.file_exists(p):
				continue
			var t := FileAccess.get_modified_time(p)
			if t > newest_time:
				newest_time = t
				newest = p
		if not newest.is_empty():
			return load_texture(newest)
	return load_texture(RoomCatalog.thumbnail_of(room_id))
