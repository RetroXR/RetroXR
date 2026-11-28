## LoadingPanel — the loading screen itself, with nothing around it.
##
## Split out of LoadingRig so the same panel can cover a room that is ALREADY in
## the tree. The rig owns a WorldEnvironment and a fallback camera and therefore
## has to leave before the incoming scene enters; this has neither, so it can hang
## in front of a live room while that room's objects are still being built. That
## gap — the room visible, its contents still arriving — is the whole reason this
## exists.
##
## Two things move independently and the split is deliberate. `Screen` is
## yaw-smoothed so a deliberate turn brings the panel round without copying every
## twitch. `Curtain` is parented straight to the camera and so is FULLY
## head-locked: a yaw-smoothed curtain lags a head turn and shows a sliver of the
## room it is supposed to be hiding.
##
## On a DESKTOP (not in a headset) the same screen is a flat 2D one: a CanvasLayer over the
## picture, centred, with its own curtain, instead of a quad standing in the world with
## perspective and a yaw that follows the camera. The 3D nodes stay (the rig, the overlay and
## the tests drive them) but are hidden there. A headset keeps the 3D panel: there is no screen
## to lay a layer on, only a world.
class_name LoadingPanel
extends Node3D


## Fast enough to follow a deliberate turn, slow enough to ignore small movements.
const FOLLOW_RATE := 6.0

## Resolved by _ensure() rather than @onready, because a caller can reach this
## panel before its _ready has run. A node added to a parent that is not itself
## ready yet has its own _ready DEFERRED, and the boot curtain goes up from
## SceneManager._ready while the LoadingOverlay autoload is still being set up —
## so every @onready here was still null on the first set_progress.
var _screen: Node3D = null
var _curtain: MeshInstance3D = null
var _title_label: Label3D = null
var _status_label: Label3D = null
var _percent_label: Label3D = null
var _detail_label: Label3D = null
var _progress_material: ShaderMaterial = null
var _resolved := false

var _player_camera: XRCamera3D = null
var _player_origin: Node3D = null
var _progress: float = 0.0
var _animation_time: float = 0.0
var _status_text: String = "PREPARING ROOM"
## Set by set_status(). While it is non-empty the band derived from progress is
## suppressed — a caller that knows it is on object 14 of 31 has more to say than
## "LOADING ROOM DATA".
var _status_override: String = ""
var _last_percent: int = -1
var _last_status_rendered: String = ""
var _load_failed: bool = false
var _following: bool = false

# The flat 2D screen of a desktop run. Built only there (see _use_2d).
const LAYER_2D := 130
## The cut-out headset (the app icon without its square), over the card.
const LOGO := "res://Textures/app_logo_cutout.png"
## The colors it wears: the menu theme's (_apply_theme), these where a theme has none.
var _tones := {
	"curtain": Color(0.075, 0.08, 0.095), "card": Color(0.11, 0.118, 0.14),
	"border": Color(0.2, 0.21, 0.25), "text": Color(0.93, 0.94, 0.96),
	"soft": Color(0.70, 0.72, 0.78), "dim": Color(0.52, 0.54, 0.60),
	"track": Color(0.20, 0.212, 0.25), "fill": Color(0.22, 0.47, 0.95), "bad": Color(0.97, 0.43, 0.43),
}
var _brand_label: Label3D = null
var _c_detail_gap: Control = null
var _layer: CanvasLayer = null
## The curtain has a layer of its own, unscaled and anchored to the viewport: it must cover the
## picture at every window size at every moment, which a layer scaled with the window and sized by
## a script one frame after the window moved does not (the room showed in the strip it had not
## yet reached when a launch resized the window).
var _curtain_layer: CanvasLayer = null
var _root_2d: Control = null
var _c_title: Label = null
var _c_status: Label = null
var _c_percent: Label = null
var _c_detail: Label = null
var _c_bar: Control = null
var _layer_scale: float = 1.0


func _ensure() -> void:
	if _resolved:
		return
	_screen = get_node_or_null("Screen") as Node3D
	if _screen == null:
		return
	_curtain = get_node_or_null("Curtain") as MeshInstance3D
	_title_label = _screen.get_node_or_null("TitleLabel") as Label3D
	_status_label = _screen.get_node_or_null("StatusLabel") as Label3D
	_percent_label = _screen.get_node_or_null("PercentLabel") as Label3D
	_detail_label = _screen.get_node_or_null("DetailLabel") as Label3D
	_brand_label = _screen.get_node_or_null("BrandLabel") as Label3D
	var bar := _screen.get_node_or_null("ProgressBar") as MeshInstance3D
	if bar != null:
		_progress_material = bar.get_surface_override_material(0) as ShaderMaterial
	_resolved = true
	_apply_theme()
	_fit_detail(_detail_label != null and not _detail_label.text.is_empty())
	if _use_2d():
		_build_2d()


