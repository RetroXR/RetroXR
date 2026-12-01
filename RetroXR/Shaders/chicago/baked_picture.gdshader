// The tower's own face: one baked picture, lit windows and all.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

#include "res://Shaders/starlight/tonemap.gdshaderinc"

uniform sampler2D baked : source_color, filter_linear_mipmap, repeat_disable;
uniform float light_range = 4.0;
uniform float exposure = 1.0;

void fragment() {
	ALBEDO = room_tonemap(texture(baked, UV).rgb * light_range * exposure);
}
