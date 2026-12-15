## RetroDisc — pickable CD/DVD carrying a ROM (disc image) path, for disc-based
## consoles (PlayStation, GameCube, Dreamcast...). Extends RetroCartridge so it
## inherits the whole cartridge contract — CartridgeSlot snap-in ("cartridge"
## group), save_id battery-save identity, persistence file resolution, and the
## cartridge options panel — with a disc-shaped body instead of a box.
##
## The body is one baked lathe (DevTools/gen/gen_disc.gd) shaded by Shaders/disc.gdshader,
## which draws both faces, the per-system underside colour and the diffraction
## rainbow from a single surface. Scraped "support" art (the round disc-label scan)
## goes straight into a shader uniform: it is authored full-bleed to the rim with
## its own transparent centre hole, so it needs no fitting and no quad of its own.
## Without art the disc shows the game title as flat text, like a written-on CD-R.
class_name RetroDisc
extends RetroCartridge

## One mesh per diameter rather than one scaled mesh: the 15 mm hole and the 1.2 mm
## thickness are identical at every size, so scaling would shrink them along with
## the disc. Keyed by diameter and matched to the NEAREST — a diameter with no
## mesh warns rather than silently getting a platter of the wrong size.
const THICKNESS := 0.0012
const MESH_120 := preload("res://Scenes/Objects/media/disc_120mm.res")
const MESH_80 := preload("res://Scenes/Objects/media/disc_80mm.res")
const MESH_64 := preload("res://Scenes/Objects/media/disc_64mm.res")

const PLATTERS: Dictionary = {
	0.12: MESH_120,
	0.08: MESH_80,
	0.064: MESH_64,
}


## Whether the host should visually spin this disc while it plays (system.gd's
## _update_disc_spin rotates the whole node about its local Y — correct for a
## round CD/mini-disc, since the visible geometry IS the spinning platter, but
## wrong for a disc enclosed in an opaque caddy, where the real platter isn't
## visible from outside anyway). True for every disc except an override says
## otherwise (see RetroUMD).
func can_visually_spin() -> bool:
	return true


## An arcade game's CHD is a RetroDisc under the board's systemid, and that systemid names a PCB
## model and a board's box (CART_SIZES): neither is this disc's.
func _has_box_size() -> bool:
	return not _plain_disc() and super()


func _apply_cart_model() -> void:
	if _plain_disc():
		return
	super()


## An arcade game's disc (a CHD beside its board) or a NAOMI GD-ROM: a plain disc, never a cartridge shell a mod gave
## the system (a NAOMI cartridge's, say).
func _plain_disc() -> bool:
	return ArcadeDiscs.applies(systemid) or NaomiGdRom.NAOMI_SYSTEMS.has(SystemIds.canonical(systemid))


## The baked platter closest to this diameter. A miss beyond a couple of
## millimetres means a system was added to DISC_DIAMETERS without a mesh to go
## with it, which would otherwise show up as a disc quietly rendered at the wrong
## size — so it warns instead.
func _platter_for(d: float) -> ArrayMesh:
	var best: ArrayMesh = MESH_120
	var best_err := INF
	for dia: float in PLATTERS:
		var err: float = absf(dia - d)
		if err < best_err:
			best_err = err
			best = PLATTERS[dia]
	if best_err > 0.002:
		push_warning("[RetroDisc] no platter mesh for %.3f m (%s); using nearest"
			% [d, systemid])
	return best


