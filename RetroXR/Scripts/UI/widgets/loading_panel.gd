## LoadingPanel — the loading screen itself, with nothing around it.
##
## Split out of LoadingRig so the same panel can cover a room that is ALREADY in
## the tree. The rig owns a WorldEnvironment and a fallback camera and therefore
## has to leave before the incoming scene enters; this has neither, so it can hang
## in front of a live room while that room's objects are still being built. That
## gap — the room visible, its contents still arriving — is the whole reason this
## exists.
##
## Two things move independently and the split is deliberate. `Screen` is PLACED in
## front of the player and stays there until they have turned well away from it: a
## card that swims after the head stops dead with every frame the load holds up, and
## one that stands still has nothing to stop. `Curtain` is parented straight to the
## camera and so is FULLY head-locked: anything that lags a head turn shows a sliver
## of the room it is supposed to be hiding.
##
## Where the headset can, the card itself is shown on a layer of its own, which goes on
## moving while the game is stuck (LoadingCardLayer); `Screen` is then hidden, and is
## still what says where everything on the card stands.
##
## On a DESKTOP (not in a headset) the same screen is a flat 2D one: a CanvasLayer over the
## picture, centred, with its own curtain, instead of a quad standing in the world with
## perspective and a yaw that follows the camera. The 3D nodes stay (the rig, the overlay and
## the tests drive them) but are hidden there. A headset keeps the 3D panel: there is no screen
## to lay a layer on, only a world.
class_name LoadingPanel
extends Node3D


## The card is placed again once the head has been turned this far from it for this long: past the card's own edge
## (20 degrees), and not for a glance.
const PLACE_AGAIN_DEG := 40.0
const PLACE_AGAIN_S := 0.35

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
## Where the card stands, in the player's origin, and whether that has been settled.
var _place := Transform3D.IDENTITY
var _placed: bool = false
var _away_s: float = 0.0
## Where everything is on the card, for the layer's picture. Empty when something has moved.
var _card_layout: Dictionary = {}
## When the card last went up, on the clock the layer's thread reads.
var _up_ms: int = 0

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
var _c_frame: Control = null

# The robot gamer on the card's top edge, as pixel art: one of several scenes (playing on a CRT,
# a handheld in a beanbag, VR, a split-screen couch, records, a VHS, magazines), picked at random
# once per launch. Tools/art/gen_loading_gamer.py makes the sheets and the list. A scene may have
# an intro that plays once each time the card goes up; the rest loops for as long as it is up
# (the card goes the moment loading finishes).
const GamerVariants := preload("res://Scripts/UI/widgets/loading_gamer_variants.gd")
const GAMER_SHADER := "res://Shaders/loading_sprite.gdshader"
## The scene this launch shows, an index into GamerVariants.ALL: picked on first use.
static var _gamer_pick := -1
## A probe's switch: show this scene by name instead of a random one ("" for random).
static var gamer_variant := ""
## Two of the card's pixels to one of the art's: 25 mm in the headset, 2 px of the flat screen.
const GAMER_SCALE := 2
## How far in from the card's rounded corners the scene stays, in the card's pixels.
const GAMER_EDGE_MARGIN := 24
## Where along the card's top edge the scene sits, 0 as far left as it goes to 1 as far right:
## picked at random with the scene, once per launch. A probe may set it (negative: random).
static var gamer_slide := -1.0
## One pixel of the card's layout in the headset (its rhythm is laid out in flat-screen pixels).
const CARD_PIXEL_M := 0.0125
var _gamer_3d: MeshInstance3D = null
var _gamer_material: ShaderMaterial = null
var _gamer_2d: TextureRect = null
var _gamer_atlas: AtlasTexture = null
var _gamer_last_frame: int = -1
var _gamer: Dictionary = {}
## _animation_time when the card last went up: the intro counts from here.
var _gamer_t0: float = 0.0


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
	_build_gamer_3d()
	_apply_theme()
	_fit_detail(_detail_label != null and not _detail_label.text.is_empty())
	if _use_2d():
		_build_2d()


func _ready() -> void:
	_ensure()
	visibility_changed.connect(_sync_layer_visibility)
	visibility_changed.connect(func() -> void:
		if visible:
			_restart_gamer()
		_refresh_card())
	if _following:
		_follow_player(0.0)
	var xr := XRServer.find_interface("OpenXR")
	if xr != null and xr.has_signal(&"pose_recentered"):
		xr.connect(&"pose_recentered", _place_again)
	_apply_progress()


func _process(delta: float) -> void:
	_animation_time += delta
	if _following:
		_follow_player(delta)
	_update_status_label()
	_update_gamer()
	_refresh_card()
	if _layer != null and _layer.visible:
		_fit_2d()
		_place_gamer_2d()
		_c_bar.queue_redraw()


## Track the player's head without touching the scene tree. This is what
## LoadingRig uses: there the panel stands in an empty world behind the rig's own
## dark WorldEnvironment, so nothing can show past the curtain.
func follow(camera: XRCamera3D, origin: Node3D) -> void:
	if not is_instance_valid(camera):
		return
	_player_camera = camera
	_player_origin = origin
	_following = true
	_place_again()
	if is_inside_tree():
		_follow_player(0.0)
		_refresh_card()


