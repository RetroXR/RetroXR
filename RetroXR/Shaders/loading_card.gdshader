shader_type spatial;
// The loading screen's card in a headset: the menu's rounded panel (its surface,
// a hairline border, the radius of a panel) with a soft shadow round it, drawn
// on one quad a little bigger than the card. depth_test_disabled, as every part
// of the screen, so it can stand over a curtain that covers a live room.
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled;

// The quad, and the card inside it, in metres.
uniform vec2 quad_size = vec2(7.6, 4.8);
uniform vec2 card_size = vec2(7.0, 4.2);
uniform float radius = 0.24;
uniform float border = 0.012;
uniform float shadow = 0.28;
uniform float shadow_alpha = 0.55;
uniform vec4 fill_color : source_color = vec4(0.11, 0.118, 0.14, 1.0);
uniform vec4 border_color : source_color = vec4(0.2, 0.21, 0.25, 1.0);

float rounded_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = (UV - 0.5) * quad_size;
	float d = rounded_box(p, card_size * 0.5, radius);
	float aa = max(fwidth(d), 0.0005);
	float inside = 1.0 - smoothstep(-aa, aa, d);
	float inner = 1.0 - smoothstep(-aa, aa, d + border);
	// A shade lighter at the top, as light falls on the menu's panels.
	vec3 fill = fill_color.rgb * mix(1.06, 0.97, UV.y);
	vec3 card = mix(border_color.rgb, fill, inner);
	float shade = (1.0 - smoothstep(0.0, shadow, d)) * shadow_alpha * (1.0 - inside);
	float alpha = inside + shade;
	ALBEDO = alpha > 0.0 ? card * inside / alpha : vec3(0.0);
	ALPHA = alpha;
}
