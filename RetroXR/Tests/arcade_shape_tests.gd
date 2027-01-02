## The Morphing Arcade Cabinet spawned as one of its shapes (ArcadeCabinetShapes), from the spawn menu's held tile.
##
##     "$godot" --headless --path RetroXR res://Tests/arcade_shape_tests.tscn
##
##   rows/   every shape names a game the table has, and no two build the same cabinet; the card offers them
##   stand/  every shape stands, wired, as it enters the room: its panels, its guns (once), no second build
##   keep/   a board of another kind leaves the shape and all its parts; one of its own kind brings its version
##   save/   the shape is in the save entry and comes back; the cabinet that follows its game still does
extends "res://Tests/arcade_form_tests.gd"


func _run() -> void:
	suite_tag = "shape"
	if _want("rows"):
		_group_rows()
	if _want("stand"):
		await _group_stand()
		await _clear()
	if _want("keep"):
		await _group_keep()
		await _clear()
	if _want("save"):
		await _group_save()
		await _clear()


func _base() -> Dictionary:
	var base := S.variant("generic")
	base["variant"] = "generic"
	return base


func _shaped(id: String) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.model_id = ArcadeProfiles.CABINET_MODEL_ID
	sys.systemid = "arcade"
	sys.model_variant = id
	sys.position = Vector3(_spawned.size() * 4.0, 0, 0)
	sys.freeze = true
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	return sys


func _model_of(sys: RetroSystem) -> RetroSystemModelArcadeCabinet:
	return sys.get_model() as RetroSystemModelArcadeCabinet


func _group_rows() -> void:
	_ok(SystemModelRegistry.variants_error(ArcadeCabinetShapes.ROWS).is_empty(), "rows: the shapes are well-formed variants")
	_ok(ArcadeCabinetShapes.spec(_base(), ArcadeCabinetShapes.FOLLOW).is_empty(), "rows: the first follows the game: it has no spec")
	var built: Array = []
	for r: Dictionary in ArcadeCabinetShapes.ROWS.slice(1):
		var id := str(r["id"])
		var spec := ArcadeCabinetShapes.spec(_base(), id)
		_ok(not spec.is_empty(), "rows: %s has a spec (%s is in the table)" % [id, r["romset"]])
		var twin := ""
		for other: Array in built:
			if S._same_form(spec, other[1]):
				twin = str(other[0])
		_ok(twin.is_empty(), "rows: %s is a cabinet of its own" % id, twin)
		built.append([id, spec])
	var item := {}
	for i: Dictionary in SpawnCatalog.items_for("arcade"):
		if str(i.get("model_id", "")) == ArcadeProfiles.CABINET_MODEL_ID:
			item = i
	_ok((item.get("variants", []) as Array).size() == ArcadeCabinetShapes.ROWS.size()
			and str(item.get("variants_heading", "")) == "Cabinet Shape", "rows: the arcade card offers them, as shapes")
	_eq(SpawnCatalog.variant_of_token(SpawnCatalog.spawn_token("arcade", item, "flight")), "flight", "rows: and its token carries the one picked")


func _group_stand() -> void:
	for r: Dictionary in ArcadeCabinetShapes.ROWS.slice(1):
		var id := str(r["id"])
		var sys := _shaped(id)
		var model := _model_of(sys)
		var want := ArcadeCabinetShapes.spec(_base(), id)
		_ok(S._same_form(model.form_spec(), want), "stand: %s stands as it enters the room" % id)
		var rebuilt := [0]
		model.form_changed.connect(func() -> void: rebuilt[0] += 1)
		await _wait(8)
		_eq(rebuilt[0], 0, "stand: %s is not built a second time" % id)
		_eq(sys.captive_controllers().size(), int(want["guns"]), "stand: %s carries its guns, once" % id)
		var cabinets := model.get_children().filter(func(n: Node) -> bool: return str(n.name).begins_with("Cabinet"))
		_eq(cabinets.size(), 1, "stand: %s is one cabinet" % id)
		_ok(not _panels(model).is_empty() and not _doors(model).is_empty(), "stand: %s has a panel and a coin door" % id)
		await _clear()


func _group_keep() -> void:
	# An upright for four, with a game for two: nothing of it goes.
	var four := _shaped("upright_4p")
	await _wait(8)
	var model := _model_of(four)
	await _board(four, "pacman")
	_ok(S._same_form(model.form_spec(), ArcadeCabinetShapes.spec(_base(), "upright_4p")), "keep: a four-player upright stays one for Pac-Man")
	_ok(_panels(model).size() == 4 and _panels(model).all(func(p: Node3D) -> bool: return p.visible), "keep: with all four panels drawn")
	_eq(model.game_profile().romset, "pacman", "keep: while the game in it is known")
	await _clear()
	# A driving cockpit: another kind of game leaves it, a driving game brings its own version.
	var car := _shaped("drive_sit")
	await _wait(8)
	model = _model_of(car)
	await _board(car, "sf2")
	_ok(model.form_spec().has("cockpit"), "keep: a driving cockpit stays one for Street Fighter II")
	await _pull(car)
	await _board(car, "outrun")
	_ok(S._same_form(model.form_spec(), _spec("outrun")), "keep: and takes Out Run's own cockpit")
	await _pull(car)
	_ok(S._same_form(model.form_spec(), ArcadeCabinetShapes.spec(_base(), "drive_sit")), "keep: the board out, it is the shape picked again")
	await _clear()
	_ok(not ArcadeCabinetShapes.own_version("drive_three_screens", P.for_romset("daytona")), "keep: three screens are not turned into one by a driving game")
	_ok(not ArcadeCabinetShapes.own_version("taiko", P.for_romset("gtrfrks")), "keep: nor drums into guitars")
	_ok(ArcadeCabinetShapes.own_version("rifle", P.for_romset("sscope2")), "keep: a rifle cabinet takes the game's own scope")


func _group_save() -> void:
	var sys := _shaped("dance")
	await _wait(8)
	var store := ScenePersistence.new()
	var entry := store.serialize_node(sys, 1, {sys: 1})
	_eq(str(entry.get("model_variant", "")), "dance", "save: the shape is saved")
	var back := store.deserialize_object(JSON.parse_string(JSON.stringify(entry))) as RetroSystem
	back.position = Vector3(8, 0, 0)
	back.freeze = true
	add_child(back)
	_spawned.append(back)
	_ok(_model_of(back).form_spec().has("stage"), "save: and a dance stage comes back")
	await _clear()
	var plain := _shaped("")
	await _wait(8)
	_ok(S._same_form(_model_of(plain).form_spec(), _base()), "save: a cabinet with no shape is the upright it was")
	await _board(plain, "daytona")
	_ok(_model_of(plain).form_spec().has("cockpit"), "save: and still follows its game")
	await _clear()
	var unknown := _shaped("no_such_shape")
	await _wait(4)
	_ok(S._same_form(_model_of(unknown).form_spec(), _base()), "save: a shape this build does not know is the plain cabinet")
