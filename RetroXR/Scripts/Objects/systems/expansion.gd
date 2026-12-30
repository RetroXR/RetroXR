## RetroExpansion — a console expansion as a physical unit you can pick up.
##
## The 64DD, the Famicom Disk System, the Mega-CD, the 32X. Each is its own box
## with its own media bay and its own connector, and each does nothing at all
## until a console is actually bolted to it. Spawn one, spawn the console, stand
## the two together, put a cartridge in one and a disk in the other, press power.
##
## It knows nothing about cores. What it knows is which console it fits, which
## way up it goes, and what its own bay is holding — RetroSystem asks it those
## three things at power-on and ExpansionCatalog turns the answers into a launch.
##
## Geometry
## --------
## Where the connector goes follows entirely from ExpansionCatalog's `mount`:
##   MOUNT_BELOW  the console stands on this unit, so the unit wears the SOCKET
##                on its roof and its media bay moves to the FRONT face, which is
##                where it has to be with a console sitting on top of it.
##   MOUNT_ABOVE  this unit stands on the console, so it wears the FOOT on its
##                underside and its bay sits on TOP, where nothing covers it.
## Both cases are the same two ExpansionPort calls with the arguments swapped.
class_name RetroExpansion
extends XRToolsPickable

const MEDIA_GROUP := "cartridge"
const SNAP_ZONE_SCENE := preload("res://addons/godot-xr-tools/objects/snap_zone.tscn")

## Which expansion this is — a key in ExpansionCatalog.ROWS. Set by the spawner
## before the unit enters the tree, the same way RetroSystem.systemid is.
@export var expansion_id: String = ""

## The ROM this unit carries in itself, for a cartridge-shaped unit that contains
## one. Empty on every unit that is only an enclosure.
##
## The BS-X cartridge is the case that needs it: the shell lives on the cartridge,
## and a pack in its bay is the CONTENT that shell loads. So the machine boots the
## pack when there is one and this ROM when the bay is empty, which is what the
## hardware does -- an empty BS-X cart still boots the town.
@export var rom_path: String = ""

## The card family this unit keeps its own saves in, or "" -- see
## ExpansionCatalog.memory_of. Read from the row in _ready.
var family: String = ""

## Identity of that memory, and literally its image's filename, the way a memory
## card's is. A restore sets it before the unit enters the tree; otherwise it is
## minted in _ready. Empty on a unit that keeps no memory.
@export var card_id: String = ""
@export var card_label: String = ""

## True only for memory this session invented -- see MemoryCard.minted. Only such
## memory may have its image created.
var minted := false

const SAVES_PANEL_SCENE_PATH := "res://Scenes/UI/memory_card_panel.tscn"
var _saves_panel: MemoryCardPanel = null

## Emitted when a console is bolted on or taken off, with the console (or null).
## The room's persistence and any future cable art listen to these rather than
## polling the socket.
signal host_changed(host: RetroSystem)

## A card completed a pass through this unit's groove. `strip` indexes the card's
## own strips, or -1 when the edge presented carries no dotcode.
signal card_swiped(card: Node3D, edge: String, strip: int)
## A pass was started and not finished.
signal card_swipe_aborted(card: Node3D)


## The console currently joined to this unit, whichever side the socket is on.
var _host: RetroSystem = null
## The socket, on a MOUNT_BELOW unit. Null on one that stands on a console — its
## opposite number lives on the console instead.
var _socket: XRToolsSnapZone = null
## The foot, on a MOUNT_ABOVE unit.
var _foot: XRToolsGrabPointSnap = null
## The connector tongue, on a unit that mounts AS a cartridge. Its length is set
## against whichever console is asking -- see _aim_connector.
var _connector: XRToolsGrabPointSnap = null
## This unit's own media bays, and what is in each. Almost always one; a Sufami
## Turbo has two. Indexed rather than given a second named field, so every
## accessor is `slot := 0` and the ~10 existing callers keep working untouched --
## the same shape RetroSystem uses for its two memory-card sockets.
var _bays: Array[XRToolsSnapZone] = []
var _slot: MediaSlot = null
var _slit: CardSwipeSlit = null
var _tray: MediaTray = null
## The drawer mechanism on a tray unit that has no lid -- the mouth in the front
## face and the shelf that runs out of it. Null on a lidded unit and on every
## other kind of bay.
var _disc_bay: ProceduralDiscBay = null
## A spring-loaded lid (the Sega CD Model 2's, as on a PlayStation): the hinge a
## hand pulls shut, the hidden frame it turns, the shell's LidPivot that follows
## it, and how far it opens. Null on every other unit.
var _lid_hinge: VRSpringLatchedHinge = null
var _lid_driver: Node3D = null
var _spring_lid: Node3D = null
var _spring_lid_open_deg := 85.0
var _media: Array[Node3D] = []
## Where the unit's slider stands (`slide_travel`), 0..1. Saved with the articulated controls.
var slide_value := 0.7

var _body: MeshInstance3D = null
var _label: Label3D = null
## The GLB a row's `shell` names, worn instead of the box. Null on a plain unit.
var _shell: Node3D = null
var _led_mat: BaseMaterial3D = null
var _led_on := false
var _watched_host: RetroSystem = null

## The glyph height expansion.tscn was authored at (font_size x pixel_size =
## 20 x 0.001). _fit_label never exceeds it, so it is also the ceiling.
const _LABEL_MAX_GLYPH := 0.02

## The top plate a row's cap_color paints — see _build_cap.
const _CAP_THICKNESS := 0.003
const _CAP_PROUD := 0.0002
## Where a seated disk's trailing edge sits against a shelled drive's face:
## negative is inside the mouth.
const _SHELL_DISK_PROUD := -0.008
## How far the shell's own eject cap travels; the modelled cap is small and
## already recessed, so the widget's default 8 mm pushed it through the case.
const _SHELL_EJECT_TRAVEL := 0.004

func _ready() -> void:
	super._ready()
	add_to_group(ExpansionPort.GROUP_EXPANSION)
	if not ExpansionCatalog.has(expansion_id):
		push_warning("[RetroExpansion] unknown expansion_id '%s'" % expansion_id)
		return
	_init_memory()
	_build_body()
	_build_connector()
	_build_media_bay()
	_build_accessory_mount()
	_build_ethernet_port()
	_build_link_relay()
	# A unit that stands free on its own cord (MOUNT_LEAD): the Datasette, the 1541.
	# And one cabled to another unit (`lead_to`): the RAM Adapter's cord to the drive.
	_build_lead()
	# The socket another unit's cord goes into (`lead_socket`): the drive's RAM socket.
	_build_lead_socket()
	# A unit that is a keyboard (`keyboard`: the Amiga 1000's): a key on each of its caps.
	UnitKeyboard.build(self)
	# A unit with a supply of its own (the 32X's adapter jack).
	ExpansionPower.build(self)
	# A unit the console's picture passes through (the 32X's A/V IN and OUT). After
	# the supply: whether it passes follows it.
	ExpansionAv.build(self)
	# A unit whose LINE OUT carries its console's sound (the Sega CD Model 2's, with
	# its MIXING input for a console that has a PHONES jack).
	ExpansionAudio.build(self)
	# A unit whose own A/V sockets carry the console docked in it (the CD-ROM²'s).
	ExpansionDockAv.build(self)
	# A slider of its own (The Voice's volume).
	ExpansionSlide.build(self)
	_update_label()
	_build_panel()


# ── its own memory ────────────────────────────────────────────────────────────


## Give a unit that keeps memory its identity. Unique against the images on disk
## and against every unit in the room, because two units spawned before either has
## an image would otherwise both be handed the same free name.
func _init_memory() -> void:
	family = ExpansionCatalog.memory_of(expansion_id)
	if family.is_empty():
		return
	if card_id.is_empty():
		var taken := {}
		for unit: Node in get_tree().get_nodes_in_group(ExpansionPort.GROUP_EXPANSION):
			if unit != self:
				taken[str(unit.get("card_id"))] = true
		var base := "%s MEMORY" % ExpansionCatalog.label_of(expansion_id).to_upper()
		var id := SramPaths.unique_card_id(base)
		var n := 1
		while taken.has(id):
			n += 1
			id = SramPaths.unique_card_id("%s %d" % [base, n])
		card_id = id
		minted = true
	if card_label.is_empty():
		card_label = card_id


## The menu verb. A unit that IS memory -- a Backup RAM Cartridge, with no bay of
## its own -- opens its card panel, as a memory card in the hand does. Every other
## unit keeps the generic panel it always had; a Sega CD's own memory is on its
## console's Saves tab rather than on a panel of the unit's.
func toggle_options_ui(camera: Node3D) -> void:
	if family.is_empty() or not ExpansionCatalog.media_of(expansion_id).is_empty():
		ObjectOptionsPanel.toggle_for(self, camera)
		return
	var panel := ensure_saves_panel()
	if panel.visible:
		panel.hide_panel()
	else:
		panel.show_for(self, camera)


## The panel that manages this unit's memory: the console menu's Saves tab drives
## it, and a Backup RAM Cartridge also opens it in the room. Null on a unit that
## keeps no memory.
func ensure_saves_panel() -> MemoryCardPanel:
	if family.is_empty():
		return null
	if _saves_panel == null:
		_saves_panel = (load(SAVES_PANEL_SCENE_PATH) as PackedScene).instantiate()
		add_child(_saves_panel)
	return _saves_panel


# ── the box ───────────────────────────────────────────────────────────────────


func size() -> Vector3:
	return ExpansionCatalog.size_of(_shell_id())


## The id this unit's shell is read by: its own, or the one of its variant's shell
## where a mod's shell has a molding for that market (ExpansionCatalog.shell_key).
## Set before the unit enters the room, as its variant is.
func _shell_id() -> String:
	return ExpansionCatalog.shell_key(expansion_id, SystemModelRegistry.variant_of(self))


func _build_body() -> void:
	var s := size()
	_body = $Body as MeshInstance3D
	var mesh := BoxMesh.new()
	mesh.size = s
	_body.mesh = mesh
	var mat := StandardMaterial3D.new()
	# A shade darker than the console box so a stack reads as two machines from
	# across the room rather than one tall one.
	mat.albedo_color = Color(0.38, 0.38, 0.40)
	mat.roughness = 0.7
	_body.set_surface_override_material(0, mat)
	_build_cap(s)
	_build_shell(s)
	if _shell == null:
		_build_unit_body()

	var shape := $CollisionShape3D as CollisionShape3D
	var box := BoxShape3D.new()
	box.size = s
	shape.shape = box

	var pointer_shape := $PointerArea/CollisionShape3D as CollisionShape3D
	var ptr := BoxShape3D.new()
	# The case's own size: grown, it took beams meant for whatever stood beside
	# the unit or on it.
	ptr.size = s
	pointer_shape.shape = ptr
	_fit_boxes(shape, pointer_shape)

	_label = $NameLabel as Label3D
	# Above the slit on a front-loading unit and below the join on a top-mounting
	# one, so the name never lands on the mouth the media goes into (it did: the
	# 64DD's plate sat across its own slit) and never on the console it stands on.
	# High too on a unit that stands in a slot (label_top), which the foot of its
	# face is inside.
	var mount := ExpansionCatalog.mount_of(expansion_id)
	var front_loading := mount == ExpansionCatalog.MOUNT_BELOW \
		or ExpansionCatalog.loader_of(expansion_id) == MediaDimensions.LOADER_SLOT
	var label_y := (s.y * 0.5 - 0.014) \
		if front_loading or ExpansionCatalog.label_top_of(expansion_id) else (-s.y * 0.5 + 0.010)
	# A unit that stands in the room is read from +Z, but a unit that IS a
	# cartridge is swallowed by a console and read from the other side: the
	# console's slot seats it facing away, so a name on +Z is the face nobody can
	# see, printed backwards through the shell.
	# A row can say otherwise (label_front).
	var cartridge := mount == ExpansionCatalog.MOUNT_CARTRIDGE \
		and not ExpansionCatalog.label_front_of(expansion_id)
	var label_z := (-s.z * 0.5 - 0.001) if cartridge else (s.z * 0.5 + 0.001)
	_label.position = Vector3(0.0, label_y, label_z)
	_label.rotation = Vector3(0.0, PI, 0.0) if cartridge else Vector3.ZERO
	# A real shell carries its own markings.
	_label.visible = _shell == null


## The GLB a row names, scaled per axis to the catalog size and centred on the
## box it replaces, so every socket, mouth and button placed from `size` still
## lands on it.
func _build_shell(s: Vector3) -> void:
	var path := ExpansionCatalog.shell_of(_shell_id())
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var packed := load(path) as PackedScene
	if packed == null:
		return
	var shell := packed.instantiate() as Node3D
	shell.name = "Shell"
	add_child(shell)
	var ab := _mesh_bounds(shell)
	if ab.size.x <= 0.0001 or ab.size.y <= 0.0001 or ab.size.z <= 0.0001:
		shell.queue_free()
		return
	var k := Vector3(s.x / ab.size.x, s.y / ab.size.y, s.z / ab.size.z)
	shell.scale = k
	shell.position = -(ab.position + ab.size * 0.5) * k + ExpansionCatalog.shell_offset_of(_shell_id())
	_shell = shell
	_body.visible = false
	_build_shell_lods(shell)
	var albedo := ExpansionCatalog.shell_albedo_for(_shell_id(), SystemModelRegistry.variant_of(self))
	if not albedo.is_empty():
		ModelMaterialFix.retexture(shell, "shell", albedo)
	_paint_shell(ExpansionCatalog.shell_paint_for(_shell_id(), SystemModelRegistry.variant_of(self)))

	_adopt_shell_led(shell)


