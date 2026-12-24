extends Node

## The headset's loading card twice, side by side: as its quads and labels draw it in the room (left), and as
## LoadingCardArt draws it for the layer (right). They must look the same: one takes over from the other mid-load.
##
##   godot --path RetroXR --resolution 320x240 --position 20,20 res://DevTools/room/loading_card_probe.tscn
##
## Windowed, not --headless (the dummy renderer's pictures are blank). The right half is drawn with Godot and not with
## Android: LoadingCardCanvas itself runs on a headset only. The pictures land in res://probe_out/loading_card/.

const OUT_DIR := "res://probe_out/loading_card"
const SCALE := 2.0

var _panel: LoadingPanel = null
var _room: SubViewport = null
var _paper: SubViewport = null
var _sheet: Sheet = null


func _ready() -> void:
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		print("[probe] TIMEOUT")
		get_tree().quit(1))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	LoadingPanel.force_3d = true
	LoadingPanel.gamer_slide = 0.7
	var size := Vector2i(LoadingCardArt.SIZE_PX * SCALE)
	_room = _viewport(size)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	_room.add_child(env)
	_panel = preload("res://Scenes/UI/loading_panel.tscn").instantiate()
	_room.add_child(_panel)
	# Square on, so that a pixel of one picture is a pixel of the other.
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = LoadingCardArt.size_m().y
	cam.position = LoadingCardArt.middle_m() + Vector3(0, 0, 9.0)
	_room.add_child(cam)
	cam.current = true
	_paper = _viewport(size)
	_sheet = Sheet.new()
	_sheet.scale = Vector2(SCALE, SCALE)
	_paper.add_child(_sheet)

	_panel.set_title("LOADING  CHICAGO HIGH-RISE")
	_panel.set_status("RESTORING OBJECTS  14 / 31")
	_panel.set_progress(0.45)
	await _shoot("restore")
	_panel.set_title("JOINING ROOM")
	_panel.set_status("RECEIVING WORLD")
	_panel.set_progress(0.8)
	_panel.set_detail(PackedStringArray(["RECEIVING STATE  2.1 / 4.0 MB"]))
	await _shoot("detail")
	get_tree().quit(0)


func _viewport(size: Vector2i) -> SubViewport:
	var sv := SubViewport.new()
	sv.size = size
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	return sv


func _shoot(label: String) -> void:
	for i in 12:
		await get_tree().process_frame
	_sheet.state = _panel._card_state()
	_sheet.queue_redraw()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var a := _room.get_texture().get_image()
	var b := _paper.get_texture().get_image()
	a.convert(Image.FORMAT_RGB8)
	b.convert(Image.FORMAT_RGB8)
	var m: Dictionary = a.compute_image_metrics(b, false)
	var both := Image.create(a.get_width() * 2, a.get_height(), false, Image.FORMAT_RGB8)
	both.blit_rect(a, Rect2i(Vector2i.ZERO, a.get_size()), Vector2i.ZERO)
	both.blit_rect(b, Rect2i(Vector2i.ZERO, b.get_size()), Vector2i(a.get_width(), 0))
	both.save_png("%s/%s.png" % [OUT_DIR, label])
	print("[probe] %s: mean difference %.2f of 255, rms %.2f" % [label, m["mean"], m["root_mean_squared"]])


## LoadingCardArt's strokes on a CanvasItem.
class Sheet extends Node2D:
	var state := {}
	var _kept: Array[Texture2D] = []
	var _font: Font = null
	var _drop := 0.0

	func _draw() -> void:
		if state.is_empty():
			return
		_font = LoadingPanel.ui_font()
		_drop = (_font.get_ascent(100) - _font.get_descent(100)) / 200.0
		draw_rect(Rect2(Vector2.ZERO, LoadingCardArt.SIZE_PX), (state["tones"] as Dictionary)["curtain"])
		LoadingCardArt.paint(self, state, Time.get_ticks_msec())

	func plate(_key: String, draw: Callable) -> void:
		draw.call()

	func box(rect: Rect2, radius: float, color: Color) -> void:
		var style := StyleBoxFlat.new()
		style.bg_color = color
		style.set_corner_radius_all(roundi(radius))
		style.corner_detail = 12
		draw_style_box(style, rect)

	func width_of(text: String, size: float) -> float:
		return _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x * size / 64.0

	func words(text: String, x: float, middle: float, size: float, color: Color) -> void:
		var k := size / 64.0
		draw_set_transform(Vector2(x, middle + size * _drop), 0.0, Vector2(k, k))
		draw_string(_font, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 64, color)
		draw_set_transform(Vector2.ZERO)

	func picture(path: String, from: Rect2i, to: Rect2, smooth: bool) -> void:
		texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var image := (load(path) as Texture2D).get_image()
		if image.is_compressed():
			image.decompress()
		image.clear_mipmaps()
		var piece := image.get_region(from) if from.has_area() else image
		var size := Vector2i((to.size * SCALE).round())
		piece.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS if smooth else Image.INTERPOLATE_NEAREST)
		_kept.append(ImageTexture.create_from_image(piece))
		draw_texture_rect(_kept.back(), to, false)
