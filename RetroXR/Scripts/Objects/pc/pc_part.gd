## PcPart — one part of a modular PC (docs/dev/pc.md, Phase 3): a board, a processor, a memory stick,
## a card, a drive or a hard disk, a pickable of its own with a PcPartCatalog row.
##
## ONE class for all of them: what a part IS is its row (`part_id`, saved), and what it can hold is its
## kind. A BOARD carries the sockets the others go in -- a processor socket, memory slots, card slots,
## each a snap zone in ScenePersistence.MOD_ZONE_GROUP so a save keeps what is in it -- and the case
## carries the seats the board, the drives and the disks go in (RetroSystemModelPCModular). Nothing
## here decides what the machine is: PcBuild reads the rows off what is seated.
##
## Frame: the part's ORIGIN is where it seats and its +Y is up out of the socket (a card's edge
## connector, a stick's pins, a board's PCB), so a zone with an identity turn holds it standing; a
## drive's is its middle with the FRONT +Z. PcPartLook.body_center says where the body stands from it.
class_name PcPart
extends XRToolsPickable

const SNAP_ZONE_SCENE := preload("res://addons/godot-xr-tools/objects/snap_zone.tscn")

## Every part joins this; and "pc_part_<kind>" for its kind (a zone requires the kind it takes), and "pc_part_card"
## for the three kinds of card, which share a slot.
const GROUP := "pc_part"
const CARD_GROUP := "pc_part_card"

## How close a part is let go to its socket to be taken by it.
const CAPTURE := 0.05

## What a part is: a PcPartCatalog id. Set BEFORE it enters the tree: the body is built from it in _ready.
@export var part_id := ""

## A hard disk's identity: the file it is lives in <data root>/pc_disks/<disk_id>.vhd (PcDisks). Made when the disk is first
## mounted for a run and saved with the part, so the same object finds its system again in any room and any PC.
@export var disk_id := ""

## What is written on a hard disk's sticker (PcDisks.clean_label); "" shows PcDisks.DEFAULT_LABEL. Saved with the part.
@export var disk_label := ""

## The FAT volume label the guest had written on the disk the last time it was read (PcVolumeLabel), kept so that a sticker the player
## then rewrote by hand stays until the guest renames the volume again. Saved with the part.
@export var disk_volume := ""

## True (the default): the sticker follows the volume label the operating system gives the disk (Windows' "D:" renamed, DOS's
## `LABEL`). Off, the sticker keeps what the player wrote and the guest's label is only recorded. Writing a name in the disk's menu
## switches it off; its Label row says so and puts it back. Saved with the part (only when off). The size line is never affected.
@export var disk_label_auto := true

## The capacity the disk's file declared the last time it was readable (the file is out of reach while a run holds it).
var _disk_bytes := 0

## A hand takes a seated part from anywhere on its body, this far round it as well (XRToolsSnapZone.reach_box): the zone's
## own ball is 5-10 cm round the origin, which a desktop hand cannot be put inside and a headset hand misses on a big board.
const REACH_MARGIN := 0.02

## Something seated in, or taken out of, one of this board's sockets (the case watches a seated board).
signal parts_changed

var _zones: Array[XRToolsSnapZone] = []
var _kind := ""


## A catalog label as a node name: the characters Godot refuses in one taken out ("CPU: Intel 486DX-33" -> "CPU Intel 486DX-33").
static func node_name_of(id: String) -> String:
	var text := PcPartCatalog.label_of(id) if PcPartCatalog.has(id) else ""
	for bad in [":", ".", "@", "/", "\"", "%"]:
		text = text.replace(bad, "")
	return text.strip_edges()


static func group_of_kind(kind: String) -> String:
	return "pc_part_" + kind


func _ready() -> void:
	_kind = PcPartCatalog.kind_of(part_id)
	# Named for what it is ("CPU Intel Pentium III 500"), in the tree, in the logs and wherever a name is shown.
	var shown := node_name_of(part_id)
	if not shown.is_empty():
		name = shown
	_build()
	super._ready()
	_start_label_watch()
	if _kind == "hdd":
		PcDisks.migrate_legacy_async()
	add_to_group("spawned")
	add_to_group(GROUP)
	_build_face_buttons()
	if not _kind.is_empty():
		add_to_group(group_of_kind(_kind))
		if PcPartCatalog.CARDS.has(_kind):
			add_to_group(CARD_GROUP)


