## GbPrinter — the Game Boy Printer (MGB-007), the object you can pick up.
##
## A machine of its own the way a standalone VMU is: it grows a Libretro node and
## runs a core, `gbprinter`, which is RetroXR's own (RetroXR/gbprinter-libretro).
## That core has no CPU and loads nothing. It joins the frontend's link bus on the
## "gb-sio" wire the Game Boy cores already speak, and answers a Game Boy the way
## the printer does -- so cabling this to a Game Boy with the ordinary link lead
## is all it takes for a game to print, on gambatte or mGBA alike, and neither of
## them knows the far end is not another Game Boy.
##
## The paper is the core's video frame: 160 dots a line, oldest line at the top,
## the newest at the head. It is drawn on a strip standing out of the slot, as
## long as the paper the core has fed, and torn off onto a printout -- a Poster,
## because the real paper is sticker-backed and a print is for sticking on things.
##
## Deliberately NOT a RetroSystem, for VmuCard's reason: none of that machinery
## (televisions, cartridges, pads) has anything to say about a printer. What it
## shares with one is the duck-typed surface a link lead and a netplay session
## walk: get_libretro_node(), is_powered_on, and the net_* methods.
##
## Shaped after the real unit: 135 x 70 x 60 mm, six AA cells underneath, one
## EXT.IN socket for the link cable, a POWER switch and a FEED button, and the
## paper coming up out of a slot across the top with a serrated edge to tear it on.
## The size is the Science Museum's (object co8184142); where the controls sit
## along the top is from descriptions, not measured off a unit.
class_name GbPrinter
extends XRToolsPickable

## The roll changed (paper_roll): `paper` is its paper's color. A shell that
## draws its own roll (a mod's model) tints it from this; paper_color() gives the
## same color for one wired after the roll was set.
signal paper_roll_changed(paper: Color)

## The spawn menu's token and the save file's type.
const SPAWN_ID := "gb_printer"
const CORE := "gbprinter"

## One dot, and one line of paper, in metres: the printed picture is 22 mm wide
## on 38 mm paper (Wikipedia, "Game Boy Printer"), so 160 dots make 0.1375 mm a
## dot. Lines are taken to be as far apart as dots, which keeps a Camera picture
## its own shape on the paper.
const DOT_PITCH := 0.0001375
const PAPER_WIDTH := 0.038
## What stands out of the slot with nothing printed: the end of the roll.
const STUB_LENGTH := 0.004
## How far the slot sends the paper back from upright, toward the roll cover.
## From there it bends as paper does (GbThermalRibbon).
const PAPER_LEAN_DEG := 8.0
## The strip's mesh is laid again once a point of it has moved this far, meters.
const PAPER_REDRAW := 0.00005
## The tear trigger is at least this thick, so a strip standing edge-on to the
## pointer can still be pointed at.
const PAPER_HIT_THICKNESS := 0.003
## How wide the highlight round the paper is, meters (GbPaperRim).
const PAPER_RIM := 0.0015
## How often the room round the paper is looked for, seconds, and how far down
## under the printer.
const FLOOR_EVERY := 0.2
const FLOOR_REACH := 1.5
## The paper on the printer RESTS as a loose print settles: once the printer has
## stayed where it is drawn and no point of the paper has moved faster than
## PAPER_SETTLED (m/s, GbThermalRibbon.move_speed) for PAPER_SETTLE_TIME, nothing of it runs but
## the look for what would wake it, and a whole update every FLOOR_EVERY, so a
## table taken from under it still drops it. Before, every printer stepped,
## swept and redrew its paper every frame for as long as the room was open.
const PAPER_SETTLED := 0.0005
const PAPER_SETTLE_TIME := 0.5
## Down from both edges of every ROOM_SAMPLE of paper, from ROOM_LIFT above it to
## ROOM_DROP below, meters; and each patch found reaches PATCH_REACH each way
## round it, a little over half the spacing so neighbors meet. No further: a
## patch found at a table's edge reaches past it into the air, and at 4 cm a long
## print's end lay out on nothing beyond the edge instead of hanging over it.
const ROOM_SAMPLE := 0.02
const ROOM_LIFT := 0.01
const ROOM_DROP := 0.15
const PATCH_REACH := 0.014
## The gear's turn, as the core keeps it (gbprinter-libretro src/sound.c: keep
## these and its TURN_S and TURN_OFFSET_S the same): 1.1407 s a turn, each a
## little longer or shorter by a fixed pattern, starting at the knock when the
## motor starts. The room cannot hear the core, so it counts the same turns
## from the same start and jolts the paper as each knocks. The motor runs on a
## line and a half after the last (the core's MOTOR_TAIL).
const TURN_S := 1.1407
const TURN_OFFSET_S: Array[float] = [0.004, -0.009, 0.002, 0.011, -0.005, -0.001, 0.008, -0.010]
const MOTOR_TAIL_S := 1.5 * 240000.0 / 8388608.0
## The knock's turn of the paper about the slot, rad/s; the stub's flick back as
## the print tears off it (GbThermalRibbon.jolt).
const KNOCK_JOLT := 1.2
const TEAR_FLICK := -2.5
## A fingertip, as the paper meets it: round, this radius, meters; only within
## FINGER_NEAR of the slot, and only once it is within FINGER_WAKE of the paper
## (a hand merely near a resting printer does not wake its paper).
const FINGER_RADIUS := 0.009
const FINGER_NEAR := 1.5
const FINGER_WAKE := 0.02
## The sweep between frames (GbPaperSweep) follows every SWEEP_EVERYth row.
const SWEEP_EVERY := 3

## Libretro joypad ids, as bits of the mask: the core's FEED and TEAR.
const BTN_B := 1 << 0
const BTN_A := 1 << 8
## How long TEAR is held down, in frames. The core acts on the press, so this
## only has to outlast one of its frames whatever the window's rate.
const TEAR_FRAMES := 6

