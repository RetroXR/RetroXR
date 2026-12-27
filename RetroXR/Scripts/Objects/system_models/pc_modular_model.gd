## RetroSystemModelPCModular — the PC built from parts (docs/dev/pc.md, Phase 3).
##
## The classic tower (RetroSystemModelPCTower) is one piece: its drives, its sockets and its picture are
## drawn into the shell and never change. This model is the same case, OPENED: the shell's closed box
## is replaced by four panels lined with bare steel (PcCaseInsides) and a side that comes off (a CoverSlots cover on the -X side, the
## battery door's arrangement), and what is inside is the player's:
##
##   BoardSeat   the motherboard, standing on the +X wall (PcPart; its processor, memory and card
##               sockets are its own);
##   CdBay, Floppy525Bay, Floppy35Bay   the drives, behind their faces on the front;
##   HddBay0/1   the hard disks.
##
## Everything here is READ, not decided: refresh() turns what is seated into a PcBuild, and the build
## says what is missing (power_gap: the POST a refused start prints), which options the core runs with
## (get_forced_core_options), which sockets exist on the back panel (the board's PS/2 pair, each card's
## outputs: "connectors live on the cards, not the case") and which drives' faces the front shows. The
## case keeps the front audio jack and the mains inlet, which it always had.
##
## A tower with the PANEL ON keeps its insides: nothing in it can be taken out or put in until the
## panel is off, as a real one. The disc tray, the floppy slots and the eject buttons are the tower's,
## inherited; a drive missing means its media is refused (accepted_media_kinds) and its face is a blank.
class_name RetroSystemModelPCModular
extends RetroSystemModelPCTower

const SEAT_ROOT := "PcSeats"
## The spare bay: a second CD-ROM or floppy drive, in the gap in the front.
const EXTRA_SEAT := "ExtraBay"
const PANEL_SOCKET := "pc_side_panel"
## The meta the spawn menu leaves on the machine to ask for a prebuilt PC (PcPresets id).
const PRESET_META := &"pc_preset"
## How long after the model is built a seated part is still being RESTORED rather than pulled: a plug is
## dropped from a socket that goes away only after this.
const SETTLE_SECONDS := 2.0

## Back-panel nodes -> the connector each one is. A node whose connector the build does not offer is hidden
## and refuses plugs.
const BACK_CONNECTORS := {
	"Ps2Keyboard": "ps2_keyboard", "Ps2Mouse": "ps2_mouse",
	"VgaPort": "vga", "DviOut": "dvi", "DisplayPortOut": "displayport", "MiniDisplayPortOut": "minidisplayport",
	"LineOut": "line_out",
}

## What each drive kind draws on the front, by the shell's own node names (the CD's tray is TrayPivot).
const DRIVE_FACES := {
	"cd": ["DriveCD", "DriveCDBusy", "DriveCDFrame", "DriveCDJack", "DriveCDVolume"],
	"floppy35": ["Drive35", "Drive35Door", "Drive35Led"],
	"floppy525": ["Drive525", "Drive525Led"],
}
## The shell's own bay plates (tower_mobile.glb): hidden, the drive faces and Blank_<kind> replace them.
const SHELL_BLANKS := ["Bay35Blank", "Bay525Blank"]
## The case from outside (_build_shell).
const SHELL_MODEL := "pc_shell"
## The power supply's switch in it, drawn flat.
const SUPPLY_ROCKER := "PowerRocker"
## `SlotCover<n>`: the plate that closes card slot n (PcCaseLayout.card_slot_at) while no card is in it.
const SLOT_COVER := "SlotCover"
## How far it tips either way: the end pressed in sinks just under the 2 mm bezel, so ON and OFF are told apart from arm's length.
const SUPPLY_THROW_DEG := 11.0
## The mains inlet's mouth on `Back` (common/boardkit/iec.py: a 3 mm collar on the supply's 0.9 mm plate).
const INLET_MOUTH_Z := -0.2239
## The front with its bays cut out (Tools/glb/open_pc_bezel.py): the shell's own is solid behind the drives' faces, and filled their slots.
const OPEN_BEZEL := "res://imported-assets/consoles/pc_tower/tower_bezel_open.glb"

## The back wall's outer face, where the case used to draw its own connectors and where a part's flange stands now. A plug's
## zone keeps the standoff it was authored with from here (VGA 7.5 mm proud, the PS/2 sockets 2 mm...).
const BACK_FACE_Z := -0.2215
## The case's own connector SOCKETS, which are only zones now: the part's own connector is what is drawn. Back/ node -> [connector
## the part brings, the silkscreen glyph that names it ("" = none)].
const FOLLOWED := {
	"VgaPort": ["vga", ""], "LineOut": ["line_out", ""], "DviOut": ["dvi", ""],
	"DisplayPortOut": ["displayport", ""], "MiniDisplayPortOut": ["minidisplayport", ""],
}
## The PS/2 and game port zones the machine builds (seats 1-3), the same way.
const FOLLOWED_CONTROLLER := [["ps2_keyboard", ""], ["ps2_mouse", ""], ["game_port", ""]]
## The silkscreen icons the shell draws on the wall (Back/): the parts carry their own now (PcPartLook.glyph), so these stay hidden.
const WALL_GLYPHS := ["MouseLabel", "KeyboardLabel", "VgaLabel", "SpeakerLabel", "GameLabel"]
## What a zone draws of a socket (the part has the real one): hidden, the zone and its highlight stay.
const SOCKET_VISUALS := ["VgaJack", "TrsJack", "DviSocket", "DisplayPortSocket", "MiniDisplayPortSocket"]
## How long after a change the zones keep re-reading the parts' connectors (a part is carried into its seat for a moment).
const FOLLOW_SECONDS := 1.0

## The build changed: a part was seated or pulled, or the panel moved.
signal build_changed

var _seats: Dictionary = {}              # seat name -> XRToolsSnapZone
var _build: Dictionary = {}
var _problems: Array[String] = []
var _panel_zone: XRToolsSnapZone = null
var _case_look: Node3D = null
var _insides: PcCaseInsides = null
var _shell_look: Node3D = null
var _panel_meshes: Array[MeshInstance3D] = []
var _blanks: Dictionary = {}
## The card slots' covers, slot -> its meshes (one a level), and the slots a card has open.
var _slot_covers: Dictionary = {}
var _open_slots: Array[int] = []
var _slot_cards: Array[PcPart] = []
var _settled := false
var _controller_zones: Array = []
var _av_ports: Array = []
var _av_legend: Node = null
var _eject_btn: VRButton = null
var _authored: Dictionary = {}           # case node -> its pose in this model as authored (before it followed a part's connector)
var _follow_left := 0.0


func _ready() -> void:
	super._ready()
	_open_the_case()
	_hide_case_sockets()
	_build_seats()
	_build_panel()
	get_tree().create_timer(SETTLE_SECONDS).timeout.connect(func() -> void:
		_settled = true
		refresh())
	refresh.call_deferred()
	# A prebuilt PC (the spawn menu sets `pc_preset` on the machine before it enters the room): its parts are made and
	# seated once the machine is in the room. A machine a save brings back has no such meta, so nothing is made twice.
	var host := CoverSlots.host_of(self)
	if host != null and host.has_meta(PRESET_META):
		install_preset.call_deferred(str(host.get_meta(PRESET_META)))


# ── the open case ───────────────────────────────────────────────────────────────────────────

## Hide the shell's closed box and draw the case that opens: its cover and back (_build_shell), leaving the left side to the panel.
func _open_the_case() -> void:
	var shell := get_node_or_null("Shell")
	var closed := shell.find_child("Case", true, false) as MeshInstance3D if shell != null else null
	if closed != null:
		closed.visible = false
	_open_the_bays(shell)
	_case_look = Node3D.new()
	_case_look.name = "OpenCase"
	add_child(_case_look)
	_build_shell(shell)
	# What is inside is the case's own and is not a part: bare steel, the drive cage, the power supply behind the mains inlet, and the cables.
	_insides = PcCaseInsides.new()
	_case_look.add_child(_insides)
	# The shell's own bay blanks sit behind and between the drive faces: a drive seated or not, a plate of ours
	# (Blank_<kind>) or the drive's own face is what shows, so nothing else is drawn on the front.
	for stray: String in SHELL_BLANKS:
		var n := shell.find_child(stray, true, false) as Node3D if shell != null else null
		if n != null:
			n.visible = false


