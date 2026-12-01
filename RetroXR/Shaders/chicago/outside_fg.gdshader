// The towers nearest us: their own piece of the render (`rect` of the panorama) on their own proxy, cut to
// their outline by the render's coverage, so they slide against the city behind as the head moves.
shader_type spatial;
render_mode unshaded, cull_disabled, alpha_to_coverage;

#include "res://Shaders/starlight/tonemap.gdshaderinc"
#include "res://Shaders/chicago/storm.gdshaderinc"

uniform sampler2D pano : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 rect;          // u0, v0, u1, v1 of the panorama
uniform vec2 pano_px = vec2(4096.0, 1400.0);

varying vec3 lpos;

void vertex() {
	lpos = (to_local * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 rel = lpos - proj_p;
	float dist = length(rel);
	vec2 uv = pano_uv(rel / dist);
	vec2 fuv = (uv - rect.xy) / (rect.zw - rect.xy);
	vec4 t = texture(pano, fuv);
	float inside = step(0.0, fuv.x) * step(fuv.x, 1.0) * step(0.0, fuv.y) * step(fuv.y, 1.0);
	ALBEDO = room_tonemap(storm(t.rgb * light_range, uv, dist) * exposure);
	ALPHA = t.a * inside;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = fuv * pano_px;
}
