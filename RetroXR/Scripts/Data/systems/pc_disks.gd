## PcDisks — where a modular PC's hard disks live, and how they reach dosbox_pure and come back
## (docs/dev/pc.md, "The disk").
##
## dosbox_pure installs an operating system onto a DYNAMIC VHD it makes itself, in its system folder
## (`system/dosbox_pure/<content>.vhd`, "<content> (2).vhd" when that is taken), at the size picked in its OWN menu (16 MB
## to 64 GB): there is no way to hand it an empty disk to install onto, and "Run Installed Operating System" lists every
## .vhd / .img / .ima that folder holds. So a hard disk object is a FILE in the player's data root, moved INTO that folder
## for a run and moved back after it, and the disk a first install makes is ADOPTED by the blank disk object that was in the
## machine. Nothing is ever copied, overwritten or deleted: a file in the way is set aside by name, a disk that cannot be
## moved stays where it is, and a crash between the move in and the move back is repaired at the next start from a manifest.
##
## Pure: every function takes its folders, so a suite can run it in a scratch folder.
class_name PcDisks
extends RefCounted

const DISK_DIR := "pc_disks"
const MANIFEST := ".retroxr_pc_disks.json"
const IMAGE_EXTENSIONS: Array[String] = ["vhd", "img", "ima"]
## What a staged disk is called in the core's "Select Operating System Disk Image" list.
const STAGE_PREFIX := "PC Hard Disk "
const ID_LENGTH := 8


const COPY_BLOCK := 4 * 1024 * 1024
## Tests: every move goes by copy, as it does between two filesystems.
static var copy_only_moves := false
## Tests: every move answers as it does for a file the core still holds open.
static var held_moves := false


## Tests: behave as a Quest does.
static var android_override := false
## A file touched this recently may still be being written (an upload): the migration leaves it for later.
const MIGRATE_QUIET_SEC := 20
static var _migrating := false


static func _android() -> bool:
	return android_override or OS.get_name() == "Android"


## Where the disks live. On a Quest it is INTERNAL storage beside libretro/ (DataPaths.libretro_root): the core's `system/` folder is
## there, and a disk is moved into it for a run, which is a rename only between two folders of one filesystem (the data root,
## /sdcard/Android/data, is another one: 2026-12-11, a copy of the whole image at every power on and off, and a disk the core never
## saw). The price: the Web File Manager and adb reach /sdcard and not here, so an image cannot be copied in from outside on a Quest.
## Everywhere else it is <data root>/pc_disks, through DataPaths so a relocated data root takes the disks with it.
static func disks_root() -> String:
	if _android():
		return OS.get_user_data_dir().path_join(DISK_DIR)
	return DataPaths.media_root(DISK_DIR)


## The folder the disks were in on a Quest before they moved inside (<data root>/pc_disks), "" on every other platform.
static func legacy_root() -> String:
	return DataPaths.media_root(DISK_DIR) if _android() else ""


## The images a Quest had in the old folder go to the new one, whatever their names, once and without a collision (a name taken in the
## new folder leaves that file where it is). Returns the names moved. Files touched within `quiet_sec` are left (an upload under way).
static func migrate_legacy(legacy: String, disks: String, quiet_sec := MIGRATE_QUIET_SEC) -> Array[String]:
	var moved: Array[String] = []
	if legacy.is_empty() or legacy == disks or not DirAccess.dir_exists_absolute(legacy):
		return moved
	DirAccess.make_dir_recursive_absolute(disks)
	var now := Time.get_unix_time_from_system()
	for f: String in images_in(legacy):
		var from := legacy.path_join(f)
		var to := disks.path_join(f)
		if now - float(FileAccess.get_modified_time(from)) < quiet_sec:
			print("[PcDisk] %s in the old disks folder was touched a moment ago: left for the next start" % f)
			continue
		if FileAccess.file_exists(to):
			print("[PcDisk] %s is in both disk folders: the old one stays where it is" % f)
			continue
		if move_file(from, to) == OK:
			moved.append(f)
			print("[PcDisk] disk image %s moved from the old folder %s to %s" % [f, legacy, disks])
		else:
			push_error("[PcDisk] cannot move %s out of the old disks folder: it stays there" % f)
	return moved