func _ready() -> void:
	_ensure()
	visibility_changed.connect(_sync_layer_visibility)
	if _following:
		_follow_player(0.0, true)
	_apply_progress()


func _process(delta: float) -> void:
	_animation_time += delta
	if _following:
		_follow_player(delta)
	_update_status_label()
	if _layer != null and _layer.visible:
		_fit_2d()
		_c_bar.queue_redraw()


## Track the player's head without touching the scene tree. This is what
## LoadingRig uses: there the panel stands in an empty world behind the rig's own
## dark WorldEnvironment, so nothing can show past the curtain and the yaw
## smoothing is free to lag.
func follow(camera: XRCamera3D, origin: Node3D) -> void:
	if not is_instance_valid(camera):
		return
	_player_camera = camera
	_player_origin = origin
	_following = true
	if is_inside_tree():
		_follow_player(0.0, true)


## Same, plus the curtain is reparented onto the camera so it is FULLY
## head-locked — the PerfHud pattern, where plain parenting costs nothing per
## frame and cannot lag. Only LoadingOverlay uses this, and only because it
## covers a room that is really there: a yaw-smoothed curtain lags a head turn
## and shows a sliver of the room it is meant to be hiding.
##
## detach() must be called before this node dies, or the curtain is left behind
## on a camera that outlives it. _exit_tree does that.
func attach_to(camera: XRCamera3D, origin: Node3D) -> void:
	follow(camera, origin)
	if not _following:
		return
	if is_instance_valid(_curtain) and _curtain.get_parent() != camera:
		_curtain.get_parent().remove_child(_curtain)
		camera.add_child(_curtain)
		_curtain.transform = Transform3D(Basis(), Vector3(0.0, 0.0, -10.5))


## The curtain may be parented to a camera we do not own, so leaving the tree has
## to reclaim it. Without this, a panel freed while attached leaves a 44x30 quad
## welded to the player's face for the rest of the session.
func _exit_tree() -> void:
	detach()


## Put the curtain back under this node and stop following. Safe to call when
## never attached, and safe while the camera is already being freed — the curtain
## is ours, so it is reclaimed rather than left behind on a dying node.
func detach() -> void:
	if is_instance_valid(_curtain):
		var parent := _curtain.get_parent()
		if parent != null and parent != self:
			parent.remove_child(_curtain)
			add_child(_curtain)
			_curtain.transform = Transform3D(Basis(), Vector3(0.0, 1.65, -10.5))
	_player_camera = null
	_player_origin = null
	_following = false


func _follow_player(delta: float, snap: bool = false) -> void:
	_ensure()
	if not is_instance_valid(_player_camera) or _screen == null:
		return
	var here := _player_camera.global_position
	here.y = _player_origin.global_position.y if is_instance_valid(_player_origin) else 0.0
	global_position = here
	var target_yaw := _player_camera.global_rotation.y
	if snap:
		_screen.global_rotation.y = target_yaw
	else:
		# lerp_angle cannot overshoot the way a fixed angular step can.
		var weight := 1.0 - exp(-FOLLOW_RATE * delta)
		_screen.global_rotation.y = lerp_angle(_screen.global_rotation.y, target_yaw, weight)


## The menu theme in use, laid over the screen: its curtain, card, text and bar
## colors, and its fonts where it brings its own. The screen is then the menu's
## whatever theme the player picked, and follows a mod's.
func _apply_theme() -> void:
	var pairs := {"curtain": &"bg", "card": &"surface", "text": &"text", "soft": &"text_soft",
		"dim": &"text_dim", "track": &"progress_track", "fill": &"progress_fill", "bad": &"bad"}
	for key: String in pairs:
		var c: Color = MenuTheme.color_or(pairs[key], _tones[key])
		c.a = 1.0
		_tones[key] = c
	_tones["border"] = MenuTheme.hairline(_tones["card"])
	if is_instance_valid(_curtain):
		var curtain_mat := (_curtain.mesh as QuadMesh).material as StandardMaterial3D if _curtain.mesh is QuadMesh else null
		if curtain_mat != null:
			curtain_mat.albedo_color = _tones["curtain"]
	var card_mat := _card_material()
	if card_mat != null:
		card_mat.set_shader_parameter("fill_color", _tones["card"])
		card_mat.set_shader_parameter("border_color", _tones["border"])
	if _progress_material != null:
		_progress_material.set_shader_parameter("track_color", _tones["track"])
		_progress_material.set_shader_parameter("fill_color", _tones["fill"])
		_progress_material.set_shader_parameter("failed_color", _tones["bad"])
	# ONE font, the menu's own, at sizes only: a heading font on some lines and the
	# body's on others read as two screens stuck together.
	var font := ui_font()
	for pair: Array in [[_brand_label, "dim"], [_title_label, "text"],
			[_status_label, "dim"], [_percent_label, "soft"], [_detail_label, "dim"]]:
		var label := pair[0] as Label3D
		if label == null:
			continue
		label.modulate = _tones[pair[1]]
		label.font = font


