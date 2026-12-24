## SpawnMenuGraphicsView — the menu's GRAPHICS tab.
##
## Two halves: the desktop window mode / resolution rows, which drive the real OS
## window through DisplayServer, and the quality rows, which are a thin face over
## QualityManager. Nothing here reports back to the menu — every control writes
## straight to the autoload — so this view has no signals.
##
## It IS its own scroll container: the menu's _show_view wants a Control and a
## ScrollContainer, and for this tab they were always the same node.
class_name SpawnMenuGraphicsView
extends ScrollContainer

var _win_opt:     VRDropdown = null
var _res_opt:     VRDropdown = null
var _preset_opt:  VRDropdown = null
var _msaa_opt:    VRDropdown = null
var _post_aa_opt: VRDropdown = null
var _shadow_opt:  VRDropdown = null
var _ao_opt:      VRDropdown = null
var _glow_tog:    VRToggle = null
var _screen_lights_tog: VRToggle = null
var _syncing_screen_lights: bool = false
## A VRToggle's knob follows its own `toggled` signal, so _sync_rows has to move
## it loudly and the handler has to ignore the echo. set_pressed_no_signal would
## leave the switch and its state disagreeing.
var _syncing_glow: bool = false
var _upscaler_opt: VRDropdown = null
var _scale_opt: VRDropdown = null
var _path_tracing_tog: VRToggle = null
var _syncing_path_tracing: bool = false


## `vr_mode` is passed in rather than queried, so the caller decides once and
## every row agrees with the rest of the menu.
static func create(vr_mode: bool) -> SpawnMenuGraphicsView:
	var v := SpawnMenuGraphicsView.new()
	v._build(vr_mode)
	return v


# ── Desktop window mode / resolution ──────────────────────────────────────────
# The window itself is DesktopWindow's. These rows only choose; whatever the player
# does to the window afterwards (dragging its edge, maximising it) reaches the rows
# through DesktopWindow.settled, so they never show a stale size.

## QualityManager persists the desktop window state; the DisplayServer calls live in
## DesktopWindow. Static because the menu restores the window before it builds any
## view, and harmless to repeat -- the window is restored once per process.
static func restore_window_state() -> void:
	QualityManager.apply_frame_cap()
	if MenuStyle.is_vr_mode():
		return
	QualityManager.begin_window_tracking()


# ── Build ─────────────────────────────────────────────────────────────────────

