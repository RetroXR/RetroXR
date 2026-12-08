## ArcadeCoins — the coins a cabinet's coin slot takes: the game's RETRO XR token, a US quarter and a Japanese 100 yen coin,
## each with its designs (variants). Every one is an ArcadeToken (its `coin_kind` and `model_variant`), so a slot takes any of
## them (ArcadeCoinSlot: the token group), the slot shows the one that went in going in (ArcadeCoinModule.insert_coin_from), and
## a cash box keeps which ones it holds (ArcadeCashPhysics, its box's KINDS_META). A coin is named by its key, "<kind>:<variant>"
## ("token" alone for the token).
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

static var _meshes := {}


static func key(kind: String, variant: String) -> String:
	kind = kind if KINDS.has(kind) else TOKEN
	return kind if variant.is_empty() or kind == TOKEN else "%s:%s" % [kind, variant]


static func kind_of(coin_key: String) -> String:
	var k := coin_key.get_slice(":", 0)
	return k if KINDS.has(k) else TOKEN


static func variant_of(coin_key: String) -> String:
	return coin_key.get_slice(":", 1) if coin_key.contains(":") else ""


static func radius(kind: String) -> float:
	return float((KINDS.get(kind, KINDS[TOKEN]) as Dictionary)["radius"])


static func mass(kind: String) -> float:
	return float((KINDS.get(kind, KINDS[TOKEN]) as Dictionary)["mass"])


static func thickness(kind: String) -> float:
	return float((KINDS.get(kind, KINDS[TOKEN]) as Dictionary)["thickness"])


## A coin's spawn menu variants, or [] for one with none.
static func variants(kind: String) -> Array:
	return (KINDS.get(kind, {}) as Dictionary).get("variants", [])


## The mesh of a coin by its key: its variant's GLB (the kind's default variant when it has no file of its own), else the
## token's (ArcadeCoinModule.token_mesh), which has a plain disc of its own to fall back on.
static func mesh_for(coin_key: String) -> Mesh:
	var kind := kind_of(coin_key)
	if kind == TOKEN:
		return ArcadeCoinModule.token_mesh()
	var spec: Dictionary = KINDS[kind]
	var variant := variant_of(coin_key)
	if variant.is_empty():
		variant = str(spec["default"])
	var k := key(kind, variant)
	if _meshes.has(k):
		return _meshes[k]
	var mesh: Mesh = null
	for v: String in [variant, str(spec["default"])]:
		var path := str(spec["glb"]) % v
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