## The sound's distance law: a handheld's, as VmuCard's standalone buzzer uses.
const AUDIO_UNIT_SIZE := 3.0
const AUDIO_MAX_DISTANCE := 15.0

## Where prints are written, under the data root.
const PRINTS_DIR := "prints"
const POSTER_SCENE := preload("res://Scenes/Objects/media/poster.tscn")
const PAPER_SHADER := preload("res://Shaders/gb_printer_paper.gdshader")
## The longest strip the path tracer's flat picture of it holds a row a line (about 2.2 m), the largest texture there is:
## a longer one is squeezed into it.
const FLAT_ROWS := 16384

## What its menu (ObjectOptionsPanel) is titled.
var display_name := "Game Boy Printer"
## Read by LinkCable._watch, like RetroSystem's.
var is_powered_on := false
## Why net_prepare_boot last refused, in words the session shows the player.
var net_boot_failure: String = ""
## The roll it is loaded with, an id of GbPrinterPaper.ROLLS; saved with the room.
## The strip on it shows the roll at once. A print already torn off keeps the
## roll it came off: its colors are in its file.
var paper_roll: String = GbPrinterPaper.ROLLS[0]["id"]:
	set(value):
		paper_roll = str(GbPrinterPaper.roll(value)["id"])
		_show_roll()
		paper_roll_changed.emit(paper_color())

var _lib: Node = null
var _mask := -1
var _alx := -1
var _aly := -1
var _tear_frames := 0
var _tear_lines := 0
var _tear_code := 0
var _shown_tex: Texture2D = null
var _shown_lines := -1
## The strip as the room keeps it, from a core sending windows of it
## (GbPaperLines); `_windowed` once one has. A core from before sends the
## whole strip, shown straight off its frame.
var _paper_lines := GbPaperLines.new()
var _windowed := false
var _end_seen := 0
var _paper_mat: ShaderMaterial = null
var _paper_arrays: ArrayMesh = null
## The highlight round the paper (GbPaperRim), shown as the tear trigger's
## outline would be, and its material.
var _paper_rim: MeshInstance3D = null
var _paper_rim_mat: StandardMaterial3D = null
var _paper_box: BoxShape3D = null
## The paper (rows of two edges, in the printer's frame), and the points its mesh
## was last laid from.
var _ribbon := GbThermalRibbon.new()
var _drawn := PackedVector3Array()
## The slot as it was last frame, for its acceleration and turn.
var _motion := GbPaperMotion.new()
## The gear's turn (TURN_S): how far round, how many since the motor started,
## how long this one takes, and how long the motor runs on.
var _turn := 0.0
var _turns := 0
var _turn_s := TURN_S
var _motor_left := 0.0
var _lines_seen := 0
## The hands whose fingertips push the paper (XRController3D, found once).
var _controllers: Array[XRController3D] = []
var _floor_wait := 0.0
## What the last looks round the paper found, in the room: [position, normal].
var _room_hits: Array = []
var _paper_sweep := GbPaperSweep.new()
## The printer and its own bodies, which no ray of the paper's sees: gathered
## with the room's look (every FLOOR_EVERY), not every frame.
var _own_rids: Array[RID] = []
## The paper at rest (PAPER_SETTLED), how long it has been quiet, and what it
## rested at: the pose the printer was drawn at, the pivot, the paper's length.
var _paper_resting := false
var _paper_quiet := 0.0
var _paper_pose := Transform3D()
var _paper_pivot := Transform3D()
var _paper_length := -1.0
## Whole updates of the paper (step, sweep, draw) since the printer was made:
## what paper_rest tests count.
var paper_updates := 0
@onready var _pivot: Node3D = $PaperPivot
var _toast: AchievementToast = null
## Said once per press, not every frame it is held.
var _feed_refused := false
var _voices := PackedInt32Array()
var _gain := -1.0
var _mx: Object = null
var _listener: Node = null
## The plug seated in the socket, so pulling it can undo the collision exception
## the seating made (ILinkHub's reason).
var _held_plug: PhysicsBody3D = null

@onready var _port: LinkPort = $LinkPort
@onready var _power: VRButton = $PowerSwitch
@onready var _feed: VRButton = $FeedButton
@onready var _led: MeshInstance3D = $PowerLed
@onready var _paper: VRButton = $PaperPivot/Paper
@onready var _paper_mesh: MeshInstance3D = $PaperPivot/Paper/ButtonMesh
@onready var _paper_shape: CollisionShape3D = $PaperPivot/Paper/CollisionShape3D


func _ready() -> void:
	super._ready()
	add_to_group("spawned")
	add_to_group("gb_printer")
	_power.button_pressed.connect(toggle_power)
	_paper.button_pressed.connect(tear)
	_port.has_picked_up.connect(_on_plug_seated)
	_port.has_dropped.connect(_on_plug_pulled)

	# Each printer its own mesh, shape and material: the strip's length and bend
	# are per printer.
	_paper_arrays = ArrayMesh.new()
	_paper_mesh.mesh = _paper_arrays
	_paper_box = BoxShape3D.new()
	_paper_shape.shape = _paper_box
	_paper_mat = ShaderMaterial.new()
	_paper_mat.shader = _paper_shader(QualityManager.effective_path_tracing())
	QualityManager.path_tracing_changed.connect(_on_path_tracing_changed)
	_paper_mat.set_shader_parameter("dots_frac", GbPrinterPaper.DOTS * DOT_PITCH / PAPER_WIDTH)
	_paper_mesh.material_override = _paper_mat
	# Its outline round it, not over it (GbPaperRim): the tear trigger's own
	# inflated hull covered the strip in its color.
	_paper.builtin_outline = false
	_paper_rim = MeshInstance3D.new()
	_paper_rim.name = "PaperRim"
	_paper_rim.add_to_group("outline_exclude")
	_paper_rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paper_rim.visible = false
	_paper_rim_mat = GbPaperRim.material(WidgetOutline.HOVER_COLOR)
	_paper_rim.material_override = _paper_rim_mat
	_paper.add_child(_paper_rim)
	_show_roll()
	# Leaning back off the slot a little, the way the slot sends it. Set here
	# rather than written into the scene as a matrix (CLAUDE.md's row/column
	# trap); a positive pitch would lean it over the front instead.
	_pivot.rotation.x = -deg_to_rad(PAPER_LEAN_DEG)
	_lay_paper(null, 0)
	_build_power()
	_show_power()
	# Always processing: the paper swings and settles whether or not the printer
	# is on. Off, it is the roll's end, and costs next to nothing.
	set_process(true)
	# Controllers arrive a frame after the room does (VRButton's reason).
	_find_controllers.call_deferred()


