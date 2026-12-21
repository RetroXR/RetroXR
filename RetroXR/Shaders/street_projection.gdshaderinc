// The bedroom's street: Cycles renders of it, projected back onto proxies of its own shape.
//
// Every key of the day (time_of_day.gd's six) was rendered once as an equirectangular panorama from proj_p, the
// window opening's center (rooms/bedroom in RetroXR-models). A fragment looks up the direction from proj_p to
// itself, so the picture is exact along every ray through the opening, and the proxy's shape carries the parallax
// as the head moves. Two keys are bound at a time and mixed by `blend`.
//
// The textures hold srgb(L / (L + 1)); L = y / (1 - y) gets the render's own light back, which then goes through
// the room's tonemapper and glow like anything else in it. Unshaded: the light is already in the picture.

render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D key_a : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D key_b : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float blend : hint_range(0.0, 1.0) = 0.0;
uniform float exposure = 1.0;
uniform float glass_reflection = -1.0;
uniform sampler2D glass_dust : hint_default_black, filter_linear_mipmap;
uniform float glass_dust_amount;
uniform float glass_tint;
uniform vec3 glass_room_light : source_color;
// Pane centre in the street's frame and inverse height. Both panes share a width.
uniform vec4 lower_pane;
uniform vec4 upper_pane;
uniform float pane_inv_width;
uniform vec3 proj_p = vec3(-0.9, 1.45, -2.2);
// azimuth (0 = -Z, positive toward +X) and elevation ranges of the panorama, radians: az0, az1, el0, el1
uniform vec4 ranges = vec4(-1.5359, 1.5359, -1.3963, 1.0821);
// where this texture sits in the panorama (x, y, w, h in panorama UV); the foreground is a crop
uniform vec4 crop = vec4(0.0, 0.0, 1.0, 1.0);

varying vec3 model_pos;

void vertex() {
	model_pos = VERTEX;
}

vec2 pano_uv_dir(vec3 d) {
	float az = atan(d.x, -d.z);
	float el = asin(clamp(d.y, -1.0, 1.0));
	return vec2((az - ranges.x) / (ranges.y - ranges.x), (ranges.w - el) / (ranges.w - ranges.z));
}

// the panorama's UV of this fragment: the direction to it from proj_p
vec2 pano_uv() {
	return pano_uv_dir(normalize(model_pos - proj_p));
}

vec3 decode(vec3 y) {
	y = min(y, vec3(0.995));
	return y / (1.0 - y);
}

// On mobile, shade the glass on the street ray that is already visible.
// Use the eye's view-space position of the fragment for stereo parallax.
vec3 through_window(vec3 street, vec3 ray) {
	if (glass_reflection < 0.0 || ray.z >= -0.0001) {
		return street;
	}
	vec3 eye = model_pos - ray;
	vec2 slope = ray.xy / ray.z;
	vec2 hit = eye.xy + slope * (lower_pane.z - eye.z);
	vec4 pane = lower_pane;
	if (hit.y > lower_pane.y + 0.5 / lower_pane.w) {
		pane = upper_pane;
		hit = eye.xy + slope * (pane.z - eye.z);
	}
	vec2 uv = (hit - pane.xy) * vec2(pane_inv_width, -pane.w) + 0.5;
	float smudge = texture(glass_dust, uv).r * glass_dust_amount;
	vec3 r = normalize(vec3(ray.xy, -ray.z));
	float fresnel = 0.04 + 0.96 * pow(1.0 - r.z, 5.0);
	float room = mix(0.25, 1.0, smoothstep(-0.6, 0.8, r.y));
	room += 2.0 * pow(max(dot(r, normalize(vec3(0.5, 0.55, 0.65))), 0.0), 60.0);
	float k = fresnel * (0.35 + glass_reflection * 4.0) + smudge * (0.12 + glass_reflection);
	vec3 reflected = glass_room_light * room * (1.0 + smudge) + vec3(0.62, 0.68, 0.64) * glass_tint;
	return mix(street, reflected, min(min(k, 0.85) + glass_tint, 0.9));
}
