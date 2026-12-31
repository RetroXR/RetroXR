## TvOsd — the set's on-screen display: the corner banner and the volume bar.
##
## The volume bar is drawn the way a 90s set drew it (the user's reference: a Trinitron-era OSD): a green
## "Volume" over one tall bar per step reached and a dot for each step still to go, low on the picture.
## The composited copy is a Control drawn into OSDViewport (VolumeBar, made here, so the .tscn is untouched);
## VolOSDText stays in the scene, hidden, and the Label3D fallback says the same in green text.
##
## A child of the RetroTV it serves, created unconditionally in _init, in the same
## shape as TvResize and TvFit.
##
## The text lives in two places: a 2D Label rendered into OSDViewport (composited
## INSIDE the CRT/VHS shaders so the OSD curves and scanlines with the picture)
## and the legacy OSDLabel Label3D used as a fallback when no shader owns the
## screen. route() picks the right one every frame, from RetroTV._process.
##
## The two tokens are what make a timed message cancellable: every show bumps its
## token, and a pending timer only acts if the token it captured is still current.
## Clearing a bar therefore means bumping the token as well as blanking the text —
## blanking alone leaves an armed timer that blanks it again later.
##
## show_osd / show_osd_timed / hide_osd stay on RetroTV and forward here: the DVD
## and VCR call them on whatever they are cabled to, unguarded, and speaker_pair.gd
## implements the same three names to absorb that.
class_name TvOsd
extends Node

## The set this draws on. The labels and the viewport are its children.
var _tv: RetroTV = null

# Long OSD messages (e.g. "AUDIO: English (Dolby Digital 5.1)" from the DVD/VHS
# track cycling) would otherwise overflow past the edge of the screen at the
# base font size. Short messages ("PLAY", "MUTE", "POWER"...) stay full-size;
# anything past OSD_FIT_CHARS scales down (never below the min) to fit.
const OSD_FIT_CHARS := 10
const OSD_BASE_FONT_SIZE_3D := 64
const OSD_MIN_FONT_SIZE_3D := 24
const OSD_BASE_FONT_SIZE_2D := 44
const OSD_MIN_FONT_SIZE_2D := 18

# One segment per volume step, so the bar has exactly the granularity the keys do.
const VOL_OSD_SEGMENTS := 20
# The margin the bar keeps at each end, as a fraction of the picture width. The
# CRT stage samples the OSD through crt_warp, which pulls the outer few percent
# of the texture off past the curved glass.
const VOL_OSD_SIDE_MARGIN := 0.055
# A ceiling only. The bar is a fixed cell count, so on a normal 4:3 picture the
# solved size lands well under this; the clamp is there so a freak narrow
# viewport can't ask for a 300 px font.
const VOL_OSD_MAX_FONT_SIZE := 128

# The Trinitron-era green, and the bar's place on the picture (fractions of the OSD viewport).
const VOL_OSD_GREEN := Color(0.42, 1.0, 0.28)
const VOL_OSD_WORD_BASELINE := 0.70
const VOL_OSD_BAR_TOP := 0.735
const VOL_OSD_BAR_HEIGHT := 0.12

var _osd_token: int = 0
var _vol_osd_token: int = 0
var _vol_bar: _VolumeBar = null

# What the last route() saw, so an idle OSD on unchanged glass costs nothing.
var _routed: bool = false
var _routed_active: bool = false
var _routed_mat: Material = null


## The five OSD nodes are handed over once, rather than reached for on every
## draw. They live in the set's .tscn — this helper cannot declare them — but it
## is the only thing that ever touches them, so it should hold them.
var _label: Label3D = null
var _vol_label: Label3D = null
var _viewport: SubViewport = null
var _text_2d: Label = null
var _vol_text_2d: Label = null


const Guide := preload("res://Scripts/Objects/tv/tv_guide.gd")
var guide: Guide
var _guide_sprite: Sprite3D


func setup(tv: RetroTV, label: Label3D, vol_label: Label3D, viewport: SubViewport,
		text_2d: Label, vol_text_2d: Label) -> void:
	_tv = tv
	_label = label
	_vol_label = vol_label
	_viewport = viewport
	_text_2d = text_2d
	_vol_text_2d = vol_text_2d
	_vol_text_2d.visible = false
	_vol_label.modulate = VOL_OSD_GREEN
	_vol_bar = _VolumeBar.new()
	_vol_bar.name = "VolumeBar"
	_vol_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vol_bar.segments = VOL_OSD_SEGMENTS
	_vol_bar.visible = false
	_viewport.add_child(_vol_bar)
	guide = Guide.new()
	guide.hide()
	_viewport.add_child(guide)
	guide.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func update_guide() -> void:
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	route()