## The power supply's own switch, on its plate beside the voltage selector: between the mains and the machine, as a PS2's (OFF, the front
## button does nothing and a running PC goes off). Out of the back is -Z; the I half is toward +X, the left as seen from behind. The model
## has a cap for each level it is modeled at (the far one has it painted), and they all turn on the one pivot.
func _build_supply_switch(caps: Array[MeshInstance3D]) -> void:
	var sw := build_main_power_rocker(caps[0] if not caps.is_empty() else null, Vector3.FORWARD, Vector3.RIGHT, SUPPLY_THROW_DEG)
	if sw == null:
		return
	for i in range(1, caps.size()):
		caps[i].get_parent().remove_child(caps[i])
		sw.target.add_child(caps[i])
		caps[i].transform = caps[0].transform


func _open_the_bays(shell: Node) -> void:
	var bezel := shell.find_child("Bezel", true, false) as MeshInstance3D if shell != null else null
	var scene := load(OPEN_BEZEL) as PackedScene
	if bezel == null or scene == null:
		push_warning("[PcModular] no front with open bays: the drives' slots are filled by the shell's own")
		return
	var from := scene.instantiate()
	bezel.mesh = (from.find_child("Bezel", true, false) as MeshInstance3D).mesh
	from.free()


## The outside: RetroXR-models' generic/pc-case `pc_shell`, in the case's frame. `Cover` (roof and right side) and `Back` are the case's,
## `Panel` is worn by the side that comes off (_dress_panel), a `Blank_<kind>` closes a bay with no drive in it. The tower's own fan, screws
## and mains inlet are drawn on `Back`.
func _build_shell(shell: Node) -> void:
	_shell_look = Node3D.new()
	_shell_look.name = "Outside"
	_case_look.add_child(_shell_look)
	for level in PcPartLook.LEVEL_ENDS.size():
		PcPartLook.add_level(_shell_look, SHELL_MODEL, level)
	var caps: Array[MeshInstance3D] = []
	for n: Node in _shell_look.get_children():
		var part_name := PcCaseInsides.base_name(str(n.name))
		if part_name == SUPPLY_ROCKER:
			caps.append(n as MeshInstance3D)
		elif part_name == "Panel":
			_panel_meshes.append(n as MeshInstance3D)
			(n as MeshInstance3D).visible = false
		elif part_name.begins_with("Blank_"):
			var kind := part_name.trim_prefix("Blank_")
			if not _blanks.has(kind):
				_blanks[kind] = Node3D.new()
				(_blanks[kind] as Node3D).name = part_name
				add_child(_blanks[kind])
			_shell_look.remove_child(n)
			n.owner = null
			(_blanks[kind] as Node3D).add_child(n)
		elif part_name.begins_with(SLOT_COVER):
			var slot := int(part_name.trim_prefix(SLOT_COVER))
			if not _slot_covers.has(slot):
				_slot_covers[slot] = []
			(_slot_covers[slot] as Array).append(n)
	_build_supply_switch(caps)
	for stray: String in ["FanGrille", "FanHole", "Screws"]:
		var drawn := shell.find_child(stray, true, false) as Node3D if shell != null else null
		if drawn != null:
			drawn.visible = false
	var inlet := get_node_or_null("Back/PowerInletVisual") as Node3D
	if inlet != null:
		inlet.visible = false
	# A plug's origin is where the inlet's mouth is when it is home, its front 12 mm inside: here, the back sheet's own inlet.
	var inlet_seat := get_node_or_null("Back/PowerInlet") as Node3D
	if inlet_seat != null:
		inlet_seat.position.z = INLET_MOUTH_Z


# ── seats ───────────────────────────────────────────────────────────────────────────────────

func _build_seats() -> void:
	var root := Node3D.new()
	root.name = SEAT_ROOT
	add_child(root)
	_seat(root, "BoardSeat", PcCaseLayout.board_transform(), PcPart.group_of_kind("board"), 0.10)
	_seat(root, "CdBay", Transform3D(Basis.IDENTITY, PcCaseLayout.BAYS["cd"]), PcPart.group_of_kind("cd"), 0.06)
	_seat(root, "Floppy525Bay", Transform3D(Basis.IDENTITY, PcCaseLayout.BAYS["floppy525"]), PcPart.group_of_kind("floppy525"), 0.06)
	_seat(root, "Floppy35Bay", Transform3D(Basis.IDENTITY, PcCaseLayout.BAYS["floppy35"]), PcPart.group_of_kind("floppy35"), 0.06)
	_seat(root, EXTRA_SEAT, Transform3D(Basis.IDENTITY, PcCaseLayout.extra_bay_at(0.19)), PcPart.GROUP, 0.06)
	seat(EXTRA_SEAT).snap_filter = _accepts_extra
	for i in PcCaseLayout.HDD_BAYS.size():
		_seat(root, "HddBay%d" % i, Transform3D(Basis.IDENTITY, PcCaseLayout.HDD_BAYS[i]), PcPart.group_of_kind("hdd"), 0.06)


func _seat(root: Node3D, seat_name: String, at: Transform3D, require: String, reach: float) -> void:
	var zone := (load("res://addons/godot-xr-tools/objects/snap_zone.tscn") as PackedScene).instantiate() as XRToolsSnapZone
	zone.name = seat_name
	# A save keeps what is in it (ScenePersistence: a zone in this group has its occupant recorded as attached).
	zone.add_to_group(ScenePersistence.MOD_ZONE_GROUP)
	zone.snap_require = require
	zone.grab_distance = reach
	zone.enabled = false                      # the panel is on until it is off
	root.add_child(zone)
	zone.transform = at
	zone.has_picked_up.connect(_on_seat_filled.bind(seat_name))
	zone.has_dropped.connect(_on_seat_emptied.bind(seat_name))
	_seats[seat_name] = zone


func _accepts_extra(obj: Node3D) -> bool:
	var part := obj as PcPart
	return part != null and PcCaseLayout.EXTRA_KINDS.has(part.kind())


func seat(seat_name: String) -> XRToolsSnapZone:
	return _seats.get(seat_name) as XRToolsSnapZone


func seat_names() -> Array[String]:
	var out: Array[String] = []
	for n: String in _seats:
		out.append(n)
	return out


func _on_seat_filled(what: Node3D, seat_name: String) -> void:
	var part := what as PcPart
	if part != null and not part.parts_changed.is_connected(refresh):
		part.parts_changed.connect(refresh)
	# The spare bay's seat sits as deep as the drive in it needs for its front to stand where the others' do.
	if seat_name == EXTRA_SEAT and part != null:
		var depth: float = (PcPartCatalog.field(part.part_id, "size", Vector3(0, 0, 0.19)) as Vector3).z
		seat(seat_name).position = PcCaseLayout.extra_bay_at(depth)
	# A hand takes the part from anywhere on it, a board's own sockets' parts first.
	PcPart.give_reach(seat(seat_name), part, part._board_gate if part != null and part.kind() == "board" else Callable())
	print("[PcModular] %s: %s seated in %s" % [get_parent().name if get_parent() != null else name,
		part.part_id if part != null else what.name, seat_name])
	refresh()


func _on_seat_emptied(seat_name: String) -> void:
	PcPart.clear_reach(seat(seat_name))
	if seat_name == EXTRA_SEAT:
		seat(seat_name).position = PcCaseLayout.extra_bay_at(0.19)
	print("[PcModular] %s emptied" % seat_name)
	refresh()


# ── the side panel ──────────────────────────────────────────────────────────────────────────

func _build_panel() -> void:
	var host := CoverSlots.host_of(self)
	if host == null:
		push_warning("[PcModular] no host to hang the side panel on")
		return
	_panel_zone = CoverSlots.on(host).build(PANEL_SOCKET, self, PcCaseLayout.panel_transform(), PcCaseLayout.PANEL_SIZE)
	_panel_zone.has_picked_up.connect(func(what: Node3D) -> void:
		_dress_panel(what)
		_panel_moved())
	_panel_zone.has_dropped.connect(_panel_moved)
	_panel_moved.call_deferred()


