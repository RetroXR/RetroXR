## CartBodyPictures — keeps a hold card's body tiles showing what SPAWN would give.
##
## Each CartBodyTile is one body (`body_region`, "" for Auto). This builds the
## cartridge each stands for, in the shell chosen so far, and when the shell
## changes (a swatch, a slider of the mixer) paints the cartridges already built
## (RetroCartridge.reshell) and has each tile draw once more. A shell that brings
## ANOTHER body (a Game Boy Color swatch, on the tile left on Auto) gets a new
## cartridge built for that tile. So the row is the answer to "what will I get":
## a body that takes no color (a mod's that named no shell plastic) stays as it
## is while the others turn.
##
## Building is the baker's (MenuThumbBaker.build_medium, as a press spawns one;
## stand_for_picture), one cartridge at a time, the chosen body first. Whether
## anything may be built at all is asked BEFORE this is made (wanted()): on a
## headset nothing is built in front of the player unless they asked for that,
## and the card keeps its chips.
##
## A child of the VIEW, not of the card's rows: the rows are freed the moment the
## card closes, and a node freed while one of its own awaits is out (a build)
## cannot be resumed, which the engine reports as an error. It outlives its
## tiles by as long as that await takes, checks after each one that they are
## still there, and frees itself when they are not.
class_name CartBodyPictures
extends Node

var _baker: MenuThumbBaker = null
var _systemid := ""
var _rom_path := ""
var _label := ""
var _tiles: Array[CartBodyTile] = []
var _regions: PackedStringArray = []
var _models: PackedStringArray = []
var _shell := {"shell_preset": "", "shell_color": "", "shell_flake": false}
var _queued := false
var _working := false
var _again := false
var _closed := false

## A test's switch: 1 builds pictures where they would not be (headless, where
## the dummy renderer draws nothing but everything else is real), 0 never.
static var forced := -1


## Whether a hold card shows pictures of its bodies: Live 3D tiles are on, there
## is a renderer, and a thing may be built now (MenuThumbBaker.may_build_now).
static func wanted(baker: MenuThumbBaker) -> bool:
	if baker == null:
		return false
	if forced >= 0:
		return forced == 1
	return MenuThumbBaker.enabled() and baker.may_build_now()


func setup(baker: MenuThumbBaker, systemid: String, rom_path: String, label: String) -> void:
	_baker = baker
	_systemid = systemid
	_rom_path = rom_path
	_label = label
	name = "BodyPictures"


func add(tile: CartBodyTile, body_region: String) -> void:
	if _tiles.is_empty():
		tile.tree_exited.connect(_on_card_closed)
	_tiles.append(tile)
	_regions.append(body_region)
	_models.append("")
	_queue()


## The shell chosen on the card changed: show it on every body.
func set_shell(preset: String, color: String, flake: bool) -> void:
	_shell = {"shell_preset": preset, "shell_color": color, "shell_flake": flake}
	_queue()


## The cartridge a tile shows, for a test or a probe to read. Null until built.
func cartridge_of(body_region: String) -> RetroCartridge:
	var i := _regions.find(body_region)
	return (_tiles[i].thing() as RetroCartridge) if i >= 0 else null


## Nothing queued and nothing being built.
func settled() -> bool:
	return not _queued and not _working


## The card's rows have gone: nothing more to show. Freed now, or by the build
## in flight when it comes back.
func _on_card_closed() -> void:
	_closed = true
	if not _working:
		queue_free()


## Once a frame at most, however many times the sliders moved in it.
func _queue() -> void:
	if _closed:
		return
	if _working:
		_again = true
		return
	if _queued:
		return
	_queued = true
	_sync.call_deferred()


func _sync() -> void:
	_queued = false
	if _closed or not is_inside_tree():
		return
	_working = true
	# The chosen body first: it is the one being looked at.
	var order: Array[int] = []
	for i in _tiles.size():
		if _tiles[i].button_pressed:
			order.push_front(i)
		else:
			order.append(i)
	for i: int in order:
		var tile := _tiles[i]
		if not is_instance_valid(tile):
			continue
		var cart := tile.thing() as RetroCartridge
		if cart != null and cart.reshell(StringName(str(_shell["shell_preset"])),
				str(_shell["shell_color"]), bool(_shell["shell_flake"])):
			tile.redraw()
			continue
		# None yet, or this shell brings another body: a new cartridge.
		var options := _shell.duplicate()
		options["body_region"] = _regions[i]
		var t0 := Time.get_ticks_msec()
		var built := await _baker.build_medium(_systemid, _rom_path, _label, options)
		if not _still_here(tile):
			if is_instance_valid(built):
				built.free()
			_leave()
			return
		if built == null:
			push_warning("[Menu] body picture: nothing built for %s body '%s'" % [_systemid, _regions[i]])
			continue
		var stage := tile.stage()
		if stage == null or not await _baker.stand_for_picture(built, stage):
			if is_instance_valid(built) and not built.is_inside_tree():
				built.free()
			if not _still_here(tile):
				_leave()
				return
			continue
		if not _still_here(tile):
			_leave()
			return
		tile.show_thing(built, MenuThumbBaker.medium_kind(built))
		var model := RetroCartridge.body_model_for(_systemid, _rom_path, _regions[i],
			built.shell_preset, built.fallback_market)
		print("[Menu] body picture: %s '%s' is %s, built in %d ms%s" % [_systemid,
			_regions[i] if not _regions[i].is_empty() else "auto",
			model.get_file() if not model.is_empty() else "a plain box", Time.get_ticks_msec() - t0,
			"" if _models[i].is_empty() else " (the shell brought another body)"])
		_models[i] = model if not model.is_empty() else "-"
	_working = false
	if _again:
		_again = false
		_queue()


func _still_here(tile: CartBodyTile) -> bool:
	return not _closed and is_instance_valid(tile) and tile.is_inside_tree()


## The card closed while a cartridge was being built for it.
func _leave() -> void:
	_working = false
	print("[Menu] body pictures: the card closed mid-build, %s %s put away" % [_systemid, _rom_path.get_file()])
	queue_free()
