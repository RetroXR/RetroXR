// An LCD whose core draws black and grays on pure white (the NC1020, the Supervision), shared by segment_lcd.gdshader
// (self-lit) and segment_lcd_lit.gdshader (lit by the room): the picture's white is the panel's own bare glass. A colored
// picture (a palette the player picked in the core's options) is shown as it is.

#include "res://Shaders/pixel_aa.gdshaderinc"

// filter_linear is REQUIRED by pixel_aa (it does the sub-pixel ramp).
uniform sampler2D source_tex : source_color, filter_linear, repeat_disable;
// The bare glass, and a segment that is on.
uniform vec4 glass : source_color = vec4(0.42, 0.48, 0.37, 1.0);
uniform float gloss : hint_range(0.0, 1.0) = 0.5;     // the glass's roughness
uniform vec4 segment : source_color = vec4(0.06, 0.07, 0.07, 1.0);

vec3 segment_lcd(vec2 uv) {
	vec3 src = clamp(pixel_aa(source_tex, uv).rgb, 0.0, 1.0);
	float light = dot(src, vec3(0.299, 0.587, 0.114));
	float most = max(src.r, max(src.g, src.b));
	float color = (most - min(src.r, min(src.g, src.b))) / max(most, 0.05);
	return mix(mix(segment.rgb, glass.rgb, light), src, smoothstep(0.08, 0.2, color));
}
