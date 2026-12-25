// A Game & Watch's LCD, lit by the room: a reflective panel with no light of its
// own, as the game's screen_pixel_aa_lit.gdshader draws one. The gw core draws the
// whole unit's face, so this shows only the panel's part of it (source_rect).
shader_type spatial;
render_mode cull_back, fog_disabled;

#include "res://Shaders/pixel_aa.gdshaderinc"

// filter_linear is REQUIRED by pixel_aa (it does the sub-pixel ramp).
uniform sampler2D source_tex : source_color, filter_linear, repeat_disable;
// x, y, w, h as shares of the picture, set by game_and_watch_model.gd.
uniform vec4 source_rect = vec4(0.0, 0.0, 1.0, 1.0);

void fragment() {
	ALBEDO = clamp(pixel_aa_rect(source_tex, source_rect.xy + UV * source_rect.zw, source_rect).rgb, 0.0, 1.0);
	ROUGHNESS = 0.4;
	SPECULAR = 0.5;
}