func _build(vr_mode: bool) -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	var vbox := MenuStyle.vbox(14)
	add_child(vbox)

	vbox.add_child(MenuStyle.spacer(10))

	if not vr_mode:
		vbox.add_child(MenuStyle.header("DISPLAY"))

		# Window mode (desktop only). VRDropdown, not OptionButton — the menu is a
		# Viewport2Din3D and OptionButton double-fires there.
		_win_opt = VRDropdown.create("Window Mode",
			[["Windowed", "windowed"], ["Maximized", "maximized"],
			 ["Borderless", "borderless"], ["Fullscreen", "fullscreen"]],
			DesktopWindow.current_mode(), 4, Vector2(170, 52), 20)
		_win_opt.item_selected.connect(func(id: Variant) -> void:
			DesktopWindow.apply_mode(str(id))
			QualityManager.set_window_state(str(id), "")
			# A size picked while fullscreen could not be applied then; this is
			# when it can.
			if str(id) in ["windowed", "borderless"]:
				DesktopWindow.apply_size(QualityManager.resolution, false, true))
		vbox.add_child(_win_opt)

		# Resolution: the window's size while it is windowed or borderless. Dragging
		# the window's edge moves it too, and this row follows (_on_window_settled).
		_res_opt = VRDropdown.create("Resolution", _resolution_options(),
			DesktopWindow.current_key(), 2, Vector2(300, 52), 20)
		_res_opt.item_selected.connect(func(id: Variant) -> void:
			QualityManager.set_window_state("", str(id))
			DesktopWindow.apply_size(str(id), false, true))
		vbox.add_child(_res_opt)

		vbox.add_child(MenuStyle.hint("The window can also be resized by dragging its edge, "
			+ "and the size is remembered. Fullscreen ignores it, and brings it back when "
			+ "you leave. For a sharper or cheaper picture at the same window size, use "
			+ "Render Scale below."))

		if DesktopWindow.instance != null:
			DesktopWindow.instance.settled.connect(_on_window_settled)

		var cap_opts: Array = []
		for fps: int in QualityManager.FRAME_CAPS:
			cap_opts.append(["Off" if fps == 0 else "%d fps" % fps, fps])
		var cap_opt := VRDropdown.create("Frame Rate Cap", cap_opts,
			QualityManager.frame_cap, cap_opts.size(), Vector2(110, 52), 20)
		cap_opt.item_selected.connect(func(id: Variant) -> void:
			QualityManager.set_frame_cap(int(id)))
		vbox.add_child(cap_opt)

		vbox.add_child(MenuStyle.hint("The most frames a second the room is drawn at. Off "
			+ "leaves only the display's refresh. The consoles keep their own speed either way, "
			+ "so a lower cap is CPU and GPU handed to them: two linked PlayStation 2s in a "
			+ "heavy scene need every fast core they can get."))

		vbox.add_child(HSeparator.new())

	vbox.add_child(MenuStyle.header("QUALITY"))

	# Custom is listed so the dropdown can display it, but picking it does nothing
	# — it is the state the rows below put the preset into, not a tier to select.
	_preset_opt = VRDropdown.create("Preset",
		[["Low", QualityManager.Preset.LOW],
		 ["Medium", QualityManager.Preset.MEDIUM],
		 ["High", QualityManager.Preset.HIGH],
		 ["Custom", QualityManager.Preset.CUSTOM]],
		int(QualityManager.preset), 4, Vector2(110, 52), 20)
	_preset_opt.item_selected.connect(func(id: Variant) -> void:
		if int(id) == QualityManager.Preset.CUSTOM:
			return
		QualityManager.apply_preset(int(id))
		_sync_rows()
	)
	vbox.add_child(_preset_opt)

	vbox.add_child(MenuStyle.hint("Sets everything below at once. Moving any single row "
		+ "afterwards turns this to Custom."))

	# Scaling the 3D pass corrupts the XR viewport on the mobile backend in both
	# directions, so the row is not offered there at all rather than shown with
	# values that would break the view.
	if QualityManager.supports_render_scale():
		# DLSS's own modes (Ultra Performance .. DLAA) while DLSS scales the view, the plain steps
		# otherwise: _sync_rows swaps them as the upscaler or the path tracer changes.
		var opts := QualityManager.render_scale_options()
		_scale_opt = VRDropdown.create("Render Scale", opts,
			QualityManager.nearest_scale_option(opts, QualityManager.render_scale), 3, Vector2(170, 52), 20)
		_scale_opt.item_selected.connect(func(id: Variant) -> void:
			QualityManager.set_render_scale(float(id)))
		vbox.add_child(_scale_opt)

		vbox.add_child(MenuStyle.hint("Resolution the 3D world is drawn at before it is scaled "
			+ "to the display. Below 100% FSR upscales it for cheaper frames; above 100% "
			+ "supersamples. With DLSS the choices are its own modes: Quality 67% is the usual "
			+ "pick, Performance 50% for path tracing at high resolution, DLAA 100% for the "
			+ "sharpest image with no saving."))

	# Wherever Render Scale is offered. DLSS only on NVIDIA's engine with an RTX card: QualityManager says
	# no on the stock engine, a headset, or a card Streamline does not run DLSS on.
	if QualityManager.supports_render_scale():
		var ups: Array = [["Off", QualityManager.Upscaler.OFF], ["FSR 1", QualityManager.Upscaler.FSR]]
		if QualityManager.supports_dlss():
			ups.append(["DLSS", QualityManager.Upscaler.DLSS])
		_upscaler_opt = VRDropdown.create("Upscaler", ups,
			int(QualityManager.chosen_upscaler()), ups.size(), Vector2(110, 52), 20)
		_upscaler_opt.item_selected.connect(func(id: Variant) -> void:
			QualityManager.set_upscaler(int(id))
			_sync_rows())
		vbox.add_child(_upscaler_opt)

		var ups_hint := "Off draws the 3D world at the display's own resolution with no upscaler " \
			+ "(Render Scale below 100% is ignored; above it still supersamples). FSR 1 upscales " \
			+ "below 100% for cheaper frames."
		if QualityManager.supports_dlss():
			ups_hint += " DLSS fills in the missing pixels from earlier frames on the card's " \
				+ "tensor cores: sharper than FSR at the same Render Scale, and it smooths edges " \
				+ "too; 100% and above is DLAA. Path Tracing always uses DLSS to clean its image: " \
				+ "with Off it runs at 100%, so nothing is upscaled but the noise is still removed."
		vbox.add_child(MenuStyle.hint(ups_hint))

	if QualityManager.supports_path_tracing():
		vbox.add_child(HSeparator.new())
		vbox.add_child(MenuStyle.header("PATH TRACING"))
		_path_tracing_tog = _toggle_row(vbox, "Path Tracing", QualityManager.path_tracing,
			func(on: bool) -> void:
				if _syncing_path_tracing:
					return
				QualityManager.set_path_tracing(on)
				_sync_rows())

		vbox.add_child(MenuStyle.hint("Lights the room the way light really travels: every lamp, "
			+ "neon tube and game screen bounces off the walls, shines in the chrome and casts "
			+ "soft shadows. It replaces Shadows, Ambient Occlusion and the screen-space effects "
			+ "and costs far more than all of them, so lower Render Scale to pay for it. "
			+ "Anti-Aliasing is off while it runs (DLSS smooths the edges) and comes back "
			+ "when it is turned off. Flat screen only."))

		var bounce_opts: Array = []
		for n: int in [1, 2, 3, 4, 6, 8]:
			bounce_opts.append([str(n), n])
		var bounce_opt := VRDropdown.create("Bounces", bounce_opts,
			QualityManager.pt_bounces, bounce_opts.size(), Vector2(70, 52), 20)
		bounce_opt.item_selected.connect(func(id: Variant) -> void:
			QualityManager.set_pt_bounces(int(id)))
		vbox.add_child(bounce_opt)

		var spp_opt := VRDropdown.create("Samples per Pixel",
			[["1", 1], ["2", 2], ["4", 4]],
			QualityManager.pt_samples, 3, Vector2(70, 52), 20)
		spp_opt.item_selected.connect(func(id: Variant) -> void:
			QualityManager.set_pt_samples(int(id)))
		vbox.add_child(spp_opt)

		vbox.add_child(MenuStyle.hint("Bounces is how far light carries round the room before it "
			+ "stops: more fills dark corners. Samples is rays a pixel each frame: DLSS gathers "
			+ "them over time, so 1 is usually enough, and every step up costs the whole "
			+ "frame again."))

	# The headset's counterpart to the row above, which the mobile backend cannot
	# take. Never both: render scale is Forward+, this is the headset.
	if QualityManager.supports_eye_buffer_scale():
		MenuStyle.section(vbox, "Headset")
		var eye_opt := VRDropdown.create("Eye Buffer",
			_percents([0.85, 1.0, 1.25, 1.4, 1.5, 1.75, 2.0], QualityManager.eye_buffer_scale),
			QualityManager.eye_buffer_scale, 4, Vector2(95, 52), 20)
		eye_opt.item_selected.connect(func(id: Variant) -> void:
			QualityManager.set_eye_buffer_scale(float(id)))
		vbox.add_child(eye_opt)

		vbox.add_child(MenuStyle.hint("Resolution each eye is drawn at before the headset warps "
			+ "it through the lenses. 100% is the runtime's recommendation, which under-samples "
			+ "the centre of view; 125% about matches the panel and is sharper where you look, for "
			+ "real frame time. Past that keeps paying off on things seen across the room, and "
			+ "is what Foveation buys you. The picture blinks as it resizes."))

		if ScreenLayer.can_run():
			var screen_opt := VRDropdown.create("Screen Eye Buffer",
				[["Off", 0.0]] + _percents([1.0, 1.5, 2.0, 2.5], QualityManager.screen_buffer_scale),
				QualityManager.screen_buffer_scale, 5, Vector2(95, 52), 20)
			screen_opt.item_selected.connect(func(id: Variant) -> void:
				QualityManager.set_screen_buffer_scale(float(id)))
			vbox.add_child(screen_opt)

			vbox.add_child(MenuStyle.hint("The same, for the screens games and videos play on: "
				+ "TVs and handhelds. The headset shows each on a layer of its own, so they stay "
				+ "sharp from across the room however low Eye Buffer is. Off draws them as part "
				+ "of the room."))

	# Built from what the runtime enumerates, never a fixed list — a rate outside
	# it is refused, and 120 Hz appears only once the headset's own display setting
	# allows it. One rate on offer is no choice, so the row hides itself.
	if QualityManager.supports_display_rate():
		var rate_opts: Array = []
		for rate: float in QualityManager.available_display_rates():
			rate_opts.append(["%d Hz" % int(round(rate)), rate])
		var rate_opt := VRDropdown.create("Refresh Rate", rate_opts,
			QualityManager.effective_display_rate(), rate_opts.size(), Vector2(95, 52), 20)
		rate_opt.item_selected.connect(func(id: Variant) -> void:
			QualityManager.set_display_rate(float(id)))
		vbox.add_child(rate_opt)

		vbox.add_child(MenuStyle.hint("How many times a second the headset draws, in Hz. Higher "
			+ "is smoother only while the frame time keeps up; where it cannot, the headset "
			+ "repeats and reprojects frames instead. Watch the performance overlay's frame row "
			+ "after changing it."))

	# Foveation shades the edges of each eye at a fraction of the centre's rate, by
	# the headset's own density map.
	if QualityManager.supports_foveation():
		var fov_opt := VRDropdown.create("Foveation",
			[["Off", QualityManager.Foveation.OFF],
			 ["Low", QualityManager.Foveation.LOW],
			 ["Medium", QualityManager.Foveation.MEDIUM],
			 ["High", QualityManager.Foveation.HIGH],
			 ["Max", QualityManager.Foveation.MAX]],
			int(QualityManager.foveation_level), 5, Vector2(110, 52), 20)
		fov_opt.item_selected.connect(func(id: Variant) -> void:
			QualityManager.set_foveation_level(int(id)))
		vbox.add_child(fov_opt)

		vbox.add_child(MenuStyle.hint("Spends fewer pixels at the edges of each eye, where the "
			+ "lens throws detail away anyway, and hands the saving to the centre — worth about "
			+ "a third of the frame, which is what pays for a bigger Eye Buffer. While it is on, "
			+ "the hover outline around an object is hidden by anything in front of it instead "
			+ "of showing through."))

	# The quality governor: a headset only (a desktop has none to switch).
	if QualityManager.supports_auto_adjust():
		var auto_row := HBoxContainer.new()
		auto_row.add_theme_constant_override("separation", 12)
		vbox.add_child(auto_row)

		var auto_lbl := Label.new()
		auto_lbl.text = "Auto Adjust Graphics"
		auto_lbl.add_theme_font_size_override("font_size", 22)
		auto_lbl.add_theme_color_override("font_color", MenuStyle.COLOR_TITLE)
		auto_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		auto_row.add_child(auto_lbl)

		auto_row.add_child(VRToggle.create(QualityManager.auto_adjust, func(on: bool) -> void:
			QualityManager.set_auto_adjust(on)))

		vbox.add_child(MenuStyle.hint("Lowers quality a step at a time in a room too heavy to hold "
			+ "the refresh rate: small far-off parts first, then Eye Buffer and Anti-Aliasing. "
			+ "Your own settings are kept, and lighter rooms use them in full. Off, every room "
			+ "is drawn exactly as set here, however slowly."))
		# What it is doing in this room right now, read twice a second while the page shows.
		var live := MenuStyle.label("", 20, MenuStyle.COLOR_LICENSE)
		live.name = "GovernorLive"
		live.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(live)
		var tick := Timer.new()
		tick.wait_time = 0.5
		tick.autostart = true
		live.add_child(tick)
		var show_live := func() -> void:
			if live.is_visible_in_tree():
				live.text = governor_line(QualityManager.governor_status())
		tick.timeout.connect(show_live)
		show_live.call()

	MenuStyle.section(vbox, "Detail")
	_msaa_opt = VRDropdown.create("Anti-Aliasing",
		[["Off", Viewport.MSAA_DISABLED], ["2×", Viewport.MSAA_2X],
		 ["4×", Viewport.MSAA_4X], ["8×", Viewport.MSAA_8X]],
		QualityManager.msaa_3d, 4, Vector2(110, 52), 20)
	_msaa_opt.item_selected.connect(func(id: Variant) -> void:
		QualityManager.set_msaa(int(id))
		_sync_rows())
	vbox.add_child(_msaa_opt)

	vbox.add_child(MenuStyle.hint("Multisampling on the 3D view. Smooths geometry edges only, "
		+ "and is nearly free on the headset's tiled GPU. The selected value is saved, but "
		+ "temporarily stands down while Foveation is on: on this Quest/Godot render path, "
		+ "combining the two eventually hangs the GPU. It returns automatically when "
		+ "Foveation is turned off."))

	# SMAA renders a stereo viewport black, so a headset session is offered only
	# what can actually run there rather than a row that breaks the view.
	var post_aa_opts: Array = [["Off", QualityManager.PostAA.OFF],
		["FXAA", QualityManager.PostAA.FXAA]]
	if QualityManager.supports_smaa():
		post_aa_opts.append(["SMAA", QualityManager.PostAA.SMAA])
	_post_aa_opt = VRDropdown.create("Edge Smoothing", post_aa_opts,
		int(QualityManager.effective_post_aa()), post_aa_opts.size(), Vector2(110, 52), 20)
	_post_aa_opt.item_selected.connect(func(id: Variant) -> void:
		QualityManager.set_post_aa(int(id))
		_sync_rows())
	vbox.add_child(_post_aa_opt)

	var post_aa_hint := "Catches what MSAA cannot — the carpet, wood and neon are drawn " \
		+ "by shaders, whose aliasing is inside the surface rather than on its edge. "
	post_aa_hint += "SMAA keeps detail; FXAA is cheaper but softens the whole picture." \
		if QualityManager.supports_smaa() else "FXAA softens the whole picture a little."
	vbox.add_child(MenuStyle.hint(post_aa_hint))

	_shadow_opt = VRDropdown.create("Shadows",
		[["Off", QualityManager.ShadowQuality.OFF],
		 ["Low", QualityManager.ShadowQuality.LOW],
		 ["Medium", QualityManager.ShadowQuality.MEDIUM],
		 ["High", QualityManager.ShadowQuality.HIGH]],
		int(QualityManager.shadow_quality), 4, Vector2(110, 52), 20)
	_shadow_opt.item_selected.connect(func(id: Variant) -> void:
		QualityManager.set_shadow_quality(int(id))
		_sync_rows())
	vbox.add_child(_shadow_opt)

	vbox.add_child(MenuStyle.hint("Off is the original look — lights still glow, nothing casts. "
		+ "Every room light, TV and handheld screen casts from Low up."))

	# Screen-space AO is a no-op on the mobile backend Quest renders with, so the
	# row is not offered there rather than sitting dead in the list.
	if QualityManager.supports_post_effects():
		_ao_opt = VRDropdown.create("Ambient Occlusion",
			[["Off", QualityManager.AOQuality.OFF],
			 ["Low", QualityManager.AOQuality.LOW],
			 ["High", QualityManager.AOQuality.HIGH]],
			int(QualityManager.ao_quality), 3, Vector2(110, 52), 20)
		_ao_opt.item_selected.connect(func(id: Variant) -> void:
			QualityManager.set_ao_quality(int(id))
			_sync_rows())
		vbox.add_child(_ao_opt)

		vbox.add_child(MenuStyle.hint("Contact shading where surfaces meet, so furniture and "
			+ "cabinets sit in the room instead of floating. Low draws it at half "
			+ "resolution."))

	# The rooms are authored with glow on, so this is a row that changes the look
	# rather than only the cost — but it is the single most expensive thing in a
	# frame here, so the choice belongs to the player.
	MenuStyle.section(vbox, "Light")
	var glow_row := HBoxContainer.new()
	glow_row.add_theme_constant_override("separation", 10)
	glow_row.custom_minimum_size = Vector2(0, 68)
	vbox.add_child(glow_row)

	var glow_lbl := Label.new()
	glow_lbl.text = "Glow"
	glow_lbl.add_theme_font_size_override("font_size", 22)
	glow_lbl.add_theme_color_override("font_color", MenuStyle.COLOR_TITLE)
	glow_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	glow_row.add_child(glow_lbl)

	_glow_tog = VRToggle.create(QualityManager.glow_enabled, func(on: bool) -> void:
		if _syncing_glow:
			return
		QualityManager.set_glow_enabled(on)
		_sync_rows())
	glow_row.add_child(_glow_tog)

	vbox.add_child(MenuStyle.hint("Bleeds light out of bright things — neon, lamps, a game "
		+ "screen in a dark room. It is the one full-frame pass this renderer still "
		+ "runs, and on a Quest it measured about a seventh of the frame, so turning "
		+ "it off is the biggest single saving in the list."))

	var sl_row := HBoxContainer.new()
	sl_row.add_theme_constant_override("separation", 10)
	sl_row.custom_minimum_size = Vector2(0, 68)
	vbox.add_child(sl_row)

	var sl_lbl := Label.new()
	sl_lbl.text = "Screen Light"
	sl_lbl.add_theme_font_size_override("font_size", 22)
	sl_lbl.add_theme_color_override("font_color", MenuStyle.COLOR_TITLE)
	sl_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl_row.add_child(sl_lbl)

	_screen_lights_tog = VRToggle.create(QualityManager.screen_lights_enabled, func(on: bool) -> void:
		if _syncing_screen_lights:
			return
		QualityManager.set_screen_lights_enabled(on)
		_sync_rows())
	sl_row.add_child(_screen_lights_tog)

	vbox.add_child(MenuStyle.hint("A lit screen throws its picture into the room - the glow on "
		+ "the console beside the set. Three lights per screen, shaded on everything "
		+ "they reach, so on a headset it starts off; the desktop keeps it."))

	vbox.add_child(HSeparator.new())
	MenuStyle.section(vbox, "Menu")
	_toggle_row(vbox, "Live 3D on Tiles", AppPrefs.menu_live_3d, func(on: bool) -> void:
		AppPrefs.menu_live_3d = on
		AppPrefs.save_prefs()
		print("[Graphics] live 3D on tiles: ", on))
	vbox.add_child(MenuStyle.hint("The game itself stands in front of its tile, with real depth, "
		+ "and the one you point at lifts and turns. Each is built once, a moment after its "
		+ "tile first comes on screen. Off shows the flat label or cover and builds nothing."))
	# A headset's own choice: a desk builds as tiles come on screen already.
	if OS.get_name() == "Android":
		_toggle_row(vbox, "Build 3D Tiles Right Away", AppPrefs.tiles_build_now, func(on: bool) -> void:
			AppPrefs.tiles_build_now = on
			AppPrefs.save_prefs()
			print("[Graphics] build 3D tiles right away: %s (off: behind the next loading screen)" % on))
		vbox.add_child(MenuStyle.hint("On, a game or object with no 3D copy saved yet is built the moment "
			+ "its tile comes on screen: you see it at once, with a short stutter for each one built, and "
			+ "nothing is left to build behind a loading screen. Off, it stays flat until the next loading "
			+ "screen, so building it never interrupts you."))
	# What the tiles have saved on this device, counted off this thread.
	var saved := MenuStyle.hint("Saved on this device: counting...")
	saved.name = "TilesSaved"
	vbox.add_child(saved)
	BackgroundTask.start(func() -> void:
		var sizes: Dictionary = MenuThumbBaker.saved_sizes()
		SpawnMenuGraphicsView._say_saved.call_deferred(saved, sizes), false, "menu tiles saved sizes")
	MenuSettingGrid.arrange(vbox)