## `migrate_legacy` on a worker thread, once at a time: an image is hundreds of MB and the move across filesystems is a copy.
static func migrate_legacy_async() -> void:
	var legacy := legacy_root()
	if legacy.is_empty() or _migrating or not DirAccess.dir_exists_absolute(legacy) or images_in(legacy).is_empty():
		return
	_migrating = true
	var disks := disks_root()
	BackgroundTask.start(func() -> void:
		migrate_legacy(legacy, disks)
		PcDisks._finish_migration.call_deferred(), false, "PC disk images to internal storage")


static func _finish_migration() -> void:
	_migrating = false


## Move a file, across filesystems if it has to. A rename is all a move needs where both folders are on one filesystem, and it is
## the only way a 2 GB image changes folders in no time. On a Quest they are NOT: the disks live in the data root (/sdcard/Android/data,
## where the Web File Manager reaches them) and the core's folder is internal storage, so the rename failed (EXDEV), the disk was never
## put where the core looks, and the core showed its own menu with no system on it (2026-12-11, Windows 98 on a Quest). Then the file is
## COPIED to its new name in blocks, the sizes are compared, and only then is the original removed: a move that never leaves the file
## in two places for good and never half-written under its final name (the copy is made as `<to>.part` and renamed).
## Returns OK or an Error; on a failure the original is untouched and no copy of it is left.
## A file somebody still has OPEN (Windows will not rename one: the core writing its last blocks) is ERR_BUSY and is never copied: the
## copy would miss what is still to be written. Godot gives both failures the same code, so the file is asked: one that will not take
## another name in its own folder is held, whatever filesystem it was going to.
## `copy_only` skips the rename (a suite cannot make two filesystems, so it goes straight to what a Quest does).
static func move_file(from: String, to: String, copy_only := false) -> Error:
	if FileAccess.file_exists(to):
		return ERR_ALREADY_EXISTS
	if held_moves:
		return ERR_BUSY
	var err := ERR_UNAVAILABLE if (copy_only or copy_only_moves) else DirAccess.rename_absolute(from, to)
	if err == OK:
		return OK
	if not FileAccess.file_exists(from):
		return ERR_FILE_NOT_FOUND
	var held := _is_held(from)
	if held != OK:
		print("[PcDisk] %s is still held open (or cannot be renamed): not moved to %s now" % [from.get_file(), to.get_base_dir()])
		return held
	print("[PcDisk] %s cannot be renamed into %s (error %d): copying it across, then removing the original" % [from.get_file(), to.get_base_dir(), err])
	var started := Time.get_ticks_msec()
	var part := to + ".part"
	var src := FileAccess.open(from, FileAccess.READ)
	if src == null:
		push_error("[PcDisk] cannot read %s (error %d)" % [from, FileAccess.get_open_error()])
		return FileAccess.get_open_error()
	DirAccess.make_dir_recursive_absolute(to.get_base_dir())
	var dst := FileAccess.open(part, FileAccess.WRITE)
	if dst == null:
		push_error("[PcDisk] cannot write %s (error %d)" % [part, FileAccess.get_open_error()])
		return FileAccess.get_open_error()
	var total := int(src.get_length())
	var done := 0
	while done < total:
		var block := src.get_buffer(mini(COPY_BLOCK, total - done))
		if block.is_empty():
			break
		dst.store_buffer(block)
		done += block.size()
	dst.flush()
	var written := int(dst.get_length())
	dst.close()
	src.close()
	if done != total or written != total:
		push_error("[PcDisk] copy of %s stopped at %d of %d bytes (wrote %d): the original stays, the partial copy is removed" % [from.get_file(), done, total, written])
		DirAccess.remove_absolute(part)
		return ERR_FILE_CANT_WRITE
	err = DirAccess.rename_absolute(part, to)
	if err != OK:
		push_error("[PcDisk] cannot name the copy %s (error %d)" % [to, err])
		DirAccess.remove_absolute(part)
		return err
	err = DirAccess.remove_absolute(from)
	if err != OK:
		push_error("[PcDisk] copied %s but cannot remove the original (error %d): the copy is removed, the original stays" % [from.get_file(), err])
		if DirAccess.remove_absolute(to) != OK:
			push_error("[PcDisk] and the copy %s cannot be removed either: both stay" % to)
		return err
	print("[PcDisk] %s moved across filesystems: %d bytes in %d ms" % [to.get_file(), total, Time.get_ticks_msec() - started])
	return OK


