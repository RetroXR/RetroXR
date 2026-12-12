## ArcadeCoins — the coins a cabinet's coin slot takes: the game's RETRO XR token, a US quarter and a Japanese 100 yen coin,
## each with its designs (variants). Every one is an ArcadeToken (its `coin_kind` and `model_variant`), so a slot takes any of
## them (ArcadeCoinSlot: the token group), the slot shows the one that went in going in (ArcadeCoinModule.insert_coin_from), and
## a cash box keeps which ones it holds (ArcadeCashPhysics, its box's KINDS_META). A coin is named by its key, "<kind>:<variant>"
## ("token" alone for the token).
##
## A mod adds coins of its own (ModApi.add_coin, register_mod_coin below); they work as these do.
##
## The models are built in RetroXR-models (generic/arcade-token, generic/coin-us-quarter, generic/coin-jp-100-yen) and copied
## to imported-assets/arcade/: each variant of a coin its own GLB, the coin's faces looking along +Y and -Y.
class_name ArcadeCoins

const TOKEN := "token"
const US_QUARTER := "us_quarter"
const JP_100_YEN := "jp_100yen"

## The designs of each, as spawn menu variants (ids without a colon); each has its own GLB. The quarters are the designs the
## US Mint's image policy lets anyone use (the pre-1999 eagle, the Bicentennial, the state quarters); not the 2021 reverse,
## a contract designer's, which needs the Mint's permission. "United States Mint image" is their credit.
const QUARTER_VARIANTS: Array = [
	{"id": "eagle", "label": "Washington, eagle (1965-1998)"},
	{"id": "silver_1964", "label": "Washington, eagle, silver (1964)"},
	{"id": "bicentennial", "label": "Bicentennial drummer (1976)"},
	{"id": "delaware_1999", "label": "Delaware, Caesar Rodney (1999)"},
	{"id": "virginia_2000", "label": "Virginia, Jamestown ships (2000)"},
]
const YEN_VARIANTS: Array = [
	{"id": "sakura", "label": "Cherry blossoms (1967-)"},
	{"id": "inaho_1959", "label": "Rice ears, silver (1959-1966)"},
	{"id": "houou_1957", "label": "Phoenix, silver (1957-1958)"},
]

## kind -> its look and its physics: the label, the GLB (with %s for the variant), radius and thickness (metres), mass (kg),
## the default variant, and the variants as spawn menu rows ({"id", "label"}; ids without a colon).
const KINDS := {
	TOKEN: {"label": "RETRO XR Arcade Token", "glb": "res://imported-assets/arcade/arcade_token.glb",
		"radius": 0.0125, "thickness": 0.002, "mass": 0.008, "default": "", "variants": []},
	# The US Mint: 24.26 mm, 1.75 mm, 5.67 g (clad), 6.25 g (silver, before 1965), 119 reeds.
	US_QUARTER: {"label": "US Quarter (25 cents)", "glb": "res://imported-assets/arcade/coins/us_quarter_%s.glb",
		"radius": 0.01213, "thickness": 0.00175, "mass": 0.00567, "default": "eagle", "variants": QUARTER_VARIANTS},
	# The Japan Mint: 22.6 mm, 1.7 mm, 4.8 g (cupronickel), reeded edge.
	JP_100_YEN: {"label": "100 Yen Coin", "glb": "res://imported-assets/arcade/coins/jp_100yen_%s.glb",
		"radius": 0.0113, "thickness": 0.0017, "mass": 0.0048, "default": "sakura", "variants": YEN_VARIANTS},
}

## Coins mods add (ModApi.add_coin): kind -> the same fields as KINDS, and "owner", the mod's id. A coin key whose kind is
## neither here nor in KINDS (its mod gone) is the token's, so a cash box saved with one still opens.
static var _mod_kinds := {}

static var _meshes := {}

## Which cards' spawn menus offer the coins: every one with a coin slot (the arcade's, the Atomiswave's, the NAOMI's).
const COIN_CARDS: Array[String] = ["arcade", "atomiswave", "naomi", "naomi2"]
## A mod coin's spawn token: this and its kind ("coin:it_100_lire"); the spawn menu builds it with ArcadeToken.build.
const MOD_SPAWN_PREFIX := "coin:"


## Whether `kind` is a coin, the game's or a mod's.
static func has_kind(kind: String) -> bool:
	return KINDS.has(kind) or _mod_kinds.has(kind)


## A coin's fields (KINDS' keys), the token's for an unknown kind.
static func spec(kind: String) -> Dictionary:
	if KINDS.has(kind):
		return KINDS[kind]
	return _mod_kinds.get(kind, KINDS[TOKEN])