## Dropdown choices for these scales, with the one in use put in where it is not among them:
## a setting saved when the list was another must still have a name.
static func _percents(scales: Array, now: float) -> Array:
	var all := scales.duplicate()
	if now > 0.0 and not all.has(now):
		all.append(now)
		all.sort()
	return all.map(func(s: float) -> Array: return ["%d%%" % roundi(s * 100.0), s])


static func saved_line(sizes: Dictionary) -> String:
	var copies: Dictionary = sizes.get("copies", {})
	var pictures: Dictionary = sizes.get("pictures", {})
	return "Saved on this device: %d 3D tiles (%s) and %d 2D pictures (%s)." % [int(copies.get("count", 0)),
		ByteSize.human(int(copies.get("bytes", 0))), int(pictures.get("count", 0)),
		ByteSize.human(int(pictures.get("bytes", 0)))]


static func _say_saved(label: Label, sizes: Dictionary) -> void:
	if is_instance_valid(label):
		label.text = saved_line(sizes)
		print("[Graphics] %s" % label.text)


## A label and a switch on one row, as Glow and Screen Light are built.
func _toggle_row(vbox: VBoxContainer, text: String, on: bool, cb: Callable) -> VRToggle:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.custom_minimum_size = Vector2(0, 68)
	MenuSettingGrid.mark(row)
	vbox.add_child(row)
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.add_theme_color_override("font_color", MenuStyle.COLOR_TITLE)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	var tog := VRToggle.create(on, cb)
	row.add_child(tog)
	return tog


