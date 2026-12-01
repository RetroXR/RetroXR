// The room tonemaps its own surfaces, with AgX, the view transform its Cycles references are rendered through.
//
// Why here and not in the Environment: the Mobile renderer keeps its HDR buffer in RGB10A2 with a 2.0 range,
// so a neon tube at radiance 9 was clipped to pink-white before any tonemapper saw it, and the room looked
// different on a Quest than on a desktop. Every room surface is the room's own unshaded shader, so each one
// maps its scene-linear value to AgX's display value and hands Godot the linear equivalent; the Environment's
// tonemapper is Linear and only ever sees values at or under 1.
//
// The curve is Benjamin Wrensch's fit of Blender's AgX ("Minimal AgX Implementation", MIT License, Copyright (c)
// Missing Deadlines / Benjamin Wrensch): Blender's default look, its inset and outset matrices, a log2 encoding
// over -12.47..4.03 EV and a sixth-order fit of its contrast curve.

vec3 _agx_contrast(vec3 x) {
	vec3 x2 = x * x;
	vec3 x4 = x2 * x2;
	return 15.5 * x4 * x2 - 40.14 * x4 * x + 31.96 * x4 - 6.868 * x2 * x + 0.4298 * x2 + 0.1191 * x - 0.00232;
}

vec3 room_tonemap(vec3 v) {
	const mat3 inset = mat3(vec3(0.842479062253094, 0.0423282422610123, 0.0423756549057051),
	                        vec3(0.0784335999999992, 0.878468636469772, 0.0784336),
	                        vec3(0.0792237451477643, 0.0791661274605434, 0.879142973793104));
	const mat3 outset = mat3(vec3(1.19687900512017, -0.0528968517574562, -0.0529716355144438),
	                         vec3(-0.0980208811401368, 1.15190312990417, -0.0980434501171241),
	                         vec3(-0.0990297440797205, -0.0989611768448433, 1.15107367264116));
	const float min_ev = -12.47393;
	const float max_ev = 4.026069;
	v = inset * max(v, vec3(1e-10));
	v = clamp(log2(v), min_ev, max_ev);
	v = (v - min_ev) / (max_ev - min_ev);
	v = _agx_contrast(v);
	v = clamp(outset * v, vec3(0.0), vec3(1.0));
	// AgX's display value back to linear through the exact piecewise sRGB curve, the one Godot encodes the
	// screen with, so the screen gets AgX's value. A plain 2.2 power lost the darks: a display value of 0.045
	// (a neon's halo on a black wall) reached the screen as 3.6/255 instead of 11/255.
	return mix(v / 12.92, pow((v + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), v));
}
