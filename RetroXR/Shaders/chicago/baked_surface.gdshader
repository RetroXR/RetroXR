// Every lit surface of the apartment: its own tiled texture times the light baked into the shared lightmap.
// Unshaded, two fetches, no light loop. The lightmap stores srgb(L / light_range); the range comes with the
// light state, so a dark room keeps its precision.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

#include "res://Shaders/starlight/tonemap.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D light_tex : source_color, filter_linear, repeat_disable;
uniform float light_range = 4.0;
uniform float exposure = 1.0;
// What the player has put on it (chicago_set.gd set_room_option): paint over the texture, or another one's tile size.
uniform vec3 tint : source_color = vec3(1.0);
uniform vec2 uv_scale = vec2(1.0);

void fragment() {
	vec3 a = texture(albedo_tex, UV * uv_scale).rgb * tint;
	vec3 light = texture(light_tex, UV2).rgb * light_range;
	ALBEDO = room_tonemap(a * light * exposure);
}
