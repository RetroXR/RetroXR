// emissive under a path tracer (NVIDIA's engine fork, the game's Path Tracing switch). emissive is unshaded,
// and a tracer does not take an unshaded ALBEDO for light: it shaded the neon, the EXIT letters, the troffer
// lenses and the blacklight tubes as dull paint, so the sign sat dark and the ceiling's panels drew black.
// Here they are real emitters: no albedo, the palette's colour as EMISSION, untonemapped (the tracer's own
// tonemap runs after), `emit_gain` times it so the tubes light the room as the bake says they did.
//
// The palette is eight plain uniforms, not emissive's `palette[8]`: the fork's tracer does not fill uniform
// ARRAYS (it left every tube black, and baked_surface_shadowed's light arrays empty). arcade_set.gd writes both.
shader_type spatial;
render_mode cull_back;

uniform vec3 palette0;
uniform vec3 palette1;
uniform vec3 palette2;
uniform vec3 palette3;
uniform vec3 palette4;
uniform vec3 palette5;
uniform vec3 palette6;
uniform vec3 palette7;
uniform float exposure = 1.0;
uniform float emit_gain = 3.0;

void fragment() {
	int slot = clamp(int(UV.x * 8.0), 0, 7);
	vec3 c = slot == 0 ? palette0 : slot == 1 ? palette1 : slot == 2 ? palette2 : slot == 3 ? palette3
			: slot == 4 ? palette4 : slot == 5 ? palette5 : slot == 6 ? palette6 : palette7;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = vec3(0.0);
	ROUGHNESS = 1.0;
	EMISSION = c * mix(0.6, 1.0, facing) * exposure * emit_gain;
}
