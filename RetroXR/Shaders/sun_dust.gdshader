// Dust in the sunlight: a quad a speck, each at a place in the box (the mesh holds it), drifting and wrapped back
// into the box in the vertex shader, and lit only where the sun really reaches it: inside the light's cone AND on a
// line from the sun through the open part of the window. One additive draw, no sorting, no depth written, and
// nothing runs on the CPU. A speck out of the light collapses to a point, so it covers no pixel.
//
// Added, by a premultiplied blend at alpha 0: blend_add also adds to the alpha, which filled the hole a TV on a headset
// layer shows through (screen_layer_hole.gdshader) and drew black over its picture.
//
// Everything is in the node's own space. SunDust (Scripts/Objects/room/sun_dust.gd) sets the uniforms.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 box_min;
uniform vec3 box_size = vec3(1.0);
uniform vec3 sun_pos;
uniform vec3 sun_dir = vec3(0.0, 0.0, 1.0);
uniform float cone_tan = 0.2;
uniform vec4 opening;                           // the window's hole: x, y of one corner, x, y of the other
uniform float bare_y = 0.0;                     // the blind hangs from the top of the hole down to here
uniform float leak = 0.0;                       // what comes between its slats
uniform float window_z = 0.0;
uniform vec3 light = vec3(0.0);                 // the sun's color and strength
uniform float speck = 0.0011;                   // radius (m)
uniform float min_px = 1.4;                     // never drawn smaller than this radius in pixels: it would shimmer
uniform vec3 settle = vec3(0.010, -0.007, 0.006);   // the room's slow air (m/s)
uniform float wander = 0.05;                    // how far the eddies carry a speck (m)
uniform vec2 near_fade = vec2(0.15, 0.45);      // this near the eye it is not drawn .. is drawn whole (m)

varying vec2 corner;
varying vec3 tint;

void vertex() {
	float r1 = UV2.x;
	float r2 = UV2.y;
	vec3 p = VERTEX - box_min + settle * TIME * (0.5 + r1);
	p += wander * vec3(sin(TIME * 0.23 + r2 * 40.0) + 0.4 * sin(TIME * 0.61 + r1 * 57.0),
			0.8 * sin(TIME * 0.19 + r1 * 31.0) + 0.3 * sin(TIME * 0.53 + r2 * 23.0),
			cos(TIME * 0.21 + r2 * 17.0) + 0.4 * cos(TIME * 0.57 + r1 * 43.0));
	p = mod(p, box_size);
	vec3 e = min(p, box_size - p) / 0.12;
	float bright = clamp(min(min(e.x, e.y), e.z), 0.0, 1.0);
	p += box_min;

	// in the cone, and through the window
	vec3 ray = p - sun_pos;
	float along = max(dot(ray, sun_dir), 0.001);
	float off_axis = length(ray - sun_dir * along) / (along * cone_tan);
	bright *= 1.0 - smoothstep(0.7, 1.0, off_axis);
	vec2 hole = sun_pos.xy + ray.xy * ((window_z - sun_pos.z) / max(ray.z, 0.001));
	vec2 in_hole = smoothstep(opening.xy, opening.xy + 0.05, hole) * (1.0 - smoothstep(opening.zw - 0.05, opening.zw, hole));
	bright *= in_hole.x * in_hole.y * mix(1.0, leak, smoothstep(bare_y - 0.03, bare_y + 0.03, hole.y));

	// a flat flake tumbling: mostly dull, a flash as it turns through the light
	float turn = 0.5 + 0.5 * sin(TIME * (0.35 + 0.9 * r2) + r1 * 90.0);
	bright *= 0.45 + 1.1 * pow(turn, 10.0);

	vec4 vp = VIEW_MATRIX * MODEL_MATRIX * vec4(p, 1.0);
	// dust throws light on, not back: brightest looking toward the sun
	vec3 to_sun = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(-ray, 0.0)).xyz);
	float toward = clamp(0.5 + 0.5 * dot(normalize(vp.xyz), to_sun), 0.0, 1.0);
	bright *= 0.3 + 1.2 * toward * toward * toward;
	bright *= smoothstep(near_fade.x, near_fade.y, -vp.z);

	// a speck under the smallest size is drawn at it and dimmed for the area it gained, in part: a full dimming
	// loses the far ones altogether
	float size = speck * (0.6 + 0.9 * r2 * r2);
	float px = 2.0 * -vp.z / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float drawn = max(size, px * min_px);
	bright *= size / drawn;

	corner = UV * 2.0 - 1.0;
	vp.xy += corner * (bright > 0.004 ? drawn : 0.0);
	POSITION = PROJECTION_MATRIX * vp;
	tint = light * bright;
}

void fragment() {
	float a = clamp(1.0 - dot(corner, corner), 0.0, 1.0);
	ALBEDO = tint * a;
	ALPHA = 0.0;
}
