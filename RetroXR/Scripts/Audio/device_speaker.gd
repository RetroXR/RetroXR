class_name DeviceSpeaker
extends AudioStreamPlayer3D
## Where a device's OWN sound plays when there is no Meta XR Audio: a Wii U
## GamePad's speakers, a Wii Remote's, a docked PocketStation's, a VMU's buzzer.
##
## With the SDK each of those has a voice of its own (the controller audio
## interface, controller-audio.md) and its owner poses that voice. Without it
## (Linux, macOS, or the desktop's "Meta XR Spatial Audio" off) libretro-godot
## used to refuse the block, and the core mixed it into the console's main
## stream: the GamePad played out of the television, and went quiet with it the
## moment the set was switched to another input. The owner keeps one of these at
## the device's speaker and hands it over every frame (`claim`); the extension
## plays the device on it, at the core's rate, beside the console's own player.
##
## The node is the owner's; the extension only gives it a stream. With the SDK on,
## `claim` is a no-op in the extension and the node stays silent.

## libretro's controller audio locations (ControllerAudioInterface.hpp).
const LOCATION_CONTROLLER := 0
const LOCATION_MEMORY_CARD := 1

var _lib: Object = null
var _key := Vector3i(-1, -1, -1)
var _playing := false
var _label := ""


## Make (once) a speaker named `node_name` under `parent` at `local_pos`.
static func ensure(parent: Node3D, node_name: String, local_pos := Vector3.ZERO) -> DeviceSpeaker:
	var sp := parent.get_node_or_null(node_name) as DeviceSpeaker
	if sp == null:
		sp = DeviceSpeaker.new()
		sp.name = node_name
		parent.add_child(sp)
	sp.position = local_pos
	return sp


func _init() -> void:
	# As the console's own fallback player (Wrapper.cpp): the distance law, full
	# panning, no boost. A game sets the device's level itself, as on the hardware,
	# so no television knob reaches this.
	attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	panning_strength = 1.0
	max_db = 0.0


## Hand this player to `libretro` for device `index` on `port` at `location`.
## Every frame: a core started again is a new audio handler, and a rate change
## rebuilds the stream. `system` gives the room's distance law, may be null.
func claim(libretro: Object, location: int, port: int, index: int, system: Object, label := "") -> void:
	if not is_instance_valid(libretro) or not libretro.has_method("SetDeviceAudioPlayer"):
		return
	var key := Vector3i(location, port, index)
	if libretro != _lib or key != _key:
		release()
		_lib = libretro
		_key = key
		_label = label if not label.is_empty() else "device %d.%d.%d" % [location, port, index]
	libretro.call("SetDeviceAudioPlayer", location, port, index, self)
	if system != null:
		unit_size = float(system.get("audio_unit_size"))
		max_distance = float(system.get("audio_max_distance"))
	var on := bool(libretro.call("IsDeviceAudioOnPlayer", location, port, index))
	if on != _playing:
		_playing = on
		print("[DeviceSpeaker] %s %s" % [_label,
			"plays from the device (no Meta XR Audio)" if on else "is no longer on its own player"])


## Give the device back to the console's own sound (owner leaving the machine).
func release() -> void:
	if is_instance_valid(_lib) and _key.x >= 0:
		_lib.call("SetDeviceAudioPlayer", _key.x, _key.y, _key.z, null)
	if _playing:
		print("[DeviceSpeaker] %s let go" % _label)
	_lib = null
	_key = Vector3i(-1, -1, -1)
	_playing = false
	if playing:
		stop()


## True while the extension is playing the device on this node.
func is_playing_device() -> bool:
	return _playing


func _exit_tree() -> void:
	release()
