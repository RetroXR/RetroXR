## Engine self-tests -- what the engine compiles while a thing loads is what the views that draw it ask for, and no more.
##
##     "$godot" --headless --path RetroXR res://Tests/engine_pipeline_tests.tscn [-- --leg-seconds=N]
##
## Exits 0 when everything passes, 1 otherwise.
##
## A mesh's pipelines are made as it loads, for the buffers its pass is expected to draw into; a description that is off
## by one usage flag makes every one of them useless, and each is compiled again as the thing first comes into view, with
## the frame waiting (docs/dev/engine-patches.md, "Pipelines made ahead of time"). It happened twice, and nothing looks
## wrong when it does: only the count tells. Nor does anything look wrong when it makes ten for every one that is used,
## for views that never draw, as it did until 2026-12-29: a Quest paid 240-375 MB for that. So each leg makes four things,
## and exactly four pipelines may be made for them. It is a small project of its own (Tests/fixtures/engine_pipelines),
## run by this same engine in a window of its own, since a headless one draws nothing. No graphics card, no answer: the
## leg then says NOT CHECKED, and passes.
extends "res://Tests/test_suite.gd"

const FIXTURE := "res://Tests/fixtures/engine_pipelines"
const AT_ONCE := 2
const TIMEOUT_S := 120 # A leg takes about 6 s on an idle PC. `-- --leg-seconds=N` for less.

const NAME := "RetroXR engine_pipeline_tests" # The small project's, and so its folder beside the game's own data.

# what the leg is given, the MSAA the project setting names, drawn straight into the target, whether anything may be
# made at draw time, what it proves
const LEGS: Array[Array] = [
	[["window", "0"], 0, true, false, "a window, straight into it"],
	[["window", "1"], 1, true, false, "a window, straight into it, MSAA 2x"],
	[["window", "1"], 1, false, false, "a window, through a copy, MSAA 2x"],
	[["headset", "0"], 0, true, false, "a headset, straight into its picture"],
	[["headset", "1"], 1, true, false, "a headset, straight into its picture, MSAA 2x (what the Quest does)"],
	[["headset", "1", "foveated"], 1, true, false, "a headset, straight into its picture, MSAA 2x, foveated"],
	[["headset", "1"], 1, false, false, "a headset, through a copy, MSAA 2x"],
	[["headset", "2"], 1, true, false, "a headset, MSAA 4x where the project setting says 2x"],
	[["headset", "1", "other_view"], 1, true, false, "a headset, beside a view that sees none of the things"],
	[["headset", "1", "forgotten"], 1, true, true, "CONTROL: what was made is thrown away before it is drawn"],
]

var _root := ProjectSettings.globalize_path("user://engine_pipelines_%d" % OS.get_process_id())


func _ready() -> void:
	suite_tag = "engine_pipelines"
	var allowed_ms := TIMEOUT_S * 1000
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--leg-seconds="):
			allowed_ms = int(arg.get_slice("=", 1)) * 1000
	var waiting := range(LEGS.size())
	var running: Array[Dictionary] = []
	while not (waiting.is_empty() and running.is_empty()):
		while running.size() < AT_ONCE and not waiting.is_empty():
			var started := _start(int(waiting.pop_front()))
			if not started.is_empty():
				running.append(started)
		for run: Dictionary in running.duplicate():
			var timed_out: bool = Time.get_ticks_msec() - int(run["began"]) > allowed_ms
			if OS.is_process_running(run["pid"]):
				if not timed_out:
					continue
				OS.kill(run["pid"])
			running.erase(run)
			_judge(run, timed_out)
		await get_tree().create_timer(0.05).timeout
	_remove(_root)
	_remove(OS.get_user_data_dir().get_base_dir().path_join(NAME))
	_finish()


func _start(index: int) -> Dictionary:
	var leg: Array = LEGS[index]
	var dir := _root.path_join(str(index))
	DirAccess.make_dir_recursive_absolute(dir)
	for file in DirAccess.get_files_at(FIXTURE):
		var out := FileAccess.open(dir.path_join(file), FileAccess.WRITE)
		out.store_buffer(FileAccess.get_file_as_bytes(FIXTURE.path_join(file)))
		out.close()
	var project := FileAccess.open(dir.path_join("project.godot"), FileAccess.WRITE)
	project.store_string("\n".join([
		"config_version=5", "[application]", 'config/name="%s"' % NAME,
		"[debug]", "file_logging/enable_file_logging.pc=false",
		"[display]", "window/size/no_focus=true", "window/size/borderless=true",
		"window/size/viewport_width=128", "window/size/viewport_height=128",
		"[rendering]", 'renderer/rendering_method="mobile"', "driver/threads/thread_model=2",
		"anti_aliasing/quality/msaa_3d=%d" % leg[1],
		"renderer/mobile/render_directly_to_target=%s" % leg[2],
		"[xr]", "shaders/enabled=true", ""])) # Two eyes at once; `--xr-mode off` would undo it.
	project.close()
	var log_path := dir.path_join("run.log")
	var args := PackedStringArray(["--path", dir, "--position", "8,8", "--log-file", log_path,
		"--script", "res://main.gd", "--"])
	args.append_array(PackedStringArray(leg[0]))
	var pid := OS.create_process(OS.get_executable_path(), args)
	if pid <= 0:
		_ok(false, _name_of(leg), "the engine did not start")
		return {}
	return {"leg": leg, "pid": pid, "log": log_path, "began": Time.get_ticks_msec()}


func _name_of(leg: Array) -> String:
	return "%s: %s" % ["/".join(leg[0]), leg[4]]


func _judge(run: Dictionary, timed_out: bool) -> void:
	var leg: Array = run["leg"]
	var said := FileAccess.get_file_as_string(run["log"])
	var renderer := _line_of(said, "RENDERER ")
	if not timed_out and not renderer.begins_with("mobile"):
		_ok(true, "%s -- NOT CHECKED, no graphics device for it here (%s)" % [_name_of(leg),
			renderer if not renderer.is_empty() else "the engine opened no window"])
		return
	var counts := {}
	for part in _line_of(said, "COUNTED ").split(" ", false):
		counts[part.get_slice("=", 0)] = int(part.get_slice("=", 1))
	var things := int(counts.get("things", 0))
	var at_draw := int(counts.get("at_draw", -1))
	var whole: bool = said.contains("FINISHED") and not said.contains("SCRIPT ERROR") and things > 0 \
		and int(counts.get("ahead", 0)) == things and int(counts.get("drawn", 0)) >= things
	_ok(whole and (at_draw >= things if leg[3] else at_draw == 0), _name_of(leg),
		"%s after %d s, %s on engine %s, ENGINE_COMMIT is %s, %s\n    %s" % [
			"stopped" if timed_out else "ended", (Time.get_ticks_msec() - int(run["began"])) / 1000, counts,
			str(Engine.get_version_info()["hash"]).left(10),
			FileAccess.get_file_as_string("res://../Tools/engine/ENGINE_COMMIT").strip_edges().left(10), renderer,
			"\n    ".join(said.strip_edges().split("\n").slice(-12))])


func _line_of(text: String, head: String) -> String:
	for line in text.split("\n"):
		if line.begins_with(head):
			return line.trim_prefix(head).strip_edges()
	return ""


func _remove(dir: String) -> void:
	for sub in DirAccess.get_directories_at(dir):
		_remove(dir.path_join(sub))
	for file in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)