func _resolution_options() -> Array:
	var screen := DisplayServer.window_get_current_screen()
	return DesktopWindow.resolution_options(DisplayServer.screen_get_size(screen),
		DisplayServer.window_get_size(), DisplayServer.screen_get_usable_rect(screen).size)


## The window changed under the rows (a drag, a maximise, the compositor). Skipped
## while a list is open: rebuilding it would close it under the player's finger.
func _on_window_settled(key: String) -> void:
	if _res_opt != null and not _res_opt.is_open():
		_res_opt.set_options(_resolution_options(), key)
	if _win_opt != null and not _win_opt.is_open():
		_win_opt.select_id(DesktopWindow.current_mode())


## Push QualityManager's current values back into the rows, so choosing a preset
## moves them and moving one of them shows Custom. select_id() does not re-emit,
## so this cannot loop back into the handlers that call it.
## The governor's live line under its switch (QualityManager.governor_status()): what this room is drawn at now.
static func governor_line(st: Dictionary) -> String:
	if st.is_empty():
		return ""
	if not bool(st.get("on", false)):
		return "Now: off. This room is drawn exactly as set."
	var fps := float(st.get("fps", -1.0))
	var rate := float(st.get("rate", -1.0))
	var gpu := float(st.get("gpu", -1.0))
	var speed := (" %.0f fps of %.0f%s." % [fps, rate, ", GPU %.1f ms" % gpu if gpu > 0.0 else ""]
		if fps >= 0.0 and rate > 0.0 else "")
	match str(st.get("state", "")):
		"loading":
			return "Now: waiting for the loading screen to finish. Nothing is judged behind it."
		"arriving":
			return "Now: waiting for this room to finish arriving before judging it."
	var level := int(st.get("level", 0))
	if level == 0:
		return "Now: your settings in full.%s" % speed
	var msaa_names := ["Off", "2×", "4×", "8×"]
	var parts := PackedStringArray()
	var eye := float(st.get("eye", 1.0))
	var eye_set := float(st.get("eye_set", 1.0))
	if eye < eye_set - 0.001:
		parts.append("Eye Buffer %.2f× (yours %.2f×)" % [eye, eye_set])
	var msaa := int(st.get("msaa", 0))
	var msaa_set := int(st.get("msaa_set", 0))
	if msaa != msaa_set:
		parts.append("Anti-Aliasing %s (yours %s)" % [msaa_names[clampi(msaa, 0, 3)], msaa_names[clampi(msaa_set, 0, 3)]])
	if float(st.get("cull", -1.0)) > 0.0:
		parts.append("small far-off parts hidden (%.0f)" % float(st["cull"]))
	return "Now: step %d of %d%s: %s.%s" % [level, int(st.get("steps", 0)),
		" (the lowest)" if level >= int(st.get("steps", 0)) else "", ", ".join(parts), speed]


