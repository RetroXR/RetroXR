shader_type spatial;
render_mode unshaded;

#include "res://Shaders/pbr_surface_common.gdshaderinc"
uniform sampler2D lightmap : filter_linear, repeat_disable;
uniform vec3 gi_tint = vec3(1.0);

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_local_pos = VERTEX;
	v_local_normal = NORMAL;
#ifndef FRAGMENT_UV
	UV = shell_uv();
#endif
}

void fragment() {
	vec3 l = texture(lightmap, UV2).rgb * 2.0;
#ifdef FRAGMENT_UV
	vec2 uv = shell_uv();
#else
	vec2 uv = UV;
#endif
	ALBEDO = shell_albedo(uv) * l * l * gi_tint;
}
