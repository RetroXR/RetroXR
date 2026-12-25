// What the player has put on a wall, a floor or a ceiling (the game's Room Options; set_room_option in starlight_set.gd
// and chicago_set.gd): a color over the surface's texture, and how another texture is laid on it.
//
// A finish is laid by where the surface is and which way it faces, not by the model's UVs. Those run backward on some of
// a room's walls, which plaster does not show and a picture with writing on it does. The surface's own texture keeps the
// model's: it was drawn for them.

uniform vec3 tint : source_color = vec3(1.0);
// The meters one tile of the finish covers, across and up. 0: the surface's own UVs.
uniform vec2 finish_tile = vec2(0.0);

varying vec2 finish_uv;

// From vertex(), with UV, VERTEX and NORMAL. Up the picture is up a wall and toward -Z on a floor or a ceiling; a
// wall's picture stands on the floor (y 0).
vec2 finish_lay(vec2 own, vec3 at, vec3 facing) {
	if (finish_tile.x <= 0.0) {
		return own;
	}
	vec3 up = abs(facing.y) > 0.5 ? vec3(0.0, 0.0, -1.0) : vec3(0.0, 1.0, 0.0);
	return vec2(dot(at, cross(up, facing)), -dot(at, up)) / finish_tile;
}
