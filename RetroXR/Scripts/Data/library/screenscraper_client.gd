## ScreenscraperClient — queries screenscraper.fr API and downloads media.
##
## Must be added to the scene tree (creates HTTPRequest child nodes).
class_name ScreenscraperClient
extends Node


const API_BASE := "https://www.screenscraper.fr/api2/jeuInfos.php"
const USER_INFO_URL := "https://www.screenscraper.fr/api2/ssuserInfos.php"
const MIN_REQUEST_INTERVAL_MS := 1200
const MAX_RETRIES := 3
const REQUEST_TIMEOUT := 75.0
const MIN_MEDIA_SIZE := 256  # bytes — reject placeholder/error responses

## Longest error sentence taken from a response body, in characters.
const MAX_ERROR_TEXT := 160

## What screenscraper's status codes mean. Its 4xx range is about the account,
## not the request, so the standard HTTP reason phrases would mislead: 430 is
## the documented quota code, not "Request Header Fields Too Large". The number
## is always shown beside the words, so a code that is not in here still says
## enough to act on.
const HTTP_ERROR_TEXT := {
	400: "Bad request",
	401: "Bad ScreenScraper login",
	403: "Access refused",
	404: "Not found",
	423: "API closed",
	426: "API closed to non-members",
	429: "Too many requests (quota exceeded)",
	430: "Too many requests (quota exceeded)",
	431: "Too many requests",
	500: "ScreenScraper server error",
	502: "ScreenScraper server error",
	503: "ScreenScraper unavailable",
	504: "ScreenScraper timed out",
}


signal scrape_completed(result: Dictionary)
signal scrape_failed(error: String)
signal scrape_status(message: String)
signal media_download_started(media_type: String)
signal media_download_completed(media_type: String, path: String)
signal media_download_failed(media_type: String, error: String)
## The account's limits, as parse_user_info shapes them. An anonymous client
## answers at once without a request.
signal user_info_received(info: Dictionary)
signal user_info_failed(error: String)


var config: ScraperConfig = null

var _last_request_time_ms: int = 0
var _scrape_http: HTTPRequest = null

## Media beyond the four every scrape fetches, asked for by the caller: a cabinet's attract mode wants a
## video snap and a title screen (CABINET_MEDIA), and only for an ARCADE game. Empty (the default) is the
## scrape this client always did. NOTE (2026-10): fetched on demand for the one game that needs it, to
## save data; if video scraping is ever structured and switched on for everything, rethink this.
var extra_media: Array = []
## Only these media types are downloaded for the scrape (empty: all of them). A game that already has
## its art asks for its video alone and does not pay for the wheel and the box again.
var media_filter: Array = []

## The ScreenScraper system the scrape in flight was asked about (scrape_rom), for _parse_jeu: a game answers
## under a SUB-system of the one asked (Point Blank comes back as 155 "Namco Classics", parent 75 Arcade).
var _requested_systemeid: int = -1
## The game's own system (ours) for the scrape in flight: a disc system's games come in cases.
var _requested_systemid := ""

const CABINET_MEDIA := ["video", "title"]
## A region's kin, nearest first: the wider region a country's releases share, and for a wider region its main
## countries (media_region_order).
const REGION_KIN := {
	"jp": ["asi"], "kr": ["asi", "jp"], "cn": ["asi", "jp"], "tw": ["asi", "jp"], "asi": ["jp", "kr", "cn", "tw"],
	"uk": ["eu"], "fr": ["eu"], "de": ["eu"], "it": ["eu"], "sp": ["eu"], "nl": ["eu"], "se": ["eu"], "dk": ["eu"],
	"fi": ["eu"], "no": ["eu"], "pt": ["eu"], "pl": ["eu"], "gr": ["eu"], "ru": ["eu"], "au": ["eu", "uk"],
	"eu": ["uk", "fr", "de", "sp", "it", "au"],
	"us": ["ca"], "ca": ["us"], "br": ["us"],
}
## A game case's back, side and front, each its own picture (ScreenScraper cuts them from the box-texture itself:
## Spyro the Dragon's are its wrap's own pixels). A disc game's scrape takes them IN PLACE of the wrap (the owner,
## 2026-11-22), because one wrap split by a fixed layout is only right for a wrap that keeps it, and they do not
## all: a PlayStation wrap's back and spine are 792 and 36 px of 680, or 765 and 65. A jewel case also asks for
## them for a game scraped before (RetroGameCase._want_panels). The kind is also its folder.
const PANEL_MEDIA := ["box_back", "box_side", "box_front"]
const PANEL_TYPES := {"box-2D-back": "box_back", "box-2D-side": "box_side", "box-2D": "box_front"}
## The files a media type may arrive as; anything else in a URL's tail is not an extension.
const MEDIA_EXTS := {
	"video": ["mp4", "mkv", "webm", "avi", "mov"],
	"title": ["png", "jpg", "jpeg"],
}
var _user_info_http: HTTPRequest = null
var _media_downloads: Dictionary = {}  # media_type -> HTTPRequest
## The medium a label download must picture ("disc", "floppy", "" = any) and the label URLs left to try.
var _label_expect := ""
var _label_alts: Array = []


func _ready() -> void:
	if config == null:
		config = ScraperConfig.new()
		config.load_config()


