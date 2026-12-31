## ArcadeCabinetFromModel — a cabinet a mod draws (a GLB of a real cabinet) made into a playing one.
##
## A cabinet of a mod's own runs RetroSystemModelArcadeCabinet, which finds its parts through ArcadeModules
## (docs/modding.md "Arcade cabinets"): each module finds ITS parts by name in its own subtree. A model made
## in a modelling program has no modules, and names its parts as its maker does. This node, a child of the
## cabinet's root, builds the modules from the model's parts at load, before the root collects them (a
## child is ready before its parent):
##
##   the model's part (the models repo's convention, sega/arcade/common/candy.py)   becomes
##   Stick<n>Pivot, P<n>Button<k>Pivot, Start<n>Pivot                               player n's panel: StickPivot, Btn<k>, Start
##   Screen (a mesh whose face is UV-mapped 0..1 over the glass)                    the monitor: CabinetScreen
##   CoinSlot<n>, CoinReturn<n>, ReturnCup<n>                                       player n's coin door (its slot an
##                                                                                  ArcadeCoinSlot, its return a button)
##   BoardDoorPivot (the board's door, swinging about +Y, opening at negative angles) the bay's door, with a hinge to take it by
##   BoardTrayPivot (a tray sliding out along +Z by `tray_travel`)                  a drawer the bay rides on
##   BoardAnchor                                                                    the bay's BayMount: the board (an
##                                                                                  ArcadeBayUnit) clips in there, turned
##                                                                                  by `bay_roll_deg`
##   <Name>DoorPivot (another door, swinging about +Y; hinged on its left edge it      a door of its own that opens, with a
##   opens at negative angles, on its right edge at positive)                       hinge to take it by (<Name>Grab)
##   <Name>HatchPivot (a service hatch hinged along its bottom edge)                 a hatch that drops open outward, about
##                                                                                  the cabinet's X, with a hinge to take it by
##   <Name>LiftOff (a mesh: a panel held by a lock, no hinge)                         a cover you take off and put back
##                                                                                  (CoverSlots), wearing the panel
##   <Lead>Aim (beside any of the leads below)                                      the way that lead's socket faces: its
##                                                                                  plug comes from there
##   PowerSwitchAnchor, PowerSwitchAim                                              the cabinet's main switch (on its AC
##                                                                                  unit): the power button goes there,
##                                                                                  pressed toward the anchor from the aim
##   GdDriveAnchor                                                                  where a NAOMI GD-ROM drive stands: a
##                                                                                  snap zone that takes one (GdDriveMount)
##   Marquee, MarqueeArt                                                            found by the cabinet as they are
##
## The parts are moved under the modules keeping where they are; the rest of the model stays as drawn. The
## model's frame is the models repo's: the origin on the floor at the middle of the FRONT face, +Y up, the
## body running back along -Z. The cabinet's is centred on its base, so the model is moved back by half its
## depth, and the cabinet's size (its collision) is taken from the model's bounds.
class_name ArcadeCabinetFromModel
extends Node3D

const SCRIPT_CONTROL := "res://Scripts/Objects/arcade/arcade_control_module.gd"
const SCRIPT_SCREEN := "res://Scripts/Objects/arcade/arcade_screen_module.gd"
const SCRIPT_COIN := "res://Scripts/Objects/arcade/arcade_coin_module.gd"
const SCRIPT_BAY := "res://Scripts/Objects/arcade/arcade_bay_module.gd"
const SCRIPT_BUTTON := "res://Scripts/Objects/widgets/vr_button.gd"
const SCRIPT_COIN_SLOT := "res://Scripts/Objects/arcade/arcade_coin_slot.gd"
const SCRIPT_HINGE := "res://Scripts/Objects/widgets/vr_hinge.gd"
const SCRIPT_GRIP := "res://Scripts/Objects/arcade/arcade_panel_grip.gd"
const SCRIPT_DRAWER := "res://Scripts/Objects/widgets/vr_drawer.gd"

## The cabinet's model (a GLB).
@export var model: PackedScene
## The players (panels and coin doors) the model has.
@export var players: int = 2
## The buttons a player's panel has.
@export var buttons: int = 6
## The monitor's glass, width x height in metres (the screen takes its picture's shape from the core).
@export var glass_size: Vector2 = Vector2(0.50, 0.38)
## Which boards the bay takes (ArcadeProfiles bay kinds: "jamma", "naomi", "sega_jvs" ...).
@export var bay_kind: String = ArcadeProfiles.BAY_JAMMA
## How far the board's door opens (degrees).
@export var door_open_deg: float = 100.0
## How far the board's tray slides out (metres); 0: it does not.
@export var tray_travel: float = 0.0
## The board's turn in its mount about the cabinet's front axis (+Z), degrees: 0 stands it on its base; -90 stands
## it on edge with its top toward +X (the Atomiswave AWSD's PCB base). The model's BoardAnchor carries no turn.
@export var bay_roll_deg: float = 0.0
## The board's turn in its mount about the cabinet's up (+Y), degrees, before the roll: 0 faces its sockets to the cabinet's
## front; 180 to its back (the NAOMI Universal's NAOMI lies with its vents toward the tray's front and its wiring at the back
## end, hard--candy's inside photograph: turned the other way its plugs ran into the tray's lip).
@export var bay_yaw_deg: float = 0.0
## The leads that are the cabinet's own cords, by their marker ("VgaLead", "JvsLead", "BoardPowerLead"): on a real cabinet
## the monitor's VGA cable, the I/O board's JVS cable and the supply's harness are fitted when it is built and run inside
## it, so all an operator meets is a cord hanging in the base with a plug on its free end. Each such lead's socket is at
## its marker (where the cord comes out, a grommet), hidden: the plug that seats there is hidden and fixed, and its cord
## hangs from there (NaomiHookup.seed_cords lays it, a metre long). A captive JVS lead has no stand-in I/O board.
@export var captive_leads: PackedStringArray = PackedStringArray()
## The cabinet's JAMMA board is part of the model (the Konami four-player cabinets' GX963 and GX063, screwed to the side wall
## behind the rear door): no bay unit clips in (the owner, 2026-12-08: the generic one "shouldn't show up"). The cabinet's own
## cartridge slot stands at the model's CartAnchor (else BoardAnchor), turned by bay_yaw_deg and bay_roll_deg, gated by the
## board's door; a game board seated there is the board the model shows, its own stand-in hidden while it is in
## (ArcadeBayModule.hide_seated_media). The game's JAMMA lead runs from the harness (JammaLead, captive) to the board's edge
## connector (JammaEdge, its plug coming down from JammaEdgeAim, laid on a fresh cabinet: NaomiHookup.seed_board_harness).
@export var builtin_board := false
## With builtin_board: the model's board is the game board itself (a mod gives the cabinet's games a cartridge body that is
## this board: ModApi.add_cart_bodies). The model's `JammaBoard` and its levers (`DipSw*`) are hidden, and the game board
## seated on the CartSeat shows where they were, so pulling the game out takes the board off the wall (the owner,
## 2026-12-08: "when i pull out the jamma board it should come with it"). False: the seated board is hidden and the
## model's stands for it.
@export var board_is_game := false
## The model's marquee is the game's own printed sheet (the TMNT cabinets' translite): the downloaded art for the game in the bay
## (its wheel or cover, RetroSystemModelArcadeCabinet._hang_art) is never hung over it, whatever board goes in (the owner, 2026-12-10:
## "make it so the top art can't change here for the marquee ... i don't think it's right for these"). False, for a cabinet whose
## marquee is a stand-in (a candy cabinet's), the art covers it while a game with art is in.
@export var own_marquee := false
## The cabinet's collision, box by box, in the model's frame (meters): when given, the whole of it, in place of the
## generic shell's boxes (which stood a slab across a low bay's tray and walls in front of its doors). A models repo
## item makes the list from its own mesh (naomi-universal's tools/collision_boxes.py).
@export var solid_boxes: Array[AABB] = []
## The cabinet's collision as convex pieces that follow its surfaces (each a cloud of points in the model's frame, meters): when
## given, in place of `solid_boxes`. Boxes level with the axes stood out in steps round anything that leans (the legs, a sloping
## top, a monitor's cover: the owner, 2026-11-14). Made from the model's Body by the models repo's convex decomposition.
@export var solid_hulls: Array[PackedVector3Array] = []
## The mains inlet's socket face, in the model's frame (meters), where the model draws one and carries no marker for it: the
## machine's mains inlet is seated there, facing back out of the cabinet (an "ACIn" marker, SystemPower.MODEL_INLETS). Unset
## (INF), the inlet stands where the generic rule puts it, low on the back toward the right of the cabinet's bounds, which on a
## cabinet whose deck is wider than its body is beside the body, in the air (the owner, 2026-12-08: "the power port is just
## flowing off to the side").
@export var power_inlet := Vector3.INF
## Which of the model's variants this cabinet is (a regional build: the NAOMI Universal's JP coin entry on its panel, or its US
## coin door): the model's Variant<name> meshes other than this one are hidden, and a marker is looked for as <name>_<marker>
## first (JP_CoinSlot1), then as itself. Empty: the model as drawn.
@export var variant: String = ""
## Each coin slot's way in, its long side and length, in the model's frame (ArcadeCoinSlot): a coin goes in on edge, in the
## plane of the two. The default is a slot on the top of a coin entry, front to back (the candy cabinets', the AWSD's); a
## coin door's slot in its face is (0, 0, -1) with a vertical (0, 1, 0) long side.
@export var coin_insert_dir := Vector3.DOWN
@export var coin_slot_long := Vector3(0, 0, 1)
@export var coin_slot_length := 0.03
## The currency the cabinet's coin entry units are set for as it comes (ArcadeCoins kind: a US cabinet's "us_quarter"); each
## CoinEntry<n> mesh of the model, with its CoinEntry<n>Seat, is a slot one stands in (_build_coin_entries).
@export var coin_entry := ArcadeCoins.TOKEN

