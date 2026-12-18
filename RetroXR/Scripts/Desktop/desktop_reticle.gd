## DesktopReticle — centered crosshair overlay for desktop (non-VR) mode.
##
## Draws a small crosshair at the screen centre to indicate where the
## XRToolsDesktopFunctionPointer ray is aimed.  Automatically hides itself
## when the viewport is running in XR mode (headset connected).
extends Control

## How full the hold-to-grab ring around the crosshair is, 0 (hidden) to 1. Set through the
## "desktop_reticle" group by DesktopPickup while a long grab is being held.
var _hold: float = 0.0
## A pointing hand instead of the crosshair, its fingertip on the centre: the crosshair is on a touch surface, where
## a click is a finger or the stylus on the glass. Set through the group by DesktopPickup (set_touch_hand).
var _touch_hand := false
const SYMBOL_FONT := preload("res://fonts/SymbolsNerdFont-Regular.ttf")
## Font Awesome's hand-pointer (the link cursor), in the shipped Nerd Font.
const HAND_GLYPH := 0xF25A
const HAND_SIZE := 36
## Where the index fingertip is in the glyph's box, as a share of its width and of its ascent from the top
## (measured off the drawn glyph: the finger stands left of centre).
const HAND_TIP := Vector2(0.39, 0.06)


func _ready() -> void:
	add_to_group("desktop_reticle")
	# Anchor to screen centre, 32×32 px hotspot
	anchor_left   = 0.5
	anchor_top    = 0.5
	anchor_right  = 0.5
	anchor_bottom = 0.5
	offset_left   = -32.0
	offset_top    = -32.0
	offset_right  = 32.0
	offset_bottom = 32.0
	mouse_filter  = Control.MOUSE_FILTER_IGNORE

	# Hide when VR is active (use_xr is set true by xr_init.gd)
	visible = not get_viewport().use_xr


func _process(_delta: float) -> void:
	# Also while a held device has the keyboard (F3 / Scroll Lock, "controller mode"): the
	# player is playing it, and the crosshair would sit in front of its screen.
	# A PC holding the keyboard and mouse hides it too -- but shows it while the exit ring fills round it.
	var capturing := ScrollLockCapture.any_active_hiding_reticle() or KeyboardCapture.any_on()
	var want := not get_viewport().use_xr and (not capturing or KeyboardCapture.exit_progress() > 0.0)
	if want != visible:
		visible = want


func _draw() -> void:
	var c  := size * 0.5
	var col := Color(1.0, 1.0, 1.0, 0.85)
	if _touch_hand:
		_draw_hand(c)
		_draw_ring(c)
		return
	var gap := 4.0
	var arm := 7.0
	var t   := 1.5

	# Four arms with a centre gap
	draw_line(c + Vector2(-arm - gap, 0), c + Vector2(-gap, 0), col, t)
	draw_line(c + Vector2( gap,       0), c + Vector2( arm + gap, 0), col, t)
	draw_line(c + Vector2(0, -arm - gap), c + Vector2(0, -gap),       col, t)
	draw_line(c + Vector2(0,  gap),       c + Vector2(0,  arm + gap), col, t)

	# Centre dot
	draw_circle(c, 1.5, col)

	_draw_ring(c)


## The pointing hand, its fingertip on `c`: white with a dark outline so it reads on any screen.
func _draw_hand(c: Vector2) -> void:
	var glyph := String.chr(HAND_GLYPH)
	var box := SYMBOL_FONT.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, HAND_SIZE)
	var ascent := SYMBOL_FONT.get_ascent(HAND_SIZE)
	# draw_string's position is the baseline's left end; put the fingertip on the centre.
	var at := c - Vector2(box.x * HAND_TIP.x, ascent * HAND_TIP.y - ascent)
	draw_string_outline(SYMBOL_FONT, at, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, HAND_SIZE, 4, Color(0, 0, 0, 0.75))
	draw_string(SYMBOL_FONT, at, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, HAND_SIZE, Color(1, 1, 1, 0.95))


func _draw_ring(c: Vector2) -> void:
	# The hold-to-grab ring: a faint track, and the share filled so far, clockwise from the top.
	if _hold > 0.0:
		var radius := 22.0
		draw_arc(c, radius, 0.0, TAU, 64, Color(1, 1, 1, 0.3), 4.0, true)
		draw_arc(c, radius, -PI * 0.5, -PI * 0.5 + TAU * _hold, 64, Color(0.55, 0.85, 1.0, 1.0), 5.0, true)


## Fill the ring around the crosshair: 0 hides it, 1 is a full circle.
func set_hold_progress(p: float) -> void:
	var clamped := clampf(p, 0.0, 1.0)
	if is_equal_approx(clamped, _hold):
		return
	_hold = clamped
	queue_redraw()


func get_hold_progress() -> float:
	return _hold


## The crosshair a pointing hand (on a touch surface) or not.
func set_touch_hand(on: bool) -> void:
	if on == _touch_hand:
		return
	_touch_hand = on
	queue_redraw()


func is_touch_hand() -> bool:
	return _touch_hand
