// The robot gamer's cameo (TileCameo) on a card at the back of a tile's box, behind
// the thing: one frame of a sheet of whole-tile frames laid out `cols` across, read
// with texelFetch so its pixels stay square, cut by alpha. `crop` is the part of the
// square frame the box's back shows (MenuTileStage.crop_for).
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled, fog_disabled;

uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;
uniform int frame = 0;
uniform int cols = 8;
uniform int cell = 128;
uniform vec4 crop = vec4(0.0, 0.0, 1.0, 1.0);

void fragment() {
	vec2 art = (crop.xy + UV * crop.zw) * float(cell);
	ivec2 at = clamp(ivec2(floor(art)), ivec2(0), ivec2(cell - 1));
	ivec2 origin = ivec2(frame % cols, frame / cols) * cell;
	vec4 c = texelFetch(sheet, origin + at, 0);
	if (c.a < 0.5) {
		discard;
	}
	ALBEDO = c.rgb;
}
