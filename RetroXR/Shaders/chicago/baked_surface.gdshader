// Every lit surface of the apartment: its own tiled texture times the light baked into the shared lightmap.
// Unshaded, two fetches (a third while light comes through the bedroom's door, doorway.gdshaderinc), no light loop. The lightmap stores srgb(L / light_range); the range comes with the
// light state, so a dark room keeps its precision.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

#include "res://Shaders/starlight/tonemap.gdshaderinc"
#include "res://Shaders/starlight/finish.gdshaderinc"
#include "res://Shaders/chicago/doorway.gdshaderinc"
#include "res://Shaders/screen_glow_wall.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D light_tex : source_color, filter_linear, repeat_disable;
uniform float light_range = 4.0;
uniform float exposure = 1.0;

void vertex() {
	finish_uv = finish_lay(UV, VERTEX, NORMAL);
#ifdef SCREEN_GLOW
	glow_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	glow_facing = MODEL_NORMAL_MATRIX * NORMAL;
#endif
}

void fragment() {
	vec3 a = texture(albedo_tex, finish_uv).rgb * tint;
	vec3 light = texture(light_tex, UV2).rgb * light_range + doorway_light(UV2);
#ifdef SCREEN_GLOW
	light += wall_glow(glow_at, normalize(glow_facing)) / exposure;
#endif
	ALBEDO = room_tonemap(a * light * exposure);
}