## OK when nothing holds `path` open, ERR_BUSY when it will not take another name in its own folder.
static func _is_held(path: String) -> Error:
	var other := path + ".moving"
	if DirAccess.rename_absolute(path, other) != OK:
		return ERR_BUSY
	if DirAccess.rename_absolute(other, path) != OK:
		push_error("[PcDisk] %s was renamed to see whether it is held and cannot be named back: it is %s now" % [path, other])
		return ERR_FILE_CANT_WRITE
	return OK


## A new disk's id: eight hex digits, never in `taken`.
static func new_id(taken: Array = []) -> String:
	var crypto := Crypto.new()
	for _try in 16:
		var id := crypto.generate_random_bytes(ID_LENGTH / 2).hex_encode()
		if not taken.has(id):
			return id
	return crypto.generate_random_bytes(ID_LENGTH / 2).hex_encode()


static func is_valid_id(id: String) -> bool:
	if id.length() != ID_LENGTH:
		return false
	for c in id:
		if not "0123456789abcdef".contains(c):
			return false
	return true


## The text on a hard disk's sticker when nobody wrote one.
const DEFAULT_LABEL := "NEW DISK"
const LABEL_MAX := 14


## A label as the sticker takes it: control characters out, upper case, one line, at most LABEL_MAX (14) characters. "" stays "" (the
## default is shown, not stored).
static func clean_label(text: String) -> String:
	var out := ""
	for c in text.strip_edges().to_upper():
		if c.unicode_at(0) >= 32 and c.unicode_at(0) != 127:
			out += c
	return out.left(LABEL_MAX).strip_edges()


## The capacity a VHD file declares (its footer's "current size", big-endian, offset 48 of the 512-byte footer that ends the file),
## or 0 for a file that is missing, too short or no VHD. The file is read, never changed.
static func virtual_size(path: String) -> int:
	if not FileAccess.file_exists(path):
		return 0
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return 0
	var length := f.get_length()
	if length < 512:
		return 0
	f.seek(length - 512)
	var footer := f.get_buffer(512)
	if footer.size() < 56 or footer.slice(0, 8).get_string_from_ascii() != "conectix":
		return 0
	var size := 0
	for i in 8:
		size = (size << 8) | footer[48 + i]
	return size


## "524 MB", "1.5 GB"; "NEW" for 0 (no image yet: the install makes it).
static func size_text(bytes: int) -> String:
	if bytes <= 0:
		return "NEW"
	var mb := float(bytes) / 1048576.0
	if mb >= 1024.0:
		var gb := mb / 1024.0
		return ("%d GB" % int(gb)) if absf(gb - roundf(gb)) < 0.05 else ("%.1f GB" % gb)
	return "%d MB" % int(roundf(mb))


static func disk_path(disks_dir: String, id: String) -> String:
	return disks_dir.path_join("%s.vhd" % id)


static func stage_name(id: String) -> String:
	return "%s%s.vhd" % [STAGE_PREFIX, id]


## The id a staged name carries, or "".
static func id_of_stage_name(file_name: String) -> String:
	if not file_name.begins_with(STAGE_PREFIX) or not file_name.to_lower().ends_with(".vhd"):
		return ""
	var id := file_name.trim_prefix(STAGE_PREFIX).trim_suffix(file_name.substr(file_name.length() - 4))
	return id if is_valid_id(id) else ""


