## MenuThumbBaker — a picture of the thing itself for a tile: the game's case
## with its cover, or its cartridge or disc with its label, as it will spawn.
##
## A LIVE 3D view a tile would be a SubViewport a tile inside the menu's own
## 2200 x 1800 one, redrawn every frame: nothing a Quest can afford, for a
## picture that never changes. So the picture is BAKED: the real object is
## built once in a small world of its own, drawn once into a 256 px target,
## kept as a PNG in user://menu_thumbs/, and freed. From then on a tile costs
## what a flat cover costs, on this launch and every later one.
##
## What keeps that cheap on a headset's CPU and GPU:
##   - one target, one camera, one light, made once. It draws only on the frame
##     a bake asks for (UPDATE_ONCE): idle, it costs nothing a frame.
##   - one bake at a time, with a rest between bakes (longer on a Quest), and
##     none while the list is being scrolled: building an object is a spawn's
##     worth of main-thread work and is never stacked on a busy frame.
##   - only what is on screen is ever queued: scrolling on drops the rest.
##   - the picture comes back from the GPU without stalling the frame where the
##     renderer can do that (checked against the stalling way once a run), is
##     encoded off the main thread, and a saved one is decoded off it too, with
##     its upload rationed to a frame (one on a Quest).
##   - what is baked is remembered by a key that changes when the art, the ROM
##     or the mods do, so nothing is baked twice and nothing stale is shown.
##
## Until a picture exists the tile shows its flat art; a tile never waits.
##
##   var tex := baker.get_or_request("psx", path, "Air Combat", true)   # or null
##   baker.baked.connect(func(rom_path): ...)                            # rebind
##
## With GRAPHICS > Live 3D on Tiles off (AppPrefs.menu_live_3d) nothing is
## built, drawn or read, and tiles show their flat art.
class_name MenuThumbBaker
extends Node

## A picture for this ROM is ready: bind its tile again.
signal baked(rom_path: String)
## The things put off in front of the player have been built (prebuild is done):
## a tile that asked and was put off asks again now, and gets its copy.
signal put_off_done()

## Who takes the THING once its picture is taken, instead of it being freed:
## func(job: Dictionary, thing: Node3D) -> bool, true when it has been taken
## (MenuTileStage stands it in front of its tile). Building it is the cost of a
## bake, so a thing wanted for both is built once.
var _takers: Array[Callable] = []

## Builds what a spawn token gives without placing it: func(token) -> Node3D,
## awaited (SpawnMenuController.build_for_picture). Without it no token has a picture.
var token_builder: Callable = Callable()

## Bump when what a picture LOOKS like changes (the angle, the light, the size),
## so every saved one is baked again.
const VERSION := 28                 # 28: a game's case shows its discs
const SIZE := 256
const DIR := "user://menu_thumbs"
## Every live baker, for OPTIONS > Storage to tell when it cleared the pictures.
const GROUP := &"menu_thumb_bakers"
const FOV := 26.0

# Loaded on first use, never preloaded: these scenes reach the menu's own
# scripts through the objects' option panels, and a preload here is a cycle
# (umd_disc.tscn failed to parse with one).
const CART_SCENE := "res://Scenes/Objects/media/cartridge.tscn"
const EXPANSION_SCENE := "res://Scenes/Objects/expansion.tscn"
const DISC_SCENE := "res://Scenes/Objects/media/disc.tscn"
const UMD_DISC_SCENE := "res://Scenes/Objects/media/umd_disc.tscn"
const V_DISC_SCENE := "res://Scenes/Objects/media/v_disc.tscn"
const GAME_CASE_SCENE := "res://Scenes/Objects/media/game_case.tscn"

## The kind of a cartridge that is pictured connector end up.
const CARTRIDGE_DOWN := "cartridge_down"

## From where each kind of thing is looked at, as a direction out of its middle
## in its own frame (a label faces +Z; a disc lies label up).
const VIEW_FROM := {
	"cartridge": Vector3(0.42, 0.30, 1.0),
	# One whose label reads with its top at the connector end (an Atari 2600's), seen with
	# that end up: the label upright, and the end label under it (medium_kind).
	CARTRIDGE_DOWN: Vector3(-0.42, 0.30, 1.0),
	"disc": Vector3(0.30, 1.0, 0.55),
	"case": Vector3(0.42, 0.26, 1.0),
	# Anything else the menu spawns: its front is +Z, seen from a little above.
	"thing": Vector3(0.55, 0.42, 1.0),
	# A cable's ends, stood up side by side (pose_cable): nearly head on.
	"cable": Vector3(0.28, 0.22, 1.0),
}

var _viewport: SubViewport = null
var _env: Environment = null
var _sun: DirectionalLight3D = null
## A picture whose drawn part is darker than this, on average, is taken again
## with as much more light as brings it to DARK_TARGET.
## A dark tile is about 0.14 itself: a thing no brighter than that is not seen
## against it, so anything under 0.27 is lifted.
const DARK_BELOW := 0.27
## How bright such a picture is lit to, and the most light it is given.
## Under this, in ordinary light, a pixel's hue is rounding and not color.
const HUELESS_BELOW := 0.07
const DARK_TARGET := 0.36
const DARK_MOST := 24.0
var _camera: Camera3D = null
var _stage: Node3D = null

## Waiting to be baked, oldest first: {key, rom_path, systemid, label, as_case}.
var _queue: Array[Dictionary] = []
var _queued: Dictionary = {}
var _busy := false
var _next_at_msec := 0
var _quiet_until_msec := 0

## key -> Texture2D, most recently used last.
var _textures: Dictionary = {}
## key -> true: tried and failed this run; not tried again.
var _failed: Dictionary = {}
## rom path -> key, so a bind does not stat the art files on every scroll step.
var _keys: Dictionary = {}
## Saved pictures being decoded off the main thread, and those decoded and
## waiting for their upload: [key, rom_path, Image].
var _loading: Dictionary = {}
var _decoded: Array = []
var _decoded_lock := Mutex.new()

## -1 until the first bake has checked it; then whether the renderer's
## non-stalling read gives the same pixels as the stalling one.
var _stats := {"baked": 0, "loaded": 0, "build_ms": 0.0, "draw_ms": 0.0, "worst_ms": 0.0, "skipped": 0}
## What each KIND of thing has cost to build so far: class -> [bakes, bakes over budget].
## A class is the kind, the system and whether it has label art, because those
## decide the cost: an unscraped cartridge paints a label of its own and reads
## it back, which is fifty milliseconds a cartridge on a desktop.
var _costs: Dictionary = {}
## Main-thread milliseconds the last read of a picture took.
var _read_ms := 0.0


## Pictures are made only for LIVE 3D tiles (AppPrefs.menu_live_3d), as what a
## tile shows until its thing stands there and where it cannot. With that off a
## tile shows its flat art, the label or the cover, and nothing is built.
static func enabled() -> bool:
	# The dummy renderer hands back a correctly sized BLANK image.
	return AppPrefs.menu_live_3d and DisplayServer.get_name() != "headless"


static func _on_quest() -> bool:
	return OS.get_name() == "Android"


## Milliseconds of rest after a bake. A Quest's frame is 11 ms and a bake's
## build is several of them: far enough apart that it is a blink, not a stutter.
## Between one copy's hand-over and the next job.
const COPY_REST_MSEC := 50


static func rest_msec() -> int:
	return 900 if _on_quest() else 120


## Main-thread milliseconds a bake's build may cost before its kind is called
## slow. A Quest's frame is 11 ms: more than two of them is a stutter.
static func slow_msec() -> float:
	return 24.0 if _on_quest() else 30.0


## Pictures kept in memory (256 x 256 RGBA: a quarter megabyte each).
static func keep_count() -> int:
	# The ship step writes every picture at its end: none may be let go before.
	if shipping:
		return 100000
	return 96 if _on_quest() else 320


func _ready() -> void:
	add_to_group(GROUP)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	set_process(false)
	_list_saved()
	# A desk run that behaves as a headset does (built only behind a curtain).
	if OS.get_environment("XENU_CURTAIN_ONLY") == "1":
		curtain_only = 1
	var mods := get_node_or_null(^"/root/Mods")
	if mods != null:
		for sig: StringName in [&"mods_ready", &"mods_changed", &"mods_applied"]:
			if mods.has_signal(sig) and not mods.is_connected(sig, _mods_changed):
				mods.connect(sig, _mods_changed)
	trim_twins.call_deferred()


## The most copies this machine keeps (the player's, OPTIONS > Storage).
static func twins_most() -> int:
	return clampi(AppPrefs.tile_copies_kept, AppPrefs.TILE_COPIES_LEAST, AppPrefs.TILE_COPIES_MOST)


## Keep this machine's copies to twins_most(), the oldest written going first;
## on a worker, since a folder of hundreds is listed and dated. `then` is called
## on the main thread with how many went. At launch, and when the player lowers
## the number.
static func trim_twins(then: Callable = Callable()) -> void:
	var dir := ProjectSettings.globalize_path(TWIN_DIR)
	var most := twins_most()
	BackgroundTask.start(func() -> void:
		var files: Array = []
		for f: String in DirAccess.get_files_at(dir):
			if f.ends_with(".scn"):
				files.append([FileAccess.get_modified_time(dir.path_join(f)), f])
		var gone := maxi(files.size() - most, 0)
		if gone > 0:
			files.sort()
			for i in gone:
				DirAccess.remove_absolute(dir.path_join(str(files[i][1])))
			print("[Thumbs] %d of %d copies kept, the %d oldest deleted" % [most, files.size(), gone])
		if then.is_valid():
			then.call_deferred(gone),
		false, "menu copies trim")


## Delete every copy this machine saved, and the meshes they share (OPTIONS >
## Storage > Clear saved 3D tiles); the shipped copies are the game's and stay.
## A tile on screen keeps what it stands; each is built and saved again the next
## time its tile asks. On a worker; `then` gets how many copies went, on the
## main thread.
static func clear_twins(then: Callable = Callable()) -> void:
	var dir := ProjectSettings.globalize_path(TWIN_DIR)
	BackgroundTask.start(func() -> void:
		var gone := 0
		var failed := 0
		if DirAccess.dir_exists_absolute(dir):
			for f: String in DirAccess.get_files_at(dir):
				if DirAccess.remove_absolute(dir.path_join(f)) != OK:
					failed += 1
				elif f.ends_with(".scn"):
					gone += 1
		var parts := MenuTwinParts.clear()
		print("[Thumbs] saved 3D tiles cleared: %d copies and %d shared meshes deleted%s" % [gone, parts,
			"" if failed == 0 else ", %d files would not delete" % failed])
		if then.is_valid():
			then.call_deferred(gone),
		false, "menu copies clear")


## The baked picture for a game, or null: then it has been queued (or its saved
## picture is being read) and `baked` will say when to ask again. `as_case`
## asks for the game in its case rather than the bare cartridge or disc.
func get_or_request(systemid: String, rom_path: String, label: String, as_case: bool) -> Texture2D:
	if rom_path.is_empty() or not enabled():
		return null
	var key := _key_for(systemid, rom_path, as_case)
	if _textures.has(key):
		# Used: move to the young end.
		var tex: Texture2D = _textures[key]
		_textures.erase(key)
		_textures[key] = tex
		return tex
	if _failed.has(key) or _put_off(key) or _queued.has(key) or _loading.has(key):
		return null
	var file := DIR.path_join(key + ".png")
	if _is_saved(key):
		_load_saved(key, rom_path, file)
		return null
	_queued[key] = true
	_queue.append({"key": key, "rom_path": rom_path, "systemid": systemid, "label": label,
		"as_case": as_case})
	set_process(true)
	return null


## Pictures of the things the game ships, made ahead of time and shipped with
## it (DevTools/room/menu_look_probe --pictures --ship). A bed or a television
## is 150 to 400 ms of the main thread to build on a desktop, the same freeze a
## real spawn has: nothing a headset should pay for a picture that is the same
## on every machine. So only what the game does NOT ship (a mod's things) is
## ever built here for its picture.
const SHIPPED_DIR := "res://Textures/menu_thumbs"

## token -> its shipped picture, or null where there is none (looked for once).
var _shipped: Dictionary = {}


## The file a token's shipped picture is kept under: its own name where that is
## a file name, and a few characters of its hash so two tokens never share one.
static func shipped_name(token: String) -> String:
	var plain := ""
	for ch: String in token.to_lower():
		plain += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	return "%s_%s.webp" % [plain.left(48), token.md5_text().left(6)]


## The shipped picture, read on a loader thread: null until it is in, and
## `baked` says "token:<token>" when it is. Loading them here, on this thread,
## was a millisecond a tile on a desk and four on a Quest, a page of tiles all
## in the frame the page opened.
func _shipped_picture(token: String) -> Texture2D:
	if _shipped.has(token):
		return _shipped[token]
	if _shipped_reading.has(token):
		return null
	var path := SHIPPED_DIR.path_join(shipped_name(token))
	if not ResourceLoader.exists(path) or ResourceLoader.load_threaded_request(path, "Texture2D") != OK:
		_shipped[token] = null
		return null
	_shipped_reading[token] = path
	set_process(true)
	return null


## token -> path, for shipped pictures on a loader thread.
var _shipped_reading: Dictionary = {}


## The shipped pictures that are in, a few a frame, and their tiles told.
func _take_shipped(limit: int) -> void:
	for token: String in _shipped_reading.keys():
		if limit <= 0:
			return
		var path: String = _shipped_reading[token]
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_shipped_reading.erase(token)
		_shipped[token] = ResourceLoader.load_threaded_get(path) as Texture2D
		limit -= 1
		baked.emit("token:" + token)


## The picture of what a spawn token gives (a chair, a pad, a power cord): the
## one shipped with the game, else one baked here, else null: then it is queued
## and `baked` will say "token:<token>".
func get_or_request_token(token: String, bake_shipped := false) -> Texture2D:
	if token.is_empty():
		return null
	if not bake_shipped:
		# The picture a running mod ships of it, in the look the mods give it.
		var baked_by_mod := str(mod_copy_of(token).get("picture", ""))
		if not baked_by_mod.is_empty():
			return _mod_picture(token, baked_by_mod)
		# A thing a running mod may change shows its own picture once one is made
		# here, and the shipped one until then (asked for below, as any other).
		var touched := needs_own_build(token)
		if not touched or not _is_saved(_token_key(token)):
			var shipped := _shipped_picture(token)
			if shipped != null:
				if touched:
					_ask_own_picture(token)
				return shipped
			if _shipped_reading.has(token):
				return null
	if not enabled() or not token_builder.is_valid():
		return null
	var key := _token_key(token)
	if _textures.has(key):
		return _textures[key]
	if _failed.has(key) or _put_off(key) or _queued.has(key) or _loading.has(key):
		return null
	var file := DIR.path_join(key + ".png")
	# The ship step builds every thing for real, a picture saved here or not.
	if _is_saved(key) and not shipping:
		_load_saved(key, "token:" + token, file)
		return null
	_queued[key] = true
	_enqueue({"key": key, "rom_path": "token:" + token, "systemid": "", "label": "",
		"as_case": false, "token": token})
	set_process(true)
	return null


## A picture a mod ships (ModPreviews): WebP bytes in its pack, decoded off this
## thread as a saved one is; null until it is in.
func _mod_picture(token: String, file: String) -> Texture2D:
	var key := "mod:" + file
	if _textures.has(key):
		return _textures[key]
	if _loading.has(key) or _failed.has(key):
		return null
	_loading[key] = true
	set_process(true)
	BackgroundTask.start(func() -> void:
		var img := Image.new()
		if img.load_webp_from_buffer(FileAccess.get_file_as_bytes(file)) != OK:
			img = null
		MediaArtCache.compress_flat(img)
		_decoded_lock.lock()
		_decoded.append([key, "token:" + token, img])
		_decoded_lock.unlock(), false, "menu mod picture read")
	return null


## A picture of `token`'s thing made here, in the running mods' look, while its
## shipped one stands in (once: a picture asked for, wanted or failed is not asked again).
func _ask_own_picture(token: String) -> void:
	if not enabled() or not token_builder.is_valid():
		return
	var key := _token_key(token)
	if _textures.has(key) or _failed.has(key) or _put_off(key) or _queued.has(key) or _loading.has(key):
		return
	print("[Thumbs] %s: the shipped picture stands in until one in the mods' look is made" % token)
	_queued[key] = true
	_enqueue({"key": key, "rom_path": "token:" + token, "systemid": "", "label": "",
		"as_case": false, "token": token})
	set_process(true)


## Tokens whose things are wanted NOW (a tile just turned to its next color):
## made before anything else waiting. A page still filling its tiles had the
## turned one wait at the back of the line, standing still until every other
## tile on the page had been built.
var _urgent: Dictionary = {}


func hurry(token: String) -> void:
	_urgent[token] = true
	var front: Array[Dictionary] = []
	var rest: Array[Dictionary] = []
	for job: Dictionary in _queue:
		if str(job.get("token", "")) == token:
			front.append(job)
		else:
			rest.append(job)
	if not front.is_empty():
		_queue = front + rest
	# No rest before it either.
	_next_at_msec = 0
	set_process(true)


func _enqueue(job: Dictionary) -> void:
	if _urgent.has(str(job.get("token", ""))):
		_queue.push_front(job)
		_next_at_msec = 0
	else:
		_queue.append(job)


func _token_key(token: String) -> String:
	_refresh_touch()
	# The region is in the key: a key kept from before the outlet region changed was
	# the old region's (a UK tile took a Japanese strip's copy).
	var stamp := _touch_stamp + "|" + AppPrefs.mains_region
	if _keys_stamp != stamp:
		_keys_stamp = stamp
		_keys.clear()
	if not _keys.has("token:" + token):
		# A thing the game ships is keyed by the mods that change it, and no others. One it has no
		# record of (a mod's own console, a model only a mod's page shows) is keyed by the mods
		# that COULD change it (could_touch), not by every running mod as it was: keyed by all
		# of them, one mod installed or updated threw away the copy of every such thing, and each
		# was built for real again, on this thread, the next time its page was opened (a console:
		# one frame of 216 ms; 297 mods running, none shipping a copy; 2026-12-05).
		_read_manifest()
		var known := _manifest.has(token) or not ModPreviews.row_of(token).is_empty()
		var mods := mods_touching(token) if known else could_touch(token)
		# One of the player's own media (MediaTokens) is its FILE: a cover changed
		# beside an album, or a tape recorded over, is another picture.
		var medium := MediaTokens.parse(token)
		var changed := str(FileAccess.get_modified_time(str(medium[1]))) if not medium.is_empty() else ""
		# A book's picture made before 2026-12-06 may be of its "Loading page"
		# cover (taken before the cover was in): another key, so it is made again.
		if not medium.is_empty() and str(medium[0]) == MediaTokens.BOOK:
			changed += "|cover"
		_keys["token:" + token] = "\n".join(PackedStringArray([str(VERSION), "token", token,
			",".join(mods), AppPrefs.mains_region, changed])).md5_text()
	return _keys["token:" + token]


