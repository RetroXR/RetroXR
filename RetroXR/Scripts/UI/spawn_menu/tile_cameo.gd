extends Control
## The robot gamer's rare cameo over one tile (MenuTileStage picks the moment and
## the tile): a jet ski ride along the bottom, a swing across on a vine, played
## once and gone. The art is a strip of whole-tile frames (Tools/art/gen_robot_cameos.py,
## tile_cameo_variants.gd), drawn over the tile's hole or picture, cut to its
## rect like a cover: a wide tile keeps the bottom, where the water is, a tall
## one the middle. It lies on the panel, so it is the same in a headset as on a
## screen; the thing goes on in its box behind it.

const Cameos := preload("res://Scripts/UI/spawn_menu/tile_cameo_variants.gd")
const NODE_NAME := "RobotCameo"

signal finished

var _sheet: Texture2D = null
var _frames := 1
var _fps := 12.0
var _t := 0.0
var _frame := -1


## Plays cameo `index` of Cameos.ALL (any of them for -1) over `over`, a Control
## whose rect it takes: made as `over`'s next sibling, so it draws after it.
static func play(over: Control, index := -1) -> Control:
	var parent := over.get_parent()
	if parent == null or Cameos.ALL.is_empty():
		return null
	var old := parent.get_node_or_null(NODE_NAME)
	if old != null:
		old.free()
	var made: Control = (load("res://Scripts/UI/spawn_menu/tile_cameo.gd") as GDScript).new()
	var info: Dictionary = Cameos.ALL[index if index >= 0 else randi() % Cameos.ALL.size()]
	made.name = NODE_NAME
	made.set(&"_sheet", load(str(info["sheet"])))
	made.set(&"_frames", int(info["frames"]))
	made.set(&"_fps", float(info["fps"]))
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	made.clip_contents = true
	made.anchor_left = over.anchor_left
	made.anchor_top = over.anchor_top
	made.anchor_right = over.anchor_right
	made.anchor_bottom = over.anchor_bottom
	made.offset_left = over.offset_left
	made.offset_top = over.offset_top
	made.offset_right = over.offset_right
	made.offset_bottom = over.offset_bottom
	parent.add_child(made)
	parent.move_child(made, over.get_index() + 1)
	print("[TileCameo] the robot gamer: %s" % info["name"])
	return made


func _process(delta: float) -> void:
	_t += delta
	var frame := int(_t * _fps)
	if frame >= _frames:
		finished.emit()
		queue_free()
		return
	if frame != _frame:
		_frame = frame
		queue_redraw()


func _draw() -> void:
	if _sheet == null or _frame < 0 or size.x <= 0.0 or size.y <= 0.0:
		return
	var cell := float(Cameos.SIZE)
	var side := maxf(size.x, size.y)
	# Wide: the bottom of the art at the tile's bottom. Tall: centered across.
	var at := Vector2((size.x - side) * 0.5, size.y - side)
	draw_texture_rect_region(_sheet, Rect2(at, Vector2(side, side)),
		Rect2(_frame * cell, 0.0, cell, cell))
