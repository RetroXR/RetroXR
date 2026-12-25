## NetObjectSync — host-authoritative shared-world sync (multiplayer M2).
##
## Fixed-path child of NetworkManager ("ObjectSync") so RPC node paths match on
## every peer. The wire format for objects is ScenePersistence's serializer
## (dict entries + two-pass restore), keyed by host-allocated net_ids stored in
## each object's "net_id" meta.
##
## Model:
## - Host owns the world. Clients get a full snapshot on join, then incremental
##   spawn/despawn/event messages and 15 Hz transform batches.
## - Client replicas are frozen (kinematic). Grabbing one grants the client
##   authority (host arbitration); the owner streams the held pose at 20 Hz and
##   returns authority (with velocities) on release.
## - Discrete state changes (cartridge/tape insert, cable plug, ports, power,
##   TV controls, VCR transport) are replicated as events applied through the
##   existing restore_*/remote_* APIs; the originator suppresses re-apply.
##
## All group("spawned") queries are scoped to world_root descendants so two
## peers can share one process in probes.
class_name NetObjectSync
extends Node

signal peer_world_ready(peer_id: int)

const XFORM_INTERVAL := 1.0 / 15.0
const HELD_INTERVAL := 1.0 / 20.0
const HINGE_INTERVAL := 1.0 / 15.0
const MAX_HINGES_PER_BATCH := 64
const SNAP_DISTANCE := 1.0    # replica teleport threshold (metres)

var _nm: Node = null
var _persistence: ScenePersistence = ScenePersistence.new()
var _next_net_id := 1
var _registry: Dictionary = {}       # net_id -> Node3D
var _held_by_me: Dictionary = {}     # net_id -> true (this peer owns the grab)
var _remote_held: Dictionary = {}    # net_id -> peer_id (host bookkeeping)
var _xform_targets: Dictionary = {}  # net_id -> [Vector3, Quaternion] (client lerp)
var _applying := false               # applying remote state — suppress echo
var _xform_accum := 0.0
var _held_accum := 0.0
var _hinge_accum := 0.0
var _hinge_pending: Dictionary = {} # "net_id:path" -> articulated-control update
var _vcr_accum := 0.0                # host heartbeat for VCR drift sync (M5)
var _world_ready := false
var _pending_snapshot_peers: Dictionary = {}

const VCR_HEARTBEAT := 2.0


func _ready() -> void:
	_nm = get_parent()


func is_applying() -> bool:
	return _applying


## Run `body` with echo suppression forced on, then put back whatever was in
## force before rather than assuming it was off.
##
## Every hook in this file asks `_applying` before it broadcasts, so the flag is
## what stops a remote update being echoed straight back at the peer that sent
## it. It used to be raised and lowered by hand at each site, which cost one
## real bug per convention: a site that lowered it unconditionally cancelled the
## suppression of an outer apply it was nested inside, and a site that gained an
## early return left it raised for the rest of the session, silently ending all
## outbound sync. Saving and restoring makes both impossible.
func _suppressed(body: Callable) -> Variant:
	return _with_suppression(true, body)


## Run `body` with suppression forced OFF, then restore it.
##
## This is the host-authoritative half of the pair, and it is a deliberate hole
## in the suppression rather than an oversight. Some events are an INTENT — a
## client asking for the power to be toggled, a transport command — which the
## host carries out for real. The object's own hook has to see an unsuppressed
## flag so that it broadcasts the resulting STATE to every peer; suppressing it
## would apply the change on the host alone and no one else would ever see it.
func _unsuppressed(body: Callable) -> Variant:
	return _with_suppression(false, body)


func _with_suppression(suppressed: bool, body: Callable) -> Variant:
	var was := _applying
	_applying = suppressed
	var result: Variant = body.call()
	_applying = was
	return result


func id_of(node: Node) -> int:
	return node.get_meta("net_id", -1) if is_instance_valid(node) else -1


## Reverse lookup: the registered node for a net_id, or null.
func node_for_id(net_id: int) -> Node:
	var node: Node = _registry.get(net_id)
	return node if is_instance_valid(node) else null


## Every file-backed object in the room, as manifest rows for the CONTENT page.
##
## A view over what is already tracked rather than a second inventory: the kind
## and property come from _file_desc, the hash from the net_md5 meta the spawn
## path already stamped. `transferable` is read from TRANSFER_KINDS so the UI
## cannot disagree with the layer that enforces it.
##
## `have` is whether THIS peer can open the file, which is the question the page
## is actually asking -- a client with an empty path is missing it whatever the
## host has.
func content_manifest() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for net_id: int in _registry:
		var node: Node = _registry[net_id]
		if not is_instance_valid(node):
			continue
		var d := _file_desc(node)
		if d.is_empty():
			continue
		var kind := str(d["kind"])
		var path := str(node.get(str(d["prop"])))
		var md5 := str(node.get_meta("net_md5", ""))
		if md5.is_empty():
			md5 = NetFileTransfer.cached_hash_of(path)
		out.append({
			"net_id": net_id,
			"class": kind,
			"md5": md5,
			"size": NetFileTransfer.size_of(path) if not path.is_empty() else 0,
			"label": path.get_file() if not path.is_empty() else str(node.name),
			"have": not path.is_empty() and FileAccess.file_exists(path),
			"transferable": NetFileTransfer.TRANSFER_KINDS.has(kind),
		})
	return out


## Peer currently holding this replicated object: host=1, remote peer id, or 0.
## Used when a netplay session assigns its initial port owners.
func holder_peer(node: Object) -> int:
	if not is_instance_valid(node):
		return 0
	var net_id := id_of(node as Node)
	if net_id >= 0 and _remote_held.has(net_id):
		return int(_remote_held[net_id])
	return 1 if _is_hand_held(node as Node) else 0


# ── Session lifecycle (called by NetworkManager) ──────────────────────────────

## Called whenever the world is (re)ready: session start and after scene changes.
func on_world_ready() -> void:
	_applying = false
	_world_ready = true
	if _nm.is_host():
		_register_existing()
		for peer_id: Variant in _pending_snapshot_peers:
			_send_snapshot(int(peer_id))
		_pending_snapshot_peers.clear()
	elif _nm.is_client():
		_request_snapshot.rpc_id(1)


func reset_for_scene_change() -> void:
	# Scene teardown frees everything — suppress despawn/echo storms.
	#
	# The three lifecycle functions here assign the flag directly instead of
	# going through _suppressed(), and have to: this raise is NOT a scoped
	# window, it deliberately outlives the call and stays up until the next
	# on_world_ready() (or end_session()) lowers it. A save/restore wrapper
	# would put it back down on the way out, which is exactly the storm this is
	# here to stop.
	_applying = true
	_world_ready = false
	_pending_snapshot_peers.clear()
	_registry.clear()
	_held_by_me.clear()
	_remote_held.clear()
	_xform_targets.clear()
	_hinge_pending.clear()


func end_session() -> void:
	# Leave the world usable offline: unfreeze replicas that aren't snapped.
	for id: int in _registry:
		var node: Node = _registry[id]
		if is_instance_valid(node) and node is RigidBody3D and not _is_zone_snapped(node) \
				and not _is_hand_held(node):
			(node as RigidBody3D).freeze = false
	reset_for_scene_change()
	_applying = false


## Host cleanup when a peer disappears while holding something. Without this,
## the body remains frozen and every later grab is denied to a peer that no
## longer exists.
func on_peer_left(peer_id: int) -> void:
	if not _nm.is_host():
		return
	for net_id: int in _remote_held.keys():
		if int(_remote_held[net_id]) != peer_id:
			continue
		_remote_held.erase(net_id)
		var node: Node = _registry.get(net_id)
		if not is_instance_valid(node):
			continue
		_maybe_release_port(node)
		if node is RigidBody3D and not _is_zone_snapped(node):
			var body := node as RigidBody3D
			body.freeze = false
			body.sleeping = false


## Called by _place_spawned while in a session.
func local_spawn(obj: Node3D) -> void:
	if _applying:
		return
	if _nm.is_host():
		if _register_host(obj):
			_broadcast_spawn(obj)
	elif _nm.is_client():
		# Serialize the intent, discard the local copy, let the host mint it.
		# Placeholder id 0 so instantiate_objects doesn't skip the entry; the
		# host assigns the real net_id on registration.
		var entry := _persistence.serialize_node(obj, 0, {})
		obj.queue_free()
		if not entry.is_empty():
			_request_spawn.rpc_id(1, entry)


# ── Registration ──────────────────────────────────────────────────────────────

func _register_existing() -> void:
	var root: Node = _nm.world_root_node()
	if root == null:
		return
	for node: Node in get_tree().get_nodes_in_group("spawned"):
		if root.is_ancestor_of(node):
			_register_host(node)


## Host-side: assign a net_id if the object is a syncable type. Returns true
## if registered (cables and other side-effect nodes serialize empty -> skip).
func _register_host(node: Node) -> bool:
	if node.has_meta("net_id"):
		var existing_id := int(node.get_meta("net_id", -1))
		if existing_id < 0:
			return false
		# end_session() clears the registry but deliberately leaves the room and
		# its metadata intact. Re-hosting must bind those existing IDs again.
		if _registry.get(existing_id) != node:
			_bind(node, existing_id)
		_next_net_id = maxi(_next_net_id, existing_id + 1)
		return true
	if _persistence.serialize_node(node, 0, {}).is_empty():
		return false
	var id := _next_net_id
	_next_net_id += 1
	_bind(node, id)
	return true


func _register_client(node: Node, id: int) -> void:
	_bind(node, id)
	_freeze_replica(node)


func _bind(node: Node, id: int) -> void:
	node.set_meta("net_id", id)
	_registry[id] = node
	if node.has_signal("grabbed") and not node.is_connected("grabbed", _on_grabbed):
		node.connect("grabbed", _on_grabbed)
	if node.has_signal("dropped") and not node.is_connected("dropped", _on_dropped):
		node.connect("dropped", _on_dropped)
	# Ray grabs bypass the hand GrabDriver and its gameplay signals, but use the
	# same authority, held-pose and final-release packets.
	if node.has_signal("ray_grabbed") and not node.is_connected("ray_grabbed", _on_grabbed):
		node.connect("ray_grabbed", _on_grabbed)
	if node.has_signal("ray_dropped") and not node.is_connected("ray_dropped", _on_dropped):
		node.connect("ray_dropped", _on_dropped)
	var exiting := _on_node_exiting.bind(id, node)
	if not node.tree_exiting.is_connected(exiting):
		node.tree_exiting.connect(exiting)
	_bind_articulated_controls(node)