func _exit_tree() -> void:
	if is_powered_on and _lib != null:
		_lib.StopContent()
	is_powered_on = false
	super._exit_tree()


# --- Power ----------------------------------------------------------------------

## Six AA cells underneath, lying side by side across it, which is all the real
## one runs on: no DC jack (Nintendo's support page, "Power supply: 6 AA alkaline
## batteries"). Built by BatteryBay as a handheld's is, cut into the body box.
const BATTERY_BAY := {"size": "AA", "count": 6, "along": "x", "at": [0.0, 0.0]}
const BATTERY_COVER := "gb_printer_battery_cover"

## Its intake: the cells in its bay (PowerInput counts them off CellSlots).
var _supply: PowerInput = null


## What it runs on, for its menu's Power section (ObjectOptionsPanel ->
## PowerMenuRows): the supply line and whether it has power right now.
func power_input() -> PowerInput:
	return _supply


func _build_power() -> void:
	var body := get_node_or_null("BodyMesh") as MeshInstance3D
	if body != null and body.mesh != null:
		var box := body.transform * body.get_aabb()
		var shell := Color(0.74, 0.74, 0.72)
		var mat := body.get_active_material(0) as StandardMaterial3D
		if mat != null:
			shell = mat.albedo_color
		var seats := BatteryBay.build(self, box, BATTERY_BAY, BATTERY_COVER, shell, body)
		# The flat plate drawn where the door is: the bay's own cover is the door now.
		var door := get_node_or_null("BatteryDoor") as Node3D
		if seats > 0 and door != null:
			door.visible = false
		print("[GbPrinter] battery bay built: %d AA seats" % seats)
	_supply = PowerInput.on(self)
	_supply.label = "Game Boy Printer (%s)" % name
	_supply.power_changed.connect(_on_supply_changed)


## The cells came out (or the room's power rule changed) with the printer on: it
## goes off, as pulling a cell does. A press puts it back on once they are in.
func _on_supply_changed(live: bool) -> void:
	if not live and is_powered_on and not NetworkManager.is_client():
		print("[GbPrinter] %s lost its supply while on -- switching off (%s)" % [name, _supply.why_not()])
		power_off()


func toggle_power() -> void:
	if is_powered_on:
		power_off()
	else:
		power_on()


## Switch on: start the core and put it on whatever lead is in the socket.
## False when the core is not installed, which is said to the player.
func power_on() -> bool:
	if is_powered_on:
		return true
	if _supply != null and not _supply.is_live():
		print("[GbPrinter] %s: will not switch on -- %s" % [name, _supply.why_not()])
		_notice("No power", "%s. It runs on six AA batteries, in the bay underneath." % _supply.why_not())
		return false
	var why := standalone_blocker()
	if not why.is_empty():
		_notice("Printer core missing", why)
		return false
	if not _ensure_lib():
		return false
	_ask_for_windows()
	_lib.StartContent(CoreDownloadManager.default_core_root(), CORE, "")
	_started()
	return true


func power_off() -> void:
	if not is_powered_on:
		return
	# A printer in a session stops on every peer; the session calls net_stop_core.
	if NetworkManager.netplay_running() and NetworkManager.netplay_covers(self) \
			and not NetworkManager.is_event_applying():
		NetworkManager.netplay_stop("Game Boy Printer switched off")
		if not is_powered_on:
			return
	# Paper still hanging out of the slot comes away with the power, rather than
	# going down with the core: tearing it off is what a player would do first.
	tear()
	_stopped()


## Whether the printer can be switched on.
## Returns "" when ok, else the reason.
func standalone_blocker() -> String:
	if CoreDownloadManager.installed_core_lib(CORE).is_empty():
		return "Download it in OPTIONS > Cores > BIOS / Extras > Game Boy."
	return ""


func _started() -> void:
	is_powered_on = true
	_mask = -1
	_alx = -1
	_aly = -1
	_tear_frames = 0
	_shown_tex = null
	_shown_lines = -1
	_paper_lines.clear()
	_windowed = false
	_end_seen = 0
	_show_power()
	_rejoin_lead()


func _stopped() -> void:
	if _lib != null:
		_lib.StopContent()
	is_powered_on = false
	_show_power()
	_lay_paper(null, 0)
	_rejoin_lead()


## The strip a window at a time, kept here (GbPaperLines): set before the core
## starts, held until it says what it understands. A core from before has no
## such option and sends the whole strip as it always did.
func _ask_for_windows() -> void:
	_lib.SetCoreOption(GbPaperLines.OPTION, GbPaperLines.WINDOWS)


