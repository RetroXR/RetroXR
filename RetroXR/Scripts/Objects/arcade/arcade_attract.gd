## ArcadeAttract -- a switched-on cabinet that shows its game instead of running it.
##
## A cabinet that is on but unused would load a core and a ROM just to sit in the game's own attract
## screen. With the option on, switching it on starts THIS instead: the game's scraped video snap
## (else its title screen, else its wheel, else its cover) looped on the glass, with the sound in
## the room. The core and ROM start only when somebody uses the cabinet (a coin, a panel pressed, a
## gun or pad taken in hand) and go away again after IDLE_SECONDS of nobody (libretro has no
## game-over signal, MAME and FinalBurn expose none, so idleness is what we can know).
##
## The option is a global pref with a per-cabinet override (`wanted`). Nothing here runs for a cabinet that is
## off, or that the option does not apply to: this node only exists once a cabinet has attracted, and only a
## cabinet that is attracting is ranked. A video costs a decoder's threads and its memory, about a tenth of a
## fast PC's core and more of a Quest's, so a room has `video_cap()` of them and no more (`plan`):
##   - the screens the player can see first, the nearest and the most looked at of them (`weight`), read through
##     the real projection of each eye;
##   - what is left over goes to cabinets out of view but within hearing (`MAX_AUDIO`), up to `HEARD`,
##     for their sound; every other cabinet holds its still;
##   - a screen in view uploads a frame, one out of view does not.
## A cabinet has a player only while it holds one of those places (and LINGER_MSEC after, paused, for a head
## that turns back). It was one each from the moment it was switched on: thirty cabinets were thirty libVLC
## instances with ten threads and 60 MB apiece, and opening them all at once held the game for good.
## A player is opened, looped and closed on a worker: each is 10-20 ms of a PC's main thread.
## The sound is one mono voice per cabinet (a real arcade cabinet's speaker is), pulled EVERY frame: a
## voice keeps only a short queue, and serving it in gulps (it was every 0.1 s past 6 m) made it stutter.
## Volume and direction are the emitter's own, per frame; a cheaper law for far cabinets was left out, as
## it would not have changed what a frame costs.
##
## RetroSystem owns the state (`attracting`) and the entry points; this node owns the picture.
class_name ArcadeAttract
extends Node

const GROUP := &"arcade_attract"

## Seconds with nobody at the cabinet before its core is put away and the attract returns.
const IDLE_SECONDS := 120.0
## How often the room is re-ranked (nearest first), and how often a far cabinet pulls its sound.
const ARBITRATE_INTERVAL := 0.15
## Where a cabinet stops being heard, and how far back it must come before it is heard again (a
## cabinet at the edge must not pause and resume with every step).
const MAX_AUDIO := 15.0
const AUDIO_HYSTERESIS := 1.0
## How loud a cabinet's video plays, percent of the video's own level (libVLC's scale): a touch under the
## video as recorded (about -3 dB), because an attract video is mastered loud and covered the cabinets that
## are actually running when both were heard at once.
const VIDEO_VOLUME := 70
## video_cap() where the player wants no limit (AppPrefs.ATTRACT_NO_LIMIT): more than any room holds.
const NO_CAP := 1 << 20
## How many of the videos may be cabinets that are only heard.
const HEARD := 4
## A screen off to the side counts as farther than it is, by this much of its distance at 90 degrees from the gaze.
const GAZE_PULL := 1.5
## A cabinet that plays keeps its place this far past the player's own limit (AppPrefs.arcade_attract_range), metres: one at
## the edge must not open and close its video with every step.
const RANGE_SLACK := 0.5
## A cabinet that plays counts as this much of its distance, so two alike do not take turns.
const KEEP_PLAYING := 0.8
## A cabinet that plays loses its place only once it has been without one this long on end: somebody at a game leans and
## glances about, and the cabinets beside it must not stop and start with that.
const HOLD_MSEC := 1500
## A cabinet must be wanted this long before a player is opened for it (a turning head sweeps over many).
const SETTLE_MSEC := 300
## A paused player is kept this long for a head that turns back, and never more of them than play.
const LINGER_MSEC := 8000
## Videos a Quest 3 decodes in hardware at once (H.264, measured); the next one is the CPU's for as long as it plays. A paused
## player holds its decoder too.
const DECODERS_ANDROID := 16
## What stands in the way of a screen: the room and loose things, other cabinets among them. Nothing held (layer 17).
const SIGHT_MASK := (1 << 0) | (1 << 2)
## Where on the glass it is looked for, in halves of its size: a screen with any of these in sight is seen.
const SIGHT_POINTS: Array[Vector2] = [Vector2.ZERO, Vector2(-0.8, 0.8), Vector2(0.8, 0.8), Vector2(-0.8, -0.8), Vector2(0.8, -0.8)]
## How long the app waits for a player that is being opened or closed when its cabinet leaves the room.
const HANDOVER_WAIT_MSEC := 2000
## How far past the picture's edge, as a fraction of the picture, the glass may be and still count as in view.
const VIEW_MARGIN := 0.15
## The glass is tilted and framed; its box is taken a little larger than its size.
const GLASS_GROW := 1.3
## The visible glass of a cabinet's monitor, metres (ArcadeScreenModule.glass_size).
const GLASS_SIZE := Vector2(0.38, 0.285)

## Override values on RetroSystem.attract_override.
const OVERRIDE_FOLLOW := 0
const OVERRIDE_ON := 1
const OVERRIDE_OFF := 2

