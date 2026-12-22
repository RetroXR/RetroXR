// The picture's color as the INPUT delivers it, not as the tube draws it.
//
// Included by both tiers' CRT includes (crt_filter, crt_mobile), so every shader
// that wears the tube stage has the uniform, and applied whether or not the tube
// stage is on: a component input with only its Y jack cabled is black and white
// on any set, with or without the CRT look.
//
// crt_chroma is TvSignal.Chroma, pushed by TvDisplay from the selected input's
// wiring:
//   0  FULL     the color the core drew
//   1  MONO     no color-difference signal reached the set: Y alone in a component
//               input (a yellow composite cord in the green jack, or a component
//               lead with its blue and red left out)
//   2  SWAPPED  Pb in the Pr jack and Pr in the Pb jack: the two color-difference
//               signals trade places, which turns skin green and sky orange
//   3  DOTS     black and white with the colour subcarrier still in the luma: a
//               composite cord in a Commodore 1702's rear LUMA, a path with no 3.58 MHz
//               trap and no decoder on it (TvSignal.luma_chroma). Drawn by
//               crt_chroma_apply_at, which knows where on the picture it is; the plain
//               crt_chroma_apply draws it as MONO.
//
// BT.601 Y'PbPr, applied to the color the shader holds. That color is linear
// here (TvDisplay binds the sRGB view), and the real decode ran on gamma-encoded
// signals, so a swapped picture's hues are close to, not exactly, a real one's;
// MONO's luma weights are the same either way to within what reads on a CRT.
uniform int crt_chroma : hint_range(0, 3) = 0;

vec3 crt_chroma_apply(vec3 c) {
	if (crt_chroma == 0) {
		return c;
	}
	float y = dot(c, vec3(0.299, 0.587, 0.114));
	if (crt_chroma == 1 || crt_chroma == 3) {
		return vec3(y);
	}
	// Pb = (B - Y) / 1.772, Pr = (R - Y) / 1.402; swapped, each goes back out
	// through the other's matrix row.
	float pb = (c.b - y) / 1.772;
	float pr = (c.r - y) / 1.402;
	float r = y + 1.402 * pb;
	float b = y + 1.772 * pr;
	float g = (y - 0.299 * r - 0.114 * b) / 0.587;
	return max(vec3(r, g, b), vec3(0.0));
}

// A one-color tube: 0 a color set, 1 green (P31), 2 amber (P3), 3 white (P4). The tube's own,
// so everything on the glass is that color, the OSD too. Set by a cabinet (TvDisplay).
uniform int crt_phosphor : hint_range(0, 3) = 0;

vec3 crt_phosphor_apply(vec3 c) {
	if (crt_phosphor == 0) {
		return c;
	}
	float y = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 glow = crt_phosphor == 1 ? vec3(0.10, 1.0, 0.24) : (crt_phosphor == 2 ? vec3(1.0, 0.46, 0.04) : vec3(0.93, 1.0, 1.0));
	return y * glow;
}

// The subcarrier's cycles across the picture's width: NTSC's 3.58 MHz against a home
// computer's 8.18 MHz dot clock (the C64's VIC-II, the VIC-20's) over 320 pixels is 140.
// One figure for every source: the dots are an artifact of the cable, not of the core.
const float CRT_DOTS_CYCLES = 140.0;

// crt_chroma_apply, and DOTS drawn: `uv` the picture's own 0-1 position, `lines` its
// height in source lines. The chroma's amplitude and phase ride on the luma as a fine
// stripe that flips half a cycle every line (227.5 cycles a line), the checker pattern a
// trapless luma path shows on saturated areas. Grey stays clean, as it does on the set.
vec3 crt_chroma_apply_at(vec3 c, vec2 uv, float lines) {
	if (crt_chroma != 3) {
		return crt_chroma_apply(c);
	}
	float y = dot(c, vec3(0.299, 0.587, 0.114));
	float pb = (c.b - y) / 1.772;
	float pr = (c.r - y) / 1.402;
	float amp = length(vec2(pb, pr));
	float hue = atan(pr, pb);
	float phase = 6.2831853 * CRT_DOTS_CYCLES * uv.x + 3.1415927 * floor(uv.y * lines) + hue;
	return vec3(clamp(y + 0.5 * amp * sin(phase), 0.0, 1.0));
}
