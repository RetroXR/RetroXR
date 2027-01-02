## ReStellaService -- the reStella View client's shell: when to refresh, what runs where, and who is told.
##
## Everything that decides something is pure and tested (ReStellaCache, ReStellaSync, ReStellaRefresh, ReStellaRomm,
## ReStellaStatus, ReStellaPamphlet); this node only schedules it and applies the answers on the main thread:
##
##   - **Network only while tuned.** A Satellaview bolted under a Super Famicom tunes in (SatellaviewPanel calls
##     `set_tuned`); with none tuned not one request leaves the machine, and the BIOS section, the pamphlet and the
##     boot check all answer from the cache. A player with no Satellaview just plays their BS ROMs offline.
##   - **Never on the main thread.** One job at a time on the worker pool (BackgroundTask): the HTTPS refresh, the
##     hashing of the player's files, the RomM match and the EPUB. The main thread gathers paths and applies results.
##   - **Said on the Activity record.** A refresh is a job there (`restella:sync`); RomM downloads it asks for are on
##     the same rows the SPAWN tab writes (`romm:dl:<id>`).
##   - **On demand.** With a RomM server configured, what airs within ReStellaRomm.HORIZON is downloaded through the
##     existing RommDownloader, unless the player turned it Off on the card (a saved choice is kept either way).
##
## Owned by the Library autoload (`Library.restella()`), so a room change does not cancel a refresh. It reaches
## Library and its RomM services by path and duck typing rather than by class, so this file compiles and is tested
## (restella_tests `service/`) without the RomM downloader's GDExtension.
class_name ReStellaService
extends Node

signal status_changed
signal pamphlet_written(ok: bool)
## A batch of MSU-1 packs fetched from RomM finished (ReStellaPack results, one per pack).
signal packs_fetched(results: Array)

const ACTIVITY_KEY := "restella:sync"
const WARNING_KEY := "restella:missing"
## While tuned, ask whether anything is due this often; ReStellaCache decides what is actually fetched.
const TICK_SECONDS := 15.0 * 60.0
const SETTINGS_PATH := "user://restella/settings.json"
const MEMO_PATH := "user://restella/hashes.json"
## The MSU-1 companions' hashes, computed in the background (ReStellaCompanions), apart from the ROM memo.
const COMPANION_MEMO := "user://restella/companions.json"
## The systemid RomM downloads of a programme are filed under (the satellaview folder is what the scan reads).
const DOWNLOAD_SYSTEMID := "satellaview"
## The console a game that runs by itself is filed under.
const GAME_SYSTEMID := "snes"
## The platform the Satellaview's BIOS is filed under, on RomM (bios/satellaview) and in the system folder.
const BIOS_SYSTEMID := "satellaview"

## Overridable for a suite: where the cache, memo and pamphlet live, which folders are scanned, the BIOS folder,
## the RomM index files, and the fetch (a func(rel) -> {ok, bytes, error}). Empty / invalid means the real one.
var cache_dir := ""
var pamphlet_path := ""
var memo_path := ""
## Tests: where the companions' hash memo lives (COMPANION_MEMO otherwise).
var companion_memo_path := ""
var rom_dirs_override: Variant = null
var system_dir_override := ""
## Tests: the Satellaview BIOS folder (system/satellaview otherwise).
var satellaview_dir_override := ""
var romm_files_override: Variant = null
var fetch_override: Callable = Callable()
## Tests: the RomM side of a pack fetch (ReStellaPack.fetch's `api`), so no server is ever asked, and where packs go.
var pack_api_override: Dictionary = {}
var pack_dir_override := ""
## A suite says whether a RomM server is configured, so neither the player's own RomM config nor the Library's
## services are touched (null = ask Library).
var romm_configured_override: Variant = null
## A suite points the settings file elsewhere (the real one is the player's) and fixes the language the rule sees.
var settings_path_override := ""
var language_override := ""
## A suite can stop the timer and the RomM side.
var autostart_timer := true

var _tuned := {}
var _status: Dictionary = {}
var _want := {}
var _busy := false
var _abort_box: Array = [false]
var _timer: Timer = null
## RomM on-demand downloads: on unless the player saved Off (ARMED_DEFAULT when nothing is saved).
var _armed := ARMED_DEFAULT
## Which schedule to follow: "auto" (Japan if the player's language or the BS-X BIOS in use is Japanese, else World),
## "world" or "jp" -- the last two are the manual override. See ReStellaBios.variant_for.
var _setting := "auto"
## Which hemisphere the town seasons follow (ReStellaTown.CLIMATES): "auto" reads the OS timezone; the Japan schedule
## always keeps Japan's seasons. Decided on this machine only, never sent.
var _climate := ReStellaTown.CLIMATE_AUTO
## Whether the town's copy of the BS-X shell gets the project's BIOS text fixes (ReStellaBiosPatch, Go Settings "BIOS
## text fixes"): on by default; the player's own file is never written either way.
var _bios_patches := true
## The English BIOS (fan translation) setting, ReStellaBios.TRANSLATION_SETTINGS (Go bios_translation, d3d4851):
## auto = a Japanese BS-X BIOS with a known fan translation boots in English when the schedule is World.
var _bios_translation := ReStellaBios.TRANSLATION_AUTO
## A suite points the fetched patches and the translations made from the player's files elsewhere.
var patch_dir_override := ""
var made_dir_override := ""
var _warned := false
var _warn_pending := false
var _requested := {}
var _downloader_hooked := false
var _cover_png := PackedByteArray()
var _packs_requested := {}
var _packs_busy := false
## Tests: the RomM downloader (enqueue + download_* signals) instead of Library's, so no server is asked.
var downloader_override: Object = null
## The plain downloads asked for and not ended yet ({rom id: true}): the background one waits while any is.
var _inflight := {}
## {rom id: {"title", "sha256": [..]}} of each on-demand download asked (ReStellaRomm.expected_files): the programme it
## is for, and the content hashes the file must have to be kept.
var _expect := {}
## The ROMs on air ended during a power-on wait: the next status job tells the wait it has settled.
var _boot_settle_due := false
## A ROM arrived while a town runs: once the status that reads it lands, the running town is offered it live.
var _live_refresh_due := false
## The town last handed to a BS-X this session: {key, at, shell, listed, revision} (offered_info), {} before.
var _offered: Dictionary = {}
## The town running now, for live updates: {"shell", "out", "host": WeakRef of the console} ({} = none known).
var _live: Dictionary = {}
## The broadcast key a live update was last tried for: a failure is not retried every check (Go liveTried).
var _live_tried := ""
var _live_timer: Timer = null
## How often a running town compares its broadcast with the schedule (reads the cache, so not every frame).
const LIVE_CHECK_SECONDS := 60.0


func _ready() -> void:
	# The last network offset, for an offline start; the first station request replaces it.
	ReStellaClock.use_persisted()
	var saved := _load_settings()
	_armed = armed_from(saved)
	var wanted := str(saved.get("schedule", "auto"))
	_setting = wanted if ReStellaBios.SETTINGS.has(wanted) else "auto"
	var climate := str(saved.get("climate", ReStellaTown.CLIMATE_AUTO))
	_climate = climate if ReStellaTown.CLIMATES.has(climate) else ReStellaTown.CLIMATE_AUTO
	_bios_patches = bool(saved.get("bios_patches", true))
	var translation := str(saved.get("bios_translation", ReStellaBios.TRANSLATION_AUTO))
	_bios_translation = translation if ReStellaBios.TRANSLATION_SETTINGS.has(translation) else ReStellaBios.TRANSLATION_AUTO
	_timer = Timer.new()
	_timer.wait_time = TICK_SECONDS
	_timer.timeout.connect(_on_tick)
	add_child(_timer)
	_live_timer = Timer.new()
	_live_timer.wait_time = LIVE_CHECK_SECONDS
	_live_timer.timeout.connect(check_live)
	add_child(_live_timer)
	# The panel has something to say before any Satellaview tunes in: the BIOS, and what the cache holds.
	_queue({"status": true})