## Every disk image in a folder (names, sorted), whatever the case of its extension.
static func images_in(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f: String in DirAccess.get_files_at(dir):
		if IMAGE_EXTENSIONS.has(f.get_extension().to_lower()):
			out.append(f)
	out.sort()
	return out


## The disk images in `dir` that no disk object holds: file names, sorted. An image named like ours (`<id>.vhd`, an id of eight hex
## digits) is listed unless its id is in `claimed`; any OTHER `.vhd` (copied in from a core's own folder, or from somewhere else) is always
## listed, since no disk can hold it before it is given an id (adopt_file). Images are never deleted by taking a disk out of a room, so
## the files a taken-out disk leaves are here, and so are the ones copied from another installation.
static func unclaimed(dir: String, claimed: Array) -> PackedStringArray:
	var out := PackedStringArray()
	for f: String in DirAccess.get_files_at(dir):
		if f.get_extension().to_lower() != "vhd" or f.begins_with("."):
			continue
		var id := f.get_basename()
		if is_valid_id(id) and f == "%s.vhd" % id and claimed.has(id):
			continue
		out.append(f)
	out.sort()
	return out


## The id of the image `file` of `dir` once a disk can hold it. An image already named `<id>.vhd` keeps its name; any other is RENAMED
## (moved inside its folder, never copied) to a fresh id, which is why a disk's menu does this only when the player picks the image.
## "" (logged) when the file is not there, is no `.vhd`, or the new name would overwrite something.
static func adopt_file(dir: String, file: String, taken: Array = []) -> String:
	if file != file.get_file() or file.get_extension().to_lower() != "vhd" or file.begins_with("."):
		push_warning("[PcDisk] '%s' is not a disk image of %s" % [file, dir])
		return ""
	var path := dir.path_join(file)
	if not FileAccess.file_exists(path):
		push_warning("[PcDisk] image %s is not in %s" % [file, dir])
		return ""
	var own := file.get_basename()
	if is_valid_id(own) and file == "%s.vhd" % own:
		return own
	var used: Array = taken.duplicate()
	for f: String in DirAccess.get_files_at(dir):
		used.append(f.get_basename())
	var id := new_id(used)
	var target := disk_path(dir, id)
	if FileAccess.file_exists(target):
		push_warning("[PcDisk] %s already exists: %s is not renamed" % [target, file])
		return ""
	var err := DirAccess.rename_absolute(path, target)
	print("[PcDisk] image %s renamed to %s.vhd (%s)" % [file, id, "ok" if err == OK else "error %d" % err])
	return id if err == OK else ""


## Every `.vhd` in `dir` for the disk-images page: [{file, id, bytes, volume, holders}], sorted by file name. `id` is "" for a file not named
## like one of ours (it cannot be given to a disk, only looked at and removed); `holders` are the names `holders[id]` gives (a disk object
## of the room holding that image), empty for an image nothing holds.
static func inventory(dir: String, holders: Dictionary) -> Array:
	var out: Array = []
	for f: String in DirAccess.get_files_at(dir):
		if f.get_extension().to_lower() != "vhd":
			continue
		var id := f.get_basename()
		if not (is_valid_id(id) and f == "%s.vhd" % id):
			id = ""
		var path := dir.path_join(f)
		out.append({"file": f, "id": id, "bytes": virtual_size(path), "volume": PcVolumeLabel.read(path),
			"holders": (holders.get(id, []) as Array).duplicate() if not id.is_empty() else []})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return str(x["file"]) < str(y["file"]))
	return out