## The row's or variant's `shell_paint` on every level of the shell: each named material
## gets a copy in its color, so the imported one, and every other unit, keeps its own.
func _paint_shell(paint: Dictionary) -> void:
	if paint.is_empty():
		return
	var copies := {}
	var painted := 0
	for level in get_children():
		if level != _shell and not str(level.name).begins_with("ShellLOD"):
			continue
		for n in ([level] + level.find_children("*", "MeshInstance3D", true, false)):
			var mi := n as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			for i in mi.mesh.get_surface_count():
				var mat := mi.get_active_material(i) as BaseMaterial3D
				if mat == null or not paint.has(mat.resource_name):
					continue
				if not copies.has(mat):
					var copy := mat.duplicate() as BaseMaterial3D
					copy.albedo_color = paint[mat.resource_name]
					copies[mat] = copy
				mi.set_surface_override_material(i, copies[mat])
				painted += 1
	if painted == 0:
		push_warning("[Expansion] %s: its shell has none of %s to paint" % [expansion_id, paint.keys()])
	else:
		print("[Expansion] %s: %d shell surfaces painted (%s)" % [expansion_id, painted, SystemModelRegistry.variant_of(self)])


## A unit no mod dresses whose row names a `body` (UnitBody): it wears that, built at the
## real unit's sizes with its empties named as a shell's are, so everything below that
## reads the shell (its slot's anchor, the door, the lid, the cord, the lamp) reads it.
func _build_unit_body() -> void:
	var kind := str(ExpansionCatalog.field_of(expansion_id, "body"))
	if kind.is_empty():
		return
	var built := UnitBody.instantiate(kind)
	if built == null:
		push_warning("[Expansion] %s: no body '%s'" % [expansion_id, kind])
		return
	add_child(built)
	_shell = built
	_body.visible = false
	_adopt_shell_led(built)


## The shell's lamp (the row's `led_node`) lit by the core's LED, on its own material.
func _adopt_shell_led(shell: Node3D) -> void:
	var led := shell.find_child(str(ExpansionCatalog.field_of(_shell_id(), "led_node")), true, false) as MeshInstance3D
	if led != null and led.get_active_material(0) is BaseMaterial3D:
		_led_mat = (led.get_active_material(0) as BaseMaterial3D).duplicate()
		_led_mat.emission_enabled = false
		_led_mat.emission = Color(1.0, 0.12, 0.05)
		_led_mat.emission_energy_multiplier = 2.5
		led.set_surface_override_material(0, _led_mat)
		host_changed.connect(_watch_access_led)


## A shell that is not its bounding box (the row's `boxes`: the Sega CD Model 2's long
## low base and its tall drive) gets a collision and pointer box per part, so a console
## standing on the low part is not inside the unit's box, and a beam at it reaches it.
## The boxes are in the shell's GLB frame, carried into this unit's by the shell's own
## fit. The first box takes the scene's shape nodes; the rest are added beside them.
func _fit_boxes(shape: CollisionShape3D, pointer_shape: CollisionShape3D) -> void:
	var boxes := ExpansionCatalog.boxes_of(_shell_id())
	if boxes.is_empty() or _shell == null:
		return
	for i in boxes.size():
		var a: AABB = boxes[i]
		var centre := _shell.transform * a.get_center()
		var size := a.size * _shell.scale
		for pair: Array in [[shape, self], [pointer_shape, pointer_shape.get_parent()]]:
			var target: CollisionShape3D = pair[0]
			if i > 0:
				target = CollisionShape3D.new()
				target.name = "%s%d" % [(pair[0] as Node).name, i + 1]
				(pair[1] as Node).add_child(target)
			var box := BoxShape3D.new()
			box.size = size
			target.shape = box
			target.position = centre
	print("[RetroExpansion] %s: %d collision boxes from its row" % [expansion_id, boxes.size()])


## The shell's lower levels of detail, each given the shell's own scale and offset
## and shown only in its band of camera distance. The levels share the shell's
## bounds, which is what lets its numbers carry over. Markers (SocketMarker,
## AccessLed, ...) are only ever read off the full shell.
func _build_shell_lods(shell: Node3D) -> void:
	var lods := ExpansionCatalog.shell_lods_of(_shell_id())
	if lods.is_empty():
		return
	var levels: Array[Node3D] = [shell]
	var starts: Array[float] = [0.0]
	for entry: Array in lods:
		var path := str(entry[0])
		if not ResourceLoader.exists(path):
			continue
		var packed := load(path) as PackedScene
		if packed == null:
			continue
		var level := packed.instantiate() as Node3D
		level.name = "ShellLOD%d" % levels.size()
		level.scale = shell.scale
		level.position = shell.position
		add_child(level)
		levels.append(level)
		starts.append(float(entry[1]))
	for i in levels.size():
		var begin: float = starts[i]
		var end: float = starts[i + 1] if i + 1 < levels.size() else 0.0
		for n in levels[i].find_children("*", "GeometryInstance3D", true, false):
			var g := n as GeometryInstance3D
			g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			g.visibility_range_begin = begin
			g.visibility_range_end = end
			# No margins: with fading off a margin is hysteresis from a hidden start, so a model loaded near a
			# switch distance drew no level at all (Godot starts every instance hidden).
			g.visibility_range_begin_margin = 0.0
			g.visibility_range_end_margin = 0.0


## Bounds of every mesh under `root`, in `root`'s own space.
static func _mesh_bounds(root: Node3D) -> AABB:
	var to_root := root.global_transform.affine_inverse()
	var acc := AABB()
	var first := true
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var ab: AABB = (to_root * mi.global_transform) * mi.get_aabb()
		acc = ab if first else acc.merge(ab)
		first = false
	return acc


## A named node of the shell, or null on a plain unit.
func has_shell() -> bool:
	return _shell != null


func shell_node(node_name: String) -> Node3D:
	return _shell_node(node_name)


## The slider moved by a hand (ExpansionSlide): a running game hears it.
func set_slide_value(value: float) -> void:
	slide_value = clampf(value, 0.0, 1.0)
	if _host != null:
		_host.refresh_voice_option()


func _shell_node(node_name: String) -> Node3D:
	if _shell == null:
		return null
	return _shell.find_child(node_name, true, false) as Node3D


## The ACCESS lamp is the drive's, so it follows the core's LED interface
## through the console standing on the unit, as the Satellaview's does. Which of
## the core's LEDs it is, is the row's `access_led` (ExpansionCatalog): snes9x's
## Satellaview publishes it as LED 0, genesis_plus_gx's Sega CD as LED 1 (its 0 is
## the Z80).


func _watch_access_led(sys: RetroSystem) -> void:
	if is_instance_valid(_watched_host):
		var old: Libretro = _watched_host.get_libretro_node()
		if old != null and old.led_state.is_connected(_on_core_led):
			old.led_state.disconnect(_on_core_led)
	_watched_host = sys
	_set_led(false)
	if sys == null:
		return
	var node: Libretro = sys.get_libretro_node()
	if node != null and not node.led_state.is_connected(_on_core_led):
		node.led_state.connect(_on_core_led)
		print("[RetroExpansion] %s: ACCESS lamp follows %s's core LED %d"
			% [expansion_id, sys.name, ExpansionCatalog.access_led_of(expansion_id)])


func _on_core_led(led: int, on: bool) -> void:
	if led == ExpansionCatalog.access_led_of(expansion_id):
		_set_led(on)


func _set_led(on: bool) -> void:
	if on == _led_on or _led_mat == null:
		return
	_led_on = on
	_led_mat.emission_enabled = on