var _model: Node3D = null
## The bodies riding the cabinet that are not it (its doors', its hatches', its tray's): the World layer while it stands, none
## while it is held, so a carried cabinet passes through things as every held object does (HeldObjectPhysics clears the
## cabinet's own body, not these).
var _riding: Array[CollisionObject3D] = []
## The layer those bodies are on: Pickable (3), the cabinet's own. The cords (their surface mask) and loose objects meet them, the
## player does not, as with the cabinet itself and everything else that can be moved. On World (1) a cabinet with its doors
## shut was a wall the player could not walk through (the owner, 2026-11-13).
const RIDING_LAYER := 4
## What a carried cabinet takes along that is not its child: the cords lying in it (VerletRope) and the frozen bodies
## standing in it (a JAMMA cabinet's converter). A held cabinet collides with nothing, so left to themselves the cords
## trailed out through its walls as it moved, and the converter stayed where the cabinet had been.
var _pickable: XRToolsPickable = null
var _carried: Array[Node3D] = []
## Where the machine was last physics frame, and how many frames it has stood still since it last moved. From 0: a cabinet
## only just spawned or restored settles as its cords are laid and plugged in, and moving them then left a captive
## lead's plug out of its socket; nothing is carried until it has once stood still.
var _carry_from := Transform3D.IDENTITY
var _still := 0
## Frames moved since what is inside was last collected (full to start: the first move collects).
var _since_collect := 1 << 20
## Physics frames standing still before the insides are let go.
const CARRY_SETTLE := 30
## How far the glow on a panel (ArcadePanelGlow) stands clear of its stick and buttons, metres.
const GLOW_CLEAR := 0.012
## How far past its marker a cabinet's own cord looks for the surface its grommet is in, metres.
const CAPTIVE_REACH := 0.15
## How far round a captive lead the nearest wall is looked for when there is none straight behind it.
const CAPTIVE_WALL_REACH := 0.45
## The game's own female phono jack (RcaJack), for a cabinet's amplifier inputs.
const RCA_JACK_SCENE := "res://Scenes/Objects/cables/rca_jack.tscn"
## Less than this from one physics frame to the next is standing still (meters, radians).
const CARRY_MOVE := 0.0005
## The cash box (a model's CashBoxLiftOff: the NAOMI Universal's, behind its right door): every coin a player puts in drops into
## it as a token, a loose thing of its own that jostles as the box is carried and falls out when it is tipped (the owner,
## 2026-11-15: "have them just like objects that can jostle around and just fall out"). The box is an open tray to them (its
## floor and walls stay solid to loose coins even while the box is held). How many are in it rides on the box
## (CASH_COINS_META), so a save keeps them; one that has fallen out is the room's, loose, and is not saved.
const CASH_BOX := "CashBoxLiftOff"
const CASH_COINS_META := &"cash_coins"
## Which coins those are (ArcadeCoins keys; ArcadeCashPhysics.KINDS_META).
const CASH_KINDS_META := &"cash_kinds"
## Tokens in a box at most (a Quest pays for every loose body): a coin past it is banked and not drawn.
const CASH_MAX := 60
## The pitch tokens a save brings back are laid at, the box's sheet and its pull on the front, metres.
const CASH_PITCH := 0.027
const CASH_SHEET := 0.0015
const CASH_PULL := 0.012
## A cash box comes out of its place and goes into it on a rail this long, along the way it lifts off (the slot's
## preview_rail): it moves with the hand from the first centimetre.
const CASH_RAIL := 0.25
var _cash_zone: XRToolsSnapZone = null
## Hidden model part stays in the cabinet when its removable box leaves.
var _cash_source: MeshInstance3D = null
## The box last dressed here: still watched once it has left its place, which is when tokens can leave it.
var _cash_box: PortCover = null
## A cabinet with a cash box behind each coin door (CashBox<n>LiftOff: the Konami four-player cabinets' two, one under each pair
## of coin entries): each box's slot, its hidden source part and the box last dressed in it, by the part's name; a player's coin
## drops into the box nearest their coin slot (_box_for). _cash_zone, _cash_source and _cash_box stay the first box's.
var _cash_zones := {}
var _cash_sources := {}
var _cash_boxes := {}
## Each player's coin slot, in this node's frame (player -> Vector3): where their coins go in.
var _coin_at := {}
## Each player's coin door (player -> ArcadeCoinModule): which coin it last took (landed_key).
var _coin_modules := {}
## Compatibility view for probes; the box owns its live coins, never the cabinet.
var _cash_tokens: Array[RigidBody3D]:
	get:
		var state := _cash_state(_cash_box)
		if state != null:
			return state.get("tokens")
		return []


func _ready() -> void:
	if model == null:
		push_warning("[ArcadeCabinet] %s has no model to build from" % get_parent().name)
		return
	_model = model.instantiate() as Node3D
	_model.name = "Model"
	add_child(_model)
	if own_marquee:
		var sheet := _model.find_child("Marquee", true, false)
		if sheet != null:
			sheet.set_meta(RetroSystemModelArcadeCabinet.OWN_MARQUEE_META, true)
	var ab := _mesh_bounds(_model)
	# The front face's middle to the base's: back by half the depth.
	_model.position = Vector3(0.0, 0.0, -(ab.position.z + ab.size.z * 0.5))
	# The other variants' parts out of sight (and out of the bounds the cabinet's size comes from: measured above, with all).
	for v in _model.find_children("Variant*", "Node3D", true, false):
		(v as Node3D).visible = variant.is_empty() or str(v.name) == "Variant" + variant
	var root := get_parent()
	if root != null:
		root.set("cabinet_width", ab.size.x)
		root.set("cabinet_height", ab.size.y)
		# The model's own boxes, moved as the model is; or, whatever of the body is deeper than the generic shell's
		# 0.40 behind the middle, one solid box.
		var half := ab.size.z * 0.5
		if not solid_hulls.is_empty():
			var hulls: Array[PackedVector3Array] = []
			var shift := Transform3D(Basis.IDENTITY, _model.position)
			for h: PackedVector3Array in solid_hulls:
				hulls.append(shift * h)
			root.set_meta(RetroSystemModelArcadeCabinet.SHELL_HULLS_META, hulls)
		elif not solid_boxes.is_empty():
			var shell: Array[AABB] = []
			for bx: AABB in solid_boxes:
				shell.append(AABB(bx.position + _model.position, bx.size))
			root.set_meta(RetroSystemModelArcadeCabinet.SHELL_BOXES_META, shell)
		elif half > 0.40 + 0.01:
			var solid: Array = root.get_meta(ArcadeCabinetBuilder.SOLID_BOXES_META, [])
			solid.append_array(_rear_steps(ab, half))
			root.set_meta(ArcadeCabinetBuilder.SOLID_BOXES_META, solid)
	# The main switch where the model has it: the cabinet's power button goes there (configure_buttons).
	var sw := _part("PowerSwitchAnchor")
	if root != null and sw != null:
		var aim := _part("PowerSwitchAim")
		var up := (aim.global_position - sw.global_position).normalized() if aim != null else Vector3.BACK
		var side := Vector3.UP if absf(up.dot(Vector3.UP)) < 0.95 else Vector3.BACK
		var x := side.cross(up).normalized()
		var b := Basis(x, up, x.cross(up).normalized())
		root.set_meta(RetroSystemModelArcadeCabinet.POWER_SWITCH_META, (root as Node3D).global_transform.affine_inverse() * Transform3D(b, sw.global_position))
		# The switch's own mesh, where the model has one (the NAOMI Universal's PowerSwitchRocker): the button's cap, so it lights
		# when aimed at and goes in when pressed. Merged into the body it did neither, and a press read as no press at all.
		var cap := _part("PowerSwitchRocker") as MeshInstance3D
		if cap != null:
			root.set_meta(RetroSystemModelArcadeCabinet.POWER_SWITCH_MESH_META, cap)
	# Aimed at by its own mesh (RetroSystemModelArcadeCabinet._build_pointer_shapes), not the generic shell's boxes.
	var body := _model.find_child("Body", true, false) as MeshInstance3D
	if root != null and body != null:
		root.set_meta(RetroSystemModelArcadeCabinet.POINTER_MESH_META, body)
	if power_inlet.is_finite() and _model.find_child("ACIn", true, false) == null:
		var mouth := Node3D.new()
		mouth.name = "ACIn"
		mouth.position = power_inlet
		mouth.set_meta(&"out", Vector3.FORWARD)
		_model.add_child(mouth)
	_build_screen(root)
	for n in range(1, players + 1):
		_build_panel(n)
		_build_coin(n)
	_tilt_shell()
	_build_bay()
	_build_leads()
	_build_drive_mount()
	_build_converter_mount()
	_build_doors()
	_coins_ride_doors()
	_build_lift_offs.call_deferred()
	_build_coin_entries.call_deferred()
	_watch_held.call_deferred()


## The coin entry units' slots (ArcadeCoinEntries): one behind each lit entry the model has (CoinEntry<n>, its back's middle
## CoinEntry<n>Seat), on the door that carries it, so it swings with the door; the model's own entry hidden, the unit standing in its
## place. The slot is the module's (CoinP<n>), at the model's CoinSlot<n>, which the unit's slit lines up with. Deferred, as the
## lift-offs: the cabinet must be in its machine. None in a preview.
func _build_coin_entries() -> void:
	if not is_inside_tree() or get_viewport() != get_tree().root:
		return
	var host := CoverSlots.host_of(self)
	if host == null:
		return
	var entries := ArcadeCoinEntries.on(host)
	entries.default_kind = coin_entry if ArcadeCoins.has_kind(coin_entry) else ArcadeCoins.TOKEN
	for n in range(1, players + 1):
		# the entry rides its door's pivot, which _build_doors has moved out of the model into its hinge
		var part := _door_part("CoinEntry%d" % n)
		var seat := _part("CoinEntry%dSeat" % n)
		if part == null or seat == null:
			continue
		var parent := part.get_parent() as Node3D
		entries.build(n - 1, parent, parent.global_transform.affine_inverse() * seat.global_transform,
			_coin_modules.get(n - 1) as ArcadeCoinModule, false)
		part.visible = false
	entries.doors_built()


## The model's lift-off panels (<Name>LiftOff meshes): each a cover slot round the panel, the panel hidden there and worn by the
## cover in it, so it is taken off, put down and put back like a battery cover, and a save keeps whether it is on. Deferred:
## the cabinet must be in its machine (the cover's host) first.
func _build_lift_offs() -> void:
	for n in _model.find_children("*LiftOff", "MeshInstance3D", true, false):
		var part := n as MeshInstance3D
		var out := _lift_off_out(part)
		var socket := "cabinet_" + str(part.name).to_snake_case()
		var zone := CoverSlots.shell_cover(part, socket, out)
		if zone == null:
			continue
		_loose_lift_offs[socket] = [part, out]
		zone.has_picked_up.connect(_dress_lift_off.bind(part, out))
		if _is_cash_box(str(part.name)):
			_cash_zones[str(part.name)] = zone
			_cash_sources[str(part.name)] = part
			if _cash_zone == null:
				_cash_zone = zone
				_cash_source = part
			zone.preview_rail = CASH_RAIL
			# The box's collision is hollow (a floor and walls, CashPhysics: coins lie inside it), and a slot sees an object
			# arrive only when the object's shapes reach its grab sphere: a sphere the size of a plug's, at the box's middle,
			# met none of them, so a box let go at its place was never taken and fell loose in the cabinet, shoving it (the
			# owner, 2026-12-08: "when i put the coin box in the cabinet, it falls through"). Out to the nearest wall.
			if part.mesh != null:
				var size := part.mesh.get_aabb().size
				zone.grab_distance = maxf(zone.grab_distance, minf(size.x, minf(size.y, size.z)) * 0.5 + 0.02)
		if zone.picked_up_object != null:
			_dress_lift_off(zone.picked_up_object, part, out)
		for c in get_tree().get_nodes_in_group(PortCover.group_for(socket)):
			_dress_loose(c)
	if not _loose_lift_offs.is_empty() and not get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.connect(_on_node_added)


## Each lift-off panel's cover socket -> [its panel, the way it faces out]: a cover for one lying loose (a save brought it
## back out of its place, or after the cabinet was built) is dressed as its panel at once, not left the plain box a cover
## is until a slot dresses it (the owner, 2026-11-15: "it will just appear as a white cube").
var _loose_lift_offs := {}
## How long a cover a load brings is left to its slot before it counts as loose: a load seats what was seated a pass after
## it adds it.
const LOOSE_AFTER_FRAMES := 6


func _on_node_added(n: Node) -> void:
	# Out of the tree (a cabinet built for a menu picture, then taken out of its
	# stage), it still hears the tree: get_tree() is null here.
	if n is PortCover and is_inside_tree():
		_dress_loose_later(n as PortCover)


func _dress_loose_later(cover: PortCover) -> void:
	for i in LOOSE_AFTER_FRAMES:
		if not is_inside_tree():
			return
		await get_tree().physics_frame
		if not is_instance_valid(cover) or not is_inside_tree():
			return
	_dress_loose(cover)


