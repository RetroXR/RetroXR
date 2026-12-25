// The desktop's version of baked_surface: the same baked look, darkened where a prop stands between a room light
// and the surface.
//
// The light is still all baked (EMISSION). The light loop adds only each light's shadow: arcade_set.gd pairs
// every shadowed light with a shadowless negative twin that reaches nothing but the shell's render layer, so on
// the shell a light and its twin cancel wherever the light is unblocked and leave minus the blocked light where
// it is not. fragment() works out the lights' unblocked total here itself (Godot's own falloff, from the
// uniforms arcade_set.gd keeps current), so what darkens the baked color is the fraction of the light here that
// is blocked, whatever the bake's scale. Gray, so a shadow keeps the room's hue. Never on a Quest: there the
// room keeps baked_surface's unshaded, two-fetch shape.
shader_type spatial;
render_mode cull_back, depth_draw_opaque, ambient_light_disabled, specular_disabled;

#include "res://Shaders/starlight/tonemap.gdshaderinc"
#include "res://Shaders/starlight/finish.gdshaderinc"
#include "res://Shaders/starlight/cove.gdshaderinc"

const int MAX_LIGHTS = 24;
const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D light_tex : source_color, filter_linear, repeat_disable;
uniform float light_range = 4.0;
uniform float glow = 0.0;
uniform float exposure = 1.0;
// How much of the baked color a fully blocked light takes away: 1 is all of it.
uniform float shadow_strength = 0.8;

uniform int light_count = 0;
// World position, and 1 / range (0: a directional light).
uniform vec4 light_pos[MAX_LIGHTS];
// The way the light shines, and the cosine of a spot's cone (-2: not a spot).
uniform vec4 light_dir[MAX_LIGHTS];
// Its luma times energy; 0 while it is switched off.
uniform float light_lum[MAX_LIGHTS];
uniform float cone_attenuation = 1.6;

void vertex() {
	finish_uv = finish_lay(UV, VERTEX, NORMAL);
	cove_at = VERTEX.y;
}

void fragment() {
	vec4 a = texture(albedo_tex, finish_uv);
	a.rgb = cove_over(a.rgb * tint, fwidth(cove_at));
	vec3 light = texture(light_tex, UV2).rgb * light_range;
	vec3 c = room_tonemap((a.rgb * light + a.rgb * a.a * glow) * exposure);
	EMISSION = c;

	// the same falloff scene_forward_lights_inc.glsl gives an omni or spot light, decay 1
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float total = 0.0;
	for (int i = 0; i < light_count; i++) {
		if (light_lum[i] <= 0.0) {
			continue;
		}
		vec3 l = -light_dir[i].xyz;
		float att = 1.0;
		if (light_pos[i].w > 0.0) {
			vec3 rel = light_pos[i].xyz - wp;
			float d = max(length(rel), 1e-4);
			l = rel / d;
			float nd = d * light_pos[i].w;
			nd *= nd;
			nd *= nd;
			nd = max(1.0 - nd, 0.0);
			att = nd * nd / d;
			float cone = light_dir[i].w;
			if (cone > -1.5) {
				float scos = max(dot(-l, light_dir[i].xyz), cone);
				float rim = max(1e-4, (1.0 - scos) / (1.0 - cone));
				att *= 1.0 - pow(rim, cone_attenuation);
			}
		}
		total += light_lum[i] * att * max(dot(wn, l), 0.0);
	}
	ALBEDO = c * shadow_strength / max(total, 0.01);
	METALLIC = 0.0;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	// Lambert, as Godot's own diffuse; LIGHT_COLOR carries a factor of PI (light_storage.cpp)
	float n = max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += vec3(dot(LIGHT_COLOR, LUMA) / PI * n * ATTENUATION);
}