## The coloured plate across a unit's top face, for a row that names one. The
## Expansion Pak's red top is the only one so far, and it earns its keep: in a
## bay where it and the Jumper Pak are the same size and the same shape, colour
## is the only thing that says which of the two is currently installed.
##
## Sunk so its top finishes level with the shell rather than standing proud of
## it -- the pak lives in a 24 mm well with a lid 5 mm above it, and a plate
## that added height would foul the lid. The fifth of a millimetre it does
## stand is the same trick ExpansionPort uses on its connector: two coplanar
## faces have no depth order and shimmer, and 0.2 mm is far too small to read.
func _build_cap(s: Vector3) -> void:
	var cap := _body.get_node_or_null("CapPlate") as MeshInstance3D
	var colour := ExpansionCatalog.cap_color_of(expansion_id)
	if colour.a <= 0.0:
		if cap != null:
			cap.queue_free()
		return
	if cap == null:
		cap = MeshInstance3D.new()
		cap.name = "CapPlate"
		_body.add_child(cap)
	var mesh := BoxMesh.new()
	# Inset a hair on both spans so the sides never land in the shell's own
	# planes either.
	mesh.size = Vector3(s.x * 0.98, _CAP_THICKNESS, s.z * 0.98)
	cap.mesh = mesh
	cap.position = Vector3(0.0, s.y * 0.5 - _CAP_THICKNESS * 0.5 + _CAP_PROUD, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = 0.55
	cap.set_surface_override_material(0, mat)


## The front face some units wear -- the Satellaview's POWER and ACCESS lamps are
## the only one so far. The scene is named by the catalog row rather than by an
## id test here, the same way every other per-unit fact in this file is, and the
## panel finds this unit's console through host_changed on its own.
func _build_panel() -> void:
	var scene_path := ExpansionCatalog.panel_of(expansion_id)
	if scene_path.is_empty():
		return
	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_warning("[RetroExpansion] '%s' names a panel that will not load: %s"
			% [expansion_id, scene_path])
		return
	add_child(packed.instantiate())


## The unit's own name, from the catalog. It does not name the console bolted to
## it -- a stack is read from the console's plate, which carries both halves.
func _update_label() -> void:
	if _label == null:
		return
	_label.text = ExpansionCatalog.display_label_of(expansion_id)
	_fit_label()


## Shrink the plate until it fits the case it is printed on.
##
## The authored pixel_size gives a fixed ~20 mm of glyph height whatever the
## unit is, which is right for the boxes this file was written for -- a 64DD is
## 300 mm wide -- and absurd on a 75 mm Jumper Pak, where "Expansion Pak" came
## out wider than the whole module and read as a floating banner beside the
## console rather than a name printed on it.
##
## Both bounds only ever REDUCE the authored size (the min against
## _LABEL_MAX_GLYPH), so every unit that already looked right is untouched and
## only the small ones move.
func _fit_label() -> void:
	var s := size()
	if s.x <= 0.0 or _label.font_size <= 0:
		return
	var chars := maxi(_label.text.length(), 1)
	# ~0.55 em per character is close enough for a proportional face; this only
	# has to stop the text overrunning the case, not typeset it.
	var by_width := (s.x * 0.9) / (float(chars) * 0.55)
	var glyph := minf(_LABEL_MAX_GLYPH, minf(by_width, s.y * 0.45))
	_label.pixel_size = glyph / float(_label.font_size)


# ── the connector ─────────────────────────────────────────────────────────────


func _build_connector() -> void:
	var s := size()
	var span := Vector2(s.x, s.z)
	# A unit on a lead has neither a foot nor a socket: it stands where it is put,
	# and its cord's plug is what joins it (_build_lead).
	if ExpansionCatalog.mount_of(expansion_id) == ExpansionCatalog.MOUNT_LEAD:
		return
	if ExpansionCatalog.mount_of(expansion_id) == ExpansionCatalog.MOUNT_CARTRIDGE:
		# We ARE the cartridge -- the console's own slot takes us, and joining the
		# group that slot accepts is most of it.
		add_to_group(MEDIA_GROUP)
		# But not all of it. A snap zone seats an object by its grab point, and
		# with none the object's ORIGIN lands on the zone -- which for a cartridge
		# slot is where a cartridge's MIDDLE sits, well inside the console. A
		# cartridge is meant to be mostly swallowed; a whole machine is not, and
		# the Jaguar CD sank into the Jaguar far enough to bury its own OPEN
		# button.
		#
		# What actually goes into the slot is this unit's connector, so that is
		# what the grab point marks: a tongue hanging below the unit, long enough
		# that the unit's underside comes to rest ON the console's roof with only
		# the connector inside it.
		#
		# How long that tongue is cannot be decided here. It is the distance from
		# the console's cartridge slot up to its top face, which is a different
		# figure on every shell -- so the point is placed when a slot actually
		# asks for it, in _get_grab_point, against the machine asking. Derived
		# from the CARTRIDGE's height instead, the 32X and the Jaguar CD floated
		# well above their consoles.
		_connector = XRToolsGrabPointSnap.new()
		_connector.name = "CartridgeConnector"
		_connector.require_group = ExpansionPort.GROUP_CART_SLOT
		add_child(_connector)
		_aim_connector(null)
		# By hand, for the same reason the foot is: XRToolsPickable collects its
		# grab points in _ready, which has already run by the time we get here.
		_grab_points.push_back(_connector)
		return

	if ExpansionCatalog.mount_of(expansion_id) == ExpansionCatalog.MOUNT_BELOW:
		# The console stands on us: we hold the socket, and only the console this
		# unit was made for is allowed into it.
		var seat_y := ExpansionCatalog.seat_y_of(_shell_id())
		_socket = ExpansionPort.build_socket(self, s.y * 0.5 if is_nan(seat_y) else seat_y, span,
			ExpansionPort.GROUP_SYSTEM, _accepts_host, _shell == null)
		# A unit the console stands BESIDE part of (the Sega CD Model 2) says where its
		# foot lands, in the shell's frame: the drive's wall, which a Genesis's right
		# side goes against whatever its width.
		var seat: Variant = ExpansionCatalog.seat_of(_shell_id())
		if seat is Vector3 and _shell != null:
			_socket.position = _shell.transform * (seat as Vector3)
		_socket.has_picked_up.connect(_on_host_seated)
		_socket.has_dropped.connect(_on_host_lifted)
	else:
		# We stand on the console: we wear the foot, and the console's own socket
		# is what takes us. Registered by hand because XRToolsPickable collects
		# grab points in its _ready, which has already run by the time we get here.
		# A shell molds its own connector: the plate is for the primitive box,
		# and under a Jumper Pak's shell it hung below it as a block.
		_foot = ExpansionPort.build_foot(self, -s.y * 0.5, span, _shell == null)
		var foot_at: Variant = ExpansionCatalog.foot_at_of(_shell_id())
		if foot_at is Vector3:
			_foot.position = foot_at
		_grab_points.push_back(_foot)


## Aim the connector at `zone`'s machine before handing it over.
##
## snap_pose_for asks for the grab point every time it ranks or previews a zone,
## and the answer decides where this unit lands, so setting it here makes the
## ghost and the seat agree by construction -- they are the same query.
##
## A null zone (or one that belongs to no console) leaves the tongue at zero, so
## the unit seats on the slot itself. That is where a preview sits for the few
## frames before a console's model has meshes to measure, and it is never cached.
func _get_grab_point(grabber: Node3D, current: XRToolsGrabPoint) -> XRToolsGrabPoint:
	var point := super(grabber, current)
	if point != null and point == _connector:
		_aim_connector(grabber as XRToolsSnapZone)
	return point


func _aim_connector(zone: XRToolsSnapZone) -> void:
	if _connector == null:
		return
	# The seat composes this point's whole transform, so turning it turns the unit
	# in the slot (snap_pose_for). The e-Reader goes in facing the other way from a
	# cartridge's label.
	_connector.basis = Basis(Vector3.UP, deg_to_rad(ExpansionCatalog.seat_yaw_of(_shell_id())))
	# A unit whose modelled tongue goes INTO the slot, the way a cartridge's does
	# (the e-Reader), names the point the seat takes: where a cartridge's middle
	# would be if the tongue were one. Every console's slot already seats a
	# cartridge there, so no console needs measuring.
	var fixed: Variant = ExpansionCatalog.connector_of(_shell_id())
	if fixed is Vector3:
		_connector.position = fixed
		return
	# In another unit's own slot it stands foot down, as a cartridge does.
	if zone != null and zone.get_parent() is RetroExpansion:
		var cart := MediaDimensions.cart_size(ExpansionCatalog.host_of(expansion_id))
		_connector.position = Vector3(0.0, (cart.y - size().y) * 0.5, 0.0)
		return
	var lift := 0.0
	if zone != null:
		var n: Node = zone.get_parent()
		while n != null:
			if n is RetroSystem:
				lift = (n as RetroSystem).roof_above_cartridge_slot()
				break
			n = n.get_parent()
	_connector.position = Vector3(0.0, -(size().y * 0.5 + lift), 0.0)


## Socket gate: is this the console this unit bolts to? A Mega-CD takes a Mega
## Drive and refuses everything else, silently, the way every snap zone here does.
func _accepts_host(obj: Node3D) -> bool:
	var sys := obj as RetroSystem
	if sys == null:
		return false
	# The opening our plug goes up into is shut while its cover is on, as on the
	# real console: the cover has to come off before the console stands on us.
	if sys.port_cover_on(ExpansionCatalog.cover_socket_of(expansion_id)):
		return false
	# Its connector already taken by another unit (a PC Engine with an AV Booster in
	# its EXT BUS does not dock in a CD-ROM²).
	if sys.expansion_bus_taken(ExpansionCatalog.bus_of(expansion_id), self):
		return false
	return ExpansionCatalog.takes_host(expansion_id, sys.systemid)


func _on_host_seated(obj: Node3D) -> void:
	var sys := obj as RetroSystem
	if sys == null:
		return
	_bind_host(sys)
	# The console standing on us is frozen while it does: we carry its box.
	SeatedCollision.lend(self, sys, _socket)


func _on_host_lifted() -> void:
	SeatedCollision.withdraw_zone(self, _socket)
	_unbind_host()


## Called from either side of the join: by our own socket when we took a console,
## and by the console's socket when IT took us.
func _bind_host(sys: RetroSystem) -> void:
	if _host == sys:
		return
	_unbind_host()
	_host = sys
	print("[RetroExpansion] %s: on %s (%s)" % [expansion_id, sys.name, sys.systemid])
	# The seated machine is frozen and rides us through the scene graph; without
	# this the two boxes fight at the face they are pressed together at. A unit on a
	# lead stands apart, and bumps into its console as anything else would.
	if not _on_lead():
		add_collision_exception_with(sys)
	_except_accessory_from(sys, true)
	sys.attach_expansion(self)
	# Our plug fills the opening its cover came off: the cover cannot go back
	# while the console stands on us.
	sys.block_port_cover(ExpansionCatalog.cover_socket_of(expansion_id), true)
	# Seated in one of the console's sockets (a Super Game Boy or a 32X in the
	# cartridge slot), this unit is frozen and stands well out of it: the console
	# carries its box, and through it whatever is in this unit's own bay.
	# Not when the zone is ANOTHER unit's slot (S&K in a 32X): that unit already
	# carries our box, and lending it to the console as well would put a second
	# copy of it there, at a pose read from a zone the console does not own.
	var zone := _holding_zone()
	if zone != null and nested_in() == null:
		SeatedCollision.lend(sys, self, zone)
	_update_label()
	host_changed.emit(sys)
	# A relay in the console's DC IN draws on our DC OUT (DcOutlet): ask the supplies again.
	MainsPower.changed(get_tree())
	for unit in _nested_units():
		_bind_nested(unit)
	settle_cabled_unit()


func _unbind_host() -> void:
	if _host == null:
		return
	var was := _host
	# What is in our slot leaves the console with us.
	for unit in _nested_units():
		if unit.get_host() == was:
			print("[RetroExpansion] %s: off %s with %s" % [unit.expansion_id, was.name, expansion_id])
			unit.unbind_from_host()
	_host = null
	settle_cabled_unit()
	if is_instance_valid(was):
		print("[RetroExpansion] %s: off %s (%s)" % [expansion_id, was.name, was.systemid])
		SeatedCollision.withdraw(was, self)
		if not _on_lead():
			remove_collision_exception_with(was)
		_except_accessory_from(was, false)
		was.detach_expansion(self)
		was.block_port_cover(ExpansionCatalog.cover_socket_of(expansion_id), false)
	_update_label()
	host_changed.emit(null)
	if is_inside_tree():
		MainsPower.changed(get_tree())


## The unit this one's cord joined to its console, or null.
var _cabled_unit: RetroExpansion = null


## Join the unit at the far end of our cord to the console we are on, or part it (its row's
## `joined_by`: the HBD-50 drive behind its interface cartridge). Asked when our plug moves
## (UnitLead) and when we go on or off a console.
func settle_cabled_unit() -> void:
	var lead := get_lead()
	var port := lead.plug.seated_port() if lead != null and is_instance_valid(lead.plug) and not lead.binds_host() else null
	var far := port.get_device() as RetroExpansion if port != null else null
	if far != null and ExpansionCatalog.joined_by_of(far.expansion_id) != expansion_id:
		far = null
	if is_instance_valid(_cabled_unit) and (_cabled_unit != far or get_host() == null):
		print("[Expansion] %s: parted from %s" % [_cabled_unit.expansion_id, expansion_id])
		_cabled_unit.unbind_from_host()
		_cabled_unit = null
	if far != null and get_host() != null and far.get_host() != get_host():
		_cabled_unit = far
		print("[Expansion] %s: on %s through %s" % [far.expansion_id, get_host().name, expansion_id])
		far.bind_to_host(get_host())


## The console's socket holding this unit, or null for a unit the console stands on.
func _holding_zone() -> Node3D:
	var mount := ExpansionCatalog.mount_of(expansion_id)
	if mount == ExpansionCatalog.MOUNT_BELOW or mount == ExpansionCatalog.MOUNT_LEAD:
		return null
	var driver: Variant = VrHold.grab_driver(self)
	if driver == null or not is_instance_valid(driver.primary):
		return null
	return driver.primary.by as XRToolsSnapZone


## What it runs on, for its menu's Power section (ObjectOptionsPanel ->
## PowerMenuRows): the 32X's, the Sega CD's or the Disk System's own supply
## (ExpansionPower), or null for a unit that runs off its console.
func power_input() -> PowerInput:
	return PowerInput.of(self)


## The console this unit is joined to, or null.
func get_host() -> RetroSystem:
	return _host if is_instance_valid(_host) else null


## Bolt to `sys` from the console's side. Only meaningful on a MOUNT_ABOVE unit;
## a MOUNT_BELOW unit is bound by its own socket instead.
func bind_to_host(sys: RetroSystem) -> void:
	_bind_host(sys)


func unbind_from_host() -> void:
	_unbind_host()


# ── a unit on a lead (MOUNT_LEAD) ─────────────────────────────────────────────

## The cord of a unit on a lead, or null (UnitLead).
var _lead: UnitLead = null
## The node a disk turns shut behind it (the row's `lever_node`), and its tween.
var _lever: Node3D = null
var _lever_rest := Basis.IDENTITY
var _lever_rest_at := Vector3.ZERO
## The row's `lever_parts`: [node, rest basis, rest position, its row entry] each.
var _lever_parts: Array = []
var _lever_tween: Tween = null
var _lever_shut := false


func _on_lead() -> bool:
	return ExpansionCatalog.mount_of(expansion_id) == ExpansionCatalog.MOUNT_LEAD


## A unit on a lead gets its cord: from the shell's `lead_anchor` empty (the
## Datasette's and the 1541's CableAnchor), its -Z the way the cord leaves, else
## from the middle of the box's back face. Its plug is the row's `lead_connector`.
func _build_lead() -> void:
	_find_lever()
	if not _on_lead():
		_build_cord_to_unit()
		return
	var connector := ExpansionCatalog.lead_connector_of(expansion_id)
	# The drive an interface cartridge's cord goes to: the cord is the cartridge's.
	if connector.is_empty() and not ExpansionCatalog.joined_by_of(expansion_id).is_empty():
		return
	if connector.is_empty():
		push_warning("[Expansion] %s is MOUNT_LEAD with no lead_connector: no cord" % expansion_id)
		return
	var exit := _shell_node(str(ExpansionCatalog.field_of(_shell_id(), "lead_anchor")))
	if exit == null:
		var s := size()
		exit = Node3D.new()
		exit.name = "LeadExit"
		add_child(exit)
		# -Z out of the back face, so the cord leaves backward.
		exit.position = Vector3(0.0, -s.y * 0.25, -s.z * 0.5)
	if _shell == null and _led_mat == null and not str(ExpansionCatalog.field_of(_shell_id(), "led_node")).is_empty() \
			and ExpansionCatalog.loader_of(expansion_id) == MediaDimensions.LOADER_SLOT:
		_build_stand_in_led(size())
	_build_own_lead_sockets(connector)
	_lead = UnitLead.attach(self, exit, connector, float(ExpansionCatalog.field_of(_shell_id(), "lead_length")))
	print("[Expansion] %s: on its own %.2f m %s to %s" % [expansion_id,
		float(ExpansionCatalog.field_of(_shell_id(), "lead_length")),
		"cable (a plug at each end)" if not _own_lead_sockets.is_empty() else "cord", Connectors.label_of(connector)])


## The shell's door (the row's `lever_node`, `lever_parts`) as it stands with nothing in,
## on any unit: a drive on its cord, the Interface 2 on the computer's edge.
func _find_lever() -> void:
	var lever_name := str(ExpansionCatalog.field_of(_shell_id(), "lever_node"))
	if _lever == null and not lever_name.is_empty():
		_lever = _shell_node(lever_name)
		if _lever != null:
			_lever_rest = _lever.basis
			_lever_rest_at = _lever.position
			if bool(ExpansionCatalog.field_of(_shell_id(), "lever_drawn_shut")):
				var axis: Vector3 = ExpansionCatalog.field_of(_shell_id(), "lever_axis")
				var deg := float(ExpansionCatalog.field_of(_shell_id(), "lever_closed_deg"))
				_lever_rest = _lever.basis * Basis(axis.normalized(), -deg_to_rad(deg))
				_lever_rest_at -= ExpansionCatalog.field_of(_shell_id(), "lever_closed_move") as Vector3
				_lever.basis = _lever_rest
				_lever.position = _lever_rest_at
	_lever_parts.clear()
	for entry: Variant in (ExpansionCatalog.field_of(_shell_id(), "lever_parts") as Array):
		if not (entry is Dictionary):
			continue
		var part := _shell_node(str((entry as Dictionary).get("node", "")))
		if part != null:
			_lever_parts.append([part, part.basis, part.position, entry])


## The unit's own sockets for its cable's other end (`lead_sockets`).
var _own_lead_sockets: Array[UnitLeadPort] = []


## A unit whose cord is a cable (`lead_sockets`: the serial-bus drives' two SERIAL DINs)
## gets a UnitLeadPort at each named empty of its shell, its +Z the way the plug goes in
## (so the port, +Z out of the mouth, is the empty turned half round about Y), named
## "<empty less Anchor>LeadSocket" so a save finds it. A shell or built body draws the
## socket itself; the port's stand-in mouth is hidden on it.
func _build_own_lead_sockets(connector: String) -> void:
	if not _own_lead_sockets.is_empty():
		return
	for anchor_name: Variant in _shell_lead_sockets():
		var anchor := _shell_node(str(anchor_name))
		if anchor == null:
			push_warning("[Expansion] %s: no %s on its shell for a %s socket" % [expansion_id, anchor_name, connector])
			continue
		var port := UnitLeadPort.make(connector)
		port.name = str(anchor_name).trim_suffix("Anchor") + "LeadSocket"
		port.own_cord = true
		var at := global_transform.affine_inverse() * anchor.global_transform if anchor.is_inside_tree() \
			else _relative_to_self(anchor)
		var roll := deg_to_rad(float(ExpansionCatalog.field_of(_shell_id(), "lead_socket_roll_deg")))
		port.transform = Transform3D(at.basis.orthonormalized() * Basis(Vector3.UP, PI) * Basis(Vector3.BACK, roll), at.origin)
		var mouth := port.get_node_or_null("Mouth") as Node3D
		if mouth != null:
			mouth.visible = false
		add_child(port)
		_own_lead_sockets.append(port)
		print("[Expansion] %s: its own %s socket %s at %s" % [expansion_id, connector, port.name, port.position])


## The empties, read through the shell (a mod's may name its own; one that says nothing
## keeps the row's).
func _shell_lead_sockets() -> Array:
	if ExpansionCatalog.lead_sockets_of(expansion_id).is_empty():
		return []
	var r: Variant = ExpansionCatalog.field_of(_shell_id(), "lead_sockets")
	return r as Array if r is Array and not (r as Array).is_empty() else ExpansionCatalog.lead_sockets_of(expansion_id)


## The unit's own sockets for its cable (`lead_sockets`), in the row's order.
func own_lead_sockets() -> Array[UnitLeadPort]:
	var out: Array[UnitLeadPort] = []
	for port: UnitLeadPort in _own_lead_sockets:
		if is_instance_valid(port):
			out.append(port)
	return out


# The cord's plugs on the wire, named by the unit (MainsSync, EV_RCA_PLUG / EV_RCA_UNPLUG):
# the cord is no object of its own there.

func seating() -> Array[Dictionary]:
	var lead := get_lead()
	if lead == null:
		var none: Array[Dictionary] = []
		return none
	return lead.seating()


func net_seat_plug(end: int, _cord: int, device: Node3D, port_name: String) -> void:
	var lead := get_lead()
	if lead != null:
		lead.net_seat_plug(end, device, port_name)


func net_release_plug(end: int, _cord: int) -> void:
	var lead := get_lead()
	if lead != null:
		lead.net_release_plug(end)


## A unit cabled to ANOTHER unit (the row's `lead_to`): its cord, from the same
## `lead_anchor` empty, to a plug that seats in that unit's `lead_socket`. It joins
## nothing (UnitLead.binds_host): the console's stack already does.
func _build_cord_to_unit() -> void:
	var to := ExpansionCatalog.lead_to_of(expansion_id)
	if to.is_empty():
		return
	var connector := ExpansionCatalog.cord_connector_of(expansion_id)
	if connector.is_empty():
		push_warning("[Expansion] %s has a lead_to (%s) but no lead_connector: no cord" % [expansion_id, to])
		return
	var exit := _shell_node(str(ExpansionCatalog.field_of(_shell_id(), "lead_anchor")))
	if exit == null:
		exit = get_node_or_null("LeadExit") as Node3D
	if exit == null:
		var s := size()
		exit = Node3D.new()
		exit.name = "LeadExit"
		add_child(exit)
		exit.position = Vector3(0.0, 0.0, -s.z * 0.5)
	var length := float(ExpansionCatalog.field_of(_shell_id(), "lead_length"))
	_lead = UnitLead.attach(self, exit, connector, length)
	print("[Expansion] %s: its %.2f m cord (plug %s) to a %s unit's socket, from %s" % [expansion_id, length,
		connector, to, exit.name])


## The socket a unit carries for another unit's cord (the row's `lead_socket`): a
## UnitLeadPort at the shell's `lead_socket_anchor` (its +Z the way the plug goes
## in, so the port, whose +Z is out of the mouth, is that turned half round about
## Y), else in the middle of the box's back face. Named as a console's lead socket
## is, so a save finds it by that name.
func _build_lead_socket() -> void:
	var connector := ExpansionCatalog.lead_socket_of(expansion_id)
	if connector.is_empty():
		return
	var port := UnitLeadPort.make(connector)
	var anchor_name := str(ExpansionCatalog.field_of(_shell_id(), "lead_socket_anchor"))
	var anchor := _shell_node(anchor_name)
	if anchor != null:
		var at := global_transform.affine_inverse() * anchor.global_transform if anchor.is_inside_tree() \
			else _relative_to_self(anchor)
		port.transform = Transform3D(at.basis.orthonormalized() * Basis(Vector3.UP, PI), at.origin)
		# The shell draws the real socket; the stand-in's dark mouth would show in it.
		var mouth := port.get_node_or_null("Mouth") as Node3D
		if mouth != null:
			mouth.visible = false
	else:
		var s := size()
		port.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.0, -s.z * 0.5))
	add_child(port)
	print("[Expansion] %s: a %s socket for another unit's cord at %s (%s)" % [expansion_id,
		connector, port.position, anchor_name if anchor != null else "no %s: the back face" % anchor_name])


