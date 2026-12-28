// The light of the two lit screens that matter most, for the headset's unshaded surfaces, which no Light3D reaches.
// ScreenCastLight.publish sets it. One wide beam a screen in the picture's mean color, diffuse only, no shadow.

#include "res://Shaders/screen_glow_switch.gdshaderinc"

#ifndef SCREEN_GLOW
vec3 screen_glow(vec3 sg_world, vec3 sg_n) {
	return vec3(0.0);
}
#else
global uniform vec4 screen_glow_at_a;     // xyz: where. w: reach in metres, 0 for none
global uniform vec4 screen_glow_axis_a;   // xyz: the way it faces. w: half the picture's diagonal
global uniform vec4 screen_glow_rgb_a;    // linear color times energy
global uniform vec4 screen_glow_at_b;
global uniform vec4 screen_glow_axis_b;
global uniform vec4 screen_glow_rgb_b;

const float SG_SOFTEN = 0.8;

// Godot's own falloff, but a picture is no point: nearer than its own size it hardly gets brighter. Off the screen's
// axis it fades with the squared cosine: a cone drew an oval on the wall, the plain cosine a line at the screen's plane.
vec3 sg_one(vec4 sg_at, vec4 sg_axis, vec3 sg_rgb, vec3 sg_world, vec3 sg_n) {
	vec3 sg_to = sg_at.xyz - sg_world;
	float sg_dist = length(sg_to);
	vec3 sg_l = sg_to / max(sg_dist, 0.0001);
	float sg_nd = sg_dist / sg_at.w;
	sg_nd *= sg_nd;
	sg_nd = max(1.0 - sg_nd * sg_nd, 0.0);
	float sg_off = max(dot(-sg_l, sg_axis.xyz), 0.0);
	return sg_rgb * (sg_nd * sg_nd * sg_off * sg_off * max(dot(sg_n, sg_l), 0.0) / sqrt(sg_dist * sg_dist + sg_axis.w * sg_axis.w));
}

vec3 screen_glow(vec3 sg_world, vec3 sg_n) {
	vec3 sg_sum = vec3(0.0);
	if (screen_glow_at_a.w > 0.0) {
		sg_sum = sg_one(screen_glow_at_a, screen_glow_axis_a, screen_glow_rgb_a.rgb, sg_world, sg_n);
		if (screen_glow_at_b.w > 0.0) {
			sg_sum += sg_one(screen_glow_at_b, screen_glow_axis_b, screen_glow_rgb_b.rgb, sg_world, sg_n);
		}
	}
	// Rolled off, or white paper held at a set burns out.
	return sg_sum / (1.0 + SG_SOFTEN * max(sg_sum.r, max(sg_sum.g, sg_sum.b)));
}
#endif
