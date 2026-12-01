// The city behind the near towers: one Cycles render taken from the balcony, projected by direction onto a
// proxy pushed out to the depth the render saw, so the park lies below and the skyline stands far off.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://Shaders/starlight/tonemap.gdshaderinc"
#include "res://Shaders/chicago/storm.gdshaderinc"

uniform sampler2D pano : source_color, filter_linear_mipmap, repeat_disable;

varying vec3 lpos;

void vertex() {
	lpos = (to_local * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 rel = lpos - proj_p;
	float dist = length(rel);
	vec2 uv = pano_uv(rel / dist);
	vec3 col = texture(pano, uv).rgb * light_range;
	ALBEDO = room_tonemap(storm(col, uv, dist) * exposure);
}
