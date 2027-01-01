## ArcadeScreenModule — the cabinet's monitor.
##
## Paints the quad it finds (`CabinetScreen`) with the core's picture, fitted INSIDE
## the glass by the shape the core reports. The fit comes from the libretro bridge's
## video geometry (Libretro.GetVideoGeometry), never from the texture's size:
## arcade pixels are not square (CPS1 is 384x224 on a 4:3 tube) and a vertical game
## arrives as a portrait frame, which a fixed-aspect screen would stretch.
##
## A build of the extension that has no GetVideoGeometry (a platform not rebuilt yet)
## falls back to the orientation of the frame and the monitor's own shape, which is
## right for every arcade tube that was ever made, and says so once.
class_name ArcadeScreenModule
extends ArcadeModule

## The scope's lens: an eyepiece, not a tube.
const SHADER := preload("res://Shaders/arcade_screen.gdshader")
## The monitor and a bank's wings: the TV's CRT tube (crt_filter / crt_mobile), with the cabinet's fit, cut and brightness.
const CRT_SHADER := preload("res://Shaders/arcade_crt.gdshader")
const CRT_MOBILE_SHADER := preload("res://Shaders/arcade_crt_mobile.gdshader")
## The TV's tube settings (TvDisplay's defaults) as its RGB input leaves them (TvSignal: no chroma trap, no smear): a cabinet's monitor is driven in
## RGB from the JAMMA harness. The scanline strength is the player's (`scanlines`). The phosphor pitch is the TV's, so the mask reads the same.
const TUBE := {
	"crt_curvature": 0.0, "crt_corner_radius": 0.04, "crt_mask_mode": 1, "crt_mask_strength": 0.55,
	"crt_beam_min": 0.18, "crt_beam_max": 0.35, "crt_gamma": 1.09, "crt_halation": 0.08, "crt_glow_radius": 6.0,
	"crt_notch": 0.0, "crt_grain": 0.1, "crt_smear": 0.0, "crt_wiggle": 0.0, "crt_vignette": 0.18, "crt_brightness": 1.0,
	"crt_glass_reflection": 0.35, "crt_glass_roughness": 0.12, "crt_glass_wear": 0.35, "crt_character": 0.35,
}
const MASK_PITCH_MM := 2.0
## The player's look (set_crt_look), over TUBE.
var _look: Dictionary = {}

## The visible glass in metres, width x height as the quad is seen from the front.
@export var glass_size: Vector2 = Vector2(0.38, 0.285)
## Scanline strength handed to the tube (its `crt_scanline_strength`); 0 turns them off.
@export_range(0.0, 1.0) var scanlines: float = 0.6
## Glass brightness handed to the shader (its `gain`).
@export_range(0.5, 2.0) var gain: float = 1.1
## A game whose second screen is the scope's (Silent Scope, `ArcadeCabinetSpecs.scope_of`): the part of the core's frame the MONITOR shows and the
## part the scope's lens does, as fractions of it, y down, and the frame's shape the table expects. Empty = the whole frame on the monitor and no
## lens. The cut is made only while the core's frame really is that shape (a different layout, the player's own artwork, would put other things there).
@export var main_part: Rect2 = Rect2()
@export var scope_part: Rect2 = Rect2()
@export var scope_frame_aspect: float = 0.0
## A rifle game of ONE screen (Golgo 13, Silent Scope EX) has no second screen to put in the scope: its scope is DIGITAL (> 1: how many times it magnifies).
## The monitor shows the whole frame, and the lens the part of it the rifle points at, magnified: the aim is the gun's own (`last_aim`, -0x7fff..0x7fff, y down),
## so the picture in the eyepiece is where the barrel is. 0 = no digital scope.
@export var scope_zoom: float = 0.0
## A BANK of monitors (the table's `d`: TX-1's three screens, the side ones turned toward the player): the part of the core's frame each of the three shows, left, centre, right, as fractions of
## it (y down), and the shape the table expects the frame to be. The centre monitor is `CabinetScreen`, the wings `CabinetScreenL` and `CabinetScreenR`; as with a scope, the cut is made only
## while the frame IS that shape. Empty = one monitor showing the whole frame.
@export var bank_parts: Array[Rect2] = []
@export var bank_frame_aspect: float = 0.0
## For the tests and the probe: the frame's shape as if the core had reported it (> 0), instead of asking the core.
var aspect_override: float = 0.0

var _screen: MeshInstance3D = null
var _material: ShaderMaterial = null
var _off_material: StandardMaterial3D = null

