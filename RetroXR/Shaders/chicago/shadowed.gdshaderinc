// The desktop's lit half of the room's shell (baked_surface_shadowed, baked_snow_shadowed): the baked look, darkened
// where something the player brought stands between one of the room's lamps and the surface. The Starlight Arcade's
// baked_surface_shadowed does the same; this is its arrangement, with two things the Chicago High-Rise needs on top.
//
// The light is still all baked (EMISSION, tonemapped as the Quest's is). chicago_set.gd gives every lamp that casts a
// shadowless negative twin that reaches nothing but the shell's render layer, so on the shell a lamp and its twin
// cancel wherever the lamp is unblocked and leave minus the blocked light where it is not. shadow_total() works the
// lamps' unblocked total out here (Godot's own falloff, decay 1, from the uniforms chicago_set.gd keeps current), so
// what darkens the baked color is the FRACTION of the lamps' light here that is blocked, whatever the bake's scale.
// Gray, so a shadow keeps the room's hue.
//
// 1. Only the room's lamps count. light() reads a light only when its specular amount is the room's tag
//    (ROOM_LIGHT_SPECULAR in chicago_set.gd, twice of it in SPECULAR_AMOUNT): anything else lighting the shell (a TV's
//    glow, a lamp the player brought) would be multiplied by the color over the lamps' total, which in the dark room
//    is the color over 0.01, and burn the wall white. The bedroom's lamps carry a tag of their own (room_tag), so a
//    lamp through the wall is nothing to the other room's shell.
// 2. The dark room. With every lamp off the total is zero and nothing is drawn but EMISSION.

const int MAX_LIGHTS = 8;
const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);
// 2 x the light_specular of this shell's lamps (chicago_set.gd's ROOM_LIGHT_SPECULAR 0.37, BED_LIGHT_SPECULAR 0.43):
// SPECULAR_AMOUNT is twice a light's light_specular
uniform float room_tag = 0.74;

// How much of the baked color a fully blocked lamp takes away: 1 is all of it (the rest is bounce, which a prop
// does not block).
uniform float shadow_strength = 0.75;
uniform int light_count = 0;
// World position, and 1 / range.
uniform vec4 light_pos[MAX_LIGHTS];
// The way the light shines, and the cosine of a spot's cone (-2: not a spot).
uniform vec4 light_dir[MAX_LIGHTS];
// Its luma times energy; 0 while it is switched off.
uniform float light_lum[MAX_LIGHTS];
uniform float cone_attenuation = 1.0;

// The room's lamps' unblocked light at a world point and normal, as Godot's lights would give it (luma).
float shadow_total(vec3 wp, vec3 wn) {
	float total = 0.0;
	for (int i = 0; i < light_count; i++) {
		if (light_lum[i] <= 0.0) {
			continue;
		}
		vec3 rel = light_pos[i].xyz - wp;
		float d = max(length(rel), 1e-4);
		vec3 l = rel / d;
		float nd = d * light_pos[i].w;
		nd *= nd;
		nd *= nd;
		nd = max(1.0 - nd, 0.0);
		float att = nd * nd / d;
		float cone = light_dir[i].w;
		if (cone > -1.5) {
			float scos = max(dot(-l, light_dir[i].xyz), cone);
			float rim = max(1e-4, (1.0 - scos) / (1.0 - cone));
			att *= 1.0 - pow(rim, cone_attenuation);
		}
		total += light_lum[i] * att * max(dot(wn, l), 0.0);
	}
	return total;
}

void light() {
	if (abs(SPECULAR_AMOUNT - room_tag) < 0.01) {
		// Lambert, as Godot's own diffuse; LIGHT_COLOR carries a factor of PI (light_storage.cpp)
		float n = max(dot(NORMAL, LIGHT), 0.0);
		DIFFUSE_LIGHT += vec3(dot(LIGHT_COLOR, LUMA) / PI * n * ATTENUATION);
	}
}