var _keys_stamp := "-"


## Ask for the thing itself, with no picture taken (its picture is already
## saved): it is built as a bake builds it and offered to `taker`.
func add_taker(taker: Callable) -> void:
	if not _takers.has(taker):
		_takers.append(taker)


func remove_taker(taker: Callable) -> void:
	_takers.erase(taker)


## The same for a spawn token's thing (a console, a pad, a cable): built as a
## press would build it, for a tile's box. Nothing for a kind no picture is
## made of.
func request_token_thing(token: String) -> void:
	if token.is_empty() or not enabled() or _takers.is_empty() or not token_builder.is_valid():
		return
	var key := "thing:" + _token_key(token)
	if _failed.has(key) or _put_off(key) or _queued.has(key):
		return
	_queued[key] = true
	_enqueue({"key": key, "rom_path": "token:" + token, "systemid": "", "label": "",
		"as_case": false, "token": token, "only_thing": true})
	set_process(true)


func request_thing(systemid: String, rom_path: String, label: String, as_case: bool) -> void:
	if rom_path.is_empty() or not enabled() or _takers.is_empty():
		return
	var key := _key_for(systemid, rom_path, as_case)
	if _failed.has(key) or _put_off(key) or _put_off("thing:" + key) or _queued.has(key) or _queued.has("thing:" + key):
		return
	_queued["thing:" + key] = true
	_queue.append({"key": "thing:" + key, "rom_path": rom_path, "systemid": systemid,
		"label": label, "as_case": as_case, "only_thing": true})
	set_process(true)


## What this machine has saved of the menu's tiles: the flat pictures it made
## (`pictures`) and the 3D copies (`copies`), each {count, bytes}. Lists two
## folders of hundreds of files: call it off the main thread.
static func saved_sizes() -> Dictionary:
	var out := {"pictures": {"count": 0, "bytes": 0}, "copies": {"count": 0, "bytes": 0}}
	for pair: Array in [[DIR, "pictures", "png"], [TWIN_DIR, "copies", ""], [MenuTwinParts.dir, "copies", ""]]:
		var dir := ProjectSettings.globalize_path(str(pair[0]))
		if not DirAccess.dir_exists_absolute(dir):
			continue
		var row: Dictionary = out[pair[1]]
		for f: String in DirAccess.get_files_at(dir):
			if not str(pair[2]).is_empty() and f.get_extension() != str(pair[2]):
				continue
			# The static size: an open a file was seconds over thousands (StorageCaches._size_of).
			var size := FileAccess.get_size(dir.path_join(f))
			if size < 0:
				continue
			row["bytes"] = int(row["bytes"]) + size
			# A copy is its .scn; whatever else is beside it (a picture, a note) is its weight, not another copy.
			if str(pair[1]) == "pictures" or f.ends_with(".scn"):
				row["count"] = int(row["count"]) + 1
	return out


## Is this game's thing being made right now (asked for, and not yet handed to
## a tile)? Not one put off to a loading curtain, nor one that failed: those are
## not coming while the player looks. For the tile's "being made" mark.
func is_making_thing(systemid: String, rom_path: String, as_case: bool) -> bool:
	if rom_path.is_empty():
		return false
	var key := _key_for(systemid, rom_path, as_case)
	return _queued.has("thing:" + key) or _queued.has(key)


## The same for a spawn token's thing.
func is_making_token(token: String) -> bool:
	return not token.is_empty() and _queued.has("thing:" + _token_key(token))


## Only these ROMs are on screen now: stop waiting on any other.
func keep_only(rom_paths: Array) -> void:
	if _queue.is_empty():
		return
	var kept: Array[Dictionary] = []
	for job: Dictionary in _queue:
		if rom_paths.has(job["rom_path"]):
			kept.append(job)
		else:
			_queued.erase(job["key"])
	if kept.size() != _queue.size():
		_queue = kept


## The list is moving: bake nothing until it has been still a moment.
func note_scroll() -> void:
	_quiet_until_msec = Time.get_ticks_msec() + 350


## A game's art changed (it was scraped): its picture is to be made again.
## By the ROM's file name, which is all a scrape knows it by.
func forget(rom_name: String) -> void:
	var file := rom_name.get_file()
	for memo: String in _keys.keys():
		if memo.get_slice("|", 0).get_file() == file:
			_keys.erase(memo)


## How many bakes and reads this run, and the mean milliseconds a bake took.
func stats() -> Dictionary:
	var n := maxi(1, int(_stats["baked"]))
	return {"baked": _stats["baked"], "loaded": _stats["loaded"],
		"build_ms": float(_stats["build_ms"]) / n, "draw_ms": float(_stats["draw_ms"]) / n,
		"worst_ms": _stats["worst_ms"], "skipped": _stats["skipped"],
		"waiting": _queue.size()}


# ── Keys ──────────────────────────────────────────────────────────────────────

## What a picture depends on, as a file name: the ROM, the kind of thing, the
## art files' times, the mods loaded (a mod can redress a cartridge), VERSION.
func _key_for(systemid: String, rom_path: String, as_case: bool) -> String:
	var memo := "%s|%s" % [rom_path, as_case]
	if _keys.has(memo):
		return _keys[memo]
	var parts := PackedStringArray([str(VERSION), systemid, rom_path, str(as_case),
		str(FileAccess.get_modified_time(rom_path)), ",".join(Mods.fingerprint())])
	for kind: String in ["label", "box", "box_front", "box_back", "box_side"]:
		var art := ScrapedArtCache.resolve(systemid, rom_path, kind)
		parts.append("%s:%d" % [art.get_file(), FileAccess.get_modified_time(art) if not art.is_empty() else 0])
	# A floppy with no label scan wears the game's wheel (its logo) on its label (RetroCartridge._apply_label_art):
	# one taken before the wheel was in is not this floppy. Floppies only, so no other game's key moves.
	var medium := MediaForm.kind_for(systemid, rom_path)
	if medium in [MediaForm.KIND_FLOPPY, MediaForm.KIND_FLOPPY_525, MediaForm.KIND_FLOPPY_3]:
		var wheel := ScrapedArtCache.resolve(systemid, rom_path, "wheel")
		parts.append("wheel:%s:%d" % [wheel.get_file(), FileAccess.get_modified_time(wheel) if not wheel.is_empty() else 0])
	# A dump that is a unit (a Super Game Boy) is pictured in its market's shell
	# (ExpansionCatalog.variant_for_rom): that is in the key, so a copy made in
	# another shell is not taken for it. Only a Super NES dump can be such a unit,
	# its header read once (the key is remembered), and a game's key is unchanged.
	# A Pico book wears its Storyware pictures (PicoStoryware): a copy made before they were there, or of other ones,
	# is not this book.
	if systemid == PicoStoryware.SYSTEMID:
		var pictures := PicoStoryware.page_art_files(rom_path)
		for n: int in pictures:
			parts.append("storyware%d:%s:%d" % [n, str(pictures[n]).get_file(), FileAccess.get_modified_time(pictures[n])])
	# Pictured the other way up since its new body, so a picture of the old one is not it.
	if not as_case and RetroCartridge.label_reads_down(systemid):
		parts.append(CARTRIDGE_DOWN)
	if systemid == SnesCartShell.SYSTEMID:
		var adapter := ExpansionCatalog.adapter_for_rom(rom_path)
		var shell := ExpansionCatalog.variant_for_rom(adapter, rom_path) if not adapter.is_empty() else ""
		if not shell.is_empty():
			parts.append("shell:" + shell)
	# A computer's game is a cartridge, a tape or a disk by its file (MediaForm): the
	# medium and its body are in the key, so a copy made in another body (a C64 tape
	# in the 5.25-inch disk's jacket, before ModCartShells took kinds) is not this one.
	if not as_case and MediaForm.has_rows(systemid):
		parts.append("medium:%s:%s" % [MediaForm.kind_for(systemid, rom_path),
			RetroCartridge.body_model_for(systemid, rom_path, "", &"")])
	var key := "\n".join(parts).md5_text()
	_keys[memo] = key
	return key


# ── Saved pictures ────────────────────────────────────────────────────────────

## ── Which pictures are saved ─────────────────────────────────────────────────
##
## Asked of a list, not of the disk: FileAccess.file_exists was 0.13-0.17 ms a call
## on a desk (4,700 files in the folder, an antivirus behind every lookup), a tile
## asks three times as it is built and shown, and a page of 20 spent 12 ms of this
## thread on it (2026-12-05, performance.md). The folder is listed once, on a
## worker; until that is in, the disk is asked as before. This baker is the only
## thing that writes or removes a picture here, and says so (_note_saved). A file
## gone behind its back reads as "could not read" and is made again.
var _saved: Dictionary = {}
var _saved_listed := false
## Written or removed while the listing ran: key -> there, laid over it when it lands.
var _saved_since: Dictionary = {}


func _list_saved() -> void:
	var began := Time.get_ticks_msec()
	# Held weakly: a menu torn down while the folder is read (a suite, a room change) is not
	# kept by its listing, and the listing does not call into it.
	var me: WeakRef = weakref(self)
	BackgroundTask.start(func() -> void:
		var names := DirAccess.get_files_at(DIR)
		var baker := me.get_ref() as MenuThumbBaker
		if baker != null:
			baker._take_saved_list.call_deferred(names, began), false, "menu thumbnails listed")


func _take_saved_list(names: PackedStringArray, began: int) -> void:
	for file: String in names:
		if file.ends_with(".png"):
			_saved[file.trim_suffix(".png")] = true
	for key: String in _saved_since:
		if bool(_saved_since[key]):
			_saved[key] = true
		else:
			_saved.erase(key)
	_saved_since.clear()
	_saved_listed = true
	print("[Thumbs] %d saved pictures listed in %d ms (off this thread)" % [_saved.size(), Time.get_ticks_msec() - began])


func _is_saved(key: String) -> bool:
	if _saved_listed:
		return _saved.has(key)
	return FileAccess.file_exists(DIR.path_join(key + ".png"))


## OPTIONS > Storage deleted every saved picture (StorageCaches.MENU_PICTURES):
## forget them, or each tile would ask the disk for a file that is gone. The
## ones shown keep their textures; the rest are made again as they are asked for.
static func forget_saved_pictures(tree: SceneTree) -> void:
	if tree == null:
		return
	var n := 0
	for node: Node in tree.get_nodes_in_group(GROUP):
		var baker := node as MenuThumbBaker
		if baker == null:
			continue
		baker._saved.clear()
		baker._saved_since.clear()
		baker._saved_listed = true
		n += 1
	print("[Thumbs] saved pictures cleared; %d live baker%s told" % [n, "" if n == 1 else "s"])


func _note_saved(key: String, there: bool) -> void:
	if not _saved_listed:
		_saved_since[key] = there
	elif there:
		_saved[key] = true
	else:
		_saved.erase(key)


func _load_saved(key: String, rom_path: String, file: String) -> void:
	_loading[key] = true
	set_process(true)
	BackgroundTask.start(func() -> void:
		var img := Image.load_from_file(ProjectSettings.globalize_path(file))
		# Drawn at its own size on the panel: compressed here, off the main thread,
		# a quarter of the memory (MediaArtCache.compress_flat).
		MediaArtCache.compress_flat(img)
		_decoded_lock.lock()
		_decoded.append([key, rom_path, img])
		_decoded_lock.unlock(), false, "menu thumbnail read")


func _take_decoded(limit: int) -> void:
	for i in limit:
		_decoded_lock.lock()
		var item: Array = _decoded.pop_front() if not _decoded.is_empty() else []
		_decoded_lock.unlock()
		if item.is_empty():
			return
		var key: String = item[0]
		_loading.erase(key)
		var img := item[2] as Image
		if (img == null or img.is_empty()) and key.begins_with("mod:"):
			print("[Thumbs] could not read the mod's picture %s" % key.trim_prefix("mod:"))
			_failed[key] = true
			continue
		if img == null or img.is_empty():
			# Half written, or not a picture: bake it again next time it is asked for.
			print("[Thumbs] could not read %s.png; it will be made again" % key)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR.path_join(key + ".png")))
			_note_saved(key, false)
			continue
		_keep(key, ImageTexture.create_from_image(img))
		_stats["loaded"] = int(_stats["loaded"]) + 1
		baked.emit(str(item[1]))


func _keep(key: String, tex: Texture2D) -> void:
	_textures[key] = tex
	var over := _textures.size() - keep_count()
	if over > 0:
		for old: String in _textures.keys().slice(0, over):
			_textures.erase(old)


# ── Baking ────────────────────────────────────────────────────────────────────

func _process(_delta: float) -> void:
	var cost := MenuFrameCosts.begin()
	_take_decoded(1 if _on_quest() else 2)
	_take_shipped(4)
	MenuFrameCosts.end("baker decoded", cost)
	var now := Time.get_ticks_msec()
	# Not held by a scroll's quiet (note_scroll): that is for builds, whose entering
	# the tree is a late frame or several; a copy's is a fraction of a millisecond,
	# and opening a page moves its list, which held every copy 350 ms for nothing.
	# What scrolled out of view is dropped from the line by keep_only.
	_start_copies()
	if not _busy and not _queue.is_empty() and now >= _next_at_msec and now >= _quiet_until_msec:
		var i := _first_build()
		if i >= 0:
			cost = MenuFrameCosts.begin()
			var job: Dictionary = _queue[i]
			_queue.remove_at(i)
			_bake(job)
			MenuFrameCosts.end("baker start", cost)
	_say_activity(now)
	if not _busy and _copies_out == 0 and _queue.is_empty() and _loading.is_empty() \
			and _shipped_reading.is_empty():
		# The last word before this stops: the job is not left saying it is building.
		_activity_at = 0
		_say_activity(now)
		set_process(false)


## ── On the Activity page ──────────────────────────────────────────────────────
##
## Things with no copy to read are BUILT, one at a time with a rest between (a
## kind that has proved slow, six rests), so a page of them is minutes on a
## Quest; and the line holds whatever was asked for, a page the player has left
## included. A tile's spinning mark said none of that, so the line is a job:
## how many wait, which is being built, and (Details) what they are.

const ACTIVITY_KEY := "tiles:build"
## How many waiting things the job's Details names.
const ACTIVITY_NAMED := 8
## How often the job is brought up to date: the line is walked to count it.
const ACTIVITY_EVERY_MS := 250

var _building: Dictionary = {}
var _activity_at := 0
var _activity_built := 0


## The queued jobs that will be BUILT (no copy to read), in the order they go.
func _waiting_builds() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for job: Dictionary in _queue:
		if _copy_route(job).is_empty():
			out.append(job)
	return out


func _say_activity(now: int) -> void:
	if shipping or now < _activity_at:
		return
	_activity_at = now + ACTIVITY_EVERY_MS
	var waiting := _waiting_builds()
	var live := ActivityLog.is_live(Activity.job(ACTIVITY_KEY))
	if waiting.is_empty() and not _busy:
		if live:
			# Off the page once the line is empty: a finished row for every page
			# visited would bury what matters there.
			print("[Thumbs] the 3D tiles' line is empty: %d built" % _activity_built)
			Activity.done(ACTIVITY_KEY, "%d built" % _activity_built)
			Activity.dismiss(ACTIVITY_KEY)
		_activity_built = 0
		return
	var detail := ""
	if _busy and not _building.is_empty():
		detail = "Building " + build_line(_building)
	elif now < _next_at_msec:
		detail = "Next in %d s: one at a time, so the headset does not stutter" % ceili((_next_at_msec - now) / 1000.0)
	elif now < _quiet_until_msec:
		detail = "Waiting for the list to stop moving"
	var total := _activity_built + waiting.size() + (1 if _busy else 0)
	var how_far := float(_activity_built) / float(maxi(total, 1))
	var parts: Array = []
	if _busy and not _building.is_empty():
		parts.append({"title": build_line(_building), "detail": "Building now", "figure": "", "progress": -1.0})
	for job: Dictionary in waiting.slice(0, ACTIVITY_NAMED):
		parts.append({"title": build_line(job), "detail": "", "figure": "", "progress": -1.0})
	if waiting.size() > ACTIVITY_NAMED:
		parts.append({"title": "and %d more" % (waiting.size() - ACTIVITY_NAMED), "detail": "", "figure": "", "progress": -1.0})
	var figure := "%d waiting" % waiting.size()
	if not live:
		print("[Thumbs] building 3D tiles: %d waiting" % waiting.size())
		Activity.begin(ACTIVITY_KEY, "build", "Building 3D tiles", {"detail": detail, "figure": figure,
			"progress": how_far, "cancel": Callable(self, "drop_builds")})
	else:
		Activity.update(ACTIVITY_KEY, how_far, detail, figure)
	Activity.set_parts(ACTIVITY_KEY, parts)


## Out of the tree (the menu goes with the player on a room change) nothing is
## built, so the job does not stay up saying it is; back in, it starts again.
func _exit_tree() -> void:
	if ActivityLog.is_live(Activity.job(ACTIVITY_KEY)):
		print("[Thumbs] the menu's baker left the tree: building 3D tiles paused")
		Activity.cancelled(ACTIVITY_KEY)
	_activity_built = 0
	_activity_at = 0


