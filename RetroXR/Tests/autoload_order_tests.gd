## autoload_order_tests — the boot order that several files depend on and
## nothing checked.
##
## Godot instantiates autoloads in the order project.godot lists them, and a
## later one may reach an earlier one during its own _ready. Several files here
## say so in a comment — scene_manager.gd:79 requires LoadingOverlay to be
## declared BEFORE SceneManager, and CLAUDE.md records that Mods must come
## before AppPrefs — but nothing enforced any of it.
##
## That is not hypothetical. Getting one of these backwards has already shipped
## once, and it hid: the fifteen `has_node("/root/X")` guards that would notice
## a missing singleton degrade silently by design, because they also cover the
## legitimate case of a probe scene run without the full autoload set. So the
## symptom was a feature quietly not working rather than a crash.
##
## This reads project.godot itself rather than the live tree, so it checks what
## SHIPS. A suite runs with every autoload present, which is exactly the
## condition under which an ordering bug is invisible.
##
##   "$godot" --headless --path RetroXR res://Tests/autoload_order_tests.tscn
extends "res://Tests/test_suite.gd"

const PROJECT := "res://project.godot"

## Each pair is (earlier, later): `earlier` must be declared first, because
## `later` reaches it while starting up. The reason is recorded with each one so
## a future edit can tell a real constraint from a coincidence of the list.
const MUST_PRECEDE := [
	["ExitGuard", "XRToolsUserSettings",
		"exit_guard.gd: the LAST node out of the tree on a quit ends the process on Linux, "
		+ "so everything that saves on its way out has done it first"],
	["LoadingOverlay", "SceneManager",
		"scene_manager.gd:79 — SceneManager shows the overlay during a "
		+ "transition and resolves it at _ready"],
	["Mods", "AppPrefs",
		"a mod may register tables and defaults that AppPrefs then reads"],
	["Mods", "SceneManager",
		"a mod can add rooms, and SceneManager builds its room list at startup"],
	["Mods", "Modio",
		"the mod browser's downloader hands every file it fetches to the loader"],
	["SceneManager", "NetworkManager",
		"network_manager.gd _ready connects SceneManager.scene_changed and "
		+ "scene_content_ready behind a has_node guard; declared later, the guard "
		+ "fails and avatars quietly never rebuild on a scene change"],
	["AppPrefs", "SpatialAudioListener",
		"spatial_audio_listener.gd:51-62 — it PULLS AppPrefs.spatial_audio_sdk at "
		+ "its own _ready rather than having AppPrefs push, and says so; the push "
		+ "direction was tried and always fell through because AppPrefs ran first. "
		+ "Reordering these two would silently stop applying the player's choice"],
]


func _ready() -> void:
	suite_tag = "autoload"
	get_tree().create_timer(30.0).timeout.connect(func() -> void:
		push_error("[autoload] TIMEOUT")
		get_tree().quit(1))

	var order := _declared_order()
	_ok(not order.is_empty(), "order/project.godot declares autoloads",
		"read %d" % order.size())

	for rule: Array in MUST_PRECEDE:
		var earlier: String = rule[0]
		var later: String = rule[1]
		var why: String = rule[2]
		var name := "order/%s is declared before %s" % [earlier, later]
		var i := order.find(earlier)
		var j := order.find(later)
		if i < 0 or j < 0:
			# A renamed or removed autoload must fail loudly here rather than
			# letting the rule quietly stop applying.
			_ok(false, name, "one of them is not declared at all")
			continue
		_ok(i < j, name, why)

	# No duplicates: Godot keeps the last, so a repeated name means the earlier
	# declaration — and any ordering rule resting on it — is silently inert.
	var seen: Dictionary = {}
	var dupes: Array[String] = []
	for n: String in order:
		if seen.has(n):
			dupes.append(n)
		seen[n] = true
	_eq(dupes, [] as Array[String], "order/no autoload is declared twice")

	_finish()


## The autoload names in declaration order, read from project.godot.
##
## Parsed as text rather than through ProjectSettings, because the setting
## dictionary does not promise to preserve declaration order and order is the
## whole subject here.
func _declared_order() -> Array[String]:
	var out: Array[String] = []
	var f := FileAccess.open(PROJECT, FileAccess.READ)
	if f == null:
		return out
	var in_section := false
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line.begins_with("["):
			in_section = line == "[autoload]"
			continue
		if not in_section or line.is_empty() or line.begins_with(";"):
			continue
		var eq := line.find("=")
		if eq > 0:
			out.append(line.substr(0, eq).strip_edges())
	return out
