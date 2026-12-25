// The storefront glass at night: the only blended layer over the lot.
//
// It never reads the screen. What it draws over the outside: a faint reflection of the room (a Cycles
// panorama of it per light state, box-projected onto the room's walls so it stays put as the head moves),
// raindrops that come and go, beads running down their trails, and the vinyl lettering, whose back faces the
// room. Fresnel: 4% straight on, most of it at a glance along the glass.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

#include "res://Shaders/starlight/tonemap.gdshaderinc"

uniform sampler2D decal_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D rain_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D streak_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D reflect_tex : source_color, filter_linear, repeat_enable;
uniform mat4 to_local;
uniform vec3 box_min;
uniform vec3 box_max;
uniform vec3 reflect_q;
uniform float light_range = 4.0;
uniform float exposure = 1.0;
uniform float rain = 1.0;           // 0: a dry night (starlight_set.gd set_room_option)
uniform float decal_light = 0.08;   // how lit the lettering's back is: set with the light state

varying vec3 lpos;
varying vec3 lcam;

void vertex() {
	lpos = (to_local * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lcam = (to_local * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

vec3 room_reflection(vec3 p, vec3 r) {
	// box projection: where the reflected ray leaves the room, seen from the point the panorama was taken at
	vec3 t1 = (box_max - p) / r;
	vec3 t2 = (box_min - p) / r;
	vec3 tf = max(t1, t2);
	float t = min(min(tf.x, tf.y), tf.z);
	vec3 d = normalize(p + r * max(t, 0.0) - reflect_q);
	// the panorama looks into the room (-Z) and its longitude grows toward the camera's left (-X)
	float lon = atan(-d.x, -d.z);
	float lat = asin(clamp(d.y, -1.0, 1.0));
	vec2 uv = vec2(0.5 - lon / 6.2831853, 0.5 - lat / 3.1415927);
	return texture(reflect_tex, uv).rgb * light_range;
}

void fragment() {
	vec2 g = lpos.xy;                       // meters on the glass: x along, y up
	float t = TIME;
	// the storefront is under the canopy: what reaches it is blown spray, a scatter of drops and a few runs
	vec4 d1 = texture(rain_tex, g * 0.55);
	vec4 d2 = texture(rain_tex, g * 0.9 + vec2(0.37, 0.11));
	// each drop is there for a while and gone for a while, on its own phase
	float on1 = step(fract(d1.a + t * 0.045), 0.28) * d1.b * rain;
	float on2 = step(fract(d2.a + t * 0.06), 0.18) * d2.b * rain;
	vec4 s = texture(streak_tex, vec2(g.x * 0.3, g.y * 0.16));
	float bead = s.r * smoothstep(0.0, 0.25, fract(s.g * 4.0 + t * 0.35)) * (1.0 - smoothstep(0.25, 0.32, fract(s.g * 4.0 + t * 0.35)));
	bead *= rain;
	float trail = s.r * 0.12 * rain;
	vec2 bump = (d1.rg - 0.5) * on1 + (d2.rg - 0.5) * on2 * 0.7;
	vec3 n = normalize(vec3(bump * 0.7, -1.0));             // the glass faces the room (-Z)
	vec3 v = normalize(lpos - lcam);
	if (dot(v, n) > 0.0) {
		n = -n;
	}
	float cosv = clamp(-dot(v, n), 0.0, 1.0);
	float fres = 0.04 + 0.96 * pow(1.0 - cosv, 5.0);
	vec3 refl = room_reflection(lpos, reflect(v, n));
	float wet = clamp(on1 + on2 * 0.8 + bead + trail, 0.0, 1.0);
	vec3 col = refl;
	float a = clamp(fres * 0.85 + wet * 0.07, 0.0, 0.9);
	vec4 dec = texture(decal_tex, UV);
	col = mix(col, dec.rgb * decal_light, dec.a);
	a = max(a, dec.a * 0.95);
	ALBEDO = room_tonemap(col * exposure);
	ALPHA = a;
}