func _exit_tree() -> void:
	# A refresh under way stops at its next chunk; nothing waits for it here (BackgroundTask claims it).
	_abort_box[0] = true
	ReStellaClock.restore_core_tz()


# ── tuning: the satellite module gates the network ───────────────────────────

## A Satellaview unit says whether it is bolted under a console. The first one tuned starts a refresh.
func set_tuned(unit: Object, on: bool) -> void:
	if unit == null:
		return
	var id := unit.get_instance_id()
	var was := is_tuned()
	if on:
		_tuned[id] = true
	else:
		_tuned.erase(id)
	var now := is_tuned()
	if now == was:
		return
	print("[ReStella] %s" % ("tuned in: the schedule may be fetched" if now else "no Satellaview tuned: offline, no network"))
	if now:
		_queue({"sync": true, "status": true})
		if autostart_timer:
			_timer.start()
	else:
		_timer.stop()
		_queue({"status": true})


func is_tuned() -> bool:
	for id: int in _tuned.keys():
		if not is_instance_id_valid(id):
			_tuned.erase(id)
	return not _tuned.is_empty()


## Is a tuned Satellaview under `console`? Asked of each tuned unit (SatellaviewPanel.console); the network gate
## (is_tuned) stays global, this is what one console's power-on asks.
func tuned_on(console: Object) -> bool:
	if console == null or not is_tuned():
		return false
	for id: int in _tuned.keys():
		var unit := instance_from_id(id)
		if unit != null and unit.has_method("console") and unit.call("console") == console:
			return true
	return false


## The BS-X shells the tuned Satellaviews' consoles run (each unit's `bsx_shells`), first tuned first: the BIOS the
## schedule is chosen by. Paths only; the worker hashes them.
func tuned_shells() -> PackedStringArray:
	var out := PackedStringArray()
	for id: int in _tuned.keys():
		var unit := instance_from_id(id)
		if unit != null and unit.has_method("bsx_shells"):
			for path: String in PackedStringArray(unit.call("bsx_shells")):
				if not out.has(path):
					out.append(path)
	return out


## {kind: shell path}: the BS-X shells the player has, one per BIOS language, in the core's system folder and the
## satellaview folder (ReStellaBios.kinds_in, on the main thread and memoised by size+mtime). Read when the Satellaview
## card is built and when one of its BS-X rows is spawned, so it never waits on a background status: a card built at
## boot, before any Satellaview tuned in, lists the cartridges too.
func cart_kinds() -> Dictionary:
	return ReStellaBios.kinds_in(shell_dirs())


## The kind of the core's BS-X.bin: what a BS-X cartridge with no shell of its own runs ("" when unknown or absent).
func cart_default_kind() -> String:
	return ReStellaBios.kind_of_file(_system_dir().path_join(ReStellaStatus.BIOS_FILE))


## Where BS-X shells are looked for: the core's system folder, the Satellaview's own BIOS folder (where its BIOS tile
## installs them), then the satellaview ROM folder(s).
func shell_dirs() -> PackedStringArray:
	var out := PackedStringArray([_system_dir(), satellaview_bios_dir()])
	out.append_array(_rom_dirs())
	return out


## The Satellaview's own BIOS folder (system/satellaview), apart from the Super Famicom core's.
func satellaview_bios_dir() -> String:
	if not satellaview_dir_override.is_empty():
		return satellaview_dir_override
	return CoreDownloadManager.default_system_dir(BIOS_SYSTEMID)


## The BS-X cartridge's rows for the Satellaview card (ReStellaBios.cart_rows), naming the folders a missing shell
## goes in.
func cart_rows(base_label: String) -> Array:
	var dirs := shell_dirs()
	var where := "put it in %s" % " or ".join(Array(dirs).filter(func(d: String) -> bool: return not d.is_empty()))
	var kinds := cart_kinds()
	var translatable := _bios_translation != "off" and kinds.has(ReStellaBios.KIND_JA) \
		and ReStellaBios.translatable_file(str(kinds[ReStellaBios.KIND_JA]))
	return ReStellaBios.cart_rows(kinds, cart_default_kind(), base_label, where, translatable)


func _on_tick() -> void:
	if is_tuned():
		_queue({"sync": true, "status": true})


# ── what the panel shows ─────────────────────────────────────────────────────

## The last status ReStellaRefresh computed ({} until the first one lands).
func status() -> Dictionary:
	return _status


## The BIOS section, as ObjectOptionsPanel info rows.
func options_info() -> Array:
	if _status.is_empty():
		return [["BIOS (required)", "Checking…"]] + offered_info() + [clock_row()]
	var info: Dictionary = _status.get("info", {})
	return ReStellaStatus.rows_for_setting(_status.get("rows", []), str(info.get("setting", _setting)), _setting) \
		+ offered_info() + [clock_row()]


## The trusted clock's row: "network (offset +3s)" / "local (offline)", with a warning past 2 minutes.
static func clock_row() -> Array:
	return ["Clock", ReStellaClock.status_text()]


## The choices on the Satellaview card, in one place: which schedule to follow (always), then the RomM download
## button (only when a RomM server is configured, worded as what it does: on demand, shortly before each programme airs).
func options_choices() -> Array:
	var out: Array = [{"caption": "Schedule", "items": ["Automatic", "World", "Japan"],
		"selected": ReStellaBios.SETTINGS.find(_setting),
		"note": "Automatic follows Japan when your language or your BS-X BIOS is Japanese, otherwise World. "
			+ "World or Japan forces that schedule."},
		{"caption": "Town seasons", "items": ["Automatic", "Northern hemisphere", "Southern hemisphere",
			"Tropical (no snow)"], "selected": ReStellaTown.CLIMATES.find(_climate),
		"note": "Automatic reads your system's time zone. The Japan schedule always uses Japan's seasons. "
			+ "Decided on this device, never sent; the town changes the next time the BS-X is switched on."},
		{"caption": "BIOS text fixes", "items": ["Off", "On"], "selected": 1 if _bios_patches else 0,
		"note": "Small English text fixes for known BS-X BIOS dumps, applied to the copy the town boots. "
			+ "Your own BIOS file is never changed."},
		{"caption": "English BIOS (fan translation)", "items": ["Automatic", "On", "Off"],
		"selected": ReStellaBios.TRANSLATION_SETTINGS.find(_bios_translation),
		"note": "Boots a Japanese BS-X BIOS in English with LuigiBlood's fan translation, made on this device "
			+ "from your own BIOS. Automatic: with the World schedule. Your own BIOS file is never changed."}]
	if _romm_configured():
		var n := int(_status.get("romm_count", 0))
		out.append({"caption": "RomM: %d of this schedule's ROMs are on your server" % n,
			"items": ["Off", "On demand"], "selected": 1 if _armed else 0,
			"note": "On demand: each programme is downloaded from your RomM server shortly before it airs, one at "
				+ "a time, never the whole schedule; what is on air is fetched when the BS-X is switched on."})
	return out


