// The glass wall in the storm: the one blended layer over the view.
//
// It never reads the screen. Over the outside it draws a faint reflection of the room (a Cycles panorama of
// it per light state, box-projected onto the room's walls so it stays put as the head moves), frost climbing
// from the sill and hanging from the head, and flakes that hit the pane, cling and slide down. The pattern
// rides the pane's own UV (meters along and up), so the door's leaf carries its frost with it.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

#include "res://Shaders/starlight/tonemap.gdshaderinc"

uniform sampler2D frost_tex : filter_linear_mipmap, repeat_enable;      // R frost, G stuck flakes, B unevenness
uniform sampler2D reflect_tex : source_color, filter_linear, repeat_enable;
uniform mat4 to_local;
uniform vec3 box_min;
uniform vec3 box_max;
uniform vec3 reflect_q;
uniform float light_range = 4.0;
uniform float exposure = 1.0;
uniform vec3 frost_light = vec3(0.08, 0.09, 0.12);      // what lights the ice: set with the light state
uniform float sill = 0.14;
uniform float head = 2.44;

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
	return texture(reflect_tex, vec2(0.5 - lon / 6.2831853, 0.5 - lat / 3.1415927)).rgb * light_range;
}

void fragment() {
	vec2 g = vec2(UV.x, 1.0 - UV.y);        // meters on the pane: along, up
	vec4 f1 = texture(frost_tex, g * 0.9);
	vec4 f2 = texture(frost_tex, g * 2.3 + vec2(0.31, 0.17));
	float low = 1.0 - smoothstep(0.0, 0.30 + f1.b * 0.55, g.y - sill);
	float high = smoothstep(head - 0.18 - f1.b * 0.25, head, g.y) * 0.6;
	float frost = clamp((low + high) * (0.30 + f1.r * 0.95) * (0.55 + f2.r * 0.7), 0.0, 1.0);
	// a flake hits, clings a while, slides: each on its own phase
	vec4 s1 = texture(frost_tex, g * 1.7 + vec2(0.0, TIME * 0.010));
	float clinging = s1.g * step(fract(s1.b * 3.0 + TIME * 0.03), 0.42);
	float ice = clamp(frost * 0.85 + clinging * 0.7, 0.0, 1.0);
	vec3 n = vec3(0.0, 0.0, -1.0);          // the glass faces the room
	vec3 v = normalize(lpos - lcam);
	float outside = step(0.0, dot(v, n));   // looked at from the balcony
	n = mix(n, -n, outside);
	float cosv = clamp(-dot(v, n), 0.0, 1.0);
	float fres = 0.04 + 0.96 * pow(1.0 - cosv, 5.0);
	vec3 refl = room_reflection(lpos, reflect(v, n)) * mix(1.0, 0.3, outside);
	float a_ref = fres * 0.85 * (1.0 - ice);
	float a = ice * 0.78 + a_ref;
	vec3 col = (frost_light * ice * 0.78 + refl * a_ref) / max(a, 1e-4);
	ALBEDO = room_tonemap(col * exposure);
	ALPHA = clamp(a, 0.0, 0.92);
}
