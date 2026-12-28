## CartridgeColor — recolours a cartridge's moulded shell at runtime, one half at a
## time, without touching the imported model, its labels, board, contacts, screws
## or anything inside it.
##
## Every surface painted gets a material of its own on its MeshInstance3D, so one
## cartridge never repaints another, the source GLB, or its own other half. What a
## surface wore before its first paint is kept on the node, and reset_to_default()
## puts exactly that back.
##
##     CartridgeColor.apply_preset(cart, &"gold_silver")
##     CartridgeColor.apply_color(cart, Color("#24479a"))
##     CartridgeColor.apply_flake(cart, Color("#24479a"), "gb")
##     CartridgeColor.apply_two_tone(cart, &"gold", Color.BLACK)
##     CartridgeColor.reset_to_default(cart)
##     CartridgeColor.apply_preset(gb_cart, &"red", "gb")
##     CartridgeColor.apply_preset(gba_cart, &"ruby", "gba")
##     CartridgeColor.apply_preset(snes_cart, &"black", "snes")
##     CartridgeColor.apply_preset(gbc_cart, &"crystal", "gbc")
##     CartridgeColor.apply_preset(nes_cart, &"gold", "nes")
##
## `cart` is the GLB instance or any node above it. Plain presets and colours stay
## on StandardMaterial3D duplicates; METAL_FLAKE presets switch that surface to
## cartridge_flake_plastic.gdshader, carrying the normal map across. Preset names
## are looked up in the palette of the system given, N64 when none is. A plastic
## preset's opacity, or a colour's alpha, below 1 makes the shell dyed clear
## plastic: cartridge_clear_plastic.gdshader filters what is behind it through the
## colour, and its next pass adds the gloss and the light scattered in the dye,
## drawn first so the dye tints them too. A METAL_FLAKE
## preset below 1 is that clear plastic with metal glitter in it (Pokemon Crystal).
## A METALLIZED preset (the gold NES Zelda cartridges) stays on the duplicate, made
## fully metallic, each molding's own roughness scaled by the preset's.
class_name CartridgeColor
extends RefCounted

enum Half { FRONT, BACK }

const PALETTE_PATH := "res://Resources/n64_cartridge_shells.tres"
const PALETTE_PATHS := {
	"n64": PALETTE_PATH,
	"gb": "res://Resources/gb_cartridge_shells.tres",
	"gba": "res://Resources/gba_cartridge_shells.tres",
	"snes": "res://Resources/snes_cartridge_shells.tres",
	"gbc": "res://Resources/gbc_cartridge_shells.tres",
	"nes": "res://Resources/nes_cartridge_shells.tres",
	# The Game Boy Camera's own colors (GbCameraShell.PALETTE).
	"gb_camera": "res://Resources/gb_camera_shells.tres",
}
const FLAKE_SHADER := preload("res://Shaders/cartridge_flake_plastic.gdshader")
const CLEAR_SHADER := preload("res://Shaders/cartridge_clear_plastic.gdshader")
const CLEAR_SURFACE_SHADER := preload("res://Shaders/cartridge_clear_plastic_surface.gdshader")
## The clear filter's render_priority (its surface pass one below): under the
## highlight's mask, which must never draw ahead of it (see _clear_material).
const CLEAR_FILTER_PRIORITY := PickableHighlight.MASK_RENDER_PRIORITY - 1

## Clear plastic: how much of the colour one wall filters per unit of opacity
## missing from solid, the light it scatters back, and the gloss a plain colour
## (which carries no roughness) gets.
const CLEAR_DENSITY := 1.0
const CLEAR_HAZE := 0.6
const CLEAR_ROUGHNESS := 0.3

## Frost (CartridgeShellPreset.frost): parts inside a clear shell, by node-name
## prefix, go onto cartridge_frosted_interior.gdshader, out of focus by up to
## FROST_BLUR mip levels and FROST_FLATTEN of the way to their average colour;
## the shell's scatter turns patchy by up to FROST_CLOUD.
const FROST_SHADER := preload("res://Shaders/cartridge_frosted_interior.gdshader")
const FROSTED_PARTS: Array[String] = ["Interior_", "Connector_PCB"]
const FROST_BLUR := 6.0
const FROST_FLATTEN := 0.55
const FROST_CLOUD := 1.6
## How far the clear surface's fine moulded grain moves its roughness either way.
const CLEAR_GRAIN := 0.2

