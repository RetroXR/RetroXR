// The hole a screen's own layer shows through (ScreenLayer). Drawn on the glass, for the
// player's eyes only: it wipes the room's color and alpha there and keeps its depth, so
// the headset shows the layer lying behind the room's picture and whatever stands in
// front of the glass still covers it.
//
// A tube's rounded corners are not cut, by the same sums its own shader rounds them with
// (crt_mobile.gdshaderinc), so the cabinet shows there as it does without a layer. The
// layer's picture cannot be asked: a viewport drawn into a headset layer has no texture of
// its own to read (it reads black).
shader_type spatial;
render_mode unshaded, blend_mul, cull_back, depth_draw_always, shadows_disabled, fog_disabled;

#include "res://Shaders/crt_mobile.gdshaderinc"

uniform bool rounded = false;

void fragment() {
	if (rounded && crt_border(crt_warp(UV)) < 0.5) {
		discard;
	}
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
