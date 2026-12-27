## Which shaders draw an LCD whose core gives black on pure white, and what they are told: white becomes the bare glass.
## The model takes the two shaders in its _init and calls paint() from _apply_screen_params.
extends RefCounted

const GLOWING := preload("res://Shaders/segment_lcd.gdshader")
const LIT := preload("res://Shaders/segment_lcd_lit.gdshader")


## `glass` is what the panel wears with nothing running (_screen_off_material).
static func paint(mat: ShaderMaterial, glass: Material) -> void:
	var look := glass as StandardMaterial3D
	if look != null:
		mat.set_shader_parameter("glass", look.albedo_color)
		mat.set_shader_parameter("gloss", look.roughness)
