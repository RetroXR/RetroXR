## SpawnMenuAboutView — the menu's ABOUT tab: author, donate, and the credits.
##
## Several of these are licence obligations rather than courtesies — the CC BY
## models and the Meta XR Audio SDK both require the notice be reproduced
## wherever the work ships — so treat the tables below as something to add to,
## never to prune.
##
## The five credit sections were five copies of "header, rows, note, spacer".
## They are one table and one loop now, so a new section is a row of data.
class_name SpawnMenuAboutView
extends ScrollContainer

## "Show the welcome page again" pressed (WelcomePanel). The menu relays it.
signal welcome_requested

## [header, [[title, author, licence], ...], note] — note "" for no note.
const SECTIONS: Array = [
	["OPEN SOURCE LIBRARIES", [
		# Ours now — the 2026-03-07 import has been rewritten and outgrown many
		# times over. The upstream it started from is credited in the note below,
		# which is where the MIT obligation is discharged.
		["libretro-godot",    "XenuIsWatching", "MIT"],
		["pdfium",            "The Chromium Authors", "BSD 3-Clause"],
		["godot-xr-tools",   "Bastiaan Olij",   "MIT"],
		["godot-cpp",        "Godot Engine contributors", "MIT"],
		["SDL3",             "Sam Lantinga / SDL contributors", "zlib"],
		["libretro-common",  "libretro team",   "MIT"],
		["ReaderWriterQueue","Cameron Desrochers","BSD"],
		["libVLC",           "VideoLAN",        "LGPL v2.1"],
		["Nerd Fonts",       "Ryan L McIntyre", "MIT"],
		["Noto Color Emoji (region flags)", "Google", "OFL 1.1"],
		["Michroma (RETRO XR appliance lettering and displays)", "The Michroma Project Authors", "OFL 1.1"],
		["Open Sans (EPUB pages)", "The Open Sans Project Authors", "OFL 1.1"],
		["DejaVu Sans Mono (the PC's BIOS screen)", "Bitstream, Tavmjong Bah, DejaVu contributors", "Bitstream Vera licence"],
		["RomM",             "RomM contributors", "AGPL v3"],
		["Kavita (logo)",    "Kavita contributors", "GPL v3"],
		["Komga (logo)",     "Komga contributors", "MIT"],
		["Navidrome (logo)", "Navidrome contributors", "GPL v3"],
		["buram (Sega CD backup RAM)", "Ian Karlsson", "MIT"],
		["Minimal AgX (the Starlight Arcade's and the Chicago High-Rise's tonemap)", "Missing Deadlines / Benjamin Wrensch", "MIT"],
	], "libretro-godot began as a fork of SK.Libretro.Godot by SKurdt (MIT)."],

	# Deliberately not folded into the list above: the Meta XR Audio SDK is not
	# open source, and its licence requires the copyright notice be reproduced
	# wherever the library ships.
	["THIRD-PARTY SDKS", [
		["Meta XR Audio SDK", "Meta Platforms, Inc.", "Oculus SDK License"],
	], "Spatial audio on Quest is HRTF-rendered by the Meta XR Audio SDK, "
		+ "which places each sound in three dimensions rather than simply panning it "
		+ "left and right. Where the SDK is unavailable the room falls back to Godot's "
		+ "built-in 3D audio."],

	["ARTWORK", [
		["Systematic icon set", "BAXY Square — github.com/baxysquare", "MIT"],
		["Input Prompts", "Kenney — kenney.nl", "CC0 1.0"],
		["Touch controller model", "immersive-web/webxr-input-profiles", "MIT"],
		["NES controller diagram", "Fant0men — Wikimedia Commons", "CC BY-SA 3.0"],
		["Jellyfin logo",    "Jellyfin contributors — jellyfin.org", "CC BY-SA 4.0"],
		["GBA cartridge circuit board photos", "FexCollects — Game Boy hardware database (gbhwdb.gekkio.fi)", "CC BY-SA 4.0"],
		["GBC cartridge circuit board photos", "ikk5 and Gekkio — Game Boy hardware database (gbhwdb.gekkio.fi)", "CC BY-SA 4.0"],
		["PC memory, Hercules card photos", "Mister rf — Wikimedia Commons", "CC BY-SA 4.0"],
		["PC memory photos", "Raimond Spekking — Wikimedia Commons", "CC BY-SA 4.0"],
		["PC processor photos", "Andrew Dunn (CC BY-SA 2.0); Alex P. Kok, ZyMOS, X-Javier (4.0); ckmac97 (3.0) — Wikimedia Commons", "CC BY-SA"],
		["PC processor and video card photos", "Capitalistcakes, Oligopolism — Wikimedia Commons", "CC0 1.0"],
		["PC video card photos", "Samuel Demeulemeester, Alecv, Elmepi (CC BY-SA 4.0); AVRS (3.0) — Wikimedia Commons", "CC BY-SA"],
		["PC sound card photos", "Alecv (CC BY-SA 3.0); Nynexman4464, Atarian (2.5); Fongaro, Slv10 (public domain) — Wikimedia Commons", "CC BY-SA"],
		["PC drive photos", "Henry Mühlpfordt, Pavel Ševela, Solomon203 (CC BY-SA 3.0); Leon Brooks (public domain) — Wikimedia Commons", "CC BY-SA"],
		["Lamp chain switch (audio)", "ftpalad — freesound.org", "CC0 1.0"],
		["Map data (the Chicago High-Rise's city)", "OpenStreetMap contributors — openstreetmap.org/copyright", "ODbL 1.0"],
		["Snow 02 (the Chicago High-Rise's balcony snow)", "Poly Haven — polyhaven.com", "CC0 1.0"],
		["Hershey fonts (the Starlight Arcade's neon)", "A. V. Hershey, U.S. National Bureau of Standards; data format James Hurt, Cognition, Inc.", "Hershey font licence"],
		["Audiowide, Monoton, Pacifico (the Starlight Arcade's signs)", "Brian J. Bonislawsky (Astigmatic); Vernon Adams; The Pacifico Project Authors", "OFL 1.1"],
	], "Console art from the Systematic theme for RetroArch / Lakka. "
		+ "Controller line art is rendered from the WebXR input profile model; "
		+ "button glyphs are Kenney's Input Prompts. The NES controller drawing is "
		+ "used under CC BY-SA 3.0 with its maker's branding removed; that edit is "
		+ "shared under the same licence. The board seen through a clear Game Boy "
		+ "Advance cartridge wears FexCollects' photographs of a Pokemon Ruby board, "
		+ "used under CC BY-SA 4.0, resized, with the notch background filled and a "
		+ "maker's wordmark removed; those edits are shared under the same licence. "
		+ "The boards inside a clear Game Boy Color cartridge wear ikk5's photographs "
		+ "of a Pokemon Crystal board and Gekkio's of a Shrek: Fairy Tale Freakdown "
		+ "board, used under CC BY-SA 4.0, perspective-corrected, evened out, with the "
		+ "background filled and a maker's wordmark removed; those edits are shared "
		+ "under the same licence. The PC's cards, memory, processors and drives wear "
		+ "photographs from Wikimedia Commons, squared up, cleared of makers' marks and "
		+ "partly redrawn; the edits of the CC BY-SA ones are shared under the same "
		+ "licences, and imported-assets/pc_parts names every picture and its page."],

	["GAME DATA", [
		["ScreenScraper", "screenscraper.fr contributors", "CC BY-NC-SA 4.0"],
	], "Box art, screenshots and game details are scraped from screenscraper.fr."],

	["IN THE WELCOME VIDEO", [
		["BrickBreaker", "Aleff Correa", "MIT"],
	], "The homebrew NES game played in the welcome page's hookup clip. Only the "
		+ "footage ships, not the game."],

	# The CC BY entries are the reason this section exists: attribution is a
	# licence condition for them. The CC0 ones are credited anyway.
	["3D MODELS", [
		["Atari 2600 hardware", "Rusty Hardy — @rustificus", "CC BY 4.0"],
		["Ceiling fan", "lucaboechat", "CC BY 4.0"],
		["Dreamcast console", "Zerescas", "CC BY 4.0"],
		["Genesis console", "Zerescas", "CC BY 4.0"],
		["NES console", "greenestbanana", "CC BY 4.0"],
		["NES controller", "donnichols", "CC BY 4.0"],
		["Nintendo 64 controller", "synthetic worlds — @syntheticworlds", "CC BY 4.0"],
		["Nintendo 64DD drive", "ArilcedT — ko-fi.com/ariicedt, commissioned by Mickemoose", "CC BY 4.0"],
		["PlayStation controller", "synthetic worlds — @syntheticworlds", "CC BY 4.0"],
		["PlayStation hardware", "Rusty Hardy — @rustificus", "CC BY 4.0"],
		["SNES mouse", "Peardian", "CC BY 4.0"],
		["Surfaces", "ambientCG", "CC0 1.0"],
	], "Room, prop and hardware models. CC BY entries require attribution; "
		+ "wall and floor surfaces are ambientCG photogrammetry."],
]