## The Activity job's Cancel: what is waiting to be built is let go. A tile on
## screen asks again when it is next placed; one on a page left behind does not.
func drop_builds() -> void:
	var dropped := 0
	var kept: Array[Dictionary] = []
	for job: Dictionary in _queue:
		if _copy_route(job).is_empty():
			_queued.erase(job["key"])
			dropped += 1
		else:
			kept.append(job)
	_queue = kept
	print("[Thumbs] %d 3D tiles waiting to be built let go (Activity: Cancel)" % dropped)
	_activity_at = 0


## ── Copies: several at once ───────────────────────────────────────────────────
##
## A tile whose thing has a copy (a pack's, the game's shipped one, or this
## machine's) costs this thread only its hand-over (~1 ms): reading the copy, making
## it and readying it run on a worker, and on Vulkan its meshes and textures are
## made there too, its pipelines compiled with them (RenderingServerDefault
## mesh_create_from_surfaces). So copies do not take turns with builds, nor rest
## after each other: they were in the builds' line, one at a time with a 50 ms rest
## and two frames' wait, and a page of 12 came in one by one over 1.3 s on a desk.
## They are only a few at a time: a Quest's worker pool is FOUR threads, shared with
## the room's restore, the loader and shader compiles (a pool held full by mesh
## loads once hung a boot: engine-patches.md), so two are always left free there.

## A copy read slower than this is named in the log; the rest only counted.
const COPY_SLOW_MS := 250

## How many copies are read at once.
static func copy_slots() -> int:
	return 2 if _on_quest() else clampi(OS.get_processor_count() / 2, 2, 6)


var _copies_out := 0
## This run of copies, for its one log line: when it began, how many, the slowest.
var _copy_run := {}


## Start reading the copies of queued things that have one, front of the line first,
## while slots are free.
func _start_copies() -> void:
	var i := 0
	while i < _queue.size() and _copies_out < copy_slots():
		var job: Dictionary = _queue[i]
		var route := _copy_route(job)
		if route.is_empty():
			i += 1
			continue
		_queue.remove_at(i)
		_take_copy(job, route)


## The first queued job that must be built (has no copy to read), or -1.
func _first_build() -> int:
	for i in _queue.size():
		if _copy_route(_queue[i]).is_empty():
			return i
	return -1


## Which copy a tile's job takes and how ({"path", "shipped", "want"}), or {} when
## it must go through _bake (a picture, a build, or a copy that would not load).
## Decided once per job: the same order _bake looks in.
func _copy_route(job: Dictionary) -> Dictionary:
	if job.has("route"):
		return job["route"]
	var route := {}
	if not shipping and twins_enabled() and bool(job.get("only_thing", false)) and not bool(job.get("slow", false)):
		var token := str(job.get("token", ""))
		var shipped_there := not token.is_empty() and ResourceLoader.exists(shipped_copy_path(token))
		var by_mod := "" if token.is_empty() else str(mod_copy_of(token).get("file", ""))
		var touched := shipped_there and needs_own_build(token)
		var twin := TWIN_DIR.path_join(_twin_name(str(job["key"])) + ".scn")
		if not by_mod.is_empty():
			route = {"path": by_mod, "shipped": true}
		elif shipped_there and not touched:
			route = {"path": shipped_copy_path(token), "shipped": true}
		elif FileAccess.file_exists(twin):
			route = {"path": twin, "shipped": false}
		elif touched and not may_build_now():
			# Built in the mods' look behind the next curtain; the shipped copy meanwhile.
			route = {"path": shipped_copy_path(token), "shipped": true, "want": true}
	job["route"] = route
	return route


func _take_copy(job: Dictionary, route: Dictionary) -> void:
	if _copy_run.is_empty():
		_copy_run = {"began": Time.get_ticks_msec(), "n": 0, "slowest": 0, "hand_ms": 0.0}
	_copies_out += 1
	var key := str(job["key"])
	var began := Time.get_ticks_msec()
	if bool(route.get("want", false)):
		_want(job)
	var thing := await _load_copy(str(route["path"]), bool(route["shipped"]))
	_copies_out -= 1
	set_process(true)
	if thing == null:
		# _bake's whole order then, which builds it when nothing else will do.
		print("[Thumbs] %s: its copy would not load, it goes the long way" % str(job["rom_path"]).get_file())
		job["slow"] = true
		job["route"] = {}
		_queue.push_front(job)
		return
	job["kind"] = str(thing.get_meta(&"kind", "thing"))
	_queued.erase(key)
	var hand0 := Time.get_ticks_usec()
	_hand_over(job, thing)
	var hand_ms := (Time.get_ticks_usec() - hand0) / 1000.0
	_say_steps("copy of " + str(job["rom_path"]), 0.0, 0, 0.0, 0.0, hand_ms)
	_copy_run["n"] += 1
	_copy_run["slowest"] = maxi(int(_copy_run["slowest"]), Time.get_ticks_msec() - began)
	_copy_run["hand_ms"] += hand_ms
	if _copies_out == 0 and not _queue.any(func(j: Dictionary) -> bool: return not _copy_route(j).is_empty()):
		print("[Thumbs] %d copies on their tiles in %d ms, %d at a time (slowest %d ms; this thread %.1f ms in all)" % [
			_copy_run["n"], Time.get_ticks_msec() - int(_copy_run["began"]), copy_slots(), _copy_run["slowest"],
			_copy_run["hand_ms"]])
		_copy_run = {}


func _ensure_stage() -> void:
	if _viewport != null:
		return
	_viewport = SubViewport.new()
	_viewport.name = "ThumbStage"
	_viewport.set_meta(CoverSlots.PREVIEW_VIEWPORT, true)
	_viewport.size = Vector2i(SIZE, SIZE)
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.gui_disable_input = true
	_viewport.positional_shadow_atlas_size = 0
	add_child(_viewport)

	var dressed := dress_stage(_viewport)
	_env = dressed["env"]
	_camera = dressed["camera"]
	_sun = dressed["sun"]
	_stage = dressed["stage"]
	# The ship step's things must come out the same every time: a loose plug fell a
	# millimeter or two, more or less, in the frames before its copy was taken.
	if shipping:
		PhysicsServer3D.area_set_param(_viewport.find_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY, 0.0)
	print("[Thumbs] stage made: %d px, one bake every %d ms, %d pictures kept"
		% [SIZE, rest_msec(), keep_count()])


func _bake(job: Dictionary) -> void:
	_busy = true
	_building = job
	var key: String = job["key"]
	var rom_path: String = job["rom_path"]
	# A kind of thing that has proved slow to build is not built again on a
	# headset (its tile keeps its flat art), and is given a long rest on a desk.
	var cost_class := "%s|%s|%s" % ["case" if bool(job["as_case"]) else "game", job["systemid"],
		not ScrapedArtCache.resolve(str(job["systemid"]), rom_path, "label").is_empty()]
	if job.has("token"):
		cost_class = "token|%d" % int(SpawnCatalog.parse_token(str(job["token"]))["kind"])
	# The files it is made of, on loader threads first (what_it_loads): entering
	# the tree, a thing reads its model and textures where it stands, on this
	# thread, and a first sofa was 95 ms of that on a Quest, a first pad 330.
	# A copy of how it looked, saved the first time it was built (_save_twin): read
	# on a loader thread and made in a millisecond or two, where building the
	# real thing again is its whole _ready on this thread (8-50 ms a kind on a
	# Quest, every launch), and a Quest frame has 2-3 ms to spare.
	var twin_name := _twin_name(key)
	var thing: Node3D = null
	var job_token := str(job.get("token", ""))
	var shipped_there := not shipping and not job_token.is_empty() \
		and ResourceLoader.exists(shipped_copy_path(job_token))
	# A thing a running mod may change (mods_touching) is built in the mods' look;
	# until it has been, its shipped copy stands in for it. The match is by class,
	# and wide: a mod hooking every RcaPlug to dress its own adapter's plugs would
	# otherwise have taken thirty cables' copies away for nothing.
	# The copy a running mod ships of it, baked in the look these mods give it.
	var by_mod := "" if shipping or job_token.is_empty() else str(mod_copy_of(job_token).get("file", ""))
	if not by_mod.is_empty():
		thing = await _load_copy(by_mod, true)
	var touched := shipped_there and needs_own_build(job_token)
	if thing == null and shipped_there and not touched:
		thing = await _load_copy(shipped_copy_path(job_token), true)
	if thing == null:
		thing = await _load_twin(twin_name)
	# A tile's thing only: a picture asked for keeps the shipped picture standing
	# in, and is wanted below as any thing with no copy is.
	if thing == null and touched and not may_build_now() and bool(job.get("only_thing", false)):
		# Wanted (once), and NOT deferred: deferred, a tile asking again (its
		# stand-in let go, another page showing it) was refused the stand-in too.
		_want(job)
		thing = await _load_copy(shipped_copy_path(job_token), true)
	var from_twin := thing != null
	if from_twin and bool(job.get("only_thing", false)):
		# A copy for a tile, made and readied off this thread: straight to its tile,
		# never through the picture stage (entering a tree and leaving it again runs
		# every node_added listener in the room twice for each of its parts).
		job["kind"] = str(thing.get_meta(&"kind", "thing"))
		_queued.erase(key)
		# Handed over at once: on Vulkan its meshes and textures were made on the
		# worker, pipelines and all (RenderingServerDefault mesh_create_from_surfaces),
		# so waiting frames first only delayed it (_take_copy, 2026-11-29). Drawing it
		# once offscreen first moved nothing on a Quest either (2026-11-28).
		if not is_instance_valid(thing):
			_busy = false
			return
		var hand0 := Time.get_ticks_usec()
		_hand_over(job, thing)
		_say_steps("copy of " + rom_path, 0.0, 0, 0.0, 0.0, (Time.get_ticks_usec() - hand0) / 1000.0)
		# A copy cost this thread only its hand-over (read and made on a worker, and
		# two frames waited): the next one may follow at once. The long rest is for
		# a thing built for real; given to copies too, a Quest page of them stood
		# one a second (Codex's review, 2026-11-28).
		_next_at_msec = Time.get_ticks_msec() + COPY_REST_MSEC
		_busy = false
		return
	# A kind that has proved slow is not BUILT again in front of the player; its
	# copies (shipped or this machine's, looked for above) cost a frame nothing and
	# are still taken. Asked first, it failed a shipped NES controller for the run.
	# Behind a loading curtain slow costs nothing anyone sees: everything is built.
	# (Skipped there, prebuild counted a whole kind as built that never was: power
	# bricks, 2026-11-28, about 300 of the 400 a launch said it had built.)
	if not from_twin and skips_slow(cost_class):
		# Put off, not failed: built behind the next curtain like anything else
		# with no copy. Failed, its tile stayed flat for the rest of the run.
		_stats["skipped"] = int(_stats["skipped"]) + 1
		_want(job)
		_deferred[key] = true
		_queued.erase(key)
		_busy = false
		return
	if not from_twin and not may_build_now():
		# No copy yet, and on a headset nothing is built for real in front of the
		# player: its tile keeps its flat picture, and it is built behind the next
		# loading curtain (prebuild).
		_want(job)
		_deferred[key] = true
		_queued.erase(key)
		_busy = false
		return
	# The picture stage, the first time anything is built or drawn in it (a copy
	# for a tile, or a thing wanted, needs none).
	if _viewport == null:
		_ensure_stage()
		# A target's first frame is whatever its memory held: draw one empty
		# picture and let it go before anything is asked to sit for one. The
		# first game's picture was a white square without this.
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		await get_tree().process_frame
	var loads_key := _loads_key(job)
	var held_files: Array = [] if from_twin else await _load_ahead(loads_key)
	var t0 := Time.get_ticks_usec()
	var frame0 := Engine.get_process_frames()
	if not from_twin:
		if shipping:
			seed(job_token.hash())
		thing = await _build(job)
		if thing != null and job.has("token"):
			thing.set_meta(&"_menu_token", str(job["token"]))
		if thing != null:
			_as_picture_subject(thing)
	var build_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var build_frames := Engine.get_process_frames() - frame0
	if thing == null or not is_instance_valid(thing):
		_fail(key, rom_path, "nothing was built")
		return
	# Out of every group it joins: it is a picture's subject, not a cartridge in
	# the room, and nothing that walks a group must find it.
	for group: StringName in thing.get_groups():
		thing.remove_from_group(group)
	var body := thing as RigidBody3D
	if body != null:
		body.freeze = true
	# Entering the tree runs its _ready: the one slice of a bake that is this
	# thread's alone, and so the one a headset can feel. Timed by itself.
	var enter0 := Time.get_ticks_usec()
	if shipping:
		seed(job_token.hash())
	_stage.add_child(thing)
	var enter_ms := (Time.get_ticks_usec() - enter0) / 1000.0
	for group: StringName in thing.get_groups():
		thing.remove_from_group(group)
	# Its own scripts settle (a case builds its model, a label is laid) and are
	# then stopped: nothing about it runs while it sits for its picture.
	# Two frames: a case lays its cover on the frame after it is built, and a
	# picture taken a frame early is of a case with no cover. A copy is as it
	# was saved, settled already.
	if not from_twin:
		# The ship step waits for what loads late (a television's shell, a sheet of
		# paper coming to rest): taken after two frames it was sometimes there.
		for i in (SHIP_SETTLE_FRAMES if shipping else 2):
			await get_tree().process_frame
		if not await _await_late_art(thing) and is_instance_valid(thing):
			# Never kept as it is: its picture and its copy are saved for good,
			# and a book's cover then said "Loading page" on its tile for ever.
			# Nothing is saved, so the next launch asks again.
			thing.queue_free()
			_fail(key, rom_path, "its own pictures never came")
			return
	if not is_instance_valid(thing):
		_fail(key, rom_path, "it left before its picture")
		return
	var pose0 := Time.get_ticks_usec()
	var kind := str(thing.get_meta(&"kind", "thing"))
	thing.process_mode = Node.PROCESS_MODE_DISABLED
	if not from_twin:
		_learn_loads(loads_key, thing)
		held_files.clear()
		free_companions(thing)
		kind = "case" if bool(job["as_case"]) else medium_kind(thing)
		if job.has("token"):
			kind = "cable" if pose_cable(thing) else "thing"
		_save_twin(twin_name, thing, kind)
	job["kind"] = kind
	if bool(job.get("only_thing", false)):
		# Its picture is saved already: it was built to stand in front of its tile.
		_queued.erase(key)
		_note_cost(cost_class, enter_ms)
		var pose_ms := (Time.get_ticks_usec() - pose0) / 1000.0
		var hand0 := Time.get_ticks_usec()
		_hand_over(job, thing)
		_say_steps(("copy of " if from_twin else "") + rom_path, build_ms, build_frames, enter_ms, pose_ms, (Time.get_ticks_usec() - hand0) / 1000.0)
		_next_at_msec = Time.get_ticks_msec() + (rest_msec() * 6 if _is_slow(cost_class) else rest_msec())
		_activity_built += 1
		_busy = false
		return
	if not _frame(thing, kind):
		thing.queue_free()
		_fail(key, rom_path, "it has nothing to draw")
		return
	var t1 := Time.get_ticks_usec()

	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	# The room draws on a render thread of its own, and "post draw" here means
	# the frame was SENT to it, not that it has been drawn. The picture stays in
	# its target once drawn (the target is not redrawn), so a frame's wait costs
	# nothing and makes sure a read that does not stall reads the picture and
	# not the target as it was before.
	await get_tree().process_frame
	await get_tree().process_frame
	var img := await _read_back()
	# A thing of black plastic on a dark tile is a hole in it. One that came out
	# that dark sits for its picture again under far more light, which makes
	# black a readable dark gray and leaves everything else alone (it is only
	# done for what was nearly black to begin with).
	var mean := _brightness(img) if img != null and not img.is_empty() else 1.0
	if is_instance_valid(thing) and mean < DARK_BELOW:
		# As much more light as brings it to DARK_TARGET: light is linear, so a
		# thing a tenth as bright as it should be wants ten times the light.
		var more := clampf(DARK_TARGET / maxf(mean, 0.004), 1.5, DARK_MOST)
		_env.ambient_light_energy = more
		_sun.light_energy = 0.55 * more
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		await get_tree().process_frame
		await get_tree().process_frame
		var lit := await _read_back()
		_env.ambient_light_energy = 1.0
		_sun.light_energy = 0.55
		if lit != null and not lit.is_empty() and lit.get_size() == img.get_size():
			# Off this thread, and waited for: 65,000 pixels are a hitch.
			var dim := img
			var task := BackgroundTask.add(func() -> void: _neutral_darks(lit, dim), false, "menu preview darks")
			while not WorkerThreadPool.is_task_completed(task):
				await get_tree().process_frame
			WorkerThreadPool.wait_for_task_completion(task)
			img = lit
	elif job.has("token") and img != null and not img.is_empty():
		# Not lit again, and still: a black part of a bright thing (the plug of
		# a white adapter) has the same rounding for a hue, faint but there.
		var plain := img
		var tidy := BackgroundTask.add(func() -> void: _neutral_darks(plain, plain), false, "menu preview darks")
		while not WorkerThreadPool.is_task_completed(tidy):
			await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(tidy)
	if is_instance_valid(thing):
		var hand0 := Time.get_ticks_usec()
		_hand_over(job, thing)
		_say_steps(("copy of " if from_twin else "") + rom_path, build_ms, build_frames, enter_ms, 0.0, (Time.get_ticks_usec() - hand0) / 1000.0)
	if img == null or img.is_empty():
		_fail(key, rom_path, "nothing was drawn")
		return
	var t2 := Time.get_ticks_usec()

	var tex := ImageTexture.create_from_image(img)
	_keep(key, tex)
	_queued.erase(key)
	_stats["baked"] = int(_stats["baked"]) + 1
	_stats["build_ms"] = float(_stats["build_ms"]) + enter_ms
	_stats["draw_ms"] = float(_stats["draw_ms"]) + _read_ms
	_stats["worst_ms"] = maxf(float(_stats["worst_ms"]), enter_ms)
	_note_cost(cost_class, enter_ms)
	# The two waits are mostly other threads' and other frames'; the two "main"
	# figures are what this thread spent in one go.
	print("[Thumbs] %s of %s: main thread %.1f ms to build, %.1f ms to read; %.0f ms start to finish, %d waiting"
		% [kind, rom_path.get_file(), enter_ms, _read_ms, (t2 - t0) / 1000.0, _queue.size()])
	# Encoded off the main thread, written aside and renamed: a reader never
	# meets half a PNG.
	var file := ProjectSettings.globalize_path(DIR.path_join(key + ".png"))
	# Said now, not when the write ends: until then its texture is held here (_keep, above), and
	# a write that fails is found out by the read that follows it (_take_decoded), which says so.
	_note_saved(key, true)
	BackgroundTask.start(func() -> void:
		var err := img.save_png(file + ".tmp")
		if err == OK:
			err = DirAccess.rename_absolute(file + ".tmp", file)
		if err != OK:
			print("[Thumbs] could not save %s (%s)" % [file, error_string(err)])
		# Saved whole; the tile then gets the compressed picture in the same
		# texture (set_image keeps the object every tile holding it draws).
		MediaArtCache.compress_flat(img)
		if img.is_compressed():
			tex.set_image.call_deferred(img), false, "menu thumbnail write")
	_next_at_msec = Time.get_ticks_msec() + (rest_msec() * 6 if _is_slow(cost_class) else rest_msec())
	_busy = false
	baked.emit(rom_path)