## Made once and KEPT, as VmuCard's is: freeing a Libretro node whose emulation
## thread is still unwinding takes the process down.
func _ensure_lib() -> bool:
	if _lib != null:
		return true
	var lib: Object = ClassDB.instantiate("Libretro")
	_lib = lib as Node
	if _lib == null:
		push_warning("[GbPrinter] could not instantiate a Libretro node")
		return false
	_lib.name = "PrinterLibretro"
	add_child(_lib)
	if _lib.has_signal("core_failed"):
		_lib.connect("core_failed", func(message: String) -> void:
			push_error("[GbPrinter] the core failed: %s" % message)
			power_off())
	return true


## Re-state the lead in the socket. Stopping or starting a core changes what is
## on the bus without moving a plug, and only a moving plug makes a lead look
## again -- RetroSystem.net_refresh_link_cables, for one socket.
func _rejoin_lead() -> void:
	var plug := _port.picked_up_object
	if plug == null:
		return
	var cable: Object = plug.get("cable")
	if is_instance_valid(cable) and cable.has_method("rejoin"):
		cable.call("rejoin")


func _show_power() -> void:
	_power.set_latched_pressed(is_powered_on)
	var mat := _led.get_surface_override_material(0) as StandardMaterial3D
	if mat != null:
		mat.emission_enabled = is_powered_on
		mat.albedo_color = Color(0.9, 0.12, 0.1) if is_powered_on else Color(0.25, 0.05, 0.05)


func _notice(title: String, text: String) -> void:
	if not is_instance_valid(_toast):
		_toast = AchievementToast.attach_to_machine(self)
	if _toast != null:
		_toast.show_notice("Game Boy Printer", title, text)


# --- Buttons and paper ------------------------------------------------------------

func _process(delta: float) -> void:
	if is_powered_on and _lib != null:
		_drive_core()
	_move_paper(delta)


## FEED and TEAR into the core, and the paper and sound out of it.
func _drive_core() -> void:
	var mask := 0
	var alx := 0
	var aly := 0
	if _feed.is_held():
		if _presses_count():
			mask |= BTN_A
		elif not _feed_refused:
			_feed_refused = true
			_notice("Printer", "Pick the printer up to feed paper during a session.")
	else:
		_feed_refused = false
	if _tear_frames > 0:
		_tear_frames -= 1
		mask |= BTN_B
		alx = _tear_lines
		aly = _tear_code
	if mask != _mask or alx != _alx or aly != _aly:
		_push_input(mask, alx, aly)

	var took := _paper_lines.take(_lib.GetVideoImage())
	if took >= 0:
		_windowed = true
		if _paper_lines.end > _end_seen:
			motor_ran()
		_end_seen = _paper_lines.end
		if took > 0:
			_lay_lines()
	else:
		var tex: Texture2D = _lib.GetVideoTexture()
		var lines := 0
		if tex != null and tex.get_width() == GbPrinterPaper.DOTS:
			lines = tex.get_height()
		if lines > _lines_seen:
			motor_ran()
		_lines_seen = lines
		_lay_paper(tex if lines > 0 else null, lines)
	_update_audio()


## Pose the core's voices on the printer: its motor and head are the core's sound,
## and Meta XR Audio mixes a voice only once its owner has posed it. VmuCard's
## standalone buzzer, for the same reason -- a RetroSystem is what poses a
## machine's voices, and this is not one. Empty on the fallback player, which is
## already a child of the printer.
func _update_audio() -> void:
	var voices: PackedInt32Array = _lib.GetAudioVoiceIds()
	if voices != _voices:
		_voices = voices
		_gain = -1.0
		if _mx == null and Engine.has_singleton("MetaXRAudio"):
			_mx = Engine.get_singleton("MetaXRAudio")
		if _mx != null:
			for v in voices:
				_mx.set_voice_directivity(v, SpatialAudioEmitter.SPEAKER_DIRECTIVITY)
	if voices.is_empty() or _mx == null:
		return
	if not is_instance_valid(_listener):
		_listener = get_node_or_null("/root/SpatialAudioListener")
		if _listener == null:
			return
	var listener_pos: Vector3 = _listener.get_listener_position()
	var pos := global_position
	var at := SpatialAudioEmitter.hold_off_head(pos, listener_pos)
	for v in voices:
		_mx.set_voice_pose(v, at, global_transform.basis.y.normalized(),
			global_transform.basis.z.normalized())
	var gain := SpatialAudioEmitter.distance_gain(pos, listener_pos,
		AUDIO_UNIT_SIZE, AUDIO_MAX_DISTANCE)
	if not is_equal_approx(gain, _gain):
		_gain = gain
		for v in voices:
			_mx.set_voice_gain(v, gain)


## What reaches the core. In a session the port is the session's, so a press goes
## through it and every peer's printer sees it on the same frame -- and NEVER
## straight into this peer's core, even when the session swallows it because
## another peer drives the port: a press only one peer's printer saw is paper
## only one peer has.
func _push_input(mask: int, alx: int, aly := 0) -> void:
	_mask = mask
	_alx = alx
	_aly = aly
	if _in_session():
		NetworkManager.netplay_route(self, 0, {"btn": mask, "alx": alx, "aly": aly})
		return
	_lib.SetJoypadState(0, mask, alx, aly, 0, 0)


func _in_session() -> bool:
	return NetworkManager.netplay_running() and NetworkManager.netplay_covers(self)


## Whether a press here reaches the printer: always alone, and in a session only
## for the peer that drives its port -- whoever is holding it.
func _presses_count() -> bool:
	return not _in_session() or NetworkManager.netplay_owns_port(self, 0)


