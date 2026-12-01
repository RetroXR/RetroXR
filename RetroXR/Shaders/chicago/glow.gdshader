// A lamp's lens or shade: its color at the level its switch gives it.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

#include "res://Shaders/starlight/tonemap.gdshaderinc"

uniform vec3 color = vec3(1.0, 0.76, 0.5);
uniform float level = 1.0;

void fragment() {
	ALBEDO = room_tonemap(color * level);
}