## ── Built behind the curtain ─────────────────────────────────────────────────
##
## Building a thing for real is its whole _ready on the main thread, 8-50 ms a
## kind (300 the first NES pad of a session, before its sounds went off-thread),
## and a Quest frame has a millisecond or two to spare: a page of things nobody
## had a copy of yet was 8-19 late frames as it filled. So on a headset nothing is
## built for real while the player can see: a tile whose thing has no copy keeps
## its flat picture for the session, its job is WANTED (kept in user://), and the
## wanted things are built, and their copies saved, behind the next loading
## curtain (prebuild, from SpawnMenuSpawnView when the menu is wired, as one
## more of LoadingOverlay's owners). On a desk, where a build is a few ms, they
## are built as they are asked for.
const WANTED_FILE := "user://menu_thumbs/wanted.json"
## The most wanted jobs kept. The curtain is held until every one is built.
const WANTED_MOST := 5000
## The most things BUILT behind one curtain; the rest wait for the next launch, flat till then.
## Every one at once ran a Quest out of memory about 500 in, on packs that had lost their
## previews (739 wanted), and the next launch began the same list again (2026-12-19).
const PREBUILD_MOST := 100
const CURTAIN_OWNER := &"menu_copies"

## key -> job, as it was asked for.
var _wanted: Dictionary = {}
## key -> true: wanted this session, not asked for again until it is built.
var _deferred: Dictionary = {}
var _wanted_read := false
var _prebuilding := false


## Whether a thing may be built for real now: on a desk, always; on a headset only
## behind a loading curtain (or while prebuild runs).
func may_build_now() -> bool:
	return not headset_rules() or _prebuilding or _curtain_up()


## Whether a thing of `cost_class` is skipped as slow: on a headset, in front
## of the player, once its kind has proved slow. Never behind a curtain.
func skips_slow(cost_class: String) -> bool:
	return _is_slow(cost_class) and headset_rules() and not (_prebuilding or _curtain_up())


## Whether the headset's rules apply: nothing built in front of the player.
## Not where the player has asked for things to be built as their tiles come on
## screen (AppPrefs.tiles_build_now): then a headset builds as a desk does.
static func headset_rules() -> bool:
	if AppPrefs.tiles_build_now:
		return false
	return _on_quest() if curtain_only < 0 else curtain_only == 1


## Was `key` put off to the next loading curtain, and is it still? Not once
## things may be built now (the player switched Build 3D Tiles Right Away on
## with a page of flat tiles in front of them): it is asked for again.
func _put_off(key: String) -> bool:
	return _deferred.has(key) and not may_build_now()


static func _curtain_up() -> bool:
	return LoadingOverlay.is_active() if curtain_up < 0 else curtain_up == 1


## A suite's switches: -1 is the truth (a headset, a loading curtain up), 1 and 0 say yes and no.
static var curtain_only := -1
static var curtain_up := -1


func _read_wanted() -> void:
	if _wanted_read:
		return
	_wanted_read = true
	# Things are built as their tiles come on screen (Build 3D Tiles Right
	# Away): nothing waits for a loading curtain, so the list kept for one is
	# thrown away and no curtain is held to build it.
	if AppPrefs.tiles_build_now:
		_drop_wanted("3D tiles are built right away")
		return
	var parsed := JsonStore.read_dict(WANTED_FILE, "Thumbs")
	for key: String in parsed:
		if parsed[key] is Dictionary:
			_wanted[key] = parsed[key]
	print("[Thumbs] %d things wanted from last time, to be built behind a curtain" % _wanted.size())


## Forget every thing put off to a loading curtain, here and on disk.
func _drop_wanted(why: String) -> void:
	var had := _wanted.size()
	_wanted.clear()
	_deferred.clear()
	var on_disk := FileAccess.file_exists(WANTED_FILE)
	if on_disk:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(WANTED_FILE))
	if had > 0 or on_disk:
		print("[Thumbs] %s: the list of things to build behind a loading curtain is cleared (%d held, file %s)"
			% [why, had, "removed" if on_disk else "not there"])


func _want(job: Dictionary) -> void:
	_read_wanted()
	var key := str(job["key"])
	if _wanted.has(key):
		return
	while _wanted.size() >= WANTED_MOST:
		_wanted.erase(_wanted.keys()[0])
	var kept := job.duplicate()
	kept.erase("kind")
	if kept.has("token") and str(kept.get("label", "")).is_empty():
		kept["label"] = token_name(str(kept["token"]))
	_wanted[key] = kept
	print("[Thumbs] %s has no copy yet: wanted, built behind the next curtain" % str(job["rom_path"]).get_file())
	_save_wanted()


var _wanted_save_queued := false


func _save_wanted() -> void:
	if _wanted_save_queued:
		return
	_wanted_save_queued = true
	await get_tree().create_timer(2.0).timeout
	_wanted_save_queued = false
	var text := JSON.stringify(_wanted)
	BackgroundTask.start(func() -> void:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
		JsonStore.write_text(WANTED_FILE, text, "Thumbs"), false, "menu wanted things write")



## How many things are waiting to be built behind a curtain.
func wanted_count() -> int:
	_read_wanted()
	return _wanted.size()


## The line under the loading screen's bar for a thing built behind it: why it is
## built here, and its name. "Legacy mod - Wii Remote": a running mod that ships no
## previews changes it; "Mod - ...": mods change it and no pack's copy fits them;
## "Game - ...": the game's own thing, with no copy shipped (or a game's cartridge).
static func build_line(job: Dictionary) -> String:
	var what := str(job.get("label", ""))
	var token := str(job.get("token", ""))
	if what.is_empty():
		what = token_name(token) if not token.is_empty() else str(job.get("rom_path", "")).get_file().get_basename()
	if token.is_empty():
		return "Game - %s" % what
	var shapers := mods_touching(token)
	var legacy := ModPreviews.unbaked()
	for shaper: String in shapers:
		if legacy.has(shaper.get_slice("@", 0)):
			return "Legacy mod - %s" % what
	return ("Mod - %s" if not shapers.is_empty() else "Game - %s") % what


## What this curtain is to do, of everything wanted. Let go of for good: a thing asked for under
## another mod list (its key is of the mods that shaped it THEN, so each change of mods left the
## whole old list beside the new one: 739 wanted became 1304), and one a pack or the game has
## since shipped a copy of. Then at most PREBUILD_MOST that must be built; one whose copy is
## saved already (a run that died after building it) costs a read, and is not counted.
func _curtain_jobs() -> Array:
	var out: Array = []
	var builds := 0
	var gone := 0
	for key: String in _wanted.keys():
		var job: Dictionary = _wanted[key]
		var token := str(job.get("token", ""))
		if not token.is_empty() and (key.trim_prefix("thing:") != _token_key(token) or has_shipped_copy(token)):
			_wanted.erase(key)
			_deferred.erase(key)
			gone += 1
			continue
		if not FileAccess.file_exists(TWIN_DIR.path_join(_twin_name(key) + ".scn")):
			if builds >= PREBUILD_MOST:
				continue
			builds += 1
		out.append(job)
	if gone > 0 or out.size() < _wanted.size():
		print("[Thumbs] behind this curtain: %d things, %d of them to build; %d left for the next launch, %d no longer wanted"
			% [out.size(), builds, _wanted.size() - out.size(), gone])
	return out


## Build the wanted things now, while the loading curtain is up: held up for them
## as one more owner, until this launch's share (_curtain_jobs) is built. Each is
## built as a tile asks for it, its copy saved, and freed. Nothing when the
## curtain is already down or the builder is not known.
## The number it could not build, or -1 when it did not run (no curtain, no
## builder, already running), so a caller never takes "not run" for "done".
func prebuild() -> int:
	_read_wanted()
	# Switched on since the list was read: the same, now.
	if AppPrefs.tiles_build_now:
		_drop_wanted("3D tiles are built right away")
		return 0
	if _prebuilding or not enabled():
		print("[Thumbs] nothing prepared behind the curtain: %s" % ("already preparing" if _prebuilding
			else "live 3D on tiles is off"))
		return -1
	if _wanted.is_empty():
		return 0
	if not token_builder.is_valid():
		print("[Thumbs] %d things wanted and no way to build them yet" % _wanted.size())
		return -1
	if not LoadingOverlay.is_active():
		print("[Thumbs] %d things wanted, no curtain up: next time" % _wanted.size())
		return -1
	var jobs := _curtain_jobs()
	if jobs.is_empty():
		_save_wanted()
		return 0
	_prebuilding = true
	var began := Time.get_ticks_msec()
	LoadingOverlay.begin(CURTAIN_OWNER, "Building menu preview", 0.5)
	var done := 0
	var not_built: PackedStringArray = []
	for job: Dictionary in jobs:
		# Under the title, why this one and what it is; under the bar, how far.
		LoadingOverlay.set_phase(CURTAIN_OWNER, build_line(job), float(done) / jobs.size())
		LoadingOverlay.set_detail(CURTAIN_OWNER, PackedStringArray(["%d of %d" % [done + 1, jobs.size()]]))
		while _busy:
			await get_tree().process_frame
		var key := str(job["key"])
		_wanted.erase(key)
		_deferred.erase(key)
		_queued[key] = true
		await _bake(job.duplicate())
		done += 1
		# As it goes, not at the end: a run that dies here keeps what it has done.
		_save_wanted()
		# Counted by what it left: a copy saved (its saving may still be under way
		# on a worker, so a failure is what says it was not built).
		if _failed.has(key):
			not_built.append(key)
	_save_wanted()
	print("[Thumbs] %d of %d wanted things built behind the curtain in %d ms%s" % [done - not_built.size(),
		jobs.size(), Time.get_ticks_msec() - began,
		(", not built: " + ", ".join(not_built.slice(0, 12))) if not not_built.is_empty() else ""])
	_prebuilding = false
	LoadingOverlay.end(CURTAIN_OWNER)
	put_off_done.emit()
	return not_built.size()


## ── Copies of things ──────────────────────────────────────────────────────────
##
## A tile's thing is only looked at: nothing in it runs (process off), nothing
## touches it (MenuTileStage._strip). Yet building the real one is its whole
## _ready on the main thread, every launch: on a Quest 3 8-50 ms a kind, over a
## frame's 2-3 ms to spare, so a page of them was a late frame each. So the
## first time a thing is built here, what it DRAWS is copied (make_twin: every
## drawn mesh and label where it stands, no scripts, no bodies) and saved under
## user://; every time after, that copy is read on a loader thread and is what
## stands on the tile. A key that changes with the mods and the art (_twin_name),
## as a picture's does, keeps a copy from outliving what it copies.
## XENU_NO_TWINS=1 builds the real thing every time (a probe's control leg).
const TWIN_DIR := "user://menu_thumbs/twins"
## The game's own things' copies, shipped with it (MenuCopyShipper, written by
## menu_look_probe --ship --copies with no mods): a headset has one for every
## tile from its first launch, and builds only what a mod adds. Taken before a
## copy of this machine's, as the shipped pictures are.
const SHIPPED_COPIES := "res://Textures/menu_copies"
## The ship step is running: nothing is read from a copy (every thing is built
## for real), and each copy made is written to SHIPPED_COPIES. Its art is then
## never compressed (MediaArtCache.compress): a copy made on a desk is read on a
## Quest, which cannot draw a desk's S3TC.
static var shipping := false:
	set(value):
		shipping = value
		MediaArtCache.compress = not value
## With `shipping`: only the parts are written (MenuCopyShipper.repair_only).
static var repairing := false
## Where the ship step writes instead of SHIPPED_COPIES: a mod's own menu_copies
## (DevTools/mods/bake_previews). "" for the game's.
static var ship_dir := ""
## Added to those files' names: one thing baked with several sets of mods.
static var ship_tag := ""
const SHIP_SETTLE_FRAMES := 45


## token -> the name its tile shows ("Wii Remote"), for the loading screen while
## its preview is baked behind the curtain (prebuild): kept with a wanted job, since
## that is a later launch, before any tile is made.
static var _token_names: Dictionary = {}


static func name_token(token: String, title: String) -> void:
	if not token.is_empty() and not title.strip_edges().is_empty():
		_token_names[token] = title.strip_edges()


## What to call `token`'s thing: its tile's name, else one read off the token
## ("mod:xenu.guncon:gun" is "Gun", "as:jpn:power_brick:hvc_ac_adapter" "Hvc Ac Adapter").
static func token_name(token: String) -> String:
	if _token_names.has(token):
		return str(_token_names[token])
	var last := token.get_slice(":", token.get_slice_count(":") - 1)
	return last.replace("_", " ").capitalize() if not last.is_empty() else token


## Where `token`'s shipped copy is (it may not exist).
static func shipped_copy_path(token: String) -> String:
	return SHIPPED_COPIES.path_join(shipped_name(token).get_basename() + ".scn")


static func has_shipped_copy(token: String) -> bool:
	if token.is_empty():
		return false
	if not mod_copy_of(token).is_empty():
		return true
	return ResourceLoader.exists(shipped_copy_path(token)) and not needs_own_build(token)


## The copy and picture a running mod ships of `token`'s thing in the look the
## running mods give it ({"file", "picture"}, ModPreviews), or {}.
static func mod_copy_of(token: String) -> Dictionary:
	_refresh_touch()
	_read_manifest()
	return ModPreviews.copy_of(token, _touch.get("versions", {}), game_signature(token),
		func(row: Dictionary) -> PackedStringArray: return _shapers(token, row))


## What the game's own thing draws, as the ship step wrote it down ("" when it did not).
static func game_signature(token: String) -> String:
	_read_manifest()
	return str((_manifest.get(token, {}) as Dictionary).get("s", ""))


## Whether `token`'s thing must be built here, its shipped copy and picture only
## standing in until it has been: a running mod changes it (mods_touching), or it
## takes the player's outlet region (a power strip's sockets and plug) and the
## game shipped it for another.
static func needs_own_build(token: String) -> bool:
	return not mods_touching(token).is_empty() or region_bound(token)


## The ship step marks a thing whose scripts read the outlet region ("r"); a
## token that names its region ("as:jpn:...") is that region's whatever the
## player's, and so is not.
static func region_bound(token: String) -> bool:
	_read_manifest()
	if token.begins_with("as:") or not bool((_manifest.get(token, {}) as Dictionary).get("r", false)):
		return false
	return AppPrefs.mains_region != _manifest_region


## ── What mods change of a shipped thing ──────────────────────────────────────
##
## A shipped copy and picture show the game's own look, and many mods change it:
## dress a pad (a hook on its class, `ModApi.dress`), give a console another
## model (`override_model`), replace a shipped file (a claim). So the ship step
## writes down, per thing, every name a mod's hook could match it by (its nodes'
## classes, script classes and connectors: ModHooks._matches) and the files it
## loads (COPY_MANIFEST), and a thing any RUNNING mod touches that way, or by an
## id its token names, is built here instead, in that mod's look. Its copy of this
## machine is then keyed by those mods alone, not the whole mod list, so adding
## an unrelated mod throws none away.
const COPY_MANIFEST := "res://Textures/menu_copies/manifest.json"
static var _manifest: Dictionary = {}
static var _manifest_read := false
## The outlet region the ship step built the region-bound things for.
static var _manifest_region := ""
## The mods' touch index (ModManager.touch_index) for the mod list it was made for.
static var _touch: Dictionary = {}
static var _touch_stamp := "-"
## Set when the running mods change (Mods' signals, connected in _ready): the index
## is read again then, rather than the mod list fingerprinted once a frame.
static var _touch_dirty := true
## Mods.fingerprint() as it stood when the index was last rebuilt (the stamp is these, joined), for a
## key that names every running mod (_token_key). Not known under a suite's touch_override.
static var _touch_running := PackedStringArray()
static var _touch_running_known := false


static func _mods_changed() -> void:
	_touch_dirty = true
static var _touching: Dictionary = {}


static func _read_manifest() -> void:
	if _manifest_read:
		return
	_manifest_read = true
	if not FileAccess.file_exists(COPY_MANIFEST):
		print("[Thumbs] no shipped copies' manifest: every shipped thing counts as one no mod touches")
		return
	var data := JsonStore.read_dict(COPY_MANIFEST, "Thumbs")
	if data.is_empty():
		push_warning("[Thumbs] %s would not read" % COPY_MANIFEST)
		return
	var names: Array = (data as Dictionary).get("names", [])
	var things: Dictionary = (data as Dictionary).get("things", {})
	_manifest_region = str((data as Dictionary).get("region", ""))
	for token: String in things:
		var row: Dictionary = things[token]
		var hooked := PackedStringArray()
		for i: Variant in row.get("c", []):
			hooked.append(str(names[int(i)]))
		var loads := PackedStringArray()
		for i: Variant in row.get("l", []):
			loads.append(str(names[int(i)]))
		var sources := PackedStringArray()
		for i: Variant in row.get("f", []):
			sources.append(str(names[int(i)]))
		_manifest[token] = {"c": hooked, "l": loads, "r": bool(row.get("r", false)), "s": str(row.get("s", "")),
			"f": sources, "d": str(row.get("d", ""))}
	print("[Thumbs] shipped copies' manifest: %d things" % _manifest.size())