## Any cabinet of this kind can dress a loose cover. Cash belongs to the BOX:
## restore it here on load without claiming it as this cabinet's seated box.
func _dress_loose(n: Node) -> void:
	var cover := n as PortCover
	if cover == null or not is_instance_valid(cover) or not cover.is_inside_tree() or cover.is_picked_up():
		return
	var spec: Variant = _loose_lift_offs.get(cover.socket_id)
	if spec == null or not is_instance_valid((spec as Array)[0]):
		return
	_wear_panel(cover, (spec as Array)[0], (spec as Array)[1])
	if _is_cash_box(str(((spec as Array)[0] as Node).name)):
		_cash_solid(cover)


## A cash box's part: the one box's CashBoxLiftOff, or one of several, CashBox<n>LiftOff.
static func _is_cash_box(part_name: String) -> bool:
	return part_name == CASH_BOX or (part_name.begins_with("CashBox") and part_name.ends_with("LiftOff"))


## Which way a lift-off panel faces out: for one on the top (its name starts "Top": the NAOMI Universal's TopPanelLiftOff), the
## way its own upward faces face, weighted by their area (a sloping top's slope); else the cabinet's front.
static func _lift_off_out(part: Node) -> Vector3:
	var mi := part as MeshInstance3D
	if not str(part.name).begins_with("Top") or mi == null or mi.mesh == null:
		return LIFT_OFF_OUT
	var f := mi.mesh.get_faces()
	var sum := Vector3.ZERO
	for i in range(0, f.size() - 2, 3):
		var a := mi.transform * f[i]
		var n := (mi.transform * f[i + 1] - a).cross(mi.transform * f[i + 2] - a)
		if n.y < 0.0:
			n = -n
		if n.normalized().y > 0.3:
			sum += n
	return sum.normalized() if sum.length() > 0.0 else Vector3.UP


## The way a lift-off panel's face looks: the cabinet's front.
const LIFT_OFF_OUT := Vector3.BACK


func _dress_lift_off(what: Node3D, part: MeshInstance3D, out: Vector3) -> void:
	var cover := what as PortCover
	if cover == null:
		return
	_wear_panel(cover, part, out)
	if _is_cash_box(str(part.name)):
		_cash_box = cover
		_cash_boxes[str(part.name)] = cover
		_cash_solid(cover)


## A cover made to look like the panel it covers (a copy of the panel, worn).
static func _wear_panel(cover: PortCover, part: MeshInstance3D, out: Vector3) -> void:
	if cover.has_node("Shell"):
		return
	var copy := part.duplicate() as MeshInstance3D
	part.get_parent().add_child(copy)
	copy.transform = part.transform
	copy.visible = true
	CoverSlots.wear(cover, copy, out)


## Where each player's coins went, newest last: [box, token] per coin (the cash box it was banked in, or the loose token it
## dropped as with no box there). A coin given back comes out of where it went.
var _deposits := {}


## An accepted coin drops at the deposit position even when the box is absent.
func _bank_coin(player: int) -> void:
	var key := _box_for(player)
	var zone := _zone_for(key)
	var box := zone.picked_up_object as PortCover if zone != null else null
	var state := _cash_state(box)
	var door := _coin_modules.get(player) as Node
	var coin_key := str(door.get("landed_key")) if door != null else ""
	if not _deposits.has(player):
		_deposits[player] = []
	var record: Array = _deposits[player]
	if state != null:
		state.call("bank", coin_key)
		record.append([box, null])
	else:
		var source := _cash_sources.get(key) as MeshInstance3D if _cash_sources.size() > 1 else _cash_source
		var token: ArcadeToken = null
		if is_instance_valid(source):
			var room := get_tree().current_scene if get_tree().current_scene != null else get_tree().root
			token = ArcadeToken.make(_cash_drop_pose(source), room, coin_key)
		record.append([null, token])
	# (only what a coin return could still give back is kept: the escrow holds a handful at most)
	while record.size() > 32:
		record.pop_front()


## A coin given back comes out of where it went: the box it was banked in (another box seated since kept its coins: taken
## from whatever was seated, it lost one and the first kept the deposit), or the loose token it dropped as with no box there
## (left, the refund made a second: one coin, two tokens). With no record, the box seated under the slot.
func _unbank_coin(player: int) -> void:
	var record: Array = _deposits.get(player, [])
	while not record.is_empty():
		var dep: Array = record.pop_back()
		var token := dep[1] as ArcadeToken
		if dep[0] == null and dep[1] != null:
			if is_instance_valid(token) and not token.is_picked_up():
				token.queue_free()
				return
			continue
		var was := dep[0] as PortCover
		if is_instance_valid(was):
			var st := _cash_state(was)
			if st != null:
				st.call("unbank")
				return
	var zone := _zone_for(_box_for(player))
	var box := zone.picked_up_object as PortCover if zone != null else null
	var state := _cash_state(box)
	if state != null:
		state.call("unbank")


## A cash box's slot by its part's name: with one box, the cabinet's one (_cash_zone, which a probe or a test may set).
func _zone_for(key: String) -> XRToolsSnapZone:
	return _cash_zones.get(key) as XRToolsSnapZone if _cash_sources.size() > 1 else _cash_zone


## Which cash box a player's coins drop into (its part's name): the one box, or of several the one whose part is nearest the
## player's coin slot ("" with none).
func _box_for(player: int) -> String:
	if _cash_sources.size() <= 1 or not _coin_at.has(player):
		return str(_cash_sources.keys()[0]) if not _cash_sources.is_empty() else ""
	var slot: Vector3 = _coin_at[player]
	var best := ""
	var best_d := INF
	for key: String in _cash_sources:
		var part := _cash_sources[key] as MeshInstance3D
		if not is_instance_valid(part) or part.mesh == null:
			continue
		var d := to_local(part.global_transform * part.mesh.get_aabb().get_center()).distance_to(slot)
		if d < best_d:
			best_d = d
			best = key
	return best


## Shared deposit volume, in the mesh's frame; independent of a removed box's pose.
static func _cash_drop_pose(tray: MeshInstance3D) -> Transform3D:
	var inner := _cash_inner(tray.mesh.get_aabb())
	var at := Vector3(randf_range(inner.position.x, inner.end.x), inner.position.y + 0.06, randf_range(inner.position.z, inner.end.z))
	var turn := Basis.from_euler(Vector3(randf_range(-0.6, 0.6), randf_range(0.0, TAU), randf_range(-0.6, 0.6)))
	return tray.global_transform * Transform3D(turn, at)


static func _cash_state(box: PortCover) -> Node:
	return box.get_node_or_null("CashPhysics") if is_instance_valid(box) else null


## The box's inside to a token (the tray's frame): clear of its walls and its pull by a coin's radius and a little, from its floor.
static func _cash_inner(b: AABB) -> AABB:
	var r := ArcadeCoinModule.COIN_RADIUS + 0.004
	var lo := Vector3(b.position.x + r, b.position.y + CASH_SHEET, b.position.z + r)
	var hi := Vector3(b.end.x - r, b.end.y, b.end.z - CASH_PULL - r)
	return AABB(lo, (hi - lo).max(Vector3.ZERO))


## The box as an open tray to a token: its floor (the cover's own shape, first, so what rests on it rides it when it is
## carried) and four walls, each the drawn sheet (CASH_SHEET) with its outer face on the drawn one, in place of the solid
## hull of what it wears. While it is held its coins meet CashPhysics's coin-only collider instead, thick outward.
func _cash_solid(box: PortCover) -> void:
	if not box.has_node("CashPhysics"):
		var physics := Node.new()
		physics.name = "CashPhysics"
		physics.set_script(preload("res://Scripts/Objects/arcade/arcade_cash_physics.gd"))
		box.add_child(physics)
	var tray := CoverSlots.worn_part(box)
	var main := box.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if tray == null or tray.mesh == null or main == null:
		return
	for c in box.get_children():
		if str(c.name).begins_with("CashWall"):
			box.remove_child(c)
			c.queue_free()
	var at := (tray.get_parent() as Node3D).transform * tray.transform
	var b := tray.mesh.get_aabb()
	var front := b.end.z - CASH_PULL
	# The box's own shapes are no bigger than what is drawn: they are what it stands on and what the room meets. Grown 20 mm
	# outward (as the coin-only collider's are, CashPhysics._guard_wall) its floor hung 18.5 mm under the drawn bottom, so a box
	# set down flush started buried (HeldObjectPhysics shoved it aside) or stood on the overhang, on spilled coins (the owner,
	# 2026-11-17: "the coin box will rather jump up and down when I set it down"). Coins in a loose box are continuous
	# (CashPhysics sets continuous_cd while it is not frozen), so the sheet holds them.
	var t := CASH_SHEET
	var parts := [AABB(b.position, Vector3(b.size.x, t, front - b.position.z)),
		AABB(b.position, Vector3(b.size.x, b.size.y, t)),
		AABB(Vector3(b.position.x, b.position.y, front - t), Vector3(b.size.x, b.size.y, t)),
		AABB(b.position, Vector3(t, b.size.y, front - b.position.z)),
		AABB(Vector3(b.end.x - t, b.position.y, b.position.z), Vector3(t, b.size.y, front - b.position.z))]
	for i in parts.size():
		var col := main if i == 0 else CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = (parts[i] as AABB).size
		col.shape = shape
		col.transform = Transform3D(at.basis, at * (parts[i] as AABB).get_center())
		if i > 0:
			col.name = "CashWall%d" % i
			box.add_child(col)
	_cash_seat_tokens(box)


## Restore once when dressed, whether seated or loose. Seating is never a refill.
func _cash_seat_tokens(box: PortCover) -> void:
	var tray := CoverSlots.worn_part(box)
	var state := _cash_state(box)
	if tray == null or tray.mesh == null or state == null:
		return
	state.call("configure", tray, _cash_inner(tray.mesh.get_aabb()))
	state.call("restore", _cash_places(_cash_inner(tray.mesh.get_aabb()), mini(int(box.get_meta(CASH_COINS_META, 0)), CASH_MAX)))


## Where `n` tokens lie in a box's inside `inner` (the tray's frame): its cells in a fixed shuffled order, then layer on layer.
static func _cash_places(inner: AABB, n: int) -> Array[Transform3D]:
	var nx := maxi(1, int(inner.size.x / CASH_PITCH) + 1)
	var nz := maxi(1, int(inner.size.z / CASH_PITCH) + 1)
	var cells := nx * nz
	var order: Array[int] = []
	for i in cells:
		order.append(i)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6173
	for i in range(cells - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t := order[i]
		order[i] = order[j]
		order[j] = t
	var out: Array[Transform3D] = []
	for i in n:
		var cell := order[i % cells]
		out.append(Transform3D(Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)), Vector3(inner.position.x + (cell % nx) * CASH_PITCH,
			inner.position.y + 0.002 + 0.004 * (i / cells), inner.position.z + (cell / nx) * CASH_PITCH)))
	return out


## Explicit flush used by probes; every box also watches its own contents.
func _cash_watch_tick() -> void:
	var boxes: Array = _cash_boxes.values()
	if not boxes.has(_cash_box):
		boxes.append(_cash_box)
	for box: Variant in boxes:
		var state := _cash_state(box as PortCover) if is_instance_valid(box) else null
		if state != null:
			state.call("watch")


