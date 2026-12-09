## A mod's coin (ModApi.add_coin): it joins the game's coins and works as they do.
##
##   godot --path . --resolution 640x480 res://Tests/arcade_mod_coin_tests.tscn -- --no-mods
##
## The coin, with two designs, uses the game's own quarter models for its files, so the test needs no mod pack. Checked:
## it is a coin of its own (its size and mass, its key round trip); its row and designs are on every card with a coin slot
## (arcade, Atomiswave, NAOMI, NAOMI 2) and not on others; a held row's token reads back as the coin and its design; a coin
## built from it has its design's mesh and its size; rows that are wrong are refused with a reason, and a second mod cannot
## take a kind; dropping the mod takes the coin and its rows out, and a saved key of it reads as the token.
extends Node

var _pass := 0
var _fail := 0
var _hooks: ModHooks = null

const KIND := "test_lire"
const GLB := "res://imported-assets/arcade/coins/us_quarter_%s.glb"


func _ready() -> void:
	get_tree().create_timer(90).timeout.connect(func() -> void: get_tree().quit(1))
	_hooks = ModHooks.new(get_tree())
	await get_tree().process_frame
	_run()
	print("[modcoin] RESULT %d passed, %d failed: %s" % [_pass, _fail, "PASS" if _fail == 0 else "FAIL"])
	get_tree().quit(0 if _fail == 0 else 1)


func _ok(cond: bool, what: String) -> void:
	if cond:
		_pass += 1
		print("[modcoin] PASS  ", what)
	else:
		_fail += 1
		print("[modcoin] FAIL  ", what)


func _api(mod_id: String) -> ModApi:
	return ModApi.new(ModManifest.parse({"id": mod_id, "api_version": 1,
		"entry": "res://mods/%s/m.gd" % mod_id, "name": mod_id, "version": "1.0.0"}), _hooks)


func _row(extra := {}) -> Dictionary:
	var row := {"label": "Test 100 Lire", "glb": GLB, "diameter": 0.0278, "thickness": 0.0018, "mass": 0.008,
		"variants": [{"id": "eagle", "label": "Minerva"}, {"id": "bicentennial", "label": "Steel"}],
		"default": "bicentennial"}
	row.merge(extra, true)
	return row


func _coin_row(card: String) -> Dictionary:
	for item: Dictionary in SpawnCatalog.items_for(card):
		if str(item.get("spawn", "")) == ArcadeCoins.MOD_SPAWN_PREFIX + KIND:
			return item
	return {}