## Credited only where the engine carries them: NVIDIA's engine fork (the experimental
## Windows RTX build, docs/dev/nvidia-rtx.md) ships Streamline and the DLSS DLLs beside the
## exe. The NVIDIA RTX SDKs License (7.1 b) makes attributing DLSS a condition of shipping it,
## so this is an obligation like the Meta SDK's, not a courtesy. The stock engine has no
## Streamline singleton and never shows it.
const NVIDIA_SECTION: Array = ["NVIDIA RTX", [
	["NVIDIA DLSS (Super Resolution and Ray Reconstruction)", "NVIDIA Corporation", "NVIDIA RTX SDKs License"],
	["NVIDIA Streamline", "NVIDIA Corporation", "MIT"],
	["Path tracing engine (Godot, nvidia-pt-dlss)", "NVIDIA Corporation / Godot Engine contributors", "MIT"],
], "This build uses NVIDIA DLSS. NVIDIA, the NVIDIA logo and DLSS are trademarks "
	+ "of NVIDIA Corporation in the U.S. and other countries. The licence texts ship "
	+ "beside RetroXR.exe."]


## SECTIONS, plus what only this engine carries.
static func shown_sections() -> Array:
	var sections: Array = SECTIONS.duplicate()
	if Engine.has_singleton(&"Streamline"):
		sections.append(NVIDIA_SECTION)
	return sections


