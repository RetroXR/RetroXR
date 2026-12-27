extends Node
## core_list_probe -- what fetching the core list costs everything else.
## A thread that wakes every 4 ms, as a mixer does, counts how late it is, before
## the fetch and during it. Needs the network. --headless.
##   godot --headless --path RetroXR res://DevTools/net/core_list_probe.tscn

var _stop := false
var _worst_late := 0
var _late := 0
var _wakes := 0
var _worst_frame := 0
var _last := 0
var _lock := Mutex.new()

func _ready() -> void:
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		print("[probe] TIMED OUT"); _stop = true; get_tree().quit(1))
	var t := Thread.new()
	t.start(_beat, Thread.PRIORITY_HIGH)
	await get_tree().create_timer(3.0).timeout
	_take("settling")
	await get_tree().create_timer(6.0).timeout
	_take("idle 6 s")
	var dm := CoreDownloadManager.new()
	add_child(dm)
	var done := [false]
	var t0 := Time.get_ticks_msec()
	print("[probe] MARK fetch %d" % int(Time.get_unix_time_from_system() * 1000.0))
	dm.fetch_available_cores(func(c: Array) -> void:
		done[0] = true
		print("[probe] %d cores" % c.size()))
	while dm.available_cores.is_empty() and not done[0]:
		await get_tree().process_frame
	print("[probe] MARK listed %d" % int(Time.get_unix_time_from_system() * 1000.0))
	_take("the buildbot page, %d ms" % (Time.get_ticks_msec() - t0))
	t0 = Time.get_ticks_msec()
	while not done[0]:
		await get_tree().process_frame
	print("[probe] MARK done %d" % int(Time.get_unix_time_from_system() * 1000.0))
	_take("the version questions, %d ms" % (Time.get_ticks_msec() - t0))
	_stop = true
	t.wait_to_finish()
	get_tree().quit(0)

func _process(_d: float) -> void:
	var now := Time.get_ticks_usec()
	if _last > 0:
		_worst_frame = maxi(_worst_frame, now - _last)
	_last = now

func _beat() -> void:
	var was := Time.get_ticks_usec()
	while not _stop:
		OS.delay_usec(4000)
		var now := Time.get_ticks_usec()
		var late := now - was - 4000
		was = now
		_lock.lock()
		_wakes += 1
		_worst_late = maxi(_worst_late, late)
		if late > 6000:
			_late += 1
		_lock.unlock()

func _take(what: String) -> void:
	_lock.lock()
	print("[probe] %s: beat late over 6 ms %d of %d, worst %.1f ms; longest frame %.1f ms" % [
		what, _late, _wakes, _worst_late / 1000.0, _worst_frame / 1000.0])
	_late = 0; _wakes = 0; _worst_late = 0; _worst_frame = 0
	_lock.unlock()
