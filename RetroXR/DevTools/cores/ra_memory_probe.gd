## ra_memory_probe — do achievements keep reading the core's RAM after a reset?
##
## A core may map its RAM somewhere else on a reset, or only once it has run a
## frame (PPSSPP does both), and says so with a new memory map. This plays the
## RetroAchievements server itself, so NOTHING leaves the machine, and reads two
## words of RAM back through the game's rich presence: the same before and after
## every reset, or the achievements are reading the wrong memory (or crash).
##
## Needs a real core and a real game, so it is a probe. Windowed. --root is a
## THROWAWAY data root, as ds_boot_probe's:
##
##   "$godot" --path RetroXR --resolution 320x240 --position 20,20 \
##     res://DevTools/cores/ra_memory_probe.tscn -- --root=C:/tmp/psproot \
##     --core=ppsspp --rom=<x.iso> --console=41 --addr=804000,900000 [--resets=6]
extends Node

var root_dir := ""
var core := ""
var rom := ""
var console := 41
var addrs: PackedStringArray = ["804000", "900000"]
var resets := 6

var _ra: Object = null
var _lib: Node = null
var _loaded := ""
var _fails := 0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--root="):
			root_dir = arg.trim_prefix("--root=")
		elif arg.begins_with("--core="):
			core = arg.trim_prefix("--core=")
		elif arg.begins_with("--rom="):
			rom = arg.trim_prefix("--rom=")
		elif arg.begins_with("--console="):
			console = int(arg.trim_prefix("--console="))
		elif arg.begins_with("--addr="):
			addrs = arg.trim_prefix("--addr=").split(",", false)
		elif arg.begins_with("--resets="):
			resets = int(arg.trim_prefix("--resets="))
	if root_dir.is_empty() or core.is_empty() or rom.is_empty():
		print("[raprobe] SKIP: pass --root= --core= --rom=")
		get_tree().quit(2)
		return
	get_tree().create_timer(90.0).timeout.connect(func() -> void:
		print("[raprobe] TIMEOUT")
		get_tree().quit(1))
	await _run()


func _run() -> void:
	_ra = Engine.get_singleton("RetroAchievements")
	# The app's own bridge would send these to the real server.
	for c: Dictionary in _ra.get_signal_connection_list("ra_http_request"):
		_ra.disconnect("ra_http_request", c["callable"])
	_ra.connect("ra_http_request", _serve)
	_ra.connect("ra_game_loaded", func(ok: bool, _id: int, title: String, _badge: String, _n: int, _u: int, why: String) -> void:
		_loaded = "ok" if ok else "refused"
		print("[raprobe] game loaded: %s %s%s" % [ok, title, why]))
	_ra.SetEnabled(true)
	_ra.LoginWithToken("probe", "probe")
	await get_tree().create_timer(0.5).timeout
	_lib = ClassDB.instantiate("Libretro") as Node
	add_child(_lib)
	print("[raprobe] signed in %s, session %s" % [_ra.IsLoggedIn(), _lib.RaClaimSession(console)])
	_lib.StartContent(root_dir, core, rom)
	await get_tree().create_timer(10.0).timeout
	_check(_loaded == "ok", "the game's achievements load (%s)" % _loaded)
	var before: String = _ra.GetRichPresence()
	print("[raprobe] RAM before: %s" % before)
	_check(before.begins_with("RAM ") and not before.contains(" 0"), "RAM reads as something")
	for i: int in resets:
		_lib.RequestReset()
		await get_tree().create_timer(3.0).timeout
		var after: String = _ra.GetRichPresence()
		_check(after == before and not after.is_empty(), "reset %d: %s" % [i + 1, after])
	print("[raprobe] %d failed" % _fails)
	_lib.StopContent()
	await get_tree().create_timer(2.0).timeout
	get_tree().quit(1 if _fails > 0 else 0)


func _check(ok: bool, what: String) -> void:
	print("[raprobe] %s %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _serve(id: int, _url: String, post: String, _type: String) -> void:
	var what := post.get_slice("r=", 1).get_slice("&", 0)
	var reply: Dictionary = {"Success": true}
	match what:
		"login2":
			reply.merge({"User": "probe", "Token": "probe", "Score": 0, "SoftcoreScore": 0, "Messages": 0})
		"gameid":
			reply["GameID"] = 1
		"achievementsets":
			var shown := PackedStringArray()
			for a: String in addrs:
				shown.append("@Word(0xX%s)" % a)
			reply.merge({"GameId": 1, "Title": "Probe", "ConsoleId": console, "ImageIconUrl": "http://localhost/1.png",
				"RichPresenceGameId": 1, "RichPresencePatch": "Format:Word\nFormatType=UNSIGNED\n\nDisplay:\nRAM %s\n" % " ".join(shown),
				"Sets": [{"AchievementSetId": 1, "GameId": 1, "Title": "Probe", "Type": "core",
					"ImageIconUrl": "http://localhost/1.png", "Achievements": [], "Leaderboards": []}]})
		"startsession":
			reply.merge({"Unlocks": [], "HardcoreUnlocks": [], "ServerNow": int(Time.get_unix_time_from_system())})
	print("[raprobe] server: %s" % what)
	_ra.HttpResponse.call_deferred(id, 200, JSON.stringify(reply))
