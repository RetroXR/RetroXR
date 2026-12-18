extends TestSuite
## menu_copy_fresh_tests — the menu's shipped copies are of the things as they are.
##
## A copy is frozen when it is shipped (docs/dev/tools.md, "The spawn menu's
## shipped pictures and copies"): change a model, a mesh or a scene one is built
## from and the tile goes on showing the old thing, with nothing to say so. The
## manifest keeps a digest of each thing's files; this reads them again. And every
## part a copy draws with is there.
##
##   godot --headless --path RetroXR res://Tests/menu_copy_fresh_tests.tscn

const EXPECTED_CASES := 6
## The ship step for what this names.
const SHIP := "menu_look_probe.tscn -- --pictures --ship --copies --stale --no-mods (windowed; then --editor --quit, and commit Textures/menu_copies and menu_thumbs)"


func _ready() -> void:
	suite_tag = "copyfresh"
	_digest()
	_shipped()
	_parts()
	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


## The digest itself: the same for the same bytes, another for other bytes,
## blind to line ends, and it says a file is gone.
func _digest() -> void:
	var dir := "user://copyfresh_scratch"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var write := func(name: String, text: String) -> String:
		var f := FileAccess.open(dir.path_join(name), FileAccess.WRITE)
		f.store_string(text)
		f.close()
		return dir.path_join(name)
	var a: String = write.call("a.tscn", "[node]\nx = 1\n")
	var b: String = write.call("b.res", "bytes")
	var first := MenuCopySources.digest(PackedStringArray([a, b]))
	_eq(MenuCopySources.digest(PackedStringArray([a, b])), first, "digest/the same files give the same word")
	write.call("a.tscn", "[node]\r\nx = 1\r\n")
	_eq(MenuCopySources.digest(PackedStringArray([a, b])), first, "digest/a scene checked out with other line ends is the same scene")
	write.call("b.res", "bytez")
	_ok(MenuCopySources.digest(PackedStringArray([a, b])) != first, "digest/one changed byte in one file is another word")
	write.call("b.res", "bytes")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(a))
	_ok(MenuCopySources.digest(PackedStringArray([a, b])) != first and MenuCopySources.file_digest(a).is_empty(),
		"digest/and so is a file that has gone")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(b))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dir))


## Every shipped thing whose files have changed since its copy was made.
func _shipped() -> void:
	var stale: Dictionary = MenuThumbBaker.stale_copies()
	var undated := int(str(stale.get("", "0")))
	stale.erase("")
	if undated > 0:
		print("[copyfresh] %d shipped things have no digest (shipped before the manifest kept one): not checked" % undated)
	var said := PackedStringArray()
	for token: String in stale:
		said.append("%s (%s)" % [token, stale[token]])
		print("[copyfresh] STALE %s: %s" % [token, stale[token]])
	said.sort()
	_ok(stale.is_empty(), "shipped/every shipped copy is of its thing as it is now",
		"%d stale, ship them again with %s: %s" % [stale.size(), SHIP, ", ".join(said.slice(0, 12))])


## Every file a shipped copy (or a part of one) refers to is there. A copy
## committed without its new parts loads with no meshes, and its digest, which
## is of the thing's own files, says nothing (the robot gamer, 2026-12-18).
func _parts() -> void:
	var asked := 0
	var gone := PackedStringArray()
	for dir: String in [MenuThumbBaker.SHIPPED_COPIES, MenuCopyShipper.PARTS]:
		for file: String in DirAccess.get_files_at(dir):
			if not file.get_extension() in ["scn", "res"]:
				continue
			for dep: String in ResourceLoader.get_dependencies(dir.path_join(file)):
				var path := dep.get_slice("::", dep.get_slice_count("::") - 1)
				asked += 1
				if not ResourceLoader.exists(path):
					gone.append("%s wants %s" % [file, path])
					print("[copyfresh] MISSING %s wants %s" % [file, path])
	print("[copyfresh] %d references of the shipped copies looked up, %d gone" % [asked, gone.size()])
	_ok(asked > 0 and gone.is_empty(), "parts/every file a shipped copy draws with is there",
		"%d of %d gone; commit them, or delete the copies that want them and ship those again with %s: %s" % [
		gone.size(), asked, SHIP, ", ".join(gone.slice(0, 12))])