const VIDEO_EXTS := [".mp4", ".mkv", ".webm", ".avi", ".mov"]
## The scraper's folders (rom_media.gd SCRAPED_DIRS).
const VIDEO := "video"
const TITLE := "title"
const WHEEL := "wheel"
const BOX := "box"

## Audio tiers (audio_tier).
enum Tier { SILENT, NEAR }

## A suite hands a ROM its picture without writing the player's data root. Empty in the app.
static var test_still: Dictionary = {}
## A suite says whether this build can play a video: -1 asks the build (VlcPlayer), 0 no, 1 yes.
static var video_support_override: int = -1

## A suite's stand-in for VlcPlayer: a Callable that makes one. Not set in the app.
static var test_player: Callable = Callable()
## A probe says how many videos play at once: -1 the player's choice, else this many.
static var videos_override: int = -1
static var decoders_override: int = -1
## Off is a probe's control leg: a covered screen ranks as any other.
static var ask_covered := true

static var _rank_msec: int = -100000
## The limits last written to the log.
static var _limits_said := ""
## What the player looks through, read once a frame for every cabinet.
static var _views_frame: int = -1
static var _views_now: Array = []
## Players being closed on a worker (see _hand_over).
static var _closing: Array = []

## Games whose video the cabinets want and nobody has asked the scraper for yet (rom path -> the board's
## system). The scraper lives in the spawn menu, which a room restore can be well ahead of: a cabinet that
## comes back already switched on asks before there is anyone to ask. The menu takes these as soon as it
## is up (SpawnMenu2D._init_scraper), and takes each one the moment it is asked for.
static var pending_media: Dictionary = {}

var active: bool = false
var _host: Node3D = null
## The player, while this cabinet has one and the main thread owns it: null while a worker opens or closes it.
var _vlc: RefCounted = null
var _unseen_msec := 0            # since when it plays for its sound alone, 0 while it is seen
var _sound_only := false         # its picture is not decoded
## The hand-over in flight that brings a player back here (_hand_over), or empty.
var _coming: Dictionary = {}
var _wanted_msec: int = 0
var _paused_msec: int = 0
var _lost_msec: int = 0          # since when it plays without a place of its own (keep_places)
## The last picture of the video: what shows while it is opened again to loop, or paused with no still.
var _last_frame: Texture2D = null
var _emitter: SpatialAudioEmitter = null
var _still: Texture2D = null
var _has_video: bool = false
var _video_path: String = ""
var _media_key: String = ""
## The search for media in flight (load_media): only the last one asked for is listened to.
var _look: int = 0
var _opened_msec: int = 0
var _tier: int = Tier.NEAR
var _in_view: bool = true
var _playing: bool = false
var _idle: float = 0.0


# ── the rules: pure, so a suite can ask them ────────────────────────────────

## The option as this cabinet sees it: its own override, else the global pref.
static func effective_pref(pref: bool, override_mode: int) -> bool:
	match override_mode:
		OVERRIDE_ON:
			return true
		OVERRIDE_OFF:
			return false
	return pref


## Whether a switched-on cabinet shows its game instead of running it. A cabinet with no game (or bay)
## behaves as it always did, a console cabled to its A/V input owns the screen, and a netplay session
## runs the real core on every peer.
static func wanted(pref: bool, override_mode: int, has_game: bool, external: bool, netplay: bool) -> bool:
	return effective_pref(pref, override_mode) and has_game and not external and not netplay


## Is the glass inside what a view SEES? `views` is what the player looks through: one { "xf": the eye's
## world transform, "proj": its projection } for a desktop camera, TWO for a headset, whose eyes are each
## far wider than a flat screen's field of view and not symmetric (Quest 3: about 110 deg across, less
## up and down, each eye turned a little outward). `screen_xf` is the glass (its +Z the way it faces),
## `size` its width and height in metres.
##
## The glass is a RECTANGLE: its four corners go through each view's projection and the box they cover on
## the picture is tested against the picture, so a screen close enough to fill the view, or standing half
## out of it at the edge, counts as seen, and a point test on its centre would say it was not. Grown by
## VIEW_MARGIN (a fraction of the picture) because a head turns faster than a decode can be woken.
## From behind it is the cabinet's back, never the glass.
static func screen_in_view(views: Array, screen_xf: Transform3D, size: Vector2) -> bool:
	var normal := screen_xf.basis.z
	var right := Vector3.ZERO
	var up := Vector3.ZERO
	for view: Dictionary in views:
		if normal.dot((view["xf"] as Transform3D).origin - screen_xf.origin) <= 0.0:
			continue
		var clip: Projection = view["clip"] if view.has("clip") else _world_to_picture(view)
		var o := screen_xf.origin
		var middle: Vector4 = clip * Vector4(o.x, o.y, o.z, 1.0)
		# The middle of the glass on the picture settles it, and that is nearly every glass in view.
		if middle.w > 0.0001 and absf(middle.x) <= middle.w and absf(middle.y) <= middle.w:
			return true
		if right == Vector3.ZERO:
			right = screen_xf.basis.x.normalized() * (size.x * 0.5 * GLASS_GROW)
			up = screen_xf.basis.y.normalized() * (size.y * 0.5 * GLASS_GROW)
		if _rect_in_picture(middle, clip * Vector4(right.x, right.y, right.z, 0.0), clip * Vector4(up.x, up.y, up.z, 0.0)):
			return true
	return false


## The world straight onto a view's picture (before the divide): one matrix a view, the same for every glass.
static func _world_to_picture(view: Dictionary) -> Projection:
	return (view["proj"] as Projection) * Projection((view["xf"] as Transform3D).affine_inverse())


