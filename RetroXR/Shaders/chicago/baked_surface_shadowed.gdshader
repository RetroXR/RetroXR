// The desktop's baked_surface: the same baked look, darkened where something the player brought stands between one
// of the room's lamps and the surface (shadowed.gdshaderinc says how). Never on a Quest: there the room keeps
// baked_surface's unshaded, two-fetch shape.
shader_type spatial;
render_mode cull_back, depth_draw_opaque, ambient_light_disabled, specular_disabled;

#include "res://Shaders/starlight/tonemap.gdshaderinc"
#include "res://Shaders/starlight/finish.gdshaderinc"
#include "res://Shaders/chicago/doorway.gdshaderinc"
#include "res://Shaders/chicago/shadowed.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D light_tex : source_color, filter_linear, repeat_disable;
uniform float light_range = 4.0;
uniform float exposure = 1.0;

void vertex() {
	finish_uv = finish_lay(UV, VERTEX, NORMAL);
}

void fragment() {
	vec3 a = texture(albedo_tex, finish_uv).rgb * tint;
	vec3 light = texture(light_tex, UV2).rgb * light_range;
	vec3 c = room_tonemap(a * light * exposure);
	// the other room's light through the door is no lamp of this room's: a shadow here takes none of it
	EMISSION = spill > 0.0 ? room_tonemap(a * (light + doorway_light(UV2)) * exposure) : c;
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	ALBEDO = c * shadow_strength / max(shadow_total(wp, wn), 0.01);
	METALLIC = 0.0;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
