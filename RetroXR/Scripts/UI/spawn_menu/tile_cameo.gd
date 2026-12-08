extends Node
## The robot gamer's rare cameo in one tile (MenuTileStage picks the moment, the
## cameo and the tile): a jet ski ride, a swing on a vine, a balloon ride..., played
## once and gone. Always BEHIND the tile's thing:
##   - its thing standing in its box: on a card across the back of the box, in the
##     little room dug past the thing (MenuTileStage.CAMEO_MARGIN);
##   - its picture showing: drawn just under the picture, so the picture covers it.
## The art is a sheet of whole-tile frames, COLS across (Tools/art/gen_robot_cameos.py,
## tile_cameo_variants.gd), cut to the tile's shape like a cover: a wide tile keeps
## the bottom, a tall one the middle (MenuTileStage.crop_for).

const Cameos := preload("res://Scripts/UI/spawn_menu/tile_cameo_variants.gd")
const CARD_SHADER := preload("res://Shaders/tile_cameo.gdshader")

signal finished

var _sheet: Texture2D = null
var _frames := 1
var _fps := 12.0
var _t := 0.0
var _frame := 0
## One of these shows it.
var _card: MeshInstance3D = null
var _material: ShaderMaterial = null
var _canvas: Control = null


## Cameo `info` (an entry of Cameos.ALL, its sheet loaded as `sheet`) on a card in a
## box, `z` its local depth there (the box is 1 by 1 by 1 locally), across a back
## `aspect` wide for its height.
static func in_box(info: Dictionary, sheet: Texture2D, box: Node3D, z: float, aspect: float,
		mesh: Mesh) -> Node:
	var made: Node = (load("res://Scripts/UI/spawn_menu/tile_cameo.gd") as GDScript).new()
	made.call(&"_take", info, sheet)
	var material := ShaderMaterial.new()
	material.shader = CARD_SHADER
	material.set_shader_parameter(&"sheet", sheet)
	material.set_shader_parameter(&"cols", int(Cameos.COLS))
	material.set_shader_parameter(&"cell", int(Cameos.SIZE))
	material.set_shader_parameter(&"crop", MenuTileStage.crop_for(aspect))
	var card := MeshInstance3D.new()
	card.name = "RobotCameo"
	card.mesh = mesh
	card.material_override = material
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.position = Vector3(0.0, 0.0, z)
	box.add_child(card)
	made.set(&"_card", card)
	made.set(&"_material", material)
	return made


## The same under `picture`, a Control: made as its sibling just before it, on its rect.
static func under(info: Dictionary, sheet: Texture2D, picture: Control) -> Node:
	var parent := picture.get_parent()
	if parent == null:
		return null
	var made: Node = (load("res://Scripts/UI/spawn_menu/tile_cameo.gd") as GDScript).new()
	made.call(&"_take", info, sheet)
	var canvas := Control.new()
	canvas.name = "RobotCameo"
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	canvas.clip_contents = true
	canvas.anchor_left = picture.anchor_left
	canvas.anchor_top = picture.anchor_top
	canvas.anchor_right = picture.anchor_right
	canvas.anchor_bottom = picture.anchor_bottom
	canvas.offset_left = picture.offset_left
	canvas.offset_top = picture.offset_top
	canvas.offset_right = picture.offset_right
	canvas.offset_bottom = picture.offset_bottom
	parent.add_child(canvas)
	parent.move_child(canvas, picture.get_index())
	canvas.draw.connect(made.call.bind(&"_draw_on", canvas))
	made.set(&"_canvas", canvas)
	return made


func _take(info: Dictionary, sheet: Texture2D) -> void:
	_sheet = sheet
	_frames = int(info["frames"])
	_fps = float(info["fps"])
	print("[TileCameo] the robot gamer: %s" % info["name"])


func _process(delta: float) -> void:
	# Its tile went (scrolled away and freed, or turned to another thing): so does it.
	if not is_instance_valid(_card) and not is_instance_valid(_canvas):
		_end()
		return
	_t += delta
	var frame := int(_t * _fps)
	if frame >= _frames:
		_end()
		return
	if frame == _frame:
		return
	_frame = frame
	if _material != null:
		_material.set_shader_parameter(&"frame", frame)
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


## Is it still where it was put: on a box (that box still shown) or under a picture (shown)?
func showing() -> bool:
	if is_instance_valid(_card):
		return _card.is_visible_in_tree()
	return is_instance_valid(_canvas) and _canvas.is_visible_in_tree()


func _end() -> void:
	if is_instance_valid(_card):
		_card.queue_free()
	if is_instance_valid(_canvas):
		_canvas.queue_free()
	_card = null
	_canvas = null
	finished.emit()
	queue_free()


func _exit_tree() -> void:
	if is_instance_valid(_card):
		_card.queue_free()
	if is_instance_valid(_canvas):
		_canvas.queue_free()


func _draw_on(canvas: Control) -> void:
	var size := canvas.size
	if _sheet == null or size.x <= 0.0 or size.y <= 0.0:
		return
	var cell := float(Cameos.SIZE)
	var cols := int(Cameos.COLS)
	var side := maxf(size.x, size.y)
	# Wide: the bottom of the art at the tile's bottom. Tall: centered across.
	var at := Vector2((size.x - side) * 0.5, size.y - side)
	var from := Vector2(float(_frame % cols), float(_frame / cols)) * cell
	canvas.draw_texture_rect_region(_sheet, Rect2(at, Vector2(side, side)), Rect2(from, Vector2(cell, cell)))
