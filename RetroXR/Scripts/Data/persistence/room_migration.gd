## RoomMigration — a room's save slots follow it when it changes id.
##
## The Starlight Arcade was the mod xenu.starlightarcade, room "xenu.starlightarcade:arcade", until 2026-12-01,
## when it became the game's own arcade, room "arcade" (RoomCatalog). Its slots lived in
## user://scenes/xenu.starlightarcade%3Aarcade/; the game reads user://scenes/arcade/. They are moved there,
## manifest entries merged, files renamed only where an id is already taken. The old folder going away is the
## marker: once it is gone this does nothing, and a move that failed leaves it (and its files) to be tried again.
##
## The slots restore unchanged: the room kept every node path a save names (Set/ExitDoor, SwitchPlate/Spots,
## Outlets/Outlet3/TopPort). The old arcade's own slots stay in the folder too, though that room is gone and its
## objects come back in this one; where a name is in both, the old room's is marked as such.
##
## SceneManager re-keys its prefs (which slot each room stands on, the room to open in) through current_id() as
## they load.
class_name RoomMigration
extends RefCounted

## old room id -> the room it became.
const MOVED := {
	"xenu.starlightarcade:arcade": "arcade",
}
## Given to a slot of the room that was there already whose name an arriving slot also has.
const OLD_SUFFIX := " (old arcade)"


## The id a saved room id means now.
static func current_id(room_id: String) -> String:
	return str(MOVED.get(room_id, room_id))


## Every move in MOVED whose old folder is still there. Returns {moved: [old -> new slot ids], failed: [paths]}.
static func run(rooms_dir: String) -> Dictionary:
	var report := {"moved": [], "failed": []}
	for old_id: String in MOVED:
		_move_room(rooms_dir, old_id, str(MOVED[old_id]), report)
	return report


static func _move_room(rooms_dir: String, old_id: String, new_id: String, report: Dictionary) -> void:
	var from := rooms_dir.path_join(old_id.uri_encode())
	if not DirAccess.dir_exists_absolute(from):
		return
	var to := rooms_dir.path_join(new_id.uri_encode())
	DirAccess.make_dir_recursive_absolute(to)
	var old_m := JsonStore.read_dict(from.path_join("manifest.json"), "RoomMigration")
	var new_m := JsonStore.read_dict(to.path_join("manifest.json"), "RoomMigration")
	if new_m.is_empty():
		new_m = {"version": ScenePersistence.VERSION, "slots": []}
	var slots: Array = new_m.get("slots", [])
	var taken := {}
	var names := {}
	for s: Variant in slots:
		taken[str((s as Dictionary).get("id", ""))] = true
		names[str((s as Dictionary).get("name", ""))] = s
	var moved := 0
	for s: Variant in old_m.get("slots", []):
		var slot := s as Dictionary
		var sid := str(slot.get("id", ""))
		if sid.is_empty():
			continue
		var tid := sid
		while taken.has(tid) or FileAccess.file_exists(to.path_join(tid + ".json")):
			tid = "%08x" % (randi() & 0xffffffff)
		if not _move_file(from.path_join(sid + ".json"), to.path_join(tid + ".json"), report):
			continue
		_move_file(from.path_join(sid + ".png"), to.path_join(tid + ".png"), report)
		var slot_name := str(slot.get("name", tid))
		if names.has(slot_name):
			var there := names[slot_name] as Dictionary
			there["name"] = slot_name + OLD_SUFFIX
			names.erase(slot_name)
		slots.append({"id": tid, "name": slot_name})
		taken[tid] = true
		(report["moved"] as Array).append("%s/%s -> %s/%s" % [old_id, sid, new_id, tid])
		moved += 1
	# A room carried across a reload or a restart (SceneManager's carry), read once by the next restore. One the
	# room already has is the one its prefs expect; the arriving one goes.
	var carry := from.path_join("_carry.json")
	if FileAccess.file_exists(carry) and FileAccess.file_exists(to.path_join("_carry.json")):
		DirAccess.remove_absolute(carry)
		print("[RoomMigration] %s already has a carry: %s's dropped" % [new_id, old_id])
	else:
		_move_file(carry, to.path_join("_carry.json"), report)
	new_m["slots"] = slots
	if moved > 0 and not JsonStore.write_dict(to.path_join("manifest.json"), new_m, "RoomMigration"):
		(report["failed"] as Array).append(to.path_join("manifest.json"))
		print("[RoomMigration] %s: the manifest did not write; the old folder is kept to try again" % to)
		return
	var left := DirAccess.get_files_at(from)
	if (report["failed"] as Array).is_empty():
		DirAccess.remove_absolute(from.path_join("manifest.json"))
		left = DirAccess.get_files_at(from)
		if left.is_empty():
			DirAccess.remove_absolute(from)
	print("[RoomMigration] %s -> %s: %d slot(s) moved, %d failed, %d file(s) left in %s" % [
		old_id, new_id, moved, (report["failed"] as Array).size(), left.size(), from])


## A file that is not there is not a failure: a slot may have no picture yet.
static func _move_file(from: String, to: String, report: Dictionary) -> bool:
	if not FileAccess.file_exists(from):
		return false
	var err := DirAccess.rename_absolute(from, to)
	if err != OK:
		(report["failed"] as Array).append(from)
		print("[RoomMigration] could not move %s -> %s: %s" % [from, to, error_string(err)])
		return false
	return true
