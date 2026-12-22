// The whole window of a VMU's LCD: the 48 x 32 dots a core draws, and under them
// the four fixed icons it reports as LEDs. An icon is one segment etched into the
// glass, not dots, so it is drawn at the screen's own sharpness and not on the grid.
//
// Shared by vmu_lcd.gdshader (the card) and vmu_lcd_flat.gdshader (its picture for
// fullscreen). Include pixel_aa.gdshaderinc first.

// Black where a dot is on. filter_linear is REQUIRED by pixel_aa.
uniform sampler2D source_tex : source_color, filter_linear, repeat_disable;
// Four cells across: file, game, clock, flash. White is where a segment is.
uniform sampler2D icon_tex : filter_linear_mipmap_anisotropic, repeat_disable;
// 1 for each icon that is lit, in the same order.
uniform vec4 icons_lit = vec4(0.0);

// Where the dots and the icons sit in the window (x, y, w, h), measured off a
// photograph of a real unit.
const vec4 LCD_DOTS = vec4(0.065, 0.055, 0.87, 0.725);
const vec4 LCD_ICONS = vec4(0.065, 0.794, 0.87, 0.198);

// The glass is the white the core draws an unlit dot in, so the two meet unseen.
const vec3 LCD_PAPER = vec3(1.0);
const vec3 LCD_INK = vec3(0.0);
// A segment that is off still shows faintly, and one that is on throws a shadow
// onto the backing behind the glass.
const float LCD_GHOST = 0.14;
const float LCD_SHADOW = 0.16;
const vec2 LCD_SHADOW_OFFSET = vec2(0.004, 0.07);

// How much of this pixel is inside 0..1, `fw` being the pixel's own size.
float lcd_inside(vec2 p, vec2 fw) {
	vec2 e = clamp((0.5 - abs(p - 0.5)) / fw + 0.5, 0.0, 1.0);
	return e.x * e.y;
}

vec3 vmu_lcd(vec2 uv) {
	vec2 dots = (uv - LCD_DOTS.xy) / LCD_DOTS.zw;
	vec2 icon = (uv - LCD_ICONS.xy) / LCD_ICONS.zw;
	float in_dots = lcd_inside(dots, max(fwidth(dots), vec2(1e-5)));
	vec3 col = mix(LCD_PAPER, pixel_aa_fast(source_tex, dots).rgb, in_dots);

	float lit = icons_lit[int(clamp(icon.x * 4.0, 0.0, 3.0))];
	float segment = texture(icon_tex, icon).r;
	float shadow = texture(icon_tex, icon - LCD_SHADOW_OFFSET).r;
	float in_icons = step(0.0, icon.x) * step(icon.x, 1.0) * step(0.0, icon.y) * step(icon.y, 1.0);
	float ink = max(segment * mix(LCD_GHOST, 1.0, lit), shadow * LCD_SHADOW * lit);
	return mix(col, LCD_INK, ink * in_icons);
}
