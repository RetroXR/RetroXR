## MenuIcons — the Nerd Font glyphs the menu draws, the font that can render
## them, and the two small badges built from both.
##
## The menu's theme font has no Nerd Font glyphs, so a codepoint dropped into a
## plain Label renders as tofu. Anything using ICON_* must set symbols() as its
## font, which is what badge() and recommended_badge() do for you.
##
## Codepoints verified present in RetroXR/fonts/SymbolsNerdFont-Regular.ttf.
## All static. Never instantiated.
class_name MenuIcons
extends RefCounted

const FONT_PATH := "res://fonts/SymbolsNerdFont-Regular.ttf"
## Outlets the Nerd Font lacks (Type K, M, D, H) at U+F2000..F2003, drawn on its
## power_socket frame by Tools/art/gen_socket_glyphs.py.
const SOCKETS_FONT_PATH := "res://fonts/RetroXR-Sockets.ttf"
const ROMM_MARK_PATH := "res://Textures/RomM/romm_logo.svg"
const KAVITA_MARK_PATH := "res://Textures/Kavita/kavita_logo.svg"
const KOMGA_MARK_PATH := "res://Textures/Komga/komga_logo.svg"
const JELLYFIN_MARK_PATH := "res://Textures/Jellyfin/jellyfin_logo.svg"
const NAVIDROME_MARK_PATH := "res://Textures/Navidrome/navidrome_logo.png"
## A subset of Noto Color Emoji holding only the flags below. No platform font
## can be trusted for them: Windows' emoji font has no flags at all.
const FLAGS_FONT_PATH := "res://fonts/NotoColorEmoji-Flags.ttf"

## Region name or code, lowercased, to the ISO 3166 country whose flag it draws.
const REGION_FLAGS := {
	"usa": "US", "us": "US",
	"europe": "EU", "eu": "EU",
	"japan": "JP", "jp": "JP",
	"germany": "DE", "de": "DE",
	"france": "FR", "fr": "FR",
	"italy": "IT", "it": "IT",
	"spain": "ES", "es": "ES",
	"korea": "KR", "kr": "KR",
	"australia": "AU", "au": "AU",
	"netherlands": "NL", "nl": "NL",
	"taiwan": "TW", "tw": "TW",
	"russia": "RU", "ru": "RU",
	"uk": "GB", "united kingdom": "GB", "england": "GB",
	"brazil": "BR", "br": "BR",
	"sweden": "SE", "se": "SE",
	"china": "CN", "cn": "CN",
	"finland": "FI", "fi": "FI",
	"canada": "CA", "ca": "CA",
	"norway": "NO", "no": "NO",
	"greece": "GR", "gr": "GR",
	"hong kong": "HK", "hk": "HK",
	"denmark": "DK", "dk": "DK",
	"portugal": "PT", "pt": "PT",
	"poland": "PL", "pl": "PL",
	"mexico": "MX", "mx": "MX",
	"argentina": "AR", "ar": "AR",
	"india": "IN", "in": "IN",
	"belgium": "BE", "be": "BE",
	"switzerland": "CH", "ch": "CH",
	"austria": "AT", "at": "AT",
	"new zealand": "NZ", "nz": "NZ",
	"israel": "IL", "il": "IL",
	"czech": "CZ", "cz": "CZ",
	"croatia": "HR", "hr": "HR",
	"turkey": "TR", "tr": "TR",
	"south africa": "ZA", "za": "ZA",
	"ireland": "IE", "ie": "IE",
	"singapore": "SG", "sg": "SG",
	"thailand": "TH", "th": "TH",
	"indonesia": "ID", "id": "ID",
	"malaysia": "MY", "my": "MY",
	"philippines": "PH", "ph": "PH",
	"vietnam": "VN", "vn": "VN",
	"ukraine": "UA", "ua": "UA",
	"hungary": "HU", "hu": "HU",
	"romania": "RO", "ro": "RO",
}
## Regions drawn by something other than a two-letter country flag.
const REGION_GLYPHS := {
	"world": [0x1F310], "wor": [0x1F310],
	"asia": [0x1F30F], "asi": [0x1F30F],
}