## A metal flake shell in a colour of the player's own (flake_finish): its flakes
## are the colour times FLAKE_LIFT plus FLAKE_FLOOR, the ratio the gold and silver
## presets' flakes have to their base, so a black shell still sparkles.
const FLAKE_LIFT := 1.5
const FLAKE_FLOOR := 0.05

## Materials of the exterior moulding, by the name the model gives them: the N64
## bodies' three, the Game Boy cart's front, rear, smooth rails and the rim
## round its sticker recess, then the Game Boy Advance cart's two halves, then the
## Super NES cart's grained shell and the smooth bezel round its rear sticker (the
## Super Famicom body's moulded lettering), and the Super Famicom body's ribbed
## back, whose ribs are a baked normal map. Then the Game Boy Color cart's two
## stippled halves and its smooth moulded lettering and ridges, faces and walls.
## Then the NES cart's stippled faces, its smooth moldings (sides, bevel, rib
## channel, grips) and its rear plaque, whose lettering is a baked normal map.
## Then the Game Boy Camera's ball halves (a mod's model: GbCameraShell paints
## them opaque even on the clear edition), last the camera stand-in's one plastic,
## cartridge and head alike.
const EXTERIOR_PLASTIC: Array[StringName] = [&"Shell_Plastic", &"Molded_Smooth_Plastic", &"Nintendo_Molded_SVG",
	&"Gray_ABS_Textured", &"Rear_ABS_Rough", &"Gray_ABS_Smooth", &"Shell_Seam_Shadow",
	&"Tintable_Front_Plastic", &"Tintable_Rear_Plastic", &"SNES_Shell_Plastic", &"SNES_Smooth_Plastic",
	&"SNES_Shell_Plastic_Ribbed", &"GBC_Shell_Front", &"GBC_Shell_Rear", &"GBC_Shell_Smooth",
	&"GBC_Shell_Edge", &"NES_Shell_Plastic", &"NES_Shell_Smooth", &"NES_Plaque_Baked",
	&"GBCAM_BallFront", &"GBCAM_BallBack", &"GBCamera_Shell"]

## A moulding authored lighter or darker than the rest of its shell, as a factor
## on the colour painted: the Game Boy cart's ratios to its front shell. Every
## other material takes the colour as given.
const SHADE := {
	&"Gray_ABS_Smooth": 1.03,
	&"Shell_Seam_Shadow": 0.65,
}

## Mouldings whose own roughness a paint keeps, because the texture of the mould
## (the Game Boy cart's rough rear, smooth rails and matte rim; the Game Boy
## Advance cart's baked roughness map; the Super NES cart's grain, bezel and ribs;
## the Game Boy Color cart's polished lettering and ridges; the NES cart's stipple,
## whose roughness map glints its pebble tops, and its smooth moldings) sets it
## rather than the plastic's colour.
const OWN_ROUGHNESS: Array[StringName] = [&"Gray_ABS_Textured", &"Rear_ABS_Rough", &"Gray_ABS_Smooth",
	&"Shell_Seam_Shadow", &"Tintable_Front_Plastic", &"Tintable_Rear_Plastic",
	&"SNES_Shell_Plastic", &"SNES_Smooth_Plastic", &"SNES_Shell_Plastic_Ribbed",
	&"GBC_Shell_Smooth", &"GBC_Shell_Edge", &"NES_Shell_Plastic", &"NES_Shell_Smooth", &"NES_Plaque_Baked",
	&"GBCAM_BallFront", &"GBCAM_BallBack"]

## The half each moulded part belongs to, by node-name prefix. The Nintendo logo
## patch and the bottom latch tabs are part of the rear moulding. A part not
## listed is placed by which side of the cartridge's XY plane it sits on.
const HALF_BY_NODE := {
	"Front_Shell": Half.FRONT,
	"Rear_Shell": Half.BACK,
	"Nintendo_SVG_Relief": Half.BACK,
	"Bottom_Latch_Tongue": Half.BACK,
}

const _META := &"cartridge_shell"

## A palette id with this in front is the game's own palette of that id, even where
## a mod brings that system's shells (ModCartShells: a mod's body can ask for one of
## the game's palettes, as the branded Game Boy Color shell asks for Crystal's).
const SHIPPED := "game:"