var _serial: int = -1
var _geometry_aspect: float = 0.0
var _content_aspect: float = 0.0
## The lens in the rifle's scope (the rifle's `ScopeScreen` quad), found by name among the machine's guns, its materials, and whether the cut is
## being made now.
var _lens: MeshInstance3D = null
var _lens_material: ShaderMaterial = null
var _lens_off: StandardMaterial3D = null
var _lens_search := 0.0
var _cut := false
## A bank's two wing monitors (left, right), their materials, and whether the three are showing their parts of the frame now.
var _wings: Array[MeshInstance3D] = []
var _wing_materials: Array[ShaderMaterial] = []
var _bank_on := false
## The frame shape the wings are fitted for: their fit is set only when it changes (this runs every frame, and a material parameter set is not free).
var _bank_fitted := 0.0
var _applied_aspect := -1.0
var _applied_part := Rect2()
## The game's own bezel round the picture (set_bezel), or null.
var _bezel: MeshInstance3D = null
var _warned_fallback: bool = false
var _last_fit: Vector2 = Vector2.ONE


func _init() -> void:
	kind = ArcadeProfiles.KIND_SCREEN


func attach(p_cabinet: RetroSystemModel) -> void:
	super.attach(p_cabinet)
	_screen = find_child("CabinetScreen", true, false) as MeshInstance3D
	_off_material = StandardMaterial3D.new()
	_off_material.albedo_color = Color(0.015, 0.017, 0.02)
	_off_material.roughness = 0.12
	_material = _tube_material()
	if _screen != null:
		_screen.set_surface_override_material(0, _off_material)
		_screen.set_meta(ArcadeJoin.META_OUT, true)    # dark, it looks like any other part
		ScreenLayer.offer_wearing(_screen, ScreenLayer.NEAR_CABINET, _picture_materials, _glass_stamp.bind(_material), _game_runs)
	_lens_off = _off_material.duplicate() as StandardMaterial3D
	_lens_material = ShaderMaterial.new()
	_lens_material.shader = SHADER
	_lens_material.set_shader_parameter("scanlines", 0.0)
	_lens_material.set_shader_parameter("gain", gain)
	_wings.clear()
	_wing_materials.clear()
	_bank_fitted = 0.0
	for wing_name: String in ["CabinetScreenL", "CabinetScreenR"]:
		var wing := find_child(wing_name, true, false) as MeshInstance3D
		if wing == null:
			continue
		var material := _tube_material()
		wing.set_surface_override_material(0, _off_material)
		_wings.append(wing)
		_wing_materials.append(material)
		wing.set_meta(ArcadeJoin.META_OUT, true)    # dark, it looks like any other part
		ScreenLayer.offer_wearing(wing, ScreenLayer.NEAR_CABINET, _picture_materials, _glass_stamp.bind(material), _game_runs)


## What the monitor, a bank's wings and the scope's lens wear while they show a picture (a headset layer of their own, ScreenLayer).
func _picture_materials() -> Array:
	if _attract_on and not _attract_is_near():
		return []
	return [_material, _lens_material] + _wing_materials


## Is what it shows a game that runs, and not its video or its title (ScreenLayer.Offer.played)?
func _game_runs() -> bool:
	return not _attract_on and _libretro() != null


## What is on the glass that wears `material`, as ScreenLayer.offer's stamp: a snap has 30 pictures a second and a headset 72 or
## more frames. Null while the picture is another machine's (it keeps no count here), or the tube draws noise of its own.
func _glass_stamp(material: ShaderMaterial) -> Variant:
	if material == null or material.shader != CRT_MOBILE_SHADER or cabinet == null:
		return null
	if cabinet.has_method("external_picture_active") and bool(cabinet.call("external_picture_active")):
		return null
	if _presented == NO_COUNT:
		return null
	return [material.get_shader_parameter("source_tex"), _presented, _applied_part, _applied_aspect]


## Which picture `present` last put on the glass. Counted there, with the texture: a count that moves a frame before it has the
## layer drawn twice a picture.
const NO_COUNT := -2
var _presented := NO_COUNT


func _picture_count() -> int:
	if _attract_on:
		var host := cabinet.get_parent() if cabinet != null else null
		return int(host.call("attract_picture_count")) if host != null and host.has_method("attract_picture_count") else -1
	var lib: Object = _libretro()
	return int(lib.call("GetFrameCount")) if lib != null and lib.has_method("GetFrameCount") else NO_COUNT


