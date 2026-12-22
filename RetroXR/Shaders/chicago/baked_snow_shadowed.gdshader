// The desktop's baked_snow: the same snow (its color and relief worked out as baked_snow.gdshader does, keep the two
// alike), darkened where something the player brought stands between one of the room's lamps and it, the table and
// what is put on it above all (shadowed.gdshaderinc says how). Never on a Quest.
shader_type spatial;
render_mode cull_back, depth_draw_opaque, ambient_light_disabled, specular_disabled;

#include "res://Shaders/starlight/tonemap.gdshaderinc"
#include "res://Shaders/chicago/shadowed.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D light_tex : source_color, filter_linear, repeat_disable;
uniform float light_range = 4.0;
uniform float exposure = 1.0;
uniform float tile = 1.0;
uniform float relief = 1.0;
uniform float sparkle = 0.5;
uniform vec3 lamp_pos = vec3(0.4, 2.7, 3.85);
uniform vec3 lamp_pos2 = vec3(5.65, 2.7, 3.85);
uniform vec3 lamp_color = vec3(1.0, 0.86, 0.66);
uniform vec3 room_dir = vec3(0.0, 0.45, -1.0);
uniform float lamp = 0.0;
uniform float room = 0.0;
uniform float sky = 0.35;

varying vec3 lpos;
varying vec3 lnorm;
varying vec3 lcam;

void vertex() {
	lpos = VERTEX;
	lnorm = NORMAL;
	lcam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec2 uv = lpos.xz / tile;
	vec3 a = texture(albedo_tex, uv).rgb;
	vec3 r = texture(relief_tex, uv).rgb;
	vec3 g = normalize(lnorm);
	float level = smoothstep(0.55, 0.9, g.y);
	vec3 n = normalize(g + vec3(r.x * 2.0 - 1.0, 0.0, r.y * 2.0 - 1.0) * (relief * level));
	vec3 to_a = lamp_pos - lpos;
	vec3 to_b = lamp_pos2 - lpos;
	float da = dot(to_a, to_a);
	float db = dot(to_b, to_b);
	vec3 to_lamp = normalize(to_a / (da * da) + to_b / (db * db));
	vec3 l = to_lamp * lamp + normalize(room_dir) * room + vec3(0.0, sky, 0.0);
	float shade = clamp(dot(n, l) / max(dot(g, l), 0.05), 0.35, 1.8);
	vec3 light = texture(light_tex, UV2).rgb * light_range * shade;
	vec3 v = normalize(lcam - lpos);
	float glint = r.z * level * pow(max(dot(n, normalize(to_lamp + v)), 0.0), 48.0) * lamp * sparkle;
	vec3 c = room_tonemap((a * light + lamp_color * glint) * exposure);
	EMISSION = c;
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	ALBEDO = c * shadow_strength / max(shadow_total(wp, wn), 0.01);
	METALLIC = 0.0;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