## Same, plus the curtain is reparented onto the camera so it is FULLY
## head-locked — the PerfHud pattern, where plain parenting costs nothing per
## frame and cannot lag. Only LoadingOverlay uses this, and only because it
## covers a room that is really there.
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
	LoadingCardLayer.let_go(self)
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


func _follow_player(delta: float) -> void:
	_ensure()
	if not is_instance_valid(_player_camera) or _screen == null:
		return
	var base := Transform3D.IDENTITY
	if is_instance_valid(_player_origin):
		base = _player_origin.global_transform
	var head := base.affine_inverse() * _player_camera.global_transform
	var yaw := head.basis.get_euler().y
	var away := absf(angle_difference(_place.basis.get_euler().y, yaw))
	_away_s = _away_s + delta if away > deg_to_rad(PLACE_AGAIN_DEG) else 0.0
	if not _placed or _away_s > PLACE_AGAIN_S:
		if _placed:
			print("[LoadingCard] placed again, the head is %d degrees from it" % roundi(rad_to_deg(away)))
		_place = Transform3D(Basis(Vector3.UP, yaw), Vector3(head.origin.x, 0.0, head.origin.z))
		# Until the headset knows where the head is, the card goes with whatever it says.
		_placed = _head_is_tracked()
		_away_s = 0.0
	var at := base * _place
	global_position = at.origin
	_screen.global_rotation = Vector3(0.0, at.basis.get_euler().y, 0.0)


func _place_again() -> void:
	_placed = false


static func _head_is_tracked() -> bool:
	var tracker := XRServer.get_tracker(&"head") as XRPositionalTracker
	if tracker == null:
		return true
	var pose := tracker.get_pose(&"default")
	return pose != null and pose.has_tracking_data


# ── The card on a layer of its own ────────────────────────────────────────────

## Hand the layer what the card says now, and hide the card in the room while the layer is showing it. Called with
## every change and not once a frame: the main thread may be held from the very next line on.
func _refresh_card() -> void:
	if _screen == null or _layer != null or not is_inside_tree():
		return
	var layered := false
	# A layer covers the menu, and a load that failed needs the menu.
	if is_visible_in_tree() and not _load_failed and is_instance_valid(_player_origin) and _player_origin.is_inside_tree():
		var cards := LoadingCardLayer.shared()
		if cards != null:
			layered = cards.hold(self, _player_origin,
				_player_origin.global_transform.affine_inverse() * _screen.global_transform, _card_state())
	else:
		LoadingCardLayer.let_go(self)
	_screen.visible = not layered


func on_layer() -> bool:
	return _screen != null and not _screen.visible


## What LoadingCardArt draws. A new Dictionary each time and nothing in it changed later: another thread reads it.
func _card_state() -> Dictionary:
	if _card_layout.is_empty():
		_card_layout = LoadingCardArt.layout_of(_screen)
	return {
		"layout": _card_layout, "tones": _tones, "font": _font_file(), "logo": LOGO, "gamer": _gamer, "up_ms": _up_ms,
		"title": _title_label.text, "status": _status_text, "percent": _percent_label.text,
		"detail": _detail_label.text, "progress": _progress,
	}


## The file the menu's font is, or null when it is not one.
static func _font_file() -> FontFile:
	var font := ui_font()
	while font is FontVariation:
		font = (font as FontVariation).base_font
	return font as FontFile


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
	_refresh_card()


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
	_refresh_card()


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
	_refresh_card()


## No detail: its row is taken out, so the card does not stand taller at the foot
## than at the head. In the headset the card is shortened by the row (44 of the
## rhythm's pixels, 12.5 mm each) and raised by half of it, the rest staying put.
const DETAIL_ROW_M := 0.55
const CARD_HEIGHT_M := 4.46
const CARD_WIDTH_M := 7.0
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
	mat.set_shader_parameter("card_size", Vector2(CARD_WIDTH_M, height))
	card.position.y = CARD_Y if shown else CARD_Y + DETAIL_ROW_M * 0.5
	_place_gamer_3d(card.position.y + height * 0.5)
	_card_layout = {}


func set_progress(value: float) -> void:
	if _load_failed:
		return
	# Threaded-loader progress should be monotonic, but individual dependency
	# reports can briefly move backwards. A loading bar must never do the same.
	_progress = maxf(_progress, clampf(value, 0.0, 1.0))
	_apply_progress()
	_refresh_card()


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
	_refresh_card()