## The font the menu's text is drawn in: the theme's, else the project's.
static func ui_font() -> Font:
	var themed := MenuTheme.theme().default_font
	return themed if themed != null else ThemeDB.fallback_font


## A caller's ALL-CAPS title as the menu writes its titles; one in mixed case is
## kept. "LOADING  ARCADE ROOM" (a room change) is the room's name alone, each word
## capitalized ("Arcade Room"): the step under it already says it is loading. Any
## other ("LOADING THE HOST'S ROOM", "BEDROOM") is in sentence case.
static func _sentence(text: String) -> String:
	if text != text.to_upper() or text.is_empty():
		return text
	if text.begins_with("LOADING  "):
		var words := PackedStringArray()
		for word: String in text.trim_prefix("LOADING  ").strip_edges().split(" ", false):
			words.append(_first_up(word))
		return " ".join(words)
	return _first_up(text)


## "BEDROOM" -> "Bedroom": the first letter up, the rest down.
static func _first_up(word: String) -> String:
	var low := word.to_lower()
	return low.substr(0, 1).to_upper() + low.substr(1)


## The headset card's ShaderMaterial (its colors, its size), or null.
func _card_material() -> ShaderMaterial:
	var card := _screen.get_node_or_null("Card") as MeshInstance3D if _screen != null else null
	return (card.mesh as QuadMesh).material as ShaderMaterial if card != null and card.mesh is QuadMesh else null


## What is being loaded, shown above the bar.
func set_title(title: String) -> void:
	_ensure()
	title = _sentence(title)
	if _title_label != null:
		_title_label.text = title
	if _c_title != null:
		_c_title.text = title


## Say what is happening in words, instead of the band derived from progress.
## An empty string hands the band back.
func set_status(text: String) -> void:
	_ensure()
	_status_override = text
	if _status_override.is_empty():
		_apply_progress_status()
	else:
		_status_text = _status_override
	_update_status_label()


## Extra rows under the bar — a netplay transfer's phase and byte counts. Empty
## clears them.
func set_detail(rows: PackedStringArray) -> void:
	_ensure()
	if not is_instance_valid(_detail_label):
		return
	_detail_label.text = "\n".join(rows)
	if _c_detail != null:
		_c_detail.text = _detail_label.text
	_fit_detail(not rows.is_empty())


## No detail: its row is taken out, so the card does not stand taller at the foot
## than at the head. In the headset the card is shortened by the row (44 of the
## rhythm's pixels, 12.5 mm each) and raised by half of it, the rest staying put.
const DETAIL_ROW_M := 0.55
const CARD_HEIGHT_M := 4.46
const CARD_Y := 1.65


func _fit_detail(shown: bool) -> void:
	if _c_detail != null:
		_c_detail.visible = shown
		if _c_detail_gap != null:
			_c_detail_gap.visible = shown
	var mat := _card_material()
	if mat == null:
		return
	var card := _screen.get_node("Card") as MeshInstance3D
	var height := CARD_HEIGHT_M if shown else CARD_HEIGHT_M - DETAIL_ROW_M
	mat.set_shader_parameter("card_size", Vector2(7.0, height))
	card.position.y = CARD_Y if shown else CARD_Y + DETAIL_ROW_M * 0.5


func set_progress(value: float) -> void:
	if _load_failed:
		return
	# Threaded-loader progress should be monotonic, but individual dependency
	# reports can briefly move backwards. A loading bar must never do the same.
	_progress = maxf(_progress, clampf(value, 0.0, 1.0))
	_apply_progress()


func _apply_progress() -> void:
	_ensure()
	if _progress_material == null:
		return
	_progress_material.set_shader_parameter("progress", _progress)
	var percent := roundi(_progress * 100.0)
	if percent != _last_percent:
		_last_percent = percent
		_percent_label.text = "%d%%" % percent
		if _c_percent != null:
			_c_percent.text = _percent_label.text
	if _status_override.is_empty():
		_apply_progress_status()
	_update_status_label()


