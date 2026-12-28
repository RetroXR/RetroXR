## SceneManager — Autoload that tracks the active scene and handles transitions.
##
## Coordinates with ScenePersistence to auto-save arcade state when switching
## scenes (if auto_save_on_switch is enabled).
extends Node


signal scene_changed(scene_id: String)
## A room is built, current, and standing on its own — the point at which things
## that need the finished tree (the arcade's slot auto-load, anything reading
## current_scene) can run. scene_changed fires much earlier, when the id is
## claimed and the old room is still up.
signal scene_ready(scene_id: String)
## The room's saved objects have also finished restoring (or were deliberately
## skipped on a multiplayer client). Systems that snapshot world contents use
## this later boundary rather than scene_ready.
signal scene_content_ready(scene_id: String)
signal active_slot_changed(slot_id: String)

## Which rooms exist, where they live, what they are called and which keep save
## slots all come from RoomCatalog now. They used to be three const tables here
## plus a fourth in scene_view.gd, edited in lockstep by hand.
##
## Ask RoomCatalog rather than this file: SCENE_PATHS, SCENE_TITLES and
## SLOT_ROOMS are gone, not relocated behind a shim, so nothing can go on reading
## a table that no longer knows about mod rooms.
const PREFS_FILE := "user://scenes/prefs.json"
const LOADING_RIG_SCENE := preload("res://Scenes/UI/loading_rig.tscn")
## Every room instances res://Scenes/player_rig.tscn under this name.
const PLAYER_RIG_NAME := "PlayerRig"
const ORIGIN_PATH := "Staging/XROrigin3D"

var current_scene_id: String = "bedroom"
var auto_save_on_switch: bool = true

## The room a transition last brought the player to, once its contents were in
## place, and the one a launch opens in.
var last_room_id: String = ""

## room id -> the slot that room is currently standing on. Absent means "clean".
## Per room because the slots are: see ScenePersistence.
var active_slots: Dictionary = {}

## The current room's active slot. Kept as a property so that reading or setting
## "the active slot" without naming a room still means the room you are in.
## Assigning writes the entry and nothing else — persisting and announcing is
## set_active_slot's job, so a probe pointing this at a scratch id cannot leave
## the real game's prefs behind it.
var active_slot_id: String:
	get:
		return active_slot(current_scene_id)
	set(value):
		active_slots[current_scene_id] = value

## Set by NetworkManager around host-driven scene switches so the client
## guard in change_scene() doesn't block them.
var net_scene_override: bool = false

## Whether this peer is a netplay client, and whether it is in a session at all.
## NetworkManager fills these in from its _ready (set_net_role_source): it depends
## on SceneManager, and SceneManager never names it back. Until then -- and in a
## build or a run without it -- the answer is "not networked", which is what the
## has_node("/root/NetworkManager") guards these replaced answered.
var _net_is_client: Callable = Callable()
var _net_is_active: Callable = Callable()


## Called once by the NetworkManager autoload. Never by a second manager (the
## netplay suites run several in one process): the room's scene follows the
## autoload's session only.
func set_net_role_source(is_client: Callable, is_active: Callable) -> void:
	_net_is_client = is_client
	_net_is_active = is_active
	print("[SceneManager] netplay role source registered")


## In a session only the host decides scenes; a client follows over the network.
func is_net_client() -> bool:
	return _net_is_client.is_valid() and bool(_net_is_client.call())


## In a netplay session at all, host or client.
func is_net_active() -> bool:
	return _net_is_active.is_valid() and bool(_net_is_active.call())

## Seconds since the last periodic autosave of the current room. Reset whenever a
## room finishes restoring, so an interval is always measured from a settled room
## rather than from whenever the last one happened to fire.
var _autosave_accum: float = 0.0

var _transitioning: bool = false
## Last valid request received while a transition is running. Only the newest
## destination matters; it starts after the current room is fully installed.
var _pending_scene_id: String = ""
var _content_ready_scene_id: String = ""
## The rig and player survive a failed load so retrying (or choosing another
## room) cannot strand one player on the root and create a second one.
var _parked_player: PlayerRig = null
var _failed_loading_rig: LoadingRig = null
var _last_load_failed: bool = false
## The room the last transition installed. Only it is remembered, so a room run
## directly (F6, a suite, a probe) leaves the player's boot room alone.
var _installed_room_id: String = ""
## The room whose next restore brings back the carry instead of its slot, "" for
## none. Kept in the prefs file, because a restart is one of the two things that
## carry a room (see carry_room).
var _carry_room_id: String = ""
## Set by reload_room for the one transition it starts: run `_reload_prepare`
## between the rooms, and leave the player standing where they were.
var _reload_prepare: Callable = Callable()
var _reload_keep_player := false
## No prefs file and no saved room: nobody has played this install.
var _first_launch := false


