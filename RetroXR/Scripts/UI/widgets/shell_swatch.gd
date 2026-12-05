## ShellSwatch — one choice of cartridge shell on the hold card: a square of its plastic.
##
## The card listed every shell as a bar across it, painted in the color and
## wearing its name: fourteen bars for an N64 cartridge, a card taller than the
## menu, and SPAWN below the fold. A swatch is the color alone, in a wrapping
## row of them, and says what the name cannot: a two-tone shell is its two
## halves, a clear one has the lighter edge of see-through plastic, a
## metal-flake one its flakes. The name is read beside the "Shell" heading
## while a swatch is pointed at or chosen (`name_on`).
##
## It is a Button and its `text` IS its name, so what finds a choice by its text
## (the suites, a screen reader) still does; the text is not drawn (its ink is
## clear, and `clip_text` keeps a long name from widening the square).
##
## AUTO is "from the ROM" and CUSTOM the player's own mix: a ring of hues round
## the color mixed so far.
class_name ShellSwatch
extends Button

enum Kind { COLOR, AUTO, CUSTOM }

## The control's side in the menu's logical pixels; the plastic is drawn inside
## the room the chosen ring takes.
const SIDE := 56.0
const RADIUS := 9
const RING := 3.0
const RING_GAP := 2.0
const HUE_STEPS := 48
const HUE_BAND := 7.0
## A metal-flake swatch's flakes: where each is, as fractions of the square, and
## how bright (a flake glints by how it lies). Fine and uneven, as glitter is;
## six even dots read as the face of a die.
const FLAKES: Array[Vector3] = [Vector3(0.16, 0.20, 0.9), Vector3(0.41, 0.13, 0.5), Vector3(0.68, 0.19, 0.8),
		Vector3(0.86, 0.33, 0.45), Vector3(0.29, 0.38, 0.6), Vector3(0.55, 0.36, 0.95),
		Vector3(0.12, 0.55, 0.5), Vector3(0.74, 0.52, 0.7), Vector3(0.38, 0.62, 0.85),
		Vector3(0.88, 0.70, 0.9), Vector3(0.22, 0.80, 0.75), Vector3(0.58, 0.78, 0.5),
		Vector3(0.44, 0.88, 0.65), Vector3(0.76, 0.87, 0.55)]
const FLAKE_RADIUS := 0.9

var kind := Kind.COLOR
var color := Color.GRAY:
	set(v):
		color = v
		queue_redraw()
## A two-tone shell's back half; clear (alpha 0) on a shell of one color.
var back := Color(0, 0, 0, 0):
	set(v):
		back = v
		queue_redraw()
## Clear plastic, and metal flakes in it or in a solid one.
var see_through := false:
	set(v):
		see_through = v
		queue_redraw()
var flakes := false:
	set(v):
		flakes = v
		queue_redraw()

## The label the swatch reads its name out on, and the meta that label keeps
## the chosen swatch's name in.
const CHOSEN_NAME := &"chosen"
var _readout: Label = null


static func create(p_name: String, p_color: Color, group: ButtonGroup, p_kind := Kind.COLOR) -> ShellSwatch:
	var s := ShellSwatch.new()
	s.kind = p_kind
	s.color = p_color
	s.say(p_name)
	s.toggle_mode = true
	s.button_group = group
	return s


## One of a palette's presets; `palette` finds a two-tone shell's halves.
static func of_preset(preset: CartridgeShellPreset, palette: CartridgeShellPalette,
		group: ButtonGroup) -> ShellSwatch:
	var front := palette.find(preset.front) if preset.is_two_tone() else preset
	var rear := palette.find(preset.back) if preset.is_two_tone() else null
	var shown := front if front != null else preset
	var s := create(preset.display_name, shown.color, group)
	if rear != null:
		s.back = Color(rear.color, 1.0)
	s.see_through = shown.opacity < 1.0 or shown.color.a < 1.0
	s.flakes = shown.finish == CartridgeShellPreset.Finish.METAL_FLAKE
	return s


func _init() -> void:
	custom_minimum_size = Vector2(SIDE, SIDE)
	clip_text = true
	focus_mode = Control.FOCUS_NONE
	# Drawn here, all of it: no plate of the theme's, and the name in clear ink.
	var none := StyleBoxEmpty.new()
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, none)
	for ink: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		add_theme_color_override(ink, Color(0, 0, 0, 0))
	toggled.connect(_on_toggled)
	mouse_entered.connect(_on_pointed.bind(true))
	mouse_exited.connect(_on_pointed.bind(false))


## The swatch's name: its text (never drawn) and what a mouse's hover shows. The
## readout follows a chosen swatch whose name changes (a color being mixed).
func say(p_name: String) -> void:
	text = p_name
	tooltip_text = p_name
	if button_pressed:
		_read_out(true)