func _apply_progress_status() -> void:
	if _progress >= 1.0:
		_status_text = "READY"
	elif _progress >= 0.9:
		_status_text = "FINISHING SETUP"
	elif _progress >= 0.05:
		_status_text = "LOADING ROOM DATA"
	else:
		_status_text = "PREPARING ROOM"


## Make the failure unmistakable without taking the player's view away. The
## caller decides how long it stays.
func show_load_error(message: String = "RETRY OR CHOOSE ANOTHER ROOM") -> void:
	_ensure()
	_load_failed = true
	if _title_label != null:
		_title_label.text = "Load failed"
	_status_override = message
	_status_text = message
	_percent_label.text = ""
	if _c_title != null:
		_c_title.text = "Load failed"
	if _c_percent != null:
		_c_percent.text = ""
	_progress_material.set_shader_parameter("failed", true)
	_progress_material.set_shader_parameter("progress", 1.0)
	_update_status_label()


## Back to a fresh screen, so one panel instance can serve a second show without
## inheriting the first one's bar position or error state.
func reset() -> void:
	_ensure()
	_load_failed = false
	_progress = 0.0
	_status_override = ""
	_last_percent = -1
	_progress_material.set_shader_parameter("failed", false)
	set_detail(PackedStringArray())
	_apply_progress()


func _update_status_label() -> void:
	if _status_label == null:
		return
	var rendered := _status_text
	if _load_failed or _progress >= 1.0:
		rendered += "   "
	else:
		var dot_count := int(_animation_time / 0.35) % 4
		rendered += ".".repeat(dot_count) + " ".repeat(3 - dot_count)
	if rendered != _last_status_rendered:
		_last_status_rendered = rendered
		_status_label.text = rendered
		if _c_status != null:
			_c_status.text = rendered


# ── The flat screen of a desktop run ──────────────────────────────────────────

## True where there is a screen to put a layer on: anywhere that is not a headset.
func _use_2d() -> bool:
	return not force_3d and not MenuStyle.is_vr_mode()


## A probe's switch: the headset's 3D screen on a desktop, to photograph it.
static var force_3d := false


func _build_2d() -> void:
	if _layer != null:
		return
	# The 3D screen and its curtain are replaced, not drawn under: a hidden quad costs nothing.
	if _screen != null:
		_screen.visible = false
	if _curtain != null:
		_curtain.visible = false
	_curtain_layer = CanvasLayer.new()
	_curtain_layer.name = "Curtain2D"
	_curtain_layer.layer = LAYER_2D - 1
	add_child(_curtain_layer)
	var curtain := ColorRect.new()
	curtain.color = _tones["curtain"]
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	_curtain_layer.add_child(curtain)

	_layer = CanvasLayer.new()
	_layer.name = "Screen2D"
	_layer.layer = LAYER_2D
	add_child(_layer)

	_root_2d = Control.new()
	_root_2d.name = "Root"
	_root_2d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The menu's own theme: its fonts, and nothing hand-set the theme sets better.
	_root_2d.theme = MenuTheme.theme()
	_layer.add_child(_root_2d)

	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root_2d.add_child(centre)

	# The menu's panel: its surface, its radius, a hairline and a soft shadow.
	var frame := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = _tones["card"]
	box.border_color = _tones["border"]
	box.set_border_width_all(1)
	box.set_corner_radius_all(MenuTheme.panel_radius())
	box.content_margin_left = 44
	box.content_margin_right = 44
	box.content_margin_top = 34
	box.content_margin_bottom = 30
	box.shadow_color = Color(0, 0, 0, 0.45)
	box.shadow_size = 28
	box.shadow_offset = Vector2(0, 8)
	box.anti_aliasing = true
	frame.add_theme_stylebox_override("panel", box)
	frame.custom_minimum_size = Vector2(560, 0)
	centre.add_child(frame)

	# The rhythm, top to bottom (the headset's card is laid out from these same numbers,
	# a pixel to 12.5 mm): logo, wordmark, the title, the step, the bar, percent, detail.
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	frame.add_child(column)

	var icon := TextureRect.new()
	icon.texture = load(LOGO)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(128, 65)
	column.add_child(icon)
	column.add_child(_gap_2d(10))
	column.add_child(_label_2d("R E T R O   X R", 13, _tones["dim"], 18))
	column.add_child(_gap_2d(22))
	_c_title = _label_2d("Loading", 34, _tones["text"], 44)
	column.add_child(_c_title)
	column.add_child(_gap_2d(6))
	_c_status = _label_2d("PREPARING ROOM", 14, _tones["dim"], 20)
	column.add_child(_c_status)
	column.add_child(_gap_2d(20))
	_c_bar = Bar2D.new()
	_c_bar.panel = self
	_c_bar.custom_minimum_size = Vector2(0, 10)
	column.add_child(_c_bar)
	column.add_child(_gap_2d(12))
	_c_percent = _label_2d("0%", 16, _tones["soft"], 22)
	column.add_child(_c_percent)
	_c_detail_gap = _gap_2d(4)
	column.add_child(_c_detail_gap)
	_c_detail = _label_2d("", 14, _tones["dim"], 20)
	column.add_child(_c_detail)

	# What the 3D labels hold now, in case anything was said before this was built.
	if _title_label != null:
		_c_title.text = _title_label.text
	if _detail_label != null:
		_c_detail.text = _detail_label.text
	_fit_detail(not _c_detail.text.is_empty())
	_fit_2d()
	# At once when the window moves, not on the next _process: that is a frame drawn with the
	# screen sized for the old window.
	var viewport := get_viewport()
	if viewport != null and not viewport.size_changed.is_connected(_fit_2d):
		viewport.size_changed.connect(_fit_2d)
	_sync_layer_visibility()