## Scrape a ROM by its checksums. Emits scrape_completed or scrape_failed.
## checksums: {md5, sha1, size} from RomHasher (md5/sha1 are alternative rom
## identifiers on screenscraper — either one is enough for a match).
func scrape_rom(rom_path: String, systemid: String, checksums: Dictionary) -> void:
	print("[ScreenscraperClient] scrape_rom: %s (system=%s)" % [rom_path.get_file(), systemid])
	var systemeid := ScreenscraperSystems.get_systemeid(systemid)
	if systemeid < 0:
		push_warning("[ScreenscraperClient] No screenscraper systemeid for '%s'" % systemid)
		scrape_failed.emit("System '%s' is not supported for scraping" % systemid)
		return

	if checksums.is_empty():
		push_warning("[ScreenscraperClient] Checksums empty for: %s" % rom_path)
		scrape_failed.emit("Could not read ROM file checksums")
		return

	_requested_systemeid = systemeid
	_requested_systemid = systemid
	print("[ScreenscraperClient] systemeid=%d  MD5=%s" % [systemeid, checksums.get("md5", "?")])
	# Rate limit
	await _wait_for_rate_limit()

	var url := _build_query_url(rom_path, systemeid, checksums)
	print("[ScreenscraperClient] Requesting: %s" % url)
	_do_scrape_request(url, rom_path, 0)


func _build_query_url(rom_path: String, systemeid: int, checksums: Dictionary) -> String:
	var params := PackedStringArray()
	params.append("devid=%s" % ScraperConfig.DEV_ID)
	params.append("devpassword=%s" % ScraperConfig.DEV_PASSWORD)
	params.append("softname=%s" % ScraperConfig.SOFT_NAME)

	if not config.ssid.is_empty():
		params.append("ssid=%s" % config.ssid.uri_encode())
	if not config.sspassword.is_empty():
		params.append("sspassword=%s" % config.sspassword.uri_encode())

	params.append("systemeid=%d" % systemeid)
	params.append("output=json")
	params.append("md5=%s" % checksums.get("md5", ""))
	params.append("sha1=%s" % checksums.get("sha1", ""))
	params.append("romnom=%s" % romnom_for(rom_path).uri_encode())
	params.append("romtaille=%d" % checksums.get("size", 0))

	return API_BASE + "?" + "&".join(params)


## The file name ScreenScraper is told, which is what it falls back on when the
## checksums match nothing. A PS3 folder dump is handed to the core by its
## `PS3_DISC.SFB`, a file every dump has and whose hash identifies no game, so the
## name is all a scrape has to go on: the game's FOLDER (RomLibrary.content_stem),
## as ES-DE sends it, not the marker's.
static func romnom_for(rom_path: String) -> String:
	var stem := RomLibrary.content_stem(rom_path)
	if stem != rom_path.get_file().get_basename():
		return stem
	return rom_path.get_file()


## `reason` is why the previous attempt failed; it rides along so the retry says
## what it is retrying, rather than leaving a silent bar counting to three.
func _do_scrape_request(url: String, rom_path: String, retry_count: int,
						reason: String = "") -> void:
	if retry_count == 0:
		scrape_status.emit("Sending request...")
	elif reason.is_empty():
		scrape_status.emit("Retrying (%d/%d)..." % [retry_count, MAX_RETRIES])
	else:
		scrape_status.emit("Retrying (%d/%d) — %s" % [retry_count, MAX_RETRIES, reason])

	if _scrape_http != null:
		_scrape_http.queue_free()

	_scrape_http = HTTPRequest.new()
	_scrape_http.use_threads = true
	_scrape_http.timeout = REQUEST_TIMEOUT
	add_child(_scrape_http)

	_scrape_http.request_completed.connect(
		func(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray):
			_on_scrape_completed(result, response_code, body, url, rom_path, retry_count)
	)

	_last_request_time_ms = Time.get_ticks_msec()
	var err := _scrape_http.request(url)
	if err != OK:
		_cleanup_scrape_http()
		scrape_failed.emit("Failed to start HTTP request (err %d)" % err)


func _on_scrape_completed(result: int, response_code: int, body: PackedByteArray,
						  url: String, rom_path: String, retry_count: int) -> void:
	_cleanup_scrape_http()
	print("[ScreenscraperClient] Response: result=%d code=%d body_len=%d" % [result, response_code, body.size()])

	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		var reason := _describe_failure(result, response_code, body)
		if retry_count < MAX_RETRIES:
			var delay := pow(2, retry_count + 1)
			print("[ScreenscraperClient] Retry %d after %.0fs: %s" % [retry_count + 1, delay, reason])
			await get_tree().create_timer(delay).timeout
			_do_scrape_request(url, rom_path, retry_count + 1, reason)
			return
		scrape_failed.emit("%s — gave up after %d retries" % [reason, MAX_RETRIES])
		return

	var text := body.get_string_from_utf8()

	# Check for known error strings. The specific refusals are asked first: a body
	# reading "Erreur : votre quota est dépassé" is a quota, and the general
	# "Erreur" test below would otherwise answer "not found" for it.
	var refusal := _known_api_error(text)
	if not refusal.is_empty():
		push_warning("[ScreenscraperClient] API refusal: %s" % refusal)
		scrape_failed.emit(refusal)
		return
	if text.find("non trouvée") >= 0 or text.find("Erreur") >= 0:
		push_warning("[ScreenscraperClient] API text error (non trouvée/Erreur): %s" % text.left(200))
		scrape_failed.emit("Game not found in screenscraper database")
		return

	var json := JSON.new()
	if json.parse(text) != OK:
		scrape_failed.emit("Invalid JSON response: %s" % json.get_error_message())
		return

	var data: Dictionary = json.data if json.data is Dictionary else {}
	var header: Dictionary = data.get("header", {})
	if str(header.get("success", "")) != "true":
		var error_msg := _clean_error_text(str(header.get("error", "Unknown error")))
		if retry_count < MAX_RETRIES:
			var delay := pow(2, retry_count + 1)
			print("[ScreenscraperClient] Retry %d after %.0fs: API error: %s" % [retry_count + 1, delay, error_msg])
			await get_tree().create_timer(delay).timeout
			_do_scrape_request(url, rom_path, retry_count + 1, "API error: %s" % error_msg)
			return
		scrape_failed.emit("API error: %s — gave up after %d retries" % [error_msg, MAX_RETRIES])
		return

	var response: Dictionary = data.get("response", {})
	var jeu: Dictionary = response.get("jeu", {})

	if jeu.is_empty():
		scrape_failed.emit("Game not found in screenscraper database")
		return

	var parsed := _parse_jeu(jeu)
	# Every answer carries the account's limits beside the game, so a queue can
	# read its thread allowance and today's usage without a second request.
	if response.get("ssuser", null) is Dictionary:
		parsed["ssuser"] = parse_user_info(response["ssuser"])
	print("[ScreenscraperClient] Scrape success: game_id=%s name=%s" % [parsed.get("game_id", "?"), parsed.get("name", "?")])
	scrape_completed.emit(parsed)