func _bind_articulated_controls(control_owner: Node) -> void:
	var hinges: Array[Node] = control_owner.find_children("*", "VRHinge", true, false)
	if control_owner is VRHinge:
		hinges.push_front(control_owner)
	for candidate: Node in hinges:
		var hinge := candidate as VRHinge
		if hinge == null:
			continue
		var path := NodePath(str(control_owner.get_path_to(hinge)))
		var handler := _on_hinge_changed.bind(control_owner, path, hinge)
		if not hinge.rotation_changed.is_connected(handler):
			hinge.rotation_changed.connect(handler)
		if hinge is VRLever:
			var lever := hinge as VRLever
			var value_handler := _on_control_changed.bind(control_owner, path, "lever", lever)
			if not lever.value_changed.is_connected(value_handler):
				lever.value_changed.connect(value_handler)
	for candidate: Node in control_owner.find_children("*", "VRKnob", true, false):
		var knob := candidate as VRKnob
		if knob == null:
			continue
		var path := NodePath(str(control_owner.get_path_to(knob)))
		var handler := _on_control_changed.bind(control_owner, path, "knob", knob)
		if not knob.value_changed.is_connected(handler):
			knob.value_changed.connect(handler)
	for candidate: Node in control_owner.find_children("*", "VRSlider", true, false):
		var slider := candidate as VRSlider
		if slider == null:
			continue
		var path := NodePath(str(control_owner.get_path_to(slider)))
		var handler := _on_control_changed.bind(control_owner, path, "slider", slider)
		if not slider.value_changed.is_connected(handler):
			slider.value_changed.connect(handler)


func _freeze_replica(node: Node) -> void:
	if node is RigidBody3D:
		var body := node as RigidBody3D
		body.freeze = true


func _serialize_registry_entry(node: Node) -> Dictionary:
	var node_to_id := {}
	for id: int in _registry:
		node_to_id[_registry[id]] = id
	var entry := _persistence.serialize_node(node, id_of(node), node_to_id)
	if not entry.is_empty():
		_augment_file_fields(node, entry)
	return entry


func _broadcast_spawn(node: Node) -> void:
	var entry := _serialize_registry_entry(node)
	if not entry.is_empty():
		_spawn_object.rpc(entry)


# ── Snapshot ──────────────────────────────────────────────────────────────────

@rpc("any_peer", "call_remote", "reliable", 0)
func _request_snapshot() -> void:
	if not _nm.is_host():
		return
	# The sender must be a peer we ACCEPTED, not merely one holding a
	# socket: is_host() only says we are the one who decides.
	if not _nm.is_accepted_peer(multiplayer.get_remote_sender_id()):
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not _world_ready or _applying or _nm.world_root_node() == null:
		_pending_snapshot_peers[peer_id] = true
		return
	_send_snapshot(peer_id)


func _send_snapshot(peer_id: int) -> void:
	_register_existing()
	var root: Node = _nm.world_root_node()
	if root == null:
		return
	var entries: Array = []
	var node_to_id := {}
	for id: int in _registry:
		node_to_id[_registry[id]] = id
	for id: int in _registry:
		var entry := _persistence.serialize_node(_registry[id], id, node_to_id)
		if not entry.is_empty():
			_augment_file_fields(_registry[id], entry)
			entries.append(entry)
	_world_snapshot.rpc_id(peer_id, entries, _capture_room_state(root))


@rpc("authority", "call_remote", "reliable", 0)
func _world_snapshot(entries: Array, room_state: Array) -> void:
	var root: Node = _nm.world_root_node()
	if root == null:
		# Dropped, and the joiner's curtain then waits out its timeout: say so.
		push_warning("[NetObjectSync] world snapshot (%d objects) dropped: no world root yet" % entries.size())
		return
	var count: int = _suppressed(_world_snapshot_body.bind(root, entries, room_state))
	print("[NetObjectSync] snapshot applied: %d objects" % count)
	_snapshot_applied.rpc_id(1)


func _world_snapshot_body(root: Node, entries: Array, room_state: Array) -> int:
	_clear_world(root)
	var spawned := _persistence.instantiate_objects(root, entries)
	for id: Variant in spawned:
		_register_client(spawned[id], int(id))
	for entry: Variant in entries:
		var node: Node = spawned.get(int((entry as Dictionary).get("id", -1)))
		if node != null:
			_resolve_file_fields(node, entry)
	_apply_room_state(root, room_state)
	return spawned.size()


## Scene-placed controls are not in the spawned-object registry, but a late
## joiner still needs the room the host is actually standing in rather than the
## scene defaults. Paths are relative to world_root so separate processes agree.
func _capture_room_state(root: Node) -> Array:
	var out: Array = []
	for node: Node in root.find_children("*", "LightSwitch", true, false):
		out.append({"path": str(root.get_path_to(node)), "kind": "lights",
			"value": bool((node as LightSwitch).lights_on)})
	for node: Node in root.find_children("*", "BeadPullCord", true, false):
		var cord := node as BeadPullCord
		if cord.light != null or not cord.glow.is_empty():
			out.append({"path": str(root.get_path_to(cord)), "kind": "pull_light",
				"value": cord.lit})
	for node: Node in root.find_children("*", "WindowBlinds", true, false):
		out.append({"path": str(root.get_path_to(node)), "kind": "blinds",
			"value": float((node as WindowBlinds).drop), "tilt": float((node as WindowBlinds).tilt)})
	for node: Node in root.find_children("*", "TimeOfDay", true, false):
		out.append({"path": str(root.get_path_to(node)), "kind": "time",
			"value": float((node as TimeOfDay).time)})
	for node: Node in get_tree().get_nodes_in_group(ScenePersistence.LOOK_GROUP):
		if node is RoomLook and root.is_ancestor_of(node):
			out.append({"path": str(root.get_path_to(node)), "kind": "look", "value": (node as RoomLook).look})
	# Sent with nothing changed too: a joiner's own room may have been repainted.
	var room := _room_id_of(root)
	if RoomOptionCatalog.has_options(room):
		var options := RoomOptions.in_room(root)
		out.append({"path": ".", "kind": "room_options", "room": room,
			"value": options.values() if options != null else {}})
	# The room's own doors; one inside a spawned object rides with that object.
	for node: Node in get_tree().get_nodes_in_group(VRDoor.GROUP):
		var door := node as VRDoor
		if door == null or not root.is_ancestor_of(door) or not door.is_room_door():
			continue
		out.append({"path": str(root.get_path_to(door)), "kind": "door",
			"value": door.get_angle_deg(), "latched": door.is_latched()})
	# ...and the ones that slide: the same record, its value how far open (0..1).
	for node: Node in get_tree().get_nodes_in_group(VRSlidingDoor.GROUP):
		var slider := node as VRSlidingDoor
		if slider == null or not root.is_ancestor_of(slider) or not slider.is_room_door():
			continue
		out.append({"path": str(root.get_path_to(slider)), "kind": "door",
			"value": slider.get_open_fraction(), "latched": not slider.is_open()})
	return out


## The room under `root`, by its id: its options' own where it has any, else the one the player is standing in.
func _room_id_of(root: Node) -> String:
	var options := RoomOptions.in_room(root)
	if options != null:
		return options.room_id
	var sm := get_node_or_null("/root/SceneManager")
	return str(sm.current_scene_id) if sm != null else ""


func _apply_room_options(root: Node, room: String, to: Variant) -> void:
	if root == null or not RoomOptionCatalog.has_options(room) or room != _room_id_of(root):
		print("[NetObjectSync] room options for '%s' skipped: this is '%s'" % [room, _room_id_of(root)])
		return
	RoomOptions.ensure(root, room).apply(to)


func _apply_room_state(root: Node, records: Array) -> void:
	for raw: Variant in records:
		if not raw is Dictionary:
			continue
		var rec := raw as Dictionary
		var path := str(rec.get("path", ""))
		if path.is_empty() or path.is_absolute_path() or path.length() > 256:
			continue
		var node := root.get_node_or_null(NodePath(path))
		if node == null or (node != root and not root.is_ancestor_of(node)):
			continue
		match str(rec.get("kind", "")):
			"lights":
				if node.has_method("set_lights_on"):
					node.set_lights_on(bool(rec.get("value", true)))
			"pull_light":
				if node.has_method("set_lit_remote"):
					node.set_lit_remote(bool(rec.get("value", true)))
			"blinds":
				var drop := float(rec.get("value", NAN))
				if node.has_method("set_drop_remote") and is_finite(drop):
					node.set_drop_remote(drop)
				if rec.has("tilt") and node.has_method("set_tilt_remote"):
					node.set_tilt_remote(float(rec["tilt"]))
			"look":
				if node is RoomLook and rec.get("value") is String:
					(node as RoomLook).set_look(rec["value"])
			"room_options":
				_apply_room_options(root, str(rec.get("room", "")), rec.get("value"))
			"time":
				var value := float(rec.get("value", NAN))
				if node.has_method("net_set_time") and is_finite(value):
					node.net_set_time(value)
			"door":
				var deg := float(rec.get("value", NAN))
				if node.has_method("apply_state") and is_finite(deg):
					node.apply_state(deg, bool(rec.get("latched", true)))


@rpc("any_peer", "call_remote", "reliable", 0)
func _snapshot_applied() -> void:
	if _nm.is_host():
		peer_world_ready.emit(multiplayer.get_remote_sender_id())


## Scoped clear: only spawned objects under our world root (probe-safe).
func _clear_world(root: Node) -> void:
	var mine: Array = []
	for node: Node in get_tree().get_nodes_in_group("spawned"):
		if root.is_ancestor_of(node):
			mine.append(node)
	for node: Node in mine:
		for plug_name: String in ["CablePlug", "ControllerPlug"]:
			var plug := node.get_node_or_null(plug_name)
			if plug and plug.has_method("drop"):
				plug.call("drop")
	# Instant, not shrunk: this is a world teardown, not a player deleting one
	# object. See Vanish.instant.
	Vanish.instant = true
	for node: Node in mine:
		if node is RetroSystem and (node as RetroSystem).is_powered_on:
			(node as RetroSystem).toggle_power()
		if node.has_method("drop_and_free"):
			node.call("drop_and_free")
		else:
			node.queue_free()
	Vanish.instant = false


# ── Spawn / despawn ───────────────────────────────────────────────────────────

@rpc("any_peer", "call_remote", "reliable", 0)
func _request_spawn(entry: Dictionary) -> void:
	if not _nm.is_host():
		return
	# The sender must be a peer we ACCEPTED, not merely one holding a
	# socket: is_host() only says we are the one who decides.
	if not _nm.is_accepted_peer(multiplayer.get_remote_sender_id()):
		return
	var root: Node = _nm.world_root_node()
	if root == null:
		return
	entry = _local_paths_only(entry)
	var spawned: Dictionary = _suppressed(
		_persistence.instantiate_objects.bind(root, [entry]))
	for id: Variant in spawned:
		var node: Node = spawned[id]
		if _register_host(node):
			_broadcast_spawn(node)
		else:
			node.queue_free()


## Path fields a spawn entry can carry into a node.
const PEER_PATH_FIELDS := ["pdf_path", "image_path", "rom_path", "video_path"]


