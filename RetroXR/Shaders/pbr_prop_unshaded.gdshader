shader_type spatial;

// The headset lighting path for a PROP — a console, a television, a table.
//
// The shell got this treatment first and the props were left on Godot's
// lighting, which turned out to be where the frame went next. Measured on a
// Quest 3 at eye buffer 1.75x with the shell already baked: the shell is 22% of
// the frame, and the props are 24% — five high-polygon draws carrying the
// machines and the sets. Substituting a constant-colour fragment shader for
// that pipeline took 21.6% off the whole frame, which is more than the shell was
// still worth.
//
// Unlike `pbr_surface_unshaded` this samples the prop's OWN maps through its own
// UVs, because a console's albedo is authored art rather than a tiling surface.
// Everything else is the same idea: no light loop, no shadow maps, no probes —
// the lighting comes from the room's baked irradiance volume, indexed by world
// position, at two texture fetches and no arithmetic.
//
// A prop that is picked up and carried keeps working, and correctly: it samples
// the volume wherever it now is, so a console lifted toward the ceiling globe
// brightens. That is the whole reason the volume is indexed by position rather
// than baked per-object.

render_mode blend_mix, depth_draw_opaque, cull_back, unshaded;

// NATIVE_PARAMS (PropLighting._live_shader): the surface keeps its own StandardMaterial3D and only the renderer's
// shader under it is this one. The uniforms take the names the engine pushes that material's properties by, so a
// script that recolours its material still reaches the screen.
#ifdef NATIVE_PARAMS
#define albedo_color albedo
#define albedo_tex texture_albedo
#define normal_tex texture_normal
#define has_albedo_tex true
#define has_normal_tex true
// A mapped metal draws as no metal and a mapped roughness at its map's usual level, as PropLighting._translate has it.
uniform float metallic_share = 1.0;
uniform float roughness_share = 1.0;
#endif

// FINISH_MAP (PropLighting._finish_mapped): many parts of many finishes are one mesh, and each vertex's UV points at its
// part's own metal (red) and roughness (green). Read once a vertex: a part's vertices all point at one texel.
#ifdef FINISH_MAP
uniform sampler2D texture_metallic : hint_default_white, filter_nearest;
varying flat vec2 v_finish;
#endif

// SEE_THROUGH (PropLighting._see_through): the material is see-through and its alpha is written. An opaque prop must
// never write one (the note at the end). ALPHA_CUT: a cutout, dropped under the material's own threshold.
#ifdef ALPHA_CUT
uniform float alpha_scissor_threshold : hint_range(0.0, 1.0) = 0.5;
#endif

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform sampler2D emission_tex : source_color, filter_linear_mipmap;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform vec3 emission_color : source_color = vec3(0.0);
uniform float emission_energy = 0.0;
#ifndef NATIVE_PARAMS
uniform bool has_albedo_tex = false;
uniform bool has_normal_tex = false;
#endif
uniform bool has_emission_tex = false;
uniform float normal_scale : hint_range(0.0, 2.0) = 1.0;
// The source material's metallic and roughness (scalars; a prop with a metallic
// MAP keeps 0 here, see PropLighting._translate). A metal has no diffuse at all:
// its colour is what it reflects, tinted by its albedo. Left out, a near-white
// metal (the closet door's knob: albedo 0.95, metallic 1) was drawn as matte
// white paint on a headset while the desktop showed it chrome.
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float roughness : hint_range(0.0, 1.0) = 1.0;
// How much of a non-metal's specular is drawn (see DIELECTRIC_F0). 0 skips it.
uniform float dielectric_specular : hint_range(0.0, 1.0) = 1.0;
uniform vec3 uv1_scale = vec3(1.0);
uniform vec3 uv1_offset = vec3(0.0);

