extends SceneTree
## The small program engine_load_tests starts, once for each leg: threads that load files and wait for each other in an
## order that hung the engine. A leg that gets to its end prints FINISHED; one that hangs is stopped by the suite.

const Loader := preload("res://zz_loader.gd")

var _seen: Dictionary = {}
var _lock := Mutex.new()
var _began := Time.get_ticks_msec()


func _initialize() -> void:
	ResourceLoader.add_resource_format_loader(Loader.new())
	call_deferred(OS.get_cmdline_user_args()[0])


func say(what: String) -> void:
	print("[load] %5d ms  thread %d  %s" % [Time.get_ticks_msec() - _began, OS.get_thread_caller_id(), what])


func mark(what: String) -> void:
	_lock.lock()
	_seen[what] = true
	_lock.unlock()


## Holds the calling thread until some other one has said mark(what).
func until(what: String) -> void:
	while true:
		_lock.lock()
		var there := _seen.has(what)
		_lock.unlock()
		if there:
			return
		OS.delay_msec(1)


func check(good: bool, what: String) -> void:
	say(("GOOD " if good else "BAD ") + what)


func finish() -> void:
	say("FINISHED")
	quit()


func _join(threads: Array[Thread]) -> void:
	while threads.any(func(t: Thread) -> bool: return t.is_alive()):
		await process_frame
	for t in threads:
		t.wait_to_finish()


# What the game does for every file it loads ahead: ask, look until it is there, take it.
func ask_look_take() -> void:
	var dir := "res://take" # In the copy the suite made, which goes with it.
	DirAccess.make_dir_recursive_absolute(dir)
	var paths: Array[String] = []
	for i in 200:
		paths.append("%s/%d.tres" % [dir, i])
		var f := FileAccess.open(paths[i], FileAccess.WRITE)
		f.store_string('[gd_resource type="Gradient" format=3]\n\n[resource]\n')
		f.close()
	var got := 0
	for n in 1500:
		var path := paths[n % paths.size()]
		ResourceLoader.load_threaded_request(path)
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			pass
		got += int(ResourceLoader.load_threaded_get(path) is Gradient)
	check(got == 1500, "every file arrived (%d)" % got)
	finish()


# The main thread compiles a script that needs a scene; the worker loading that scene needs to compile a script too.
func script_needs_scene() -> void:
	Loader.steps["res://slow.zz"] = func() -> void:
		mark("scene")
		OS.delay_msec(300)
	ResourceLoader.load_threaded_request("res://wearer.tscn")
	until("scene")
	var script := load("res://needs_scene.gd") as GDScript
	check(script != null and script.can_instantiate(), "the script is whole")
	var scene := (script.new() as Node).get("SCENE") as PackedScene if script and script.can_instantiate() else null
	check(scene != null and int(scene.instantiate().get("x")) == 1, "so is the scene it needs")
	finish()


# The same, and the scene wears the very script that needs it. A third thread wants the script meanwhile.
func script_and_scene_in_a_ring() -> void:
	Loader.steps["res://slow.zz"] = func() -> void:
		mark("scene")
		OS.delay_msec(300)
	ResourceLoader.load_threaded_request("res://ring.tscn")
	until("scene")
	var whole := [false]
	var other := Thread.new()
	other.start(func() -> void:
		OS.delay_msec(150)
		var s := load("res://ring.gd") as GDScript
		whole[0] = s != null and s.can_instantiate())
	var script := load("res://ring.gd") as GDScript
	check(script != null and script.can_instantiate(), "the script is whole")
	await _join([other])
	check(whole[0], "and it was for the other thread")
	finish()


# The render thread waits for jobs while loads fill the workers: a waits for the render thread, b for a, c for b.
func render_thread_waits_3_loads() -> void:
	await _render_thread_waits(3)


func render_thread_waits_2_loads() -> void:
	await _render_thread_waits(2)