## Blank any path in a PEER-SUPPLIED entry that does not sit inside this
## machine's own library.
##
## The host adopts these verbatim, and _serialize_registry_entry then hashes
## whatever path the spawned node holds and calls serve_register on it for any
## kind in TRANSFER_KINDS. Unchecked, that is an arbitrary-file-read: a peer
## names a file anywhere on the host, asks the host to spawn a book pointing at
## it, and then fetches it back down the file channel.
##
## Blanked rather than refused, because a peer naming a path this machine does
## not have is the ORDINARY case and already worked: the client's own resolution
## chain (_resolve_file_fields) finds the file by name or by hash instead. The
## host simply must not adopt the string. Its own spawns are not filtered --
## those come from its menus and its save files, where naming a path outside the
## library is legitimate.
func _local_paths_only(entry: Dictionary) -> Dictionary:
	var root := DataPaths.media_root()
	var out := entry.duplicate(true)
	# The field a manifest of items filled: this device wrote that file itself, it is not the peer's path.
	var taken_prop := ""
	# A peer's carrier from a media server: its manifest is taken in (items only), never its path.
	if out.get("remote_manifest") is Dictionary:
		var carried: Dictionary = out["remote_manifest"]
		var prop := str(carried.get("prop", ""))
		out.erase("remote_manifest")
		if prop in ["video_path", "dvd_path", "album_path"]:
			var taken := RemoteMedia.import_manifest(str(carried.get("name", "")), str(carried.get("text", "")))
			out[prop] = taken
			taken_prop = prop if not taken.is_empty() else ""
			if taken.is_empty():
				push_warning("[NetObjectSync] refused a peer's media-server manifest (%s)" % str(carried.get("name", "")))
	for key: String in PEER_PATH_FIELDS:
		var raw := str(out.get(key, ""))
		if raw.is_empty() or key == taken_prop:
			continue
		var p := raw.simplify_path()
		if p == root or p.begins_with(root + "/"):
			continue
		push_warning("[NetObjectSync] refused a peer path outside the library: %s" % raw)
		out[key] = ""
	return out


@rpc("authority", "call_remote", "reliable", 0)
func _spawn_object(entry: Dictionary) -> void:
	var root: Node = _nm.world_root_node()
	if root == null:
		return
	_suppressed(_spawn_object_body.bind(root, entry))


func _spawn_object_body(root: Node, entry: Dictionary) -> void:
	var spawned := _persistence.instantiate_objects(root, [entry])
	for id: Variant in spawned:
		_register_client(spawned[id], int(entry.get("id", -1)))
		_resolve_file_fields(spawned[id], entry)


@rpc("any_peer", "call_remote", "reliable", 0)
func _request_despawn(net_id: int) -> void:
	if not _nm.is_host():
		return
	# The sender must be a peer we ACCEPTED, not merely one holding a
	# socket: is_host() only says we are the one who decides.
	if not _nm.is_accepted_peer(multiplayer.get_remote_sender_id()):
		return
	var node: Node = _registry.get(net_id)
	if is_instance_valid(node):
		# tree_exiting hook broadcasts _despawn to the remaining clients. It now
		# fires at the END of the shrink rather than on this frame — a despawn
		# a third of a second later, which is what every peer is watching too.
		_drop_and_free(node)


@rpc("authority", "call_remote", "reliable", 0)
func _despawn(net_id: int) -> void:
	var node: Node = _registry.get(net_id)
	_unregister(net_id)
	if is_instance_valid(node):
		# The shrink outlives this _applying window, so the real tree_exiting
		# arrives with the flag already down. It still does not echo back: the
		# id was unregistered above, and _on_node_exiting drops anything the
		# registry no longer maps to that node.
		_suppressed(_drop_and_free.bind(node))


func _on_node_exiting(net_id: int, exiting_node: Node) -> void:
	# A replacement snapshot can bind a new object to the same id before the old
	# queue_free reaches tree_exiting. The old callback must not erase the new one.
	if _registry.get(net_id) != exiting_node:
		return
	var was_applying := _applying
	_unregister(net_id)
	if was_applying or not _nm.is_active():
		return
	if _nm.is_host():
		_despawn.rpc(net_id)
	else:
		# A client freed a replica locally (e.g. trash can) — ask the host to
		# make it authoritative.
		_request_despawn.rpc_id(1, net_id)


func _unregister(net_id: int) -> void:
	_registry.erase(net_id)
	_held_by_me.erase(net_id)
	_remote_held.erase(net_id)
	_xform_targets.erase(net_id)
	_album_fetch.erase(net_id)


# ── Transform sync ────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	if not _nm.is_active():
		return
	_hinge_accum += delta
	if _hinge_accum >= HINGE_INTERVAL:
		_hinge_accum = 0.0
		_flush_hinge_updates()
	if _nm.is_host():
		_xform_accum += delta
		if _xform_accum >= XFORM_INTERVAL:
			_xform_accum = 0.0
			_host_send_xforms()
		_vcr_accum += delta
		if _vcr_accum >= VCR_HEARTBEAT:
			_vcr_accum = 0.0
			_host_media_heartbeat()
	else:
		_client_lerp_targets(delta)
		_held_accum += delta
		if _held_accum >= HELD_INTERVAL:
			_held_accum = 0.0
			_client_send_held()


# ── Articulated child-control sync ───────────────────────────────────────────

## Root rigid-body transforms do not include articulated children: handheld
## lids, console flaps, battery covers, knobs, sliders and levers can all move
## while their owner stays perfectly still. Coalesce each control to 15 Hz, but
## send the batch reliably so the final released value cannot be lost.
func _on_hinge_changed(degrees: float, control_owner: Node, hinge_path: NodePath,
		hinge: VRHinge) -> void:
	if _applying or not _nm.is_active() or not is_instance_valid(control_owner) \
			or bool(hinge.get_meta("net_restore_in_progress", false)):
		return
	var id := id_of(control_owner)
	if id < 0 or not is_finite(degrees):
		return
	var path := str(hinge_path)
	var rec := {
		"owner": {"$id": id}, "path": path, "kind": "hinge", "value": degrees,
	}
	if hinge is VRSpringLatchedHinge:
		rec["latched"] = (hinge as VRSpringLatchedHinge).is_latched_closed()
	_hinge_pending["%d:%s" % [id, path]] = rec


func _on_control_changed(value: float, control_owner: Node, control_path: NodePath,
		kind: String, control: Node) -> void:
	if _applying or not _nm.is_active() or not is_instance_valid(control_owner) \
			or bool(control.get_meta("net_restore_in_progress", false)):
		return
	var id := id_of(control_owner)
	if id < 0 or not is_finite(value):
		return
	var path := str(control_path)
	_hinge_pending["%d:%s" % [id, path]] = {
		"owner": {"$id": id}, "path": path, "kind": kind, "value": value,
	}


func _flush_hinge_updates() -> void:
	if _hinge_pending.is_empty():
		return
	var updates := _take_hinge_batch()
	if _nm.is_host():
		_hinge_apply.rpc(updates)
	else:
		_hinge_request.rpc_id(1, updates)


## Remove only the controls this packet can carry. Clearing the dictionary and
## resizing its values dropped every update after the first 64 permanently.
## Erasing the sent keys also moves controls which change again to the back of
## the insertion order, so a continuously moving first batch cannot starve the
## remainder.
func _take_hinge_batch() -> Array:
	var updates: Array = []
	for key: Variant in _hinge_pending.keys():
		updates.append(_hinge_pending[key])
		_hinge_pending.erase(key)
		if updates.size() == MAX_HINGES_PER_BATCH:
			break
	return updates


@rpc("any_peer", "call_remote", "reliable", 0)
func _hinge_request(updates: Array) -> void:
	if not _nm.is_host():
		return
	var sender := multiplayer.get_remote_sender_id()
	# Accepted peer, not merely a connected one -- see
	# NetworkManager.is_accepted_peer.
	if not _nm.is_accepted_peer(sender):
		return
	var accepted := _apply_hinge_updates(updates)
	if accepted.is_empty():
		return
	for peer_id: int in _nm.peers:
		if peer_id != 1 and peer_id != sender:
			_hinge_apply.rpc_id(peer_id, accepted)


@rpc("authority", "call_remote", "reliable", 0)
func _hinge_apply(updates: Array) -> void:
	_apply_hinge_updates(updates)


func _apply_hinge_updates(updates: Array) -> Array:
	return _suppressed(_apply_hinge_updates_body.bind(updates)) as Array


func _apply_hinge_updates_body(updates: Array) -> Array:
	var accepted: Array = []
	for raw: Variant in updates.slice(0, MAX_HINGES_PER_BATCH):
		if not raw is Dictionary:
			continue
		var rec := raw as Dictionary
		var decoded := _decode_args({"owner": rec.get("owner")})
		var control_owner := decoded.get("owner") as Node
		var path := str(rec.get("path", ""))
		var kind := str(rec.get("kind", "hinge"))
		var value := float(rec.get("value", rec.get("degrees", NAN)))
		if control_owner == null or path.is_empty() or path.is_absolute_path() \
				or path.length() > 256 or not is_finite(value):
			continue
		var control := control_owner.get_node_or_null(NodePath(path))
		if control == null or (control != control_owner and not control_owner.is_ancestor_of(control)):
			continue
		match kind:
			"hinge":
				if not control is VRHinge:
					continue
				if control is VRSpringLatchedHinge:
					(control as VRSpringLatchedHinge).set_state_remote(value,
						bool(rec.get("latched", false)))
				else:
					(control as VRHinge).set_rotation_deg_remote(value)
			"lever":
				if not control is VRLever:
					continue
				(control as VRLever).set_value(value)
			"knob":
				if not control is VRKnob:
					continue
				(control as VRKnob).set_value(value)
			"slider":
				if control is VRKnob:
					# A volume wheel a peer's older build still sends as a slider.
					(control as VRKnob).set_value(value)
				elif control is VRSlider:
					(control as VRSlider).set_value(value)
				else:
					continue
			_:
				continue
		accepted.append(rec)
	return accepted


func _host_send_xforms() -> void:
	var buf := StreamPeerBuffer.new()
	var count := 0
	for id: int in _registry:
		var node: Node = _registry[id]
		if not is_instance_valid(node) or not node is RigidBody3D:
			continue
		if _is_zone_snapped(node):
			continue   # follows its carrier locally on every peer
		var body := node as RigidBody3D
		var include: bool = _remote_held.has(id) or _is_hand_held(node) or not body.sleeping
		if not include:
			continue
		buf.put_u32(id)
		var pos := body.global_position
		var quat := body.global_transform.basis.get_rotation_quaternion()
		buf.put_float(pos.x); buf.put_float(pos.y); buf.put_float(pos.z)
		buf.put_float(quat.x); buf.put_float(quat.y); buf.put_float(quat.z); buf.put_float(quat.w)
		count += 1
	if count > 0:
		_xform_batch.rpc(buf.data_array)


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _xform_batch(bytes: PackedByteArray) -> void:
	var buf := StreamPeerBuffer.new()
	buf.data_array = bytes
	while buf.get_position() + 32 <= buf.get_size():
		var id := buf.get_u32()
		var pos := Vector3(buf.get_float(), buf.get_float(), buf.get_float())
		var quat := Quaternion(buf.get_float(), buf.get_float(), buf.get_float(), buf.get_float())
		if _held_by_me.has(id):
			continue   # we're authoritative for this one right now
		if _registry.has(id):
			_xform_targets[id] = [pos, quat]


