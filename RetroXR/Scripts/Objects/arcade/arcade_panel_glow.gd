## ArcadePanelGlow — how a player's panel says "this one is yours to take": a glow on the deck in the player's own colour
## (the stick ball's: 1P red, 2P blue, 3P green, 4P yellow) and a "1P" bouncing over it, while it is aimed at or a hand is
## near; once taken, the glow goes and the glyph settles into a small steady badge that stays while it is played.
##
## One additive quad over the panel, drawn by a shader from a signed distance to the panel's rounded outline (or to a
## wheel's rim), so there is nothing to sort and no mesh to rebuild when a form changes its size. `style` picks the look.
class_name ArcadePanelGlow
extends Node3D

enum Style { RIM_SWEEP, POOL, MARCH }

## The look every panel uses.
static var style := Style.RIM_SWEEP

## How far the glow reaches beyond the panel's edge (the quad is this much bigger all round), metres.
const PAD := 0.035
## The glyph's height over the panel's middle, the bounce on top of it, and bounces a second.
const GLYPH_RISE := 0.12
const BOUNCE := 0.03
const BOUNCE_HZ := 1.5
## The badge (taken, not aimed at): this size, this high.
const BADGE_SCALE := 0.75
const BADGE_RISE := 0.13
## How fast the glow fades in and out (strength per second).
const FADE := 6.0
## The glow only greets a hand or an aim that arrives: lit this long, then it fades away at GLOW_LEAVE (strength per second)
## though the hand stays, and comes back only when the aim moves to a panel again. In VR the hand that presses the buttons
## is always near the panel, so a glow that lasted while it was near lit the whole game (the owner, 2026-12-10: "the
## player just wants to press the buttons with their fingers").
const GLOW_HOLD := 1.0
const GLOW_LEAVE := 1.5
## The badge after taking a panel: shown this long, then faded out over BADGE_FADE seconds.
const BADGE_HOLD := 3.0
const BADGE_FADE := 0.6

const _SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.2, 0.2, 1.0);
uniform vec2 half_size = vec2(0.14, 0.09);
uniform vec2 quad_half = vec2(0.17, 0.12);
uniform float corner = 0.02;
uniform int style = 0;
uniform float strength = 1.0;
uniform float ring_r = 0.0;
uniform float ring_w = 0.06;
// How far the quad reaches past the glow's outline: the glow fades to nothing over it, so the quad's edge never shows as a
// square round the panel (the owner, 2026-11-15).
uniform float pad = 0.035;