## A cabinet that only shows its game has a layer while somebody stands at it, and gives it up a little farther off. Each costs a
## Quest 3 about 0.6 ms, and a room of cabinets in attract had all of them, for screens nobody was at (performance.md).
const ATTRACT_LAYER_M := 1.5
const ATTRACT_LAYER_KEEP_M := 1.9
var _attract_on := false


func _attract_is_near() -> bool:
	if _screen == null or _screen.mesh == null or not _screen.is_inside_tree():
		return false
	var eye := _screen.get_viewport().get_camera_3d()
	if eye == null:
		return false
	var away := eye.global_position.distance_to(_screen.global_transform * _screen.get_aabb().get_center())
	return away < (ATTRACT_LAYER_KEEP_M if ScreenLayer.carries(_screen) else ATTRACT_LAYER_M)


## The player's look for this monitor (the cabinet menu's Monitor tab), on the
## monitor and a bank's wings. A scope's lens takes the brightness but never the
## scanlines: it is an eyepiece, not a tube.
func set_look(p_scanlines: float, p_gain: float) -> void:
	var look := _look.duplicate()
	look["scanlines"] = p_scanlines
	look["gain"] = p_gain
	set_crt_look(look)


## The whole of the Monitor tab (RetroSystemModelArcadeCabinet.screen_defaults' keys): `scanlines`, `gain`, `crt_enabled` and the
## TV's crt_* tube settings, onto the monitor and a bank's wings; the lens takes `gain` only. Kept, so a tube built later wears it.
func set_crt_look(look: Dictionary) -> void:
	_look = look.duplicate()
	scanlines = float(_look.get("scanlines", scanlines))
	gain = float(_look.get("gain", gain))
	for material: ShaderMaterial in [_material] + _wing_materials:
		if material != null:
			_apply_look(material)
	if _lens_material != null:
		_lens_material.set_shader_parameter("gain", gain)


## The look as uniforms. A save brings every number back as a float: the mask's mode is an int uniform and the filter a bool.
func _apply_look(material: ShaderMaterial) -> void:
	material.set_shader_parameter("crt_scanline_strength", scanlines)
	material.set_shader_parameter("gain", gain)
	for key: String in _look:
		if key == "crt_enabled":
			material.set_shader_parameter(key, float(_look[key]) >= 0.5)
		elif key == "crt_mask_mode":
			material.set_shader_parameter(key, int(round(float(_look[key]))))
		elif key.begins_with("crt_"):
			material.set_shader_parameter(key, float(_look[key]))


## The tube shader of the quality tier in use (the mobile renderer's default is the fast one), as RetroTV.crt_shader().
static func crt_shader() -> Shader:
	return CRT_MOBILE_SHADER if QualityManager.crt_fast else CRT_SHADER


func _tube_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = crt_shader()
	for key: String in TUBE:
		material.set_shader_parameter(key, TUBE[key])
	_apply_look(material)
	material.set_shader_parameter("crt_glass_wear_tex", RetroTV.GLASS_WEAR_TEXTURE)
	# The shared wear map turned one of four ways, so two cabinets side by side do not wear the same smudges (TvDisplay does the same).
	var variant := int(get_instance_id() % 4)
	material.set_shader_parameter("crt_glass_wear_flip", Vector2(float(variant & 1), float((variant >> 1) & 1)))
	return material


## The tube's raster and mask for a picture: `tex` cut to `part`, fitted at `fit` on a glass of `glass` metres, from a frame of `aspect`.
## - The beam draws one line per source line: the part's rows, over the share of the glass the picture fills.
## - A vertical game (`aspect` < 1) was played on a monitor stood on its side: its raster lines are the frame's COLUMNS and its phosphor stripes run
##   across them, so the shader swaps the glass's axes (raster_vertical) and the counts are taken along the other axis.
## - The phosphor pitch is a property of the glass (TvDisplay._apply_derived_crt_params): the triad count follows its width in metres.
## Set only when what it depends on changes: this runs every frame.
static func set_raster(material: ShaderMaterial, tex: Texture2D, part: Rect2, fit: Vector2, glass: Vector2, aspect: float) -> void:
	var size := Vector2(320.0, 240.0) if tex == null else Vector2(tex.get_size())
	var key := [size, part, fit, glass, aspect < 1.0 and aspect > 0.0]
	if material.has_meta(&"raster_key") and material.get_meta(&"raster_key") == key:
		return
	material.set_meta(&"raster_key", key)
	var vertical: bool = key[4]
	var source_lines := size.x * part.size.x if vertical else size.y * part.size.y
	var share := fit.x if vertical else fit.y
	var tube := Vector2(glass.y, glass.x) if vertical else glass
	var triads := tube.x / (MASK_PITCH_MM * 0.001)
	material.set_shader_parameter("raster_vertical", vertical)
	material.set_shader_parameter("crt_scanline_count", maxf(source_lines, 16.0) / clampf(share, 0.05, 1.0))
	material.set_shader_parameter("crt_mask_triads", triads)
	material.set_shader_parameter("crt_mask_rows", triads * (tube.y / maxf(tube.x, 0.001)) / 1.5)
	if size.x > 0.0 and size.y > 0.0:
		material.set_shader_parameter("crt_source_texel_size", Vector2.ONE / size)