## Where a player can leave a tip: Ko-fi (one-off) and Patreon. The welcome page's
## last page (Welcome2D's support page) links the same two, from here.
const DONATE_URL := "https://ko-fi.com/ryanmcclelland"
const PATREON_URL := "https://www.patreon.com/cw/RetroXR"

var _menu: Node = null
var _update_status: Label = null
var _update_actions: HBoxContainer = null
var _svc: AppUpdateService = null


static func create(menu: Node = null) -> SpawnMenuAboutView:
	var v := SpawnMenuAboutView.new()
	v._menu = menu
	v._build()
	return v


func _build() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	var vbox := MenuStyle.vbox(14)
	add_child(vbox)
	vbox.add_child(MenuStyle.spacer(16))

	# The app first, then who made it, then who else contributed. The page used to
	# open on a person's name, which reads as a personal page rather than an
	# About box — and left a build line nowhere to go but between the author and
	# their donate button.
	var title_lbl := MenuStyle.label("RetroXR", 40, MenuStyle.COLOR_TITLE)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title_lbl)

	# Which build this is. The full plate — commit, tag, built-at — stays on
	# OPTIONS > Debug, where it exists to be quoted into a bug report. This
	# answers the other question: someone who wants to know what they are running
	# looks here, and Debug is a page most people never open.
	#
	# `describe` already ends "-dirty" when the tree was not clean. Dropped here
	# and said as "modified" below instead: the same fact twice reads as two
	# problems, and "dirty" is git's word rather than anyone else's.
	var build_lbl := MenuStyle.label(
		BuildInfo.describe().trim_suffix("-dirty"), 20, MenuStyle.COLOR_LICENSE)
	build_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(build_lbl)

	var target_text := BuildInfo.target_line()
	if BuildInfo.is_dirty():
		# Uncommitted changes were present at build time, so the hash above does
		# not fully describe what is running. Cheap to carry, and expensive to
		# discover later from a report quoting a commit that never matched.
		target_text += "  ·  modified"
	var target_lbl := MenuStyle.label(target_text, 14, MenuStyle.COLOR_DESC)
	target_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(target_lbl)

	_build_update_section(vbox)

	# The first-time page, for whoever pressed Done too fast or wants it back.
	var welcome_row := MenuStyle.hbox(0)
	welcome_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(welcome_row)
	var welcome_btn := MenuStyle.row_button("Show the Welcome Page Again", 22, 460, 60, false)
	welcome_btn.pressed.connect(func() -> void: welcome_requested.emit())
	welcome_row.add_child(welcome_btn)

	vbox.add_child(MenuStyle.spacer(18))

	# Author credit
	var author_lbl := MenuStyle.label("Ryan McClelland", 32, MenuStyle.COLOR_TITLE)
	author_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(author_lbl)

	var role_lbl := MenuStyle.label("Author", 18, MenuStyle.COLOR_LICENSE)
	role_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(role_lbl)

	vbox.add_child(MenuStyle.spacer(8))

	# Two ways to leave a tip, side by side: Patreon and Ko-fi.
	var donate_row := MenuStyle.hbox(16)
	vbox.add_child(donate_row)
	donate_row.add_child(_donate_button("Patreon", "  ❤  PATREON  ", PATREON_URL))
	donate_row.add_child(_donate_button("Kofi", "  ❤  KO-FI  ", DONATE_URL))

	vbox.add_child(HSeparator.new())

	var sections := shown_sections()
	for i in sections.size():
		var section: Array = sections[i]
		vbox.add_child(MenuStyle.header(section[0] as String, 20))
		for entry: Array in section[1] as Array:
			_add_credit_row(vbox, entry[0] as String, entry[1] as String, entry[2] as String)
		var note: String = section[2]
		if not note.is_empty():
			var note_lbl := MenuStyle.label(note, 14, MenuStyle.COLOR_LICENSE)
			note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vbox.add_child(note_lbl)
		vbox.add_child(MenuStyle.spacer(12 if i == sections.size() - 1 else 6))