func _ready() -> void:
	# Before the prefs: a room that changed id brings its slots to the folder the prefs now point at.
	RoomMigration.run(ScenePersistence.ROOMS_DIR)
	# Where ScenePersistence's object scenes were preloaded, when that line first named the class: off,
	# they are loaded and held here as then; on, each loads in the background when first needed.
	ScenePersistence.start_scene_mode(AppPrefs.background_object_load)
	load_prefs()
	scene_content_ready.connect(func(_id: String) -> void: _autosave_accum = 0.0)
	if not DataPaths.migration_mode():
		start_boot()


## A data-folder move delays this until mods have registered the new root's
## rooms. Resolving boot_room earlier can discard a room supplied by a mod.
func start_boot() -> void:
	# BootScene enters whatever this names.
	current_scene_id = boot_room()
	# Cold boot has no LoadingRig — the engine loads the room directly — so the
	# curtain is claimed here, before anything expensive starts. Both owners are
	# registered together so the warm finishing first cannot flash the room at a
	# restore that has not registered yet.
	#
	# This needs LoadingOverlay to be declared BEFORE this autoload in
	# project.godot, and it now is. It was not: the guard below silently found
	# nothing at boot and the curtain was never claimed, which is exactly the
	# way an ordering assumption behind a presence check fails — quietly, and
	# looking like the feature simply does not do anything.
	if has_node("/root/LoadingOverlay"):
		LoadingOverlay.begin(&"boot_warm", "STARTING UP", 1.0)
		if _carry_room_id == current_scene_id or (room_has_slots(current_scene_id)
				and active_slot(current_scene_id) != "clean"):
			# Weighted heavier because it is the phase the player actually notices:
			# the warm is invisible, the restore is their room arriving.
			LoadingOverlay.begin(&"boot_restore", "STARTING UP", 2.0)
	_warm_models.call_deferred()


## True for an install with nothing of a player's in it: the prefs file is written by
## the first launch itself (furnish_first_launch), by a save and by a room change,
## and a room somebody saved in has a manifest. A prefs file that is there and does
## not parse is a player's, not a first launch.
static func is_unplayed(prefs_file: String, rooms_dir: String) -> bool:
	if FileAccess.file_exists(prefs_file):
		return false
	for room: String in DirAccess.get_directories_at(rooms_dir) if DirAccess.dir_exists_absolute(rooms_dir) else PackedStringArray():
		if FileAccess.file_exists(rooms_dir.path_join(room).path_join("manifest.json")):
			return false
	return true


## The first launch opens in a furnished room, not in bare walls: each room with a
## ready-made layout of its own (RoomLayouts.FIRST_LAUNCH) stands on it. Called by
## BootScene alone, so a suite or a probe that runs a room directly, always "never
## played" in its scratch home, still gets the room it asked for. An install that
## was played before layouts existed keeps its rooms as they are.
func furnish_first_launch() -> void:
	if not _first_launch:
		return
	_first_launch = false
	for room: String in RoomLayouts.FIRST_LAUNCH:
		active_slots[room] = RoomLayouts.slot_of(RoomLayouts.FIRST_LAUNCH[room])
	print("[SceneManager] first launch: rooms stand on %s" % active_slots)
	# Written now: the room a boot enters saves nothing by itself.
	save_prefs()
	# start_boot saw a clean room and claimed no curtain for its restore.
	if active_slot(current_scene_id) != "clean" and has_node("/root/LoadingOverlay"):
		LoadingOverlay.begin(&"boot_restore", "STARTING UP", 2.0)


## Periodic autosave of the room being played. The gates are the same ones
## _begin_transition uses, for the same reasons — in particular a room whose own
## restore has not finished must never be written back, or it saves as the empty
## room it is halfway through becoming.
func _process(delta: float) -> void:
	if not AppPrefs.autosave_periodic:
		return
	var room := current_scene_id
	if not room_has_slots(room) or not is_scene_content_ready(room):
		return
	# The shared world belongs to the host; a client saving it would write the
	# host's room into the client's own slot.
	if is_net_client() or ScenePersistence.swapping:
		return
	_autosave_accum += delta
	if _autosave_accum < AppPrefs.autosave_interval:
		return
	_autosave_accum = 0.0
	_autosave_now(room)


