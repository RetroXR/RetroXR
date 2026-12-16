extends Node
## ExitGuard -- the FIRST autoload, so the LAST node to leave the tree on a quit. On a
## Linux release build it ends the process there, once everything that saves has saved,
## instead of letting Godot run the rest of its teardown.
##
## Why: closing the Linux AppImage with a full room died in `free()` ("double free or
## corruption (!prev)", SIGABRT, a core dump and a crash report on every close). The
## abort is in the rendering server's own cleanup, AFTER the scene tree has gone: it
## logs `Pages in use exist at exit in PagedAllocator ...GeometryInstance...` and
## `shaders of type SceneForwardClusteredShaderRD were never freed`, then a
## `HashMap` erase frees a corrupted chunk. It needs a roomful of objects (the same
## room cut to 75 objects exits 0, 86 aborts; a fresh profile exits 0) and nothing the
## game does after this point is wanted: every console has stopped and written its
## save in its own `_exit_tree`, SceneManager's `_notification` has flushed the room.
## Windows showed the same thing (SceneManager.restart_app's comment); the Quest has
## engine patches for its own variants.
##
## The process is ended with `OS.kill` on itself. It is SIGKILL, so the exit status is
## 137, and -- the point -- no core dump, no abort, no crash dialog. Anything waiting
## on the process (the restart waiter of SceneManager.restart_app) sees it end as it
## would after any quit.
##
## Only a Linux EXPORTED build does it: an editor or a test suite (`--headless`,
## `--quit-after`) keeps Godot's own teardown and its exit codes, which the suites
## check. `RETROXR_CLEAN_EXIT=1` keeps the stock teardown on a release build too, to
## reproduce the engine's leak report.


## Does this run end its own process at the end of a quit? A static takes its inputs so
## `exit_guard_tests` can pass every combination.
static func skips_engine_teardown(os_name: String, exported: bool, clean_exit: String) -> bool:
	return os_name == "Linux" and exported and clean_exit.is_empty()


func _notification(what: int) -> void:
	if what != NOTIFICATION_EXIT_TREE:
		return
	if not skips_engine_teardown(OS.get_name(), OS.has_feature("template"),
			OS.get_environment("RETROXR_CLEAN_EXIT")):
		return
	# Whatever a deferred write left on a worker thread is on disk before the process
	# goes (SceneManager's own flush ran earlier, this is the belt to its braces).
	ScenePersistence.flush_pending_writes()
	OS.kill(OS.get_process_id())