## The glass on one view's picture, as its middle and half its width and height there: do the box its corners cover and the
## picture overlap?
static func _rect_in_picture(middle: Vector4, right: Vector4, up: Vector4) -> bool:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var behind := 0
	for clip: Vector4 in [middle - right - up, middle - right + up, middle + right - up, middle + right + up]:
		if clip.w <= 0.0001:
			behind += 1
			continue
		var at := Vector2(clip.x, clip.y) / clip.w
		lo = lo.min(at)
		hi = hi.max(at)
	if behind == 4:
		return false
	# A corner behind the eye stretches the box without limit: with the others in front, the glass crosses
	# the view's plane and is as good as seen.
	if behind > 0:
		return true
	var edge := 1.0 + VIEW_MARGIN
	return hi.x >= -edge and lo.x <= edge and hi.y >= -edge and lo.y <= edge


## The `max_videos` nearest of `dists` (metres), as indices. Ties go to the lower index so the choice
## does not flicker between two cabinets at the same distance.
static func pick_budget(dists: PackedFloat32Array, max_videos: int) -> PackedInt32Array:
	var order: Array[int] = []
	for i in dists.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		if is_equal_approx(dists[a], dists[b]):
			return a < b
		return dists[a] < dists[b])
	var out := PackedInt32Array()
	for k in mini(maxi(max_videos, 0), order.size()):
		out.append(order[k])
	return out


## Which cabinets play, as indices, `cap` at most: those in view first (least `weights` first), then those in view with
## something in front of them (`covered`), then with what is left those out of view but within hearing, to `heard`.
## `silent[i]` is true past hearing range.
static func plan(weights: PackedFloat32Array, in_view: Array, silent: Array, cap: int, heard: int, covered: Array = []) -> PackedInt32Array:
	var seen_w := PackedFloat32Array()
	var seen_idx := PackedInt32Array()
	var covered_w := PackedFloat32Array()
	var covered_idx := PackedInt32Array()
	var heard_w := PackedFloat32Array()
	var heard_idx := PackedInt32Array()
	for i in weights.size():
		if in_view[i] and not covered.is_empty() and covered[i]:
			covered_w.append(weights[i])
			covered_idx.append(i)
		elif in_view[i]:
			seen_w.append(weights[i])
			seen_idx.append(i)
		elif not silent[i]:
			heard_w.append(weights[i])
			heard_idx.append(i)
	var out := PackedInt32Array()
	for k in pick_budget(seen_w, cap):
		out.append(seen_idx[k])
	for k in pick_budget(covered_w, cap - out.size()):
		out.append(covered_idx[k])
	for k in pick_budget(heard_w, mini(heard, cap - out.size())):
		out.append(heard_idx[k])
	return out


## Which cabinets have a place once those that `hold` one keep it for HOLD_MSEC after the plan gave it away. `lost[i]` is since
## when `i` has been without (0: it is not), written here; `may_stay[i]` is false for one that is to stop at once. `cap` still
## stands: what the plan chose last waits for the place.
static func keep_places(planned: PackedInt32Array, weights: PackedFloat32Array, hold: Array, may_stay: Array, lost: PackedInt64Array, now: int, cap: int) -> PackedInt32Array:
	var kept_w := PackedFloat32Array()
	var kept_idx := PackedInt32Array()
	for i in weights.size():
		if planned.has(i) or not hold[i] or not may_stay[i]:
			lost[i] = 0
			continue
		if lost[i] == 0:
			lost[i] = now
		if now - lost[i] < HOLD_MSEC:
			kept_w.append(weights[i])
			kept_idx.append(i)
	var out := planned.duplicate()
	for k in range(out.size() - 1, -1, -1):
		if out.size() + kept_idx.size() <= cap:
			break
		if not hold[out[k]]:
			out.remove_at(k)
	for k in pick_budget(kept_w, cap - out.size()):
		out.append(kept_idx[k])
	return out


## How far a cabinet counts as being when the places are given out: its distance, more the farther it is from the
## middle of the gaze (`facing`: the cosine of that angle), and less while it plays.
static func weight(distance: float, facing: float, playing: bool) -> float:
	var w := distance * (1.0 + GAZE_PULL * (1.0 - clampf(facing, 0.0, 1.0)))
	return w * KEEP_PLAYING if playing else w


## How the sound is served at `distance`: not at all past hearing, else in full. `was_silent` keeps a
## cabinet at the edge of hearing from switching with every step: it comes back a metre inside.
static func audio_tier(distance: float, was_silent: bool = false) -> int:
	var edge := MAX_AUDIO - (AUDIO_HYSTERESIS if was_silent else 0.0)
	return Tier.SILENT if distance >= edge else Tier.NEAR


## Is a cabinet near enough to play at all, by the player's own limit in metres (ATTRACT_NO_LIMIT: there is none)?
static func in_range(distance: float, limit: float, playing: bool) -> bool:
	return limit < 0.0 or distance <= limit + (RANGE_SLACK if playing else 0.0)


## How many videos the room plays at once, by the player's own limit.
static func video_cap() -> int:
	var choice := videos_override if videos_override >= 0 else AppPrefs.arcade_attract_videos
	return choice if choice >= 0 else NO_CAP


## How many players can hold a hardware decoder at once.
static func decoders() -> int:
	if decoders_override >= 0:
		return decoders_override
	return DECODERS_ANDROID if OS.has_feature("android") else NO_CAP


## Can this build play a video at all? libVLC is the one backend (vlc-godot), and it is not built
## everywhere (macOS has none yet): there a game's video is as good as no video.
static func can_play_video() -> bool:
	if video_support_override >= 0:
		return video_support_override == 1
	return ClassDB.class_exists("VlcPlayer")


