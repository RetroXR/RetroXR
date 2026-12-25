// The balcony's snow under NVIDIA's path tracer. baked_snow TURNS baked light by a scanned relief; traced, the
// relief is the surface's real normal and the tracer lights it from where the light really comes (the balcony's
// lamp, the room through the glass, the sky). The crystals that caught the lamp in the bake (relief_tex B) are
// smoother here, so they glint for real.
//
// Laid on the room's floor plan (x, z) as baked_snow is; the tracer re-runs vertex() at each hit, so the varyings
// hold. Same uniforms as baked_snow where they mean the same, so chicago_set.gd swaps the shader alone.
shader_type spatial;
render_mode cull_back, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 1.0;
uniform float relief = 1.0;
uniform float sparkle = 0.5;
// The storm's own glow on the snow, linear (chicago_set.gd PT_NIGHT). The tracer sees the city only as the pictures it is
// drawn on; the lit cloud over it, most of what a snowy night has for light, is in none of them, and the snow came out brown.
uniform vec3 night = vec3(0.0);

varying vec3 lpos;
varying vec3 lnorm;

void vertex() {
	lpos = VERTEX;
	lnorm = NORMAL;
}

void fragment() {
	vec2 uv = lpos.xz / tile;
	vec3 r = texture(relief_tex, uv).rgb;
	vec3 g = normalize(lnorm);
	// laid on the floor plan, the relief smears down a steep face: none there (baked_snow's rule)
	float level = smoothstep(0.55, 0.9, g.y);
	vec3 n = normalize(g + vec3(r.x * 2.0 - 1.0, 0.0, r.y * 2.0 - 1.0) * (relief * level));
	NORMAL = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(n, 0.0))).xyz);
	ALBEDO = texture(albedo_tex, uv).rgb;
	EMISSION = ALBEDO * night * (0.6 + 0.4 * n.y);
	METALLIC = 0.0;
	ROUGHNESS = mix(0.85, 0.3, clamp(r.z * level * sparkle * 2.0, 0.0, 1.0));
}
