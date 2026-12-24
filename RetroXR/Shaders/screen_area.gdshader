// A panel that lights itself, on a layer of its own (ScreenLayer): see the include.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

#include "res://Shaders/screen_area.gdshaderinc"

void fragment() {
	ALBEDO = screen_area(UV);
}
