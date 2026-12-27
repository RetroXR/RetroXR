## The Watara Supervision's stand-ins: the 9205 on its bending neck, the flat GB-2000, the TV-Link's base and its connection
## cartridge (docs/dev/supervision.md).
##
##     "$godot" --headless --path RetroXR res://Tests/supervision_tests.tscn
extends "res://Tests/shell_handheld_suite.gd"

const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const ADAPTOR := "supervision_tvlink_adaptor"
const BASE := "supervision_tvlink"


func _checks() -> void:
	suite_tag = "supervision"
	systemid = "supervision"
	cases = 80
	_registry(["supervision", "supervision_flat"], ["Supervision", "Supervision (GB-2000)", "Supervision TV-Link", "Supervision TV-Link Cartridge",
		"Supervision AC Adapter (6 V)", "Supervision TV-Link AC Adapter (9 V)", "Mono Composite Cable"], "supervision_ac_adapter")
	_eq(MediaDimensions.cart_size(systemid), Vector3(0.05684, 0.0584, 0.0106), "registry/its cartridge is the real one's size")
	await _look("bend", "supervision", "supervision_bend", Vector3(122.4, 37.0, 205.5), 50.6)
	await _look("flat", "supervision_flat", "supervision_flat", Vector3(97.0, 34.5, 169.0), 51.6)
	await _neck()
	await _tv_link()


func _look(tag: String, id: String, kind: String, size_mm: Vector3, top_y: float) -> void:
	var sys := await _handheld(id)
	var model := sys.get_model() as RetroSystemModelSupervision
	_ok(model != null and model.look == tag, tag + "/its model")
	var mat := model._lcd_material_for(false, PlaceholderTexture2D.new())
	_ok(mat.shader.resource_path.ends_with("segment_lcd_lit.gdshader") and
		(mat.get_shader_parameter("glass") as Color).is_equal_approx((model._screen_off_material as StandardMaterial3D).albedo_color),
		tag + "/the core's white is the bare panel's color", str(mat.get_shader_parameter("glass")))
	if model == null:
		return
	_body(tag, kind, sys, model, size_mm)
	_picture(tag, sys, model, 1.0)
	_keys(tag, model)
	_switches(tag, sys, model)
	_jacks(tag, sys, model, "barrel_5_5x2_1")
	await _cart(tag, sys, model, top_y)
	await _cells(tag, sys, model, "supervision_battery_cover" if tag == "bend" else "supervision_flat_battery_cover")
	await _clear()


func _neck() -> void:
	var sys := await _handheld("supervision")
	var model := sys.get_model() as RetroSystemModelSupervision
	var cart := await _game("A.sv")
	(sys.get_node("CartridgeSlot") as XRToolsSnapZone).pick_up_object(cart)
	await _secs(0.4)
	var dc := sys.find_children("*", "DcPort", true, false)[0] as Node3D
	var lent := SeatedCollision.lent_shapes(sys, cart)
	var was := [sys.to_local(cart.global_position), sys.to_local(dc.global_position), lent[0].position if not lent.is_empty() else Vector3.ZERO]
	model.set_menu_row("neck", 30.0)
	await _secs(0.4)
	_ok(is_equal_approx(model.neck_deg(), 30.0), "neck/it bends")
	var screen := sys.global_basis.inverse() * model.get_builtin_screen().global_basis.z.normalized()
	_ok(absf(rad_to_deg(screen.angle_to(Vector3.UP)) - 30.0) < 0.1 and screen.z > 0.0, "neck/the screen turns to face the player", str(screen))
	lent = SeatedCollision.lent_shapes(sys, cart)
	var now := [sys.to_local(cart.global_position), sys.to_local(dc.global_position), lent[0].position if not lent.is_empty() else Vector3.ZERO]
	_ok(now[0].distance_to(was[0]) > 0.03, "neck/the cartridge goes with it", str(now[0] - was[0]))
	_ok(now[1].distance_to(was[1]) > 0.03 and dc.global_position.distance_to(model._part("DCPort").global_position) < 0.015, "neck/and DC IN")
	_ok(now[2].distance_to(was[2]) > 0.03, "neck/and what the cartridge bumps into")
	_ok(absf(model._part("Neck3Pivot").rotation.x - deg_to_rad(15.0)) < 0.001, "neck/the folds share the bend")
	model.set_menu_row("neck", 90.0)
	_ok(is_equal_approx(model.neck_deg(), 30.0), "neck/and no further than the real one's")
	var leg := model._part("KickstandLPivot")
	var tip := leg.to_global(Vector3(0, -0.028, 0))
	var hinge := model.find_child("KickstandLHinge", true, false) as VRHinge
	hinge.set_rotation_deg_no_signal(70.0)
	await _wait(3)
	_ok((leg.to_global(Vector3(0, -0.028, 0)) - tip).dot(model._head.global_basis.z) < -0.02, "neck/a leg opens out of the back")
	_ok(hinge.is_in_group(ScenePersistence.CONTROL_GROUP), "neck/and a save keeps how it stands")
	await _clear()