## Save the room at the next frame the gates allow instead of at the interval (the autosave gates still apply, and the switch).
## Something that just made a thing a save must name (a hard disk's id) asks for it.
func autosave_soon() -> void:
	if not AppPrefs.autosave_periodic:
		print("[Scene] a save was asked for, and the autosave is off: it waits for the player's own")
		return
	_autosave_accum = AppPrefs.autosave_interval


## Clean Room (and a ready-made layout) is readonly, so an autosave with no slot of its own has nowhere to
## go. Rather than doing nothing forever behind an enabled switch, give it one:
## Clean Room is left untouched and the new slot appears in the slot grid like
## any other, so the player can see what has been happening and rename it.
func _autosave_now(room: String) -> void:
	var persistence := ScenePersistence.new(room)
	var slot := active_slot(room)
	if ScenePersistence.is_readonly_slot(slot):
		slot = persistence.create_new_slot(get_tree().current_scene, "Autosave")
		set_active_slot(slot, room)
		return
	# No picture of it here, in the middle of play (SceneThumbnail): the slot's is
	# now older than the slot, and the SCENE tab takes it when it is looked at.
	persistence.autosave_slot(get_tree().current_scene, slot)


## A deferred autosave write lives on a worker thread, and the process exiting
## (or Android freezing the app) out from under one leaves a truncated slot file
## that reads back as an unloadable room. Waiting is the whole fix; it is a few
## milliseconds at worst and usually nothing at all.
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_EXIT_TREE:
			ScenePersistence.flush_pending_writes()


func load_prefs() -> void:
	var data := JsonStore.read_dict(PREFS_FILE, "SceneManager")
	_first_launch = is_unplayed(PREFS_FILE, ScenePersistence.ROOMS_DIR)
	if data.is_empty():
		return
	# last_slot_id is the single-room form this file used to take, and it was
	# always the arcade's. Read so an existing install comes back to its own room
	# rather than to a clean one.
	var legacy: String = data.get("last_slot_id", "")
	if not legacy.is_empty():
		active_slots["arcade"] = legacy
	var slots: Variant = data.get("slots", {})
	if slots is Dictionary:
		# Re-keyed as they load (RoomMigration): a room that changed id keeps its slot. Its slot wins over one the
		# new id already had, which it was given second for: the moved room is the one standing there now.
		var moved := {}
		for room: Variant in (slots as Dictionary):
			var now := RoomMigration.current_id(str(room))
			if now != str(room):
				moved[now] = str((slots as Dictionary)[room])
			else:
				active_slots[now] = str((slots as Dictionary)[room])
		for room: String in moved:
			print("[SceneManager] prefs: the slot of the room now '%s' is %s" % [room, moved[room]])
			active_slots[room] = moved[room]
	last_room_id = RoomMigration.current_id(str(data.get("room", "")))
	_carry_room_id = RoomMigration.current_id(str(data.get("carry", "")))


## Returns false when the write did not land. This file records which slot each
## room is standing on and which room to open in, so losing it silently sends the
## player back to a clean room on the next launch.
func save_prefs() -> bool:
	var data := {"slots": active_slots}
	if not last_room_id.is_empty():
		data["room"] = last_room_id
	if not _carry_room_id.is_empty():
		data["carry"] = _carry_room_id
	return JsonStore.write_dict(PREFS_FILE, data, "SceneManager")


# ── Carrying a room across a reload or a restart ──────────────────────────────
#
# Applying a mod rebuilds the room the player is standing in, and some changes
# restart the whole app. Neither is the player leaving the room, so neither may
# cost them what is in it -- and the save a room change makes would: it is skipped
# for a Clean Room, with the autosave switch off, and in a room with no slots at
# all. So the room is written as it stands, beside its slots, and the next restore
# of that room brings it back instead (SpawnMenuController._autoload_slot, which a
# boot comes through as well). The active slot is left alone, exactly as walking
# away and back would leave it.

## Write the carry for the room being stood in. False when there is no settled
## room to write, or it is not ours to (a client's world is the host's).
func carry_room() -> bool:
	var room := current_scene_id
	if not is_scene_content_ready(room) or get_tree().current_scene == null:
		return false
	if is_net_client():
		return false
	if not ScenePersistence.new(room).save_carry(get_tree().current_scene):
		return false
	_carry_room_id = room
	save_prefs()
	return true


