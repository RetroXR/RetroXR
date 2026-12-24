## BackgroundTask self-tests -- a fire-and-forget WorkerThreadPool task is claimed once it has run.
##
##     "$godot" --headless --path RetroXR res://Tests/background_task_tests.tscn
##
## Exits 0 when everything passes, 1 otherwise.
##
## An unclaimed task keeps its lambda and captures in the pool until engine teardown, after GDScript has finished,
## where freeing it crashed the Quest on quit (tombstone 2026-11-09). The engine patch covers teardown; this covers
## the session: nothing started through BackgroundTask is left behind once its job has returned.
##
## slow/: a job that waited or ran for over half a second is said by name, with what was ahead of it. One took 7.9 s
## on a Quest and nothing in the log said why.
##
## load/ is the ENGINE's (docs/patches/godot-4.8 resource-loader-leftover-run): it is red on a stock Godot.
extends "res://Tests/test_suite.gd"


class Heard extends Logger:
	var lock := Mutex.new()
	var lines := PackedStringArray()

	func _log_message(message: String, _error: bool) -> void:
		lock.lock()
		lines.append(message.strip_edges())
		lock.unlock()

	func with(text: String) -> PackedStringArray:
		lock.lock()
		var out := PackedStringArray()
		for l in lines:
			if l.contains(text):
				out.append(l)
		lock.unlock()
		return out


func _ready() -> void:
	suite_tag = "background_task"
	var before := BackgroundTask.pending()
	var ran: Array[int] = []
	var lock := Mutex.new()
	var big := PackedByteArray()
	big.resize(1 << 20)
	var ids: Array[int] = []
	for i in 8:
		ids.append(BackgroundTask.start(func() -> void:
			lock.lock()
			ran.append(big.size())
			lock.unlock(), false, "background_task_tests %d" % i))
	_ok(BackgroundTask.pending() == before + 8, "claim/eight jobs started are eight tasks open", str(BackgroundTask.pending()))
	var deadline := Time.get_ticks_msec() + 5000
	while BackgroundTask.pending() > before and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	_ok(ran.size() == 8, "claim/every job ran on the pool", str(ran.size()))
	_ok(BackgroundTask.pending() == before, "claim/every task is claimed once its job has returned (none left in the pool)", str(BackgroundTask.pending()))
	# A claimed id is gone from the pool: Godot answers an unknown id with an error and `true`; is_task_completed on a
	# claimed one would only be meaningful before the claim, so the check is the counter above. The ids were distinct.
	var distinct := {}
	for id in ids:
		distinct[id] = true
	_ok(distinct.size() == 8, "claim/each job is its own task", str(distinct.size()))
	_test_slow_line()
	await _test_slow_jobs_are_said()
	await _test_loads_let_go()
	_finish()


func _test_slow_line() -> void:
	var behind := PackedStringArray(["scene autosave", "unnamed", "Local ROM counts"])
	_eq(BackgroundTask.slow_line("a", false, 499, 499, 4, behind), "", "slow/a quick job is not worth a line")
	var ran := BackgroundTask.slow_line("a", true, 0, 500, 0, [])
	_ok(ran.contains("'a'") and ran.contains("high priority") and ran.contains("ran 500 ms"), "slow/a long run is", ran)
	_ok(not ran.contains("ahead"), "slow/and its line blames nobody", ran)
	var waited := BackgroundTask.slow_line("a", false, 7903, 40, 4, behind)
	_ok(waited.contains("waited 7903 ms") and waited.contains("4 job(s) were ahead of it: scene autosave, unnamed, Local ROM counts, ..."),
		"slow/a long wait names what was ahead, the first of it first", waited)
	var lone := BackgroundTask.slow_line("a", false, 700, 0, 0, [])
	_ok(lone.contains("threaded load"), "slow/a wait behind no job is a threaded load's", lone)


## The pool gives low-priority jobs three threads in ten, at least one: a job behind that many slow ones waits for one.
func _test_slow_jobs_are_said() -> void:
	var heard := Heard.new()
	OS.add_logger(heard)
	var hogs := maxi(1, int(OS.get_processor_count() * 0.3))
	for i in hogs:
		BackgroundTask.start(func() -> void: OS.delay_msec(BackgroundTask.SLOW_MS + 150), false, "suite hog %d" % i)
	var done: Array[bool] = [false]
	var id := BackgroundTask.add(func() -> void: done[0] = true, false, "suite quick job")
	var urgent := BackgroundTask.add(func() -> void: pass, true, "suite urgent job")
	WorkerThreadPool.wait_for_task_completion(urgent)
	_ok(not done[0], "slow/a high-priority job does not wait for the low ones")
	while not WorkerThreadPool.is_task_completed(id):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(id)
	_ok(done[0], "slow/a job added is the caller's to wait on")
	while BackgroundTask.pending() > 0:
		await get_tree().process_frame
	OS.remove_logger(heard)
	_eq(heard.with("'suite hog").size(), hogs, "slow/every slow job is said")
	var quick := heard.with("'suite quick job'")
	_ok(quick.size() == 1 and quick[0].contains("suite hog 0"), "slow/and the one that waited, with what it waited behind",
		"\n".join(quick))
	_ok(heard.with("'suite urgent job'").is_empty(), "slow/the quick one says nothing")
	_ok(BackgroundTask._low.is_empty(), "slow/a finished job is ahead of nobody", str(BackgroundTask._low))


## A job's load() leaves a second run of itself in the pool. The engine let that run load the file again, kept the file
## in memory for good, and freed the task under it at quit: a crash or a hang, seen first on CI's four cores.
func _test_loads_let_go() -> void:
	var paths := PackedStringArray()
	for f in ResourceLoader.list_directory("res://Audio/rob"):
		if f.ends_with(".wav"):
			paths.append("res://Audio/rob".path_join(f))
	var loaded: Array[int] = [0]
	BackgroundTask.start(func() -> void:
		for path in paths:
			if load(path) != null:
				loaded[0] += 1, false, "background_task_tests loads")
	var deadline := Time.get_ticks_msec() + 15000
	while BackgroundTask.pending() > 0 and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	_ok(paths.size() > 30 and loaded[0] == paths.size(), "load/a job on the pool loads its files", "%d of %d" % [loaded[0], paths.size()])
	var held := paths.size()
	deadline = Time.get_ticks_msec() + 5000
	while held > 0 and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		held = 0
		for path in paths:
			if ResourceLoader.has_cached(path):
				held += 1
	_ok(held == 0, "load/and none stays in memory once the job has let go of them", "%d of %d still held" % [held, paths.size()])