## Fit the disc to this system: the right platter mesh, and the finish uniforms
## that make a PS1 disc black, a PS2 CD blue and a Wii disc a silver DVD.
##
## The ShaderMaterial is resource_local_to_scene, so the override fetched here is
## this disc's own copy — .tscn sub_resources are otherwise shared across every
## instance in the room.
func _apply_system_size() -> void:
	var d := MediaDimensions.disc_diameter(systemid)
	# Polycarbonate, 1.2 mm thick, less the 15 mm hole: a 120 mm CD is 16 g, an
	# 80 mm GameCube disc 7 g. The scene sets none, so a disc weighed Godot's 1 kg.
	var kg := maxf(0.002, PI * (d * d - 0.015 * 0.015) / 4.0 * 0.0012 * 1200.0)
	if not is_equal_approx(mass, kg):
		mass = kg
		print_verbose("[Disc] %s (%s): mass %.3f kg from %.0f mm" % [name, systemid, kg, d * 1000.0])

	var body := get_node_or_null("DiscMesh") as MeshInstance3D
	if body != null:
		body.mesh = _platter_for(d)
		var mat := body.get_surface_override_material(0) as ShaderMaterial
		if mat != null:
			var finish := MediaDimensions.disc_finish(systemid, rom_path)
			mat.set_shader_parameter("data_color", finish["data"])
			mat.set_shader_parameter("poly_color", finish["poly"])
			mat.set_shader_parameter("poly_alpha", finish["alpha"])
			mat.set_shader_parameter("track_pitch", finish["pitch"])
			# A DVD's finer pitch spreads the orders apart until the fourth is
			# unreachable — see irid_orders in the shader. Three is lossless
			# (verified byte-identical at grazing); two is not.
			mat.set_shader_parameter("irid_orders",
				3 if float(finish["pitch"]) < 1.0 else 4)
			# save_id is already a random hex per disc, so it is a free seed.
			# Without it every disc of a system is pixel-identical, and a stack
			# of them reads as cloned.
			mat.set_shader_parameter("disc_seed",
				float(hash(save_id) % 1000) / 1000.0)
			var zones := MediaDimensions.disc_zones(systemid, finish["pitch"])
			mat.set_shader_parameter("r_metal_start", zones.x)
			mat.set_shader_parameter("r_data_start", zones.y)
			mat.set_shader_parameter("r_data_end", zones.z)

	# Duplicates before mutating: the tscn's shapes are shared across instances.
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col and col.shape is CylinderShape3D:
		var shape := col.shape.duplicate() as CylinderShape3D
		shape.radius = d / 2.0 + 0.005
		col.shape = shape

	var lbl := get_node_or_null("GameLabel") as Label3D
	if lbl:
		# Written above the hole, between the clamp ring and the rim (r 0.2d..0.4d), as on a
		# hand-written CD-R: centred, two lines of it covered the hole. The label's up is the
		# disc's -Z. The band's width stays inside the chord at its outer edge (0.6d).
		lbl.position = Vector3(lbl.position.x, lbl.position.y, -0.3 * d)
		# The disc's shader blends (depth_prepass_alpha), and off the disc's centre the title
		# sorted behind it and vanished: drawn after the disc, always.
		lbl.render_priority = 1
		fit_title(lbl, Vector2(0.55 * d, 0.18 * d))

	var pointer_col := get_node_or_null("PointerArea/CollisionShape3D") as CollisionShape3D
	if pointer_col and pointer_col.shape is CylinderShape3D:
		var pshape := pointer_col.shape.duplicate() as CylinderShape3D
		# The platter, to its rim and its 1.2 mm. It was a 50 mm tall drum 20 mm
		# wider than the disc, and a laser stopped on it well clear of anything
		# that could be seen.
		pshape.radius = d / 2.0
		pshape.height = THICKNESS
		pointer_col.shape = pshape