## A tray's solid parts, riding with it: its floor (the bottom TRAY_FLOOR of its bounds) and its lip across the front (the
## front TRAY_LIP of them, its full height). Not one box of its bounds: that would stand a board on the lip's top.
const TRAY_FLOOR := 0.012
const TRAY_LIP := 0.008


func _tray_body(tray: Node3D) -> void:
	var b := _mesh_bounds_in(tray, tray)
	var body := AnimatableBody3D.new()
	_riding.append(body)
	body.name = "TrayBody"
	body.collision_layer = RIDING_LAYER
	body.collision_mask = 0
	body.sync_to_physics = false
	body.set_meta(InteractionResolver.POINTER_BY_AREA, true)
	for box: AABB in [AABB(b.position, Vector3(b.size.x, minf(TRAY_FLOOR, b.size.y), b.size.z)),
			AABB(Vector3(b.position.x, b.position.y, b.end.z - TRAY_LIP), Vector3(b.size.x, b.size.y, TRAY_LIP))]:
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = box.size.max(Vector3(0.005, 0.005, 0.005))
		col.shape = shape
		col.position = box.get_center()
		body.add_child(col)
	_exempt_from_own_cabinet(body)
	tray.add_child(body)


## The cabinet's machine (the pickable it is in): its riding bodies stop colliding while it is held.
func _watch_held() -> void:
	var n: Node = get_parent()
	while n != null and not n is XRToolsPickable:
		n = n.get_parent()
	if n == null:
		return
	var p := n as XRToolsPickable
	_pickable = p
	_carry_from = p.global_transform
	p.picked_up.connect(func(_by: Variant = null) -> void: _set_riding_solid(false))
	p.dropped.connect(func(_by: Variant = null) -> void: _set_riding_solid(true))
	# held on a ray too: XRToolsFunctionPickup says so by its own pair of signals, and a cabinet carried that way kept its doors
	# and its tray solid, catching and shoving what it was carried past
	p.ray_grabbed.connect(func(_p: Variant = null, _by: Variant = null) -> void: _set_riding_solid(false))
	p.ray_dropped.connect(func(_p: Variant = null) -> void: _set_riding_solid(true))
	set_physics_process(true)


## What lies inside the cabinet as it stood at `was` (its machine's transform then): every cord whose every point is within
## its drawn bounds, every frozen body (not the cabinet's own) whose origin is.
func _collect_carried(was: Transform3D) -> void:
	_carried.clear()
	if _model == null or _pickable == null:
		return
	var box := _mesh_bounds_in(_model, self).grow(0.03)
	var to_me := (was * (_pickable.global_transform.affine_inverse() * global_transform)).affine_inverse()
	for r in get_tree().root.find_children("*", "VerletRope", true, false):
		var pts: PackedVector3Array = r.call("get_points")
		if pts.is_empty():
			continue
		var all_in := true
		for q in pts:
			if not box.has_point(to_me * q):
				all_in = false
				break
		# and inside the cabinet's shape, not only its box (its ends and every fourth point between)
		if all_in:
			for i in range(0, pts.size(), 4) + [pts.size() - 1]:
				if not _enclosed(to_me * pts[i]):
					all_in = false
					break
		if all_in:
			_carried.append(r as Node3D)
	for b in get_tree().root.find_children("*", "RigidBody3D", true, false):
		var body := b as RigidBody3D
		# (not what something holds -- the board in its mount -- nor a plug: its socket or its cord moves it, and one moved
		# while it was still going into its socket was left out of it)
		var held := body is CablePlug or (body is XRToolsPickable and (body as XRToolsPickable).is_picked_up())
		if body.freeze and not held and body != _pickable and not _pickable.is_ancestor_of(body) \
				and not _rides_another_body(body) and box.has_point(to_me * body.global_position) \
				and _enclosed(to_me * body.global_position):
			_carried.append(body)
			print("[Arcade] %s carries %s (frozen inside it as it moved)" % [name, body.name])


## A model with no collision of its own: what of it is deeper than the generic shell's 0.40 behind the middle, as a box for
## each of REAR_BANDS heights, each as deep and as wide as the model's own surface is in that band. One box the model's full
## width and height filled the air behind a sloped or stepped back (the Atomiswave's) solid.
const REAR_BANDS := 12


func _rear_steps(ab: AABB, half: float) -> Array:
	var bands: Array = []
	for i in REAR_BANDS:
		bands.append([INF, INF, -INF])  # rearmost z, x min, x max
	var h := maxf(ab.size.y, 0.001)
	var frame := _model.get_parent() as Node3D
	for n in [_model] + _model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var xf := frame.global_transform.affine_inverse() * mi.global_transform
		# By triangle, each over every band its heights span: by vertex, a flat back panel with corners only at its top and
		# bottom left the bands between them empty, air where the back stands.
		for si in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(si)
			var verts := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
			var idx := arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
			var count := idx.size() if not idx.is_empty() else verts.size()
			for t in range(0, count - 2, 3):
				var a := xf * verts[idx[t] if not idx.is_empty() else t]
				var b := xf * verts[idx[t + 1] if not idx.is_empty() else t + 1]
				var c := xf * verts[idx[t + 2] if not idx.is_empty() else t + 2]
				var zmin := minf(a.z, minf(b.z, c.z))
				if zmin >= -0.40:
					continue
				var b0 := clampi(int((minf(a.y, minf(b.y, c.y)) - ab.position.y) / h * REAR_BANDS), 0, REAR_BANDS - 1)
				var b1 := clampi(int((maxf(a.y, maxf(b.y, c.y)) - ab.position.y) / h * REAR_BANDS), 0, REAR_BANDS - 1)
				for bi in range(b0, b1 + 1):
					var bd: Array = bands[bi]
					bd[0] = minf(bd[0], zmin)
					bd[1] = minf(bd[1], minf(a.x, minf(b.x, c.x)))
					bd[2] = maxf(bd[2], maxf(a.x, maxf(b.x, c.x)))
	var out: Array = []
	for bi in REAR_BANDS:
		var bd: Array = bands[bi]
		if bd[0] == INF:
			continue
		var y0 := ab.position.y + h * bi / REAR_BANDS
		out.append(AABB(Vector3(bd[1], y0, bd[0]), Vector3(maxf(bd[2] - bd[1], 0.01), h / REAR_BANDS, -0.40 - bd[0])))
	if out.is_empty():
		out.append(AABB(Vector3(-ab.size.x * 0.5, 0.0, -half), Vector3(ab.size.x, ab.size.y, half - 0.40)))
	return out


static var _tri_cache := {}


## Whether `at` (this node's frame) is inside the cabinet: what it sees in six directions, along the axes, is the cabinet's own
## shown meshes at least ENCLOSE_HITS times. The box round every mesh alone took in the air of its corners, recesses and
## hidden variants: a frozen thing standing beside the cabinet, under its control panel, was carried off with it.
const ENCLOSE_HITS := 4
const ENCLOSE_REACH := 3.0


func _enclosed(at: Vector3) -> bool:
	if _model == null:
		return false
	var meshes: Array = []
	for n in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh != null and mi.is_visible_in_tree():
			meshes.append(mi)
	var hits := 0
	var misses := 0
	var to_me := global_transform.affine_inverse()
	for dir: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK]:
		var hit := false
		var end := at + dir * ENCLOSE_REACH
		for mi: MeshInstance3D in meshes:
			var local_to := to_me * mi.global_transform
			if not (local_to * mi.get_aabb()).intersects_segment(at, end):
				continue
			var tm := _tri_cache.get(mi.mesh) as TriangleMesh
			if tm == null:
				tm = mi.mesh.generate_triangle_mesh()
				_tri_cache[mi.mesh] = tm
			if tm == null:
				continue
			var inv := local_to.affine_inverse()
			var o := inv * at
			if not tm.intersect_ray(o, (inv.basis * dir).normalized()).is_empty():
				hit = true
				break
		if hit:
			hits += 1
		else:
			misses += 1
			if misses > 6 - ENCLOSE_HITS:
				return false
	return hits >= ENCLOSE_HITS


## True for a body parented under ANOTHER physics body: it already rides that one, the way a poster stuck to the floor,
## a wall or a television does (SurfaceStick reparents it onto what it stuck to, frozen, 2 mm out). Such a body is not in
## this cabinet whatever its bounds say: taking it swept every floor and wall poster under a spawned cabinet along with it
## (v0.14.0, "spawning a cabinet deletes my posters").
func _rides_another_body(body: Node) -> bool:
	var p := body.get_parent()
	while p != null:
		if p is CollisionObject3D:
			return true
		p = p.get_parent()
	return false


## Whenever the machine moves -- carried in a hand or on the desktop, stood on the floor, pushed -- what is inside it moves
## the same, from the frame it starts moving until it has stood still CARRY_SETTLE frames.
func _physics_process(_delta: float) -> void:
	if _pickable == null:
		return
	var now := _pickable.global_transform
	var move := now * _carry_from.affine_inverse()
	var moved := move.origin.length() > CARRY_MOVE or move.basis.get_rotation_quaternion().get_angle() > CARRY_MOVE
	if moved:
		# collected as it starts moving, and again every CARRY_SETTLE frames it goes on moving: a cabinet carried from the moment
		# it was spawned never stood still, and its cords, laid as it was carried, were left trailing back to where it had been
		_since_collect += 1
		if _still >= CARRY_SETTLE or _since_collect >= CARRY_SETTLE:
			_collect_carried(_carry_from)
			_since_collect = 0
		_still = 0
		# what rides with this machine whatever it was doing when it moved (its converter, frozen in it: a cabinet carried from
		# the moment it was spawned never stood still long enough to collect it)
		for c in get_tree().get_nodes_in_group(NaomiHookup.CONV_GROUP):
			var b := c as RigidBody3D
			# (has_meta first: get_meta(key, null) logs an error for a missing key, Godot taking a null default as none, and a
			# converter in a mount or once taken by a hand has no such meta: one error a tick for each, while any cabinet moved)
			if b != null and b.freeze and b.has_meta(NaomiHookup.RIDE_META) and b.get_meta(NaomiHookup.RIDE_META) == _pickable \
					and not _carried.has(b):
				b.global_transform = move * b.global_transform
		for n in _carried:
			if not is_instance_valid(n):
				continue
			if n is RigidBody3D:
				n.global_transform = move * n.global_transform
			else:
				var pts: PackedVector3Array = n.call("get_points")
				for i in pts.size():
					pts[i] = move * pts[i]
				n.call("restore_points", pts)
	elif _still < CARRY_SETTLE:
		_still += 1
		if _still == CARRY_SETTLE:
			_carried.clear()
	_carry_from = now


func _set_riding_solid(solid: bool) -> void:
	for b in _riding:
		if is_instance_valid(b):
			b.collision_layer = RIDING_LAYER if solid else 0


## A door's solid part: a box over its bounds that swings with it (a body that moves with its pivot), so a cord lies
## against a shut door rather than through it. On the World layer the cords collide with; the desktop pointer sees past
## it (InteractionResolver.POINTER_BY_AREA) to the door's own grab.
func _door_body(pivot: Node3D, bounds: AABB) -> void:
	var body := AnimatableBody3D.new()
	_riding.append(body)
	body.name = "DoorBody"
	body.collision_layer = RIDING_LAYER
	body.collision_mask = 0
	body.sync_to_physics = false
	body.set_meta(InteractionResolver.POINTER_BY_AREA, true)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = bounds.size.max(Vector3(0.005, 0.005, 0.005))
	col.shape = shape
	col.position = bounds.get_center()
	body.add_child(col)
	_exempt_from_own_cabinet(body)
	pivot.add_child(body)