## Whether `room_id`'s restore should bring back the carry, and forget it either
## way: it is good for one restore. A carry for another room (a restart that came
## back somewhere else) is deleted rather than kept for a later visit, by when it
## would be stale.
func take_carry(room_id: String) -> bool:
	if _carry_room_id.is_empty():
		return false
	var carried := _carry_room_id
	_carry_room_id = ""
	save_prefs()
	if carried != room_id:
		ScenePersistence.new(carried).discard_carry()
		return false
	return true


## Rebuild the room being stood in: carry it, tear it down, build it again and
## restore the carry, behind the same loading curtain as a room change. `prepare`
## runs between the two rooms, when there is no room at all -- the state a boot is
## in when the autoloads run -- which is when ModManager.apply_live mounts.
##
## Returns "" once started, else why not. Refused in a netplay session: a host's
## room change sends its clients a scene change, which for the room they are
## already in does nothing, and the two worlds would part.
func reload_room(prepare: Callable = Callable(), keep_player := true) -> String:
	if is_net_active():
		return "Leave the netplay session first."
	if _transitioning or not is_scene_content_ready(current_scene_id):
		return "Wait for the room to finish loading."
	carry_room()
	_reload_prepare = prepare
	_reload_keep_player = keep_player
	_begin_transition(current_scene_id)
	return ""


## Quit and start again, for what only a new process can do: a mounted mod pack
## cannot be unmounted. The room is carried, so the restart comes back to it as it
## was; consoles power off (and write their saves) on the way out as on any quit.
## If no new process comes up, the carry is still marked in the prefs, so the
## player's own next launch comes back to the room all the same.
##
## Android: set_restart_on_exit. Godot's documentation says it does nothing
## there; the engine source says otherwise: Main::cleanup asks OS_Android to
## create an instance, which GodotActivity answers by relaunching itself through
## ProcessPhoenix (godot 4.7.2, platform/android/java/lib).
##
## Desktop: NOT set_restart_on_exit, which only fires at the very end of a clean
## shutdown -- and quitting with things in the room sometimes does not shut down
## cleanly (measured 2026-10-14: 4 of 7 quits with consoles or a set spawned died
## in teardown on Windows, 0 of 3 with the room empty, mods or no mods). A small
## waiter is started instead, which launches the new process once this one has
## gone, however it went. Waiting matters on PCVR too: a second instance started
## while this one still holds the OpenXR session would come up without a headset.
##
## `relaunch` replaces the stock waiter: called with (pid, exe, args) it returns
## the [program, arguments] to start instead. An update uses it to swap the new
## build in before the app comes back (AppUpdateService); the guards, the carried
## room and the fallback are the same either way.
##
## Returns "" once the quit is under way, else why not.
func restart_app(extra_user_args: PackedStringArray = PackedStringArray(),
		before_restart: Callable = Callable(), relaunch: Callable = Callable()) -> String:
	if is_net_active():
		return "Leave the netplay session first."
	if _transitioning or not is_scene_content_ready(current_scene_id):
		return "Wait for the room to finish loading."
	carry_room()
	# The folder choice is persisted only after the restart gates pass and the
	# room has been carried, without changing this process's data paths.
	if before_restart.is_valid():
		var why: String = before_restart.call()
		if not why.is_empty():
			return why
	var user := PackedStringArray()
	for a: String in OS.get_cmdline_user_args():
		if a != "--data-root-launcher": # Drop obsolete arguments from old shortcuts.
			user.append(a)
	user.append_array(extra_user_args)
	var args := restart_args(OS.has_feature("android"), OS.has_feature("template"),
		OS.get_cmdline_args(), user,
		ProjectSettings.globalize_path("res://"))
	var exe := own_launcher(OS.get_executable_path(), OS.get_environment("APPIMAGE"))
	var waiter: Array = []
	if relaunch.is_valid():
		waiter = relaunch.call(OS.get_process_id(), exe, args)
	else:
		waiter = relaunch_command(OS.get_name(), OS.get_process_id(), exe, args)
	if waiter.is_empty() or OS.create_process(str(waiter[0]), waiter[1]) == -1:
		OS.set_restart_on_exit(true, args)
	get_tree().quit()
	return ""


## What to start to get this app again. Inside an AppImage the executable is a
## path into the image's mount, which goes away with this process -- the waiter
## would find nothing at it -- so the AppImage file itself (the APPIMAGE variable)
## is what relaunches it.
static func own_launcher(exe: String, appimage: String) -> String:
	return appimage if not appimage.is_empty() else exe