## Remove one image of the disks folder, for good (the page asks twice first). Only a `.vhd` file directly in `dir`: nothing outside
## it, no path. True when it is gone.
static func remove_image(dir: String, file: String) -> bool:
	if file != file.get_file() or file.get_extension().to_lower() != "vhd" or file.begins_with("."):
		push_warning("[PcDisk] refusing to remove '%s': not a disk image of %s" % [file, dir])
		return false
	var path := dir.path_join(file)
	if not FileAccess.file_exists(path):
		push_warning("[PcDisk] %s is not there to remove" % path)
		return false
	var err := DirAccess.remove_absolute(path)
	print("[PcDisk] removed image %s (%s)" % [path, "ok" if err == OK else "error %d" % err])
	return err == OK


# ── a run ─────────────────────────────────────────────────────────────────────────────────

## Before a run: put each of `ids`' files into `system_dir` (the ones that exist), and say what the folder held before.
## Returns the manifest, which is also written there, so a crash can be put right: {staged: [{id, name}], before: [name]}.
static func stage(system_dir: String, disks_dir: String, ids: Array) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(system_dir)
	DirAccess.make_dir_recursive_absolute(disks_dir)
	# `blank`: the disks with no file yet (an install will make theirs); `made`: which image the core made for which of them, written the
	# moment it appears (note_made), so a crash after that still knows whose it is.
	var manifest := {"staged": [], "before": [], "blank": [], "made": []}
	for id: Variant in ids:
		var from := disk_path(disks_dir, str(id))
		if not FileAccess.file_exists(from):
			print("[PcDisk] disk %s has no file yet: the core's install will make it" % id)
			(manifest["blank"] as Array).append(str(id))
			continue
		var name := stage_name(str(id))
		var to := system_dir.path_join(name)
		if FileAccess.file_exists(to):
			# Should not be there: a run that did not finish and left no manifest. Set it aside, never overwrite it.
			var aside := _free_name(system_dir, name.get_basename() + " (found)", "vhd")
			print("[PcDisk] %s was already in the core's folder: kept as %s" % [name, aside])
			if DirAccess.rename_absolute(to, system_dir.path_join(aside)) != OK:
				push_error("[PcDisk] cannot move %s aside: disk %s is not mounted this run" % [to, id])
				continue
		var err := move_file(from, to)
		if err != OK:
			push_error("[PcDisk] cannot move %s into %s (error %d): disk %s is not mounted this run" % [from, system_dir, err, id])
			continue
		(manifest["staged"] as Array).append({"id": str(id), "name": name})
		print("[PcDisk] disk %s mounted: %s -> %s" % [id, from, to])
	for f: String in images_in(system_dir):
		(manifest["before"] as Array).append(f)
	_write_manifest(system_dir, manifest)
	return manifest


## A staged disk that is not in the core's system folder but at `path` (a companion: see stage_companion). Written to the manifest so a
## crash finds it where it was left.
static func staged_path(system_dir: String, entry: Dictionary) -> String:
	var path := str(entry.get("path", ""))
	return path if not path.is_empty() else system_dir.path_join(str(entry.get("name", "")))


## A SECOND hard disk, made the machine's D: (docs/dev/pc.md, "The second disk"): dosbox_pure mounts a file named `<content path>.img`
## as the third IDE drive of an OS it boots (dosbox_pure_run.h BootOS), where it otherwise puts the writable virtual disk of the
## content. So the disk's file goes to `target` for the run, like a staged one goes into the system folder, and comes home with the
## others (restore reads the entry's path). A file already at `target` is set aside by name, never overwritten. Returns true when the
## disk is in place; the manifest (already staged by stage()) gains the entry and is written again.
static func stage_companion(system_dir: String, disks_dir: String, id: String, target: String, manifest: Dictionary) -> bool:
	var from := disk_path(disks_dir, id)
	if not FileAccess.file_exists(from):
		push_error("[PcDisk] disk %s has no file to mount as the second disk (%s)" % [id, from])
		return false
	if FileAccess.file_exists(target):
		var aside := _free_name(target.get_base_dir(), target.get_file().get_basename() + " (found)", target.get_extension())
		print("[PcDisk] %s was already there: kept as %s" % [target.get_file(), aside])
		if DirAccess.rename_absolute(target, target.get_base_dir().path_join(aside)) != OK:
			push_error("[PcDisk] cannot move %s aside: disk %s is not mounted this run" % [target, id])
			return false
	DirAccess.make_dir_recursive_absolute(target.get_base_dir())
	var err := move_file(from, target)
	if err != OK:
		push_error("[PcDisk] cannot move %s to %s (error %d): disk %s is not mounted this run" % [from, target, err, id])
		return false
	(manifest["staged"] as Array).append({"id": id, "name": target.get_file(), "path": target})
	_write_manifest(system_dir, manifest)
	print("[PcDisk] disk %s is the second disk (D:): %s -> %s" % [id, from, target])
	return true