## Hand the scraped label scan — or, on a Wii with none, WiiDiscLabel's print
## template — to the shader, which composites it into the label face's albedo:
## opaque, so unlike a transparent quad it sorts correctly, writes depth and
## takes the pickable outline. The art's own alpha is the print mask, including
## its centre hole, so nothing here masks or resizes it.
##
## The scan is decoded off the main thread (MediaLabelLoader, as a tape's or a record's is). Decoded where the
## disc entered the room, a case of four discs decoded four 600 px scans in the frame it appeared: most of what
## froze a headset while a case spawned (the owner, 2026-11-23).
func _apply_label_art() -> void:
	# An arcade board's disc sticker is composed from two pictures, as its cartridge's is.
	if ArcadeProfiles.is_cabinet_system(systemid):
		_show_label_art(MediaDimensions.load_label_texture(systemid, rom_path, for_picture))
		return
	# Whatever is decided now supersedes a face still being painted: one landing after a scan or cover would cover it.
	_paint_token += 1
	var paths := MediaDimensions.media_image_paths(systemid, rom_path, "label")
	# No disc scan of its own: the game's cover, cut to its middle square, as an album's cover is its CD's face
	# (AudioDisc, the same loader and the same print radius), and where there is no cover either RetroXR's own face
	# with the game's name (MediaLabelPainter.cd, the one an album with no picture wears). A Wii keeps its own template.
	var from_cover := false
	if paths.is_empty() and systemid != "wii":
		var cover := MediaDimensions.cover_for_label(systemid, rom_path)
		if not cover.is_empty():
			paths = PackedStringArray([cover])
			from_cover = true
			if not for_picture:
				print("[Disc] %s: no disc scan, its cover %s is the label" % [rom_path.get_file(), cover.get_file()])
	if paths.is_empty():
		_paint_missing_label()
		return
	var lbl := get_node_or_null("GameLabel") as Label3D
	if lbl and lbl.visible:
		lbl.visible = false                              # the scan is on its way: no title flashed before it
		_title_waits = true
	if _label_loader == null:
		_label_loader = MediaLabelLoader.new()
		_label_loader.name = "LabelLoader"
		_label_loader.picture = for_picture
		_label_loader.kind = "media:label"
		_label_loader.art_ready.connect(func(_slot: StringName, tex: Texture2D) -> void: _show_label_art(tex))
		add_child(_label_loader)
	_label_loader.square = from_cover
	_label_print_from = _print_from() if from_cover else 0.0
	_label_loader.request({&"label": paths[0]})


## Where the print starts, metres from the centre: 0 for a scan (its own alpha carries the hole), the audio CD's band for a
## cover or a drawn face, which are opaque to the middle.
var _label_print_from := 0.0
var _paint_token := 0
## Faces being painted (MediaLabelPainter.cd is awaited): a menu tile's picture waits for them (picture_pending).
var _paints := 0


## The menu's picture-taker waits while this is true (MenuThumbBaker._art_pending): a painted face lands frames after
## the disc is built, and a tile taken before it showed a bare disc.
func picture_pending() -> bool:
	return _paints > 0


## The audio CD's print band (measured on a 120 mm disc) scaled to this disc: a GameCube's 80 mm or a UMD's 64 mm
## kept 23 mm would print only a thin ring of the cover.
func _print_from() -> float:
	return AudioDisc.PRINT_FROM * MediaDimensions.disc_diameter(systemid) / 0.12


## RetroXR's face for a disc with neither scan nor cover, drawn with the game's name; none for a Wii (its own template
## in _show_label_art) or a game with no name, where the floating title stands in.
func _paint_missing_label() -> void:
	if systemid == "wii" or game_label.is_empty():
		_show_label_art(null)
		return
	_paint_token += 1
	var token := _paint_token
	_paints += 1
	var face := await MediaLabelPainter.cd(self, game_label, "")
	if not is_instance_valid(self):
		return
	_paints -= 1
	if token != _paint_token:
		return
	if face == null:
		_show_label_art(null)
		return
	_label_print_from = _print_from()
	_show_label_art(face)


# _label_loader and _title_waits are RetroCartridge's (a cartridge's label decodes the same way): the title is hidden
# while the scan decodes and shown again if the scan does not decode.


func _show_label_art(tex: Texture2D) -> void:
	var lbl := get_node_or_null("GameLabel") as Label3D
	if tex != null:
		_set_label_tex(tex)
		if lbl:
			lbl.visible = false
		return
	if lbl and _title_waits:
		lbl.visible = true
	_title_waits = false
	if systemid != "wii":
		return
	_set_label_tex(WiiDiscLabel.TEXTURE)
	if lbl:
		WiiDiscLabel.fit_title(lbl, MediaDimensions.disc_diameter(systemid))


func _set_label_tex(tex: Texture2D) -> void:
	var body := get_node_or_null("DiscMesh") as MeshInstance3D
	if body == null:
		return
	var mat := body.get_surface_override_material(0) as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter("label_tex", tex)
	mat.set_shader_parameter("label_r_in", _label_print_from if tex != null else 0.0)


