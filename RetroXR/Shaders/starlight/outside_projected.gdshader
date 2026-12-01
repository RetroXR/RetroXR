// The lot outside: one Cycles render taken from a point inside the store, projected back onto the lot's own
// low-poly geometry by the direction from that point. Near things (the curb, the cars, the lamp poles) sit
// where they really are, so they move against the far side as the head moves; the wet asphalt's reflections
// came from Cycles.
//
// The panorama's columns run from az_max at the left to az_min at the right (azimuth 0 straight out through
// the glass, positive toward +X), its rows from el_max at the top: measured with marker spheres
// (render_outside.py --calibrate). `to_local` takes world space into the room's own, so the room may be moved.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://Shaders/starlight/tonemap.gdshaderinc"

uniform sampler2D pano : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D streak_tex : filter_linear_mipmap, repeat_enable;
uniform mat4 to_local;
uniform vec3 proj_p;
uniform vec4 range_rad;     // az_min, az_max, el_min, el_max
uniform float light_range = 4.0;
uniform float exposure = 1.0;
uniform float rain = 0.06;

varying vec3 lpos;

void vertex() {
	lpos = (to_local * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 d = normalize(lpos - proj_p);
	float az = atan(d.x, d.z);
	float el = asin(clamp(d.y, -1.0, 1.0));
	vec2 uv = vec2((range_rad.y - az) / (range_rad.y - range_rad.x), (range_rad.w - el) / (range_rad.w - range_rad.z));
	vec3 col = texture(pano, uv).rgb * light_range;
	// falling rain, lit by whatever is behind it: streaks scrolled down the view, in the panorama's own frame
	float r = texture(streak_tex, vec2(uv.x * 9.0, uv.y * 1.3 - TIME * 1.7)).r;
	col += (col * 0.6 + vec3(0.02, 0.022, 0.03)) * r * rain;
	ALBEDO = room_tonemap(col * exposure);
}
