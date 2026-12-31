## AV suite — what reaches a television's inputs, and what it shows.
##
## Covers the two halves that used to be worked out in several places at once:
## ROUTING (which cords reach which socket, across every lead a device is on) and
## DISPLAY (which input the set is showing, and what it paints when there is
## nothing). Every bug this suite pins down shipped at least once.
##
##   godot --headless --path RetroXR res://Tests/av_tests.tscn
##   godot --headless --path RetroXR res://Tests/av_tests.tscn -- --only=display
##
## Exits non-zero if anything fails. Headless on purpose: these are decisions, not
## appearances — what a picture LOOKS like needs a windowed run and a photograph.
extends "res://Tests/test_suite.gd"

const TV_SCENE := preload("res://Scenes/Objects/tv.tscn")
const VCR_SCENE := preload("res://Scenes/Objects/appliances/vcr_player.tscn")
const CABLE_SCENE := preload("res://Scenes/Objects/cables/composite_cable.tscn")
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const VGA_CABLE := preload("res://Scenes/Objects/cables/vga_cable.tscn")
const HDMI_CABLE := preload("res://Scenes/Objects/cables/hdmi_cable.tscn")
const WII_COMPONENT_CABLE := preload("res://Scenes/Objects/system_models/wii/wii_component_cable.tscn")
const WII_SVIDEO_CABLE := preload("res://Scenes/Objects/system_models/wii/wii_svideo_cable.tscn")
const WII_SCART_CABLE := preload("res://Scenes/Objects/system_models/wii/wii_scart_cable.tscn")
const N64_AV_CABLE := preload("res://Scenes/Objects/system_models/nintendo_64/n64_av_cable.tscn")
const WII_AV_CABLE := preload("res://Scenes/Objects/system_models/wii/wii_av_cable.tscn")
const GENESIS_AV_CABLE := preload("res://Scenes/Objects/system_models/genesis/genesis_av_cable.tscn")
const VIDEO_LINK_CABLE := preload("res://Scenes/Objects/system_models/genesis/sega32x_video_link_cable.tscn")
const GENESIS1_AV_CABLE := preload("res://Scenes/Objects/system_models/genesis/genesis1_av_cable.tscn")
const CONVERSION_CABLE := preload("res://Scenes/Objects/system_models/genesis/sega32x_conversion_cable.tscn")
const PCE_AV_CABLE := preload("res://Scenes/Objects/cables/pce_av_cable.tscn")
const NEOGEO_AV_CABLE := preload("res://Scenes/Objects/cables/neogeo_av_cable.tscn")
const SVIDEO_CABLE := preload("res://Scenes/Objects/cables/svideo_cable.tscn")
const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const OUTLET := preload("res://Scenes/Objects/room/wall_outlet.tscn")
const DC_VGA_BOX := preload("res://Scenes/Objects/system_models/dreamcast/dc_vga_box.tscn")
const DC_AV_CABLE := preload("res://Scenes/Objects/system_models/dreamcast/dc_av_cable.tscn")
const TRS_CABLE := preload("res://Scenes/Objects/cables/trs_cable.tscn")
const TOSLINK_CABLE := preload("res://Scenes/Objects/cables/toslink_cable.tscn")
const TOSLINK_PORT := preload("res://Scenes/Objects/cables/toslink_port.tscn")
const SURROUND_AMP := preload("res://Scenes/Objects/appliances/surround_amp.tscn")
const SPEAKERS := preload("res://Scenes/Objects/appliances/speaker_pair.tscn")
const RF_SWITCH := preload("res://Scenes/Objects/appliances/rf_switch.tscn")
const N64_RF_MODULATOR := preload("res://Scenes/Objects/system_models/nintendo_64/n64_rf_modulator.tscn")
const RF_SWITCH_FAMICOM := preload("res://Scenes/Objects/appliances/rf_switch_famicom.tscn")
const RF_SWITCH_PAL := preload("res://Scenes/Objects/appliances/rf_switch_pal.tscn")
const ANTENNA := preload("res://Scenes/Objects/appliances/antenna.tscn")
const WINDOW_SHADER := preload("res://Shaders/screen_window.gdshader")
const TV_OPTIONS_UI := preload("res://Scenes/UI/tv_options_2d.tscn")

## A machine or deck reduced to the contract a television actually reads.
## Real hardware is used wherever routing is the thing under test; this stands in
## when the test is about what the SET does with what it is handed.
class StubSource extends Node3D:
	var texture: Texture2D = null
	var stage: Dictionary = {}
	## Per-TV stages, keyed by the asking set — a dual-screen machine answers each
	## of its two televisions differently.
	var stage_by_tv: Dictionary = {}
	var rf_channel: int = -1
	var volumes: Array[float] = []
	## Whether this source is putting a picture on the asking set. A real source
	## answers per set; the default is yes, so every other case reads as before.
	var video_to_tv := true

	func sends_video_to(_tv: Node) -> bool:
		return video_to_tv

	func get_video_texture() -> Texture2D:
		return texture

	func get_video_stage(tv: Node) -> Dictionary:
		return stage_by_tv.get(tv, stage)

	func set_audio_volume(v: float) -> void:
		volumes.append(v)

	func get_rf_channel() -> int:
		return rf_channel


## The set's own tuner, reduced to the one thing the glass reads off it.
class CountingSource extends StubSource:
	var count := 0

	func get_picture_count() -> int:
		return count


## A TVTuner subclass rather than a StubSource because RetroTV holds its tuner by
## type — and because neither libVLC nor a real HDHomeRun is part of the question,
## which is what route a broadcast takes onto the glass. The channel LIST is real:
## it comes from the aerial through set_lineup, exactly as it does in the room.
class StubTuner extends TVTuner:
	var texture: Texture2D = null

	func _ready() -> void:
		pass

	func set_active(on: bool) -> void:
		_active = on

	## No libVLC here, and the base would report that as a fault on the glass.
	func _start_current() -> void:
		_tuned_url = str(current_channel().get("url", ""))

	func picture_texture() -> Texture2D:
		return texture

	func status_banner() -> String:
		return ""


## What an aerial receives, with the network taken out: no HDHomeRun node, no
## channels.json, and a list the case writes itself. Everything downstream of the
## list — the sort, the signal, the dial the set builds from it — is the real code.
class StubLineup extends TVLineup:
	func _ready() -> void:
		pass

	func is_loaded() -> bool:
		return true

	func reload_channels() -> void:
		pass

	func put(numbers: Array) -> void:
		channels.clear()
		for n: String in numbers:
			channels.append({"number": n, "name": "STATION %s" % n,
				"url": "stub://%s" % n, "source": "stub"})
		_sort_channels()
		channels_changed.emit()


var _case := ""
## Set by a case that cannot run here (no core, no shell in this build). Anything
## else that ends without asserting is an abort, not a pass.
var _skipped := ""
var _failed_cases := {}
var _spawned: Array[Node] = []


func _ready() -> void:
	suite_tag = "av"
	# A check prints only when it fails; each CASE prints its PASS below.
	quiet_passes = true
	get_tree().create_timer(300.0).timeout.connect(func() -> void:
		print("[av] TIMEOUT during '%s'" % _case)
		get_tree().quit(1))
	get_tree().current_scene = self
	_run()


func _run() -> void:
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.split("=")[1]

	var cases: Array = [
		["routing/one lead carries picture and both channels", _r_one_lead],
		["routing/two leads, neither clobbers the other", _r_two_leads],
		["routing/crossed audio pair swaps the speakers", _r_crossed],
		["routing/picture into an audio socket is not a picture", _r_video_into_audio],
		["routing/pulling the picture cord leaves the sound", _r_pull_picture],
		["routing/picture and sound on different inputs: picture wins", _r_video_wins],
		["routing/sound in first, the picture on another input after: the picture's input", _r_refile_on_move],
		["routing/a second machine's sound cannot take the input a first one's picture is on", _r_sound_cannot_evict],
		["routing/a machine on VGA is filed on the VGA input", _r_vga],
		["routing/a Wii U on HDMI is filed on the HDMI input, sound and all", _r_hdmi],
		["display/HDMI is on the stock set and off a shell without its seat", _d_hdmi_cabinets],
		["display/component and S-Video are inputs of the stock set, off a shell without their seats", _d_better_inputs],
		["routing/a Wii on its component lead: Y Pb Pr in color, crossed, and one pulled", _r_component],
		["routing/a yellow composite cord in the green Y jack is black and white", _r_yellow_in_y],
		["routing/a Wii on its S-Video lead (RVL-010) is filed and drawn as S-Video", _r_wii_svideo],
		["cards/each Multi Out console's card offers its S-Video, component and RGB leads", _c_better_leads],
		["display/each input's kind scales the set's composite artifacts", _d_signal_scale],
		["display/SCART is an input of the stock set, picture and sound on one socket", _d_scart_input],
		["routing/a Wii on an RGB SCART lead: picture and stereo sound down one plug", _r_scart],
		["display/the room's S-Video and component leads fit their inputs", _d_room_leads],
		["inputs/ids: each kind's first keeps its Source value, a second has its own", _i_ids],
		["inputs/a set has exactly the inputs it declares, two HDMI among them", _i_declared],
		["inputs/a Wii U on HDMI 2 is filed, shown, saved and restored there", _i_hdmi_two],
		["routing/a composite lead into a SCART block is the set's SCART input, composite quality", _r_scart_block],
		["routing/an RGB21 lead is its own connector, filed on RGB21 as RGB with its sound", _r_jp21],
		["routing/a tower on DVI and on DisplayPort: picture, and sound on DisplayPort only", _r_dvi_displayport],
		["keys/a keyed plug seats the right way up in its socket", _k_keyed_plugs],
		["keys/an S-Video lead seats key up in the S-Video to phono adapter's socket", _k_adapter_socket],
		["ychroma/a C64 on its monitor cable into a 1702's rear is S-Video in colour", _y_c64_rear],
		["ychroma/the red plug pulled is black and white, still on LUMA/CHROMA", _y_c64_luma_only],
		["ychroma/the monitor cable's yellow in the front VIDEO is composite, black and white", _y_luma_front],
		["ychroma/chroma from another machine does not colour the picture", _y_other_chroma],
		["ychroma/composite into LUMA is black and white with the subcarrier's dots", _y_composite_luma],
		["ychroma/a Wii's S-Video lead through the S-Video to phono adapter is S-Video on the rear", _y_wii_adapter],
		["ychroma/a C64 through the phono to S-Video adapter is S-Video on the stock set", _y_c64_svideo_adapter],
		["ychroma/a red plug in LUMA and the yellow in CHROMA are named crossed", _y_miswired],
		["ychroma/the monitor cable is three plugs, offered on the C64 and C128 cards, not the VIC-20's", _y_cards],
		["ychroma/a 1702 rear with the monitor cable in it survives a save and a load", _y_round_trip],
		["ychroma/a save from when the rear was Composite 2 loads onto LUMA/CHROMA", _y_old_save],
		["ychroma/a 1084S's CVBS is LUMA at LCA: the rear slide picks composite or S-Video", _y_1084s_lca],
		["ychroma/composite in a 1084S's CVBS is colour at CVBS and dots at LCA", _y_1084s_composite],
		["ychroma/a 1080's VIDEO MODE: COMP. composite, SEP. LUMA/CHROMA, RGB the RGB INPUT", _y_1080_sep],
		["ychroma/a 1084S at LCA survives a save; a room saved before LCA loads on composite", _y_1084s_saves],
		["display/the Commodore monitors' RGB inputs: theirs alone, drawn as RGB", _d_commodore_rgb],
		["routing/DVI, HDMI and DisplayPort variants: what fits what, and where it lands", _r_variants],
		["routing/USB leads: each end fits its own socket only, and seats right way up", _r_usb],
		["optical/the TOSLINK connector is registered, with the game's lead for it", _t_registered],
		["optical/the lead's plugs fit only an optical socket, capless, right way up", _t_lead_seats],
		["optical/a lead in the amplifier's OPTICAL IN survives a save and a load", _t_round_trip],
		["routing/a Wii on its D-Terminal lead: component, full color, stereo", _r_dterminal],
		["routing/an aerial through the balun or the Belling-Lee adapter is the set's", _r_aerial_adaptors],
		["routing/an N64 wears ONE multi-out, not a phono row", _r_n64_multi_out],
		["routing/its lead carries all three signals down one shell", _r_n64_lead],
		["routing/a Wii lead does not fit an N64, nor the reverse", _r_multi_out_keying],
		["routing/the primitive Super NES wears the N64's multi-out and takes its lead", _r_snes_box_multi_out],
		["routing/a deleted handheld takes its video-out lead with it", _r_handheld_lead_deleted],
		["routing/a Genesis wears one 9-pin socket, not a captive lead", _r_genesis_socket],
		["routing/its lead carries all three signals down the mini-DIN", _r_genesis_lead],
		["routing/a Genesis lead fits only a Genesis", _r_genesis_keying],
		["routing/a 32X wears an A/V IN and an A/V OUT on its back", _r_32x_sockets],
		["routing/the Video Link Cable fits the Genesis and both 32X sockets", _r_32x_keying],
		["routing/a Genesis reaches the set through the 32X's A/V OUT", _r_32x_through],
		["routing/an unpowered 32X passes nothing", _r_32x_unpowered],
		["routing/a Model 1 lead and the Conversion Cable fit only the 8-pin DIN", _r_genesis1_keying],
		["routing/the Model 1 lead carries the picture and its one sound channel", _r_genesis1_lead],
		["routing/a Model 1 reaches the set through the Conversion Cable and the 32X", _r_genesis1_32x],
		["routing/the Conversion Cable's socket takes the Model 2 lead to a set", _r_genesis1_adapter_direct],
		["routing/the PC Engine AV cable is the 5-pin DIN to three phonos, and fits only the DIN", _r_pce_av_keying],
		["routing/a console wearing the PC Engine DIN reaches the set in stereo", _r_pce_av_lead],
		["routing/the Neo Geo AV cable is the 8-pin DIN to two phonos; Sega's Model 1 lead fits the same socket", _r_neogeo_av_keying],
		["routing/a console wearing the Neo Geo DIN reaches the set, its mono sound on the left", _r_neogeo_av_lead],
		["routing/a PC Engine docked in the CD-ROM² is seen through the unit's jacks, not its own", _r_pce_cd_dock],
		["routing/the Super CD-ROM²'s DIN AV OUT carries the docked console", _r_pce_cd_super_din],
		["routing/a mod's dock sockets are checked when its shell is registered", _r_pce_cd_dock_fields],
		["routing/the AV Booster's jacks carry the PC Engine it is in, in stereo", _r_pce_av_booster],
		["routing/the AV Booster and the CD-ROM² share the EXT BUS, and a console without one takes no booster", _r_pce_ext_bus],
		["routing/an S-VIDEO OUT on a console takes the S-Video Cable to the set's S-VIDEO IN", _r_console_svideo_out],
		["routing/the primitive Genesis box wears the mini-DIN and takes both 32X leads", _r_genesis_box_minidin],
		["routing/a mini-DIN draws its own jack only on a face that moulds none (32X)", _r_minidin_jack_drawn_only_on_a_bare_face],
		["routing/a Dreamcast wears ONE AV OUT, on its own marker", _r_dc_av_out],
		["routing/the Dreamcast lead carries all three signals", _r_dc_lead],
		["routing/no other console's lead fits a Dreamcast, nor the reverse", _r_dc_keying],
		["osd/a set in the tree has its OSD nodes wired", _o_wired],
		["osd/routing the OSD does not throw on a fresh set", _o_route],
		["display/a monitor lands on its own socket, not the tuner", _d_monitor_default],
		["display/removed TV models migrate to retained primitives", _d_legacy_tv_models],
		["wiring/VGA alone reaches the monitor", _w_vga_only],
		["wiring/composite alone reaches the television", _w_composite_only],
		["wiring/VGA and composite together reach BOTH", _w_both_video],
		["wiring/sound to the speakers does not take the picture away", _w_trs_speakers],
		["wiring/sound to a second set leaves the first showing", _w_audio_elsewhere],
		["wiring/pulling one video lead leaves the other", _w_pull_one_video],
		["wiring/pulling the sound lead leaves the picture", _w_pull_sound],
		["wiring/the sound lead first, then the picture", _w_sound_first],
		["wiring/both displays may actually paint the machine", _w_both_can_paint],
		["wiring/the sound goes where its lead goes", _w_sound_routing],
		["wiring/two machines on one set keep their own inputs", _w_two_machines],
		["wiring/unplugging a machine takes it off both displays", _w_unplug_all],
		["wiring/an NES feeds composite and RF at the same time", _w_nes_rf],
		["wiring/an RF cord carries the sound as well", _w_rf_audio],
		["wiring/a Dreamcast on its VGA Box: the switch picks the socket and the core's cable", _w_dc_vga_box],
		["wiring/an N64 reaches the aerial input through its RF Modulator", _w_n64_rf_modulator],
		["wiring/pulling the RF Modulator takes the N64 off the aerial input", _w_n64_rf_modulator_pulled],
		["wiring/an N64 on its RF Modulator survives a save and a load", _w_n64_rf_modulator_round_trip],
		["wiring/a Famicom reaches the aerial input through its HVC-003", _w_famicom_rf_switch],
		["wiring/an HVC-003 with an aerial survives a save and a load", _w_famicom_rf_switch_round_trip],
		["wiring/an N64 reaches the set through a PAL switch plugged onto it", _w_pal_rf_switch],
		["wiring/a PAL switch with an aerial survives a save and a load", _w_pal_rf_switch_round_trip],
		["wiring/the channel enum's shipped values never move", _w_channel_values],
		["wiring/every channel has a name and a speaker index", _w_channel_tables],
		["wiring/no two legend plates on the back panel overlap", _w_legend_gaps],
		["wiring/binning one speaker cabinet bins the whole pair", _w_bin_one_cabinet],
		["wiring/a pair with a freed cabinet still saves", _w_pair_freed_cabinet_saves],
		["phones/a handheld's headphone jack takes its sound to the speakers", _p_handheld_phones],
		["phones/the jack's sound beats the video-out lead's set", _p_handheld_phones_over_tv],
		["phones/every handheld jack sits on its shell", _p_jacks_on_shells],
		["phones/a set's headphone jack sends its sound to the speakers", _p_tv_phones],
		["phones/the Plain Monitor has one on its bezel", _p_monitor_phones],
		["phones/an SP is heard through its headphone adapter", _p_sp_adapter],
		["phones/the adapter last, after the lead to the speakers", _p_sp_adapter_last],
		["phones/a 3.5 mm to RCA adapter puts a deck's PHONES on a pair of phono leads", _p_trs_rca_adapter],
		["phones/a handheld's jack reaches a set through the adapter", _p_trs_rca_adapter_handheld],
		["phones/the adapter is one 3.5 mm plug and two phono jacks, its leads saved under it", _p_trs_rca_adapter_scene],
		["phones/in the speakers' line in, the adapter takes a deck's phono pair in", _p_trs_rca_adapter_direction],
		["display/the selected input is shown", _d_selected],
		["display/another input is blue, not the last picture", _d_away],
		["display/coming back shows it again", _d_back],
		["display/a source that stops is blue, not frozen", _d_stopped],
		["display/a set switched off is dark", _d_off],
		["display/power cycling preserves the cabinet tube fit", _d_power_fit],
		["display/a RETRO XR set draws no jack its model already molds", _d_molded_jacks],
		["display/the 27-inch set: one pair of speaker outputs, no VGA, a back that clears a corner", _d_crt27],
		["display/a set that is on lights the room, and again after a power cycle", _d_ambilight],
		["display/an empty input is blue", _d_empty],
		["display/a host on the input that sends no picture is blue", _d_no_video_cord],
		["display/the aerial input on the wrong channel is snow", _d_rf_untuned],
		["display/the aerial input on the right channel shows the machine", _d_rf_tuned],
		["wiring/an aerial's lead fits the set's coax socket and a switch's ANT socket", _w_aerial_sockets],
		["wiring/an aerial wired through a switch survives a save and a load", _w_aerial_round_trip],
		["wiring/the aerial opens its own menu, and the set's has no channel list", _w_aerial_menu],
		["menu/the Controls tab names what is on each input", _m_inputs],
		["menu/its buttons drive the set as the bezel does", _m_buttons],
		["menu/3D appears with a 3D source, and a cap press reaches an open menu", _m_follows],
		["menu/a cord in the wrong jack is named on its input", _m_crossed],
		["menu/a console's menu has its own switches, and where it is showing", _m_machine],
		["menu/a model's own rows go under Volume or on a tab of its own", _m_model_rows],
		["menu/a set with only an L/R pair offers no SURROUND", _m_stereo_only_set],
		["menu/a deck's Debug tab names its media and where it goes", _m_deck_debug],
		["display/with no aerial the dial is the consoles' channels and nothing else", _d_dial_bare],
		["wiring/a Famicom's CH1/CH2 slide decides which channel it is on", _w_famicom_channel],
		["display/an aerial's channels join the dial in numeric order", _d_dial_merged],
		["display/a broadcast channel owns the glass, and CH3 gives it back", _d_dial_arbitration],
		["display/channel guide follows the aerial and tunes the selected station", _d_channel_guide],
		["display/pulling the aerial drops the dial back to the switch's channel", _d_aerial_pulled],
		["display/a save from before the aerial comes back on RF", _d_legacy_tv_source],
		["display/the afterglow does not carry over from the last machine", _d_no_ghost],
		["display/a new texture for every frame is still one picture", _d_frame_ring],
		["display/a source that counts its pictures has the phosphor run once for each", _d_counted],
		["display/a source's own stage shader is used", _d_stage],
		["display/glass controls follow sliders, source, power and save", _d_glass_wear],
		["display/two sets get their own window of one picture", _d_stage_per_tv],
		["display/the picture shape follows the button on a broadcast channel", _d_tv_aspect],
		["display/the CRT button reaches the shader", _d_crt_button],
		["display/the fast tier wears the mobile shader", _d_crt_fast_tier],
		["display/fast source stages retain OSD, stereo and snow", _d_fast_stages],
		["display/a tube is drawn from its front only", _d_tube_one_sided],
		["display/the glass is drawn before anything see-through in front of it", _d_glass_first],
		["display/a light gun is told the picture point it is aimed at", _d_light_gun_aim],
		["guard/a host that is not shown is refused", _g_refused],
		["guard/the shown host may paint", _g_allowed],
		["guard/only the owner may take the picture down", _g_release],
		["audio/only the selected input is heard", _a_selected_only],
		["audio/a machine with nowhere to show is not heard", _a_no_display],
	]

	print("[av] running %d cases%s" % [cases.size(), "" if only.is_empty() else " matching '%s'" % only])
	for c: Array in cases:
		var name: String = c[0]
		if not only.is_empty() and not name.contains(only):
			continue
		_case = name
		_skipped = ""
		var before := _case_count()
		await (c[1] as Callable).call()
		await _teardown()
		# A case that asserted NOTHING did not pass — it aborted. GDScript kills the
		# coroutine on a bad property or a null call and the runner never hears, so
		# an empty case used to be reported green. That is how a test survives the
		# very change it was written to catch.
		if _case_count() == before and _skipped.is_empty():
			_ok(false, "%s made no assertions — it aborted part way" % name)
		elif not _skipped.is_empty():
			print("[av] SKIP  %s (%s)" % [name, _skipped])
		elif not _failed_cases.has(name):
			print("[av] PASS  %s" % name)

	RetroTV.drop_mod_shells("av_tests")
	print("[av] %d case(s) failed" % _failed_cases.size())
	_finish()


# ── Checks ────────────────────────────────────────────────────────────────────

## Say why a case cannot run, rather than returning quietly.
func _skip(why: String) -> void:
	_skipped = why


## TestSuite._ok has printed the check; name the case it was in.
func _on_fail(_what: String) -> void:
	_failed_cases[_case] = true
	print("[av]         in case %s" % _case)


func _check_eq(got: Variant, want: Variant, what: String) -> void:
	_ok(got == want, "%s: got %s, want %s" % [what, got, want])


# ── Building a room ───────────────────────────────────────────────────────────

func _tv() -> RetroTV:
	var tv := TV_SCENE.instantiate() as RetroTV
	tv.freeze = true
	tv.position = Vector3(_spawned.size() * 3.0, 1, 0)
	add_child(tv)
	tv.add_to_group("spawned")
	_spawned.append(tv)
	return tv


func _deck() -> VCRPlayer:
	var deck := VCR_SCENE.instantiate() as VCRPlayer
	deck.freeze = true
	deck.position = Vector3(_spawned.size() * 3.0, 1, 1.2)
	add_child(deck)
	deck.add_to_group("spawned")
	_spawned.append(deck)
	return deck


## The three sockets of one composite input, in cord order (VIDEO, L, R).
func _input_ports(tv: RetroTV, input: int) -> Array[RcaPort]:
	var suffix := "" if input == 0 else str(input + 1)
	var out: Array[RcaPort] = []
	for base in ["CompositePort", "AudioLIn", "AudioRIn"]:
		out.append(tv.get_node_or_null(base + suffix) as RcaPort)
	return out


func _out_ports(deck: Node3D) -> Array[RcaPort]:
	var out: Array[RcaPort] = []
	for n in ["VideoOut", "AudioLOut", "AudioROut"]:
		out.append(deck.get_node_or_null(n) as RcaPort)
	return out


## Spawn a lead and seat the cords named in `pairs` — [[cord, from, to], …].
func _lead(pairs: Array) -> Node3D:
	var cable := CABLE_SCENE.instantiate() as Node3D
	cable.position = Vector3(_spawned.size() * 3.0, 1, 0.6)
	add_child(cable)
	_spawned.append(cable)
	await _wait(20)
	for p: Array in pairs:
		var cord: int = p[0]
		(p[1] as RcaPort).pick_up_object(cable.get_node("PlugA%d" % cord) as RcaPlug)
		(p[2] as RcaPort).pick_up_object(cable.get_node("PlugB%d" % cord) as RcaPlug)
		await _wait(6)
	await _wait(25)
	return cable


## Put a stub on one of a set's inputs without cabling it up: these cases are
## about what the SET does, and _connected_systems is what it reads.
func _seat_stub(tv: RetroTV, input: int, source: StubSource) -> void:
	add_child(source)
	_spawned.append(source)
	tv.panel()._connected_systems[input] = source
	tv.set_source(input)
	await _wait(4)


## Take a plug out and leave it out.
##
## Dropping one is not enough, and shutting its own socket is not either: it is
## released standing in front of a whole back panel of sockets whose grab zones
## reach 60 mm, and whichever one is nearest takes it — the log reads "pulled
## VIDEO on TV" followed immediately by "seated VIDEO on TV". So every socket in
## the room is shut for the move, and the plug is frozen where it is put, because
## a live one falls back down past the panel and is caught on the way.
func _unplug(plug: RcaPlug) -> void:
	var shut: Array[RcaPort] = []
	for node in get_tree().get_nodes_in_group(RcaPort.GROUP):
		var port := node as RcaPort
		if port != null and port.enabled:
			port.enabled = false
			shut.append(port)
	var seated := plug.seated_port()
	if seated != null:
		seated.drop_object()
	await _wait(4)
	plug.freeze = true
	plug.global_position += Vector3(0.0, 3.0, 0.0)
	PhysicsServer3D.body_set_state(plug.get_rid(),
		PhysicsServer3D.BODY_STATE_TRANSFORM, plug.global_transform)
	await _wait(15)
	for port in shut:
		if is_instance_valid(port):
			port.enabled = true
	await _wait(15)


func _which_input(tv: RetroTV, dev: Node3D) -> int:
	for i in (tv.panel()._connected_systems as Array).size():
		if tv.panel()._connected_systems[i] == dev:
			return i
	return -1


func _glass(tv: RetroTV) -> Material:
	return tv.get_screen_mesh().get_surface_override_material(0)


## The texture the glass is sampling, however it is being shown.
##
## Through the set's own record when the CRT material is up: phosphor persistence
## legitimately swaps source_tex for its ping-pong buffer, so reading the uniform
## back would report a ViewportTexture rather than the picture behind it.
func _shown(tv: RetroTV) -> Texture2D:
	var mat := _glass(tv)
	if mat == tv.display()._crt_material:
		return tv.display()._crt_source_tex
	if mat is ShaderMaterial:
		return (mat as ShaderMaterial).get_shader_parameter("source_tex") as Texture2D
	if mat is StandardMaterial3D:
		var std := mat as StandardMaterial3D
		return std.emission_texture if std.emission_texture != null else std.albedo_texture
	return null


func _a_texture(colour: Color = Color.WHITE) -> Texture2D:
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(colour)
	return ImageTexture.create_from_image(img)


func _teardown() -> void:
	for n in _spawned:
		if is_instance_valid(n):
			n.queue_free()
	_spawned.clear()
	await _wait(3)


func _wait(frames: int) -> void:
	for i in range(frames):
		await get_tree().process_frame


# ── Routing ───────────────────────────────────────────────────────────────────

func _r_one_lead() -> void:
	var tv := _tv()
	var deck := _deck()
	await _wait(30)
	var ins := _input_ports(tv, RetroTV.Source.COMPOSITE_4)
	var outs := _out_ports(deck)
	await _lead([[0, outs[0], ins[0]], [1, outs[1], ins[1]], [2, outs[2], ins[2]]])
	_ok(deck.connected_tv == tv, "the deck should know which set it feeds")
	_ok(deck._feed_video, "the picture should have a path")
	_check_eq(deck._feed_left, 0, "left channel lands on the left speaker")
	_check_eq(deck._feed_right, 1, "right channel lands on the right speaker")
	_check_eq(_which_input(tv, deck), RetroTV.Source.COMPOSITE_4, "the set files the deck")


func _r_two_leads() -> void:
	var tv := _tv()
	var deck := _deck()
	await _wait(30)
	var ins := _input_ports(tv, RetroTV.Source.COMPOSITE_4)
	var outs := _out_ports(deck)
	# Picture on one lead, the pair on another. Each cable reports only its own
	# cords, so the deck has to read every lead it is on rather than the last
	# report it was handed.
	var picture := await _lead([[0, outs[0], ins[0]]])
	var sound := await _lead([[1, outs[1], ins[1]], [2, outs[2], ins[2]]])
	_ok(deck._feed_video, "the picture survives the sound lead resolving after it")
	_check_eq(deck._feed_left, 0, "left channel")
	_check_eq(deck._feed_right, 1, "right channel")

	# And neither report order loses the other half.
	deck.on_av_topology_changed(sound.links())
	await _wait(3)
	_ok(deck._feed_video, "a report from the sound lead must not drop the picture")
	deck.on_av_topology_changed(picture.links())
	await _wait(3)
	_ok(deck._feed_left == 0 and deck._feed_right == 1,
		"a report from the picture lead must not drop the sound")


func _r_crossed() -> void:
	var tv := _tv()
	var deck := _deck()
	await _wait(30)
	var ins := _input_ports(tv, RetroTV.Source.COMPOSITE_1)
	var outs := _out_ports(deck)
	# The pair swapped at the set's end: what a player does by accident, and the
	# whole reason the two channels are tracked separately.
	await _lead([[0, outs[0], ins[0]], [1, outs[1], ins[2]], [2, outs[2], ins[1]]])
	_ok(deck._feed_video, "the picture is unaffected")
	_check_eq(deck._feed_left, 1, "the left channel comes out of the RIGHT speaker")
	_check_eq(deck._feed_right, 0, "the right channel comes out of the LEFT speaker")


func _r_video_into_audio() -> void:
	var tv := _tv()
	var deck := _deck()
	await _wait(30)
	var ins := _input_ports(tv, RetroTV.Source.COMPOSITE_2)
	var outs := _out_ports(deck)
	# The yellow plug in a white socket. Sound still arrives, so the deck reads as
	# connected — which is exactly how "I can hear it but not see it" happens.
	await _lead([[0, outs[0], ins[1]], [2, outs[2], ins[2]]])
	_ok(deck.connected_tv == tv, "the deck is still connected")
	_ok(not deck._feed_video, "a picture into an audio socket is not a picture")
	_check_eq(_which_input(tv, deck), RetroTV.Source.COMPOSITE_2,
		"the set still files it on that input, on the strength of the sound")


func _r_pull_picture() -> void:
	var tv := _tv()
	var deck := _deck()
	await _wait(30)
	var ins := _input_ports(tv, RetroTV.Source.COMPOSITE_1)
	var outs := _out_ports(deck)
	var lead := await _lead([[0, outs[0], ins[0]], [1, outs[1], ins[1]], [2, outs[2], ins[2]]])
	_ok(deck._feed_video, "the picture starts connected")
	await _unplug(lead.get_node("PlugB0") as RcaPlug)
	_ok(not deck._feed_video, "pulling the picture cord takes the picture away")
	_ok(deck._feed_left == 0 and deck._feed_right == 1, "the sound is untouched")


func _r_video_wins() -> void:
	var tv := _tv()
	var deck := _deck()
	await _wait(30)
	var two := _input_ports(tv, RetroTV.Source.COMPOSITE_2)
	var three := _input_ports(tv, RetroTV.Source.COMPOSITE_3)
	var outs := _out_ports(deck)
	# Picture into one input, sound into another: the input is named for the
	# picture, so that is the one the deck belongs to.
	await _lead([[0, outs[0], two[0]]])
	await _lead([[1, outs[1], three[1]], [2, outs[2], three[2]]])
	_check_eq(_which_input(tv, deck), RetroTV.Source.COMPOSITE_2, "the picture decides")


## The order of _r_video_wins reversed, cord by cord. A source tells a set only when it
## ARRIVES (the decks' _apply_av_feed, SystemAvPorts.apply_feed), so the set filed it
## on the input its sound reached first and never looked again: the picture's input
## showed blue and the sound's showed nothing. The Commodore 1702 report, 2026-12-16
## ("When I plugged in 2 things, the display completely broke"; TvPanel.refile_sources).
func _r_refile_on_move() -> void:
	var tv := _tv()
	var deck := _deck()
	await _wait(30)
	var one := _input_ports(tv, RetroTV.Source.COMPOSITE_1)
	var two := _input_ports(tv, RetroTV.Source.COMPOSITE_2)
	var outs := _out_ports(deck)
	await _lead([[1, outs[1], two[1]]])
	_check_eq(_which_input(tv, deck), RetroTV.Source.COMPOSITE_2, "sound alone: on Composite 2")
	var picture := await _lead([[0, outs[0], one[0]]])
	_check_eq(_which_input(tv, deck), RetroTV.Source.COMPOSITE_1,
		"its picture lands on Composite 1, and the set files it there")
	_ok(tv.panel().host_on(RetroTV.Source.COMPOSITE_2) == null,
		"and Composite 2 no longer claims it")
	tv.set_source(RetroTV.Source.COMPOSITE_1)
	await _wait(4)
	_ok(tv.panel().selected_system() == deck, "Composite 1 selected is the deck")
	# And back: the picture pulled, its sound is still on Composite 2.
	await _unplug(picture.get_node("PlugB0") as RcaPlug)
	_check_eq(_which_input(tv, deck), RetroTV.Source.COMPOSITE_2,
		"the picture pulled, the sound files it on Composite 2 again")


## Two machines, one input: the first's picture is on Composite 1, the second's sound
## goes into Composite 1's AUDIO and its picture into Composite 2. The set holds one
## host an input, and the last to announce used to take it, so Composite 1 showed the
## SECOND machine (whose picture is on Composite 2), Composite 2 showed nothing and the
## first was on no input at all.
func _r_sound_cannot_evict() -> void:
	var tv := _tv()
	var first := _deck()
	var second := _deck()
	await _wait(30)
	var one := _input_ports(tv, RetroTV.Source.COMPOSITE_1)
	var two := _input_ports(tv, RetroTV.Source.COMPOSITE_2)
	await _lead([[0, _out_ports(first)[0], one[0]]])
	_check_eq(_which_input(tv, first), RetroTV.Source.COMPOSITE_1, "the first on Composite 1")
	await _lead([[1, _out_ports(second)[1], one[1]]])
	_check_eq(_which_input(tv, first), RetroTV.Source.COMPOSITE_1,
		"the second's sound in Composite 1's AUDIO leaves the first there")
	await _lead([[0, _out_ports(second)[0], two[0]]])
	_check_eq(_which_input(tv, first), RetroTV.Source.COMPOSITE_1, "the first stays on Composite 1")
	_check_eq(_which_input(tv, second), RetroTV.Source.COMPOSITE_2,
		"the second is filed where its picture is")


## The OSD's five nodes are @onready, so they exist only once the set is in the
## tree. They were briefly handed to TvOsd from _init, where all five are null —
## which left every set's OSD dead and threw from _process on every frame, on
## every TV in the room. Nothing here noticed: 142 checks passed throughout,
## because not one of them touched the OSD.
##
## Cheap to assert and it cannot pass by accident: a null reference is exactly
## what the defect leaves behind.
func _o_wired() -> void:
	var tv := TV_SCENE.instantiate() as RetroTV
	tv.freeze = true
	add_child(tv)
	tv.add_to_group("spawned")
	_spawned.append(tv)
	var osd := tv.get_node_or_null("TvOsd")
	_ok(osd != null, "osd/a set in the tree has its OSD nodes wired")
	if osd == null:
		return
	for field: String in ["_label", "_vol_label", "_viewport", "_text_2d",
			"_vol_text_2d"]:
		_ok(osd.get(field) != null,
			"osd/a set in the tree has its OSD nodes wired (%s)" % field)


## route() reads _label.text first, so a set whose OSD was never wired throws
## here rather than degrading. Driving it directly is what a frame does.
func _o_route() -> void:
	var tv := TV_SCENE.instantiate() as RetroTV
	tv.freeze = true
	add_child(tv)
	tv.add_to_group("spawned")
	_spawned.append(tv)
	var osd := tv.get_node_or_null("TvOsd")
	if osd == null:
		_ok(false, "osd/routing the OSD does not throw on a fresh set")
		return
	osd.call("show_text", "PROBE")
	osd.call("route")
	_ok(str(osd.get("_label").text) != "" or str(osd.get("_text_2d").text) != "",
		"osd/routing the OSD does not throw on a fresh set")


## A computer monitor and a tower: one DE-15 at each end and no phono row anywhere.
##
## The DE-15 used to answer for Composite 1, which meant a cabinet with no phono
## sockets at all announced "COMPOSITE 1", and a cabinet carrying both would have
## had them share one slot — plug in either and it evicts the other.
func _r_vga() -> void:
	var tv := TV_SCENE.instantiate() as RetroTV
	tv.tv_model = "crt_plain"
	tv.freeze = true
	add_child(tv)
	tv.add_to_group("spawned")
	_spawned.append(tv)
	var sys := SYSTEM_SCENE.instantiate() as Node3D
	sys.model_id = "pc_tower"
	sys.systemid = "dos"
	sys.position = Vector3(2.0, 1, 0)
	sys.freeze = true
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	await _wait(60)

	var tower_vga := sys.find_child("VgaPort", true, false) as XRToolsSnapZone
	var mon_vga := tv.get_node_or_null("VgaPort") as XRToolsSnapZone
	_ok(tower_vga != null, "the tower wears a DE-15")
	_ok(mon_vga != null and mon_vga.enabled, "the monitor's DE-15 is fitted and live")
	if tower_vga == null or mon_vga == null:
		return

	var lead := VGA_CABLE.instantiate() as Node3D
	lead.position = Vector3(1.0, 1, -0.5)
	add_child(lead)
	_spawned.append(lead)
	await _wait(20)
	tower_vga.pick_up_object(lead.get_node("PlugA0"))
	mon_vga.pick_up_object(lead.get_node("PlugB0"))
	await _wait(40)
	_check_eq(_which_input(tv, sys), RetroTV.Source.VGA, "the tower is filed on VGA")
	_ok(sys.connected_tv == tv, "and the tower knows which monitor it feeds")


func _r_hdmi() -> void:
	var tv := _tv()
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = "wiiu"
	sys.position = Vector3(2.0, 1, 0)
	sys.freeze = true
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	await _wait(60)
	var out := sys.find_child("HdmiOut", true, false) as HdmiPort
	_ok(out != null and out.direction == RcaPort.Direction.OUT and out.rf_feed,
		"the Wii U's HDMI OUT is an output whose sound rides the plug")
	var tv_in := tv.get_node_or_null("HdmiPort") as HdmiPort
	_ok(tv_in != null and tv_in.enabled and tv_in.visible, "the stock set has a live HDMI IN")
	if out == null or tv_in == null:
		return
	await _single_lead(HDMI_CABLE, sys, "HdmiOut", tv, "HdmiPort")
	_check_eq(_which_input(tv, sys), RetroTV.Source.HDMI, "the Wii U is filed on HDMI")
	_ok(sys.connected_tv == tv and sys.sends_video_to(tv), "and it sends that set its picture")
	var feed: AvSource.Feed = AvSource.resolve(sys, false)
	_check_eq(feed.primary_sink(), tv, "the picture reaches the set")
	_check_eq(feed.audio_sink, tv, "and the sound, down the same lead")
	_ok(feed.left == 0 and feed.right == 1, "heard from both of its speakers")
	tv.set_source(RetroTV.Source.HDMI)
	_check_eq(tv.current_source, RetroTV.Source.HDMI, "SOURCE can sit on HDMI")
	_check_eq(tv.panel().selected_system(), sys, "and the set shows the Wii U there")


func _d_hdmi_cabinets() -> void:
	var stock := _tv()
	var crt := TV_SCENE.instantiate() as RetroTV
	crt.tv_model = "retroxr_crt"
	crt.freeze = true
	crt.position = Vector3(_spawned.size() * 3.0, 1, 0)
	add_child(crt)
	_spawned.append(crt)
	await _wait(30)
	var seen := {}
	for i in RetroTV.SOURCE_NAMES.size() * 2:
		stock.cycle_source()
		seen[stock.current_source] = true
	_ok(seen.has(RetroTV.Source.HDMI), "SOURCE on the stock set stops on HDMI")
	var crt_in := crt.get_node_or_null("HdmiPort") as XRToolsSnapZone
	_ok(crt_in == null or (not crt_in.enabled and not crt_in.visible),
		"a shell with no HdmiPortSeat has no HDMI IN")
	seen = {}
	for i in RetroTV.SOURCE_NAMES.size() * 2:
		crt.cycle_source()
		seen[crt.current_source] = true
	_ok(not seen.has(RetroTV.Source.HDMI), "and SOURCE never stops on it there")


func _d_better_inputs() -> void:
	var stock := _tv()
	var crt := TV_SCENE.instantiate() as RetroTV
	crt.tv_model = "retroxr_crt"
	crt.freeze = true
	crt.position = Vector3(_spawned.size() * 3.0, 1, 0)
	add_child(crt)
	_spawned.append(crt)
	await _wait(30)
	var y := stock.panel().video_port(RetroTV.Source.COMPONENT)
	_ok(y != null and y.name == "ComponentY" and y.enabled and y.visible,
		"the stock set's component input is its Y jack")
	_ok(y != null and y.channel == RcaPort.Channel.VIDEO and y.jack_tint.is_equal_approx(RcaJack.AUDIO_GREEN),
		"Y carries VIDEO, in a green jack")
	var colors := stock.component_color_ports()
	_ok(colors.size() == 2 and colors[0].channel == RcaPort.Channel.VIDEO_PB
		and colors[1].channel == RcaPort.Channel.VIDEO_PR, "beside it Pb and Pr")
	var audio := stock.audio_ports(RetroTV.Source.COMPONENT)
	_check_eq(audio.map(func(p: Node) -> String: return String(p.name)), ["AudioLInC", "AudioRInC"],
		"its L and R are its own, and Pb/Pr are not taken for audio")
	_ok(stock.find_child("AvLegendComponent", true, false) != null, "and a legend is printed over them")
	var sv := stock.svideo_port()
	_ok(sv != null and sv.enabled and sv.connector == SvideoPort.CONNECTOR, "the stock set has an S-Video IN")
	_check_eq(stock.audio_ports(RetroTV.Source.SVIDEO).map(func(p: Node) -> String: return String(p.name)),
		["AudioLInS", "AudioRInS"], "with its own L and R")
	var seen := {}
	for i in RetroTV.SOURCE_NAMES.size() * 2:
		stock.cycle_source()
		seen[stock.current_source] = true
	_ok(seen.has(RetroTV.Source.SVIDEO) and seen.has(RetroTV.Source.COMPONENT),
		"SOURCE on the stock set stops on both")
	for jack in ["ComponentY", "ComponentPb", "AudioLInC", "SvideoIn", "AudioRInS"]:
		var zone := crt.get_node_or_null(jack) as XRToolsSnapZone
		_ok(zone == null or (not zone.enabled and not zone.visible),
			"a shell with no seat for it has no %s" % jack)
	seen = {}
	for i in RetroTV.SOURCE_NAMES.size() * 2:
		crt.cycle_source()
		seen[crt.current_source] = true
	_ok(not seen.has(RetroTV.Source.SVIDEO) and not seen.has(RetroTV.Source.COMPONENT),
		"and SOURCE never stops on them there")


func _wii() -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = "wii"
	sys.freeze = true
	sys.position = Vector3(_spawned.size() * 3.0 + 2.0, 1, 0)
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	await _wait(60)
	return sys


## Seat a Multi Out lead: PlugA0 in the console's socket, PlugB<c> in `jacks[c]`
## (null leaves that cord loose).
func _multi_lead(scene: PackedScene, sys: Node3D, jacks: Array) -> Node3D:
	var lead := scene.instantiate() as Node3D
	lead.position = Vector3(_spawned.size() * 2.0, 1, -1.0)
	add_child(lead)
	_spawned.append(lead)
	await _wait(20)
	var multi := sys.find_child("AvMultiOut", true, false) as RcaPort
	_ok(multi != null, "the console has its Multi Out")
	if multi == null:
		return lead
	multi.pick_up_object(lead.get_node("PlugA0") as RcaPlug)
	await _wait(6)
	for c in jacks.size():
		if jacks[c] != null:
			(jacks[c] as RcaPort).pick_up_object(lead.get_node("PlugB%d" % c) as RcaPlug)
			await _wait(6)
	await _wait(30)
	return lead


func _r_component() -> void:
	var tv := _tv()
	var sys := await _wii()
	var y := tv.component_y_port()
	var colors := tv.component_color_ports()
	var lr := tv.audio_ports(RetroTV.Source.COMPONENT)
	if y == null or colors.size() != 2 or lr.size() != 2:
		_ok(false, "the stock set has a whole component input")
		return
	# Cord order is the Multi Out's: Y, L, R, Pb, Pr.
	var lead := await _multi_lead(WII_COMPONENT_CABLE, sys, [y, lr[0], lr[1], colors[0], colors[1]])
	_check_eq(_which_input(tv, sys), RetroTV.Source.COMPONENT, "the Wii is filed on the component input")
	tv.set_source(RetroTV.Source.COMPONENT)
	_check_eq(tv.panel().selected_system(), sys, "and the set shows it there")
	_check_eq(tv.display().signal_kind(), TvSignal.Kind.COMPONENT, "drawn as a component signal")
	_check_eq(tv.display().signal_chroma(), TvSignal.Chroma.FULL, "in full color")
	_check_eq(Array(tv.panel().miswired(RetroTV.Source.COMPONENT)), [], "a lead wired right is not called crossed")
	var route: Dictionary = sys.audio_speakers()
	_check_eq(route.get("left"), 0, "its L lands on the left speaker")
	_check_eq(route.get("right"), 1, "and its R on the right")
	# Pb and Pr crossed.
	colors[0].drop_object()
	colors[1].drop_object()
	await _wait(10)
	colors[0].pick_up_object(lead.get_node("PlugB4") as RcaPlug)
	await _wait(6)
	colors[1].pick_up_object(lead.get_node("PlugB3") as RcaPlug)
	await _wait(30)
	_check_eq(tv.display().signal_chroma(), TvSignal.Chroma.SWAPPED, "Pb and Pr crossed swap the color")
	_check_eq(tv.panel().selected_system(), sys, "and the picture stays")
	# One color cord out.
	colors[1].drop_object()
	await _wait(30)
	_check_eq(tv.display().signal_chroma(), TvSignal.Chroma.MONO, "one of them pulled is black and white")
	var dark: ShaderMaterial = tv.display()._dark_material
	_check_eq(int(dark.get_shader_parameter("crt_chroma")), int(TvSignal.Chroma.MONO),
		"and the display materials carry it")


func _r_wii_svideo() -> void:
	var tv := _tv()
	var sys := await _wii()
	var sv := tv.svideo_port()
	var lr := tv.audio_ports(RetroTV.Source.SVIDEO)
	if sv == null or lr.size() != 2:
		_ok(false, "the stock set has a whole S-Video input")
		return
	var lead := WII_SVIDEO_CABLE.instantiate()
	_ok((lead.get_node("PlugA0") as RcaPlug).connector == "wii_av_plug"
		and (lead.get_node("PlugB0") as RcaPlug).connector == "svideo_plug",
		"a Wii Multi Out at one end, an S-Video plug at the other")
	lead.free()
	await _multi_lead(WII_SVIDEO_CABLE, sys, [sv, lr[0], lr[1]])
	_check_eq(_which_input(tv, sys), RetroTV.Source.SVIDEO, "the Wii is filed on the S-Video input")
	tv.set_source(RetroTV.Source.SVIDEO)
	_check_eq(tv.panel().selected_system(), sys, "and the set shows it there")
	_check_eq(tv.display().signal_kind(), TvSignal.Kind.SVIDEO, "drawn as an S-Video signal")
	var route: Dictionary = sys.audio_speakers()
	_check_eq(route.get("left"), 0, "its L lands on the left speaker")
	_check_eq(route.get("right"), 1, "and its R on the right")


## Every console the game ships with a Multi Out offers that socket's better leads on its
## card, not only one a mod's row names: the stock rows listed no sockets, so a Wii's card
## had its composite lead and nothing else.
func _c_better_leads() -> void:
	var want := {
		"wii": ["wii_av_cable", "wii_svideo_cable", "wii_component_cable", "wii_scart_cable", "wii_dterminal_cable"],
		"wiiu": ["wii_av_cable", "wii_svideo_cable", "wii_component_cable", "hdmi_cable"],
		"n64": ["n64_av_cable", "n64_svideo_cable", "n64_scart_cable", "n64_jp21_cable"],
		"snes": ["n64_av_cable", "n64_svideo_cable", "n64_scart_cable"],
		"genesis": ["genesis_av_cable", "genesis_scart_cable", "genesis_jp21_cable"],
	}
	for systemid: String in want:
		var spawns: Array = SpawnCatalog.items_for(systemid).map(
			func(i: Dictionary) -> String: return str(i.get("spawn", "")))
		for spawn: String in want[systemid]:
			_check_eq(spawns.count(spawn), 1, "the %s card offers %s once" % [systemid, spawn])
		_ok(not spawns.has("composite_cable"), "and not the phono lead, which fits nothing on a %s" % systemid)


func _r_yellow_in_y() -> void:
	var tv := _tv()
	var sys := await _wii()
	var y := tv.component_y_port()
	if y == null:
		_ok(false, "the stock set has a Y jack")
		return
	await _multi_lead(WII_AV_CABLE, sys, [y, null, null])
	_check_eq(_which_input(tv, sys), RetroTV.Source.COMPONENT, "a yellow cord in Y is on the component input")
	tv.set_source(RetroTV.Source.COMPONENT)
	_check_eq(tv.panel().selected_system(), sys, "with its picture")
	_check_eq(tv.display().signal_chroma(), TvSignal.Chroma.MONO, "in black and white, as on a real set")
	tv.set_source(RetroTV.Source.COMPOSITE_1)
	_check_eq(tv.display().signal_chroma(), TvSignal.Chroma.FULL, "and another input is in color again")


func _d_signal_scale() -> void:
	_check_eq(TvSignal.kind_of(RetroTV.Source.COMPOSITE_3), TvSignal.Kind.COMPOSITE, "a phono input is composite")
	_check_eq(TvSignal.kind_of(RetroTV.Source.RF), TvSignal.Kind.COMPOSITE, "RF is drawn as composite")
	_check_eq(TvSignal.kind_of(RetroTV.Source.SVIDEO), TvSignal.Kind.SVIDEO, "S-Video is its own")
	_check_eq(TvSignal.kind_of(RetroTV.Source.VGA), TvSignal.Kind.RGB, "VGA is RGB")
	_check_eq(TvSignal.kind_of(RetroTV.Source.HDMI), TvSignal.Kind.RGB, "and so is HDMI")
	var tv := _tv()
	tv.display().set_crt_params({"crt_notch": 1.0, "crt_smear": 1.0})
	var dark: ShaderMaterial = tv.display()._dark_material
	var rows := [[RetroTV.Source.COMPOSITE_1, 1.0, 1.0], [RetroTV.Source.SVIDEO, 0.0, 0.6],
		[RetroTV.Source.COMPONENT, 0.0, 0.15], [RetroTV.Source.HDMI, 0.0, 0.0]]
	for row: Array in rows:
		tv.set_source(row[0])
		await _wait(2)
		_check_eq(tv.current_source, row[0], "the set is on %s" % RetroTV.SOURCE_NAMES[row[0]])
		_ok(is_equal_approx(float(dark.get_shader_parameter("crt_notch")), row[1])
			and is_equal_approx(float(dark.get_shader_parameter("crt_smear")), row[2]),
			"%s keeps notch %.2f, smear %.2f of the set's composite" % [RetroTV.SOURCE_NAMES[row[0]], row[1], row[2]])


func _d_scart_input() -> void:
	var stock := _tv()
	var crt := TV_SCENE.instantiate() as RetroTV
	crt.tv_model = "retroxr_crt"
	crt.freeze = true
	crt.position = Vector3(_spawned.size() * 3.0, 1, 0)
	add_child(crt)
	_spawned.append(crt)
	await _wait(30)
	var scart := stock.scart_port()
	_ok(scart != null and scart.enabled and scart.visible, "the stock set has a SCART socket")
	if scart == null:
		return
	_check_eq(scart.connector, ScartPort.CONNECTOR, "which takes a SCART plug")
	_check_eq(scart.direction, RcaPort.Direction.IN, "and is an input")
	_ok(scart.channel_for(0) == RcaPort.Channel.VIDEO and scart.channel_for(1) == RcaPort.Channel.AUDIO_L
		and scart.channel_for(2) == RcaPort.Channel.AUDIO_R, "carrying picture, L and R on one plug")
	_check_eq(stock.audio_ports(RetroTV.Source.SCART), [], "with no phono pair beside it")
	_ok(stock.find_child("AvLegendScart", true, false) != null, "and its legend printed")
	_check_eq(TvSignal.kind_of(RetroTV.Source.SCART), TvSignal.Kind.RGB, "drawn as RGB")
	var seen := {}
	for i in RetroTV.SOURCE_NAMES.size() * 2:
		stock.cycle_source()
		seen[stock.current_source] = true
	_ok(seen.has(RetroTV.Source.SCART), "SOURCE on the stock set stops on SCART")
	var crt_in := crt.get_node_or_null("ScartIn") as XRToolsSnapZone
	_ok(crt_in == null or (not crt_in.enabled and not crt_in.visible), "a shell with no ScartSeat has none")


func _r_scart() -> void:
	var tv := _tv()
	var sys := await _wii()
	var lead := WII_SCART_CABLE.instantiate() as CompositeCable
	lead.position = Vector3(_spawned.size() * 2.0, 1, -1.0)
	add_child(lead)
	_spawned.append(lead)
	await _wait(20)
	_check_eq(lead.cord_count(), 3, "an RGB SCART lead carries three signals through two plugs")
	var multi := sys.find_child("AvMultiOut", true, false) as RcaPort
	var scart := tv.scart_port()
	if multi == null or scart == null:
		_ok(false, "the Wii's Multi Out and the set's SCART socket exist")
		return
	multi.pick_up_object(lead.get_node("PlugA0") as RcaPlug)
	await _wait(6)
	scart.pick_up_object(lead.get_node("PlugB0") as RcaPlug)
	await _wait(35)
	_check_eq(_which_input(tv, sys), RetroTV.Source.SCART, "the Wii is filed on SCART")
	tv.set_source(RetroTV.Source.SCART)
	_check_eq(tv.panel().selected_system(), sys, "and the set shows it there")
	_check_eq(tv.display().signal_kind(), TvSignal.Kind.RGB, "as an RGB picture")
	_check_eq(Array(tv.panel().miswired(RetroTV.Source.SCART)), [], "nothing on one plug is crossed")
	var feed: AvSource.Feed = AvSource.resolve(sys, false)
	_check_eq(feed.audio_sink, tv, "the sound reaches the set down the same plug")
	_ok(feed.left == 0 and feed.right == 1, "left on the left speaker, right on the right")


func _d_room_leads() -> void:
	var tv := _tv()
	var sv := load("res://Scenes/Objects/cables/svideo_cable.tscn").instantiate() as CompositeCable
	var comp := load("res://Scenes/Objects/cables/component_cable.tscn").instantiate() as CompositeCable
	for lead: Node3D in [sv, comp]:
		lead.position = Vector3(_spawned.size() * 2.0, 1, -1.0)
		add_child(lead)
		_spawned.append(lead)
	await _wait(20)
	_check_eq(sv.cord_count(), 1, "the S-Video lead is one cord")
	var socket := tv.svideo_port()
	for end in ["PlugA0", "PlugB0"]:
		_ok(socket != null and (sv.get_node(end) as Node).is_in_group(socket.snap_require),
			"its %s fits the set's S-Video IN" % end)
	_check_eq(comp.cord_count(), 5, "the component lead is five cords")
	_ok((comp.get_node("PlugB0") as Node).is_in_group(tv.component_y_port().snap_require),
		"of phono plugs, which fit the component jacks")


func _i_ids() -> void:
	var legacy := {"composite": [0, 1, 2, 3], "rf": [5], "vga": [6], "hdmi": [7], "svideo": [8],
		"component": [9], "scart": [10], "dvi": [11], "displayport": [12], "dterminal": [13], "jp21": [14]}
	for kind: String in legacy:
		var ids: Array = legacy[kind]
		for i in ids.size():
			_check_eq(TvInputKinds.id_for(kind, i + 1), ids[i], "%s %d keeps its Source value" % [kind, i + 1])
	_check_eq(TvInputKinds.id_for("hdmi", 2), 82, "HDMI 2 is 32 + 16 x 3 + 2")
	_check_eq(TvInputKinds.id_for("composite", 5), 37, "Composite 5 is past the four")
	var seen := {}
	for kind: String in TvInputKinds.KINDS:
		for n in range(1, 6):
			var id := TvInputKinds.id_for(kind, n)
			_ok(not seen.has(id), "%s %d has an id no other input has" % [kind, n])
			seen[id] = true
			var back := TvInputKinds.parse(id)
			_ok(back.get("kind") == kind and back.get("n") == n, "%s %d reads back from %d" % [kind, n, id])
	_ok(TvInputKinds.parse(RetroTV.Source.TV).is_empty(), "the retired tuner is no input")
	_check_eq(TvInputKinds.osd_name(82), "HDMI 2", "HDMI 2 is called that")
	_check_eq(TvInputKinds.osd_name(RetroTV.Source.HDMI), "HDMI", "and the first plain HDMI, as before")
	_check_eq(TvInputKinds.osd_name(RetroTV.Source.COMPOSITE_3), "COMPOSITE 3", "Composite 3 as before")


## A set given its own back panel: two composite inputs, two HDMI, S-Video.
func _declared_tv() -> RetroTV:
	var tv := TV_SCENE.instantiate() as RetroTV
	var b := Basis(Vector3(1, 0, 0), PI)
	var k := Basis(Vector3(0, 1, 0), PI)
	tv.input_layout_override = [
		{"kind": "composite", "at": Transform3D(b, Vector3(0.15, -0.15, -0.16002))},
		{"kind": "hdmi", "at": Transform3D(k, Vector3(-0.12, -0.09, -0.1508))},
		{"kind": "composite", "at": Transform3D(b, Vector3(0.082, -0.15, -0.16002))},
		{"kind": "hdmi", "at": Transform3D(k, Vector3(-0.16, -0.09, -0.1508))},
		{"kind": "svideo", "at": Transform3D(k, Vector3(0.046, -0.03, -0.1524))},
	]
	tv.freeze = true
	tv.position = Vector3(_spawned.size() * 3.0, 1, 0)
	add_child(tv)
	_spawned.append(tv)
	await _wait(30)
	return tv


func _i_declared() -> void:
	var tv := await _declared_tv()
	_check_eq(Array(tv.panel().input_ids()), [0, 1, 7, 8, 82], "the set's inputs are the five it declares")
	for name in ["CompositePort", "AudioRIn", "CompositePort2", "AudioLIn2", "HdmiPort", "HdmiPort2",
			"SvideoIn", "AudioRInS"]:
		_ok(tv.get_node_or_null(name) is RcaPort, "it has %s" % name)
	for name in ["CompositePort3", "RfPort", "VgaPort", "ScartIn", "ComponentY"]:
		_ok(tv.get_node_or_null(name) == null, "and no %s, hidden or otherwise" % name)
	var hdmi2 := tv.get_node_or_null("HdmiPort2") as HdmiPort
	_ok(hdmi2 != null and hdmi2.position.is_equal_approx(Vector3(-0.16, -0.09, -0.1508))
		and hdmi2.direction == RcaPort.Direction.IN, "HDMI 2 stands where its entry says, an input")
	var seen: Array = []
	for i in 10:
		tv.cycle_source()
		if not seen.has(int(tv.current_source)):
			seen.append(int(tv.current_source))
	seen.sort()
	_check_eq(seen, [0, 1, 7, 8, 82], "SOURCE visits those five and nothing else")
	_ok(not tv.panel().has_aerial(), "a set that declares no aerial has none")
	_ok(tv.find_child("AvLegendHdmi2", true, false) != null, "HDMI 2 prints its own legend")


func _i_hdmi_two() -> void:
	var tv := await _declared_tv()
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = "wiiu"
	sys.position = Vector3(_spawned.size() * 3.0 + 2.0, 1, 0)
	sys.freeze = true
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	await _wait(60)
	await _single_lead(HDMI_CABLE, sys, "HdmiOut", tv, "HdmiPort2")
	_check_eq(_which_input(tv, sys), 82, "the Wii U is filed on HDMI 2")
	tv.set_source(82 as RetroTV.Source)
	_check_eq(int(tv.current_source), 82, "SOURCE can sit on HDMI 2")
	_check_eq(tv.panel().selected_system(), sys, "and the set shows it there")
	_check_eq(tv.source_name(tv.current_source), "HDMI 2", "and calls it HDMI 2")
	_check_eq(tv.display().signal_kind(), TvSignal.Kind.RGB, "drawn as RGB, as HDMI 1 is")
	var state: Dictionary = tv.get_control_state()
	tv.set_source(RetroTV.Source.COMPOSITE_1)
	tv.restore_control_state(state)
	await _wait(4)
	_check_eq(int(tv.current_source), 82, "a save puts it back on HDMI 2")


## A SCART block (Nintendo's SNSP-015) as the room would build one, from the conversion
## lead's AvAdapter: its plug a SCART plug, three phono IN jacks on it that are the set's.
func _scart_block() -> AvAdapter:
	# The room's own block (ScartAdapter, scart_adapter.tscn): one SCART plug, three phono
	# jacks IN with signal_kind COMPOSITE under PlugA0.
	var block := (load("res://Scenes/Objects/cables/scart_adapter.tscn") as PackedScene).instantiate() as AvAdapter
	block.position = Vector3(_spawned.size() * 2.0, 1, -1.0)
	add_child(block)
	_spawned.append(block)
	await _wait(20)
	return block


func _r_scart_block() -> void:
	var tv := _tv()
	var sys := await _wii()
	var block := await _scart_block()
	var scart := tv.scart_port()
	if scart == null:
		_ok(false, "the stock set has a SCART socket")
		return
	scart.pick_up_object(block.get_node("PlugA0") as RcaPlug)
	await _wait(10)
	var video := block.find_child("RcaVideo", true, false) as AdapterRcaPort
	_check_eq(video.host_socket(), scart, "the block's jacks know the socket it is in")
	_check_eq(video.get_device(), tv, "and belong to the set")
	_check_eq(tv.panel().input_of_port(video), RetroTV.Source.SCART, "the set files them on SCART")
	await _multi_lead(WII_AV_CABLE, sys, [video, block.find_child("RcaL", true, false),
		block.find_child("RcaR", true, false)])
	_check_eq(_which_input(tv, sys), RetroTV.Source.SCART, "a Wii on its composite lead into the block is on SCART")
	tv.set_source(RetroTV.Source.SCART)
	_check_eq(tv.panel().selected_system(), sys, "and the set shows it")
	_check_eq(tv.display().signal_kind(), TvSignal.Kind.COMPOSITE, "as composite, not the SCART input's RGB")
	var feed: AvSource.Feed = AvSource.resolve(sys, false)
	_check_eq(feed.audio_sink, tv, "its sound reaches the set through the block")
	_ok(feed.left == 0 and feed.right == 1, "left on the left speaker, right on the right")
	_check_eq(Array(tv.panel().miswired(RetroTV.Source.SCART)), [], "a lead wired right into the block is not crossed")
	scart.drop_object()
	await _wait(30)
	_check_eq(_which_input(tv, sys), -1, "the block pulled, the Wii is on no input")


func _r_jp21() -> void:
	var tv := _tv()
	var sys := await _n64()
	var socket := tv.panel().video_port(RetroTV.Source.JP21) as Jp21Port
	var scart := tv.scart_port()
	_ok(socket != null and socket.enabled, "the stock set has an RGB21 socket")
	if socket == null or scart == null:
		return
	var ours := load("res://Scenes/Objects/system_models/nintendo_64/n64_jp21_cable.tscn").instantiate() as CompositeCable
	var euro := load("res://Scenes/Objects/system_models/nintendo_64/n64_scart_cable.tscn").instantiate() as CompositeCable
	for lead: Node3D in [ours, euro]:
		lead.position = Vector3(_spawned.size() * 2.0, 1, -1.0)
		add_child(lead)
		_spawned.append(lead)
	await _wait(20)
	_check_eq(ours.cord_count(), 3, "an RGB21 lead carries three signals through two plugs")
	var jp_plug := ours.get_node("PlugB0") as Node
	var eu_plug := euro.get_node("PlugB0") as Node
	_ok(jp_plug.is_in_group(socket.snap_require) and not jp_plug.is_in_group(scart.snap_require),
		"an RGB21 plug fits the RGB21 socket and not SCART's, though the shells match")
	_ok(eu_plug.is_in_group(scart.snap_require) and not eu_plug.is_in_group(socket.snap_require),
		"and a SCART plug the other way round")
	var multi := sys.find_child("AvMultiOut", true, false) as RcaPort
	multi.pick_up_object(ours.get_node("PlugA0") as RcaPlug)
	await _wait(6)
	socket.pick_up_object(jp_plug)
	await _wait(35)
	_check_eq(_which_input(tv, sys), RetroTV.Source.JP21, "an N64 on its RGB21 lead is filed on RGB21")
	tv.set_source(RetroTV.Source.JP21)
	_check_eq(tv.panel().selected_system(), sys, "and the set shows it there")
	_check_eq(tv.display().signal_kind(), TvSignal.Kind.RGB, "as RGB")
	_check_eq(tv.source_name(tv.current_source), "RGB21", "and calls it RGB21")
	var feed: AvSource.Feed = AvSource.resolve(sys, false)
	_check_eq(feed.audio_sink, tv, "its sound on the same plug")
	_ok(feed.left == 0 and feed.right == 1, "in stereo")


func _r_dvi_displayport() -> void:
	var tv := _tv()
	var tower := _tower()
	await _wait(60)
	var dvi_out := tower.find_child("DviOut", true, false) as DviPort
	var dp_out := tower.find_child("DisplayPortOut", true, false) as DisplayPortPort
	_ok(dvi_out != null and dvi_out.direction == RcaPort.Direction.OUT and not dvi_out.rf_feed,
		"the tower's graphics card has a DVI-D OUT, picture only")
	_ok(dp_out != null and dp_out.direction == RcaPort.Direction.OUT and dp_out.rf_feed,
		"and a DisplayPort OUT whose sound rides the plug")
	if dvi_out == null or dp_out == null:
		return
	var lead := await _single_lead(load("res://Scenes/Objects/cables/dvi_cable.tscn"), tower, "DviOut", tv, "DviIn")
	_check_eq(_which_input(tv, tower), RetroTV.Source.DVI, "a tower on its DVI lead is filed on DVI")
	tv.set_source(RetroTV.Source.DVI)
	_check_eq(tv.display().signal_kind(), TvSignal.Kind.RGB, "drawn as RGB")
	var feed: AvSource.Feed = AvSource.resolve(tower, false)
	_ok(feed.audio_sink != tv, "and no sound comes down a DVI lead")
	var plug := lead.get_node("PlugB0") as Node
	_ok(plug.is_in_group("dvi_d_plug") and plug.is_in_group("dvi_i_plug"),
		"a DVI-D plug fits a DVI-D socket and a DVI-I one")
	_ok(not plug.is_in_group("hdmi_plug") and not plug.is_in_group("vga_plug"), "and nothing else")
	# One input at a time: a machine is filed on the input its picture reaches first.
	(tv.get_node("DviIn") as XRToolsSnapZone).drop_object()
	await _wait(20)
	await _single_lead(load("res://Scenes/Objects/cables/displayport_cable.tscn"), tower, "DisplayPortOut",
		tv, "DisplayPortIn")
	_check_eq(tv.panel().input_of_port(tv.get_node("DisplayPortIn") as RcaPort), RetroTV.Source.DISPLAYPORT,
		"the DisplayPort socket is the DisplayPort input")
	tv.set_source(RetroTV.Source.DISPLAYPORT)
	_check_eq(tv.panel().selected_system(), tower, "the set shows the tower on DisplayPort")
	feed = AvSource.resolve(tower, false)
	_check_eq(feed.audio_sink, tv, "and plays its sound off the DisplayPort plug")


## A keyed plug seats the right way up in its socket: the plug model's +Y (its key, wide
## side or latch side) along the socket model's +Y, and its +Z (the connector) into the
## socket (against the socket model's +Z, the mouth's outward face).
func _k_keyed_plugs() -> void:
	var tv := _tv()
	var rows := [
		["res://Scenes/Objects/cables/hdmi_cable.tscn", "PlugB0", "HdmiPort", "HdmiSocket"],
		["res://Scenes/Objects/cables/svideo_cable.tscn", "PlugB0", "SvideoIn", "SvideoSocket"],
		["res://Scenes/Objects/system_models/wii/wii_svideo_cable.tscn", "PlugB0", "SvideoIn", "SvideoSocket"],
		["res://Scenes/Objects/system_models/wii/wii_scart_cable.tscn", "PlugB0", "ScartIn", "ScartSocket"],
		["res://Scenes/Objects/cables/dvi_cable.tscn", "PlugB0", "DviIn", "DviISocket"],
		["res://Scenes/Objects/cables/displayport_cable.tscn", "PlugB0", "DisplayPortIn", "DisplayPortSocket"],
		["res://Scenes/Objects/cables/scart_adapter.tscn", "PlugA0", "ScartIn", "ScartSocket"],
		["res://Scenes/Objects/system_models/wii/wii_dterminal_cable.tscn", "PlugB0", "DTerminalIn", "DterminalSocket"],
		["res://Scenes/Objects/cables/balun_75_300.tscn", "PlugA0", "RfTwinLeadIn", "TwinleadTerminals"],
		# The phono to S-Video adapter's mini-DIN (2026-12-16).
		["res://Scenes/Objects/cables/rca_svideo_adapter.tscn", "PlugA0", "SvideoIn", "SvideoSocket"],
	]
	for row: Array in rows:
		var lead := (load(row[0]) as PackedScene).instantiate() as Node3D
		lead.position = Vector3(_spawned.size() * 2.0, 1, -1.0)
		add_child(lead)
		_spawned.append(lead)
		await _wait(10)
		var zone := tv.get_node_or_null(row[2]) as XRToolsSnapZone
		var plug := lead.get_node(row[1]) as RcaPlug
		if zone == null:
			_ok(false, "the stock set has %s" % row[2])
			continue
		zone.pick_up_object(plug)
		await _wait(6)
		# The plug BODY's frame (connector +Z, key +Y), which a model under it is posed into.
		var shell := plug as Node3D
		var socket := zone.find_child(row[3], true, false) as Node3D
		if socket == null:
			_ok(false, "%s's plug and socket models exist" % row[2])
			continue
		var up := shell.global_basis.y.normalized().dot(socket.global_basis.y.normalized())
		var into := shell.global_basis.z.normalized().dot(-socket.global_basis.z.normalized())
		_ok(up > 0.99, "%s: the plug's key is up with the socket's (dot %.2f)" % [row[2], up])
		_ok(into > 0.99, "%s: the plug points into the socket (dot %.2f)" % [row[2], into])
		zone.drop_object()
		await _wait(4)
	# Not VGA: its jack mesh is authored wide edge DOWN to key against the about-X turn its
	# plug keeps (DevTools/gen/gen_vga.gd), so frames disagree by design and the D keys.


# ── ychroma/ on the Commodore 1084S and Amiga 1080 (2026-12-16) ───────────────
#
# One phono is two inputs' (TvPanel `shares`): the 1084S's CVBS is Composite's VIDEO and,
# with its rear CVBS / LCA slide at LCA, LUMA/CHROMA's LUMA (the 1084 user's guide); the
# 1080's VIDEO the same at VIDEO MODE SEP. (the 1080A service manual, the 1902 user's
# guide). The jack keeps its name, so a lead in it is never moved; the switch files it.

func _cbm(model: String) -> RetroTV:
	var tv := TV_SCENE.instantiate() as RetroTV
	tv.tv_model = model
	tv.freeze = true
	tv.position = Vector3(_spawned.size() * 3.0, 1, 0)
	add_child(tv)
	tv.add_to_group("spawned")
	_spawned.append(tv)
	await _wait(30)
	var shell := tv.shell() as CommodoreMonitorShell
	if shell != null:
		shell.set_door_open(true)
	return tv


## CVBS, AUDIO L and CHROMA: the jacks the Monitor Cable's yellow, white and red go into.
func _cbm_lca_jacks(tv: RetroTV) -> Array:
	return [tv.get_node_or_null("CompositePort"), tv.get_node_or_null("AudioLIn"),
		tv.get_node_or_null("ChromaIn")]


func _slide(tv: RetroTV, part: String, value: float) -> void:
	var slide := (tv.shell() as CommodoreMonitorShell).sliders.get(part) as VRSlider
	slide.set_value(value)
	await _wait(4)


func _y_1084s_lca() -> void:
	var tv := await _cbm("cbm_1084s")
	var jacks := _cbm_lca_jacks(tv)
	_check_eq(tv.available_sources(), [0, 10, 16, 17], "the 1084S has COMPOSITE, SCART, LIN. RGB and LUMA/CHROMA")
	_ok(tv.get_node_or_null("LumaIn") == null and tv.panel().video_port(REAR) == jacks[0]
			and tv.panel().video_port(0) == jacks[0] and tv.audio_ports(REAR) == tv.audio_ports(0),
		"one CVBS phono and one AUDIO L / R for both: LUMA/CHROMA builds no jack of its own but CHROMA")
	_ok(jacks[2] is RcaPort and (jacks[2] as RcaPort).channel == RcaPort.Channel.VIDEO_C
			and (jacks[2] as RcaPort).enabled, "CHROMA is a live chroma jack")
	_check_eq([tv.source_name(0), tv.source_name(REAR)], ["COMPOSITE", "LUMA/CHROMA"], "named so on the OSD")
	var sys := await _c64()
	await _multi_lead(C64_LCA_CABLE, sys, jacks)
	await _slide(tv, "SignalSwitch", 0.0)   # it comes at RGB
	await _wait(10)
	_check_eq(_which_input(tv, sys), 0, "rear at CVBS: the C64 is on COMPOSITE")
	_check_eq(_signal(tv, 0), [TvSignal.Kind.COMPOSITE, TvSignal.Chroma.MONO],
		"luma through the composite decoder, CHROMA unread: black and white")
	await _slide(tv, "LcaSwitch", 1.0)
	_check_eq(int(tv.current_source), REAR, "the rear slide to LCA puts the set on LUMA/CHROMA")
	_check_eq(_which_input(tv, sys), REAR, "and the C64 with it")
	_check_eq([tv.display().signal_kind(), tv.display().signal_chroma()], [TvSignal.Kind.SVIDEO, TvSignal.Chroma.FULL],
		"S-Video, in colour")
	_check_eq(tv.panel().selected_system(), sys, "shown")
	_check_eq(Array(tv.panel().miswired(REAR)), [], "and not called crossed")
	await _slide(tv, "LcaSwitch", 0.0)
	_check_eq([int(tv.current_source), _which_input(tv, sys)], [0, 0], "back to CVBS: COMPOSITE again")
	# The set's source moves the slides: the menu's LUMA/CHROMA puts the rear at LCA.
	var shell := tv.shell() as Cbm1084sShell
	tv.set_source(REAR)
	await _wait(40)
	_check_eq([(shell.sliders["LcaSwitch"] as VRSlider).value, (shell.sliders["SignalSwitch"] as VRSlider).value],
		[1.0, 0.0], "SOURCE to LUMA/CHROMA: the rear at LCA, the front at CVBS")
	# The front at RGB leaves the jacks as they are; back at CVBS it is LUMA/CHROMA again.
	await _slide(tv, "SignalSwitch", 1.0)
	_check_eq(int(tv.current_source), RetroTV.Source.RGB_DIN, "the front at RGB shows LIN. RGB")
	_check_eq((shell.sliders["LcaSwitch"] as VRSlider).value, 1.0, "the rear stays at LCA")
	await _slide(tv, "SignalSwitch", 0.0)
	_check_eq(int(tv.current_source), REAR, "the front back at CVBS: LUMA/CHROMA, as the rear says")
	var card: Array = SpawnCatalog.items_for("c64").map(func(i: Dictionary) -> String: return str(i.get("spawn", "")))
	_ok(card.has("tv:cbm_1084s") and card.has("c64_lca_cable"), "the C64 card offers the 1084S and its Monitor Cable")
	# Off the C64's or the C128's card it starts on LUMA/CHROMA, the picture they put out; off the Amiga's, on RGB.
	_check_eq(SpawnCatalog.TV_LUMA_CHROMA, REAR, "the catalog's LUMA/CHROMA is the set's")
	for row: Array in [["c64", REAR, 1.0, 0.0], ["commodore_c128", REAR, 1.0, 0.0], ["amiga", RetroTV.Source.RGB_DIN, 0.0, 1.0]]:
		var item: Dictionary = SpawnCatalog.items_for(row[0]).filter(func(i: Dictionary) -> bool: return i.get("spawn", "") == "tv:cbm_1084s")[0]
		var parsed := SpawnCatalog.parse_token(SpawnCatalog.press_token(item))
		var fresh := TV_SCENE.instantiate() as RetroTV
		fresh.tv_model = parsed["shell"]
		fresh.start_source = parsed["input"]
		fresh.freeze = true
		fresh.position = Vector3(_spawned.size() * 3.0, 1, 0)
		add_child(fresh)
		_spawned.append(fresh)
		await _wait(30)
		var slides := (fresh.shell() as CommodoreMonitorShell).sliders
		_check_eq([int(fresh.current_source), (slides["LcaSwitch"] as VRSlider).value, (slides["SignalSwitch"] as VRSlider).value],
			[row[1], row[2], row[3]], "a 1084S off the %s card: its input, and its slides at it" % row[0])


func _y_1084s_composite() -> void:
	var tv := await _cbm("cbm_1084s")
	var jacks := _cbm_lca_jacks(tv)
	var sys := await _c64()
	await _multi_lead(C64_AV_CABLE, sys, [jacks[0], jacks[1]])
	await _slide(tv, "SignalSwitch", 0.0)   # it comes at RGB
	await _wait(10)
	_check_eq(_signal(tv, 0), [TvSignal.Kind.COMPOSITE, TvSignal.Chroma.FULL], "composite at CVBS is colour")
	await _slide(tv, "LcaSwitch", 1.0)
	_check_eq(_which_input(tv, sys), REAR, "at LCA it is LUMA/CHROMA's")
	_check_eq([tv.display().signal_kind(), tv.display().signal_chroma()], [TvSignal.Kind.SVIDEO, TvSignal.Chroma.DOTS],
		"composite in LUMA, CHROMA empty: black and white with the subcarrier left in")


func _y_1080_sep() -> void:
	var tv := await _cbm("cbm_1080")
	var jacks := _cbm_lca_jacks(tv)
	_check_eq(tv.available_sources(), [0, 15, 17], "the 1080 has COMPOSITE, RGB INPUT and LUMA/CHROMA")
	_ok(tv.panel().video_port(REAR) == jacks[0] and jacks[2] is RcaPort
			and not (tv.get_node("AudioRIn") as RcaPort).enabled,
		"VIDEO is LUMA's jack too, CHROMA its own, the one AUDIO's R still tucked away")
	var sys := await _c64()
	await _multi_lead(C64_LCA_CABLE, sys, jacks)
	await _slide(tv, "VideoMode", 0.5)
	_check_eq([int(tv.current_source), _which_input(tv, sys)], [REAR, REAR], "SEP.: the C64 on LUMA/CHROMA")
	_check_eq([tv.display().signal_kind(), tv.display().signal_chroma()], [TvSignal.Kind.SVIDEO, TvSignal.Chroma.FULL],
		"S-Video, in colour")
	_check_eq(sys.audio_speakers().get("left"), 0, "its sound on the one AUDIO")
	await _slide(tv, "VideoMode", 0.0)
	_check_eq([int(tv.current_source), _which_input(tv, sys)], [0, 0], "COMP.: on COMPOSITE")
	_check_eq([tv.display().signal_kind(), tv.display().signal_chroma()], [TvSignal.Kind.COMPOSITE, TvSignal.Chroma.MONO],
		"black and white: CHROMA is not read")
	await _slide(tv, "VideoMode", 1.0)
	_check_eq(int(tv.current_source), RetroTV.Source.RGB_DE9, "RGB: the RGB INPUT")
	tv.set_source(REAR)
	await _wait(40)
	_check_eq(((tv.shell() as Cbm1080Shell).sliders["VideoMode"] as VRSlider).value, 0.5,
		"SOURCE to LUMA/CHROMA puts VIDEO MODE at SEP.")


func _cbm_reload(objects: Array) -> Array:
	await _teardown()
	await _wait(10)
	var spawned: Dictionary = ScenePersistence.new().instantiate_objects(self, objects)
	var tv2: RetroTV = null
	var sys2: RetroSystem = null
	for node: Variant in spawned.values():
		_spawned.append(node)
		if node is RetroTV:
			tv2 = node
		elif node is RetroSystem:
			sys2 = node
		for b: Node in (node as Node).find_children("*", "RigidBody3D", true, false) + [node]:
			if b is RigidBody3D:
				(b as RigidBody3D).freeze = true
	await _wait(90)
	return [tv2, sys2]


## A room at LCA comes back at LCA; a room saved before the 1084S had LUMA/CHROMA (its
## C64 on the A/V Cable in CVBS, the set on Composite 1, no plug in CHROMA) loads as it
## was: the jacks kept their names and Composite its number, so nothing is migrated.
func _y_1084s_saves() -> void:
	var tv := await _cbm("cbm_1084s")
	var sys := await _c64()
	await _multi_lead(C64_LCA_CABLE, sys, _cbm_lca_jacks(tv))
	tv.set_source(REAR)
	await _wait(10)
	var objects: Array = ScenePersistence.new()._collect_objects(self)
	_check_eq(ScenePersistence._objects_validation_error(objects), "", "the save validates")
	var back: Array = await _cbm_reload(objects)
	_ok(back[0] != null and back[1] != null, "the 1084S and the C64 come back")
	if back[0] == null or back[1] == null:
		return
	var tv2 := back[0] as RetroTV
	_check_eq([int(tv2.current_source), _which_input(tv2, back[1])], [REAR, REAR], "on LUMA/CHROMA")
	_check_eq(((tv2.shell() as Cbm1084sShell).sliders["LcaSwitch"] as VRSlider).value, 1.0, "the rear slide at LCA")
	_check_eq([tv2.display().signal_kind(), tv2.display().signal_chroma()], [TvSignal.Kind.SVIDEO, TvSignal.Chroma.FULL],
		"S-Video in colour")
	await _teardown()
	# The old room: the A/V Cable in CVBS and AUDIO L, the set on Composite 1.
	tv = await _cbm("cbm_1084s")
	sys = await _c64()
	var jacks := _cbm_lca_jacks(tv)
	await _multi_lead(C64_AV_CABLE, sys, [jacks[0], jacks[1]])
	tv.set_source(RetroTV.Source.COMPOSITE_1)
	var old: Array = ScenePersistence.new()._collect_objects(self)
	var text := JSON.stringify(old)
	_ok(text.contains('"CompositePort"') and not text.contains('"ChromaIn"') and not text.contains("LumaIn"),
		"the old room names only CVBS and AUDIO L, as a save from before did")
	back = await _cbm_reload(JSON.parse_string(text))
	if back[0] == null or back[1] == null:
		_ok(false, "the old room's set and machine come back")
		return
	tv2 = back[0] as RetroTV
	_check_eq([int(tv2.current_source), _which_input(tv2, back[1])], [0, 0], "it loads on COMPOSITE")
	_check_eq([tv2.display().signal_kind(), tv2.display().signal_chroma()], [TvSignal.Kind.COMPOSITE, TvSignal.Chroma.FULL],
		"in colour, as before")


## The Amiga 1080's DE-9 and the 1084S's DIN are inputs of those two cabinets only (the
## stock body has neither), each drawn as RGB; the 1084S's CVBS as composite.
func _d_commodore_rgb() -> void:
	var stock := _tv()
	var tv := TV_SCENE.instantiate() as RetroTV
	tv.tv_model = "cbm_1084s"
	tv.freeze = true
	tv.position = Vector3(_spawned.size() * 3.0, 1, 0)
	add_child(tv)
	_spawned.append(tv)
	var tv80 := TV_SCENE.instantiate() as RetroTV
	tv80.tv_model = "cbm_1080"
	tv80.freeze = true
	tv80.position = Vector3(_spawned.size() * 3.0, 1, 0)
	add_child(tv80)
	_spawned.append(tv80)
	await _wait(30)
	_ok(not stock.panel().has_input(RetroTV.Source.RGB_DE9) and not stock.panel().has_input(RetroTV.Source.RGB_DIN)
			and stock.get_node_or_null("RgbDinIn") == null,
		"the stock set has no Commodore RGB input")
	_ok(tv.panel().video_port(RetroTV.Source.RGB_DIN) is Cbm1084RgbPort
			and tv80.panel().video_port(RetroTV.Source.RGB_DE9) is Cbm1080RgbPort
			and not tv.panel().has_input(RetroTV.Source.RGB_DE9),
		"the 1084S's LIN. RGB and the 1080's RGB INPUT are their own sockets")
	var src := StubSource.new()
	src.texture = ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGBA8))
	await _seat_stub(tv, RetroTV.Source.RGB_DIN, src)
	_check_eq(tv.current_source, RetroTV.Source.RGB_DIN, "the 1084S sits on LIN. RGB")
	_check_eq(tv.display().signal_kind(), TvSignal.Kind.RGB, "drawn as RGB")
	tv.panel()._connected_systems[RetroTV.Source.RGB_DIN] = null
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_1, src)
	_check_eq(tv.display().signal_kind(), TvSignal.Kind.COMPOSITE, "and on CVBS as composite")
	var src80 := StubSource.new()
	src80.texture = src.texture
	await _seat_stub(tv80, RetroTV.Source.RGB_DE9, src80)
	_check_eq(tv80.display().signal_kind(), TvSignal.Kind.RGB, "the 1080 on RGB INPUT drawn as RGB")


func _r_dterminal() -> void:
	var tv := _tv()
	var sys := await _wii()
	var d := tv.panel().video_port(RetroTV.Source.DTERMINAL)
	var lr := tv.audio_ports(RetroTV.Source.DTERMINAL)
	_ok(d is DTerminalPort and lr.size() == 2, "the stock set has a D-Terminal IN with its L and R")
	if not d is DTerminalPort or lr.size() != 2:
		return
	await _multi_lead(load("res://Scenes/Objects/system_models/wii/wii_dterminal_cable.tscn"), sys, [d, lr[0], lr[1]])
	_check_eq(_which_input(tv, sys), RetroTV.Source.DTERMINAL, "a Wii on its D-Terminal lead is filed on D-Terminal")
	tv.set_source(RetroTV.Source.DTERMINAL)
	_check_eq(tv.panel().selected_system(), sys, "and the set shows it")
	_check_eq(tv.display().signal_kind(), TvSignal.Kind.COMPONENT, "as component")
	_check_eq(tv.display().signal_chroma(), TvSignal.Chroma.FULL, "in full color: all three in one plug")
	var route: Dictionary = sys.audio_speakers()
	_ok(route.get("left") == 0 and route.get("right") == 1, "its sound on the phonos beside it, in stereo")


func _r_aerial_adaptors() -> void:
	for row: Array in [["res://Scenes/Objects/cables/balun_75_300.tscn", "RfTwinLeadIn", "the VHF terminals"],
			["res://Scenes/Objects/cables/f_to_iec_adapter.tscn", "RfIecIn", "the Belling-Lee socket"]]:
		var tv := _tv()
		var socket := tv.get_node_or_null(row[1]) as RcaPort
		_ok(socket != null, "the stock set's aerial has %s" % row[2])
		if socket == null:
			continue
		_check_eq(tv.panel().input_of_port(socket), RetroTV.Source.RF, "%s are the aerial input" % row[2])
		var adapter := (load(row[0]) as PackedScene).instantiate() as AvAdapter
		adapter.position = Vector3(_spawned.size() * 2.0, 1, -1.0)
		add_child(adapter)
		_spawned.append(adapter)
		await _wait(10)
		socket.pick_up_object(adapter.get_node("PlugA0") as RcaPlug)
		await _wait(10)
		var jack := adapter.find_child("FJack", true, false) as AdapterCoaxPort
		_check_eq(tv.panel().input_of_port(jack), RetroTV.Source.RF, "the adapter's F jack is the aerial input")
		var aerial := await _aerial(["2.1", "5.1"])
		await _seat_aerial(aerial, jack)
		_check_eq(tv.panel().aerial(), aerial, "an aerial through the adapter in %s is the set's" % row[2])
		socket.drop_object()
		await _wait(20)
		_ok(tv.panel().aerial() == null, "and pulling the adapter loses it")


func _variant_lead(path: String) -> Node3D:
	var lead := (load(path) as PackedScene).instantiate() as Node3D
	lead.position = Vector3(_spawned.size() * 2.0, 1, -1.0)
	add_child(lead)
	_spawned.append(lead)
	await _wait(10)
	return lead


func _r_variants() -> void:
	var tv := _tv()
	var tower := _tower()
	await _wait(60)
	var tv_dvi := tv.get_node("DviIn") as XRToolsSnapZone
	var card_dvi := tower.find_child("DviOut", true, false) as XRToolsSnapZone
	_check_eq(tv_dvi.snap_require, "dvi_i_plug", "the set's DVI IN is a DVI-I socket")
	_check_eq(card_dvi.snap_require, "dvi_d_plug", "the card's DVI OUT a DVI-D one")
	for row: Array in [["res://Scenes/Objects/cables/dvi_cable.tscn", "PlugB0", true, true, "DVI-D dual link"],
			["res://Scenes/Objects/cables/dvi_sl_cable.tscn", "PlugB0", true, true, "DVI-D single link"],
			["res://Scenes/Objects/cables/dvi_i_cable.tscn", "PlugB0", true, false, "DVI-I"],
			["res://Scenes/Objects/cables/dvi_a_vga_cable.tscn", "PlugB0", true, false, "DVI-A"]]:
		var plug := (await _variant_lead(row[0])).get_node(row[1]) as Node
		_check_eq(plug.is_in_group(tv_dvi.snap_require), row[2], "a %s plug fits a DVI-I socket: %s" % [row[4], row[2]])
		_check_eq(plug.is_in_group(card_dvi.snap_require), row[3], "and a DVI-D socket: %s" % row[3])
	var vga := await _variant_lead("res://Scenes/Objects/cables/dvi_a_vga_cable.tscn")
	(tower.find_child("VgaPort", true, false) as XRToolsSnapZone).pick_up_object(vga.get_node("PlugA0"))
	tv_dvi.pick_up_object(vga.get_node("PlugB0"))
	await _wait(35)
	_check_eq(_which_input(tv, tower), RetroTV.Source.DVI, "the card's VGA through a DVI-A lead is on the set's DVI")
	tv_dvi.drop_object()
	await _wait(20)
	var mdp := await _single_lead(load("res://Scenes/Objects/cables/mini_displayport_cable.tscn"), tower,
		"MiniDisplayPortOut", tv, "DisplayPortIn")
	_check_eq(_which_input(tv, tower), RetroTV.Source.DISPLAYPORT, "the card's Mini DP on its lead is on DisplayPort")
	tv.set_source(RetroTV.Source.DISPLAYPORT)
	_check_eq(AvSource.resolve(tower, false).audio_sink, tv, "with its sound")
	for row: Array in [["res://Scenes/Objects/cables/hdmi_mini_port.tscn", "res://Scenes/Objects/cables/hdmi_mini_cable.tscn", "HdmiMiniSocket"],
			["res://Scenes/Objects/cables/hdmi_micro_port.tscn", "res://Scenes/Objects/cables/hdmi_micro_cable.tscn", "HdmiMicroSocket"],
			["res://Scenes/Objects/cables/mini_displayport_port.tscn", "res://Scenes/Objects/cables/mini_displayport_cable.tscn", "MiniDisplayPortSocket"]]:
		var socket := (load(row[0]) as PackedScene).instantiate() as XRToolsSnapZone
		socket.position = Vector3(_spawned.size() * 2.0, 1.5, -1.0)
		add_child(socket)
		_spawned.append(socket)
		var lead := await _variant_lead(row[1])
		var plug := lead.get_node("PlugA0") as Node3D
		_ok(plug.is_in_group(socket.snap_require), "%s's lead fits it" % row[2])
		_ok(not (lead.get_node("PlugB0") as Node).is_in_group(socket.snap_require), "and its other end does not")
		socket.pick_up_object(plug)
		await _wait(6)
		var model := socket.find_child(row[2], true, false) as Node3D
		_ok(plug.global_basis.y.dot(model.global_basis.y) > 0.99 and plug.global_basis.z.dot(-model.global_basis.z) > 0.99,
			"%s's plug seats right way up and into it" % row[2])


## The USB leads (2026-11-29): USB-A at end A to each device end, and USB-C at both. Each device end fits
## its own socket and no other's and seats right way up and into it; end A is USB-A, which is what a
## console's USB socket takes (SystemPorts.accepts_usb_plug, system_tests usb/).
func _r_usb() -> void:
	var ports := {"usb_c": "res://Scenes/Objects/cables/usb_c_port.tscn",
		"usb_micro_b": "res://Scenes/Objects/cables/usb_micro_b_port.tscn",
		"usb_mini_b": "res://Scenes/Objects/cables/usb_mini_b_port.tscn"}
	var models := {"usb_c": "UsbCSocket", "usb_micro_b": "UsbMicroBSocket", "usb_mini_b": "UsbMiniBSocket"}
	for row: Array in [["usb_b_cable", "usb_a", "usb_b"], ["usb_micro_b_cable", "usb_a", "usb_micro_b"],
			["usb_mini_b_cable", "usb_a", "usb_mini_b"], ["usb_c_cable", "usb_a", "usb_c"],
			["usb_c_c_cable", "usb_c", "usb_c"]]:
		var lead := await _variant_lead("res://Scenes/Objects/cables/%s.tscn" % row[0])
		var a := lead.get_node("PlugA0") as Node3D
		var b := lead.get_node("PlugB0") as Node3D
		_check_eq(Connectors.of(a), row[1], "%s's end A is %s" % [row[0], row[1]])
		_check_eq(Connectors.of(b), row[2], "and its end B %s" % row[2])
		_ok(ScenePersistence.LEAD_SCENES.has(row[0]), "%s is a type a save can name" % row[0])
		for key: String in ports:
			var socket := (load(ports[key]) as PackedScene).instantiate() as XRToolsSnapZone
			socket.position = Vector3(_spawned.size() * 2.0, 1.5, -1.0)
			add_child(socket)
			_spawned.append(socket)
			_check_eq(b.is_in_group(socket.snap_require), key == row[2],
				"%s's end B fits a %s socket: %s" % [row[0], key, key == row[2]])
			_ok(not a.is_in_group(socket.snap_require) or key == row[1], "and its end A does not fit a %s one" % key)
			if key != row[2]:
				continue
			socket.pick_up_object(b)
			await _wait(6)
			var model := socket.find_child(models[key], true, false) as Node3D
			_ok(model != null and b.global_basis.y.dot(model.global_basis.y) > 0.99
				and b.global_basis.z.dot(-model.global_basis.z) > 0.99,
				"%s's %s plug seats right way up and into it" % [row[0], key])
			socket.drop_object()
			await _wait(6)


# ── optical/ ─────────────────────────────────────────────────────────────────
# TOSLINK: a console's DIGITAL OUT (OPTICAL) to the amplifier's OPTICAL IN. The
# amplifier hearing it is speaker_tests' amp/optical case.

func _t_registered() -> void:
	_check_eq(Connectors.label_of("toslink_plug"), "an optical (TOSLINK) plug", "the plug has its name")
	var lead := Connectors.game_lead("toslink_plug")
	_check_eq(str(lead.get("spawn", "")), "toslink_cable", "the game ships a lead for the socket")
	_check_eq(str(lead.get("label", "")), "Optical Audio Cable", "named for the card")
	_ok(not Connectors.is_room("toslink_plug"), "not a room socket, so a console's card offers the lead")
	_ok(ScenePersistence.LEAD_SCENES.has("toslink_cable"), "a save can name the lead")
	_ok(SpawnCatalog.game_lead_connectors().has("toslink_plug"), "its plug is one the game's leads have")
	_ok(SpawnCatalog.ELECTRONICS.any(func(row: Array) -> bool: return row[1] == "toslink_cable"),
		"and it is on the Electronics tab")


func _t_lead_seats() -> void:
	var lead := await _variant_lead(TOSLINK_CABLE.resource_path)
	var socket := TOSLINK_PORT.instantiate() as ToslinkPort
	socket.position = Vector3(_spawned.size() * 2.0, 1.5, -1.0)
	add_child(socket)
	_spawned.append(socket)
	var trs := TRS_CABLE.instantiate() as Node3D
	trs.position = Vector3(_spawned.size() * 2.0, 1.0, -1.0)
	add_child(trs)
	_spawned.append(trs)
	var trs_port := (load("res://Scenes/Objects/cables/trs_port.tscn") as PackedScene).instantiate() as XRToolsSnapZone
	trs_port.position = Vector3(_spawned.size() * 2.0, 1.5, -1.0)
	add_child(trs_port)
	_spawned.append(trs_port)
	await _wait(8)
	_check_eq(socket.snap_require, "toslink_plug", "the socket takes an optical plug")
	_check_eq(socket.channel, RcaPort.Channel.AUDIO_STEREO, "and carries both channels")
	var jack := socket.get_node_or_null("ToslinkJack") as Node3D
	_ok(jack != null and jack.get_node_or_null("Bezel") != null and jack.get_node_or_null("Mouth") != null,
		"it draws its bezel and mouth")
	for end: String in ["PlugA0", "PlugB0"]:
		var plug := lead.get_node(end) as RcaPlug
		_check_eq(Connectors.of(plug), "toslink_plug", "%s is an optical plug" % end)
		_ok(plug.is_in_group(socket.snap_require), "%s fits the optical socket" % end)
		_ok(not plug.is_in_group(trs_port.snap_require), "and not a 3.5 mm one")
		var cap := plug.find_child("DustCap", true, false) as Node3D
		_ok(cap != null and not cap.visible, "%s has its dust cap off" % end)
	_ok(not (trs.get_node("PlugB0") as Node).is_in_group(socket.snap_require),
		"a 3.5 mm plug does not fit the optical socket")
	var b := lead.get_node("PlugB0") as RcaPlug
	socket.pick_up_object(b)
	await _wait(6)
	_check_eq(socket.seated_plug(), b, "the plug seats")
	_ok(b.global_position.distance_to(socket.global_position) < 0.001, "its body face on the bezel")
	# The plug's flat side (+Y) with the socket's, its chamfered corners (-Y) on the mouth's.
	_ok(b.global_basis.y.dot(socket.global_basis.y) > 0.99, "the flat side up with the socket's")
	_ok(b.global_basis.z.dot(-socket.global_basis.z) > 0.99, "pointing into the socket")
	socket.drop_object()
	await _wait(4)


func _t_round_trip() -> void:
	var amp := SURROUND_AMP.instantiate() as SurroundAmp
	amp.freeze = true
	amp.position = Vector3(40.0, 0.0, 0.0)
	add_child(amp)
	_spawned.append(amp)
	var lead := TOSLINK_CABLE.instantiate() as Node3D
	lead.position = Vector3(40.0, 0.5, -0.8)
	add_child(lead)
	_spawned.append(lead)
	await _wait(10)
	var optical := amp.get_node("OpticalIn") as ToslinkPort
	_check_eq(optical.direction, RcaPort.Direction.IN, "OPTICAL IN is an input")
	optical.pick_up_object(lead.get_node("PlugB0") as RcaPlug)
	await _wait(6)
	_check_eq(optical.seated_plug(), lead.get_node("PlugB0"), "the lead is in OPTICAL IN")

	var persistence := ScenePersistence.new()
	var objects: Array = persistence._collect_objects(self)
	var entry := {}
	for o: Dictionary in objects:
		if str(o.get("kind", "")) == "toslink_cable":
			entry = o
	_ok(not entry.is_empty(), "the lead saves as a toslink_cable")
	_check_eq(ScenePersistence._objects_validation_error(objects), "", "and the save validates")

	await _teardown()
	await _wait(10)
	var spawned: Dictionary = persistence.instantiate_objects(self, objects)
	var amp2: SurroundAmp = null
	var lead2: CompositeCable = null
	for node: Variant in spawned.values():
		_spawned.append(node)
		if node is SurroundAmp:
			amp2 = node
		elif node is CompositeCable and (node as Node).scene_file_path == TOSLINK_CABLE.resource_path:
			lead2 = node
		for body: Node in (node as Node).find_children("*", "RigidBody3D", true, false) + [node]:
			if body is RigidBody3D:
				(body as RigidBody3D).freeze = true
	_ok(amp2 != null and lead2 != null, "an amplifier and an optical lead come back")
	if amp2 == null or lead2 == null:
		return
	await _wait(45)
	var seated := (amp2.get_node("OpticalIn") as ToslinkPort).seated_plug()
	_ok(seated != null and seated.get_parent() == lead2, "the lead is in OPTICAL IN again")
	var cap := lead2.get_node("PlugB0").find_child("DustCap", true, false) as Node3D
	_ok(cap != null and not cap.visible, "with its cap still off")


## A console with one hole in the back, and what the room does with it.
##
## The three cases below are one bug each. The machine used to wear the cabinet's
## generic phono row, whose derived AvLegend is 39.6 mm tall and hangs 28.8 mm BELOW
## the jacks -- so on a 45 mm case its bottom third went through the table. Fixing
## that by modelling the real rear is what these pin: one socket rather than three,
## a lead whose single shell still carries all three signals, and a plug group that
## keeps the two Nintendo multi-outs apart.
func _n64() -> Node3D:
	var sys := SYSTEM_SCENE.instantiate() as Node3D
	sys.systemid = "n64"
	sys.model_id = "nintendo_64"
	sys.freeze = true
	sys.position = Vector3(_spawned.size() * 3.0 + 2.0, 1, 0)
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	await _wait(60)
	return sys


func _r_n64_multi_out() -> void:
	var sys := await _n64()
	var multi := sys.find_child("AvMultiOut", true, false) as RcaPort
	_ok(multi != null, "an N64 builds a socket named AvMultiOut")
	if multi == null:
		return
	_ok(multi is MultiAvPort, "and it is a Multi Out socket")
	_check_eq(multi.connector, "n64_av_plug", "which takes the SNS-008 shell")
	_check_eq(multi.direction, RcaPort.Direction.OUT, "a console's A/V is an output")

	# ONE hole, and no phono row beside it. The old row is what the legend was
	# measured against, so a stray RcaPort here means the plate is back.
	var phonos := 0
	for node in sys.find_children("*", "RcaPort", true, false):
		if node != multi:
			phonos += 1
	_check_eq(phonos, 0, "and it is the only A/V socket on the machine")

	# The plate itself. AvLegend parents to the cabinet, so ask the cabinet.
	_ok(sys.find_child("AvLegend", true, false) == null,
		"no derived legend, so nothing hangs below the case")

	# Stereo is decided by the CHANNEL LIST, not by the number of holes -- the two
	# stopped being the same thing when the Wii arrived, and reading the sockets
	# instead is what once fed the left cord to both speakers.
	_ok(sys.av_is_stereo(), "one hole, still a stereo machine")


func _r_n64_lead() -> void:
	var tv := _tv()
	var sys := await _n64()
	var multi := sys.find_child("AvMultiOut", true, false) as RcaPort
	if multi == null:
		_skip("this build's N64 has no multi-out")
		return
	var ins := _input_ports(tv, RetroTV.Source.COMPOSITE_4)

	var lead := N64_AV_CABLE.instantiate() as Node3D
	lead.position = Vector3(1.0, 1, -0.5)
	add_child(lead)
	_spawned.append(lead)
	await _wait(20)
	# FOUR plugs for three cords: the console end is shared, so every cord enters
	# the same shell. Seat it once, then the three phonos at the set.
	multi.pick_up_object(lead.get_node("PlugA0") as RcaPlug)
	await _wait(6)
	for c in 3:
		(ins[c] as RcaPort).pick_up_object(lead.get_node("PlugB%d" % c) as RcaPlug)
		await _wait(6)
	await _wait(30)

	_check_eq(_which_input(tv, sys), RetroTV.Source.COMPOSITE_4,
		"the set files the console on the input its lead reaches")
	_ok(sys.connected_tv == tv, "and the console knows which set it feeds")
	# One socket carries all three, so its own channel is VIDEO: read that for every
	# cord and the white and red read "VIDEO in L, VIDEO in R" on a lead wired right
	# (a Super NES's, in the room). Each cord's signal is the socket's channel_for.
	_check_eq(Array(tv.panel().miswired(RetroTV.Source.COMPOSITE_4)), [],
		"a multi-out lead wired right is not called crossed")
	# The sound, read through the console's own accessor. All three signals came
	# down ONE shell, so a wrong cord map here would surface as a machine that is
	# seen and not heard, or heard on one side only.
	var route: Dictionary = sys.audio_speakers()
	_check_eq(route.get("left"), 0, "left channel lands on the left speaker")
	_check_eq(route.get("right"), 1, "right channel lands on the right speaker")


## The stand-in box on the Super NES card wears that console's own socket, the
## Multi Out it shares with the N64, rather than the phono row every other box
## wears, so the one lead the card offers is the Stereo AV Cable and it plays.
func _r_snes_box_multi_out() -> void:
	var tv := _tv()
	var sys := SYSTEM_SCENE.instantiate() as Node3D
	sys.systemid = "snes"
	sys.model_id = SystemModelRegistry.PLACEHOLDER_ID
	sys.freeze = true
	sys.position = Vector3(_spawned.size() * 3.0 + 2.0, 1, 0)
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	await _wait(60)
	_ok(not sys.get_model().brings_own_body(), "the console under test is the primitive box")
	var multi := sys.find_child("AvMultiOut", true, false) as RcaPort
	_ok(multi is MultiAvPort and multi.connector == "n64_av_plug",
		"it wears a Multi Out that takes the SNS-008")
	var phonos := 0
	for node in sys.find_children("*", "RcaPort", true, false):
		if node != multi:
			phonos += 1
	_check_eq(phonos, 0, "and no phono row beside it")
	if multi != null:
		var local := (sys as Node3D).to_local(multi.global_position)
		_ok(absf(local.z + 0.127) < 0.0005 and multi.global_basis.z.dot(-sys.global_basis.z) > 0.99
			and multi.global_basis.y.dot(sys.global_basis.y) > 0.99,
			"on the back panel, facing out of it, upright (%s)" % str(local))

	var labels: Array = []
	for item: Dictionary in SpawnCatalog.items_for("snes"):
		labels.append(str(item.get("label", "")))
	# An installed Super NES mod takes the box off the card; the lead stays.
	var boxed := SystemModelRegistry.rows_for("snes").is_empty()
	_ok(labels.has("Primitive System") == boxed and labels.count("Stereo AV Cable") == 1
		and not labels.has("Composite Cable"),
		"its card offers the Stereo AV Cable once and not the composite lead (%s)" % str(labels))
	if multi == null:
		return
	var ins := _input_ports(tv, RetroTV.Source.COMPOSITE_4)
	var lead := N64_AV_CABLE.instantiate() as Node3D
	lead.position = Vector3(1.0, 1, -0.5)
	add_child(lead)
	_spawned.append(lead)
	await _wait(20)
	multi.pick_up_object(lead.get_node("PlugA0") as RcaPlug)
	await _wait(6)
	for c in 3:
		(ins[c] as RcaPort).pick_up_object(lead.get_node("PlugB%d" % c) as RcaPlug)
		await _wait(6)
	await _wait(30)
	_check_eq(_which_input(tv, sys), RetroTV.Source.COMPOSITE_4,
		"the set files the box on the input its lead reaches")
	var route: Dictionary = sys.audio_speakers()
	_check_eq(route.get("left"), 0, "left channel lands on the left speaker")
	_check_eq(route.get("right"), 1, "right channel lands on the right speaker")


## The cord index is what tells the three apart inside one connector, and the two
## Nintendo multi-outs are the same SHELL with different pins -- a Wii lead in an
## N64 gives no picture on real hardware, which is why adapters are sold. So the
## room has to refuse it, and the only thing standing between the two is the group.
func _r_multi_out_keying() -> void:
	# The BUILT socket, not a bare new() -- snap_require is set in _ready from
	# `connector`, and it is the field the zone actually gates on. Comparing the two
	# functions instead would pass on a port that never wired its filter up.
	var sys := await _n64()
	var multi := sys.find_child("AvMultiOut", true, false) as XRToolsSnapZone
	_ok(multi != null, "the console's socket is a snap zone")
	if multi == null:
		return
	_check_eq(multi.snap_require, "n64_av_plug",
		"and it gates on the N64's group, which is what refuses a lead")

	# The two leads, as the room builds them. A plug joins its own group in _ready,
	# so group membership IS the fit. Do not reach for pick_up_object to test this:
	# it seats whatever it is handed and bypasses the gate entirely, which is why
	# this case exists separately from the one above.
	var ours := N64_AV_CABLE.instantiate() as Node3D
	var theirs := WII_AV_CABLE.instantiate() as Node3D
	add_child(ours)
	add_child(theirs)
	_spawned.append(ours)
	_spawned.append(theirs)
	await _wait(20)
	var our_plug := ours.get_node("PlugA0") as RcaPlug
	var their_plug := theirs.get_node("PlugA0") as RcaPlug

	_ok(our_plug.is_in_group(multi.snap_require), "the SNS-008 fits the N64")
	_ok(not their_plug.is_in_group(multi.snap_require),
		"and the RVL-009 does not, the way the real pinouts do not")
	_ok(their_plug.is_in_group("wii_av_plug"), "the RVL-009 still fits a Wii")
	_ok(not our_plug.is_in_group("wii_av_plug"), "and the SNS-008 does not")

	# Same cord map on both, because the SIGNALS are the same three -- it is the
	# pins they travel on that differ. Read off the base so a subclass that
	# reorders them is caught here rather than as crossed sound in a room.
	var wii_port := MultiAvPort.new()
	wii_port.connector = "wii_av_plug"
	for port: MultiAvPort in [multi as MultiAvPort, wii_port]:
		_check_eq(port.channel_for(0), RcaPort.Channel.VIDEO, "cord 0 is the picture")
		_check_eq(port.channel_for(1), RcaPort.Channel.AUDIO_L, "cord 1 is left")
		_check_eq(port.channel_for(2), RcaPort.Channel.AUDIO_R, "cord 2 is right")
		# A lead with more cords than the connector has signals is a scene mistake.
		# Carrying the picture is easier to see than crashing the room.
		# Cords 3 and 4 are a component lead's Pb and Pr (MultiAvPort.CORD_CHANNELS).
		_check_eq(port.channel_for(3), RcaPort.Channel.VIDEO_PB, "cord 3 is Pb")
		_check_eq(port.channel_for(4), RcaPort.Channel.VIDEO_PR, "cord 4 is Pr")
		# Cords 5 and 6 are luma and chroma (Commodore's monitor cable, the Y/C adapter).
		_check_eq(port.channel_for(5), RcaPort.Channel.VIDEO_Y, "cord 5 is luma")
		_check_eq(port.channel_for(6), RcaPort.Channel.VIDEO_C, "cord 6 is chroma")
		_check_eq(port.channel_for(7), RcaPort.Channel.VIDEO, "out of range is the picture")
		_check_eq(port.channel_for(-1), RcaPort.Channel.VIDEO, "and so is below range")
	wii_port.free()


## The Genesis Model 2. It wore a captive lead until its A/V cable became a loose
## object: a 9-pin mini-DIN at the console and three phonos at the set.
func _genesis() -> Node3D:
	var sys := SYSTEM_SCENE.instantiate() as Node3D
	sys.systemid = "genesis"
	sys.model_id = "genesis"
	sys.freeze = true
	sys.position = Vector3(_spawned.size() * 3.0 + 2.0, 1, 0)
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	await _wait(60)
	return sys


## A handheld with video out switched on wears a lead that hangs off the room,
## not the machine. Binning the handheld left that lead lying where it was, its
## plug still in the set.
func _r_handheld_lead_deleted() -> void:
	var tv := _tv()
	var gba := SYSTEM_SCENE.instantiate() as RetroSystem
	gba.systemid = "gba"
	gba.freeze = true
	gba.force_video_out(true)
	gba.position = Vector3(_spawned.size() * 3.0 + 2.0, 1, 0)
	add_child(gba)
	gba.add_to_group("spawned")
	_spawned.append(gba)
	await _wait(60)
	var cable := gba.video_channels()[0].cable as Node3D
	var plug := gba.video_channels()[0].plug as CablePlug
	_ok(cable != null and cable.is_inside_tree() and cable.visible,
		"a handheld with video out on wears its lead")
	if cable == null or plug == null:
		return
	var port: RcaPort = _input_ports(tv, RetroTV.Source.COMPOSITE_4)[0]
	port.pick_up_object(plug)
	await _wait(35)
	_ok(port.picked_up_object == plug, "its picture plug seats in the set")

	Trash.delete_with_dependents(gba)
	# Polled, not a fixed timer: the shrink-and-free takes what it takes.
	var gone := func() -> bool:
		return not (is_instance_valid(gba) or is_instance_valid(cable)
			or is_instance_valid(port.picked_up_object))
	await _wait_until(gone)
	_ok(not is_instance_valid(gba), "the handheld is deleted")
	_ok(not is_instance_valid(cable), "and its video-out lead goes with it")
	_ok(not is_instance_valid(port.picked_up_object), "and the set's socket is empty again")


func _r_genesis_socket() -> void:
	var sys := await _genesis()
	var multi := sys.find_child("AvMultiOut", true, false) as RcaPort
	_ok(multi != null, "a Genesis builds a socket named AvMultiOut")
	if multi == null:
		return
	_ok(multi is MultiAvPort, "and it is a one-hole A/V socket")
	_check_eq(multi.connector, "genesis_av_plug", "which takes the mini-DIN lead")
	_check_eq(multi.direction, RcaPort.Direction.OUT, "a console's A/V is an output")
	var phonos := 0
	for node in sys.find_children("*", "RcaPort", true, false):
		if node != multi:
			phonos += 1
	_check_eq(phonos, 0, "and it is the only A/V socket on the machine")
	_ok(sys.av_is_stereo(), "one hole, still a stereo machine")

	# NOT a captive lead any more. A machine with sockets builds no cable of its own;
	# before this change the Genesis spawned wearing one, permanently attached.
	_ok(sys.video_channels()[0].plug == null, "and it spawns with no captive lead")

	# On the REAR panel, facing out of it. The socket takes its plug along its own
	# +Z, so +Z in the console's frame must point out of the back (-Z); a socket
	# facing +Z would seat the plug backwards inside the case. By sign, not by eye.
	var local := (sys.global_transform.affine_inverse() * multi.global_transform)
	_ok(local.origin.z < -0.10, "the socket is on the rear panel (z %.4f)" % local.origin.z)
	_ok(local.basis.z.z < -0.9, "and faces out of it (+Z %s)" % local.basis.z)


func _r_genesis_lead() -> void:
	var tv := _tv()
	var sys := await _genesis()
	var multi := sys.find_child("AvMultiOut", true, false) as RcaPort
	if multi == null:
		_ok(false, "the Genesis has an A/V socket to seat the lead in")
		return
	var ins := _input_ports(tv, RetroTV.Source.COMPOSITE_4)

	var lead := GENESIS_AV_CABLE.instantiate() as Node3D
	lead.position = Vector3(1.0, 1, -0.5)
	add_child(lead)
	_spawned.append(lead)
	await _wait(20)
	multi.pick_up_object(lead.get_node("PlugA0") as RcaPlug)
	await _wait(6)
	for c in 3:
		(ins[c] as RcaPort).pick_up_object(lead.get_node("PlugB%d" % c) as RcaPlug)
		await _wait(6)
	await _wait(30)

	_check_eq(_which_input(tv, sys), RetroTV.Source.COMPOSITE_4,
		"the set files the Genesis on the input its lead reaches")
	_ok(sys.connected_tv == tv, "and the console knows which set it feeds")
	var route: Dictionary = sys.audio_speakers()
	_check_eq(route.get("left"), 0, "left channel lands on the left speaker")
	_check_eq(route.get("right"), 1, "right channel lands on the right speaker")


## Group membership IS the fit (a plug joins its group in _ready, the socket gates on
## snap_require). pick_up_object bypasses the gate, so this is asked of the groups.
func _r_genesis_keying() -> void:
	var sys := await _genesis()
	var multi := sys.find_child("AvMultiOut", true, false) as XRToolsSnapZone
	_ok(multi != null, "the Genesis's socket is a snap zone")
	if multi == null:
		return
	_check_eq(multi.snap_require, "genesis_av_plug",
		"and it gates on the Genesis's group")
	var ours := GENESIS_AV_CABLE.instantiate() as Node3D
	var theirs := N64_AV_CABLE.instantiate() as Node3D
	add_child(ours)
	add_child(theirs)
	_spawned.append(ours)
	_spawned.append(theirs)
	await _wait(20)
	var our_plug := ours.get_node("PlugA0") as RcaPlug
	var their_plug := theirs.get_node("PlugA0") as RcaPlug
	_ok(our_plug.is_in_group(multi.snap_require), "the Genesis lead fits the Genesis")
	_ok(not their_plug.is_in_group(multi.snap_require), "and an N64 lead does not")
	_ok(not our_plug.is_in_group("n64_av_plug"), "nor does the Genesis lead fit an N64")
	# The far end is ordinary phonos: yellow, white and red into any set's sockets.
	for c in 3:
		var phono := ours.get_node("PlugB%d" % c) as RcaPlug
		_ok(phono.is_in_group("composite_plug"), "far plug %d is a plain phono" % c)


## A 32X standing beside the Genesis: what its sockets carry is decided by the cords,
## not by whether it is seated in the cartridge slot.
func _x32(near: Node3D) -> RetroExpansion:
	var unit := EXPANSION_SCENE.instantiate() as RetroExpansion
	unit.expansion_id = "sega_32x"
	unit.freeze = true
	unit.position = near.position + Vector3(0.0, 0.2, 0.0)
	add_child(unit)
	unit.add_to_group("spawned")
	_spawned.append(unit)
	await _wait(10)
	return unit


func _r_32x_sockets() -> void:
	var md := await _genesis()
	var unit := await _x32(md)
	var a_in := unit.av_through_in()
	var a_out := unit.av_through_out()
	_ok(a_in != null and a_out != null, "a 32X builds an A/V IN and an A/V OUT")
	if a_in == null or a_out == null:
		return
	_ok(a_in is MultiAvPort and a_out is MultiAvPort, "both the one-hole mini-DIN socket")
	_check_eq(a_in.connector, "genesis_av_plug", "the A/V IN takes the Genesis's mini-DIN")
	_check_eq(a_out.connector, "genesis_av_plug", "and so does the A/V OUT")
	_check_eq(a_in.direction, RcaPort.Direction.IN, "the A/V IN is an input")
	_check_eq(a_out.direction, RcaPort.Direction.OUT, "and the A/V OUT an output")
	_ok(a_in.get_device() == unit and a_out.get_device() == unit, "both belong to the 32X")
	_ok(AvGraph.is_through(unit), "so the 32X is a pass-through")
	# On the rear panel, facing out of it, and turned exactly as the Genesis's own A/V
	# OUT is, so the same plug stands upright in all three. By sign, not by eye.
	var multi := md.find_child("AvMultiOut", true, false) as Node3D
	var console_basis := (md.global_transform.affine_inverse() * multi.global_transform).basis
	for port: RcaPort in [a_in, a_out]:
		var local := unit.global_transform.affine_inverse() * port.global_transform
		_ok(local.origin.z < -0.045, "%s is on the rear panel (z %.4f)" % [port.name, local.origin.z])
		_ok(local.basis.z.z < -0.99, "%s faces out of it (+Z %s)" % [port.name, local.basis.z])
		_ok(local.basis.is_equal_approx(console_basis),
			"%s is turned as the Genesis's A/V OUT is (%s vs %s)" % [port.name, local.basis, console_basis])
	# Where the scanned shell has them: RetroXR-models' MINIDIN centres on the socket face.
	var shell := unit.get_node_or_null("Shell") as Node3D
	if shell != null:
		var want := shell.transform * Vector3(-0.0018, 0.0313, -0.05246)
		_ok(a_in.position.distance_to(want) < 0.0005, "the A/V IN is in the shell's socket",
			"%s vs %s" % [a_in.position, want])
	_ok(a_out.position.x - a_in.position.x > 0.018 and absf(a_out.position.y - a_in.position.y) < 0.0005,
		"the A/V OUT is 19 mm along +X from it, at the same height",
		"%s / %s" % [a_in.position, a_out.position])


func _r_32x_keying() -> void:
	var md := await _genesis()
	var unit := await _x32(md)
	var multi := md.find_child("AvMultiOut", true, false) as XRToolsSnapZone
	var link := VIDEO_LINK_CABLE.instantiate() as Node3D
	link.position = md.position + Vector3(0.0, 0.3, -0.3)
	add_child(link)
	_spawned.append(link)
	await _wait(20)
	_check_eq((link as CompositeCable).cord_count(), 1, "the Video Link Cable is one cord")
	for end: String in ["PlugA0", "PlugB0"]:
		var plug := link.get_node(end) as RcaPlug
		for zone: XRToolsSnapZone in [multi, unit.av_through_in(), unit.av_through_out()]:
			_ok(zone != null and plug.is_in_group(zone.snap_require),
				"its %s fits %s" % [end, zone.name if zone != null else "<missing>"])
		_ok(not plug.is_in_group("composite_plug") and not plug.is_in_group("n64_av_plug"),
			"and %s is no phono and no Nintendo plug" % end)


## The whole hookup, in every order a player might make it: the set's lead on the
## 32X's A/V OUT first (a control: with no Video Link Cable nothing reaches the set),
## then the Video Link Cable; each pulled and put back. The set's lead never touches
## the console, so the console hears of it only through the 32X (ExpansionAv).
func _r_32x_through() -> void:
	var tv := _tv()
	var md := await _genesis()
	var unit := await _x32(md)
	var multi := md.find_child("AvMultiOut", true, false) as RcaPort
	var a_in := unit.av_through_in()
	var a_out := unit.av_through_out()
	if multi == null or a_in == null or a_out == null:
		_ok(false, "the Genesis and the 32X have their sockets")
		return
	var ins := _input_ports(tv, RetroTV.Source.COMPOSITE_4)
	var lead := GENESIS_AV_CABLE.instantiate() as Node3D
	lead.position = unit.position + Vector3(0.5, 0, -0.5)
	add_child(lead)
	_spawned.append(lead)
	await _wait(20)
	a_out.pick_up_object(lead.get_node("PlugA0") as RcaPlug)
	await _wait(6)
	for c in 3:
		(ins[c] as RcaPort).pick_up_object(lead.get_node("PlugB%d" % c) as RcaPlug)
		await _wait(6)
	await _wait(30)
	_check_eq(_which_input(tv, md), -1, "control: the set's lead on the 32X alone brings no Genesis")
	_ok(md.connected_tv != tv, "control: and the console feeds no set")

	var link := VIDEO_LINK_CABLE.instantiate() as Node3D
	link.position = md.position + Vector3(0.0, 0.3, -0.3)
	add_child(link)
	_spawned.append(link)
	await _wait(20)
	multi.pick_up_object(link.get_node("PlugA0") as RcaPlug)
	await _wait(6)
	a_in.pick_up_object(link.get_node("PlugB0") as RcaPlug)
	await _wait(30)
	_check_eq(_which_input(tv, md), RetroTV.Source.COMPOSITE_4,
		"the Video Link Cable in: the set files the Genesis on the input the 32X's lead reaches")
	_ok(md.connected_tv == tv, "and the console feeds that set")
	var route: Dictionary = md.audio_speakers()
	_check_eq(route.get("left"), 0, "its left channel lands on the left speaker")
	_check_eq(route.get("right"), 1, "and its right on the right")
	# Saved and sent against the 32X, by the socket's name.
	var seat_b := {}
	for seat: Dictionary in (link as CompositeCable).seating():
		if int(seat["end"]) == 1:
			seat_b = seat
	_ok(seat_b.get("device") == unit and str(seat_b.get("port", "")) == ExpansionAv.IN_NAME,
		"a save names the 32X's AvIn", str(seat_b))
	_ok(CompositeCable.port_named(unit, ExpansionAv.IN_NAME) == a_in, "and the name finds the socket again")

	await _unplug(lead.get_node("PlugA0") as RcaPlug)
	_check_eq(_which_input(tv, md), -1, "the set's lead out of the 32X's A/V OUT: the Genesis leaves the set")
	_ok(md.connected_tv != tv, "and the console knows it feeds no set")
	a_out.pick_up_object(lead.get_node("PlugA0") as RcaPlug)
	await _wait(30)
	_check_eq(_which_input(tv, md), RetroTV.Source.COMPOSITE_4, "back in the A/V OUT: the Genesis is back")

	await _unplug(link.get_node("PlugA0") as RcaPlug)
	_check_eq(_which_input(tv, md), -1, "the Video Link Cable out of the console: the set loses it again")
	multi.pick_up_object(link.get_node("PlugA0") as RcaPlug)
	await _wait(30)
	_check_eq(_which_input(tv, md), RetroTV.Source.COMPOSITE_4, "and back in, back again")


## The 32X lays its picture over the console's from its own supply: with power
## simulation on, a wall outlet in the room and no adapter in the 32X, its A/V OUT
## is dead. Switching the option back off brings the picture back with no cord moved.
func _r_32x_unpowered() -> void:
	var tv := _tv()
	var md := await _genesis()
	var unit := await _x32(md)
	var multi := md.find_child("AvMultiOut", true, false) as RcaPort
	var ins := _input_ports(tv, RetroTV.Source.COMPOSITE_4)
	var lead := GENESIS_AV_CABLE.instantiate() as Node3D
	var link := VIDEO_LINK_CABLE.instantiate() as Node3D
	lead.position = unit.position + Vector3(0.5, 0, -0.5)
	link.position = md.position + Vector3(0.0, 0.3, -0.3)
	add_child(lead)
	add_child(link)
	_spawned.append(lead)
	_spawned.append(link)
	await _wait(20)
	multi.pick_up_object(link.get_node("PlugA0") as RcaPlug)
	unit.av_through_in().pick_up_object(link.get_node("PlugB0") as RcaPlug)
	await _wait(6)
	unit.av_through_out().pick_up_object(lead.get_node("PlugA0") as RcaPlug)
	for c in 3:
		(ins[c] as RcaPort).pick_up_object(lead.get_node("PlugB%d" % c) as RcaPlug)
		await _wait(6)
	await _wait(30)
	_check_eq(_which_input(tv, md), RetroTV.Source.COMPOSITE_4,
		"wired up with power simulation off: the picture passes")

	var sim := AppPrefs.power_simulation
	var outlet := OUTLET.instantiate() as Node3D
	outlet.position = md.position + Vector3(0.0, 0.3, -1.0)
	add_child(outlet)
	_spawned.append(outlet)
	AppPrefs.power_simulation = true
	MainsPower.changed(get_tree())
	await _wait(10)
	_ok(not unit.av_passes(), "power simulation on, an outlet in the room, no adapter in the 32X: it passes nothing")
	_check_eq(_which_input(tv, md), -1, "and the set loses the Genesis")
	AppPrefs.power_simulation = sim
	MainsPower.changed(get_tree())
	await _wait(10)
	_ok(unit.av_passes(), "power simulation off again: the 32X passes")
	_check_eq(_which_input(tv, md), RetroTV.Source.COMPOSITE_4, "and the Genesis is back on the set")


## The box that stands in for a Genesis when its shell is not there wore a phono row,
## which took neither the console's own A/V Cable nor the 32X's Video Link Cable. It
## wears the Model 2's mini-DIN now, with the socket drawn (the box moulds none), and the
## whole 32X hookup runs through it.
func _r_genesis_box_minidin() -> void:
	var tv := _tv()
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = "genesis"
	sys.model_id = SystemModelRegistry.PLACEHOLDER_ID
	sys.freeze = true
	sys.position = Vector3(_spawned.size() * 3.0 + 2.0, 1, 0)
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	await _wait(60)
	_ok(not sys.get_model().brings_own_body(), "the console under test is the primitive box")
	var multi := sys.find_child("AvMultiOut", true, false) as RcaPort
	_ok(multi is MultiAvPort and multi.connector == "genesis_av_plug",
		"it wears the Genesis's mini-DIN, which takes the A/V Cable")
	var phonos := 0
	for node in sys.find_children("*", "RcaPort", true, false):
		if node != multi:
			phonos += 1
	_check_eq(phonos, 0, "and no phono row beside it")
	if multi == null:
		return
	var local := sys.global_transform.affine_inverse() * multi.global_transform
	_ok(absf(local.origin.z + 0.1255) < 0.0005 and local.basis.z.z < -0.99,
		"on the back panel, facing out of it (%s)" % str(local.origin))
	_ok(local.basis.is_equal_approx(Basis(Vector3.RIGHT, PI)),
		"turned as the Genesis's own socket is, so the plug stands upright (%s)" % str(local.basis))
	var jack := multi.get_node_or_null("PanelJack") as Node3D
	_ok(jack != null and jack.is_visible_in_tree(), "and the socket is drawn: the box moulds none")

	# The whole hookup through it: box -> Video Link Cable -> 32X -> A/V Cable -> set.
	var unit := await _x32(sys)
	var link := VIDEO_LINK_CABLE.instantiate() as Node3D
	var lead := GENESIS_AV_CABLE.instantiate() as Node3D
	link.position = sys.position + Vector3(0.0, 0.3, -0.3)
	lead.position = unit.position + Vector3(0.5, 0, -0.5)
	add_child(link)
	add_child(lead)
	_spawned.append(link)
	_spawned.append(lead)
	await _wait(20)
	var ins := _input_ports(tv, RetroTV.Source.COMPOSITE_4)
	unit.av_through_out().pick_up_object(lead.get_node("PlugA0") as RcaPlug)
	for c in 3:
		(ins[c] as RcaPort).pick_up_object(lead.get_node("PlugB%d" % c) as RcaPlug)
		await _wait(6)
	multi.pick_up_object(link.get_node("PlugA0") as RcaPlug)
	await _wait(6)
	unit.av_through_in().pick_up_object(link.get_node("PlugB0") as RcaPlug)
	await _wait(30)
	_check_eq(_which_input(tv, sys), RetroTV.Source.COMPOSITE_4,
		"the box reaches the set through the 32X's A/V OUT")
	# And the A/V Cable straight from the box, the 32X's lead moved over to it.
	await _unplug(link.get_node("PlugA0") as RcaPlug)
	_check_eq(_which_input(tv, sys), -1, "its Video Link Cable pulled, the set loses it")
	await _unplug(lead.get_node("PlugA0") as RcaPlug)
	multi.pick_up_object(lead.get_node("PlugA0") as RcaPlug)
	await _wait(30)
	_check_eq(_which_input(tv, sys), RetroTV.Source.COMPOSITE_4, "and the A/V Cable in the box itself reaches it")


## The drawn jack is for a surface that moulds none. The Genesis's shell and the 32X's
## scanned one mould their own, so there it must stay hidden (a second socket drawn over
## a moulded one z-fights it) -- and a 32X wearing its plain box draws both of its own.
func _r_minidin_jack_drawn_only_on_a_bare_face() -> void:
	var md := await _genesis()
	var unit := await _x32(md)
	var multi := md.find_child("AvMultiOut", true, false) as Node3D
	var shelled: Array[Node3D] = [multi, unit.av_through_in(), unit.av_through_out()]
	for port: Node3D in shelled:
		var jack: Node3D = null
		if port != null:
			jack = port.get_node_or_null("PanelJack") as Node3D
		_ok(jack != null and not jack.visible,
			"%s: a moulded socket draws no second jack" % (port.name if port != null else "<missing>"))
	# The 32X with no shell to wear (a checkout without the GLB): its box's back panel.
	var shell := unit.get_node_or_null("Shell") as Node3D
	if shell == null:
		_skip("the 32X has no shell here; the box fallback is all there is")
		return
	shell.name = "ShellAway"
	var port := (load(ExpansionCatalog.av_socket_of("sega_32x")) as PackedScene).instantiate() as MultiAvPort
	port.input = true
	unit.add_child(port)
	var where := ExpansionAv.place(unit, port, "av_in")
	shell.name = "Shell"
	_ok(where.contains("box"), "with no shell the socket goes on the box (%s)" % where)
	var s := unit.size()
	_ok(absf(port.position.z - (-s.z * 0.5 - ExpansionAv.BOX_PROUD)) < 0.0001 and port.transform.basis.z.z < -0.99,
		"0.5 mm off the box's back face, facing out (%s)" % str(port.position))
	var jack := port.get_node_or_null("PanelJack") as Node3D
	_ok(jack != null and jack.visible, "and the box's socket is drawn")
	port.queue_free()


## The model molds every jack at every distance. The set's own stood in the same places, twenty more meshes that
## nobody could tell from it, on the screen whenever the set was.
func _d_molded_jacks() -> void:
	for cabinet in ["crt_plain", "retroxr_crt", "retroxr_crt27"]:
		var tv := TV_SCENE.instantiate() as RetroTV
		tv.tv_model = cabinet
		tv.freeze = true
		tv.position = Vector3(_spawned.size() * 3.0, 1, 0)
		add_child(tv)
		_spawned.append(tv)
		await _wait(5)
		var sockets := 0
		var drawn: Array[String] = []
		for port: Node in tv.find_children("*", "RcaPort", true, false):
			if not (port as Node3D).is_visible_in_tree():
				continue
			sockets += 1
			for jack in ["RcaJack", "CoaxJack", "VgaJack"]:
				var mesh := port.get_node_or_null(jack) as Node3D
				if mesh != null and mesh.is_visible_in_tree():
					drawn.append("%s/%s" % [port.name, jack])
		if cabinet == "crt_plain":
			_ok(not drawn.is_empty(), "a cabinet with no jacks of its own has them drawn")
		else:
			_ok(sockets >= 15 and drawn.is_empty(), "%s: %d sockets, none drawing a second jack %s" % [cabinet, sockets, drawn])


func _d_power_fit() -> void:
	for cabinet in ["", "crt_plain", "retroxr_crt", "retroxr_crt27"]:
		var tv := TV_SCENE.instantiate() as RetroTV
		tv.tv_model = cabinet
		tv.freeze = true
		add_child(tv)
		_spawned.append(tv)
		var fitted := tv.screen_mesh().scale
		tv.set_power(false)
		_ok(tv.screen_mesh().scale.is_equal_approx(fitted), "%s: off keeps the fitted tube" % cabinet)
		tv.set_power(true)
		_ok(tv.screen_mesh().scale.is_equal_approx(fitted * Vector3(1, 0.02, 1)),
			"%s: the startup line keeps the fitted width and depth" % cabinet)
		await get_tree().create_timer(0.5).timeout
		_ok(tv.screen_mesh().scale.is_equal_approx(fitted), "%s: startup restores the fitted tube" % cabinet)
		tv.set_power(false)
		tv.set_power(true)
		await get_tree().create_timer(0.15).timeout
		tv.set_power(false)
		_ok(tv.screen_mesh().scale.is_equal_approx(fitted), "%s: interrupted startup restores the fitted tube" % cabinet)


## The 27-inch set (RetroXRCrt27Shell) against its model's contract. Its back tapers for the corner stand, whose top
## is 650 mm less the depth either side of the middle: a body box past that stands in the room's wall.
func _d_crt27() -> void:
	var tv := TV_SCENE.instantiate() as RetroTV
	tv.tv_model = "retroxr_crt27"
	tv.freeze = true
	add_child(tv)
	_spawned.append(tv)
	await _wait(20)
	var contract: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
		"res://imported-assets/appliances/crt_tv_27/tv_contract.json"))
	var live: Array[String] = []
	for out: RcaPort in tv.panel().speaker_outs():
		if out.enabled and out.visible:
			live.append(String(out.name))
	_check_eq(live, ["SpeakerOutL", "SpeakerOutR"] as Array[String], "only the front pair of speaker outputs is live")
	_check_eq(tv.audio().audio_out_options(), [RetroTV.AudioOut.TV_SPEAKERS, RetroTV.AudioOut.STEREO] as Array[int],
		"so AUDIO OUTPUT offers no SURROUND")
	_ok(tv.vga_port() == null, "no VGA input")
	for port_name: String in contract["ports"]:
		var at: Array = contract["ports"][port_name]["mouth"]
		var port := tv.get_node_or_null(port_name) as Node3D
		_ok(port != null and port.position.distance_to(Vector3(at[0], at[1], at[2])) < 0.001, "%s on its jack" % port_name)
	_check_eq(RetroXRCrt27Shell.SOLID.size(), (contract["solid"] as Array).size(), "a box per step of the back")
	for i in RetroXRCrt27Shell.SOLID.size():
		var c: Dictionary = contract["solid"][i]
		var want := AABB(Vector3(c["position"][0], c["position"][1], c["position"][2]),
			Vector3(c["size"][0], c["size"][1], c["size"][2]))
		_ok(RetroXRCrt27Shell.SOLID[i].is_equal_approx(want), "collision box %d is the contract's" % i)
	var boxes := 0
	for node in tv.get_children():
		var shape := node as CollisionShape3D
		if shape == null or shape.disabled or not shape.shape is BoxShape3D:
			continue
		boxes += 1
		var box := shape.transform * AABB(-(shape.shape as BoxShape3D).size * 0.5, (shape.shape as BoxShape3D).size)
		var behind := 0.25 - box.position.z         # how far its back stands behind the set's front
		if box.position.z < 0.0:
			_ok(maxf(-box.position.x, box.end.x) <= 0.65 - behind + 0.0005, "%s clears the corner's walls" % shape.name)
	_ok(boxes >= RetroXRCrt27Shell.SOLID.size(), "the body is every one of them (%d)" % boxes)


func _d_monitor_default() -> void:
	var tv := TV_SCENE.instantiate() as RetroTV
	tv.tv_model = "crt_plain"
	tv.freeze = true
	add_child(tv)
	tv.add_to_group("spawned")
	_spawned.append(tv)
	await _wait(40)
	# The tuner is available on every set, so picking the first available input in
	# enum order would sit a monitor on a channel list rather than on its one socket.
	_check_eq(tv.current_source, RetroTV.Source.VGA, "a monitor starts on its DE-15")
	_ok(not tv._source_available(RetroTV.Source.COMPOSITE_1),
		"and does not offer a phono input it has no socket for")
	_ok(tv.get_node_or_null("TubeCollar") != null,
		"the retained primitive monitor keeps the physical tube collar")


func _d_legacy_tv_models() -> void:
	var old_tv := TV_SCENE.instantiate() as RetroTV
	old_tv.tv_model = "crt_90s"
	old_tv.freeze = true
	add_child(old_tv)
	_spawned.append(old_tv)
	var old_monitor := TV_SCENE.instantiate() as RetroTV
	old_monitor.tv_model = "crt_monitor"
	old_monitor.freeze = true
	old_monitor.position = Vector3(3.0, 1.0, 0.0)
	add_child(old_monitor)
	_spawned.append(old_monitor)
	await _wait(40)
	_check_eq(old_tv.tv_model, "", "the removed television migrates to the stock body")
	_ok(old_tv.shell() == null and old_tv.get_node("TVBody").visible,
		"the migrated television retains stock primitive geometry")
	_check_eq(old_monitor.tv_model, "crt_plain",
		"the removed VGA monitor migrates to the primitive monitor")
	_ok(old_monitor.shell() != null and old_monitor.vga_port().enabled,
		"the migrated monitor retains its VGA connector")


# ── Wiring: a machine with more than one output ───────────────────────────────
#
# The PC tower wears three: a DE-15, a phono row, and a 3.5 mm line out. Every case
# here is a combination a player can make in ten seconds, and the ones marked were
# all broken at once — the machine resolved ONE picture sink (first cord in cable
# order) and told ONE sink about itself (the SOUND one, if any lead carried sound).
# Being told is what lets a set show a machine, so plugging in a speaker lead took
# the picture off the monitor.


func _monitor() -> RetroTV:
	var tv := TV_SCENE.instantiate() as RetroTV
	tv.tv_model = "crt_plain"      # a DE-15 and no phono row at all
	tv.freeze = true
	tv.position = Vector3(0, 1, 0)
	add_child(tv)
	tv.add_to_group("spawned")
	_spawned.append(tv)
	return tv


func _tower() -> Node3D:
	var sys := SYSTEM_SCENE.instantiate() as Node3D
	sys.systemid = "dos"
	sys.model_id = "pc_tower"
	sys.freeze = true
	sys.position = Vector3(3.0, 1, 0)
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	return sys


func _speakers() -> Node3D:
	var sp := SPEAKERS.instantiate() as Node3D
	sp.position = Vector3(6.0, 1, 0)
	add_child(sp)
	sp.add_to_group("spawned")
	_spawned.append(sp)
	return sp


## Seat a one-cord lead (VGA or TRS) between two named sockets.
func _single_lead(scene: PackedScene, from: Node3D, from_port: String,
		to: Node3D, to_port: String) -> Node3D:
	var lead := scene.instantiate() as Node3D
	lead.position = Vector3(_spawned.size() * 2.0, 1, -1.0)
	add_child(lead)
	_spawned.append(lead)
	await _wait(20)
	var a := from.find_child(from_port, true, false) as XRToolsSnapZone
	var b := to.find_child(to_port, true, false) as XRToolsSnapZone
	_ok(a != null and b != null, "sockets %s / %s exist" % [from_port, to_port])
	if a != null and b != null:
		a.pick_up_object(lead.get_node("PlugA0"))
		b.pick_up_object(lead.get_node("PlugB0"))
	await _wait(35)
	return lead


func _w_vga_only() -> void:
	var mon := _monitor()
	var tower := _tower()
	await _wait(60)
	await _single_lead(VGA_CABLE, tower, "VgaPort", mon, "VgaPort")
	_check_eq(_which_input(mon, tower), RetroTV.Source.VGA, "the monitor has the tower")


func _w_composite_only() -> void:
	var tv := _tv()
	var tower := _tower()
	await _wait(60)
	var ins := _input_ports(tv, RetroTV.Source.COMPOSITE_1)
	await _lead([[0, _out_ports(tower)[0], ins[0]]])
	_check_eq(_which_input(tv, tower), RetroTV.Source.COMPOSITE_1, "the set has the tower")


func _w_both_video() -> void:
	var mon := _monitor()
	var tv := _tv()
	var tower := _tower()
	await _wait(60)
	await _single_lead(VGA_CABLE, tower, "VgaPort", mon, "VgaPort")
	await _lead([[0, _out_ports(tower)[0], _input_ports(tv, RetroTV.Source.COMPOSITE_1)[0]]])
	# BOTH, not whichever cord the walk happened to reach first. A machine cabled to
	# two displays feeds two displays; that is what the wiring says.
	_check_eq(_which_input(mon, tower), RetroTV.Source.VGA, "the monitor still has it")
	_check_eq(_which_input(tv, tower), RetroTV.Source.COMPOSITE_1, "and so does the set")


func _w_trs_speakers() -> void:
	var mon := _monitor()
	var tower := _tower()
	var speakers := _speakers()
	await _wait(60)
	await _single_lead(VGA_CABLE, tower, "VgaPort", mon, "VgaPort")
	_check_eq(_which_input(mon, tower), RetroTV.Source.VGA, "picture first")
	# The 3.5 mm lead to a pair of speakers: sound leaves the machine somewhere with
	# no screen at all, and the monitor must not hear about it.
	await _single_lead(TRS_CABLE, tower, "LineOut", speakers, "LineIn")
	_check_eq(_which_input(mon, tower), RetroTV.Source.VGA,
		"the monitor keeps the picture when the sound goes to the speakers")


func _w_audio_elsewhere() -> void:
	var mon := _monitor()
	var tv := _tv()
	var tower := _tower()
	await _wait(60)
	await _single_lead(VGA_CABLE, tower, "VgaPort", mon, "VgaPort")
	var ins := _input_ports(tv, RetroTV.Source.COMPOSITE_1)
	var outs := _out_ports(tower)
	await _lead([[1, outs[1], ins[1]], [2, outs[2], ins[2]]])
	_check_eq(_which_input(mon, tower), RetroTV.Source.VGA,
		"the monitor keeps the picture when the sound goes to another set")
	_check_eq(_which_input(tv, tower), RetroTV.Source.COMPOSITE_1,
		"and the set carrying the sound knows about it too")


func _w_pull_one_video() -> void:
	var mon := _monitor()
	var tv := _tv()
	var tower := _tower()
	await _wait(60)
	var vga := await _single_lead(VGA_CABLE, tower, "VgaPort", mon, "VgaPort")
	await _lead([[0, _out_ports(tower)[0], _input_ports(tv, RetroTV.Source.COMPOSITE_1)[0]]])
	await _unplug(vga.get_node("PlugB0") as RcaPlug)
	_check_eq(_which_input(tv, tower), RetroTV.Source.COMPOSITE_1,
		"the set keeps the picture when the OTHER lead is pulled")
	_check_eq(_which_input(mon, tower), -1, "and the monitor lets it go")


func _w_pull_sound() -> void:
	var mon := _monitor()
	var tower := _tower()
	var speakers := _speakers()
	await _wait(60)
	await _single_lead(VGA_CABLE, tower, "VgaPort", mon, "VgaPort")
	var trs := await _single_lead(TRS_CABLE, tower, "LineOut", speakers, "LineIn")
	await _unplug(trs.get_node("PlugB0") as RcaPlug)
	_check_eq(_which_input(mon, tower), RetroTV.Source.VGA,
		"pulling the sound lead leaves the picture alone")


## The same wiring in the other order. Order-dependence is the signature of the bug
## this group exists for: the machine kept ONE sink, so which lead moved last
## decided who knew about it.
func _w_sound_first() -> void:
	var mon := _monitor()
	var tower := _tower()
	var speakers := _speakers()
	await _wait(60)
	await _single_lead(TRS_CABLE, tower, "LineOut", speakers, "LineIn")
	await _single_lead(VGA_CABLE, tower, "VgaPort", mon, "VgaPort")
	_check_eq(_which_input(mon, tower), RetroTV.Source.VGA,
		"the picture arrives even though the sound was plugged in first")


## Filed is not quite shown: each set has to select that input and be willing to
## paint it. Both of them, at once, off one machine.
func _w_both_can_paint() -> void:
	var mon := _monitor()
	var tv := _tv()
	var tower := _tower()
	await _wait(60)
	await _single_lead(VGA_CABLE, tower, "VgaPort", mon, "VgaPort")
	await _lead([[0, _out_ports(tower)[0], _input_ports(tv, RetroTV.Source.COMPOSITE_2)[0]]])
	mon.set_source(RetroTV.Source.VGA)
	tv.set_source(RetroTV.Source.COMPOSITE_2)
	await _wait(6)
	_ok(mon.can_paint(tower), "the monitor would show it")
	_ok(tv.can_paint(tower), "and the set would show it at the same time")


## Where the sound ends up, which is the other half of every case above.
func _w_sound_routing() -> void:
	var mon := _monitor()
	var tower := _tower()
	var speakers := _speakers()
	await _wait(60)
	await _single_lead(VGA_CABLE, tower, "VgaPort", mon, "VgaPort")
	_ok(tower._av_tv == null, "a picture-only hookup carries no sound")
	await _single_lead(TRS_CABLE, tower, "LineOut", speakers, "LineIn")
	_check_eq(tower._av_tv, speakers, "the 3.5 mm lead puts the sound in the speakers")
	_ok(tower._av_speaker_l >= 0 and tower._av_speaker_r >= 0,
		"and both channels land somewhere (l=%d r=%d)"
		% [tower._av_speaker_l, tower._av_speaker_r])


## Two machines into one set, on different inputs. Nothing here is specific to a
## tower: it is the same resolution every console in the room goes through.
func _w_two_machines() -> void:
	var tv := _tv()
	var a := _tower()
	var b := _tower()
	b.position = Vector3(4.5, 1, 0)
	await _wait(70)
	await _lead([[0, _out_ports(a)[0], _input_ports(tv, RetroTV.Source.COMPOSITE_1)[0]]])
	await _lead([[0, _out_ports(b)[0], _input_ports(tv, RetroTV.Source.COMPOSITE_3)[0]]])
	_check_eq(_which_input(tv, a), RetroTV.Source.COMPOSITE_1, "the first keeps its input")
	_check_eq(_which_input(tv, b), RetroTV.Source.COMPOSITE_3, "the second has its own")
	tv.set_source(RetroTV.Source.COMPOSITE_1)
	await _wait(5)
	_ok(tv.can_paint(a) and not tv.can_paint(b), "only the selected one may paint")
	tv.set_source(RetroTV.Source.COMPOSITE_3)
	await _wait(5)
	_ok(tv.can_paint(b) and not tv.can_paint(a), "and it swaps over on SOURCE")


## Pulling a machine out entirely: every display that had it lets go, not just the
## one that happened to be resolved.
func _w_unplug_all() -> void:
	var mon := _monitor()
	var tv := _tv()
	var tower := _tower()
	await _wait(60)
	var vga := await _single_lead(VGA_CABLE, tower, "VgaPort", mon, "VgaPort")
	var comp := await _lead([[0, _out_ports(tower)[0],
		_input_ports(tv, RetroTV.Source.COMPOSITE_1)[0]]])
	_ok(_which_input(mon, tower) >= 0 and _which_input(tv, tower) >= 0, "both have it")
	await _unplug(vga.get_node("PlugB0") as RcaPlug)
	await _unplug(comp.get_node("PlugB0") as RcaPlug)
	_check_eq(_which_input(mon, tower), -1, "the monitor let go")
	_check_eq(_which_input(tv, tower), -1, "and so did the set")


## The NES wears both: a phono pair on its flank and an RF OUT with a CH3/CH4
## switch on its back. The RF switch is itself a lead — its links() reports console
## RF OUT to the set's aerial socket, with the grey box in the middle counting for
## nothing — so both paths resolve through exactly the same code.
func _w_nes_rf() -> void:
	var tv_comp := _tv()
	var tv_rf := _tv()
	tv_rf.position = Vector3(3.0, 1, 0)
	var nes := SYSTEM_SCENE.instantiate() as Node3D
	nes.systemid = "nes"
	nes.model_id = "nes"          # the detailed shell: only it moulds an RF panel
	nes.freeze = true
	nes.position = Vector3(6.0, 1, 0)
	add_child(nes)
	nes.add_to_group("spawned")
	_spawned.append(nes)
	# The shell is a GLB and can be slow to land; the RF socket is built with it.
	await _wait(180)

	var rf_out := nes.find_child("RfOut", true, false) as RcaPort
	if rf_out == null:
		_skip("this build's NES has no RF panel")
		return
	await _lead([[0, _out_ports(nes)[0],
		_input_ports(tv_comp, RetroTV.Source.COMPOSITE_1)[0]]])
	await _single_lead(RF_SWITCH, nes, "RfOut", tv_rf, "RfPort")

	_check_eq(_which_input(tv_comp, nes), RetroTV.Source.COMPOSITE_1,
		"the composite lead reaches one set")
	_check_eq(_which_input(tv_rf, nes), RetroTV.Source.RF,
		"and the RF lead reaches the other, at the same time")

	# On the aerial input the console's own switch decides whether there is a
	# picture at all: a set tuned to the other channel shows snow.
	tv_rf.set_source(RetroTV.Source.RF)
	await _wait(5)
	var ch: int = nes.get_rf_channel()
	if ch >= 0:
		tv_rf.rf_channel = ch
		await _wait(5)
		_ok(tv_rf.can_paint(nes), "tuned to the console's channel, it may paint")
		tv_rf.rf_channel = 4 if ch != 4 else 3
		await _wait(5)
		_ok(not tv_rf.can_paint(nes), "on the other channel it may not")


## An RF feed is one coax carrying the picture AND the sound, which is the whole
## difference between it and a composite video cord. It had carried neither
## before -- AvSource only took an audio sink from an AUDIO_L/R cord -- and that
## was invisible for as long as every machine with an RF socket also wore a phono
## pair. A Famicom does not: the coax is its only output, so without this it is
## silent however it is wired.
##
## The second half is the guard, and it is why the RF sink is applied after every
## link has been walked rather than inside the loop. A machine wired BOTH ways
## must still be heard through the set its audio cord goes to, whichever order
## the links happen to come back in.
func _w_rf_audio() -> void:
	var fc_set := _tv()
	var fc := SYSTEM_SCENE.instantiate() as Node3D
	fc.systemid = "famicom"
	fc.freeze = true
	fc.position = Vector3(9.0, 1, 0)
	add_child(fc)
	fc.add_to_group("spawned")
	_spawned.append(fc)
	await _wait(60)

	var fc_rf := fc.find_child("RfOut", true, false) as RcaPort
	_ok(fc_rf != null and fc_rf.rf_feed, "a Famicom's only socket is an RF feed")
	if fc_rf == null:
		return
	await _single_lead(RF_SWITCH, fc, "RfOut", fc_set, "RfPort")

	var feed: AvSource.Feed = AvSource.resolve(fc, false)
	_check_eq(feed.primary_sink(), fc_set, "the picture reaches the set")
	_check_eq(feed.audio_sink, fc_set, "and so does the sound, down the same coax")
	# Both speakers, because the SET demodulates it. That is what makes this
	# different from the mono phono cord, which lands in one input and is heard
	# from the one speaker that input drives.
	_ok(feed.left == 0 and feed.right == 1, "heard from both of its speakers")

	# The guard: an NES wears a phono pair as well, and that cord decides.
	var comp_set := _tv()
	comp_set.position = Vector3(12.0, 1, 0)
	var rf_set := _tv()
	rf_set.position = Vector3(15.0, 1, 0)
	var nes := SYSTEM_SCENE.instantiate() as Node3D
	nes.systemid = "nes"
	nes.model_id = "nes"
	nes.freeze = true
	nes.position = Vector3(18.0, 1, 0)
	add_child(nes)
	nes.add_to_group("spawned")
	_spawned.append(nes)
	await _wait(180)
	if nes.find_child("RfOut", true, false) == null:
		_skip("this build's NES has no RF panel")
		return
	# BOTH cords, and cord 1 is the point: _w_nes_rf above runs the picture alone,
	# which is exactly the case where the RF feed SHOULD take the sound. Without
	# an audio cord here this guard would assert the opposite of what it means.
	var comp_in: Array[RcaPort] = _input_ports(comp_set, RetroTV.Source.COMPOSITE_1)
	await _lead([
		[0, _out_ports(nes)[0], comp_in[0]],
		[1, _out_ports(nes)[1], comp_in[1]],
	])
	await _single_lead(RF_SWITCH, nes, "RfOut", rf_set, "RfPort")

	var nes_feed: AvSource.Feed = AvSource.resolve(nes, false)
	_check_eq(nes_feed.audio_sink, comp_set,
		"a machine wired both ways is still heard through its audio cord")
	_ok(nes_feed.video_sinks.has(rf_set) and nes_feed.video_sinks.has(comp_set),
		"while both sets still get the picture")


## A Channel int is written into save files and onto the netplay wire, so the four
## that shipped have to keep the values they shipped with. Spelled out rather than
## compared to a copy of the enum, which would move with it.
func _w_channel_values() -> void:
	_check_eq(int(RcaPort.Channel.VIDEO), 0, "VIDEO is 0")
	_check_eq(int(RcaPort.Channel.AUDIO_L), 1, "AUDIO_L is 1")
	_check_eq(int(RcaPort.Channel.AUDIO_R), 2, "AUDIO_R is 2")
	_check_eq(int(RcaPort.Channel.AUDIO_STEREO), 3, "AUDIO_STEREO is 3")
	_check_eq(int(RcaPort.Channel.VIDEO_PB), 9, "VIDEO_PB is 9")
	_check_eq(int(RcaPort.Channel.VIDEO_PR), 10, "VIDEO_PR is 10")
	# Separated video (2026-12-16): appended, on disk and on the wire.
	_check_eq(int(RcaPort.Channel.VIDEO_Y), 11, "VIDEO_Y is 11")
	_check_eq(int(RcaPort.Channel.VIDEO_C), 12, "VIDEO_C is 12")
	_check_eq(int(TvSignal.Chroma.DOTS), 3, "the shader's DOTS is 3")


## Every legend plate on the stock set, as a rect in the panel plane, must stand
## clear of every other by at least LEGEND_MIN_GAP. They are coplanar by design —
## one standoff for every plate — so any overlap is z-fighting, and at a 60 mm group
## pitch the 63.1 mm composite plates overlapped their neighbours by 3.1 mm.
##
## Measured off the plate the legend actually built, not off a width written in a
## comment: tv_panel.gd said 57.6 mm for as long as the plates were 63.1. Headless
## builds the plate from quads rather than one baked texture, and the first quad IS
## the border rect, so its size is the full footprint either way.
const LEGEND_MIN_GAP := 0.002

## The bin hands over whichever body it was given, and a cabinet is a body of its own.
## Freed alone, it left the pair holding a dead box and the next autosave crashed in
## SpeakerPair.box_poses (2026-10-26).
func _w_bin_one_cabinet() -> void:
	var sp := _speakers()
	await _wait(2)
	var left: Node3D = sp.get_node("SpeakerL")
	var right: Node3D = sp.get_node("SpeakerR")
	Vanish.instant = true
	Trash.delete_with_dependents(left as XRToolsPickable)
	Vanish.instant = false
	await _wait(2)
	_ok(not is_instance_valid(sp), "the pair went with the cabinet")
	_ok(not is_instance_valid(right), "so did the other cabinet")


## However a cabinet goes, the autosave must not die reading it.
func _w_pair_freed_cabinet_saves() -> void:
	var sp := _speakers()
	await _wait(2)
	var right: Node3D = sp.get_node("SpeakerR")
	sp.get_node("SpeakerL").free()
	var poses: Array = (sp as SpeakerPair).box_poses()
	_check_eq(poses.size(), 0, "a pair missing a cabinet saves no box poses")
	# The dead LEFT box comes first, so a restore that stops at it never reaches this.
	(sp as SpeakerPair).restore_box_poses([{"position": [0, 1, 0]}, {"position": [7.5, 2, 3]}])
	_ok(right.global_position.is_equal_approx(Vector3(7.5, 2, 3)),
		"the surviving cabinet still takes its pose (at %s)" % right.global_position)


func _w_legend_gaps() -> void:
	var tv := _tv()
	await _wait(8)
	var plates: Array = []
	for n in tv.find_children("AvLegend*", "Node3D", false, false):
		var lg := n as Node3D
		for c in lg.get_children():
			var mi := c as MeshInstance3D
			if mi == null or not mi.mesh is QuadMesh:
				continue
			var half: Vector2 = (mi.mesh as QuadMesh).size * 0.5
			var a: Vector3 = lg.transform * (mi.position + Vector3(-half.x, -half.y, 0.0))
			var b: Vector3 = lg.transform * (mi.position + Vector3(half.x, half.y, 0.0))
			var r := Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)),
				Vector2(absf(b.x - a.x), absf(b.y - a.y)))
			plates.append([String(lg.name), r])
			break
	_ok(plates.size() >= 6, "the stock set prints its four inputs, the aerial and the speaker row")
	for i in plates.size():
		for j in range(i + 1, plates.size()):
			var ri: Rect2 = (plates[i][1] as Rect2).grow(LEGEND_MIN_GAP * 0.5)
			var rj: Rect2 = (plates[j][1] as Rect2).grow(LEGEND_MIN_GAP * 0.5)
			_ok(not ri.intersects(rj), "%s and %s stand at least %.0f mm apart" % [
				plates[i][0], plates[j][0], LEGEND_MIN_GAP * 1000.0])


func _w_channel_tables() -> void:
	var count := RcaPort.Channel.keys().size()
	_check_eq(RcaPort.CHANNEL_NAMES.size(), count, "a name per channel")
	_check_eq(RcaPort.CHANNEL_SPEAKER.size(), count, "a speaker index per channel")

	# The six a loudspeaker can be cabled to, in the decoder's own output order.
	_check_eq(RcaPort.SPEAKER_OUT_CHANNELS.size(), 6, "six speaker outputs")
	for i in RcaPort.SPEAKER_OUT_CHANNELS.size():
		var ch: int = RcaPort.SPEAKER_OUT_CHANNELS[i]
		_check_eq(RcaPort.CHANNEL_SPEAKER[ch], i,
			"%s is speaker %d" % [RcaPort.CHANNEL_NAMES[ch], i])

	# The three that name no single speaker.
	for ch in [RcaPort.Channel.VIDEO, RcaPort.Channel.AUDIO_STEREO,
			RcaPort.Channel.AUDIO_SPEAKER]:
		_check_eq(RcaPort.CHANNEL_SPEAKER[ch], -1,
			"%s lands on no one speaker" % RcaPort.CHANNEL_NAMES[ch])


# ── Display ───────────────────────────────────────────────────────────────────

func _d_selected() -> void:
	var tv := _tv()
	await _wait(30)
	var src := StubSource.new()
	src.texture = _a_texture()
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_3, src)
	await _wait(4)
	_check_eq(_shown(tv), src.texture, "the set shows the input it is on")


func _d_away() -> void:
	var tv := _tv()
	await _wait(30)
	var src := StubSource.new()
	src.texture = _a_texture()
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_3, src)
	await _wait(4)
	tv.set_source(RetroTV.Source.COMPOSITE_1)
	await _wait(6)
	_ok(_shown(tv) != src.texture, "an input with nothing on it must not show the other one")
	_check_eq(_shown(tv), tv.display()._blue_texture, "it shows the no-signal screen")


func _d_back() -> void:
	# The reported bug: play, change input, come back, and the picture is gone
	# until you restart the source.
	var tv := _tv()
	await _wait(30)
	var src := StubSource.new()
	src.texture = _a_texture()
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_3, src)
	await _wait(4)
	tv.set_source(RetroTV.Source.COMPOSITE_1)
	await _wait(6)
	tv.set_source(RetroTV.Source.COMPOSITE_3)
	await _wait(6)
	_check_eq(_shown(tv), src.texture, "coming back to the input shows it again")


func _d_stopped() -> void:
	var tv := _tv()
	await _wait(30)
	var src := StubSource.new()
	src.texture = _a_texture()
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_3, src)
	await _wait(4)
	src.texture = null                   # switched off / stopped / unplugged
	await _wait(6)
	_check_eq(_shown(tv), tv.display()._blue_texture, "a source that stops leaves no frozen frame")


## The CRT button on the bezel writes the shader's `crt_enabled` uniform. It
## shipped dead from 2026-08-31 (c4c4de0a) to 2026-09-07: the refactor that moved
## the display pipeline into TvDisplay renamed the uniform strings to
## "_tv.crt_enabled" / "_tv.stereo_mode" along with the variables, and a
## ShaderMaterial accepts any parameter name, so nothing complained and the
## tube stage stayed at the shader's own default whatever the button said.
func _d_crt_button() -> void:
	var tv := _tv()
	await _wait(30)
	var src := StubSource.new()
	src.texture = _a_texture()
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_3, src)
	await _wait(4)
	var mat := _glass(tv) as ShaderMaterial
	_ok(mat != null and RetroTV.is_crt_shader(mat.shader), "the picture is on the set's CRT wrapper")
	if mat == null:
		return
	_check_eq(mat.get_shader_parameter("crt_enabled"), true, "the tube stage starts on")
	tv.set_crt_enabled(false)
	await _wait(4)
	_check_eq(mat.get_shader_parameter("crt_enabled"), false,
		"the CRT button switches the shader's own uniform off")
	tv.set_crt_enabled(true)
	await _wait(4)
	_check_eq(mat.get_shader_parameter("crt_enabled"), true, "and on again")
	# The stereo window carries the same contract, through the same strings.
	var stereo := tv.display()._stereo_screen_material()
	_check_eq(stereo.get_shader_parameter("crt_enabled"), true,
		"the stereo window is built with the tube stage's real uniform")
	_check_eq(stereo.get_shader_parameter("stereo_mode"), tv.stereo_mode,
		"and the stereo mode's")


## QualityManager.crt_fast picks crt_effect_mobile for every set built after it
## is set; the shared params reach that shader by the same names.
func _d_crt_fast_tier() -> void:
	var was_fast := QualityManager.crt_fast
	QualityManager.crt_fast = true
	var tv := _tv()
	await _wait(30)
	var src := StubSource.new()
	src.texture = _a_texture()
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_3, src)
	await _wait(4)
	QualityManager.crt_fast = was_fast
	var mat := _glass(tv) as ShaderMaterial
	_ok(mat != null and mat.shader == RetroTV.CRT_MOBILE_SHADER,
		"a set built on the fast tier wears the mobile shader")
	if mat == null:
		return
	_check_eq(_shown(tv), src.texture, "fed with the picture")
	_check_eq(mat.get_shader_parameter("crt_mask_strength"), 0.55, "with the shared mask tuning")
	_ok(float(mat.get_shader_parameter("crt_mask_triads")) > 0.0, "and the derived triad count")
	_check_eq(mat.get_shader_parameter("crt_enabled"), true, "and the tube stage on")
	_check_eq(tv.display()._dark_material.shader, RetroTV.CRT_MOBILE_SHADER,
		"its dark glass is the mobile shader too")
	tv.remote_power_toggle()
	await _wait(6)
	_check_eq(_glass(tv), tv.display()._dark_material, "which is what a set switched off wears")


## Every shader a set puts on its glass draws the FRONT of the tube only. Drawn
## double-sided, the far half of a deep tube showed through the near half to
## anyone standing at the side: the full tier blends its glass edge, so nothing
## there writes depth and the back faces were simply painted over the front ones.
## How it looks is DevTools/av/tv_side_view_probe (windowed); this is what keeps a
## new stage, or a copy of an old one, from bringing the back faces home.
func _d_tube_one_sided() -> void:
	for shader: Shader in [RetroTV.CRT_SHADER, RetroTV.CRT_MOBILE_SHADER,
			RetroTV.WINDOW_SHADER, RetroTV.WINDOW_MOBILE_SHADER,
			RetroTV.VCR_SHADER, RetroTV.VCR_MOBILE_SHADER,
			RetroTV.STATIC_SHADER, RetroTV.STATIC_MOBILE_SHADER]:
		var modes := PackedStringArray()
		for line: String in shader.code.split("\n"):
			if line.begins_with("render_mode "):
				for mode: String in line.trim_prefix("render_mode ").trim_suffix(";").split(","):
					modes.append(mode.strip_edges())
		_ok(modes.has("cull_back") and not modes.has("cull_disabled"),
			"%s culls the back of the tube" % shader.resource_path.get_file())


## Clear plastic in front of a set (a Funtastic N64, a clear cartridge) writes no
## depth, so a picture drawn after it painted straight over it. Whatever is on the
## glass sorts ahead of every see-through thing in the room instead: the set's own
## picture, a host's paint, and the dark glass of a set switched off.
func _d_glass_first() -> void:
	var tv := _tv()
	await _wait(30)
	var src := StubSource.new()
	src.texture = _a_texture()
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_3, src)
	await _wait(4)
	var shown := _glass(tv)
	_ok(shown != null and shown.render_priority == TvDisplay.GLASS_RENDER_PRIORITY,
		"the set's own picture sorts first (%s)" % (shown.render_priority if shown != null else "none"))
	_ok(TvDisplay.GLASS_RENDER_PRIORITY < 0,
		"ahead of a clear cartridge's passes, which sort at 0 and 1")
	var mine := StandardMaterial3D.new()
	tv.paint_screen(src, mine)
	_check_eq(mine.render_priority, TvDisplay.GLASS_RENDER_PRIORITY, "a host's paint sorts first too")
	tv.release_screen(src)
	tv.remote_power_toggle()
	await _wait(6)
	var dark := _glass(tv)
	_ok(dark == tv.display()._dark_material and dark.render_priority == TvDisplay.GLASS_RENDER_PRIORITY,
		"and so does the dark glass of a set switched off")


func _d_fast_stages() -> void:
	var was_fast := QualityManager.crt_fast
	QualityManager.crt_fast = true
	var tv := _tv()
	await _wait(30)
	var src := StubSource.new()
	src.texture = _a_texture()
	src.stage = {"shader": WINDOW_SHADER, "params": {
		"source_rect": Vector4(0.0, 0.5, 0.5, 0.5), "eye_shift": 0.5}}
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_3, src)
	await _wait(4)
	var mat := _glass(tv) as ShaderMaterial
	_ok(mat != null and mat.shader == RetroTV.WINDOW_MOBILE_SHADER, "packed source uses the fast stage")
	if mat != null:
		_check_eq(mat.get_shader_parameter("source_rect"), Vector4(0.0, 0.5, 0.5, 0.5), "packed window retained")
		_check_eq(tv.display().screen_light_rect(mat), Rect2(0.0, 0.5, 0.5, 0.5), "light sampler recognizes fast packed source")
		tv.stereo_mode = RetroTV.StereoMode.RIGHT_EYE
		await _wait(3)
		_check_eq(mat.get_shader_parameter("stereo_mode"), 2, "stereo switch reaches the fast shader")
		_check_eq(tv.display().screen_light_rect(mat), Rect2(0.5, 0.5, 0.5, 0.5), "right-eye light region retained")
		_ok(tv.display().has_stereo_source(), "stereo controls remain available")
	tv.osd().show_text("FAST STAGE")
	await _wait(3)
	if mat != null:
		_check_eq(mat.get_shader_parameter("osd_enabled"), true, "OSD routed into fast packed stage")
		_ok(mat.get_shader_parameter("osd_tex") != null, "OSD texture supplied")
	src.stage = {"shader": RetroTV.VCR_SHADER, "params": {"effect_amount": 0.4}}
	await _wait(4)
	mat = _glass(tv) as ShaderMaterial
	_ok(mat != null and mat.shader == RetroTV.VCR_MOBILE_SHADER, "VHS source uses the fast stage")
	if mat != null:
		_check_eq(mat.get_shader_parameter("effect_amount"), 0.4, "VHS controls retained")
		_check_eq(mat.get_shader_parameter("osd_enabled"), true, "OSD follows VHS stage")
	var snow := tv.display().rf_static()
	_check_eq(snow.shader, RetroTV.STATIC_MOBILE_SHADER, "RF snow uses the fast stage")
	var tuner := TVTuner.new()
	add_child(tuner)
	_spawned.append(tuner)
	_check_eq(tuner._static_material.shader, RetroTV.STATIC_MOBILE_SHADER, "tuner snow uses the fast stage")
	var custom := Shader.new()
	_check_eq(RetroTV.stage_shader(custom), custom, "custom source shaders preserved")
	QualityManager.crt_fast = false
	_check_eq(RetroTV.stage_shader(WINDOW_SHADER), WINDOW_SHADER, "full packed stage retained on desktop tier")
	_check_eq(RetroTV.stage_shader(RetroTV.VCR_SHADER), RetroTV.VCR_SHADER, "full VHS stage retained on desktop tier")
	_check_eq(RetroTV.static_shader(), RetroTV.STATIC_SHADER, "full static stage retained on desktop tier")
	QualityManager.crt_fast = was_fast


func _d_off() -> void:
	var tv := _tv()
	await _wait(30)
	var src := StubSource.new()
	src.texture = _a_texture()
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_3, src)
	await _wait(4)
	tv.remote_power_toggle()          # the set has no setter; this is the POWER key
	await _wait(6)
	_ok(_shown(tv) != src.texture, "a set that is off shows nothing")
	_check_eq(_glass(tv), tv.display()._dark_material, "it wears its own dark glass")
	_ok(_glass(tv) is ShaderMaterial, "the dark glass keeps the reflective shader")
	_check_eq(_shown(tv), tv.display()._dark_texture, "the phosphors behind it are black")


## The cast light hides itself while it has nothing to show (92294bee), and
## the display's tick used to return early on exactly that, so once a set had
## been off - which every set is at _ready - nothing could light it again.
func _d_ambilight() -> void:
	var tv := _tv()
	await _wait(30)
	var light := tv.ambilight()
	var src := StubSource.new()
	src.texture = _a_texture()
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_3, src)
	await _wait(6)
	_ok(light.visible and light.light_energy > 0.0, "a set with a picture lights the room")
	tv.remote_power_toggle()
	await _wait(6)
	_ok(not light.visible, "a set switched off throws no light")
	tv.remote_power_toggle()
	await _wait(6)
	_ok(light.visible and light.light_energy > 0.0, "and lights the room again once it is back on")
	# The graphics switch, without saving the player's prefs from a test.
	var was := QualityManager.screen_lights_enabled
	QualityManager.screen_lights_enabled = false
	QualityManager.apply_screen_lights()
	await _wait(2)
	_ok(not light.visible, "the Screen Light switch off douses it while the set stays on")
	QualityManager.screen_lights_enabled = true
	QualityManager.apply_screen_lights()
	await _wait(2)
	_ok(light.visible and light.light_energy > 0.0, "and on lights the room again at once")
	QualityManager.screen_lights_enabled = was
	QualityManager.apply_screen_lights()


func _d_empty() -> void:
	var tv := _tv()
	await _wait(30)
	tv.set_source(RetroTV.Source.COMPOSITE_2)
	await _wait(6)
	_check_eq(_shown(tv), tv.display()._blue_texture, "an input with nothing plugged in is blue")


## Being ON an input is not the same as SENDING a picture to it.
##
## A phono plug fits any phono socket, so a red cord in the yellow input is
## ordinary hardware — and the set still files the machine on that input, on
## purpose, so its sound routes (see routing/picture into an audio socket). What
## it must not do is take that as a picture, which it did: the game appeared on
## the glass with no video cord anywhere in the room.
##
## The source answers, because only it knows where its picture went. The two
## decks always did, through their own _feed_video; a console's accessor hands
## the core's frame to anyone who asks, so the set has to ask first.
func _d_no_video_cord() -> void:
	var tv := _tv()
	await _wait(30)
	var src := StubSource.new()
	src.texture = _a_texture()
	src.video_to_tv = false
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_1, src)
	await _wait(6)
	_ok(_shown(tv) != src.texture, "a host sending no picture here must not be shown")
	_check_eq(_shown(tv), tv.display()._blue_texture, "the set shows its no-signal screen")

	# And the moment a picture cord does land, the same host appears.
	src.video_to_tv = true
	tv.set_source(RetroTV.Source.COMPOSITE_2)
	await _wait(4)
	tv.set_source(RetroTV.Source.COMPOSITE_1)
	await _wait(6)
	_check_eq(_shown(tv), src.texture, "and is shown again once it is sending one")


func _d_rf_untuned() -> void:
	var tv := _tv()
	await _wait(30)
	var src := StubSource.new()
	src.texture = _a_texture()
	src.rf_channel = 4 if tv.rf_channel != 4 else 3     # deliberately not the set's
	await _seat_stub(tv, RetroTV.Source.RF, src)
	await _wait(6)
	_ok(_shown(tv) != src.texture, "a machine modulating on the other channel is not shown")
	_check_eq(_glass(tv), tv.display()._rf_static_material,
		"an aerial channel with nothing on it is SNOW, not the blue no-signal screen")
	_ok(not src.volumes.is_empty() and src.volumes[-1] == 0.0,
		"and it is not HEARD through the snow either: got %s" % [src.volumes])


func _d_rf_tuned() -> void:
	var tv := _tv()
	await _wait(30)
	var src := StubSource.new()
	src.texture = _a_texture()
	src.rf_channel = tv.rf_channel                      # the one the set is tuned to
	await _seat_stub(tv, RetroTV.Source.RF, src)
	await _wait(6)
	_check_eq(_shown(tv), src.texture, "tuned to its channel, the machine appears")
	_ok(not src.volumes.is_empty() and src.volumes[-1] > 0.0,
		"and is heard: got %s" % [src.volumes])
	_ok(tv.can_paint(src), "and it counts as the shown input")


## The tube's afterglow belongs to the picture that made it.
##
## The accumulator ping-pongs between two SubViewports and blends each frame with
## what it already holds, and nothing ever cleared it: switch input, or reset a
## machine, and the last picture bled back in — "I pressed reset on the PS1 and saw
## the Wii for a moment, then the BIOS". Measured in pixels by
## DevTools/av/phosphor_ghost_probe.tscn (a quarter of the old picture on the first frame,
## gone over eight); asserted here as the thing that decides it, since a headless
## run has no renderer to accumulate anything.
func _d_no_ghost() -> void:
	var tv := _tv()
	await _wait(30)
	var first := StubSource.new()
	first.texture = _a_texture(Color(1, 0, 0, 1))
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_1, first)
	await _wait(8)
	_ok(tv.display()._phosphor_fresh == 0, "the accumulator settles while one source runs")

	var second := StubSource.new()
	second.texture = _a_texture(Color(0, 1, 0, 1))
	add_child(second)
	_spawned.append(second)
	tv.panel()._connected_systems[RetroTV.Source.COMPOSITE_2] = second
	tv.set_source(RetroTV.Source.COMPOSITE_2)
	await _wait(1)
	_ok(tv.display()._phosphor_fresh > 0 or _prev_is(tv, second.texture),
		"a new source starts with no history behind it")

	# And the same when a machine restarts: its picture stops, then a new one
	# arrives, and what the buffers hold in between is the OLD one.
	await _wait(10)
	second.texture = null
	await _wait(6)
	_ok(tv.display()._phosphor_fresh > 0, "a source that stops arms the accumulator")
	second.texture = _a_texture(Color(0, 0, 1, 1))
	await _wait(1)
	_ok(tv.display()._phosphor_fresh > 0 or _prev_is(tv, second.texture),
		"and the picture that comes back does not blend with the old one")


## A core or a decoder that draws on the GPU hands every frame over in a texture of its own. That is one picture
## moving, not a new source each time: its afterglow stays, and the fit is not worked out again. Another size is.
func _d_frame_ring() -> void:
	var tv := _tv()
	await _wait(30)
	var src := StubSource.new()
	var ring: Array[Texture2D] = [_a_texture(Color.RED), _a_texture(Color.GREEN), _a_texture(Color.BLUE)]
	src.texture = ring[0]
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_1, src)
	await _wait(8)
	var restarts := 0
	for i in 9:
		src.texture = ring[i % ring.size()]
		await _wait(1)
		if tv.display()._phosphor_fresh > 0:
			restarts += 1
	_check_eq(restarts, 0, "a new texture for each frame keeps the afterglow of the frames before")
	await _wait(1)
	_check_eq(_shown(tv), src.texture, "and the newest one is what is shown")
	src.texture = ImageTexture.create_from_image(Image.create(48, 24, false, Image.FORMAT_RGBA8))
	await _wait(1)
	_ok(tv.display()._phosphor_fresh > 0 or _prev_is(tv, src.texture), "a picture of another size starts afresh")


## A film's phosphor runs once a picture, its trail the mean over the frames that picture is up, and a picture that stays
## is shown as it is. ScreenLayer hears of each change, and only then.
func _d_counted() -> void:
	_check_eq(TvDisplay.trail_over(0.3, 1), 0.3, "one frame a picture: the trail is what it always was")
	_ok(is_equal_approx(TvDisplay.trail_over(0.3, 2), 0.195), "two: the mean of 0.3 and 0.09")
	var tv := _tv()
	await _wait(30)
	var src := CountingSource.new()
	src.texture = _a_texture()
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_1, src)
	var d := tv.display()
	src.count = 1
	await _wait(1)
	var ran := d._phosphor_frame
	_ok(d._crt_material.get_shader_parameter("source_tex") is ViewportTexture, "a new picture runs it")
	await _wait(2)
	_check_eq(d._phosphor_frame, ran, "the same picture does not run it again")
	_ok(d._crt_material.get_shader_parameter("source_tex") is ViewportTexture, "and its trail stays up meanwhile")
	await _wait(TvDisplay.TRAIL_FRAMES)
	_check_eq(d._crt_material.get_shader_parameter("source_tex"), src.texture, "a picture that stays loses the trail")
	src.count = 2
	await _wait(1)
	_ok(d._phosphor_frame > ran, "and the next one runs it")
	src.count = 3
	await _wait(1)
	_ok(d._phosphor_fresh > 0 or not _prev_is(tv, src.texture), "against the picture before")

	# Another source at the very same count is not the same picture.
	var other := CountingSource.new()
	other.texture = _a_texture(Color.GREEN)
	add_child(other)
	_spawned.append(other)
	tv.panel()._connected_systems[RetroTV.Source.COMPOSITE_2] = other
	src.count += 1
	other.count = src.count
	await _wait(1)
	ran = d._phosphor_frame
	tv.set_source(RetroTV.Source.COMPOSITE_2)
	await _wait(1)
	_ok(d._phosphor_frame > ran, "a source at the same count as the last one is run afresh")
	tv.set_source(RetroTV.Source.COMPOSITE_1)
	tv.hide_osd()    # the input's name
	await _wait(1)

	# What ScreenLayer asks. The tube's full stage has grain of its own and is never still; the headset's is.
	d._crt_material.shader = load("res://Shaders/crt_effect.gdshader")
	_ok(d.glass_stamp() == null, "the full tube stage moves by itself")
	d._crt_material.shader = load("res://Shaders/crt_effect_mobile.gdshader")
	await _wait(TvDisplay.TRAIL_FRAMES + 2)
	var stamp: Variant = d.glass_stamp()
	await _wait(2)
	_ok(stamp != null and d.glass_stamp() == stamp, "a picture that stays is one stamp")
	src.count += 1
	await _wait(1)
	_ok(d.glass_stamp() != stamp, "a new one another")
	tv.show_osd_timed("PLAY", 5.0)
	_ok(d.glass_stamp() == null, "with the OSD up it is drawn every frame")
	tv.hide_osd()
	_ok(d.glass_stamp() != null, "and rests again after")
	var plain := StubSource.new()
	plain.texture = _a_texture()
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_3, plain)
	await _wait(3)
	ran = d._phosphor_frame
	await _wait(3)
	_ok(d.glass_stamp() == null and d._phosphor_frame == ran + 3, "a source that keeps no count is run and drawn every frame")


## True when either accumulation buffer is blending against `tex` itself — which is
## what "no history" looks like — rather than against the other buffer's contents.
func _prev_is(tv: RetroTV, tex: Texture2D) -> bool:
	for vp in [tv._phosphor_a, tv._phosphor_b]:
		var rect := (vp as SubViewport).get_child(0) as ColorRect
		if rect != null and rect.material is ShaderMaterial:
			if (rect.material as ShaderMaterial).get_shader_parameter("prev") == tex:
				return true
	return false


func _d_stage() -> void:
	var tv := _tv()
	await _wait(30)
	var src := StubSource.new()
	src.texture = _a_texture()
	# A source that wants its picture put through a shader of its own — what the
	# VHS effect is. The set runs it; the source never touches a material.
	src.stage = {"shader": WINDOW_SHADER,
		"params": {"source_rect": Vector4(0.0, 0.5, 1.0, 0.5), "eye_shift": 0.0}}
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_3, src)
	await _wait(4)
	var mat := _glass(tv) as ShaderMaterial
	_ok(mat != null and mat.shader == RetroTV.window_shader(), "the set uses the source's stage on its quality tier")
	if mat != null:
		_check_eq(mat.get_shader_parameter("source_rect"), Vector4(0.0, 0.5, 1.0, 0.5),
			"and the source's own uniforms")
		_check_eq(mat.get_shader_parameter("source_tex"), src.texture, "fed with its picture")
		_check_eq(mat.get_shader_parameter("crt_glass_reflection"), 0.35,
			"and the shared glass tuning reaches a source-owned display stage")


func _d_light_gun_aim() -> void:
	# The bug that shipped: LightGun met a flat plane at the tube's RIM, behind
	# the bulging glass, and read x and y off the bounds of a glass this set's
	# 4:3 picture does not fill. From a standing eye the shot landed 17 px low
	# here (40 on the Panasonic's deeper tube) and up to 11 px off across.
	# DevTools/av/lightgun_aim_probe measures any shell, a mod's included.
	var tv := _tv()
	await _wait(30)
	var src := StubSource.new()
	src.texture = _a_texture()
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_3, src)
	await _wait(4)
	var mi := tv.get_screen_mesh()
	var mat := _glass(tv) as ShaderMaterial
	_ok(mat != null and RetroTV.is_crt_shader(mat.shader), "the picture is on the CRT stage")
	if mat == null:
		return
	var fit: Vector2 = ScreenAim._param(mat, "fit_scale", Vector2.ONE)
	_ok(fit.x < 0.99, "this glass is wider than 4:3, so the picture is fitted: %s" % fit)
	var aim := ScreenAim.new(mi)
	var xf := mi.global_transform
	var eye: Vector3 = xf * Vector3(0.1, 0.6, 1.5)
	for t: Vector2 in [Vector2(0.5, 0.5), Vector2(0.1, 0.2), Vector2(0.9, 0.8), Vector2(0.5, 0.05)]:
		var on_glass: Variant = _glass_point_at(aim, (t - Vector2(0.5, 0.5)) * fit + Vector2(0.5, 0.5))
		_ok(on_glass != null, "picture point %s is drawn somewhere on the glass" % t)
		if on_glass == null:
			continue
		var hit := aim.hit(eye, (xf * (on_glass as Vector3) - eye).normalized())
		var err: Vector2 = ((hit.get("picture", Vector2(-1, -1)) as Vector2) - t) * Vector2(640, 448)
		_ok(err.length() < 0.5, "aimed at picture point %s, the core is told it within half a pixel: off by %s px" % [t, err])
	var centre: Vector3 = xf * Vector3(0, 0, 0.009)
	_ok(aim.hit(xf * Vector3(0, 0, -1.0), (centre - xf * Vector3(0, 0, -1.0)).normalized()).is_empty(),
		"from behind the set it is offscreen")
	_ok(aim.hit(eye, (xf * Vector3(0.4, 0, 0) - eye).normalized()).is_empty(),
		"past the edge of the glass it is offscreen")
	var on_bar: Variant = _glass_point_at(aim, Vector2(0.01, 0.5))
	_ok(on_bar != null and aim.hit(eye, (xf * (on_bar as Vector3) - eye).normalized()).is_empty(),
		"on the black bar beside a fitted picture it is offscreen")


## The mesh-local point the glass draws at `uv`, found in UV space so it shares
## nothing with ScreenAim's ray search but the mesh.
func _glass_point_at(aim: ScreenAim, uv: Vector2) -> Variant:
	var faces := aim._faces
	var uvs := aim._uvs
	for i in range(0, faces.size(), 3):
		var a := uvs[i]
		var v0 := uvs[i + 1] - a
		var v1 := uvs[i + 2] - a
		var v2 := uv - a
		var den := v0.x * v1.y - v1.x * v0.y
		if absf(den) < 1e-12:
			continue
		var s := (v2.x * v1.y - v1.x * v2.y) / den
		var r := (v0.x * v2.y - v2.x * v0.y) / den
		if s >= -1e-6 and r >= -1e-6 and s + r <= 1.0 + 1e-6:
			return faces[i] * (1.0 - s - r) + faces[i + 1] * s + faces[i + 2] * r
	return null


func _d_glass_wear() -> void:
	var tv := _tv()
	await _wait(30)
	_check_eq(tv.get_crt_params().get("crt_glass_wear"), 0.35,
		"new sets start with subtle wear")
	_check_eq(tv.get_crt_params().get("crt_character"), 0.35,
		"new sets start with subtle CRT character")
	_ok(tv._tube_collar.get_parent() == tv,
		"the physical collar is independent of the collapsing screen mesh")

	# Exercise the actual UI signal, not merely the television setter.
	var ui := TV_OPTIONS_UI.instantiate() as TVOptions2D
	add_child(ui)
	_spawned.append(ui)
	await _wait(2)
	ui.populate_crt(tv.get_crt_params())
	ui.crt_param_changed.connect(tv.set_crt_param)
	var wear_slider := ui._crt_sliders["crt_glass_wear"]["slider"] as HSlider
	_check_eq(wear_slider.max_value, 3.0,
		"the Glass wear slider offers a 3x overdrive range")
	wear_slider.value = 2.5
	_check_eq(tv.get_crt_params().get("crt_glass_wear"), 2.5,
		"Glass wear overdrive reaches the television")
	var character_slider := ui._crt_sliders["crt_character"]["slider"] as HSlider
	character_slider.value = 0.75
	_check_eq(tv.get_crt_params().get("crt_character"), 0.75,
		"the CRT character slider reaches the television")

	# A source-owned stage replaces the ordinary gameplay material. The set must
	# seed the replacement with the same wear texture, value and per-set flip.
	var src := StubSource.new()
	src.texture = _a_texture()
	src.stage = {"shader": WINDOW_SHADER,
		"params": {"source_rect": Vector4(0.0, 0.0, 1.0, 1.0), "eye_shift": 0.0}}
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_3, src)
	await _wait(4)
	var active := _glass(tv) as ShaderMaterial
	_ok(active != null, "the source switch leaves a display material")
	if active != null:
		_check_eq(active.get_shader_parameter("crt_glass_wear"), 2.5,
			"wear survives a source-stage switch")
		_check_eq(active.get_shader_parameter("crt_character"), 0.75,
			"CRT character survives a source-stage switch")
		_check_eq(active.get_shader_parameter("crt_glass_wear_tex"), RetroTV.GLASS_WEAR_TEXTURE,
			"the mipmapped mask reaches the source stage")
		_ok(active.get_shader_parameter("crt_glass_wear_flip") is Vector2,
			"the source stage receives this set's mirrored orientation")
		var picture_before: Variant = active.get_shader_parameter("source_tex")
		tv.set_crt_param("crt_glass_wear", 3.0)
		_check_eq(active.get_shader_parameter("source_tex"), picture_before,
			"wear overdrive changes glass response without replacing the game image")
		tv.set_crt_param("crt_glass_wear", 2.5)

	# Power-off swaps in a separate dark material, where wear should be easiest to
	# see. It carries the same setting rather than resetting to the shader default.
	tv.remote_power_toggle()
	await _wait(6)
	var dark := _glass(tv) as ShaderMaterial
	_check_eq(dark, tv.display()._dark_material, "power-off uses the dark glass")
	if dark != null:
		_check_eq(dark.get_shader_parameter("crt_glass_wear"), 2.5,
			"powered-off glass keeps the chosen wear")
		_check_eq(dark.get_shader_parameter("crt_powered"), false,
			"powered-off glass receives explicit unlit state")

	# ScenePersistence already stores the complete CRT dictionary. Assert the new
	# key is in that real record and can seed a television before it enters a tree.
	var persistence := ScenePersistence.new()
	var record: Dictionary = persistence.serialize_node(tv, 1, {})
	_check_eq((record.get("crt_params", {}) as Dictionary).get("crt_glass_wear"), 2.5,
		"the scene record persists Glass wear")
	_check_eq((record.get("crt_params", {}) as Dictionary).get("crt_character"), 0.75,
		"the scene record persists CRT character")
	var restored := TV_SCENE.instantiate() as RetroTV
	restored.set_crt_params(record.get("crt_params", {}))
	restored.freeze = true
	restored.position = Vector3(_spawned.size() * 3.0, 1, 0)
	add_child(restored)
	_spawned.append(restored)
	await _wait(4)
	_check_eq(restored.get_crt_params().get("crt_glass_wear"), 2.5,
		"a restored television keeps Glass wear overdrive")
	_check_eq(restored.get_crt_params().get("crt_character"), 0.75,
		"a restored television keeps CRT character")


func _d_stage_per_tv() -> void:
	var tv_top := _tv()
	var tv_bottom := _tv()
	await _wait(30)
	# One machine, two sets, one composite frame: each set gets its own window of
	# it (the dual-screen handhelds).
	var src := StubSource.new()
	src.texture = _a_texture()
	src.stage_by_tv = {
		tv_top: {"shader": WINDOW_SHADER,
			"params": {"source_rect": Vector4(0.0, 0.0, 1.0, 0.5), "eye_shift": 0.0}},
		tv_bottom: {"shader": WINDOW_SHADER,
			"params": {"source_rect": Vector4(0.0, 0.5, 1.0, 0.5), "eye_shift": 0.0}},
	}
	add_child(src)
	_spawned.append(src)
	tv_top.panel()._connected_systems[RetroTV.Source.COMPOSITE_1] = src
	tv_bottom.panel()._connected_systems[RetroTV.Source.COMPOSITE_1] = src
	tv_top.set_source(RetroTV.Source.COMPOSITE_1)
	tv_bottom.set_source(RetroTV.Source.COMPOSITE_1)
	await _wait(6)
	var top_mat := _glass(tv_top) as ShaderMaterial
	var bottom_mat := _glass(tv_bottom) as ShaderMaterial
	_ok(top_mat != null and bottom_mat != null, "both sets show the machine")
	if top_mat != null and bottom_mat != null:
		_check_eq(top_mat.get_shader_parameter("source_rect"), Vector4(0.0, 0.0, 1.0, 0.5),
			"the first set gets the top half")
		_check_eq(bottom_mat.get_shader_parameter("source_rect"), Vector4(0.0, 0.5, 1.0, 0.5),
			"the second set gets the bottom half")


## A broadcast is a picture like any other: it is sampled into one of the set's own
## materials, so the 4:3/16:9 button reshapes it exactly as it reshapes a console.
## The tuner used to hand the set a finished StandardMaterial3D instead — the only
## route onto the glass that skips _show_sampled — and the button did nothing at
## all on the TV input while working on every other one.
func _d_tv_aspect() -> void:
	var tv := _tv()
	await _wait(30)
	var tuner := _stub_tuner(tv)
	var aerial := await _aerial(["4.1"])
	await _seat_aerial(aerial, tv.get_node("RfPort") as RcaPort)
	tv.set_channel_index(0)
	await _wait(6)
	_check_eq(_shown(tv), tuner.texture, "the set shows the tuner's picture")

	tv.set_widescreen(false)
	await _wait(4)
	var narrow: Variant = _fit_on_glass(tv)
	tv.set_widescreen(true)
	await _wait(4)
	var wide: Variant = _fit_on_glass(tv)
	# Whichever shape the glass is, one of the two settings has to letterbox: the
	# tube cannot be both. Reading the fit off the material that is ACTUALLY on the
	# glass is the whole point — the set kept a fitted material up to date all along,
	# it just was not showing it.
	_ok(narrow != null and wide != null,
		"a broadcast is sampled into a material that carries the fit")
	_ok(narrow != wide, "the aspect button changes the picture's shape: %s vs %s"
		% [narrow, wide])


# ── The aerial, and the one dial it shares with the RF switch ─────────────────

## Give a set a tuner with no libVLC behind it, wired the way _ensure_tuner wires
## the real one.
func _stub_tuner(tv: RetroTV) -> StubTuner:
	var tuner := StubTuner.new()
	tuner.name = "TVTuner"
	tuner.texture = _a_texture(Color.RED)
	tv.add_child(tuner)
	tv._tuner = tuner
	tuner.channels_changed.connect(tv._on_air_channels_changed)
	return tuner


## An Antenna that receives exactly `numbers`, with its base frozen so the lead's
## tether has nothing to haul while the case is looking at something else.
func _aerial(numbers: Array) -> Antenna:
	var aerial := ANTENNA.instantiate() as Antenna
	var lineup := StubLineup.new()
	lineup.name = "TVLineup"
	aerial._lineup = lineup
	aerial.add_child(lineup)
	aerial.position = Vector3(_spawned.size() * 3.0, 1, -1.2)
	(aerial.get_node("Body") as RigidBody3D).freeze = true
	add_child(aerial)
	_spawned.append(aerial)
	lineup.put(numbers)
	await _wait(20)
	return aerial


func _seat_aerial(aerial: Antenna, port: RcaPort) -> void:
	port.pick_up_object(aerial.get_node("PlugB0") as RcaPlug)
	await _wait(35)


## The dial as a viewer would read it off the OSD: "3", "4", and the aerial's own
## numbers, in stepping order.
func _dial_labels(tv: RetroTV) -> Array:
	var air: Array = tv.aerial().lineup().channels if tv.aerial() != null else []
	var out: Array = []
	for stop: Dictionary in tv.rf_dial():
		if stop["kind"] == "rf":
			out.append(str(stop["ch"]))
		else:
			out.append(str(air[int(stop["index"])].get("number", "")))
	return out


## An F connector is keyed to an F socket, and the two of those in the room are the
## hole on the back of a set and the ANT socket on an RF switch. Either reaches the
## set — the second by one hop, which is what that socket is for.
func _w_aerial_sockets() -> void:
	var tv := _tv()
	await _wait(30)
	var aerial := await _aerial(["4.1"])
	var plug := aerial.get_node("PlugB0") as RcaPlug
	_ok(plug.is_in_group("coax_plug") and not plug.is_in_group("composite_plug"),
		"the lead ends in an F connector, which no phono socket will take")
	_ok(aerial.get_node_or_null("PlugA0") == null and aerial.seating().size() == 1,
		"and it has ONE connector: the other end is moulded into the base")
	_check_eq(tv.aerial(), null, "a set with an empty coax socket has no aerial")

	await _seat_aerial(aerial, tv.get_node("RfPort") as RcaPort)
	_check_eq(tv.aerial(), aerial, "seated in the set's own socket, the set has it")
	_check_eq(aerial.reached_set(), tv, "and the aerial knows which set it feeds")
	_ok(not aerial.via_switch(), "directly, not through a switch")
	_ok(aerial.links().is_empty(), "an aerial is not an A/V source: it links nothing")

	await _unplug(plug)
	_check_eq(tv.aerial(), null, "pulled, the set has no aerial again")

	var switch := RF_SWITCH.instantiate() as RfSwitch
	switch.position = Vector3(_spawned.size() * 3.0, 1, -2.0)
	(switch.get_node("Body") as RigidBody3D).freeze = true
	add_child(switch)
	_spawned.append(switch)
	await _wait(20)
	# The aerial goes into the switch FIRST, while the switch reaches nothing: the
	# set then has to find it when the pigtail arrives, and nothing about the
	# aerial's own lead moves to tell it.
	await _seat_aerial(aerial, switch.ant_port())
	_check_eq(aerial.reached_set(), null, "in a switch that is plugged into nothing")
	(tv.get_node("RfPort") as RcaPort).pick_up_object(switch.get_node("PlugB0") as RcaPlug)
	await _wait(35)
	_check_eq(tv.aerial(), aerial, "through the switch's ANT socket, the set has it")
	_ok(aerial.via_switch(), "and the aerial says a switch is in the way")
	_check_eq(tv.rf_dial().size(), RetroTV.RF_CHANNELS.size() + 1,
		"its channel is on the set's dial")


## The whole chain through ScenePersistence, the way a slot load runs it: objects in
## pass 1, plugs seated in pass 2. The aerial is a lead with ONE connector and a
## body the player carries, and both of those are things a lead's save entry had
## never had to describe together — the RF switch has the body, nothing had the
## missing end.
func _w_aerial_round_trip() -> void:
	var tv := _tv()
	await _wait(30)
	var switch := RF_SWITCH.instantiate() as RfSwitch
	switch.position = Vector3(0.3, 0.8, -1.0)
	(switch.get_node("Body") as RigidBody3D).freeze = true
	add_child(switch)
	_spawned.append(switch)
	var aerial := await _aerial(["2.1", "4.1", "10.2"])
	var body := aerial.get_node("Body") as RigidBody3D
	body.global_position = Vector3(0.4, 1.6, -0.3)
	await _wait(4)
	(tv.get_node("RfPort") as RcaPort).pick_up_object(switch.get_node("PlugB0") as RcaPlug)
	await _seat_aerial(aerial, switch.ant_port())
	tv.set_source(RetroTV.Source.RF)
	_check_eq(tv.aerial(), aerial, "wired up: the set has the aerial through the switch")

	var persistence := ScenePersistence.new()
	var objects: Array = persistence._collect_objects(self)
	var entry := {}
	for o: Dictionary in objects:
		if str(o.get("kind", "")) == "antenna":
			entry = o
	_ok(not entry.is_empty(), "the aerial serialises as a lead of kind 'antenna'")
	_check_eq(ScenePersistence._objects_validation_error(objects), "", "and the save validates")
	_check_eq((entry.get("plugs", []) as Array).size(), 1, "with ONE plug record, not two")
	_ok(entry.has("body"), "and the pose of the base, which is what the player carries")
	var saved_at := body.global_position

	await _teardown()
	await _wait(10)
	# No network on the way back in: a restored aerial builds its own lineup.
	Antenna.lineup_override = func() -> TVLineup:
		var lineup := StubLineup.new()
		lineup.put(["2.1", "4.1", "10.2"])
		return lineup
	var spawned: Dictionary = persistence.instantiate_objects(self, objects)
	var tv2: RetroTV = null
	var aerial2: Antenna = null
	for node: Variant in spawned.values():
		_spawned.append(node)
		if node is RetroTV:
			tv2 = node
		elif node is Antenna:
			aerial2 = node
		# Nothing here has a floor under it.
		for b: Node in (node as Node).find_children("*", "RigidBody3D", true, false) + [node]:
			if b is RigidBody3D:
				(b as RigidBody3D).freeze = true
	_ok(tv2 != null and aerial2 != null, "a set and an aerial come back")
	if tv2 == null or aerial2 == null:
		Antenna.lineup_override = Callable()
		return
	_ok((aerial2.get_node("Body") as Node3D).global_position.distance_to(saved_at) < 0.001,
		"the base is where it was left, not at the origin")
	# The stub stays in until the restore has SETTLED: pass 2 seats plugs deferred,
	# and it is the seat that makes the aerial go looking. Lifted a line after
	# instantiate_objects, the restored aerial read the player's real lineup cache
	# and broadcast for a tuner from inside the suite.
	await _wait(45)
	Antenna.lineup_override = Callable()
	_check_eq(tv2.aerial(), aerial2, "and the set has the aerial again, through the switch")
	_ok(aerial2.via_switch(), "by the same route")
	_check_eq(tv2.current_source, RetroTV.Source.RF, "on the aerial input")
	_check_eq(_dial_labels(tv2), ["1", "2", "2.1", "3", "4", "4.1", "10.2"],
		"with the whole dial")


## The N64's RF Modulator (NUS-003): a block on the MULTI OUT with an RCA RF OUT,
## the RF switch's console lead in that, its pigtail in the set's aerial socket.
## Built in the order a player is most likely to get wrong: the switch into the
## LOOSE block first (the control: no N64 on the set), the block into the console
## last. Returns [tv, n64, modulator, switch], or [] when a part is missing.
func _n64_rf_rig() -> Array:
	var tv := _tv()
	var sys := await _n64()
	var multi := sys.find_child("AvMultiOut", true, false) as RcaPort
	var mod := await _spawn_lead(N64_RF_MODULATOR, sys.position + Vector3(0.2, 0.3, -0.3)) as RfModulator
	_ok(multi != null and mod != null and mod.socket() != null,
		"an N64 with its MULTI OUT, and a modulator with its RF OUT")
	if multi == null or mod == null or mod.socket() == null:
		return []
	var switch := RF_SWITCH.instantiate() as RfSwitch
	switch.position = sys.position + Vector3(0.4, 0.3, -0.6)
	(switch.get_node("Body") as RigidBody3D).freeze = true
	add_child(switch)
	_spawned.append(switch)
	await _wait(20)
	mod.socket().pick_up_object(switch.get_node("PlugA0") as RcaPlug)
	await _wait(6)
	(tv.get_node("RfPort") as RcaPort).pick_up_object(switch.get_node("PlugB0") as RcaPlug)
	await _wait(30)
	_check_eq(_which_input(tv, sys), -1, "control: a loose modulator brings no N64 to the set")
	multi.pick_up_object(mod.get_node("PlugA0") as RcaPlug)
	await _wait(35)
	return [tv, sys, mod, switch]


func _w_dc_vga_box() -> void:
	var tv := _tv()
	var sys := await _dreamcast() as RetroSystem
	var multi := sys.find_child("AvMultiOut", true, false) as RcaPort
	if multi == null:
		_skip("this build's Dreamcast has no AV OUT")
		return
	var box := await _spawn_lead(DC_VGA_BOX, Vector3(1.0, 1, -0.5)) as VgaBox
	_ok(not sys.all_forced_options("flycast").has("reicast_cable_type"), "with no box on it, the cable is the player's choice")
	multi.pick_up_object(box.get_node("PlugA0") as RcaPlug)
	await _wait(20)
	_check_eq(box.host(), sys, "the box speaks for the Dreamcast")
	_check_eq(sys.all_forced_options("flycast").get("reicast_cable_type"), "TV (Composite)", "at TV, the console is on a TV cable")
	var mon := TV_SCENE.instantiate() as RetroTV
	mon.tv_model = "crt_plain"
	mon.freeze = true
	mon.position = Vector3(_spawned.size() * 3.0, 1, 0)
	add_child(mon)
	mon.add_to_group("spawned")
	_spawned.append(mon)
	await _wait(30)
	var vga := await _single_lead(VGA_CABLE, box, "VgaOut", mon, "VgaPort")
	await _wait(20)
	_check_eq(_which_input(mon, sys), -1, "at TV, the VGA socket is dead")
	var ins := _input_ports(tv, RetroTV.Source.COMPOSITE_4)
	var phonos := await _spawn_lead(CABLE_SCENE, Vector3(2.0, 1, -0.5))
	for c in 3:
		(box.find_child(["RcaVideo", "RcaL", "RcaR"][c], true, false) as RcaPort).pick_up_object(phonos.get_node("PlugA%d" % c) as RcaPlug)
		(ins[c] as RcaPort).pick_up_object(phonos.get_node("PlugB%d" % c) as RcaPlug)
		await _wait(6)
	await _wait(30)
	_check_eq(_which_input(tv, sys), RetroTV.Source.COMPOSITE_4, "and the phonos carry the picture")
	_ok(AvSource.resolve(sys, true).video_sinks.has(tv), "to the set")
	box.mode_switch().set_value(1.0)
	await _wait(30)
	_check_eq(_which_input(mon, sys), RetroTV.Source.VGA, "at PC, the monitor has it on VGA")
	var feed: AvSource.Feed = AvSource.resolve(sys, true)
	_ok(feed.video_sinks.has(mon) and not feed.video_sinks.has(tv), "and the phono no longer has the picture")
	_check_eq(sys.all_forced_options("flycast").get("reicast_cable_type"), "VGA", "and the console is on a VGA cable")
	_ok(feed.audio_sink == tv, "its sound still leaves by the phonos")
	var persistence := ScenePersistence.new()
	var objects: Array = persistence._collect_objects(self)
	_ok(objects.any(func(o: Dictionary) -> bool: return str(o.get("kind", "")) == "dc_vga_box" and o.has("articulated")),
		"the box is saved, its switch with it")
	_check_eq(ScenePersistence._objects_validation_error(objects), "", "and the save validates")
	_check_eq(vga._seat_of(vga.get_node("PlugA0") as RcaPlug).get("owner"), box, "the VGA lead's seat is under the box")
	await _unplug(box.get_node("PlugA0") as RcaPlug)
	await _wait(10)
	_ok(_which_input(tv, sys) == -1 and _which_input(mon, sys) == -1, "pulled, the Dreamcast leaves both sets")
	_ok(not sys.all_forced_options("flycast").has("reicast_cable_type"), "and the cable is the player's again")


func _w_n64_rf_modulator() -> void:
	var rig: Array = await _n64_rf_rig()
	if rig.is_empty():
		return
	var tv: RetroTV = rig[0]
	var sys: RetroSystem = rig[1]
	var mod: RfModulator = rig[2]
	var switch: RfSwitch = rig[3]
	var rf_out := mod.socket()
	_check_eq(rf_out.direction, RcaPort.Direction.OUT, "RF OUT is an output")
	_check_eq(rf_out.channel, RcaPort.Channel.VIDEO, "carrying the picture")
	_ok(rf_out.rf_feed, "down a modulated feed, picture and sound on one coax")
	_ok(mod.find_child("VerletRope", true, false) == null and mod.get_node_or_null("PlugB0") == null,
		"the block is one plug, with no cord and no far end")
	_check_eq(mod.host(), sys, "seated, the modulator speaks for the N64")
	_check_eq(_which_input(tv, sys), RetroTV.Source.RF, "the N64 is on the set's aerial input")
	var feed: AvSource.Feed = AvSource.resolve(sys, true)
	_ok(feed.video_sinks.has(tv), "the console's own wiring reaches the set")
	_check_eq(feed.audio_sink, tv, "and its sound goes down the same coax")

	# The channel is the BLOCK's: the N64 itself has no slide.
	tv.set_source(RetroTV.Source.RF)
	await _wait(5)
	_check_eq(mod.channel(), 3, "the modulator leaves the factory on CH3")
	_check_eq(sys.get_rf_channel(), 3, "and the console answers with its modulator's channel")
	tv.rf_channel = 3
	await _wait(5)
	_ok(tv.can_paint(sys), "tuned to CH3, the set may paint the N64")
	tv.rf_channel = 4
	await _wait(5)
	_ok(not tv.can_paint(sys), "on CH4 it may not")
	mod.channel_switch().set_value(1.0)
	await _wait(5)
	_check_eq(sys.get_rf_channel(), 4, "slid across, the N64 is on CH4")
	_ok(tv.can_paint(sys), "and the set on CH4 has it")
	var options: Array = sys.controls_state()["rf_options"]
	_ok(options.size() == 2 and options.has(3) and options.has(4),
		"the N64's menu offers the modulator's slide: got %s" % [options])
	sys.set_rf_channel(3)
	await _wait(5)
	_check_eq(mod.channel(), 3, "and the menu moves the slide")

	# Saved under the modulator: the console has no socket of that name.
	var seat: Dictionary = (switch as CompositeCable)._seat_of(switch.get_node("PlugA0") as RcaPlug)
	_check_eq(seat.get("owner"), mod, "a save names the RF switch's seat under the modulator")
	_check_eq(seat.get("port"), "RfOut", "by its own name")
	var own: Dictionary = (mod as CompositeCable)._seat_of(mod.get_node("PlugA0") as RcaPlug)
	_check_eq(own.get("owner"), sys, "and the block's own seat under the console")


func _w_n64_rf_modulator_pulled() -> void:
	var rig: Array = await _n64_rf_rig()
	if rig.is_empty():
		return
	var tv: RetroTV = rig[0]
	var sys: RetroSystem = rig[1]
	var mod: RfModulator = rig[2]
	_check_eq(_which_input(tv, sys), RetroTV.Source.RF, "wired up, the N64 is on the aerial input")
	await _unplug(mod.get_node("PlugA0") as RcaPlug)
	_ok(mod.host() == null, "pulled, the modulator speaks for nobody")
	_check_eq(_which_input(tv, sys), -1, "and the N64 leaves the set")
	_ok(not AvSource.resolve(sys, true).video_sinks.has(tv), "the console knows it reaches no set")
	_check_eq(sys.get_rf_channel(), -1, "and has no channel any more")


## The whole chain through ScenePersistence, the way a slot load runs it: the block
## is saved as a lead seated in the console, the RF switch's plug as seated in the
## block's RF OUT, and the slide as an articulated control.
func _w_n64_rf_modulator_round_trip() -> void:
	var rig: Array = await _n64_rf_rig()
	if rig.is_empty():
		return
	var mod: RfModulator = rig[2]
	mod.set_channel(4)
	await _wait(5)
	var persistence := ScenePersistence.new()
	var objects: Array = persistence._collect_objects(self)
	var entry := {}
	for o: Dictionary in objects:
		if str(o.get("kind", "")) == "n64_rf_modulator":
			entry = o
	_ok(not entry.is_empty(), "the modulator serializes as a lead of kind 'n64_rf_modulator'")
	_check_eq(ScenePersistence._objects_validation_error(objects), "", "and the save validates")
	_check_eq((entry.get("plugs", []) as Array).size(), 1, "with ONE plug record")

	await _teardown()
	await _wait(10)
	var spawned: Dictionary = persistence.instantiate_objects(self, objects)
	var tv2: RetroTV = null
	var sys2: RetroSystem = null
	var mod2: RfModulator = null
	for node: Variant in spawned.values():
		_spawned.append(node)
		if node is RetroTV:
			tv2 = node
		elif node is RetroSystem:
			sys2 = node
		elif node is RfModulator:
			mod2 = node
		# Nothing here has a floor under it.
		for b: Node in (node as Node).find_children("*", "RigidBody3D", true, false) + [node]:
			if b is RigidBody3D:
				(b as RigidBody3D).freeze = true
	_ok(tv2 != null and sys2 != null and mod2 != null, "a set, an N64 and a modulator come back")
	if tv2 == null or sys2 == null or mod2 == null:
		return
	await _wait(90)
	_check_eq(mod2.host(), sys2, "the block is back in the console")
	_check_eq(_which_input(tv2, sys2), RetroTV.Source.RF, "and the N64 on the set's aerial input")
	_check_eq(mod2.channel(), 4, "with the slide where it was left")
	_check_eq(sys2.get_rf_channel(), 4, "which is the channel the console answers")


# ── the regional RF switches ──────────────────────────────────────────────────

## The Famicom's HVC-003 (FamicomRfSwitch): the RXR-003's routing in a white box,
## the aerial on a terminal standing up out of its top. Console lead into the
## Famicom's RF OUT, TV lead into the set, an aerial on the terminal. Returns
## [tv, famicom, switch, aerial], or [] when a part is missing.
func _famicom_hvc003_rig() -> Array:
	var tv := _tv()
	var fc := SYSTEM_SCENE.instantiate() as Node3D
	fc.systemid = "famicom"
	fc.freeze = true
	fc.position = Vector3(_spawned.size() * 3.0 + 2.0, 1, 0)
	add_child(fc)
	fc.add_to_group("spawned")
	_spawned.append(fc)
	await _wait(60)
	var rf_out := fc.find_child("RfOut", true, false) as RcaPort
	var switch := RF_SWITCH_FAMICOM.instantiate() as FamicomRfSwitch
	switch.position = fc.position + Vector3(0.3, 0.3, -0.6)
	(switch.get_node("Body") as RigidBody3D).freeze = true
	add_child(switch)
	_spawned.append(switch)
	await _wait(20)
	_ok(rf_out != null and switch.ant_port() != null,
		"a Famicom with its RF OUT, and an HVC-003 with its aerial terminal")
	if rf_out == null or switch.ant_port() == null:
		return []
	var aerial := await _aerial(["4.1"])
	await _seat_aerial(aerial, switch.ant_port())
	_check_eq(_which_input(tv, fc), -1, "control: a switch in nothing brings no Famicom")
	rf_out.pick_up_object(switch.get_node("PlugA0") as RcaPlug)
	await _wait(6)
	(tv.get_node("RfPort") as RcaPort).pick_up_object(switch.get_node("PlugB0") as RcaPlug)
	await _wait(35)
	return [tv, fc, switch, aerial]


func _w_famicom_rf_switch() -> void:
	var rig: Array = await _famicom_hvc003_rig()
	if rig.is_empty():
		return
	var tv: RetroTV = rig[0]
	var fc: RetroSystem = rig[1]
	var switch: FamicomRfSwitch = rig[2]
	var aerial: Antenna = rig[3]
	_ok(switch is RfSwitch, "the HVC-003 is an RfSwitch, so every switch check finds it")
	_check_eq(_which_input(tv, fc), RetroTV.Source.RF, "the Famicom is on the set's aerial input")
	_check_eq(switch.reached_set(), tv, "and the switch knows which set it reaches")
	var feed: AvSource.Feed = AvSource.resolve(fc, true)
	_check_eq(feed.audio_sink, tv, "with its sound down the same coax")
	# The terminal stands UP out of the top: a seated F plug arrives from +Y and
	# points down into it. Sign, not size: the RXR-003's socket faces +X.
	var port := switch.ant_port()
	_ok(port.global_basis.z.y > 0.99, "the aerial terminal faces up: zone +Z is %s" % port.global_basis.z)
	var plug := aerial.get_node("PlugB0") as RcaPlug
	_ok(plug.global_basis.z.y < -0.99, "and the aerial's plug points down into it: +Z is %s" % plug.global_basis.z)
	_ok(port.global_position.y > (switch.get_node("Body") as Node3D).global_position.y + 0.015,
		"standing above the box's top face")
	_check_eq(tv.aerial(), aerial, "the set has the aerial through the switch's terminal")
	_ok(aerial.via_switch(), "and the aerial says a switch is in the way")
	_check_eq(aerial.reached_set(), tv, "and which set it feeds")
	_check_eq(tv.rf_dial().size(), RetroTV.RF_CHANNELS.size() + 1, "its channel is on the set's dial")

	await _unplug(switch.get_node("PlugB0") as RcaPlug)
	_check_eq(_which_input(tv, fc), -1, "the TV lead pulled, the Famicom leaves the set")
	_check_eq(tv.aerial(), null, "and so does the aerial")
	_check_eq(switch.reached_set(), null, "the switch reaches nothing")


func _w_famicom_rf_switch_round_trip() -> void:
	var rig: Array = await _famicom_hvc003_rig()
	if rig.is_empty():
		return
	var switch: FamicomRfSwitch = rig[2]
	var body := switch.get_node("Body") as RigidBody3D
	body.global_position += Vector3(0.05, 0.0, 0.02)
	await _wait(4)
	var saved_at := body.global_position
	var persistence := ScenePersistence.new()
	var objects: Array = persistence._collect_objects(self)
	var entry := {}
	for o: Dictionary in objects:
		if str(o.get("kind", "")) == "rf_switch_famicom":
			entry = o
	_ok(not entry.is_empty(), "the HVC-003 serializes as a lead of kind 'rf_switch_famicom'")
	_check_eq(ScenePersistence._objects_validation_error(objects), "", "and the save validates")
	_check_eq((entry.get("plugs", []) as Array).size(), 2, "with two plug records")
	_ok(entry.has("body"), "and the box's pose")

	await _teardown()
	await _wait(10)
	Antenna.lineup_override = func() -> TVLineup:
		var lineup := StubLineup.new()
		lineup.put(["4.1"])
		return lineup
	var spawned: Dictionary = persistence.instantiate_objects(self, objects)
	var tv2: RetroTV = null
	var fc2: RetroSystem = null
	var switch2: FamicomRfSwitch = null
	var aerial2: Antenna = null
	for node: Variant in spawned.values():
		_spawned.append(node)
		if node is RetroTV:
			tv2 = node
		elif node is RetroSystem:
			fc2 = node
		elif node is FamicomRfSwitch:
			switch2 = node
		elif node is Antenna:
			aerial2 = node
		for b: Node in (node as Node).find_children("*", "RigidBody3D", true, false) + [node]:
			if b is RigidBody3D:
				(b as RigidBody3D).freeze = true
	_ok(tv2 != null and fc2 != null and switch2 != null and aerial2 != null,
		"a set, a Famicom, an HVC-003 and an aerial come back")
	if tv2 == null or fc2 == null or switch2 == null or aerial2 == null:
		Antenna.lineup_override = Callable()
		return
	await _wait(90)
	Antenna.lineup_override = Callable()
	_ok((switch2.get_node("Body") as Node3D).global_position.distance_to(saved_at) < 0.001,
		"the box is where it was left")
	_check_eq(_which_input(tv2, fc2), RetroTV.Source.RF, "the Famicom is back on the aerial input")
	_check_eq(tv2.aerial(), aerial2, "and the set has the aerial through the switch again")


## The PAL SNSP-003 (PalRfSwitch): no TV lead, the box IS the TV plug. An N64 through
## its RF Modulator, the switch's console lead in the modulator's RF OUT and the
## box straight onto the set's aerial socket, an aerial in the box's far end.
## Returns [tv, n64, switch, aerial], or [] when a part is missing.
func _pal_rf_rig() -> Array:
	var tv := _tv()
	var sys := await _n64()
	var multi := sys.find_child("AvMultiOut", true, false) as RcaPort
	var mod := await _spawn_lead(N64_RF_MODULATOR, sys.position + Vector3(0.2, 0.3, -0.3)) as RfModulator
	var switch := await _spawn_lead(RF_SWITCH_PAL, sys.position + Vector3(0.4, 0.3, -0.6)) as PalRfSwitch
	_ok(multi != null and mod != null and switch != null and switch.ant_port() != null,
		"an N64, its modulator and a PAL switch with its aerial socket")
	if multi == null or mod == null or switch == null or switch.ant_port() == null:
		return []
	var box := switch.get_node("PlugB0") as RcaPlug
	box.freeze = true
	var aerial := await _aerial(["4.1"])
	await _seat_aerial(aerial, switch.ant_port())
	mod.socket().pick_up_object(switch.get_node("PlugA0") as RcaPlug)
	await _wait(6)
	multi.pick_up_object(mod.get_node("PlugA0") as RcaPlug)
	await _wait(10)
	_check_eq(_which_input(tv, sys), -1, "control: a switch on no set brings the N64 to none")
	(tv.get_node("RfPort") as RcaPort).pick_up_object(box)
	await _wait(35)
	return [tv, sys, switch, aerial]


func _w_pal_rf_switch() -> void:
	var rig: Array = await _pal_rf_rig()
	if rig.is_empty():
		return
	var tv: RetroTV = rig[0]
	var sys: RetroSystem = rig[1]
	var switch: PalRfSwitch = rig[2]
	var aerial: Antenna = rig[3]
	var box := switch.get_node("PlugB0") as RcaPlug
	_ok(switch is RfSwitch, "the SNSP-003 is an RfSwitch, so every switch check finds it")
	_ok(switch.get_node_or_null("Body") == null and switch.get_node_or_null("TvRope") == null,
		"it has no TV lead and no separate body: the box is its TV plug")
	_ok(box.is_in_group("coax_plug"), "and the box is an F plug, which the set's socket takes")
	_check_eq(box.seated_port(), tv.get_node("RfPort") as Port, "seated in the set, not in its own socket")
	_check_eq(_which_input(tv, sys), RetroTV.Source.RF, "the N64 is on the set's aerial input")
	_check_eq(switch.reached_set(), tv, "and the switch knows which set it is on")
	# Seated, the box stands upright (glTF +Y up) with its barrel into the set.
	var zone := tv.get_node("RfPort") as Node3D
	_ok(box.global_basis.y.dot(tv.global_basis.y) > 0.99, "the box stands upright on the set: +Y is %s" % box.global_basis.y)
	_ok(box.global_basis.z.dot(zone.global_basis.z) < -0.99, "with its barrel pointing into the socket")
	_check_eq(tv.aerial(), aerial, "the set has the aerial through the box's own socket")
	_ok(aerial.via_switch(), "and the aerial says a switch is in the way")
	_check_eq(aerial.reached_set(), tv, "and which set it feeds")
	var port := switch.ant_port()
	_ok(port.global_basis.z.dot(box.global_basis.z) < -0.99,
		"the aerial socket faces away from the set, on the box's far end")

	await _unplug(box)
	_check_eq(_which_input(tv, sys), -1, "pulled off the set, the N64 leaves it")
	_check_eq(tv.aerial(), null, "and so does the aerial")
	_check_eq(switch.reached_set(), null, "the switch reaches nothing")
	_check_eq(port.seated_plug(), aerial.get_node("PlugB0"), "while the aerial stays in the box")


func _w_pal_rf_switch_round_trip() -> void:
	var rig: Array = await _pal_rf_rig()
	if rig.is_empty():
		return
	var persistence := ScenePersistence.new()
	var objects: Array = persistence._collect_objects(self)
	var entry := {}
	for o: Dictionary in objects:
		if str(o.get("kind", "")) == "rf_switch_pal":
			entry = o
	_ok(not entry.is_empty(), "the SNSP-003 serializes as a lead of kind 'rf_switch_pal'")
	_check_eq(ScenePersistence._objects_validation_error(objects), "", "and the save validates")
	_check_eq((entry.get("plugs", []) as Array).size(), 2, "with two plug records: the console plug and the box")
	_ok(not entry.has("body"), "and no body pose: the box is a plug")

	await _teardown()
	await _wait(10)
	Antenna.lineup_override = func() -> TVLineup:
		var lineup := StubLineup.new()
		lineup.put(["4.1"])
		return lineup
	var spawned: Dictionary = persistence.instantiate_objects(self, objects)
	var tv2: RetroTV = null
	var sys2: RetroSystem = null
	var switch2: PalRfSwitch = null
	var aerial2: Antenna = null
	for node: Variant in spawned.values():
		_spawned.append(node)
		if node is RetroTV:
			tv2 = node
		elif node is RetroSystem:
			sys2 = node
		elif node is PalRfSwitch:
			switch2 = node
		elif node is Antenna:
			aerial2 = node
		for b: Node in (node as Node).find_children("*", "RigidBody3D", true, false) + [node]:
			if b is RigidBody3D:
				(b as RigidBody3D).freeze = true
	_ok(tv2 != null and sys2 != null and switch2 != null and aerial2 != null,
		"a set, an N64, a PAL switch and an aerial come back")
	if tv2 == null or sys2 == null or switch2 == null or aerial2 == null:
		Antenna.lineup_override = Callable()
		return
	await _wait(90)
	Antenna.lineup_override = Callable()
	_check_eq(switch2.reached_set(), tv2, "the box is back on the set")
	_check_eq(_which_input(tv2, sys2), RetroTV.Source.RF, "and the N64 on its aerial input")
	_check_eq(tv2.aerial(), aerial2, "with the aerial through the box again")


## An HVC-001 wears a CH1/CH2 slide beside its RF socket, and a set only shows the
## machine on the channel it says. It used to answer -1 — "no such switch" — which
## RetroTV treats as a match, so a Famicom appeared whatever the set was tuned to.
func _w_famicom_channel() -> void:
	var tv := _tv()
	var fc := SYSTEM_SCENE.instantiate() as Node3D
	fc.systemid = "famicom"
	fc.freeze = true
	fc.position = Vector3(9.0, 1, 0)
	add_child(fc)
	fc.add_to_group("spawned")
	_spawned.append(fc)
	await _wait(60)
	var slide := fc.find_child("ChannelSlide", true, false) as VRSlider
	_ok(slide != null, "the rear panel has a working channel slide")
	if slide == null:
		return
	_check_eq(slide.steps, 2, "with two detents")
	_check_eq(fc.get_rf_channel(), 1, "it leaves the factory on CH1")
	await _single_lead(RF_SWITCH, fc, "RfOut", tv, "RfPort")
	tv.set_source(RetroTV.Source.RF)
	await _wait(5)

	_check_eq(tv.rf_channel, 3, "the set is on CH3, where an NES would be")
	_ok(not tv.can_paint(fc), "so the Famicom, on CH1, is not shown")
	tv.rf_channel = 1
	await _wait(3)
	_ok(tv.can_paint(fc), "tuned to CH1, it is")

	slide.set_value(1.0)
	await _wait(3)
	_check_eq(fc.get_rf_channel(), 2, "slid across, the machine is on CH2")
	_ok(not tv.can_paint(fc), "and a set still on CH1 has lost it")
	tv.rf_channel = 2
	await _wait(3)
	_ok(tv.can_paint(fc), "until it follows to CH2")

	# The slide is a pose, and ScenePersistence saves every VRSlider that is not a
	# power switch — so where it was left comes back with the room.
	var controls: Array = ScenePersistence.new()._serialize_articulated_controls(fc)
	var saved := false
	for rec: Dictionary in controls:
		if str(rec.get("path", "")).ends_with("ChannelSlide") and float(rec.get("value", 0.0)) > 0.5:
			saved = true
	_ok(saved, "and the slide's position is written into a save")


## Tab (or the left stick, in a headset) opens the menu of whatever the pointer
## finds by walking UP from what it hit to the first pickable or menu owner. On an
## aerial that is the base — a pickable — so the base has to answer the verb itself,
## or the aerial opens the lock-only menu and the tuner settings cannot be reached.
func _w_aerial_menu() -> void:
	var aerial := await _aerial(["4.1"])
	var node: Node = aerial.get_node("Body/PointerArea")
	while node != null and not (node.has_method("toggle_options_ui") or node is XRToolsPickable):
		node = node.get_parent()
	_check_eq(node, aerial.get_node("Body"), "the pointer's walk stops at the base")
	_ok(node != null and node.has_method("toggle_options_ui"),
		"which opens the aerial's own menu, not the generic one")

	var ui := TV_OPTIONS_UI.instantiate() as TVOptions2D
	for gone: String in ["channel_selected", "tuner_settings_changed", "channels_refresh_requested"]:
		_ok(not ui.has_signal(gone), "the television's menu no longer has %s" % gone)
	ui.free()
	var mine := AntennaOptions2D.new()
	for kept: String in ["channel_selected", "tuner_settings_changed", "channels_refresh_requested"]:
		_ok(mine.has_signal(kept), "the aerial's menu has %s" % kept)
	mine.free()


# ── The set's menu: its buttons as controls ──────────────────────────────────

## The TV menu wired the way TVOptionsPanel wires it, with the panel's own dispatch,
## so a press here is the press a player makes.
func _menu_for(tv: RetroTV) -> TVOptions2D:
	var ui := TV_OPTIONS_UI.instantiate() as TVOptions2D
	add_child(ui)
	_spawned.append(ui)
	await _wait(2)
	tv._options_panel._tv = tv
	ui.control_requested.connect(tv._options_panel._on_control_requested)
	ui.populate_controls(tv.menu_state())
	return ui


func _menu_row(tv: RetroTV, source: int) -> Dictionary:
	for row: Dictionary in tv.menu_state()["inputs"]:
		if int(row["source"]) == source:
			return row
	return {}


func _m_inputs() -> void:
	var tv := _tv()
	await _wait(30)
	var src := StubSource.new()
	src.name = "TestDeck"
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_2, src)
	_check_eq(_menu_row(tv, RetroTV.Source.COMPOSITE_2).get("device"), "Test Deck",
		"Composite 2 names the machine plugged into it")
	_check_eq(_menu_row(tv, RetroTV.Source.COMPOSITE_1).get("device"), "",
		"an empty input names nothing")
	_check_eq(_menu_row(tv, RetroTV.Source.COMPOSITE_1).get("name"), "COMPOSITE 1",
		"and is still listed, by the name SOURCE gives it")
	_ok(_menu_row(tv, RetroTV.Source.TV).is_empty(), "the retired tuner input is not listed")
	var ui := await _menu_for(tv)
	var b := ui._input_buttons.get(RetroTV.Source.COMPOSITE_2) as Button
	_ok(b != null and b.text.contains("Test Deck"), "the input's button says what is on it")

	# A cabinet with only a DE-15 lists only that.
	var mon := TV_SCENE.instantiate() as RetroTV
	mon.tv_model = "crt_plain"
	mon.freeze = true
	mon.position = Vector3(6, 1, 0)
	add_child(mon)
	_spawned.append(mon)
	await _wait(30)
	var sources: Array = (mon.menu_state()["inputs"] as Array).map(
		func(r: Dictionary) -> int: return int(r["source"]))
	_check_eq(sources, [RetroTV.Source.VGA], "a monitor's menu lists its one socket")


func _m_buttons() -> void:
	var tv := _tv()
	await _wait(30)
	var src := StubSource.new()
	src.texture = _a_texture()
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_1, src)
	var ui := await _menu_for(tv)

	(ui._input_buttons[RetroTV.Source.COMPOSITE_3] as Button).pressed.emit()
	_check_eq(tv.get_source(), RetroTV.Source.COMPOSITE_3, "an input's button selects it")
	ui._aspect_opt.item_selected.emit(1)
	_check_eq(tv.widescreen, true, "Picture shape 16:9 widens the set")
	ui._audio_out_opt.item_selected.emit(RetroTV.AudioOut.STEREO)
	_check_eq(tv.audio_out, RetroTV.AudioOut.STEREO, "Audio output reaches the set")
	ui._audio_mode_opt.item_selected.emit(2)
	_check_eq(tv.audio_mode, 2, "the speaker switch reaches the set")
	ui._mute_btn.pressed.emit()
	_check_eq(tv.is_muted(), true, "MUTE mutes")
	ui._mute_btn.pressed.emit()
	_check_eq(tv.is_muted(), false, "and again unmutes")
	var before := tv.volume()
	var vol_down: Button = null
	for k in ui._volume_val.get_parent().get_children():
		if k is Button and (k as Button).text == "VOL −":
			vol_down = k
	_ok(vol_down != null, "the volume row has a VOL- key")
	if vol_down:
		vol_down.pressed.emit()
	_ok(tv.volume() < before, "VOL- turns the set down (%.2f -> %.2f)" % [before, tv.volume()])
	ui._crt_sw.button_pressed = false
	_check_eq(tv.crt_enabled, false, "the CRT switch turns the tube stage off")
	ui._power_sw.button_pressed = false
	_check_eq(tv.menu_state()["on"], false, "the power switch turns the set off")
	ui._power_sw.button_pressed = true
	_check_eq(tv.menu_state()["on"], true, "and on again")

	# Populating must never press anything: a switch set from the state is not a
	# player flipping it.
	tv.set_crt_enabled(true)
	var was_on: bool = tv.menu_state()["on"]
	ui.populate_controls(tv.menu_state())
	ui.populate_controls(tv.menu_state())
	_check_eq(tv.menu_state()["on"], was_on, "re-populating leaves the power alone")
	_check_eq(tv.crt_enabled, true, "and the CRT filter")
	_check_eq(ui._ch_up_btn.disabled, true, "CH+ is dead off the aerial input")


## Both of the miswirings the routing cases above model, on two inputs of one set:
## the audio pair swapped on Composite 1, the picture in the left jack on Composite 2.
## A correctly wired input beside them must say nothing.
func _m_crossed() -> void:
	var tv := _tv()
	var deck := _deck()
	var deck2 := _deck()
	var deck3 := _deck()
	await _wait(30)
	var outs := _out_ports(deck)
	var ins := _input_ports(tv, RetroTV.Source.COMPOSITE_1)
	await _lead([[0, outs[0], ins[0]], [1, outs[1], ins[2]], [2, outs[2], ins[1]]])
	var outs2 := _out_ports(deck2)
	var ins2 := _input_ports(tv, RetroTV.Source.COMPOSITE_2)
	await _lead([[0, outs2[0], ins2[1]], [2, outs2[2], ins2[2]]])
	var outs3 := _out_ports(deck3)
	var ins3 := _input_ports(tv, RetroTV.Source.COMPOSITE_3)
	await _lead([[0, outs3[0], ins3[0]], [1, outs3[1], ins3[1]], [2, outs3[2], ins3[2]]])

	_check_eq(_menu_row(tv, RetroTV.Source.COMPOSITE_1).get("wiring"), ["L in R", "R in L"],
		"a swapped pair names both cords")
	_check_eq(_menu_row(tv, RetroTV.Source.COMPOSITE_2).get("wiring"), ["VIDEO in L"],
		"the picture in the left jack is named")
	_check_eq(_menu_row(tv, RetroTV.Source.COMPOSITE_3).get("wiring"), [],
		"a lead wired right says nothing")
	var ui := await _menu_for(tv)
	var b := ui._input_buttons.get(RetroTV.Source.COMPOSITE_1) as Button
	_ok(b != null and b.text.contains("Crossed: L in R, R in L"),
		"the input's button says so: %s" % (b.text if b else "<none>"))
	var ok3 := ui._input_buttons.get(RetroTV.Source.COMPOSITE_3) as Button
	_ok(ok3 != null and not ok3.text.contains("Crossed"), "and the good one does not")

	# Put the pair right, as a player does: both plugs out of the set, back in the
	# right way round. The warning has to go with it (it did not, in the room).
	var plug_l := ins[2].seated_plug() as RcaPlug
	var plug_r := ins[1].seated_plug() as RcaPlug
	_ok(plug_l != null and plug_r != null, "both crossed plugs are found at the set")
	if plug_l == null or plug_r == null:
		return
	await _unplug(plug_l)
	await _unplug(plug_r)
	_check_eq(_menu_row(tv, RetroTV.Source.COMPOSITE_1).get("wiring"), [],
		"with the pair pulled, nothing is crossed")
	plug_l.freeze = false
	plug_r.freeze = false
	ins[1].pick_up_object(plug_l)
	await _wait(6)
	ins[2].pick_up_object(plug_r)
	await _wait(25)
	_check_eq(ins[1].seated_plug(), plug_l, "the L plug is in the L jack now")
	_check_eq(_menu_row(tv, RetroTV.Source.COMPOSITE_1).get("wiring"), [],
		"and the set no longer calls the pair crossed")
	var panel := tv._options_panel
	panel._refresh_controls()
	ui.populate_controls(panel._controls_state)
	b = ui._input_buttons.get(RetroTV.Source.COMPOSITE_1) as Button
	_ok(b != null and not b.text.contains("Crossed"),
		"and the menu's row drops the warning: %s" % (b.text if b else "<none>"))


## The machine's side: an NES, which has RESET and a CH3/CH4 slide and no drive,
## cabled to Composite 2 with its picture cord in the L jack and its one (mono)
## audio cord in the R jack. The picture is wrong and is named; the mono sound plays
## from either jack, so it is not. Never powered on — a suite starts no core.
func _m_machine() -> void:
	var tv := _tv()
	var nes := SYSTEM_SCENE.instantiate() as RetroSystem
	nes.systemid = "nes"
	nes.model_id = "nes"          # the detailed shell: only it moulds the RF slide
	nes.freeze = true
	nes.position = Vector3(6.0, 1, 0)
	add_child(nes)
	nes.add_to_group("spawned")
	_spawned.append(nes)
	await _wait(180)
	if nes.find_child("RfOut", true, false) == null:
		_skip("this build's NES has no RF panel")
		return
	var outs := _out_ports(nes)
	var ins := _input_ports(tv, RetroTV.Source.COMPOSITE_2)
	await _lead([[0, outs[0], ins[1]], [1, outs[1], ins[2]]])

	var state := nes.controls_state()
	_check_eq(state["rf_options"], [3, 4], "the NES offers its CH3/CH4 slide")
	_check_eq(state["eject"], "", "a cartridge console has no OPEN row")
	_check_eq(state["has_reset"], true, "and does have RESET")
	_check_eq(state["on"], false, "it starts switched off")
	_check_eq(state["display"], "TV, COMPOSITE 2 (no picture)",
		"with its picture cord in an audio jack it finds the set by its cords, and says so")
	_check_eq(state["wiring"], ["VIDEO in L"],
		"the picture in an audio jack is named, the mono sound in R is not")

	var ui := (load("res://Scenes/UI/core_options_2d.tscn") as PackedScene).instantiate() \
		as CoreOptions2D
	add_child(ui)
	_spawned.append(ui)
	await _wait(2)
	ui.populate_controls(state)
	_check_eq(ui._tabs.get_tab_title(0), "Controls", "Controls is the menu's first tab")
	_ok(ui._ctl_rf.visible and ui._ctl_reset.visible and not ui._ctl_eject.visible,
		"the rows are the NES's own: RF and RESET, no OPEN")
	_ok(ui._ctl_reset.disabled, "RESET is dead while the machine is off")
	_ok(not ui._volume_box.visible and not ui._video_out_row.visible,
		"a console shows no handheld's Volume or Video Out rows")
	_ok(ui._ctl_wiring.visible and ui._ctl_wiring.text.contains("VIDEO in L"),
		"the wrong cord is named: %s" % ui._ctl_wiring.text)
	_ok(ui._volume_box.get_parent().get_parent() == ui._controls_scroll,
		"a handheld's Volume row lives on the Controls tab now")

	# Through the panel, as a press on the row: the console's own slide moves.
	var panel := nes._options_panel as CoreOptionsPanel
	panel._system = nes
	ui.control_requested.connect(panel._on_control_requested)
	ui._ctl_rf.item_selected.emit(4)
	_check_eq(nes.get_rf_channel(), 4, "the RF row moves the console's switch to CH4")
	ui._ctl_rf.item_selected.emit(3)
	_check_eq(nes.get_rf_channel(), 3, "and back")

	# Debug: switched off, the core is never asked (most of its getters assume it
	# is there), and the tab says so instead of showing zeros.
	var dbg := nes.debug_state()
	_check_eq(dbg.size(), 1, "an off machine's Debug page is the Machine section alone")
	_check_eq(dbg[0][1][0], ["Power", "Off"], "and it says the machine is off")
	ui.populate_debug(dbg)
	_check_eq(ui._tabs.get_tab_title(ui._debug_tab_idx), "Debug", "the menu has a Debug tab")
	_ok(ui._debug_rows.values.size() == (dbg[0][1] as Array).size()
		and ui._debug_rows.values[0].text == "Off", "which shows those rows")
	_check_eq(state["rows"], [], "a stock model offers no rows of its own")


## RetroSystemModel.menu_rows, as a mod's model offers them: rows with no tab go
## under Volume on Controls, a named tab is made before Debug (which stays last) and
## goes again when no row names it, a value change touches no widget but its own,
## and every change asks for row:<id>. A suite mounts no mods, so the rows are
## handed to the menu as controls_state would carry them.
func _m_model_rows() -> void:
	var ui := (load("res://Scenes/UI/core_options_2d.tscn") as PackedScene).instantiate() \
		as CoreOptions2D
	add_child(ui)
	_spawned.append(ui)
	await _wait(2)
	var asked: Array = []
	ui.control_requested.connect(func(id: String, v: Variant) -> void: asked.append([id, v]))
	var tabs_before := ui._tabs.get_tab_count()
	var rows: Array = [
		{"id": "contrast", "label": "Contrast", "value": 0.5},
		{"id": "light", "label": "Backlight", "kind": "toggle", "value": false},
		{"id": "head", "label": "Cartridge", "kind": "header", "tab": "Link"},
		{"id": "mode", "label": "Mode", "kind": "choice", "tab": "Link",
			"options": [["Off", 0], ["Printer", 1]], "value": 1},
		{"id": "serial", "label": "Serial", "kind": "text", "tab": "Link", "value": "DMG-01"},
		{"id": "pair", "label": "PAIR", "kind": "button", "tab": "Link"},
	]
	ui.populate_controls({"rows": rows})
	await _wait(1)
	_ok(ui._ctl_rows.visible and ui._ctl_rows.get_child_count() > 0
		and ui._ctl_rows.get_parent() == ui._volume_box.get_parent()
		and ui._ctl_rows.get_index() == ui._volume_box.get_index() + 1,
		"rows with no tab sit on Controls, right under Volume")
	_check_eq(ui._tabs.get_tab_count(), tabs_before + 1, "one tab of the model's own is made")
	var link := ui._tabs.get_tab_count() - 2
	_check_eq(ui._tabs.get_tab_title(link), "Link", "named as its rows say")
	_check_eq(ui._debug_tab_idx, ui._tabs.get_tab_count() - 1, "and Debug is still the last tab")
	_check_eq(ui._tabs.get_tab_title(ui._debug_tab_idx), "Debug", "and its index still finds it")
	_check_eq(asked, [], "building the rows asks for nothing")
	var w: Dictionary = ui._ctl_row_widgets
	_check_eq((w["contrast"]["readout"] as Label).text, "50%", "a slider reads as a percent by default")
	_check_eq((w["serial"]["readout"] as Label).text, "DMG-01", "a text row shows its value")
	_check_eq((w["mode"]["widget"] as VRDropdown).get_selected_id(), 1, "a choice shows its value")
	ui._tabs.current_tab = link
	_ok(ui._active_scroll != null and ui._active_scroll.is_ancestor_of(w["mode"]["widget"]),
		"on its tab, the stick scrolls that tab")

	var slider := w["contrast"]["widget"] as HSlider
	slider.value = 0.75
	(w["light"]["widget"] as VRToggle).button_pressed = true
	(w["mode"]["widget"] as VRDropdown).item_selected.emit(0)
	(w["pair"]["widget"] as Button).pressed.emit()
	_check_eq(asked, [["row:contrast", 0.75], ["row:light", true], ["row:mode", 0], ["row:pair", null]],
		"each row asks for row:<id> with its value")

	asked.clear()
	rows[0]["value"] = 0.25
	rows[4]["value"] = "CGB-001"
	ui.populate_controls({"rows": rows})
	_ok(is_instance_valid(slider) and ui._ctl_row_widgets["contrast"]["widget"] == slider
		and is_equal_approx(slider.value, 0.25) and (w["serial"]["readout"] as Label).text == "CGB-001",
		"a new value moves the same widgets, nothing rebuilt")
	_check_eq(asked, [], "and asks for nothing back")

	ui.populate_controls({"rows": rows.slice(0, 2)})
	await _wait(1)
	_check_eq(ui._tabs.get_tab_count(), tabs_before, "with no row naming it, the model's tab goes")
	_check_eq(ui._tabs.get_tab_title(ui._debug_tab_idx), "Debug", "and Debug is found again")
	ui.populate_controls({})
	_ok(not ui._ctl_rows.visible, "with no rows at all, nothing shows under Volume")


## The Panasonic CT-20D10B (a mod) keeps only its L/R audio outs and disables the
## other four sockets. Done here to the stock set the same way, because a suite
## mounts no mods. The stock set, untouched, is the control: it keeps all three.
func _m_stereo_only_set() -> void:
	var stock := _tv()
	var tv := _tv()
	await _wait(30)
	_check_eq(stock._audio.audio_out_options(), [0, 1, 2] as Array[int],
		"the stock set, with all six outputs, has all three positions")
	for n in ["SpeakerOutC", "SpeakerOutLfe", "SpeakerOutSl", "SpeakerOutSr"]:
		var port := tv.get_node(n) as RcaPort
		port.enabled = false
		port.hide()
	_check_eq(tv.audio().audio_out_options(), [0, 1] as Array[int],
		"an L/R pair alone gives TV SPEAKERS and STEREO OUT, no SURROUND")

	var seen := {}
	for i in 6:
		tv.remote_audio_out_cycle()
		seen[tv.audio_out] = true
	_check_eq(seen.has(RetroTV.AudioOut.SURROUND), false,
		"the AUDIO OUTPUT key never lands on SURROUND")
	_check_eq(seen.size(), 2, "and still reaches both positions it has")
	tv.set_audio_out(RetroTV.AudioOut.SURROUND)
	_check_eq(tv.audio_out, RetroTV.AudioOut.STEREO,
		"a peer or an old save asking for SURROUND lands on STEREO OUT")
	tv.restore_control_state({"audio_out": RetroTV.AudioOut.SURROUND})
	_check_eq(tv.audio_out, RetroTV.AudioOut.STEREO, "and so does a restore")

	var ui := await _menu_for(tv)
	var shown: Array = (ui._audio_out_opt._options as Array).map(
		func(c: Array) -> int: return int(c[1]))
	_check_eq(shown, [0, 1], "the menu's Audio output row lists only those two")
	tv.set_audio_out(RetroTV.AudioOut.TV_SPEAKERS)


## The decks' Debug tabs, as far as a suite can take them: nothing in either deck
## (playing real media is media_debug_probe's), a VCR cabled with its pair crossed.
func _m_deck_debug() -> void:
	var tv := _tv()
	var deck := _deck()
	await _wait(30)
	var outs := _out_ports(deck)
	var ins := _input_ports(tv, RetroTV.Source.COMPOSITE_1)
	await _lead([[0, outs[0], ins[0]], [1, outs[1], ins[2]], [2, outs[2], ins[1]]])
	var dbg := deck.debug_state()
	var rows := {}
	for s: Array in dbg:
		for r: Array in s[1]:
			rows["%s/%s" % [s[0], r[0]]] = str(r[1])
	_check_eq(rows.get("Tape/Tape"), "(none in the deck)", "an empty VCR says it has no tape")
	_check_eq(rows.get("Deck/Showing on"), "TV, COMPOSITE 1", "and which input of which set it reaches")
	_check_eq(rows.get("Deck/Cords"), "crossed: L in R, R in L", "and that its pair is crossed there")
	_ok(rows.has("Playback/State") and rows.has("Audio output/Output"),
		"the player's sections are there with nothing playing")

	var ui := (load("res://Scenes/UI/vcr_options_2d.tscn") as PackedScene).instantiate() as VCROptions2D
	add_child(ui)
	_spawned.append(ui)
	await _wait(2)
	ui.populate_debug(dbg)
	_check_eq(ui._tabs.get_tab_title(2), "Debug", "the VCR menu has a Debug tab")
	_check_eq(ui._debug_rows.values.size(), rows.size(), "showing every row")

	var cas := (load("res://Scenes/Objects/appliances/cassette_player.tscn") as PackedScene) 		.instantiate() as RetroAudioPlayer
	cas.freeze = true
	cas.position = Vector3(9, 1, 0)
	add_child(cas)
	_spawned.append(cas)
	await _wait(10)
	var adbg := cas.debug_state()
	_check_eq(adbg[0][1][0], ["In the deck", "(nothing)"], "an empty cassette deck says so")
	var aui := (load("res://Scenes/UI/audio_options_2d.tscn") as PackedScene).instantiate() 		as AudioOptions2D
	add_child(aui)
	_spawned.append(aui)
	await _wait(2)
	aui.populate_debug(adbg)
	_check_eq(aui._tabs.get_tab_title(1), "Debug", "the audio deck menu has a Debug tab")


func _m_follows() -> void:
	var tv := _tv()
	await _wait(30)
	var src := StubSource.new()
	src.texture = _a_texture()
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_1, src)
	var ui := await _menu_for(tv)
	_check_eq(ui._stereo_opt.visible, false, "no 3D row without a 3D source")

	var sbs := StubSource.new()
	sbs.texture = _a_texture()
	sbs.stage = {"shader": WINDOW_SHADER,
		"params": {"source_rect": Vector4(0.0, 0.0, 1.0, 1.0), "eye_shift": 0.02}}
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_2, sbs)
	await _wait(4)
	_check_eq(tv.has_stereo_source(), true, "a stereo stage is a 3D source")
	var panel := tv._options_panel
	panel._refresh_controls()
	ui.populate_controls(panel._controls_state)
	_check_eq(ui._stereo_opt.visible, true, "the 3D row appears with it")
	ui._stereo_opt.item_selected.emit(1)
	_check_eq(tv.stereo_mode, 1, "and picks the eye")

	# A cap pressed on the bezel while the menu is open: the panel's poll sees it.
	tv.toggle_aspect()
	var seen_before: bool = panel._controls_state.get("widescreen", false)
	panel._refresh_controls()
	_ok(panel._controls_state.get("widescreen") != seen_before,
		"the menu's state follows a press it did not make")
	ui.populate_controls(panel._controls_state)
	_check_eq(ui._aspect_opt.get_selected_id(), 1 if tv.widescreen else 0,
		"and the Picture shape row shows it")


func _d_dial_bare() -> void:
	var tv := _tv()
	await _wait(30)
	tv.set_source(RetroTV.Source.RF)
	await _wait(4)
	_check_eq(_dial_labels(tv), ["1", "2", "3", "4"],
		"the consoles' four channels — a Famicom's two and an NES's two — and no others")
	_check_eq(tv.rf_channel, 3, "a set that has never been tuned stands on CH3")
	var walked: Array = []
	for i in 4:
		tv._on_channel_up()
		walked.append(tv.rf_channel)
	_check_eq(walked, [4, 1, 2, 3], "CH+ walks them and wraps back")
	_ok(not tv.showing_broadcast() and tv.rf_air_index == -1,
		"no broadcast channel is ever reached")
	_check_eq(tv.tuner(), null, "and no tuner was built to find that out")


## 10.2 is in the list to catch a STRING sort, which files it between 1 and 2; "3"
## and "4" are the switch's, merged in by number rather than bolted on either end.
func _d_dial_merged() -> void:
	var tv := _tv()
	await _wait(30)
	var tuner := _stub_tuner(tv)
	var aerial := await _aerial(["10.2", "2.1", "4.1"])
	await _seat_aerial(aerial, tv.get_node("RfPort") as RcaPort)
	tv.set_source(RetroTV.Source.RF)
	await _wait(4)
	_check_eq(_dial_labels(tv), ["1", "2", "2.1", "3", "4", "4.1", "10.2"],
		"one dial, in the order the numbers fall")

	tv.rf_channel = 3
	var walked: Array = []
	for i in 7:
		tv._on_channel_up()
		walked.append(str(tuner.current_channel().get("number", ""))
			if tv.showing_broadcast() else str(tv.rf_channel))
	_check_eq(walked, ["4", "4.1", "10.2", "1", "2", "2.1", "3"],
		"CH+ walks it and wraps, crossing between the consoles' channels and the aerial's")
	tv._on_channel_down()
	_ok(tv.showing_broadcast()
		and str(tuner.current_channel().get("number", "")) == "2.1",
		"CH- from 3 lands on the broadcast channel below it")
	_ok(tuner.is_active(), "and the tuner is playing")
	tv.set_source(RetroTV.Source.COMPOSITE_1)
	_ok(not tuner.is_active(), "leaving the aerial input stops it")
	tv.set_source(RetroTV.Source.RF)
	_ok(tuner.is_active() and str(tuner.current_channel().get("number", "")) == "2.1",
		"coming back comes back to the channel that was on")


## The aerial socket can have a console AND an aerial on it at once, and the dial —
## not SOURCE — decides between them.
func _d_dial_arbitration() -> void:
	var tv := _tv()
	await _wait(30)
	var tuner := _stub_tuner(tv)
	var aerial := await _aerial(["4.1"])
	await _seat_aerial(aerial, tv.get_node("RfPort") as RcaPort)
	var console := StubSource.new()
	console.texture = _a_texture(Color.GREEN)
	console.rf_channel = 3
	tv.rf_channel = 3
	await _seat_stub(tv, RetroTV.Source.RF, console)
	await _wait(6)
	_check_eq(_shown(tv), console.texture, "on CH3 the console has the glass")
	_ok(tv.can_paint(console), "and may paint")

	tv.set_channel_index(0)
	await _wait(6)
	_ok(tv.showing_broadcast(), "on 4.1 the set is showing a broadcast")
	_check_eq(_shown(tv), tuner.texture, "which is the tuner's picture")
	_ok(not tv.can_paint(console), "the console, a channel away, may NOT paint")
	_check_eq(tv.selected_input(), -1, "and is not the selected host")
	_ok(not console.volumes.is_empty() and console.volumes[-1] == 0.0,
		"nor heard: got %s" % [console.volumes])
	_ok(tv.audio().tuner_volume() > 0.0, "while the tuner is")

	tv.rf_channel = 4
	tv._on_channel_down()        # 4.1 -> 4
	tv._on_channel_down()        # 4 -> 3
	await _wait(6)
	_ok(not tv.showing_broadcast() and tv.rf_channel == 3, "back down the dial to CH3")
	_check_eq(_shown(tv), console.texture, "the console has the glass again")
	_ok(console.volumes[-1] > 0.0, "and is heard again")
	_check_eq(tv.audio().tuner_volume(), 0.0, "and the tuner is not")


func _d_channel_guide() -> void:
	var tv := _tv()
	await _wait(30)
	_stub_tuner(tv)
	_ok(not tv.remote_cell_enabled("menu"), "no guide without an aerial")
	var aerial := await _aerial([])
	await _seat_aerial(aerial, tv.get_node("RfPort") as RcaPort)
	_ok(tv.remote_cell_enabled("menu"), "an aerial enables GUIDE")
	var remote := preload("res://Scenes/Objects/appliances/tv_remote.tscn").instantiate() as TVRemote
	remote.freeze = true
	add_child(remote)
	_spawned.append(remote)
	remote._target = tv
	remote._rebuild_grid()
	_check_eq(remote.press_key("KeyMenu"), "menu", "MENU opens the guide")
	var guide := tv.osd().guide
	_ok(guide.visible and not tv.remote_cell_enabled("ok"), "empty guide cannot tune")
	var lineup := aerial.lineup() as StubLineup
	lineup.put(["2", "3", "4", "5", "6", "7", "8", "9", "10", "11"])
	remote.press_key("KeyRight")
	_check_eq(guide.selected, 8, "right advances a page")
	remote.press_key("KeyDown")
	lineup.put(["1", "2", "11"])
	_check_eq(guide.selected, 2, "refresh follows the selected station")
	remote.press_key("KeyOk")
	_ok(not guide.visible and tv.showing_broadcast() and tv.rf_air_index == 2,
		"OK tunes the highlighted station and returns to the picture")
	remote.press_key("KeyMenu")
	_check_eq(guide.selected, 2, "reopens on the tuned channel")
	await _unplug(aerial.get_node("PlugB0") as RcaPlug)
	await _wait(6)
	_ok(not guide.visible, "pulling the aerial closes the guide")


func _d_aerial_pulled() -> void:
	var tv := _tv()
	await _wait(30)
	var tuner := _stub_tuner(tv)
	var aerial := await _aerial(["4.1", "5.1"])
	await _seat_aerial(aerial, tv.get_node("RfPort") as RcaPort)
	tv.set_channel_index(1)
	await _wait(6)
	_ok(tv.showing_broadcast() and tv.rf_air_index == 1, "watching 5.1")

	await _unplug(aerial.get_node("PlugB0") as RcaPlug)
	await _wait(6)
	_ok(not tv.showing_broadcast(), "with the lead out there is no broadcast to show")
	_ok(not tuner.is_active(), "the tuner has stopped")
	_check_eq(_dial_labels(tv), ["1", "2", "3", "4"], "and the dial is the consoles' four again")
	_check_eq(tv.current_source, RetroTV.Source.RF, "still on the aerial input")
	_check_eq(_glass(tv), tv.display()._rf_static_material, "which is showing snow")


## Source.TV was the built-in tuner's input. Its VALUE is in every save written
## before the aerial and in EV_TV_SOURCE, so it cannot be renumbered away; what it
## asks for now lives on RF, and the channel it names waits for an aerial.
func _d_legacy_tv_source() -> void:
	var tv := _tv()
	await _wait(30)
	_stub_tuner(tv)
	_check_eq(int(RetroTV.Source.RF), 5, "RF keeps the value that is on disk")
	_check_eq(int(RetroTV.Source.VGA), 6, "and so does VGA")
	_check_eq(int(RetroTV.Source.HDMI), 7, "and HDMI, appended after it")
	_check_eq(int(RetroTV.Source.SVIDEO), 8, "and S-Video after that")
	_check_eq(int(RetroTV.Source.COMPONENT), 9, "and component after it")
	_check_eq(int(RetroTV.Source.SCART), 10, "and SCART after that")
	_check_eq(int(RetroTV.Source.DVI), 11, "and DVI after that")
	_check_eq(int(RetroTV.Source.DISPLAYPORT), 12, "and DisplayPort after it")
	_check_eq(int(RetroTV.Source.DTERMINAL), 13, "and D-Terminal")
	_check_eq(int(RetroTV.Source.JP21), 14, "and RGB21")
	_check_eq(int(RetroTV.Source.RGB_DE9), 15, "and the Amiga 1080's RGB INPUT")
	_check_eq(int(RetroTV.Source.RGB_DIN), 16, "and the 1084's LIN. RGB")
	_check_eq(int(RcaPort.Channel.VIDEO_PB), 9, "Pb is appended to the channels")
	_check_eq(int(RcaPort.Channel.VIDEO_PR), 10, "and Pr after it")

	tv.restore_control_state({"source": RetroTV.Source.TV, "channel_index": 1})
	await _wait(4)
	_check_eq(tv.current_source, RetroTV.Source.RF, "an old save's TV input is RF now")
	_ok(not tv.showing_broadcast(), "with no aerial there is nothing to tune")
	_check_eq(_glass(tv), tv.display()._rf_static_material, "so it is snow")

	var seen := {}
	for i in RetroTV.SOURCE_NAMES.size() * 2:
		tv.cycle_source()
		seen[tv.current_source] = true
	_ok(not seen.has(RetroTV.Source.TV), "SOURCE never stops on the retired input")
	_ok(seen.has(RetroTV.Source.RF), "and still stops on the aerial one")

	# The channel the save named is tuned when an aerial finally arrives — which in
	# a real restore is one pass later, because the aerial is its own object.
	tv.restore_control_state({"source": RetroTV.Source.RF, "channel_index": 1})
	var aerial := await _aerial(["4.1", "5.1"])
	await _seat_aerial(aerial, tv.get_node("RfPort") as RcaPort)
	_ok(tv.showing_broadcast() and tv.rf_air_index == 1,
		"the saved channel is picked up when the lead lands: index %d" % tv.rf_air_index)
	_check_eq(int(tv.get_control_state().get("channel_index", -9)), 1,
		"and is what the set writes back")


## The fit the picture on the glass is actually being drawn at, or null when what
## is up there has no fit to read.
func _fit_on_glass(tv: RetroTV) -> Variant:
	var mat := _glass(tv) as ShaderMaterial
	if mat == null:
		return null
	return mat.get_shader_parameter("fit_scale")


# ── The set's guard ───────────────────────────────────────────────────────────

func _g_refused() -> void:
	var tv := _tv()
	await _wait(30)
	var src := StubSource.new()
	src.texture = _a_texture()
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_3, src)
	tv.set_source(RetroTV.Source.COMPOSITE_1)
	await _wait(6)
	var before := _glass(tv)
	var rogue := StandardMaterial3D.new()
	rogue.albedo_color = Color(1, 0, 1, 1)
	_ok(not tv.can_paint(src), "a host on another input may not paint")
	_ok(not tv.paint_screen(src, rogue), "and is refused when it tries")
	_check_eq(_glass(tv), before, "the glass is left alone")


func _g_allowed() -> void:
	var tv := _tv()
	await _wait(30)
	var src := StubSource.new()
	src.texture = _a_texture()
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_3, src)
	await _wait(4)
	var mine := StandardMaterial3D.new()
	_ok(tv.can_paint(src), "the shown host may paint")
	_ok(tv.paint_screen(src, mine), "and its paint is accepted")
	_check_eq(_glass(tv), mine, "its material is on the glass")
	_check_eq(tv.display()._screen_owner, src, "and the set records who put it there")


func _g_release() -> void:
	var tv := _tv()
	await _wait(30)
	var src := StubSource.new()
	src.texture = _a_texture()
	await _seat_stub(tv, RetroTV.Source.COMPOSITE_3, src)
	await _wait(4)
	var mine := StandardMaterial3D.new()
	tv.paint_screen(src, mine)
	var stranger := StubSource.new()
	add_child(stranger)
	_spawned.append(stranger)
	tv.release_screen(stranger)
	_check_eq(_glass(tv), mine, "a stranger cannot take somebody else's picture down")
	tv.release_screen(src)
	_ok(_glass(tv) != mine, "the owner can")


# ── Audio ─────────────────────────────────────────────────────────────────────

func _a_selected_only() -> void:
	var tv := _tv()
	await _wait(30)
	var shown := StubSource.new()
	var hidden := StubSource.new()
	add_child(shown)
	add_child(hidden)
	_spawned.append(shown)
	_spawned.append(hidden)
	tv.panel()._connected_systems[RetroTV.Source.COMPOSITE_1] = shown
	tv.panel()._connected_systems[RetroTV.Source.COMPOSITE_2] = hidden
	tv.set_source(RetroTV.Source.COMPOSITE_1)
	await _wait(4)
	shown.volumes.clear()
	hidden.volumes.clear()
	tv.remote_volume_up()
	await _wait(4)
	_ok(not shown.volumes.is_empty() and shown.volumes.back() > 0.0,
		"the input being watched is heard (got %s)" % str(shown.volumes))
	_ok(not hidden.volumes.is_empty() and hidden.volumes.back() == 0.0,
		"the other input is silent (got %s)" % str(hidden.volumes))


func _a_no_display() -> void:
	# A machine wired to nothing makes no sound. This used to fall out of having
	# no screen mesh to paint, which stopped being a thing that could be asked.
	var sys := SYSTEM_SCENE.instantiate() as Node3D
	sys.freeze = true
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	await _wait(40)
	_ok(not sys._has_display(), "a console with no television has nowhere to show")
	var tv := _tv()
	await _wait(30)
	var ins := _input_ports(tv, RetroTV.Source.COMPOSITE_1)
	var outs := _out_ports(sys)
	if outs[0] == null:
		_skip("this cabinet wears a captive lead, not sockets")
		return
	await _lead([[0, outs[0], ins[0]], [1, outs[1], ins[1]], [2, outs[2], ins[2]]])
	_ok(sys._has_display(), "cabling it to a set gives it one")


## The Dreamcast's AV OUT is Sega's own connector rather than Nintendo's Multi Out, so
## it is a third group -- and its socket is seated on a marker the asset exports at the
## tunnel mouth, which is what these pin beside the routing: the zone lands on the
## back face, facing out of it, where the shell moulds the connector.
func _dreamcast() -> Node3D:
	var sys := SYSTEM_SCENE.instantiate() as Node3D
	sys.systemid = "dreamcast"
	sys.model_id = "dreamcast"
	sys.freeze = true
	sys.position = Vector3(_spawned.size() * 3.0 + 2.0, 1, 0)
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	await _wait(60)
	return sys


func _r_dc_av_out() -> void:
	var sys := await _dreamcast()
	var multi := sys.find_child("AvMultiOut", true, false) as RcaPort
	_ok(multi != null, "a Dreamcast builds a socket named AvMultiOut")
	if multi == null:
		return
	_ok(multi is MultiAvPort, "and it is a one-hole A/V socket")
	_check_eq(multi.connector, "dc_av_plug", "which takes the Dreamcast lead")
	var phonos := 0
	for node in sys.find_children("*", "RcaPort", true, false):
		if node != multi:
			phonos += 1
	_check_eq(phonos, 0, "and it is the only A/V socket on the machine")
	_ok(sys.av_is_stereo(), "one hole, still a stereo machine")
	var mouth := sys.find_child("AvOut", true, false) as Node3D
	_ok(mouth != null, "the shell exports its AvOut marker")
	if mouth == null:
		return
	_ok(multi.global_position.distance_to(mouth.global_position) < 1e-4,
		"the socket sits on the tunnel mouth")
	var out_of_back: Vector3 = -sys.global_transform.basis.z.normalized()
	_ok(multi.global_basis.z.normalized().dot(out_of_back) > 0.999,
		"and receives along the back face's outward normal")
	_ok(multi.global_basis.y.normalized().dot(sys.global_transform.basis.y.normalized()) > 0.999,
		"with the key up, not rolled over")


func _r_dc_lead() -> void:
	var tv := _tv()
	var sys := await _dreamcast()
	var multi := sys.find_child("AvMultiOut", true, false) as RcaPort
	if multi == null:
		_skip("this build's Dreamcast has no AV OUT")
		return
	var ins := _input_ports(tv, RetroTV.Source.COMPOSITE_4)
	var lead := DC_AV_CABLE.instantiate() as Node3D
	lead.position = Vector3(1.0, 1, -0.5)
	add_child(lead)
	_spawned.append(lead)
	await _wait(20)
	multi.pick_up_object(lead.get_node("PlugA0") as RcaPlug)
	await _wait(6)
	for c in 3:
		(ins[c] as RcaPort).pick_up_object(lead.get_node("PlugB%d" % c) as RcaPlug)
		await _wait(6)
	await _wait(30)
	_check_eq(_which_input(tv, sys), RetroTV.Source.COMPOSITE_4,
		"the set files the Dreamcast on the input its lead reaches")
	_ok(sys.connected_tv == tv, "and the console knows which set it feeds")
	var route: Dictionary = sys.audio_speakers()
	_check_eq(route.get("left"), 0, "left channel lands on the left speaker")
	_check_eq(route.get("right"), 1, "right channel lands on the right speaker")


func _r_dc_keying() -> void:
	var sys := await _dreamcast()
	var multi := sys.find_child("AvMultiOut", true, false) as XRToolsSnapZone
	if multi == null:
		_skip("this build's Dreamcast has no AV OUT")
		return
	_check_eq(multi.snap_require, "dc_av_plug", "the socket gates on the Dreamcast group")
	var ours := DC_AV_CABLE.instantiate() as Node3D
	var n64 := N64_AV_CABLE.instantiate() as Node3D
	var wii := WII_AV_CABLE.instantiate() as Node3D
	var genesis := GENESIS_AV_CABLE.instantiate() as Node3D
	for lead in [ours, n64, wii, genesis]:
		add_child(lead)
		_spawned.append(lead)
	await _wait(20)
	var our_plug := ours.get_node("PlugA0") as RcaPlug
	_ok(our_plug.is_in_group(multi.snap_require), "the Dreamcast lead fits the Dreamcast")
	_ok(not (n64.get_node("PlugA0") as RcaPlug).is_in_group(multi.snap_require), "the SNS-008 does not")
	_ok(not (wii.get_node("PlugA0") as RcaPlug).is_in_group(multi.snap_require), "nor the RVL-009")
	_ok(not (genesis.get_node("PlugA0") as RcaPlug).is_in_group(multi.snap_require),
		"nor the Genesis mini-DIN, Sega or not")
	for group in ["n64_av_plug", "wii_av_plug", "genesis_av_plug"]:
		_ok(not our_plug.is_in_group(group), "and the Dreamcast lead does not fit %s" % group)


# ── Headphone jacks ───────────────────────────────────────────────────────────

func _handheld(systemid: String, model_id: String = "") -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = systemid
	if not model_id.is_empty():
		sys.model_id = model_id
	sys.freeze = true
	sys.position = Vector3(_spawned.size() * 3.0 + 2.0, 1, 0)
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	return sys


## The jack takes the sound only while its lead reaches the speakers, and the
## handheld plays from its own body again once it is pulled — as plugging into and
## out of the jack does. phones_carry_sound is what puts the speaker on and off.
func _p_handheld_phones() -> void:
	var gba := _handheld("gba")
	var speakers := _speakers()
	await _wait(60)
	var route := gba.audio_route()
	_ok(not route["socketed"] and route["tv"] == null,
		"a handheld with nothing in its jack plays from its own body")
	var trs := await _single_lead(TRS_CABLE, gba, "PhonesOut", speakers, "LineIn")
	route = gba.audio_route()
	_check_eq(route["tv"], speakers, "the jack's lead puts the sound in the speakers")
	_ok(route["socketed"], "and the handheld's own speaker is cut off")
	_check_eq([route["left"], route["right"]], [0, 1], "left on the left cabinet, right on the right")
	await _unplug(trs.get_node("PlugB0") as RcaPlug)
	route = gba.audio_route()
	_ok(not route["socketed"] and route["tv"] == null,
		"pulled, the sound is back in the handheld")


## A handheld can show on a set by its video-out lead AND be heard through the
## jack. The jack wins, and the set leaves its level alone while it does.
func _p_handheld_phones_over_tv() -> void:
	var tv := _tv()
	var gba := _handheld("gba")
	gba.force_video_out(true)
	var speakers := _speakers()
	await _wait(60)
	var chan: RetroSystem.VideoChannel = gba.video_channels()[0]
	if chan.plug == null:
		_skip("this build's GBA wears no video-out lead")
		return
	_input_ports(tv, RetroTV.Source.COMPOSITE_1)[0].pick_up_object(chan.plug)
	await _wait(35)
	_check_eq(gba.audio_route()["tv"], tv, "on the lead alone the set has the sound")
	await _single_lead(TRS_CABLE, gba, "PhonesOut", speakers, "LineIn")
	_check_eq(gba.audio_route()["tv"], speakers, "the jack takes it from the set")
	_ok(not tv.audio().carries_sound(gba), "and the set no longer sets its level")


## Each jack is on the outside of the machine it belongs to, its mouth facing out;
## and the machines without one get none.
func _p_jacks_on_shells() -> void:
	var with: Array = [["gb", ""], ["gbc", ""], ["gba", ""],
		["gamegear", ""], ["atarilynx", ""], ["psp", ""], ["psvita", ""], ["nds", ""], ["n3ds", ""],
		["virtualboy", ""], ["ngp", ""], ["ngpc", ""], ["supervision", ""],
		["symbian", ""], ["symbian", "ngage_qd_primitive"]]
	var without: Array = [["gba", "game_boy_advance_sp_primitive"], ["wonderswan", ""],
		["pokemini", ""]]
	var made: Array = []
	for row: Array in with + without:
		made.append(_handheld(row[0], row[1]))
	await _wait(60)
	for i in made.size():
		var sys: RetroSystem = made[i]
		var label := "%s %s" % with_or(with, without, i)
		var jack := sys.get_node_or_null("PhonesOut") as Node3D
		if i >= with.size():
			_ok(jack == null, "%s has no headphone jack" % label)
			continue
		_ok(jack is TrsPort, "%s has a headphone jack" % label)
		if jack == null:
			continue
		# Against the whole machine's bounds, which take in whatever stands proud of
		# the body (a cartridge, a shoulder key), so the test is near-and-outward
		# rather than on-the-face: the jack is within reach of the shell, and a
		# step out of its mouth leaves the shell behind.
		var at := sys.global_transform.affine_inverse() * jack.global_position
		var body := sys.body_aabb()
		var out := (sys.global_transform.basis.inverse() * jack.global_transform.basis.z).normalized()
		_ok(body.grow(0.006).has_point(at), "%s's jack is at its shell (%s in %s)" % [label, at, body])
		# The Virtual Boy's jack is under its visor, and the stand below that is
		# inside the bounds too: it can only be asked which way it faces.
		if sys.systemid == "virtualboy":
			_ok(out.dot(Vector3.DOWN) > 0.99, "%s's jack faces down" % label)
		else:
			_ok(not body.grow(0.006).has_point(at + out * 0.025),
				"%s's jack faces out of the shell (along %s)" % [label, out])


static func with_or(with: Array, without: Array, i: int) -> Array:
	return with[i] if i < with.size() else without[i - with.size()]


## A set whose cabinet has a headphone jack: its lead to the speakers carries every
## machine on the set there, the set's own pair falls silent, and the speakers' knob
## is a second volume after the set's.
func _p_tv_phones() -> void:
	var tv := _tv()
	var tower := _tower()
	var speakers := _speakers()
	await _wait(60)
	_ok(tv.panel().phones() is TrsPort, "the stock set has a headphone jack")
	var outs := _out_ports(tower)
	var ins := _input_ports(tv, RetroTV.Source.COMPOSITE_1)
	await _lead([[0, outs[0], ins[0]], [1, outs[1], ins[1]], [2, outs[2], ins[2]]])
	var own := tv.get_speaker_positions()
	await _single_lead(TRS_CABLE, tv, "PhonesOut", speakers, "LineIn")
	_check_eq(tv.phones_sink(), speakers, "the set's jack reaches the speakers")
	_check_eq(tv.get_speaker_positions(), speakers.get_speaker_positions(),
		"and its sound comes out of them, not its own pair")
	_ok(tv.get_speaker_positions() != own, "which are somewhere else")
	_ok(tv.is_sound_external(), "the set counts its sound as external")
	(speakers as SpeakerPair).set_volume(0.5)
	tv.set_power(true)
	tv.set_source(RetroTV.Source.COMPOSITE_1)
	await _wait(6)
	_ok(is_equal_approx(tv.audio().volume_for(RetroTV.Source.COMPOSITE_1), tv.audio().volume() * 0.5),
		"the speakers' knob follows the set's level")


func _p_monitor_phones() -> void:
	var mon := _monitor()
	var speakers := _speakers()
	await _wait(60)
	var jack := mon.panel().phones()
	_ok(jack is TrsPort, "the Plain Monitor has a headphone jack")
	if jack == null:
		return
	_ok(absf(jack.position.z - 0.2035) < 0.0005 and jack.transform.basis.z.dot(Vector3.BACK) > 0.99,
		"on its front, facing out (%s)" % jack.transform)
	await _single_lead(TRS_CABLE, mon, "PhonesOut", speakers, "LineIn")
	_check_eq(mon.phones_sink(), speakers, "and its lead reaches the speakers")


const SP_ADAPTER := preload("res://Scenes/Objects/cables/sp_phones_adapter.tscn")


func _sp_and_adapter() -> Array:
	var sp := _handheld("gba", "game_boy_advance_sp_primitive")
	var speakers := _speakers()
	var adapter := SP_ADAPTER.instantiate() as PhonesAdapter
	adapter.position = Vector3(_spawned.size() * 2.0, 1, 1.0)
	add_child(adapter)
	_spawned.append(adapter)
	await _wait(60)
	return [sp, speakers, adapter]


func _seat_adapter(sp: RetroSystem, adapter: PhonesAdapter) -> void:
	var ext2 := sp.find_child("Ext2Port", true, false) as XRToolsSnapZone
	_ok(ext2 != null, "the SP has an EXT.2 socket")
	if ext2 != null:
		ext2.pick_up_object(adapter.get_node("PlugA0"))
	await _wait(35)


## The SP has no jack. Its headphone adapter in EXT.2 gives it one, and a lead from
## that to the speakers is heard exactly as a handheld's own jack is: and pulled
## out of EXT.2, the adapter takes the sound with it.
func _p_sp_adapter() -> void:
	var made: Array = await _sp_and_adapter()
	var sp: RetroSystem = made[0]
	var speakers: Node3D = made[1]
	var adapter: PhonesAdapter = made[2]
	_ok(sp.find_child("PhonesOut", true, false) == null, "the SP has no jack of its own")
	await _seat_adapter(sp, adapter)
	_check_eq(adapter.host(), sp, "seated, the adapter speaks for the SP")
	var trs := await _single_lead(TRS_CABLE, adapter, "AdapterJack", speakers, "LineIn")
	var route := sp.audio_route()
	_check_eq(route["tv"], speakers, "the lead from its jack puts the SP's sound in the speakers")
	_ok(route["socketed"], "and the SP's own speaker is cut off")
	# Saved under the adapter: the SP has no socket by that name.
	var seat: Dictionary = (trs as CompositeCable)._seat_of(trs.get_node("PlugA0") as RcaPlug)
	_check_eq(seat.get("owner"), adapter, "a save names the jack under the adapter")
	_check_eq(seat.get("port"), "AdapterJack", "by its own name")
	await _unplug(adapter.get_node("PlugA0") as RcaPlug)
	route = sp.audio_route()
	_ok(route["tv"] == null and not route["socketed"], "the adapter pulled, the SP plays for itself again")


func _p_sp_adapter_last() -> void:
	var made: Array = await _sp_and_adapter()
	var sp: RetroSystem = made[0]
	var speakers: Node3D = made[1]
	var adapter: PhonesAdapter = made[2]
	await _single_lead(TRS_CABLE, adapter, "AdapterJack", speakers, "LineIn")
	_ok(sp.audio_route()["tv"] == null, "a lead from a loose adapter carries nothing")
	await _seat_adapter(sp, adapter)
	_check_eq(sp.audio_route()["tv"], speakers, "plugged in last, the adapter still takes the sound")


# -- the 3.5 mm TRS to stereo RCA adapter ------------------------------------------------

const TRS_RCA_ADAPTER := preload("res://Scenes/Objects/cables/trs_rca_adapter.tscn")
const CD_PLAYER := preload("res://Scenes/Objects/appliances/cd_player.tscn")


func _cd_player() -> RetroAudioPlayer:
	var cd := CD_PLAYER.instantiate() as RetroAudioPlayer
	cd.freeze = true
	cd.position = Vector3(_spawned.size() * 3.0, 1, 1.2)
	add_child(cd)
	cd.add_to_group("spawned")
	_spawned.append(cd)
	await _wait(10)
	return cd


## A pair of phono cords (a composite lead's L and R) from the adapter's jacks to a set's audio inputs.
func _adapter_to_set(adapter: TrsRcaAdapter, tv: RetroTV) -> CompositeCable:
	var lead := CABLE_SCENE.instantiate() as CompositeCable
	lead.position = tv.position + Vector3(0.5, 0.5, 0.5)
	add_child(lead)
	_spawned.append(lead)
	await _wait(5)
	var jacks := adapter.jacks()
	for i in 2:
		jacks[i].pick_up_object(lead.get_node("PlugA%d" % (i + 1)) as Node3D)
		(tv.find_child("AudioLIn" if i == 0 else "AudioRIn", true, false) as RcaPort).pick_up_object(
			lead.get_node("PlugB%d" % (i + 1)) as Node3D)
	await _wait(30)
	return lead


func _p_trs_rca_adapter() -> void:
	var cd := await _cd_player()
	var tv := _tv()
	var adapter := await _spawn_lead(TRS_RCA_ADAPTER, cd.position + Vector3(0.3, 0.4, 0.3)) as TrsRcaAdapter
	_ok(adapter != null and adapter.jacks().size() == 2 and adapter.jacks()[0] != null and adapter.jacks()[1] != null,
		"an adapter with its two jacks")
	if adapter == null or adapter.jacks().has(null):
		return
	await _adapter_to_set(adapter, tv)
	_ok(cd.sound_sink() != tv, "control: leads from a LOOSE adapter bring the deck to no set", str(cd.sound_sink()))
	var phones := cd.get_node("PhonesOut") as RcaPort
	_ok(adapter.get_node("PlugA0").is_in_group(phones.snap_require), "the adapter's plug fits the deck's PHONES")
	phones.pick_up_object(adapter.get_node("PlugA0"))
	await _wait(35)
	_check_eq(adapter.host(), cd, "seated in PHONES, the adapter speaks for the deck")
	_ok(cd.sound_sink() == tv, "and its phono leads take the deck's sound to the set", str(cd.sound_sink()))
	await _unplug(adapter.get_node("PlugA0") as RcaPlug)
	_ok(adapter.host() == null, "pulled, the adapter speaks for nobody")
	_ok(cd.sound_sink() != tv, "and the deck leaves the set", str(cd.sound_sink()))


## A handheld's headphone jack, through the adapter and a phono pair, to a set's audio inputs: heard on the set, its own
## speaker cut, as a TRS lead to the speakers does.
func _p_trs_rca_adapter_handheld() -> void:
	var gba := _handheld("gba")
	var tv := _tv()
	await _wait(60)
	var adapter := await _spawn_lead(TRS_RCA_ADAPTER, gba.position + Vector3(0.3, 0.4, 0.3)) as TrsRcaAdapter
	await _adapter_to_set(adapter, tv)
	_ok(gba.audio_route()["tv"] != tv, "control: through a loose adapter the handheld is not on the set")
	(gba.find_child("PhonesOut", true, false) as RcaPort).pick_up_object(adapter.get_node("PlugA0"))
	await _wait(35)
	var route := gba.audio_route()
	_check_eq(route["tv"], tv, "in the handheld's jack, the adapter's phono pair puts its sound on the set")
	_ok(route["socketed"], "and the handheld's own speaker is cut off")
	await _unplug(adapter.get_node("PlugA0") as RcaPlug)
	route = gba.audio_route()
	_ok(route["tv"] == null and not route["socketed"], "pulled, the handheld plays for itself again")


func _p_trs_rca_adapter_scene() -> void:
	var adapter := await _spawn_lead(TRS_RCA_ADAPTER, Vector3(-4.0, 1.0, 0.0)) as TrsRcaAdapter
	var plug := adapter.get_node("PlugA0") as RcaPlug
	_ok(plug.is_in_group("trs_plug"), "its plug is the 3.5 mm stereo plug")
	_ok(adapter.find_child("VerletRope", true, false) == null and adapter.get_node_or_null("PlugB0") == null,
		"the block is one plug, with no cord and no far end")
	var jacks := adapter.jacks()
	_check_eq([jacks[0].channel, jacks[1].channel], [RcaPort.Channel.AUDIO_L, RcaPort.Channel.AUDIO_R],
		"its jacks are left and right")
	_ok(jacks[0].position.x > 0.0 and jacks[1].position.x < 0.0, "the left (white) on +X, the right (red) on -X")
	_ok(jacks[0].snap_require == Connectors.PHONO and jacks[1].snap_require == Connectors.PHONO, "both take a phono plug")
	_ok(not jacks[0].show_jack and not jacks[1].show_jack, "and the model draws them, not the stand-in jack")
	var mouth_l := adapter.find_child("RcaJackL", true, false) as Node3D
	var mouth_r := adapter.find_child("RcaJackR", true, false) as Node3D
	_ok(mouth_l != null and mouth_r != null
		and mouth_l.global_position.distance_to(jacks[0].global_position) < 0.0005
		and mouth_r.global_position.distance_to(jacks[1].global_position) < 0.0005,
		"each jack's zone is on the model's own mouth")
	_ok(ScenePersistence.LEAD_SCENES.has("trs_rca_adapter"), "it saves and restores as a lead")
	var row := SpawnCatalog.ELECTRONICS.filter(func(r: Array) -> bool: return r[1] == "trs_rca_adapter")
	_check_eq(row.size(), 1, "and spawns from the Electronics tab")
	# A lead seated in a jack is saved under the adapter: no machine has a socket of that name.
	var tv := _tv()
	var lead := await _adapter_to_set(adapter, tv)
	var seat: Dictionary = lead._seat_of(lead.get_node("PlugA1") as RcaPlug)
	_check_eq(seat.get("owner"), adapter, "a save names the left lead's seat under the adapter")
	_check_eq(seat.get("port"), "RcaL", "by its own name")


## In the speakers' line IN, the jacks are inputs: a deck's phono line out reaches the PC speakers through it.
func _p_trs_rca_adapter_direction() -> void:
	var cd := await _cd_player()
	var speakers := _speakers()
	await _wait(20)
	var adapter := await _spawn_lead(TRS_RCA_ADAPTER, speakers.position + Vector3(0.3, 0.4, 0.3)) as TrsRcaAdapter
	var lead := CABLE_SCENE.instantiate() as CompositeCable
	lead.position = cd.position + Vector3(0.5, 0.5, 0.5)
	add_child(lead)
	_spawned.append(lead)
	await _wait(5)
	for i in 2:
		(cd.get_node("AudioLOut" if i == 0 else "AudioROut") as RcaPort).pick_up_object(lead.get_node("PlugA%d" % (i + 1)))
		adapter.jacks()[i].pick_up_object(lead.get_node("PlugB%d" % (i + 1)))
	await _wait(30)
	_ok(cd.sound_sink() != speakers, "control: into a loose adapter the deck reaches no speakers", str(cd.sound_sink()))
	(speakers.find_child("LineIn", true, false) as RcaPort).pick_up_object(adapter.get_node("PlugA0"))
	await _wait(35)
	_check_eq([adapter.jacks()[0].direction, adapter.jacks()[1].direction], [RcaPort.Direction.IN, RcaPort.Direction.IN],
		"in the speakers' line in, both jacks are inputs")
	_ok(cd.sound_sink() == speakers, "and the deck's phono line out plays through the speakers", str(cd.sound_sink()))


# -- the Genesis Model 1: the 8-pin DIN, its lead and Sega's Conversion Cable ------------

## A Genesis whose A/V OUT is the Model 1's 8-pin DIN. The game has no Model 1 of its
## own (a mod's is, its socket genesis1_av_port.tscn), so the test turns the Model 2's
## socket into one: the same MultiAvPort, keyed to the DIN.
func _genesis1() -> RetroSystem:
	var md := await _genesis()
	var multi := md.find_child("AvMultiOut", true, false) as RcaPort
	if multi != null:
		multi.connector = "genesis1_av_plug"
		multi.snap_require = "genesis1_av_plug"
	return md


func _spawn_lead(scene: PackedScene, at: Vector3) -> Node3D:
	var lead := scene.instantiate() as Node3D
	lead.position = at
	add_child(lead)
	_spawned.append(lead)
	await _wait(20)
	return lead


func _r_genesis1_keying() -> void:
	var lead := await _spawn_lead(GENESIS1_AV_CABLE, Vector3(-2.0, 1.0, 0.0))
	var conv := await _spawn_lead(CONVERSION_CABLE, Vector3(-2.5, 1.0, 0.0)) as AvAdapter
	var link := await _spawn_lead(VIDEO_LINK_CABLE, Vector3(-3.0, 1.0, 0.0))
	var m2 := await _spawn_lead(GENESIS_AV_CABLE, Vector3(-3.5, 1.0, 0.0))
	var din := lead.get_node("PlugA0") as RcaPlug
	_ok(din.is_in_group("genesis1_av_plug") and not din.is_in_group("genesis_av_plug"),
		"the Model 1 lead's plug is the 8-pin DIN, not the mini-DIN")
	_check_eq((lead as CompositeCable).cord_count(), 2, "and the lead is two cords: picture and mono sound")
	_ok((conv.get_node("PlugA0") as RcaPlug).is_in_group("genesis1_av_plug"), "the Conversion Cable's plug is the DIN")
	_ok(not (conv.get_node("PlugB0") as RcaPlug).is_in_group("genesis_av_plug")
		and not (conv.get_node("PlugB0") as RcaPlug).is_in_group("genesis1_av_plug"),
		"its socket's body fits no socket")
	_ok(conv.socket() != null and conv.socket().snap_require == "genesis_av_plug",
		"its socket takes the mini-DIN")
	for plug: RcaPlug in [link.get_node("PlugA0") as RcaPlug, m2.get_node("PlugA0") as RcaPlug]:
		_ok(not plug.is_in_group("genesis1_av_plug"), "a mini-DIN plug does not fit the Model 1's DIN")
		_ok(plug.is_in_group(conv.socket().snap_require), "and fits the Conversion Cable's socket")


func _r_genesis1_lead() -> void:
	var tv := _tv()
	var md := await _genesis1()
	var multi := md.find_child("AvMultiOut", true, false) as RcaPort
	var ins := _input_ports(tv, RetroTV.Source.COMPOSITE_4)
	var lead := await _spawn_lead(GENESIS1_AV_CABLE, md.position + Vector3(0.3, 0.3, -0.4))
	multi.pick_up_object(lead.get_node("PlugA0") as RcaPlug)
	await _wait(6)
	for c in 2:
		(ins[c] as RcaPort).pick_up_object(lead.get_node("PlugB%d" % c) as RcaPlug)
		await _wait(6)
	await _wait(30)
	_check_eq(_which_input(tv, md), RetroTV.Source.COMPOSITE_4, "the set files the Model 1 on the input its lead reaches")
	_ok(md.connected_tv == tv, "and the console feeds that set")
	_check_eq(md.audio_speakers().get("left"), 0, "its one sound channel lands on the left speaker")


func _r_genesis1_32x() -> void:
	var tv := _tv()
	var md := await _genesis1()
	var unit := await _x32(md)
	var multi := md.find_child("AvMultiOut", true, false) as RcaPort
	var a_in := unit.av_through_in()
	var a_out := unit.av_through_out()
	if multi == null or a_in == null or a_out == null:
		_ok(false, "the Genesis and the 32X have their sockets")
		return
	var ins := _input_ports(tv, RetroTV.Source.COMPOSITE_4)
	var lead := await _spawn_lead(GENESIS_AV_CABLE, unit.position + Vector3(0.5, 0, -0.5))
	a_out.pick_up_object(lead.get_node("PlugA0") as RcaPlug)
	await _wait(6)
	for c in 3:
		(ins[c] as RcaPort).pick_up_object(lead.get_node("PlugB%d" % c) as RcaPlug)
		await _wait(6)
	var link := await _spawn_lead(VIDEO_LINK_CABLE, md.position + Vector3(0.0, 0.3, -0.3))
	var conv := await _spawn_lead(CONVERSION_CABLE, md.position + Vector3(0.2, 0.3, -0.3)) as AvAdapter
	# The Video Link Cable first, into the loose adapter: it carries nothing yet.
	conv.socket().pick_up_object(link.get_node("PlugA0") as RcaPlug)
	await _wait(6)
	a_in.pick_up_object(link.get_node("PlugB0") as RcaPlug)
	await _wait(30)
	_check_eq(_which_input(tv, md), -1, "control: a loose Conversion Cable brings no Genesis to the set")
	multi.pick_up_object(conv.get_node("PlugA0") as RcaPlug)
	await _wait(35)
	_check_eq(conv.host(), md, "seated, the Conversion Cable speaks for the Model 1")
	_check_eq(_which_input(tv, md), RetroTV.Source.COMPOSITE_4,
		"the Model 1 reaches the set through the Conversion Cable, the Video Link Cable and the 32X")
	_ok(md.connected_tv == tv, "and the console feeds that set")
	# Saved under the adapter: the console has no socket of that name.
	var seat: Dictionary = (link as CompositeCable)._seat_of(link.get_node("PlugA0") as RcaPlug)
	_check_eq(seat.get("owner"), conv, "a save names the Video Link Cable's seat under the Conversion Cable")
	await _unplug(conv.get_node("PlugA0") as RcaPlug)
	_check_eq(_which_input(tv, md), -1, "the Conversion Cable pulled, the Model 1 leaves the set")
	_ok(md.connected_tv != tv, "and the console knows it feeds no set")


func _r_genesis1_adapter_direct() -> void:
	var tv := _tv()
	var md := await _genesis1()
	var multi := md.find_child("AvMultiOut", true, false) as RcaPort
	var ins := _input_ports(tv, RetroTV.Source.COMPOSITE_4)
	var conv := await _spawn_lead(CONVERSION_CABLE, md.position + Vector3(0.2, 0.3, -0.3)) as AvAdapter
	multi.pick_up_object(conv.get_node("PlugA0") as RcaPlug)
	await _wait(10)
	var lead := await _spawn_lead(GENESIS_AV_CABLE, md.position + Vector3(0.5, 0.3, -0.5))
	conv.socket().pick_up_object(lead.get_node("PlugA0") as RcaPlug)
	await _wait(6)
	for c in 3:
		(ins[c] as RcaPort).pick_up_object(lead.get_node("PlugB%d" % c) as RcaPlug)
		await _wait(6)
	await _wait(30)
	_check_eq(_which_input(tv, md), RetroTV.Source.COMPOSITE_4,
		"the Model 2's lead from the Conversion Cable's socket brings the Model 1 to the set")


# -- NEC: the PC Engine's 5-pin DIN, its CD-ROM²'s own jacks, the AV Booster, S-Video ------

## A tg16 console: the stand-in box, phono VIDEO / AUDIO L / AUDIO R OUT on its back.
func _tg16(model_id := "") -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = "tg16" if model_id.is_empty() else str(SystemModelRegistry.row_for(model_id).get("platform", "tg16"))
	if not model_id.is_empty():
		sys.model_id = model_id
	sys.freeze = true
	sys.position = Vector3(_spawned.size() * 3.0 + 2.0, 1, 0)
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	await _wait(60)
	return sys


func _nec_unit(id: String, near: Node3D, variant := "") -> RetroExpansion:
	var unit := EXPANSION_SCENE.instantiate() as RetroExpansion
	unit.expansion_id = id
	SystemModelRegistry.set_variant_of(unit, variant)
	unit.freeze = true
	unit.position = near.position + Vector3(0.0, -0.3, 0.0)
	add_child(unit)
	unit.add_to_group("spawned")
	_spawned.append(unit)
	await _wait(10)
	return unit


## Seat each of a lead's far-end phonos in a set's input, in cord order.
func _phonos_to(lead: Node3D, tv: RetroTV, input: int, cords: int) -> void:
	var ins := _input_ports(tv, input)
	for c in cords:
		(ins[c] as RcaPort).pick_up_object(lead.get_node("PlugB%d" % c) as RcaPlug)
		await _wait(6)


## A Genesis whose one-hole A/V OUT is turned into the PC Engine's DIN: the same
## MultiAvPort, keyed to "pce_av_plug" (a mod's SuperGrafx wears pce_av_port.tscn).
func _din_console() -> RetroSystem:
	var md := await _genesis() as RetroSystem
	var multi := md.find_child("AvMultiOut", true, false) as RcaPort
	if multi != null:
		multi.connector = "pce_av_plug"
		multi.snap_require = "pce_av_plug"
	return md


func _r_pce_av_keying() -> void:
	var lead := await _spawn_lead(PCE_AV_CABLE, Vector3(-2.0, 1.0, 0.0)) as CompositeCable
	var g1 := await _spawn_lead(GENESIS1_AV_CABLE, Vector3(-2.5, 1.0, 0.0))
	var din := lead.get_node("PlugA0") as RcaPlug
	_ok(din.is_in_group("pce_av_plug") and not din.is_in_group("genesis1_av_plug")
		and not din.is_in_group("genesis_av_plug"), "its console plug is the PC Engine DIN and nothing else")
	_check_eq(lead.cord_count(), 3, "three cords: picture, left, right")
	for c in 3:
		_ok((lead.get_node("PlugB%d" % c) as RcaPlug).is_in_group("composite_plug"), "far plug %d is a phono" % c)
	_ok(not (g1.get_node("PlugA0") as RcaPlug).is_in_group("pce_av_plug"), "the Model 1's DIN does not fit it")
	var port := (load("res://Scenes/Objects/cables/pce_av_port.tscn") as PackedScene).instantiate() as MultiAvPort
	add_child(port)
	_check_eq(port.snap_require, "pce_av_plug", "the console socket takes it")
	_check_eq(port.direction, RcaPort.Direction.OUT, "and is an output")
	port.free()
	_check_eq(str(Connectors.game_lead("pce_av_plug").get("spawn", "")), "pce_av_cable",
		"a console listing the DIN is offered NEC's AV cable")
	_ok(ScenePersistence.LEAD_SCENES.has("pce_av_cable"), "and it spawns and saves as a lead")


func _r_pce_av_lead() -> void:
	var tv := _tv()
	var sys := await _din_console()
	var multi := sys.find_child("AvMultiOut", true, false) as RcaPort
	var lead := await _spawn_lead(PCE_AV_CABLE, sys.position + Vector3(0.3, 0.3, -0.4))
	multi.pick_up_object(lead.get_node("PlugA0") as RcaPlug)
	await _wait(6)
	await _phonos_to(lead, tv, RetroTV.Source.COMPOSITE_4, 3)
	await _wait(30)
	_check_eq(_which_input(tv, sys), RetroTV.Source.COMPOSITE_4, "the set files the console on the input its lead reaches")
	_check_eq(sys.audio_speakers().get("left"), 0, "left on the left speaker")
	_check_eq(sys.audio_speakers().get("right"), 1, "right on the right")


## The Neo Geo AES's / Neo Geo CD's A/V OUT (neogeo_av_port.tscn): the Genesis Model 1's
## pinout, so the two machines' composite leads go into either; NEC's 5-pin does not.
func _r_neogeo_av_keying() -> void:
	var lead := await _spawn_lead(NEOGEO_AV_CABLE, Vector3(-2.0, 1.0, 0.0)) as CompositeCable
	var g1 := await _spawn_lead(GENESIS1_AV_CABLE, Vector3(-2.5, 1.0, 0.0))
	var pce := await _spawn_lead(PCE_AV_CABLE, Vector3(-3.0, 1.0, 0.0))
	var port := (load("res://Scenes/Objects/cables/neogeo_av_port.tscn") as PackedScene).instantiate() as MultiAvPort
	add_child(port)
	_check_eq(port.snap_require, "neogeo_av_plug", "the Neo Geo socket takes the Neo Geo DIN")
	_check_eq(port.direction, RcaPort.Direction.OUT, "and is an output")
	var din := lead.get_node("PlugA0") as RcaPlug
	_ok(din.is_in_group("neogeo_av_plug"), "SNK's lead's console plug is the Neo Geo DIN")
	_ok(din.is_in_group("genesis1_av_plug"), "and goes into a Genesis Model 1 too (the same composite pins)")
	_ok((g1.get_node("PlugA0") as RcaPlug).is_in_group(port.snap_require), "Sega's Model 1 lead fits the Neo Geo's socket")
	_ok(not (pce.get_node("PlugA0") as RcaPlug).is_in_group(port.snap_require), "NEC's 5-pin DIN does not")
	_check_eq(lead.cord_count(), 2, "two cords: picture and mono sound")
	for c in 2:
		_ok((lead.get_node("PlugB%d" % c) as RcaPlug).is_in_group("composite_plug"), "far plug %d is a phono" % c)
	port.free()
	_check_eq(str(Connectors.game_lead("neogeo_av_plug").get("spawn", "")), "neogeo_av_cable",
		"a console listing the Neo Geo DIN is offered SNK's AV cable")
	_ok(ScenePersistence.LEAD_SCENES.has("neogeo_av_cable"), "and it spawns and saves as a lead")


func _r_neogeo_av_lead() -> void:
	var tv := _tv()
	var sys := await _genesis() as RetroSystem
	var multi := sys.find_child("AvMultiOut", true, false) as RcaPort
	multi.connector = "neogeo_av_plug"
	multi.snap_require = "neogeo_av_plug"
	var lead := await _spawn_lead(NEOGEO_AV_CABLE, sys.position + Vector3(0.3, 0.3, -0.4))
	multi.pick_up_object(lead.get_node("PlugA0") as RcaPlug)
	await _wait(6)
	await _phonos_to(lead, tv, RetroTV.Source.COMPOSITE_4, 2)
	await _wait(30)
	_check_eq(_which_input(tv, sys), RetroTV.Source.COMPOSITE_4, "the set files the console on the input its lead reaches")
	_check_eq(sys.audio_speakers().get("left"), 0, "its one sound channel lands on the left speaker")


func _r_pce_cd_dock() -> void:
	var tv := _tv()
	var pce := await _tg16()
	var cd := await _nec_unit("pc_engine_cd", pce)
	var own := _out_ports(pce)
	var jacks := _out_ports(cd)
	_ok(own[0] != null and jacks[0] != null and jacks[1] != null and jacks[2] != null,
		"the console has its own phono OUTs and the CD-ROM² VIDEO, AUDIO L and AUDIO R")
	if own[0] == null or jacks[0] == null:
		return
	for i in 3:
		_ok(jacks[i] is DockAvPort and jacks[i].direction == RcaPort.Direction.OUT, "%s is a dock's OUT" % jacks[i].name)
	_check_eq(jacks[1].channel, RcaPort.Channel.AUDIO_L, "the white is the left")
	_check_eq(jacks[2].channel, RcaPort.Channel.AUDIO_R, "the red the right")
	_ok(jacks[0].get_device() == null, "with no console docked, its jacks carry nothing")
	_ok((jacks[0] as DockAvPort).save_owner() == cd, "and a lead in one is saved under the unit")
	var local := cd.global_transform.affine_inverse() * jacks[0].global_transform
	_ok(local.origin.z < -cd.size().z * 0.5 + 0.02 and local.basis.z.z < -0.99,
		"the plain box wears them on its back, facing out (%s)" % local.origin)
	# The console's own lead to COMPOSITE 1, the unit's to COMPOSITE 4.
	var own_lead := await _lead([[0, own[0], _input_ports(tv, RetroTV.Source.COMPOSITE_1)[0]],
		[1, own[1], _input_ports(tv, RetroTV.Source.COMPOSITE_1)[1]]])
	_check_eq(_which_input(tv, pce), RetroTV.Source.COMPOSITE_1, "control: undocked, the console's own lead reaches the set")
	var ins := _input_ports(tv, RetroTV.Source.COMPOSITE_4)
	var unit_lead := await _lead([[0, jacks[0], ins[0]], [1, jacks[1], ins[1]], [2, jacks[2], ins[2]]])
	_check_eq(_which_input(tv, pce), RetroTV.Source.COMPOSITE_1, "and the unit's lead, with nothing docked, adds nothing")

	cd.get_socket().pick_up_object(pce)
	await _wait(40)
	_ok(pce.get_expansions().has(cd), "the console docks in the CD-ROM²")
	_ok(pce.av_out_unit() == cd and ExpansionDockAv.carrier(cd) == pce, "and the unit carries its picture")
	_ok(jacks[0].get_device() == pce, "its jacks are the console's now")
	_check_eq(_which_input(tv, pce), RetroTV.Source.COMPOSITE_4,
		"the set files the console on the input the UNIT's lead reaches, not its own lead's")
	_ok(pce.connected_tv == tv, "and the console feeds that set")
	_ok(pce.av_is_stereo(), "heard in stereo from the unit's L and R")
	_check_eq(pce.audio_speakers().get("left"), 0, "left on the left speaker")
	_check_eq(pce.audio_speakers().get("right"), 1, "right on the right")
	var seat := (unit_lead as CompositeCable)._seat_of(unit_lead.get_node("PlugA0") as RcaPlug)
	_ok(seat.get("owner") == cd and str(seat.get("port", "")) == "VideoOut", "a save names the unit's VideoOut", str(seat))
	_ok(CompositeCable.port_named(cd, "VideoOut") == jacks[0], "and the name finds it again")

	# The unit's lead pulled: the console's own lead still carries nothing while docked.
	for c in 3:
		await _unplug(unit_lead.get_node("PlugA%d" % c) as RcaPlug)
	_check_eq(_which_input(tv, pce), -1, "docked, the console's own lead does not bring it back")

	cd.get_socket().forget_object(pce)
	cd.get_socket().drop_object()
	await _wait(40)
	_ok(pce.av_out_unit() == null and jacks[0].get_device() == null, "lifted off, the unit carries nothing")
	_check_eq(_which_input(tv, pce), RetroTV.Source.COMPOSITE_1, "and the console's own lead reaches the set again")
	_ok(own_lead != null, "the console's own lead stayed in")


func _r_pce_cd_super_din() -> void:
	# A mod's shell with a variant of its own sockets, as xenu.pcecd's "super" is.
	var shell := "res://imported-assets/consoles/sega_32x/sega32x.glb"
	ExpansionCatalog.drop_mod("test.pcecd")
	var err := ExpansionCatalog.register_mod_shell("pc_engine_cd", {"shell": shell,
		"size": Vector3(0.26, 0.09, 0.22),
		"variants": {"super": {"dock_av": {"AvOut": {"connector": "pce_av_plug", "at": Vector3(0.05, 0.03, -0.11)}}}}},
		"test.pcecd")
	_check_eq(err, "", "a shell with a variant's own DIN registers")
	var tv := _tv()
	var pce := await _tg16()
	var cd := await _nec_unit("pc_engine_cd", pce, "super")
	var din := cd.get_node_or_null("AvOut") as RcaPort
	_ok(din is DockMultiAvPort and din.connector == "pce_av_plug", "the super variant wears the DIN AV OUT")
	_ok(cd.get_node_or_null("VideoOut") == null, "and not the Interface Unit's phonos")
	var plain := await _nec_unit("pc_engine_cd", pce, "jp")
	_ok(plain.get_node_or_null("VideoOut") is DockAvPort and plain.get_node_or_null("AvOut") == null,
		"the jp unit keeps the row's phonos")
	if din == null:
		ExpansionCatalog.drop_mod("test.pcecd")
		return
	var local := cd.global_transform.affine_inverse() * din.global_transform
	var sh := cd.get_node("Shell") as Node3D
	_ok(local.origin.distance_to(sh.transform * Vector3(0.05, 0.03, -0.11)) < 0.0005, "at the shell's point")
	var lead := await _spawn_lead(PCE_AV_CABLE, cd.position + Vector3(0.3, 0.3, -0.4))
	din.pick_up_object(lead.get_node("PlugA0") as RcaPlug)
	await _wait(6)
	await _phonos_to(lead, tv, RetroTV.Source.COMPOSITE_4, 3)
	await _wait(20)
	_check_eq(_which_input(tv, pce), -1, "control: undocked, the DIN carries nothing")
	cd.get_socket().pick_up_object(pce)
	await _wait(40)
	_check_eq(_which_input(tv, pce), RetroTV.Source.COMPOSITE_4, "docked, NEC's AV cable from the DIN brings the console")
	_ok(pce.av_is_stereo(), "in stereo")
	ExpansionCatalog.drop_mod("test.pcecd")


func _r_pce_cd_dock_fields() -> void:
	var shell := "res://imported-assets/consoles/sega_32x/sega32x.glb"
	ExpansionCatalog.drop_mod("test.pcecd")
	for bad: Variant in [{"X": {"connector": "genesis_av_plug"}}, {"X": {"connector": "composite_plug"}},
			{"X": {"connector": "composite_plug", "channel": "video", "at": 3}}, ["X"]]:
		var err := ExpansionCatalog.register_mod_shell("pc_engine_cd",
			{"shell": shell, "size": Vector3(0.2, 0.1, 0.2), "dock_av": bad}, "test.pcecd")
		_ok(not err.is_empty(), "refused: %s (%s)" % [bad, err])
	_check_eq(ExpansionCatalog.shell_owner_of("pc_engine_cd"), "", "and nothing was registered")
	_check_eq(ExpansionCatalog.dock_av_of("sega_32x"), {}, "the 32X has no dock sockets")
	ExpansionCatalog.drop_mod("test.pcecd")


## The AV Booster in a stand-in PC Engine's EXT BUS: VIDEO, AUDIO L and AUDIO R (the EXT
## BUS carries the CPU's Audio-L and Audio-R).
func _r_pce_av_booster() -> void:
	var tv := _tv()
	var pce := await _tg16()
	await _wait(10)
	var socket := pce.get_node_or_null(SystemExpansions.unit_socket_name("pce_ext_bus")) as XRToolsSnapZone
	_ok(socket != null, "a PC Engine grows its EXT BUS socket")
	var booster := await _nec_unit("pce_av_booster", pce)
	var v := booster.get_node_or_null("VideoOut") as DockAvPort
	var a := booster.get_node_or_null("AudioLOut") as DockAvPort
	var r := booster.get_node_or_null("AudioROut") as DockAvPort
	_ok(v != null and a != null and r != null and a.channel == RcaPort.Channel.AUDIO_L
		and r.channel == RcaPort.Channel.AUDIO_R, "the booster has VIDEO, AUDIO L and AUDIO R")
	_ok(booster.get_node_or_null("AudioOut") == null, "and no lone AUDIO")
	if socket == null or v == null or r == null:
		return
	_ok(ExpansionDockAv.stereo(booster), "and is stereo")
	var own := _out_ports(pce)
	var own_lead := await _lead([[0, own[0], _input_ports(tv, RetroTV.Source.COMPOSITE_1)[0]]])
	var ins := _input_ports(tv, RetroTV.Source.COMPOSITE_4)
	var lead := await _lead([[0, v, ins[0]], [1, a, ins[1]], [2, r, ins[2]]])
	_check_eq(_which_input(tv, pce), RetroTV.Source.COMPOSITE_1, "control: loose, the booster carries nothing")
	_ok(socket.snap_filter.call(booster), "the EXT BUS takes the booster")
	socket.pick_up_object(booster)
	await _wait(40)
	_ok(pce.get_expansions().has(booster) and pce.av_out_unit() == booster, "in, it carries the console")
	_check_eq(_which_input(tv, pce), RetroTV.Source.COMPOSITE_4, "the set files the console on the booster's input")
	_ok(pce.av_is_stereo(), "heard in stereo")
	_check_eq(pce.audio_speakers().get("left"), 0, "left on the left speaker")
	_check_eq(pce.audio_speakers().get("right"), 1, "right on the right")
	_ok(own_lead != null and lead != null, "both leads stayed in")


func _r_pce_ext_bus() -> void:
	var pce := await _tg16()
	await _wait(10)
	var socket := pce.get_node_or_null(SystemExpansions.unit_socket_name("pce_ext_bus")) as XRToolsSnapZone
	var booster := await _nec_unit("pce_av_booster", pce)
	var cd := await _nec_unit("pc_engine_cd", pce)
	if socket == null:
		_ok(false, "the PC Engine has its EXT BUS socket")
		return
	socket.pick_up_object(booster)
	await _wait(20)
	_ok(not cd.get_socket().snap_filter.call(pce), "with a booster in its EXT BUS, the console does not dock in a CD-ROM²")
	socket.forget_object(booster)
	socket.drop_object()
	await _wait(20)
	_ok(cd.get_socket().snap_filter.call(pce), "the booster out, it docks")
	cd.get_socket().pick_up_object(pce)
	await _wait(20)
	_ok(not socket.snap_filter.call(booster), "docked in a CD-ROM², its EXT BUS takes no booster")
	cd.get_socket().forget_object(pce)
	cd.get_socket().drop_object()
	await _wait(20)
	# A model without the connector grows no socket for it (a TurboGrafx-16's).
	var model := pce.get_model()
	_ok(model.has_unit_socket("pce_ext_bus"), "the stand-in box has the EXT BUS")
	var items := SpawnCatalog.items_for("tg16")
	_ok(items.any(func(i: Dictionary) -> bool: return str(i.get("spawn", "")).contains("pce_av_booster")),
		"the PC Engine's card offers the AV Booster")
	var cd_items := SpawnCatalog.items_for("tg-cd")
	_ok(cd_items.any(func(i: Dictionary) -> bool: return str(i.get("spawn", "")) == "pce_av_cable"),
		"the CD-ROM²'s card offers NEC's AV cable (the Super CD-ROM²'s DIN)")


func _r_console_svideo_out() -> void:
	const ID := "test.av:svideo_box"
	SystemModelRegistry.drop_mod("test.av")
	var err := SystemModelRegistry.register_mod_row(ID, {"platform": "pcfx", "label": "S-Video test",
		"script": "res://Tests/fixtures/svideo_box_model.gd", "sockets": ["composite_plug", "svideo_plug"]}, "test.av")
	_check_eq(err, "", "a console row with an S-VIDEO OUT registers")
	var tv := _tv()
	var sys := await _tg16(ID)
	var sv := sys.get_node_or_null("SvideoOut") as SvideoPort
	_ok(sv != null and sv.direction == RcaPort.Direction.OUT, "the console builds an S-VIDEO OUT")
	var items := SpawnCatalog.items_for("pcfx")
	_ok(items.any(func(i: Dictionary) -> bool: return str(i.get("spawn", "")) == "svideo_cable"),
		"its card offers the S-Video Cable")
	if sv == null or tv.svideo_port() == null:
		SystemModelRegistry.drop_mod("test.av")
		return
	var video := sys.get_node("VideoOut") as Node3D
	_ok(sv.global_transform.basis.z.normalized().dot(video.global_transform.basis.z.normalized()) > 0.99,
		"on the phono row's face, facing out")
	var lead := await _spawn_lead(SVIDEO_CABLE, sys.position + Vector3(0.3, 0.3, -0.4))
	sv.pick_up_object(lead.get_node("PlugA0") as RcaPlug)
	await _wait(6)
	tv.svideo_port().pick_up_object(lead.get_node("PlugB0") as RcaPlug)
	await _wait(30)
	_check_eq(_which_input(tv, sys), RetroTV.Source.SVIDEO, "the set files the console on its S-Video input")
	_ok(sys.connected_tv == tv, "and the console feeds that set")
	SystemModelRegistry.drop_mod("test.av")


# ── ychroma/: separated video on phono jacks (2026-12-16) ─────────────────────
#
# A Commodore 1702's rear: the LUMA/CHROMA input (TvInputKinds "luma_chroma", id 17; it
# was Composite 2 before), the C64 / C128's three-plug monitor cable (link_cords 5, 1, 6),
# and the two Y/C adapters. What the picture is follows the wiring (TvSignal.luma_chroma):
# the 1701/1702 service manual puts REAR's LUMA on the luma amplifier with the 3.58 MHz
# trap switched out and the chroma decoder on CHROMA alone.

const YC_SHELL_ID := "test.av:ychroma"
const YC_SHELL := "res://Tests/fixtures/ychroma_shell.tscn"
const C64_LCA_CABLE := preload("res://Scenes/Objects/cables/c64_lca_cable.tscn")
const C64_AV_CABLE := preload("res://Scenes/Objects/cables/c64_av_cable.tscn")
const SVIDEO_RCA_ADAPTER := preload("res://Scenes/Objects/cables/svideo_rca_adapter.tscn")
const RCA_SVIDEO_ADAPTER := preload("res://Scenes/Objects/cables/rca_svideo_adapter.tscn")
const REAR := 17         # LUMA/CHROMA, the 1702's rear (RetroTV.Source.LUMA_CHROMA)


## A set wearing the 1702's inputs (Tests/fixtures/ychroma_shell).
func _yc_tv() -> RetroTV:
	if RetroTV._mod_shell_path(YC_SHELL_ID).is_empty():
		_check_eq(RetroTV.register_mod_shell(YC_SHELL_ID, YC_SHELL, "Y/C test", "av_tests"), "",
			"the 1702-like fixture registers")
	var tv := TV_SCENE.instantiate() as RetroTV
	tv.tv_model = YC_SHELL_ID
	tv.freeze = true
	tv.position = Vector3(_spawned.size() * 3.0, 1, 0)
	add_child(tv)
	tv.add_to_group("spawned")
	_spawned.append(tv)
	await _wait(30)
	return tv


## A machine with the Commodore 8-pin A/V DIN: the stand-in box's Multi Out re-keyed to
## c64_av_plug, as _genesis1 re-keys one. The subject is the lead and the set (a
## MultiAvPort's cords 5 and 6), not the 64's model, which c64_wedge_tests holds; and it
## keeps these cases off a model another change may have open.
func _c64() -> RetroSystem:
	var sys := await _wii()
	var multi := sys.find_child("AvMultiOut", true, false) as RcaPort
	if multi != null:
		multi.connector = "c64_av_plug"
		multi.snap_require = "c64_av_plug"
	return sys


## The rear's jacks a lead uses: LUMA, AUDIO, CHROMA (the monitor cable's cord order).
func _rear(tv: RetroTV) -> Array:
	return [tv.get_node_or_null("LumaIn"), tv.get_node_or_null("AudioLInY"),
		tv.get_node_or_null("ChromaIn")]


func _signal(tv: RetroTV, input: int) -> Array:
	tv.set_source(input)
	tv.display().refresh_signal()
	return [tv.display().signal_kind(), tv.display().signal_chroma()]


func _k_adapter_socket() -> void:
	var adapter := await _spawn_lead(SVIDEO_RCA_ADAPTER, Vector3(-2.0, 1.0, 0.5)) as SvideoRcaAdapter
	var lead := await _spawn_lead(SVIDEO_CABLE, Vector3(-2.5, 1.0, 0.5))
	var zone := adapter.socket()
	var plug := lead.get_node("PlugB0") as RcaPlug
	zone.pick_up_object(plug)
	await _wait(6)
	var socket := zone.find_child("SvideoSocket", true, false) as Node3D
	_ok(zone.picked_up_object == plug and socket != null, "the adapter's socket takes an S-Video lead's mini-DIN")
	if socket == null:
		return
	_ok(plug.global_basis.y.normalized().dot(socket.global_basis.y.normalized()) > 0.99,
		"its key up with the socket's")
	_ok(plug.global_basis.z.normalized().dot(-socket.global_basis.z.normalized()) > 0.99,
		"pointing into it")


func _y_c64_rear() -> void:
	var tv := await _yc_tv()
	var rear := _rear(tv)
	_ok(rear[0] is RcaPort and (rear[0] as RcaPort).channel == RcaPort.Channel.VIDEO_Y
			and rear[2] is RcaPort and (rear[2] as RcaPort).channel == RcaPort.Channel.VIDEO_C
			and (rear[2] as RcaPort).direction == RcaPort.Direction.IN,
		"the rear is a LUMA and a CHROMA jack, inputs carrying luma and chroma")
	_check_eq(Array(tv.panel().input_ids()), [0, REAR], "the set's inputs are Composite and LUMA/CHROMA")
	_check_eq([tv.source_name(0), tv.source_name(REAR)], ["COMPOSITE", "LUMA/CHROMA"],
		"called COMPOSITE and LUMA/CHROMA on the OSD and the menu")
	var sys := await _c64()
	await _multi_lead(C64_LCA_CABLE, sys, [rear[0], rear[1], rear[2]])
	_check_eq(_which_input(tv, sys), REAR, "the C64 is filed on LUMA/CHROMA")
	_check_eq(_signal(tv, REAR), [TvSignal.Kind.SVIDEO, TvSignal.Chroma.FULL], "as S-Video, in colour")
	_check_eq(tv.panel().selected_system(), sys, "and the set shows it")
	_ok(AvSource.resolve(sys, false).video_sinks.has(tv), "the luma is a picture reaching the set")
	_check_eq(Array(tv.panel().miswired(REAR)), [], "a cable wired as the manual says is not crossed")
	var route: Dictionary = sys.audio_speakers()
	_check_eq(route.get("left"), 0, "its sound is on the set's speaker")


func _y_c64_luma_only() -> void:
	var tv := await _yc_tv()
	var rear := _rear(tv)
	var sys := await _c64()
	var lead := await _multi_lead(C64_LCA_CABLE, sys, [rear[0], rear[1], rear[2]])
	await _unplug(lead.get_node("PlugB2") as RcaPlug)
	await _wait(20)
	_check_eq(_which_input(tv, sys), REAR, "still filed on LUMA/CHROMA")
	_check_eq(_signal(tv, REAR), [TvSignal.Kind.SVIDEO, TvSignal.Chroma.MONO],
		"luma alone: a sharp black and white picture")
	var glass: ShaderMaterial = tv.display()._dark_material
	_check_eq(int(glass.get_shader_parameter("crt_chroma")), int(TvSignal.Chroma.MONO),
		"and the display materials carry it")
	# And back in: colour again.
	(rear[2] as RcaPort).pick_up_object(lead.get_node("PlugB2") as RcaPlug)
	await _wait(30)
	_check_eq(_signal(tv, REAR), [TvSignal.Kind.SVIDEO, TvSignal.Chroma.FULL], "the red plug back is colour")


func _y_luma_front() -> void:
	var tv := await _yc_tv()
	var sys := await _c64()
	var front := _input_ports(tv, RetroTV.Source.COMPOSITE_1)
	await _multi_lead(C64_LCA_CABLE, sys, [front[0], front[1], null])
	_check_eq(_which_input(tv, sys), RetroTV.Source.COMPOSITE_1, "the yellow in the front VIDEO files it on Composite 1")
	_check_eq(_signal(tv, RetroTV.Source.COMPOSITE_1), [TvSignal.Kind.COMPOSITE, TvSignal.Chroma.MONO],
		"luma through the front's composite decoder is black and white")
	_check_eq(tv.panel().selected_system(), sys, "but a picture")


func _y_other_chroma() -> void:
	var tv := await _yc_tv()
	var rear := _rear(tv)
	var a := await _c64()
	var b := await _c64()
	await _multi_lead(C64_LCA_CABLE, a, [rear[0], rear[1], null])
	await _multi_lead(C64_LCA_CABLE, b, [null, null, rear[2]])
	_check_eq(_which_input(tv, a), REAR, "the machine on LUMA has the input")
	_check_eq(_signal(tv, REAR), [TvSignal.Kind.SVIDEO, TvSignal.Chroma.MONO],
		"another machine's chroma does not colour it")


func _y_composite_luma() -> void:
	var tv := await _yc_tv()
	var rear := _rear(tv)
	var sys := await _c64()
	var lead := await _multi_lead(C64_AV_CABLE, sys, [rear[0], rear[1]])
	_check_eq(_which_input(tv, sys), REAR, "the composite lead's yellow in LUMA is allowed, on LUMA/CHROMA")
	_check_eq(_signal(tv, REAR), [TvSignal.Kind.SVIDEO, TvSignal.Chroma.DOTS],
		"black and white, the subcarrier left in (no trap, no decoder on the rear)")
	_check_eq(tv.panel().selected_system(), sys, "a picture all the same")
	# The control: the same lead in the front is the composite it is.
	await _unplug(lead.get_node("PlugB0") as RcaPlug)
	await _unplug(lead.get_node("PlugB1") as RcaPlug)
	var front := _input_ports(tv, RetroTV.Source.COMPOSITE_1)
	front[0].pick_up_object(lead.get_node("PlugB0") as RcaPlug)
	await _wait(30)
	_check_eq(_signal(tv, RetroTV.Source.COMPOSITE_1), [TvSignal.Kind.COMPOSITE, TvSignal.Chroma.FULL],
		"the front VIDEO decodes it in colour")


func _y_wii_adapter() -> void:
	var tv := await _yc_tv()
	var rear := _rear(tv)
	var sys := await _wii()
	var adapter := await _spawn_lead(SVIDEO_RCA_ADAPTER, sys.position + Vector3(0.3, 0.3, -0.4)) as SvideoRcaAdapter
	_check_eq(adapter.cord_count(), 2, "the adapter is two cords out of one body")
	(rear[0] as RcaPort).pick_up_object(adapter.get_node("PlugB0") as RcaPlug)
	await _wait(6)
	(rear[2] as RcaPort).pick_up_object(adapter.get_node("PlugB1") as RcaPlug)
	await _wait(20)
	_ok(_which_input(tv, sys) < 0, "with no lead in its socket the Wii is on no input")
	# The RVL-010: Multi Out, its mini-DIN into the adapter, L into the rear AUDIO.
	await _multi_lead(WII_SVIDEO_CABLE, sys, [adapter.socket(), rear[1], null])
	_check_eq(_which_input(tv, sys), REAR, "through the adapter, the Wii is on LUMA/CHROMA")
	_check_eq(_signal(tv, REAR), [TvSignal.Kind.SVIDEO, TvSignal.Chroma.FULL], "as S-Video, in colour")
	_ok(AvSource.resolve(sys, true).video_sinks.has(tv), "the Wii resolves the set as its screen")
	_check_eq(Array(tv.panel().miswired(REAR)), [], "and nothing is called crossed")
	# The control: the adapter's C plug out is luma alone.
	await _unplug(adapter.get_node("PlugB1") as RcaPlug)
	await _wait(20)
	_check_eq(_signal(tv, REAR), [TvSignal.Kind.SVIDEO, TvSignal.Chroma.MONO], "its chroma plug pulled: black and white")
	# The lead out of the socket takes the Wii off.
	await _unplug(adapter.socket().picked_up_object as RcaPlug)
	await _wait(30)
	_ok(_which_input(tv, sys) != REAR or not AvSource.resolve(sys, true).video_sinks.has(tv),
		"the lead out of the adapter, the Wii's picture leaves the set")


func _y_c64_svideo_adapter() -> void:
	var tv := _tv()
	var sys := await _c64()
	var adapter := await _spawn_lead(RCA_SVIDEO_ADAPTER, sys.position + Vector3(0.3, 0.3, -0.4)) as RcaSvideoAdapter
	tv.svideo_port().pick_up_object(adapter.get_node("PlugA0") as RcaPlug)
	await _wait(10)
	var jacks := adapter.jacks()
	_check_eq(jacks.size(), 2, "the adapter has a Y and a C jack")
	if jacks.size() != 2:
		return
	_check_eq(jacks[0].get_device(), tv, "they belong to the set")
	_check_eq(tv.panel().input_of_port(jacks[0]), RetroTV.Source.SVIDEO, "on its S-Video input")
	var lr := tv.audio_ports(RetroTV.Source.SVIDEO)
	var lead := await _multi_lead(C64_LCA_CABLE, sys, [jacks[0], lr[0], jacks[1]])
	_check_eq(_which_input(tv, sys), RetroTV.Source.SVIDEO, "the C64 is filed on S-Video")
	_check_eq(_signal(tv, RetroTV.Source.SVIDEO), [TvSignal.Kind.SVIDEO, TvSignal.Chroma.FULL], "in colour")
	_check_eq(sys.audio_speakers().get("left"), 0, "its sound in the set's L jack")
	await _unplug(lead.get_node("PlugB2") as RcaPlug)
	await _wait(20)
	_check_eq(_signal(tv, RetroTV.Source.SVIDEO), [TvSignal.Kind.SVIDEO, TvSignal.Chroma.MONO],
		"luma alone: black and white")


func _y_miswired() -> void:
	var tv := await _yc_tv()
	var rear := _rear(tv)
	var sys := await _c64()
	await _multi_lead(C64_LCA_CABLE, sys, [rear[2], rear[1], rear[0]])
	var said := Array(tv.panel().miswired(REAR))
	_ok(said.has("C in Y") and said.has("Y in C"), "red in LUMA and yellow in CHROMA are named (%s)" % [said])
	_ok(not AvSource.resolve(sys, false).video_sinks.has(tv), "and chroma in LUMA is no picture")


func _y_cards() -> void:
	var lead := C64_LCA_CABLE.instantiate() as CompositeCable
	add_child(lead)
	_spawned.append(lead)
	await _wait(4)
	_check_eq(lead.cord_count(), 3, "the monitor cable is three cords")
	_check_eq([lead.link_cord(0), lead.link_cord(1), lead.link_cord(2)], [5, 1, 6],
		"yellow luma, white sound, red chroma off the DIN")
	for sid: String in ["c64", "commodore_c128"]:
		var card: Array = SpawnCatalog.items_for(sid).map(func(i: Dictionary) -> String: return str(i.get("spawn", "")))
		_ok(card.has("c64_lca_cable" if sid == "c64" else "c128_lca_cable") and card.has(Connectors.SVIDEO_FROM_PHONO),
			"the %s card offers the monitor cable and the phono to S-Video adapter" % sid)
	var vic: Array = SpawnCatalog.items_for("vic20").map(func(i: Dictionary) -> String: return str(i.get("spawn", "")))
	_ok(not vic.has("c64_lca_cable") and not vic.has(Connectors.SVIDEO_FROM_PHONO), "the VIC-20's has neither: no chroma")
	var wii: Array = SpawnCatalog.items_for("wii").map(func(i: Dictionary) -> String: return str(i.get("spawn", "")))
	_ok(wii.has(Connectors.PHONO_FROM_SVIDEO), "a card with an S-Video lead offers the S-Video to phono adapter")
	for token: String in ["c64_lca_cable", "c128_lca_cable", "svideo_rca_adapter", "rca_svideo_adapter"]:
		_ok(ScenePersistence.LEAD_SCENES.has(token), "%s is a saved lead" % token)


func _y_round_trip() -> void:
	var tv := await _yc_tv()
	var rear := _rear(tv)
	var sys := await _c64()
	await _multi_lead(C64_LCA_CABLE, sys, [rear[0], rear[1], rear[2]])
	tv.set_source(REAR)
	var persistence := ScenePersistence.new()
	var objects: Array = persistence._collect_objects(self)
	_check_eq(ScenePersistence._objects_validation_error(objects), "", "the save validates")
	var ports: Array = []
	for o: Dictionary in objects:
		for plug: Variant in o.get("plugs", []):
			if plug is Dictionary:
				ports.append(str((plug as Dictionary).get("port", "")))
	_ok(ports.has("ChromaIn") and ports.has("LumaIn") and ports.has("AudioLInY"),
		"the cable's ends are saved in LUMA, AUDIO and CHROMA by name (%s)" % [ports])
	await _teardown()
	await _wait(10)
	var spawned: Dictionary = persistence.instantiate_objects(self, objects)
	var tv2: RetroTV = null
	var sys2: RetroSystem = null
	for node: Variant in spawned.values():
		_spawned.append(node)
		if node is RetroTV:
			tv2 = node
		elif node is RetroSystem:
			sys2 = node
		for b: Node in (node as Node).find_children("*", "RigidBody3D", true, false) + [node]:
			if b is RigidBody3D:
				(b as RigidBody3D).freeze = true
	_ok(tv2 != null and sys2 != null, "the set and the C64 come back")
	if tv2 == null or sys2 == null:
		return
	await _wait(90)
	_check_eq(_which_input(tv2, sys2), REAR, "the C64 is back on LUMA/CHROMA")
	var chroma := tv2.get_node_or_null("ChromaIn") as RcaPort
	_ok(chroma != null and chroma.picked_up_object != null, "with its red plug back in CHROMA")
	_check_eq(_signal(tv2, REAR), [TvSignal.Kind.SVIDEO, TvSignal.Chroma.FULL], "and the picture S-Video again")


## A room saved before the rear was its own input: the lead's ends in CompositePort2 and
## AudioLIn2, the set on input 1 (Composite 2). Read on a set whose rear is LUMA/CHROMA,
## the plugs seat in LumaIn / AudioLInY and the set comes up on 17 (TvPanel.moved_input,
## moved_socket): re-keyed as it loads, nothing rewritten. Made from a save of today's
## room by writing the old names back into it, which is exactly the old format.
func _y_old_save() -> void:
	var tv := await _yc_tv()
	var rear := _rear(tv)
	var sys := await _c64()
	await _multi_lead(C64_LCA_CABLE, sys, [rear[0], rear[1], null])
	tv.set_source(REAR)
	var objects: Array = ScenePersistence.new()._collect_objects(self)
	var text := JSON.stringify(objects)
	var old := text.replace('"LumaIn"', '"CompositePort2"').replace('"AudioLInY"', '"AudioLIn2"') \
		.replace('"source":%d' % REAR, '"source":%d' % RetroTV.Source.COMPOSITE_2)
	_ok(not old.contains("LumaIn") and old.contains('"source":%d' % RetroTV.Source.COMPOSITE_2),
		"the save is written back in the old names and the old input number")
	var old_objects: Array = JSON.parse_string(old)
	await _teardown()
	await _wait(10)
	var spawned: Dictionary = ScenePersistence.new().instantiate_objects(self, old_objects)
	var tv2: RetroTV = null
	var sys2: RetroSystem = null
	for node: Variant in spawned.values():
		_spawned.append(node)
		if node is RetroTV:
			tv2 = node
		elif node is RetroSystem:
			sys2 = node
		for b: Node in (node as Node).find_children("*", "RigidBody3D", true, false) + [node]:
			if b is RigidBody3D:
				(b as RigidBody3D).freeze = true
	_ok(tv2 != null and sys2 != null, "the old room's set and machine come back")
	if tv2 == null or sys2 == null:
		return
	await _wait(90)
	var luma := tv2.get_node_or_null("LumaIn") as RcaPort
	_ok(luma != null and luma.picked_up_object != null, "the yellow saved in CompositePort2 is in LUMA")
	_check_eq(_which_input(tv2, sys2), REAR, "the machine is on LUMA/CHROMA")
	_check_eq(int(tv2.current_source), REAR, "and the set, saved on Composite 2, is on LUMA/CHROMA")
	tv2.set_source(RetroTV.Source.COMPOSITE_2)
	_check_eq(int(tv2.current_source), REAR, "a peer naming the old rear (an older build) lands there too")
