## DropdownPanel — a VRDropdown's option list as its own quad, floating a few
## centimetres in front of the panel that opened it.
##
## A 2D list inside a Viewport2Din3D has nowhere to go: expanding it grows its
## row, and overlaying it fights the sibling draw order. Its own quad has
## neither problem, and it matches the cartridge/core/tv options panels.
##
## Parented to the host Viewport2Din3D, so all placement is in that panel's
## local space and the popout follows the menu when it is grabbed or moved.
class_name DropdownPanel
extends Node3D

signal option_chosen(id: Variant)
## From a PriorityOptions2D card: every edit, and its ✕. That card stays open
## across edits, so the owner decides when it goes.
signal order_changed(order: Array[String])
signal close_requested

const VIEWPORT_2D_IN_3D := preload("res://addons/godot-xr-tools/objects/viewport_2d_in_3d.tscn")
const OPTIONS_2D := preload("res://Scenes/UI/dropdown_options_2d.tscn")
const PRIORITY_2D := preload("res://Scenes/UI/priority_options_2d.tscn")

## Metres in front of the host panel. Far enough to clear it without landing in
## a different focal plane from the menu behind it.
const Z_OFFSET := 0.035
## How far in front of the host THIS card stands: Z_OFFSET, unless its owner needs
## room behind it (a card whose choices stand 3D things in boxes behind its holes).
var z_offset := Z_OFFSET
const MAX_PANEL_PX_H := 620.0
const MIN_PANEL_PX_W := 320.0

var _viewport: XRToolsViewport2DIn3D = null
## What the card holds. OPTIONS_2D for a VRDropdown, PRIORITY_2D for a
## VRPriorityDropdown. Set before the first show or prewarm; never changed after.
var options_scene: PackedScene = OPTIONS_2D
var _ui: Control = null
var _host: XRToolsViewport2DIn3D = null
## Metres per host viewport pixel, so the popout matches the menu's scale.
var _m_per_px := 0.0005
## The popout's own curve, and the host's, which drives it.
var _curve: CurvedPanel = null
var _host_curve: CurvedPanel = null
## Last placement, in flat host-panel coordinates, so a curve step can re-place
## the card without recomputing the layout.
var _flat_at := Vector3.ZERO


## Whose list is showing, of the dropdowns that share this panel, and what hears its choice.
var _asker: Object = null
var _answer := Callable()


func _ready() -> void:
	visible = false


## The one popout every dropdown on `host` opens its list in: only one is ever open. Each had its own, a SubViewport,
## an arc mesh and a list apiece, and the spawn menu made 44 of them in the frame after it first opened (67 ms on a
## desktop, 2026-12-23).
static func shared_on(host: XRToolsViewport2DIn3D) -> DropdownPanel:
	var have := host.get_node_or_null("DropdownPopout") as DropdownPanel
	if have == null or have.is_queued_for_deletion():
		have = DropdownPanel.new()
		have.name = "DropdownPopout"
		host.add_child(have)
		print("[Dropdown] one list panel for every dropdown on %s" % host.name)
	return have


## `asker` is about to show its list here, and `chosen` takes what is picked from it.
func take(asker: Object, chosen: Callable) -> void:
	if _answer.is_valid() and option_chosen.is_connected(_answer):
		option_chosen.disconnect(_answer)
	# Another's list starts at its top, not where the last one was scrolled to.
	if _asker != asker and _ui is DropdownOptions2D:
		(_ui as DropdownOptions2D).to_top()
	_asker = asker
	_answer = chosen
	option_chosen.connect(chosen)


## Whether the list showing is `asker`'s.
func shows_for(asker: Object) -> bool:
	return visible and _asker == asker


## Put the list away if it is `asker`'s: a dropdown whose options change closes itself, with another's list open here.
func let_go(asker: Object) -> void:
	if _asker == asker:
		hide_panel()


