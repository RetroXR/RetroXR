shader_type spatial;
// The loading screen's pixel-art scene in a headset: one frame of a horizontal
// sprite sheet, nearest-sampled so the pixels stay square. Drawn like the rest of
// the panel (loading_progress.gdshader): unshaded, in the transparent pass, over
// the curtain by render_priority.
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled;

uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;
uniform int frame = 0;
uniform int frames = 1;
// One frame's width in the sheet's pixels: UV is kept half a pixel inside the
// frame so its edge never samples the next one.
uniform float frame_px = 104.0;

void fragment() {
	float inset = 0.5 / frame_px;
	float u = (float(frame) + clamp(UV.x, inset, 1.0 - inset)) / float(frames);
	vec4 c = texture(sheet, vec2(u, UV.y));
	ALBEDO = c.rgb;
	ALPHA = step(0.5, c.a);
}