# Two different delete glyphs is deliberate: the pictogram encodes whether the
# file can be got back. (At row size the two trash cans look near-identical, so
# the confirm text carries the real distinction — the glyph is a support cue.)
const DOWNLOAD  := 0xF0ED    # fa-cloud_download  — on the server, not here
const BUSY      := 0xF019    # fa-download        — coming down to us now
const FILE_SERVER := 0xF0870  # md-folder_network
const UPLOAD    := 0xF093    # fa-upload          — going out from us now
const PAUSED    := 0xF04C    # fa-pause           — stalled, waiting on someone
const DELETE    := 0xF01B4   # md-delete          — reversible (still on server)
const DELETE_FOREVER := 0xF05E8  # md-delete_forever — local only, gone for good
const RETRY     := 0xF021    # fa-refresh
const ERROR     := 0xF071    # fa-warning
const GAMEPAD   := 0xF11B    # fa-gamepad
const BOOK      := 0xF05DA   # md-book_open_page_variant
const CHIP      := 0xF061A   # md-chip -- a NAOMI GD-ROM game's key chip
const CASE      := 0xF0025   # md-album -- a disc game in its case, discs and manual inside
const SCRAPE    := 0xF0866   # md-database_search
const RESCRAPE  := 0xF05C2   # md-database_refresh — scraped already, scrape again
const SCRAPE_ALL := 0xF163B  # md-database_arrow_down — every unscraped game on the page
const FILTER    := 0xF0B0    # fa-filter
const REGION    := 0xF01E7   # md-earth
const RECOMMENDED := 0xF0124 # md-certificate     — the pick for this system
const CHECK     := 0xF012C   # md-check           — firmware present
const CROSS     := 0xF0159   # md-close_thick     — required firmware absent
const DASH      := 0xF0374   # md-minus           — optional firmware absent
const SETTINGS  := 0xF013    # fa-cog             — edit this core's options
const SCAN_QR   := 0xF0433   # md-qrcode_scan     — pair by looking at RomM's code
const CARD_SAVES := 0xF0279  # md-format_list_bulleted — list what a card holds
const RENAME    := 0xF03EB   # md-pencil          — rename in place
const MOVE      := 0xF04E1   # md-swap_horizontal — move a save to another card
const SYNC_ON   := 0xF063F   # md-cloud_sync      — kept in step with RomM
const SYNC_OFF  := 0xF0164   # md-cloud_off_outline — local only
const UPDATE    := 0xF01B    # fa-circle_up       — installed, but newer on the buildbot
const EXPAND    := 0xF0140   # md-chevron_down    — open a row's picker
const VIEW_TILES := 0xF0570  # md-view_grid       — show a list as tiles
const VIEW_LIST := 0xF0572   # md-view_list       — show it as rows
const FOLDED    := 0xF0142   # md-chevron_right   — a folded group; press to open it
const COLLAPSE  := 0xF0143   # md-chevron_up      — close it again
const MOVE_UP   := 0xF0737   # md-arrow_up_bold   — earlier in a priority list
const MOVE_DOWN := 0xF072E   # md-arrow_down_bold — later in it
const CHECKBOX_ON  := 0xF0132  # md-checkbox_marked — in a multi-select list
const CHECKBOX_OFF := 0xF0131  # md-checkbox_blank_outline — left out of it
const CLOSE     := 0xF0156   # md-close           — dismiss a panel
const PLUS      := 0xF0415   # md-plus            — make a new one
const SAVE_OVER := 0xF0C7    # fa-save            — write over the save that is there
const BACK      := 0xF004D   # md-arrow_left      — up a level in the menu
const DOT       := 0xF09DE   # md-circle_medium   — the one in use right now
const ROTATE_CCW := 0xF0E2   # fa-rotate_left     — turn a poster
const ROTATE_CW  := 0xF01E   # fa-rotate_right
const BACKSPACE := 0xF006E   # md-backspace       — on-menu keypad
const LOCK      := 0xF033E   # md-lock            — pinned where it stands
const LOCK_OPEN := 0xF033F   # md-lock_open       — free to be picked up
const PALETTE := 0xF03D8     # md-palette         — held, a thing's shells and colors
const NETPLAY   := 0xF06F3   # md-network         — this core can hold a session
const PLAY      := 0xF04B    # fa-play            — run a minigame off a VMU
const STOP      := 0xF04D    # fa-stop            — power that minigame off
const BSX_MEMORY_PACK := 0xEF5F  # fa-satellite   — a Satellaview pack we minted
const BSX_PACK_CONTENTS := 0xEF60 # fa-satellite-dish — what is written on a pack
const MEDIA_MOVIE    := 0xF0381   # md-movie           -- a film with no cover yet
const MEDIA_SERIES   := 0xF0502   # md-television      -- a series
const MEDIA_SEASON   := 0xF0D18   # md-filmstrip_box_multiple -- a season
const MEDIA_EPISODE  := 0xF0230   # md-filmstrip       -- an episode
const MEDIA_ARTIST   := 0xF0803   # md-account_music   -- an artist / Artists
const MEDIA_ALBUM    := 0xF0025   # md-album           -- an album / Albums
const MEDIA_PLAYLIST := 0xF0CB8   # md-playlist_music  -- a playlist / Playlists
const MEDIA_SONG     := 0xF0387   # md-music_note      -- a song
const MEDIA_FOLDER   := 0xF024B   # md-folder          -- any other container
const POSTER         := 0xF02E9   # md-image           -- hang a server's picture as a poster
const BACKDROP       := 0xF02EA   # md-image_area      -- its wide backdrop
const LOCATE    := 0xEE2B    # fa-bell_concierge  — point me at it (SCENE > Objects)

