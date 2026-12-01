// The balconies' glass rails: nearly clear, crusted with snow along the bottom and under the top rail.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

#include "res://Shaders/starlight/tonemap.gdshaderinc"

uniform sampler2D frost_tex : filter_linear_mipmap, repeat_enable;
uniform mat4 to_local;
uniform vec3 frost_light = vec3(0.08, 0.09, 0.12);
uniform float storey = 3.1;
uniform float exposure = 1.0;

varying vec3 lpos;

void vertex() {
	lpos = (to_local * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float h = mod(lpos.y + storey * 40.0, storey);       // height over its own floor
	vec4 f = texture(frost_tex, vec2(lpos.x + lpos.z, lpos.y) * 1.3);
	float crust = (1.0 - smoothstep(0.10, 0.26 + f.b * 0.30, h)) + smoothstep(0.90, 1.04, h) * 0.5;
	crust = clamp(crust * (0.45 + f.r * 0.9) + f.g * 0.25, 0.0, 1.0);
	ALBEDO = room_tonemap(mix(vec3(0.01, 0.012, 0.016), frost_light, crust) * exposure);
	ALPHA = 0.07 + crust * 0.75;
}
