shader_type spatial;
render_mode unshaded;

// The tiling UV is worked out per FRAGMENT. Passed down from vertex() instead, the same shader took 3 ms more on a
// Quest 3 (bedroom-probe.md, "A furnished bedroom").

#include "res://Shaders/pbr_surface_common.gdshaderinc"
#include "res://Shaders/screen_glow.gdshaderinc"
uniform sampler2D lightmap : filter_linear, repeat_disable;
uniform vec3 gi_tint = vec3(1.0);

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_local_pos = VERTEX;
	v_local_normal = NORMAL;
}

void fragment() {
	vec3 l = texture(lightmap, UV2).rgb * 2.0;
	ALBEDO = shell_albedo(shell_uv()) * (l * l * gi_tint + screen_glow(v_world_pos, normalize(v_world_normal)));
}