func _client_lerp_targets(delta: float) -> void:
	var w := clampf(delta * 12.0, 0.0, 1.0)
	for id: int in _xform_targets.keys():
		if _held_by_me.has(id):
			# We're the authority while holding — a stale host target must not
			# fight the local grab.
			_xform_targets.erase(id)
			continue
		var node: Node = _registry.get(id)
		if not is_instance_valid(node) or not node is Node3D:
			_xform_targets.erase(id)
			continue
		var n3d := node as Node3D
		var target: Array = _xform_targets[id]
		var tpos: Vector3 = target[0]
		var tquat: Quaternion = target[1]
		if n3d.global_position.distance_to(tpos) > SNAP_DISTANCE:
			n3d.global_position = tpos
			n3d.quaternion = tquat
			n3d.reset_physics_interpolation()
		else:
			n3d.global_position = n3d.global_position.lerp(tpos, w)
			n3d.quaternion = n3d.quaternion.slerp(tquat, w)


func _client_send_held() -> void:
	for id: int in _held_by_me:
		var node: Node = _registry.get(id)
		if not is_instance_valid(node) or not node is Node3D:
			continue
		var n3d := node as Node3D
		_held_pose.rpc_id(1, id, n3d.global_position,
			n3d.global_transform.basis.get_rotation_quaternion())


# ── Grab authority ────────────────────────────────────────────────────────────

func _on_grabbed(pickable: Node3D, by: Node3D) -> void:
	if _applying or not _nm.is_active() or by is XRToolsSnapZone:
		return
	var id := id_of(pickable)
	if id < 0:
		return
	if _nm.is_client() and not _held_by_me.has(id):
		_held_by_me[id] = true
		_xform_targets.erase(id)
		_request_grab.rpc_id(1, id)
	elif _nm.is_host():
		# Host grabbed it back — revoke any remote hold.
		var previous_owner := int(_remote_held.get(id, -1))
		if previous_owner > 0:
			_grab_denied.rpc_id(previous_owner, id)
		_remote_held.erase(id)
		_maybe_handoff_port(pickable, 1)


func _on_dropped(pickable: Node3D) -> void:
	if _applying or not _nm.is_active():
		return
	var id := id_of(pickable)
	if id < 0:
		return
	# Host dropped a controller it was holding (no client holds it) -> unown its
	# port. Client drops arrive via _release, which unowns there.
	if _nm.is_host() and not _remote_held.has(id):
		_maybe_release_port(pickable)
	if not _held_by_me.has(id):
		return
	_held_by_me.erase(id)
	var lin := Vector3.ZERO
	var ang := Vector3.ZERO
	if pickable is RigidBody3D:
		lin = (pickable as RigidBody3D).linear_velocity
		ang = (pickable as RigidBody3D).angular_velocity
	_release.rpc_id(1, id, pickable.global_position,
		pickable.global_transform.basis.get_rotation_quaternion(), lin, ang)
	_freeze_replica(pickable)


@rpc("any_peer", "call_remote", "reliable", 0)
func _request_grab(net_id: int) -> void:
	if not _nm.is_host():
		return
	var sender := multiplayer.get_remote_sender_id()
	# Accepted peer, not merely a connected one -- see
	# NetworkManager.is_accepted_peer.
	if not _nm.is_accepted_peer(sender):
		return
	var node: Node = _registry.get(net_id)
	if not is_instance_valid(node):
		return
	if _remote_held.has(net_id) and int(_remote_held[net_id]) != sender:
		_grab_denied.rpc_id(sender, net_id)
		return
	if _is_hand_held(node):
		_grab_denied.rpc_id(sender, net_id)
		return
	_remote_held[net_id] = sender
	_freeze_replica(node)
	_maybe_handoff_port(node, sender)


@rpc("authority", "call_remote", "reliable", 0)
func _grab_denied(net_id: int) -> void:
	_held_by_me.erase(net_id)
	var node: Node = _registry.get(net_id)
	if is_instance_valid(node):
		_suppressed(_drop_and_freeze.bind(node))


## Remove a networked object, letting it drop whatever it holds on the way out.
## Vanish.free_node is the fallback for anything without the pickable contract.
func _drop_and_free(node: Node) -> void:
	if node.has_method("drop_and_free"):
		node.call("drop_and_free")
	else:
		Vanish.free_node(node)


## Let go of a body the host refused us, and hand it back to the replica rules.
func _drop_and_freeze(node: Node) -> void:
	var ray_holder: Variant = node.get("ray_holder")
	if is_instance_valid(ray_holder):
		# Denial cancels the ray without placing/throwing or sending a release back.
		ray_holder._release_ray_for_transfer()
	if node.has_method("drop"):
		node.call("drop")
	_freeze_replica(node)


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _held_pose(net_id: int, pos: Vector3, quat: Quaternion) -> void:
	if not _nm.is_host():
		return
	if int(_remote_held.get(net_id, -1)) != multiplayer.get_remote_sender_id():
		return
	var node: Node = _registry.get(net_id)
	if is_instance_valid(node) and node is Node3D:
		(node as Node3D).global_position = pos
		(node as Node3D).quaternion = quat


## Host: a pickable's grab authority just moved to `peer_id`. If it's a controller
## plugged into a live netplay port, hand that port to the new holder (pass-me).
func _maybe_handoff_port(node: Node, peer_id: int) -> void:
	if _nm.is_host() and _is_port_peripheral(node):
		_nm.netplay_handoff(node, peer_id)
	elif _nm.is_host() and (node is VmuCard or node is GbPrinter):
		# A standalone VMU is the machine AND its pad: port 0 follows the hand.
		# So is a Game Boy Printer, whose FEED and TEAR are port 0's buttons.
		_nm.netplay_handoff_port(node, 0, peer_id)


## Host: a controller was dropped and nobody else holds it — release its netplay
## port to unowned (owner 0), so it goes neutral and any player can grab it next.
func _maybe_release_port(node: Node) -> void:
	if _nm.is_host() and _is_port_peripheral(node):
		_nm.netplay_handoff(node, 0)
	elif _nm.is_host() and (node is VmuCard or node is GbPrinter):
		_nm.netplay_handoff_port(node, 0, 0)


@rpc("any_peer", "call_remote", "reliable", 0)
func _release(net_id: int, pos: Vector3, quat: Quaternion, lin: Vector3, ang: Vector3) -> void:
	if not _nm.is_host():
		return
	if int(_remote_held.get(net_id, -1)) != multiplayer.get_remote_sender_id():
		return
	_remote_held.erase(net_id)
	var node: Node = _registry.get(net_id)
	# A client let go of a controller and nobody grabbed it -> unown its port.
	if is_instance_valid(node):
		_maybe_release_port(node)
	if is_instance_valid(node) and node is RigidBody3D:
		var body := node as RigidBody3D
		body.global_position = pos
		body.quaternion = quat
		body.freeze = false
		body.linear_velocity = lin
		body.angular_velocity = ang
		body.sleeping = false


# ── Replicated events ─────────────────────────────────────────────────────────

## Called (via the NetworkManager facade) from state-transition hooks.
## Which node arguments each event kind cannot be applied without.
##
## Taken from _apply_event's own _nodes_alive() guards. Those guards run on the
## RECEIVING peer, where a missing key is silently indistinguishable from a node
## that legitimately went away — the event is dropped and nobody is told. Checked
## here as well, on the sending side, the same mistake fails in the caller's own
## stack while it still exists to be blamed.
##
## Non-node arguments (an "open" flag, a "cmd" string) are deliberately absent:
## they have defaults at the apply site and a missing one is not a bug.
const EV_NODE_KEYS := {
	NetEvents.Event.EV_CART_INSERT:     ["sys", "cart"],
	NetEvents.Event.EV_CART_REMOVE:     ["sys"],
	NetEvents.Event.EV_SLOT2_INSERT:    ["sys", "cart"],
	NetEvents.Event.EV_SLOT2_REMOVE:    ["sys"],
	NetEvents.Event.EV_TAPE_INSERT:     ["vcr", "tape"],
	NetEvents.Event.EV_TAPE_REMOVE:     ["vcr"],
	NetEvents.Event.EV_TV_PLUG:         ["owner", "tv"],
	NetEvents.Event.EV_TV_UNPLUG:       ["tv"],
	NetEvents.Event.EV_RCA_PLUG:        ["cable", "dev"],
	NetEvents.Event.EV_RCA_UNPLUG:      ["cable"],
	NetEvents.Event.EV_PORT_PLUG:       ["sys", "ctrl"],
	NetEvents.Event.EV_PORT_UNPLUG:     ["sys"],
	NetEvents.Event.EV_SYS_POWER:       ["sys"],
	NetEvents.Event.EV_SYS_POWER_STATE: ["sys"],
	NetEvents.Event.EV_SYS_RESET:       ["sys"],
	NetEvents.Event.EV_TV_POWER:        ["tv"],
	NetEvents.Event.EV_TV_VOL_UP:       ["tv"],
	NetEvents.Event.EV_TV_VOL_DOWN:     ["tv"],
	NetEvents.Event.EV_TV_MUTE:         ["tv"],
	NetEvents.Event.EV_TV_CRT:          ["tv"],
	NetEvents.Event.EV_TV_STEREO:       ["tv"],
	NetEvents.Event.EV_TV_AUDIO_MODE:   ["tv"],
	NetEvents.Event.EV_TV_AUDIO_OUT:    ["tv"],
	NetEvents.Event.EV_AMP_MODE:        ["amp"],
	NetEvents.Event.EV_MAINS_CORD_PLUG: ["obj", "dev"],
	NetEvents.Event.EV_MAINS_CORD_UNPLUG: ["obj"],
	NetEvents.Event.EV_MAINS_CORD_HIDDEN: ["obj"],
	NetEvents.Event.EV_TV_ASPECT:       ["tv"],
	NetEvents.Event.EV_TV_SOURCE:       ["tv"],
	NetEvents.Event.EV_TV_CHANNEL:      ["tv"],
	NetEvents.Event.EV_ROOM_LIGHTS:     ["switch"],
	NetEvents.Event.EV_PULL_LIGHT:      ["cord"],
	NetEvents.Event.EV_BLINDS:          ["blinds"],
	NetEvents.Event.EV_TIME_OF_DAY:     ["clock"],
	NetEvents.Event.EV_DOOR:            ["door"],
	NetEvents.Event.EV_SYS_VIDEO_OUT:   ["sys"],
	NetEvents.Event.EV_SYS_GRAVITY:     ["sys"],
	NetEvents.Event.EV_TV_SIZE:         ["tv"],
	NetEvents.Event.EV_VCR_CMD:         ["vcr"],
	NetEvents.Event.EV_BOOK_PAGE:       ["book"],
	NetEvents.Event.EV_BOOK_SIZE:       ["book"],
	NetEvents.Event.EV_BOOK_HALF:       ["book"],
	NetEvents.Event.EV_BOOK_DIRECTION:  ["book"],
	NetEvents.Event.EV_MEMCARD_INSERT:  ["sys", "card"],
	NetEvents.Event.EV_MEMCARD_REMOVE:  ["sys"],
	NetEvents.Event.EV_TRAY:            ["sys"],
	NetEvents.Event.EV_DISK_OP:         ["sys"],
	NetEvents.Event.EV_DVD_INSERT:      ["dvd", "disc"],
	NetEvents.Event.EV_DVD_REMOVE:      ["dvd"],
	NetEvents.Event.EV_DVD_CMD:         ["dvd"],
	NetEvents.Event.EV_AUDIO_INSERT:    ["player", "media"],
	NetEvents.Event.EV_AUDIO_REMOVE:    ["player"],
	NetEvents.Event.EV_AUDIO_CMD:       ["player"],
}


