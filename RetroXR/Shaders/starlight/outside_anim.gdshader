// The far signs that are not steady: the laundromat's buzzing S and the donut shop's OPEN 24 HRS. Drawn off in
// the projection; these tubes are drawn on top, and `lit` (per instance) is what the room's script flickers.
shader_type spatial;
render_mode unshaded, cull_back;

#include "res://Shaders/starlight/tonemap.gdshaderinc"

uniform vec3 color = vec3(0.05, 0.85, 1.0);
uniform float strength = 6.0;
uniform float exposure = 1.0;
instance uniform float lit = 1.0;

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 c = color * strength;
	float peak = max(c.r, max(c.g, c.b));
	ALBEDO = room_tonemap(mix(c, vec3(peak), 0.5 * pow(facing, 4.0)) * lit * exposure + vec3(0.004) * (1.0 - lit));
}