## A door's or tray's body is a CHILD of the cabinet's own RigidBody3D, on the World layer its mask takes, and Godot
## does not exempt a body from its own descendants: every cabinet with one pushed against its own doors for ever and
## flew about the room (1 kg, up to 14 m/s and 26 rad/s, measured in the Starlight Arcade 2026-11-13), dragging its
## cords awake with it -- 11 fps on a Quest. Cords and other objects still meet the part; the cabinet does not.
func _exempt_from_own_cabinet(body: PhysicsBody3D) -> void:
	body.tree_entered.connect(_exempt_now.bind(body))


func _exempt_now(body: PhysicsBody3D) -> void:
	var up := body.get_parent()
	while up != null and not up is PhysicsBody3D:
		up = up.get_parent()
	if up == null:
		push_warning("[ArcadeModel] %s has no cabinet body above it to exempt" % body.name)
		return
	body.add_collision_exception_with(up as PhysicsBody3D)


## The cabinet's ends of the board's cords, at the model's leads (NaomiHookup reads them): the monitor's VGA and the
## amplifier's phono jacks in, the I/O board's JVS socket (a USB-B), the supply's power lead and, in a JAMMA cabinet,
## the JAMMA harness. Each takes its plug along -Z.
func _build_leads() -> void:
	var rows := [["VgaLead", NaomiHookup.CAB_VGA, "res://Scripts/Objects/cables/vga_port.gd", "vga_plug", RcaPort.Direction.IN, RcaPort.Channel.VIDEO],
		["AudioLeadL", NaomiHookup.CAB_AUDIO_L, "res://Scripts/Objects/cables/rca_port.gd", Connectors.PHONO, RcaPort.Direction.IN, RcaPort.Channel.AUDIO_L],
		["AudioLeadR", NaomiHookup.CAB_AUDIO_R, "res://Scripts/Objects/cables/rca_port.gd", Connectors.PHONO, RcaPort.Direction.IN, RcaPort.Channel.AUDIO_R],
		["JvsLead", NaomiHookup.CAB_JVS, "res://Scripts/Objects/cables/port.gd", NaomiHookup.USB_B, -1, -1],
		["BoardPowerLead", NaomiHookup.CAB_POWER, "res://Scripts/Objects/cables/port.gd", NaomiHookup.NAOMI_POWER, -1, -1],
		["JammaLead", NaomiHookup.CAB_JAMMA, "res://Scripts/Objects/cables/jamma_port.gd", "jamma_plug", RcaPort.Direction.IN, -1]]
	# A JAMMA cabinet has no I/O board: a NAOMI's JVS goes to a JVS-to-JAMMA converter on the harness instead.
	var jamma := _part("JammaLead") != null
	for r: Array in rows:
		var at := _part(str(r[0]))
		if at == null or (jamma and str(r[0]) == "JvsLead"):
			continue
		var captive := captive_leads.has(str(r[0]))
		if str(r[0]) == "JvsLead" and not captive:
			at = _io_board(at)
		var port := NaomiHookup.make_port(str(r[1]), str(r[2]), str(r[3]), int(r[4]), int(r[5]))
		if port is RcaPort:
			# The amplifier's phono inputs are the game's own jack (RcaJack, white or red by channel), in place of the
			# model's stand-in blocks; the VGA and JAMMA sockets stay the model's.
			var phono := str(r[3]) == Connectors.PHONO
			if phono:
				# As rca_port.tscn has it: the jack's face 10 mm behind the port, its socket out along +Z.
				var jack := (load(RCA_JACK_SCENE) as PackedScene).instantiate() as Node3D
				jack.position = Vector3(0.0, 0.0, -0.01002)
				port.add_child(jack)
			port.set("show_jack", phono)
		if captive:
			port.set_meta(NaomiHookup.CAPTIVE_META, true)
			port.has_picked_up.connect(_captive_seated.bind(port))
		# The supply's second lead, for a GD-ROM drive, beside the board's.
		if str(r[0]) == "BoardPowerLead":
			var dp := NaomiHookup.make_port(NaomiGdRom.CAB_DRIVE_POWER, "res://Scripts/Objects/cables/port.gd", NaomiHookup.NAOMI_POWER)
			add_child(dp)
			# Where the model has it (DrivePowerLead: the NAOMI Universal's supply has both leads on its back face), facing as the
			# board's lead does; else 5 cm beside the board's, in the cabinet's frame, not the world's: one built already turned
			# (a save restoring it) had this socket turned by the cabinet's own heading.
			var dlead := _part("DrivePowerLead")
			var dfacing := _lead_facing(str(r[0]), at.global_position)
			dp.global_transform = Transform3D(dfacing, dlead.global_position) if dlead != null 				else Transform3D(global_basis, at.global_position + global_basis * Vector3(0.05, 0.0, 0.0))
		if at.name == "JvsInAnchor":
			at.add_child(port)
			# Out of the mouth on the board's -Z edge (_io_board), as the converter's USB-B is turned.
			port.basis = Basis(Vector3.UP, PI)
		else:
			add_child(port)
			var facing := _lead_facing(str(r[0]), at.global_position)
			var spot := at.global_position
			if captive:
				# A cabinet's own cord comes out of a grommet: its socket sits ON the surface the plug would go into (the base's
				# ceiling), not where the marker floats a few centimetres short of it, which left the cord's end in the air.
				# From a little in front of the marker: one placed ON the wall's inner face (the TMNT cabinets' JammaLead) cast
				# from there missed that face and found the wall's OUTER one, and the cord's end showed through the cabinet's
				# side, in its art (the owner, 2026-12-08).
				var face: Variant = _surface_along(spot + facing.z.normalized() * 0.01, -facing.z, CAPTIVE_REACH + 0.01)
				if face != null:
					spot = face as Vector3
				else:
					# Nothing straight behind it (a marker over the board, in the bay's middle): the nearest of the cabinet's
					# walls round it, up, left, right or back, and the socket on it facing out of it, so the cord comes out of
					# the wall as the NAOMI Universal's do (the owner, 2026-11-17: "make the vga cord just 'attached' to the
					# wall like how the universal cabinet does it for the other cabinets").
					var best: Variant = null
					var best_dir := Vector3.ZERO
					for d: Vector3 in [global_basis.y, -global_basis.x, global_basis.x, -global_basis.z]:
						var hit: Variant = _surface_along(spot, d, CAPTIVE_WALL_REACH)
						if hit != null and (best == null or spot.distance_to(hit) < spot.distance_to(best)):
							best = hit
							best_dir = d.normalized()
					if best != null:
						spot = best as Vector3
						var z := -best_dir
						var up := global_basis.y if absf(z.dot(global_basis.y)) < 0.95 else -global_basis.z
						var x := up.cross(z).normalized()
						facing = Basis(x, z.cross(x), z)
			port.global_transform = Transform3D(facing, spot)
	_build_board_edge()


## A board that is part of the model: a JAMMA socket on its edge connector (JammaEdge), the harness's plug coming onto it from
## JammaEdgeAim (else from above), its long side (the plug's X) along the comb, which runs front to back on a board standing on
## a side wall (the cabinet's Z), so the plug's 134 mm lie along the 28 contacts.
func _build_board_edge() -> void:
	var edge := _part("JammaEdge")
	if not builtin_board or edge == null:
		return
	var port := NaomiHookup.make_port(NaomiHookup.BOARD_JAMMA_EDGE, "res://Scripts/Objects/cables/jamma_port.gd", "jamma_plug",
		RcaPort.Direction.IN, -1)
	add_child(port)
	var aim := _part("JammaEdgeAim")
	var z := (aim.global_position - edge.global_position).normalized() if aim != null else global_basis.y.normalized()
	var along := global_basis.z.normalized()
	var x := (along - z * along.dot(z)).normalized()
	port.global_transform = Transform3D(Basis(x, z.cross(x), z), edge.global_position)
	# Pulled out, the board takes the socket and the harness's plug in it along (BoardEdgeFollow).
	BoardEdgeFollow.attach(self, port)


## The cabinet end of one of its own cords seated: out of sight in the grommet, and fixed there (neither it nor the
## socket can be taken from). A save brings the cord back seated, and this hides it again.
func _captive_seated(what: Node3D, port: Port) -> void:
	if what == null:
		return
	# The plug sinks into the surface by its own length, so its cord comes out AT the grommet: seated at the surface, its
	# hidden body hung below it and the cord began that far down in the air (50 mm for the VGA plug). Once per socket: a
	# save brings the plug back seated and calls this again.
	# Where the cord leaves the plug (RcaPlug.cable_anchor) is put on the grommet itself: a plug whose cord leaves its side
	# (the JAMMA plug's, 55 mm off its middle) sunk by its length had its cord go into the wall 6 cm from the grommet,
	# and a JAMMA harness rose to it from the board (the owner, 2026-12-08: "make the wire come out the right place").
	if not port.has_meta(&"captive_sunk"):
		port.set_meta(&"captive_sunk", 0.0)
		# Measured from where the plug IS in its socket: taken at once, a lead moved across from another cabinet (a morph)
		# was still where that cabinet had it, and its cord went into the wall 10 cm off the grommet.
		for i in 2:
			await get_tree().physics_frame
			if not is_instance_valid(what) or not is_instance_valid(port):
				return
		var anchor: Variant = what.get("cable_anchor")
		var shift := Vector3.ZERO
		if anchor is Vector3 and (anchor as Vector3) != Vector3.ZERO:
			# Turned first so the cord leaves the plug straight out of the wall (the socket's +Z): the plug's body then lies
			# in the wall behind the grommet, not beside it in the cabinet, where its hidden shadow still fell.
			var grommet := port.global_position
			# Kept in the cabinet's frame: a cabinet just rebuilt (a morph) still settles on the floor while this runs.
			if not port.has_meta(&"captive_grommet"):
				port.set_meta(&"captive_grommet", global_transform.affine_inverse() * grommet)
				port.set_meta(&"captive_aim", global_basis.inverse() * port.global_basis.z.normalized())
			var center := what.global_position
			var out_dir := what.global_basis * (anchor as Vector3)
			var aim := port.global_basis.z.normalized()
			if out_dir.length() > 0.0001 and absf(out_dir.normalized().dot(aim)) < 0.9999:
				var turn := Basis(Quaternion(out_dir.normalized(), aim))
				port.global_transform = Transform3D(turn * port.global_basis, center + turn * (port.global_position - center))
				what.global_transform = Transform3D(turn * what.global_basis, center)
			shift = grommet - what.global_transform * (anchor as Vector3)
		else:
			shift = -port.global_basis.z.normalized() * maxf(_mesh_bounds_in(what, port).end.z, 0.0)
		port.set_meta(&"captive_sunk", shift.length())
		port.global_position += shift
		what.global_position += shift
		# Then checked where the cord really ends once the plug has settled in the moved socket, and set right: its end is
		# just behind the inner face of the wall at the grommet. Measured once, it ended 19 mm into the wall, and on a
		# cabinet side that thin the cord's end showed through the outside, in the side art (the owner, 2026-12-08: "it
		# should just come out wall of that inner area").
		if anchor is Vector3 and (anchor as Vector3) != Vector3.ZERO and port.has_meta(&"captive_grommet"):
			for k in 4:
				for i in 2:
					await get_tree().physics_frame
					if not is_instance_valid(what) or not is_instance_valid(port):
						return
				var target := global_transform * (port.get_meta(&"captive_grommet") as Vector3) 					- (global_basis * (port.get_meta(&"captive_aim") as Vector3)).normalized() * CAPTIVE_CORD_INSET
				var miss := target - what.global_transform * (anchor as Vector3)
				if miss.length() < 0.0005:
					break
				port.global_position += miss
				what.global_position += miss
	for m in what.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).visible = false
	if what is XRToolsPickable:
		(what as XRToolsPickable).enabled = false
	port.enabled = false