#ifdef SURFACE_UV
// A prop on `pbr_surface` (the table's wood, the storage box's cardboard) has
// no authored UVs worth the name: its meshes are BoxMeshes, whose UVs run 0..1
// per face whatever the size. PropLighting builds this variant for them with
// `#define SURFACE_UV` prepended, so the UV is picked from position exactly as
// `pbr_surface_common.gdshaderinc` `shell_uv()` does on the desktop, and the
// colour is `shell_albedo()`'s tint / paint-over. Props without the define pay
// nothing for it: no extra varyings, no branch.
uniform float tiles_per_metre = 0.75;
uniform bool object_space = false;
uniform bool swap_uv = false;
uniform vec2 uv_offset = vec2(0.0);
uniform float paint_over : hint_range(0.0, 1.0) = 0.0;
varying vec3 v_local_pos;
varying vec3 v_local_normal;
#endif

// The room's baked irradiance volume, shared with the shell.
uniform sampler3D gi_irr : filter_linear, repeat_disable;
uniform sampler3D gi_dir : filter_linear, repeat_disable;
uniform vec3 gi_min = vec3(0.0);
uniform vec3 gi_size = vec3(1.0);
// The shell's daylight scale, so a prop darkens with the walls when the time
// lever or the blinds move. See `shell_gi.gdshaderinc`.
uniform vec3 gi_tint = vec3(1.0);

// Lambert to black at the terminator reads as a seam on a large flat panel like
// a television's side. Same small wrap the shell uses.
uniform float diffuse_wrap : hint_range(0.0, 1.0) = 0.12;

// A prop that leaves the volume — carried out of the room, or a machine spawned
// beyond it — would otherwise clamp to the volume's edge texel and take that
// wall's lighting with it. This is the level it falls back to instead.
uniform vec3 outside_light : source_color = vec3(0.35, 0.33, 0.30);

// A volume whose light is the same everywhere -- a room lit only by directional
// lights and ambient, which is passthrough -- has no edge to leave: every prop
// takes it wherever it stands, never `outside_light`. Fitted to a box it was a
// 1.2 m island round the room's origin, and a 2 m table drew its middle lit and
// its ends and legs near black (RuntimePropVolume.is_uniform).
uniform bool gi_unbounded = false;

// How far in front of itself, in metres, a surface reads the volume. 0, but where one volume holds two rooms: its texel
// is thicker than the wall between them, so a shut door read both, and its dark side glowed with the lit room's light
// (RuntimePropVolume.reads_ahead: the light in the room that side faces).
uniform float gi_ahead = 0.0;

// How far inside the volume's face that fallback is fully faded out. A hand's
// width: enough that a prop leaving the room does not pop, small enough that a
// surface standing ON the boundary - which every wall in a room does, since the
// volume is fitted to the shell - still reads its own baked lighting.
const float GI_FADE_METRES = 0.125;

// How deep the core shadow on a surface's far side goes (see `far_side` in fragment), as a share of the light
// that is not from the baked direction, at a fully directional texel.
const float FAR_SIDE_DIP = 1.0;

// What a metal reflects where it is not catching the light: the room around it,
// whose mean radiance is roughly the irradiance times a room's mean albedo. A
// guess at that albedo, judged against the desktop's Godot-lit render of the
// knob (`bedroom_probe --stills=closet_knob`, with and without --shell-unshaded).
const float METAL_ROOM_ALBEDO = 0.35;
// Cap on the highlight, as a multiple of the irradiance: a smooth metal's lobe
// normalised to its width runs to hundreds, and the mobile framebuffer clips.
const float METAL_HIGHLIGHT_MAX = 3.0;
// The reflected room's level looking down and looking up, about METAL_ROOM_ALBEDO.
const float METAL_FLOOR = 0.3;
// A plastic's (or paint's, or wood's) reflectance face on: Godot's default
// `specular` 0.5 is this 4%.
const float DIELECTRIC_F0 = 0.04;
const float METAL_CEILING = 1.6;

#include "res://Shaders/screen_glow.gdshaderinc"