## A floppy drive's own controls, on its own face: the 3.5 in drive's eject button and the 5.25 in drive's turning latch. The case
## is dumb: it builds none, a drive brings what it has and tells the case it was pressed (RetroSystemModelPCModular.drive_button_pressed).
const FACE_BUTTONS := {"floppy35": "Eject", "floppy525": "Latch"}
## How far past its key a face button is pressed (each side), and how thick it is at least: the keys are 6 mm tall.
const FACE_BUTTON_MARGIN := 0.0015
const LATCH_OPEN_TURN := PI * 0.5
const LATCH_TURN_SEC := 0.16

var _latch_tween: Tween = null


func _build_face_buttons() -> void:
	if not FACE_BUTTONS.has(_kind):
		return
	var look := get_node_or_null("Look") as Node3D
	var key: String = FACE_BUTTONS[_kind]
	var mesh := look.find_child(key, true, false) as MeshInstance3D if look != null else null
	if mesh == null:
		push_warning("[PcPart] %s: no %s on its face to make a button of" % [part_id, key])
		return
	var b := VRButton.new()
	b.name = key + "Button"
	b.position = mesh.position
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	var box := mesh.get_aabb().grow(FACE_BUTTON_MARGIN)
	shape.size = box.size
	col.shape = shape
	col.position = box.get_center()
	b.add_child(col)
	mesh.get_parent().remove_child(mesh)
	mesh.name = "ButtonMesh"
	mesh.position = Vector3.ZERO
	b.add_child(mesh)
	b.depress_axis = Vector3(0, 0, -1)
	b.depress_depth = 0.0012
	look.add_child(b)
	b.button_pressed.connect(_on_face_button)


## The case this drive is seated in, whose `drive_button_pressed` a press goes to; null on a loose part.
func host_case() -> Node:
	var zone := get_picked_up_by() as XRToolsSnapZone
	var node: Node = zone
	while node != null:
		if node.has_method("drive_button_pressed"):
			return node
		node = node.get_parent()
	return null


func _on_face_button() -> void:
	var model := host_case()
	if model == null:
		print("[PcPart] %s: its button pressed, but it is not in a case: nothing to eject" % part_id)
		return
	print("[PcPart] %s: its button pressed" % part_id)
	model.call("drive_button_pressed", _kind)


## The 5.25 in drive's latch turns across the slot (shut) or a quarter turn (open).
func turn_latch(open: bool) -> void:
	var lever := find_child("LatchButton", true, false) as Node3D
	if lever == null:
		return
	if _latch_tween != null and _latch_tween.is_valid():
		_latch_tween.kill()
	_latch_tween = create_tween()
	_latch_tween.tween_property(lever, "rotation:z", LATCH_OPEN_TURN if open else 0.0, LATCH_TURN_SEC) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func kind() -> String:
	return _kind


var _shut_in := false


## Shut in a case, nothing of a part is drawn but what shows outside it: a card's bracket, a board's sockets and their plate, a drive's face
## (PcPartLook.INSIDE_GROUP is the rest). The case says when, and says so again when the part leaves it (RetroSystemModelPCModular).
func set_shut_in(on: bool) -> void:
	if on == _shut_in:
		return
	_shut_in = on
	var look := get_node_or_null("Look")
	if look == null:
		return
	for n: Node in look.get_children():
		if n.is_in_group(PcPartLook.INSIDE_GROUP):
			(n as Node3D).visible = not on


func is_shut_in() -> bool:
	return _shut_in


# ── a hard disk's sticker ───────────────────────────────────────────────────────────────────

## The name on the sticker.
func disk_title() -> String:
	return disk_label if not disk_label.is_empty() else PcDisks.DEFAULT_LABEL


## The capacity line: the file's virtual size, "NEW" while there is no image.
func disk_size_line() -> String:
	if PcDisks.is_valid_id(disk_id):
		var bytes := PcDisks.virtual_size(PcDisks.disk_path(PcDisks.disks_root(), disk_id))
		if bytes > 0:
			_disk_bytes = bytes
	return PcDisks.size_text(_disk_bytes)


