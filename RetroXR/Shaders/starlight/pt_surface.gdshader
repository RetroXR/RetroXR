// The shell under a path tracer (NVIDIA's engine fork, the game's Path Tracing switch). baked_surface draws
// light that was baked into the room; a path tracer lights the surface itself, so here the shell is only its
// albedo, and the room's own lights and neon do the lighting. Two things the bake held that the scene's
// Light3Ds do not, so they come back as EMISSION, a real light to the tracer:
//  - glow: the albedo's alpha, the painted signs and strips, as in baked_surface;
//  - lamps: the ceiling's fluorescent panels exist only in the bake. A lamp is a texel the bake saw near white
//    (raw luma >= 0.9 is 0.01% of the normal lightmap, the 99.9th percentile is 0.63) AND whose own albedo is
//    UNSATURATED: brightness alone also took the pools the spots throw on the carpet, and the floor became a
//    lamp. The carpet and walls are saturated purple; the panels are grey, their lit look all in the bake (a
//    "near white" gate missed them: their albedo is dark). From `lamp_from` up such a surface emits
//    `lamp_gain` times its baked light.
//  - bake_fill: a fraction of every surface's own baked light, emitted. OFF (room_data.json pt.bake_fill 0):
//    the bake is the Quest's; a path-traced desktop is lit by the tracer alone. With the neon and the troffer
//    lenses emitting for real (pt_emissive) the room keeps its look without it (mean luma 0.090/0.110 at 0
//    against 0.102/0.126 at 0.8, two views), and nothing baked is left to stay put when a prop moves.
//
// Same uniforms as baked_surface for the ones it shares, so arcade_set.gd swaps a material's shader and keeps
// its parameters.
shader_type spatial;
render_mode cull_back, depth_draw_opaque;

#include "res://Shaders/starlight/finish.gdshaderinc"
#include "res://Shaders/starlight/cove.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D light_tex : source_color, filter_linear, repeat_disable;
uniform float light_range = 4.0;
uniform float glow = 0.0;
uniform float exposure = 1.0;
uniform float lamp_from = 0.85;
uniform float lamp_gain = 4.0;
uniform float bake_fill = 0.0;
uniform float roughness = 0.9;

const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);

void vertex() {
	finish_uv = finish_lay(UV, VERTEX, NORMAL);
	cove_at = VERTEX.y;
}

void fragment() {
	vec4 a = texture(albedo_tex, finish_uv);
	a.rgb = cove_over(a.rgb * tint, 0.001);
	vec3 baked = texture(light_tex, UV2).rgb;
	float lamp = smoothstep(lamp_from, min(lamp_from + 0.1, 1.0), dot(baked, LUMA))
			* (1.0 - smoothstep(0.15, 0.3, (max(a.r, max(a.g, a.b)) - min(a.r, min(a.g, a.b)))
				/ max(max(a.r, max(a.g, a.b)), 1e-3)));
	ALBEDO = a.rgb;
	EMISSION = (a.rgb * a.a * glow + baked * light_range * lamp * lamp_gain
			+ a.rgb * baked * light_range * bake_fill) * exposure;
	METALLIC = 0.0;
	ROUGHNESS = roughness;
}
