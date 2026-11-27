## MenuSounds — the menu's sounds, where its theme has any.
##
## The game's own themes are silent, so this node exists only under a theme
## that names sounds (ModApi.register_menu_theme, `sounds`). It hears every
## button that enters the menu, whoever built it, so no view plays anything
## itself: `press` for a button pressed, `hover` for one pointed at, and the
## menu says `page`, `open` and `close` (SpawnMenu2D).
##
## Two players, so a hover never cuts a press short. A hover is also held to
## one in HOVER_GAP: a laser swept down a list crosses a row every few frames.
class_name MenuSounds
extends Node

const HOVER_GAP_MSEC := 70

var _row: Dictionary = {}
var _menu: Control = null
var _main: AudioStreamPlayer = null
var _soft: AudioStreamPlayer = null
var _last_hover := 0
## The name last asked for, for tests (nothing is heard headless).
var last_played := ""
var wired := 0


## Null for a theme with no sounds.
static func create(menu: Control, theme_row: Dictionary) -> MenuSounds:
	if not MenuThemeAssets.has_sounds(theme_row):
		return null
	var sounds := MenuSounds.new()
	sounds.name = "MenuSounds"
	sounds._row = theme_row
	sounds._menu = menu
	return sounds


func _ready() -> void:
	var db := float(_row.get("sound_volume_db", -8.0))
	_main = _player(db)
	_soft = _player(db - 6.0)
	get_tree().node_added.connect(_on_node_added)
	for node: Node in _menu.find_children("*", "BaseButton", true, false):
		_wire(node as BaseButton)
	print("[MenuTheme] menu sounds on (%s), %.0f dB" % [", ".join((_row["sounds"] as Dictionary).keys()), db])


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)


func _player(db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = db
	add_child(p)
	return p


func _on_node_added(node: Node) -> void:
	var btn := node as BaseButton
	if btn != null and is_instance_valid(_menu) and _menu.is_ancestor_of(btn):
		_wire(btn)


func _wire(btn: BaseButton) -> void:
	# A recycled row leaves and re-enters the tree: once is enough.
	if btn.has_meta(&"menu_sounds"):
		return
	btn.set_meta(&"menu_sounds", true)
	btn.pressed.connect(play.bind("press"))
	btn.mouse_entered.connect(_hover.bind(btn))
	wired += 1


func _hover(btn: BaseButton) -> void:
	if btn.disabled:
		return
	var now := Time.get_ticks_msec()
	if now - _last_hover < HOVER_GAP_MSEC:
		return
	_last_hover = now
	play("hover")


func play(sound: String) -> void:
	var stream := MenuThemeAssets.sound(_row, sound)
	if stream == null:
		return
	last_played = sound
	var player := _soft if sound == "hover" else _main
	if player == null:
		return
	player.stream = stream
	player.play()