## host        : the Viewport2Din3D the dropdown lives in
## toggle_rect : the toggle's rect in host viewport pixels
## options     : [[label, id, (Texture2D)], ...]
## density     : the host's pixels to one of its logical pixels (2 on the spawn menu, which is
##               drawn at twice its logical size). The list is laid out in logical pixels and
##               drawn at the same scale as the panel behind it; `font_size` and `row_px` are
##               logical. At 1 nothing is scaled, as before.
func show_for(host: XRToolsViewport2DIn3D, toggle_rect: Rect2, options: Array,
			  current_id: Variant, font: Font = null, columns: int = 1,
			  disabled: Array = [], density: float = 1.0, font_size: int = 22,
			  row_px: int = DropdownOptions2D.ROW_H) -> void:
	var ui := _ensure_ui() as DropdownOptions2D
	if ui == null:
		return
	ui.set_density(density)
	ui.list_rows = true
	var cols := maxi(1, columns)
	# No narrower than its toggle; wider only for an option that needs it. On an unscaled
	# panel a column keeps its old 300 pixels.
	var room := 2.0 * (DropdownOptions2D.PAD + ui.edge())
	var at_least := 300.0 if density <= 1.01 else maxf(120.0, (toggle_rect.size.x / density - room) / cols - 4.0)
	# Will it scroll? Only then does a column keep room for the bar.
	var tall := DropdownOptions2D.wanted_size(options.size(), cols, 0.0, row_px, ui.edge()).y
	var scrolls := density <= 1.01 or tall > MAX_PANEL_PX_H
	var want := DropdownOptions2D.wanted_size(options.size(), cols,
		DropdownOptions2D.column_px(options, font, font_size, at_least, scrolls), row_px, ui.edge())
	_size_to(host, toggle_rect, want * density, MAX_PANEL_PX_H * density)
	ui.row_height = row_px
	ui.set_title("")
	ui.set_options(options, current_id, font, font_size, columns, disabled)
	_place(host, toggle_rect, 6.0 * density)


## A card of ACTIONS rather than of choices: nothing is ticked, the rows are
## `row_px` tall with `font_size` text (in the host's viewport pixels, which
## are half a logical pixel on the spawn menu), and the card may be as tall as
## the host. `anchor` is what it opens in front of.
## options: [[label, id, (Texture2D), (variation)], ...]
func show_actions_for(host: XRToolsViewport2DIn3D, anchor: Rect2, title: String, options: Array,
		font: Font = null, font_size: int = 34, row_px: int = 88, disabled: Array = []) -> void:
	var ui := _ensure_ui() as DropdownOptions2D
	if ui == null:
		return
	ui.row_height = row_px
	var want := DropdownOptions2D.wanted_size(options.size(), 1,
		DropdownOptions2D.column_px(options, font, font_size), row_px)
	if not title.is_empty():
		# The title, and the gap under it: a pixel short and the list grows a scroll bar.
		want.y += DropdownOptions2D.TITLE_PX + 8
	ui.set_title(title, font_size)
	_size_to(host, anchor, want, host.viewport_size.y - 40.0)
	# Nothing is "the current one" on a card of actions.
	ui.set_options(options, &"__none__", font, font_size, 1, disabled)
	_place(host, anchor)


## The card's own UI, built now if it has not been: for a card whose owner
## fills it before it is shown (options_scene is that card's scene).
func card_ui() -> Control:
	return _ensure_ui()


## Show a card of `want` pixels CENTERED on `anchor` (host viewport pixels),
## kept inside the host panel: a card that is about the thing under it, not a
## list hung below a toggle. Called again whenever what it holds changes size.
func show_card_for(host: XRToolsViewport2DIn3D, anchor: Rect2, want: Vector2) -> void:
	if _ensure_ui() == null:
		return
	_size_to(host, Rect2(anchor.position, Vector2.ZERO), want, host.viewport_size.y - 40.0)
	var px := _viewport.viewport_size
	var vp := host.viewport_size
	var at := anchor.get_center()
	at.x = clampf(at.x, px.x * 0.5 + 8.0, maxf(px.x * 0.5 + 8.0, vp.x - px.x * 0.5 - 8.0))
	at.y = clampf(at.y, px.y * 0.5 + 8.0, maxf(px.y * 0.5 + 8.0, vp.y - px.y * 0.5 - 8.0))
	_flat_at = Vector3((at.x / vp.x - 0.5) * host.screen_size.x,
		-(at.y / vp.y - 0.5) * host.screen_size.y, z_offset)
	_host_curve = host.get_node_or_null("CurvedPanel") as CurvedPanel
	if _host_curve != null and not _host_curve.curve_changed.is_connected(_follow_host):
		_host_curve.curve_changed.connect(_follow_host)
	visible = true
	_follow_host()