func options_choose(row: int, item: int) -> void:
	if row == 0:
		if item >= 0 and item < ReStellaBios.SETTINGS.size():
			set_schedule_setting(ReStellaBios.SETTINGS[item])
	elif row == 1:
		if item >= 0 and item < ReStellaTown.CLIMATES.size():
			set_climate_setting(ReStellaTown.CLIMATES[item])
	elif row == 2:
		set_bios_patches(item == 1)
	elif row == 3:
		if item >= 0 and item < ReStellaBios.TRANSLATION_SETTINGS.size():
			set_bios_translation(ReStellaBios.TRANSLATION_SETTINGS[item])
	elif row == 4:
		set_romm_armed(item == 1)


## The manual override ("world" / "jp") or "auto". Saved, and the status and the schedule are asked for again: another
## variant is another set of files.
func set_schedule_setting(setting: String) -> void:
	if not ReStellaBios.SETTINGS.has(setting) or setting == _setting:
		return
	_setting = setting
	_save_setting("schedule", setting)
	print("[ReStella] schedule: %s" % setting)
	_queue({"status": true, "sync": true})


func schedule_setting() -> String:
	return _setting


## The Town seasons setting (ReStellaTown.CLIMATES), saved. Only the season changes, so nothing is fetched again:
## the next town staged picks it up.
func set_climate_setting(climate: String) -> void:
	if not ReStellaTown.CLIMATES.has(climate) or climate == _climate:
		return
	_climate = climate
	_save_setting("climate", climate)
	print("[ReStella] town seasons: %s" % climate)


func climate_setting() -> String:
	return _climate


## The "BIOS text fixes" setting, saved; the next town staged (or live update) boots the copy accordingly.
func set_bios_patches(on: bool) -> void:
	if on == _bios_patches:
		return
	_bios_patches = on
	_save_setting("bios_patches", on)
	print("[ReStella] BIOS text fixes: %s" % ("on" if on else "off"))


func bios_patches_on() -> bool:
	return _bios_patches


## The English BIOS setting (ReStellaBios.TRANSLATION_SETTINGS), saved. It changes which schedule automatic follows
## and whether the patch is fetched, so the status and the schedule are asked for again.
func set_bios_translation(setting: String) -> void:
	if not ReStellaBios.TRANSLATION_SETTINGS.has(setting) or setting == _bios_translation:
		return
	_bios_translation = setting
	_save_setting("bios_translation", setting)
	print("[ReStella] English BIOS: %s" % setting)
	_queue({"status": true, "sync": true})


func bios_translation_setting() -> String:
	return _bios_translation


func set_romm_armed(on: bool) -> void:
	if _armed == on:
		return
	_armed = on
	_save_setting("romm_armed", on)
	print("[ReStella] RomM on-demand downloads %s" % ("on" if on else "off"))
	if on:
		_queue({"status": true})


func is_romm_armed() -> bool:
	return _armed


## On-demand downloads are on when nothing was ever saved (a configured RomM is there to be used).
const ARMED_DEFAULT := true


## The on-demand setting from the saved settings: the player's explicit choice, else ARMED_DEFAULT.
static func armed_from(saved: Dictionary) -> bool:
	return bool(saved.get("romm_armed", ARMED_DEFAULT))


## The RomM id of the BS-X cartridge, the entry the BS-X's battery and minted packs are saved under (0 = none).
func bsx_rom_id() -> int:
	return int(_status.get("bsx_rom_id", 0))


# ── the boot warning ─────────────────────────────────────────────────────────

## A tuned Satellaview's console was switched on: the program starts. Once a session, the player is told which
## programmes ON AIR they cannot receive (ReStellaStatus.boot_warning: after the power-on fetch, never the week's
## list; upcoming ones being fetched show only as their download rows). The program starts either way.
func program_started() -> void:
	if _warned or not is_tuned():
		return
	if _status.is_empty():
		_warn_pending = true
		return
	_say_warning()


func _say_warning() -> void:
	_warn_pending = false
	var text := str(_status.get("warning", ""))
	if text.is_empty() or _warned:
		return
	_warned = true
	print("[ReStella] boot warning shown")
	Activity.note(text, ActivityLog.Tone.WARN, 10.0, WARNING_KEY)


# ── the broadcast ────────────────────────────────────────────────────────────

## Where the town is staged for a boot: the BSX*.bin of the broadcast and the shell's copy the core is handed.
const TOWN_DIR := "user://restella/town"
## A suite points the staging folder elsewhere.
var town_dir_override := ""
## A suite points the MSU-1 trees elsewhere (ReStellaLaunch.CACHE_DIR otherwise).
var launch_dir_override := ""
## ROM hashes for `launchable`, this session only (the worker owns the file memo).
var _launch_memo := {}


## A BS-X cartridge is booting with `shell` (its own shell, or the core's BS-X.bin when it has none) and a
## Satellaview tuned: the broadcast on air now is written from the CACHE (no network: what the last refresh brought
## is what the satellite sends) into TOWN_DIR, beside a copy of the shell, and the path of that copy is returned for
## the core to boot, because libretro snes9x reads the broadcast from the directory of the content it was handed.
## "" = boot `shell` as it is: no Satellaview tuned, not a BS-X shell, or the export failed (said in the log). Runs on
## the main thread at power-on: the ROM scan reads the hash memo, so only new files are hashed.
func stage_town(shell: String) -> String:
	if not is_tuned():
		return ""
	var path := shell if not shell.is_empty() else _system_dir().path_join(ReStellaStatus.BIOS_FILE)
	var out := town_dir_override if not town_dir_override.is_empty() else ProjectSettings.globalize_path(TOWN_DIR)
	var p := _town_params(path, ReStellaClock.now())
	p["out_dir"] = out
	var r := ReStellaTown.stage(p)
	if str(r["content"]).is_empty():
		push_warning("[ReStella] no broadcast for this boot: %s" % r["error"])
		return ""
	_offered = {"key": str(r["key"]), "at": int(p["now"]), "shell": path, "listed": int(r["listed"]),
		"revision": int(r["revision"]), "offered": r["offered"]}
	_live = {"shell": path, "out": out, "host": null}
	_live_tried = ""
	status_changed.emit()
	print("[ReStella] broadcast staged: %d programme(s) on air, %d file(s) in %s" % [r["listed"], r["files"], out])
	if not str(r.get("bios_note", "")).is_empty():
		print("[ReStella] %s" % r["bios_note"])
		Activity.note(str(r["bios_note"]), ActivityLog.Tone.INFO, 6.0)
	# The satellite time the BIOS reads comes from the core's localtime: fold the clock offset into its $TZ.
	ReStellaClock.apply_core_tz()
	return str(r["content"])


## The console the town just staged runs on (ExpansionLaunch, right after stage_town): while it stays powered on,
## its broadcast follows the schedule live (check_live).
func town_running_on(host: Object) -> void:
	if _live.is_empty() or host == null:
		return
	_live["host"] = weakref(host)
	if _live_timer != null and _live_timer.is_inside_tree() and autostart_timer:
		_live_timer.start()