## Say the name on `readout` while the swatch is pointed at, and for as long as
## it is the choice: the label goes back to the chosen one's name (its
## CHOSEN_NAME meta) when the pointer leaves. Its own methods, not lambdas
## holding the two nodes: those were called with both freed as the card closed.
func name_on(readout: Label) -> void:
	_readout = readout
	if button_pressed:
		_read_out(true)


func _on_toggled(on: bool) -> void:
	queue_redraw()
	if on:
		_read_out(true)


func _on_pointed(at: bool) -> void:
	if not is_instance_valid(_readout):
		return
	_readout.text = text if at else str(_readout.get_meta(CHOSEN_NAME, ""))


func _read_out(as_chosen: bool) -> void:
	if not is_instance_valid(_readout):
		return
	if as_chosen:
		_readout.set_meta(CHOSEN_NAME, text)
	_readout.text = text


func _draw() -> void:
	var inset := RING + RING_GAP
	var box := Rect2(Vector2.ZERO, size).grow(-inset)
	if box.size.x <= 0.0 or box.size.y <= 0.0:
		return
	match kind:
		Kind.AUTO:
			_plate(box, MenuTheme.color(&"surface_raised"))
			var font := get_theme_default_font()
			var px := 13
			var word := "AUTO"
			var w := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			draw_string(font, box.position + Vector2((box.size.x - w) * 0.5,
				box.size.y * 0.5 + font.get_ascent(px) * 0.5 - 1.0), word,
				HORIZONTAL_ALIGNMENT_LEFT, -1, px, MenuTheme.color(&"text"))
		Kind.CUSTOM:
			_hue_ring(box)
		_:
			if back.a > 0.0:
				var half := box.size.x * 0.5
				_plate(Rect2(box.position, Vector2(half, box.size.y)), Color(color, 1.0), true, false)
				_plate(Rect2(box.position + Vector2(half, 0), Vector2(box.size.x - half, box.size.y)),
					back, false, true)
			else:
				_plate(box, Color(color, 1.0))
			if see_through:
				# The lighter edge clear plastic has where its wall is seen through.
				_outline(box.grow(-4.0), Color(1, 1, 1, 0.38), 2.0, RADIUS - 4)
			if flakes:
				for flake: Vector3 in FLAKES:
					draw_circle(box.position + Vector2(flake.x, flake.y) * box.size, FLAKE_RADIUS,
						Color(1, 1, 1, flake.z), true, -1.0, true)
	if kind != Kind.CUSTOM:
		# A hairline, so a black shell still has an edge on a dark card.
		_outline(box, MenuTheme.color(&"separator"), 1.0, RADIUS)
	if button_pressed:
		_outline(Rect2(Vector2.ZERO, size), MenuTheme.color(&"text"), RING, RADIUS + int(inset))
		if kind == Kind.COLOR:
			_tick(box)
	elif is_hovered():
		_outline(Rect2(Vector2.ZERO, size), MenuTheme.color(&"text_dim"), RING, RADIUS + int(inset))


func _plate(rect: Rect2, fill: Color, round_left := true, round_right := true) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.corner_radius_top_left = RADIUS if round_left else 0
	s.corner_radius_bottom_left = RADIUS if round_left else 0
	s.corner_radius_top_right = RADIUS if round_right else 0
	s.corner_radius_bottom_right = RADIUS if round_right else 0
	draw_style_box(s, rect)


func _outline(rect: Rect2, ink: Color, width: float, radius: int) -> void:
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.border_color = ink
	s.set_border_width_all(int(ceil(width)))
	s.set_corner_radius_all(maxi(radius, 0))
	draw_style_box(s, rect)


## The chosen mark: light with a dark edge, so it reads on any plastic and on
## both halves of a two-tone shell.
func _tick(box: Rect2) -> void:
	var c := box.get_center()
	var u := box.size.x / 46.0
	var pts := PackedVector2Array([c + Vector2(-9, 0) * u, c + Vector2(-3, 7) * u, c + Vector2(10, -7) * u])
	draw_polyline(pts, Color(0, 0, 0, 0.6), 6.0 * u, true)
	draw_polyline(pts, Color.WHITE, 3.0 * u, true)


## A ring of every hue round the color mixed so far.
func _hue_ring(box: Rect2) -> void:
	var c := box.get_center()
	var outer := box.size.x * 0.5
	var inner := outer - HUE_BAND
	for i in HUE_STEPS:
		var a0 := TAU * i / HUE_STEPS
		var a1 := TAU * (i + 1.03) / HUE_STEPS
		var d0 := Vector2.from_angle(a0)
		var d1 := Vector2.from_angle(a1)
		draw_colored_polygon(PackedVector2Array([c + d0 * inner, c + d0 * outer, c + d1 * outer, c + d1 * inner]),
			Color.from_hsv(float(i) / HUE_STEPS, 0.85, 1.0))
	draw_circle(c, inner - 3.0, Color(color, 1.0))