## The panel is a plain block until it wears the case's own side: the meshes are copies, for a panel can be put on another PC.
func _dress_panel(what: Node3D) -> void:
	var block := what.get_node_or_null("Mesh") as MeshInstance3D
	if block == null or what.has_node("Look") or _panel_meshes.is_empty():
		return
	var look := Node3D.new()
	look.name = "Look"
	look.transform = PcCaseLayout.panel_transform().affine_inverse()
	what.add_child(look)
	for mi: MeshInstance3D in _panel_meshes:
		var copy := mi.duplicate() as MeshInstance3D
		copy.visible = true
		look.add_child(copy)
	block.visible = false


## Whether the side panel is off: the insides are the player's.
func panel_off() -> bool:
	return _panel_zone != null and not _panel_zone.has_snapped_object()


func panel_zone() -> XRToolsSnapZone:
	return _panel_zone


func _panel_moved() -> void:
	var open := panel_off()
	print("[PcModular] side panel %s" % ("OFF: the insides are open" if open else "on"))
	for zone: XRToolsSnapZone in _seats.values():
		zone.enabled = open
		var held := zone.picked_up_object as PcPart if is_instance_valid(zone.picked_up_object) else null
		if held != null:
			held.enabled = open
			held.set_sockets_enabled(open)
	_hide_insides()
	_apply_open_pointer(open)
	build_changed.emit()


var _shut_parts: Array[PcPart] = []


## With the panel on, what is inside cannot be seen, and it is most of what this machine draws: the board, cards, memory, disks and drive
## bodies are not drawn until the panel is off. What shows outside stays (PcPart.set_shut_in). A part that left is always whole again.
func _hide_insides() -> void:
	var shut := not panel_off()
	var now: Array[PcPart] = []
	if shut:
		for seat_name: String in _seats:
			var zone: XRToolsSnapZone = _seats[seat_name]
			var held := zone.picked_up_object as PcPart if is_instance_valid(zone.picked_up_object) else null
			if held != null:
				now.append(held)
				now.append_array(held.seated_parts())
	for part: Variant in _shut_parts:
		if is_instance_valid(part) and not now.has(part):
			(part as PcPart).set_shut_in(false)
	for part: PcPart in now:
		part.set_shut_in(true)
	if now.size() != _shut_parts.size():
		print("[PcModular] %d parts inside a %s case: %s" % [now.size(), "shut" if shut else "open", "only what shows outside is drawn" if shut else "all drawn"])
	_shut_parts = now
	if _insides != null:
		_insides.set_shut(shut)


## Open, the case's pointer target leaves the left side clear (a ray would hit its whole box first and the parts inside
## would never be aimed at); shut, it is the whole box again. The machine's own BODY is one box as well, and the desktop's ray meets
## bodies too: open, it is aimed at by its pointer walls alone, or every part inside answered as the PC (a headset's laser meets no body).
var _open_walls: Array[CollisionShape3D] = []


func _apply_open_pointer(open: bool) -> void:
	var host := get_parent()
	var pointer := host.get_node_or_null("PointerArea") as CollisionObject3D if host != null else null
	if pointer == null:
		return
	var whole := pointer.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if whole != null:
		whole.disabled = open
	if open:
		host.set_meta(InteractionResolver.POINTER_BY_AREA, true)
	else:
		host.remove_meta(InteractionResolver.POINTER_BY_AREA)
	if open and _open_walls.is_empty():
		var x := PcCaseLayout.CASE_HALF_X
		for spec: Array in [
			["Floor", Vector3(x * 2.0, 0.02, 0.44), Vector3(0, 0.01, 0)],
			["Roof", Vector3(x * 2.0, 0.02, 0.44), Vector3(0, 0.41, 0)],
			# 6 mm proud of the case: the board against it is aimed at by a box that comes 4 mm out through the wall.
			["Right", Vector3(0.026, 0.42, 0.44), Vector3(x - 0.007, 0.21, 0)],
			["Back", Vector3(x * 2.0, 0.42, 0.02), Vector3(0, 0.21, -0.21)],
			["Front", Vector3(x * 2.0, 0.42, 0.03), Vector3(0, 0.21, 0.215)],
		]:
			var cs := CollisionShape3D.new()
			cs.name = "OpenWall%s" % spec[0]
			var bs := BoxShape3D.new()
			bs.size = spec[1]
			cs.shape = bs
			cs.position = spec[2]
			# On the area itself: a shape under a plain node in between belongs to no area, and the walls were not there.
			pointer.add_child(cs)
			_open_walls.append(cs)
	for cs: CollisionShape3D in _open_walls:
		cs.disabled = not open


# ── prebuilt ────────────────────────────────────────────────────────────────────────────────

## Make the parts of a preset and seat them, the panel left ON (a prebuilt PC is shut, as it comes from the shop).
func install_preset(preset_id: String) -> void:
	if not PcPresets.has(preset_id):
		push_warning("[PcModular] no such preset '%s'" % preset_id)
		return
	print("[PcModular] prebuilt: %s" % PcPresets.label_of(preset_id))
	install_build(PcPresets.build_of(preset_id))


## Seat a build's parts: the board first, then its processor, memory and cards in the board's own sockets, then the
## drives in their bays. Whatever the case cannot take (no free socket, a part the catalog lacks) is logged and left out.
func install_build(build: Dictionary) -> void:
	var host := CoverSlots.host_of(self)
	var room: Node = host.get_parent() if host != null else null
	if room == null:
		push_warning("[PcModular] install_build with no room to put the parts in")
		return
	var board_id := str(build.get("board", ""))
	if board_id.is_empty():
		refresh()
		return
	var board := _make_part(room, board_id)
	if board == null:
		return
	seat("BoardSeat").pick_up_object(board)
	_fill(board.socket("Cpu"), _make_part(room, str(build.get("cpu", ""))))
	var i := 0
	for id: Variant in build.get("ram", []):
		_fill(board.socket("Ram%d" % i), _make_part(room, str(id)))
		i += 1
	for id: Variant in build.get("cards", []):
		var card := _make_part(room, str(id))
		if card == null:
			continue
		var placed := false
		for z: XRToolsSnapZone in board.sockets():
			if z.name.begins_with("Slot") and not z.has_snapped_object() and z.snap_filter.call(card):
				z.pick_up_object(card)
				placed = true
				break
		if not placed:
			print("[PcModular] prebuilt: no free slot for %s; it stays loose" % card.part_id)
	for id: Variant in build.get("drives", []):
		var drive := _make_part(room, str(id))
		if drive == null:
			continue
		var bay := _bay_for(drive.kind())
		if bay == null:
			print("[PcModular] prebuilt: no free bay for %s; it stays loose" % drive.part_id)
			continue
		bay.pick_up_object(drive)
	_panel_moved()
	refresh()


func _make_part(room: Node, part_id: String) -> PcPart:
	if part_id.is_empty():
		return null
	if not PcPartCatalog.has(part_id):
		push_warning("[PcModular] prebuilt: no part '%s'" % part_id)
		return null
	var part := (load("res://Scenes/Objects/pc/pc_part.tscn") as PackedScene).instantiate() as PcPart
	part.part_id = part_id
	part.freeze = true
	room.add_child(part)
	var host := CoverSlots.host_of(self) as Node3D
	if host != null:
		part.global_position = host.global_position + Vector3(0, 0.3, 0)
	return part


func _fill(zone: XRToolsSnapZone, part: PcPart) -> void:
	if zone != null and part != null:
		zone.pick_up_object(part)


## The first free bay a drive of this kind goes in.
func _bay_for(kind: String) -> XRToolsSnapZone:
	var names: Array = {"cd": ["CdBay"], "floppy35": ["Floppy35Bay"], "floppy525": ["Floppy525Bay"],
		"hdd": ["HddBay0", "HddBay1"]}.get(kind, [])
	for n: String in names:
		var z := seat(n)
		if z != null and not z.has_snapped_object():
			return z
	return null