## How far behind the wall's inner face a captive lead's cord ends: out of sight in the grommet, well short of the wall's far
## face (a cabinet side is 15-19 mm).
const CAPTIVE_CORD_INSET := 0.002


## The first of the model's own surfaces from `from` along `dir` (world), within `reach` metres; null when none.
func _surface_along(from: Vector3, dir: Vector3, reach: float) -> Variant:
	var best: Variant = null
	for at in _model_hits(from, from + dir.normalized() * reach):
		if best == null or at.distance_to(from) < (best as Vector3).distance_to(from):
			best = at
	return best


## Where the segment `from`-`to` (world) meets each of the model's visible meshes (not those under `skip`), in world space:
## each mesh's first hit.
func _model_hits(from: Vector3, to: Vector3, skip: Node = null) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for n in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or (skip != null and skip.is_ancestor_of(mi)):
			continue
		var inv := mi.global_transform.affine_inverse()
		var a := inv * from
		var b := inv * to
		if not mi.mesh.get_aabb().intersects_segment(a, b):
			continue
		var tri := mi.mesh.generate_triangle_mesh()
		var hit := tri.intersect_segment(a, b) if tri != null else {}
		if not hit.is_empty():
			out.append(mi.global_transform * (hit["position"] as Vector3))
	return out


## A lead's socket takes its plug along -Z: from the front, or, when the model has a `<lead>Aim` marker, from there.
func _lead_facing(lead: String, at: Vector3) -> Basis:
	var aim := _part(lead + "Aim")
	if aim == null or aim.global_position.is_equal_approx(at):
		# The cabinet's front, not the world's (one built already turned faced the world's).
		return global_basis.orthonormalized()
	var z := (aim.global_position - at).normalized()
	var up := Vector3.UP if absf(z.dot(Vector3.UP)) < 0.95 else Vector3.BACK
	var x := up.cross(z).normalized()
	return Basis(x, z.cross(x), z)


## The model's doors besides the board's (<Name>DoorPivot): each hangs on a hinge of its own a hand takes it by, swinging
## about +Y toward the player to `door_open_deg` (the hinge on the door's left edge opens it at negative angles, on its
## right edge at positive). A VRHinge, so a save keeps how far open it is.
func _build_doors() -> void:
	var pivots: Array[Node] = _model.find_children("*DoorPivot", "Node3D", true, false)
	pivots.append_array(_model.find_children("*HatchPivot", "Node3D", true, false))
	for pivot_node in pivots:
		var door := pivot_node as Node3D
		if door.name == "BoardDoorPivot" or not is_ancestor_of(door):
			continue
		var door_name := str(door.name).trim_suffix("Pivot")
		var hatch := door_name.ends_with("Hatch")
		var m := Node3D.new()
		m.name = door_name + "Hinge"
		add_child(m)
		var mb := _mesh_bounds_in(door, self)
		# Hinged on its right edge (its middle left of the pivot): opening is +Y; on its left, -Y.
		var right_edge := mb.get_center().x < to_local(door.global_position).x
		var axis := Node3D.new()
		axis.name = "DoorAxis"
		m.add_child(axis)
		var hx := Vector3(0, 1, 0) if right_edge else Vector3(0, -1, 0)
		var axis_basis := Basis(hx, Vector3(-hx.y, 0, 0), Vector3(0, 0, 1))
		if hatch:
			# A hatch drops open about the cabinet's X, its top swinging away from the cabinet: on the back (-Z) about -X.
			var back := to_local(door.global_position).z < 0.0
			axis_basis = Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)) if back else Basis.IDENTITY
		var line := _part(door_name + "Axis")
		if line != null:
			# A door on a leaning face: its hinge is the line from its pivot to <Name>DoorAxis, and it swings out, its middle moving
			# away from the cabinet's (toward the front for a door on the front).
			var pv := to_local(door.global_position)
			var ax := (to_local(line.global_position) - pv).normalized()
			var mid := mb.get_center()
			if ax.cross(mid - pv).z * signf(mid.z) < 0.0:
				ax = -ax
			var side := ax.cross(Vector3.UP if absf(ax.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT).normalized()
			axis_basis = Basis(ax, side, ax.cross(side).normalized())
		axis.global_transform = Transform3D(global_basis * axis_basis, door.global_position)
		var turn := Node3D.new()
		turn.name = "DoorPivot"
		axis.add_child(turn)
		door.reparent(turn, true)
		var db := _mesh_bounds_in(door, turn)
		var grab := Area3D.new()
		grab.name = door_name + "Grab"
		grab.set_script(load(SCRIPT_HINGE))
		grab.collision_layer = 0
		grab.collision_mask = 0
		grab.set("engage_radius", 0.12)
		grab.set("target", turn)
		grab.set("min_deg", 0.0)
		grab.set("max_deg", door_open_deg)
		grab.set("grip_engages", true)
		grab.set("box_engages", true)
		turn.add_child(grab)
		_door_body(turn, db)
		grab.position = db.get_center()
		# The grab box is the door's bounds less its return cups' mouths: on the pointer's layer, it stood in front of a coin
		# lying in a cup, and the pointer took the door (the owner, 2026-12-08: "the open glyph is appearing so it seems that
		# is clouding over it"). A ray into a cup goes on to what lies there.
		var grab_box := AABB(db.position, db.size.max(Vector3(0.03, 0.03, 0.03)))
		var pieces: Array[AABB] = [grab_box]
		# (the cups' markers stand on the model's root, not under their door, or have gone into their coin doors' modules:
		# every one in the cabinet within the door's bounds)
		for cup in find_children("ReturnCup*", "Node3D", true, false):
			var at := turn.to_local((cup as Node3D).global_position)
			if not grab_box.grow(0.02).has_point(at):
				continue
			var mouth := AABB(Vector3(at.x - CUP_MOUTH.x * 0.5, at.y - 0.005, at.z - CUP_MOUTH.z),
				Vector3(CUP_MOUTH.x, CUP_MOUTH.y, grab_box.end.z + 0.05 - (at.z - CUP_MOUTH.z)))
			var next: Array[AABB] = []
			for pc in pieces:
				next.append_array(_carve(pc, mouth))
			pieces = next
		for pc in pieces:
			if pc.size.x < 0.002 or pc.size.y < 0.002 or pc.size.z < 0.002:
				continue
			var col := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = pc.size
			col.shape = shape
			col.position = pc.get_center() - db.get_center()
			grab.add_child(col)


## Each coin door's module (its slot, its return button and cup) onto the door it is set in, so it swings out with the door; and
## its slot takes no coin while that door stands open (the owner, 2026-12-08: "the coin slot should move with the door and you
## shouldn't be able to put a coin in when it's open"). Built on the cabinet, it stayed in the doorway with the door open, the
## coin glyph floating in the hole. The door is the one whose meshes hold the slot.
func _coins_ride_doors() -> void:
	var turns: Array[Node] = find_children("DoorPivot", "Node3D", true, false)
	for n: int in _coin_modules:
		var m := _coin_modules[n] as Node3D
		var slot := m.find_child("CoinSlot", false, false) as Node3D if m != null else null
		if slot == null:
			continue
		for t: Node in turns:
			var turn := t as Node3D
			if turn.is_ancestor_of(m):
				break
			if not _mesh_bounds_in(turn, turn).grow(0.03).has_point(turn.to_local(slot.global_position)):
				continue
			m.reparent(turn, true)
			var grab: Node = null
			for c in turn.get_children():
				if c.has_signal("rotation_changed"):
					grab = c
			if grab != null and m.has_method("set_door_shut"):
				grab.connect("rotation_changed", func(deg: float) -> void: m.call("set_door_shut", absf(deg) < DOOR_SHUT_DEG))
				m.call("set_door_shut", absf(float(grab.call("get_rotation_deg"))) < DOOR_SHUT_DEG)
			break


## How far a coin door may stand open and still be shut, for its slot.
const DOOR_SHUT_DEG := 2.0


## A return cup's mouth, across, up from its floor and back from its floor's middle: what is cut out of its door's grab box.
const CUP_MOUTH := Vector3(0.07, 0.07, 0.04)


## `box` less `hole`: up to six boxes, none overlapping, the parts of `box` outside `hole`.
static func _carve(box: AABB, hole: AABB) -> Array[AABB]:
	if not box.intersects(hole):
		return [box]
	var out: Array[AABB] = []
	var b := box
	var cut := box.intersection(hole)
	if cut.position.y > b.position.y:
		out.append(AABB(b.position, Vector3(b.size.x, cut.position.y - b.position.y, b.size.z)))
	if cut.end.y < b.end.y:
		out.append(AABB(Vector3(b.position.x, cut.end.y, b.position.z), Vector3(b.size.x, b.end.y - cut.end.y, b.size.z)))
	if cut.position.x > b.position.x:
		out.append(AABB(Vector3(b.position.x, cut.position.y, b.position.z), Vector3(cut.position.x - b.position.x, cut.size.y, b.size.z)))
	if cut.end.x < b.end.x:
		out.append(AABB(Vector3(cut.end.x, cut.position.y, b.position.z), Vector3(b.end.x - cut.end.x, cut.size.y, b.size.z)))
	if cut.position.z > b.position.z:
		out.append(AABB(Vector3(cut.position.x, cut.position.y, b.position.z), Vector3(cut.size.x, cut.size.y, cut.position.z - b.position.z)))
	if cut.end.z < b.end.z:
		out.append(AABB(Vector3(cut.position.x, cut.position.y, cut.end.z), Vector3(cut.size.x, cut.size.y, b.end.z - cut.end.z)))
	return out


## A NAOMI GD-ROM drive's place, at the model's GdDriveAnchor (its origin on the floor under the drive's body, its
## sockets toward -X): a snap zone that takes the drive, so it stands there and rides with the cabinet. A mod zone,
## so a save records the drive in it (ScenePersistence._attachment_field).
func _build_drive_mount() -> void:
	var at := _part("GdDriveAnchor")
	if at == null:
		return
	var zone := (load("res://addons/godot-xr-tools/objects/snap_zone.tscn") as PackedScene).instantiate() as XRToolsSnapZone
	zone.name = "GdDriveMount"
	zone.snap_require = NaomiGdDrive.GROUP
	zone.grab_distance = 0.12
	zone.add_to_group(ScenePersistence.MOD_ZONE_GROUP)
	add_child(zone)
	zone.global_transform = Transform3D(at.global_basis.orthonormalized(), at.global_position)


## A JAMMA cabinet's JVS-to-JAMMA converter's place (the owner, 2026-11-17: "make it snap in like the gd rom drive"): a snap zone
## that takes one (ConverterMount), as the GD-ROM drive's, so a converter in it goes and is saved with the cabinet. At the model's
## ConverterAnchor (its origin on the floor under the board, +Y up, +Z out of the cabinet's front), else on the floor straight
## under the board, found down the model's own meshes. A cabinet without a JAMMA harness has none.
func _build_converter_mount() -> void:
	# A board that is part of the model is a JAMMA board: no NAOMI goes in, so no converter either.
	if _part("JammaLead") == null or builtin_board:
		return
	var xf: Transform3D
	var at := _part("ConverterAnchor")
	if at != null:
		xf = Transform3D(at.global_basis.orthonormalized(), at.global_position)
	else:
		var board := _part("BoardAnchor")
		if board == null:
			return
		var up := global_basis.y.normalized()
		var floor_at: Variant = _surface_along(board.global_position - up * 0.03, -up, 0.8)
		if floor_at == null:
			return
		xf = Transform3D(global_basis.orthonormalized(), (floor_at as Vector3) + up * 0.001)
	var zone := (load("res://addons/godot-xr-tools/objects/snap_zone.tscn") as PackedScene).instantiate() as XRToolsSnapZone
	zone.name = CONVERTER_MOUNT
	zone.snap_require = NaomiHookup.CONV_GROUP
	zone.grab_distance = 0.10
	zone.add_to_group(ScenePersistence.MOD_ZONE_GROUP)
	add_child(zone)
	zone.global_transform = xf


const CONVERTER_MOUNT := "ConverterMount"


## A JVS cabinet's I/O board (837-13551) at its JvsLead: a stand-in board (a mod dresses it, ArcadeBayShells kind
## "jvs_io_board"), placed so its USB-B (its JvsInAnchor) is where the model says the lead is. Returns that marker,
## where the cabinet's JVS socket goes.
func _io_board(lead: Node3D) -> Node3D:
	var io := Node3D.new()
	io.name = "IoBoard"
	add_child(io)
	var pcb := MeshInstance3D.new()
	pcb.name = "IoBoardPcb"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.155, 0.0016, 0.092)
	pcb.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.13, 0.41, 0.24)
	pcb.material_override = mat
	io.add_child(pcb)
	pcb.position = Vector3(0, 0.0118, 0)
	var anchor := Marker3D.new()
	anchor.name = "JvsInAnchor"
	io.add_child(anchor)
	anchor.position = Vector3(-0.064, 0.018, -0.046)
	ArcadeBayShells.dress(io, "jvs_io_board", Vector3(0.155, 0.024, 0.098))
	# Its USB-B's mouth is on the board's -Z edge: turned so the mouth faces where the plug comes from (the model's
	# JvsLeadAim, else the cabinet's front), as every lead's socket faces. Unturned, the plug went in from behind the
	# receptacle, across the board.
	io.global_basis = _lead_facing("JvsLead", lead.global_position) * Basis(Vector3.UP, PI)
	io.global_position += lead.global_position - anchor.global_position
	return anchor