## md-numeric_N_box by disc number. A table, not arithmetic: the font's run is
## three codepoints a digit EXCEPT 5, which sits one further on (0xF03B0 is the
## outlined 5), and 10 is nowhere near the rest.
const DISC_BOXES := {
	1: 0xF03A4, 2: 0xF03A7, 3: 0xF03AA, 4: 0xF03AD, 5: 0xF03B1,
	6: 0xF03B3, 7: 0xF03B6, 8: 0xF03B9, 9: 0xF03BC, 10: 0xF0F7D,
}

# Status tints, from the menu theme in use (MenuTheme writes them: refresh).
static var TINT_DOWNLOAD: Color
static var TINT_BUSY: Color
static var TINT_DELETE: Color
static var TINT_OK: Color
static var TINT_WARN: Color
static var TINT_MUTED: Color
## The SCENE menu's Locate: the cyan of the outline and arrow it raises.
static var TINT_LOCATE: Color

static var _tints_loaded := false


static func refresh() -> void:
	_tints_loaded = true
	# The fonts are the theme's too: built again the next time one is asked for.
	_font = null
	_wrapped.clear()
	TINT_DOWNLOAD = MenuTheme.color(&"download")
	TINT_BUSY = MenuTheme.color(&"busy")
	TINT_DELETE = MenuTheme.color(&"bad")
	TINT_OK = MenuTheme.color(&"ok")
	TINT_WARN = MenuTheme.color(&"warn")
	TINT_MUTED = MenuTheme.color(&"muted")
	TINT_LOCATE = MenuTheme.color(&"locate")


static func _static_init() -> void:
	if not _tints_loaded:
		MenuTheme.active_id()


## Built once and shared — the ROM list recycles rows, so a FontVariation per
## row (or per bind) would churn resources on every scroll.
static var _font: FontVariation = null
## base font instance id -> the same font with the glyphs behind it.
static var _wrapped: Dictionary = {}
static var _case_icons := {}
static var _romm_mark: Texture2D = null
static var _kavita_mark: Texture2D = null
static var _komga_mark: Texture2D = null
static var _jellyfin_mark: Texture2D = null
static var _navidrome_mark: Texture2D = null
static var _flags_font: FontFile = null
static var _disc_re: RegEx = null


## The theme font with the flag font and the Nerd Font behind it as fallbacks,
## so a Label can carry ordinary text, a region flag and an ICON_* codepoint.
static func symbols() -> FontVariation:
	if _font != null:
		return _font
	_font = FontVariation.new()
	var body := MenuTheme.font("body")
	_font.base_font = body if body != null else ThemeDB.fallback_font
	_font.fallbacks = _glyph_fallbacks()
	return _font


## Flags first: that font holds nothing but flags, so it cannot shadow a glyph.
static func _glyph_fallbacks() -> Array[Font]:
	var out: Array[Font] = []
	# A theme's own glyphs first: where it has one at a codepoint of the
	# game's, its is the one drawn.
	var own := MenuTheme.font("icons")
	if own != null:
		out.append(own)
	var flags := flags_font()
	if flags != null:
		out.append(flags)
	var glyphs: Font = load(FONT_PATH)
	if glyphs != null:
		out.append(glyphs)
	var sockets: Font = load(SOCKETS_FONT_PATH)
	if sockets != null:
		out.append(sockets)
	return out