# ── the build ───────────────────────────────────────────────────────────────────────────────

## What is seated, as a PcBuild: the board's own (processor, memory, cards) and the drives in the case.
func _collect_build() -> Dictionary:
	var board_zone := seat("BoardSeat")
	var board := board_zone.picked_up_object as PcPart if board_zone != null and is_instance_valid(board_zone.picked_up_object) else null
	var build := board.installed_build() if board != null else PcBuild.make()
	var drives: Array = build["drives"]
	for seat_name: String in _seats:
		if seat_name == "BoardSeat":
			continue
		var zone: XRToolsSnapZone = _seats[seat_name]
		var held := zone.picked_up_object as PcPart if is_instance_valid(zone.picked_up_object) else null
		if held != null:
			drives.append(held.part_id)
	return build


## What the machine is now, and what each part of the case shows because of it.
func refresh() -> void:
	if not is_inside_tree():
		return
	var was_ok := _problems.is_empty() and not str(_build.get("board", "")).is_empty()
	_build = _collect_build()
	_problems = PcBuild.problems(_build)
	_apply_faces()
	_apply_slot_covers()
	_hide_insides()
	_apply_cables()
	_apply_connectors()
	_follow_connectors()
	_follow_left = FOLLOW_SECONDS
	set_process(true)
	_apply_buttons()
	print("[PcModular] build: %s -- %s" % [PcBuild.summary(_build),
		"ready" if _problems.is_empty() else PcBuild.post_message(_problems)])
	# A machine pulled apart while it runs stops, as a real one would.
	var host := get_parent()
	# So does one still showing its power-on screen, which would start its core without the part.
	var running := host != null and (bool(host.get("is_powered_on")) or (host.has_method("is_post_running") and bool(host.call("is_post_running"))))
	if was_ok and not _problems.is_empty() and running and host.has_method("power_off"):
		print("[PcModular] %s: a part came out while it ran (%s) -- it stops" % [host.name, ", ".join(PackedStringArray(_problems))])
		host.call("power_off")
	build_changed.emit()


## A card takes its slot's cover off the back, as on a real case; an empty slot has it on.
func _apply_slot_covers() -> void:
	var board := _held_in(seat("BoardSeat"))
	var open: Array[int] = []
	var cards: Array[PcPart] = []
	for slot: int in _slot_covers:
		var zone := board.get_node_or_null("Slot%d" % slot) as XRToolsSnapZone if board != null else null
		var card := _held_in(zone) if zone != null else null
		if card != null:
			open.append(slot)
			cards.append(card)
			PcPartLook.set_slot_glyphs(card.get_node("Look") as Node3D, -1 if slot == _slot_covers.size() - 1 else 1)
		for cover: MeshInstance3D in _slot_covers[slot]:
			cover.visible = card == null
	for card: Variant in _slot_cards:
		if is_instance_valid(card) and not cards.has(card):
			PcPartLook.set_slot_glyphs((card as PcPart).get_node("Look") as Node3D, 0)
	_slot_cards = cards
	if open != _open_slots:
		_open_slots = open
		print("[PcModular] slot covers off: %s" % str(open))


## The cables the seated parts need.
func _apply_cables() -> void:
	if _insides == null:
		return
	var seated: Dictionary = {}
	for seat_name: String in _seats:
		var zone: XRToolsSnapZone = _seats[seat_name]
		var held := zone.picked_up_object as PcPart if is_instance_valid(zone.picked_up_object) else null
		if held != null:
			seated[seat_name] = held.part_id
	_insides.show_for(seated)


func insides() -> PcCaseInsides:
	return _insides


func current_build() -> Dictionary:
	return _build.duplicate(true)


## Every place a part goes, in the menu's order (PcPartRows): [what the place is called, the PcPart in it or null]. The board's own
## sockets are there only while a board is.
func part_places() -> Array:
	var out: Array = [["Motherboard", _held_in(seat("BoardSeat"))]]
	var board := out[0][1] as PcPart
	if board != null:
		var ram := 0
		var card := 0
		for zone: XRToolsSnapZone in board.sockets():
			var place := "Processor"
			if str(zone.name).begins_with("Ram"):
				ram += 1
				place = "Memory slot %d" % ram
			elif str(zone.name).begins_with("Slot"):
				card += 1
				place = "Card slot %d" % card
			out.append([place, _held_in(zone)])
	for row: Array in [["CdBay", "CD-ROM bay"], ["Floppy525Bay", "5.25 in bay"], ["Floppy35Bay", "3.5 in bay"], [EXTRA_SEAT, "Spare bay"],
			["HddBay0", "Hard disk bay 1"], ["HddBay1", "Hard disk bay 2"]]:
		out.append([row[1], _held_in(seat(row[0]))])
	return out


static func _held_in(zone: XRToolsSnapZone) -> PcPart:
	return zone.picked_up_object as PcPart if zone != null and is_instance_valid(zone.picked_up_object) else null


func problems() -> Array[String]:
	return _problems


## The seated drive of a kind ("cd", "floppy35", "floppy525") or null.
func drive_part(kind: String) -> PcPart:
	var seat_name := {"cd": "CdBay", "floppy35": "Floppy35Bay", "floppy525": "Floppy525Bay"}.get(kind, "") as String
	var zone := seat(seat_name)
	return zone.picked_up_object as PcPart if zone != null and is_instance_valid(zone.picked_up_object) else null


## The hard disks seated in the case, in bay order (PcDiskStorage mounts them).
func hdd_parts() -> Array[PcPart]:
	var out: Array[PcPart] = []
	for n: String in ["HddBay0", "HddBay1"]:
		var zone := seat(n)
		if zone != null and is_instance_valid(zone.picked_up_object):
			out.append(zone.picked_up_object as PcPart)
	return out


func has_drive(kind: String) -> bool:
	return drive_part(kind) != null


## A floppy drive of this kind anywhere in the case: its own bay or the spare one (a disk goes in whichever it is seated in).
func _has_floppy(kind: String) -> bool:
	return _floppy_of_kind(kind) != null


## The case is dumb: the floppy drives bring their own face and controls (PcPart / PcPartLook), so the shell's floppy faces, levers and
## buttons are never shown. A missing drive is a blank plate.
const SHELL_FLOPPY_PARTS := ["Drive35", "Drive35Door", "Drive35Led", "Drive35Eject", "Drive525", "Drive525Led", "Drive525Lever"]


## No eject button or latch of the case's own: the drive parts carry them.
func _build_floppy_controls() -> void:
	pass


## The front: a seated CD drive shows the shell's own face (its tray is the case's), a missing drive a blank plate.
func _apply_faces() -> void:
	var shell := get_node_or_null("Shell")
	if shell != null:
		for node_name: String in SHELL_FLOPPY_PARTS:
			var f := shell.find_child(node_name, true, false) as Node3D
			if f != null:
				f.visible = false
	for kind: String in DRIVE_FACES:
		var present := has_drive(kind)
		if kind != "cd":
			_blank(kind).visible = not present
			continue
		# The CD-ROM draws its own face, lamp, jack, volume wheel and tray (PcPartLook._cd_rig): the case's copies stay hidden.
		for node_name: String in DRIVE_FACES[kind]:
			var n := shell.find_child(node_name, true, false) as Node3D if shell != null else null
			if n != null:
				n.visible = false
		var case_tray := _tray_pivot.get_node_or_null("Tray") as Node3D
		if case_tray != null:
			case_tray.visible = false
		# The carrier stays visible: a disc rides on it.
		_tray_pivot.visible = present
		_blank(kind).visible = not present
	_blank(EXTRA_SEAT).visible = not (seat(EXTRA_SEAT) != null and is_instance_valid(seat(EXTRA_SEAT).picked_up_object))
	_sync_cd_drive()
	_sync_floppy_zones()
	# The amber lens below the power light belongs to both hard disk bays.
	_drive_led.visible = true