func get_screen() -> MeshInstance3D:
	return _screen


# ── the light the tube gives off ────────────────────────────────────────────

## The room lit by the picture, as a television's is (ScreenCastLight: three soft cones taking the picture's left, middle
## and right colors; the owner, 2026-11-16: "it should give of light just like a tv does on desktop"). Off on the mobile
## renderer, as every screen's is (QualityManager.screen_lights_enabled). Made with the first picture, at the middle of the
## glass, shining out of the cabinet's front tipped down to the panel and the player, and reaching only the space in front
## of it (the owner, 2026-11-16: "it should just throw the warm pool of light in front of the 'tv' area").
const CAST_DOWN_DEG := 15.0
const CAST_REACH := 2.2
var _cast_light: ScreenCastLight = null
var _cast_on := false
## The attract picture whose settings are all written (its texture's instance id, 0 for none), and its size.
var _showing := 0
var _showing_size := Vector2.ZERO


func cast_light() -> ScreenCastLight:
	return _cast_light


func _cast(tex: Texture2D) -> void:
	if _cast_light == null:
		_cast_light = _make_cast_light()
		if _cast_light == null:
			return
	_cast_light.show_picture(tex)
	_cast_on = true


func _make_cast_light() -> ScreenCastLight:
	if _screen == null or _screen.mesh == null or not _screen.is_inside_tree():
		return null
	var box := _screen.get_aabb()
	# which way the glass faces: its triangles' normals summed by area, turned to the cabinet's front
	var f := _screen.mesh.get_faces()
	var n := Vector3.ZERO
	for i in range(0, f.size() - 2, 3):
		n += (f[i + 1] - f[i]).cross(f[i + 2] - f[i])
	var front := (_screen.global_basis.inverse() * (cabinet.global_basis.z if cabinet != null else Vector3.BACK)).normalized()
	n = n.normalized() if n.length() > 0.0 else front
	if n.dot(front) < 0.0:
		n = -n
	var light := ScreenCastLight.new()
	light.name = "ScreenCastLight"
	_screen.add_child(light)
	var at := box.get_center() + n * 0.02
	# out of the cabinet's front, level, then tipped down (in the screen's frame); a SpotLight3D shines along its -Z
	var up_l := (_screen.global_basis.inverse() * (cabinet.global_basis.y if cabinet != null else Vector3.UP)).normalized()
	var out := (front - up_l * front.dot(up_l)).normalized()
	var aim := out.rotated(out.cross(up_l).normalized(), -deg_to_rad(CAST_DOWN_DEG))
	light.transform = Transform3D(Basis.looking_at(aim, up_l), at)
	light.configure_screen(glass_size if glass_size.x > 0.0 else Vector2(box.size.x, box.size.y), _screen.global_basis.get_scale().x)
	light.reach_limit = CAST_REACH
	return light


# ── the game's bezel ────────────────────────────────────────────────────────

## How far behind the glass the bezel hangs: in front of the tube, behind the pane.
const BEZEL_Z := -0.010
const FRAME_PARTS: Array[String] = ["FrameSideL", "FrameSideR", "FrameTop", "FrameBottom"]