# ── Account ───────────────────────────────────────────────────────────────────

## Ask screenscraper what this account may do. Emits user_info_received or
## user_info_failed. Without credentials there is nothing to ask: the anonymous
## allowance is one thread, and that answer is given at once.
func fetch_user_info() -> void:
	if config == null or config.ssid.is_empty() or config.sspassword.is_empty():
		user_info_received.emit(parse_user_info({}))
		return

	var params := PackedStringArray()
	params.append("devid=%s" % ScraperConfig.DEV_ID)
	params.append("devpassword=%s" % ScraperConfig.DEV_PASSWORD)
	params.append("softname=%s" % ScraperConfig.SOFT_NAME)
	params.append("ssid=%s" % config.ssid.uri_encode())
	params.append("sspassword=%s" % config.sspassword.uri_encode())
	params.append("output=json")
	var url := USER_INFO_URL + "?" + "&".join(params)

	if is_instance_valid(_user_info_http):
		_user_info_http.queue_free()
	_user_info_http = HTTPRequest.new()
	_user_info_http.use_threads = true
	_user_info_http.timeout = REQUEST_TIMEOUT
	add_child(_user_info_http)
	_user_info_http.request_completed.connect(_on_user_info_completed)

	await _wait_for_rate_limit()
	_last_request_time_ms = Time.get_ticks_msec()
	var err := _user_info_http.request(url)
	if err != OK:
		_cleanup_user_info_http()
		user_info_failed.emit("Failed to start HTTP request (err %d)" % err)


func _on_user_info_completed(result: int, response_code: int,
		_headers: PackedStringArray, body: PackedByteArray) -> void:
	_cleanup_user_info_http()
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		user_info_failed.emit(_describe_failure(result, response_code, body))
		return
	var text := body.get_string_from_utf8()
	var refusal := _known_api_error(text)
	if not refusal.is_empty():
		user_info_failed.emit(refusal)
		return
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		user_info_failed.emit("Invalid JSON response")
		return
	var data: Dictionary = json.data
	var header: Dictionary = data.get("header", {})
	if str(header.get("success", "")) != "true":
		user_info_failed.emit(_clean_error_text(str(header.get("error", "Unknown error"))))
		return
	var response: Dictionary = data.get("response", {})
	var ssuser: Variant = response.get("ssuser", {})
	var info := parse_user_info(ssuser if ssuser is Dictionary else {})
	print("[ScreenscraperClient] Account: level %d, %d threads, %d/%d requests today" % [
		info["niveau"], info["maxthreads"], info["requeststoday"], info["maxrequestsperday"]])
	user_info_received.emit(info)


## The ssuser object as ints. The API writes every number as a string, and a
## missing or nonsensical maxthreads reads as one: the anonymous allowance, and
## the only value that is safe to be wrong by.
static func parse_user_info(ssuser: Dictionary) -> Dictionary:
	var info := {
		"id": str(ssuser.get("id", "")),
		"niveau": _int_field(ssuser, "niveau"),
		"maxthreads": maxi(1, _int_field(ssuser, "maxthreads")),
		"requeststoday": _int_field(ssuser, "requeststoday"),
		"maxrequestsperday": _int_field(ssuser, "maxrequestsperday"),
		"maxrequestspermin": _int_field(ssuser, "maxrequestspermin"),
		"anonymous": ssuser.is_empty(),
	}
	return info


static func _int_field(fields: Dictionary, key: String) -> int:
	var raw := str(fields.get(key, "")).strip_edges()
	return int(raw) if raw.is_valid_int() else 0


func _cleanup_user_info_http() -> void:
	if is_instance_valid(_user_info_http):
		_user_info_http.queue_free()
	_user_info_http = null


# ── Failure text ──────────────────────────────────────────────────────────────