## After a run: every staged disk goes home. A disk the core still holds open (Windows will not move an open file) is
## reported in `left`, and tried again by the caller. Returns {back: [id], left: [id]}.
static func restore(system_dir: String, disks_dir: String, manifest: Dictionary) -> Dictionary:
	var back: Array = []
	var left: Array = []
	for entry: Variant in manifest.get("staged", []):
		var e := entry as Dictionary
		var id := str(e.get("id", ""))
		var from := staged_path(system_dir, e)
		var to := disk_path(disks_dir, id)
		if not FileAccess.file_exists(from):
			print("[PcDisk] disk %s is not in the core's folder any more: nothing to bring back" % id)
			continue
		if FileAccess.file_exists(to):
			push_error("[PcDisk] %s already exists: disk %s stays where it is as %s" % [to, id, from])
			continue
		if move_file(from, to) == OK:
			back.append(id)
			print("[PcDisk] disk %s home: %s" % [id, to])
		else:
			left.append(id)
	return {"back": back, "left": left}


## The disks the core MADE during the run: images in `system_dir` that were not there before and are not staged ones.
static func made_during(system_dir: String, manifest: Dictionary) -> PackedStringArray:
	var known := {}
	for f: Variant in manifest.get("before", []):
		known[str(f)] = true
	for entry: Variant in manifest.get("staged", []):
		known[str((entry as Dictionary).get("name", ""))] = true
	var out := PackedStringArray()
	for f: String in images_in(system_dir):
		if not known.has(f):
			out.append(f)
	return out