## Whether a live update is due (Go liveDue): a town runs, the schedule's broadcast differs from the one it was
## handed, and that broadcast was not already tried (a failure is not retried every check; a reboot restages).
static func live_due(running: bool, current_key: String, offered_key: String, tried_key: String) -> bool:
	return running and not current_key.is_empty() and current_key != offered_key and current_key != tried_key


## What the card's broadcast row says (offered_info).
enum CardState { OFFERED, UPDATING, FAILED }


## The card's broadcast row for a town `running` on its console: OFFERED while the schedule's broadcast
## (`current_key`) is the one the town holds (`offered_key`, moved by every live swap that delivered) or no town runs
## (the next power-on restages); UPDATING while a live swap to it is due; FAILED once that swap was tried (`tried_key`)
## and the running town still holds the old broadcast.
static func card_state(running: bool, current_key: String, offered_key: String, tried_key: String) -> CardState:
	if not running or current_key.is_empty() or current_key == offered_key:
		return CardState.OFFERED
	return CardState.FAILED if current_key == tried_key else CardState.UPDATING


## Whether the console the town was staged for is still running it.
func _town_running() -> bool:
	if _live.is_empty() or not _live.get("host") is WeakRef:
		return false
	var host: Variant = (_live["host"] as WeakRef).get_ref()
	return host is Object and is_instance_valid(host) and bool((host as Object).get("is_powered_on"))


## The running town's broadcast follows the schedule without a reset (Go ui.checkLive/liveUpdate, ReStellaLive): when
## a programme started or ended since the town was handed its broadcast, the next generation is swapped into the
## folder the core reads; the BS-X shows it once the player walks out into town and back home. Run by the live timer
## and after every refresh. `now` can be handed in by a suite. Returns true when the broadcast was replaced.
func check_live(now: int = -1) -> bool:
	if not is_tuned() or not _town_running():
		if _live_timer != null and not _town_running():
			_live_timer.stop()
		return false
	var p := _town_params(str(_live["shell"]), now if now >= 0 else ReStellaClock.now())
	var key := ReStellaTown.current_key(p)
	if not live_due(true, key, str(_offered.get("key", "")), _live_tried):
		return false
	_live_tried = key
	p["out_dir"] = str(_live["out"])
	var r := ReStellaTown.live_update(p)
	if not str(r["error"]).is_empty():
		push_warning("[ReStella] broadcast not updated live (%s): switch the BS-X off and on to refresh it" % r["error"])
		return false
	_offered["key"] = str(r["key"])
	if bool(r["changed"]):
		_offered.merge({"at": int(p["now"]), "listed": (r["offered"] as Array).size(), "revision": int(r["revision"]),
			"offered": r["offered"]}, true)
		print("[ReStella] broadcast updated live: revision %d, %d programme(s)" % [int(r["revision"]), (r["offered"] as Array).size()])
		Activity.note("New programmes on air: step out into town and back home to see them", ActivityLog.Tone.INFO, 6.0)
	status_changed.emit()
	return bool(r["changed"])


## What stage_town and offered_info read: the cache, the clock, the language, the setting, the ROMs, the shell.
func _town_params(shell: String, now: int) -> Dictionary:
	return {"dir": cache_dir if not cache_dir.is_empty() else ReStellaCache.default_dir(),
		"now": now, "bias": ReStellaClock.zone_bias(),
		"lang": language_override if not language_override.is_empty() else OS.get_locale_language(),
		"setting": _setting, "rom_dirs": _rom_dirs(), "memo_path": memo_path if not memo_path.is_empty() else MEMO_PATH,
		"system_dir": _system_dir(), "shell": shell, "climate": _climate, "bios_patches": _bios_patches,
		"bios_translation": _bios_translation, "patch_dir": _patch_dir(), "made_dir": _made_dir()}


## Where the fetched translation patches are kept (ReStellaFanPatch.PATCH_DIR).
func _patch_dir() -> String:
	return patch_dir_override if not patch_dir_override.is_empty() else ReStellaFanPatch.default_patch_dir()


## Where the translations made from the player's own files are kept (ReStellaFanPatch.MADE_DIR).
func _made_dir() -> String:
	return made_dir_override if not made_dir_override.is_empty() else ReStellaFanPatch.default_made_dir()


## The broadcast the BS-X was last handed this session (Go Game.offered/offeredKey), as card rows: when it was
## prepared and its revision, then one row per file, captioned with the building it was really exported under: "<title> to HH:MM", or "No native
## programmes exported" when it listed none. Once the schedule moved on (a programme started or ended in some
## building, or the variant changed: ReStellaTown.current_key differs from the key last handed over) the row follows
## card_state: a live swap that delivered the new generation already moved the key, so nothing warns; while the
## swap is due (the next check_live) the row says it is updating; only when the running town could not be updated
## (the swap failed) does it warn the player to save and switch the BS-X off and on. A console that is off restages
## at its next power-on, so it gets no warning. [] before any town was prepared. `now` can be handed in by a suite.
func offered_info(now: int = -1) -> Array:
	if _offered.is_empty():
		return []
	var t := now if now >= 0 else ReStellaClock.now()
	var key := ReStellaTown.current_key(_town_params(str(_offered["shell"]), t))
	match card_state(_town_running(), key, str(_offered["key"]), _live_tried):
		CardState.UPDATING:
			return [["BS-X broadcast", "Updating to the programmes on air now."]]
		CardState.FAILED:
			return [["BS-X broadcast", "Live update failed. Save your game, then switch the BS-X off and on to receive it."]]
	var at := Time.get_datetime_dict_from_unix_time(int(_offered["at"]) + ReStellaClock.zone_bias() * 60)
	var hm := "%02d:%02d" % [int(at["hour"]), int(at["minute"])]
	var rows: Array = []
	# Go 0c81cc6: an empty export says so, and each file is named with the building it was really exported under.
	if int(_offered["listed"]) == 0:
		return [["BS-X broadcast", "No native programmes exported at %s. Switch the BS-X off and on to refresh." % hm]]
	rows.append(["BS-X broadcast", "Offered at %s (revision %d). Switch the BS-X off and on to refresh."
		% [hm, int(_offered["revision"])]])
	for row: Array in _offered["offered"]:
		rows.append(row.duplicate())
	return rows


## The paths a `bsx` subsystem load (a Memory Pack in the BS-X cartridge's bay) hands the core, with the shell -- the
## FIRST path, as the core declares them (bsx_roms[] = { "BS-X Shell", "Memory Pack" }) -- swapped for the copy
## stage_town wrote beside the broadcast on air now. RetroXR's snes9x (the retroxr branch it ships) sets the content
## directory from the subsystem's first path, so the BS-X reads BSX<LCI>-<n>.bin from the shell's folder with a pack in
## the bay too. The pack itself (the second path) is never moved or copied: it is the flash the shell writes into, and
## its battery and saves stay exactly where they were (ExpansionLaunch sets SetPackPath from it). Untuned, no shell,
## or a failed export: the paths come back unchanged, and the machine boots as it always did.
func broadcast_paths(ident: String, paths: PackedStringArray) -> PackedStringArray:
	return with_broadcast(ident, paths, stage_town)


## broadcast_paths' rule, pure: `stage` is func(shell) -> staged path or "" (stage_town).
static func with_broadcast(ident: String, paths: PackedStringArray, stage: Callable) -> PackedStringArray:
	if ident != "bsx" or paths.is_empty() or paths[0].is_empty():
		return paths
	var staged := str(stage.call(paths[0]))
	if staged.is_empty():
		return paths
	var out := PackedStringArray(paths)
	out[0] = staged
	return out