## Replace to use another N64 palette.
static var palette: CartridgeShellPalette = null
static var _palettes := {}


## The palette for a system, or null when it has none.
static func get_palette(systemid := "n64") -> CartridgeShellPalette:
	# A key from ModCartShells.palette_key names the palette of an added body.
	if ModCartShells.is_palette_key(systemid):
		return ModCartShells.palette_by_key(systemid)
	if systemid.begins_with(SHIPPED):
		systemid = systemid.trim_prefix(SHIPPED)
	# A mod that brings this system's shells brings their colours too, or none:
	# the game's own palette is for the game's own mouldings.
	elif ModCartShells.has(systemid):
		return ModCartShells.palette_for(systemid)
	if systemid == "n64":
		if palette == null:
			palette = load(PALETTE_PATH) as CartridgeShellPalette
		return palette
	if not _palettes.has(systemid) and PALETTE_PATHS.has(systemid):
		_palettes[systemid] = load(PALETTE_PATHS[systemid]) as CartridgeShellPalette
	return _palettes.get(systemid)


static func apply_preset(cartridge: Node, preset_name: StringName, systemid := "n64") -> Error:
	var preset := _find_preset(preset_name, systemid)
	if preset == null:
		return ERR_DOES_NOT_EXIST
	if preset.is_two_tone():
		return apply_two_tone(cartridge, preset.front, preset.back, systemid)
	return _paint(cartridge, preset, preset)


static func apply_color(cartridge: Node, color: Color) -> Error:
	return _paint(cartridge, color, color)


## `color` as metal flake plastic, like the gold and silver shells.
static func apply_flake(cartridge: Node, color: Color, systemid := "n64") -> Error:
	var finish := flake_finish(color, systemid)
	return _paint(cartridge, finish, finish)


## A metal flake finish in any colour: the flakes, gloss and grain of the system's
## first metal flake preset -- the N64's when its palette has none -- over
## `color`, the flakes FLAKE_LIFT brighter. Always solid, even when that preset
## is clear glitter plastic (the Game Boy Color's is Crystal's): a mixed colour has
## no opacity.
static func flake_finish(color: Color, systemid := "n64") -> CartridgeShellPreset:
	var template := _first_flake(systemid)
	if template == null:
		template = _first_flake("n64")
	var finish := CartridgeShellPreset.new()
	if template != null:
		finish = template.duplicate() as CartridgeShellPreset
	finish.id = &""
	finish.finish = CartridgeShellPreset.Finish.METAL_FLAKE
	finish.opacity = 1.0
	finish.color = Color(color.r, color.g, color.b, 1.0)
	finish.flake_color = Color(
		minf(color.r * FLAKE_LIFT + FLAKE_FLOOR, 1.0),
		minf(color.g * FLAKE_LIFT + FLAKE_FLOOR, 1.0),
		minf(color.b * FLAKE_LIFT + FLAKE_FLOOR, 1.0))
	return finish


## Each half is a Color or the id of a single-colour preset.
static func apply_two_tone(cartridge: Node, front_color: Variant, back_color: Variant,
		systemid := "n64") -> Error:
	var front: Variant = _finish_of(front_color, systemid)
	var back: Variant = _finish_of(back_color, systemid)
	if front == null or back == null:
		return ERR_INVALID_PARAMETER
	return _paint(cartridge, front, back)


static func reset_to_default(cartridge: Node) -> Error:
	if cartridge == null:
		return ERR_INVALID_PARAMETER
	var found := false
	for mi in _meshes(cartridge):
		if not mi.has_meta(_META):
			continue
		found = true
		var state: Dictionary = mi.get_meta(_META)
		for i: int in state:
			mi.set_surface_override_material(i, state[i]["original"])
		mi.remove_meta(_META)
	return OK if found or not shell_surfaces(cartridge).is_empty() else ERR_DOES_NOT_EXIST


