class_name BackgroundTask
extends RefCounted
## A WorkerThreadPool task that nobody has to wait for, and the one way a job goes on the pool.
##
## Godot keeps every task it is given until `wait_for_task_completion` claims it, and a task nobody claims stays in
## the pool -- lambda, captures and all -- for the rest of the session, and is only freed when the engine tears the
## pool down, AFTER the script languages have finished. A GDScript lambda freed then crashed the Quest on quit
## (`GDScript::cancel_pending_functions` under `WorkerThreadPool::finish`, tombstone 2026-11-09). The engine now lets
## go of those itself (docs/patches/godot-4.7.2/godot-4.7.2-worker-pool-shutdown.patch), but a fire-and-forget job should still not leak
## until then: `start` claims the task on the main thread as soon as the job has returned.
##
## Use `start` wherever the task id would otherwise be thrown away, and `add` where the caller keeps the id and waits
## on it. Either way a job that waited or ran longer than SLOW_MS is logged by name. A Quest has ONE slot for
## low-priority jobs, and the light for a room's props once took 7.9 s there, against 0.25 s another time, with nothing
## in the log to say what had the slot (2026-12-23).

## Tasks started here and not yet claimed. Read by `pending()` (a suite), written on the main thread only.
static var _open := {}

## A job that waits or runs longer than this is logged.
const SLOW_MS := 500
## Waits are logged at most this often: a hundred short jobs asked for at once all wait, and one line says it.
const WAIT_LINE_EVERY_MS := 1000
const NAMED_AHEAD := 3

static var _lock := Mutex.new()
## Low-priority jobs asked for and not finished, in the order they were asked: ticket -> name. Under _lock.
static var _low := {}
static var _next_ticket := 0
static var _last_wait_line := -WAIT_LINE_EVERY_MS
static var _waits_unsaid := 0


## Run `job` on the worker pool; the task is claimed once it has run. Returns the task id.
static func start(job: Callable, high_priority := false, description := "") -> int:
	var box := [-1]
	var id := add(func() -> void:
		job.call()
		BackgroundTask._claim.call_deferred(box), high_priority, description)
	box[0] = id
	_open[id] = description
	return id


## WorkerThreadPool.add_task, timed. The caller owns the id and must wait on it (or use `start`).
static func add(job: Callable, high_priority := false, description := "") -> int:
	var asked := Time.get_ticks_msec()
	_lock.lock()
	var ticket := _next_ticket
	_next_ticket += 1
	# Three names and a count: a library page asks for hundreds of covers at once.
	var ahead := 0 if high_priority else _low.size()
	var first := PackedStringArray()
	if not high_priority:
		for other: int in _low:
			if first.size() == NAMED_AHEAD:
				break
			first.append(_named(str(_low[other])))
		_low[ticket] = description
	_lock.unlock()
	return WorkerThreadPool.add_task(func() -> void:
		var began := Time.get_ticks_msec()
		job.call()
		BackgroundTask._done(ticket, description, high_priority, began - asked, Time.get_ticks_msec() - began, ahead, first),
		high_priority, description)


## How many tasks started here are still unclaimed.
static func pending() -> int:
	return _open.size()


## On the worker, once the job has returned.
static func _done(ticket: int, name: String, high: bool, waited: int, ran: int, ahead: int, first: PackedStringArray) -> void:
	var now := Time.get_ticks_msec()
	_lock.lock()
	_low.erase(ticket)
	var line := slow_line(name, high, waited, ran, ahead, first)
	if not line.is_empty() and ran < SLOW_MS:
		if now - _last_wait_line < WAIT_LINE_EVERY_MS:
			_waits_unsaid += 1
			line = ""
		else:
			_last_wait_line = now
			if _waits_unsaid > 0:
				line += "; %d more waited since the last line" % _waits_unsaid
			_waits_unsaid = 0
	_lock.unlock()
	if not line.is_empty():
		print(line)


## What is said of a job that waited `waited` ms for a thread and then ran `ran` ms, or "" for a quick one. `ahead`:
## how many low-priority jobs were not finished when it was asked for; `first`: the oldest of them, one of which had
## the slot.
static func slow_line(name: String, high: bool, waited: int, ran: int, ahead: int, first: PackedStringArray) -> String:
	if waited < SLOW_MS and ran < SLOW_MS:
		return ""
	var line := "[BackgroundTask] slow: '%s' (%s priority) waited %d ms, ran %d ms" % [
		_named(name), "high" if high else "low", waited, ran]
	if waited < SLOW_MS:
		return line
	if ahead == 0:
		return line + "; no job was ahead of it, so a threaded load had its slot"
	return line + "; %d job(s) were ahead of it: %s%s" % [ahead, ", ".join(first), ", ..." if ahead > first.size() else ""]


static func _named(name: String) -> String:
	return name if not name.is_empty() else "unnamed"


static func _claim(box: Array) -> void:
	var id := int(box[0])
	if id < 0:
		push_warning("[BackgroundTask] a task finished before its id was known; it is not claimed")
		return
	# The job has returned; at most the wrapper's last line is still running, so this does not block.
	WorkerThreadPool.wait_for_task_completion(id)
	_open.erase(id)
