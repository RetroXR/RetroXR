## ArcadeCabinetShapes — the cabinets the Morphing Arcade Cabinet can be spawned AS, and keep.
##
## Each is a form the cabinet already takes for some game (ArcadeCabinetSpecs.for_game), picked on the spawn
## menu by holding the cabinet's tile. They are the `variants` of its row (SystemModelRegistry), so the pick is
## the machine's `model_variant`: saved, sent to a session and pictured on the menu as a console's color is.
## The first is the row as it comes, the cabinet that follows the game in its bay.
##
##   id       PERSISTED in saved rooms and preferences: never rename one.
##   romset   the game whose cabinet it is. Only what it looked like is taken: no game is in it.
##   fixed    (optional) a special build of its form (three monitors, a turning ring), which a game of the same
##            form must not turn into the plain one.
##
## A picked cabinet stays what it is whatever board goes in. A game that came in that very kind of cabinet
## brings its own version of it (its gear lever, its gun's pedal, its scope's picture): `own_version`.
class_name ArcadeCabinetShapes
extends RefCounted

const FOLLOW := "morph"

const _UPRIGHT := Color(0.20, 0.32, 0.72)
const _DRIVE := Color(0.85, 0.18, 0.20)
const _FLY := Color(0.35, 0.68, 0.88)
const _RIDE := Color(0.93, 0.52, 0.14)
const _GUN := Color(0.30, 0.56, 0.30)
const _STAGE := Color(0.84, 0.30, 0.66)
const _MUSIC := Color(0.56, 0.36, 0.80)
const _ODD := Color(0.88, 0.78, 0.28)

const ROWS: Array = [
	{"id": FOLLOW, "label": "Follows the Game", "color": Color(0.80, 0.82, 0.86)},
	{"id": "upright_2p", "label": "Two-Player Upright", "color": _UPRIGHT, "romset": "sf2"},
	{"id": "upright_tate", "label": "Tall-Screen Upright", "color": _UPRIGHT, "romset": "1943"},
	{"id": "upright_4p", "label": "Four-Player Upright", "color": _UPRIGHT, "romset": "tmnt"},
	{"id": "upright_6p", "label": "Six-Player, Two Screens", "color": _UPRIGHT, "romset": "xmen6p"},
	{"id": "drive_sit", "label": "Sit-Down Driving", "color": _DRIVE, "romset": "daytona"},
	{"id": "drive_stand", "label": "Stand-Up Driving", "color": _DRIVE, "romset": "polepos"},
	{"id": "drive_three_screens", "label": "Three-Screen Driving", "color": _DRIVE, "romset": "tx1", "fixed": true},
	{"id": "drive_gunner", "label": "Driver and Gunner", "color": _DRIVE, "romset": "luckywld"},
	{"id": "flight", "label": "Flight Cockpit", "color": _FLY, "romset": "aburner2"},
	{"id": "flight_ring", "label": "Rotating Flight Cockpit", "color": _FLY, "romset": "glocr360", "fixed": true},
	{"id": "motorbike", "label": "Motorbike", "color": _RIDE, "romset": "hangon"},
	{"id": "bicycle", "label": "Flying Bicycle", "color": _RIDE, "romset": "propcycl"},
	{"id": "skateboard", "label": "Skateboard", "color": _RIDE, "romset": "topskatr"},
	{"id": "snowboard", "label": "Snowboard", "color": _RIDE, "romset": "alpines"},
	{"id": "skis", "label": "Skis", "color": _RIDE, "romset": "alpinerd"},
	{"id": "guns", "label": "Light Guns", "color": _GUN, "romset": "hotd"},
	{"id": "gun_mounted", "label": "Mounted Gun", "color": _GUN, "romset": "opwolf"},
	{"id": "gun_ride", "label": "Gun Ride with a Bench", "color": _GUN, "romset": "rchase", "fixed": true},
	{"id": "rifle", "label": "Sniper Rifle", "color": _GUN, "romset": "sscope"},
	{"id": "dance", "label": "Dance Stage, Four Arrows", "color": _STAGE, "romset": "ddr2m"},
	{"id": "dance_five", "label": "Dance Stage, Five Panels", "color": _STAGE, "romset": "pumpit1"},
	{"id": "taiko", "label": "Taiko Drums", "color": _MUSIC, "romset": "taiko8"},
	{"id": "guitars", "label": "Guitars", "color": _MUSIC, "romset": "gtrfrks"},
	{"id": "drum_kit", "label": "Drum Kit", "color": _MUSIC, "romset": "drmn"},
	{"id": "dj_decks", "label": "DJ Decks", "color": _MUSIC, "romset": "bm1stmix"},
	{"id": "nine_buttons", "label": "Nine Big Buttons", "color": _MUSIC, "romset": "popn1"},
	{"id": "congas", "label": "Conga Drums", "color": _MUSIC, "romset": "mamboagg"},
	{"id": "hologram", "label": "Hologram Stage", "color": _ODD, "romset": "timetrv"},
	{"id": "slide_levers", "label": "Sliding Levers", "color": _ODD, "romset": "panicprk"},
]


## The shape's row, or {} for the cabinet that follows its game and for an id that is none of these.
static func row(id: String) -> Dictionary:
	for r: Dictionary in ROWS:
		if str(r["id"]) == id and r.has("romset"):
			return r
	return {}


## The spec of shape `id` on the cabinet whose own row is `base`, or {} where there is none.
static func spec(base: Dictionary, id: String) -> Dictionary:
	var r := row(id)
	if r.is_empty() or base.is_empty():
		return {}
	var profile := ArcadeGameProfile.for_romset(str(r["romset"]))
	if not profile.known:
		push_warning("[ArcadeCabinet] shape '%s': the game table has no '%s'" % [id, r["romset"]])
		return {}
	return ArcadeCabinetSpecs.for_game(base, profile)


## Did this game come in the very kind of cabinet shape `id` is? Then the cabinet takes the game's own version
## of it. Never an upright: how many players one is for is what was picked.
static func own_version(id: String, profile: ArcadeGameProfile) -> bool:
	var r := row(id)
	if r.is_empty() or bool(r.get("fixed", false)) or profile == null or not profile.known:
		return false
	var mine := ArcadeGameProfile.for_romset(str(r["romset"]))
	return mine.form() != ArcadeGameProfile.FORM_UPRIGHT and profile.form() == mine.form() \
		and profile.instrument() == mine.instrument()