## Size the strip to `lines` of paper and show `tex` on it. The pivot sits at the
## slot and the strip comes out of it, so the newest line is always at the head.
## How it bends is _move_paper's.
func _lay_paper(tex: Texture2D, lines: int) -> void:
	if tex == _shown_tex and lines == _shown_lines:
		return
	_shown_tex = tex
	_shown_lines = lines
	_aim_paper()
	_ribbon.set_out(maxf(STUB_LENGTH, lines * DOT_PITCH))
	_paper_mat.set_shader_parameter("layered", false)
	_paper_mat.set_shader_parameter("print_tex", tex)
	_draw_paper()


static var _flat_shader: Shader = null

## The paper's shader, or under the path tracer the one with no layers in it, which the tracer cannot read (the shader's
## FLAT_STRIP).
func _paper_shader(traced: bool) -> Shader:
	if not traced:
		return PAPER_SHADER
	if _flat_shader == null:
		_flat_shader = Shader.new()
		_flat_shader.code = "#define FLAT_STRIP\n" + PAPER_SHADER.code
	return _flat_shader


func _on_path_tracing_changed(on: bool) -> void:
	_paper_mat.shader = _paper_shader(on)
	print("[GbPrinter] path tracing %s: the strip's %d lines drawn %s" % ["on" if on else "off", _paper_lines.lines(),
		"flat" if on else "from their layers"])
	if _paper_lines.lines() > 0 and _shown_tex == null:
		_lay_lines()


## The strip the room keeps (GbPaperLines) onto the paper: the chunks a frame
## touched uploaded, and the paper as long as the lines out.
func _lay_lines() -> void:
	if _paper_lines.upload():
		_paper_mat.set_shader_parameter("print_layers", _paper_lines.texture)
	var lines := _paper_lines.lines()
	if _paper_mat.shader != PAPER_SHADER:
		var strip := _paper_lines.image()
		if strip != null and strip.get_height() > FLAT_ROWS:
			strip.resize(strip.get_width(), FLAT_ROWS, Image.INTERPOLATE_NEAREST)
		_paper_mat.set_shader_parameter("print_tex", ImageTexture.create_from_image(strip) if strip != null else null)
	_paper_mat.set_shader_parameter("layered", true)
	_paper_mat.set_shader_parameter("layer_count", _paper_lines.layers)
	_paper_mat.set_shader_parameter("line_first", _paper_lines.first)
	_paper_mat.set_shader_parameter("line_count", lines)
	_shown_tex = null
	if lines == _shown_lines:
		return
	_shown_lines = lines
	_aim_paper()
	_ribbon.set_out(maxf(STUB_LENGTH, lines * DOT_PITCH))
	_draw_paper()


## The length of paper out of the slot, meters: what the core has fed, which the
## paper drawn catches up with at GbThermalRibbon.FEED_MAX when it arrives at once.
func paper_length() -> float:
	return _ribbon.wanted


## The paper itself, for a probe or a suite to read.
func paper() -> GbThermalRibbon:
	return _ribbon


## The loaded roll's paper color (GbPrinterPaper.ROLLS).
func paper_color() -> Color:
	return GbPrinterPaper.roll(paper_roll)["paper"]


## The roll's colors onto the strip.
func _show_roll() -> void:
	if _paper_mat == null:
		return
	var r := GbPrinterPaper.roll(paper_roll)
	var paper: Color = r["paper"]
	var ink: Color = r["ink"]
	_paper_mat.set_shader_parameter("paper_color", Vector3(paper.r, paper.g, paper.b))
	_paper_mat.set_shader_parameter("ink_color", Vector3(ink.r, ink.g, ink.b))


## What the generic object menu offers to choose (ObjectOptionsPanel): the roll.
func options_choices() -> Array:
	var names: Array = []
	var at := 0
	for i in GbPrinterPaper.ROLLS.size():
		names.append(GbPrinterPaper.ROLLS[i]["name"])
		if GbPrinterPaper.ROLLS[i]["id"] == paper_roll:
			at = i
	return [{"caption": "Paper roll", "items": names, "selected": at}]


func options_choose(row: int, item: int) -> void:
	if row == 0 and item >= 0 and item < GbPrinterPaper.ROLLS.size():
		paper_roll = GbPrinterPaper.ROLLS[item]["id"]


## Step the paper: gravity as the printer is turned, less the slot's own
## acceleration so a shaken printer shakes it, the printer's turn so the paper
## lags it, and what is in its way. Drawn again only once it has visibly moved.
func _move_paper(delta: float) -> void:
	if delta <= 0.0:
		return
	var xf := get_global_transform_interpolated()
	_floor_wait -= delta
	_show_paper_rim()
	var wake := _paper_wake(xf)
	if wake.is_empty() and _paper_quiet >= PAPER_SETTLE_TIME and _floor_wait > 0.0:
		if not _paper_resting:
			_paper_resting = true
			print("[GbPrinter] paper at rest (%.1f cm out): its step stops until something moves it"
				% (_ribbon.out * 100.0))
		return
	if not wake.is_empty():
		_paper_quiet = 0.0
		if _paper_resting:
			_paper_resting = false
			print("[GbPrinter] paper stirs: %s" % wake)
	paper_updates += 1
	_paper_pose = xf
	_paper_pivot = _pivot.transform
	_paper_length = _ribbon.wanted
	# How the printer is moving (GbPaperMotion: off the pose it is drawn at, and
	# smoothed), at the slot.
	_motion.update(xf, _pivot.position, delta)
	_aim_paper()
	if _floor_wait <= 0.0:
		_floor_wait = FLOOR_EVERY
		_find_obstacles()
	_sweep_room(xf)
	# The room is where it is: placed against the printer every frame, so a
	# printer tipping over it never meets it a fifth of a second late.
	_place_room(xf)
	turn_gear(delta)
	_place_fingers(xf)
	_ribbon.step(delta, _motion.gravity, _motion.angular_accel, _pivot.position,
		_motion.velocity, _motion.spin)
	_draw_paper()
	if wake.is_empty() and _ribbon.move_speed < PAPER_SETTLED:
		_paper_quiet += delta
	else:
		_paper_quiet = 0.0