func report_event(kind: NetEvents.Event, args: Dictionary) -> void:
	if _applying or not _nm.is_active():
		return
	if not _has_required_nodes(kind, args):
		return
	var wire := _encode_args(args)
	if _nm.is_host():
		_update_port_owner(kind, args, 1)
		_event_apply.rpc(kind, wire)
	else:
		_event_req.rpc_id(1, kind, wire)



## How many events this peer refused to send for want of a required node.
##
## The refusal is otherwise invisible: the receiving _nodes_alive() guard would have
## dropped the same event anyway, so nothing downstream changes and a test
## watching the far side cannot tell the two cases apart. Counted so it can be.
var events_refused: int = 0


## Complain here rather than dropping the event silently on every peer.
##
## Returns false for an event that cannot be applied, having already said which
## key was missing — an assert would take the whole session down over one
## mis-sent event, which is worse than the event not happening.
func _has_required_nodes(kind: NetEvents.Event, args: Dictionary) -> bool:
	if not EV_NODE_KEYS.has(kind):
		return true
	for key: String in EV_NODE_KEYS[kind]:
		if not is_instance_valid(args.get(key)):
			events_refused += 1
			push_error("[NetObjectSync] event %d needs a valid '%s' node" % [kind, key])
			return false
	return true

@rpc("any_peer", "call_remote", "reliable", 0)
func _event_req(kind: NetEvents.Event, wire: Dictionary) -> void:
	if not _nm.is_host():
		return
	var sender := multiplayer.get_remote_sender_id()
	# Accepted peer, not merely a connected one -- see
	# NetworkManager.is_accepted_peer.
	if not _nm.is_accepted_peer(sender):
		return
	# The room is the host's to change. The page is greyed for everybody else, so this is a peer that is not ours.
	if kind == NetEvents.Event.EV_ROOM_OPTIONS:
		print("[NetObjectSync] peer %d sent room options: refused, they are the host's" % sender)
		return
	_apply_event(kind, wire)
	_update_port_owner(kind, _decode_args(wire), sender)
	# Relay to everyone except the originator (who already has the state).
	for id: int in _nm.peers:
		if id != 1 and id != sender:
			_event_apply.rpc_id(id, kind, wire)


@rpc("authority", "call_remote", "reliable", 0)
func _event_apply(kind: NetEvents.Event, wire: Dictionary) -> void:
	_apply_event(kind, wire)


func _update_port_owner(kind: NetEvents.Event, args: Dictionary, peer_id: int) -> void:
	if not _nm.is_host():
		return
	if kind == NetEvents.Event.EV_PORT_PLUG and _nodes_alive(args, ["sys", "ctrl"]):
		_nm.netplay_handoff_port(args["sys"], int(args.get("port", 0)), peer_id)
	elif kind == NetEvents.Event.EV_PORT_UNPLUG and _nodes_alive(args, ["sys"]):
		_nm.netplay_handoff_port(args["sys"], int(args.get("port", 0)), 0)


func _apply_event(kind: NetEvents.Event, wire: Dictionary) -> void:
	_suppressed(_dispatch_event.bind(kind, _decode_args(wire)))


## The arms marked host-authoritative run through _unsuppressed() rather than
## suppressed like the rest: see that method for why the hole has to be there.
##
## Where an arm still probes with has_method() it is because the receiver really
## is heterogeneous, and the probe is the dispatch: a TV lead's `owner` is a
## console or a deck, `book` and the file-backed objects span five unrelated
## classes plus whatever a mod ships, and for those the status line is an
## optional nicety that a plain node is right to not have. An arm whose receiver
## is known — `sys` (only a RetroSystem reports one, and object_sync_tests'
## stand-in carries every method an arm calls), the TV, and NetworkManager
## itself — calls straight through, because a missing method there is a bug that
## should be a loud crash rather than a room that silently stops responding to
## one control.
func _dispatch_event(kind: NetEvents.Event, args: Dictionary) -> void:
	# Every arm below used to repeat its own _nodes_alive(a, [...]) list, and those 44
	# lists were a second copy of EV_NODE_KEYS -- the same contract written twice,
	# agreeing only for as long as both were edited together. The table is the one
	# the SEND side already checks in _has_required_nodes, so it is now the only
	# place a new event declares which nodes it needs.
	if not _nodes_alive(args, EV_NODE_KEYS.get(kind, [])):
		return
	match kind:
		NetEvents.Event.EV_CART_INSERT:
			# "yaw" is the spin the sender's hand seated a disc at. Absent from a
			# peer on a build that did not send it, so it defaults to square.
			args["sys"].restore_cartridge(args["cart"], float(args.get("yaw", 0.0)))
		NetEvents.Event.EV_CART_REMOVE:
			args["sys"].net_release_cartridge()
		NetEvents.Event.EV_SLOT2_INSERT:
			args["sys"].restore_slot2_cartridge(args["cart"])
		NetEvents.Event.EV_SLOT2_REMOVE:
			args["sys"].net_release_slot2_cartridge()
		NetEvents.Event.EV_TAPE_INSERT:
			args["vcr"].restore_media(args["tape"])
		NetEvents.Event.EV_TAPE_REMOVE:
			args["vcr"].net_release_tape()
		NetEvents.Event.EV_TV_PLUG:
			# A console carries the cable channel and the set's own input
			# ("in" is Composite 1-4, absent on events from before there
			# were four). Anything else is guarded rather than assumed the
			# way tv_panel guards on_tv_connected: the VCR and DVD player
			# used to satisfy this call with an empty override, which is a
			# method existing only to be called into and do nothing.
			if args["owner"] is RetroSystem:
				args["owner"].restore_cable_connection(args["tv"], int(args.get("ch", 0)),
					int(args.get("in", 0)))
			elif args["owner"].has_method("restore_cable_connection"):
				args["owner"].restore_cable_connection(args["tv"])
		NetEvents.Event.EV_TV_UNPLUG:
			args["tv"].release_input(int(args.get("in", 0)))
		NetEvents.Event.EV_RCA_PLUG:
			# The lead names the socket by device + node name, so a peer needs no
			# shared numbering of ports to put the same end in the same place.
			args["cable"].net_seat_plug(int(args.get("end", 0)), int(args.get("cord", 0)),
				args["dev"], str(args.get("port", "")))
		NetEvents.Event.EV_RCA_UNPLUG:
			args["cable"].net_release_plug(int(args.get("end", 0)), int(args.get("cord", 0)))
		NetEvents.Event.EV_PORT_PLUG:
			args["ctrl"].restore_port_connection(args["sys"], int(args.get("port", 0)))
		NetEvents.Event.EV_PORT_UNPLUG:
			var port := int(args.get("port", 0))
			args["sys"].net_release_controller_port(port)
		NetEvents.Event.EV_SYS_POWER:
			# Client intent — the host toggles for real. Un-suppressed so the
			# host's own hook broadcasts NetEvents.Event.EV_SYS_POWER_STATE afterwards.
			if _nm.is_host():
				_unsuppressed(args["sys"].toggle_power)
		NetEvents.Event.EV_SYS_POWER_STATE:
			args["sys"].net_set_remote_power(bool(args.get("on", false)))
		NetEvents.Event.EV_SYS_RESET:
			# Like power intent, reset is host-authoritative. RetroSystem.reset()
			# frame-schedules the actual core reset when lockstep is active.
			if _nm.is_host():
				_unsuppressed(args["sys"].reset)
		NetEvents.Event.EV_TV_POWER:
			args["tv"].remote_power_toggle()
		NetEvents.Event.EV_TV_VOL_UP:
			args["tv"].remote_volume_up()
		NetEvents.Event.EV_TV_VOL_DOWN:
			args["tv"].remote_volume_down()
		NetEvents.Event.EV_TV_MUTE:
			args["tv"].remote_mute_toggle()
		NetEvents.Event.EV_TV_CRT:
			args["tv"].set_crt_enabled(bool(args.get("on", true)))
		NetEvents.Event.EV_TV_STEREO:
			args["tv"].set_stereo_mode(int(args.get("mode", 0)))
		NetEvents.Event.EV_TV_AUDIO_MODE:
			args["tv"].set_audio_mode(int(args.get("mode", 0)))
		NetEvents.Event.EV_TV_AUDIO_OUT:
			args["tv"].set_audio_out(int(args.get("mode", 0)))
		NetEvents.Event.EV_AMP_MODE:
			args["amp"].set_decode_mode(int(args.get("mode", 0)))
		NetEvents.Event.EV_MAINS_CORD_PLUG:
			var plugged := PowerInput.of(args["obj"])
			if plugged != null and plugged.captive is CaptiveMainsCord:
				MainsSync.seat((plugged.captive as CaptiveMainsCord).wall_plug, args["dev"],
					str(args.get("port", "")))
		NetEvents.Event.EV_MAINS_CORD_UNPLUG:
			var pulled := PowerInput.of(args["obj"])
			if pulled != null and pulled.captive is CaptiveMainsCord:
				MainsSync.release((pulled.captive as CaptiveMainsCord).wall_plug)
		NetEvents.Event.EV_MAINS_CORD_HIDDEN:
			if args["obj"].has_method("set_mains_cord_hidden"):
				args["obj"].set_mains_cord_hidden(bool(args.get("hidden", false)))
		NetEvents.Event.EV_TV_ASPECT:
			args["tv"].set_widescreen(bool(args.get("on", false)))
		NetEvents.Event.EV_TV_SOURCE:
			args["tv"].set_source(int(args.get("source", 0)))
		NetEvents.Event.EV_TV_CHANNEL:
			args["tv"].net_set_channel_state(int(args.get("source", 0)),
				int(args.get("rf", 3)), int(args.get("index", -1)))
		NetEvents.Event.EV_ROOM_LIGHTS:
			if args["switch"].has_method("set_lights_on"):
				args["switch"].set_lights_on(bool(args.get("on", true)))
		NetEvents.Event.EV_PULL_LIGHT:
			if args["cord"].has_method("set_lit_remote"):
				args["cord"].set_lit_remote(bool(args.get("on", true)))
		NetEvents.Event.EV_BLINDS:
			if args["blinds"].has_method("set_drop_remote"):
				args["blinds"].set_drop_remote(float(args.get("drop", 1.0)))
			if args.has("tilt") and args["blinds"].has_method("set_tilt_remote"):
				args["blinds"].set_tilt_remote(float(args["tilt"]))
		NetEvents.Event.EV_TIME_OF_DAY:
			if args["clock"].has_method("net_set_time"):
				args["clock"].net_set_time(float(args.get("time", 0.75)))
		NetEvents.Event.EV_DOOR:
			if args["door"].has_method("set_state_remote"):
				args["door"].set_state_remote(float(args.get("deg", 0.0)),
					bool(args.get("latched", true)))
		NetEvents.Event.EV_ROOM_OPTIONS:
			var root: Node = _nm.world_root_node()
			if root == null:
				return
			for node: Node in get_tree().get_nodes_in_group(ScenePersistence.LOOK_GROUP):
				if node is RoomLook and root.is_ancestor_of(node) and args.get("look") is String:
					(node as RoomLook).set_look(args["look"])
			_apply_room_options(root, str(args.get("room", "")), args.get("values"))
		NetEvents.Event.EV_SYS_VIDEO_OUT:
			args["sys"].set_video_out_enabled(bool(args.get("on", true)))
		NetEvents.Event.EV_SYS_GRAVITY:
			args["sys"].set_ignore_gravity(bool(args.get("on", false)))
		NetEvents.Event.EV_TV_SIZE:
			args["tv"].set_tv_scale(float(args.get("scale", 1.0)))
		NetEvents.Event.EV_VCR_CMD:
			# Transport is host-authoritative; the host executes the command and
			# its state broadcast (send_media_state) drives every peer's local
			# playback (M5 drift sync). Run un-suppressed so the transport hook's
			# _net_push_state() actually broadcasts.
			if _nm.is_host():
				_unsuppressed(_host_vcr_cmd.bind(args["vcr"], str(args.get("cmd", ""))))
		NetEvents.Event.EV_BOOK_PAGE:
			if args["book"].has_method("set_page"):
				args["book"].set_page(int(args.get("state", 0)), int(args.get("leaf", 0)))
		NetEvents.Event.EV_BOOK_SIZE:
			args["book"].set("size_scale", float(args.get("scale", 1.0)))
		NetEvents.Event.EV_BOOK_HALF:
			args["book"].set("half_page_mode", bool(args.get("on", false)))
		NetEvents.Event.EV_BOOK_DIRECTION:
			args["book"].set("reading_direction", clampi(int(args.get("direction", 0)), 0, 1))
		NetEvents.Event.EV_MEMCARD_INSERT:
			args["sys"].restore_memory_card(args["card"], _memcard_slot_of(args))
		NetEvents.Event.EV_MEMCARD_REMOVE:
			args["sys"].net_release_memory_card(_memcard_slot_of(args))
		NetEvents.Event.EV_TRAY:
			args["sys"].net_set_tray_open(bool(args.get("open", false)))
		NetEvents.Event.EV_DISK_OP:
			# Client disc-swap intent — the host frame-schedules it for all
			# peers through the netplay session (system.gd _request_disk_op).
			if _nm.is_host():
				_nm.netplay_schedule_disk(args["sys"], int(args.get("op", 0)),
					str(args.get("md5", "")), int(args.get("index", 0)))
		NetEvents.Event.EV_DVD_INSERT:
			args["dvd"].restore_media(args["disc"], float(args.get("yaw", 0.0)))
		NetEvents.Event.EV_DVD_REMOVE:
			args["dvd"].net_release_disc()
		NetEvents.Event.EV_DVD_CMD:
			# DVD transport/menu is host-authoritative: the host executes the
			# command and its state broadcast (send_media_state) drives every
			# peer's local playback. Run un-suppressed so the command hook's
			# _net_push_state() actually broadcasts.
			if _nm.is_host():
				_unsuppressed(_host_dvd_cmd.bind(args["dvd"], str(args.get("cmd", ""))))
		NetEvents.Event.EV_AUDIO_INSERT:
			# The side a cassette or an LP went in with (absent from an older peer: side A).
			args["player"].restore_media(args["media"], float(args.get("yaw", 0.0)), clampi(int(args.get("side", 0)), 0, 1))
		NetEvents.Event.EV_AUDIO_REMOVE:
			# Through the deck's own loader, not the snap zone. A seated item is
			# NOT held by the zone — MediaSlot/MediaTray both drop it and reparent
			# it as they take ownership — so the old get_node("MediaSlot").
			# drop_object() here unseated nothing at all on a tray deck.
			# A boombox holds a cassette and a CD at once: the event says which came out.
			if args.has("medium") and args["player"] is Boombox:
				(args["player"] as Boombox).remove_medium(str(args["medium"]))
			else:
				args["player"].remove_media()
		NetEvents.Event.EV_AUDIO_CMD:
			# Audio transport is host-authoritative: the host executes and its
			# state broadcast (send_media_state) drives every peer's local
			# playback. Run un-suppressed so the command hook's _net_push_state()
			# actually broadcasts.
			if _nm.is_host():
				_unsuppressed(_host_audio_cmd.bind(args["player"],
					str(args.get("cmd", "")), int(args.get("index", -1))))


