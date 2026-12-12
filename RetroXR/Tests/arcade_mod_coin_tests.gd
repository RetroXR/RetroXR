## A mod's coin (ModApi.add_coin): it joins the game's coins and works as they do.
##
##   godot --path . --resolution 640x480 res://Tests/arcade_mod_coin_tests.tscn -- --no-mods
##
## The coin, with two designs, uses the game's own quarter models for its files, so the test needs no mod pack. Checked:
## it is a coin of its own (its size and mass, its key round trip); its row and designs are on every card with a coin slot
## (arcade, Atomiswave, NAOMI, NAOMI 2) and not on others; a held row's token reads back as the coin and its design; a coin
## built from it has its design's mesh and its size; rows that are wrong are refused with a reason, and a second mod cannot
## take a kind; dropping the mod takes the coin and its rows out, and a saved key of it reads as the token.
## A design a mod adds to one of the GAME's coins (ModApi.add_coin_design; _run_designs): on that coin's row after the game's,
## its own model, among a bucket's and a slot's random picks; the token gains its first designs, its own key unchanged; wrong
## ones refused; withdrawn, a saved coin in it wears its coin's default and the rows are as they were.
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
	_run_designs()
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


func _quarter_row(card: String, spawn: String) -> Dictionary:
	for item: Dictionary in SpawnCatalog.items_for(card):
		if str(item.get("spawn", "")) == spawn:
			return item
	return {}