## Why the paper cannot rest this frame, or "" when nothing would move it: the
## printer drawn anywhere else than it rested at (carried, knocked, or Jolt
## settling it), its pivot turned, paper fed or torn, the motor running, a
## knock or a tear's flick given to it (GbThermalRibbon.jolt), or a fingertip
## at it.
func _paper_wake(xf: Transform3D) -> String:
	if not xf.is_equal_approx(_paper_pose):
		return "the printer moved"
	if not _pivot.transform.is_equal_approx(_paper_pivot):
		return "the slot turned"
	if _ribbon.wanted != _paper_length or _ribbon.feeding():
		return "paper fed or torn (%.1f cm)" % (_ribbon.wanted * 100.0)
	if _motor_left > 0.0:
		return "the motor runs"
	if _ribbon.jolted:
		return "knocked"
	_place_fingers(xf)
	if not _ribbon.fingers.is_empty():
		return "a fingertip"
	return ""


## The rim round the paper, as the tear trigger's outline would show: green
## armed or aimed at, amber with the trigger down.
func _show_paper_rim() -> void:
	if _paper_rim == null:
		return
	var c := _paper.outline_color()
	_paper_rim.visible = c.a > 0.0
	if _paper_rim.visible:
		_paper_rim_mat.albedo_color = c


## Paper came out: the motor runs on for MOTOR_TAIL_S, and if it had stopped,
## it starts at the knock, as the core's does.
func motor_ran() -> void:
	if _motor_left <= 0.0:
		_turn = 0.0
		_turns = 0
		_turn_s = TURN_S + TURN_OFFSET_S[0]
	_motor_left = MOTOR_TAIL_S


## Turn the gear `delta` seconds while the motor runs; true when it knocked,
## and the paper is jolted.
func turn_gear(delta: float) -> bool:
	if _motor_left <= 0.0:
		return false
	_motor_left -= delta
	_turn += delta / _turn_s
	if _turn < 1.0:
		return false
	_turn -= 1.0
	_turns += 1
	_turn_s = TURN_S + TURN_OFFSET_S[_turns % TURN_OFFSET_S.size()]
	_ribbon.jolt(KNOCK_JOLT)
	return true


func _find_controllers() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	for node in XrControllers.all(get_tree()):
		_controllers.append(node as XRController3D)


## The fingertips at the paper, as round obstacles in the printer's frame, placed
## against the printer drawn at `xf`.
func _place_fingers(xf: Transform3D) -> void:
	_ribbon.fingers.clear()
	var inv := xf.affine_inverse()
	var reach := minf(FINGER_NEAR, _ribbon.out + FINGER_RADIUS + FINGER_WAKE)
	for ctrl in _controllers:
		if not is_instance_valid(ctrl):
			continue
		var tip := inv * PokeTip.tip_of(ctrl)
		if tip.distance_to(_pivot.position) > reach:
			continue
		# Only a fingertip AT the paper: within FINGER_WAKE of one of its rows.
		for row in range(0, _ribbon.segments + 1):
			var nearest := Geometry3D.get_closest_point_to_segment(tip,
				_ribbon.positions[2 * row], _ribbon.positions[2 * row + 1])
			if nearest.distance_to(tip) < FINGER_RADIUS + FINGER_WAKE:
				_ribbon.fingers.append([tip, FINGER_RADIUS])
				break


## Where the slot is, which way it sends the paper and which way the paper lies
## across it, in the printer's frame.
func _aim_paper() -> void:
	_ribbon.set_slot(_pivot.position, _pivot.transform.basis.y, _pivot.transform.basis.x)


## What the paper meets: the printer's own boxes (the scene's, or the ones a
## shell fitted round itself), and the room, as patches of surface found by short
## rays and kept as they are in the room (_place_room puts them against the
## printer each frame):
##   under the printer's back, its slot and its front, straight down, for what it
##   stands on;
##   down from both edges of every few centimeters of the paper, for what the
##   paper hangs over (a table's top, or nothing past its edge);
##   from each of those rows of the paper to the next, for what it runs into
##   (a wall, the Game Boy beside it).
## One whole surface under the slot was the paper's only room: it could not hang
## over a table's edge, and went through everything else.
func _find_obstacles() -> void:
	_ribbon.boxes.clear()
	var z_lo := INF
	var z_hi := -INF
	for child in get_children():
		var shape := child as CollisionShape3D
		if shape == null or not (shape.shape is BoxShape3D):
			continue
		var size := (shape.shape as BoxShape3D).size
		var c := shape.position
		_ribbon.boxes.append(AABB(c - size * 0.5, size))
		z_lo = minf(z_lo, c.z - size.z * 0.5)
		z_hi = maxf(z_hi, c.z + size.z * 0.5)
	_room_hits.clear()
	if not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	# Not the printer, nor its own bodies (its pointer target is a StaticBody3D
	# round the deck, which the paper would otherwise lie on in the air).
	var own: Array[RID] = [get_rid()]
	for body in find_children("*", "CollisionObject3D", true, false):
		own.append((body as CollisionObject3D).get_rid())
	_own_rids = own
	var cast := func(from: Vector3, to: Vector3) -> void:
		var query := PhysicsRayQueryParameters3D.create(from, to)
		query.exclude = own
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			_room_hits.append([hit["position"], hit["normal"]])
	var feet: Array[float] = [_pivot.position.z]
	if z_lo < z_hi:
		feet = [z_lo, _pivot.position.z, z_hi]
	for z: float in feet:
		var from := to_global(Vector3(_pivot.position.x, _pivot.position.y, z))
		cast.call(from, from + Vector3.DOWN * FLOOR_REACH)
	var down := (ProjectSettings.get_setting("physics/3d/default_gravity_vector", Vector3.DOWN) as Vector3).normalized()
	var every := maxi(1, ceili(ROOM_SAMPLE / maxf(_ribbon.ds, 0.001)))
	var last := Vector3.INF
	for row in range(_ribbon.segments, 1, -every):
		var right := to_global(_ribbon.positions[2 * row])
		var left := to_global(_ribbon.positions[2 * row + 1])
		cast.call(right - down * ROOM_LIFT, right + down * ROOM_DROP)
		cast.call(left - down * ROOM_LIFT, left + down * ROOM_DROP)
		var mid := (right + left) * 0.5
		if last != Vector3.INF:
			cast.call(last, mid)
		last = mid