## Hang the game's bezel (ArcadeBezel) round the tube, or take it down (`tex` null). `hole` is where the screen
## is in the picture (0..1, y down): the picture is scaled so the hole holds the whole tube, centred on it, and
## cut to the monitor's opening (what the cabinet shows between its sides, the glass's slanted edge). The black
## frame round the glass makes way for it while it hangs.
func set_bezel(tex: Texture2D, hole: Rect2) -> void:
	if _bezel != null:
		_bezel.queue_free()
		_bezel = null
	var hang := tex != null and _screen != null and hole.size.x > 0.0 and hole.size.y > 0.0
	for n in FRAME_PARTS:
		var part := find_child(n, false, false) as Node3D
		if part != null:
			part.visible = not hang
	if not hang:
		return
	var tube := (_screen.mesh as QuadMesh).size
	var rect := bezel_rect(Vector2(tex.get_size()), hole, tube, Vector2(_screen.position.x, _screen.position.y))
	var shown := rect.intersection(opening())
	if shown.size.x <= 0.0 or shown.size.y <= 0.0:
		return
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.roughness = 0.5
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# The part of the picture the opening shows (the plane's y runs up, the picture's down).
	var u0 := (shown.position.x - rect.position.x) / rect.size.x
	var u1 := (shown.end.x - rect.position.x) / rect.size.x
	var v0 := 1.0 - (shown.end.y - rect.position.y) / rect.size.y
	var v1 := 1.0 - (shown.position.y - rect.position.y) / rect.size.y
	m.uv1_scale = Vector3(u1 - u0, v1 - v0, 1.0)
	m.uv1_offset = Vector3(u0, v0, 0.0)
	_bezel = MeshInstance3D.new()
	_bezel.name = "GameBezel"
	var quad := QuadMesh.new()
	quad.size = shown.size
	_bezel.mesh = quad
	_bezel.material_override = m
	_bezel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bezel)
	_bezel.position = Vector3(shown.get_center().x, shown.get_center().y, BEZEL_Z)


## The game's bezel hanging now, or null (the tests, the probe).
func bezel() -> MeshInstance3D:
	return _bezel


## Where a bezel picture of `image_size` pixels stands in the monitor's plane when its `hole` (0..1, y down) holds
## the whole tube (`tube` metres, its middle at `tube_center`): scaled alike on both axes, so a hole of another
## shape than the tube shows a margin rather than covering the picture. Pure, for the tests.
static func bezel_rect(image_size: Vector2, hole: Rect2, tube: Vector2, tube_center: Vector2) -> Rect2:
	var hole_px := hole.size * image_size
	var k := maxf(tube.x / hole_px.x, tube.y / hole_px.y)
	var full := image_size * k
	var hole_mid := (hole.position + hole.size * 0.5) * image_size
	# The picture's middle from the hole's, in metres, y up.
	var off := Vector2((image_size.x * 0.5 - hole_mid.x) * k, -(image_size.y * 0.5 - hole_mid.y) * k)
	return Rect2(tube_center + off - full * 0.5, full)


## The monitor's opening in its own plane: the board behind the tube, as wide as the cabinet between its sides and
## as tall as the glass's slanted edge.
func opening() -> Rect2:
	var board := find_child("Bezel", false, false) as MeshInstance3D
	if board != null and board.mesh is BoxMesh:
		var size := (board.mesh as BoxMesh).size
		return Rect2(Vector2(board.position.x, board.position.y) - Vector2(size.x, size.y) * 0.5, Vector2(size.x, size.y))
	return Rect2(-glass_size * 0.75, glass_size * 1.5)


## How much of the glass a picture of `content_aspect` (width / height of what is to
## be SEEN) covers on each axis; (1, 1) fills it. Whatever is left is black bar:
## pillars for a picture narrower than the glass, bars above and below for wider.
## Zero or less means "not known": fill the glass.
static func fit_for(content_aspect: float, glass: Vector2) -> Vector2:
	if not (content_aspect > 0.0) or glass.x <= 0.0 or glass.y <= 0.0:
		return Vector2.ONE
	var glass_aspect := glass.x / glass.y
	if is_equal_approx(content_aspect, glass_aspect):
		return Vector2.ONE
	if content_aspect > glass_aspect:
		return Vector2(1.0, glass_aspect / content_aspect)
	return Vector2(content_aspect / glass_aspect, 1.0)


## The shape to show a frame in when the bridge gives no geometry: the monitor's own
## 4:3, turned on its side for a portrait frame. Not the frame's pixel ratio, which
## is wrong for arcade video.
static func fallback_aspect(frame_size: Vector2) -> float:
	if frame_size.x <= 0.0 or frame_size.y <= 0.0:
		return 0.0
	return 3.0 / 4.0 if frame_size.y > frame_size.x else 4.0 / 3.0