## WHILE the core runs: link each image it has made to a blank disk, the moment the file exists (not when the run ends: a crash, a
## kill or a power cut between the two would lose whose disk it is). Written into the manifest in the core's folder. The image is NOT
## moved (the core holds it open); adopt_run moves it when the core lets go. Returns the links made now: [{id, name}].
static func note_made(system_dir: String, manifest: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var made_links: Array = manifest.get("made", [])
	var taken_names := {}
	var linked_ids := {}
	for e: Variant in made_links:
		taken_names[str((e as Dictionary).get("name", ""))] = true
		linked_ids[str((e as Dictionary).get("id", ""))] = true
	var free_blank: Array = []
	for id: Variant in manifest.get("blank", []):
		if not linked_ids.has(str(id)):
			free_blank.append(str(id))
	if free_blank.is_empty():
		return out
	for name: String in made_during(system_dir, manifest):
		if taken_names.has(name) or free_blank.is_empty():
			continue
		var id: String = free_blank.pop_front()
		var link := {"id": id, "name": name}
		made_links.append(link)
		out.append(link)
		print("[PcDisk] the core made %s: it is disk %s's (linked now, moved home when the core lets go)" % [name, id])
	if not out.is_empty():
		manifest["made"] = made_links
		_write_manifest(system_dir, manifest)
	return out


## The images the core made go to the disks they were linked to (note_made), and a blank disk with no link takes what is left
## in the old way, by order. Returns {moved: [{id, from, to}], left: [name]}: an image the core still holds open (Windows will not
## move one) is in `left` and tried again by the caller.
static func adopt_run(system_dir: String, disks_dir: String, manifest: Dictionary) -> Dictionary:
	var moved: Array[Dictionary] = []
	var left: Array = []
	DirAccess.make_dir_recursive_absolute(disks_dir)
	# What appeared and was never linked (the run was never watched): link it now.
	note_made(system_dir, manifest)
	var kept: Array = []
	for entry: Variant in manifest.get("made", []):
		var e := entry as Dictionary
		var id := str(e.get("id", ""))
		var from := system_dir.path_join(str(e.get("name", "")))
		var to := disk_path(disks_dir, id)
		if not FileAccess.file_exists(from):
			print("[PcDisk] %s (disk %s's) is not in the core's folder any more" % [from.get_file(), id])
			continue
		if FileAccess.file_exists(to):
			push_error("[PcDisk] %s already exists: the image %s the core made for disk %s stays in %s" % [to, from.get_file(), id, system_dir])
			continue
		if move_file(from, to) != OK:
			left.append(from.get_file())
			kept.append(e)
			continue
		moved.append({"id": id, "from": from, "to": to})
		print("[PcDisk] disk %s is the system the core installed: %s -> %s" % [id, from.get_file(), to])
	manifest["made"] = kept
	return {"moved": moved, "left": left}


## A blank disk (one with no file) takes the images the core made, one each, in order. The rest stay where they are.
## Returns [{id, from, to}] of what moved.
static func adopt(system_dir: String, disks_dir: String, blank_ids: Array, made: PackedStringArray) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	DirAccess.make_dir_recursive_absolute(disks_dir)
	var i := 0
	for id: Variant in blank_ids:
		if i >= made.size():
			break
		var to := disk_path(disks_dir, str(id))
		if FileAccess.file_exists(to):
			continue
		var from := system_dir.path_join(made[i])
		if move_file(from, to) != OK:
			push_error("[PcDisk] cannot adopt %s as disk %s (a file the core holds open?): left where it is" % [from, id])
			continue
		i += 1
		out.append({"id": str(id), "from": from, "to": to})
		print("[PcDisk] disk %s is the system the core installed: %s -> %s" % [id, from.get_file(), to])
	if made.size() > i:
		print("[PcDisk] %d more image(s) the core made stay in %s: %s" % [made.size() - i, system_dir, ", ".join(made.slice(i))])
	return out


## What a crash left: a manifest whose staged disks are still in the core's folder. Put them home, then forget the manifest.
static func recover(system_dir: String, disks_dir: String) -> Dictionary:
	var manifest := read_manifest(system_dir)
	if manifest.is_empty():
		return {}
	var result := restore(system_dir, disks_dir, manifest)
	# An install the crash cut short: its image is adopted by the disk it was linked to when it appeared.
	var adopted := adopt_run(system_dir, disks_dir, manifest)
	result["adopted"] = (adopted["moved"] as Array).size()
	if (result["left"] as Array).is_empty() and (adopted["left"] as Array).is_empty():
		clear_manifest(system_dir)
	print("[PcDisk] a run left disks in the core's folder: %s" % JSON.stringify(result))
	return result


static func read_manifest(system_dir: String) -> Dictionary:
	var path := system_dir.path_join(MANIFEST)
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed as Dictionary if parsed is Dictionary else {}


static func clear_manifest(system_dir: String) -> void:
	var path := system_dir.path_join(MANIFEST)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


static func write_manifest(system_dir: String, manifest: Dictionary) -> void:
	_write_manifest(system_dir, manifest)


static func _write_manifest(system_dir: String, manifest: Dictionary) -> void:
	var f := FileAccess.open(system_dir.path_join(MANIFEST), FileAccess.WRITE)
	if f == null:
		push_error("[PcDisk] no crash-recovery manifest in %s (error %d): a crash this run would leave the disks there" % [system_dir, FileAccess.get_open_error()])
		return
	f.store_string(JSON.stringify(manifest))


static func _free_name(dir: String, base: String, ext: String) -> String:
	var n := 1
	var candidate := "%s.%s" % [base, ext]
	while FileAccess.file_exists(dir.path_join(candidate)):
		n += 1
		candidate = "%s %d.%s" % [base, n, ext]
	return candidate
