class_name EyeTrackedFoveation
extends RefCounted

## Foveation that follows the player's gaze, on a headset that tracks eyes (Quest Pro,
## Meta VR Glasses). Everywhere else nothing here does anything.
##
## The gaze never reaches RetroXR: the headset hands the engine an offset for the
## density map, and that is all that is read of it.
##
## The player's consent decides it. Without it the engine is told to use fixed
## foveation, because the eye tracked map is cut closer round the middle and is wrong
## for eyes nobody follows. The dialog is raised here and only where it is any use,
## never by the OpenXR plugin at launch (xr/openxr/extensions/
## automatically_request_runtime_permissions is off).

const PERMISSION := "com.oculus.permission.EYE_TRACKING"

## The granted permissions, or null to ask the OS. A suite supplies them.
static var granted_source := Callable()
## Called with the permission asked for. A suite supplies one.
static var request_sink := Callable()

## The player is in the room (QualityManager sets it). An unanswered consent dialog
## stops an app that is still starting, so nothing is asked before.
static var room_is_up := false

static var _asked := false
static var _said := ""


## The headset can, on an engine that has the switch.
static func supported(xr: Object) -> bool:
	return xr != null and xr.has_method(&"is_foveation_eye_tracked_supported") \
		and bool(xr.call(&"is_foveation_eye_tracked_supported"))


static func has_permission() -> bool:
	var granted: PackedStringArray = granted_source.call() if granted_source.is_valid() \
		else OS.get_granted_permissions()
	return PERMISSION in granted


## Set the engine's switch for what the player wants, asking for consent once a run
## when it is all that is missing and the room is up. True when foveation follows the gaze now.
static func apply(xr: Object, wanted: bool, foveating: bool) -> bool:
	if not supported(xr):
		_say("not on this headset")
		return false
	var allowed := has_permission()
	var on := wanted and foveating and allowed
	xr.set(&"foveation_eye_tracked", on)
	_say("%s (wanted %s, foveation %s, eye tracking allowed %s)" % [
		"on" if on else "off: fixed", wanted, "on" if foveating else "off", allowed])
	if wanted and foveating and not allowed and room_is_up and not _asked:
		_asked = true
		print("[Foveation] asking the player for eye tracking")
		if request_sink.is_valid():
			request_sink.call(PERMISSION)
		else:
			OS.request_permission(PERMISSION)
	return on


## The player has just asked for it: a refusal earlier this run does not stand.
static func ask_again() -> void:
	_asked = false


## On change only: this is applied at every graphics setting.
static func _say(line: String) -> void:
	if line != _said:
		_said = line
		print("[Foveation] eye tracked: ", line)


## For suites.
static func reset() -> void:
	room_is_up = false
	_asked = false
	_said = ""
	granted_source = Callable()
	request_sink = Callable()
