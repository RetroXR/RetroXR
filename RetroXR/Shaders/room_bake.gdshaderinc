// The room's baked light for a shader of its own (a magazine's page, a cable, a disc) on a headset, where no Light3D
// is drawn. PropLighting._bake_variant adds this and a call at the end of fragment(). The volume and the look of a
// surface are pbr_prop_unshaded's.

#include "res://Shaders/screen_glow.gdshaderinc"

uniform sampler3D gi_irr : filter_linear, repeat_disable;
uniform sampler3D gi_dir : filter_linear, repeat_disable;
uniform vec3 gi_min = vec3(0.0);
uniform vec3 gi_size = vec3(1.0);
uniform vec3 gi_tint = vec3(1.0);
uniform bool gi_unbounded = false;
uniform float gi_ahead = 0.0;

const float RB_WRAP = 0.12;
const float RB_FADE_METRES = 0.125;
const vec3 RB_OUTSIDE = vec3(0.1009, 0.0890, 0.0732);   // pbr_prop_unshaded's outside_light, linear
const float RB_ROOM_ALBEDO = 0.35;
const float RB_HIGHLIGHT_MAX = 3.0;

// Every name is prefixed: a parameter may not shadow a uniform of the shader this is put in.
// `rb_n` and `rb_v` in world space. `rb_specular` is Godot's (0.5 is 4% face on), `rb_back` its BACKLIGHT.
vec3 rb_lit(vec3 rb_albedo, vec3 rb_world, vec3 rb_n, vec3 rb_v, float rb_metal, float rb_rough, float rb_specular, vec3 rb_back) {
	vec3 rb_uvw = (rb_world - gi_min) / gi_size;
	vec3 rb_slack = clamp(min(rb_uvw, vec3(1.0) - rb_uvw) * gi_size / RB_FADE_METRES, vec3(0.0), vec3(1.0));
	float rb_inside = gi_unbounded ? 1.0 : min(min(rb_slack.x, rb_slack.y), rb_slack.z);
	vec3 rb_c = clamp(rb_uvw + rb_n * gi_ahead / gi_size, vec3(0.0), vec3(1.0));
	vec4 rb_dr = texture(gi_dir, rb_c);
	vec3 rb_l = normalize(rb_dr.rgb * 2.0 - 1.0);
	vec3 rb_irr = texture(gi_irr, rb_c).rgb * gi_tint;
	float rb_d = dot(rb_n, rb_l);
	float rb_ndl = clamp((rb_d + RB_WRAP) / (1.0 + RB_WRAP), 0.0, 1.0);
	float rb_nb = clamp(-rb_d, 0.0, 1.0);
	float rb_far_side = 1.0 - rb_dr.a * (1.0 - rb_nb) * smoothstep(0.0, 0.35, rb_nb);
	vec3 rb_light = mix(RB_OUTSIDE, rb_irr * (mix(rb_far_side, rb_ndl, rb_dr.a) + rb_back * rb_nb * rb_dr.a), rb_inside)
		+ screen_glow(rb_world, rb_n);
	vec3 rb_room = mix(RB_OUTSIDE, rb_irr, rb_inside);

	vec3 rb_r = reflect(-rb_v, rb_n);
	float rb_gloss = 1.0 - rb_rough;
	float rb_power = exp2(10.0 * rb_gloss + 1.0);
	float rb_lobe = pow(max(dot(rb_r, rb_l), 0.0), rb_power) * (rb_power + 2.0) * 0.125 * rb_dr.a;
	float rb_sky = mix(0.3, 1.6, smoothstep(-0.7, 0.8, rb_r.y));
	vec3 rb_mirrored = rb_room * (RB_ROOM_ALBEDO * rb_sky + min(rb_lobe, RB_HIGHLIGHT_MAX));
	float rb_edge = pow(1.0 - clamp(dot(rb_n, rb_v), 0.0, 1.0), 5.0);
	float rb_f0 = 0.08 * rb_specular;
	vec3 rb_plastic = mix(rb_albedo * rb_light, rb_mirrored, rb_f0 + (1.0 - rb_f0) * rb_edge * rb_gloss * rb_gloss);
	return mix(rb_plastic, mix(rb_albedo, vec3(1.0), rb_edge) * rb_mirrored, rb_metal);
}