float sd_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * quad_half;
	p.y = -p.y;
	float d = ring_r > 0.0 ? abs(length(p) - ring_r) - ring_w * 0.5 : sd_box(p, half_size, corner);
	float inside = 1.0 - smoothstep(-0.002, 0.002, d);
	float g = 0.0;
	if (style == 0) {
		// A soft rim on the outline, a faint fill, and a gentle band of light sweeping across (toned down, the owner,
		// 2026-12-10: the brighter rim and quicker sweep were distracting).
		float rim = 0.6 * exp(-abs(d) / 0.004) + 0.3 * exp(-max(d, 0.0) / 0.012) * (1.0 - inside);
		float fill = inside * 0.06 * (0.5 + 0.5 * smoothstep(-0.05, 0.0, d));
		float span = (ring_r > 0.0 ? ring_r + ring_w : half_size.x) + 0.08;
		float sx = mix(-span, span, fract(TIME * 0.35));
		float sweep = inside * 0.22 * exp(-pow((p.x - p.y * 0.35 - sx) / 0.03, 2.0));
		g = rim + fill + sweep;
	} else if (style == 1) {
		// A pool of light that breathes, brightest toward its edge, with a halo round it.
		float pulse = 0.55 + 0.45 * sin(TIME * 4.0);
		float pool = inside * (0.18 + 0.35 * smoothstep(-0.07, 0.0, d));
		float halo = (1.0 - inside) * 0.6 * exp(-max(d, 0.0) / 0.012);
		g = (pool + halo) * pulse;
	} else {
		// Marquee bulbs chasing round, on a line 9 mm inside the edge.
		float s;
		if (ring_r > 0.0) {
			s = (atan(p.y, p.x) + PI) * ring_r;
		} else {
			vec2 b = half_size;
			if (b.x - abs(p.x) > b.y - abs(p.y)) {
				s = p.y < 0.0 ? p.x + b.x : 2.0 * b.x + 2.0 * b.y + (b.x - p.x);
			} else {
				s = p.x > 0.0 ? 2.0 * b.x + (p.y + b.y) : 4.0 * b.x + 2.0 * b.y + (b.y - p.y);
			}
		}
		float spacing = 0.022;
		float ph = s / spacing - TIME * 6.0;
		float along = (fract(ph) - 0.5) * spacing;
		float dist = length(vec2(along, d + 0.009));
		float lit = mod(floor(ph), 3.0) < 1.0 ? 1.0 : 0.22;
		g = (smoothstep(0.0048, 0.0025, dist) + exp(-dist / 0.004) * 0.35) * lit + inside * 0.05;
	}
	ALBEDO = tint.rgb * 1.3;
	float edge = min(quad_half.x - abs(p.x), quad_half.y - abs(p.y));
	float fade = smoothstep(0.0, pad, edge);
	ALPHA = clamp(g * strength * fade * fade, 0.0, 1.0);
}
"""

static var _shader: Shader = null
static var _font: Font = null
## The glyph's material by its settings (_glyph_look). Worn by nothing: a Label3D makes its own, and the engine shares one
## shader between materials alike for as long as one of them is there.
static var _glyph_kept: StandardMaterial3D = null
## A worker is compiling the two (prepare).
static var _preparing := false

var panel_size := Vector2(0.285, 0.185)
## Where the glow goes, in the grip's XY, when it is not the whole panel: round the stick and the buttons only.
var rect := Rect2()
var ring_radius := 0.0
var ring_width := 0.06
var player := 0
var color := Color(0.85, 0.10, 0.10)

var _quad: MeshInstance3D = null
var _mat: ShaderMaterial = null
var _glyph: Label3D = null
var _strength := 0.0
var _aimed := false
var _taken := false
var _pointed := false
var _t := 0.0
var _pop := 0.0
## Seconds the current aim has lasted (the glow's greeting), and since the panel was taken (the badge's).
var _aim_t := 0.0
var _badge_t := 0.0
## The strength last handed to the shader: written only when it changes (a badge shown for a whole game kept the material
## dirty every frame).
var _sent_strength := -1.0
## Half the glow's outline, in the grip's XY.
var _half := Vector2.ZERO


## Coroutine. The glow's and the glyph's shaders compiled on a worker before a cabinet is built (SpawnAssets.acquire_system).
## Neither shows when a cabinet comes in, and the renderer compiles for what is hidden too: the first cabinet after an
## install waited 84 and 117 ms of its frame for them on a Quest 3 (2026-12-25).
static func prepare() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if _glyph_kept != null or tree == null or not ModelWarmer.loads_threaded() \
			or not RenderingServer.has_method(&"mesh_prepare_materials"):
		return
	if _preparing:
		while _preparing:
			await tree.process_frame
		return
	_preparing = true
	var began := Time.get_ticks_msec()
	var kept := _shader
	var made := {}
	var land := func(shader: Shader, look: StandardMaterial3D) -> void:
		made["shader"] = shader
		made["glyph"] = look
	BackgroundTask.start(func() -> void:
		var shader := kept if kept != null else _make_shader()
		var glow := ShaderMaterial.new()
		glow.shader = shader
		var look := _glyph_look()
		for mat: Material in [glow, look]:
			RenderingServer.call(&"mesh_prepare_materials", _quad_like(mat == look).get_rid(), [mat.get_rid()])
		land.call_deferred(shader, look), true, "arcade panel glow")
	while made.is_empty():
		await tree.process_frame
	# A panel built meanwhile made its own: that one stays.
	if _shader == null:
		_shader = made["shader"]
	_glyph_kept = made["glyph"]
	_preparing = false
	print("[Arcade] the panel glow's shaders made in %d ms, off the main thread" % (Time.get_ticks_msec() - began))


static func _make_shader() -> Shader:
	var shader := Shader.new()
	shader.code = _SHADER
	return shader


## What the engine draws the "1P" with (BaseMaterial3D::get_material_for_2d, with the Label3D's settings in _ready).
static func _glyph_look() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_is_srgb = true
	m.vertex_color_use_as_albedo = true
	m.texture_repeat = false
	m.billboard_keep_scale = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	return m


## One quad laid out as the glow's QuadMesh is, or with `colored` as a label's glyphs are: a pipeline is made for a layout.
## An ArrayMesh, since a PrimitiveMesh made on a worker is not in the renderer until the frame's commands have run.
static func _quad_like(colored: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		if colored:
			st.set_color(Color.WHITE)
		st.set_normal(Vector3.BACK)
		st.set_tangent(Plane(1.0, 0.0, 0.0, 1.0))
		st.set_uv(corner)
		st.add_vertex(Vector3(corner.x, -corner.y, 0.0) * 0.01)
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.add_index(i)
	return st.commit()


func _ready() -> void:
	if _shader == null:
		_shader = _make_shader()
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	_quad = MeshInstance3D.new()
	_quad.name = "Glow"
	var quad := QuadMesh.new()
	_quad.mesh = quad
	_quad.material_override = _mat
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_quad.visible = false
	add_child(_quad)
	_glyph = Label3D.new()
	_glyph.name = "Glyph"
	_glyph.top_level = true
	_glyph.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_glyph.double_sided = true
	_glyph.font_size = 128
	_glyph.outline_size = 28
	_glyph.pixel_size = 0.0004
	if _font == null and ResourceLoader.exists(MediaLabelPainter.FONT_PATH):
		_font = load(MediaLabelPainter.FONT_PATH) as Font
	if _font != null:
		_glyph.font = _font
	_glyph.visible = false
	add_child(_glyph)
	refresh_shape()
	set_process(false)


## The panel's size and its player, again (a form that changes the panel calls this).
func refresh_shape() -> void:
	if _quad == null:
		return
	# Only where the stick and the buttons are, when the panel says (`rect`, in the grip's XY); else the whole panel.
	var size := rect.size if rect.has_area() else panel_size
	_quad.position = Vector3(rect.get_center().x, rect.get_center().y, 0.0) if rect.has_area() else Vector3.ZERO
	var half := size * 0.5
	if ring_radius > 0.0:
		var r := ring_radius + ring_width * 0.5
		half = Vector2(r, r)
	_half = half
	var quad_half := half + Vector2(PAD, PAD)
	(_quad.mesh as QuadMesh).size = quad_half * 2.0
	_mat.set_shader_parameter("half_size", size * 0.5)
	_mat.set_shader_parameter("pad", PAD)
	_mat.set_shader_parameter("quad_half", quad_half)
	_mat.set_shader_parameter("corner", clampf(minf(size.x, size.y) * 0.15, 0.005, 0.025))
	_mat.set_shader_parameter("ring_r", ring_radius)
	_mat.set_shader_parameter("ring_w", ring_width)
	_mat.set_shader_parameter("tint", glow_tint(color))
	_mat.set_shader_parameter("style", int(style))
	_glyph.text = "%dP" % (player + 1)
	_glyph.modulate = color.lightened(0.35)
	_glyph.outline_modulate = Color(color.darkened(0.75), 0.9)


## The glow's light for a panel of `c`: its hue at full brightness. It is added onto the deck, so a dark cap colour (TMNT's
## navy, a deep red, a violet) gave a glow that vanished on a bright overlay, only its sweeping band showing (the owner,
## 2026-12-08: "the aura around the joy area for players doesn't appear right"), while a yellow panel's read clearly.
static func glow_tint(c: Color) -> Color:
	var top := maxf(c.r, maxf(c.g, c.b))
	if top <= 0.001:
		return Color(1, 1, 1, c.a)
	var full := Color(c.r / top, c.g / top, c.b / top, c.a)
	# A little toward white, so a pure primary still lights the art under it.
	return full.lerp(Color(1, 1, 1, c.a), 0.2)


## Whether it shows anything: the glow (aimed at) or the badge (taken).
func is_lit() -> bool:
	return _aimed or _taken


## Aimed at (or a hand near), and taken (attached or held).
## `pointed`: the aim is a pointer (the desktop crosshair, a VR laser), which is meant, so the glow stays while it does; a hand
## merely near the panel only gets the greeting (the owner, 2026-12-10: on desktop the crosshair's glow had faded away).
func set_state(aimed: bool, taken: bool, pointed := false) -> void:
	if taken and not _taken:
		_pop = 1.0
		_badge_t = 0.0
	if aimed and not _aimed:
		_aim_t = 0.0
	_aimed = aimed
	_taken = taken
	_pointed = pointed and aimed
	set_process(true)


func _process(delta: float) -> void:
	_t += delta
	_aim_t += delta
	_badge_t += delta
	# Lit when an aim arrives at a panel nobody has taken, for GLOW_HOLD; then it fades away gently though the aim stays. A
	# taken panel does not glow: the hand on it is playing.
	var greeting := _aimed and not _taken and (_pointed or _aim_t < GLOW_HOLD)
	var rate := FADE if greeting or not _aimed or _taken else GLOW_LEAVE
	_strength = move_toward(_strength, 1.0 if greeting else 0.0, delta * rate)
	_pop = maxf(0.0, _pop - delta * 4.0)
	if _strength != _sent_strength:
		_sent_strength = _strength
		_mat.set_shader_parameter("strength", _strength)
	_quad.visible = _strength > 0.001
	# The "1P" bounces over a free panel while it is aimed at, and fades out WITH the glow (the owner, 2026-12-10: "make the
	# player number fade as well at the same time as the glow"); a taken one shows the small badge for BADGE_HOLD, then fades.
	var bouncing := _aimed and not _taken
	var badge_alpha := 1.0 - clampf((_badge_t - BADGE_HOLD) / BADGE_FADE, 0.0, 1.0) if _taken else 0.0
	var alpha := _strength if bouncing else badge_alpha
	_glyph.visible = alpha > 0.001
	if _glyph.visible:
		_glyph.modulate.a = alpha
		_glyph.outline_modulate.a = 0.9 * alpha
		var rise := BADGE_RISE
		var scale_v := Vector3.ONE * BADGE_SCALE
		if bouncing:
			# A ball's bounce: fast off the floor, slow at the top, squashed for a moment where it lands.
			var h := absf(sin(_t * PI * BOUNCE_HZ))
			var squash := 1.0 - 0.2 * (1.0 - smoothstep(0.0, 0.3, h))
			rise = GLYPH_RISE + BOUNCE * h
			scale_v = Vector3(2.0 - squash, squash, 1.0)
		scale_v *= 1.0 + 0.6 * _pop
		# Over the glow (the stick and the buttons, not the whole panel), clear of its top: a wheel stands up.
		var b := _quad.global_basis
		rise += absf(b.x.normalized().y) * _half.x + absf(b.y.normalized().y) * _half.y
		_glyph.global_transform = Transform3D(Basis.from_scale(scale_v), _quad.global_position + Vector3.UP * rise)
	elif _strength <= 0.0:
		set_process(false)
