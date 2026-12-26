// The blizzard near the glass: a quad a flake, each at a place in its box (the mesh holds it), carried by the
// wind and wrapped back into the box, turned to the eye and drawn out along its own motion as a shutter would.
// Added over what is behind: no sorting, no depth written.
// Added, by a premultiplied blend at alpha 0: blend_add also adds to the alpha, which filled the hole a TV on a headset
// layer shows through (screen_layer_hole.gdshader) and drew black over its picture.
//
// `drift` is the wind's displacement so far, which the room accumulates so a gust changes speed without a jump.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled;

uniform vec3 box_min;
uniform vec3 box_size = vec3(10.0);
uniform vec3 drift;
uniform vec3 vel = vec3(-3.0, -1.2, -2.0);
uniform float flake = 0.011;
uniform float shutter = 0.011;
uniform float turbulence = 0.18;
uniform float fade_m = 0.8;
uniform vec2 near_fade = vec2(0.12, 0.5);       // a flake this near the eye is not drawn .. is drawn whole (m)
uniform vec3 color = vec3(0.10, 0.11, 0.14);
uniform vec3 room_light = vec3(0.0);        // the room's lamps through the glass
uniform vec3 lamp_light = vec3(0.0);        // the balcony's own light
uniform vec3 lamp_pos = vec3(0.0, 2.8, 3.9);
uniform vec3 lamp_pos2 = vec3(5.65, 2.8, 3.9);
uniform float glass_z = 3.0;
uniform float inside = 0.0;                 // 1: the flakes that blow in through the open door
uniform float door_open = 0.0;
uniform float gain = 1.0;

varying vec2 corner;
varying vec3 tint;

void vertex() {
	float r1 = UV2.x;
	float r2 = UV2.y;
	vec3 p = VERTEX - box_min + drift * (0.75 + 0.5 * r1);
	p += vec3(sin(TIME * 1.3 + r2 * 40.0), sin(TIME * 0.9 + r1 * 31.0) * 0.4, cos(TIME * 1.1 + r2 * 17.0)) * turbulence;
	p = box_min + mod(p, box_size);
	vec3 e = min(p - box_min, box_min + box_size - p) / fade_m;
	float fade = clamp(min(min(e.x, e.y), e.z), 0.0, 1.0);
	vec4 vp = VIEW_MATRIX * MODEL_MATRIX * vec4(p, 1.0);
	vec3 vv = (VIEW_MATRIX * MODEL_MATRIX * vec4(vel, 0.0)).xyz;
	float sz = flake * (0.55 + 0.9 * r2);
	float len = length(vv.xy) * shutter;
	vec2 dir = len > 1e-5 ? normalize(vv.xy) : vec2(1.0, 0.0);
	corner = UV * 2.0 - 1.0;
	vp.xy += dir * corner.x * (sz + len) + vec2(-dir.y, dir.x) * corner.y * sz;
	POSITION = PROJECTION_MATRIX * vp;
	float bright = fade * smoothstep(near_fade.x, near_fade.y, -vp.z) * sz / (sz + len * 0.6);
	vec3 d = p - lamp_pos;
	vec3 d2 = p - lamp_pos2;
	vec3 lit = color + room_light * exp(-max(p.z - glass_z, 0.0) / 2.5) 
		+ lamp_light * (1.0 / (1.0 + dot(d, d) * 0.35) + 1.0 / (1.0 + dot(d2, d2) * 0.35));
	// through the door: thinning as it comes in, gone a couple of meters into the warm
	float in_fade = clamp((p.z - box_min.z) / box_size.z, 0.0, 1.0);
	bright *= mix(1.0, in_fade * in_fade * door_open, inside);
	tint = lit * bright * gain;
}

void fragment() {
	float a = clamp(1.0 - dot(corner, corner), 0.0, 1.0);
	ALBEDO = tint * a * a;
	ALPHA = 0.0;
}