## One line naming why an attempt failed, for the retry bar and the final
## failure alike. Never just a pair of numbers: "Retrying (1/3)" on its own reads
## as a flaky connection when it is really a quota that will not clear today.
func _describe_failure(result: int, response_code: int, body: PackedByteArray) -> String:
	if result != HTTPRequest.RESULT_SUCCESS:
		return _transport_error_text(result)

	# The body's own sentence outranks the code's label: screenscraper answers an
	# error with the specific complaint ("Votre quota de scrape est dépassé"),
	# and 429/430/431 all say only "too many requests" without it.
	var detail := _body_error_text(body)
	if not detail.is_empty():
		var refusal := _known_api_error(detail)
		return "HTTP %d — %s" % [response_code, refusal if not refusal.is_empty() else detail]

	var label: String = HTTP_ERROR_TEXT.get(response_code, "")
	if not label.is_empty():
		return "HTTP %d — %s" % [response_code, label]
	return "HTTP %d" % response_code


## A failure that never reached screenscraper, named rather than numbered.
func _transport_error_text(result: int) -> String:
	match result:
		HTTPRequest.RESULT_CANT_CONNECT: return "Could not connect"
		HTTPRequest.RESULT_CANT_RESOLVE: return "Could not resolve screenscraper.fr"
		HTTPRequest.RESULT_CONNECTION_ERROR: return "Connection error"
		HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR: return "TLS handshake failed"
		HTTPRequest.RESULT_NO_RESPONSE: return "No response"
		HTTPRequest.RESULT_TIMEOUT: return "Timed out"
		HTTPRequest.RESULT_REDIRECT_LIMIT_REACHED: return "Too many redirects"
		HTTPRequest.RESULT_CHUNKED_BODY_SIZE_MISMATCH: return "Truncated response"
		HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED: return "Response too large"
		HTTPRequest.RESULT_BODY_DECOMPRESS_FAILED: return "Could not decompress response"
		HTTPRequest.RESULT_REQUEST_FAILED: return "Request failed"
	return "Network error %d" % result


## The complaint carried in an error response. An account-level refusal comes
## back as plain text even though the request asked for JSON, so both shapes are
## read; an HTML page is a proxy's words rather than screenscraper's and is
## dropped in favour of the status code.
func _body_error_text(body: PackedByteArray) -> String:
	var text := body.get_string_from_utf8().strip_edges()
	if text.is_empty() or text.begins_with("<"):
		return ""

	if text.begins_with("{"):
		var json := JSON.new()
		if json.parse(text) != OK or not json.data is Dictionary:
			return ""
		var data: Dictionary = json.data
		var header: Dictionary = data.get("header", {})
		return _clean_error_text(str(header.get("error", "")))

	return _clean_error_text(text)


## Screenscraper's account-level refusals, in English. It writes them in French,
## and they arrive both in a successful body and as the text of a 4xx, so this
## reads either. Only phrases that mean one thing live here — a bare "Erreur" is
## judged by the caller, which knows whether a miss is a plausible reading.
func _known_api_error(text: String) -> String:
	if text.find("Votre quota") >= 0 or text.find("quota de scrape") >= 0:
		return "Daily scrape quota exceeded"
	if text.find("blacklisté") >= 0 or text.find("blacklisted") >= 0:
		return "Your account has been blacklisted"
	if text.find("API fermé") >= 0 or text.find("API totalement fermé") >= 0 \
			or text.find("API closed") >= 0:
		return "ScreenScraper API is currently closed"
	if text.find("non membre") >= 0 or text.find("non-registered") >= 0:
		return "ScreenScraper API is open to members only"
	return ""


## Fold to one line and cap the length — a bar in the toast stack has to stay
## readable through a headset.
func _clean_error_text(text: String) -> String:
	var flat := text.replace("\r", " ").replace("\n", " ").replace("\t", " ")
	while flat.find("  ") >= 0:
		flat = flat.replace("  ", " ")
	flat = flat.strip_edges()
	if flat.length() > MAX_ERROR_TEXT:
		flat = flat.left(MAX_ERROR_TEXT).strip_edges() + "…"
	return flat


## Parse the jeu object into our normalized format.
func _parse_jeu(jeu: Dictionary) -> Dictionary:
	var result := {}

	# Game ID
	result["game_id"] = str(jeu.get("id", ""))

	# Game name — from noms array, pick by region priority
	result["name"] = _pick_by_region(jeu.get("noms", []))

	# Description — from synopsis array, pick by language priority
	result["desc"] = _pick_by_language(jeu.get("synopsis", []))

	# Developer
	var dev: Dictionary = jeu.get("developpeur", {})
	result["developer"] = str(dev.get("text", ""))

	# Publisher
	var pub: Dictionary = jeu.get("editeur", {})
	result["publisher"] = str(pub.get("text", ""))

	# Genre — array of genre objects, each has noms[]
	var genre_names := PackedStringArray()
	var genres = jeu.get("genres", [])
	if genres is Array:
		for genre in genres:
			if genre is Dictionary:
				var gname := _pick_by_language(genre.get("noms", []))
				if not gname.is_empty():
					genre_names.append(gname)
	result["genre"] = ", ".join(genre_names)

	# Matched ROM info
	var rom: Dictionary = jeu.get("rom", {})
	var regions: Dictionary = rom.get("regions", {})
	var regions_en: Array = regions.get("regions_en", [])
	result["rom_region"] = str(regions_en[0]) if not regions_en.is_empty() else ""
	var regions_short: Array = regions.get("regions_shortname", [])
	result["rom_region_codes"] = regions_short
	print("[ScreenscraperClient] ROM region codes: %s" % str(regions_short))

	# Which disc of a multi-disc set this ROM is (1-based; 0 when unknown).
	var disc_num := int(rom.get("romnumsupport", 0))
	result["disc_num"] = disc_num
	result["disc_total"] = int(rom.get("romtotalsupport", 0))
	print("[ScreenscraperClient] Disc %d of %d" % [disc_num, result["disc_total"]])

	# Release date
	result["releasedate"] = _pick_by_region(jeu.get("dates", []))

	# Media URLs — pass ROM region codes so media selection prefers the ROM's own region
	# An arcade game's `support-texture` is a render of its CABINET, which is no label: the
	# board's sticker takes the cover (the box image) or a `support-2D` label instead.
	var systeme: Variant = jeu.get("systeme", {})
	var systemeid := int(str((systeme as Dictionary).get("id", jeu.get("systemeid", 0)))) \
		if systeme is Dictionary else int(str(jeu.get("systemeid", 0)))
	# Arcade by the system the game answers under, by that system's PARENT (Namco Classics -> Arcade), or by
	# the system we asked about: ScreenScraper files a lot of arcade games under a sub-system, and judging by
	# the first alone treated them as consoles (their cabinet render as the label, and no video or title).
	var parent_id := int(str((systeme as Dictionary).get("parentid", 0))) if systeme is Dictionary else 0
	var is_arcade := ScreenscraperSystems.is_arcade_systemeid(systemeid) \
		or ScreenscraperSystems.is_arcade_systemeid(parent_id) \
		or ScreenscraperSystems.is_arcade_systemeid(_requested_systemeid)
	var is_cabinet := is_arcade or ScreenscraperSystems.is_cabinet_systemeid(systemeid) \
		or ScreenscraperSystems.is_cabinet_systemeid(parent_id) \
		or ScreenscraperSystems.is_cabinet_systemeid(_requested_systemeid)
	result["media"] = _extract_media_urls(
		jeu.get("medias", []), regions_short, disc_num, result["disc_total"], is_arcade, is_cabinet,
		not is_cabinet and MediaDimensions.is_disc_system(_requested_systemid))

	return result


