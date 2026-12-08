// A menu tile's box (MenuTileStage): a lit display case, not a gray hole.
//
// The walls keep the mesh's vertex colors, the tile's own color at the mouth going
// down to near black at the back, read as sRGB as the theme gives them. Over that:
// a soft pool of light on the back wall and the floor, as from a lamp along the top
// of the mouth, the lamp itself a thin glow along the top inside edge, and shading
// where two walls meet, so the box reads as a recess and the thing as standing in
// it. Unshaded and cheap: a few exp() per pixel, no texture.
//
// Every length is a share of the box's own size (read off its transform), so a
// wide box and a tall one are lit alike. The mesh carries a normal per wall, into
// the box, which says which wall a pixel is on.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

uniform vec3 light_tint : source_color = vec3(0.93, 0.95, 1.0);
// The lamp's pool on the back wall (the floor and side walls take less).
uniform float pool : hint_range(0.0, 1.0) = 0.09;
// The lamp along the top of the mouth.
uniform float lamp : hint_range(0.0, 2.0) = 0.3;
// How dark the corners go.
uniform float occlusion : hint_range(0.0, 1.0) = 0.5;

varying vec3 at;
varying vec3 facing;
varying vec3 size;

void vertex() {
	at = VERTEX;
	facing = NORMAL;
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void fragment() {
	vec3 base = to_linear(COLOR.rgb);
	vec3 side = abs(facing);
	float across = min(size.x, size.y);
	float lit = 0.0;
	if (side.z > 0.5) {
		// The back wall: the pool, a little above the middle.
		vec2 q = (at.xy - vec2(0.0, 0.16)) / vec2(0.6, 0.68);
		lit = pool * exp(-2.4 * dot(q, q));
	} else if (side.y > 0.5 && facing.y > 0.0) {
		// The floor: lit toward the back, where the lamp's light comes down.
		vec2 q = vec2(at.x / 0.62, (at.z + 0.6) / 0.55);
		lit = pool * 0.75 * exp(-2.0 * dot(q, q));
	} else if (side.x > 0.5) {
		// A side wall: the light falls across its top and toward the back.
		lit = pool * 0.55 * smoothstep(-0.35, 0.5, at.y) * smoothstep(0.0, 0.35, -at.z);
	} else {
		// The ceiling: the lamp, a thin line just inside the mouth.
		float from_mouth = -at.z * size.z;
		float u = (from_mouth - 0.05 * across) / (0.022 * across);
		lit = lamp * exp(-u * u) * smoothstep(0.5, 0.42, abs(at.x));
	}
	// Shading where this wall meets another (none at the open mouth).
	vec3 gap = vec3((0.5 - abs(at.x)) * size.x, (0.5 - abs(at.y)) * size.y, (1.0 + at.z) * size.z);
	float reach = 0.07 * across;
	float dark = 0.0;
	if (side.x < 0.5) {
		dark += exp(-gap.x / reach);
	}
	if (side.y < 0.5) {
		dark += exp(-gap.y / reach);
	}
	if (side.z < 0.5) {
		dark += exp(-gap.z / reach);
	}
	float shade = 1.0 - occlusion * min(dark, 1.0);
	ALBEDO = (base + to_linear(light_tint) * lit) * shade;
}