## The player wrote a name: the sticker keeps it from now on (the automatic label is switched off). Returns what the sticker took.
func set_disk_label(text: String) -> String:
	var clean := PcDisks.clean_label(text)
	if clean == disk_label:
		return disk_label
	if disk_label_auto:
		print("[PcDisk] %s: a name written by hand, the label stays as written (automatic label off)" % name)
		disk_label_auto = false
	return _write_label(clean)


func _write_label(clean: String) -> String:
	if clean == disk_label:
		return disk_label
	print("[PcDisk] %s: sticker '%s' -> '%s'" % [name, disk_label, clean])
	disk_label = clean
	refresh_disk_label()
	return disk_label


## The guest's volume label was read. It is recorded, and with the automatic label on it goes on the sticker whenever it differs
## from what is there. "" (no label, or "NO NAME") changes nothing. Returns true when the sticker took it.
func note_volume_label(text: String) -> bool:
	var clean := PcDisks.clean_label(text)
	if clean.is_empty():
		return false
	if clean != disk_volume:
		print("[PcDisk] %s: the disk's own label is now '%s' (was '%s')" % [name, clean, disk_volume])
		disk_volume = clean
	if not disk_label_auto:
		return false
	if clean == disk_label:
		return false
	_write_label(clean)
	return true


## Where the label was last read from: the file's modified time, so a disk is read again only after something wrote it.
var _label_mtime := 0
## Tests: the folder the disk's file is looked for in, in place of the data root's pc_disks.
var disks_dir_override := ""
var _label_timer: Timer = null
const LABEL_WATCH_SEC := 2.0


## With the automatic label on: read the label out of the disk's file when the file is home (in the disks folder) and has been
## written since the last read. Cheap (one stat) when nothing changed, so it runs on a timer: the sticker follows the guest by itself.
func sync_volume_label(force := false) -> bool:
	if _kind != "hdd" or not disk_label_auto or not PcDisks.is_valid_id(disk_id):
		return false
	var path := PcDisks.disk_path(disks_dir_override if not disks_dir_override.is_empty() else PcDisks.disks_root(), disk_id)
	var stamp := FileAccess.get_modified_time(path) if FileAccess.file_exists(path) else 0
	if stamp == 0 or (stamp == _label_mtime and not force):
		return false
	_label_mtime = stamp
	return note_volume_label(PcVolumeLabel.read(path))


func _start_label_watch() -> void:
	if _kind != "hdd" or _label_timer != null:
		return
	_label_timer = Timer.new()
	_label_timer.name = "VolumeLabelWatch"
	_label_timer.wait_time = LABEL_WATCH_SEC
	_label_timer.timeout.connect(func() -> void: sync_volume_label())
	add_child(_label_timer)
	_label_timer.start()


## Draw the sticker again (the name changed, or an install made the image and the size is known now).
func refresh_disk_label() -> void:
	if _kind != "hdd":
		return
	PcPartLook.write_sticker(get_node_or_null("Look") as Node3D, disk_title(), disk_size_line())


## Menu rows (ObjectOptionsPanel): a hard disk's name is editable.
func options_text() -> Array:
	if _kind != "hdd":
		return []
	return [{"caption": "Label (written on the disk's sticker)", "text": disk_title(), "max": PcDisks.LABEL_MAX}]


func options_set_text(row: int, text: String) -> void:
	if _kind == "hdd" and row == 0:
		set_disk_label(text)


## Every disk id some PcPart in the room holds (this one included).
func _claimed_ids() -> Array:
	var out: Array = []
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var other := node as PcPart
		if other != null and not other.disk_id.is_empty():
			out.append(other.disk_id)
	return out


func _disks_folder() -> String:
	return disks_dir_override if not disks_dir_override.is_empty() else PcDisks.disks_root()


const IMAGE_ROWS_MAX := 6
const IMAGE_LIST_SEC := 1.5
var _images: Array = []
var _images_at := -100.0