## The multi-select, orderable card (options_scene must be PRIORITY_2D).
## items: [[code, name, glyph], ...]; order: the ticked codes, first first.
func show_priority_for(host: XRToolsViewport2DIn3D, toggle_rect: Rect2, title: String,
		items: Array, order: Array[String], font: Font = null) -> void:
	var ui := _ensure_ui() as PriorityOptions2D
	if ui == null:
		return
	var rows := PriorityOptions2D.with_unknown(items, order).size()
	_size_to(host, toggle_rect, PriorityOptions2D.wanted_size(rows))
	ui.set_items(title, items, order, font)
	_place(host, toggle_rect)


## Size the quad and its viewport for a card that wants `want` pixels.
func _size_to(host: XRToolsViewport2DIn3D, toggle_rect: Rect2, want: Vector2,
		max_px_h: float = MAX_PANEL_PX_H) -> void:
	_host = host
	if host.screen_size.x > 0.0 and host.viewport_size.x > 0.0:
		_m_per_px = host.screen_size.x / host.viewport_size.x
	# Set here rather than in _ensure_ui: prewarm() builds the viewport before
	# any host is known, so doing it there would leave the layer at its default.
	_viewport.collision_layer = host.collision_layer
	var px_w := maxf(maxf(toggle_rect.size.x, MIN_PANEL_PX_W), want.x)
	var px_h := minf(want.y, max_px_h)

	# Through with_flat_geometry: writing screen_size runs the addon's setter,
	# which assigns mesh.size — a property the arc's ArrayMesh does not have. Done
	# directly it throws on every open and, worse, aborts the setter before it
	# reaches the body's own screen_size, which is what maps a hit to a pixel.
	var resize := func() -> void:
		_viewport.viewport_size = Vector2(px_w, px_h)
		_viewport.screen_size = Vector2(px_w * _m_per_px, px_h * _m_per_px)
	if _curve != null:
		_curve.with_flat_geometry(resize)
	else:
		resize.call()


func _place(host: XRToolsViewport2DIn3D, toggle_rect: Rect2, gap: float = 6.0) -> void:
	var px := _viewport.viewport_size
	_flat_at = _local_for(host, toggle_rect, px.x, px.y, gap)
	_host_curve = host.get_node_or_null("CurvedPanel") as CurvedPanel
	if _host_curve != null and not _host_curve.curve_changed.is_connected(_follow_host):
		_host_curve.curve_changed.connect(_follow_host)
	visible = true
	_follow_host()


## Sit on the host's cylinder and bend to match it. Connected to the host's
## curve_changed, so this tracks the flat/curved animation frame by frame instead
## of snapping once it finishes.
func _follow_host() -> void:
	# The connection outlives the popout being dismissed, and rebuilding a mesh
	# nobody can see for every step of the host's tween is pure waste.
	if not visible:
		return
	if not is_instance_valid(_host_curve):
		position = _flat_at
		_arrive()
		if _curve != null:
			_curve.set_curved(false, false)
		return

	transform = _host_curve.surface_pose(_flat_at.x, _flat_at.y, z_offset)
	_arrive()
	if _curve == null:
		return

	# Concentric with the host, not merely bent by the same amount. The card
	# floats Z_OFFSET nearer the cylinder's axis than the screen does, so it needs
	# the smaller radius; give it the host's and its edges splay off the menu.
	var r := _host_curve.axis_radius()
	if r <= 0.0:
		_curve.set_curved(false, false)
	else:
		_curve.curve_radius = maxf(r - z_offset, 0.05)
		_curve.set_curved(true, false)


## The card is PUT where it is shown, never moved there: with physics
## interpolation on, a card opened over another game was drawn for a frame on
## its way from where it last stood (it slid in from the last tile's place).
func _arrive() -> void:
	if is_inside_tree():
		reset_physics_interpolation()
	# The menu may be drawn over the room: its card with it.
	MenuOnTop.refresh()


## Build the quad, its SubViewport, the arc mesh and the option scene now,
## while nothing is waiting on them. All of that otherwise happens inside the
## first show_for(), which is one frame's worth of scene instantiation on the
## first tap of any dropdown.
func prewarm() -> void:
	_ensure_ui()