## The CD-ROM's tray is the PART's (its `TrayRig`); the case keeps only the invisible carrier the machine's tray code slides and the disc
## rides on. While a drive sits in the main bay a RemoteTransform3D on the carrier moves the part's rig with it; the carrier's rest is
## where the part's own tray rests (the bay puts the drive at the same place), and the EJECT key stands at the part's anchor.
const CD_FOLLOW := "CdTrayFollow"


func _sync_cd_drive() -> void:
	var part := drive_part("cd")
	var rig := part.find_child("TrayRig", true, false) as Node3D if part != null else null
	var follow := _tray_pivot.get_node_or_null(CD_FOLLOW) as RemoteTransform3D
	if follow == null:
		follow = RemoteTransform3D.new()
		follow.name = CD_FOLLOW
		follow.use_global_coordinates = true
		follow.update_position = true
		follow.update_rotation = true
		follow.update_scale = false
		_tray_pivot.add_child(follow)
	var was: Node3D = _cd_rig if is_instance_valid(_cd_rig) else null
	if rig == was:
		_place_eject_button(part)
		return
	if was != null:
		# The drive left the bay (or was swapped): its tray goes back to the drive's own rest, whatever the carrier did.
		follow.remote_path = NodePath()
		was.transform = Transform3D(Basis.IDENTITY, PcPartLook.CD_TRAY_REST)
	_cd_rig = rig
	if rig != null:
		follow.remote_path = follow.get_path_to(rig)
		_tray_pivot.position = _tray_rest
		print("[Pc] CD drive seated: its tray (%s) follows the carrier" % rig.get_path())
	else:
		follow.remote_path = NodePath()
		print("[Pc] CD drive removed: the carrier has no tray to move")
	_place_eject_button(part)


## EJECT is the seated drive's own key: the machine's button stands where it is and wears it, so the drive's copy is put away meanwhile.
## With no drive it is where the case would put it.
func _place_eject_button(part: PcPart) -> void:
	if _eject_btn == null or not is_instance_valid(_eject_btn):
		return
	var look := part.get_node_or_null("Look") if part != null else null
	var key := look.get_node_or_null("Eject") as MeshInstance3D if look != null else null
	if is_instance_valid(_eject_key) and _eject_key != key:
		_eject_key.visible = true
	_eject_key = key
	if key != null and key.is_inside_tree() and is_inside_tree():
		_eject_btn.position = to_local(key.global_position)
		key.visible = false
	else:
		_eject_btn.position = $Front/EjectButtonAnchor.position
	var cap := _eject_btn.get_node_or_null("ShellCap") as MeshInstance3D
	if cap == null:
		return
	if _eject_cap == null:
		_eject_cap = cap.mesh
		_eject_cap_material = cap.get_surface_override_material(0)
	cap.mesh = key.mesh if key != null else _eject_cap
	cap.set_surface_override_material(0, null if key != null else _eject_cap_material)


var _eject_key: MeshInstance3D = null
var _eject_cap: Mesh = null
var _eject_cap_material: Material = null
var _cd_rig: Node3D = null


func _blank(kind: String) -> Node3D:
	return _blanks[kind]


## The parts bring their own connectors (PcPartLook.connector), poking out of the back wall, so the case draws none of its own:
## the shell's PS/2 sockets and the sockets inside the zones are not drawn.
func _hide_case_sockets() -> void:
	for node_name: String in WALL_GLYPHS:
		var lbl := get_node_or_null("Back/%s" % node_name) as Node3D
		if lbl != null:
			lbl.visible = false
	for node_name: String in ["Ps2Keyboard", "Ps2Mouse"]:
		var mi := get_node_or_null("Back/%s" % node_name) as MeshInstance3D
		if mi != null:
			mi.mesh = null
	for node_name: String in FOLLOWED:
		var zone := get_node_or_null("Back/%s" % node_name)
		if zone == null:
			continue
		for visual: String in SOCKET_VISUALS:
			var v := zone.get_node_or_null(visual) as Node3D
			if v != null:
				v.visible = false


func _process(delta: float) -> void:
	_follow_left -= delta
	if _follow_left <= 0.0:
		set_process(false)
		return
	_follow_connectors()


## The connector of each kind the seated parts bring, found by the holder PcPartLook.connector names: the board's first, then the cards'.
func _connector_holders() -> Dictionary:
	var out: Dictionary = {}
	var board_zone := seat("BoardSeat")
	var board := board_zone.picked_up_object as PcPart if board_zone != null and is_instance_valid(board_zone.picked_up_object) else null
	if board == null:
		return out
	var parts: Array[PcPart] = [board]
	parts.append_array(board.seated_parts())
	for part: PcPart in parts:
		for holder: Node in part.find_children("Port_*", "Node3D", true, false):
			var id := holder.name.trim_prefix("Port_")
			if not out.has(id):
				out[id] = holder
	return out


## The zones a plug seats in stand on the parts' connectors: a connector comes out of the wall
## where its board or card is, and the case's own sockets follow it rather than being drawn in a second place.
func _follow_connectors() -> void:
	if not is_inside_tree():
		return
	var holders := _connector_holders()
	var entries: Array = []
	for i in _controller_zones.size():
		if i < FOLLOWED_CONTROLLER.size():
			entries.append([_controller_zones[i], FOLLOWED_CONTROLLER[i][0]])
	for node_name: String in FOLLOWED:
		entries.append([get_node_or_null("Back/%s" % node_name), FOLLOWED[node_name][0]])
	for entry: Array in entries:
		var zone := entry[0] as Node3D
		if zone == null:
			continue
		var home := _authored_pose(zone)
		var holder := holders.get(str(entry[1])) as Node3D
		var target := home
		if holder != null:
			var at := to_local(holder.global_position)
			target.origin = Vector3(at.x, at.y, at.z + (home.origin.z - BACK_FACE_Z))
			# And its turn: the zones were authored for sockets standing upright, and a board's lie on their side with it (its up is the
			# case's -X), so a PS/2 plug went in a quarter turn off its own key.
			var up := global_basis.inverse() * holder.global_basis.y
			target.basis = Basis(Vector3.BACK, atan2(-up.x, up.y)) * home.basis
		_place(zone, target)


## A node's pose in this model as the scene authored it, remembered the first time it is asked.
func _authored_pose(node: Node3D) -> Transform3D:
	if not _authored.has(node):
		_authored[node] = global_transform.affine_inverse() * node.global_transform
	return _authored[node]


## Put `node` at `pose` (in this model), taking a plug seated in it along.
func _place(node: Node3D, pose: Transform3D) -> void:
	var now := global_transform.affine_inverse() * node.global_transform
	if now.origin.is_equal_approx(pose.origin) and now.basis.is_equal_approx(pose.basis):
		return
	var zone := node as XRToolsSnapZone
	var plug := zone.picked_up_object as Node3D if zone != null and is_instance_valid(zone.picked_up_object) else null
	var carried := node.global_transform.affine_inverse() * plug.global_transform if plug != null else Transform3D.IDENTITY
	node.global_transform = global_transform * pose
	if plug != null:
		plug.global_transform = node.global_transform * carried


## The back panel offers what the build's board and cards bring.
func _apply_connectors() -> void:
	var offered := PcBuild.connectors(_build)
	for node_name: String in BACK_CONNECTORS:
		var n := get_node_or_null("Back/%s" % node_name) as Node3D
		_set_connector(n, offered.has(str(BACK_CONNECTORS[node_name])))
	# The PS/2 zones and the game port: seats 1, 2 (keyboard, mouse) and 3 (the game port, on the board).
	var wanted := ["ps2_keyboard", "ps2_mouse", "game_port"]
	for i in _controller_zones.size():
		if i < wanted.size():
			_set_connector(_controller_zones[i] as Node3D, offered.has(wanted[i]))
	# A computer has no composite video: the case's RCA row and its legend are never offered.
	for port: Variant in _av_ports:
		_set_connector(port as Node3D, false)
	if _av_legend != null:
		(_av_legend as Node3D).visible = false


