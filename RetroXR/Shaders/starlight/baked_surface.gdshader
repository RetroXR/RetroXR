// The room's every lit surface: its own tiled texture times the light baked into the shared lightmap.
//
// Unshaded, two fetches, no light loop: the shape RetroXR measured as the cheapest on a Quest 3
// (Tools/room/bake_shell_gi.gd). The lightmap stores srgb(L / light_range); source_color decodes it, the range
// scales it back. The texture's alpha marks fluorescent paint and carpet, which glows under the blacklights
// whatever else is switched on.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

#include "res://Shaders/starlight/tonemap.gdshaderinc"
#include "res://Shaders/starlight/finish.gdshaderinc"
#include "res://Shaders/starlight/cove.gdshaderinc"
#include "res://Shaders/screen_glow_wall.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D light_tex : source_color, filter_linear, repeat_disable;
uniform float light_range = 4.0;
uniform float glow = 0.0;
uniform float exposure = 1.0;

void vertex() {
	finish_uv = finish_lay(UV, VERTEX, NORMAL);
	cove_at = VERTEX.y;
#ifdef SCREEN_GLOW
	glow_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	glow_facing = MODEL_NORMAL_MATRIX * NORMAL;
#endif
}

void fragment() {
	vec4 a = texture(albedo_tex, finish_uv);
	a.rgb = cove_over(a.rgb * tint, fwidth(cove_at));
	vec3 light = texture(light_tex, UV2).rgb * light_range;
#ifdef SCREEN_GLOW
	light += wall_glow(glow_at, normalize(glow_facing)) / exposure;
#endif
	ALBEDO = room_tonemap((a.rgb * light + a.rgb * a.a * glow) * exposure);
}
