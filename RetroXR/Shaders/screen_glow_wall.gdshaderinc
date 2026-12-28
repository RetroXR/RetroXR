// The screens' glow on a room's own baked shell. The shader sets glow_at and glow_facing in vertex(), where alone a
// varying may be set, inside #ifdef SCREEN_GLOW: without Screen Light nothing here is built.

#include "res://Shaders/screen_glow.gdshaderinc"

#ifdef SCREEN_GLOW
varying vec3 glow_at;
varying vec3 glow_facing;
// A world plane (normal, distance) with a wall along it: only a screen on its positive side counts, the glow casting no
// shadow. Zero: every screen does.
uniform vec4 glow_side = vec4(0.0);

vec3 wall_glow(vec3 wg_world, vec3 wg_n) {
	vec3 wg_sum = vec3(0.0);
	if (screen_glow_at_a.w > 0.0 && dot(glow_side.xyz, screen_glow_at_a.xyz) >= glow_side.w) {
		wg_sum = sg_one(screen_glow_at_a, screen_glow_axis_a, screen_glow_rgb_a.rgb, wg_world, wg_n);
	}
	if (screen_glow_at_b.w > 0.0 && dot(glow_side.xyz, screen_glow_at_b.xyz) >= glow_side.w) {
		wg_sum += sg_one(screen_glow_at_b, screen_glow_axis_b, screen_glow_rgb_b.rgb, wg_world, wg_n);
	}
	return wg_sum / (1.0 + SG_SOFTEN * max(wg_sum.r, max(wg_sum.g, wg_sum.b)));
}
#endif