## The shipped things whose copies are STALE: token -> why, in words. A file a
## thing was built from has changed since its copy was shipped, or is gone, or
## the copy itself is. A thing shipped before the manifest kept digests is
## listed under "" (how many), not as stale: it cannot be told either way.
static func stale_copies() -> Dictionary:
	_read_manifest()
	var out := {}
	var known := {}
	var undated := 0
	for token: String in _manifest:
		var row: Dictionary = _manifest[token]
		if str(row.get("d", "")).is_empty():
			undated += 1
			continue
		if not ResourceLoader.exists(shipped_copy_path(token)):
			out[token] = "its copy is not there"
			continue
		var sources: PackedStringArray = row["f"]
		if MenuCopySources.digest(sources, known) == str(row["d"]):
			continue
		var gone := PackedStringArray()
		for path: String in sources:
			if str(known.get(path, "")).is_empty():
				gone.append(path.get_file())
		out[token] = "%s is gone" % ", ".join(gone) if not gone.is_empty() else "a file it is built from has changed"
	if undated > 0:
		out[""] = str(undated)
	return out


## The manifest's row of `token` as the ship step keeps one (write_copy_manifest),
## for a step that ships only some things and keeps the rest as they are.
static func manifest_row(token: String) -> Dictionary:
	_read_manifest()
	return (_manifest.get(token, {}) as Dictionary).duplicate(true)


static func manifest_tokens() -> PackedStringArray:
	_read_manifest()
	return PackedStringArray(_manifest.keys())


## The mods (their "id@version"s, sorted) that change how `token`'s thing looks;
## empty when none does. A token the ship step did not write down: none.
static func mods_touching(token: String) -> PackedStringArray:
	_refresh_touch()
	if _touching.has(token):
		return _touching[token]
	_read_manifest()
	var out := _shapers(token, ModPreviews.row_of(token) if not _manifest.has(token) else {})
	_touching[token] = out
	if not out.is_empty():
		print("[Thumbs] %s is changed by %s: its shipped copy and picture step aside" % [token, ", ".join(out)])
	return out


## The running mods that COULD change a thing the game has no record of, as "id@version"s,
## sorted: the mods its token names (the one that made it, one that overrides an id in it), and
## every mod that hooks a class or replaces a shipped file, since what the thing is made of is
## not known. A mod that only adds things of its own is not among them, and updating it leaves
## this thing's copy alone.
static func could_touch(token: String) -> PackedStringArray:
	_refresh_touch()
	var versions: Dictionary = _touch.get("versions", {})
	if _reach_stamp != _touch_stamp:
		_reach_stamp = _touch_stamp
		_reach.clear()
		for by: Variant in (_touch.get("classes", {}) as Dictionary).values():
			if by is Dictionary:
				_reach.merge(by)
		for owner: Variant in (_touch.get("shadowed", {}) as Dictionary).values():
			_reach[str(owner)] = true
		print("[Thumbs] %d of %d running mods hook a class or replace a shipped file: a thing the game has no record of is keyed by those and the mods its token names"
			% [_reach.size(), versions.size()])
	var owners := _reach.duplicate()
	var ids: Dictionary = _touch.get("ids", {})
	for part: String in token.split(":", false):
		if ids.has(part):
			owners[str(ids[part])] = true
		elif versions.has(part):
			owners[part] = true
	var out := PackedStringArray()
	for owner: String in owners:
		out.append(str(versions.get(owner, owner)))
	out.sort()
	return out


## Mods that reach beyond their own things (a class hook, a replaced file), for the stamp below.
static var _reach: Dictionary = {}
static var _reach_stamp := "?"


## The running mods that MATCH `token`'s thing, by a hook on one of its classes, an
## id its token names or a file it loads: {mod id: true}. The thing is as the game's
## manifest says and, with `row`, as that says too (a mod's copy of it, whose own
## parts another mod may hook).
static func matching_mods(token: String, row: Dictionary = {}) -> Dictionary:
	var owners := {}
	var classes: Dictionary = _touch.get("classes", {})
	var ids: Dictionary = _touch.get("ids", {})
	var shadowed: Dictionary = _touch.get("shadowed", {})
	var versions: Dictionary = _touch.get("versions", {})
	for said: Dictionary in [_manifest.get(token, {}), row]:
		for name: String in said.get("c", PackedStringArray()):
			if classes.has(name):
				owners.merge(classes[name])
		for path: String in said.get("l", PackedStringArray()):
			if shadowed.has(path):
				owners[str(shadowed[path])] = true
	for part: String in token.split(":", false):
		if ids.has(part):
			owners[str(ids[part])] = true
		# A mod's own thing names the mod ("model:genesis:xenu.genesis1:mk1601").
		elif versions.has(part):
			owners[part] = true
	return owners


## Those less the ones measured not to change it (ModPreviews), as "id@version"s, sorted.
static func _shapers(token: String, row: Dictionary) -> PackedStringArray:
	var versions: Dictionary = _touch.get("versions", {})
	var out := PackedStringArray()
	for owner: String in ModPreviews.without_noops(token, matching_mods(token, row), game_signature(token)):
		out.append(str(versions.get(owner, owner)))
	out.sort()
	return out


## A suite's own mod index in place of the running mods' (null: the real one).
static var touch_override: Variant = null


## Rebuilt when the running mods change (looked at once a frame at most).
static func _refresh_touch() -> void:
	if touch_override is Dictionary:
		_touch_running_known = false
		var stamp := str(touch_override.hash())
		if stamp != _touch_stamp:
			_touch_stamp = stamp
			_touching.clear()
			_touch = touch_override
			ModPreviews.index(_touch.get("versions", {}), _touch.get("previews", {}))
		return
	if not _touch_dirty:
		return
	_touch_dirty = false
	var tree := Engine.get_main_loop() as SceneTree
	var mods: Node = tree.root.get_node_or_null(^"/root/Mods") if tree != null else null
	_touch_running = mods.call("fingerprint") if mods != null else PackedStringArray()
	_touch_running_known = mods != null
	var stamp := ",".join(_touch_running)
	if stamp == _touch_stamp:
		return
	_touch_stamp = stamp
	_touching.clear()
	_touch = mods.call("touch_index") if mods != null and mods.has_method("touch_index") else {}
	ModPreviews.index(_touch.get("versions", {}))


## Bump when what a copy holds changes, or what a thing looks like (as VERSION is
## bumped for the pictures). 2: copies made on a headset had their materials
## swapped for PropLighting's prop shader (its room volume with them).
## 3: a thing with a model_variant of its own (a GunCon) was copied in the color
## it comes in, whatever color was asked for (SystemModelRegistry.set_variant_of).
## 4: a copy's box art and labels kept at a tile's size and compressed
## (MediaArtCache): a copy of a PlayStation case held its 1300 x 680 scan raw.
const TWIN_VERSION := 4


## Keyed as a picture is (VERSION, the thing, the mods, the art) and by
## TWIN_VERSION, NOT by the build: keyed by the commit, every update of the game
## threw every copy away, and the first look at each page after it built every
## thing for real again (19 late frames on a page, on a Quest). A copy whose files
## a later build no longer has does not load, and is made again (_load_twin).
static func _twin_name(key: String) -> String:
	return "\n".join(PackedStringArray([key.trim_prefix("thing:"), str(TWIN_VERSION)])).md5_text()


static func twins_enabled() -> bool:
	return not OS.has_environment("XENU_NO_TWINS")


## The copy saved under `twin_name`, read, made and readied for a tile on the
## worker pool (ready_copy), waited for a frame at a time; or null when there is
## none (or it would not load, when it is deleted). A tree that is not in the
## scene may be made on another thread. On a Quest a frame has no more than a
## millisecond or two to spare for this: making a copy here was 0.3-3 ms and
## readying it for its tile 1-2 more, and the frame that did both was late
## every time (menu_tiles_probe, 2026-11-28).
func _load_twin(twin_name: String) -> Node3D:
	if not twins_enabled() or shipping:
		return null
	var path := TWIN_DIR.path_join(twin_name + ".scn")
	if not FileAccess.file_exists(path):
		return null
	return await _load_copy(path, false)


## A copy's scene read, made and readied off this thread; null when it would not
## load (a copy of this machine's is then deleted, and made again).
func _load_copy(path: String, shipped: bool) -> Node3D:
	if not twins_enabled():
		return null
	var twin_name := path.get_file().get_basename()
	var began := Time.get_ticks_msec()
	var box := {}
	# Handed back on this thread (call_deferred): the box is never touched by two at once.
	var land := func(made: Node3D, steps: String, shapes_left: bool) -> void:
		box["copy"] = made
		box["shapes_left"] = shapes_left
		box["steps"] = steps
		box["done"] = true
		last_copy_frame = Engine.get_process_frames()
	BackgroundTask.start(func() -> void:
		var t0 := Time.get_ticks_usec()
		var packed := ResourceLoader.load(path, "PackedScene") as PackedScene
		var t1 := Time.get_ticks_usec()
		var made := packed.instantiate() as Node3D if packed != null else null
		var t2 := Time.get_ticks_usec()
		if made != null:
			ready_copy(made)
		var t3 := Time.get_ticks_usec()
		var shapes_left := made != null and prepare_shaders(made, false)
		var steps := "waited %.0f ms for a thread, read %.0f, made %.0f, readied %.0f, its shaders %.0f" % [
			t0 / 1000.0 - began, (t1 - t0) / 1000.0, (t2 - t1) / 1000.0, (t3 - t2) / 1000.0,
			(Time.get_ticks_usec() - t3) / 1000.0]
		# High priority: Godot runs low-priority tasks on at most 30% of the pool
		# (worker_thread_pool.cpp), which on a Quest's four threads is ONE, so the
		# copy_slots() read at once took turns there. How many run is copy_slots()'s
		# to say (two of four on a Quest), not the pool's.
		land.call_deferred(made, steps, shapes_left), true, "menu thing copy read")
	while not box.has("done"):
		await get_tree().process_frame
	var twin := box.get("copy") as Node3D
	if twin == null:
		if shipped:
			print("[Thumbs] the shipped copy %s would not load: the thing is built" % path)
			return null
		print("[Thumbs] the copy %s would not load: deleted, the thing is built" % path)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		return null
	# Its boxes and cylinders: made on a worker, they reach the renderer with this
	# frame's commands, and only then can be asked about.
	if bool(box.get("shapes_left", false)):
		await get_tree().process_frame
		await get_tree().process_frame
		var shapes := {}
		var shapes_done := func() -> void: shapes["done"] = true
		BackgroundTask.start(func() -> void:
			prepare_shaders(twin, true)
			shapes_done.call_deferred(), true, "menu thing copy shapes")
		while not shapes.has("done"):
			await get_tree().process_frame
	# One line a page (_take_copy's summary), not one a copy: a debug build flushes
	# the log at every print (flush_stdout_on_print.debug), ~15 ms a line on a desk,
	# which was most of what each tile seemed to cost (2026-11-29).
	var took := Time.get_ticks_msec() - began
	if took >= COPY_SLOW_MS:
		print("[Thumbs] %scopy %s: read, made and readied in %d ms off this thread (slow: %s)" % [
			"shipped " if shipped else "", twin_name.left(24), took, box.get("steps", "")])
	return twin


## Ready a copy for a tile where it was made, off the main thread: what
## MenuTileStage._strip does to a thing (its light layer, no shadow; a copy has no
## bodies and draws no rope) and its box, which the stage would measure. Marked
## META_COPY so that the stage takes it as it is.
const META_COPY := &"_menu_copy"
const META_COPY_BOX := &"_menu_copy_box"


static func ready_copy(copy: Node3D) -> void:
	copy.process_mode = Node.PROCESS_MODE_DISABLED
	for node: Node in copy.find_children("*", "GeometryInstance3D", true, false):
		var drawn := node as GeometryInstance3D
		drawn.layers |= MenuTileStage.LIGHT_LAYER
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	copy.set_meta(META_COPY_BOX, visual_box(copy))
	copy.set_meta(META_COPY, true)


## Compile what `root` is drawn with, and wait for it: on a WORKER only. Loading a
## mesh compiles the pipelines of its own materials, and not of one an object puts
## over them (material_override, a surface's override): that was first asked for in
## the frame that drew it, and a lit one is 0.9-1.0 s of a Quest's shader compiler
## the first time ever (performance.md, "The freeze of ~1 s"). mesh_prepare_materials
## is RetroXR's own engine's; another engine compiles at the first draw as before.
##
## The things loaded from a file, or with `shapes` the PrimitiveMeshes instead: one
## of those made on a worker is not in the renderer until the frame's commands have
## run, so it is asked about in a second go. Returns whether there are any left.
static func prepare_shaders(root: Node3D, shapes: bool) -> bool:
	if not RenderingServer.has_method(&"mesh_prepare_materials"):
		return false
	var shapes_left := false
	var pairs := []
	var nodes: Array[Node] = [root]
	nodes.append_array(root.find_children("*", "GeometryInstance3D", true, false))
	for node: Node in nodes:
		var drawn := node as GeometryInstance3D
		if drawn == null:
			continue
		var single := drawn as MeshInstance3D
		var many := drawn as MultiMeshInstance3D
		var mesh: Mesh = null
		if single != null:
			mesh = single.mesh
		elif many != null and many.multimesh != null:
			mesh = many.multimesh.mesh
		if mesh == null:
			continue
		if (mesh is PrimitiveMesh) != shapes:
			if not shapes:
				mesh.get_rid()  # Builds it, for the second go.
				shapes_left = true
			continue
		var worn: Array[RID] = []
		var over: Array[RID] = []
		for i in mesh.get_surface_count():
			var material := drawn.material_override
			if material == null and single != null:
				material = single.get_surface_override_material(i)
			if material == null:
				material = mesh.surface_get_material(i)
			worn.append(material.get_rid() if material != null else RID())
			if drawn.material_overlay != null:
				over.append(drawn.material_overlay.get_rid())
		pairs.append([mesh.get_rid(), worn])
		if not over.is_empty():
			pairs.append([mesh.get_rid(), over])
	ShaderAhead.prepare(pairs)
	return shapes_left


## Save what `thing` draws, as it stands now, for every later build of it.
func _save_twin(twin_name: String, thing: Node3D, kind: String) -> void:
	if not twins_enabled():
		return
	var began := Time.get_ticks_usec()
	var twin := make_twin(thing)
	if twin == null:
		print("[Thumbs] %s draws nothing to copy" % thing.name)
		return
	twin.set_meta(&"kind", kind)
	if shipping:
		_ship_copy(thing, twin)
		return
	var parts := twin.get_child_count()
	var main_ms := (Time.get_ticks_usec() - began) / 1000.0
	var what := str(thing.name)
	var dir := ProjectSettings.globalize_path(TWIN_DIR)
	var file := dir.path_join(twin_name + ".scn")
	# Packed and written on the worker: a tree that is in no scene may be. Packing
	# it here was up to 50 ms on top of the thing's own first build.
	#
	# But not until this thread is done with it, and freed back HERE. Making the copy
	# queues work for it on this thread: every Label3D whose text or font is set
	# shapes itself in a deferred call. Handed straight over and freed on the worker,
	# that call ran on a label being freed or already gone, and the Quest died in
	# Label3D::_shape twice (SIGSEGV memcpy from null; FATAL index 8 of a vector of
	# 0; 2026-11-29). One frame lets those calls run first, and the free is queued
	# behind anything still queued for it.
	await get_tree().process_frame
	if not is_instance_valid(twin):
		return
	BackgroundTask.start(func() -> void:
		# Its meshes shared with every other copy that draws them, its pictures
		# compressed (MenuTwinParts): a copy was its whole body and its raw cover.
		var light: Dictionary = MenuTwinParts.lighten(twin)
		var packed := PackedScene.new()
		var err := packed.pack(twin)
		twin.free.call_deferred()
		if err != OK:
			print("[Thumbs] could not copy %s: %s" % [what, error_string(err)])
			return
		DirAccess.make_dir_recursive_absolute(dir)
		var saved := ResourceSaver.save(packed, file + ".tmp.scn")
		if saved == OK:
			saved = DirAccess.rename_absolute(file + ".tmp.scn", file)
		if saved != OK:
			print("[Thumbs] could not save the copy %s (%s)" % [file, error_string(saved)])
		else:
			print("[Thumbs] copied %s: %d parts, %d KB, %d meshes shared and %d pictures packed (%.1f ms on the main thread)"
				% [what, parts, FileAccess.get_size(file) / 1024, int(light["meshes"]), int(light["pictures"]), main_ms]),
		false, "menu thing copy write")


## The ship step: `twin` written as the game ships `thing`'s copy, here and
## now (a desk, offline), under its token's name.
var _shipper: MenuCopyShipper = null
## token -> {c: the names a mod's hook could match its thing by, l: the files it loads}
var shipped_rows: Dictionary = {}


## Every name a mod's hook (ModHooks._matches) could match a node of `thing` by:
## each node's engine classes, the global names on its script chain, its connector.
static func hook_names(thing: Node) -> PackedStringArray:
	var names := {}
	var nodes: Array[Node] = [thing]
	nodes.append_array(thing.find_children("*", "", true, false))
	for n: Node in nodes:
		var cls := n.get_class()
		while not cls.is_empty():
			names[cls] = true
			cls = ClassDB.get_parent_class(cls)
		var script := n.get_script() as Script
		while script != null:
			if not String(script.get_global_name()).is_empty():
				names[String(script.get_global_name())] = true
			script = script.get_base_script()
		if "connector" in n and not str(n.get("connector")).is_empty():
			names[str(n.get("connector"))] = true
	var out := PackedStringArray(names.keys())
	out.sort()
	return out


## Whether any script in `thing` reads the outlet region (its source names
## mains_region): what it looks like then depends on the player's, and its
## shipped copy is only right for the region it was shipped in. The ship step
## runs in the editor, where the source is there to read.
static func reads_region(thing: Node) -> bool:
	var nodes: Array[Node] = [thing]
	nodes.append_array(thing.find_children("*", "", true, false))
	var seen := {}
	for n: Node in nodes:
		var script := n.get_script() as Script
		while script != null and not seen.has(script):
			seen[script] = true
			if script.source_code.contains("mains_region"):
				return true
			script = script.get_base_script()
	return false