func _set_connector(node: Node3D, on: bool) -> void:
	if node == null:
		return
	node.visible = on
	if "enabled" in node:
		node.set("enabled", on)
	# A card pulled with a lead in it lets the lead go -- but only once the case has settled: a restore seats plugs first.
	if not on and _settled and node is XRToolsSnapZone and (node as XRToolsSnapZone).has_snapped_object():
		print("[PcModular] %s is gone: its lead drops" % node.name)
		(node as XRToolsSnapZone).drop_object()


## The eject key is the CD tray's: dead without a CD drive.
func _apply_buttons() -> void:
	if _eject_btn != null and is_instance_valid(_eject_btn):
		_eject_btn.set_active(has_drive("cd"))


# ── the hooks the machine asks ──────────────────────────────────────────────────────────────

func configure_controller_ports(port_zones: Array) -> void:
	super.configure_controller_ports(port_zones)
	_controller_zones = port_zones
	# The classic tower keeps the game port's grey recess because it moulds no socket there. Here the board draws its own DA-15 shell, so
	# that box stood INSIDE it as a black block (2026-12-11).
	for zone: Variant in port_zones:
		var recess := (zone as Node).get_node_or_null("PortRecess") as MeshInstance3D if zone is Node else null
		if recess != null:
			recess.hide()


func configure_av_ports(ports: Array) -> void:
	super.configure_av_ports(ports)
	_av_ports = ports


func configure_av_legend(legend: AvLegend) -> void:
	super.configure_av_legend(legend)
	_av_legend = legend


func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	super.configure_buttons(power_btn, reset_btn, eject_btn)
	_eject_btn = eject_btn
	_dress_reset(reset_btn)


## The reset key stands to the LEFT of the power bezel, on the same line (the classic tower has none: its reset was a pinhole). The
## player's build is a PC from the years when the key was a round cap beside the power button, so this one is round: a beige cap
## r 5 mm in a dark ring r 7 mm, with its name printed under it as POWER is. Pressing it is RetroSystem.reset (retro_reset: the
## machine restarts, the core stays loaded; the BIOS screen is not typed again).
const RESET_OFFSET := Vector3(-0.050, 0.0, 0.0)
const RESET_CAP_RADIUS := 0.005
const RESET_RING_RADIUS := 0.007
const RESET_CAP_DEPTH := 0.005
const RESET_RING_COLOR := Color(0.16, 0.16, 0.17)
const RESET_LABEL_COLOR := Color(0.42, 0.40, 0.36)


func _dress_reset(reset_btn: VRButton) -> void:
	if reset_btn == null:
		push_warning("[PcModular] no reset button to place")
		return
	var anchor := get_node_or_null("Front/PowerButtonAnchor") as Node3D
	if anchor == null:
		push_warning("[PcModular] the front has no PowerButtonAnchor: the reset button stays off")
		return
	reset_btn.set_active(true)
	reset_btn.position = anchor.position + RESET_OFFSET
	if reset_btn.has_node("ResetRing"):
		return                                  # already dressed: a second call only keeps it where it is
	reset_btn.depress_depth = 0.003
	reset_btn.depress_axis = Vector3(0, 0, -1)
	reset_btn.scale = Vector3.ONE
	var stand_in_label := reset_btn.get_node_or_null("ButtonLabel") as Node3D
	if stand_in_label != null:
		stand_in_label.hide()
	# The cap: a cylinder turned so its axis is the tower's Z, the way the key travels.
	var cyl := CylinderMesh.new()
	cyl.top_radius = RESET_CAP_RADIUS
	cyl.bottom_radius = RESET_CAP_RADIUS
	cyl.height = RESET_CAP_DEPTH
	cyl.radial_segments = 32
	cyl.rings = 1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = CAP_COLOR
	mat.roughness = 0.5
	var cap := MeshInstance3D.new()
	cap.name = "ShellCap"
	cap.mesh = cyl
	cap.rotation_degrees = Vector3(90, 0, 0)
	cap.set_surface_override_material(0, mat)
	reset_btn.add_child(cap)
	reset_btn.set_button_mesh(cap)
	# The ring in the plate the cap sits in: it does not travel with the cap.
	var ring_mesh := CylinderMesh.new()
	ring_mesh.top_radius = RESET_RING_RADIUS
	ring_mesh.bottom_radius = RESET_RING_RADIUS
	ring_mesh.height = 0.0006
	ring_mesh.radial_segments = 32
	ring_mesh.rings = 1
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = RESET_RING_COLOR
	ring_mat.roughness = 0.8
	var ring := MeshInstance3D.new()
	ring.name = "ResetRing"
	ring.mesh = ring_mesh
	ring.rotation_degrees = Vector3(90, 0, 0)
	ring.position = Vector3(0, 0, 0.0004)
	ring.set_surface_override_material(0, ring_mat)
	reset_btn.add_child(ring)
	var label := Label3D.new()
	label.name = "ResetLabel"
	label.text = "RESET"
	label.font_size = 34
	label.pixel_size = 0.0001
	label.modulate = RESET_LABEL_COLOR
	label.outline_size = 0
	label.shaded = false
	label.position = Vector3(0, -0.0145, 0.0004)
	reset_btn.add_child(label)
	# Its hit box is the cap's and a margin, not the stand-in's 30 mm block, which would lie over the power key.
	var col := reset_btn.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		var box := BoxShape3D.new()
		box.size = Vector3(2.0 * RESET_RING_RADIUS, 2.0 * RESET_RING_RADIUS, 0.02)
		col.shape = box
		col.position = Vector3.ZERO
	print("[PcModular] reset button: round, %.0f mm left of power, at %s" % [-RESET_OFFSET.x * 1000.0, reset_btn.position])


## Tests: a folder the disks are looked for in, in place of the data root's; where the boot stub is written.
var disks_dir_override := ""
var stub_override := ""


func _disks_dir() -> String:
	return disks_dir_override if not disks_dir_override.is_empty() else PcDisks.disks_root()


## The seated disk with an operating system on it (the first), or null.
func os_disk() -> PcPart:
	for part: PcPart in hdd_parts():
		if PcBoot.has_os(_disks_dir(), part.disk_id):
			return part
	return null


## A disk goes INTO the drive: the classic tower's seat leaves 54-58 mm of it standing out in front (so it can be read from across the
## room), which on this case, whose faces stand 0.2305 forward, reads as a floppy hanging off the front. A real drive takes the whole
## disk: its back edge stands FLOPPY_IN_M inside the drive's face (in the slot, in front of its dark back), clear of the 5.25 in latch,
## and the eject brings it out. (It left 22 mm outside until 2026-12-26, which looked like a disk not pushed home.)
const FLOPPY_IN_M := 0.002
const FLOPPY_LENGTH_M := 0.094
const FLOPPY525_LENGTH_M := 0.1333


## The CD-ROM is the machine's disc drive on every platform, so the primary slot is the tray's well; a platform whose media are
## floppies gets its floppy drive as a second one beside it (secondary_media_zone).
func disc_loader() -> int:
	return MediaDimensions.LOADER_TRAY


func forces_disc_loader() -> bool:
	return true


## The PC takes a disc or a disk of any of its platforms: the same Windows CD is in the DOS list and the Windows one.
func also_takes_media_of() -> Array:
	return SystemIds.PC_MEDIA


## The slot of each floppy drive, by the drive's kind: a disk goes in the drive of its own size.
const FLOPPY_SLOTS := {"floppy35": "FloppySlot", "floppy525": "Floppy525Slot"}
const FLOPPY_MEDIA := {MediaForm.KIND_FLOPPY: "floppy35", MediaForm.KIND_FLOPPY_525: "floppy525"}
var _floppy_zones := {}
## kind -> its drive is seated, so its slot is open (as each is built).
var _floppy_drive_there := {"floppy35": true, "floppy525": true}
## kind -> a drive has been in: a room being loaded seats the disk before the drive it is in, and that disk waits for it.
var _floppy_drive_was_in := {}


## The eject springs a disk out to HALF its length (what a real drive's button does: enough to take hold of, not to drop it),
## from FLOPPY_IN_M inside the face.
func _pop_of(is_525: bool) -> float:
	return (FLOPPY525_LENGTH_M if is_525 else FLOPPY_LENGTH_M) * 0.5 + FLOPPY_IN_M


