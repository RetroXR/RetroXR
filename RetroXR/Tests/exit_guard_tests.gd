## exit_guard_tests -- ExitGuard's decision and its place in the boot order.
##
##   "$godot" --headless --path RetroXR res://Tests/exit_guard_tests.tscn
extends "res://Tests/test_suite.gd"

const ExitGuard := preload("res://Scripts/Data/exit_guard.gd")


func _ready() -> void:
	suite_tag = "exit_guard"
	get_tree().create_timer(30.0).timeout.connect(func() -> void:
		push_error("[exit_guard] TIMEOUT")
		get_tree().quit(1))

	_ok(ExitGuard.skips_engine_teardown("Linux", true, ""),
		"decision/a Linux release build ends its own process")
	_ok(not ExitGuard.skips_engine_teardown("Linux", false, ""),
		"decision/an editor or test run keeps Godot's teardown and its exit code")
	_ok(not ExitGuard.skips_engine_teardown("Linux", true, "1"),
		"decision/RETROXR_CLEAN_EXIT keeps the stock teardown on a release build")
	for os_name: String in ["Windows", "macOS", "Android", "Web"]:
		_ok(not ExitGuard.skips_engine_teardown(os_name, true, ""),
			"decision/%s is left alone" % os_name)

	# Last out of the tree is the first in: every autoload that saves on its way out has
	# done it by the time this one acts.
	var f := FileAccess.open("res://project.godot", FileAccess.READ)
	var first := ""
	var in_section := false
	while f != null and not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line.begins_with("["):
			in_section = line == "[autoload]"
			continue
		if in_section and "=" in line:
			first = line.get_slice("=", 0)
			break
	_eq(first, "ExitGuard", "order/ExitGuard is the first autoload")
	_finish()