## `node`'s transform in this unit's frame, walking its parents (for a node not yet
## in the tree, whose global_transform cannot be read).
func _relative_to_self(node: Node3D) -> Transform3D:
	var t := node.transform
	var p := node.get_parent() as Node3D
	while p != null and p != self:
		t = p.transform * t
		p = p.get_parent() as Node3D
	return t


## The cord, or null on a unit that is not on one.
func get_lead() -> UnitLead:
	return _lead if is_instance_valid(_lead) else null


## The kind of a unit's one flat medium (a cassette), or "" for a disc or a unit
## that takes several kinds: what decides whether its well is a disc's or a box's.
func _flat_media_kind() -> String:
	var kinds := ExpansionCatalog.media_kinds_of(expansion_id)
	if kinds.size() == 1 and str(kinds[0]) == MediaForm.KIND_TAPE:
		return MediaForm.KIND_TAPE
	return ""


## The size of what goes into this unit's bay: the kind its row takes, where it
## names one (a 1541's 5.25-inch disk), else its media system's cartridge.
func _bay_media_size(media: String) -> Vector3:
	var kinds := ExpansionCatalog.media_kinds_of(expansion_id)
	if kinds.size() == 1:
		var k := MediaForm.size_of_kind(media, str(kinds[0]))
		if k != Vector3.ZERO:
			return k
	return MediaDimensions.cart_size(media)


## The stand-in's cassette door: a box well in the roof the cassette lies in side A
## up, its head edge toward the front (+Z), and a lid over it hinged at the back,
## raised by the cassette's thickness so it shuts over one.
func _build_flat_well(s: Vector3, media: String) -> void:
	var m := _bay_media_size(media)
	var well := MeshInstance3D.new()
	well.name = "WellMouth"
	var box := BoxMesh.new()
	box.size = Vector3(m.x + 0.006, ExpansionShell.WELL_THICKNESS, m.y + 0.006)
	well.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = ExpansionShell.MOUTH_COLOUR
	well.set_surface_override_material(0, mat)
	_body.add_child(well)
	well.position = Vector3(0.0, s.y * 0.5 + 0.0002 - ExpansionShell.WELL_THICKNESS * 0.5, 0.0)
	_tray.media_local_basis = Basis(Vector3.RIGHT, -PI * 0.5)
	_tray.seat_offset = Vector3(0.0, m.z * 0.5 + 0.0004, 0.0)
	_tray.lid_pivot = ExpansionShell.build_lid(self, s)
	_tray.lid_pivot.position.y += m.z + 0.001
	var open := ExpansionCatalog.lid_open_deg_of(_shell_id())
	_tray.lid_open_deg = -absf(open) if not is_nan(open) else -35.0


## The stand-in's door lever across the slot: a bar on the front face over the
## mouth, turned shut (across it) by a disk going in.
func _build_stand_in_lever(s: Vector3) -> void:
	var lever_name := str(ExpansionCatalog.field_of(_shell_id(), "lever_node"))
	if lever_name.is_empty():
		return
	var pivot := Node3D.new()
	pivot.name = lever_name
	add_child(pivot)
	pivot.position = Vector3(0.0, -s.y * 0.2, s.z * 0.5 + 0.004)
	var bar := MeshInstance3D.new()
	bar.name = "Lever"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.012, 0.05, 0.008)
	bar.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.12, 0.13)
	bar.set_surface_override_material(0, mat)
	pivot.add_child(bar)
	_lever = pivot
	_lever_rest = pivot.basis
	_lever_rest_at = pivot.position


## The stand-in's ACTIVITY lamp, beside the slot.
func _build_stand_in_led(s: Vector3) -> void:
	var led := MeshInstance3D.new()
	led.name = str(ExpansionCatalog.field_of(_shell_id(), "led_node"))
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.008, 0.004, 0.002)
	led.mesh = mesh
	_led_mat = StandardMaterial3D.new()
	_led_mat.albedo_color = Color(0.25, 0.05, 0.04)
	_led_mat.emission = Color(1.0, 0.12, 0.05)
	_led_mat.emission_energy_multiplier = 2.5
	_led_mat.emission_enabled = false
	led.set_surface_override_material(0, _led_mat)
	_body.add_child(led)
	led.position = Vector3(s.x * 0.3, -s.y * 0.2, s.z * 0.5 + 0.001)
	host_changed.connect(_watch_access_led)


## The door lever shut behind a disk going in, and open again when it comes out
## (the row's `lever_closed_deg` about `lever_axis`, and `lever_closed_move`: a door
## that slides down shut).
func _turn_lever(closed: bool) -> void:
	if _lever == null or not is_instance_valid(_lever):
		return
	_lever_shut = closed
	var deg := float(ExpansionCatalog.field_of(_shell_id(), "lever_closed_deg"))
	var axis: Vector3 = ExpansionCatalog.field_of(_shell_id(), "lever_axis")
	var move: Vector3 = ExpansionCatalog.field_of(_shell_id(), "lever_closed_move")
	var target := _lever_rest * Basis(axis.normalized(), deg_to_rad(deg)) if closed else _lever_rest
	var at := _lever_rest_at + move if closed else _lever_rest_at
	if _lever_tween != null and _lever_tween.is_valid():
		_lever_tween.kill()
	var in_tree := is_inside_tree()
	if not in_tree:
		_lever.basis = target
		_lever.position = at
	else:
		_lever_tween = create_tween().set_parallel(true)
		_lever_tween.tween_property(_lever, "quaternion", target.get_rotation_quaternion(), 0.15)
		_lever_tween.tween_property(_lever, "position", at, 0.15)
	for p: Array in _lever_parts:
		var node := p[0] as Node3D
		if not is_instance_valid(node):
			continue
		var e: Dictionary = p[3]
		var b: Basis = p[1]
		var a: Vector3 = p[2]
		var pb := b * Basis((e.get("axis", Vector3.RIGHT) as Vector3).normalized(), deg_to_rad(float(e.get("closed_deg", 0.0)))) \
				if closed else b
		var pa := a + (e.get("closed_move", Vector3.ZERO) as Vector3) if closed else a
		if not in_tree:
			node.basis = pb
			node.position = pa
		else:
			_lever_tween.tween_property(node, "quaternion", pb.get_rotation_quaternion(), 0.15)
			_lever_tween.tween_property(node, "position", pa, 0.15)


## Whether the door lever is turned shut (for tests and the save's reading of it).
func lever_closed() -> bool:
	return _lever != null and _lever_shut


# ── the media bay ─────────────────────────────────────────────────────────────


## Where the bay goes follows the mount: a unit with a console standing on it
## loads through the FRONT (a slit, like a 64DD or a front-loading Mega-CD), and
## one that stands on a console loads from the TOP, where nothing covers it.
func _build_media_bay() -> void:
	var media := ExpansionCatalog.media_of(expansion_id)
	if media.is_empty():
		return
	# Some units have no mouth. The Satellaview is a tuner and a modem that clips
	# under the console; the cartridge goes into the SUPER FAMICOM's slot, on top,
	# and this unit builds nothing for it. Without this the bay landed on the
	# unit's roof -- which is the face the console is standing on -- and the
	# cartridge vanished into the join between the two machines.
	if ExpansionCatalog.media_in_host(expansion_id):
		return
	var s := size()
	# A slit in the front is for media that SLIDES IN: a 64DD disk, an FDS disk.
	# Which way the unit stacks does not decide that -- a Satellaview sits under
	# a Super NES and takes a memory pack pushed into the top of it, and a
	# Mega-CD sits under a Mega Drive and opens a lid. Deciding by mount buried
	# the Satellaview's pack 92 mm inside the box, out of sight and out of reach,
	# because it rode the slot travel meant for something a third of its length.
	var loader := ExpansionCatalog.loader_of(expansion_id)
	# A swiped medium is never held, so this unit gets a groove and NO bay. The
	# snap zones below are built before the loader is branched on, and one of them
	# would capture the card part-way through the swipe.
	if loader == MediaDimensions.LOADER_SWIPE:
		_build_swipe_slit(size(), media)
		return
	var front_loading := loader == MediaDimensions.LOADER_SLOT

	var count := ExpansionCatalog.bays_of(expansion_id)
	_media.resize(count)

	for i in count:
		var bay := SNAP_ZONE_SCENE.instantiate() as XRToolsSnapZone
		# "MediaBay", then "MediaBay2" -- the numbering RetroSystem's memory-card
		# sockets already use, so the first bay's node name is unchanged and every
		# scene, test and save file that names it keeps resolving.
		bay.name = "MediaBay" if i == 0 else "MediaBay%d" % (i + 1)
		bay.snap_require = MEDIA_GROUP
		bay.snap_filter = _accepts_media
		# 70 mm of capture radius is right for a unit with one mouth and far too
		# much for a unit whose mouths are 65 mm apart: two spheres that size
		# overlap almost completely, and every reach lights up both previews.
		bay.grab_distance = 0.07 if count == 1 else 0.03
		add_child(bay)
		_bays.append(bay)

	if front_loading:
		_build_slot_bay(s, media)
	elif loader == MediaDimensions.LOADER_TRAY:
		_build_tray_bay(s, media, loader)
	else:
		_build_well_bay(s, media, loader)
	_build_pass_slot(s)


