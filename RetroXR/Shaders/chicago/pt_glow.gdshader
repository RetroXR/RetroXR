// A lamp's lens under NVIDIA's path tracer. glow is unshaded and tonemapped, which the tracer takes as a dull
// light of at most 1; here the lens is a real emitter at its switch's level, untonemapped as the tracer wants.
// The room's light still comes from the lamps' Light3Ds (DESKTOP_RIG): a lens is small, and `emit_gain` keeps
// what it adds to the room a glint, not a second set of lamps.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform vec3 color = vec3(1.0, 0.76, 0.5);
uniform float level = 1.0;
uniform float emit_gain = 1.0;

void fragment() {
	ALBEDO = vec3(0.0);
	ROUGHNESS = 1.0;
	EMISSION = color * level * emit_gain;
}
