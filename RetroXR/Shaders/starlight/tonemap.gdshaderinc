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
//
// All of it in half precision, which a Quest's GPU runs faster (-0.31 ms a frame in Chicago, -0.16 in
// the Starlight, at 1.25x). Sixteen bits hold it because the contrast curve is written about the middle of the range, where
// its terms are small and do not cancel: the same curve to 0.07 of a 1/255 step on average and 0.64 at worst,
// the darks included (at most 0.21 under 30). It needs RetroXR's engine: stock Godot's shader pass left
// half-precision code SLOWER than this one was in full (engine-patches.md, "respv").

// ROOM_SCENE_LINEAR (defined ahead of the include by a room drawn for the path tracer, chicago_set.gd _scene_linear) hands
// the scene's own light on: there one curve, the Environment's, maps the whole picture.

vec3 room_tonemap(vec3 scene) {
#ifdef ROOM_SCENE_LINEAR
	return scene;
#else
	const mediump mat3 inset = mat3(vec3(0.842479062253094, 0.0423282422610123, 0.0423756549057051),
	                                vec3(0.0784335999999992, 0.878468636469772, 0.0784336),
	                                vec3(0.0792237451477643, 0.0791661274605434, 0.879142973793104));
	const mediump mat3 outset = mat3(vec3(1.19687900512017, -0.0528968517574562, -0.0529716355144438),
	                                 vec3(-0.0980208811401368, 1.15190312990417, -0.0980434501171241),
	                                 vec3(-0.0990297440797205, -0.0989611768448433, 1.15107367264116));
	mediump vec3 v = scene;
	// The least a half holds at full precision: under the encoding's own floor, so black is still its black.
	v = max(inset * v, vec3(6.2e-5));
	// -12.47393..4.026069 EV to -1..1.
	mediump vec3 t = clamp(log2(v) * 0.1212126 + 0.5119890, -1.0, 1.0);
	mediump vec3 x = (((((0.242188 * t + 0.198750) * t - 0.641563) * t - 0.568500) * t + 0.606013) * t + 0.870200) * t + 0.291493;
	mediump vec3 d = clamp(outset * x, 0.0, 1.0);
	// AgX's display value back to linear through the exact piecewise sRGB curve, the one Godot encodes the
	// screen with, so the screen gets AgX's value. A plain 2.2 power lost the darks: a display value of 0.045
	// (a neon's halo on a black wall) reached the screen as 3.6/255 instead of 11/255.
	return mix(d * 0.0773994, pow((d + 0.055) * 0.9478673, vec3(2.4)), step(vec3(0.04045), d));
#endif
}
