## MenuWheelPopout — a game's logo, floating under the tile being pointed at.
##
## A tile shows the game as a thing: its case, or its cartridge. What says
## WHICH game at a glance is its wheel art, the logo, and a tile has no room
## for both. So the logo comes out in front of the panel, just under the tile,
## once the pointer has rested there a moment, and goes when it moves on.
##
## Rested a moment, because a laser swept across a page crosses a dozen tiles
## and none of them is being asked about. Then quickly, because by then it is.
##
## Two quads on the panel (a dark plate and the logo on it), a few centimeters
## proud of its surface, placed the way the tile stage places a thing. One
## popout for the whole list; nothing is drawn, and nothing runs, while no tile
## has it.
class_name MenuWheelPopout
extends Node3D

## How long the pointer rests on a tile before its logo shows, and how long it
## takes to come up and to go.
const DELAY := 0.35
const FADE_IN := 0.12
const FADE_OUT := 0.08
## How far in front of the panel it floats.
const OUT := 0.028
## Its size against its tile: as wide as the tile, and no taller than this.
const WIDTH_SHARE := 0.96
const MAX_HEIGHT_PX := 96.0
const PAD_PX := 10.0
const GAP_PX := 6.0

## A rounded card with a border, drawn by distance from its edge. Unshaded,
## and its colors are the theme's as given (sRGB in, as a StandardMaterial's
## albedo is).
const CARD_SHADER := "shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform vec4 fill : source_color = vec4(0.1, 0.1, 0.1, 1.0);
uniform vec4 rim : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec2 size_px = vec2(200.0, 80.0);
uniform float radius_px = 8.0;
uniform float border_px = 2.0;
uniform float alpha = 1.0;
void fragment() {
	vec2 p = (UV - 0.5) * size_px;
	vec2 q = abs(p) - (size_px * 0.5 - vec2(radius_px));
	float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius_px;
	float inside = 1.0 - smoothstep(-1.0, 0.0, d);
	float edge = smoothstep(-border_px - 1.0, -border_px, d);
	ALBEDO = mix(fill.rgb, rim.rgb, edge);
	ALPHA = inside * alpha;
}
"

var _host: XRToolsViewport2DIn3D = null
var _plate: MeshInstance3D = null
var _art: MeshInstance3D = null
var _plate_material: ShaderMaterial = null
var _art_material: StandardMaterial3D = null
var _anchor: Control = null
## Asked each tick until it answers: the art is read off the disk elsewhere.
var _fetch: Callable = Callable()
var _texture: Texture2D = null
var _rested := 0.0
var _alpha := 0.0
var _wanted := false


func setup(host: XRToolsViewport2DIn3D) -> void:
	_host = host
	# The card: ONE quad that draws its own fill, border and round corners, as
	# the menu's dropdown card is drawn (the same two colors, the same 3 px and
	# 8 px). It was a plate with a larger quad behind it for a rim, and two
	# see-through quads half a millimeter apart are sorted as the renderer
	# likes: the bright rim came through the plate and turned the card navy,
	# the old theme's color whatever theme was on.
	_plate_material = ShaderMaterial.new()
	_plate_material.shader = _card_shader()
	_plate_material.render_priority = 5
	var fill := MenuTheme.color(&"popout")
	fill.a = 1.0
	# A quiet edge, a shade lighter than the card: the theme's own pop-out
	# border is its accent, which is right round a list being chosen from and
	# loud round a logo that only came to be looked at.
	var rim := fill.lightened(0.16)
	rim.a = 1.0
	_plate_material.set_shader_parameter(&"fill", fill)
	_plate_material.set_shader_parameter(&"rim", rim)
	_art_material = _material(6)
	_art_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_plate = _quad(_plate_material)
	_art = _quad(_art_material)
	visible = false
	set_process(false)