## A green tip button, half the row wide, that opens `url` in the browser.
func _donate_button(node_name: String, text: String, url: String) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.custom_minimum_size = Vector2(0, 64)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 24)
	var style := MenuStyle.rounded(MenuStyle.COLOR_BTN_DL, 8)
	for state in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, style)
	b.pressed.connect(func(): OS.shell_open(url))
	return b


## The version check: what this build is, what GitHub says is newest, a button to
## ask now, and the switch for asking at startup. Desktop installs only -- a
## headset updates through its store, so there the section is not built.
func _build_update_section(vbox: VBoxContainer) -> void:
	# Built before it is in the tree, so the autoload is reached through the root
	# rather than an absolute path (which errors from outside the tree).
	if Engine.get_main_loop() is SceneTree:
		_svc = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("AppUpdate") \
			as AppUpdateService
	if _svc == null or not _svc.supported():
		return
	vbox.add_child(MenuStyle.spacer(10))
	vbox.add_child(MenuStyle.header("UPDATES"))
	_update_status = MenuStyle.label("", 18, MenuStyle.COLOR_LICENSE)
	_update_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_update_status)
	_update_actions = MenuStyle.hbox(10)
	vbox.add_child(_update_actions)
	var sw := MenuStyle.switch_row(vbox, "Check for updates at startup", _svc.check_on_start)
	sw.toggled.connect(func(on: bool) -> void: _svc.set_check_on_start(on))
	vbox.add_child(MenuStyle.hint("Asks GitHub which release is newest when RetroXR starts. "
		+ "Nothing is downloaded or installed unless you press Update."))
	_svc.state_changed.connect(_refresh_update_section)
	_refresh_update_section()


func _refresh_update_section() -> void:
	if _update_status == null or _svc == null:
		return
	for c in _update_actions.get_children():
		_update_actions.remove_child(c)
		c.queue_free()
	var S := AppUpdateService.State
	var busy := _svc.state in [S.CHECKING, S.DOWNLOADING, S.VERIFYING, S.INSTALLING]
	match _svc.state:
		S.CHECKING:
			_update_status.text = "Checking GitHub…"
		S.UP_TO_DATE:
			_update_status.text = "RetroXR %s is the newest release." % _svc.current_version
		S.AVAILABLE, S.READY:
			_update_status.text = "RetroXR %s is available  (this is %s)." \
				% [_svc.available_version(), _svc.current_version]
		S.DOWNLOADING, S.VERIFYING, S.INSTALLING:
			_update_status.text = "Updating to RetroXR %s…" % _svc.available_version()
		S.FAILED:
			_update_status.text = _svc.error
		_:
			_update_status.text = "This is RetroXR %s." % _svc.current_version
	var check := _action("Check for updates", func() -> void: _svc.check(true))
	check.disabled = busy
	_update_actions.add_child(check)
	if _svc.state == S.AVAILABLE:
		_update_actions.add_child(_action(
			"Update now" if _svc.can_auto_install() else "Open download page",
			func() -> void: SpawnMenuUpdateBanner.request_install(_menu, _svc)))


static func _action(text: String, on_press: Callable) -> Button:
	var b := MenuStyle.row_button(text, 20, 260, 52, false)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_stylebox_override("normal", MenuStyle.rounded(MenuStyle.COLOR_BTN_REUP, 6))
	b.pressed.connect(on_press)
	return b


## One credit line: title over author on the left, licence on the right.
func _add_credit_row(vbox: VBoxContainer, title: String, author: String, license: String) -> void:
	var row := MenuStyle.hbox(8)
	row.custom_minimum_size = Vector2(0, 52)
	vbox.add_child(row)

	var left := MenuStyle.vbox(2)
	row.add_child(left)
	left.add_child(MenuStyle.label(title, 18, MenuStyle.COLOR_TITLE))
	left.add_child(MenuStyle.label(author, 14, MenuStyle.COLOR_LICENSE))

	var lic_lbl := MenuStyle.label(license, 16, MenuStyle.COLOR_DESC)
	lic_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(lic_lbl)

	# The scroll bar is drawn over the content, so the licence needs a gutter or
	# a long one ("CC BY-NC-SA 4.0") loses its last character behind it.
	var gutter := Control.new()
	gutter.custom_minimum_size = Vector2(18, 0)
	row.add_child(gutter)

	vbox.add_child(HSeparator.new())