func _run_designs() -> void:
	# Its model is the yen's (any GLB the game ships is a coin model): a different mesh from every quarter's.
	const XMAS_GLB := "res://imported-assets/arcade/coins/jp_100yen_sakura.glb"
	const STAR_GLB := "res://imported-assets/arcade/coins/us_quarter_eagle.glb"
	var quarters := ArcadeCoins.QUARTER_VARIANTS.size()
	_ok(_quarter_row("arcade", "arcade_token").get("variants", []).is_empty(),
		"designs: with no mod, the token's row has none")
	var api := _api("test.designs")
	_ok(api.add_coin_design(ArcadeCoins.US_QUARTER, {"id": "xmas", "label": "Christmas", "glb": XMAS_GLB,
		"color": Color8(170, 20, 30)}), "designs: a quarter design is added")
	_ok(api.add_coin_design(ArcadeCoins.TOKEN, {"id": "star", "label": "Star", "glb": STAR_GLB}),
		"designs: a token design is added")
	var listed := ArcadeCoins.variants(ArcadeCoins.US_QUARTER)
	_ok(listed.size() == quarters + 1 and str(listed[0]["id"]) == "eagle" and str(listed.back()["id"]) == "xmas"
		and listed.back().get("color") == Color8(170, 20, 30), "designs: listed after the game's, with its swatch")
	var all_rows := true
	for card: String in ArcadeCoins.COIN_CARDS:
		var q := _quarter_row(card, "coin_us_quarter")
		var t := _quarter_row(card, "arcade_token")
		all_rows = all_rows and (q.get("variants", []) as Array).size() == quarters + 1 \
			and (t.get("variants", []) as Array).size() == 2 \
			and str((t["variants"] as Array)[0]["id"]) == ArcadeCoins.TOKEN_STANDARD
	_ok(all_rows, "designs: the quarter's and the token's rows offer them on every coin card, the token's own first")
	_ok(ArcadeCoins.QUARTER_VARIANTS.size() == quarters, "designs: the game's own list is never written")
	# The models.
	var xmas := ArcadeCoins.mesh_for(ArcadeCoins.key(ArcadeCoins.US_QUARTER, "xmas"))
	var yen := ArcadeCoins.mesh_for(ArcadeCoins.key(ArcadeCoins.JP_100_YEN, "sakura"))
	var eagle := ArcadeCoins.mesh_for(ArcadeCoins.key(ArcadeCoins.US_QUARTER, "eagle"))
	_ok(xmas != null and xmas.get_faces() == yen.get_faces() and xmas.get_faces() != eagle.get_faces(),
		"designs: a quarter in it wears its model")
	var coin := ArcadeToken.build(ArcadeCoins.US_QUARTER)
	SystemModelRegistry.set_variant_of(coin, "xmas")
	var mesh := coin.get_node_or_null("Mesh") as MeshInstance3D
	_ok(mesh != null and mesh.mesh == xmas and coin.coin_key() == "us_quarter:xmas"
		and is_equal_approx(coin.mass, ArcadeCoins.mass(ArcadeCoins.US_QUARTER)),
		"designs: a spawned quarter in it has its model and a quarter's mass")
	coin.free()
	var star := ArcadeCoins.mesh_for(ArcadeCoins.key(ArcadeCoins.TOKEN, "star"))
	_ok(ArcadeCoins.key(ArcadeCoins.TOKEN, "star") == "token:star" and star.get_faces() == eagle.get_faces(),
		"designs: a token in its design is 'token:star' and wears its model")
	_ok(ArcadeCoins.key(ArcadeCoins.TOKEN, ArcadeCoins.TOKEN_STANDARD) == ArcadeCoins.TOKEN
		and ArcadeCoins.key(ArcadeCoins.TOKEN, "") == ArcadeCoins.TOKEN
		and ArcadeCoins.mesh_for(ArcadeCoins.TOKEN) == ArcadeCoinModule.token_mesh(),
		"designs: the token in its own design is still 'token', and its own model")
	# Picked at random as the game's are: a pail of quarters, a token slot's dealt coin.
	var pail := ArcadeCoinBucket.build(ArcadeCoinBucket.PAIL)
	SystemModelRegistry.set_variant_of(pail, ArcadeCoins.US_QUARTER)
	add_child(pail)
	var held: Array = pail.get_meta(&"cash_kinds", [])
	_ok(held.has("us_quarter:xmas") and held.has("us_quarter:eagle"), "designs: a pail of quarters holds some of it too")
	pail.free()
	for n in get_children():
		if n is ArcadeToken:
			n.free()
	var slot := ArcadeCoinModule.new()
	var dealt := {}
	for i in 200:
		dealt[slot.roll_coin_key()] = true
	_ok(dealt.has("token:star") and dealt.has(ArcadeCoins.TOKEN) and dealt.size() == 2,
		"designs: a token slot deals the token in either design (%s)" % str(dealt.keys()))
	slot.free()
	# Wrong ones.
	var bad := _api("test.baddesigns")
	_ok(not bad.add_coin_design("it_lire", {"id": "a", "label": "A", "glb": XMAS_GLB}), "designs refused: not a game coin")
	_ok(not bad.add_coin_design(ArcadeCoins.US_QUARTER, {"id": "eagle", "label": "A", "glb": XMAS_GLB}),
		"designs refused: a design the game has")
	_ok(not bad.add_coin_design(ArcadeCoins.US_QUARTER, {"id": "xmas", "label": "A", "glb": XMAS_GLB}),
		"designs refused: a design another mod added")
	_ok(not bad.add_coin_design(ArcadeCoins.TOKEN, {"id": ArcadeCoins.TOKEN_STANDARD, "label": "A", "glb": XMAS_GLB}),
		"designs refused: the token's own")
	_ok(not bad.add_coin_design(ArcadeCoins.US_QUARTER, {"id": "a:b", "label": "A", "glb": XMAS_GLB}),
		"designs refused: a colon in the id")
	_ok(not bad.add_coin_design(ArcadeCoins.US_QUARTER, {"id": "nofile", "label": "A", "glb": "res://nope.glb"}),
		"designs refused: a model that is not there")
	_ok(not bad.add_coin_design(ArcadeCoins.US_QUARTER, {"id": "nolabel", "glb": XMAS_GLB}), "designs refused: no label")
	_ok(ArcadeCoins.variants(ArcadeCoins.US_QUARTER).size() == quarters + 1, "designs: nothing refused was added")
	# Withdrawn.
	api.withdraw()
	_ok(ArcadeCoins.variants(ArcadeCoins.US_QUARTER) == ArcadeCoins.QUARTER_VARIANTS
		and ArcadeCoins.variants(ArcadeCoins.TOKEN).is_empty(), "designs withdrawn: the coins' lists are the game's")
	_ok(ArcadeCoins.mesh_for("us_quarter:xmas").get_faces() == eagle.get_faces()
		and ArcadeCoins.mesh_for("token:star") == ArcadeCoinModule.token_mesh()
		and ArcadeCoins.kind_of("token:star") == ArcadeCoins.TOKEN,
		"designs withdrawn: a saved coin in one wears its coin's default")
	_ok(_quarter_row("arcade", "arcade_token").get("variants", []).is_empty()
		and (_quarter_row("arcade", "coin_us_quarter").get("variants", []) as Array).size() == quarters,
		"designs withdrawn: the rows are as they were")