func _run() -> void:
	var api := _api("test.coins")
	_ok(api.add_coin(KIND, _row()), "add_coin takes a coin with two designs")
	_ok(ArcadeCoins.has_kind(KIND), "it is a coin kind")
	# The coin buckets come full of it too, of its designs mixed.
	var offered := true
	for card: String in ArcadeCoins.COIN_CARDS:
		for item: Dictionary in SpawnCatalog.items_for(card):
			if str(item.get("spawn", "")).begins_with(ArcadeCoinBucket.SPAWN_PREFIX):
				offered = offered and (item.get("variants", []) as Array).any(func(v: Dictionary) -> bool: return str(v["id"]) == KIND) \
					and str(((item["variants"] as Array).back() as Dictionary)["id"]) == ArcadeCoinBucket.EMPTY
	_ok(offered, "the token cup's and the coin pail's rows offer one full of it, on every coin card")
	var pail := ArcadeCoinBucket.build(ArcadeCoinBucket.PAIL)
	SystemModelRegistry.set_variant_of(pail, KIND)
	add_child(pail)
	var held: Array = pail.get_meta(&"cash_kinds", [])
	_ok(held.size() == 60 and held.count(ArcadeCoins.key(KIND, "eagle")) > 5 and held.count(ArcadeCoins.key(KIND, "bicentennial")) > 5
		and held.count(ArcadeCoins.key(KIND, "eagle")) + held.count(ArcadeCoins.key(KIND, "bicentennial")) == 60,
		"a pail spawned full of it holds sixty, of both its designs")
	pail.free()
	for n in get_children():
		if n is ArcadeToken:
			n.free()
	_ok(is_equal_approx(ArcadeCoins.radius(KIND), 0.0139) and is_equal_approx(ArcadeCoins.thickness(KIND), 0.0018)
		and is_equal_approx(ArcadeCoins.mass(KIND), 0.008), "its radius (half the diameter), thickness and mass")
	var k := ArcadeCoins.key(KIND, "eagle")
	_ok(k == KIND + ":eagle" and ArcadeCoins.kind_of(k) == KIND and ArcadeCoins.variant_of(k) == "eagle",
		"its key round trips (%s)" % k)
	_ok(ArcadeCoins.variants(KIND).size() == 2, "its two designs")

	for card: String in ArcadeCoins.COIN_CARDS:
		var row := _coin_row(card)
		_ok(not row.is_empty() and str(row.get("label", "")) == "Test 100 Lire"
			and (row.get("variants", []) as Array).size() == 2, "its row and designs on the %s card" % card)
	_ok(_coin_row("snes").is_empty(), "no row on a card without a coin slot (snes)")

	var parsed := SpawnCatalog.parse_token("as:eagle:" + ArcadeCoins.MOD_SPAWN_PREFIX + KIND)
	_ok(str(parsed["token"]) == ArcadeCoins.MOD_SPAWN_PREFIX + KIND and str(parsed["variant"]) == "eagle",
		"a held row's token is the coin and its design (%s, %s)" % [parsed["token"], parsed["variant"]])

	# What the spawn menu does with it: build by kind, then the row's design as model_variant.
	var coin := ArcadeToken.build(KIND)
	SystemModelRegistry.set_variant_of(coin, "eagle")
	var mesh := (coin.get_node_or_null("Mesh") as MeshInstance3D)
	var eagle := ArcadeCoins.mesh_for(ArcadeCoins.US_QUARTER + ":eagle")
	var bicent := ArcadeCoins.mesh_for(ArcadeCoins.US_QUARTER + ":bicentennial")
	_ok(coin.coin_kind == KIND and coin.coin_key() == KIND + ":eagle", "a built coin is the mod's (%s)" % coin.coin_key())
	_ok(mesh != null and mesh.mesh != null and mesh.mesh.get_faces() == eagle.get_faces(),
		"it wears its design's model")
	_ok(is_equal_approx(coin.mass, 0.008), "it weighs its mass")
	var plain := ArcadeCoins.mesh_for(KIND)
	_ok(plain != null and plain.get_faces() == bicent.get_faces(), "a coin with no design named is the default design")
	coin.free()

	# Rows that are wrong, each refused with a reason.
	var bad := _api("test.badcoins")
	_ok(not bad.add_coin("it:lire", _row()), "refused: a colon in the kind")
	_ok(not bad.add_coin(ArcadeCoins.US_QUARTER, _row()), "refused: one of the game's coins")
	_ok(not bad.add_coin(KIND, _row()), "refused: a kind another mod added")
	_ok(not bad.add_coin("big", _row({"diameter": 0.2})), "refused: a coin 20 cm across")
	_ok(not bad.add_coin("thin", _row({"thickness": 0.0})), "refused: no thickness")
	_ok(not bad.add_coin("nofmt", _row({"glb": "res://x.glb"})), "refused: designs with one model file")
	_ok(not bad.add_coin("onefmt", _row({"variants": []})), "refused: one model named by design")
	_ok(not bad.add_coin("nodef", _row({"default": "gold"})), "refused: a default that is not a design")
	_ok(not bad.add_coin("nolabel", _row({"label": ""})), "refused: no label")
	_ok(not ArcadeCoins.has_kind("big") and not ArcadeCoins.has_kind("nofmt"), "nothing refused was added")
	var one := _api("test.onecoin")
	_ok(one.add_coin("test_token", _row({"glb": "res://imported-assets/arcade/coins/us_quarter_eagle.glb",
		"variants": [], "default": ""})), "a coin with one model and no designs")
	_ok(ArcadeCoins.mesh_for("test_token") != null and ArcadeCoins.key("test_token", "") == "test_token",
		"its model and its key")

	# Dropping the mod takes it out.
	api.withdraw()
	_ok(not ArcadeCoins.has_kind(KIND), "dropped: no longer a coin")
	_ok(ArcadeCoins.kind_of(KIND + ":eagle") == ArcadeCoins.TOKEN, "dropped: a saved key of it reads as the token")
	var left := true
	for card: String in ArcadeCoins.COIN_CARDS:
		left = left and _coin_row(card).is_empty()
	_ok(left, "dropped: its rows are off every card")
	_ok(ArcadeCoins.has_kind("test_token"), "the other mod's coin stays")
	one.withdraw()