# ── power-on: the broadcast received first ──────────────────────────────────

## ReStellaReceive's state while a console waits for the broadcast at power-on ({} when none waits).
var _boot_watch: Dictionary = {}


## A console with a tuned Satellaview and a BS-X is switching on: refresh the schedule (on the worker, as every
## refresh) and show how it goes on `screen` (ReStellaReceiveScreen) every frame, for at most
## ReStellaReceive.BOOT_WAIT_SECONDS; then the caller stages the broadcast from whatever the cache holds and boots.
## When the status says programmes on air need ROMs only the player's RomM holds (`due_now`, `packs_now`: a ROM, a
## translation's original, an MSU-1 pack), those come down first and are made into translations, for at most
## ReStellaReceive.ROM_WAIT_SECONDS; what airs later is fetched in the background once the machine runs.
## Offline, slow or failing station: the wait just ends and the last broadcast received is what airs; nothing is
## shown but the screen. cancel_boot_wait ends it at once. `clock` (seconds since the wait began) can be handed in by
## a suite. Returns the final ReStellaReceive state (`finished` false = booted on the cache after the time ran out).
func receive_for_boot(screen: ReStellaReceiveScreen, clock: Callable = Callable()) -> Dictionary:
	var state := ReStellaReceive.new_state()
	_boot_watch = state
	_boot_settle_due = false
	var t0 := Time.get_ticks_msec()
	var now := func() -> float:
		return float(clock.call()) if clock.is_valid() else float(Time.get_ticks_msec() - t0) / 1000.0
	var week := ReStellaSchedule.iso_week_id(ReStellaClock.now())
	print("[ReStella] power-on: receiving the broadcast (at most %.0f s)" % ReStellaReceive.BOOT_WAIT_SECONDS)
	_queue({"sync": true, "status": true})
	while is_inside_tree():
		var el: float = now.call()
		if screen != null:
			# The variant the status names: the one this refresh lands, once it has.
			var info: Dictionary = _status.get("info", {})
			screen.show(ReStellaReceive.view(state, ReStellaReceive.schedule_line(str(info.get("variant", "")), week)))
		if ReStellaReceive.should_boot(state, el):
			break
		await get_tree().process_frame
	if is_same(_boot_watch, state):
		_boot_watch = {}
	var why := "broadcast received" if bool(state["finished"]) else "no answer in time, the last broadcast received airs"
	if bool(state["cancelled"]):
		why = "called off"
	elif ReStellaReceive.fetching_roms(state):
		why = "the programmes on air did not all arrive in time: they join the town when they do"
	print("[ReStella] power-on: %s" % why)
	# The machine runs now: what airs later comes down in the background, one at a time.
	if not _status.is_empty():
		_fetch_due(_status)
		_fetch_packs(_status.get("due_packs", []), _status.get("packs_now", []))
	return state


## Power pressed again while a console waits at power-on: the wait ends now (the downloads under way go on).
func cancel_boot_wait() -> void:
	if not _boot_watch.is_empty():
		ReStellaReceive.cancel(_boot_watch)


## A file the worker is fetching (deferred from the worker): the screen's phases follow it.
func _on_fetching(rel: String) -> void:
	if not _boot_watch.is_empty():
		ReStellaReceive.note_fetch(_boot_watch, rel)


func _on_synced(report: Dictionary) -> void:
	if not _boot_watch.is_empty():
		ReStellaReceive.note_synced(_boot_watch, report)


# ── MSU-1 packs under another name ──────────────────────────────────────────

## A Super Famicom cartridge is booting `rom_path` (the cartridge's own file, before any unpacking): when it is an
## MSU-1 pack's ROM (by content, in the cached catalog) that is renamed or zipped, or has a Bad track, the path of a
## tree linked under the pack's names (ReStellaLaunch) for the core to boot, so the music plays. "" = boot it as it is.
## On the main thread at power-on: one ROM (at most 16 MiB) hashed once a session (`_launch_memo`), small JSON read,
## links made; companions are never read here (their states come from the background pass's memo).
func launchable(rom_path: String) -> String:
	if rom_path.is_empty():
		return ""
	var items: Array = ReStellaCache.load_doc(cache_dir if not cache_dir.is_empty() else ReStellaCache.default_dir(),
		ReStellaCache.CATALOG).get("items", [])
	var cmemo := ReStellaCompanions.load_memo(companion_memo_path if not companion_memo_path.is_empty() else COMPANION_MEMO)
	var root := launch_dir_override if not launch_dir_override.is_empty() else ProjectSettings.globalize_path(ReStellaLaunch.CACHE_DIR)
	var r := ReStellaLaunch.for_rom(rom_path, items, _launch_memo, cmemo, root)
	if not str(r["error"]).is_empty():
		push_warning("[ReStella] MSU-1 pack %s: %s" % [rom_path.get_file(), r["error"]])
	if str(r["path"]).is_empty():
		return ""
	print("[ReStella] MSU-1 pack %s boots as %s (%s)" % [rom_path.get_file(), str(r["path"]), r["mode"]])
	return str(r["path"])


# ── the pamphlet ─────────────────────────────────────────────────────────────

## Rewrite the programme guide from what the cache holds, at once (no network in that job, so a spawn never waits
## on a slow station), then refresh when tuned: a schedule that changed rewrites the guide again and reopens it.
## `pamphlet_written` follows the first write.
func request_pamphlet() -> void:
	_queue({"pamphlet": true, "sync": is_tuned()})


## The same, waited for: a spawn makes the book only once its pages are this week's.
func write_pamphlet_now() -> bool:
	request_pamphlet()
	var ok: bool = await pamphlet_written
	return ok


func the_pamphlet_path() -> String:
	return pamphlet_path if not pamphlet_path.is_empty() else ReStellaPamphlet.default_path()


## Reopen every pamphlet book on the rewritten file, on the page it was open at.
func _reopen_pamphlets() -> void:
	if not is_inside_tree():
		return
	for n: Node in get_tree().get_nodes_in_group(ReStellaPamphlet.GROUP):
		if not n.is_inside_tree() or not n.has_method("load_pdf"):
			continue
		var path := str(n.get("pdf_path"))
		if not ReStellaPamphlet.is_pamphlet_path(path):
			continue
		var page: Dictionary = n.call("net_get_page") if n.has_method("net_get_page") else {}
		n.call("load_pdf", path)
		if n.has_method("set_page"):
			n.call("set_page", int(page.get("state", 0)), int(page.get("leaf", 0)))


# ── the job ──────────────────────────────────────────────────────────────────

func _queue(want: Dictionary) -> void:
	for k: String in want:
		if bool(want[k]):
			_want[k] = true
	_kick.call_deferred()