func _render_thread_waits(loads: int) -> void:
	var last: String = ["a", "b", "c"][loads - 1]
	var mesh := RenderingServer.mesh_create()
	Loader.steps["res://a.zz"] = func() -> void:
		mark("a")
		until("render")
		until(last)
		OS.delay_msec(100)
		RenderingServer.mesh_get_surface_count(mesh) # An answer it has to wait for, whichever thread draws.
		say("a: the render thread has answered")
	Loader.steps["res://b.zz"] = func() -> void:
		mark("b")
		ResourceLoader.load("res://a.zz")
	Loader.steps["res://c.zz"] = func() -> void:
		mark("c")
		ResourceLoader.load("res://b.zz")
	# Each job has its worker before the first one loads: a load from a job queues a task of its own, which on a slow machine
	# took the last worker, and "a" waited for good for a job that had none.
	var jobs: Array[int] = [WorkerThreadPool.add_task(func() -> void:
		for i in range(2, loads + 1):
			until("job %d" % i)
		ResourceLoader.load("res://a.zz"), true)]
	jobs.append(WorkerThreadPool.add_task(func() -> void:
		mark("job 2")
		until("a")
		ResourceLoader.load("res://b.zz"), true))
	if loads == 3:
		jobs.append(WorkerThreadPool.add_task(func() -> void:
			mark("job 3")
			until("b")
			ResourceLoader.load("res://c.zz"), true))
	RenderingServer.call_on_render_thread(func() -> void:
		var separate: bool = int(ProjectSettings.get_setting("rendering/driver/threads/thread_model")) == 2
		check((OS.get_thread_caller_id() != OS.get_main_thread_id()) == separate, "drawn on the thread this leg is about")
		mark("render")
		until(last)
		OS.delay_msec(300)
		var group := WorkerThreadPool.add_group_task(func(_i: int) -> void: OS.delay_msec(5), 4, 4, true)
		WorkerThreadPool.wait_for_group_task_completion(group)
		say("render thread: its jobs are done"))
	while jobs.any(func(id: int) -> bool: return not WorkerThreadPool.is_task_completed(id)):
		RenderingServer.force_sync()
		OS.delay_msec(2)
	for id in jobs:
		WorkerThreadPool.wait_for_task_completion(id)
	RenderingServer.free_rid(mesh)
	finish()


# x waits for y, a job waits for x, and only then y comes to wait for that job.
func ring_closed_late() -> void:
	var job := [0]
	Loader.steps["res://y.zz"] = func() -> void:
		mark("y")
		until("job")
		OS.delay_msec(300)
		WorkerThreadPool.wait_for_task_completion(job[0])
		say("y: the job is done")
	Loader.steps["res://x.zz"] = func() -> void:
		mark("x")
		ResourceLoader.load("res://y.zz")
	var jobs: Array[int] = [WorkerThreadPool.add_task(func() -> void: ResourceLoader.load("res://y.zz"), true)]
	until("y")
	jobs.append(WorkerThreadPool.add_task(func() -> void: ResourceLoader.load("res://x.zz"), true))
	until("x")
	OS.delay_msec(50)
	job[0] = WorkerThreadPool.add_task(func() -> void:
		mark("job")
		ResourceLoader.load("res://x.zz")
		say("the job: has x"), true)
	while jobs.any(func(id: int) -> bool: return not WorkerThreadPool.is_task_completed(id)):
		await process_frame
	for id in jobs:
		WorkerThreadPool.wait_for_task_completion(id)
	finish()


# A, loading y, holds the script lock and waits for x. B, loading x, has borrowed the lock and waits for z. D, loading z,
# finishes x in B's place, so A's wait is over and it wants its lock back -- while B comes to wait for y.
func lock_on_its_way_back() -> void:
	Loader.steps["res://y.zz"] = func() -> void:
		until("x")
		until("z")
		mark("a")
		ResourceLoader.load("res://needs_x.gd")
		say("A: has its script")
	Loader.steps["res://x.zz"] = func() -> void:
		mark("x")
		until("a")
		OS.delay_msec(150)
		ResourceLoader.load("res://needs_z_then_y.gd")
		say("x: has its script")
	Loader.steps["res://z.zz"] = func() -> void:
		mark("z")
		until("a")
		OS.delay_msec(400)
		ResourceLoader.load("res://x.zz")
		say("D: has x")
	var threads: Array[Thread] = []
	for path: String in ["res://y.zz", "res://z.zz", "res://x.zz"]:
		var t := Thread.new()
		threads.append(t)
		t.start(func() -> void: ResourceLoader.load(path))
		OS.delay_msec(30)
	await _join(threads)
	finish()


# The same with a third thread between the two. H, loading y, holds the script lock and waits for x; C, loading x, waits
# for z; B, loading z, has borrowed the lock and waits for y. C breaks that ring and finishes z and x, so H waits for its
# lock alone, and B, which is not loading what H waited for, still for y.
func lock_on_its_way_back_past_a_third() -> void:
	var z_runs := [0]
	Loader.steps["res://x.zz"] = func() -> void:
		mark("x")
		until("z")
		until("h")
		OS.delay_msec(100)
		mark("c")
		ResourceLoader.load("res://z.zz")
		say("C: has z")
	Loader.steps["res://z.zz"] = func() -> void:
		z_runs[0] += 1
		if z_runs[0] > 1:
			say("z: loaded in B's place")
			return
		mark("z")
		until("c")
		OS.delay_msec(150)
		ResourceLoader.load("res://needs_y.gd")
		say("B: has its script")
	Loader.steps["res://y.zz"] = func() -> void:
		until("x")
		until("z")
		mark("h")
		ResourceLoader.load("res://needs_x.gd")
		say("H: has its script")
	var threads: Array[Thread] = []
	for path: String in ["res://x.zz", "res://z.zz", "res://y.zz"]:
		var t := Thread.new()
		threads.append(t)
		t.start(func() -> void: ResourceLoader.load(path))
		OS.delay_msec(30)
	await _join(threads)
	finish()