## Adds a mod's coin (ModApi.add_coin has the fields); "" or what is wrong with it.
static func register_mod_coin(kind: String, row: Dictionary, owner_id: String) -> String:
	if kind.is_empty() or ":" in kind or " " in kind:
		return "a coin's kind needs a name with no colon or space in it"
	if KINDS.has(kind):
		return "'%s' is one of the game's own coins" % kind
	if _mod_kinds.has(kind) and str((_mod_kinds[kind] as Dictionary).get("owner", "")) != owner_id:
		return "coin '%s' was already added by mod '%s'" % [kind, (_mod_kinds[kind] as Dictionary)["owner"]]
	var label := str(row.get("label", ""))
	if label.is_empty():
		return "a coin needs a label"
	var glb := str(row.get("glb", ""))
	if glb.is_empty():
		return "a coin needs its model (glb)"
	# Real coins run from about 14 mm (a 1 yen is 20, a dime 17.9) to 40 mm across, 1 to 4 mm thick, 0.5 to 30 g.
	var diameter := float(row.get("diameter", 0.0))
	var thick := float(row.get("thickness", 0.0))
	var grams := float(row.get("mass", 0.0))
	if diameter < 0.010 or diameter > 0.050:
		return "diameter %.4f m is not a coin's (0.010 to 0.050)" % diameter
	if thick < 0.0005 or thick > 0.006:
		return "thickness %.4f m is not a coin's (0.0005 to 0.006)" % thick
	if grams < 0.0005 or grams > 0.05:
		return "mass %.4f kg is not a coin's (0.0005 to 0.05)" % grams
	var variants: Array = row.get("variants", [])
	var err := SystemModelRegistry.variants_error(variants)
	if not err.is_empty():
		return err
	var default := str(row.get("default", ""))
	if variants.is_empty():
		if "%s" in glb:
			return "a coin with no variants has one model: glb takes no %s"
		default = ""
	else:
		if not ("%s" in glb):
			return "a coin with variants names its models by variant: glb needs a %s"
		if default.is_empty():
			default = str((variants[0] as Dictionary)["id"])
		elif not variants.any(func(v: Dictionary) -> bool: return str(v["id"]) == default):
			return "default '%s' is not one of the variants" % default
	var entry := str(row.get("entry", ""))
	if not entry.is_empty() and not ResourceLoader.exists(entry):
		return "its coin entry's model does not exist: %s" % entry
	var slit: Variant = row.get("entry_slit")
	if slit != null and not slit is Vector3:
		return "entry_slit is a Vector3 (metres, in the entry's frame)"
	_mod_kinds[kind] = {"label": label, "glb": glb, "radius": diameter * 0.5, "thickness": thick, "mass": grams,
		"default": default, "variants": variants.duplicate(true), "owner": owner_id}
	if not entry.is_empty():
		_mod_kinds[kind]["entry"] = entry
	if slit is Vector3:
		_mod_kinds[kind]["entry_slit"] = slit
	_forget_meshes(kind)
	return ""


## Takes out every coin `owner_id` added.
static func drop_mod(owner_id: String) -> void:
	for kind: String in _mod_kinds.keys():
		if str((_mod_kinds[kind] as Dictionary).get("owner", "")) == owner_id:
			_mod_kinds.erase(kind)
			_forget_meshes(kind)


## The kinds of the coins mods added.
static func mod_kinds() -> Array:
	return _mod_kinds.keys()


static func _forget_meshes(kind: String) -> void:
	for k: String in _meshes.keys():
		if k == kind or k.begins_with(kind + ":"):
			_meshes.erase(k)


static func key(kind: String, variant: String) -> String:
	kind = kind if has_kind(kind) else TOKEN
	return kind if variant.is_empty() or kind == TOKEN else "%s:%s" % [kind, variant]


static func kind_of(coin_key: String) -> String:
	var k := coin_key.get_slice(":", 0)
	return k if has_kind(k) else TOKEN


## What a coin mesh is, for a log line: the coin its model is (the key it is kept under), and its first material's picture.
static func describe_mesh(mesh: Mesh) -> String:
	if mesh == null:
		return "no mesh"
	var what := "token" if mesh == ArcadeCoinModule.token_mesh() else "?"
	for k: String in _meshes:
		if _meshes[k] == mesh and what == "?":
			what = k
	var mat := mesh.surface_get_material(0) as BaseMaterial3D if mesh.get_surface_count() > 0 else null
	var tex := mat.albedo_texture.resource_path.get_file() if mat != null and mat.albedo_texture != null else "no texture"
	return "%s model (%s)" % [what, tex]


static func variant_of(coin_key: String) -> String:
	return coin_key.get_slice(":", 1) if coin_key.contains(":") else ""


static func radius(kind: String) -> float:
	return float(spec(kind)["radius"])


static func mass(kind: String) -> float:
	return float(spec(kind)["mass"])


static func thickness(kind: String) -> float:
	return float(spec(kind)["thickness"])


## A coin's spawn menu variants, or [] for one with none.
static func variants(kind: String) -> Array:
	return (spec(kind) if has_kind(kind) else {}).get("variants", [])


## The mesh of a coin by its key: its variant's GLB (the kind's default variant when it has no file of its own), else the
## token's (ArcadeCoinModule.token_mesh), which has a plain disc of its own to fall back on.
static func mesh_for(coin_key: String) -> Mesh:
	var kind := kind_of(coin_key)
	if kind == TOKEN:
		return ArcadeCoinModule.token_mesh()
	var row: Dictionary = spec(kind)
	var variant := variant_of(coin_key)
	if variant.is_empty():
		variant = str(row["default"])
	var k := key(kind, variant)
	if _meshes.has(k):
		return _meshes[k]
	var mesh: Mesh = null
	for v: String in [variant, str(row["default"])]:
		var path := str(row["glb"]) % v if "%s" in str(row["glb"]) else str(row["glb"])
		if mesh == null and ResourceLoader.exists(path):
			var scene := load(path) as PackedScene
			var inst := scene.instantiate() if scene != null else null
			if inst != null:
				for n in inst.find_children("*", "MeshInstance3D", true, false):
					mesh = (n as MeshInstance3D).mesh
					break
				inst.free()
	if mesh == null:
		mesh = ArcadeCoinModule.token_mesh()
	_meshes[k] = mesh
	return mesh