## Pick text from an array of {region, text} entries using region priority.
func _pick_by_region(arr) -> String:
	if not arr is Array:
		return ""
	for prio: String in config.region_priorities:
		for entry in arr:
			if entry is Dictionary and str(entry.get("region", "")) == prio:
				var val = entry.get("text", entry.get("url", ""))
				if not str(val).is_empty():
					return str(val)
	# Fallback: return first non-empty
	for entry in arr:
		if entry is Dictionary:
			var val = entry.get("text", entry.get("url", ""))
			if not str(val).is_empty():
				return str(val)
	return ""


## Pick text from an array of {langue, text} entries using language priority.
func _pick_by_language(arr) -> String:
	if not arr is Array:
		return ""
	for prio: String in config.language_priorities:
		for entry in arr:
			if entry is Dictionary and str(entry.get("langue", "")) == prio:
				var val := str(entry.get("text", ""))
				if not val.is_empty():
					return val
	# Fallback: return first non-empty
	for entry in arr:
		if entry is Dictionary:
			var val := str(entry.get("text", ""))
			if not val.is_empty():
				return val
	return ""


## Extract media URLs we care about from the medias array.
## rom_region_codes: short region codes from the matched ROM (e.g. ["us"]) — used as top priority.
## disc_num: the ROM's disc number, used to pick its own disc label (0 = unknown).
## disc_total: how many discs the set holds (0 = unknown); 1 means there is no disc to tell apart.
## Returns {wheel: url, box: url, label: url, manual: url} (empty string if not found).
## The region order media is picked in: the ROM's own regions first, then
## "wor", then the rest of the player's priorities.
##
## The ROM's regions are ranked by the PLAYER'S priority, never in the order
## ScreenScraper lists them. It lists them alphabetically-ish -- Sonic the
## Hedgehog (USA, Europe) comes back as ["eu", "us", "wor"] -- and taking that
## order as-is gave every USA/Europe cart the European box (a Mega Drive box on
## a Genesis game) with USA at the top of the list. A ROM region the player
## never ranked keeps its place after the ones they did.
##
## After the ROM's own regions come their KIN (REGION_KIN): ScreenScraper files a Japanese game's art under Asia as
## often as under Japan, and has a European box where it has no Italian one. Without them a Japanese Spyro the
## Dragon and an Italian Metal Gear Solid, finding no "jp" and no "it", went on to the player's first choice and
## came back in the American box (the owner's library, 2026-11-22: its case panels).
static func media_region_order(rom_region_codes: Array,
		priorities: Array[String]) -> Array[String]:
	var rom := PackedStringArray()
	for code in rom_region_codes:
		var s := str(code)
		if not s.is_empty() and not rom.has(s):
			rom.append(s)
	var out: Array[String] = []
	for code: String in priorities:
		if rom.has(code) and code != "wor":
			out.append(code)
	for code: String in rom:
		if not out.has(code) and code != "wor":
			out.append(code)
	for code: String in out.duplicate():
		for kin: String in REGION_KIN.get(code, []):
			if not out.has(kin):
				out.append(kin)
	out.append("wor")
	for code: String in priorities:
		if not out.has(code):
			out.append(code)
	return out