func tick(delta: float) -> void:
	if _screen == null or cabinet == null:
		return
	var tex: Texture2D = null if cabinet.host_picture_on_tv() else cabinet.host_picture()
	if tex == null:
		if _cast_light != null and _cast_on:
			_cast_light.turn_off()
			_cast_on = false
		if _screen.get_surface_override_material(0) != _off_material:
			_screen.set_surface_override_material(0, _off_material)
		_serial = -1
		_cut = false
		_bank_on = false
		_update_bank(null)
		_update_lens(null, delta)
		return
	var external := cabinet.has_method("external_picture_active") and bool(cabinet.call("external_picture_active"))
	var attract := cabinet.has_method("attract_picture_active") and bool(cabinet.call("attract_picture_active"))
	present(tex, external, attract, delta)


## Show a picture: bind it to the tube, fit it to the glass (cut out of the frame for a scope game) and feed the scope's lens with the other half.
## What `tick` does once it has a picture; the tests call it with one.
func present(tex: Texture2D, external: bool, attract: bool, delta: float) -> void:
	_attract_on = attract
	_presented = _picture_count()
	# The tier follows the quality setting, as the TV's does (RetroTV.crt_shader), without a rebuild.
	var tier := crt_shader()
	# A still, or a video that keeps its texture, up already: all below is as it was left.
	var showing := tex.get_instance_id() if attract and not external else 0
	if showing != 0 and showing == _showing and _material.shader == tier and Vector2(tex.get_size()) == _showing_size \
			and _screen.get_surface_override_material(0) == _material:
		_update_lens(null, delta)
		return
	_showing = showing
	_showing_size = tex.get_size()
	if _material.shader != tier:
		for material: ShaderMaterial in [_material] + _wing_materials:
			material.shader = tier
	if _material.get_shader_parameter("source_tex") != tex:
		_material.set_shader_parameter("source_tex", tex)
	_cast(tex)
	if _screen.get_surface_override_material(0) != _material:
		_screen.set_surface_override_material(0, _material)
	_refresh_geometry(tex, external, attract)
	set_raster(_material, tex, _applied_part, _last_fit, glass_size, _geometry_aspect if not (attract or external) else _content_aspect)
	_update_bank(tex if _bank_on else null)
	# A digital scope shows the game running (not its video snap on show, nor a cord from another machine): a real frame.
	var digital := scope_zoom > 1.0 and not external and not attract
	_update_lens(tex if (_cut or digital) else null, delta)


func _refresh_geometry(tex: Texture2D, external: bool = false, attract: bool = false) -> void:
	var lib: Object = _libretro()
	var aspect := 0.0
	_cut = false
	_bank_on = false
	if attract:
		# The game on show, not running: a video snap or a still, whose shape is its own.
		_serial = -1
		_content_aspect = float(tex.get_width()) / float(maxi(tex.get_height(), 1))
		_apply_fit(_content_aspect, Rect2(0.0, 0.0, 1.0, 1.0))
		return
	if external:
		# A machine cabled to the bay: the board's geometry says nothing about this picture.
		_serial = -1
		_content_aspect = fallback_aspect(Vector2(tex.get_size()))
		_apply_fit(_content_aspect, Rect2(0.0, 0.0, 1.0, 1.0))
		return
	if aspect_override > 0.0:
		aspect = aspect_override
	elif lib != null and lib.has_method("GetVideoGeometrySerial"):
		var serial: int = lib.GetVideoGeometrySerial()
		if serial == _serial and _geometry_aspect > 0.0:
			aspect = _geometry_aspect
		else:
			_serial = serial
			var geom: Dictionary = lib.GetVideoGeometry()
			aspect = float(geom.get("aspect", 0.0))
	else:
		if not _warned_fallback:
			_warned_fallback = true
			push_warning("[arcade] this libretro-godot build has no GetVideoGeometry; "
				+ "the monitor takes its shape from the frame's orientation")
	if not (aspect > 0.0):
		aspect = fallback_aspect(Vector2(tex.get_size()))
	_geometry_aspect = aspect
	# A bank: each of the three monitors shows its own third of the frame, while the frame is the shape the table says (any other view shows the whole frame on the middle one).
	_bank_on = not _wings.is_empty() and bank_parts.size() == 3 and crop_applies(aspect, bank_frame_aspect)
	if _bank_on:
		_cut = false
		var centre := bank_parts[1]
		_content_aspect = aspect * centre.size.x / centre.size.y
		_apply_fit(_content_aspect, centre)
		return
	# The monitor shows its screen cut out of the frame, while the frame is the shape the table says: then the scope has the other.
	_cut = crop_applies(aspect, scope_frame_aspect) and main_part.has_area() and scope_part.has_area()
	if _cut:
		_content_aspect = aspect * main_part.size.x / main_part.size.y
		_apply_fit(_content_aspect, main_part)
	else:
		_content_aspect = aspect
		_apply_fit(aspect, Rect2(0.0, 0.0, 1.0, 1.0))