## The waiter restart_app starts on a desktop: [program, arguments], which waits
## for process `pid` to end and then runs `exe` with `args`. [] where there is no
## such thing to start (Android relaunches itself; see restart_app).
static func relaunch_command(os_name: String, pid: int, exe: String,
		args: PackedStringArray) -> Array:
	match os_name:
		"Windows":
			# Start-Process joins -ArgumentList with bare spaces, so each argument
			# is wrapped in double quotes here; single quotes are doubled, which is
			# how a PowerShell single-quoted string escapes one.
			var quoted := PackedStringArray()
			for a: String in args:
				quoted.append("\"%s\"" % a.replace("'", "''"))
			var launch := "Start-Process -FilePath '%s'" % exe.replace("'", "''")
			if not quoted.is_empty():
				launch += " -ArgumentList '%s'" % " ".join(quoted)
			return ["powershell.exe", PackedStringArray(["-NoProfile", "-NonInteractive",
				"-WindowStyle", "Hidden", "-Command",
				"Wait-Process -Id %d -ErrorAction SilentlyContinue; %s" % [pid, launch]])]
		"Linux", "FreeBSD", "NetBSD", "OpenBSD", "BSD", "macOS":
			var argv := PackedStringArray(["-c",
				"while kill -0 \"$1\" 2>/dev/null; do sleep 0.2; done; shift; exec \"$@\"",
				"sh", str(pid), exe])
			argv.append_array(args)
			return ["/bin/sh", argv]
	return []


## The command line the new process starts with.
##
## Android: none. The activity adds its own (`_cl_`, from the APK's assets), and
## passing ours back would give it two.
##
## Desktop: what the engine did not consume (OS.get_cmdline_args() is the
## leftovers -- `--path`, `--resolution` and the like are already gone), plus
## `--path` again from an editor binary, which would otherwise open the Project
## Manager, plus our own arguments after `--`.
static func restart_args(android: bool, template: bool, cmd: PackedStringArray,
		user: PackedStringArray, project_dir: String) -> PackedStringArray:
	if android:
		return PackedStringArray()
	var out := PackedStringArray(cmd)
	if not template and not out.has("--path"):
		out.append_array(["--path", project_dir])
	if not user.is_empty():
		out.append("--")
		out.append_array(user)
	return out


## The slot `room_id` is standing on, "clean" if it has never been given one.
func active_slot(room_id: String) -> String:
	return str(active_slots.get(room_id, "clean"))


## Whether a room keeps save slots at all.
func room_has_slots(scene_id: String) -> bool:
	return RoomCatalog.has_slots(scene_id)


## The room a launch opens in: the last one the player stood in while it can still
## be entered here, else the bedroom (every platform, the Quest too).
func boot_room() -> String:
	if RoomCatalog.has(last_room_id) \
			and (last_room_id != "passthrough" or is_passthrough_supported()):
		return last_room_id
	return default_room()


func default_room() -> String:
	return "bedroom"


## True only when `room_id` names a live room that can safely be read or saved.
## current_scene_id names the requested destination immediately, while the old
## room is still present and while the loading rig temporarily leaves no current
## scene at all, so comparing that id alone is not a readiness check.
func is_room_ready(room_id: String) -> bool:
	return not _transitioning and current_scene_id == room_id \
		and get_tree().current_scene != null


func is_scene_content_ready(scene_id: String) -> bool:
	return is_room_ready(scene_id) and _content_ready_scene_id == scene_id


## Called by the carried SpawnMenuController after any slot restore completes.
## Ignore stale completions from a room that was left while its restore yielded.
func notify_scene_content_ready(scene_id: String) -> void:
	if not is_room_ready(scene_id):
		return
	_content_ready_scene_id = scene_id
	if scene_id == _installed_room_id and scene_id != last_room_id:
		last_room_id = scene_id
		save_prefs()
	# Ended here rather than from a scene_content_ready listener: this boundary
	# has several listeners now, and which of them ran first would otherwise
	# decide whether the curtain was still up when they looked. Only one of these
	# two is ever registered; end() ignores the other.
	if has_node("/root/LoadingOverlay"):
		LoadingOverlay.end(&"boot_restore")
		LoadingOverlay.end(&"transition")
	scene_content_ready.emit(scene_id)


func set_active_slot(slot_id: String, room_id: String = current_scene_id) -> void:
	active_slots[room_id] = slot_id
	save_prefs()
	active_slot_changed.emit(slot_id)


func is_passthrough_supported() -> bool:
	var xr := XRServer.find_interface("OpenXR")
	if xr == null:
		return false
	return XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND in xr.get_supported_environment_blend_modes()


