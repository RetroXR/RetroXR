## CartBodyTile — one cartridge body on the hold card, as a picture of the body.
##
## The Body row named each body ("Type A (groove)", "Game Boy Color (clear)")
## and left the player to know what the name looks like. A tile shows it: the
## cartridge itself, this ROM's label on it, in that body and in the shell
## chosen so far, drawn as the menu's own tiles are (MenuThumbBaker's light and
## camera), its name under it.
##
## The cartridge stands in a small world of the tile's own and is drawn ONCE
## each time it changes (`redraw`, UPDATE_ONCE): a color being mixed repaints
## the cartridge that is already there (RetroCartridge.reshell) and asks for one
## more frame, so the picture follows the sliders and costs nothing between.
## Never UPDATE_ALWAYS. The world is made when the first thing arrives: a tile
## still waiting for one is a plate and a name.
##
## The other held cards' choices (a console's colors, a cord's regions) are the
## same tile with a picture made elsewhere: the spawn token's own, the one its
## menu tile wears (picture(), show_texture(), plain()).
##
## It is a Button whose `text` is the body's name, as ShellSwatch's is its
## shell's: found by its text, drawn here (the caption is a Label of its own,
## which can wrap and trim).
class_name CartBodyTile
extends Button

## In the menu's logical pixels. The picture is drawn at twice that, the scale
## the card is shown at.
const WIDTH := 112.0
const PICTURE := 92.0
const CAPTION := 36.0
const PAD := 6.0
const PIXELS := 184
const RADIUS := 10
const RING := 3.0

var _viewport: SubViewport = null
var _camera: Camera3D = null
var _stage: Node3D = null
var _thing: Node3D = null
var _kind := "cartridge"
var _picture: TextureRect = null
var _caption: Label = null


## `group` makes it one choice of several; without one it is a picture only
## (a system with one body), which takes no press.
static func create(p_name: String, group: ButtonGroup = null) -> CartBodyTile:
	var t := CartBodyTile.new()
	t.say(p_name)
	if group != null:
		t.toggle_mode = true
		t.button_group = group
	else:
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _init() -> void:
	custom_minimum_size = Vector2(WIDTH, PAD + PICTURE + CAPTION)
	clip_text = true
	focus_mode = Control.FOCUS_NONE
	var none := StyleBoxEmpty.new()
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, none)
	for ink: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		add_theme_color_override(ink, Color(0, 0, 0, 0))
	_picture = TextureRect.new()
	_picture.name = "Picture"
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.position = Vector2((WIDTH - PICTURE) * 0.5, PAD)
	_picture.size = Vector2(PICTURE, PICTURE)
	add_child(_picture)
	_caption = Label.new()
	_caption.name = "Caption"
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.max_lines_visible = 2
	_caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_caption.add_theme_font_size_override("font_size", 13)
	_caption.add_theme_constant_override("line_spacing", -2)
	_caption.position = Vector2(PAD, PAD + PICTURE)
	_caption.size = Vector2(WIDTH - PAD * 2.0, CAPTION - 2.0)
	add_child(_caption)
	toggled.connect(func(_on: bool) -> void: _ink())
	_ink()


## The body's name: the button's text (never drawn), its caption and its hover.
func say(p_name: String) -> void:
	text = p_name
	tooltip_text = p_name
	_caption.text = p_name
	_caption.visible = not p_name.is_empty()


func _ink() -> void:
	_caption.add_theme_color_override("font_color",
		MenuTheme.color(&"text") if button_pressed else MenuTheme.color(&"text_soft"))
	queue_redraw()


## What stands on the tile now, or null.
func thing() -> Node3D:
	return _thing if is_instance_valid(_thing) else null


## Where a thing is stood for this tile's picture (MenuThumbBaker.stand_for_picture),
## made with the tile's world on first asking. Null out of the tree.
func stage() -> Node3D:
	if _stage != null:
		return _stage
	if not is_inside_tree():
		return null
	_viewport = SubViewport.new()
	_viewport.name = "BodyStage"
	_viewport.set_meta(CoverSlots.PREVIEW_VIEWPORT, true)
	_viewport.size = Vector2i(PIXELS, PIXELS)
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.gui_disable_input = true
	_viewport.positional_shadow_atlas_size = 0
	add_child(_viewport)
	var dressed := MenuThumbBaker.dress_stage(_viewport)
	_camera = dressed["camera"]
	_stage = dressed["stage"]
	return _stage


## `thing`, already standing on stage(), is what the tile shows from now on;
## the one before it is freed.
func show_thing(p_thing: Node3D, kind := "cartridge") -> void:
	if is_instance_valid(_thing) and _thing != p_thing:
		_thing.queue_free()
	_thing = p_thing
	_kind = kind
	if _picture.texture == null and _viewport != null:
		_picture.texture = _viewport.get_texture()
	redraw()


## The tile's picture, for a caller that fills it with a picture made elsewhere
## (a spawn token's baked one, SpawnMenuSpawnView._picture_choice) and not with a
## thing stood on stage().
func picture() -> TextureRect:
	return _picture


## What the tile shows until it has a picture, and for a thing no picture is made
## of: a square of the color it stands for (a console's plastic). Named "Blank",
## as a spawn tile's is, so whoever lands the picture puts it away.
func plain(color: Color) -> void:
	if color.a <= 0.0 or has_node("Blank"):
		return
	var blank := Panel.new()
	blank.name = "Blank"
	blank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blank.add_theme_stylebox_override("panel", MenuStyle.rounded(color, 8))
	var inset := PICTURE * 0.2
	blank.position = _picture.position + Vector2(inset, inset)
	blank.size = Vector2(PICTURE - inset * 2.0, PICTURE - inset * 2.0)
	blank.visible = _picture.texture == null
	add_child(blank)
	move_child(blank, 0)


## A picture made elsewhere, or null for none yet (plain() stays).
func show_texture(tex: Texture2D) -> void:
	_picture.texture = tex
	var blank := get_node_or_null("Blank") as Control
	if blank != null:
		blank.visible = tex == null


## Draw the thing once more: it changed (a new shell, its label arrived).
func redraw() -> void:
	if _viewport == null or not is_instance_valid(_thing):
		return
	MenuThumbBaker.frame_camera(_camera, _thing, _kind)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _draw() -> void:
	var whole := Rect2(Vector2.ZERO, size)
	var plate := StyleBoxFlat.new()
	plate.bg_color = MenuTheme.color(&"tile_hover") if button_pressed or is_hovered() else MenuTheme.color(&"tile")
	plate.set_corner_radius_all(RADIUS)
	draw_style_box(plate, whole)
	if button_pressed:
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.border_color = MenuTheme.color(&"text")
		ring.set_border_width_all(int(RING))
		ring.set_corner_radius_all(RADIUS)
		draw_style_box(ring, whole)
