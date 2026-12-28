## Engine self-tests -- threads that load files and wait for each other never hang the game for good.
##
##     "$godot" --headless --path RetroXR res://Tests/engine_load_tests.tscn [-- --leg-seconds=N]
##
## Exits 0 when everything passes, 1 otherwise.
##
## These cover OUR engine's patches (docs/dev/engine-patches.md "Two ways a load hung the game for good"), so they are
## red on a stock Godot. A hang cannot be tested in the process it hangs: each leg is a small project of its own
## (Tests/fixtures/engine_load), copied out with the number of workers it needs, run by this same engine, and stopped
## when it is not done in time. What each leg does is said in that project's main.gd.
extends "res://Tests/test_suite.gd"

const FIXTURE := "res://Tests/fixtures/engine_load"
const AT_ONCE := 4 # Legs running at a time: a CI runner has four cores.
const TIMEOUT_S := 60 # A leg takes 1 to 5 s on an idle PC. `-- --leg-seconds=N` for a run meant to be red.

const NAME := "RetroXR engine_load_tests" # The small project's, and so its folder beside the game's own data.

# leg, workers, how many GOOD lines it says, what it proves; drawn on a thread of its own, or on the main one as on Linux
# and macOS where a fifth value says so
const LEGS: Array[Array] = [
	["ask_look_take", 4, 1, "a load taken the moment it is done"],
	["script_needs_scene", 4, 2, "a script and a scene that need each other's locks"],
	["script_and_scene_in_a_ring", 4, 2, "a script whose own scene wears it"],
	["render_thread_waits_2_loads", 6, 1, "CONTROL: the render thread waits for jobs, workers to spare"],
	["render_thread_waits_2_loads", 4, 1, "the render thread waits for jobs, two loads and four workers"],
	["render_thread_waits_3_loads", 5, 1, "the render thread waits for jobs, three loads and five workers"],
	["render_thread_waits_3_loads", 3, 1, "the main thread draws and waits for jobs, three loads and three workers", 1],
	["ring_closed_late", 6, 0, "a ring that closes after one of its threads began to wait"],
	["lock_on_its_way_back", 6, 0, "a script lock wanted back while its borrower waits for its owner"],
	["lock_on_its_way_back_past_a_third", 6, 0, "the same, the borrower not loading what the owner waited for"],
]

var _root := ProjectSettings.globalize_path("user://engine_load_%d" % OS.get_process_id())


func _ready() -> void:
	suite_tag = "engine_load"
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
		"[threading]", "worker_pool/max_threads=%d" % leg[1],
		"[rendering]", "driver/threads/thread_model=%d" % (leg[4] if leg.size() > 4 else 2), ""]))
	project.close()
	var log_path := dir.path_join("run.log")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", dir, "--log-file", log_path,
		"--script", "res://main.gd", "--", str(leg[0])])
	if pid <= 0:
		_ok(false, _name_of(leg), "the engine did not start")
		return {}
	return {"leg": leg, "pid": pid, "log": log_path, "began": Time.get_ticks_msec()}


func _name_of(leg: Array) -> String:
	return "%s/%d workers: %s" % [leg[0], leg[1], leg[3]]


func _judge(run: Dictionary, timed_out: bool) -> void:
	var leg: Array = run["leg"]
	var said := FileAccess.get_file_as_string(run["log"])
	var tail := "\n    " + "\n    ".join(said.strip_edges().split("\n").slice(-12))
	_ok(said.contains("FINISHED"), _name_of(leg),
		"%s after %d s on engine %s, ENGINE_COMMIT is %s (an older one hangs here)%s" % [
			"stopped" if timed_out else "ended early", (Time.get_ticks_msec() - int(run["began"])) / 1000,
			str(Engine.get_version_info()["hash"]).left(10),
			FileAccess.get_file_as_string("res://../Tools/engine/ENGINE_COMMIT").strip_edges().left(10), tail])
	var good := said.count("  GOOD ")
	_ok(good == int(leg[2]) and not said.contains("  BAD ") and not said.contains("SCRIPT ERROR"),
		"%s/%d workers: what it loaded is whole" % [leg[0], leg[1]], "%d of %d%s" % [good, leg[2], tail])


func _remove(dir: String) -> void:
	for sub in DirAccess.get_directories_at(dir):
		_remove(dir.path_join(sub))
	for file in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)