func _kick() -> void:
	if _busy or _want.is_empty() or not is_inside_tree():
		return
	var want := _want
	_want = {}
	# A guide asked for is written from the cache first; the refresh asked with it runs as the next job.
	if bool(want.get("pamphlet", false)) and bool(want.get("sync", false)):
		_want["sync"] = true
		_want["status"] = true
		want.erase("sync")
	var p := _params(want)
	if _boot_settle_due and bool(p["status"]):
		p["boot_settle"] = true
		_boot_settle_due = false
	_busy = true
	if bool(p["sync"]):
		Activity.begin(ACTIVITY_KEY, "sync", "reStella View schedule", {"group": "restella",
			"detail": "Checking the station for a new schedule"})
	var fetch := fetch_override
	var box := _abort_box
	# The lambda holds no reference to this node: a room torn down or a quit can free it while the worker runs,
	# and the answer then has nowhere to go and is dropped.
	var me: WeakRef = weakref(self)
	BackgroundTask.start(func() -> void:
		var https: ReStellaHttps = null
		var f: Callable = fetch
		if not f.is_valid():
			https = ReStellaHttps.new(ReStellaSchedule.BASE_URL, box)
			f = https.fetch
		var raw: Callable = f
		f = func(rel: String) -> Variant:
			var w: Object = me.get_ref()
			if w != null:
				w.call_deferred("_on_fetching", rel)
			return raw.call(rel)
		# Network time first when it is due and the network is allowed (tuned): the broadcast's `now` is trusted.
		if bool(p["sync"]) and https != null and ReStellaClock.stale():
			ReStellaClock.sync(ReStellaSchedule.BASE_URL)
			p["now"] = ReStellaClock.now()
		p["on_synced"] = func(rep: Dictionary) -> void:
			var w: Object = me.get_ref()
			if w != null:
				w.call_deferred("_on_synced", rep.duplicate(true))
		var r := ReStellaRefresh.run(p, f)
		if https != null:
			https.close()
		var who: Object = me.get_ref()
		if who != null:
			who.call_deferred("_job_done", r, p), false, "reStella refresh")


## Everything the worker needs, gathered here because only the main thread may ask the data root and the RomM
## config. `sync` is set only while a Satellaview is tuned: this is the gate.
func _params(want: Dictionary) -> Dictionary:
	var tuned := is_tuned()
	return {"dir": cache_dir if not cache_dir.is_empty() else ReStellaCache.default_dir(),
		"now": ReStellaClock.now(),
		"bias": ReStellaClock.zone_bias(),
		"sync": bool(want.get("sync", false)) and tuned, "force": bool(want.get("force", false)),
		"patches": bool(want.get("patches", false)) and tuned,
		"status": bool(want.get("status", false)) or bool(want.get("sync", false)),
		"pamphlet": bool(want.get("pamphlet", false)), "tuned": tuned, "armed": _armed and _romm_configured(),
		"romm_configured": _romm_configured(),
		"rom_dirs": _rom_dirs(), "system_dir": _system_dir(), "romm_files": _romm_files(),
		"memo_path": memo_path if not memo_path.is_empty() else MEMO_PATH, "pamphlet_path": the_pamphlet_path(),
		"companion_memo_path": companion_memo_path if not companion_memo_path.is_empty() else COMPANION_MEMO,
		"verify": bool(want.get("verify", false)), "abort": _abort_box,
		"horizon": ReStellaRomm.HORIZON, "setting": _setting, "shells": tuned_shells(),
		"bios_translation": _bios_translation, "patch_dir": _patch_dir(), "made_dir": _made_dir(),
		"game_dirs": _game_dirs(), "place_dir": _place_dir(),
		"cover_png": _cover() if bool(want.get("pamphlet", false)) else PackedByteArray(),
		"language": language_override if not language_override.is_empty() else OS.get_locale_language()}


## The guide's cover as PNG bytes, read from the imported texture once a session (a load is main-thread work).
func _cover() -> PackedByteArray:
	if _cover_png.is_empty():
		_cover_png = ReStellaPamphlet.cover_png()
	return _cover_png


func _job_done(r: Dictionary, p: Dictionary) -> void:
	_busy = false
	var sync: Dictionary = r.get("sync", {})
	if bool(p.get("sync", false)):
		_report_sync(sync)
		if not _boot_watch.is_empty():
			ReStellaReceive.note_finished(_boot_watch)
	var status: Dictionary = r.get("status", {})
	if not status.is_empty():
		var before: Array = _status.get("results", [])
		_status = status
		_say_made(before, status.get("results", []))
		status_changed.emit()
		_fetch_due(status)
		_fetch_packs(status.get("due_packs", []), status.get("packs_now", []))
		# The status asked after the last ROM on air ended: what came down (and the translations made from it) is in.
		if bool(p.get("boot_settle", false)) and not _boot_watch.is_empty():
			ReStellaReceive.note_roms_settled(_boot_watch)
		if _live_refresh_due and _town_running():
			_live_refresh_due = false
			_refresh_live()
		# MSU-1 companions found but not hashed yet: one background pass hashes them (gigabytes, so never in the status
		# the panel waits for, and never on this thread), then the status lands again with Verified / Bad.
		if needs_verify(status):
			_want["verify"] = true
			_want["status"] = true
		if _warn_pending:
			_say_warning()
	var pam: Dictionary = r.get("pamphlet", {})
	if not pam.is_empty():
		var ok := bool(pam.get("ok", false))
		if ok:
			_reopen_pamphlets()
		else:
			push_warning("[ReStella] the programme guide could not be written: %s" % str(pam.get("path", "")))
		pamphlet_written.emit(ok)
	# A schedule that changed is a guide that changed: rewrite it for any pamphlet in the room.
	elif bool(sync.get("changed", false)) and is_inside_tree() \
			and not get_tree().get_nodes_in_group(ReStellaPamphlet.GROUP).is_empty():
		_want["pamphlet"] = true
	if bool(sync.get("changed", false)):
		check_live()
	_kick()


## True when a status reports MSU-1 companions a background pass could settle and was not itself that pass (so a file
## that cannot be read never asks again and again).
static func needs_verify(status: Dictionary) -> bool:
	return int(status.get("companions_pending", 0)) > 0 and not bool(status.get("verified_pass", false))


func _report_sync(sync: Dictionary) -> void:
	if sync.is_empty():
		Activity.cancelled(ACTIVITY_KEY)
		return
	if not bool(sync.get("ok", false)):
		Activity.fail(ACTIVITY_KEY, str(sync.get("error", "The schedule could not be read")))
		return
	if bool(sync.get("offline", false)):
		Activity.done(ACTIVITY_KEY, "Offline: the last schedule received is used")
		return
	var n := (sync.get("fetched", []) as Array).size()
	Activity.done(ACTIVITY_KEY, "Up to date" if n == 0 else "%d file%s updated" % [n, "" if n == 1 else "s"])


# ── RomM, on demand ──────────────────────────────────────────────────────────

func _library() -> Node:
	return get_node_or_null("/root/Library")


## Library's services, built on first use (LibraryServices.ensure), or null in a suite with no Library.
func _services() -> Object:
	var lib := _library()
	if lib == null or not lib.has_method("ensure"):
		return null
	return lib.call("ensure") as Object


func _romm_configured() -> bool:
	if romm_configured_override != null:
		return bool(romm_configured_override)
	var svc := _services()
	var cfg: Object = svc.get("romm_config") as Object if svc != null else null
	return cfg != null and bool(cfg.call("is_configured"))


func _downloader() -> Node:
	if downloader_override != null:
		return downloader_override as Node
	if romm_configured_override != null:
		return null
	var svc := _services()
	return svc.get("romm_downloader") as Node if svc != null else null