func _extract_media_urls(medias, rom_region_codes: Array = [], disc_num: int = 0,
						 disc_total: int = 0, arcade: bool = false, cabinet: bool = false, cased: bool = false) -> Dictionary:
	var result := {"wheel": "", "box": "", "label": "", "manual": ""}
	# Video and title only when the caller asked, and only for an arcade game.
	var extras: Array = extra_media.filter(func(k: Variant) -> bool: return (arcade or cabinet) and CABINET_MEDIA.has(k))
	for kind in extras:
		result[kind] = ""
	# A case's panels for a game that comes in one (`cased`: a disc game), or when the caller asked; always all
	# three (they are taken together, below).
	var panels: bool = cased or extra_media.any(func(k: Variant) -> bool: return PANEL_MEDIA.has(k))
	if panels:
		for kind: String in PANEL_MEDIA:
			result[kind] = ""
	if not medias is Array:
		return result

	var effective_priorities := media_region_order(rom_region_codes, config.region_priorities)
	print("[ScreenscraperClient] Effective media region priorities: %s" % str(effective_priorities))

	# Collect candidates per type
	var candidates := {"wheel": [], "box": [], "label": [], "manual": []}
	for kind in extras:
		candidates[kind] = []
	for kind: String in PANEL_MEDIA:
		candidates[kind] = []
	# A screenshot of the game (`ss`), for the title slot of a game ScreenScraper has no title screen for:
	# an attract with no video shows the game's own screen, not its wheel (a logo).
	var screenshots: Array = []

	for entry in medias:
		if not entry is Dictionary:
			continue
		var mtype: String = str(entry.get("type", ""))
		var url: String = str(entry.get("url", ""))
		var region: String = str(entry.get("region", ""))
		if url.is_empty():
			continue

		if mtype == "wheel" or mtype == "wheel-hd":
			candidates["wheel"].append({"url": url, "region": region, "type": mtype})
		elif mtype == "box-texture":
			candidates["box"].append({"url": url, "region": region})
		elif mtype == "support-texture" and not arcade:
			candidates["label"].append({
				"url": url, "region": region, "support": int(entry.get("support", 0)),
			})
		elif mtype == "support-2D" and arcade:
			candidates["label"].append({
				"url": url, "region": region, "support": int(entry.get("support", 0)),
			})
		elif mtype == "manuel":
			candidates["manual"].append({"url": url, "region": region})
		elif panels and PANEL_TYPES.has(mtype):
			candidates[PANEL_TYPES[mtype]].append({"url": url, "region": region})
		elif mtype == "video-normalized" and extras.has("video"):
			# The smaller, level-matched encode (Point Blank: 2.6 MB against 6.9): first in line, so it wins
			# a tie on region and the plain `video` is only the fallback. A cabinet's video is data spent on
			# one game.
			candidates["video"].insert(0, {"url": url, "region": region})
		elif mtype == "video" and extras.has("video"):
			candidates["video"].append({"url": url, "region": region})
		elif mtype == "sstitle" and extras.has("title"):
			candidates["title"].append({"url": url, "region": region})
		elif mtype == "ss" and extras.has("title"):
			screenshots.append({"url": url, "region": region})
	if extras.has("title") and (candidates["title"] as Array).is_empty() and not screenshots.is_empty():
		print("[ScreenscraperClient] Media[title] no title screen: the game's screenshot stands in")
		candidates["title"] = screenshots

	# A multi-disc game carries one support-texture per disc, keyed by the media
	# entry's "support" number, which must match the ROM's own romnumsupport.
	# Disc identity outranks region: a disc-2 label from another region beats
	# disc 1 from the ROM's own. Game-level media (box, manual) carry no
	# "support" and stay untouched.
	#
	# Only a set with more than one disc is filtered. "support" is optional
	# metadata that most cartridge labels do not carry, and a single-cartridge
	# ROM still reports romnumsupport 1, so filtering on that alone scored every
	# unnumbered label as disc 0 and threw it away: Super Mario Advance (USA,
	# Europe) has us and eu labels with no number and jp ones numbered 1, and
	# scraped the Japanese cartridge.
	if disc_num > 0 and disc_total > 1:
		var all_labels: Array = candidates["label"]
		var own_disc: Array = all_labels.filter(
			func(c: Dictionary) -> bool: return int(c.get("support", 0)) == disc_num
		)
		print("[ScreenscraperClient] Media[label] disc %d: %d of %d candidates" % [
			disc_num, own_disc.size(), all_labels.size()])
		if not own_disc.is_empty():
			candidates["label"] = own_disc

	# A case's three panels come from ONE region or not at all: a back from one market beside a front from another
	# is no case anybody owned.
	if panels:
		var whole := panel_set(candidates, effective_priorities)
		for kind: String in PANEL_MEDIA:
			result[kind] = str(whole.get(kind, ""))
		print("[ScreenscraperClient] Media[case panels] %s" % (
			"no region has all three" if whole.is_empty() else "picked region=%s" % str(whole["region"])))
		# With its three panels a disc game needs no wrap: they are the wrap's own parts, cut where they end.
		if cased and not whole.is_empty():
			candidates["box"] = []

	# For each media type, pick best by effective region priority
	for key: String in result.keys():
		var cands: Array = candidates[key]
		if cands.is_empty() or PANEL_MEDIA.has(key):
			continue
		var picked_region := ""
		var found := false
		for prio: String in effective_priorities:
			for c: Dictionary in cands:
				if c.get("region", "") == prio:
					result[key] = c["url"]
					picked_region = prio
					found = true
					break
			if found:
				break
		if not found:
			# Fallback: first available
			var fallback: Dictionary = cands[0]
			result[key] = fallback.get("url", "")
			picked_region = fallback.get("region", "?")
		var regions_available := str(cands.map(func(c: Dictionary) -> String: return c.get("region", "")))
		print("[ScreenscraperClient] Media[%s] regions=%s → picked region=%s" % [key, regions_available, picked_region])

	# The labels after the picked one, best first: ScreenScraper does not say which medium a label is of, and a game
	# released on floppy and on CD (a DOS or Amiga game) can come back with the CD's texture. The download checks
	# the picture against the system's medium and falls through this list (download_all_media).
	if not str(result["label"]).is_empty():
		var alts: Array = []
		for c: Dictionary in ranked_by_region(candidates["label"], effective_priorities):
			var u := str(c.get("url", ""))
			if u != result["label"] and not alts.has(u):
				alts.append(u)
		if not alts.is_empty():
			result["label_alts"] = alts

	return result