func change_scene(scene_id: String) -> void:
	if not RoomCatalog.has(scene_id):
		push_error("[SceneManager] unknown scene_id '%s'" % scene_id)
		return
	if scene_id == "passthrough" and not is_passthrough_supported():
		push_warning("[SceneManager] passthrough not supported on this device")
		return

	# In a session only the host decides scenes; clients follow via the network.
	var net_client: bool = is_net_client()
	if net_client and not net_scene_override:
		push_warning("[SceneManager] only the host can change scenes during a session")
		return
	# Last intent wins. Asking for the room already in flight also cancels a
	# different destination that may have been queued after it.
	if _same_scene_request_is_noop(scene_id):
		_pending_scene_id = ""
		return
	if _transitioning:
		_pending_scene_id = scene_id
		return

	_begin_transition(scene_id, net_client)


## A failed destination is not the room the player is in: there is no current
## scene at all. Treating it as the normal same-room no-op made Retry inert.
func _same_scene_request_is_noop(scene_id: String) -> bool:
	return scene_id == current_scene_id and not _last_load_failed


## Claim a validated transition synchronously. The worker is deferred so a menu
## button inside the outgoing room can unwind safely, but no second caller gets
## a window in which it can start another worker or rewrite this one's identity.
func _begin_transition(scene_id: String, net_client: bool = false) -> void:
	# Read before the two flags below move, because both feed the answer.
	var leaving := current_scene_id
	var leaving_restored := is_scene_content_ready(leaving)
	_transitioning = true
	_last_load_failed = false
	_content_ready_scene_id = ""

	# Auto-save the room being left, into its own slot (skip if clean or a layout —
	# readonly; skip on clients — the shared world is the host's, not ours to save).
	#
	# Only a room whose own restore FINISHED may be written back. A queued
	# destination starts the moment scene_ready returns, and the arriving room's
	# restore is still suspended at that point: it has cleared the room and not yet
	# rebuilt it. Saving there put a 24-object arcade back as 1 object — the player
	# double-tapping a room card is all it takes. The manual Save button has been
	# gated on the same question (is_room_ready) since it was added.
	if room_has_slots(leaving) and auto_save_on_switch \
			and not ScenePersistence.is_readonly_slot(active_slot(leaving)) \
			and not net_client and leaving_restored and get_tree().current_scene != null:
		var persistence := ScenePersistence.new(leaving)
		persistence.save_slot(get_tree().current_scene, active_slot(leaving))

	current_scene_id = scene_id
	# reload_room's, for this transition only.
	var prepare := _reload_prepare
	var keep_player := _reload_keep_player
	_reload_prepare = Callable()
	_reload_keep_player = false
	_run_transition.call_deferred(scene_id, RoomCatalog.path_of(scene_id),
		RoomCatalog.title_of(scene_id), prepare, keep_player)
	scene_changed.emit(scene_id)