## The three transport arms below are the host carrying out a client's command.
## None of them has a `_:` arm, deliberately: a host that predates a command
## no-ops on it rather than misfiring some other transport.
func _host_vcr_cmd(vcr: Node, cmd: String) -> void:
	match cmd:
		"play": vcr.remote_play()
		"pause": vcr.remote_pause()
		"stop": vcr.remote_stop()
		"ff": vcr.remote_ff()
		"rew": vcr.remote_rewind()


func _host_dvd_cmd(dvd: Node, cmd: String) -> void:
	match cmd:
		"play": dvd.remote_play()
		"pause": dvd.remote_pause()
		"stop": dvd.remote_stop()
		"menu_up": dvd.dvd_menu_up()
		"menu_down": dvd.dvd_menu_down()
		"menu_left": dvd.dvd_menu_left()
		"menu_right": dvd.dvd_menu_right()
		"ok": dvd.dvd_ok()
		"root": dvd.dvd_root_menu()
		"next_ch": dvd.dvd_next_chapter()
		"prev_ch": dvd.dvd_prev_chapter()
		"ff": dvd.remote_ff()
		"rew": dvd.remote_rewind()
		"audio": dvd.dvd_cycle_audio()
		"subtitle": dvd.dvd_cycle_subtitle()


## `index` is the band the needle lands on, and is carried the way
## NetEvents.Event.EV_TV_CHANNEL and NetEvents.Event.EV_DISK_OP carry theirs.
func _host_audio_cmd(ap: Node, cmd: String, index: int) -> void:
	match cmd:
		"play": ap.remote_play()
		"pause": ap.remote_pause()
		"stop": ap.remote_stop()
		"ff": ap.remote_ff()
		"rew": ap.remote_rewind()
		"use_tape", "use_cd":      # a boombox's key for the other medium, sent before its transport command
			if ap is Boombox:
				(ap as Boombox).select(Boombox.CD if cmd == "use_cd" else Boombox.TAPE)
		"next": ap.remote_next()
		"prev": ap.remote_prev()
		"track": ap.remote_goto_track(index)


## Which card slot a memcard event names, clamped to slots that exist. Defaults
## to slot A so an event from a peer that predates two-slot consoles still lands
## on the slot it meant.
func _memcard_slot_of(args: Dictionary) -> int:
	return clampi(int(args.get("slot", 0)), 0, RetroSystem.MEMCARD_SLOT_NODES.size() - 1)


## Every node `args` names under `keys` is still a live instance -- what each
## event kind lists in EV_NODE_KEYS, checked before an arm touches any of them.
func _nodes_alive(args: Dictionary, keys: Array) -> bool:
	for k: String in keys:
		if not is_instance_valid(args.get(k)):
			return false
	return true


## Encode node references as {"$id": net_id} (registered) or {"$path": path}
## (scene-placed, e.g. the room TV); primitives pass through.
func _encode_args(args: Dictionary) -> Dictionary:
	var out := {}
	for k: Variant in args:
		var v: Variant = args[k]
		if v is Node:
			var id := id_of(v)
			var holder := _registered_holder(v as Node) if id < 0 else null
			if id >= 0:
				out[k] = {"$id": id}
			elif holder != null:
				# Part of a registered object rather than one itself: a deck built
				# into a combination set. Every peer builds the same cabinet, so the
				# path inside it names the same node everywhere, where its absolute
				# path names whatever the set happens to be called on this peer.
				out[k] = {"$id": id_of(holder), "$sub": str(holder.get_path_to(v as Node))}
			else:
				out[k] = {"$path": str((v as Node).get_path())}
		else:
			out[k] = v
	return out


## The nearest registered ancestor of a node that is not registered itself, or
## null. Only a node that is PART of a synced object has one: a built-in deck.
func _registered_holder(node: Node) -> Node:
	var p := node.get_parent()
	while p != null:
		if id_of(p) >= 0:
			return p
		p = p.get_parent()
	return null


## A registered object, or a node inside one when `sub` names it.
func _resolve_id(net_id: int, sub: String) -> Node:
	var node: Node = _registry.get(net_id)
	if not is_instance_valid(node) or sub.is_empty():
		return node
	return node.get_node_or_null(NodePath(sub))


func _decode_args(wire: Dictionary) -> Dictionary:
	var out := {}
	for k: Variant in wire:
		var v: Variant = wire[k]
		if v is Dictionary and (v as Dictionary).has("$id"):
			out[k] = _resolve_id(int(v["$id"]), str((v as Dictionary).get("$sub", "")))
		elif v is Dictionary and (v as Dictionary).has("$path"):
			out[k] = get_node_or_null(NodePath(str(v["$path"])))
		else:
			out[k] = v
	return out


# ── VCR playback sync (M5) ────────────────────────────────────────────────────
# Drift-corrected, not lockstep: the host's transport is authoritative and every
# peer plays its own local copy of the video (delivered by NetFileTransfer).
# State goes out reliably on every transport change (vcr_player hooks) plus a
# heartbeat while playing; peers seek when they drift past the tolerance.

## Broadcast one deck's transport state (host only).
##
## The VCR, the DVD player and the CD/cassette player used to have a send
## function, an RPC and a net_apply_state arity each — three of everything for
## one idea — and the heartbeat below picked between them by sniffing which keys
## the returned Dictionary happened to carry. The payload IS the deck's own
## state dictionary, so one path carries all three and a deck that grows a field
## does not need a new RPC signature.
func send_media_state(deck: Node) -> void:
	if not _nm.is_host():
		return
	if not deck.has_method("net_get_state"):
		return
	# A deck built into a set is named through the set, as an event names it.
	var id := id_of(deck)
	var sub := ""
	if id < 0:
		var holder := _registered_holder(deck)
		if holder == null:
			return
		id = id_of(holder)
		sub = str(holder.get_path_to(deck))
	_media_state.rpc(id, sub, deck.net_get_state())


func _host_media_heartbeat() -> void:
	for id: int in _registry:
		var node: Node = _registry[id]
		if not is_instance_valid(node):
			continue
		if node.has_method("net_get_state") and bool(node.get("is_playing")):
			send_media_state(node)
		# A combination set's own decks, which are not registered objects.
		if node is RetroTV:
			for deck: MediaTransport in (node as RetroTV).decks().decks():
				if bool(deck.get("is_playing")):
					send_media_state(deck)


@rpc("authority", "call_remote", "reliable", 0)
func _media_state(net_id: int, sub: String, state: Dictionary) -> void:
	var node := _resolve_id(net_id, sub)
	if is_instance_valid(node) and node.has_method("net_apply_state"):
		_suppressed(node.call.bind("net_apply_state", state))


