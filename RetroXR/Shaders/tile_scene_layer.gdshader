shader_type spatial;
// One layer of a tile's little world (Tools/art/gen_tile_scenes.py), standing in the
// tile's box behind the thing (Scripts/UI/spawn_menu/menu_tile_stage.gd). A quad that fills
// the box across at its depth; what it shows is the scene's square cut to the tile's shape.
//
// Everything moves by TIME: the frames step through the sheet once a `cycle_s`, and the
// picture scrolls `scroll` art pixels a loop. The cycles divide the scene's loop and the
// loop divides TIME's rollover (an hour), so nothing jumps, ever, and every tile on the page
// moves in step with no script stepping it.
//
// Read with texelFetch, whole art pixels, so a pixel stays square and no frame bleeds into
// the next. Cut out at half alpha and drawn in the opaque pass: it writes depth, so the
// thing in front always covers it and never the other way round.
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled, fog_disabled;

uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;
uniform int frames = 1;
uniform float cycle_s = 24.0;
uniform float loop_s = 24.0;
// One frame's size in the sheet, art pixels: the scene's square, or a sprite.
uniform ivec2 cell = ivec2(128, 128);
// The rows of the scene's square the sheet holds: from rows.x, rows.y of them.
uniform ivec2 rows = ivec2(0, 128);
uniform vec2 scroll = vec2(0.0);
// A sprite stepped by its owner (the robot's cameo): this frame, not TIME's.
uniform int pick = -1;
// The square cut to the tile's shape: x0, y0, width, height of the part shown, 0..1.
instance uniform vec4 crop = vec4(0.0, 0.0, 1.0, 1.0);

void fragment() {
	vec2 art = (crop.xy + UV * crop.zw) * vec2(cell);
	float loop_t = mod(TIME, loop_s) / loop_s;
	ivec2 shift = ivec2(floor(scroll * loop_t + 0.000001));
	int ax = int(mod(floor(art.x) - float(shift.x), float(cell.x)));
	int ay = int(mod(floor(art.y) - float(shift.y), float(cell.y)));
	int ry = ay - rows.x;
	if (ry < 0 || ry >= rows.y) {
		discard;
	}
	int frame = pick >= 0 ? pick : int(floor(mod(TIME, cycle_s) / cycle_s * float(frames) + 0.000001)) % frames;
	vec4 c = texelFetch(sheet, ivec2(frame * cell.x + ax, ry), 0);
	if (c.a < 0.5) {
		discard;
	}
	ALBEDO = c.rgb;
}