## Back to a fresh screen, so one panel instance can serve a second show without
## inheriting the first one's bar position or error state.
func reset() -> void:
	_ensure()
	_load_failed = false
	_progress = 0.0
	_status_override = ""
	_last_percent = -1
	_progress_material.set_shader_parameter("failed", false)
	_restart_gamer()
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
	_c_frame = frame

	# The robot gamer, standing on the frame's top edge. Not in a container: it sits outside
	# the card, and _place_gamer_2d() puts it there every frame.
	if _gamer.is_empty():
		_gamer = _gamer_variant()
	var gpx: Vector2i = _gamer["size"]
	_gamer_atlas = AtlasTexture.new()
	_gamer_atlas.atlas = load(_gamer["sheet"])
	_gamer_atlas.region = Rect2(0, 0, gpx.x, gpx.y)
	_gamer_2d = TextureRect.new()
	_gamer_2d.name = "Gamer2D"
	_gamer_2d.texture = _gamer_atlas
	_gamer_2d.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_gamer_2d.stretch_mode = TextureRect.STRETCH_SCALE
	_gamer_2d.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_gamer_2d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_2d.add_child(_gamer_2d)
	_gamer_last_frame = -1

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


# ── The robot gamer ───────────────────────────────────────────────────────────

## The scene for this launch: the probe's choice if it made one, else one at random, kept for
## every loading screen until the app quits.
static func _gamer_variant() -> Dictionary:
	var all: Array = GamerVariants.ALL
	if not gamer_variant.is_empty():
		for v: Dictionary in all:
			if v["name"] == gamer_variant:
				return v
	if _gamer_pick < 0 or _gamer_pick >= all.size():
		_gamer_pick = randi() % all.size()
	return all[_gamer_pick]


## The scene's offset from the card's center, in the card's pixels: somewhere along the top edge,
## clear of the corners. card_w and scene_w in the same units.
static func _gamer_offset(card_w: float, scene_w: float) -> float:
	if gamer_slide < 0.0:
		gamer_slide = randf()
	var room := maxf(0.0, card_w * 0.5 - GAMER_EDGE_MARGIN - scene_w * 0.5)
	return lerpf(-room, room, clampf(gamer_slide, 0.0, 1.0))


## The headset's: a quad on the screen, its bottom row on the card's top edge.
func _build_gamer_3d() -> void:
	if _screen == null or _gamer_3d != null:
		return
	_gamer = _gamer_variant()
	var px: Vector2i = _gamer["size"]
	var quad := QuadMesh.new()
	quad.size = Vector2(px) * GAMER_SCALE * CARD_PIXEL_M
	_gamer_material = ShaderMaterial.new()
	_gamer_material.shader = load(GAMER_SHADER)
	_gamer_material.set_shader_parameter("sheet", load(_gamer["sheet"]))
	_gamer_material.set_shader_parameter("frames", int(_gamer["frames"]))
	_gamer_material.set_shader_parameter("frame_px", float(px.x))
	# Over the card (22) and with the logo and the bar (23-24): it overlaps neither.
	_gamer_material.render_priority = 24
	_gamer_3d = MeshInstance3D.new()
	_gamer_3d.name = "Gamer"
	_gamer_3d.mesh = quad
	_gamer_3d.material_override = _gamer_material
	_gamer_3d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_screen.add_child(_gamer_3d)
	_place_gamer_3d(CARD_Y + CARD_HEIGHT_M * 0.5)


## top: the card's top edge on the screen (it stays put when the detail row comes and goes).
func _place_gamer_3d(top: float) -> void:
	if _gamer_3d == null:
		return
	var size := (_gamer_3d.mesh as QuadMesh).size
	var card_w := CARD_WIDTH_M / CARD_PIXEL_M
	var x := _gamer_offset(card_w, size.x / CARD_PIXEL_M) * CARD_PIXEL_M
	_gamer_3d.position = Vector3(x, top + size.y * 0.5, -10.0)


## The intro once from when the card went up, then the loop.
func _gamer_frame() -> int:
	var n := int(_gamer["frames"])
	var intro := int(_gamer["loop_from"])
	var i := int((_animation_time - _gamer_t0) / float(_gamer["frame_s"]))
	return i if i < intro else intro + (i - intro) % (n - intro)


func _restart_gamer() -> void:
	_up_ms = Time.get_ticks_msec()
	_gamer_t0 = _animation_time
	_gamer_last_frame = -1


func _update_gamer() -> void:
	if _gamer.is_empty():
		return
	var f := _gamer_frame()
	if f == _gamer_last_frame:
		return
	_gamer_last_frame = f
	if _gamer_material != null:
		_gamer_material.set_shader_parameter("frame", f)
	if _gamer_atlas != null:
		var px: Vector2i = _gamer["size"]
		_gamer_atlas.region = Rect2(f * px.x, 0, px.x, px.y)


## The flat screen's, on the frame's top edge where the slide puts it. A whole number of screen pixels to an
## art pixel at every window size (the layer itself scales by any fraction), so it never shimmers.
func _place_gamer_2d() -> void:
	if _gamer_2d == null or _c_frame == null:
		return
	var k := _layer_scale
	var px := maxf(1.0, roundf(GAMER_SCALE * k))
	var size := Vector2(_gamer["size"] as Vector2i) * px / k
	var r := _c_frame.get_global_rect()
	var at := Vector2(r.get_center().x + _gamer_offset(r.size.x, size.x) - size.x * 0.5,
			r.position.y - size.y)
	_gamer_2d.position = (at * k).round() / k
	_gamer_2d.size = size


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
	# Made once and recolored, not two new boxes a frame (it is redrawn every frame).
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