## `cands` ({url, region}) in `priorities` order, the ones in no listed region after, as they came.
static func ranked_by_region(cands: Array, priorities: Array) -> Array:
	var out: Array = []
	for prio: Variant in priorities:
		for c: Dictionary in cands:
			if str(c.get("region", "")) == str(prio) and not out.has(c):
				out.append(c)
	for c: Dictionary in cands:
		if not out.has(c):
			out.append(c)
	return out


## Download a media file to the given destination path. Emits media_download_completed
## or media_download_failed.
func download_media(media_type: String, url: String, dest_path: String) -> void:
	if url.is_empty():
		media_download_failed.emit(media_type, "No URL")
		return

	await _wait_for_rate_limit()

	var dir_path := dest_path.get_base_dir()
	DirAccess.make_dir_recursive_absolute(dir_path)

	var http := HTTPRequest.new()
	http.use_threads = true
	http.timeout = REQUEST_TIMEOUT
	# Into a .part file, renamed over dest_path once it is whole: written to
	# dest_path itself, the menu found a box half downloaded and decoded it
	# ("read beyond end of data", ERR_FILE_CORRUPT, and that art dead for the run).
	http.download_file = part_path(dest_path)
	add_child(http)
	_media_downloads[media_type] = http

	http.request_completed.connect(
		func(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray):
			_on_media_download_completed(media_type, result, response_code, dest_path)
	)

	_last_request_time_ms = Time.get_ticks_msec()
	var err := http.request(url)
	if err != OK:
		_cleanup_media_download(media_type)
		media_download_failed.emit(media_type, "Failed to start request (err %d)" % err)
		return

	media_download_started.emit(media_type)


func _on_media_download_completed(media_type: String, result: int,
								  response_code: int, dest_path: String) -> void:
	_cleanup_media_download(media_type)
	print("[ScreenscraperClient] Media download: type=%s result=%d code=%d path=%s" % [media_type, result, response_code, dest_path])

	var part := part_path(dest_path)
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		if FileAccess.file_exists(part):
			DirAccess.remove_absolute(part)
		# The body went to a file, so there is no sentence to read — the code's
		# own label is all this one can say.
		media_download_failed.emit(media_type,
			_describe_failure(result, response_code, PackedByteArray()))
		return

	# Check minimum file size
	if FileAccess.file_exists(part):
		var file := FileAccess.open(part, FileAccess.READ)
		if file and file.get_length() < MIN_MEDIA_SIZE:
			file.close()
			DirAccess.remove_absolute(part)
			media_download_failed.emit(media_type, "File too small (likely error response)")
			return
		if file:
			file.close()
	# Whole: in its place in one step (over an older one of the same name).
	if FileAccess.file_exists(dest_path):
		DirAccess.remove_absolute(dest_path)
	var moved := DirAccess.rename_absolute(part, dest_path)
	if moved != OK:
		push_warning("[ScreenscraperClient] could not move %s into place: %s" % [part, error_string(moved)])
		media_download_failed.emit(media_type, "Could not save the file (%s)" % error_string(moved))
		return

	# A label of the other medium (a CD's texture for a floppy game, a floppy's for a disc one) is no label of
	# this one: drop it and take the next candidate; with none left, no label, so the game's cover stands in.
	if media_type == "label" and not _label_expect.is_empty():
		var seen := label_medium(Image.load_from_file(dest_path))
		if not seen.is_empty() and seen != _label_expect:
			DirAccess.remove_absolute(dest_path)
			print("[ScreenscraperClient] Media[label] is a %s's, wanted a %s's: %d more to try" % [
				seen, _label_expect, _label_alts.size()])
			if not _label_alts.is_empty():
				# Held in flight while the next one waits out the rate limit, so the queue does not move on.
				_media_downloads[media_type] = null
				download_media(media_type, str(_label_alts.pop_front()), dest_path)
				return
			media_download_failed.emit(media_type, "No %s label (only the %s's)" % [_label_expect, seen])
			return

	media_download_completed.emit(media_type, dest_path)


## What medium a label scan pictures: "disc" for a round picture on a clear ground (its four corners see
## through), "floppy" for one that fills its frame (a floppy's chamfered corner leaves at most one clear), ""
## when it cannot tell (no picture, or two or three clear corners).
static func label_medium(img: Image) -> String:
	if img == null or img.is_empty():
		return ""
	var w := img.get_width()
	var h := img.get_height()
	if not img.detect_alpha():
		return "floppy"
	# A disc's corner at 8% in lies outside its circle (0.59 of the half-width from the centre, and the rim at 0.5).
	var clear := 0
	for p: Vector2 in [Vector2(0.08, 0.08), Vector2(0.92, 0.08), Vector2(0.08, 0.92), Vector2(0.92, 0.92)]:
		if img.get_pixel(int(p.x * (w - 1)), int(p.y * (h - 1))).a < 0.1:
			clear += 1
	var squarish := absf(float(w) / float(h) - 1.0) < 0.15
	if clear == 4 and squarish:
		return "disc"
	if clear <= 1:
		return "floppy"
	return ""