## Media that SLIDES IN through a slit in the front face: a 64DD disk, an FDS
## disk. MediaSlot runs the ride in and out.
func _build_slot_bay(s: Vector3, media: String) -> void:
	# At the mouth of the slit, a third of the way up the front face -- or where
	# the shell's socket marker says a seated disk sits.
	_bays[0].position = Vector3(0.0, -s.y * 0.2, s.z * 0.5)
	var anchor_name := str(ExpansionCatalog.field_of(_shell_id(), "media_anchor"))
	var anchor := _shell_node(anchor_name) if not anchor_name.is_empty() else null
	var socket := anchor if anchor != null else _shell_node("SocketMarker")
	var seated := Vector3.ZERO
	if socket != null:
		seated = to_local(socket.global_position)
		_bays[0].position = Vector3(seated.x, seated.y, s.z * 0.5)
	if _shell == null:
		ExpansionShell.build_slit(_body, s, media)
		_build_stand_in_lever(s)
	# The ride in and out, the grab hand-off and the collision exception, all
	# from the same component the slot-loading consoles use. Its `host` is
	# typed PhysicsBody3D rather than RetroSystem precisely so a second kind
	# of machine can own one.
	_slot = MediaSlot.new()
	_slot.host = self
	_slot.slot = _bays[0]
	# How far it rides in. The consoles' slot inset is a disc figure and a
	# 64DD disk is shorter, so taken flat it would vanish inside the drive;
	# measured from the media itself, roughly two thirds swallowed, the head
	# stays out in the room where a hand can reach it -- which is what a
	# loaded 64DD looks like.
	var media_size := _bay_media_size(media)
	# A flat disk goes in the way you hold it: LABEL UP, shutter first.
	# The media is modelled with its label on +Z and its shutter at +Y,
	# so a quarter turn back about X lays the label upward and points the
	# shutter into the machine. Set on the SLOT rather than the bay: the
	# slot rides its media along its own -Z, and turning the bay would
	# have turned that axis too, sending the disk down through the floor
	# of the drive instead of into it.
	_slot.media_local_basis = Basis.from_euler(Vector3(-PI * 0.5, 0.0, 0.0))
	# A cartridge comes out in the hand, as from any console's slot; a disk only
	# by EJECT.
	_slot.grab_while_seated = ExpansionCatalog.slot_pull_out_of(expansion_id)
	# A cartridge goes in another way round (the Game Boy Player's, label down and
	# contacts first): the row says how.
	var turn: Variant = ExpansionCatalog.slot_basis_of(expansion_id)
	if turn is Basis:
		_slot.media_local_basis = turn as Basis
	# insert_depth places the disk's CENTRE, not its trailing edge, so
	# the disc figure would bury a 64DD disk completely: at 0.66 of its
	# length the whole thing sits inside the drive. A fifth of the
	# length leaves about a third of the disk out in the room, which is
	# what a loaded 64DD looks like and what a hand needs to pull it
	# back out.
	_slot.insert_depth = media_size.y * 0.2
	# A drive on its own cord (the 1541) swallows the whole disk, its door lever
	# turning shut across the mouth behind it, as the real one does.
	if ExpansionCatalog.mount_of(expansion_id) == ExpansionCatalog.MOUNT_LEAD:
		_slot.insert_depth = media_size.y * 0.5 - _SHELL_DISK_PROUD
	# A real drive swallows the disk to a lip; the eject button is what brings
	# it back within reach.
	if socket != null:
		_slot.insert_depth = media_size.y * 0.5 - _SHELL_DISK_PROUD
		# Or to the marker itself, for media whose end stays out of the mouth: the
		# marker is where its middle comes to rest.
		if ExpansionCatalog.slot_marker_depth_of(expansion_id) or anchor != null:
			_slot.insert_depth = s.z * 0.5 - seated.z
	# A shell's media anchor is the seated medium's own frame (the 1541's DiskAnchor:
	# label up, slid in along -Z): the slot holds it that way round.
	if anchor != null:
		_slot.media_local_basis = (global_transform.affine_inverse() * anchor.global_transform).basis.orthonormalized() \
			if anchor.is_inside_tree() else (_shell.transform * anchor.transform).basis.orthonormalized()
		print("[Expansion] %s: its slot seats a medium at the shell's %s" % [expansion_id, anchor_name])
	add_child(_slot)
	_slot.inserted.connect(_on_media_in)
	_slot.removed.connect(_on_media_out)
	# A slot bay swallows its media and MediaSlot makes it neither grabbable nor
	# pointable while it is in there, so without this button a 64DD disk went in
	# and could not come back out.
	_build_eject_button(s, media)


## Media that is SWIPED rather than loaded: a groove across the roof, and no bay.
##
## The card stays in the hand for the whole pass, so there is nothing to seat and
## nothing to eject. CardSwipeSlit constrains the pose and reports a completed
## pass; this unit only forwards it.
func _build_swipe_slit(s: Vector3, media: String) -> void:
	var card := MediaDimensions.cart_size(media)
	# A shell with a card channel of its own says where it is, and which way a
	# card lies in it; anything else gets a groove cut in its roof.
	var frame: Variant = ExpansionCatalog.swipe_slit_of(_shell_id())
	var place := Transform3D.IDENTITY
	if frame is Transform3D:
		place = frame
	else:
		place.origin = ExpansionShell.build_through_slot(_body, s, card)

	_slit = CardSwipeSlit.new()
	_slit.name = "SwipeSlit"
	_slit.card_group = MEDIA_GROUP
	_slit.card_filter = _accepts_media
	# The same mask a snap zone carries, and for the same reason: media rests on
	# layer 3 and XRToolsPickable moves it to DEFAULT_LAYER while a hand has it,
	# so a groove watching only one of the two never sees a card being carried
	# through it -- which is the only way a card ever arrives.
	_slit.collision_mask = 0b0000_0000_0000_0001_0000_0000_0000_0100
	# The groove runs the width of the case, and a pass has to clear both ends.
	_slit.travel = s.x
	add_child(_slit)
	_slit.transform = place

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	# The volume that WATCHES for a card, and it is deliberately generous.
	#
	# It was cut to the card's own thickness, 6.8 mm deep, so a card had to be
	# lined up to within 3.4 mm of the groove plane before the groove would so
	# much as notice it -- while being 22 mm forgiving in height. That is an
	# invisible tolerance a hand cannot find, and it reads as the slot ignoring
	# the card.
	#
	# It could not be any bigger while ENTRY was also the decision, since a pose
	# sampled anywhere in here decided the whole pass. It is not any more:
	# CardSwipeSlit.is_presenting arms on the card's own pose, so this box only
	# has to answer "there is a card near the slot", and the sloppier it is the
	# sooner a hand gets picked up. Wider than the case as well, because a pass
	# has to clear both ends and can start beyond one.
	box.size = Vector3(s.x + 0.03, card.y, 0.05)
	shape.shape = box
	_slit.add_child(shape)

	_slit.swiped.connect(_on_card_swiped)
	_slit.aborted.connect(_on_card_swipe_aborted)


func _on_card_swiped(card: Node3D, edge: String, strip: int) -> void:
	card_swiped.emit(card, edge, strip)


func _on_card_swipe_aborted(card: Node3D) -> void:
	card_swipe_aborted.emit(card)


## A CD unit -- a lid in the roof, or a drawer out of the front.
##
## Every one of these loads from the top on the real hardware, and the disc
## consoles already have the pair that models it: a MediaTray for the lid and
## the seating, and a button that opens it. Reusing them means a Mega-CD
## behaves like every other disc machine in the room rather than like a slot
## that swallows a disc whole.
func _build_tray_bay(s: Vector3, media: String, loader: int) -> void:
	_tray = MediaTray.new()
	_tray.host = self
	_tray.slot = _bays[0]
	var shell_lid := _shell_node("LidPivot")
	var anchor_name := str(ExpansionCatalog.field_of(_shell_id(), "media_anchor"))
	var shell_seat := _shell_node(anchor_name) if not anchor_name.is_empty() else null
	if shell_seat == null:
		shell_seat = _shell_node("DiscSeat")
	var flat_kind := _flat_media_kind()
	if ExpansionCatalog.lid_of(expansion_id) and shell_lid != null and shell_seat != null:
		# A shell with its own lid and well (the Sega CD Model 2's, on the drive to
		# the right of where the console stands): the disc lies where it says, and its
		# lid is what swings.
		_bays[0].position = to_local(shell_seat.global_position) if shell_seat.is_inside_tree() 			else _shell.transform * shell_seat.position
		# A medium that is not a disc lies in it as the anchor says (the Datasette's
		# CassetteAnchor: side A up, head edge toward the keys).
		if not flat_kind.is_empty():
			_tray.media_local_basis = _xf_in_self(shell_seat).basis.orthonormalized()
		# Its lid is spring-loaded, as a PlayStation's is: OPEN releases the latch and
		# the spring takes it up, OPEN again does nothing, and a hand shuts it. The
		# tray keeps the gates (disc in, disc out) and the hinge moves the lid, so the
		# tray is given no pivot to tween.
		# A LidPivot with no mesh is no lid: a mod's Sega CD Model 1 (xenu.segacd) reads
		# how far it is swung as how far its motorized drawer is out, and that drawer's
		# button toggles, so it keeps the tray's own swing.
		var open := ExpansionCatalog.lid_open_deg_of(_shell_id())
		if shell_lid.find_children("*", "MeshInstance3D", true, false).is_empty():
			_tray.lid_pivot = shell_lid
			if not is_nan(open):
				_tray.lid_open_deg = open
			add_child(_tray)
		else:
			var open_deg := absf(_tray.lid_open_deg if is_nan(open) else open)
			_tray.lid_pivot = null
			add_child(_tray)
			_setup_spring_lid(shell_lid, open_deg)
	elif ExpansionCatalog.lid_of(expansion_id):
		# A LID. The disc lies in a well in the roof and the lid swings up off
		# it, the way a PlayStation or a GameCube opens.
		_bays[0].position = Vector3(0.0, s.y * 0.5, 0.0)
		if flat_kind.is_empty():
			ExpansionShell.build_well(_body, s, media, loader)
			_tray.lid_pivot = ExpansionShell.build_lid(self, s)
		else:
			_build_flat_well(s, media)
		add_child(_tray)
	else:
		# A DRAWER, and the same one a PlayStation 2 runs: a mouth in the front
		# face and a shelf that carries the disc out through it. Pressing OPEN
		# used to change nothing anybody could see -- MediaTray only animates a
		# lid pivot, and a tray unit with no lid had none, so the button
		# toggled a state with no mechanism attached to it.
		#
		# ProceduralDiscBay is the console's own mechanism, handed this unit's
		# box instead of the placeholder console's so the mouth lands on THIS
		# machine's front face. disc_lid_pivot is what makes the snap zone ride
		# the shelf, so a disc laid on the tray travels in with it -- and it has
		# to be set before the tray enters the tree, because MediaTray measures
		# the zone against the pivot in its _ready.
		# Below the middle of the face, not above it. The unit wears its
		# nameplate high on the front (_build_body puts it at s.y * 0.5 -
		# 14 mm on a MOUNT_BELOW unit), and a deck placed like a console's
		# ran the mouth -- and the disc riding out of it -- straight across
		# the lettering.
		_disc_bay = ProceduralDiscBay.build_tray(self, _bays[0], media, true,
			Callable(), s, ExpansionShell.deck_y(s))
		_tray.disc_lid_pivot = _disc_bay.slide_pivot
		# Where the disc actually LIES on that shelf, and it is not the
		# shelf pivot's own origin. build_tray puts the snap zone 2.5 mm up
		# from the pivot, which is what clears the 3 mm well cylinder drawn
		# around it; seated at the pivot instead, the disc sat INSIDE that
		# well with the well's opaque top face over it, so it snapped to the
		# right place and then vanished into the tray.
		#
		# Read off the two nodes rather than written as a number, and it is
		# the same line RetroSystem uses for its own tray -- the offset is a
		# property of how ProceduralDiscBay lays the shelf out, so asking it
		# cannot drift the way a copied constant would.
		var pivot_inv := _disc_bay.slide_pivot.global_transform.affine_inverse()
		var rel := pivot_inv * _bays[0].global_transform
		_tray.media_local_basis = rel.basis
		_tray.seat_offset = rel.origin
		add_child(_tray)
		_tray.opened.connect(func() -> void: _disc_bay.slide(true))
		_tray.closed.connect(func() -> void: _disc_bay.slide(false))
	_tray.loaded.connect(_on_media_in)
	_tray.unloaded.connect(_on_media_out)
	# A tape laid in an open Datasette reaches the running core when the lid shuts.
	if bool(ExpansionCatalog.field_of(expansion_id, "swap_live")):
		_tray.opened.connect(_notify_host_media)
		_tray.closed.connect(_notify_host_media)
	_build_eject_button(s, media)