## A part of the model that may have been moved with a door out of the model (_build_doors): looked for in the whole cabinet.
func _door_part(part_name: String) -> Node3D:
	var own := _part(part_name)
	if own != null:
		return own
	var root := get_parent() if get_parent() != null else self
	if not variant.is_empty():
		var v := root.find_child(variant + "_" + part_name, true, false) as Node3D
		if v != null:
			return v
	return root.find_child(part_name, true, false) as Node3D


func _part(part_name: String) -> Node3D:
	if not variant.is_empty():
		var own := _model.find_child(variant + "_" + part_name, true, false) as Node3D
		if own != null:
			return own
	return _model.find_child(part_name, true, false) as Node3D


## A module of `script`, at this node's origin (the cabinet's frame), holding the parts moved into it.
func _module(module_name: String, script: String, p: int = -1) -> Node3D:
	var m := Node3D.new()
	m.name = module_name
	m.set_script(load(script))
	if p >= 0:
		m.set("player", p)
	add_child(m)
	return m


func _move(part: Node3D, into: Node3D, new_name: String) -> Node3D:
	if part == null:
		return null
	part.reparent(into, true)
	part.name = new_name
	return part


## The model's stick pivot is Y-up; ArcadeControlModule leans a StickPivot whose shaft is +Z (about Y for left and right,
## which spun a Y-up stick on its shaft). A StickFrame on the deck (+Z its up, +Y toward the back) at the pivot carries a
## new StickPivot at identity, the stick's meshes moved under it where they stand.
func _upright_stick(m: Node3D, pivot: Node3D, deck: Transform3D) -> Node3D:
	pivot.name = "StickModel"
	var frame := Node3D.new()
	frame.name = "StickFrame"
	m.add_child(frame)
	frame.transform = Transform3D(deck.basis, pivot.position)
	var lean := Node3D.new()
	lean.name = "StickPivot"
	frame.add_child(lean)
	for c: Node in pivot.get_children():
		c.reparent(lean, true)
	m.remove_child(pivot)
	pivot.queue_free()
	return lean


func _build_screen(root: Node) -> void:
	var glass := _part("Screen")
	if glass == null:
		return
	var m := _module("Screen", SCRIPT_SCREEN)
	m.set("glass_size", glass_size)
	_move(glass, m, "CabinetScreen")
	if root != null:
		var gb := _mesh_bounds_in(glass, self)
		root.set("screen_front_z", gb.end.z)


func _build_panel(n: int) -> void:
	var stick := _part("Stick%dPivot" % n)
	var start := _part("Start%dPivot" % n)
	if stick == null and start == null and _part("P%dButton1Pivot" % n) == null:
		return
	var m := _module("PanelP%d" % n, SCRIPT_CONTROL, n - 1)
	var parts: Array[Node3D] = []
	if stick != null:
		parts.append(_move(stick, m, "StickPivot"))
	for k in range(1, buttons + 1):
		var cap := _part("P%dButton%dPivot" % [n, k])
		if cap != null:
			parts.append(_move(cap, m, "Btn%d" % k))
	if start != null:
		parts.append(_move(start, m, "Start"))
	# The whole panel is one thing to take hold of: a box round its controls.
	var box := AABB()
	var first := true
	for p: Node3D in parts:
		var b := _mesh_bounds_in(p, m)
		if b.size == Vector3.ZERO:
			b = AABB(p.position, Vector3.ZERO)
		box = b if first else box.merge(b)
		first = false
	# The deck: its plane under the controls, from rays straight down onto the cabinet's own surfaces (the caps' bottoms
	# are under it). A panel can slope (the NAOMI Universal's does, in its meshes, not in its nodes).
	var deck := _deck_frame(m, box)
	var host := get_parent() as Node3D
	if host != null:
		# The deck and its controls' footprint, in the machine's frame, for the shell's boxes (_tilt_shell).
		var to_host := host.global_transform.affine_inverse() * m.global_transform
		_decks.append([to_host * deck, to_host * box])
	# A cap sinks into the deck, along the deck's own up.
	var press := deck.basis.z * -ArcadeControlModule.CAP_PRESS * 0.5
	for p: Node3D in parts:
		if p.name != &"StickPivot":
			p.set_meta(&"press_offset", press)
	if stick != null:
		parts[0] = _upright_stick(m, stick, deck)
	# The panel's colour, for its glow and its "1P": the first cap's.
	var tint: Variant = _part_color(parts[1] if parts.size() > 1 else parts[0])
	if tint != null:
		m.set_meta(&"player_color", tint)
	# The glow lies round the stick and the buttons only (not START), a little clear of them.
	var lit := AABB()
	var lit_first := true
	for p: Node3D in parts:
		if p.name == &"Start":
			continue
		var b := _mesh_bounds_in(p, m)
		if b.size == Vector3.ZERO:
			continue
		lit = b if lit_first else lit.merge(b)
		lit_first = false
	box = box.grow(0.03)
	var grip := Area3D.new()
	grip.name = "PanelGrip"
	grip.set_script(load(SCRIPT_GRIP))
	grip.collision_layer = 0
	grip.collision_mask = 0
	grip.set("panel_size", Vector2(box.size.x, box.size.z))
	if not lit_first:
		# The stick and the buttons laid onto the deck, in the grip's XY.
		var on_deck := deck.affine_inverse() * lit
		grip.set_meta(&"glow_rect", Rect2(on_deck.position.x, on_deck.position.y, on_deck.size.x, on_deck.size.y).grow(GLOW_CLEAR))
	# The grip's plane (its XY, facing +Z) lies on the deck: +Z is the deck's up, +Y toward its back. Its glow lies
	# on the deck under the caps; its box stands round the controls as before.
	grip.transform = deck
	m.add_child(grip)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(box.size.x, box.size.z, maxf(box.size.y, 0.06))
	col.shape = shape
	col.position = deck.affine_inverse() * box.get_center()
	grip.add_child(col)


## Each panel's deck ([its frame, its controls' box], in the machine's frame), as _build_panel found it.
var _decks: Array = []
## How far round its controls a deck reaches, across and front to back, for which of the shell's boxes it tops.
const DECK_REACH := Vector2(0.10, 0.25)


## The deck's slope in the cabinet's collision (the owner, 2026-12-08: "get the collision of the play deck to follow the
## tilt"): a shell box under a deck that its plane runs through (the boxes are level, made from the mesh, and a sloping
## deck's stood as a level slab at its highest, the front of the deck in the air) is cut along the plane, the part over it
## thrown away; the rest is a convex piece, following the deck. Every other box stays a box. Only for `solid_boxes` (convex
## `solid_hulls` follow the surfaces already).
func _tilt_shell() -> void:
	var host := get_parent()
	if host == null or _decks.is_empty() or not host.has_meta(RetroSystemModelArcadeCabinet.SHELL_BOXES_META):
		return
	var boxes: Array = host.get_meta(RetroSystemModelArcadeCabinet.SHELL_BOXES_META)
	var kept: Array[AABB] = []
	var cut: Array[PackedVector3Array] = []
	for bx: AABB in boxes:
		var piece := PackedVector3Array()
		for d: Array in _decks:
			var frame := d[0] as Transform3D
			var reach := (d[1] as AABB).grow(0.0)
			reach.position -= Vector3(DECK_REACH.x, 0.0, DECK_REACH.y)
			reach.size += Vector3(DECK_REACH.x, 0.0, DECK_REACH.y) * 2.0
			var c := bx.get_center()
			if c.x < reach.position.x or c.x > reach.end.x or c.z < reach.position.z or c.z > reach.end.z:
				continue
			piece = clip_box(bx, Plane(frame.basis.z.normalized(), frame.origin))
			if not piece.is_empty():
				break
		if piece.is_empty():
			kept.append(bx)
		else:
			cut.append(piece)
	if cut.is_empty():
		return
	print("[ArcadeCabinet] %d of the shell's boxes cut to the deck's slope" % cut.size())
	host.set_meta(RetroSystemModelArcadeCabinet.SHELL_BOXES_META, kept)
	host.set_meta(RetroSystemModelArcadeCabinet.SHELL_HULLS_META, cut)


## The part of `bx` under `plane` (its normal up) as a convex cloud: the box's corners under it and where its edges cross it.
## Empty when the plane does not run through the box (all of it is under, or all over).
static func clip_box(bx: AABB, plane: Plane) -> PackedVector3Array:
	var corners: Array[Vector3] = []
	for i in 8:
		corners.append(bx.get_endpoint(i))
	var under := 0
	for c in corners:
		if plane.distance_to(c) <= 0.0:
			under += 1
	if under == 0 or under == 8:
		return PackedVector3Array()
	var out := PackedVector3Array()
	for c in corners:
		if plane.distance_to(c) <= 0.0:
			out.append(c)
	for i in 8:
		for j in range(i + 1, 8):
			var a := corners[i]
			var b := corners[j]
			# an edge: two corners that differ along one axis
			var diff := (b - a).abs()
			if int(diff.x > 1e-6) + int(diff.y > 1e-6) + int(diff.z > 1e-6) != 1:
				continue
			var da := plane.distance_to(a)
			var db := plane.distance_to(b)
			if (da < 0.0 and db > 0.0) or (da > 0.0 and db < 0.0):
				out.append(a.lerp(b, da / (da - db)))
	return out