varying vec3 v_world_pos;
varying vec3 v_world_normal;
// NO_NORMAL_MAP (PropLighting._without_normal_map, for every surface with no normal map: 87% of the prop
// vertices in a measured bedroom) leaves tangents out altogether. Reading TANGENT or BINORMAL here makes Godot
// unpack each vertex's tangent (a sine and a cosine on a compressed mesh), turn the tangent and binormal into
// view space and hand them on, and this shader then made world-space copies of its own: all of it per vertex,
// on a pass the headset spends a third of its GPU time shading vertices in (performance.md). The define drops
// both sets; `has_normal_tex` alone, a uniform, could only skip the fragment's half.
#ifndef NO_NORMAL_MAP
varying vec3 v_world_tangent;
varying vec3 v_world_binormal;
#endif


#ifdef VERTEX_GI
varying vec3 v_light;
varying vec3 v_room;
varying vec4 v_direction;
#endif

// VERTEX_COLOR (PropLighting._vertex_colored): the material multiplies its albedo by the mesh's vertex colors, which
// a model's painted-in shading arrives as. Left out, such a material stayed off the bake and drew its raw color: the
// burgundy bean bag was pink on a Quest (2026-12-24). VERTEX_COLOR_SRGB: they are sRGB, not a glTF's linear ones.
void vertex() {
#ifdef VERTEX_COLOR_SRGB
	COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92,
		lessThan(COLOR.rgb, vec3(0.04045)));
#endif
	UV = UV * uv1_scale.xy + uv1_offset.xy;
#ifdef FINISH_MAP
	v_finish = textureLod(texture_metallic, UV, 0.0).rg;
#endif
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
#ifdef VERTEX_GI
	vec3 uvw = (v_world_pos - gi_min) / gi_size;
	vec3 slack = min(uvw, vec3(1.0) - uvw) * gi_size / GI_FADE_METRES;
	float inside = gi_unbounded ? 1.0 : clamp(min(slack.x, min(slack.y, slack.z)), 0.0, 1.0);
	uvw += v_world_normal * gi_ahead / gi_size;
	vec4 dr = textureLod(gi_dir, uvw, 0.0);
	vec3 l = normalize(dr.rgb * 2.0 - 1.0);
	vec3 irr = textureLod(gi_irr, uvw, 0.0).rgb * gi_tint;
	float d = dot(v_world_normal, l);
	float ndl = clamp((d + diffuse_wrap) / (1.0 + diffuse_wrap), 0.0, 1.0);
	float nb = max(-d, 0.0);
	float far_side = 1.0 - FAR_SIDE_DIP * dr.a * (1.0 - nb) * smoothstep(0.0, 0.35, nb);
	v_light = mix(outside_light, irr * mix(far_side, ndl, dr.a), inside);
	v_room = mix(outside_light, irr, inside);
	v_direction = vec4(l, dr.a);
#endif
#ifndef NO_NORMAL_MAP
	v_world_tangent = normalize((MODEL_MATRIX * vec4(TANGENT, 0.0)).xyz);
	v_world_binormal = normalize((MODEL_MATRIX * vec4(BINORMAL, 0.0)).xyz);
#endif
#ifdef SURFACE_UV
	v_local_pos = VERTEX;
	v_local_normal = normalize(NORMAL);
#endif
}