# ── File-backed objects (M3) ──────────────────────────────────────────────────
#
# Spawn entries for file-backed objects carry file_md5/file_size so clients can
# resolve content they don't have at the host's path. Policy per kind:
#  - book / video: transferable via NetFileTransfer (content-addressed).
#  - rom: HASH-VERIFY ONLY — never transferred (copyright: see file_transfer.gd).
#    The client searches its own rom library for a byte-identical file and remaps
#    the path; a missing ROM just means netplay won't start for that peer.

## md5 -> {net_id, prop} for transfers this client has in flight.
var _fetching: Dictionary = {}
var _ft_wired := false
## net_id -> album-fetch state {name, dir, single, total, remaining:{md5:track},
## final} while a client is downloading a multi-track album.
var _album_fetch: Dictionary = {}
const ALBUM_CACHE_DIR := "user://net_cache/albums"


## What file (if any) backs this object: {kind, prop}.
func _file_desc(node: Node) -> Dictionary:
	if node is PDFBook:
		return {"kind": "book", "prop": "pdf_path"}
	if node is RetroCartridge:
		return {"kind": "rom", "prop": "rom_path"}
	if node is VCRTape:
		return {"kind": "video", "prop": "video_path"}
	if node is DVDDisc:
		# Transferable, like the tapes: a disc image is user media. Only
		# single-file images (.iso/.img) carry a hash at all — a VIDEO_TS folder
		# has no single md5, so it neither transfers nor resolves on a peer.
		return {"kind": "dvd", "prop": "dvd_path"}
	if node is Poster:
		# Listed as transferable in FileTransfer.TRANSFER_KINDS all along, and
		# never described here, so a poster's picture never reached a peer. A
		# Game Boy Printer's printout is one (GbPrinter), written on the peer
		# that tore it.
		return {"kind": "poster", "prop": "image_path"}
	if node is AudioDisc or node is AudioCassette or node is VinylRecord:
		# Music albums are folders or playlists (no single hash): a peer's own
		# album of the same name is used first, and one without it fetches the
		# tracks one by one (_start_album_fetch).
		return {"kind": "music", "prop": "album_path"}
	return {}


## Host: attach file_md5/file_size to a spawn entry. Uses the persistent hash
## cache; a cache miss hashes on a worker thread and follows up with _file_info
## so big files (videos) never hitch the frame.
func _augment_file_fields(node: Node, entry: Dictionary) -> void:
	if not _nm.is_host():
		return
	var d := _file_desc(node)
	if d.is_empty():
		return
	# A carrier made from a media server (Jellyfin, Subsonic) is a small manifest of items, not files: it goes
	# inline, and a peer resolves each item against ITS OWN server. No token is in it; no hashing, no transfer.
	var held := str(node.get(d["prop"]))
	if RemoteMedia.is_manifest(held):
		entry["remote_manifest"] = {"prop": str(d["prop"]), "name": held.get_file(),
			"text": FileAccess.get_file_as_string(held)}
		return
	# Music albums are folders of tracks, and a tape may be a playlist of several
	# recordings — carry the set's name (for the peer's verify-by-name fast path)
	# plus a per-file manifest (name/md5/size) IN PLAY ORDER so a peer without it
	# can fetch it file-by-file and play it in the same order. Hashing may be
	# deferred to a worker thread; the follow-up _album_manifest RPC re-enters
	# resolution.
	if _is_file_set(d, str(node.get(d["prop"]))):
		var album := str(node.get(d["prop"]))
		if album.is_empty():
			return
		var kind := str(d["kind"])
		entry["album_name"] = album.get_file()
		var manifest := _music_manifest_of(album, kind, false)   # cache-only, non-blocking
		if not manifest.is_empty():
			_register_album_serve(album, kind)
			entry["tracks"] = manifest
			return
		var album_net_id := id_of(node)
		if album_net_id < 0 or node.has_meta("net_hashing"):
			return
		node.set_meta("net_hashing", true)
		BackgroundTask.start(func() -> void:
			var m := _music_manifest_of(album, kind, true)   # blocking hash on the worker
			call_deferred("_on_music_hashed", album_net_id, album, m), false, "netplay album hash")
		return
	var path := str(node.get(d["prop"]))
	if path.is_empty() or not FileAccess.file_exists(path):
		return
	var md5 := str(node.get_meta("net_md5", ""))
	if md5.is_empty():
		md5 = NetFileTransfer.cached_hash_of(path)
	if not md5.is_empty():
		node.set_meta("net_md5", md5)
		entry["file_md5"] = md5
		entry["file_size"] = NetFileTransfer.size_of(path)
		if NetFileTransfer.TRANSFER_KINDS.has(str(d["kind"])):
			_nm.file_transfer().serve_register(md5, path)
		return
	# Not cached yet — hash in the background, then broadcast the follow-up.
	var net_id := id_of(node)
	if net_id < 0 or node.has_meta("net_hashing"):
		return
	node.set_meta("net_hashing", true)
	BackgroundTask.start(func() -> void:
		var h := NetFileTransfer.hash_of(path)
		call_deferred("_on_file_hashed", net_id, h, path), false, "netplay file hash")


func _on_file_hashed(net_id: int, md5: String, path: String) -> void:
	var node: Node = _registry.get(net_id)
	if not is_instance_valid(node) or md5.is_empty():
		return
	node.remove_meta("net_hashing")
	node.set_meta("net_md5", md5)
	var d := _file_desc(node)
	if NetFileTransfer.TRANSFER_KINDS.has(str(d.get("kind", ""))):
		_nm.file_transfer().serve_register(md5, path)
	if _nm.is_host() and _nm.is_active():
		_file_info.rpc(net_id, md5, NetFileTransfer.size_of(path))


@rpc("authority", "call_remote", "reliable", 0)
func _file_info(net_id: int, md5: String, size: int) -> void:
	var node: Node = _registry.get(net_id)
	if is_instance_valid(node):
		_resolve_file_fields(node, {"file_md5": md5, "file_size": size})


## Client: make the object's backing file usable locally, or arrange for it.
func _resolve_file_fields(node: Node, entry: Dictionary) -> void:
	if not _nm.is_client():
		return
	var d := _file_desc(node)
	if d.is_empty():
		return
	var prop := str(d["prop"])
	var kind := str(d["kind"])
	var path := str(node.get(prop))
	if entry.get("remote_manifest") is Dictionary:
		var carried: Dictionary = entry["remote_manifest"]
		var taken := RemoteMedia.import_manifest(str(carried.get("name", "")), str(carried.get("text", "")))
		if str(carried.get("prop", "")) == prop and not taken.is_empty():
			node.set(prop, taken)
		else:
			push_warning("[NetObjectSync] a peer's media-server manifest was not usable (%s)" % str(carried.get("name", "")))
		return
	# What this device already holds of a server's is its own: never blanked for want of a file.
	if RemoteMedia.is_manifest(path):
		return
	# A playlist tape arrives as one (its manifest follow-up has no path in it).
	if _is_file_set(d, path) or entry.has("album_name"):
		# 1) keep the host's path if it exists locally (same machine / shared lib).
		# A playlist only counts if what it lists is here too.
		if kind == "video":
			if not path.is_empty() and not RomLibrary.video_recordings(path).is_empty():
				return
		elif not path.is_empty() and (FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path)):
			return
		# 2) verify-by-name: reuse our own album of the same name — no transfer.
		var album_name := str(entry.get("album_name", path.get_file()))
		var local_album := RomLibrary.find_music_album(album_name) if kind == "music" else ""
		if not local_album.is_empty():
			node.set(prop, local_album)
			return
		# 3) transfer it track-by-track using the manifest. If the manifest isn't
		# here yet (host still hashing), wait for the _album_manifest follow-up.
		var tracks: Array = entry.get("tracks", [])
		if tracks.is_empty():
			node.set(prop, "")
			return
		_start_album_fetch(node, album_name, tracks)
		return
	if not path.is_empty() and FileAccess.file_exists(path):
		return   # host's path happens to exist here (same machine / shared lib)
	# A picture the game ships (a ready-made layout's poster): every peer has it, and
	# in an exported build it is no FILE, only a resource.
	if kind == "poster" and path.begins_with("res://") and ResourceLoader.exists(path, "Texture2D"):
		return
	var md5 := str(entry.get("file_md5", ""))
	var size := int(entry.get("file_size", 0))
	if md5.is_empty():
		# Host hasn't hashed it yet — _file_info will re-enter when it has.
		node.set(prop, "")
		return
	if kind == "rom":
		# Verify-only: find our own byte-identical copy, never transfer.
		#
		# DVDs used to share this branch on the grounds that a video disc is as
		# copyrighted as a game. They are now treated like the VCR tapes beside
		# them -- user media the room may hand over -- which is an owner's
		# decision about their own library, not a technical one. ROMs and
		# firmware remain the hard line and are not negotiable here.
		var dirs: Array = [RomLibrary.default_roms_root()]
		var local_copy := NetFileTransfer.resolve_by_md5(md5, kind, size, path, dirs)
		if not local_copy.is_empty():
			node.set(prop, local_copy)
			print("[NetObjectSync] %s matched by hash: %s" % [kind, local_copy])
		else:
			node.set(prop, "")
			print("[NetObjectSync] %s %s… not in local library (verify-only, not transferred)" % [kind, md5.left(8)])
		return
	var found := NetFileTransfer.resolve_by_md5(md5, kind, size, path)
	if not found.is_empty():
		node.set(prop, found)
		return
	# Fetch it. Track by md5 so transfer signals route back to this object.
	node.set(prop, "")
	_wire_transfer_signals()
	_fetching[md5] = {"net_id": id_of(node), "prop": prop}
	if node.has_method("net_set_download_status"):
		node.call("net_set_download_status", "DOWNLOADING…")
	_nm.file_transfer().request_file(md5, kind, size, path.get_extension())


func _wire_transfer_signals() -> void:
	if _ft_wired:
		return
	_ft_wired = true
	var ft: NetFileTransfer = _nm.file_transfer()
	ft.transfer_progress.connect(_on_transfer_progress)
	ft.transfer_done.connect(_on_transfer_done)
	ft.transfer_failed.connect(_on_transfer_failed)


func _fetch_node(md5: String) -> Node:
	var info: Dictionary = _fetching.get(md5, {})
	if info.is_empty():
		return null
	var node: Node = _registry.get(int(info["net_id"]))
	return node if is_instance_valid(node) else null


func _on_transfer_progress(md5: String, received: int, total: int) -> void:
	# Album tracks report progress via a track counter in _album_track_ready, not
	# per-byte, so a single track's % doesn't clobber the "n/N" status.
	if _fetching.get(md5, {}).get("album", false):
		return
	var node := _fetch_node(md5)
	if node != null and node.has_method("net_set_download_status") and total > 0:
		node.call("net_set_download_status", "DOWNLOADING %d%%" % int(received * 100.0 / total))


func _on_transfer_done(md5: String, path: String) -> void:
	var info: Dictionary = _fetching.get(md5, {})
	_fetching.erase(md5)
	if info.get("album", false):
		_album_track_ready(int(info.get("net_id", -1)), md5, path)
		return
	var node: Node = _registry.get(int(info.get("net_id", -1)))
	if is_instance_valid(node):
		if node.has_method("net_set_download_status"):
			node.call("net_set_download_status", "")
		node.set(str(info["prop"]), path)


