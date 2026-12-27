## The Mega Duck's stand-in (docs/dev/megaduck.md).
##
##     "$godot" --headless --path RetroXR res://Tests/megaduck_tests.tscn
extends "res://Tests/shell_handheld_suite.gd"


func _checks() -> void:
	suite_tag = "megaduck"
	systemid = "megaduck"
	cases = 31
	_registry(["megaduck_primitive"], ["Mega Duck", "Mega Duck AC Adapter (6 V)"], "megaduck_ac_adapter")
	_eq(MediaDimensions.cart_size(systemid), Vector3(0.054, 0.0629, 0.007835), "registry/its cartridge is the real one's size")
	_eq(CoreRecommendations.core_for(systemid), "sameduck", "registry/its core")
	var sys := await _handheld("megaduck_primitive")
	var model := sys.get_model() as RetroSystemModelMegaDuck
	_ok(model != null, "duck/its model")
	if model == null:
		return
	_body("duck", "mega_duck", sys, model, Vector3(100.4, 34.8, 156.4))
	_picture("duck", sys, model, 160.0 / 144.0)
	_keys("duck", model)
	_switches("duck", sys, model)
	_jacks("duck", sys, model, "barrel_3_5x1_35")
	_ok(CoverSlots.of(sys).slot("megaduck_ext_cover") != null, "duck/EXT has its cover")
	await _cart("duck", sys, model, 85.4)
	await _cells("duck", sys, model, "megaduck_battery_cover")
