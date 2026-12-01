// The parked cars and the neighbors' facades along the walkway: unlike the rest of the lot they do not take the
// projection. A face the projection point never saw the front of reads whatever stood in front of it along that
// ray: from the side a car smeared into stripes, and the facades, which the point sees from behind, came out as
// the shops' interiors (white beside the laundry, black beside the empty unit).
// Cycles bakes their light, reflections included, into a texture of their own (render_outside.py), stored as
// (L / light_range) in sRGB like the lightmaps. The falling rain is the projected lot's, in the panorama's frame,
// so it runs across the cars as it does across everything behind them.
shader_type spatial;
render_mode unshaded, cull_back;

#include "res://Shaders/starlight/tonemap.gdshaderinc"

uniform sampler2D baked : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D streak_tex : filter_linear_mipmap, repeat_enable;
uniform mat4 to_local;
uniform vec3 proj_p;
uniform vec4 range_rad;     // az_min, az_max, el_min, el_max
uniform float light_range = 4.0;
uniform float exposure = 1.0;
uniform float rain = 0.06;

varying vec3 lpos;

void vertex() {
	lpos = (to_local * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 col = texture(baked, UV).rgb * light_range;
	vec3 d = normalize(lpos - proj_p);
	float az = atan(d.x, d.z);
	float el = asin(clamp(d.y, -1.0, 1.0));
	vec2 puv = vec2((range_rad.y - az) / (range_rad.y - range_rad.x), (range_rad.w - el) / (range_rad.w - range_rad.z));
	float r = texture(streak_tex, vec2(puv.x * 9.0, puv.y * 1.3 - TIME * 1.7)).r;
	col += (col * 0.6 + vec3(0.02, 0.022, 0.03)) * r * rain;
	ALBEDO = room_tonemap(col * exposure);
}