## Where a download is written until it is whole.
static func part_path(dest_path: String) -> String:
	return dest_path + ".part"


## A game case's back, side and front from one region ({kind: url, "region": code}): the first region of
## `priorities` that has all three, else the first that has; {} when none does.
static func panel_set(candidates: Dictionary, priorities: Array) -> Dictionary:
	var whole: Array = []
	for c: Dictionary in candidates.get(PANEL_MEDIA[0], []):
		var region := str(c.get("region", ""))
		if whole.has(region):
			continue
		var all := true
		for kind: String in PANEL_MEDIA:
			if not (candidates.get(kind, []) as Array).any(
					func(o: Dictionary) -> bool: return str(o.get("region", "")) == region):
				all = false
		if all:
			whole.append(region)
	if whole.is_empty():
		return {}
	var pick: String = whole[0]
	for code: Variant in priorities:
		if whole.has(str(code)):
			pick = str(code)
			break
	var out := {"region": pick}
	for kind: String in PANEL_MEDIA:
		for c: Dictionary in candidates[kind]:
			if str(c.get("region", "")) == pick:
				out[kind] = str(c.get("url", ""))
				break
	return out


## Start downloading all available media for a scraped result.
## rom_basename: e.g. "Banjo-Kazooie (USA)" (no extension)
##
## Each download is AWAITED, which is what makes _wait_for_rate_limit mean
## anything: it compares against _last_request_time_ms, and that stamp is only
## written once a request has actually been issued. Firing all four without
## awaiting has every one of them read the same stamp, sleep the same interval
## and then issue together, so the server sees a burst — the opposite of the
## serialised client auto_scraper.gd documents itself as relying on. The await
## returns as soon as the request is in flight, not when the file lands, so the
## four transfers still overlap; only their STARTS are spaced.
func download_all_media(scrape_result: Dictionary, systemid: String, rom_basename: String) -> void:
	var media: Dictionary = scrape_result.get("media", {})
	var media_root := RomLibrary.rom_dir_for_system(systemid).path_join("media")
	var type_map := _media_types()
	# What medium the label must picture, and the candidates to fall to when it does not (_on_media_download_completed).
	_label_expect = "disc" if MediaDimensions.is_disc_system(systemid) \
		else "floppy" if MediaDimensions.uses_floppy(systemid) else ""
	_label_alts = (media.get("label_alts", []) as Array).duplicate()
	for mtype: String in media_to_fetch(scrape_result):
		var url: String = media.get(mtype, "")
		# Determine file extension from URL if possible
		var ext: String = type_map[mtype]["ext"]
		var url_ext := url.get_extension().to_lower()
		if MEDIA_EXTS.has(mtype):
			if (MEDIA_EXTS[mtype] as Array).has(url_ext):
				ext = "." + url_ext
		elif not url_ext.is_empty() and url_ext.length() <= 4:
			ext = "." + url_ext
		var dir_name: String = type_map[mtype]["dir"]
		var dest := media_root.path_join(dir_name).path_join(rom_basename + ext)
		await download_media(mtype, url, dest)


## What each media type is called to a player (the Activity page).
const MEDIA_WORDS := {
	"wheel": "Logo", "box": "Box art", "label": "Label", "manual": "Manual", "video": "Video",
	"title": "Title screen", "box_back": "Box back", "box_side": "Box spine", "box_front": "Box front",
}


## Every media type a scrape can fetch, in the order it fetches them: its folder
## and the file it is saved as when the URL does not say.
static func _media_types() -> Dictionary:
	var type_map := {
		"wheel": {"dir": "wheel", "ext": ".png"},
		"box": {"dir": "box", "ext": ".png"},
		"label": {"dir": "label", "ext": ".png"},
		"manual": {"dir": "manual", "ext": ".pdf"},
		"video": {"dir": "video", "ext": ".mp4"},
		"title": {"dir": "title", "ext": ".png"},
	}
	for kind: String in PANEL_MEDIA:
		type_map[kind] = {"dir": kind, "ext": ".png"}
	return type_map


## The media types download_all_media will fetch for `scrape_result`, in order:
## the ones it found a URL for, less what `media_filter` leaves out. What the
## Activity page lists under a game being scraped.
func media_to_fetch(scrape_result: Dictionary) -> Array[String]:
	var media: Dictionary = scrape_result.get("media", {})
	var out: Array[String] = []
	for mtype: String in _media_types():
		if str(media.get(mtype, "")).is_empty():
			continue
		if not media_filter.is_empty() and not media_filter.has(mtype):
			continue
		out.append(mtype)
	return out


## Media transfers still in flight. download_all_media returns once the last
## one has STARTED, so a caller that must not overlap two games' downloads —
## _media_downloads is keyed by media type — polls this to zero first.
func pending_media_count() -> int:
	return _media_downloads.size()


func _wait_for_rate_limit() -> void:
	var now := Time.get_ticks_msec()
	var elapsed := now - _last_request_time_ms
	if elapsed < MIN_REQUEST_INTERVAL_MS:
		var wait_ms := MIN_REQUEST_INTERVAL_MS - elapsed
		await get_tree().create_timer(float(wait_ms) / 1000.0).timeout


func _cleanup_scrape_http() -> void:
	if is_instance_valid(_scrape_http):
		_scrape_http.queue_free()
	_scrape_http = null


func _cleanup_media_download(media_type: String) -> void:
	if _media_downloads.has(media_type):
		var http: HTTPRequest = _media_downloads[media_type]
		if is_instance_valid(http):
			http.queue_free()
		_media_downloads.erase(media_type)