## The images no disk of this room holds, the list at most IMAGE_LIST_SEC old: [{file, id, text}] (id "" for a file not named like
## ours; text: its name, size and the guest's label).
func unclaimed_images() -> Array:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _images_at < IMAGE_LIST_SEC:
		return _images
	_images_at = now
	_images = []
	if not is_inside_tree():
		return _images
	var dir := _disks_folder()
	for file: String in PcDisks.unclaimed(dir, _claimed_ids()):
		if _images.size() >= IMAGE_ROWS_MAX:
			break
		var path := dir.path_join(file)
		var text := "%s  %s" % [file.get_basename(), PcDisks.size_text(PcDisks.virtual_size(path))]
		var volume := PcVolumeLabel.read(path)
		if not volume.is_empty():
			text += "  " + volume
		var own := file.get_basename()
		_images.append({"file": file, "id": own if PcDisks.is_valid_id(own) and file == "%s.vhd" % own else "", "text": text})
	return _images


## Is a machine this disk is seated in running? Its image is lent to the core then, and the disk stays as it is.
func _machine_running() -> bool:
	for node: Node in get_tree().get_nodes_in_group("spawned"):
		var sys := node as RetroSystem
		if sys == null or not sys.is_powered_on:
			continue
		var model := sys.get_model()
		if model != null and model.has_method("hdd_parts") and (model.call("hdd_parts") as Array).has(self):
			return true
	return false


## Give this disk an image no other disk holds, by file name in the disks folder. A file named like ours keeps its name; any other is
## renamed (moved, never copied) to a new id of this disk's. The disk's OWN image is not touched: it stays in the folder and is offered
## the same way from then on. Refused (logged) while the machine runs, for an image another disk holds, or one that is not there.
func associate_image(file: String) -> bool:
	if _kind != "hdd" or file.is_empty():
		return false
	if _machine_running():
		push_warning("[PcDisk] %s: the machine is running; the disk image is not changed" % name)
		return false
	var own := file.get_basename()
	var named_like_ours := PcDisks.is_valid_id(own) and file == "%s.vhd" % own
	if named_like_ours and own == disk_id:
		return false
	if named_like_ours and _claimed_ids().has(own):
		push_warning("[PcDisk] %s: image %s belongs to another disk of this room" % [name, file])
		return false
	var id := PcDisks.adopt_file(_disks_folder(), file, _claimed_ids())
	if id.is_empty():
		return false
	print("[PcDisk] %s: disk image %s -> %s (the old one stays in the disks folder)" % [name, disk_id, id])
	disk_id = id
	_label_mtime = 0
	_images_at = -100.0
	# The sticker follows the new image: its own name while the automatic label is on; a foreign file with no name inside shows its file name.
	if disk_label_auto:
		disk_volume = ""
		if not sync_volume_label(true) and not named_like_ours:
			_write_label(PcDisks.clean_label(own))
	refresh_disk_label()
	return true


## The switch: the sticker follows the operating system's label (On, the default) or keeps what the player wrote (Off).
func options_choices() -> Array:
	if _kind != "hdd":
		return []
	var rows: Array = []
	# Which image this disk is: its own (the first, down) or one of the images no disk of the room holds.
	var images := unclaimed_images()
	if not images.is_empty():
		var items: Array = ["This disk's own image"]
		for img: Variant in images:
			items.append(str((img as Dictionary)["text"]))
		rows.append({"caption": "Disk image", "kind": "dropdown", "items": items, "selected": 0,
			"note": "Images no disk in this room holds (copied in, or left by a disk taken out). Pick one to put its system on this disk: a file not named like ours is renamed, never copied. The old image is kept and can be picked again."})
	rows.append({
		"caption": "Label from the operating system",
		"kind": "toggle",
		"items": ["On", "Off"],
		"selected": 0 if disk_label_auto else 1,
		"note": "On: the sticker takes the name Windows or DOS gives the disk. Off: it keeps what you write. The size is always shown.",
	})
	return rows