## What a game shows, best first: { "kind": "video" | "image" | "", "path": String, "folder": String }.
## A video snap (when this build can play one), else the title screen (a screenshot of the game where
## ScreenScraper had no title: the scraper files it in the same slot), else the wheel, else the cover
## (the box front, else the label). The game's own screen always comes before its logo.
static func resolve_media(systemid: String, rom_path: String) -> Dictionary:
	if can_play_video():
		var video := MediaDimensions.media_file_path(systemid, rom_path, VIDEO, PackedStringArray(VIDEO_EXTS))
		if not video.is_empty():
			return {"kind": "video", "path": video, "folder": VIDEO}
	for folder in [TITLE, WHEEL, BOX, "label"]:
		var img := MediaDimensions.media_file_path(systemid, rom_path, folder,
			PackedStringArray([".png", ".jpg", ".jpeg", ".webp"]))
		if not img.is_empty():
			return {"kind": "image", "path": img, "folder": folder}
	return {"kind": "", "path": "", "folder": ""}


## Is there a video snap for this game yet? (The cabinet asks before it spends a scrape request.)
static func has_video(systemid: String, rom_path: String) -> bool:
	return not MediaDimensions.media_file_path(systemid, rom_path, VIDEO, PackedStringArray(VIDEO_EXTS)).is_empty()


static func has_title(systemid: String, rom_path: String) -> bool:
	return not MediaDimensions.media_file_path(systemid, rom_path, TITLE,
		PackedStringArray([".png", ".jpg", ".jpeg", ".webp"])).is_empty()


## What the scraper should fetch for this game's attract (ScreenscraperClient.CABINET_MEDIA kinds): its
## video when there is none and this build can play one, and its title screen when there is none. The
## title is asked for even when the video is there: it is the picture until the video decodes, and the
## one that stands in when it cannot (a still was the WHEEL for every game that had only a video).
static func missing_media(systemid: String, rom_path: String) -> Array:
	var out: Array = []
	# None is asked for where the player shows titles only.
	if can_play_video() and video_cap() > 0 and not has_video(systemid, rom_path):
		out.append(VIDEO)
	if not has_title(systemid, rom_path):
		out.append(TITLE)
	return out


## The still that stands in for the video: title, wheel, then the cover.
static func load_still(systemid: String, rom_path: String) -> Texture2D:
	if test_still.has(rom_path):
		return test_still[rom_path] as Texture2D
	return _still_texture(find_still(systemid, rom_path))


## The files behind load_still, found and decoded: { "key", "tex", "img" } as MediaDimensions.find_media. Any thread.
static func find_still(systemid: String, rom_path: String) -> Dictionary:
	if test_still.has(rom_path):
		return {"key": "", "tex": test_still[rom_path], "img": null}
	for folder: String in [TITLE, WHEEL]:
		var found := MediaDimensions.find_media(systemid, rom_path, folder)
		if found["tex"] != null or found["img"] != null:
			if found["img"] != null:
				(found["img"] as Image).generate_mipmaps()
			return found
	var cover := ArcadeCabinetArt.cover_image(systemid, rom_path)
	if cover != null:
		cover.generate_mipmaps()
	return {"key": "", "tex": null, "img": cover}


## Main thread: the texture of what find_still found, or null.
static func _still_texture(found: Dictionary) -> Texture2D:
	if found["tex"] != null:
		return found["tex"] as Texture2D
	var img := found["img"] as Image
	return MediaArtCache.adopt(str(found["key"]), img, img.get_size(), false) if img != null else null


## Work out missing_media on a worker, then tell `host` (RetroSystem.on_media_missing), if it is still there.
static func ask_missing(host: Node, systemid: String, rom_path: String) -> void:
	var host_id := host.get_instance_id()
	BackgroundTask.start(func() -> void:
		var kinds := ArcadeAttract.missing_media(systemid, rom_path)
		ArcadeAttract._tell_missing.call_deferred(host_id, systemid, rom_path, kinds), true, "attract missing media")


static func _tell_missing(host_id: int, systemid: String, rom_path: String, kinds: Array) -> void:
	var host := instance_from_id(host_id) as Node
	if host != null and host.is_inside_tree():
		host.call("on_media_missing", rom_path, systemid, kinds)


# ── lifecycle ───────────────────────────────────────────────────────────────

func _ready() -> void:
	set_process(true)


func _exit_tree() -> void:
	_stop_playback(true)
	# The room (or the app) is going: nothing may still be in a worker's hands when the scripts are.
	for job: Dictionary in _closing.duplicate():
		_wait_for(job)
	_closing.clear()


## Begin showing `host`'s game. `host` is the RetroSystem.
func start(host: Node3D) -> void:
	_host = host
	active = true
	_idle = 0.0
	add_to_group(GROUP)
	load_media()


## The scraper landed a video or a title for `rom_path`: if that is the game on show, read the media
## again so the still gives way to the video.
func on_media_arrived(rom_path: String) -> void:
	if active and _host != null and str(_host.get("rom_path")) == rom_path:
		load_media()


## Stop showing anything and give the player back.
func stop() -> void:
	active = false
	_look += 1    # a search still on its way is for nobody
	if is_in_group(GROUP):
		remove_from_group(GROUP)
	_stop_playback()
	_still = null
	_last_frame = null
	_media_key = ""


