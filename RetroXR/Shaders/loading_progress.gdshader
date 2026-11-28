shader_type spatial;
// The loading screen's bar in a headset: the menu's progress bar, a rounded pill
// in the theme's track and fill colors, with a slow sheen crossing the filled part.
// depth_test_disabled puts it in the transparent pass, where render_priority is
// honoured, so the panel can be drawn over a curtain that is itself covering a
// live room.
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform bool failed = false;
// The quad's own size in metres: the pill's ends are half its height.
uniform vec2 bar_size = vec2(5.9, 0.16);
uniform vec4 track_color : source_color = vec4(0.2, 0.212, 0.25, 1.0);
uniform vec4 fill_color : source_color = vec4(0.22, 0.47, 0.95, 1.0);
uniform vec4 failed_color : source_color = vec4(0.97, 0.43, 0.43, 1.0);

float rounded_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = (UV - 0.5) * bar_size;
	float r = bar_size.y * 0.5;
	float d_track = rounded_box(p, bar_size * 0.5, r);
	float aa = max(fwidth(d_track), 0.0005);
	float track = 1.0 - smoothstep(-aa, aa, d_track);
	// The fill is a pill of its own from the left end, never narrower than round.
	float shown = failed ? 1.0 : progress;
	float fill_w = max(bar_size.x * shown, bar_size.y);
	vec2 fill_centre = vec2(-bar_size.x * 0.5 + fill_w * 0.5, 0.0);
	float d_fill = rounded_box(p - fill_centre, vec2(fill_w, bar_size.y) * 0.5, r);
	float fill = (1.0 - smoothstep(-aa, aa, d_fill)) * step(0.001, shown);
	vec3 lit = failed ? failed_color.rgb : fill_color.rgb;
	// A soft band of light crossing the fill every two and a half seconds.
	float sweep = fract(TIME * 0.4) * (fill_w + 1.2) - 0.6;
	float sheen = exp(-pow((p.x + bar_size.x * 0.5 - sweep) / 0.35, 2.0)) * 0.22;
	lit = mix(lit, vec3(1.0), failed ? 0.0 : sheen);
	ALBEDO = mix(track_color.rgb, lit, fill);
	ALPHA = track;
}
