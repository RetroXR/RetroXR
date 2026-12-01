// Everything inside that glows: the neon, the EXIT letters, the spot and troffer lenses, the blacklight tubes.
//
// One material for all of them. A tube's UV.x picks its slot, (slot + 0.5) / 8 (params.EMISSIVE_SLOTS), and
// `palette` holds each slot's color times its intensity for the light state, so a switch rewrites eight
// vectors rather than swapping materials. A tube is brightest down the middle, where it faces the eye.
shader_type spatial;
render_mode unshaded, cull_back;

#include "res://Shaders/starlight/tonemap.gdshaderinc"

uniform vec3 palette[8];
uniform float exposure = 1.0;
uniform float core = 0.12;     // AgX already whitens a bright tube's middle; this only adds a touch

void fragment() {
	int slot = clamp(int(UV.x * 8.0), 0, 7);
	vec3 c = palette[slot];
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float peak = max(c.r, max(c.g, c.b));
	vec3 col = mix(c, vec3(peak), core * pow(facing, 4.0));
	ALBEDO = room_tonemap(col * mix(0.6, 1.0, facing) * exposure);
}