## Read the game's media again: a download that landed while the attract was up turns a still into
## the video.
##
## On a worker: a Quest takes about a millisecond for each file asked about, and tens to decode a title, which on
## the main thread was a freeze per cabinet (105-170 ms each before, thirty of them as a room came back). What
## was showing stays up until the answer is in.
func load_media() -> void:
	if _host == null:
		return
	_look += 1
	var job := {"owner": get_instance_id(), "look": _look, "systemid": _game_systemid(),
		"rom": str(_host.get("rom_path")), "found": {}, "still": {}}
	if test_still.has(job["rom"]):
		_search(job)
		_searched(job)
		return
	BackgroundTask.start(func() -> void:
		ArcadeAttract._search(job)
		ArcadeAttract._searched.call_deferred(job), true, "attract media")


static func _search(job: Dictionary) -> void:
	job["found"] = resolve_media(str(job["systemid"]), str(job["rom"]))
	job["still"] = find_still(str(job["systemid"]), str(job["rom"]))


## The worker is done: hand it to its cabinet, unless that has left, been switched off or asked again since.
static func _searched(job: Dictionary) -> void:
	var owner := instance_from_id(int(job["owner"])) as ArcadeAttract
	if owner == null or not owner.active or owner._look != int(job["look"]):
		print("[Attract] %s: its media was found for nobody (switched off, or asked again)" % str(job["rom"]).get_file())
		return
	owner._show_media(str(job["systemid"]), str(job["rom"]), job["found"], _still_texture(job["still"]))


func _show_media(systemid: String, rom: String, found: Dictionary, still: Texture2D) -> void:
	# The still whatever else is so: a title that lands while the video plays is what shows if it cannot decode.
	_still = still
	var key := "%s|%s" % [found["kind"], found["path"]]
	if key == _media_key:
		return
	_media_key = key
	_stop_playback()
	if str(found["kind"]).is_empty():
		print("[Attract] %s/%s: no video or image (title still=%s)" % [systemid, rom.get_file(), str(_still != null)])
	else:
		print("[Attract] %s/%s: %s %s (title still=%s)" % [systemid, rom.get_file(), str(found["kind"]), str(found["path"]), str(_still != null)])
	if found["kind"] == "video":
		# Only noted: the ranking gives it a player when this cabinet has a place.
		_has_video = true
		_video_path = str(found["path"])
	elif found["kind"] == "image" and _still == null:
		push_warning("[Attract] could not load the image %s" % str(found["path"]))


## The system the BOARD belongs to (the folder its media lives under), which is not always the
## cabinet's: an MVS bay in a generic cabinet plays Neo Geo.
func _game_systemid() -> String:
	if _host != null and _host.has_method("get_snapped_cartridge"):
		var cart: Variant = _host.call("get_snapped_cartridge")
		if cart != null and "systemid" in cart and not str(cart.get("systemid")).is_empty():
			return str(cart.get("systemid"))
	return str(_host.get("systemid")) if _host != null else ""


## Said once a process: this build has no VlcPlayer.
static var _no_vlc_said := false


## A place is this cabinet's: make it a player and open the video on a worker.
func _open_player() -> void:
	if not test_player.is_valid() and not ClassDB.class_exists("VlcPlayer"):
		if not _no_vlc_said:
			_no_vlc_said = true
			push_warning("[Attract] no VlcPlayer in this build: attract videos show their still only")
		_has_video = false
		return
	var player: RefCounted = test_player.call() if test_player.is_valid() else ClassDB.instantiate("VlcPlayer")
	player.connect("finished", _on_finished)
	# From here, not from the worker: on Android the Java hand-off must come from the main thread.
	player.call("warm_up")
	_make_emitter()
	_coming = _hand_over(player, _video_path, get_instance_id())


## Give `player` to a worker, which opens `path` in it and plays it, or with no path stops it for good. Nothing on the main
## thread may touch it until it is back. The hand-over's own dictionary holds it meanwhile and is emptied on the main
## thread, so that the last reference is never let go of on the worker (VlcPlayer.cpp, Shutdown).
static func _hand_over(player: RefCounted, path: String, owner_id: int) -> Dictionary:
	var job := {"player": player, "path": path, "owner": owner_id, "ok": false, "done": false}
	BackgroundTask.start(func() -> void:
		ArcadeAttract._work(job)
		job["done"] = true
		ArcadeAttract._handed_back.call_deferred(job), true, "attract video")
	return job


static func _work(job: Dictionary) -> void:
	var player: RefCounted = job["player"]
	var path := str(job["path"])
	if path.is_empty():
		player.call("shutdown")
		return
	# Round and round inside libVLC: opening the file again for each loop is a stop, a start and a dark frame.
	player.call("set_media_options", PackedStringArray(["input-repeat=65535"]))
	# A path under user:// is no URL scheme libVLC knows.
	if player.call("open", ProjectSettings.globalize_path(path), false):
		player.call("set_volume", VIDEO_VOLUME)
		player.call("play")
		job["ok"] = true


## The worker is done with a player: it goes to its cabinet, or if that no longer waits for it, is closed.
static func _handed_back(job: Dictionary) -> void:
	_closing.erase(job)
	var player: RefCounted = job.get("player")
	if player == null:
		return    # its cabinet left the room and did not wait for this (_wait_for)
	job.erase("player")
	if str(job["path"]).is_empty():
		return
	var owner := instance_from_id(int(job["owner"])) as ArcadeAttract
	if owner != null and is_same(owner._coming, job):
		owner._arrived(player, bool(job["ok"]))
	else:
		_close(player)


