## TileSceneBackdrop: a tile's little world drawn flat, under its picture.
##
## A tile shows its baked picture until its thing has been built and stands in
## its box (MenuTileStage), and the picture is the thing on nothing. This puts
## the world the box will hold under it, layer on layer, moving as the box's
## cards do, so the tile does not go from the menu's gray to a park in spring
## the moment the thing arrives. MenuTileStage makes one under the picture the
## first time it needs it (MenuTileStage._backdrop_under) and shows it only while
## the picture shows.
extends Control

const TileScenes := preload("res://Scripts/UI/spawn_menu/tile_scene_variants.gd")
const LAYER_SHADER := preload("res://Shaders/tile_scene_layer_2d.gdshader")
const NODE_NAME := "SceneBackdrop"

var scene := -1


func show_scene(index: int) -> void:
	if index == scene:
		return
	scene = index
	for child: Node in get_children():
		child.queue_free()
	if index < 0 or index >= TileScenes.ALL.size():
		return
	for layer: Dictionary in TileScenes.ALL[index]["layers"]:
		var card := ColorRect.new()
		card.name = str(layer["name"])
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.set_anchors_preset(Control.PRESET_FULL_RECT)
		var mat := ShaderMaterial.new()
		mat.shader = LAYER_SHADER
		mat.set_shader_parameter(&"sheet", load(str(layer["sheet"])))
		mat.set_shader_parameter(&"frames", int(layer["frames"]))
		mat.set_shader_parameter(&"cycle_s", float(layer["cycle_s"]))
		mat.set_shader_parameter(&"loop_s", TileScenes.LOOP_S)
		mat.set_shader_parameter(&"cell", Vector2i(TileScenes.SIZE, TileScenes.SIZE))
		mat.set_shader_parameter(&"rows", layer["rows"])
		mat.set_shader_parameter(&"scroll", layer["scroll"])
		card.material = mat
		add_child(card)
	_crop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_crop()


func _crop() -> void:
	if size.y <= 0.0:
		return
	var crop := MenuTileStage.crop_for(size.x / size.y)
	for card: Node in get_children():
		var shown := card as ColorRect
		if shown != null and shown.material != null:
			(shown.material as ShaderMaterial).set_shader_parameter(&"crop", crop)