## The floppy drive in use: the one with a disk in it, else the 3.5 in one, else the 5.25 in one. The CASE decides nothing about
## it; a drive is where it is seated.
func floppy_drive() -> PcPart:
	for kind: String in FLOPPY_SLOTS:
		if _disk_in(kind) != null:
			return _floppy_of_kind(kind)
	var drive := _floppy_of_kind("floppy35")
	return drive if drive != null else _floppy_of_kind("floppy525")


## The disk in that floppy drive, or null.
func _disk_in(kind: String) -> Node3D:
	var zone := _floppy_zones.get(kind) as XRToolsSnapZone
	return zone.picked_up_object as Node3D if zone != null and is_instance_valid(zone.picked_up_object) else null


func _floppy_of_kind(kind: String) -> PcPart:
	var main := drive_part(kind)
	if main != null:
		return main
	var extra := seat(EXTRA_SEAT)
	var part := extra.picked_up_object as PcPart if extra != null and is_instance_valid(extra.picked_up_object) else null
	return part if part != null and part.kind() == kind else null


## A disk slot is its DRIVE's mouth: the zone stands at the seated floppy drive's own opening wherever that is, and takes nothing
## where there is no drive.
func _sync_floppy_zones() -> void:
	for kind: String in _floppy_zones:
		_sync_floppy_zone(kind, _floppy_zones[kind] as XRToolsSnapZone)


func _sync_floppy_zone(kind: String, zone: XRToolsSnapZone) -> void:
	var drive := _floppy_of_kind(kind)
	var has := drive != null
	if has and drive.is_inside_tree() and is_inside_tree():
		var at := to_local(drive.global_position)
		var t := zone.transform
		t.origin.x = at.x
		t.origin.y = at.y + float(PcPartLook.FLOPPY_MOUTH_Y[kind])
		t.origin.z = at.z + float(PcPartLook.FLOPPY_FACE_Z[kind]) - FLOPPY_IN_M - _disk_length(kind) * 0.5
		zone.transform = t
	# Only a drive coming or going switches the slot: an eject keeps it shut until a hand has the disk.
	var left: bool = _floppy_drive_was_in.get(kind, false) and not has
	_floppy_drive_was_in[kind] = has
	if has != _floppy_drive_there[kind]:
		_floppy_drive_there[kind] = has
		zone.enabled = has
		print("[PcModular] %s drive %s: its slot is %s" % [kind, "seated" if has else "gone", "open" if has else "shut"])
		if left:
			_drop_disk_of_gone_drive(kind)


## The drive was pulled with a disk in it. A shut slot lets nothing take what it holds, so the disk would hang where the drive's mouth
## was: it is let go in front of the case instead, and the machine hears it leave as from any eject.
func _drop_disk_of_gone_drive(kind: String) -> void:
	var disk := _disk_in(kind)
	if disk == null:
		return
	(_floppy_zones[kind] as XRToolsSnapZone).drop_object()
	if disk.is_inside_tree() and is_inside_tree():
		disk.global_position += global_basis.z.normalized() * (_disk_length(kind) + FLOPPY_IN_M)
	print("[PcModular] the %s drive left with %s in it: the disk is let go in front of the case" % [kind, disk.name])


static func _disk_length(kind: String) -> float:
	return FLOPPY525_LENGTH_M if kind == "floppy525" else FLOPPY_LENGTH_M


## Every disk size has a drive of its own here, so both ejects work.
func _loads_from(_is_525: bool) -> bool:
	return true


func _slot_of(is_525: bool) -> XRToolsSnapZone:
	return _floppy_zones.get("floppy525" if is_525 else "floppy35") as XRToolsSnapZone


## A drive part's button was pressed: a floppy drive's eject (the 3.5 in button, the 5.25 in latch) -- the same path a hand pulling the disk
## takes, then the disk is left half out for a hand to take.
func drive_button_pressed(kind: String) -> void:
	if kind == "floppy35" or kind == "floppy525":
		_on_floppy_eject(kind == "floppy525")


## The 5.25 in latch turns on the drive part itself.
func _turn_latch(open: bool) -> void:
	var drive := _floppy_of_kind("floppy525")
	if drive != null:
		drive.turn_latch(open)


func configure_cartridge_slot(slot: Node3D) -> void:
	var pivot: Node3D = $TrayPivot
	slot.position = pivot.transform * (pivot.get_node("DiscSeat") as Node3D).position
	var v := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if v != null:
		v.visible = false
	if not _floppy_zones.is_empty():
		return
	for kind: String in FLOPPY_SLOTS:
		_build_floppy_slot(slot, kind)
	print("[PcModular] floppy drives: a slot each beside the CD tray, a disk goes in %.0f mm past the drive's face" % (FLOPPY_IN_M * 1000.0))


## A floppy drive is a zone of its own, built like the primary one (a copy of it) and seated where the tower puts that size of
## floppy. The snap zone seats media by its centre: half the disk's length behind the point it should reach.
func _build_floppy_slot(slot: Node3D, kind: String) -> void:
	# Without its signals (the machine's own handlers are on the primary), groups and the rest: a plain copy of the node and its shapes.
	var zone := slot.duplicate(Node.DUPLICATE_SCRIPTS | Node.DUPLICATE_USE_INSTANTIATION) as XRToolsSnapZone
	zone.name = FLOPPY_SLOTS[kind]
	slot.get_parent().add_child(zone)
	var t := ($Front/Floppy525Seat as Node3D).transform if kind == "floppy525" else ($Front/FloppySeat as Node3D).transform
	t.origin.z = PcCaseLayout.EXTRA_FRONT_Z - FLOPPY_IN_M - _disk_length(kind) * 0.5
	zone.transform = t
	zone.enabled = true
	_floppy_zones[kind] = zone
	var host := get_parent()
	if host != null and host.has_method("attach_secondary_slot"):
		host.call("attach_secondary_slot", zone)
	zone.has_picked_up.connect(func(_what: Node3D) -> void:
		if kind == "floppy525":
			_turn_latch(false))


func drive_slots() -> bool:
	return true


## Windows shut down, or the game ended: the PC is off, not a DOSBox screen that hangs.
func powers_off_on_core_quit() -> bool:
	return true


func floppy_zone() -> XRToolsSnapZone:
	for kind: String in FLOPPY_SLOTS:
		if _disk_in(kind) != null:
			return _floppy_zones[kind] as XRToolsSnapZone
	return _slot_of(_floppy_of_kind("floppy35") == null and _has_floppy("floppy525"))


func is_floppy_zone(zone: XRToolsSnapZone) -> bool:
	return zone != null and _floppy_zones.values().has(zone)


## A disk goes in the floppy drive of its size (a disc in the tray).
func secondary_media_zone(media: Node3D) -> XRToolsSnapZone:
	if media == null:
		return null
	var kind := str(media.call("kind")) if media.has_method("kind") else str(media.get("media_kind"))
	return _floppy_zones.get(FLOPPY_MEDIA.get(kind, "")) as XRToolsSnapZone


## The floppy drive's zone where there is one (the eject controls work on it), else the tray's.
func _host_slot() -> XRToolsSnapZone:
	return floppy_zone() if not _floppy_zones.is_empty() else super()


## What this PC boots with `media_path` in its drive (PcBoot.plan). An OS boot also makes the stub content the core is handed
## (`content`): if it cannot be written the PC falls back to what the media says.
func boot_plan(media_path: String) -> Dictionary:
	var disk := os_disk()
	var result := _decide(media_path)
	if str(result["kind"]) == PcBoot.KIND_OS:
		var content := stub_override if not stub_override.is_empty() else PcBoot.stub_path(CoreDownloadManager.default_core_root())
		if PcBoot.write_stub(content):
			result["content"] = content
		else:
			push_error("[PcModular] the boot stub cannot be written: the operating system on disk %s is not started" % disk.disk_id)
			result = PcBoot.plan("", media_path)
	print("[PcModular] boot plan: %s (media: %s)" % [result["kind"], media_path.get_file() if not media_path.is_empty() else "none"])
	return result