func _arrived(player: RefCounted, ok: bool) -> void:
	_coming = {}
	if not ok:
		push_warning("[Attract] VlcPlayer could not open %s: its still stays up" % _video_path)
		_close(player)
		_has_video = false
		_playing = false
		_drop_emitter()
		return
	_vlc = player
	_unseen_msec = 0
	_sound_only = false
	_playing = true
	_opened_msec = Time.get_ticks_msec()
	if _emitter != null:
		_emitter.flush()


## Let go of a player for good, on a worker.
static func _close(player: RefCounted) -> void:
	for c: Dictionary in player.get_signal_connection_list("finished"):
		player.disconnect("finished", c["callable"])
	_closing.append(_hand_over(player, "", 0))


## Take a player out of a worker's hands and shut it down here: the cabinet, or the app, is going.
static func _wait_for(job: Dictionary) -> void:
	var until := Time.get_ticks_msec() + HANDOVER_WAIT_MSEC
	while not bool(job["done"]):
		if Time.get_ticks_msec() > until:
			push_warning("[Attract] a video player is still busy after %d ms: left to its worker" % HANDOVER_WAIT_MSEC)
			return
		OS.delay_msec(1)
	var player: RefCounted = job.get("player")
	job.erase("player")
	if player != null:
		player.call("shutdown")


func _make_emitter() -> void:
	if _emitter != null:
		return
	_emitter = SpatialAudioEmitter.new()
	_emitter.name = "AttractEmitter"
	# One speaker: one voice. directivity is a cabinet's own box in front of the glass.
	_emitter.speaker_separation = 0.0
	_emitter.unit_size = 2.0
	_emitter.max_distance = MAX_AUDIO
	_emitter.directivity = SpatialAudioEmitter.SPEAKER_DIRECTIVITY
	add_child(_emitter)


func _drop_emitter() -> void:
	if _emitter != null:
		_emitter.flush()
		_emitter.queue_free()
		_emitter = null


## This cabinet's place went to another and it has not had it back: the player goes, the video stays known.
func _give_up_player() -> void:
	print("[Attract] %s: player closed" % _video_path.get_file())
	_playing = false
	if _still != null:
		_last_frame = null
	if _vlc != null:
		_close(_vlc)
		_vlc = null
	_drop_emitter()


## Stop what is playing and let the player and the sound voice go. `leaving`: before this returns.
func _stop_playback(leaving: bool = false) -> void:
	_has_video = false
	_playing = false
	_video_path = ""
	_wanted_msec = 0
	if not _coming.is_empty():
		if leaving:
			_wait_for(_coming)
		_coming = {}    # one still on its way is closed as it arrives
	if _vlc != null:
		if leaving:
			_vlc.call("shutdown")
		else:
			_close(_vlc)
		_vlc = null
	_drop_emitter()


## The snap ended: round again. libVLC loops it by itself (`input-repeat`), so this is a library built before that option
## was let through. It posts `finished` for a stop we asked for too, hence the guard (vcr_player.gd STALE_FINISH_MSEC).
func _on_finished() -> void:
	if not _has_video or Time.get_ticks_msec() - _opened_msec < 300:
		return
	_restart.call_deferred()


func _restart() -> void:
	if _vlc == null or _video_path.is_empty():
		return
	_coming = _hand_over(_vlc, _video_path, get_instance_id())
	_vlc = null


# ── what the glass shows ────────────────────────────────────────────────────

## The picture for the screen, or null when the game has nothing to show (the tube stays dark).
func picture() -> Texture2D:
	if _has_video and _playing:
		if _vlc != null and _vlc.get_frame_count() > 0:
			var tex: Texture2D = _vlc.get_texture()
			if tex != null:
				_last_frame = tex
				return tex
		if _last_frame != null:
			return _last_frame    # being opened again to loop
	return _still if _still != null else _last_frame


## True while the picture is a decoding video rather than a still.
func is_video_playing() -> bool:
	return _has_video and _playing and _vlc != null


## Width over height of the picture, or 0 when there is none.
func picture_aspect() -> float:
	var tex := picture()
	if tex == null or tex.get_height() <= 0:
		return 0.0
	return float(tex.get_width()) / float(tex.get_height())


# ── per frame ───────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	if _host == null:
		return
	if not active:
		_watch_idle(delta)
		return
	_rank_room(get_tree())
	if _vlc == null or not _playing:
		return
	# Asked every frame of a cabinet that plays, as a head turns faster than the ranking runs; the others are
	# asked by the ranking.
	_in_view = _screen_in_view()
	if _in_view:
		if _sound_only:
			_decode_picture(true)
		_vlc.update_frame()
	if _emitter != null and _tier != Tier.SILENT:
		_follow_speaker()
		_pull_audio()