func _apply_fit(aspect: float, part: Rect2) -> void:
	# Only when something changed: this runs every frame and a material parameter set is not free.
	if is_equal_approx(aspect, _applied_aspect) and part.is_equal_approx(_applied_part):
		return
	_applied_aspect = aspect
	_applied_part = part
	_last_fit = fit_for(aspect, glass_size)
	_material.set_shader_parameter("fit_scale", _last_fit)
	_material.set_shader_parameter("view_rect", Vector4(part.position.x, part.position.y, part.size.x, part.size.y))


## Whether a frame of the shape the core reports is the one the table's layout expects, within a few percent (the core rounds its aspect): the
## cut is only made then, so a layout the table did not foresee shows the whole frame on the monitor instead of the wrong part of it.
static func crop_applies(reported: float, expected: float) -> bool:
	return reported > 0.0 and expected > 0.0 and absf(reported - expected) <= expected * 0.04


# ── a bank of monitors ──────────────────────────────────────────────────────

## Show the core's picture on a bank's wings (`tex`: the frame, bound to the centre monitor already), each its own part of it, fitted to its own glass; or put them out (null).
func _update_bank(tex: Texture2D) -> void:
	# The parts and the glass never change after the build, so the fit follows the frame's shape alone.
	var refit := not is_equal_approx(_geometry_aspect, _bank_fitted)
	for i in _wings.size():
		var wing := _wings[i]
		if not is_instance_valid(wing):
			continue
		if tex == null:
			if wing.get_surface_override_material(0) != _off_material:
				wing.set_surface_override_material(0, _off_material)
			continue
		var material := _wing_materials[i]
		if material.get_shader_parameter("source_tex") != tex:
			material.set_shader_parameter("source_tex", tex)
		var part := bank_parts[0 if i == 0 else 2]
		var glass := (wing.mesh as QuadMesh).size
		var fit := fit_for(_geometry_aspect * part.size.x / part.size.y, glass)
		if refit:
			material.set_shader_parameter("fit_scale", fit)
			material.set_shader_parameter("view_rect", Vector4(part.position.x, part.position.y, part.size.x, part.size.y))
		set_raster(material, tex, part, fit, glass, _geometry_aspect)
		if wing.get_surface_override_material(0) != material:
			wing.set_surface_override_material(0, material)
	if tex != null and refit:
		_bank_fitted = _geometry_aspect


## Whether the monitor is a bank showing its three parts of the frame now (the tests, the probe).
func is_bank_on() -> bool:
	return _bank_on


# ── the scope's lens ────────────────────────────────────────────────────────

const LENS_NODE := "ScopeScreen"


## Show the scope's screen on the lens in the rifle's scope (`tex`: the core's frame), or put it out (null).
func _update_lens(tex: Texture2D, delta: float) -> void:
	if not scope_part.has_area() and not scope_zoom > 1.0:
		return
	if _lens == null or not is_instance_valid(_lens):
		_lens = null
		_lens_search -= delta
		if _lens_search > 0.0:
			return
		_lens_search = 1.0
		_lens = _find_lens()
		if _lens == null:
			return
		_lens.set_meta(ArcadeJoin.META_OUT, true)    # dark, it looks like any other part
		ScreenLayer.offer_wearing(_lens, ScreenLayer.NEAR_LENS, _picture_materials)
	if tex == null:
		if _lens.get_surface_override_material(0) != _lens_off:
			_lens.set_surface_override_material(0, _lens_off)
		return
	if _lens_material.get_shader_parameter("source_tex") != tex:
		_lens_material.set_shader_parameter("source_tex", tex)
	var size := (_lens.mesh as QuadMesh).size
	var part := scope_part if scope_part.has_area() else follow_rect(scope_zoom, _aim_of_lens())
	# A digital scope looks like one (a round field and a reticle); a second screen the game draws itself (Silent Scope's) keeps its own picture.
	var reticle := 0.0 if scope_part.has_area() else 1.0
	var shown: Variant = _lens_material.get_shader_parameter("scope_reticle")
	if shown == null or not is_equal_approx(float(shown), reticle):
		_lens_material.set_shader_parameter("scope_reticle", reticle)
		_lens_material.set_shader_parameter("quad_aspect", size.x / size.y)
	_lens_material.set_shader_parameter("fit_scale", fit_for(_geometry_aspect * part.size.x / part.size.y, size))
	_lens_material.set_shader_parameter("view_rect", Vector4(part.position.x, part.position.y, part.size.x, part.size.y))
	if _lens.get_surface_override_material(0) != _lens_material:
		_lens.set_surface_override_material(0, _lens_material)


