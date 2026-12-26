// What moves in the city, one mesh and one draw. UV2.x says what each quad is:
//
//   0  a ribbon lying on a road, traffic's lamps running along it: UV.x is meters along the way it is driven, UV.y
//      across; COLOR is speed / 40, the share of places with a car in them, lanes / 8. On the Drive a plow goes by
//      now and then, its amber light turning.
//   1  the red light on a tall roof: a quad at the roof, turned to the eye; COLOR its color, alpha its size / 40
//   2  steam off a roof: a card standing on it, turned to the eye about the vertical, leaning with the wind;
//      COLOR is width / 40, height / 200, brightness
//   3  an aircraft coming in off the lake: it flies COLOR.rgb (a direction, as 0..1) from where its quad is,
//      round and round `plane_path` meters; a white strobe and a red beacon
//   4  a television behind a window of a near tower: a real quad over the window in the picture, flickering
//   5  a lamp of Navy Pier's wheel: UV2.y is where round the wheel it is; the colors chase
//
// Everything is pulled a little toward the projection point along its own ray, so it stands in front of the
// city's proxy and keeps its place in the picture; the storm dims it by its true distance. Added, never blended.
// Added, by a premultiplied blend at alpha 0: blend_add also adds to the alpha, which filled the hole a TV on a headset
// layer shows through (screen_layer_hole.gdshader) and drew black over its picture.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;      // B: smooth noise (the steam's body)
uniform vec3 proj_p;
uniform float fog = 0.0004;
uniform float far = 1300.0;
uniform float exposure = 1.0;
uniform float traffic = 1.0;
uniform float beacons = 1.0;
uniform float steam = 1.0;
uniform vec3 steam_color = vec3(0.085, 0.085, 0.10);
uniform float plane_path = 9500.0;
uniform float plane_speed = 75.0;
uniform float televisions = 1.0;
uniform float wheel = 1.0;

varying vec4 par;
varying vec2 cuv;
varying float kind;
varying float seed;
varying float dim;

float hash(float x) {
	return fract(sin(x * 12.9898) * 43758.5453);
}

void vertex() {
	par = COLOR;
	cuv = UV;
	kind = UV2.x;
	seed = UV2.y;
	vec3 p = VERTEX;
	if (kind > 2.5 && kind < 3.5) {
		p += normalize(COLOR.rgb * 2.0 - 1.0) * mod(TIME * plane_speed + seed * plane_path, plane_path);
	}
	vec3 rel = p - proj_p;
	float dist = length(rel);
	dim = exp(-dist * fog);
	float pull = min(dist, far) * 0.97;
	float k = pull / dist;
	vec4 vp = VIEW_MATRIX * MODEL_MATRIX * vec4(proj_p + rel * k, 1.0);
	if (kind > 1.5 && kind < 2.5) {
		// steam: up the world's vertical, across the eye's horizontal
		vec3 up = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
		vp.xyz += up * (UV.y * COLOR.g * 200.0 * k);
		vp.x += (UV.x - 0.5) * COLOR.r * 40.0 * k * 2.2;      // room for it to lean and spread
	} else if (kind > 0.5 && (kind < 3.5 || kind > 4.5)) {
		vp.xy += (UV * 2.0 - 1.0) * COLOR.a * 40.0 * k;
	}
	POSITION = PROJECTION_MATRIX * vp;
}