## A caller that already has a font of its own still needs the glyph table
## behind it: substituting symbols() would throw that font away, and using it
## as-is drops every ICON_* into a tofu box.
static func with_symbols(base: Font) -> Font:
	if base == null:
		return symbols()
	var key := base.get_instance_id()
	if _wrapped.has(key):
		return _wrapped[key]
	var fv := FontVariation.new()
	fv.base_font = base
	fv.fallbacks = _glyph_fallbacks()
	_wrapped[key] = fv
	return fv


## The same with spaces as wide as the menu font's at this size: the names of a list whose rows are each in a font of
## their own then start in one line, as the room for the tick is made of spaces.
static func with_symbols_at(base: Font, size: int) -> Font:
	var key := "%d at %d" % [base.get_instance_id(), size]
	if not _wrapped.has(key):
		var fv := FontVariation.new()
		fv.base_font = base
		fv.fallbacks = _glyph_fallbacks()
		var widths: Array = [symbols(), base].map(func(f: Font) -> float:
			return f.get_string_size(" ".repeat(20), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 20.0)
		fv.spacing_space = roundi(widths[0] - widths[1])
		_wrapped[key] = fv
	return _wrapped[key]


## The font region_flag() strings must be drawn in. Its glyphs are colour
## bitmaps at one embedded size, scaled to the label's font size — which is why
## its import keeps embedded bitmaps and generates mipmaps.
static func flags_font() -> FontFile:
	if _flags_font == null:
		_flags_font = load(FLAGS_FONT_PATH) as FontFile
		if _flags_font != null:
			_flags_font.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
	return _flags_font


## The flag for one region as RomM or ScreenScraper names it, or "" for a region
## with none (Unknown, Unlicensed, Public Domain).
static func region_flag(region: String) -> String:
	var key := region.strip_edges().to_lower()
	if REGION_GLYPHS.has(key):
		var glyphs := ""
		for cp: int in REGION_GLYPHS[key]:
			glyphs += String.chr(cp)
		return glyphs
	var iso := str(REGION_FLAGS.get(key, ""))
	if iso.length() != 2:
		return ""
	return String.chr(0x1F1E6 + iso.unicode_at(0) - 65) \
		+ String.chr(0x1F1E6 + iso.unicode_at(1) - 65)


## The regions a file name says, the way No-Intro and Redump write them: the
## first bracketed group naming any, "(USA, Europe)" both. Only whole names (and
## "UK"): a two-letter group is the languages, "(En,Fr,De)", not France and
## Germany. Empty when the name says none.
static func regions_in_name(file_name: String) -> PackedStringArray:
	var out := PackedStringArray()
	if _group_re == null:
		_group_re = RegEx.create_from_string("\\(([^()]*)\\)")
	for m: RegExMatch in _group_re.search_all(file_name):
		for part: String in m.get_string(1).split(",", false):
			var key := part.strip_edges().to_lower()
			if (key.length() > 2 or key == "uk") and (REGION_FLAGS.has(key) or REGION_GLYPHS.has(key)):
				out.append(key)
		if not out.is_empty():
			return out
	return out


static var _group_re: RegEx = null


## Each distinct flag for a row's regions, in order.
static func region_flags(regions: PackedStringArray) -> String:
	var out := PackedStringArray()
	for r: String in regions:
		var flag := region_flag(r)
		if not flag.is_empty() and flag not in out:
			out.append(flag)
	return "".join(out)


## Which disc of its game a ROM file is, read off the name the way Redump and
## No-Intro write it — "(Disc 2)", "(Disk 1 of 4)", "[CD3]" — or 0 for a file
## that names none. The gamelist keeps no disc number, and the name is there for
## a game scraped before anything asked.
static func disc_number(romname: String) -> int:
	if _disc_re == null:
		_disc_re = RegEx.create_from_string("(?i)[(\\[]\\s*(?:dis[ck]|cd)\\s*(\\d+)")
	var m := _disc_re.search(romname)
	return int(m.get_string(1)) if m != null else 0


## The boxed numeral for a disc, the plain number past the last box the font
## has, or "" for no disc. Must be drawn in symbols().
static func disc_badge(disc: int) -> String:
	if disc <= 0:
		return ""
	if DISC_BOXES.has(disc):
		return String.chr(DISC_BOXES[disc])
	return str(disc)


## The RomM logo, for marking rows that came from the server. Null if absent.
## The games row's picture of a game's case: `shape` is GameCase.icon_of's "square", "tall", "square_multi" or
## "tall_multi" (Textures/Menu/case_*.svg, drawn on the font's own 24-unit grid). Null when there is no such file.
static func case_icon(shape: String) -> Texture2D:
	if not _case_icons.has(shape):
		var path := "res://Textures/Menu/case_%s.svg" % shape
		_case_icons[shape] = load(path) if ResourceLoader.exists(path) else null
	return _case_icons[shape]


static func romm_mark() -> Texture2D:
	if _romm_mark == null and ResourceLoader.exists(ROMM_MARK_PATH):
		_romm_mark = load(ROMM_MARK_PATH)
	return _romm_mark


## Kavita's logo, marking its library on the Books tab and its OPTIONS tab.
static func kavita_mark() -> Texture2D:
	if _kavita_mark == null and ResourceLoader.exists(KAVITA_MARK_PATH):
		_kavita_mark = load(KAVITA_MARK_PATH)
	return _kavita_mark


## Komga's logo, marking its library on the Books tab and its page under OPTIONS > Connectors.
static func komga_mark() -> Texture2D:
	if _komga_mark == null and ResourceLoader.exists(KOMGA_MARK_PATH):
		_komga_mark = load(KOMGA_MARK_PATH)
	return _komga_mark


## Jellyfin's logo, marking its chip on the Videos / DVDs / Cassettes / CDs tabs and its page
## under OPTIONS > Connectors.
static func jellyfin_mark() -> Texture2D:
	if _jellyfin_mark == null and ResourceLoader.exists(JELLYFIN_MARK_PATH):
		_jellyfin_mark = load(JELLYFIN_MARK_PATH)
	return _jellyfin_mark


## Navidrome's logo, which stands for every Subsonic-API server (Subsonic itself has no
## logo this project may use): the Subsonic chip and its page under OPTIONS > Connectors.
static func navidrome_mark() -> Texture2D:
	if _navidrome_mark == null and ResourceLoader.exists(NAVIDROME_MARK_PATH):
		_navidrome_mark = load(NAVIDROME_MARK_PATH)
	return _navidrome_mark


## The "Recommended" badge shown against a system's suggested core.
static func recommended_badge(font_size: int) -> Label:
	var lbl := MenuStyle.label("%s  Recommended" % String.chr(RECOMMENDED),
		font_size, MenuStyle.COLOR_RECOMMENDED)
	lbl.add_theme_font_override("font", symbols())
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return lbl


## The core's own `is_experimental` flag, which 57 of the bundled .info files
## set. Independent of the recommendation — a core can be the best available for
## a system and still be work in progress, so both badges can show at once.
static func experimental_badge(font_size: int) -> Label:
	var lbl := MenuStyle.label("%s  Experimental" % String.chr(ERROR),
		font_size, TINT_WARN)
	lbl.add_theme_font_override("font", symbols())
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.tooltip_text = "The core's authors mark this one as experimental — expect bugs"
	return lbl


## The colour a strategy is drawn in, brightest for the strongest.
static func netplay_tint(strategy: int) -> Color:
	match strategy:
		NetplayCores.Strategy.ROLLBACK:
			return MenuStyle.COLOR_NETPLAY
		NetplayCores.Strategy.DETERMINISM:
			return MenuStyle.COLOR_NETPLAY_DET
		_:
			return MenuStyle.COLOR_NETPLAY_LOCK


## The netplay badge for a core, or null when the core is not vetted for one.
## Takes the core name rather than a strategy so every caller gets the same
## gate; NetplayCores.listed_strategy is the one that ignores the debug switch.
static func netplay_badge(font_size: int, core_name: String) -> Label:
	var strategy := NetplayCores.listed_strategy(core_name)
	if strategy < 0:
		return null
	var word := NetplaySession.strategy_str(strategy).capitalize()
	var lbl := MenuStyle.label("%s  Netplay · %s" % [String.chr(NETPLAY), word],
		font_size, netplay_tint(strategy))
	lbl.add_theme_font_override("font", symbols())
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.tooltip_text = "Verified for online play with other players running this core"
	return lbl


## Reads the flag off a parsed .info entry. Written unquoted in two of the
## bundled files and quoted in the rest; the parser strips quotes, so both
## arrive here as the bare word.
static func is_experimental(info: Dictionary) -> bool:
	return str(info.get("is_experimental", "false")).strip_edges().to_lower() == "true"