## Swap scenes with a loading screen, freeing the outgoing scene BEFORE the
## incoming one is built.
##
## SceneTree.change_scene_to_file() instantiates the new scene while the old one
## is still live, so for one frame both worlds' nodes and every resource they
## reference are resident at once. Going from the arcade into a heavy room that
## way peaks at the sum of both, which is what the Quest cannot afford. Tearing
## down first costs a black gap, which is what the loading rig is for.
##
## The player's rig is carried across rather than rebuilt: building one costs
## ~380 ms of blocked main thread, and a blocked main thread in VR is a frozen
## headset. It steps out of the old room, waits on the root, and is spliced into
## the new one before that enters the tree. PlayerRig owns what the crossing does
## to it; this only decides when.
func _run_transition(scene_id: String, path: String, title: String,
		prepare: Callable = Callable(), keep_player := false) -> void:
	var tree := get_tree()

	# All of this runs in one deferred call: the room leaves and the loading
	# screen arrives without a frame drawn in between.
	var outgoing := tree.current_scene
	var player := _player_for_transition(outgoing)
	if outgoing != null:
		tree.current_scene = null
		tree.root.remove_child(outgoing)
		outgoing.queue_free()

	_clear_failed_loading_rig()
	var rig: LoadingRig = LOADING_RIG_SCENE.instantiate()
	rig.prepare_for_player(player)
	tree.root.add_child(rig)
	rig.set_title("LOADING  %s" % title if not title.is_empty() else "LOADING")

	# Two frames: one for queue_free to run, one for the freed resources to drop
	# out of the cache before the next scene starts pulling its own in.
	await tree.process_frame
	await tree.process_frame
	# Between the rooms, with the old one gone and the new one not yet loaded.
	if prepare.is_valid():
		prepare.call()
	rig.set_progress(0.05)

	var request_error := ResourceLoader.load_threaded_request(path)
	if request_error != OK:
		_fail_transition(rig, path, "request error %d" % request_error)
		return
	var progress: Array = []
	while true:
		var status := ResourceLoader.load_threaded_get_status(path, progress)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			break
		if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			# Nothing to go back to — the old room is already gone. Leave the
			# player parked on the root: they keep head tracking and the menu
			# (a child of the player rig) still works, so another room can be picked.
			_fail_transition(rig, path, "loader status %d" % status)
			return
		if not progress.is_empty():
			# Resource loading is most of the work, but scene instantiation still
			# happens afterward on the main thread. Reserve the last ten percent so
			# the bar never claims completion before that blocking step.
			rig.set_progress(0.05 + 0.85 * float(progress[0]))
		await tree.process_frame
	rig.set_progress(0.9)
	await tree.process_frame

	var loaded := ResourceLoader.load_threaded_get(path)
	var packed := loaded as PackedScene
	if packed == null:
		_fail_transition(rig, path, "resource is not a PackedScene")
		return
	var incoming: Node = packed.instantiate()
	# Make READY observable rather than setting it and removing the rig in the
	# same frame. The carried player is still on the root and tracking throughout.
	rig.set_progress(1.0)
	await tree.process_frame
	if player != null:
		_seat_player_rig(incoming, player, keep_player)
		_parked_player = null
	# The rig has to be out of the tree BEFORE the incoming scene enters, not just
	# switched off. Its WorldEnvironment would otherwise be the one the new room
	# has to displace, and in the no-player fallback its camera holds the viewport:
	# a Camera3D claims the viewport on entry only while none is registered at all,
	# so a rig camera still sitting there — even with current = false — leaves the
	# new scene's XRCamera3D unclaimed and the view grey.
	tree.root.remove_child(rig)
	rig.queue_free()
	tree.root.add_child(incoming)
	tree.current_scene = incoming
	if player != null:
		player.enter_world()
	# Hand the curtain from the rig — which had to leave, it owns a
	# WorldEnvironment — to a panel on the player's own rig, in this same frame.
	# Otherwise the room is on screen and empty while its objects are still being
	# spawned, which is the pop-in this whole thing exists to hide.
	#
	# After enter_world(), because the panel is parented to the seated PlayerRig;
	# before scene_ready, because a listener starts the restore synchronously.
	if has_node("/root/LoadingOverlay"):
		LoadingOverlay.resume()
		LoadingOverlay.begin(&"transition", "LOADING  %s" % title, 1.0)
		LoadingOverlay.set_phase(&"transition", "RESTORING OBJECTS", 0.0)
	_installed_room_id = scene_id
	# Keep the transition claimed while listeners run. If one of them requests
	# another room it is coalesced, rather than re-entering this coroutine while
	# it is still returning from the ready signal.
	scene_ready.emit(scene_id)
	_finish_transition()


## Keep the error panel and the carried player alive. The spawn menu belongs to
## the player, so it remains available for Retry or for choosing a different room.
func _fail_transition(rig: LoadingRig, path: String, reason: String) -> void:
	push_error("[SceneManager] failed to load '%s' (%s)" % [path, reason])
	_last_load_failed = true
	_failed_loading_rig = rig
	# The rig stays up showing the error; a second panel behind it would be wrong,
	# and nothing resumed the overlay on this path.
	if has_node("/root/LoadingOverlay"):
		LoadingOverlay.end(&"transition")
	rig.show_load_error()
	_finish_transition()


func _clear_failed_loading_rig() -> void:
	if not is_instance_valid(_failed_loading_rig):
		_failed_loading_rig = null
		return
	var parent := _failed_loading_rig.get_parent()
	if parent != null:
		parent.remove_child(_failed_loading_rig)
	_failed_loading_rig.queue_free()
	_failed_loading_rig = null


func _finish_transition() -> void:
	_transitioning = false
	var next := _pending_scene_id
	_pending_scene_id = ""
	if not next.is_empty() and next != current_scene_id:
		# Authorization and platform support were checked when it was queued. In
		# particular, a client's one-call net_scene_override has already gone away.
		_begin_transition(next, is_net_client())


