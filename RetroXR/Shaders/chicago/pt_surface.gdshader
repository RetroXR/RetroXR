// The shell under NVIDIA's path tracer (the game's Path Tracing switch, desktop only). baked_surface draws the
// light baked into the room; a path tracer lights the surface itself, so here the shell is only its own color and
// the tracer does the rest: the desktop's lamps where the bake's hang (chicago_set.gd DESKTOP_RIG), what bounces
// off the walls and the balcony's snow, and the city through the glass (outside_bg is unshaded, which the tracer
// takes as light). The bake is the Quest's: a traced room keeps none of it (docs/dev/nvidia-rtx.md).
//
// Same albedo uniforms as baked_surface, so chicago_set.gd swaps a material's shader and keeps its parameters.
shader_type spatial;
render_mode cull_back, depth_draw_opaque;

#include "res://Shaders/starlight/finish.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float roughness = 0.85;
uniform float specular = 0.5;

void vertex() {
	finish_uv = finish_lay(UV, VERTEX, NORMAL);
}

void fragment() {
	ALBEDO = texture(albedo_tex, finish_uv).rgb * tint;
	METALLIC = 0.0;
	ROUGHNESS = roughness;
	SPECULAR = specular;
}