## Which RomM ids to ask for now (pure): every one of `now_ids` (on air: the player is waiting for it) not asked
## yet; then, only outside a power-on wait (`booting`) and when nothing else is under way (`busy`: ours or the
## player's own downloads, so the game and the SPAWN tab always go first), the first of `upcoming` not asked yet.
## Low priority means one at a time, in air order: the next is asked when this one ends.
static func pick_downloads(now_ids: Array, upcoming: Array, requested: Dictionary, booting: bool,
		busy: bool) -> Array[int]:
	var out: Array[int] = []
	for v: Variant in now_ids:
		var id := int(v)
		if id > 0 and not requested.has(id) and not out.has(id):
			out.append(id)
	if booting or busy or not out.is_empty():
		return out
	for v: Variant in upcoming:
		var id := int(v)
		if id > 0 and not requested.has(id):
			out.append(id)
			break
	return out


## Whether a background download must wait: one of ours is under way, or the downloader has work of the player's.
func _downloads_busy(dl: Object) -> bool:
	if not _inflight.is_empty():
		return true
	if dl.has_method("is_busy") and bool(dl.call("is_busy")):
		return true
	return dl.has_method("queued_count") and int(dl.call("queued_count")) > 0


## Ask the RomM downloader for what is due (pick_downloads): what is on air now at once, what airs later in the
## background, each id once a session. During a power-on wait the ones on air are what the receiving screen waits for.
func _fetch_due(status: Dictionary) -> void:
	var due: Array = status.get("due", [])
	var due_now: Array = status.get("due_now", [])
	if due.is_empty() and due_now.is_empty():
		return
	var dl := _downloader()
	if dl == null:
		return
	_hook_downloader(dl)
	var booting := not _boot_watch.is_empty()
	var rows: Dictionary = status.get("due_rows", {})
	var expect: Dictionary = status.get("due_expect", {})
	for id: int in pick_downloads(due_now, due, _requested, booting, _downloads_busy(dl)):
		var row: Dictionary = rows.get(id, {})
		if row.is_empty():
			continue
		_requested[id] = true
		_inflight[id] = true
		_expect[id] = expect.get(id, {})
		var on_air := due_now.has(id)
		var label := dl_label(row, _expect[id])
		print("[ReStella] on demand from RomM%s: %s (rom %d, RomM calls it %s)" % [
			"" if on_air else " (in the background)", label, id, str(row.get("name", row.get("fs_name", "")))])
		Activity.queue(_dl_key(id), "download", label,
			{"group": "romm:dl", "detail": "Waiting: reStella View airs it %s" % ("now" if on_air else "soon")})
		dl.call("enqueue", row, DOWNLOAD_SYSTEMID)
	if booting:
		for v: Variant in due_now:
			if _inflight.has(int(v)):
				ReStellaReceive.note_rom_wanted(_boot_watch, _dl_key(int(v)))


## Fetch the MSU-1 packs due now (ReStellaRomm.due_packs) from the player's own RomM, each once a session, one batch
## at a time on the worker pool: the ROM and every companion it holds, checked, into the satellaview folder's
## `<ROM name>/` (ReStellaPack.pack_dir: a folder the library lists as one game, companions beside the ROM). Each is a row on the Activity record; a status follows, which finds the pack by
## name there. An entry RomM lists no files for falls back to the plain on-demand download of its ROM.
func _fetch_packs(due: Array, now_ids: Array = []) -> void:
	if due.is_empty() or _packs_busy:
		return
	var booting := not _boot_watch.is_empty()
	var todo: Array = []
	for d: Variant in due:
		if not d is Dictionary or _packs_requested.has(str((d as Dictionary).get("id", ""))):
			continue
		# During a power-on wait only the packs on air are fetched (the receiving screen waits for them).
		if booting and not now_ids.has(str((d as Dictionary).get("id", ""))):
			continue
		todo.append(d)
	if todo.is_empty():
		return
	var api := pack_api_override
	var base := ""
	var headers := PackedStringArray()
	if api.is_empty():
		var svc := _services()
		var cfg: Object = svc.get("romm_config") as Object if svc != null else null
		if cfg == null or not bool(cfg.call("is_configured")):
			return
		base = str(cfg.get("base_url"))
		headers = PackedStringArray(cfg.call("auth_headers"))
	var dest := pack_dir_override if not pack_dir_override.is_empty() else RomLibrary.rom_dir_for_system(DOWNLOAD_SYSTEMID)
	for d: Dictionary in todo:
		_packs_requested[str(d["id"])] = true
		if booting:
			ReStellaReceive.note_rom_wanted(_boot_watch, _pack_key(str(d["id"])))
		Activity.begin(_pack_key(str(d["id"])), "download", str((d["manifest"] as Dictionary).get("title", d["id"])),
			{"group": "romm:dl", "detail": "MSU-1 pack from your RomM: reStella View airs it soon"})
	_packs_busy = true
	var box := _abort_box
	var me: WeakRef = weakref(self)
	BackgroundTask.start(func() -> void:
		var a: Dictionary = api if not api.is_empty() else ReStellaPack.romm_api(base, headers, box)
		var out: Array = []
		for d: Dictionary in todo:
			var r := ReStellaPack.fetch(d["manifest"], int(d["rom_id"]), dest, a)
			r["id"] = d["id"]
			r["rom_id"] = d["rom_id"]
			out.append(r)
		if a.has("close"):
			(a["close"] as Callable).call()
		var who: Object = me.get_ref()
		if who != null:
			who.call_deferred("_packs_done", out), false, "reStella MSU-1 packs")


func _packs_done(results: Array) -> void:
	_packs_busy = false
	var plain: Array = []
	for r: Dictionary in results:
		var key := _pack_key(str(r["id"]))
		var missing: Array = r.get("missing", [])
		_rom_ended(key, bool(r.get("ok", false)))
		if bool(r.get("ok", false)):
			Activity.done(key, "MSU-1 pack ready" if missing.is_empty()
				else "ready, %d music file(s) not on your RomM" % missing.size())
		elif bool(r.get("plain", false)):
			Activity.done(key, "your RomM has the ROM alone: it is downloaded without its music")
			plain.append(int(r["rom_id"]))
		else:
			Activity.fail(key, str(r.get("error", "the pack could not be fetched")))
			_packs_requested.erase(str(r["id"]))
	if not plain.is_empty():
		_fetch_due({"due": plain, "due_now": plain, "due_rows": _status.get("pack_rows", {}),
			"due_expect": _status.get("due_expect", {})})
	packs_fetched.emit(results)
	_queue({"status": true})


## One ROM (a download or a pack, by its Activity key) ended, `ok` or not: a power-on waiting for it is told, the
## status that follows settles that wait, and a ROM that arrived while a town runs is offered to it live.
func _rom_ended(key: String, ok: bool) -> void:
	if not _boot_watch.is_empty() and ((_boot_watch["roms"] as Dictionary).has(key)):
		ReStellaReceive.note_rom_ended(_boot_watch, key)
		if ReStellaReceive.roms_landed(_boot_watch):
			_boot_settle_due = true
	if ok and _town_running():
		_live_refresh_due = true


## A ROM came down while the town runs (a programme on air that missed the power-on, or one airing already): the
## running town is restaged live (check_live), as if the schedule had moved, so it is in the town without a reset.
func _refresh_live() -> void:
	_offered["key"] = ""
	_live_tried = ""
	check_live()


static func _pack_key(id: String) -> String:
	return "restella:pack:%s" % id