## The deck under a panel's controls, in `m`'s frame: its origin on the deck under the middle of `box`, +Z the deck's up,
## +X across (as `m`'s +X), +Y toward the back. Four rays down round the middle (a quarter of the box each way) give its
## slope; a panel where fewer than three land is level, at the bottom of `box` when none does.
func _deck_frame(m: Node3D, box: AABB) -> Transform3D:
	var c := box.get_center()
	var dx := box.size.x * 0.25
	var dz := box.size.z * 0.25
	var mid: Variant = _deck_point(m, box, c.x, c.z)
	var l: Variant = _deck_point(m, box, c.x - dx, c.z)
	var r: Variant = _deck_point(m, box, c.x + dx, c.z)
	var f: Variant = _deck_point(m, box, c.x, c.z + dz)
	var k: Variant = _deck_point(m, box, c.x, c.z - dz)
	var up := Vector3.UP
	if l != null and r != null and f != null and k != null:
		up = ((r as Vector3) - (l as Vector3)).cross((k as Vector3) - (f as Vector3)).normalized()
	if up.y < 0.0:
		up = -up
	if up.y < 0.5:
		up = Vector3.UP
	var origin := Vector3(c.x, box.position.y, c.z)
	if mid != null:
		origin = mid as Vector3
	elif l != null and r != null:
		origin = ((l as Vector3) + (r as Vector3)) * 0.5
	var x := (Vector3.RIGHT - up * up.x).normalized()
	return Transform3D(Basis(x, up.cross(x), up), origin)


## Where the model's own surfaces (not the panel's controls) are highest straight down at (x, z) of `m`'s frame, from
## above `box` to below it; null where nothing is hit.
func _deck_point(m: Node3D, box: AABB, x: float, z: float) -> Variant:
	var to_m := m.global_transform.affine_inverse()
	var best: Variant = null
	for hit in _model_hits(m.global_transform * Vector3(x, box.end.y + 0.05, z), m.global_transform * Vector3(x, box.position.y - 0.10, z), m):
		var at := to_m * hit
		if best == null or at.y > (best as Vector3).y:
			best = at
	return best


## A part's colour: its first mesh's first surface's albedo, or null.
static func _part_color(part: Node3D) -> Variant:
	if part == null:
		return null
	for n in part.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() == 0:
			continue
		var mat := mi.material_override if mi.material_override != null else mi.get_active_material(0)
		if mat is BaseMaterial3D:
			return (mat as BaseMaterial3D).albedo_color
	return null


func _button(parent: Node3D, button_name: String, at: Vector3, size: Vector3) -> Area3D:
	var b := Area3D.new()
	b.name = button_name
	b.set_script(load(SCRIPT_BUTTON))
	b.collision_layer = 0
	b.collision_mask = 0
	b.set("trigger_radius", 0.02)
	b.set("depress_depth", 0.002)
	b.set("depress_axis", Vector3(0, 0, -1))
	parent.add_child(b)
	b.global_position = at
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = Vector3(0, 0, size.z * 0.3)
	b.add_child(col)
	return b


## A coin door's slot (ArcadeCoinSlot) at `at`, its way in and its long side `coin_insert_dir` / `coin_slot_long` turned from
## the model's frame into the door module's. Its pointable box stands out of the slot, against the way in.
func _coin_slot(m: Node3D, at: Vector3) -> Area3D:
	var to_m := m.global_basis.inverse() * _model.global_basis
	var into := (to_m * coin_insert_dir).normalized()
	var s := Area3D.new()
	s.name = "CoinSlot"
	s.set_script(load(SCRIPT_COIN_SLOT))
	s.collision_layer = 0
	s.collision_mask = 0
	s.set("insert_dir", into)
	s.set("slot_long", (to_m * coin_slot_long).normalized())
	s.set("slot_length", coin_slot_length)
	m.add_child(s)
	s.global_position = at
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.05, 0.05, 0.05)
	col.shape = shape
	col.position = -into * 0.012
	s.add_child(col)
	return s


func _build_coin(n: int) -> void:
	var slot := _part("CoinSlot%d" % n)
	if slot == null:
		return
	var m := _module("CoinP%d" % n, SCRIPT_COIN, n - 1)
	_coin_at[n - 1] = to_local(slot.global_position)
	_coin_modules[n - 1] = m
	if m.has_signal("coin_inserted"):
		m.connect("coin_inserted", _bank_coin)
		m.connect("coin_returned", _unbank_coin)
	_coin_slot(m, slot.global_position)
	var ret := _part("CoinReturn%d" % n)
	if ret != null:
		_button(m, "CoinReturn", ret.global_position, Vector3(0.03, 0.03, 0.03))
	_move(_part("ReturnCup%d" % n), m, "ReturnCup")
	slot.queue_free()
	if ret != null:
		ret.queue_free()


func _build_bay() -> void:
	var anchor := _part("BoardAnchor")
	if anchor == null:
		return
	var m := _module("Bay", SCRIPT_BAY)
	m.set("bay_kind", bay_kind)
	m.set("open_deg", door_open_deg)
	# The door: VRHinge turns its target about the target's own X; the model's door swings about +Y, opening at
	# negative angles. An axis node turned so its X is -Y carries a pivot the hinge turns, and the door hangs on it.
	var door := _part("BoardDoorPivot")
	if door != null:
		var axis := Node3D.new()
		axis.name = "DoorAxis"
		m.add_child(axis)
		# Opening carries the door away from the cabinet's middle: toward the player for a door on the front, backward for
		# one on the back (a New Net City's rear hatch swung into the cabinet).
		var dmid := _mesh_bounds_in(door, self).get_center()
		var dpv := to_local(door.global_position)
		var hx := Vector3(0, -1, 0)
		if hx.cross(dmid - dpv).z * signf(dmid.z) < 0.0:
			hx = -hx
		axis.global_transform = Transform3D(global_basis * Basis(hx, Vector3(-hx.y, 0, 0), Vector3(0, 0, 1)), door.global_position)
		var pivot := Node3D.new()
		pivot.name = "DoorPivot"
		axis.add_child(pivot)
		door.reparent(pivot, true)
		var db := _mesh_bounds_in(door, pivot)
		var grab := Area3D.new()
		grab.name = "DoorGrab"
		grab.set_script(load(SCRIPT_HINGE))
		grab.collision_layer = 0
		grab.collision_mask = 0
		grab.set("engage_radius", 0.12)
		pivot.add_child(grab)
		_door_body(pivot, db)
		grab.position = db.get_center()
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = db.size.max(Vector3(0.03, 0.03, 0.03))
		col.shape = shape
		grab.add_child(col)
	# The board's mount, on the tray when there is one, so the board rides out with it.
	var tray := _part("BoardTrayPivot")
	var holder: Node3D = m
	if tray != null:
		tray.reparent(m, true)
		holder = tray
	# A board that is part of the model: the cabinet's own slot on its seat (ArcadeBayModule.configure_slot moves it there and the
	# door gates it), no mount and so no bay unit.
	var mount := Marker3D.new()
	mount.name = "CartSeat" if builtin_board else "BayMount"
	holder.add_child(mount)
	var seat_at := _part("CartAnchor") if builtin_board else null
	if builtin_board:
		m.set("hide_seated_media", not board_is_game)
		if board_is_game:
			var drawn := _part("JammaBoard")
			if drawn != null:
				drawn.visible = false
			for lever in _model.find_children("DipSw*", "Node3D", true, false) if _model != null else []:
				(lever as Node3D).visible = false
	# In the cabinet's frame: a world basis here was right only for a cabinet built facing the world's -Z. One built already
	# turned (every cabinet a saved room restores) got a mount turned back by its own heading, and the board seated yawed in it
	# (the owner, 2026-11-13, after several "fixed"s that were all tested on cabinets built at 0 degrees).
	var seat_pos := (seat_at if seat_at != null else anchor).global_position
	# A game board that is the drawn board stands where it is drawn: its middle on the drawn board's (a body is centered on its
	# own bounds), not on the anchor, which the model puts on the board's face.
	var drawn := _part("JammaBoard") as MeshInstance3D if builtin_board and board_is_game else null
	if drawn != null and drawn.mesh != null:
		seat_pos = drawn.global_transform * drawn.mesh.get_aabb().get_center()
	mount.global_transform = Transform3D(global_basis * Basis(Vector3.UP, deg_to_rad(bay_yaw_deg)) * Basis(Vector3.BACK, deg_to_rad(bay_roll_deg)),
		seat_pos)
	if tray != null and tray_travel > 0.0:
		var tb := _mesh_bounds_in(tray, m)
		_tray_body(tray)
		var drawer := Area3D.new()
		drawer.name = "TrayHandle"
		drawer.set_script(load(SCRIPT_DRAWER))
		drawer.collision_layer = 0
		drawer.collision_mask = 0
		drawer.set("axis_local", Vector3(0, 0, 1))
		drawer.set("travel", tray_travel)
		# Before it is in the tree: the drawer takes its target's rest where it is when it is ready.
		drawer.set("target", tray)
		# Its origin the tray's front face, shut; its grab box round the tray's front lip (the owner, 2026-11-13: it
		# stood fixed in front of the opening while the tray slid out), from just behind the lip to a little in front of
		# it, so a pointer from the front meets it before the board on the tray. Added to the drawer BEFORE the drawer
		# is in the tree: VRSlider adopts its shape in _ready, and only an adopted shape rides out with the knob.
		drawer.position = Vector3(tb.get_center().x, tb.get_center().y, tb.end.z)
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(maxf(tb.size.x - 0.02, 0.05), maxf(tb.size.y, 0.03) + 0.02, TRAY_LIP + 0.03)
		col.shape = shape
		col.position = Vector3(0.0, 0.0, 0.015 - (TRAY_LIP + 0.03) * 0.5)
		drawer.add_child(col)
		m.add_child(drawer)
		# The tray as drawn is its handle: outlined green when a hand or the crosshair is on it, and what the desktop
		# crosshair is held to while dragging (without it the drawer had neither). Its lip is a push face: a fingertip
		# pressing it from in front pushes the tray back in (its face the lip's front).
		var tray_mesh := _first_mesh_in(tray)
		if tray_mesh != null:
			drawer.call("set_handle_mesh", tray_mesh)
		drawer.set("push_face_size", Vector2(tb.size.x, maxf(tb.size.y, 0.03)))
		drawer.set("push_face_offset", 0.0)


static func _first_mesh_in(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var m := _first_mesh_in(c)
		if m != null:
			return m
	return null


## Bounds of every mesh under `root`, in `root`'s own space.
static func _mesh_bounds(root: Node3D) -> AABB:
	return _mesh_bounds_in(root, root)


## Bounds of every mesh under `node` (itself included), in `frame`'s space.
static func _mesh_bounds_in(node: Node3D, frame: Node3D) -> AABB:
	var to_frame := frame.global_transform.affine_inverse()
	var acc := AABB()
	var first := true
	for n in [node] + node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		# One that does not go with its parent (a control's outline, a coin in the fingers) lies where it was last wanted.
		if mi == null or mi.mesh == null or (mi.top_level and mi != node):
			continue
		var ab: AABB = (to_frame * mi.global_transform) * mi.get_aabb()
		acc = ab if first else acc.merge(ab)
		first = false
	return acc