func close_guide() -> void:
	if guide != null and guide.visible:
		guide.hide()
		update_guide()


## A plain screen material has no OSD sampler. Use the same viewport on the glass.
func _route_guide_sprite(show_sprite: bool) -> void:
	if show_sprite and _guide_sprite == null:
		_guide_sprite = Sprite3D.new()
		_guide_sprite.texture = _viewport.get_texture()
		_guide_sprite.pixel_size = 1.0
		_guide_sprite.position.z = _label.position.z
		_tv.screen_mesh().add_child(_guide_sprite)
	if _guide_sprite != null:
		_guide_sprite.visible = show_sprite
		if show_sprite:
			var bounds := _tv.screen_mesh().mesh.get_aabb()
			_guide_sprite.scale = Vector3(bounds.size.x / _viewport.size.x,
				bounds.size.y / _viewport.size.y, 1.0)


## Show a persistent OSD message (stays until replaced or hidden).
func show_text(text: String) -> void:
	_osd_token += 1
	_set_osd_text(text)


## Show an OSD message that auto-hides after `seconds` (unless superseded).
func show_text_timed(text: String, seconds: float) -> void:
	_osd_token += 1
	var tok := _osd_token
	_set_osd_text(text)
	get_tree().create_timer(seconds).timeout.connect(func():
		if tok == _osd_token:
			clear()
	)


## Clear the OSD.
func clear() -> void:
	_osd_token += 1
	_set_osd_text("")


func _fit_osd_font_size(text: String, base_size: int, min_size: int) -> int:
	var length := text.length()
	if length <= OSD_FIT_CHARS:
		return base_size
	return maxi(min_size, int(base_size * OSD_FIT_CHARS / float(length)))


func _set_osd_text(text: String) -> void:
	_label.text = text
	_label.font_size = _fit_osd_font_size(text, OSD_BASE_FONT_SIZE_3D, OSD_MIN_FONT_SIZE_3D)
	_text_2d.text = text
	_text_2d.add_theme_font_size_override(
			"font_size", _fit_osd_font_size(text, OSD_BASE_FONT_SIZE_2D, OSD_MIN_FONT_SIZE_2D))
	_refresh_osd_texture(text)


## Volume-bars OSD (low on the picture, like an old set): Volume ||||||······
## Independent of the corner OSD; auto-hides after 2 s.
func show_volume() -> void:
	_vol_osd_token += 1
	var tok := _vol_osd_token
	var filled := roundi(_tv.volume() * VOL_OSD_SEGMENTS)
	var text := "Volume " + "|".repeat(filled) + "·".repeat(VOL_OSD_SEGMENTS - filled)
	_vol_bar.filled = filled
	_set_vol_osd_text(text)
	get_tree().create_timer(2.0).timeout.connect(func():
		if tok == _vol_osd_token:
			clear_volume()
	)


## Take the bar down now, cancelling any pending auto-hide with it.
func clear_volume() -> void:
	_vol_osd_token += 1
	_set_vol_osd_text("")


## Solve the font size that makes `text` span `avail` units wide, measuring the
## real font rather than assuming a cell width (the mono family resolves
## differently per platform — Consolas on Windows, Droid Sans Mono on Quest).
## `unit` is the world size of one font pixel (1.0 for a 2D label). Returns 0
## when there is nothing to measure, meaning "leave the size as it is".
func _fit_font_size_to_width(font: Font, text: String, avail: float, unit: float) -> int:
	if font == null or text.is_empty() or avail <= 0.0 or unit <= 0.0:
		return 0
	const PROBE := 64
	var probe_w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, PROBE).x
	if probe_w <= 0.0:
		return 0
	return clampi(int(PROBE * (avail / unit) / probe_w), 8, VOL_OSD_MAX_FONT_SIZE)