func _sync_rows() -> void:
	if _preset_opt:
		_preset_opt.select_id(int(QualityManager.preset))
	if _msaa_opt:
		_msaa_opt.select_id(QualityManager.msaa_3d)
	if _post_aa_opt:
		_post_aa_opt.select_id(int(QualityManager.effective_post_aa()))
	if _shadow_opt:
		_shadow_opt.select_id(int(QualityManager.shadow_quality))
	if _ao_opt:
		_ao_opt.select_id(int(QualityManager.ao_quality))
	if _glow_tog:
		_syncing_glow = true
		_glow_tog.button_pressed = QualityManager.glow_enabled
		_syncing_glow = false
	if _screen_lights_tog:
		_syncing_screen_lights = true
		_screen_lights_tog.button_pressed = QualityManager.screen_lights_enabled
		_syncing_screen_lights = false
	# The path tracer forces DLSS on, so the Upscaler row shows what is running.
	if _upscaler_opt:
		_upscaler_opt.select_id(int(QualityManager.chosen_upscaler()))
	# Its choices follow the upscaler: DLSS's modes while DLSS scales, the plain steps otherwise.
	if _scale_opt and not _scale_opt.is_open():
		var opts := QualityManager.render_scale_options()
		_scale_opt.set_options(opts, QualityManager.nearest_scale_option(opts, QualityManager.render_scale))
	if _path_tracing_tog:
		_syncing_path_tracing = true
		_path_tracing_tog.button_pressed = QualityManager.path_tracing
		_syncing_path_tracing = false
