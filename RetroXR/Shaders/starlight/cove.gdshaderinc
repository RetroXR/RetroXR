// The black rubber base along the foot of the arcade's walls. The room's own wall texture has it painted in, floor to
// ceiling in one strip; under any other texture it is drawn here, so a papered wall still meets the carpet at it.

// How high it stands, in meters. 0: the texture has its own.
uniform float cove = 0.0;

varying float cove_at;

// `soft` is half the width of its edges, in meters.
vec3 cove_over(vec3 albedo, float soft) {
	if (cove <= 0.0) {
		return albedo;
	}
	vec3 rubber = mix(vec3(0.0130, 0.0130, 0.0144), vec3(0.0252, 0.0252, 0.0273), smoothstep(cove - 0.008 - soft, cove - 0.008 + soft, cove_at));
	return mix(rubber, albedo, smoothstep(cove - soft, cove + soft, cove_at));
}