## The translations a status made or failed to make since the one before it (pure): [{id, title, ok, error}], for
## programmes whose `patched` result is new (made now: VERIFIED where it was not; failed: an error it did not have).
## A translation already made in an earlier session is VERIFIED in both, so nothing is said at start-up.
static func made_changes(before: Array, after: Array) -> Array[Dictionary]:
	var old := {}
	for r: Variant in before:
		if r is Dictionary:
			old[str((r as Dictionary).get("id", ""))] = r
	var out: Array[Dictionary] = []
	for r: Variant in after:
		if not r is Dictionary or not (r as Dictionary).get("patched") is Dictionary:
			continue
		var rd: Dictionary = r
		var was: Dictionary = old.get(str(rd.get("id", "")), {})
		var err := str((rd["patched"] as Dictionary).get("error", ""))
		var was_err := str((was.get("patched", {}) as Dictionary).get("error", "")) if was.get("patched") is Dictionary else ""
		if err.is_empty() and int(rd.get("state", -1)) == ReStellaStatus.State.VERIFIED \
				and int(was.get("state", -1)) != ReStellaStatus.State.VERIFIED and not was.is_empty():
			out.append({"id": str(rd["id"]), "title": str(rd.get("title", "")), "ok": true, "error": ""})
		elif not err.is_empty() and err != was_err and not was.is_empty():
			out.append({"id": str(rd["id"]), "title": str(rd.get("title", "")), "ok": false, "error": err})
	return out


## Each translation made (or not) from a ROM that came down, as a row on the Activity record.
func _say_made(before: Array, after: Array) -> void:
	for c: Dictionary in made_changes(before, after):
		var key := "restella:made:%s" % str(c["id"])
		Activity.begin(key, "patch", str(c["title"]), {"group": "restella", "detail": "Making the English version"})
		if bool(c["ok"]):
			Activity.done(key, "English version ready for reStella View")
		else:
			print("[ReStella] translation %s not made: %s" % [str(c["id"]), str(c["error"])])
			Activity.fail(key, "The English version could not be made this time")


## The SPAWN tab writes these rows too (RommSpawnSync.dl_key); one key, so a download is one row whoever reports it.
static func _dl_key(rom_id: int) -> String:
	return "romm:dl:%d" % rom_id


## The Activity label of an on-demand download: the programme's title from the station's catalog, never the RomM
## entry's name (which can be another game's: see ReStellaRomm.expected_files); the RomM name only when no programme
## is known for it.
static func dl_label(row: Dictionary, expect: Dictionary) -> String:
	var title := str(expect.get("title", ""))
	if not title.is_empty():
		return title
	return str(row.get("name", row.get("fs_name", "ROM")))


func _hook_downloader(dl: Node) -> void:
	if _downloader_hooked:
		return
	_downloader_hooked = true
	dl.connect("download_started", _on_dl_started)
	dl.connect("download_progress", _on_dl_progress)
	dl.connect("download_finished", _on_dl_finished)


func _on_dl_started(rom_id: int, label: String, _total: int) -> void:
	if _requested.has(rom_id):
		var title := str((_expect.get(rom_id, {}) as Dictionary).get("title", ""))
		Activity.begin(_dl_key(rom_id), "download", title if not title.is_empty() else label,
			{"group": "romm:dl", "detail": "Downloading", "progress": 0.0})


func _on_dl_progress(rom_id: int, received: int, total: int) -> void:
	if _requested.has(rom_id) and total > 0:
		var f := clampf(float(received) / float(total), 0.0, 1.0)
		Activity.update(_dl_key(rom_id), f)
		if not _boot_watch.is_empty():
			ReStellaReceive.note_rom_progress(_boot_watch, _dl_key(rom_id), f)


func _on_dl_finished(rom_id: int, ok: bool, path: String, error: String) -> void:
	if not _requested.has(rom_id):
		# One of the player's own: a background download that waited for it may go now.
		if not _status.is_empty():
			_fetch_due.call_deferred(_status)
		return
	_inflight.erase(rom_id)
	var expect: Dictionary = _expect.get(rom_id, {})
	_expect.erase(rom_id)
	# Kept only if it IS the programme: RomM's entry may hold another file than its name says. A wrong one is deleted
	# (it was written for this request only) and stays requested, so it is not fetched again this session.
	if ok and not path.is_empty() and not ReStellaRomm.download_matches(path, PackedStringArray(expect.get("sha256", []))):
		push_warning("[ReStella] RomM rom %d is not %s (its file has another content hash): removed %s" % [
			rom_id, str(expect.get("title", "")), path])
		DirAccess.remove_absolute(path)
		_rom_ended(_dl_key(rom_id), false)
		Activity.fail(_dl_key(rom_id), "Your RomM's file is a different ROM, not this programme: removed")
		if not _boot_watch.is_empty():
			_queue({"status": true})
		return
	_rom_ended(_dl_key(rom_id), ok)
	if ok:
		Activity.done(_dl_key(rom_id), "downloaded for reStella View")
		# The file is local now: the next status reads it as Verified, local, and makes the translations it is the
		# original of (their patches fetched now if a Satellaview is tuned); then the next background one is asked.
		_queue({"status": true, "patches": true})
	else:
		Activity.fail(_dl_key(rom_id), error if not error.is_empty() else "Download failed")
		_requested.erase(rom_id)
		# A power-on waiting for it still needs the status that ends its wait.
		if not _boot_watch.is_empty():
			_queue({"status": true})


# ── paths, gathered on the main thread ───────────────────────────────────────

## Where a game that runs by itself (a translation, an MSU-1 pack) is looked for by name: the Super Famicom's folder.
func _game_dirs() -> PackedStringArray:
	if rom_dirs_override != null:
		return PackedStringArray()
	return PackedStringArray([RomLibrary.rom_dir_for_system(GAME_SYSTEMID)])


func _rom_dirs() -> PackedStringArray:
	if rom_dirs_override != null:
		return PackedStringArray(rom_dirs_override)
	return PackedStringArray([RomLibrary.rom_dir_for_system(DOWNLOAD_SYSTEMID)])


## Where reStella puts the games it makes or fetches (standalone translations, MSU-1 packs): the satellaview folder,
## as RomM files them under its satellaview platform. "" in tests with their own ROM folders (nothing is placed).
func _place_dir() -> String:
	if rom_dirs_override != null:
		return ""
	return RomLibrary.rom_dir_for_system(DOWNLOAD_SYSTEMID)


func _system_dir() -> String:
	if not system_dir_override.is_empty():
		return system_dir_override
	return FirmwareRequirements.destination("snes9x", ReStellaStatus.BIOS_FILE).get_base_dir()


func _romm_files() -> Array:
	if romm_files_override != null:
		return romm_files_override
	var out: Array = []
	for sid: String in ReStellaRomm.SYSTEMIDS:
		if RommCatalog.has_index(sid):
			out.append([RommCatalog.index_path(sid), sid])
	return out


func _settings_path() -> String:
	return settings_path_override if not settings_path_override.is_empty() else SETTINGS_PATH


func _load_settings() -> Dictionary:
	if not FileAccess.file_exists(_settings_path()):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(_settings_path()))
	return d if d is Dictionary else {}


func _save_setting(key: String, value: Variant) -> void:
	var s := _load_settings()
	s[key] = value
	DirAccess.make_dir_recursive_absolute(_settings_path().get_base_dir())
	AtomicFile.write_text(_settings_path(), JSON.stringify(s), "ReStella")
