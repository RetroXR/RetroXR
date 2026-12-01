// The tower's other balconies: their light was baked into their corners (the square root of L / light_range).
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

#include "res://Shaders/starlight/tonemap.gdshaderinc"

uniform float light_range = 4.0;
uniform float exposure = 1.0;

void fragment() {
	vec3 l = COLOR.rgb * COLOR.rgb * light_range;
	ALBEDO = room_tonemap(l * exposure);
}