# The bar is as wide as the picture, the way a real set draws it. Both copies
# size themselves from the space they actually have — the viewport's width for
# the composited one, the screen quad's own extent for the Label3D fallback —
# so a shell with a different tube gets a bar that still spans it.
func _set_vol_osd_text(text: String) -> void:
	_vol_bar.visible = text != ""
	_vol_bar.queue_redraw()
	_vol_label.text = text
	var size_3d := _fit_font_size_to_width(_vol_label.font,
			text, _vol_osd_label_width(), _vol_label.pixel_size)
	if size_3d > 0:
		_vol_label.font_size = size_3d
	_vol_text_2d.text = text
	var size_2d := _fit_font_size_to_width(_vol_text_2d.get_theme_font("font"),
			text, _vol_osd_text_2d_width(), 1.0)
	if size_2d > 0:
		_vol_text_2d.add_theme_font_size_override("font_size", size_2d)
	_refresh_osd_texture(text)


## The composited copy fills its own rect, which the tscn insets from the
## viewport edge. Before the first layout pass that rect is still empty, so fall
## back to the inset the constant describes.
func _vol_osd_text_2d_width() -> float:
	var w := _vol_text_2d.size.x
	if w > 0.0:
		return w
	return _viewport.size.x * (1.0 - 2.0 * VOL_OSD_SIDE_MARGIN)


## The Label3D runs rightward from its own origin, so its room is whatever lies
## between that origin and the far margin of the screen quad it hangs on.
func _vol_osd_label_width() -> float:
	if _tv.screen_mesh().mesh == null:
		return 0.0
	var quad_w := _tv.screen_mesh().mesh.get_aabb().size.x
	return quad_w * (0.5 - VOL_OSD_SIDE_MARGIN) - _vol_label.position.x


func _refresh_osd_texture(text: String) -> void:
	# One-shot re-render of the OSD texture (skipped headless — no GPU).
	if text != "" and DisplayServer.get_name() != "headless":
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	route()


## Whether there is anything of the OSD's on the glass.
func showing() -> bool:
	return _label.text != "" or _vol_label.text != "" or guide.visible


## Route the OSD to the screen shader when one is active (our CRT wrapper or
## the VCR's VHS material), else to the fallback Label3Ds. Both the corner OSD
## and the volume bars share the same OSD viewport texture.
func route() -> void:
	var main_active := _label.text != ""
	var vol_active := _vol_label.text != ""
	var mat := _tv.screen_mesh().get_surface_override_material(0)
	# Idle on the same glass as last time: every write below would be a repeat.
	var active := main_active or vol_active or guide.visible
	if not active and _routed and not _routed_active and mat == _routed_mat:
		return
	_routed = true
	_routed_active = active
	_routed_mat = mat
	var sm: ShaderMaterial = null
	if mat is ShaderMaterial:
		var candidate := mat as ShaderMaterial
		if candidate == _tv.display()._crt_material or RetroTV.is_display_shader(candidate.shader):
			sm = candidate
	_route_guide_sprite(guide.visible and sm == null)
	if sm != null:
		sm.set_shader_parameter("osd_tex", _viewport.get_texture())
		sm.set_shader_parameter("osd_enabled", active)
		_label.visible = false
		_vol_label.visible = false
	else:
		_label.visible = main_active and not guide.visible
		_vol_label.visible = vol_active and not guide.visible


## The composited volume bar: "Volume" in green over `filled` tall bars and a dot per step left, sized from the
## viewport so any tube's OSD gets the same proportions.
class _VolumeBar extends Control:
	var segments: int = 10
	var filled: int = 0

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 0.0 or h <= 0.0:
			return
		var left := w * TvOsd.VOL_OSD_SIDE_MARGIN
		var span := w - 2.0 * left
		var slot := span / float(segments)
		var font := ThemeDB.fallback_font
		var fsize := int(h * 0.085)
		draw_string(font, Vector2(left, h * TvOsd.VOL_OSD_WORD_BASELINE), "Volume", HORIZONTAL_ALIGNMENT_LEFT, -1,
				fsize, TvOsd.VOL_OSD_GREEN)
		var top := h * TvOsd.VOL_OSD_BAR_TOP
		var bar_h := h * TvOsd.VOL_OSD_BAR_HEIGHT
		var bar_w := slot * 0.66
		for i in segments:
			var x := left + i * slot
			if i < filled:
				draw_rect(Rect2(x, top, bar_w, bar_h), TvOsd.VOL_OSD_GREEN)
			else:
				draw_circle(Vector2(x + bar_w / 2.0, top + bar_h / 2.0), slot * 0.21, TvOsd.VOL_OSD_GREEN)
