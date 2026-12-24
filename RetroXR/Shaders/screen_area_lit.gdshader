// A panel the room lights, on a layer of its own (ScreenLayer): see the include. The
// gloss is screen_pixel_aa_lit's.
shader_type spatial;
render_mode cull_disabled, fog_disabled;

#include "res://Shaders/screen_area.gdshaderinc"

void fragment() {
	ALBEDO = screen_area(UV);
	ROUGHNESS = 0.4;
	SPECULAR = 0.5;
}