## The part of the picture a digital scope of `zoom` times shows when the rifle points at `aim` (the gun's own coordinates, -0x7fff..0x7fff, y down): a window
## 1/zoom of the picture on each axis (so the picture's own shape), centred on the aim and kept inside the picture. Pure, for the tests.
static func follow_rect(zoom: float, aim: Vector2i) -> Rect2:
	var size := 1.0 / maxf(zoom, 1.0)
	var at := Vector2((float(aim.x) + 32767.0) / 65534.0, (float(aim.y) + 32767.0) / 65534.0)
	var pos := (at - Vector2(size, size) * 0.5).clamp(Vector2.ZERO, Vector2(1.0 - size, 1.0 - size))
	return Rect2(pos, Vector2(size, size))


## Where the rifle that wears the lens points: its `last_aim`, or the middle of the picture when it has none.
func _aim_of_lens() -> Vector2i:
	var node: Node = _lens
	while node != null:
		if "last_aim" in node:
			return node.get("last_aim")
		node = node.get_parent()
	return Vector2i.ZERO


## The scope screen of the rifle this cabinet wears: the guns are built with the MACHINE and hang in the room, not in the cabinet's model, so they
## are asked of the machine (RetroSystem.captive_controllers).
func _find_lens() -> MeshInstance3D:
	var host := cabinet.get_parent() if cabinet != null else null
	if host == null or not host.has_method("captive_controllers"):
		return null
	for gun: Variant in host.call("captive_controllers"):
		if is_instance_valid(gun):
			var found := (gun as Node).find_child(LENS_NODE, true, false) as MeshInstance3D
			if found != null:
				return found
	return null


## The lens being fed now, for the tests and the probe.
func lens() -> MeshInstance3D:
	return _lens if is_instance_valid(_lens) else null


## Whether the monitor is showing one screen cut out of the frame now (a scope game whose frame is the shape the table expects).
func is_cut() -> bool:
	return _cut


## The fit last applied, for the probe and the tests.
func current_fit() -> Vector2:
	return _last_fit


func current_aspect() -> float:
	return _content_aspect


# ── desktop fullscreen (F11) and VR focus mode ──────────────────────────────

## The monitor as TvFullscreen's one PANEL (its shape is documented there), for F11 on a desk and focus mode in
## a headset. It reads what the glass shows and never paints: the picture bound to the tube (the board's, the
## attract's video or still, a cabled machine's; null while the tube is dark), the part of the frame the tube
## shows (a scope game's monitor half) and the shape that part is SEEN at, which is the core's geometry and
## never the texture's size. A bank shows its WHOLE frame there, the three monitors side by side as the frame
## lays them out, and its centre monitor is where the picture lerps from. Empty with no tube to read.
func fullscreen_panel() -> Dictionary:
	if _screen == null:
		return {}
	return {
		"mesh": _screen,
		"texture_fn": _shown_picture,
		"region": focus_region(),
		"region_fn": focus_region,
		"aspect_fn": focus_aspect,
		"fit_fn": focus_fit,
	}


func _shown_picture() -> Texture2D:
	if _screen == null or _screen.get_surface_override_material(0) != _material:
		return null
	return _material.get_shader_parameter("source_tex") as Texture2D


## The part of the frame the window shows (0..1, y down).
func focus_region() -> Rect2:
	if _bank_on:
		return Rect2(0.0, 0.0, 1.0, 1.0)
	return _applied_part if _applied_part.has_area() else Rect2(0.0, 0.0, 1.0, 1.0)


## The shape the window shows that part at: the picture's, else the glass's while the tube is dark.
func focus_aspect() -> float:
	var aspect := _geometry_aspect if _bank_on else _content_aspect
	if aspect > 0.0:
		return aspect
	return glass_size.x / glass_size.y if glass_size.y > 0.0 else 4.0 / 3.0


## How much of the glass the window's picture covers there, for where the lerp starts.
func focus_fit() -> Vector2:
	if _bank_on:
		return fit_for(_geometry_aspect, glass_size)
	return _last_fit


func _libretro() -> Object:
	var h := host()
	if h != null and h.has_method("get_libretro_node"):
		return h.get_libretro_node()
	return null