## OPEN (or EJECT) pressed. A spring-loaded lid only ever OPENS from it: the real
## button is a latch release, so pressing it on an open lid does nothing, and the
## lid is shut by hand. Every other tray and slot toggles, as before.
func _on_open_pressed() -> void:
	if _tray != null:
		if _lid_hinge != null:
			if not _tray.is_open():
				_lid_hinge.open()
				_tray.set_open(true)
		else:
			_tray.toggle_open()
	elif _slot != null:
		_slot.toggle_eject()


## The shell's lid on a VRSpringLatchedHinge, the way playstation_model.gd and
## dreamcast_model.gd rig theirs: a hidden frame at the hinge, yawed half a turn,
## is what the hinge turns, and its angle is mirrored onto the lid (front edge up,
## about the lid's back edge). The grab box covers the lid's free front half only.
## Built in this unit's own frame, so it does not matter which way the unit faces.
func _setup_spring_lid(lid: Node3D, open_deg: float) -> void:
	_spring_lid = lid
	_spring_lid_open_deg = open_deg
	var lid_xf := _xf_in_self(lid)
	_lid_driver = Node3D.new()
	_lid_driver.name = "LidDriver"
	add_child(_lid_driver)
	_lid_driver.transform = Transform3D(Basis(Vector3.UP, PI), lid_xf.origin)

	var hinge := VRSpringLatchedHinge.new()
	hinge.name = "LidHinge"
	hinge.target = _lid_driver
	hinge.min_deg = 0.0
	hinge.max_deg = open_deg
	hinge.start_closed = true
	# Squeeze to swing it shut, as on the PlayStation.
	hinge.grip_engages = true
	hinge.collision_layer = 1 | (1 << 20)
	# The lid's meshes, in the lid's own frame (it is shut while this runs).
	var ab := AABB()
	var first := true
	for n in lid.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi == null or not mi.visible:
			continue
		var rel := lid_xf.affine_inverse() * _xf_in_self(mi)
		var box_ab: AABB = rel * mi.get_aabb()
		ab = box_ab if first else ab.merge(box_ab)
		first = false
	if first:
		ab = AABB(Vector3(-0.07, -0.004, -0.15), Vector3(0.14, 0.004, 0.15))
	hinge.engage_radius = clampf(maxf(ab.size.x, ab.size.z) * 0.35, 0.03, 0.09)
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(ab.size.x * 0.8, maxf(ab.size.y, 0.012) + 0.012, ab.size.z * 0.5)
	col.shape = box
	hinge.add_child(col)
	lid.add_child(hinge)
	# Its front half (+Z is the unit's front), riding the lid as it swings.
	hinge.position = Vector3(ab.get_center().x, ab.position.y + ab.size.y, ab.position.z + ab.size.z * 0.75)
	hinge.place_hint(Vector3(0.0, 0.02, 0.0))
	hinge.rotation_changed.connect(_on_lid_swung)
	_lid_hinge = hinge
	_tray.opened.connect(_on_spring_tray_opened)
	_tray.closed.connect(_on_spring_tray_closed)


## The spring eases the hinge's frame open without reporting each step (it is
## VRSpringLatchedHinge._step_spring_open's quiet _apply), so the lid copies that
## frame every frame. Only a unit with a spring-loaded lid keeps processing.
func _process(_delta: float) -> void:
	if _spring_lid == null or _lid_driver == null:
		set_process(false)
		return
	_spring_lid.rotation.x = -_lid_driver.rotation.x