## The room's patches (_find_obstacles), in the frame of the printer drawn at
## `xf` this frame.
func _place_room(xf: Transform3D) -> void:
	_ribbon.patches.clear()
	var inv := xf.affine_inverse()
	var turn := xf.basis.orthonormalized().inverse()
	for hit: Array in _room_hits + _paper_sweep.hits:
		var normal: Vector3 = turn * (hit[1] as Vector3)
		var at: Vector3 = inv * (hit[0] as Vector3)
		var depth := float(hit[2]) if hit.size() > 2 else GbThermalRibbon.PATCH_DEPTH
		_ribbon.patches.append([normal, normal.dot(at), at, PATCH_REACH, depth])


func _sweep_room(xf: Transform3D) -> void:
	if not is_inside_tree():
		return
	var pts := _ribbon.samples(SWEEP_EVERY)
	for i in pts.size():
		pts[i] = xf * pts[i]
	# _find_obstacles' list (it runs first, on the first frame too): a recursive
	# find_children here was paid every frame.
	if _own_rids.is_empty():
		_own_rids = [get_rid()]
	_paper_sweep.update(get_world_3d().direct_space_state, pts, _own_rids, PATCH_REACH)


## Lay the paper's mesh, the tear trigger and its box from the sheet, once some
## point of it has moved. In the pivot's frame, as the pivot holds them.
func _draw_paper() -> void:
	if _paper_arrays == null or _ribbon.out <= 0.0:
		return
	_aim_paper()
	var laid: Array = _ribbon.outside()
	var pts: PackedVector3Array = laid[0]
	var vs: PackedFloat32Array = laid[1]
	if pts.size() == _drawn.size():
		var moved := false
		for i in pts.size():
			if pts[i].distance_squared_to(_drawn[i]) > PAPER_REDRAW * PAPER_REDRAW:
				moved = true
				break
		if not moved:
			return
	_drawn = pts.duplicate()
	var to_pivot := _pivot.transform.affine_inverse()
	var box := AABB()
	for i in pts.size():
		pts[i] = to_pivot * pts[i]
		box = AABB(pts[i], Vector3.ZERO) if i == 0 else box.expand(pts[i])
	var thick := Vector3(0.0, maxf(0.0, PAPER_HIT_THICKNESS - box.size.y),
		maxf(0.0, PAPER_HIT_THICKNESS - box.size.z))
	box = AABB(box.position - thick * 0.5, box.size + thick)
	# The AREA moves, not its mesh: VRButton puts its ButtonMesh back where it
	# found it every frame it animates, so an offset on the mesh would not last.
	var center := box.get_center()
	_paper.position = center
	_paper_box.size = box.size
	for i in pts.size():
		pts[i] -= center
	_paper_arrays.clear_surfaces()
	_paper_arrays.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, GbThermalRibbon.mesh_arrays(pts, vs))
	_paper.mesh_changed()
	if _paper_rim != null:
		@warning_ignore("integer_division")
		var rows := pts.size() / 2
		var centers := PackedVector3Array()
		var along := PackedVector3Array()
		var across := PackedVector3Array()
		centers.resize(rows)
		along.resize(rows)
		across.resize(rows)
		for i in rows:
			centers[i] = (pts[2 * i] + pts[2 * i + 1]) * 0.5
			across[i] = (pts[2 * i] - pts[2 * i + 1]).normalized()
		for i in rows:
			along[i] = (centers[mini(i + 1, rows - 1)] - centers[maxi(i - 1, 0)]).normalized()
		_paper_rim.mesh = GbPaperRim.build(centers, along, Vector3.RIGHT, PAPER_WIDTH * 0.5, PAPER_RIM, vs, across)


## Tear the paper off at the serrated edge.
##
## The picture comes from what this printer can see NOW, and the press that tells
## the core to let it go carries how many lines that was -- so a line burned in
## the frame or two before the core hears about it stays on the roll instead of
## going into the bin unseen.
func tear() -> void:
	if not is_powered_on or _lib == null or _tear_frames > 0:
		return
	if not _presses_count():
		_notice("Printer", "Pick the printer up to tear the paper off during a session.")
		return
	var img: Image = _paper_lines.image() if _windowed else _lib.GetVideoImage()
	if img == null or img.is_empty() or img.get_width() != GbPrinterPaper.DOTS:
		return
	var lines := img.get_height()
	var r := GbPrinterPaper.roll(paper_roll)
	var path := GbPrinterPaper.save_print(img, DataPaths.media_root(PRINTS_DIR),
		r["paper"], r["ink"])
	if path.is_empty():
		push_warning("[GbPrinter] could not write the print")
	else:
		_hand_over(_spawn_printout(path, lines))
	# A count (LX) for a core that sends the whole strip; where the strip ended
	# (LY) for one sending windows, the count no longer fitting an axis.
	_tear_lines = mini(lines, 32767)
	_tear_code = _paper_lines.tear_code() if _windowed else 0
	_tear_frames = TEAR_FRAMES
	# What is left in the slot flicks back as the print comes away.
	_ribbon.jolt(TEAR_FLICK)
	if _mask >= 0:
		_push_input(_mask | BTN_B, _tear_lines, _tear_code)