## The world basis this disc had when the hand let go of it. A bay cannot read
## that off the disc when it accepts one: the snap zone has already re-posed the
## body to its own grab point by the time has_picked_up fires, so the hand's
## heading is gone one call earlier than the bay ever runs.
var _release_basis := Basis.IDENTITY
var _release_msec := -100000


func let_go(by: Node3D, p_linear_velocity: Vector3, p_angular_velocity: Vector3) -> void:
	# A snap zone handing the disc on is not a hand letting go of it, and it lets
	# go from its OWN grab point: a bay drops the zone's grab before it seats, so
	# recording that release would overwrite the heading with the zone's every
	# time and the disc would always come up square.
	if not (by is XRToolsSnapZone):
		_release_basis = global_basis.orthonormalized()
		_release_msec = Time.get_ticks_msec()
	super(by, p_linear_velocity, p_angular_velocity)


## True for the moment after a hand let it go: a seat that takes it now is taking it from that hand, and may keep
## the heading it was released at (a seat filled by a spawn or a restore has no such heading to keep).
func released_by_hand_just_now() -> bool:
	return Time.get_ticks_msec() - _release_msec < 500


## The heading the hand released it at, in the frame of `bay`.
func release_basis_in(bay: Node3D) -> Basis:
	return bay.global_basis.orthonormalized().inverse() * _release_basis


## The spin of `held` about the platter axis of `seat`, in radians. Both are
## bases in the same frame; the platter axis is the disc's local Y.
##
## Swing-twist, not a projected X axis: the delta from seat to held is split
## into a swing (whatever tilt the hand holds the disc at) and a twist about
## the platter axis, and only the twist is kept. A projected axis reads the
## same thing when the disc is flat and drifts as it tips; this stays put.
##
## A disc offered label-down is righted first: a half turn about its own X,
## which keeps the rim point under the hand's thumb where it is and puts the
## label back up. The swing-twist split is undefined for a pure flip (the delta
## has no twist component to read), and a bay seats label-up anyway.
static func spin_of(seat: Basis, held: Basis) -> float:
	var d := (seat.orthonormalized().inverse() * held.orthonormalized()).orthonormalized()
	if d.y.y < 0.0:
		d = d * Basis(Vector3.RIGHT, PI)
	var q := d.get_rotation_quaternion()
	# The twist component about Y is (0, q.y, 0, q.w) normalised, and its angle
	# is 2*atan2(y, w). Wrapped, so a seat 350 degrees round reads as -10.
	return wrapf(2.0 * atan2(q.y, q.w), -PI, PI)


## `seat` turned by the spin the hand holds the disc at: flat in the seat, label
## up, and the same rim point toward the same wall as in the hand.
static func spin_basis(seat: Basis, held: Basis) -> Basis:
	return seat * Basis(Vector3.UP, spin_of(seat, held))


## The basis a bay should seat `media` at, given its authored seat basis `seat`
## and the basis the hand released it at, in the bay's own frame. A round platter
## is symmetric about its spin axis, so it is seated with the spin the hand was
## holding it at rather than snapped to one heading; anything else (a tape, a
## disc in an opaque caddy) seats exactly as authored.
static func seat_basis(seat: Basis, media: Node3D, bay: Node3D) -> Basis:
	var disc := media as RetroDisc
	if disc == null or not disc.can_visually_spin():
		return seat
	return spin_basis(seat, disc.release_basis_in(bay))


## How the socket preview should show this disc: `seat` is the pose the zone
## would seat it at, `held` the pose the hand wants it at, both in world space.
## The ghost lies flat in the seat but keeps the hand's spin, so what the player
## sees while hovering is what the bay will seat: turning the wrist turns the
## label in the well, and nothing jumps on release. Called from
## XRToolsSnapZone.preview_pose_for when the driver hands it the hand's pose.
func preview_basis_for(seat: Basis, held: Basis) -> Basis:
	if not can_visually_spin():
		return seat
	return spin_basis(seat, held)