## Every exterior plastic surface under `cartridge`: {mesh, surface, half}.
static func shell_surfaces(cartridge: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if cartridge == null:
		return out
	for mi in _meshes(cartridge):
		for i in mi.mesh.get_surface_count():
			if _source_of(mi, i) != null:
				out.append({"mesh": mi, "surface": i, "half": _half_of(cartridge, mi)})
	return out


static func _first_flake(systemid: String) -> CartridgeShellPreset:
	var p := get_palette(systemid)
	if p == null:
		return null
	for preset in p.presets:
		if preset != null and preset.finish == CartridgeShellPreset.Finish.METAL_FLAKE:
			return preset
	return null


static func _find_preset(id: StringName, systemid: String) -> CartridgeShellPreset:
	var p := get_palette(systemid)
	return p.find(id) if p != null else null


static func _finish_of(v: Variant, systemid: String) -> Variant:
	if v is Color:
		return v
	if v is String or v is StringName:
		var preset := _find_preset(StringName(v), systemid)
		if preset != null and not preset.is_two_tone():
			return preset
	return null


static func _paint(cartridge: Node, front: Variant, back: Variant) -> Error:
	var surfaces := shell_surfaces(cartridge)
	if surfaces.is_empty():
		return ERR_DOES_NOT_EXIST
	for s in surfaces:
		_paint_surface(s["mesh"], s["surface"], front if s["half"] == Half.FRONT else back)
	_frost_interior(cartridge, maxf(_frost_of(front), _frost_of(back)))
	return OK


## A finish's frost: a clear preset's own, glitter or not, otherwise none.
static func _frost_of(finish: Variant) -> float:
	if finish is CartridgeShellPreset and finish.opacity < 0.999:
		return finish.frost
	return 0.0


## The parts inside go out of focus behind a frosted shell, and back to their own
## materials when it is not. `parts` are node-name prefixes: FROSTED_PARTS for a
## cartridge, the board for the Game Boy Camera.
static func _frost_interior(cartridge: Node, frost: float, parts: Array[String] = FROSTED_PARTS) -> void:
	for mi in _meshes(cartridge):
		if not parts.any(func(prefix: String) -> bool: return String(mi.name).begins_with(prefix)):
			continue
		for i in mi.mesh.get_surface_count():
			var slot := _slot(mi, i)
			var source := slot["source"] as BaseMaterial3D
			if source == null:
				continue
			if frost <= 0.0:
				mi.set_surface_override_material(i, slot["original"])
				continue
			var fm := slot.get("frost") as ShaderMaterial
			if fm == null:
				fm = ShaderMaterial.new()
				fm.shader = FROST_SHADER
				fm.resource_name = source.resource_name
				fm.set_shader_parameter("albedo", source.albedo_color)
				fm.set_shader_parameter("texture_albedo", source.albedo_texture)
				fm.set_shader_parameter("use_texture", source.albedo_texture != null)
				fm.set_shader_parameter("roughness", source.roughness)
				fm.set_shader_parameter("metallic", source.metallic)
				slot["frost"] = fm
			fm.set_shader_parameter("blur", frost * FROST_BLUR)
			fm.set_shader_parameter("flatten", frost * FROST_FLATTEN)
			mi.set_surface_override_material(i, fm)
			PropLighting.material_changed(mi)


static func _paint_surface(mi: MeshInstance3D, i: int, finish: Variant) -> void:
	var slot := _slot(mi, i)
	var source := slot["source"] as BaseMaterial3D
	var material_name := StringName(source.resource_name)
	var shade: float = SHADE.get(material_name, 1.0)
	var own_roughness := OWN_ROUGHNESS.has(material_name)
	if _is_solid_flake(finish):
		var sm := slot.get("flake") as ShaderMaterial
		if sm == null:
			sm = _flake_material(source)
			slot["flake"] = sm
		_set_flake(sm, finish)
		sm.set_shader_parameter("albedo", _shaded(finish.color, shade))
		sm.set_shader_parameter("flake_color", _shaded(finish.flake_color, shade))
		if own_roughness:
			sm.set_shader_parameter("roughness", source.roughness)
		mi.set_surface_override_material(i, sm)
		PropLighting.material_changed(mi)
		return
	var color: Color = finish.color if finish is CartridgeShellPreset else finish
	var opacity: float = finish.opacity if finish is CartridgeShellPreset else color.a
	if opacity < 0.999:
		var cm := slot.get("clear") as ShaderMaterial
		if cm == null:
			cm = _clear_material(source)
			slot["clear"] = cm
		var gloss: float = finish.roughness if finish is CartridgeShellPreset else CLEAR_ROUGHNESS
		_set_clear(cm, _shaded(color, shade), opacity, gloss, _frost_of(finish))
		_set_clear_flake(cm, finish if _is_clear_flake(finish) else null)
		mi.set_surface_override_material(i, cm)
		PropLighting.material_changed(mi)
		return
	var pm := slot.get("plain") as BaseMaterial3D
	if pm == null:
		pm = source.duplicate() as BaseMaterial3D
		slot["plain"] = pm
	# A metal coat, or the molding's own metalness back (the duplicate is reused).
	var metallized := _is_metallized(finish)
	pm.metallic = 1.0 if metallized else source.metallic
	pm.metallic_texture = null if metallized else source.metallic_texture
	if finish is CartridgeShellPreset:
		pm.albedo_color = _shaded(finish.color, shade)
		if metallized:
			pm.roughness = source.roughness * finish.roughness
		else:
			pm.roughness = source.roughness if own_roughness else finish.roughness
	else:
		pm.albedo_color = _shaded(finish, shade)
		pm.roughness = source.roughness
	mi.set_surface_override_material(i, pm)
	# A plain colour is painted once and only ever repainted here: on a headset it goes on the room's bake like
	# any mesh material, not on Godot's light loop (PropLighting.offer; a no-op elsewhere).
	PropLighting.offer(mi, i)


static func _is_solid_flake(finish: Variant) -> bool:
	return finish is CartridgeShellPreset and finish.finish == CartridgeShellPreset.Finish.METAL_FLAKE 		and finish.opacity >= 0.999


static func _is_metallized(finish: Variant) -> bool:
	return finish is CartridgeShellPreset and finish.finish == CartridgeShellPreset.Finish.METALLIZED


static func _is_clear_flake(finish: Variant) -> bool:
	return finish is CartridgeShellPreset and finish.finish == CartridgeShellPreset.Finish.METAL_FLAKE 		and finish.opacity < 0.999


## The filter pass, with the surface pass (normal map carried) as its next pass.
##
## The filter sorts one render_priority higher than the surface pass, so every
## gloss and scatter is added first and the dye then tints it with the board: a
## multiply and an add do not commute, and with the same sort key the two swapped
## as the cart moved, the shell jumping between clear and a milky white.
##
## And both sort BELOW the highlight's mask (CLEAR_FILTER_PRIORITY): a mask or
## primer drawn ahead of the filter throws the filter away where they overlap (the
## stencil mask on desktop, the near-plane depth primer on a Quest), and at one
## priority the two are depth-sorted, so a HELD Pokemon cart flipped between dyed
## clear and an untinted green board under milky haze as it moved (2026-11-03).
static func _clear_material(source: BaseMaterial3D) -> ShaderMaterial:
	var cm := ShaderMaterial.new()
	cm.shader = CLEAR_SHADER
	cm.resource_name = source.resource_name
	var surface := ShaderMaterial.new()
	surface.shader = CLEAR_SURFACE_SHADER
	surface.resource_name = source.resource_name
	cm.render_priority = CLEAR_FILTER_PRIORITY
	surface.render_priority = CLEAR_FILTER_PRIORITY - 1
	surface.set_shader_parameter("specular", source.metallic_specular)
	surface.set_shader_parameter("normal_enabled", source.normal_enabled and source.normal_texture != null)
	surface.set_shader_parameter("texture_normal", source.normal_texture)
	surface.set_shader_parameter("normal_scale", source.normal_scale)
	surface.set_shader_parameter("uv1_scale", source.uv1_scale)
	surface.set_shader_parameter("uv1_offset", source.uv1_offset)
	cm.next_pass = surface
	return cm


static func _set_clear(cm: ShaderMaterial, color: Color, opacity: float, gloss: float, frost := 0.0) -> void:
	var solid := Color(color.r, color.g, color.b, 1.0)
	cm.set_shader_parameter("tint", solid)
	cm.set_shader_parameter("density", clampf(opacity, 0.0, 1.0) * CLEAR_DENSITY)
	var surface := cm.next_pass as ShaderMaterial
	surface.set_shader_parameter("albedo", solid)
	surface.set_shader_parameter("haze", clampf(opacity, 0.0, 1.0) * CLEAR_HAZE)
	surface.set_shader_parameter("roughness", gloss)
	surface.set_shader_parameter("roughness_grain", CLEAR_GRAIN)
	surface.set_shader_parameter("cloud", minf(frost * FROST_CLOUD, 1.0))
	cm.set_shader_parameter("cloud", minf(frost * FROST_CLOUD, 1.0))


## Glitter in clear plastic, on both passes (the filter blacks out what is behind a
## flake, the surface lights it); null takes it out again.
static func _set_clear_flake(cm: ShaderMaterial, p: CartridgeShellPreset) -> void:
	for m: ShaderMaterial in [cm, cm.next_pass as ShaderMaterial]:
		m.set_shader_parameter("flake_amount", p.flake_density if p != null else 0.0)
		if p == null:
			continue
		m.set_shader_parameter("flake_color", p.flake_color)
		m.set_shader_parameter("flake_size_mm", p.flake_size_mm)
		m.set_shader_parameter("flake_intensity", p.flake_intensity)
		m.set_shader_parameter("flake_roughness", p.flake_roughness)
		m.set_shader_parameter("flake_tilt", p.flake_tilt)


static func _shaded(c: Color, shade: float) -> Color:
	if shade == 1.0:
		return c
	return Color(clampf(c.r * shade, 0.0, 1.0), clampf(c.g * shade, 0.0, 1.0), clampf(c.b * shade, 0.0, 1.0), c.a)


static func _flake_material(source: BaseMaterial3D) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = FLAKE_SHADER
	sm.resource_name = source.resource_name
	sm.set_shader_parameter("specular", source.metallic_specular)
	sm.set_shader_parameter("normal_enabled", source.normal_enabled and source.normal_texture != null)
	sm.set_shader_parameter("texture_normal", source.normal_texture)
	sm.set_shader_parameter("normal_scale", source.normal_scale)
	sm.set_shader_parameter("uv1_scale", source.uv1_scale)
	sm.set_shader_parameter("uv1_offset", source.uv1_offset)
	return sm


static func _set_flake(sm: ShaderMaterial, p: CartridgeShellPreset) -> void:
	sm.set_shader_parameter("albedo", p.color)
	sm.set_shader_parameter("roughness", p.roughness)
	sm.set_shader_parameter("flake_color", p.flake_color)
	sm.set_shader_parameter("flake_density", p.flake_density)
	sm.set_shader_parameter("flake_size_mm", p.flake_size_mm)
	sm.set_shader_parameter("flake_intensity", p.flake_intensity)
	sm.set_shader_parameter("flake_roughness", p.flake_roughness)
	sm.set_shader_parameter("flake_tilt", p.flake_tilt)


## Per-surface state: the override it had and the material it showed before the
## first paint, plus the duplicates painted since.
static func _slot(mi: MeshInstance3D, i: int) -> Dictionary:
	var state: Dictionary = mi.get_meta(_META, {})
	if not state.has(i):
		state[i] = {"original": mi.get_surface_override_material(i), "source": mi.get_active_material(i)}
		mi.set_meta(_META, state)
	return state[i]


## The material a shell surface is painted from, or null when it is not exterior plastic.
static func _source_of(mi: MeshInstance3D, i: int) -> BaseMaterial3D:
	var state: Dictionary = mi.get_meta(_META, {})
	var m: Material = state[i]["source"] if state.has(i) else mi.get_active_material(i)
	if not (m is BaseMaterial3D):
		return null
	var material_name := StringName(m.resource_name)
	# The game's own mouldings, or one a mod's cartridge shells name as theirs.
	if EXTERIOR_PLASTIC.has(material_name) or ModCartShells.is_tint(material_name):
		return m
	return null


static func _meshes(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if root is MeshInstance3D and (root as MeshInstance3D).mesh != null:
		out.append(root)
	for n in root.find_children("*", "MeshInstance3D", true, false):
		if (n as MeshInstance3D).mesh != null:
			out.append(n)
	return out


static func _half_of(root: Node, mi: MeshInstance3D) -> Half:
	for prefix: String in HALF_BY_NODE:
		if String(mi.name).begins_with(prefix):
			return HALF_BY_NODE[prefix]
	var xf := Transform3D.IDENTITY
	var n: Node = mi
	while n != null and n != root:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return Half.FRONT if (xf * mi.get_aabb().get_center()).z >= 0.0 else Half.BACK