func _unit(id: String, at: Vector3) -> RetroExpansion:
	var unit := EXPANSION_SCENE.instantiate() as RetroExpansion
	unit.expansion_id = id
	return await _put(unit, at) as RetroExpansion


func _tv_link() -> void:
	_eq(Array(ExpansionCatalog.ids_for_host(systemid)), [ADAPTOR, BASE], "tvlink/its two halves")
	var sys := await _handheld("supervision")
	var base := await _unit(BASE, Vector3(0.0, 0.9, 0.05))
	var adaptor := await _unit(ADAPTOR, Vector3(0.4, 1.0, 0.3))
	for unit: RetroExpansion in [base, adaptor]:
		var box := RetroExpansion._mesh_bounds(unit.get_node("Shell") as Node3D)
		_ok((box.size - unit.size()).abs()[(box.size - unit.size()).abs().max_axis_index()] < 0.0045, "tvlink/%s: its row's size" % unit.expansion_id, str(box.size))
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	slot.pick_up_object(adaptor)
	var plug := (adaptor.get("_lead") as UnitLead).plug_at(0)
	(base.find_children("*", "UnitLeadPort", true, false)[0] as XRToolsSnapZone).pick_up_object(plug)
	await _secs(0.6)
	_ok(adaptor.get_host() == sys and base.get_host() == sys, "tvlink/the cartridge in the slot brings the base with it")
	var shell := (sys.get_model().get_node("Shell") as Node3D).global_transform
	var top := shell.affine_inverse() * (adaptor.global_transform * Vector3(0, 0.0325, 0)) * 1000.0
	_ok(absf(top.y - 57.1) < 1.0 and adaptor.global_basis.z.normalized().dot(-shell.basis.z) > 0.999, "tvlink/it sits as a game does, 6.6 further out", str(top))
	var cart := await _game("B.sv")
	var bay := base._bays[0] as XRToolsSnapZone
	_ok(base._accepts_media(cart), "tvlink/the base takes a game card")
	bay.pick_up_object(cart)
	await _secs(1.6)
	var middle := base._shell_node("CardMiddle").global_position
	_ok(base.get_media() == cart and cart.global_position.distance_to(middle) < 0.001 and cart.global_basis.z.normalized().dot(Vector3.DOWN) > 0.99,
		"tvlink/label down, where the real one stops", str((cart.global_position - middle) * 1000.0))
	_eq(sys.expansion_launch().expansion_roms(sys.expansion_boot()), ["/roms/supervision/B.sv"], "tvlink/and the handheld plays it")
	var names := ExpansionDockAv.sockets(base).map(func(p: Node) -> String: return str(p.name))
	names.sort()
	_eq(names, ["Audio", "Video"], "tvlink/VIDEO and AUDIO are sockets")
	var off := []
	for p: Node3D in ExpansionDockAv.sockets(base):
		if p.global_basis.z.normalized().dot(-base.global_basis.z) < 0.999 or p.global_position.distance_to(base._shell_node("%sPort" % p.name).global_position) > 0.013:
			off.append(str(p.name))
	_eq(off, [], "tvlink/on its back")
	_ok(ExpansionDockAv.carrier(base) == sys, "tvlink/that carry the handheld's picture")
	AppPrefs.power_simulation = true
	MainsPower.changed(get_tree())
	await _wait(3)
	var lamp := base._shell_node("PowerLamp") as MeshInstance3D
	var lit := [(lamp.get_active_material(0) as BaseMaterial3D).emission_enabled]
	_ok(ExpansionDockAv.carrier(base) == null, "tvlink/but not with no power")
	var cells := CellSlots.of(base)
	var zone := CoverSlots.of(base).slot("supervision_tvlink_battery_cover")
	_ok(cells != null and cells.seats().size() == 4 and zone != null and zone.picked_up_object is PortCover, "tvlink/four AA places behind a door underneath")
	if zone != null and zone.picked_up_object != null:
		var door := zone.picked_up_object
		zone.drop_object()
		door.set("freeze", true)
		(door as Node3D).global_position = Vector3(0, -1, 0)
		for i in 4:
			var cell := await _put(CELL.instantiate() as Node3D, Vector3(0.9, 1.0, 0.1 * i))
			cells.slot(cells.seats()[i]).pick_up_object(cell)
		await _wait(5)
	_ok(ExpansionDockAv.carrier(base) == sys, "tvlink/and on its own cells it does")
	lit.append((lamp.get_active_material(0) as BaseMaterial3D).emission_enabled)
	_eq(lit, [false, true], "tvlink/POWER ON is lit while it has power")
	_ok(base.find_children("*", "DcPort", true, false).any(func(p: Node) -> bool: return str(p.get("connector")) == "barrel_5_5x2_1"), "tvlink/or on DC 9V")