## Transfer the actual two edges and their velocities. The new body's origin
## is the sheet's center of mass; the visible vertices stay where they were on
## the printer, including nonuniform bends and folds.
func _spawn_printout(path: String, lines: int) -> Poster:
	var poster := POSTER_SCENE.instantiate() as Poster
	var long_edge := maxf(PAPER_WIDTH, lines * DOT_PITCH)
	# Before image_path: the setter loads the picture and sizes the sheet from
	# size_scale as it stands.
	poster.size_scale = long_edge / Poster.BASE_LONG_EDGE
	poster.printout = true
	var state := _ribbon.torn_state()
	var positions: PackedVector3Array = state["positions"]
	var velocities: PackedVector3Array = state["velocities"]
	var center := Vector3.ZERO
	var mean_velocity := Vector3.ZERO
	for i in positions.size():
		center += positions[i]
		mean_velocity += velocities[i]
	center /= positions.size()
	mean_velocity /= positions.size()
	for i in positions.size():
		positions[i] -= center
		velocities[i] -= mean_velocity
	# Paper still on its way out of the slot (a strip that arrived whole) is not
	# yet as long as the print: that print starts as a fresh sheet instead.
	var whole := absf(_ribbon.out - lines * DOT_PITCH) < 0.002
	if whole:
		poster.set_meta(GbPrintoutFlop.STATE_META, state)
	else:
		print("[GbPrinter] torn with %.1f of %.1f cm out of the slot: the print starts as a fresh sheet"
			% [_ribbon.out * 100.0, lines * DOT_PITCH * 100.0])
	poster.image_path = path
	var scene := get_tree().current_scene
	scene.add_child(poster)
	poster.add_to_group("spawned")
	var b := global_transform.basis.orthonormalized()
	poster.global_transform = Transform3D(b, to_global(center))
	poster.linear_velocity = linear_velocity + angular_velocity.cross(b * center) + b * mean_velocity
	poster.angular_velocity = angular_velocity
	if whole:
		var flop := poster.get_node(GbPrintoutFlop.NODE_NAME) as GbPrintoutFlop
		flop.adopt_state(state, poster.get_sheet_size())
		poster.remove_meta(GbPrintoutFlop.STATE_META)
	NetworkManager.on_local_spawn(poster)
	return poster


## Into the hand that tore it, when one is free; otherwise it stays where it was
## torn, standing above the printer.
func _hand_over(poster: Poster) -> void:
	if not is_instance_valid(poster) or NetworkManager.is_client():
		return
	var controller := _paper.held_by()
	if controller != null:
		var pickup := XRToolsFunctionPickup.find_instance(controller)
		if pickup != null and pickup.picked_up_object == null:
			pickup.call("_pick_up_object", poster)
		return
	var hand := get_tree().get_first_node_in_group("desktop_hand")
	if hand != null and hand.has_method("owner_pickup"):
		var grabber: Node = hand.call("owner_pickup")
		if grabber != null and grabber.has_method("grab_spawned") \
				and not bool(grabber.call("is_holding")):
			grabber.call("grab_spawned", poster)


# --- The socket -----------------------------------------------------------------

## So RcaPort.get_device() finds an owner for the socket, which is what a save
## records a seated plug against. Nothing about picture or sound passes here.
func on_av_topology_changed(_links: Array) -> void:
	pass


func _on_plug_seated(what: Node) -> void:
	var body := what as PhysicsBody3D
	if body == null:
		return
	add_collision_exception_with(body)
	_held_plug = body


func _on_plug_pulled() -> void:
	if is_instance_valid(_held_plug):
		remove_collision_exception_with(_held_plug)
	_held_plug = null


# --- Netplay ----------------------------------------------------------------------
#
# A printer joins a session as a member of the Game Boy's group, found through the
# lead (LinkCable.linked_machines), never as the anchor. Every peer runs its own
# printer beside its own copy of the Game Boy, and the two step in LOCKSTEP: the
# core's frames are exactly the Game Boy's, so the bus never has one waiting on the
# other. Nobody needs to hold it; whoever does drives FEED and TEAR through the
# session.

func get_libretro_node() -> Node:
	return _lib


func resolve_core_name() -> String:
	return CORE


func port_holders() -> Array:
	return [self]


func net_rom_md5() -> String:
	return ""


func net_boot_spec(_core: String) -> Dictionary:
	return {"mode": "no_content"}


func net_prepare_boot(_spec: Dictionary) -> bool:
	net_boot_failure = standalone_blocker()
	if not net_boot_failure.is_empty():
		net_boot_failure = "the Game Boy Printer core is not installed"
		return false
	return true


func net_sram_file_bytes() -> PackedByteArray:
	return PackedByteArray()


func net_set_sram(_path: String, _data: PackedByteArray) -> void:
	pass


func net_start_core(_core: String, port_mask: int, start_frame: int,
		_options: Dictionary) -> Node:
	if is_powered_on:
		_stopped()
	if not _ensure_lib():
		return null
	# The gate before StartContent, so the core holds at the start frame until
	# inputs post -- as RetroSystem.net_start_core does.
	_lib.SetNetplayMode(true, port_mask, start_frame)
	_ask_for_windows()
	_lib.StartContent(CoreDownloadManager.default_core_root(), CORE, "")
	_started()
	return _lib


func net_stop_core() -> void:
	if _lib != null:
		_lib.SetNetplayMode(false, 1, 0)
	if is_powered_on:
		_stopped()


func net_play_reset() -> void:
	pass
