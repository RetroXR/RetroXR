extends ResourceFormatLoader
## Loads "res://<name>.zz". What a load does meanwhile is told by main.gd's `steps`, run on the thread that loads.

static var steps: Dictionary = {}


func _get_recognized_extensions() -> PackedStringArray:
	return PackedStringArray(["zz"])


func _handles_type(_type: StringName) -> bool:
	return true


func _get_resource_type(path: String) -> String:
	return "Resource" if path.ends_with(".zz") else ""


func _load(path: String, _original: String, _sub_threads: bool, _cache: int) -> Variant:
	if steps.has(path):
		(steps[path] as Callable).call()
	return Resource.new()