## Want every shipped thing the running mods change (or the outlet region does) that
## has no copy in their look yet: built behind THIS launch's curtain (prebuild), with
## its picture. Until one has been, its tile shows the shipped stand-in, the game's
## own primitive where a mod would put its model: asked for only once a tile showed
## it, that was a whole session of primitives, and with many mods most of the menu.
## A mod changed later only wants what it touches. Returns how many were added.
func want_changed_things() -> int:
	_read_manifest()
	var changed: Array = []
	for token: String in _manifest:
		if needs_own_build(token):
			changed.append(token)
	# And the mods' own things a mod says it has, should none of its copies fit here.
	for token: String in ModPreviews.tokens():
		if not _manifest.has(token):
			changed.append(token)
	var added := want_own(changed)
	print("[Thumbs] %d shipped things are changed by the running mods or the region: %d still to be built in that look"
		% [changed.size(), added])
	return added


## Want each of `tokens` that has no copy of this machine yet and no shipped one
## that will do (a mod's own thing, or one a mod changes), as a picture's job: it
## builds the thing, keeps its copy and takes its picture. Returns how many.
func want_own(tokens: Array) -> int:
	_read_wanted()
	var added := 0
	for token: String in tokens:
		if token.is_empty() or has_shipped_copy(token):
			continue
		var key := _token_key(token)
		if FileAccess.file_exists(TWIN_DIR.path_join(_twin_name(key) + ".scn")):
			continue
		if _wanted.has(key) or _wanted.has("thing:" + key):
			continue
		_wanted[key] = {"key": key, "rom_path": "token:" + token, "systemid": "", "label": token_name(token),
			"as_case": false, "token": token}
		added += 1
	if added > 0:
		_save_wanted()
	return added


## The ship step's manifest (COPY_MANIFEST): every name and file once, each thing
## listing its own by number.
func write_copy_manifest() -> Error:
	var names: Array = []
	var index := {}
	var things := {}
	for token: String in shipped_rows:
		var row: Dictionary = shipped_rows[token]
		var out := {"c": [], "l": [], "f": [], "s": str(row.get("s", "")), "d": str(row.get("d", ""))}
		if bool(row.get("r", false)):
			out["r"] = 1
		for key: String in ["c", "l", "f"]:
			for name: Variant in row.get(key, []):
				if not index.has(str(name)):
					index[str(name)] = names.size()
					names.append(str(name))
				(out[key] as Array).append(index[str(name)])
		things[token] = out
	if not JsonStore.write_text(COPY_MANIFEST,
			JSON.stringify({"version": 1, "region": AppPrefs.mains_region, "names": names, "things": things}), "Thumbs"):
		return ERR_CANT_CREATE
	print("[Thumbs] ship: manifest of %d things, %d names" % [things.size(), names.size()])
	return OK


## How long a thing's own pictures are waited for, in seconds. It was 180
## frames, which is 3 s at 60 Hz and 1.5 s at 120: less than a book's first
## cover takes on a file never read before.
const LATE_ART_SECONDS := 20.0


## A medium decodes the pictures it wears off this thread after it enters the
## tree (a disc's label, a tape's sleeve, a book's cover): stopped and copied
## two frames in, it was a blank disc for ever. Waited for here, while it can
## still run: whatever under it is a MediaLabelLoader that is busy, or says
## `picture_pending`. Not for ever: a picture that never lands leaves it plain.
## False when they had not come by then (the thing is still valid).
func _await_late_art(thing: Node3D) -> bool:
	var began := Time.get_ticks_msec()
	var frames := 0
	while is_instance_valid(thing) and _art_pending(thing):
		if Time.get_ticks_msec() - began > int(LATE_ART_SECONDS * 1000.0):
			print("[Thumbs] %s: still waiting for its own pictures after %.0f s" % [thing.name, LATE_ART_SECONDS])
			return false
		frames += 1
		await get_tree().process_frame
	if frames > 0:
		print("[Thumbs] %s: its own pictures were in after %d frame(s), %d ms" % [
			thing.name if is_instance_valid(thing) else "(gone)", frames, Time.get_ticks_msec() - began])
	return true


static func _art_pending(thing: Node3D) -> bool:
	if thing.has_method("picture_pending") and bool(thing.call("picture_pending")):
		return true
	for node: Node in thing.find_children("*", "MediaLabelLoader", true, false):
		if (node as MediaLabelLoader).is_busy():
			return true
	# What it carries answers for itself too: a case's disc still painting RetroXR's face for a game with no
	# label art (Disc._paint_missing_label) was taken bare.
	for node: Node in thing.find_children("*", "RetroDisc", true, false):
		if node.has_method("picture_pending") and bool(node.call("picture_pending")):
			return true
	return false


## path -> its digest, for the length of a ship step.
var _source_digests: Dictionary = {}


func _ship_copy(thing: Node3D, twin: Node3D) -> void:
	var token := str(thing.get_meta(&"_menu_token", ""))
	if token.is_empty():
		print("[Thumbs] ship: %s has no token, not shipped" % thing.name)
		twin.free()
		return
	if _shipper == null:
		_shipper = MenuCopyShipper.new()
	# A mod's bake writes beside the mod (ship_dir) and refers to the game's parts.
	var dir := ship_dir if not ship_dir.is_empty() else SHIPPED_COPIES
	if not ship_dir.is_empty():
		_shipper.parts = ship_dir.path_join("parts")
		_shipper.known_parts = PackedStringArray([MenuCopyShipper.PARTS])
	if repairing:
		# Its parts alone, the empty ones written again; no copy, no manifest row.
		_shipper.repair_only = true
		_shipper.ship(twin, "")
		twin.free()
		print("[Thumbs] repair: %s walked, %d part(s) written so far" % [token, _shipper.wrote_parts])
		return
	var file := dir.path_join(shipped_name(token).get_basename() + ship_tag + ".scn")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var err := _shipper.ship(twin, file)
	var sig := _shipper.signature(twin)
	twin.free()
	if err != OK:
		print("[Thumbs] ship: could not write %s (%s)" % [file, error_string(err)])
		return
	# What it was built from, and what was in those files: how it is told stale
	# once one of them changes (MenuCopySources, menu_copy_fresh_tests).
	var sources := MenuCopySources.of(thing, -1, true)
	shipped_rows[token] = {"c": hook_names(thing), "l": (_loads.get("token:" + token, []) as Array).duplicate(),
		"r": reads_region(thing), "s": sig, "file": file.get_file(),
		"f": sources, "d": MenuCopySources.digest(sources, _source_digests)}
	if "--looks" in OS.get_cmdline_user_args():
		shipped_rows[token]["look"] = _shipper.last_look
	print("[Thumbs] ship: %s -> %s, %d KB" % [token, file.get_file(),
		FileAccess.get_file_as_bytes(file).size() / 1024])