## A node's transform in this unit's frame, whether or not the unit is in the tree.
func _xf_in_self(n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != self:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


## The hinge moved (the spring, a hand, or a restore): the lid follows it, and the
## tray's gates follow the latch. A hand pushing it home closes the tray.
func _on_lid_swung(deg: float) -> void:
	if _spring_lid != null:
		_spring_lid.rotation.x = deg_to_rad(-deg)
	if _tray == null or _lid_hinge == null:
		return
	if _lid_hinge.is_latched_closed():
		_tray.set_open(false)
	elif not _tray.is_open():
		_tray.set_open(true)


## The tray was opened by something other than the button (a restore, netplay, a
## test): the lid is put open at once rather than sprung, as a restored pose is.
func _on_spring_tray_opened() -> void:
	if _lid_hinge != null and _lid_hinge.is_node_ready() and _lid_hinge.is_latched_closed():
		_lid_hinge.set_state_remote(_spring_lid_open_deg, false)


## The tray was closed (a restore, netplay, a test, or the hand latching it):
## latch the lid shut, if it is not already.
func _on_spring_tray_closed() -> void:
	if _lid_hinge != null and _lid_hinge.is_node_ready() and not _lid_hinge.is_latched_closed():
		_lid_hinge.latch_closed()


## A well in the roof. The cart stands proud of it, which is what a 32X
## cartridge does and what makes it obvious the unit is loaded.
## Several wells are spread along X, evenly about the centre, so a two-bay unit
## reads as a pair of mouths side by side rather than one mouth off to a side.
## The offsets are computed rather than written down: the catalog owns both the
## box and the cartridge, and a hand-placed constant would go stale the moment
## either is tuned.
##
## The mesh takes the SAME offset as the zone. They are placed independently, and
## moving only the zone gives a unit that catches a cartridge where no hole is
## drawn -- see ExpansionShell.build_well.
func _build_well_bay(s: Vector3, media: String, loader: int) -> void:
	var n := _bays.size()
	var pitch := MediaDimensions.cart_size(media).x + 0.010
	# A shell that models its own slot (the 32X) marks where a cartridge in it comes
	# to rest -- the floor of its slot funnel, which is neither the box's roof nor
	# its middle -- and draws its own mouth, so no dark plate goes on top of it.
	var floor_marker := _shell_node("CartFloor")
	for i in n:
		var x: float = (float(i) - float(n - 1) * 0.5) * pitch
		if floor_marker != null and n == 1:
			_floor_seat = to_local(floor_marker.global_position)
			_seat_on_floor(media)
		else:
			_bays[i].position = Vector3(x, s.y * 0.5, 0.0)
			ExpansionShell.build_well(_body, s, media, loader, x)
		# Bound, so each zone reports the slot it IS. Without the bind both bays
		# write the same entry and the second cartridge is invisible.
		_bays[i].has_picked_up.connect(_on_media_in.bind(i))
		_bays[i].has_dropped.connect(_on_media_out.bind(i))


## How far a cartridge's foot goes down the stand-in's pass-through slot.
const _PASS_DEPTH := 0.030


## The console's cartridge slot carried through this unit (the row's `pass_slot`), as its last bay.
func _build_pass_slot(s: Vector3) -> void:
	if not bool(ExpansionCatalog.field_of(expansion_id, "pass_slot")):
		return
	var cart := MediaDimensions.cart_size(ExpansionCatalog.host_of(expansion_id))
	var foot := Vector3.ZERO
	var marker := _shell_node("PassCartFloor")
	if marker != null:
		foot = _xf_in_self(marker).origin
	elif _shell != null:
		return
	else:
		# A block behind the box, clear of its lid.
		var block := BoxMesh.new()
		block.size = Vector3(cart.x + 0.014, s.y, cart.z + 0.012)
		var tower := MeshInstance3D.new()
		tower.name = "PassSlotBlock"
		tower.mesh = block
		tower.position = Vector3(0.0, 0.0, -(s.z + block.size.z) * 0.5)
		if _body != null:
			tower.material_override = _body.get_active_material(0)
		add_child(tower)
		var mouth := MeshInstance3D.new()
		mouth.name = "PassSlotMouth"
		var plate := BoxMesh.new()
		plate.size = Vector3(cart.x + 0.003, 0.0012, cart.z + 0.003)
		var dark := StandardMaterial3D.new()
		dark.albedo_color = ExpansionShell.MOUTH_COLOUR
		plate.material = dark
		mouth.mesh = plate
		mouth.position = tower.position + Vector3(0.0, s.y * 0.5, 0.0)
		add_child(mouth)
		var solid := CollisionShape3D.new()
		solid.name = "PassSlotShape"
		var box := BoxShape3D.new()
		box.size = block.size
		solid.shape = box
		solid.position = tower.position
		add_child(solid)
		foot = mouth.position - Vector3(0.0, _PASS_DEPTH, 0.0)
	var bay := SNAP_ZONE_SCENE.instantiate() as XRToolsSnapZone
	bay.name = "PassSlot"
	bay.add_to_group(ExpansionPort.GROUP_CART_SLOT)
	bay.snap_require = ExpansionPort.GROUP_EXPANSION
	bay.snap_filter = func(obj: Node3D) -> bool:
		return obj is RetroExpansion and ExpansionCatalog.passes_through((obj as RetroExpansion).expansion_id, expansion_id)
	bay.grab_distance = 0.05
	add_child(bay)
	bay.position = foot + Vector3(0.0, cart.y * 0.5, 0.0)
	var slot := _bays.size()
	_bays.append(bay)
	_media.resize(slot + 1)
	bay.has_picked_up.connect(_on_media_in.bind(slot))
	bay.has_dropped.connect(_on_media_out.bind(slot))


## The floor of a shell-modelled slot, in this unit's frame; null without one.
var _floor_seat: Variant = null


## Stand the one bay of a shell-modelled slot on its floor at the height of a
## `media` cartridge: the bay holds a cartridge by its middle, and a Genesis
## cartridge in a 32X is 6 mm shorter than the 32X's own.
func _seat_on_floor(media: String) -> void:
	if _floor_seat == null or _bays.size() != 1:
		return
	# The kind the row takes, on a system of several: a Spectrum's cartridge, not its cassette.
	var h: float = (_bay_media_size(media) if MediaForm.has_rows(media) else MediaDimensions.cart_size(media)).y
	_bays[0].position = (_floor_seat as Vector3) + Vector3(0.0, h * 0.5, 0.0)


## Bay gate: is this the media this unit takes? Media with no systemid of its own
## is let through — a blank cartridge is whatever machine it is put into, which
## is how RetroSystem treats one too.
func _accepts_media(obj: Node3D) -> bool:
	# A unit that goes into this one's slot as a cartridge would (S&K in a 32X).
	if obj is RetroExpansion:
		return ExpansionCatalog.nests_in((obj as RetroExpansion).expansion_id, expansion_id)
	if obj == null or not ("systemid" in obj):
		return false
	var mid := str(obj.get("systemid"))
	var media := ExpansionCatalog.media_of(expansion_id)
	# A bay for one of its system's media (the Datasette's tapes, the 1541's disks).
	if not _takes_kind(obj):
		return false
	if mid.is_empty() or mid == media:
		return true
	# Another system's media the bay takes as its own (a C128 drive, the 64's disks).
	if (ExpansionCatalog.field_of(expansion_id, "also_media") as Array).has(mid):
		return true
	# A cartridge the unit passes through to the console (a Genesis game in a 32X).
	if ExpansionCatalog.passes_of(expansion_id).has(mid):
		return true
	# A Game Boy bay (the Super Game Boys') takes the Color library's cartridges
	# as well, as the hardware does: the black dual-mode ones play, and a
	# Color-only game puts up its own "Game Boy Color only" screen.
	return media == GbCartShell.SYSTEMID and GbCartShell.is_shell(mid)


## Whether this unit's bay takes the piece's medium (the row's `media_kinds`, empty:
## every kind). Said once per piece when it refuses, as a hand hovers there a while.
func _takes_kind(obj: Node3D) -> bool:
	var kinds := ExpansionCatalog.media_kinds_of(expansion_id)
	if kinds.is_empty() or not obj.has_method("kind"):
		return true
	var kind := str(obj.call("kind"))
	if kinds.has(kind):
		return true
	if not _kind_refusals.has(obj.get_instance_id()):
		_kind_refusals[obj.get_instance_id()] = true
		print("[Expansion] %s takes %s, not a %s (%s)" % [expansion_id, kinds, kind,
			str(obj.get("rom_path")).get_file()])
	return false


var _kind_refusals: Dictionary = {}


func _on_media_in(media: Node3D, slot := 0) -> void:
	if slot >= _media.size():
		return
	_turn_lever(true)
	_media[slot] = media
	print("[RetroExpansion] %s: game in bay %d: %s" % [expansion_id, slot + 1, media.get("rom_path")])
	# Back-fill, exactly as a console does: a disk put into a 64DD is a 64DD disk.
	if "systemid" in media and str(media.get("systemid")).is_empty():
		media.set("systemid", ExpansionCatalog.media_of(expansion_id))
	if "systemid" in media:
		# Before the box is lent below: this moves the bay, and the box is lent at it.
		_seat_on_floor(str(media.get("systemid")))
	if _slot == null:
		add_collision_exception_with(media)
		# A cartridge standing out of the roof (a Game Boy's in a Super Game Boy)
		# rides frozen: this unit carries its box, and passes it on to the console.
		if media is CollisionObject3D:
			SeatedCollision.lend(self, media as CollisionObject3D, _bays[slot])
	_swing_flaps(true)
	_bind_nested(media)
	_notify_host_media()


func _on_media_out(slot := 0) -> void:
	if slot >= _media.size():
		return
	var was: Node3D = _media[slot]
	if is_instance_valid(was):
		print("[RetroExpansion] %s: game out of bay %d: %s" % [expansion_id, slot + 1, was.get("rom_path")])
	if is_instance_valid(was) and _slot == null:
		remove_collision_exception_with(was)
		SeatedCollision.withdraw(self, was as CollisionObject3D)
	_media[slot] = null
	_turn_lever(false)
	_unbind_nested(was)
	_seat_on_floor(ExpansionCatalog.media_of(expansion_id))
	_swing_flaps(false)
	_notify_host_media()


# ── a unit in this unit's slot ────────────────────────────────────────────────

## The unit whose slot this one is seated in (a 32X, holding Sonic & Knuckles),
## or null. Set by that unit. Such a unit is bolted to the outer unit's console
## but is NOT the console's to save or reseat: the outer unit's own bay record
## puts it back (ScenePersistence leaves it out of the console's "expansions").
var _outer: RetroExpansion = null


func nested_in() -> RetroExpansion:
	return _outer if is_instance_valid(_outer) else null


## A unit just seated in our slot joins our console's stack, as it would sitting
## in the console's own slot. With no console under us yet it waits: our own
## _bind_host binds it when we are seated.
func _bind_nested(media: Node3D) -> void:
	var unit := media as RetroExpansion
	if unit == null:
		return
	unit._outer = self
	var h := get_host()
	if h != null:
		print("[RetroExpansion] %s: in %s's slot, bolted to %s" % [unit.expansion_id, expansion_id, h.name])
		unit.bind_to_host(h)
	else:
		print("[RetroExpansion] %s: in %s's slot, no console under it yet" % [unit.expansion_id, expansion_id])


func _unbind_nested(media: Node3D) -> void:
	var unit := media as RetroExpansion
	if unit == null or not is_instance_valid(unit):
		return
	if unit._outer == self:
		unit._outer = null
	if unit.get_host() != null and unit.get_host() == get_host():
		print("[RetroExpansion] %s: out of %s's slot" % [unit.expansion_id, expansion_id])
		unit.unbind_from_host()


## The units in our slots, for our own join and parting to carry them with us.
func _nested_units() -> Array[RetroExpansion]:
	var out: Array[RetroExpansion] = []
	for m: Variant in _media:
		if is_instance_valid(m) and m is RetroExpansion:
			out.append(m as RetroExpansion)
	return out


## How far a shell's slot flaps swing, and how fast -- the Mega Drive's own figures
## (genesis_model.gd), since the 32X's slot is the same pair of sprung flaps.
const _FLAP_OPEN_DEG := 80.0
const _FLAP_SWING_SEC := 0.12
var _flap_tween: Tween = null


## Open or close the dust flaps of a shell that has them (Flap_Front / Flap_Back,
## each origined on its hinge). They meet in the middle of the slot and fold down
## into it about their outer edges, so the front one turns about -X and the rear
## one about +X, as the console's do. A no-op on every unit without them.
func _swing_flaps(open: bool) -> void:
	var front := _shell_node("Flap_Front")
	var back := _shell_node("Flap_Back")
	if front == null or back == null:
		return
	if _flap_tween != null and _flap_tween.is_valid():
		_flap_tween.kill()
	var angle := deg_to_rad(_FLAP_OPEN_DEG) if open else 0.0
	_flap_tween = create_tween().set_parallel(true)
	_flap_tween.tween_property(front, "rotation:x", -angle, _FLAP_SWING_SEC)
	_flap_tween.tween_property(back, "rotation:x", angle, _FLAP_SWING_SEC)


## Tell the console its stack changed, if a console is bolted on.
func _notify_host_media() -> void:
	var h := get_host()
	if h != null:
		h.on_expansion_media_changed(self)


## How many cartridges this unit holds at once.
func get_bay_count() -> int:
	return _media.size()


## True when anything can be in or on this unit: a bay for media, a clip-on
## accessory's mount, or a socket a lead goes into. A console model that has the
## unit built in frees a saved one only when this is false (SystemExpansions.
## set_aside_restored): freeing a unit that can hold something could take the
## player's game, accessory or lead with it, whichever order a restore reaches them in.
func can_hold_things() -> bool:
	if get_bay_count() > 0 or _accessory_mount != null or _ethernet_port != null:
		return true
	if av_through_in() != null or av_through_out() != null \
			or not ExpansionDockAv.sockets(self).is_empty():
		return true
	for port_name: String in [ExpansionAudio.LEFT_NAME, ExpansionAudio.RIGHT_NAME, ExpansionAudio.MIXING_NAME]:
		if get_node_or_null(port_name) != null:
			return true
	return false


## What is in one of this unit's bays, or null.
##
## Range-checked rather than indexed, because slot 1 is asked of every unit by
## code that does not know how many bays this one has -- and a single-bay unit
## answering "nothing in my second bay" is the correct answer, where a crash or a
## silent alias to bay 0 are both wrong. The alias is the more dangerous of the
## two: it reads as a cartridge that is not there.
func get_media(slot := 0) -> Node3D:
	if slot < 0 or slot >= _media.size():
		return null
	var m: Node3D = _media[slot]
	return m if is_instance_valid(m) else null


## The path of the disk/disc/cart in one of this unit's bays. Empty when the bay
## is empty or the media carries no ROM — which is the state a stack powers on in
## when the player has only put a game in the console.
func get_media_path(slot := 0) -> String:
	var m := get_media(slot)
	if m == null or not m.has_method("get_rom_path"):
		return ""
	return str(m.call("get_rom_path"))


## Is this unit's tray standing open? A disc lying in an open tray is not loaded.
func is_tray_open() -> bool:
	return _tray != null and _tray.is_open()


## The path of the media the drive would actually read: "" while its tray is
## open, whatever is lying in it. What a boot asks; saves and menus still want
## get_media_path.
func get_loaded_media_path(slot := 0) -> String:
	return "" if is_tray_open() else get_media_path(slot)


## What the machine finds in this unit's drive: the loaded medium, or nothing while a
## unit with a supply of its own has no power (a 1541 switched off is not there).
func drive_media_path(slot := 0) -> String:
	var input := PowerInput.of(self)
	if input != null and not input.is_live():
		return ""
	return get_loaded_media_path(slot)


## Seat media after a save restore, bypassing the insert ride and its noise.
func restore_media_in_slot(media: Node3D, slot := 0) -> void:
	if _slot != null:
		_slot.restore(media)
	elif slot >= 0 and slot < _bays.size():
		_bays[slot].pick_up_object(media)


## The socket, for the console to release when it is pulled off from the far side.
func get_socket() -> XRToolsSnapZone:
	return _socket


# ── a clip-on accessory ───────────────────────────────────────────────────────

## The zone a clip-on accessory seats in -- the 32X's Model 2 spacer -- or null on
## a unit whose row names no `accessory_group`.
var _accessory_mount: XRToolsSnapZone = null
## What is clipped on, kept so its exemptions can be undone after it is gone.
var _accessory: PhysicsBody3D = null


## A small snap zone at the shell's own origin -- its resting plane, under the
## middle of the footprint -- taking the row's accessory group. The accessory's
## model shares the shell's frame and seats by an identity grab point, so it lands
## exactly where it was modelled. 30 mm of capture, as the paks' ports have: a
## zone that small is touched only when the accessory is offered to it, where a
## larger one would win grabs meant for the unit itself.
func _build_accessory_mount() -> void:
	var group := ExpansionCatalog.accessory_group_of(expansion_id)
	if group.is_empty() or _shell == null:
		return
	var zone := SNAP_ZONE_SCENE.instantiate() as XRToolsSnapZone
	zone.name = "AccessoryMount"
	zone.snap_require = group
	zone.grab_distance = 0.03
	add_child(zone)
	zone.position = _shell.position
	# Out where the accessory's body is, for one that is not at the origin (the Sega
	# CD Model 2's spacer): the zone takes only a body inside its sphere.
	var at: Variant = ExpansionCatalog.accessory_at_of(_shell_id())
	if at is Vector3:
		zone.position = _shell.transform * (at as Vector3)
	print("[RetroExpansion] %s: accessory mount for '%s' at %s" % [expansion_id, group, zone.position])
	zone.has_picked_up.connect(_on_accessory_in)
	zone.has_dropped.connect(_on_accessory_out)
	_accessory_mount = zone


# ── a network adapter's socket ────────────────────────────────────────────────

const _ETHERNET_PORT_SCENE := preload("res://Scenes/Objects/cables/ethernet_port.tscn")

## The RJ45 socket on a network adapter -- the row's `ethernet_port` -- or null.
var _ethernet_port: EthernetPort = null
## The plug in it, so a release can undo the exemption its seating made.
var _ethernet_plug: PhysicsBody3D = null


## Where the real card's jack is (the row's or a mod shell's `jack`), so on a
## modelled console the lead goes in where the real one does; with none, on the
## face left outside the console. Named, because a save records a seated plug by
## its socket's name (CompositeCable.port_named).
func _build_ethernet_port() -> void:
	var link_port := ExpansionCatalog.ethernet_port_of(expansion_id)
	if link_port < 0:
		return
	var port := _ETHERNET_PORT_SCENE.instantiate() as EthernetPort
	port.name = "EthernetPort"
	port.link_port = link_port
	add_child(port)
	# A mod's shell draws the jack's mouth and face; the socket's own would sit in
	# them. The plain box draws none, so there the socket keeps its own.
	if _shell != null and ExpansionCatalog.ethernet_jack_of(_shell_id()) is Transform3D:
		port.show_recess = false
		port.show_legend = false
	port.has_picked_up.connect(_on_ethernet_plug_in)
	port.has_dropped.connect(_on_ethernet_plug_out)
	host_changed.connect(_on_ethernet_host_changed)
	_ethernet_port = port
	_place_ethernet_port(null)


## The socket in the jack the row or the shell gives -- unless the plain box is
## in the stand-in console's back panel: ExpansionPort.seat_through_back turns a
## unit so its +Y runs out of the back panel and only that end is left showing,
## and a jack placed for the real card's face would be inside the console. There
## it is on the +Y end, turned for its +Z -- where a plug arrives from -- to point
## along it. A shell keeps its jack wherever it is seated: its mouth is molded.
func _place_ethernet_port(host: RetroSystem) -> void:
	var jack: Variant = ExpansionCatalog.ethernet_jack_of(_shell_id())
	var stand_in_console := host != null and host.get_model() is RetroSystemModelDefault
	if jack is Transform3D and not (stand_in_console and _shell == null):
		_ethernet_port.transform = jack
	else:
		var s := size()
		_ethernet_port.transform = Transform3D(Basis.from_euler(Vector3(-PI * 0.5, 0.0, 0.0)),
			Vector3(0.0, s.y * 0.5 + 0.0015, 0.0))


## The network adapter's socket, or null on any other unit.
func get_ethernet_port() -> EthernetPort:
	return _ethernet_port


## Seated in a console or taken out of one with a lead still in it: the walk from
## this socket now ends at a different machine, or none, so the LAN the lead is on
## is worked out again. Nothing else would ask -- the lead itself did not move.
func _on_ethernet_host_changed(sys: RetroSystem) -> void:
	_place_ethernet_port(sys)
	var plug := _ethernet_port.picked_up_object as RcaPlug
	if plug != null and is_instance_valid(plug.cable) and plug.cable.has_method("_resolve"):
		plug.cable.call("_resolve")


## A seated plug's body goes most of its length into this box and is frozen, so
## left colliding it would shove the unit out of its slot -- ILinkHub's reason.
func _on_ethernet_plug_in(what: Node) -> void:
	var body := what as PhysicsBody3D
	if body == null:
		return
	add_collision_exception_with(body)
	_ethernet_plug = body


func _on_ethernet_plug_out() -> void:
	if is_instance_valid(_ethernet_plug):
		remove_collision_exception_with(_ethernet_plug)
	_ethernet_plug = null


## Let go of a lead in the adapter's socket before going, or it is left pointing
## at a freed snap zone -- ILinkHub.drop_and_free.
func drop_and_free() -> void:
	if _ethernet_port != null and _ethernet_port.picked_up_object != null:
		_ethernet_port.drop_object()
	# Another unit's cable in this one's sockets (a daisy chain) stays in the room.
	for port in own_lead_sockets():
		if port.picked_up_object != null:
			port.drop_object()
	ExpansionAv.drop_plugs(self)
	ExpansionAudio.drop_plugs(self)
	ExpansionDockAv.drop_plugs(self)
	# The console's link port, and any lead in it, go back where they came from.
	_release_link_port()
	super.drop_and_free()


# ── A/V through the unit ──────────────────────────────────────────────────────

## A cord moved on one of this unit's A/V sockets (ExpansionAv): the machine feeding
## its A/V IN works out again where its picture goes. Also what makes the unit the
## DEVICE its sockets belong to (Port.get_device walks for this method), so a plug in
## them is saved and sent against the unit. A no-op on a unit with no A/V sockets.
func on_av_topology_changed(_links: Array) -> void:
	ExpansionAv.on_topology(self)
	# A lead into MIXING (or out of it) changes whose sound the LINE OUT carries.
	ExpansionAudio.refresh(self)


## ExpansionAudio's deferred refresh, called on the unit so a freed one drops it.
func settle_line_out() -> void:
	ExpansionAudio.settle(self)


## ExpansionDockAv's deferred refresh, the same way.
func settle_dock_av() -> void:
	ExpansionDockAv.settle(self)


## The A/V IN the console's picture comes into, or null on a unit with none. With
## av_through_out and av_passes, what makes this unit a pass-through to AvGraph.
func av_through_in() -> RcaPort:
	return get_node_or_null(ExpansionAv.IN_NAME) as RcaPort


## The A/V OUT the set is cabled to, or null.
func av_through_out() -> RcaPort:
	return get_node_or_null(ExpansionAv.OUT_NAME) as RcaPort


## Whether what comes in goes out now: while the unit has a supply.
func av_passes() -> bool:
	return ExpansionAv.passes(self)


# ── the console's link port, carried through ──────────────────────────────────

## How far this unit's plug may land from the console's LinkPort and still be in
## it. The port's origin is 1 mm proud of its rim and the e-Reader's plug lands
## within 1.6 mm of the GBA's socket's middle; an SP's port is 96 mm away.
const _LINK_PLUG_REACH := 0.005

## Holds the console's LinkPort in this unit's socket while it is in it.
var _link_relay: RemoteTransform3D = null
## The console's LinkPort while it is in this unit's socket, and where it was.
var _link_port: LinkPort = null
var _link_port_home := Transform3D.IDENTITY
## The port's placeholder jack, hidden while a shell's molded mouth is round it.
var _link_jack: Node3D = null
## The lead's plug in it, so a release can undo the exemption its seating made.
var _link_plug: PhysicsBody3D = null


## A unit whose row has a `link_socket` (the e-Reader USA and +) takes its
## console's link port up into that socket whenever it is seated.
func _build_link_relay() -> void:
	if ExpansionCatalog.link_socket_of(expansion_id) == null:
		return
	host_changed.connect(_on_link_host_changed)


func _on_link_host_changed(sys: RetroSystem) -> void:
	_release_link_port()
	if sys != null:
		_take_link_port(sys)


## The real reader's plug fills the console's EXT socket and its own socket on
## top is wired straight through, so the console's port MOVES here rather than a
## second one appearing: the lead still belongs to the console's port, the link
## bus walks from it to the same machine, and a save still names it LinkPort. A
## lead already in it rides along, as it stays connected on the hardware.
##
## Only where this unit's plug lands in that port. On an SP the reader seats in
## the slot but its plug meets the shell, and the SP's port stays where it is.
func _take_link_port(sys: RetroSystem) -> void:
	var socket: Variant = ExpansionCatalog.link_socket_of(_shell_id())
	var plug: Variant = ExpansionCatalog.link_plug_of(_shell_id())
	var zone := _holding_zone() as XRToolsSnapZone
	var model := sys.get_model()
	if not socket is Transform3D or not plug is Vector3 or zone == null or model == null:
		return
	var port := model.get_node_or_null("LinkPort") as LinkPort
	if port == null:
		return
	# The pose the seat gives this unit, not where it is now: a restore seats it in
	# the same call, before the grab driver has moved it anywhere.
	var seated := zone.snap_pose_for(self)
	if (seated * (plug as Vector3)).distance_to(port.global_position) > _LINK_PLUG_REACH:
		return
	_link_port = port
	_link_port_home = port.transform
	# The shell molds the socket's mouth, which the placeholder jack would sit in.
	var jack := port.get_node_or_null("LinkJack") as Node3D
	if _shell != null and jack != null and jack.visible:
		jack.visible = false
		_link_jack = jack
	_link_relay = RemoteTransform3D.new()
	_link_relay.name = "LinkSocket"
	_link_relay.update_scale = false
	add_child(_link_relay)
	_link_relay.transform = socket
	_link_relay.remote_path = _link_relay.get_path_to(port)
	port.has_picked_up.connect(_on_link_plug_in)
	port.has_dropped.connect(_on_link_plug_out)
	_on_link_plug_in(port.picked_up_object)


## Hand the console's port back to the console, where it was.
func _release_link_port() -> void:
	if _link_relay != null:
		_link_relay.remote_path = NodePath()
		_link_relay.queue_free()
		_link_relay = null
	_on_link_plug_out()
	if is_instance_valid(_link_port):
		_link_port.has_picked_up.disconnect(_on_link_plug_in)
		_link_port.has_dropped.disconnect(_on_link_plug_out)
		_link_port.transform = _link_port_home
	if is_instance_valid(_link_jack):
		_link_jack.visible = true
	_link_port = null
	_link_jack = null


## A seated plug's body goes 6 mm into this unit's box -- the Ethernet socket's
## reason for the exemption.
func _on_link_plug_in(what: Node) -> void:
	var body := what as PhysicsBody3D
	if body == null:
		return
	_on_link_plug_out()
	add_collision_exception_with(body)
	_link_plug = body


func _on_link_plug_out() -> void:
	if is_instance_valid(_link_plug):
		remove_collision_exception_with(_link_plug)
	_link_plug = null


## The console's LinkPort while it is carried up into this unit's socket, or null.
func get_link_port() -> LinkPort:
	return _link_port if is_instance_valid(_link_port) else null


## The accessory clipped to this unit, or null.
func get_accessory() -> Node3D:
	if _accessory_mount == null:
		return null
	var a := _accessory_mount.picked_up_object as Node3D
	return a if is_instance_valid(a) else null


## Clip `accessory` on after a save restore, bypassing the reach.
func restore_accessory(accessory: Node3D) -> void:
	if _accessory_mount != null and accessory != null:
		_accessory_mount.pick_up_object(accessory)


## The accessory rides inside this unit's box (the box runs down to the plug's
## tip, past the spacer's floor), and once the unit is seated the spacer's floor
## rests on the console's roof -- so it is exempt from both, or each pair fights
## at the faces they share. The console's exemption follows the unit's own: made
## in _bind_host, dropped in _unbind_host.
func _on_accessory_in(what: Node3D) -> void:
	_accessory = what as PhysicsBody3D
	if _accessory == null:
		return
	add_collision_exception_with(_accessory)
	if get_host() != null:
		get_host().add_collision_exception_with(_accessory)
	SeatedCollision.lend(self, _accessory, _accessory_mount)


func _on_accessory_out() -> void:
	SeatedCollision.withdraw_zone(self, _accessory_mount)
	if is_instance_valid(_accessory):
		remove_collision_exception_with(_accessory)
		if get_host() != null:
			get_host().remove_collision_exception_with(_accessory)
	_accessory = null


func _except_accessory_from(sys: RetroSystem, on: bool) -> void:
	if not is_instance_valid(_accessory):
		return
	if on:
		sys.add_collision_exception_with(_accessory)
	else:
		sys.remove_collision_exception_with(_accessory)


## The mesh of the shell's door lever (the row's `lever_node`), the largest under it,
## or null: a unit with no shell, or no lever, or a lever with nothing drawn.
func _shell_lever_mesh() -> MeshInstance3D:
	var lever_name := str(ExpansionCatalog.field_of(_shell_id(), "lever_node"))
	var lever := _shell_node(lever_name) if not lever_name.is_empty() else null
	if lever == null:
		return null
	var best: MeshInstance3D = lever as MeshInstance3D
	var best_v := best.get_aabb().get_volume() if best != null else 0.0
	for n in lever.find_children("*", "MeshInstance3D", true, false):
		var v := (n as MeshInstance3D).get_aabb().get_volume()
		if v > best_v:
			best = n as MeshInstance3D
			best_v = v
	return best


## The eject press on the door lever: its hit box round the lever, the lever's mesh
## outlined on hover, and nothing moved by the press itself (the lever turns as the
## disk leaves, _turn_lever). The built cap and its legend go.
func _press_on_lever(eject: VRButton, lever_mesh: MeshInstance3D) -> void:
	var box := AABB()
	var first := true
	var ab := lever_mesh.get_aabb()
	for i in 8:
		var p := to_local(lever_mesh.global_transform * ab.get_endpoint(i))
		box = AABB(p, Vector3.ZERO) if first else box.expand(p)
		first = false
	for child in eject.get_children():
		if child is CollisionShape3D and (child as CollisionShape3D).shape is BoxShape3D:
			# Square across the face: the lever turns a quarter about the slot's axis, so
			# the box covers it open and shut.
			var across := maxf(box.size.x, box.size.y)
			((child as CollisionShape3D).shape as BoxShape3D).size = Vector3(across, across, box.size.z) + Vector3(0.006, 0.006, 0.006)
		elif child is Label3D:
			(child as Label3D).visible = false
	eject.set_button_mesh(lever_mesh)
	eject.depress_depth = 0.0
	print("[Expansion] %s: its door lever %s is the eject (%.0f x %.0f x %.0f mm)" % [expansion_id,
		lever_mesh.name, box.size.x * 1000.0, box.size.y * 1000.0, box.size.z * 1000.0])


## The EJECT/OPEN button, placed against this unit's own box and wired to
## whichever bay this unit built.
func _build_eject_button(s: Vector3, media: String) -> void:
	var drawer := _disc_bay != null
	var mount := ExpansionCatalog.mount_of(expansion_id)
	var pos := Vector3(
		ExpansionShell.eject_x(s, mount, drawer, media),
		ExpansionShell.eject_y(s, mount, drawer),
		s.z * 0.5 + 0.004)
	var cap := _shell_node("EjectButton") as MeshInstance3D
	# A cap pushed some other way than into the front face (the Game Boy Player's
	# lever, in its right side): its hit box goes on the side face it is in.
	var axis: Variant = ExpansionCatalog.eject_axis_of(_shell_id())
	var side := 0.0
	if cap != null:
		# The hit box stays at the face plane, proud of the unit's own pointer
		# box, even though the modelled cap is recessed behind it; a box inside
		# that volume is never the first thing a beam reaches.
		var centre := to_local(cap.global_transform * cap.get_aabb().get_center())
		pos = Vector3(centre.x, centre.y, pos.z)
		# Only a cap pushed SIDEWAYS goes on a side face. One pressed down (the Sega
		# CD Model 2's OPEN knob) is hit where it is: the side test put the Model 2's
		# knob's box on the drive's right face once the 396 mm width moved it 89% of
		# the way out, where no beam aimed at the knob reached it.
		var sideways := axis is Vector3 and absf((axis as Vector3).y) < 0.5
		if sideways and absf(centre.x) / (s.x * 0.5) > absf(centre.z) / (s.z * 0.5):
			side = signf(centre.x)
			pos = Vector3(side * (s.x * 0.5 + 0.004), centre.y, centre.z)
		elif axis is Vector3:
			pos = centre
	# No cap of its own, but a door lever on the shell (the 1541's): on the real drive
	# the lever IS the control -- turned up, the door opens and the disk springs out --
	# so the lever is what is pressed, and no stand-in box hangs off the front.
	var lever_mesh := _shell_lever_mesh() if cap == null else null
	if lever_mesh != null:
		pos = to_local(lever_mesh.global_transform * lever_mesh.get_aabb().get_center())
	var eject := ExpansionShell.build_eject_button(self, pos, _on_open_pressed,
		"OPEN" if _tray != null else "EJECT")
	if lever_mesh != null:
		_press_on_lever(eject, lever_mesh)
		return
	# The shell's own button is the cap; the built one and its legend go.
	if cap != null:
		if side != 0.0:
			eject.rotation = Vector3(0.0, side * PI * 0.5, 0.0)
		eject.set_button_mesh(cap)
		eject.set_depress_axis_world(
			(global_transform.basis * (axis as Vector3)).normalized() if axis is Vector3 else -global_transform.basis.z)
		var travel := ExpansionCatalog.eject_travel_of(_shell_id())
		eject.depress_depth = _SHELL_EJECT_TRAVEL if is_nan(travel) else travel
		for child in eject.get_children():
			if child is Label3D:
				child.visible = false
		if axis is Vector3 and (axis as Vector3).y < -0.9:
			_reach_down_cap(eject, cap, s)


## A cap pressed DOWN into the roof (the Datasette's EJECT key): its hit box is the
## cap's footprint from the cap's top up to the unit's own pointer box's top, and on
## to the front face for a key at the front edge. A pointer meets the unit's box
## first, and a control more than InteractionResolver.ENCLOSURE_DEPTH behind that
## is never reached: the box round the whole key, 16 mm down, never was.
func _reach_down_cap(eject: VRButton, cap: MeshInstance3D, s: Vector3) -> void:
	var box := AABB()
	var ab := cap.get_aabb()
	for i in 8:
		var p := to_local(cap.global_transform * ab.get_endpoint(i))
		box = AABB(p, Vector3.ZERO) if i == 0 else box.expand(p)
	# A cap at the roof already (the Sega CD Model 2's OPEN knob) is reached as it is.
	if s.y * 0.5 - box.end.y <= InteractionResolver.ENCLOSURE_DEPTH:
		return
	print("[Expansion] %s: its %s is %.1f mm under its roof; its box reaches up to it" % [expansion_id,
		cap.name, (s.y * 0.5 - box.end.y) * 1000.0])
	var top := maxf(box.end.y, s.y * 0.5) + 0.002
	var bottom := box.end.y - 0.004
	var front := s.z * 0.5 + 0.002 if s.z * 0.5 - box.end.z < 0.02 else box.end.z
	var reach := AABB(Vector3(box.position.x, bottom, box.position.z),
		Vector3(box.size.x, top - bottom, front - box.position.z))
	for child in eject.get_children():
		if child is CollisionShape3D and (child as CollisionShape3D).shape is BoxShape3D:
			var col := child as CollisionShape3D
			(col.shape as BoxShape3D).size = reach.size
			col.position = eject.to_local(to_global(reach.get_center()))