static func _material(priority: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = priority
	return m


static var _shader: Shader = null


static func _card_shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CARD_SHADER
	return _shader


func _quad(material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


## True while a logo is up, or coming up.
func is_showing() -> bool:
	return visible and _alpha > 0.0


## The pointer came onto `anchor`: its logo is what `fetch` returns (a
## Texture2D, or null while it is still being read; asked again until it is not).
func point_at(anchor: Control, fetch: Callable) -> void:
	if anchor == _anchor and _wanted:
		return
	_anchor = anchor
	_fetch = fetch
	_texture = null
	_rested = 0.0
	_wanted = true
	set_process(true)


## The pointer left `anchor` (or, with none named, whatever it was on).
func leave(anchor: Control = null) -> void:
	if anchor != null and anchor != _anchor:
		return
	_wanted = false
	set_process(true)


func _process(delta: float) -> void:
	advance(delta)


## One tick. Its own function so a test can step it without waiting.
func advance(delta: float) -> void:
	if _wanted and (not is_instance_valid(_anchor) or not _anchor.is_visible_in_tree()):
		_wanted = false
	if _wanted:
		_rested += delta
		if _texture == null and _fetch.is_valid():
			_texture = _fetch.call() as Texture2D
			if _texture != null:
				_art_material.albedo_texture = _texture
	var showing := _wanted and _rested >= DELAY and _texture != null
	_alpha = move_toward(_alpha, 1.0 if showing else 0.0, delta / (FADE_IN if showing else FADE_OUT))
	if _alpha <= 0.0:
		visible = false
		if not _wanted:
			_anchor = null
			_art_material.albedo_texture = null
			set_process(false)
		return
	_place()
	visible = true
	_plate_material.set_shader_parameter(&"alpha", _alpha)
	_art_material.albedo_color = Color(1, 1, 1, _alpha)


## Under the tile, or over it where there is no room under: the plate as wide
## as the tile, the logo fitted inside it.
func _place() -> void:
	if not is_instance_valid(_host) or not is_instance_valid(_anchor) or _texture == null:
		return
	var at := _anchor.get_global_transform()
	var rect := Rect2(at.origin, _anchor.size * at.get_scale())
	var vp := _host.viewport_size
	var screen := _host.screen_size
	var m_per_px := screen.x / maxf(vp.x, 1.0)
	var scale_px := at.get_scale().x
	var pad := PAD_PX * scale_px
	var inner_w := rect.size.x * WIDTH_SHARE - pad * 2.0
	var tex_size := _texture.get_size()
	var fit := minf(inner_w / maxf(tex_size.x, 1.0),
		(MAX_HEIGHT_PX * scale_px - pad * 2.0) / maxf(tex_size.y, 1.0))
	var art_px := tex_size * fit
	var plate_px := Vector2(rect.size.x * WIDTH_SHARE, art_px.y + pad * 2.0)
	var center := Vector2(rect.get_center().x, rect.end.y + GAP_PX * scale_px + plate_px.y * 0.5)
	if center.y + plate_px.y * 0.5 > vp.y:
		center.y = rect.position.y - GAP_PX * scale_px - plate_px.y * 0.5
	var flat := Vector2((center.x / vp.x - 0.5) * screen.x, -(center.y / vp.y - 0.5) * screen.y)
	var curve := _host.get_node_or_null("CurvedPanel") as CurvedPanel
	# It comes forward a little as it comes up.
	var out := OUT * (0.6 + 0.4 * _alpha)
	var pose := curve.surface_pose(flat.x, flat.y, out) if curve != null \
		else Transform3D(Basis.IDENTITY, Vector3(flat.x, flat.y, out))
	# Sized along the card's OWN axes (basis * scale). Basis.scaled() scales
	# along the parent's, which on a panel bent round the player, where the
	# card is turned to face in, sheared it into a slanted parallelogram.
	_plate.transform = Transform3D(
		pose.basis * Basis.from_scale(Vector3(plate_px.x * m_per_px, plate_px.y * m_per_px, 1.0)), pose.origin)
	# The card's size in pixels, for a border and corners that stay 3 px and
	# 8 px however wide the tile is.
	_plate_material.set_shader_parameter(&"size_px", plate_px / scale_px)
	_art.transform = Transform3D(
		pose.basis * Basis.from_scale(Vector3(art_px.x * m_per_px, art_px.y * m_per_px, 1.0)),
		pose.origin + pose.basis.z * 0.001)