## Take the player out of the outgoing room and park them on the root so they
## survive the teardown. Null if the room has no rig — a probe scene, or one that
## never had one — in which case the loading rig brings its own camera.
func _take_player_rig(outgoing: Node) -> PlayerRig:
	if outgoing == null:
		return null
	var player := outgoing.get_node_or_null(PLAYER_RIG_NAME) as PlayerRig
	if player == null:
		return null
	player.leave_world()
	outgoing.remove_child(player)
	get_tree().root.add_child(player)
	return player


## Recover the player parked by a failed attempt when there is no outgoing room
## left to take it from. This is what prevents duplicate players/origins/cameras
## on the next attempt.
func _player_for_transition(outgoing: Node) -> PlayerRig:
	var player := _take_player_rig(outgoing)
	if player != null:
		_parked_player = player
	elif is_instance_valid(_parked_player):
		player = _parked_player
	else:
		_parked_player = null
	return player


## Splice the carried rig into the incoming room in place of the one the room
## authored, before any of it enters the tree — so the room's own rig never runs
## a single _ready().
##
## `keep_place` is a reload of the same room: the rig keeps the transforms it had,
## which are relative to that same room root, so the player is not moved back to
## the room's entrance.
func _seat_player_rig(incoming: Node, player: PlayerRig, keep_place := false) -> void:
	var index := -1
	var authored := incoming.get_node_or_null(PLAYER_RIG_NAME) as PlayerRig
	if authored != null:
		index = authored.get_index()
		if not keep_place:
			player.place_at(authored.transform, authored.get_node(ORIGIN_PATH).transform)
		incoming.remove_child(authored)
		authored.free()
	player.get_parent().remove_child(player)
	incoming.add_child(player)
	if index >= 0:
		incoming.move_child(player, index)


## How long the shell warm waits for the boot room's restore before it starts anyway.
const BOOT_WARM_WAIT_MSEC := 120000


## Start the bespoke shells' GLBs loading, off the main thread, so a spawn or a
## slot restore finds them (ModelWarmer.acquire) instead of a synchronous load()
## that blocked a Quest 3 for 6.9 s for the NES shell. Deferred past the first
## frames so the room is up and drawing first.
##
## The stand-ins are no longer warmed. Every one used to be built and drawn once
## here, under the loading curtain, because a cold spawn of the 3DS stand-in took
## 3.9 s — almost all of it pipeline and shader compiles that both caches threw
## away at every launch. With those caches surviving (godot-4.7.2-pipeline-cache-
## size and -shader-cache-unused-group patches), a cold stand-in spawn measured
## 19-184 ms on a Quest 3 (2026-09-30), and the warm held the curtain 2.5-7 s to
## save that. Run after the curtain instead it would only move the same hitches
## into the room at once, where a spawn pays its own only when a player asks.
func _warm_models() -> void:
	for i in 4:
		await get_tree().process_frame
	ModelWarmer.skip_stand_ins()
	# Nothing on screen is waiting on the shells: they only make FUTURE spawns
	# cheap, so the curtain does not wait for them. A restore that needs one
	# acquires it itself.
	if has_node("/root/LoadingOverlay"):
		LoadingOverlay.end(&"boot_warm")
	await _after_boot_room()
	ModelWarmer.request_shells()
	await ModelWarmer.warm_shells(self)


## Hold the shell warm until the room this process booted into has its objects.
## Started at once, the warm competed with that room's own restore for the loader
## threads (FIFO: the restore's models queued behind every shell, and a Quest has
## ONE loader thread -- worker_pool/max_threads.android 4 x the low-priority ratio
## 0.3) and for the main thread (each shell is built and drawn once), all under the
## curtain the player is waiting on: 10-13 s and +1.4 GiB of texture for six shells
## beside a 151-object restore (DevTools/perf/restore_perf_probe --boot, 2026-11-10).
## The restore requests the models it needs itself (prefetch_assets). Only a real
## boot waits: a probe or a suite on the command line never gets content-ready.
func _after_boot_room() -> void:
	var scene := get_tree().current_scene
	var booting := scene is BootScene or (scene != null and RoomCatalog.has(current_scene_id)
		and scene.scene_file_path == RoomCatalog.path_of(current_scene_id))
	if not booting:
		return
	var t0 := Time.get_ticks_msec()
	while not is_scene_content_ready(current_scene_id):
		if Time.get_ticks_msec() - t0 > BOOT_WARM_WAIT_MSEC:
			print("[SceneManager] shell warm: room '%s' not ready after %d s, warming anyway"
				% [current_scene_id, BOOT_WARM_WAIT_MSEC / 1000])
			return
		await get_tree().process_frame
	print("[SceneManager] shell warm starts after the room's restore (%d ms)" % (Time.get_ticks_msec() - t0))
