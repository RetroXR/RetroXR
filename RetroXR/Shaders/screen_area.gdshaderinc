// A small panel's picture on a layer of its own: every source pixel by the area of it
// this pixel covers. Exact where pixel_aa's taps are an estimate, which shows at the one
// ratio a handheld's layer lives at (a GBA's 240 pixels across about 180): there a dropped
// column is a broken letter. Up to four source pixels a side, sixteen fetches; the layer
// is a few hundred pixels wide, so the count costs nothing (measured, Quest 3).
uniform sampler2D source_tex : filter_nearest, repeat_disable;

vec3 screen_area(vec2 uv) {
	vec2 size = vec2(textureSize(source_tex, 0));
	vec2 wide = clamp(fwidth(uv * size), vec2(1e-4), vec2(3.0));
	vec2 from = uv * size - wide * 0.5;
	vec2 to = from + wide;
	vec3 sum = vec3(0.0);
	float all = 0.0;
	for (int y = 0; y < 4; y++) {
		for (int x = 0; x < 4; x++) {
			vec2 texel = floor(from) + vec2(float(x), float(y));
			vec2 part = max(min(to, texel + 1.0) - max(from, texel), vec2(0.0));
			float share = part.x * part.y;
			vec3 c = texelFetch(source_tex, ivec2(clamp(texel, vec2(0.0), size - 1.0)), 0).rgb;
			sum += share * mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
			all += share;
		}
	}
	return sum / max(all, 1e-6);
}