## Re-rank every attract cabinet, nearest first, at most ARBITRATE_INTERVAL apart; whichever cabinet's
## _process comes first does it for all of them.
static func _rank_room(tree: SceneTree) -> void:
	var now := Time.get_ticks_msec()
	if now - _rank_msec < int(ARBITRATE_INTERVAL * 1000.0):
		return
	_rank_msec = now
	var members := tree.get_nodes_in_group(GROUP)
	if members.is_empty():
		return
	var listener := _listener_position(tree)
	var dists := PackedFloat32Array()
	var weights := PackedFloat32Array()
	var seen: Array = []
	var silent: Array = []
	var hold: Array = []
	var may_stay: Array = []
	var lost := PackedInt64Array()
	for m in members:
		var a := m as ArcadeAttract
		var d := a.distance_to(listener)
		dists.append(d)
		# A cabinet showing a still has no video to play: it takes no place in the plan.
		var near := in_range(d, AppPrefs.arcade_attract_range, a._playing)
		a._in_view = a._has_video and near and a._screen_in_view()
		weights.append(weight(d, a._facing() if a._in_view else 1.0, a._playing))
		seen.append(a._in_view)
		silent.append(not a._has_video or not near or audio_tier(d, a._tier == Tier.SILENT) == Tier.SILENT)
		hold.append(a._playing or not a._coming.is_empty())
		may_stay.append(a._has_video and near)
		lost.append(a._lost_msec)
	var cap := video_cap()
	var limits := "%d videos at once, within %d m (-1 = no limit)" % [-1 if cap == NO_CAP else cap, AppPrefs.arcade_attract_range]
	if limits != _limits_said:
		_limits_said = limits
		print("[Attract] the room plays %s" % limits)
	# Asked only when there are not places for all of them: with places left over a covered one plays as well.
	var covered: Array = []
	if ask_covered and seen.count(true) > cap:
		for i in members.size():
			covered.append(seen[i] and (members[i] as ArcadeAttract)._is_covered())
	var allowed := keep_places(plan(weights, seen, silent, cap, HEARD, covered), weights, hold, may_stay, lost, now, cap)
	var paused: Array[ArcadeAttract] = []
	for i in members.size():
		var a := members[i] as ArcadeAttract
		a._lost_msec = lost[i]
		a.apply_rank(allowed.has(i), dists[i])
		if a._vlc != null and not a._playing:
			paused.append(a)
	# The longest paused go first, and all of them in the end. None keeps a decoder that one that plays has need of.
	var spare := mini(cap, maxi(decoders() - allowed.size(), 0))
	paused.sort_custom(func(a: ArcadeAttract, b: ArcadeAttract) -> bool: return a._paused_msec > b._paused_msec)
	for i in paused.size():
		if i >= spare or now - paused[i]._paused_msec >= LINGER_MSEC:
			paused[i]._give_up_player()


static func _listener_position(tree: SceneTree) -> Vector3:
	var listener := tree.root.get_node_or_null("SpatialAudioListener")
	if listener != null and listener.has_method("get_listener_position"):
		return listener.call("get_listener_position")
	var cam := tree.root.get_viewport().get_camera_3d()
	return cam.global_position if cam != null else Vector3.ZERO


## Metres from `listener` to this cabinet's speaker.
func distance_to(listener: Vector3) -> float:
	return _speaker_position().distance_to(listener) if _host != null else INF


## Take the verdict of a ranking: whether this cabinet plays (it is seen, or heard), and how far it is.
func apply_rank(allowed: bool, distance: float) -> void:
	_tier = audio_tier(distance, _tier == Tier.SILENT)
	if not _has_video or not _coming.is_empty():
		return
	var now := Time.get_ticks_msec()
	if not allowed:
		_wanted_msec = 0
		if _vlc != null and _playing:
			_playing = false
			_paused_msec = now
			print("[Attract] %s: video paused (distance %.1f m)" % [_video_path.get_file(), distance])
			_vlc.set_paused(true)
			if _emitter != null:
				_emitter.flush()
		return
	if _vlc != null:
		if not _playing:
			_playing = true
			print("[Attract] %s: video plays again (distance %.1f m)" % [_video_path.get_file(), distance])
			_vlc.set_paused(false)
		_drop_unseen_picture(now)
		return
	if _wanted_msec == 0:
		_wanted_msec = now
	elif now - _wanted_msec >= SETTLE_MSEC and not _awaits_decoder():
		_wanted_msec = 0
		print("[Attract] %s: opening the video (distance %.1f m, %s)" % [_video_path.get_file(), distance, "seen" if _in_view else "heard"])
		_open_player()


## Is the decoder this one would take still being let go of, by a player on its way out?
func _awaits_decoder() -> bool:
	if _closing.is_empty():
		return false
	var held := _closing.size()
	for m in get_tree().get_nodes_in_group(GROUP):
		var a := m as ArcadeAttract
		if a._vlc != null or not a._coming.is_empty():
			held += 1
	return held >= decoders()


## A cabinet that is only heard has no use for its picture, whose decoder is one of the headset's sixteen: it goes once nobody
## has seen the glass for as long as a paused player is kept, and is back the frame the glass is seen (_process).
func _drop_unseen_picture(now: int) -> void:
	if _in_view:
		_unseen_msec = 0
	elif _unseen_msec == 0:
		_unseen_msec = now
	elif not _sound_only and now - _unseen_msec >= LINGER_MSEC and _vlc.has_method("set_video_enabled"):
		_decode_picture(false)


func _decode_picture(on: bool) -> void:
	_sound_only = not on
	_unseen_msec = 0
	_vlc.set_video_enabled(on)
	print("[Attract] %s: %s" % [_video_path.get_file(), "its picture is decoded again" if on else "only heard, its picture is not decoded"])


## Which picture `picture()` is: another number for another one (ScreenLayer.offer's stamp).
func picture_count() -> int:
	return int(_vlc.get_shown_count()) if _vlc != null and _has_video and _playing else -1


## The cosine of the angle between the gaze and this cabinet's glass (1 with nothing to look through).
func _facing() -> float:
	var views := _views()
	if views.is_empty():
		return 1.0
	var eye: Transform3D = (views[0] as Dictionary)["xf"]
	return (-eye.basis.z.normalized()).dot((_screen_transform().origin - eye.origin).normalized())