func _on_transfer_failed(md5: String, reason: String) -> void:
	var info: Dictionary = _fetching.get(md5, {})
	_fetching.erase(md5)
	if info.get("album", false):
		_album_fetch_failed(int(info.get("net_id", -1)), reason)
		return
	var node: Node = _registry.get(int(info.get("net_id", -1)))
	if is_instance_valid(node) and node.has_method("net_set_download_status"):
		node.call("net_set_download_status", "UNAVAILABLE")
	print("[NetObjectSync] transfer %s… failed: %s" % [md5.left(8), reason])


# ── Music album transfer (multi-track) ────────────────────────────────────────
# An album is a folder of tracks, a single audio file or a playlist, and a tape
# may be a playlist of recordings. Either transfers as a set of ordinary
# single-file transfers keyed by each file's MD5, driven by a manifest
# [{name, md5, size}] the host builds in play order. The client fetches each
# missing file into the shared net cache, then reassembles the set in a folder
# of its own with a playlist that keeps the host's order.

const TAPE_CACHE_DIR := "user://net_cache/tapes"
## What a reassembled set's order is written to. Not a dotfile: a folder listing
## leaves those out, and then the album would play in name order after all.
const SET_PLAYLIST := "playlist.m3u8"


## The playlist a peer writes for a set it assembled: its entries in the host's order, and the host's `#SIDE B` line
## where side B begins (a cassette's or an LP's), so the peer's copy has the same sides.
static func assembled_playlist_text(dests: Array) -> String:
	var listed := PackedStringArray()
	for dest_info: Dictionary in dests:
		if bool(dest_info.get("side_b", false)):
			listed.append("#SIDE B")
		# A name starting "#" would read as a comment line.
		var entry_name := str(dest_info["name"])
		listed.append("./" + entry_name if entry_name.begins_with("#") else entry_name)
	return "#EXTM3U\n" + "\n".join(listed) + "\n"


## An object backed by a SET of files rather than one: any music album, or a tape
## that is a playlist.
func _is_file_set(rec: Dictionary, path: String) -> bool:
	var kind := str(rec.get("kind", ""))
	return kind == "music" or (kind == "video" and RomLibrary.is_playlist(path))


## The files of a set, in the order they play.
static func _file_set_members(album: String, kind: String) -> PackedStringArray:
	return RomLibrary.music_tracks(album) if kind == "music" else RomLibrary.video_recordings(album)


## Build the album's track manifest. allow_hash=false uses only cached hashes and
## returns [] if any track isn't cached yet (caller then hashes off-thread);
## allow_hash=true hashes every track (blocking — run on a worker thread).
func _music_manifest_of(album: String, kind: String, allow_hash: bool) -> Array:
	var out: Array = []
	# Where side B begins (the playlist's `#SIDE B`), so a peer that fetches the album writes it back.
	var side_b_from := -1
	if kind == "music":
		var sides := RomLibrary.music_sides(album)
		if bool(sides["marked"]):
			side_b_from = (sides["a"] as PackedStringArray).size()
	var index := -1
	for tp: String in _file_set_members(album, kind):
		index += 1
		var md5 := NetFileTransfer.cached_hash_of(tp)
		if md5.is_empty():
			if not allow_hash:
				return []
			md5 = NetFileTransfer.hash_of(tp)
			if md5.is_empty():
				continue
		var row := {"name": tp.get_file(), "md5": md5, "size": NetFileTransfer.size_of(tp)}
		if index == side_b_from:
			row["side_b"] = true
		out.append(row)
	return out


## Host: offer each track for download by hash (main-thread only — _serve isn't
## guarded for worker threads), at its real path: a playlist's entries need not
## be inside its folder, or any one folder.
func _register_album_serve(album: String, kind: String) -> void:
	for tp: String in _file_set_members(album, kind):
		var md5 := NetFileTransfer.cached_hash_of(tp)
		if not md5.is_empty():
			_nm.file_transfer().serve_register(md5, tp)


## Host: a background album hash finished — register the tracks and broadcast the
## manifest so peers who were waiting can start fetching.
func _on_music_hashed(net_id: int, album: String, manifest: Array) -> void:
	var node: Node = _registry.get(net_id)
	if not is_instance_valid(node) or manifest.is_empty():
		return
	node.remove_meta("net_hashing")
	_register_album_serve(album, str(_file_desc(node).get("kind", "music")))
	if _nm.is_host() and _nm.is_active():
		_album_manifest.rpc(net_id, str(album).get_file(), manifest)


@rpc("authority", "call_remote", "reliable", 0)
func _album_manifest(net_id: int, album_name: String, tracks: Array) -> void:
	var node: Node = _registry.get(net_id)
	if is_instance_valid(node):
		_resolve_file_fields(node, {"album_name": album_name, "tracks": tracks})


## Client: begin fetching every track of an album. Tracks already in the net cache
## are consumed immediately; the rest are requested over the wire.
func _start_album_fetch(node: Node, album_name: String, tracks: Array) -> void:
	var net_id := id_of(node)
	if net_id < 0 or tracks.is_empty():
		return
	if _album_fetch.has(net_id):
		return   # already downloading this album
	var d := _file_desc(node)
	var kind := str(d.get("kind", "music"))
	var prop := str(d.get("prop", "album_path"))
	# A single-file album (the album path IS the track) stays a bare file; a
	# multi-track album, and every tape that is a playlist, reassembles into its
	# own cache folder.
	var single: bool = kind == "music" and tracks.size() == 1 \
		and str((tracks[0] as Dictionary).get("name", "")) == album_name
	var dir := ""
	if not single:
		dir = (ALBUM_CACHE_DIR if kind == "music" else TAPE_CACHE_DIR).path_join(_file_set_dir_name(album_name))
		DirAccess.make_dir_recursive_absolute(dir)
	# Where each entry lands, in play order. Names come from the host, so they are
	# cut to a bare file name; two different files of one name (a playlist can
	# draw on several folders) are told apart by their place in it.
	var dests: Array = []
	var taken: Dictionary = {}
	var remaining: Dictionary = {}
	for i in tracks.size():
		var td := tracks[i] as Dictionary
		var md5 := str(td["md5"])
		var dest_name := str(td.get("name", "")).get_file()
		if dest_name.is_empty() or (taken.has(dest_name) and taken[dest_name] != md5):
			dest_name = "%d %s" % [i + 1, dest_name]
		taken[dest_name] = md5
		dests.append({"name": dest_name, "md5": md5, "side_b": bool(td.get("side_b", false))})
		remaining[md5] = td
	_album_fetch[net_id] = {"name": album_name, "dir": dir, "single": single, "kind": kind,
		"prop": prop, "dests": dests, "total": remaining.size(), "remaining": remaining, "final": ""}
	_wire_transfer_signals()
	node.set(prop, "")
	if node.has_method("net_set_download_status"):
		node.call("net_set_download_status", "DOWNLOADING 0/%d" % remaining.size())
	for md5: String in remaining.keys():
		var td := remaining[md5] as Dictionary
		var cached := NetFileTransfer.resolve_by_md5(md5, kind, int(td.get("size", 0)), "")
		if not cached.is_empty():
			_album_track_ready(net_id, md5, cached)
		else:
			_fetching[md5] = {"net_id": net_id, "album": true}
			_nm.file_transfer().request_file(md5, kind, int(td.get("size", 0)),
				str(td["name"]).get_extension())


## A host's set name, made safe to be one folder under the cache: a bare name,
## and a playlist's without its extension (a folder called "Mix.m3u" reads as a
## playlist FILE to anything that goes by the name).
static func _file_set_dir_name(album_name: String) -> String:
	var dir_name := album_name.get_file()
	if RomLibrary.is_playlist(dir_name):
		dir_name = dir_name.get_basename()
	return dir_name if dir_name != "" and dir_name != "." and dir_name != ".." else "set"


## Client: one album track arrived (or was already cached). Place it under the
## album folder; when the last one lands, write the host's order beside the files
## and point the object at the local album (a tape at that playlist).
func _album_track_ready(net_id: int, md5: String, cache_path: String) -> void:
	var af: Dictionary = _album_fetch.get(net_id, {})
	if af.is_empty():
		return
	var track: Dictionary = af["remaining"].get(md5, {})
	if track.is_empty():
		return
	af["remaining"].erase(md5)
	if af["single"]:
		af["final"] = cache_path
	else:
		for dest_info: Dictionary in af["dests"]:
			if str(dest_info["md5"]) != md5:
				continue
			var dest := str(af["dir"]).path_join(str(dest_info["name"]))
			if not FileAccess.file_exists(dest):
				DirAccess.copy_absolute(cache_path, dest)
		af["final"] = af["dir"]
	var node: Node = _registry.get(net_id)
	var done: int = int(af["total"]) - af["remaining"].size()
	if af["remaining"].is_empty():
		_album_fetch.erase(net_id)
		if not af["single"]:
			var order := str(af["dir"]).path_join(SET_PLAYLIST)
			var f := FileAccess.open(order, FileAccess.WRITE)
			if f != null:
				f.store_string(assembled_playlist_text(af["dests"]))
				f.close()
			if str(af["kind"]) == "video":
				af["final"] = order
		if is_instance_valid(node):
			if node.has_method("net_set_download_status"):
				node.call("net_set_download_status", "")
			node.set(str(af["prop"]), str(af["final"]))
			print("[NetObjectSync] album '%s' assembled (%d tracks)" % [af["name"], af["total"]])
	elif is_instance_valid(node) and node.has_method("net_set_download_status"):
		node.call("net_set_download_status", "DOWNLOADING %d/%d" % [done, int(af["total"])])


## Client: a track transfer failed — abandon the album (peer just won't hear it).
func _album_fetch_failed(net_id: int, reason: String) -> void:
	var af: Dictionary = _album_fetch.get(net_id, {})
	if af.is_empty():
		return
	_album_fetch.erase(net_id)
	var node: Node = _registry.get(net_id)
	if is_instance_valid(node) and node.has_method("net_set_download_status"):
		node.call("net_set_download_status", "UNAVAILABLE")
	print("[NetObjectSync] album '%s' transfer failed: %s" % [af.get("name", "?"), reason])


# ── Helpers ───────────────────────────────────────────────────────────────────

func _is_zone_snapped(node: Node) -> bool:
	var driver: Variant = VrHold.grab_driver(node)
	if driver and driver.primary and driver.primary.by is XRToolsSnapZone:
		return true
	return false


func _is_hand_held(node: Node) -> bool:
	if is_instance_valid(node.get("ray_holder")):
		return true
	if not node.has_method("is_picked_up") or not node.call("is_picked_up"):
		return false
	return not _is_zone_snapped(node)


func _is_port_peripheral(node: Node) -> bool:
	# Receiver boxes forward a fixed local desktop device; carrying the box does
	# not mean the carrier took ownership of that keyboard/mouse/gamepad.
	return not node is InputReceiver \
		and "_connected_system" in node and "_port_index" in node