## The decision alone (no files written): what the POST says and how long it is held.
func _decide(media_path: String) -> Dictionary:
	var disk := os_disk()
	return PcBoot.plan(disk.disk_id if disk != null else "", media_path, boot_choice)


## The media in the drives at this power-on and the startup menu's answer: set by RetroSystem before the boot is decided, reset each time.
var startup_media: Array = []
var boot_choice := ""


func begin_startup(media_paths: Array) -> void:
	startup_media = media_paths.duplicate()
	boot_choice = ""


## The startup menu's items ({"label", "choice"}: the path of a game, or PcBoot.CHOICE_OS), [] when nothing is asked. The
## last is "Start computer normally", which a timeout takes.
func startup_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var disk := os_disk()
	if disk == null or not PcBoot.needs_choice(disk.disk_id, startup_media):
		return out
	var games := PcBoot.games(startup_media)
	for path in games:
		var label := "Start .%s game" % path.get_extension().to_lower() if games.size() == 1 else "Start %s" % path.get_file().get_basename()
		if PcBoot.is_scummvm(path):
			label = "Start ScummVM: %s" % path.get_file().get_basename()
		elif games.size() > 1 and games.any(PcBoot.is_scummvm):
			label = "Start %s: %s" % [path.get_extension().to_upper(), path.get_file().get_basename()]
		out.append({"label": label.left(50), "choice": path})
	out.append({"label": "Start computer normally", "choice": PcBoot.CHOICE_OS})
	return out


## What the menu says above its items.
func startup_intro() -> Array[String]:
	var games := PcBoot.games(startup_media)
	if games.any(PcBoot.is_scummvm):
		return ["Choose a game or start the installed operating system."]
	if games.size() == 1:
		return ["You have both a .%s game inserted and an OS Disk" % games[0].get_extension().to_lower()]
	return ["You have %d game archives inserted and an OS Disk" % games.size()]


## The POST before the core: the build as the BIOS finds it, then which way the machine boots (PcPost).
func pre_core_lines(media_path: String) -> Array[String]:
	var disks: Array = []
	for part: PcPart in hdd_parts():
		var bytes := 0
		if not part.disk_id.is_empty():
			var path := PcDisks.disk_path(_disks_dir(), part.disk_id)
			if FileAccess.file_exists(path):
				var f := FileAccess.open(path, FileAccess.READ)
				if f != null:
					bytes = int(f.get_length())
		disks.append(PcPost.disk_label(part.disk_id, bytes))
	var d := Time.get_date_dict_from_system()
	var stamp := "%02d/%02d/%04d" % [d["month"], d["day"], d["year"]]
	var kind := str(_decide(media_path)["kind"])
	if not startup_items().is_empty() and boot_choice.is_empty():
		kind = PcPost.KIND_CHOICE
	var lines := PcPost.lines(_build, disks, PcPost.media_name(media_path), stamp, kind)
	print("[PcModular] POST: %s" % ", ".join(PackedStringArray(PcPost.boot_lines(disks, PcPost.media_name(media_path), kind))))
	return lines


## How long the screen is held once typed: an error stays until the player switches the computer off (negative = for ever).
func pre_core_hold(media_path: String) -> float:
	return -1.0 if str(_decide(media_path)["kind"]) == PcBoot.KIND_NONE else 1.0


## The power-on sounds: the BIOS beep and the fan as the POST starts, then the drive the machine boots from reading.
func pre_core_started(_media_path: String) -> void:
	_sfx().play(PcSfxBank.BEEP, 1.0, 2.0)
	if _has_floppy("floppy35") or _has_floppy("floppy525"):
		_post_seek = get_tree().create_timer(0.32)
		_post_seek.timeout.connect(_seek_floppy)
	_sfx().fan(true)


var _post_seek: SceneTreeTimer


func _seek_floppy() -> void:
	_post_seek = null
	var drive := floppy_drive()
	if drive == null:
		drive = _floppy_of_kind("floppy35") if _has_floppy("floppy35") else _floppy_of_kind("floppy525")
	if drive != null:
		_sfx().calibrate_floppy(drive.find_child("Led", true, false) as MeshInstance3D)


func drive_read(kind: StringName) -> void:
	if kind == &"hdd":
		_sfx().read_drive(kind, _drive_led)
		return
	var drive := drive_part("cd") if kind == &"cd" else floppy_drive()
	if drive != null:
		_sfx().read_drive(kind, drive.find_child("Led", true, false) as MeshInstance3D)


func pre_core_finished(media_path: String) -> void:
	var plan := _decide(media_path)
	if plan["kind"] == PcBoot.KIND_OS:
		drive_read(&"hdd")
	elif plan["kind"] == PcBoot.KIND_MEDIA:
		var kind := media_sound_of(str(plan["media"]))
		if not kind.is_empty():
			drive_read(kind)


## "floppy", "cd" or "" for the medium a path is.
static func media_sound_of(media_path: String) -> String:
	match media_path.get_extension().to_lower():
		"img", "ima", "dsk", "vfd", "flp", "fdi":
			return "floppy"
		"iso", "cue", "chd", "mdf", "nrg":
			return "cd"
	return ""


# --- the CD tray -----------------------------------------------------------------------------------------
# The tray is the machine's own disc drive on every platform (disc_loader below: SystemTray / MediaTray build it as for any
# console); its slide is the tower's (play_open / play_close), and here it makes its sound.

func play_open() -> void:
	super.play_open()
	_sfx().play(PcSfxBank.TRAY, 1.0, -2.0)


func play_close() -> void:
	super.play_close()
	_sfx().play(PcSfxBank.TRAY, 0.93, -3.0)


func _sfx() -> PcSfx:
	return PcSfx.of(self)


func on_power_on() -> void:
	super.on_power_on()
	_set_led(_drive_led, false, Color(1.0, 0.48, 0.06))
	_sfx().fan(true)


func on_power_off() -> void:
	if _post_seek != null:
		_post_seek.timeout.disconnect(_seek_floppy)
		_post_seek = null
	super.on_power_off()
	_sfx().stop_drives()
	_sfx().fan(false)


## The media kinds the drives in the case take: no drive of a kind, no media of it (a disc has nowhere to go
## without a CD-ROM, a floppy without its drive). Nothing seated at all is "none", which no medium is.
func accepted_media_kinds() -> Array:
	var out: Array = []
	if has_drive("cd"):
		out.append(MediaForm.KIND_DISC)
	if _has_floppy("floppy35"):
		out.append(MediaForm.KIND_FLOPPY)
	if _has_floppy("floppy525"):
		out.append(MediaForm.KIND_FLOPPY_525)
	if out.is_empty():
		out.append("none")
	return out


## What the parts pin on the core: the processor, the memory, the video and sound cards. Nothing while the build is
## incomplete (the machine will not start; power_gap says why).
func get_forced_core_options() -> Dictionary:
	return PcBuild.options(_build) if _problems.is_empty() else {}


## RETROK_* codes (libretro.h): the keys DOSBox Pure ignores (Super/Windows, Menu) and the chords Windows 9x answers them with.
const RETROK_LCTRL := 306
const RETROK_LSHIFT := 304
const RETROK_ESC := 27
const RETROK_F10 := 291
const RETROK_LSUPER := 311
const RETROK_RSUPER := 312
const RETROK_MENU := 319

## DOSBox Pure reads neither the Windows keys nor the Menu key (measured with Windows 98: Ctrl+Esc opens the Start menu, the Super key
## does nothing), so a PC's Super is the chord Windows 9x has for it, Ctrl+Esc, and Menu is Shift+F10, the context menu.
func core_key_chord(retrok: int) -> Array[int]:
	match retrok:
		RETROK_LSUPER, RETROK_RSUPER:
			return [RETROK_LCTRL, RETROK_ESC]
		RETROK_MENU:
			return [RETROK_LSHIFT, RETROK_F10]
	return []


## The reset key restarts the whole machine: off, then on (the BIOS screen, the boot decision and the disks' staging all run again).
func reset_is_power_cycle() -> bool:
	return true


## The POST a machine with a part missing refuses to start with, "" when it is whole.
func power_gap() -> String:
	return PcBuild.post_message(_problems)
