## RetroSystemModelDSi -- the Nintendo DSi and the DSi XL: a DS (RetroSystemModelNDS) with no SLOT-2, POWER a round key
## under the pad, a blue lamp on the hinge, and two volume keys in its left side in place of the DS's slide.
##
## It runs as a DSi when melonDS DS can be one: the DSi's own BIOSes, firmware and NAND are in the core's system folder
## beside the DS's (missing_files). The core refuses DSi mode without them rather than falling back, so then nothing is
## pinned and it runs as a DS, which ExpansionLaunch says at power-on.
##
## The stand-ins are dsi_primitive.tscn and dsi_xl_primitive.tscn (Tools/gen/gen_dsi_primitives.py). A mod's shell
## names the same parts: PowerButton, and Areas VolumeUp and VolumeDown.
class_name RetroSystemModelDSi
extends RetroSystemModelNDS

const CORE := "melondsds"
## What the core opens for DSi mode, read at its source (config/config.cpp, core/core.cpp): all of them, native.
const DSI_FILES := ["dsi_bios7.bin", "dsi_bios9.bin", "dsi_firmware.bin", "dsi_nand.bin", "bios7.bin", "bios9.bin"]
## The lamp beside the hinge is blue while it runs.
const LED_BLUE := Color(0.25, 0.55, 1.0)
## One press of a volume key. There is no slide to show the level; the system menu's slider reads and sets it.
const VOLUME_STEP := 0.1
## POWER: how far a finger may be from it, and how far it goes in.
const POWER_REACH := 0.010
const POWER_TRAVEL := 0.0006

var _volume := 1.0


func _ready() -> void:
	super()
	for spec: Array in [["VolumeDown", -VOLUME_STEP], ["VolumeUp", VOLUME_STEP]]:
		var btn := get_node_or_null(str(spec[0])) as VRButton
		if btn == null:
			push_warning("[DSi] no %s" % spec[0])
			continue
		var step := float(spec[1])
		btn.button_pressed.connect(func() -> void: set_volume(_volume + step))


## The DSi's system files that are not installed, in the order the core asks for them.
static func missing_files() -> Array[String]:
	var out: Array[String] = []
	for file: String in DSI_FILES:
		if not FileAccess.file_exists(FirmwareRequirements.destination(CORE, file)):
			out.append(file)
	return out


func get_forced_core_options() -> Dictionary:
	var out := super()
	if missing_files().is_empty():
		out["melonds_console_mode"] = "dsi"
		out["melonds_firmware_dsi_path"] = "dsi_firmware.bin"
		out["melonds_dsi_nand_path"] = "/auto"
	return out


func has_slot2() -> bool:
	return false


## The platform is called Nintendo DS; the stand-in says which one it is (NamePlate).
func prints_own_name() -> bool:
	return true


func _led_color() -> Color:
	return LED_BLUE


## The jack is at the right end of the front edge, outside the lid's catch.
func headphone_jack() -> Dictionary:
	return edge_jack(0.385)


func get_volume() -> float:
	return _volume


func set_volume(v: float) -> void:
	_volume = clampf(v, 0.0, 1.0)
	_push_volume()


func on_power_on() -> void:
	super()
	_push_volume()


func _push_volume() -> void:
	if _host != null and _host.has_method("set_audio_volume"):
		_host.set_audio_volume(_volume)


## POWER's own key on the panel, pressed straight down.
func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	super(power_btn, reset_btn, eject_btn)
	var cap := power_cap()
	if power_btn == null or cap == null or cap.mesh == null:
		return
	var puck := power_btn.get_node_or_null("HandheldPowerMesh") as MeshInstance3D
	if puck != null:
		puck.hide()
	var box: AABB = (global_transform.affine_inverse() * cap.global_transform) * cap.get_aabb()
	power_btn.global_position = global_transform * Vector3(box.get_center().x, box.end.y, box.get_center().z)
	power_btn.trigger_radius = POWER_REACH
	power_btn.depress_depth = POWER_TRAVEL
	power_btn.set_button_mesh(cap)
	power_btn.set_depress_axis_world(-global_transform.basis.y.normalized())
	var col := power_btn.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null and col.shape is BoxShape3D:
		col.shape = col.shape.duplicate()
		(col.shape as BoxShape3D).size = Vector3(0.009, 0.006, 0.009)
	var lbl := power_btn.get_node_or_null("ButtonLabel") as Label3D
	if lbl != null:
		lbl.hide()


func power_cap() -> MeshInstance3D:
	return find_child("PowerButton", true, false) as MeshInstance3D