func options_choose(row: int, item: int) -> void:
	if _kind != "hdd":
		return
	var images := unclaimed_images()
	if not images.is_empty():
		if row == 0:
			if item >= 1 and item <= images.size():
				associate_image(str((images[item - 1] as Dictionary)["file"]))
			return
		row -= 1
	if row != 0:
		return
	var on := item == 0
	if on == disk_label_auto:
		return
	disk_label_auto = on
	print("[PcDisk] %s: automatic label %s" % [name, "on" if on else "off"])
	if on:
		# Back on: the guest's label is read again now, or (a disk the guest never named) the last one seen is put back.
		if not sync_volume_label(true) and not disk_volume.is_empty():
			note_volume_label(disk_volume)


func options_info() -> Array:
	if _kind != "hdd":
		return []
	return [["Capacity", disk_size_line()]]


func label() -> String:
	return PcPartCatalog.label_of(part_id)


func _build() -> void:
	var r := PcPartCatalog.row(part_id)
	if r.is_empty():
		push_warning("[PcPart] no part '%s' in PcPartCatalog -- an empty body" % part_id)
		return
	var size: Vector3 = r["size"]
	mass = clampf(size.x * size.y * size.z * 900.0, 0.03, 1.2)
	var centre := PcPartLook.body_center(part_id)
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col == null:
		col = CollisionShape3D.new()
		col.name = "CollisionShape3D"
		add_child(col)
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	col.position = centre
	# What a hand's ray finds: the same box, a little fatter, so a thin card is not a pixel to aim at.
	var pointer := get_node_or_null("PointerArea") as CollisionObject3D
	if pointer != null:
		var hit := CollisionShape3D.new()
		var fat := BoxShape3D.new()
		fat.size = size + Vector3(0.012, 0.012, 0.012)
		hit.shape = fat
		hit.position = centre
		pointer.add_child(hit)
	var look := Node3D.new()
	look.name = "Look"
	add_child(look)
	PcPartLook.build(look, part_id)
	refresh_disk_label()
	if _kind == "board":
		_build_board_sockets(r)
	print("[PcPart] built %s (%s, %.0f x %.0f x %.0f mm)" % [part_id, _kind, size.x * 1000.0, size.y * 1000.0, size.z * 1000.0])


# ── a board's sockets ───────────────────────────────────────────────────────────────────────

func _zone(zone_name: String, at: Vector3, basis: Basis, require: String, accepts: Callable) -> XRToolsSnapZone:
	var zone := SNAP_ZONE_SCENE.instantiate() as XRToolsSnapZone
	zone.name = zone_name
	# A save keeps what is in it (ScenePersistence: a zone in this group has its occupant recorded as attached).
	zone.add_to_group(ScenePersistence.MOD_ZONE_GROUP)
	zone.snap_require = require
	zone.snap_filter = accepts
	zone.grab_distance = CAPTURE
	add_child(zone)
	zone.transform = Transform3D(basis, at)
	zone.has_picked_up.connect(func(p: Node3D) -> void:
		give_reach(zone, p as PcPart)
		_on_parts_changed(zone_name, true))
	zone.has_dropped.connect(func() -> void:
		clear_reach(zone)
		_on_parts_changed(zone_name, false))
	_zones.append(zone)
	return zone


func _build_board_sockets(r: Dictionary) -> void:
	_zone("Cpu", PcCaseLayout.cpu_socket_at(), Basis.IDENTITY, group_of_kind("cpu"), _accepts_cpu)
	for i in int(r["ram_slots"]):
		_zone("Ram%d" % i, PcCaseLayout.ram_slot_at(i), PcCaseLayout.ram_basis(), group_of_kind("ram"), _accepts_ram)
	var slots: Array = r["slots"]
	for i in slots.size():
		var bus := str(slots[i])
		_zone("Slot%d" % i, PcCaseLayout.card_slot_at(i, bus), Basis.IDENTITY, CARD_GROUP, _accepts_card.bind(bus))


func _accepts_cpu(obj: Node3D) -> bool:
	var part := obj as PcPart
	if part == null:
		return false
	var classes: Array = PcPartCatalog.field(part_id, "cpu_classes", [])
	return classes.has(PcPartCatalog.field(part.part_id, "cpu_class", ""))


func _accepts_ram(obj: Node3D) -> bool:
	var part := obj as PcPart
	return part != null and PcPartCatalog.field(part.part_id, "ram_kind", "") == PcPartCatalog.field(part_id, "ram_kind", "x")


