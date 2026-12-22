// The balcony's snow: baked light like every other surface, and on top of it the relief of a scanned snow surface
// (Poly Haven snow_02, CC0), lit from where the light really comes: the balcony's lamp, the room through the glass,
// the sky. Still unshaded and one draw: three fetches and a little arithmetic, no light loop.
//
// The relief only TURNS the baked light (a ratio against the smooth surface the bake saw), so the snow keeps the
// brightness the lightmap gives it. Both textures are laid on the room's own floor plan (x, z), a tile a meter, so
// the color and the relief agree whatever the mesh's UVs are. relief_tex: R, G the surface normal's x and z (0.5 is
// level), B the crystals that catch the lamp.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

#include "res://Shaders/starlight/tonemap.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D light_tex : source_color, filter_linear, repeat_disable;
uniform float light_range = 4.0;
uniform float exposure = 1.0;
uniform float tile = 1.0;                       // meters a tile
uniform float relief = 1.0;
uniform float sparkle = 0.5;
uniform vec3 lamp_pos = vec3(0.4, 2.7, 3.85);   // the balcony's two lamps, in the room's frame:
uniform vec3 lamp_pos2 = vec3(5.65, 2.7, 3.85); // the light comes from the nearer, turning from one to the other
uniform vec3 lamp_color = vec3(1.0, 0.86, 0.66);
uniform vec3 room_dir = vec3(0.0, 0.45, -1.0);  // toward the room's glass, from the snow
uniform float lamp = 0.0;                       // how much of the light each source is: set with the light state
uniform float room = 0.0;
uniform float sky = 0.35;

varying vec3 lpos;
varying vec3 lnorm;
varying vec3 lcam;

void vertex() {
	lpos = VERTEX;
	lnorm = NORMAL;
	lcam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec2 uv = lpos.xz / tile;
	vec3 a = texture(albedo_tex, uv).rgb;
	vec3 r = texture(relief_tex, uv).rgb;
	vec3 g = normalize(lnorm);
	// laid on the floor plan, the relief smears down a steep face (a ridge's flank, a mound's rim): none there
	float level = smoothstep(0.55, 0.9, g.y);
	vec3 n = normalize(g + vec3(r.x * 2.0 - 1.0, 0.0, r.y * 2.0 - 1.0) * (relief * level));
	vec3 to_a = lamp_pos - lpos;
	vec3 to_b = lamp_pos2 - lpos;
	float da = dot(to_a, to_a);
	float db = dot(to_b, to_b);
	vec3 to_lamp = normalize(to_a / (da * da) + to_b / (db * db));
	vec3 l = to_lamp * lamp + normalize(room_dir) * room + vec3(0.0, sky, 0.0);
	float shade = clamp(dot(n, l) / max(dot(g, l), 0.05), 0.35, 1.8);
	vec3 light = texture(light_tex, UV2).rgb * light_range * shade;
	vec3 v = normalize(lcam - lpos);
	float glint = r.z * level * pow(max(dot(n, normalize(to_lamp + v)), 0.0), 48.0) * lamp * sparkle;
	ALBEDO = room_tonemap((a * light + lamp_color * glint) * exposure);
}
