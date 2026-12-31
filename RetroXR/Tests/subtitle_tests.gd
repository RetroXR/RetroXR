## The look of text subtitles: SubtitleStyle's table, the saved preference and the OPTIONS rows' items. What the text
## looks like in a picture is DevTools/av/vlc_decode_probe's (`--only=subs_text --styles=...`).
##   godot --headless --path RetroXR res://Tests/subtitle_tests.tscn
##
##   table/   every style names a font on every platform, and no two are one font
##   prefs/   font and size are saved; a size out of range and a font nobody knows are lived with
##   items/   a size of the player's own stays in the list
##   face/    each font's name is written in that font: in the panel's list, the pop-out's, and on the closed box
##   library/ the video library takes a style
##   card/    what a PC's graphics card needs to decode a video and keep its subtitles is shipped
extends "res://Tests/test_suite.gd"


func _ready() -> void:
	suite_tag = "subtitle"
	for platform: String in ["Android", "Windows", "macOS", "Linux"]:
		var seen := {}
		for f in SubtitleStyle.FONTS:
			_ok(not str(f.get(platform, "")).is_empty(), "table/%s has a font on %s" % [f["id"], platform])
			seen[f[platform]] = true
		_eq(seen.size(), SubtitleStyle.FONTS.size(), "table/each style is a font of its own on %s" % platform)
	_ok(SubtitleStyle.has_font(SubtitleStyle.DEFAULT_FONT), "table/the default is one of them")
	_eq(SubtitleStyle.family("serif", "Windows"), "Georgia", "table/a style is its platform's family")
	_eq(SubtitleStyle.family("gone", "Android"), "sans-serif", "prefs/a font nobody knows is the default one")

	_eq(_app_prefs_default("subtitle_font"), "sans", "prefs/sans serif to begin with")
	_eq(_app_prefs_default("subtitle_size"), 100, "prefs/at libVLC's own size")
	var saved := _app_prefs_round_trip({"subtitle_font": "casual", "subtitle_size": 150})
	_eq(saved["subtitle_font"], "casual", "prefs/the font is saved")
	_eq(saved["subtitle_size"], 150, "prefs/the size is saved")
	saved = _app_prefs_round_trip({"subtitle_size": 9000})
	_eq(saved["subtitle_size"], 500, "prefs/a size libVLC would refuse is brought into its range")

	_eq(SubtitleStyle.size_items(100).size(), SubtitleStyle.SIZES.size(), "items/the sizes offered")
	_ok(["130%", 130] in SubtitleStyle.size_items(130), "items/a size of the player's own is kept")
	_eq(SubtitleStyle.font_items()[0].slice(0, 2), ["Sans Serif", "sans"], "items/a font by its name")
	_names_in_their_fonts()

	_ok(SubtitleStyle.apply(AppPrefs.subtitle_font, AppPrefs.subtitle_size),
		"library/the video library takes a style")
	# Missing ones say nothing: the video plays on in software.
	for file: String in ["codec/libd3d11va_plugin.dll", "codec/libdxva2_plugin.dll", "codec/libdav1d_plugin.dll",
			"d3d11/libdirect3d11_filters_plugin.dll", "d3d9/libdirect3d9_filters_plugin.dll", "text_renderer/libfreetype_plugin.dll",
			"video_filter/libretroxr_subtitles_plugin.dll"]:
		_ok(FileAccess.file_exists("res://vlc-godot/plugins".path_join(file)), "card/%s is there" % file)
	_finish()


## The family a control writes with, behind the glyph table every dropdown puts under its font.
func _family_of(c: Control) -> String:
	var system := (c.get_theme_font("font") as FontVariation).base_font as SystemFont
	return system.font_names[0] if system != null else ""


func _names_in_their_fonts() -> void:
	var drop := VRDropdown.create("Subtitle Font", SubtitleStyle.font_items(), "serif")
	add_child(drop)
	_eq(_family_of(drop._toggle), SubtitleStyle.family("serif"), "face/the closed box is in the chosen font")
	drop.select_id("mono")
	_eq(_family_of(drop._toggle), SubtitleStyle.family("mono"), "face/and follows the choice")
	drop._build_inline()
	var popout := DropdownOptions2D.new()
	add_child(popout)
	popout.set_options(SubtitleStyle.font_items(), "sans", ThemeDB.fallback_font)
	for i in SubtitleStyle.FONTS.size():
		var id := str(SubtitleStyle.FONTS[i]["id"])
		_eq(_family_of(drop._opt_btns[i]), SubtitleStyle.family(id), "face/%s in the panel's list" % id)
		_eq(_family_of(popout._list.get_child(i) as Control), SubtitleStyle.family(id), "face/%s in the pop-out" % id)
	var starts: Array = drop._opt_btns.map(func(b: Button) -> float:
		var wide := func(t: String) -> float: return b.get_theme_font("font").get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1,
			b.get_theme_font_size("font_size")).x
		return wide.call("    x") - wide.call("x"))
	# Four spaces, each a whole pixel wide or so; a monospaced font's own put its name 22 pixels in.
	_ok(starts.max() - starts.min() <= 4.0, "face/the names start in one line (%.1f px apart)" % (starts.max() - starts.min()))
	drop.set_options([["Plain", 1]], 1)
	_eq(_family_of(drop._toggle), "", "face/an option with no font of its own is in the menu's again")
	drop.queue_free()
	popout.queue_free()
