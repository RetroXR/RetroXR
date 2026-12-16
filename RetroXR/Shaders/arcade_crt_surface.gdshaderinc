// The cabinet monitor through the TV's tube: the body of arcade_crt.gdshader and
// arcade_crt_mobile.gdshader, which differ only in the CRT stage they include first
// (crt_filter or crt_mobile) and CRT_FAST, as the screen-window pair do.
//
// What the cabinet adds to the TV's stage:
//   * fit_scale: the picture fitted INSIDE the glass by the shape the core reports
//     (ArcadeScreenModule), the rest black, curved and masked with it;
//   * view_rect: the part of the frame this monitor shows (a scope game's monitor, a
//     bank's wing), every tap kept inside it;
//   * gain: the player's brightness (the machine menu's Monitor tab);
//   * raster_vertical: a vertical game's monitor stood on its side, so its raster and
//     its phosphor stripes run up the picture, not across it. The tube stage is handed
//     the glass coordinates swapped, and ArcadeScreenModule swaps the counts to match.
//
// The scanline count is the picture's lines over the share of the glass it fills
// (the module divides by the fit), so a letterboxed picture keeps one beam per line.
uniform sampler2D source_tex : source_color, filter_linear, repeat_disable;
uniform vec2 fit_scale = vec2(1.0, 1.0);
uniform vec4 view_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float gain : hint_range(0.5, 2.0) = 1.1;
uniform bool raster_vertical = false;
uniform bool crt_enabled = true;

void fragment() {
	vec2 wuv = crt_enabled ? crt_warp(UV) : UV;
	vec2 fuv = (wuv - 0.5) / fit_scale + 0.5;
	vec2 ruv = view_rect.xy + fuv * view_rect.zw;
	bool inside = all(greaterThanEqual(fuv, vec2(0.0))) && all(lessThanEqual(fuv, vec2(1.0)));
	// Confined to the window: the neighbouring screen's edge row must not enter the filter.
#ifdef CRT_FAST
	vec3 col = pixel_aa_fast_rect(source_tex, ruv, view_rect).rgb;
#else
	vec3 col = pixel_aa_rect(source_tex, ruv, view_rect).rgb;
	vec3 glow = vec3(0.0);
	if (crt_enabled) {
		vec2 suv = pixel_aa_uv(source_tex, ruv);
		col = crt_notch_sample_rect(source_tex, suv, col, view_rect);
		glow = crt_glow_rect(source_tex, suv, view_rect);
	}
#endif
	col = crt_chroma_apply_at(col, ruv, float(textureSize(source_tex, 0).y));
	if (!inside) {
		col = vec3(0.0);
#ifndef CRT_FAST
		glow = vec3(0.0);
#endif
	}
	col *= gain;
	vec2 tube = raster_vertical ? wuv.yx : wuv;
#ifdef CRT_FAST
	float border = 1.0;
	if (crt_enabled) {
		col = crt_apply(col, tube);
		border = crt_border(wuv);
		col *= border;
	}
	vec3 picture = clamp(col, 0.0, 1.0);
	ALBEDO = crt_glass_albedo(wuv) + picture + crt_glass_sheen(picture, NORMAL, VIEW);
	ALPHA = border;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
#else
	if (crt_enabled) {
		col = crt_apply_full(col, glow * gain, tube);
		ALPHA = crt_border(wuv);
	}
	vec3 picture = clamp(col, 0.0, 1.0);
	float glass_wear = crt_glass_wear_mask(wuv);
	ALBEDO = crt_glass_albedo(wuv);
	EMISSION = picture + crt_glass_sheen(picture, NORMAL, VIEW, glass_wear, INV_VIEW_MATRIX);
	METALLIC = 0.0;
	SPECULAR = crt_glass_specular_value(glass_wear);
	ROUGHNESS = crt_glass_roughness_value(glass_wear);
	CLEARCOAT = crt_glass_clearcoat_value(glass_wear);
	CLEARCOAT_ROUGHNESS = crt_glass_clearcoat_roughness_value(glass_wear);
#endif
}