## A slot of `bus` takes a card of that bus; one video and one sound card at most (the build reads the first of each,
## and a second would sit in a slot doing nothing the player can see), one Voodoo.
func _accepts_card(obj: Node3D, bus: String) -> bool:
	var part := obj as PcPart
	if part == null or str(PcPartCatalog.field(part.part_id, "bus", "")) != bus:
		return false
	var kind := part.kind()
	for held: PcPart in seated_parts():
		if held != part and held.kind() == kind:
			return false
	return true


func _on_parts_changed(zone_name: String, seated: bool) -> void:
	print("[PcPart] %s: %s %s" % [part_id, zone_name, "filled" if seated else "emptied"])
	parts_changed.emit()


## The hand reach a seat gives the part in it: its body's box in the zone's frame (the part sits at the zone's own
## transform), a margin round it, and the zone's ball grown to hold the box so the hand's area sees the zone anywhere on it.
## `gate` (a world point -> bool) is asked of a hand already inside.
static func give_reach(zone: XRToolsSnapZone, part: PcPart, gate := Callable()) -> void:
	if zone == null or part == null:
		return
	var size: Vector3 = PcPartCatalog.field(part.part_id, "size", Vector3.ZERO)
	if size == Vector3.ZERO:
		return
	var center := PcPartLook.body_center(part.part_id)
	var core := AABB(center - size * 0.5, size)
	zone.reach_core = core
	zone.reach_box = core.grow(REACH_MARGIN)
	zone.reach_gate = gate.bind(zone) if gate.is_valid() else Callable()
	var far := 0.0
	for i in 8:
		far = maxf(far, zone.reach_box.get_endpoint(i).length())
	var shape := zone.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape != null and shape.shape is SphereShape3D:
		(shape.shape as SphereShape3D).radius = maxf(zone.grab_distance, far)


static func clear_reach(zone: XRToolsSnapZone) -> void:
	if zone == null:
		return
	zone.reach_box = AABB()
	zone.reach_core = AABB()
	zone.reach_gate = Callable()
	var shape := zone.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape != null and shape.shape is SphereShape3D:
		(shape.shape as SphereShape3D).radius = zone.grab_distance


## A hand inside a part seated in this BOARD's socket is reaching for that part, not for the board under it.
func _board_gate(hand: Vector3, _zone: XRToolsSnapZone) -> bool:
	for z: XRToolsSnapZone in _zones:
		if is_instance_valid(z.picked_up_object) and z.reaches(hand) >= 0.0:
			return false
	return true


## The sockets take parts and give them up only while the case is open (RetroSystemModelPCModular): a closed one
## keeps its insides, and everything seated in them with it.
func set_sockets_enabled(on: bool) -> void:
	for zone: XRToolsSnapZone in _zones:
		zone.enabled = on
		var held := zone.picked_up_object as PcPart if is_instance_valid(zone.picked_up_object) else null
		if held != null:
			held.enabled = on


## Every part seated in this board's sockets.
func seated_parts() -> Array[PcPart]:
	var out: Array[PcPart] = []
	for zone: XRToolsSnapZone in _zones:
		var held := zone.picked_up_object as PcPart if is_instance_valid(zone.picked_up_object) else null
		if held != null:
			out.append(held)
	return out


## The zone named `zone_name` ("Cpu", "Ram0", "Slot2"), or null.
func socket(zone_name: String) -> XRToolsSnapZone:
	for zone: XRToolsSnapZone in _zones:
		if zone.name == zone_name:
			return zone
	return null


func sockets() -> Array[XRToolsSnapZone]:
	return _zones


## What this BOARD has in it, as a PcBuild build (its own id as the board). Drives belong to the case.
func installed_build() -> Dictionary:
	var build := PcBuild.make(part_id)
	for held: PcPart in seated_parts():
		match held.kind():
			"cpu":
				build["cpu"] = held.part_id
			"ram":
				(build["ram"] as Array).append(held.part_id)
			"video", "voodoo", "sound":
				(build["cards"] as Array).append(held.part_id)
	return build