## The card's own quad: what a MenuTileStage stands things behind.
func screen() -> XRToolsViewport2DIn3D:
	_ensure_ui()
	return _viewport


## Holes cut in the card (a rect drawn blend_disabled) show what stands behind
## them, by alpha scissor; otherwise the card is opaque, as every card was.
func set_see_through(on: bool) -> void:
	_ensure_ui()
	var mode := XRToolsViewport2DIn3D.TransparancyMode.SCISSOR if on 		else XRToolsViewport2DIn3D.TransparancyMode.OPAQUE
	if _viewport.transparent != mode:
		_viewport.transparent = mode
		print("[Dropdown] %s: see-through %s, %.3f m in front of its panel" % [name, on, z_offset])


func hide_panel() -> void:
	visible = false


## Place the popout just under the toggle, clamped so it cannot hang off the
## host panel, and flipped above the toggle when there is no room below.
func _local_for(host: XRToolsViewport2DIn3D, toggle_rect: Rect2,
				px_w: float, px_h: float, gap: float = 6.0) -> Vector3:
	var vp := host.viewport_size

	var x_px := toggle_rect.position.x + toggle_rect.size.x * 0.5
	var top_px := toggle_rect.position.y + toggle_rect.size.y + gap
	if top_px + px_h > vp.y:
		top_px = toggle_rect.position.y - gap - px_h
	top_px = clampf(top_px, 0.0, maxf(0.0, vp.y - px_h))
	x_px = clampf(x_px, px_w * 0.5, maxf(px_w * 0.5, vp.x - px_w * 0.5))

	var y_px := top_px + px_h * 0.5
	# Viewport pixels are +Y down from the top-left; the quad is centred, +Y up.
	return Vector3(
		(x_px / vp.x - 0.5) * host.screen_size.x,
		-(y_px / vp.y - 0.5) * host.screen_size.y,
		z_offset)


func _ensure_ui() -> Control:
	if is_instance_valid(_ui):
		return _ui

	if _viewport == null:
		# Must be instanced from the addon scene: the SubViewport, mesh and
		# collision body are scene children, so .new() yields a bare Node3D.
		_viewport = VIEWPORT_2D_IN_3D.instantiate() as XRToolsViewport2DIn3D
		_viewport.name = "DropdownViewport"
		_viewport.update_mode = XRToolsViewport2DIn3D.UpdateMode.UPDATE_ALWAYS
		# Opaque and unshaded: the card fills its own quad, so alpha blending
		# only lets the list behind bleed through, and scene lighting would make
		# it read dimmer than the panel it sits on.
		_viewport.transparent = XRToolsViewport2DIn3D.TransparancyMode.OPAQUE
		# Unshaded, like the host: a lit card over an unshaded menu reads as a
		# darker cut-out floating on it rather than part of the same surface.
		_viewport.unshaded = true
		add_child(_viewport)

		# Its own arc, so the card bends with the menu instead of hanging off it
		# as a flat rectangle turned to the tangent. No toggle and no resize grip:
		# it follows the host's, and a second set of controls on a popout would be
		# both meaningless and in the way.
		_curve = CurvedPanel.new()
		_curve.name = "CurvedPanel"
		_curve.show_controls = false
		_curve.follow_prefs = false
		# Driven by the host's tween, one step at a time — a tween of its own would
		# race that one and lag behind it.
		_curve.animate_seconds = 0.0
		_viewport.add_child(_curve)

	# Must go through the `scene` property: that is what instantiates the UI
	# into the SubViewport and binds its texture to the quad's material.
	# Adding a Control to the SubViewport directly renders nothing.
	_viewport.scene = options_scene
	_ui = _viewport.get_scene_instance() as Control
	if _ui is DropdownOptions2D:
		(_ui as DropdownOptions2D).option_chosen.connect(func(id: Variant) -> void:
			hide_panel()
			option_chosen.emit(id)
		)
	elif _ui is PriorityOptions2D:
		var prio := _ui as PriorityOptions2D
		prio.order_changed.connect(func(order: Array[String]) -> void:
			order_changed.emit(order))
		prio.close_requested.connect(func() -> void: close_requested.emit())
	return _ui