## Is the glass inside what the player sees right now? Through the real projection(s): both eyes of a
## headset (each with the field of view the runtime reports, not a number of ours), the camera's own on
## a desktop. With nothing to look through (a suite, a probe without a camera) it counts as seen.
func _screen_in_view() -> bool:
	if _host == null or not is_inside_tree():
		return true
	var views := _views()
	if views.is_empty():
		return true
	return screen_in_view(views, _screen_transform(), GLASS_SIZE)


## Does something stand between the player's eyes and all of the glass (a wall, another cabinet)?
func _is_covered() -> bool:
	var views := _views()
	if _host == null or views.is_empty() or not is_inside_tree():
		return false
	var space := _host.get_world_3d().direct_space_state
	if space == null:
		return false
	var eye := Vector3.ZERO
	for view: Dictionary in views:
		eye += (view["xf"] as Transform3D).origin / views.size()
	var glass := _screen_transform()
	var right := glass.basis.x.normalized() * GLASS_SIZE.x * 0.5
	var up := glass.basis.y.normalized() * GLASS_SIZE.y * 0.5
	for p in SIGHT_POINTS:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, glass.origin + right * p.x + up * p.y, SIGHT_MASK))
		# The glass is set into the cabinet's own body: that one hit first is the glass reached.
		var by := hit.get("collider") as Node
		if by == null or by == _host or _host.is_ancestor_of(by):
			return false
	return true


## What the player looks through: { "xf", "proj" } per eye in a headset, or the current camera's. One read a frame.
func _views() -> Array:
	var frame := Engine.get_process_frames()
	if frame != _views_frame:
		_views_frame = frame
		_views_now = _read_views()
		for view: Dictionary in _views_now:
			view["clip"] = _world_to_picture(view)
	return _views_now


func _read_views() -> Array:
	var out: Array = []
	var iface := XRServer.primary_interface
	if iface != null and iface.is_initialized() and iface.get_view_count() > 0:
		var origin := XRServer.world_origin
		for v in iface.get_view_count():
			out.append({"xf": iface.get_transform_for_view(v, origin),
				"proj": iface.get_projection_for_view(v, 1.0, 0.05, 100.0)})
		return out
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		out.append({"xf": cam.global_transform, "proj": cam.get_camera_projection()})
	return out


## The glass in world space: where the screen mesh is, facing the way the cabinet does (its +Z).
func _screen_transform() -> Transform3D:
	var xf := _host.global_transform
	var screen := _glass()
	if screen != null:
		xf.origin = screen.global_transform * _glass_middle
	return xf


## What the cabinet's picture is drawn on, or null; found once per model and form (a morph frees the old form's screen).
func _glass() -> Node3D:
	var model := _model()
	if model != _glass_model or not is_instance_valid(_glass_node) or _mesh_of_glass() != _glass_mesh:
		_glass_model = model
		var screen: Variant = model.call("get_builtin_screen") if model != null and model.has_method("get_builtin_screen") else null
		_glass_node = screen as Node3D
		_glass_mesh = _mesh_of_glass()
		# The middle of what the screen draws: a model cabinet's screen mesh has its glass in its points, the node itself at the
		# cabinet's origin on the floor, so its position alone put the "glass" at the player's feet: close up, looking at the
		# real glass, that point was out of the picture and the video stopped (the owner, 2026-11-15: "will freeze alot").
		_glass_middle = (_glass_node as MeshInstance3D).get_aabb().get_center() if _glass_mesh != null else Vector3.ZERO
	return _glass_node


func _mesh_of_glass() -> Mesh:
	return (_glass_node as MeshInstance3D).mesh if _glass_node is MeshInstance3D else null


var _glass_node: Node3D = null
var _glass_mesh: Mesh = null
var _glass_model: Node = null
var _glass_middle := Vector3.ZERO


func _speaker_position() -> Vector3:
	var model: Node = _model()
	if model != null and model.has_method("audio_speaker_positions"):
		var pts: PackedVector3Array = model.call("audio_speaker_positions")
		if pts.size() > 0:
			var sum := Vector3.ZERO
			for p in pts:
				sum += p
			return _host.global_transform * (sum / float(pts.size()))
	return _host.global_position


func _follow_speaker() -> void:
	_emitter.set_emit_position(_speaker_position())
	_emitter.set_emit_direction(_host.global_transform.basis.z.normalized())


## Every frame, whatever the distance: the voice holds a short queue and a gulp every so often leaves it dry.
func _pull_audio() -> void:
	var want := _emitter.frames_wanted()
	if want <= 0:
		return
	var frames: PackedVector2Array = _vlc.read_audio(want)
	if frames.size() > 0:
		_emitter.push_stereo(frames)


# ── nobody home ─────────────────────────────────────────────────────────────

## While the core runs on behalf of an attract start: when nobody has been at the cabinet for
## IDLE_SECONDS, put the core away. `engaged` is ArcadeInput.engaged().
func _watch_idle(delta: float) -> void:
	if not bool(_host.get("attract_session")) or not bool(_host.get("is_powered_on")):
		_idle = 0.0
		return
	var input := _input_node()
	if input == null or input.engaged():
		_idle = 0.0
		return
	_idle += delta
	if _idle >= IDLE_SECONDS:
		_idle = 0.0
		_host.call("attract_return")


## Somebody did something at the cabinet (a coin, a press): the idle clock starts over.
func touch() -> void:
	_idle = 0.0


func idle_seconds() -> float:
	return _idle


func _model() -> Node:
	return _host.call("get_model") as Node if _host != null and _host.has_method("get_model") else null


func _input_node() -> ArcadeInput:
	var model: Node = _model()
	if model != null and model.has_method("arcade_input"):
		return model.call("arcade_input") as ArcadeInput
	return null