void fragment() {
#ifdef NATIVE_PARAMS
	float metal = metallic * metallic_share;
	float rough = roughness * roughness_share;
#else
	float metal = metallic;
	float rough = roughness;
#endif
#ifdef FINISH_MAP
	metal *= v_finish.r;
	rough *= v_finish.g;
#endif
	vec2 uv = UV;
#ifdef SURFACE_UV
	{
		vec3 an = abs(object_space ? v_local_normal : v_world_normal);
		vec3 p = object_space ? v_local_pos : v_world_pos;
		if (an.y > max(an.x, an.z)) {
			uv = p.xz;
		} else if (an.x > an.z) {
			uv = p.zy;
		} else {
			uv = p.xy;
		}
		if (swap_uv) {
			uv = uv.yx;
		}
		uv = uv * tiles_per_metre + uv_offset;
	}
#endif
	vec3 base = albedo_color.rgb;
	float see = albedo_color.a;
	if (has_albedo_tex) {
		vec4 texel = texture(albedo_tex, uv);
		base *= texel.rgb;
		see *= texel.a;
	}
#ifdef SURFACE_UV
	base = mix(base, albedo_color.rgb, paint_over);
#endif
#ifdef VERTEX_COLOR
	base *= COLOR.rgb;
	see *= COLOR.a;
#endif

#ifdef VERTEX_GI
	// Keep a per-eye plastic highlight. Never interpolate a highlight across a broad face.
	vec3 n = normalize(v_world_normal);
	vec3 v = normalize(mat3(INV_VIEW_MATRIX) * VIEW);
	vec3 r = reflect(-v, n);
	float gloss = 1.0 - rough;
	float power = exp2(10.0 * gloss + 1.0);
	float rl = clamp(dot(r, normalize(v_direction.xyz)), 0.0, 1.0);
	float lobe = pow(rl, power) * (power + 2.0) * 0.125 * v_direction.a;
	float sky = mix(METAL_FLOOR, METAL_CEILING, smoothstep(-0.7, 0.8, r.y));
	float edge = 1.0 - clamp(dot(n, v), 0.0, 1.0);
	float f = DIELECTRIC_F0 + (1.0 - DIELECTRIC_F0) * edge * edge * edge * edge * edge * gloss * gloss;
	vec3 spec = v_room * (METAL_ROOM_ALBEDO * sky + min(lobe, METAL_HIGHLIGHT_MAX));
	vec3 colour = mix(base * v_light, spec, f * dielectric_specular);
#else
	vec3 n = normalize(v_world_normal);
	vec3 face = n;
#ifndef NO_NORMAL_MAP
	if (has_normal_tex) {
		// Z reconstructed, not read: a hint_normal map compresses to two-channel
		// EAC_RG11 here, and taking a blue channel that does not exist points
		// every normal into the surface. The shell shader learned this the
		// expensive way - it zeroed N.L on every light in the room.
		vec2 nxy = (texture(normal_tex, uv).rg * 2.0 - 1.0) * normal_scale;
		vec3 tn = vec3(nxy, sqrt(max(1.0 - dot(nxy, nxy), 0.0)));
		// On `n`, not v_world_normal: the double-sided variant flips `n` for a back
		// face above, and rebuilding from the varying undid it (an open door went gray).
		n = normalize(mat3(v_world_tangent, v_world_binormal, n) * tn);
	}
#endif

	// Where the fragment sits in the room's volume, and whether it is in it at
	// all. `inside` goes to 0 across the last texel rather than at the boundary,
	// so a prop carried out of the room fades to the fallback instead of popping.
	vec3 uvw = (v_world_pos - gi_min) / gi_size;
	// The fade band is a fixed DISTANCE, not a fraction of the volume. `* 8.0`
	// made it an eighth of the room - 0.6 m in the bedroom, where every prop
	// stands well clear of the walls, but 1.35 m in the arcade, wide enough that
	// the walls themselves sat inside it and rendered as 70% of `outside_light`,
	// a constant that has nothing to do with the room they are in. Measured: the
	// arcade's walls came out about half the brightness of the desktop path.
	vec3 slack = clamp(min(uvw, vec3(1.0) - uvw) * gi_size / GI_FADE_METRES,
		vec3(0.0), vec3(1.0));
	float inside = gi_unbounded ? 1.0 : min(min(slack.x, slack.y), slack.z);

	vec3 c = clamp(uvw + face * gi_ahead / gi_size, vec3(0.0), vec3(1.0));
	vec4 dr = texture(gi_dir, c);
	vec3 l = normalize(dr.rgb * 2.0 - 1.0);
	float ndl = clamp((dot(n, l) + diffuse_wrap) / (1.0 + diffuse_wrap), 0.0, 1.0);
	vec3 irr = texture(gi_irr, c).rgb * gi_tint;
	// A surface turned away from the one baked direction gets none of it, and what is left of its light was one
	// constant: the far side of a door drew as a blank slab, no panel and no grain (luminance spread 0.3 of 255
	// against the desktop's 2.5), though as bright as it should be. So the far hemisphere is shaded as a painter
	// shades it: a core shadow past the terminator, and the room's light coming back toward the point that faces
	// straight away, which keeps the level it had. Scaled by how directional the light is there; a surface that
	// faces the light at all is untouched.
	float nb = clamp(dot(n, -l), 0.0, 1.0);
	float far_side = 1.0 - FAR_SIDE_DIP * dr.a * (1.0 - nb) * smoothstep(0.0, 0.35, nb);
	vec3 lit = irr * mix(far_side, ndl, dr.a);

	vec3 light = mix(outside_light, lit, inside) + screen_glow(v_world_pos, n);
	vec3 colour = base * light;
	// What the surface mirrors, shared by a metal and by plastic. No probe or
	// cube map here: the volume's dominant light direction stands in for the
	// bright part of the room (a highlight that tightens with smoothness) and
	// the irradiance for the rest. Per-eye VIEW, so the highlight sits right in
	// each eye.
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 r = reflect(-v, n);
	float gloss = 1.0 - rough;
	float power = exp2(10.0 * gloss + 1.0);
	float rl = max(dot(r, l), 0.0);
	float lobe = pow(rl, power) * (power + 2.0) * 0.125 * dr.a;
	// The room a ray sees is lighter above (walls, ceiling, the lamp) than
	// below (floor, furniture tops): a flat constant made the knob a disc.
	float sky = mix(METAL_FLOOR, METAL_CEILING, smoothstep(-0.7, 0.8, r.y));
	vec3 room = mix(outside_light, irr, inside);
	float nv = clamp(dot(n, v), 0.0, 1.0);
	if (dielectric_specular > 0.0 && metal < 1.0) {
		// Plastic mirrors 4% of the room face on, more toward grazing. Left out,
		// a black console was albedo times irradiance and nothing else: the
		// Genesis (albedo ~0.004 linear) drew as a featureless black blob on a
		// Quest while the desktop and the menu tile showed its moulding by its
		// sheen (2026-12-07, `DevTools/models/sega_dark_probe`). The grazing
		// rise is damped by roughness: a matte surface's edge does not mirror.
		float f = DIELECTRIC_F0 + (1.0 - DIELECTRIC_F0) * pow(1.0 - nv, 5.0) * gloss * gloss;
		vec3 spec = room * (METAL_ROOM_ALBEDO * sky + min(lobe, METAL_HIGHLIGHT_MAX));
		colour = mix(colour, spec, f * dielectric_specular);
	}
	if (metal > 0.0) {
		// A metal mirrors the room instead of scattering into it.
		// A broad sheen around the highlight, so a curved metal shows its form.
		float sheen = pow(rl, max(power * 0.0625, 1.0)) * dr.a;
		vec3 fresnel = mix(base, vec3(1.0), pow(1.0 - nv, 5.0));
		vec3 mirror = fresnel * room
			* (METAL_ROOM_ALBEDO * (sky + sheen) + min(lobe, METAL_HIGHLIGHT_MAX));
		colour = mix(colour, mirror, metal);
	}
#endif
	vec3 emission = emission_color * emission_energy;
	if (has_emission_tex) {
		emission *= texture(emission_tex, uv).rgb;
	}

	ALBEDO = colour + emission;
#ifdef SEE_THROUGH
	ALPHA = see;
#endif
#ifdef ALPHA_CUT
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor_threshold;
#endif
	// Opaque props must not write ALPHA: even 1.0 selects the transparent pass
	// and depth_draw_opaque then stops writing depth.
}