void fragment() {
	vec3 col;
	vec2 c = cuv * 2.0 - 1.0;
	float disc = clamp(1.0 - dot(c, c), 0.0, 1.0);
	if (kind < 0.5) {
		float lanes = max(1.0, floor(par.b * 8.0 + 0.5));
		float lane = floor(cuv.y * lanes);
		float across = 1.0 - abs(fract(cuv.y * lanes) - 0.5) * 2.0;
		float speed = par.r * 40.0 * (0.85 + 0.3 * hash(lane + seed * 7.0));
		float s = (cuv.x - TIME * speed) / 28.0 + hash(lane * 3.1 + seed) * 50.0;
		float f = fract(s);
		float there = step(hash(floor(s) * 0.731 + lane * 17.0 + seed * 13.0), par.g);
		// a car: red at its tail, a hard white point at its nose, the pool its headlamps throw ahead
		float tail = smoothstep(0.40, 0.415, f) * (1.0 - smoothstep(0.415, 0.44, f)) * smoothstep(0.3, 0.75, across);
		float nose = smoothstep(0.485, 0.50, f) * (1.0 - smoothstep(0.50, 0.52, f)) * smoothstep(0.35, 0.8, across);
		float pool = smoothstep(0.50, 0.54, f) * (1.0 - smoothstep(0.54, 0.86, f)) * pow(across, 1.5);
		col = (vec3(1.0, 0.93, 0.80) * (pool * 0.45 + nose * 2.6) + vec3(1.0, 0.06, 0.03) * tail * 1.3) * there * traffic;
		// the plow: on the Drive's ribbons, one every 700 m, slow, its amber light turning
		float pf = fract((cuv.x - TIME * 9.0) / 700.0 + seed);
		float plow = step(2.5, lanes) * smoothstep(0.495, 0.5, pf) * (1.0 - smoothstep(0.5, 0.512, pf)) * step(lanes - 1.5, lane);
		float turn = pow(0.5 + 0.5 * sin(TIME * 11.0 + seed * 40.0), 6.0);
		col += vec3(1.0, 0.55, 0.05) * plow * (0.6 + 5.0 * turn) * traffic;
	} else if (kind < 1.5) {
		float pulse = 0.2 + 0.8 * smoothstep(0.0, 0.3, sin((TIME * 0.45 + seed) * 6.2831853));
		col = par.rgb * disc * disc * pulse * 2.5 * beacons;
	} else if (kind < 2.5) {
		// steam: thin where it leaves the roof, wider and fainter as it rises, bent over downwind, its body two
		// sheets of noise carried up it
		// clamped: under MSAA an edge pixel's cuv is extrapolated past the quad, and sqrt and pow of that are NaN
		float y = clamp(cuv.y, 0.0, 1.0);
		float x = c.x + y * y * 0.55;                      // leaning toward -X (the south), as the wind blows
		float w = mix(0.10, 0.46, sqrt(y));
		float body = 1.0 - smoothstep(0.0, w, abs(x));
		float n = texture(noise_tex, vec2(x * 0.45 + seed * 7.0, y * 0.9 - TIME * 0.045)).b * 0.6
			+ texture(noise_tex, vec2(x * 1.3 + seed * 3.0, y * 2.4 - TIME * 0.10)).b * 0.55;
		float a = body * smoothstep(0.38, 0.78, n) * pow(1.0 - y, 0.8) * smoothstep(0.0, 0.04, y);
		col = steam_color * a * par.b * steam;
	} else if (kind < 3.5) {
		// an aircraft: a double white flash a second and a quarter, a small red light that stays on
		float t = fract(TIME * 0.8 + seed);
		float flash = step(t, 0.045) + step(0.11, t) * step(t, 0.155);
		col = (vec3(1.0) * flash * 5.0 + vec3(1.0, 0.08, 0.05) * 0.5) * disc * disc * disc;
	} else if (kind < 4.5) {
		// a television: its light jumps from scene to scene and eases between
		float t = TIME * 1.7 + seed * 50.0;
		float lvl = mix(hash(floor(t) + seed * 9.0), hash(floor(t) + 1.0 + seed * 9.0), smoothstep(0.75, 1.0, fract(t)));
		float soft = (1.0 - c.x * c.x * c.x * c.x) * (1.0 - c.y * c.y * c.y * c.y);
		col = par.rgb * (0.12 + 0.55 * lvl) * soft * televisions;
	} else {
		// the wheel: its lamps' colors chase round it
		float h = fract(seed * 3.0 - TIME * 0.06);
		vec3 hue = clamp(abs(fract(h + vec3(0.0, 0.6667, 0.3333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
		col = mix(vec3(1.0), hue, 0.9) * disc * 6.0 * wheel;
	}
	ALBEDO = col * dim * exposure;
	ALPHA = 0.0;
}