## What `thing` draws, as a tree of its own: a copy of every drawn mesh, label
## and sprite where it stands in `thing`'s frame, with no scripts, children or
## bodies. A skinned mesh is baked in its current pose. A cord's rope (drawn in
## the world's frame) and whatever is top_level are left out, as a tile hides
## them. Null when it draws nothing.
static func make_twin(thing: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "Copy"
	var inv := thing.global_transform.affine_inverse() if thing.is_inside_tree() else Transform3D()
	var nodes: Array[Node] = [thing]
	nodes.append_array(thing.find_children("*", "GeometryInstance3D", true, false))
	for node: Node in nodes:
		var geo := node as GeometryInstance3D
		if geo == null or not _drawn_under(thing, geo) or not geo.visible:
			continue
		if node.is_class("VerletRope") or (geo != thing and geo.top_level):
			continue
		var copy: GeometryInstance3D = null
		var mi := geo as MeshInstance3D
		if mi != null and mi.mesh == null:
			continue
		if mi != null and mi.skin != null and mi.get_node_or_null(mi.skeleton) is Skeleton3D:
			var posed := MeshInstance3D.new()
			posed.mesh = mi.bake_mesh_from_current_skeleton_pose()
			posed.material_override = mi.material_override
			for i in mi.get_surface_override_material_count():
				posed.set_surface_override_material(i, mi.get_surface_override_material(i))
			copy = posed
		else:
			copy = _bare_copy(geo)
			if copy == null:
				continue
			if copy is MeshInstance3D:
				(copy as MeshInstance3D).skin = null
				(copy as MeshInstance3D).skeleton = NodePath()
		_detach_fonts(copy)
		_blank_screen_text(copy)
		copy.name = "Part%d" % root.get_child_count()
		copy.transform = inv * geo.global_transform if thing.is_inside_tree() else _local_to(thing, geo)
		copy.visible = true
		root.add_child(copy)
		copy.owner = root
	if root.get_child_count() == 0:
		root.free()
		return null
	return root


## A television's copy keeps no on-screen text: its glass holds the live picture of the OSD's
## viewport, which a copy saved as it stood, so a set was never twice the same picture and no
## pack's copy of one passed the bake's check.
static func _blank_screen_text(copy: GeometryInstance3D) -> void:
	var blank := func(material: Material) -> Material:
		var glass := material as ShaderMaterial
		if glass == null or glass.get_shader_parameter("osd_tex") == null:
			return material
		glass = glass.duplicate() as ShaderMaterial
		glass.set_shader_parameter("osd_tex", null)
		glass.set_shader_parameter("osd_enabled", false)
		return glass
	copy.material_override = blank.call(copy.material_override)
	var drawn := copy as MeshInstance3D
	if drawn == null:
		return
	for i in drawn.get_surface_override_material_count():
		drawn.set_surface_override_material(i, blank.call(drawn.get_surface_override_material(i)))


## A copy's text keeps no font without a file of its own. Such a font is a live
## object the rest of the game draws with -- above all the engine's built-in one,
## ThemeDB.fallback_font, the base of TransportGlyphs' symbols -- and a copy is
## packed and saved on a WORKER thread: serialized there, the built-in font's glyph
## cache was read while the main thread drew menu text with it and added glyphs,
## and the Quest died in Label3D's glyph copy (SIGSEGV, memcpy from null, 2026-11-29).
## It was 12 MB of glyph cache in each such copy, too. A variation over it keeps its
## settings and fallbacks (the symbol font has its file) with no base, which draws
## with the default font, the built-in one, as before; a bare one is dropped for it.
static func _detach_fonts(copy: GeometryInstance3D) -> void:
	var label := copy as Label3D
	if label != null:
		label.font = portable_font(label.font)
		return
	var mi := copy as MeshInstance3D
	if mi != null and mi.mesh is TextMesh and not _own_file_font((mi.mesh as TextMesh).font):
		var text := (mi.mesh as TextMesh).duplicate() as TextMesh
		text.font = portable_font(text.font)
		mi.mesh = text


static func portable_font(font: Font) -> Font:
	if font == null or _own_file_font(font):
		return font
	var variation := font as FontVariation
	if variation == null:
		return null
	var out := variation.duplicate() as FontVariation
	if not _own_file_font(out.base_font):
		out.base_font = null
	var kept: Array[Font] = []
	for f: Font in out.fallbacks:
		if _own_file_font(f):
			kept.append(f)
	out.fallbacks = kept
	return out


static func _own_file_font(font: Font) -> bool:
	return font != null and not font.resource_path.is_empty() and not font.resource_path.contains("::")


## A node of `geo`'s own class with its stored properties (its mesh, materials,
## layers, ranges, instance shader parameters) and nothing under it. Not
## duplicate(): that copies the whole subtree first, and a thing's first part is
## often the parent of the rest (a brick's Body, a plug's tip), which made one
## copy 13-28 ms on a desk.
const _NOT_COPIED := ["script", "name", "owner", "unique_name_in_owner", "scene_file_path"]


static func _bare_copy(geo: GeometryInstance3D) -> GeometryInstance3D:
	var made: Object = ClassDB.instantiate(geo.get_class())
	var copy := made as GeometryInstance3D
	if copy == null:
		if made != null and not (made is RefCounted):
			made.free()
		return null
	for prop: Dictionary in geo.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_STORAGE == 0 or _NOT_COPIED.has(prop["name"]):
			continue
		copy.set(prop["name"], geo.get(prop["name"]))
	return copy


## Give the thing to whoever wants it standing in the menu, or free it.
## ── What a thing loads ───────────────────────────────────────────────────────
##
## A thing reads its files as it enters the tree (its model, its textures, the
## scenes it is dressed in), with plain load(), on the main thread: nothing
## about a spawn says beforehand which. So the first time a kind of thing is
## built here, the files it turned out to be made of are written down
## (_learn_loads walks it: the scene each node came from, its meshes, materials
## and their textures), and every time after they are read on loader threads
## before it is built (_load_ahead), where reading costs no frame; its own
## load() then finds them in the cache. Kept across runs in user://, and the
## game's own things come with theirs (SHIPPED_LOADS, written by
## menu_look_probe --ship), so that a player's first look at a page is not the
## one that pays. A file that is no longer there is skipped.
const LOADS_FILE := "user://menu_thumbs/loads.json"
const SHIPPED_LOADS := "res://Textures/menu_thumbs/loads.json"
## No thing is asked to wait on more files than this.
const LOADS_MOST := 48

var _loads: Dictionary = {}
var _loads_read := false
var _loads_dirty := false


## What a job's files are filed under: a token is itself; a game is its system
## and whether it is a case, since ten thousand cartridges are one body.
static func _loads_key(job: Dictionary) -> String:
	if job.has("token"):
		return "token:" + str(job["token"])
	return "game:%s:%s" % [job["systemid"], "case" if bool(job["as_case"]) else "media"]


func _read_loads() -> void:
	if _loads_read:
		return
	_loads_read = true
	for file: String in [SHIPPED_LOADS, LOADS_FILE]:
		var parsed := JsonStore.read_dict(file, "Thumbs")
		for key: String in parsed:
			if parsed[key] is Array:
				_loads[key] = parsed[key]
	print("[Thumbs] the files of %d kinds of thing are known: read ahead of building" % _loads.size())


## Start reading `key`'s files on loader threads and wait for them, a frame at
## a time. Returns them, to be held until the thing built from them holds them
## itself. Nothing for a kind not yet learned, or where loads are not threaded.
func _load_ahead(key: String) -> Array:
	_read_loads()
	var held: Array = []
	if not _loads.has(key) or not ModelWarmer.loads_threaded():
		return held
	var asked: PackedStringArray = PackedStringArray()
	for entry: Variant in _loads[key]:
		var path := str(entry)
		if ResourceLoader.has_cached(path) or not ResourceLoader.exists(path):
			continue
		if ResourceLoader.load_threaded_request(path) == OK:
			asked.append(path)
	if asked.is_empty():
		return held
	var began := Time.get_ticks_msec()
	for path: String in asked:
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
			held.append(ResourceLoader.load_threaded_get(path))
	print("[Thumbs] %s: %d files read ahead in %d ms, off this thread" % [key.get_file(), held.size(),
		Time.get_ticks_msec() - began])
	return held


## Write down what `thing`, built and standing, is made of, the first time.
## Shipping, every time: what was learned of it in some earlier session is this
## machine's, with whatever mods ran then, and the game shipped a Wii adapter
## that "loads" a mod's model.
func _learn_loads(key: String, thing: Node3D) -> void:
	if (_loads.has(key) and not shipping) or not is_instance_valid(thing):
		return
	_loads[key] = Array(MenuCopySources.of(thing, LOADS_MOST))
	_loads_dirty = true
	_save_loads.call_deferred()


## The table, written a few seconds after it last changed and off this thread.
var _loads_save_at := 0


func _save_loads() -> void:
	_loads_save_at = Time.get_ticks_msec() + 4000
	await get_tree().create_timer(4.2).timeout
	if not _loads_dirty or Time.get_ticks_msec() < _loads_save_at:
		return
	_loads_dirty = false
	var text := JSON.stringify(_loads)
	BackgroundTask.start(func() -> void:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
		JsonStore.write_text(LOADS_FILE, text, "Thumbs"), false, "menu thumbnail loads")


## The table as learned, for the game's own things to be shipped with theirs.
func learned_loads() -> Dictionary:
	_read_loads()
	return _loads.duplicate(true)


## What this thread spent in one go on each step of a thing, said when any of
## them is long enough to be a late frame on a headset (a frame there is 11 to
## 14 ms): which step of which thing a hitch was. "build" over 0 frames was all
## in one go; over several, it waited on loader threads between.
func _say_steps(rom_path: String, build_ms: float, build_frames: int, enter_ms: float, pose_ms: float,
		hand_ms: float) -> void:
	var build_at_once := build_ms if build_frames <= 1 else 0.0
	last_step = "%s b%.0f e%.0f p%.0f h%.0f" % [rom_path.get_file(), build_at_once, enter_ms, pose_ms, hand_ms]
	last_step_frame = Engine.get_process_frames()
	if maxf(maxf(build_at_once, enter_ms), maxf(pose_ms, hand_ms)) < STEP_SAID_MS:
		return
	print("[Thumbs] steps of %s: build %.1f ms over %d frames, enter %.1f, pose %.1f, hand over %.1f"
		% [rom_path.get_file(), build_ms, build_frames, enter_ms, pose_ms, hand_ms])


const STEP_SAID_MS := 8.0
## The last thing handed over and its steps, and the frame it was, for a probe to put next to a late frame.
static var last_step := ""
static var last_step_frame := -1
## The frame the last copy came back from the worker pool (for the same probe).
static var last_copy_frame := -1


func _hand_over(job: Dictionary, thing: Node3D) -> void:
	var cost := MenuFrameCosts.begin()
	# Again, for a cord made a frame or two after the thing appeared. A copy has none.
	if not thing.has_meta(META_COPY):
		free_companions(thing)
	MenuFrameCosts.end("hand companions", cost)
	if not _takers.is_empty():
		cost = MenuFrameCosts.begin()
		# A copy for a tile was never in the picture stage, which may not even exist yet.
		if _stage != null and thing.get_parent() == _stage:
			# Taken out of the stage with its sockets holding on (keep_seats): a prebuilt PC handed over here had every
			# part dropped, and its tile, and the copy that flies out of it, were an empty case.
			var seats := keep_seats(thing)
			rest_drivers(thing)
			_stage.remove_child(thing)
			give_back_seats(seats)
		MenuFrameCosts.end("hand remove", cost)
		for taker: Callable in _takers.duplicate():
			cost = MenuFrameCosts.begin()
			var took := taker.is_valid() and bool(taker.call(job, thing))
			MenuFrameCosts.end("hand take", cost)
			if took:
				return
	thing.queue_free()


## A color within a hair of black keeps no hue worth the name: a plug molded
## in black is stored as one or two steps of red, green and blue out of 255,
## unevenly, and under many times the light that is olive, maroon or navy. So
## where the picture taken in ordinary light (`dim`) was nearly black, the
## brighter one (`lit`) is made gray there; what had real color (a plug's
## brass pins, a red stripe) is left as it is, with a blend between.
static func _neutral_darks(lit: Image, dim: Image) -> void:
	var size := lit.get_size()
	for y in size.y:
		for x in size.x:
			var c := lit.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			# 0 where the thing was black, 1 where it was plainly something.
			var real := smoothstep(HUELESS_BELOW, HUELESS_BELOW * 3.0, dim.get_pixel(x, y).get_luminance())
			if real >= 1.0:
				continue
			var gray := c.get_luminance()
			lit.set_pixel(x, y, Color(lerpf(gray, c.r, real), lerpf(gray, c.g, real), lerpf(gray, c.b, real), c.a))


## How bright what this picture draws is, on average, over the pixels it
## covers: taken from a 16 px copy (a native shrink, not a loop over 65,000
## pixels on this thread). 1.0 for a picture of nothing.
static func _brightness(img: Image) -> float:
	var small := img.duplicate() as Image
	small.resize(16, 16, Image.INTERPOLATE_BILINEAR)
	var sum := 0.0
	var weight := 0.0
	for y in 16:
		for x in 16:
			var c := small.get_pixel(x, y)
			sum += c.get_luminance() * c.a
			weight += c.a
	return sum / weight if weight > 4.0 else 1.0


## The names a thing keeps its own cord under: the cable and plug a pad, a
## microphone, a multitap or an arcade's gear makes for itself, as a separate
## object in the ROOM (not under the thing), a moment after it appears.
const COMPANION_WORDS := ["cable", "cord", "lead"]


## Leave nothing of `thing` in the room, and bring in what belongs on it.
##
## A thing built for its picture is not in the room, but parts of it were:
##
##  - what its own sockets hold. A battery cover, a port cover, an Expansion
##    Pak and a Famicom's hardwired pads are objects of their own, put in the
##    ROOM and seated in a snap zone on the thing ("spawned like anything a
##    hand put down, so it saves"). A console built for its picture left them
##    in the player's room, where they were saved, and was pictured without
##    them. Each becomes part of the thing: out of the room, out of every
##    group, standing where it was seated. So a handheld is pictured with its
##    battery cover on.
##  - a plug seated in one of its sockets is the end of a CABLE, which is an
##    object in the room with a rope in it. That whole cable is freed: half a
##    cable is not a part of anything.
##  - the cord it made for itself (a field named for a cable, a cord or a lead). A pad takes its own with
##    it when it leaves; the GameCube's microphone does not, and every picture
##    of it left a real cable lying in the room, drawn across the menu.
##
## Only what the thing itself holds or names is touched, never "whatever turned
## up in the room meanwhile", which could be something the player spawned in
## that same moment. Called again a few frames on: some cords are made late.
## Returns how many things were brought in or freed.
static func free_companions(thing: Node) -> int:
	var count := 0
	# What its sockets hold, and then what THOSE hold (a pad in a well has a
	# cord of its own): until a pass finds nothing.
	for _pass in 4:
		var found := adopt_seated(thing)
		count += found
		if found == 0:
			break
	var owners: Array[Node] = [thing]
	owners.append_array(thing.find_children("*", "", true, false))
	for owner: Node in owners:
		if owner.get_script() == null:
			continue
		# Every field of its script named for a cable, a cord or a lead: a pad
		# calls its own _cable_instance, the N64's voice unit has a _mic_cable
		# and a _console_cable, and the next thing will call its another name.
		var fields := PackedStringArray()
		for prop: Dictionary in (owner.get_script() as Script).get_script_property_list():
			var prop_name := str(prop["name"])
			for word: String in COMPANION_WORDS:
				if prop_name.contains(word):
					fields.append(prop_name)
					break
		for field: String in fields:
			var cord: Variant = owner.get(field)
			# Asked before anything else: a cord freed a moment ago is still
			# what the field holds, and may not even be cast.
			if typeof(cord) != TYPE_OBJECT or not is_instance_valid(cord) or not (cord is Node):
				continue
			var node := cord as Node
			if node == thing or thing.is_ancestor_of(node) or node.is_queued_for_deletion():
				continue
			print("[Thumbs] %s's own %s (%s) is not for a picture: freed" % [owner.name, field, node.name])
			_out_of_the_room(node)
			count += 1
	return count


static func _out_of_the_room(node: Node) -> void:
	for group: StringName in node.get_groups():
		node.remove_from_group(group)
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.queue_free()


## Every socket in `thing` that holds something, let go of WITHOUT a drop: for moving `thing` out of the tree and into
## another place whole. A snap zone that leaves the tree drops what it holds (XRToolsSnapZone._exit_tree, there for a
## machine deleted with a plug in it), and a dropped part is unfrozen and falls: a prebuilt PC moved from the picture
## stage to its tile lost its board, its processor, its memory and its drives on the way. Hand the result to
## give_back_seats once it has left the tree.
static func keep_seats(thing: Node) -> Array:
	var kept: Array = []
	for node: Node in thing.find_children("*", "XRToolsSnapZone", true, false):
		var zone := node as XRToolsSnapZone
		var held: Variant = zone.get("picked_up_object")
		if typeof(held) == TYPE_OBJECT and is_instance_valid(held):
			kept.append([zone, held])
			zone.picked_up_object = null
	return kept


## What `thing`'s sockets hold stays where it is seated, as a plain child of its socket. A grab driver stands in the
## WORLD's frame and writes its own pose onto what it drives, and a picture's subject is stopped, so the driver never
## follows: once the thing stood in its tile, the driver put a PC's side panel back where the picture had been taken, full
## size, in front of the menu (2026-12-26). A shipped copy has no driver, so only a thing built here showed it.
static func rest_drivers(thing: Node) -> int:
	var rested := 0
	for node: Node in thing.find_children("*", "RemoteTransform3D", true, false):
		var driver := node as XRToolsGrabDriver
		if driver != null and not driver.remote_path.is_empty():
			driver.remote_path = NodePath("")
			rested += 1
	if rested > 0:
		print("[Thumbs] %s: %d seated part(s) go with it, their grab drivers at rest" % [thing.name, rested])
	return rested


## The sockets keep_seats let go of hold their parts again.
static func give_back_seats(kept: Array) -> void:
	for pair: Array in kept:
		var zone := pair[0] as XRToolsSnapZone
		if is_instance_valid(zone) and is_instance_valid(pair[1]):
			zone.picked_up_object = pair[1]


static func adopt_seated(thing: Node) -> int:
	var adopted := 0
	var tree := thing.get_tree() if thing.is_inside_tree() else null
	var room: Node = tree.current_scene if tree != null else null
	# A thing that makes its parts beside ITSELF (a prebuilt PC seats its board and drives from its own parent) made them
	# in the picture stage it stands in, not in the room: they are its companions there too. Left out, the PC was pictured
	# as an empty case and its parts stayed in the stage, in "spawned", and were saved into the player's room.
	var stage: Node = thing.get_parent()
	for node: Node in thing.find_children("*", "XRToolsSnapZone", true, false):
		var zone := node as XRToolsSnapZone
		# Asked before it is cast: a zone may still name what was just freed
		# (the cable its plug ended), and a freed object cannot be cast.
		var holding: Variant = zone.get("picked_up_object")
		if typeof(holding) != TYPE_OBJECT or not is_instance_valid(holding) or not (holding is Node3D):
			continue
		var held := holding as Node3D
		if held == thing or thing.is_ancestor_of(held) 				or held.is_queued_for_deletion():
			continue
		# The object in the room it is part of: itself, or the cable it ends.
		# Exactly those two shapes and no other: held is the room's child, or
		# the child of a room's child (a cable: room / Cable / Plug). Anything
		# else is not something this thing put in the room, and is LEFT ALONE.
		# The first version climbed until it reached a child of the room, and
		# for a part that hung anywhere under the menu, that child was the
		# menu's own panel: it freed the menu.
		var parent := held.get_parent()
		var whole: Node = null
		if parent != null and (parent == room or parent == stage):
			whole = held
		elif parent != null and parent.get_parent() != null and (parent.get_parent() == room or parent.get_parent() == stage) \
				and not (parent is Viewport) and not (parent is XRToolsViewport2DIn3D):
			whole = parent
		if whole == null:
			continue
		if whole.is_queued_for_deletion():
			continue
		if whole != held:
			print("[Thumbs] %s in %s is the end of %s, which is not for a picture: freed"
				% [held.name, zone.name, whole.name])
			_out_of_the_room(whole)
			adopted += 1
			continue
		# Where it sits in the zone's frame: the two are in different worlds
		# here (the room's and the picture's), and the numbers still agree.
		var seat := zone.global_transform.affine_inverse() * held.global_transform 			if held.is_inside_tree() and zone.is_inside_tree() else Transform3D.IDENTITY
		for group: StringName in held.get_groups():
			held.remove_from_group(group)
		var body := held as RigidBody3D
		if body != null:
			body.freeze = true
		# A PC board's processor and memory, still in the stage, stay seated through the move (keep_seats); the next
		# pass adopts them.
		var inner := keep_seats(held)
		if held.get_parent() != null:
			held.get_parent().remove_child(held)
		zone.add_child(held)
		held.transform = seat
		give_back_seats(inner)
		print("[Thumbs] %s in %s goes with its picture, not into the room" % [held.name, zone.name])
		adopted += 1
	return adopted


## A cable's picture is of its ENDS. A lead laid out whole is a thin line with
## a dot at each end, and what tells one cable from another is its plugs: so
## the cord is put out of sight and the plugs of each end stand side by side,
## tips up and leaning apart, each on a short stub of cord. True when `thing`
## was a cable and has been posed.
##
## A lead is a node with its plugs as bodies and a VerletRope between them. An
## AV lead names its plugs PlugA<n> / PlugB<n>; a mains lead and an AC adapter
## name theirs WallPlug and AppliancePlug / DcPlug. A plug's cord leaves along
## its local -Z, so its tip is +Z.
##
## Some have a box in the MIDDLE of the cord as well, a body that is no plug:
## an adapter's brick, a power strip, an extension's socket. It stands between
## the two ends, its long side up, with a stub of cord at each end it has a
## cord on, so the picture reads as the thing does: plug, brick, plug.
##
## Called on a thing whose scripts are stopped.
## How much of a cord a picture shows at each of its ends.
const STUB_LENGTH := 0.03


static func pose_cable(thing: Node3D) -> bool:
	var first: Array[Node3D] = []
	var last: Array[Node3D] = []
	var middle: Array[Node3D] = []
	var ropes: Array[Node3D] = []
	for child: Node in thing.get_children():
		var part := child as Node3D
		if part == null:
			continue
		var part_name := str(part.name)
		if part.is_class("VerletRope"):
			ropes.append(part)
		elif part is RigidBody3D and part_name.contains("Plug"):
			# The wall's end, or an AV lead's A end, goes on the left.
			if part_name.begins_with("PlugA") or part_name.begins_with("Wall"):
				first.append(part)
			else:
				last.append(part)
		elif part is RigidBody3D and part.visible:
			middle.append(part)
	if ropes.is_empty() or (first.is_empty() and last.is_empty()):
		return false
	for rope: Node3D in ropes:
		rope.visible = false
	# A stub is the color of the cord it stands for: the Wii U's is gray, and a
	# black stub on it was a different lead's. An adapter has two cords, the
	# wall's (AcRope) and the console's (DcRope); a part takes the one it is on.
	var stub_materials := {}
	var cord_material := func(rope: Node3D) -> StandardMaterial3D:
		var color: Variant = rope.get("rope_color") if rope != null else null
		var tone: Color = color if color is Color else Color(0.09, 0.09, 0.1)
		var key := tone.to_html()
		if not stub_materials.has(key):
			var made := StandardMaterial3D.new()
			made.albedo_color = Color(tone, 1.0)
			stub_materials[key] = made
		return stub_materials[key]
	var posed := {}
	# The way each cord leaves the part it ends on, in that part's frame, for a
	# plug whose cord goes out of its SIDE (an L plug's leg).
	var leaves := {}
	for rope: Node3D in ropes:
		for end: String in ["start", "end"]:
			var on: Variant = rope.get(end + "_node")
			var way: Variant = rope.get(end + "_exit_axis")
			if typeof(on) == TYPE_OBJECT and is_instance_valid(on) and way is Vector3:
				leaves[on] = way
	var at := 0.0
	# Tip up: a plug's +Z is turned to +Y, and each end leans away from the other.
	var up := Basis(Vector3.RIGHT, deg_to_rad(-90.0))
	for group: Array in [[first, 18.0], [middle, 0.0], [last, -18.0]]:
		var parts: Array = group[0]
		var is_middle: bool = parts == middle
		for part: Node3D in parts:
			var body := part as RigidBody3D
			if body != null:
				body.freeze = true
			part.top_level = false
			part.transform = Transform3D.IDENTITY
			var box := visual_box(part)
			if box.size.length() <= 0.00001:
				continue
			var stand := Basis(Vector3.FORWARD, deg_to_rad(float(group[1]))) * up
			# A body is stood on whichever of its sides is longest.
			var long_axis := Vector3.BACK
			# Only a body that lies along its cord (a brick, a strip, an
			# extension's socket: PowerStripBody). A headset has a cord too,
			# and stood "on its long side" it was pictured lying on its ear.
			if is_middle and not (part is PowerStripBody):
				stand = Basis.IDENTITY
				long_axis = Vector3.UP
			elif is_middle:
				if box.size.x >= box.size.y and box.size.x >= box.size.z:
					long_axis = Vector3.RIGHT
					stand = Basis(Vector3.BACK, deg_to_rad(90.0))
				elif box.size.y >= box.size.z:
					long_axis = Vector3.UP
					stand = Basis.IDENTITY
			# An L plug's leg points away from the rest of the lead, not across it.
			if not is_middle and leaves.has(part) and absf((leaves[part] as Vector3).z) < 0.5:
				var outward := -1.0 if parts == first else 1.0
				if (stand * (leaves[part] as Vector3)).x * outward < 0.0:
					stand = stand * Basis(Vector3.BACK, PI)
			# How wide it stands, once turned.
			var low := Vector3.INF
			var high := -Vector3.INF
			for i in 8:
				var corner := stand * (box.get_endpoint(i) - box.get_center())
				low = low.min(corner)
				high = high.max(corner)
			var wide := (high.x - low.x) + 0.008
			# Plugs of one end stand shoulder to shoulder: spaced by how wide
			# each is upright, not by how far it reaches once it leans (three
			# RCA plugs were set so far apart they came out a third the size).
			if not is_middle:
				wide = maxf(box.size.x, box.size.y) + 0.006
			part.transform = Transform3D(stand, Vector3(at + wide * 0.5, 0.0, 0.0) - stand * box.get_center())
			posed[part] = true
			at += wide
		if not parts.is_empty():
			at += 0.02
	# Each cord's two ends, where the ROPE says they are. A rope knows the node
	# each end is fixed to, where on it, and the way the cord leaves it
	# (start_node / start_anchor_offset / start_exit_axis, and the same for its
	# end): the very numbers the cord in the room is hung by. A stub stands on
	# each, so a pictured cord leaves its plug or its brick exactly where and
	# the way the real one does, whatever the thing's shape. They were guessed
	# from each part's box before (out of the middle of its longest side), which
	# put a wire through the foot of a wall adapter and beside a switch box's
	# own lead.
	#
	# A lead that FRAYS at an end (a composite lead: a tail to each of its three
	# plugs) has no node for that end at all: each tail's is in the rope's
	# per-tail slots, and where on the plug it is fixed is the plug's own
	# cable_anchor (CompositeCable hands the rope exactly that). Only the two
	# single ends were read, so such a lead was pictured as plugs with no cords.
	for rope: Node3D in ropes:
		# [the node an end is fixed to, where on it, the way the cord leaves it]
		var ends: Array = []
		for end: String in ["start", "end"]:
			var single: Variant = rope.get(end + "_node")
			if typeof(single) == TYPE_OBJECT and is_instance_valid(single):
				ends.append([single, rope.get(end + "_anchor_offset"), rope.get(end + "_exit_axis")])
				continue
			var tails: Variant = rope.get("fray_%s_groups" % end)
			if not (tails is PackedInt32Array) or not rope.has_method("get_fray_%s_node" % end):
				continue
			for tail: int in (tails as PackedInt32Array):
				var on: Variant = rope.call("get_fray_%s_node" % end, tail)
				if typeof(on) == TYPE_OBJECT and is_instance_valid(on):
					ends.append([on, (on as Object).get("cable_anchor"), null])
		for at_end: Array in ends:
			var held: Variant = at_end[0]
			if not (held is Node3D):
				continue
			var node := held as Node3D
			# The part of the thing this end is on.
			var part: Node = node
			while part != null and part.get_parent() != thing:
				part = part.get_parent()
			if part == null or not posed.has(part):
				continue
			var offset: Variant = at_end[1]
			var axis: Variant = at_end[2]
			var from := offset as Vector3 if offset is Vector3 else Vector3.ZERO
			var way := (axis as Vector3 if axis is Vector3 else Vector3.FORWARD)
			if way.length() < 0.001:
				way = Vector3.FORWARD
			way = way.normalized()
			var stub := MeshInstance3D.new()
			stub.name = "PictureStub"
			var cord := CylinderMesh.new()
			var radius: Variant = rope.get("tube_radius")
			var thick := clampf(float(radius) if radius is float else 0.003, 0.0015, 0.005)
			cord.top_radius = thick
			cord.bottom_radius = thick
			cord.height = STUB_LENGTH
			cord.radial_segments = 8
			cord.rings = 1
			cord.material = cord_material.call(rope)
			stub.mesh = cord
			# A cylinder's length is its Y: laid along the way the cord leaves,
			# starting where it is fixed.
			var side := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
			stub.transform = Transform3D(Basis(side, way, side.cross(way)), from + way * STUB_LENGTH * 0.5)
			node.add_child(stub)
	return true


## The box round everything `thing` draws, in its own frame, or an empty one.
static func visual_box(thing: Node3D) -> AABB:
	var box := AABB()
	var any := false
	var inv := thing.global_transform.affine_inverse() if thing.is_inside_tree() else Transform3D()
	for node: Node in thing.find_children("*", "VisualInstance3D", true, false):
		var vi := node as VisualInstance3D
		if not (vi is MeshInstance3D or vi is Label3D) or not _drawn_under(thing, vi):
			continue
		var to_thing := inv * vi.global_transform if thing.is_inside_tree() else _local_to(thing, vi)
		var part := to_thing * vi.get_aabb()
		if part.size.length() <= 0.00001:
			continue
		box = part if not any else box.merge(part)
		any = true
	return box


## Is `node` drawn, as far as `root` can say: itself and everything between it
## and `root` visible. Its own flag is not enough: a pad's hand poses and a
## dressed thing's stand-in are whole hidden branches of visible meshes, and
## counted in the box they made a picture of a small thing off in one corner.
##
## Nor is anything under a top_level node (drawn in the world's frame, not the
## thing's) or a HeldHint (the tooltip over a held thing): a captive pad seated in
## its console's holster says "grip + trigger: Drop", and that panel was copied
## into the Intellivision's tile, floating over the console (2026-12-14).
static func _drawn_under(root: Node3D, node: Node3D) -> bool:
	var at: Node = node
	while at != null and at != root:
		if at is Node3D and not (at as Node3D).visible:
			return false
		if at is HeldHint or (at != node and at is Node3D and (at as Node3D).top_level):
			return false
		at = at.get_parent()
	return true


## Every tooltip under a thing that only a thing in the ROOM shows (HeldHint) hidden
## and stopped, so it is in no picture and no copy. Returns how many.
static func hide_hints(thing: Node) -> int:
	var hidden := 0
	for node: Node in thing.find_children("*", "", true, false):
		if node is HeldHint:
			(node as HeldHint).visible = false
			node.process_mode = Node.PROCESS_MODE_DISABLED
			hidden += 1
	return hidden


## `node`'s transform in `root`'s frame, for a tree that is not in the scene.
static func _local_to(root: Node3D, node: Node3D) -> Transform3D:
	var out := Transform3D()
	var at: Node = node
	while at != null and at != root:
		if at is Node3D:
			out = (at as Node3D).transform * out
		at = at.get_parent()
	return out


## A class is slow once three of its bakes have been over the budget and those
## are most of them. Not an average: a kind pays once for things that are not
## its fault (the first of a body reads its label's shape back from the
## renderer, the first with art compiles a material), and one of those would
## carry an average over the line by itself.
func _is_slow(cost_class: String) -> bool:
	var cost: Array = _costs.get(cost_class, [0, 0])
	return int(cost[1]) >= 3 and int(cost[1]) * 2 > int(cost[0])


func _note_cost(cost_class: String, ms: float) -> void:
	if not _costs.has(cost_class):
		# The first of a kind is not counted: it paid for the scene and the model.
		_costs[cost_class] = [0, 0]
		return
	var was_slow := _is_slow(cost_class)
	var cost: Array = _costs[cost_class]
	cost[0] = int(cost[0]) + 1
	if ms > slow_msec():
		cost[1] = int(cost[1]) + 1
	if not was_slow and _is_slow(cost_class):
		print("[Thumbs] %s is slow to build here (%d of %d over %.0f ms): %s"
			% [cost_class, int(cost[1]), int(cost[0]), slow_msec(),
			"no more are made this run in front of the player" if _on_quest() else "they are made one at a long rest"])


func _fail(key: String, rom_path: String, why: String) -> void:
	print("[Thumbs] no picture for %s: %s" % [rom_path.get_file(), why])
	_failed[key] = true
	_queued.erase(key)
	_next_at_msec = Time.get_ticks_msec() + rest_msec()
	_busy = false


## `thing`, built and not yet in the tree, is going to be looked at and nothing else: it is
## frozen, taken out of its groups and stripped of its layers the moment it is in (above, and
## MenuTileStage._strip). So what only a thing in the ROOM needs is not made for it at all:
## its hover outlines (PickableHighlight.META_PICTURE) and its collision. A shape that is
## disabled before it enters the tree is never given to the physics server; left on, a console's
## twelve were 196 ms of the frame it was built in, and its outlines 70 (the N64, measured with
## game_menu_probe --build-profile; performance.md, 2026-12-05).
func _as_picture_subject(thing: Node3D) -> void:
	thing.set_meta(PickableHighlight.META_PICTURE, true)
	var off := 0
	for node: Node in thing.find_children("*", "CollisionShape3D", true, false):
		(node as CollisionShape3D).disabled = true
		off += 1
	for node: Node in thing.find_children("*", "CollisionPolygon3D", true, false):
		(node as CollisionPolygon3D).disabled = true
		off += 1
	if off > 12:
		print("[Thumbs] %s: %d collision shapes left out of its build (it is only looked at)" % [thing.name, off])


## The thing itself, as the menu would spawn it, not yet in the tree.
func _build(job: Dictionary) -> Node3D:
	if job.has("token"):
		if not token_builder.is_valid():
			return null
		return await token_builder.call(str(job["token"]))
	var systemid: String = job["systemid"]
	var rom_path: String = job["rom_path"]
	var label: String = job["label"]
	if bool(job["as_case"]):
		return await _build_case(systemid, rom_path, label)
	# What a press spawns, by the rules SpawnMenuController spawns by
	# (_on_spawn_cartridge_requested). A dump that is an ADAPTER (a Super Game
	# Boy, told by its header) is that unit, and under satellaview the BS-X's
	# own ROM is the BS-X cartridge: neither is a plain cartridge with a label, which is
	# what each was pictured as while a press gave the real thing.
	var adapter := ExpansionCatalog.adapter_for_rom(rom_path)
	if adapter.is_empty() and systemid == "satellaview":
		match BsxPack.kind_of(rom_path):
			BsxPack.KIND_SHELL:
				adapter = "bsx_cart"
			BsxPack.KIND_GAME:
				systemid = "snes"
	if not adapter.is_empty():
		var unit := (load(EXPANSION_SCENE) as PackedScene).instantiate() as RetroExpansion
		unit.expansion_id = adapter
		unit.rom_path = rom_path
		# In the shell of the dump's market, as SpawnMenuController spawns it.
		var market_shell := ExpansionCatalog.variant_for_rom(adapter, rom_path)
		if not market_shell.is_empty():
			SystemModelRegistry.set_variant_of(unit, market_shell)
		print("[Thumbs] %s is pictured as the unit it spawns as: %s, shell %s" % [rom_path.get_file(), adapter,
			market_shell if not market_shell.is_empty() else "as it comes"])
		return unit
	return await build_medium(systemid, rom_path, label)


## A game's cartridge or disc as a press spawns it, built and not placed, in the
## body and shell `options` ask for (a hold card's: body_region, shell_preset,
## shell_color, shell_flake), which with none are the ROM's own.
func build_medium(systemid: String, rom_path: String, label: String, options: Dictionary = {}) -> RetroCartridge:
	var body_region := str(options.get("body_region", ""))
	var shell_preset := StringName(str(options.get("shell_preset", "")))
	# As SpawnMenuController spawns one: its body off the loader threads first.
	# The press's own rule (SpawnForm): an arcade game's CHD and a NAOMI GD-ROM
	# game are discs too, and a CHD has no cartridge body to read.
	var is_disc := SpawnForm.is_disc(systemid, rom_path)
	var body := "" if SpawnForm.is_arcade_disc(systemid, rom_path) \
		else RetroCartridge.body_model_for(systemid, rom_path, body_region, shell_preset)
	if not body.is_empty() and ResourceLoader.exists(body):
		await ModelWarmer.acquire(body)
	var sticker := SnesCartShell.rear_sticker_file(body, systemid, rom_path)
	if not sticker.is_empty():
		await ModelWarmer.acquire(sticker)
	await _prepare_label(systemid, rom_path)
	# A Pico book's pictures, read off this thread, so the cartridge paints them as it is made and its copy has them.
	if systemid == PicoStoryware.SYSTEMID:
		await PicoStoryware.prepare(rom_path)
	var scene := CART_SCENE
	if is_disc:
		scene = UMD_DISC_SCENE if systemid == "psp" else (V_DISC_SCENE if systemid == "vflash" else DISC_SCENE)
	var cart := (load(scene) as PackedScene).instantiate() as RetroCartridge
	cart.rom_path = rom_path
	cart.game_label = label
	cart.systemid = systemid
	cart.body_region = body_region
	cart.shell_preset = shell_preset
	cart.shell_color = str(options.get("shell_color", ""))
	cart.shell_flake = bool(options.get("shell_flake", false))
	cart.media_kind = MediaForm.kind_for(systemid, rom_path)
	cart.for_picture = true
	return cart


## Decode the game's label off the main thread and leave it where the
## cartridge will look for it (MediaDimensions.prepared_labels), so building
## the cartridge does not read and mipmap a scan on this thread.
func _prepare_label(systemid: String, rom_path: String) -> void:
	if ArcadeProfiles.is_cabinet_system(systemid):
		return
	var paths: Array = MediaDimensions.media_image_paths(systemid, rom_path, "label")
	if paths.is_empty():
		return
	# The game's label already made (its cartridge in the room, another tile): the same texture, nothing decoded.
	var key := MediaDimensions.media_key(systemid, rom_path, "label")
	var have := MediaArtCache.find(key, true)
	if have != null:
		MediaDimensions.prepared_labels[rom_path] = have
		return
	var box: Array = []
	var size := [Vector2i.ZERO]
	var lock := Mutex.new()
	BackgroundTask.start(func() -> void:
		var img: Image = null
		for path: String in paths:
			img = Image.load_from_file(path)
			if img != null:
				break
		if img != null:
			# Kept at a tile's size and compressed (MediaArtCache), made here off the main thread.
			size[0] = MediaArtCache.finish(img, true)
		lock.lock()
		box.append(img)
		lock.unlock(), false, "menu thumbnail label")
	while true:
		lock.lock()
		var done := not box.is_empty()
		lock.unlock()
		if done:
			break
		await get_tree().process_frame
	var decoded := box[0] as Image
	if decoded != null:
		MediaDimensions.prepared_labels[rom_path] = MediaArtCache.adopt(key, decoded, size[0], true)


func _build_case(systemid: String, rom_path: String, label: String) -> Node3D:
	var discs := GameCase.disc_slots(rom_path, GameCase.disc_total_of(systemid, rom_path))
	var panels := RetroGameCase.box_panel_paths(systemid, rom_path)
	var art := RetroGameCase.box_art_path(systemid, rom_path)
	var img: Image = null
	if panels.is_empty() and not art.is_empty():
		img = await RetroGameCase.decode_image(get_tree(), art)
	var size := Vector2i(img.get_width(), img.get_height()) if img != null \
		else RetroGameCase.box_size(systemid, rom_path)
	var pick := GameCase.pick(systemid, GameCase.market_of(systemid, rom_path), discs.size(), size,
		GameCase.release_of(systemid, rom_path))
	var models := GameCaseModel.model_paths(str(pick["family"]), str(pick["variant"]))
	ModelWarmer.prefetch(Array(models))
	if not panels.is_empty():
		img = await RetroGameCase.decode_panels(get_tree(), panels, str(pick["variant"]), str(pick["family"]))
		if img == null and not art.is_empty():
			img = await RetroGameCase.decode_image(get_tree(), art)
	for path: String in models:
		await ModelWarmer.acquire(path)
	var c := (load(GAME_CASE_SCENE) as PackedScene).instantiate() as RetroGameCase
	c.rom_path = rom_path
	c.game_label = label
	c.systemid = systemid
	c.case_family = str(pick["family"])
	c.case_variant = str(pick["variant"])
	c.case_color = str(pick["color"])
	c.box_image = img
	c.for_picture = true
	c.picture_discs = discs
	return c


## Stand the camera where the whole of `thing` fills the picture. False when it
## draws nothing.
func _frame(thing: Node3D, kind: String) -> bool:
	return frame_camera(_camera, thing, kind)


## What a picture is taken with, put into `viewport`: the light a thing is shown
## in, the camera and the node things stand under. {env, camera, sun, stage}.
## One definition, so a picture drawn elsewhere (a hold card's body tiles,
## CartBodyTile) is lit as a tile's is.
static func dress_stage(viewport: SubViewport) -> Dictionary:
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var camera := Camera3D.new()
	camera.environment = env
	camera.fov = FOV
	camera.near = 0.01
	camera.far = 10.0
	# Never eased between where it was and where it is: the project smooths
	# what moves between physics ticks, and a camera put in front of one thing
	# after another was DRAWN where it had stood for the thing before. Every
	# picture was taken from its neighbor's camera: a small thing after a big
	# one came out a speck, a big one after a small one came out cropped.
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	viewport.add_child(camera)
	# The flag: make_current() does not work inside a SubViewport.
	camera.current = true

	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = false
	sun.light_energy = 0.55
	sun.rotation_degrees = Vector3(-38.0, 28.0, 0.0)
	viewport.add_child(sun)

	var stage := Node3D.new()
	stage.name = "Stage"
	# Not a room prop (PropLighting): a thing is drawn and copied as it is.
	stage.set_meta(PropLighting.META_SKIP, true)
	stage.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	viewport.add_child(stage)
	return {"env": env, "camera": camera, "sun": sun, "stage": stage}


## The kind of picture a game's own medium takes: a disc's, a cartridge's, or that of a
## cartridge whose label is upside down in its slot (RetroCartridge.label_reads_down).
static func medium_kind(thing: Node) -> String:
	if thing is RetroDisc:
		return "disc"
	var cart := thing as RetroCartridge
	return CARTRIDGE_DOWN if cart != null and RetroCartridge.label_reads_down(cart.systemid) else "cartridge"


## Stand `camera` where `thing` fills its picture, seen as its `kind` is (VIEW_FROM).
static func frame_camera(camera: Camera3D, thing: Node3D, kind: String) -> bool:
	var box := visual_box(thing)
	if box.size.length() <= 0.00001:
		return false
	var center := thing.global_transform * box.get_center()
	var from: Vector3 = (thing.global_transform.basis * (VIEW_FROM[kind] as Vector3)).normalized()
	var up := Vector3.FORWARD if absf(from.y) > 0.95 else Vector3.UP
	if kind == CARTRIDGE_DOWN:
		up = -thing.global_transform.basis.y.normalized()
	# The camera's own axes from where it will look, then the nearest it can
	# stand with every corner of the box inside the picture. A sphere round the
	# box is simpler and leaves a flat thing (a case, a disc) a third of the frame.
	var look := Basis.looking_at(-from, up)
	var slope := tan(deg_to_rad(FOV * 0.5)) * 0.92
	var distance := 0.0
	var depth := 0.0
	for i in 8:
		var corner := thing.global_transform * box.get_endpoint(i) - center
		var x := absf(corner.dot(look.x))
		var y := absf(corner.dot(look.y))
		var toward := corner.dot(look.z)
		distance = maxf(distance, toward + maxf(x, y) / slope)
		depth = maxf(depth, absf(toward))
	distance = maxf(distance, 0.02)
	camera.near = maxf(0.005, distance - depth * 1.5 - 0.01)
	camera.far = distance + depth * 2.0 + 0.05
	camera.global_transform = Transform3D(look, center + from * distance)
	return true


## A built thing put on a picture's `stage` as a bake puts one on its own: in no
## group, frozen, given the frames its label takes to arrive, then stopped.
## False when it left on the way.
func stand_for_picture(thing: Node3D, stage: Node3D) -> bool:
	for group: StringName in thing.get_groups():
		thing.remove_from_group(group)
	var body := thing as RigidBody3D
	if body != null:
		body.freeze = true
	stage.add_child(thing)
	# It joins groups as it enters the tree: out of them again.
	for group: StringName in thing.get_groups():
		thing.remove_from_group(group)
	for i in 2:
		await get_tree().process_frame
	if not is_instance_valid(thing):
		return false
	if not await _await_late_art(thing):
		# Its pictures never came: it is not shown as it is.
		if is_instance_valid(thing):
			thing.queue_free()
		return false
	if not is_instance_valid(thing):
		return false
	thing.process_mode = Node.PROCESS_MODE_DISABLED
	hide_hints(thing)
	return true


## The picture just drawn. Asked of the renderer WITHOUT stalling the frame for
## it where that is possible, and the first time checked against the way that
## stalls: if the two ever differ, only the stalling way is used after.
func _read_back() -> Image:
	_read_ms = 0.0
	# An answer that comes after its read gave up is that read's, not this one's:
	# taken here it put one thing's picture on another's tile.
	while _reads_out > 0 and _read_late < 120:
		await get_tree().process_frame
		_read_late += 1
	_read_late = 0
	_reads_out = 0
	_read_answer = {}
	var began := Time.get_ticks_usec()
	_reads_out += 1
	# Queued on the render thread and answered a frame or two later; a renderer
	# that cannot (headless, an unmapped format) answers at once, read the old way.
	AsyncTextureRead.request(_viewport.get_texture(), self, &"_on_picture_read")
	var waited := 0
	while not _read_answer.has("image") and waited < 40:
		await get_tree().process_frame
		waited += 1
	var img: Image = _read_answer.get("image")
	if img == null:
		img = _viewport.get_texture().get_image()
		_read_ms = (Time.get_ticks_usec() - began) / 1000.0
	return img


var _read_answer: Dictionary = {}
## Reads asked for and not answered yet, and the frames the next one has waited for them.
var _reads_out := 0
var _read_late := 0


func _on_picture_read(data: PackedByteArray, width: int, height: int, format: int) -> void:
	_reads_out = maxi(0, _reads_out - 1)
	_read_answer["image"] = AsyncTextureRead.image_from(data, width, height, format)
