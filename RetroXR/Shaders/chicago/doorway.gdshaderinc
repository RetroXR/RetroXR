// What the other room's lamps send through the bedroom's open door, baked alone (RetroXR-models rooms/chicago/bake.py
// `spill`) on this room's own lightmap layout. Light adds, so it goes on top of the room's own as far as the door stands
// open; with the door shut or those lamps off `spill` is 0 and nothing is fetched.
uniform sampler2D spill_tex : source_color, filter_linear, repeat_disable;
// The map's range times how much of the doorway is clear (chicago_set.gd _apply_spill).
uniform float spill = 0.0;

vec3 doorway_light(vec2 uv) {
	if (spill <= 0.0) {
		return vec3(0.0);
	}
	return texture(spill_tex, uv).rgb * spill;
}
