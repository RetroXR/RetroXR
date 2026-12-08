shader_type canvas_item;
// One layer of a tile's little world drawn flat, under the tile's picture while its thing
// is not standing in its box yet (TileSceneBackdrop). The same reading as the box's cards
// (tile_scene_layer.gdshader): frames by TIME, a scroll per loop, whole art pixels.

uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;
uniform int frames = 1;
uniform float cycle_s = 24.0;
uniform float loop_s = 24.0;
uniform ivec2 cell = ivec2(128, 128);
uniform ivec2 rows = ivec2(0, 128);
uniform vec2 scroll = vec2(0.0);
// The square cut to the tile's shape: x0, y0, width, height of the part shown, 0..1.
uniform vec4 crop = vec4(0.0, 0.0, 1.0, 1.0);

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
	int frame = int(floor(mod(TIME, cycle_s) / cycle_s * float(frames) + 0.000001)) % frames;
	vec4 c = texelFetch(sheet, ivec2(frame * cell.x + ax, ry), 0);
	if (c.a < 0.5) {
		discard;
	}
	COLOR = vec4(c.rgb, 1.0);
}
