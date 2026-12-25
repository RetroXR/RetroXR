// A Game & Watch's LCD with the light on it: the panel's part (source_rect) of the
// whole face the gw core draws, as bright as the core draws it. The color units'
// (Panorama, Table Top), whose panel is lit through a frosted window, and any unit
// with the game's Self-Lit Screen switched on.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

#include "res://Shaders/pixel_aa.gdshaderinc"

// filter_linear is REQUIRED by pixel_aa (it does the sub-pixel ramp).
uniform sampler2D source_tex : source_color, filter_linear, repeat_disable;
// x, y, w, h as shares of the picture, set by game_and_watch_model.gd.
uniform vec4 source_rect = vec4(0.0, 0.0, 1.0, 1.0);

void fragment() {
	ALBEDO = clamp(pixel_aa_rect(source_tex, source_rect.xy + UV * source_rect.zw, source_rect).rgb, 0.0, 1.0);
}
