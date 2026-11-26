## ModSettings — a mod's own settings: a few named values, kept between runs.
##
## One per mod, shared by everyone who asks for it, so the page that shows a
## setting and the mod's script that reads it are looking at the same value:
##
##   var settings := api.settings()
##   var loud: bool = settings.get_value("loud", false)
##   settings.changed.connect(func(key, value): ...)
##
## Kept as settings.json in the mod's own folder (ModApi.store, user://mods/<id>/),
## written whenever a value changes. A value is whatever JSON holds: a bool, a
## number, a string.
class_name ModSettings
extends RefCounted

signal changed(key: String, value: Variant)

const FILE := "settings.json"

## mod id -> its ModSettings.
static var _by_mod: Dictionary = {}

var mod_id := ""
var _path := ""
var _values: Dictionary = {}


## The settings of one mod: the same object every time.
static func for_mod(id: String) -> ModSettings:
	if _by_mod.has(id):
		return _by_mod[id]
	var s := ModSettings.new()
	s.mod_id = id
	var dir := "user://mods/%s" % id
	DirAccess.make_dir_recursive_absolute(dir)
	s._path = dir.path_join(FILE)
	s._load()
	_by_mod[id] = s
	return s


## For tests, which share process state: forget every mod's settings object
## (the files stay).
static func forget_all() -> void:
	_by_mod.clear()


func get_value(key: String, default: Variant = null) -> Variant:
	return _values.get(key, default)


func has_value(key: String) -> bool:
	return _values.has(key)


## Set a value, save it, and tell whoever listens. Nothing happens when it is
## already that value.
func set_value(key: String, value: Variant) -> void:
	if _values.has(key) and typeof(_values[key]) == typeof(value) and _values[key] == value:
		return
	_values[key] = value
	_save()
	changed.emit(key, value)


func _load() -> void:
	if not FileAccess.file_exists(_path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_path))
	if parsed is Dictionary:
		_values = parsed
	else:
		push_warning("[mod:%s] %s is not a settings file; starting from its defaults" % [mod_id, _path])


func _save() -> void:
	var f := FileAccess.open(_path, FileAccess.WRITE)
	if f == null:
		push_warning("[mod:%s] could not save its settings to %s (%s)"
			% [mod_id, _path, error_string(FileAccess.get_open_error())])
		return
	f.store_string(JSON.stringify(_values, "\t"))
	f.close()