func _label_2d(text: String, size: int, color: Color, line := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", ui_font())
	if line > 0:
		l.custom_minimum_size.y = line
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _gap_2d(height: int) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, height)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


## Scale the whole screen with the window so it fits a small one and does not shrink in a big
## one: 1 at 720 px tall, between half and one and a half of that.
func _fit_2d() -> void:
	if _layer == null or _root_2d == null:
		return
	var size := get_viewport().get_visible_rect().size
	if size.y <= 0.0:
		return
	var k := clampf(size.y / 720.0, 0.5, 1.5)
	if is_equal_approx(k, _layer_scale) and _root_2d.size.is_equal_approx(size / k):
		return
	_layer_scale = k
	_layer.transform = Transform2D().scaled(Vector2(k, k))
	_root_2d.position = Vector2.ZERO
	_root_2d.size = size / k


## A CanvasLayer is not hidden by its parent Node3D's visibility, so suspend() and resume()
## in LoadingOverlay would otherwise leave the flat screen up while the rig has the view.
func _sync_layer_visibility() -> void:
	if _layer != null:
		var appearing := visible and not _layer.visible
		_layer.visible = visible
		_curtain_layer.visible = visible
		# The card eases in over the curtain (the curtain itself is up at once: it hides the room).
		if appearing and _root_2d != null and is_inside_tree():
			_root_2d.modulate.a = 0.0
			_root_2d.create_tween().tween_property(_root_2d, "modulate:a", 1.0, 0.18)


## True while the flat screen is the one being shown (a desktop run).
func shows_2d() -> bool:
	return _layer != null


## The bar of the flat screen, as the menu draws its progress: a rounded pill in the
## theme's track and fill, a slow sheen crossing the fill, the theme's red when the load failed.
class Bar2D extends Control:
	var panel: LoadingPanel = null
	# Made once and recoloured, not two new boxes a frame (it is redrawn every frame).
	var _track := StyleBoxFlat.new()
	var _fill := StyleBoxFlat.new()

	func _init() -> void:
		for box: StyleBoxFlat in [_track, _fill]:
			box.anti_aliasing = true

	func _draw() -> void:
		if panel == null:
			return
		var h := size.y
		var r := int(h * 0.5)
		_track.bg_color = panel._tones["track"]
		_track.set_corner_radius_all(r)
		draw_style_box(_track, Rect2(Vector2.ZERO, size))
		var shown := 1.0 if panel._load_failed else panel._progress
		if shown <= 0.0:
			return
		var w := maxf(size.x * shown, h)
		_fill.bg_color = panel._tones["bad"] if panel._load_failed else panel._tones["fill"]
		_fill.set_corner_radius_all(r)
		draw_style_box(_fill, Rect2(0, 0, w, h))
		if panel._load_failed:
			return
		# The sheen: a soft lighter band crossing the fill every two and a half seconds.
		var t := fmod(Time.get_ticks_msec() / 1000.0 * 0.4, 1.0)
		var at := t * (w + 80.0) - 40.0
		for i in 12:
			var off := (float(i) - 5.5) * 4.0
			var x := at + off
			if x < r or x > w - r:
				continue
			var k := exp(-pow(off / 14.0, 2.0)) * 0.18
			draw_rect(Rect2(x, 1, 4, h - 2), Color(1, 1, 1, k))
