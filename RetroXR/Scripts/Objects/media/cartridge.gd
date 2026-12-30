## RetroCartridge — pickable cartridge carrying a ROM file path.
## Must be in the "cartridge" group to snap into a RetroSystem's CartridgeSlot.
##
## Battery saves: each physical cartridge owns a persistent save identity
## (save_id). Its .srm lives at save/<core>/<game_stem>/<save_id>.srm — like a
## real cartridge, two copies of the same game hold independent saves. Files
## are NEVER deleted; the cartridge options panel can bind any existing .srm
## for this game back onto this cartridge (save recovery).
class_name RetroCartridge
extends XRToolsPickable


## The panels are LOADED on first use, never preloaded: the panel's script
## compiles a class graph that comes back round to RetroCartridge, and the
## inner compile of this file then captured the panel scene while it was still
## loading -- an EMPTY PackedScene (node count 0), so Tab on a cartridge
## dereferenced a null panel (2026-11-03, a GBC cartridge from the spawn menu).
const OPTIONS_PANEL_PATH := "res://Scenes/UI/cartridge_options_panel.tscn"
## A Satellaview memory pack spawns as a cartridge but is a medium, not a game,
## so it gets its own panel rather than one offering saves it cannot have.
const PACK_PANEL_PATH := "res://Scenes/UI/bsx_pack_panel.tscn"

## The full path to the ROM file this cartridge represents
@export_global_file var rom_path: String = ""

## Display label (game name, shown on the cartridge face and in spawn menu)
@export var game_label: String = "":
	set(v):
		game_label = v
		_update_label()

## Persistent battery-save identity. Generated once at first _ready; restored
## from saves/snapshots so the cartridge keeps its .srm across sessions.
@export var save_id: String = ""

## The systemid this game belongs to (e.g. "nes"). Set by the spawn menu and
## back-filled when the cartridge is inserted into a console — used to resolve
## the core name for the save-recovery list.
@export var systemid: String = ""
## What physical medium this piece is (MediaForm.KIND_*): a C64 .crt a cartridge, a
## .tap a cassette, a .d64 a 5.25-inch disk. Set by the spawner and saved with the
## room; empty, it is worked out from systemid and rom_path in _ready, so a piece
## from an older save gets the same answer. Slots that take only some kinds
## (RetroSystemModel.accepted_media_kinds, a unit row's media_kinds) read it.
@export var media_kind: String = ""

## Built for the menu (MenuThumbBaker, a case's hubs on a tile), not the room: its label is kept at a tile's size
## (MediaArtCache). Set before _ready.
var for_picture := false

## A shell the player asked for at spawn, overriding the one the ROM shipped in.
## A CartridgeShellPalette id; empty, or an id the palette does not hold, is the
## ROM's own. N64, Game Boy, Game Boy Color, Game Boy Advance, Super NES and NES
## only, and read once, in _ready. On a Game Boy or Game Boy Color ROM it also picks the
## body whose palette holds it (GbcCartShell).
@export var shell_preset: StringName = &""

## A colour the player mixed at spawn, "#rrggbb", painted over the whole shell in
## place of any preset -- forced or the ROM's own. Empty, or not a colour, is
## unset. The same systems as shell_preset, and read at the same time.
@export var shell_color: String = ""

## shell_color as metal flake plastic, like the gold and silver shells. Nothing
## without a shell_color.
@export var shell_flake := false

## A regional body the player asked for at spawn: N64CartShell.REGION_USA or
## REGION_JPN, empty for the ROM's own market. It picks the SHAPE only — the
## shell colour is still looked up under the market the ROM really has. A Super NES
## cartridge's is SnesCartShell.TYPE_A or TYPE_B (the North American front latch)
## or SFC (the Super Famicom shell). A Game Boy or Game Boy Color one's is
## GbcCartShell.BODY_GB or BODY_GBC (the clear Game Boy Color-only shell), or
## GbCameraShell.BODY_CAMERA (the Game Boy Camera).
@export var body_region: String = ""
## The market this cartridge fell back to when its ROM names none (Super NES,
## N64, NES): pinned the first time its body is chosen and saved with it, so a
## region change never turns a saved cartridge into a different one. Empty for a
## ROM that names its own market, which is never pinned.
@export var fallback_market: String = ""

## _body_model()'s answer, and the systemid|rom_path|body_region|shell_preset it
## was for.
var _body_model_path := ""
var _body_model_key := ""

var _options_panel: Node3D = null
var _pack_panel: BsxPackPanel = null

## Real per-system cartridge models. A system with no entry — or with its asset
## stripped from the build — silently keeps the procedural box.
const _CART_MODELS := {
	"nes": "res://imported-assets/carts/nes/nes_cart.glb",
	"atari2600": "res://imported-assets/carts/atari_2600/atari_2600_cart.glb",
	"n64dd": Nintendo64DD.DISK_MODEL,
	"gba": GbaCartShell.BODY,
	"gb": GbCartShell.BODY,
	"gbc": GbCartShell.BODY,
	"nds": "res://imported-assets/carts/nintendo_ds/ds_cart.glb",
	"n3ds": "res://imported-assets/carts/nintendo_3ds/3ds_cart.glb",
	"sega32x": "res://imported-assets/carts/sega_32x/sega32x_cart.glb",
	"genesis": "res://imported-assets/carts/genesis/genesis_cart.glb",
	# A JAMMA board is a bare PCB, not a shell: see DevTools/gen/gen_arcade_board.gd.
	"arcade": ArcadeProfiles.BOARD_SCENE,
	# The other cabinets' media: a Neo Geo MVS game is a plastic cassette (neogeo_cart.tscn); a
	# laserdisc game's and a discrete-logic game's are bare boards (no disc or shell is modelled).
	"neogeo": ArcadeProfiles.NEOGEO_CART_SCENE,
	"daphne": ArcadeProfiles.BOARD_SCENE,
	"dice": ArcadeProfiles.BOARD_SCENE,
}

## Models authored with real PBR values, which ModelMaterialFix must leave alone:
## the N64, Game Boy, DS/3DS, 32X, Genesis and NES cartridges' contacts and screws are metal,
## and so is the 64DD disk's hub.
const _AUTHORED_MATERIALS := {"n64": true, "gb": true, "gbc": true, "nds": true, "n3ds": true, "snes": true,
	"sega32x": true, "genesis": true, "nes": true, "atari2600": true, "n64dd": true, "arcade": true,
	"neogeo": true, "daphne": true, "dice": true}

## Models whose label mesh is UV-mapped as the sticker itself, so the art is
## painted onto it rather than laid over it on a quad.
const _UV_LABELS := {"n64": true, "gb": true, "gbc": true, "nds": true, "n3ds": true, "snes": true,
	"sega32x": true, "genesis": true, "nes": true, "atari2600": true, "arcade": true,
	"neogeo": true, "daphne": true, "dice": true}

## Systems whose main label reads with its top at the CONNECTOR end: an Atari 2600 cartridge
## stands in its slot with that label toward the television, upside down, and what the player
## reads is the end label on top, from behind the cartridge (_dress_end_label). The menu turns
## such a cartridge over to picture it (MenuThumbBaker.medium_kind).
const _LABEL_READS_DOWN := {"atari2600": true}

## Names of the model's swappable label face, which _apply_label_art covers with
## the scraped art. The Sketchfab carts call it media_label; our own GBA scan
## calls it Label, the DS/3DS cards CartridgeLabel. First match wins.
const _LABEL_MESHES := ["media_label", "Label", "CartridgeLabel"]

## Models whose label mesh is paper the art is laid on, rather than a
## placeholder the art replaces. The 64DD disk has two: Label in the front
## recess and LabelTop, its index label, on the trailing edge. The sticker goes
## in the recess, the spine image on the strip, and the title on the strip when
## there is no sticker.
const _SPINE_LABELS := {"n64dd": true}

## The mesh a spine-labelled model's edge strip is on, when it is not the label's.
const _SPINE_STRIP_MESH := "LabelTop"

const _LABEL_PAPER := Color(0.93, 0.92, 0.89)

## Lays a quad's +Z along -Y with its image top toward +Z, so art on a -Y edge
## reads upright on a medium lying label-up.
const _EDGE_BASIS := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)

## A title on the end label of a _LABEL_READS_DOWN cartridge: on its +Y face, read from
## above by someone behind it (its -Z side), so the text's own up is +Z.
const _END_BASIS := Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP)

## A body's child of this name is the part of it that stands OUTSIDE the slot:
## the Game Boy Camera's head (GbCameraShell). It is not in the cartridge's size,
## which stays what goes in the slot, so every seat, stub and insert pose is the
## plain cartridge's. See _cart_model_aabb and _add_overhang_shapes.
const OVERHANG_NODE := "Overhang"
const _OVERHANG_SHAPE := "OverhangShape"
const _OVERHANG_MOVING_SHAPE := "OverhangMovingShape"

## The model's own label face, when a real cart model is in use.
var _model_label: MeshInstance3D = null
## What _label_face_bounds has measured: "mesh|axis|placement" -> AABB.
static var _face_bounds: Dictionary = {}
# True while a handheld slot owns the shapes — see set_seated_grab_stub.
var _stub_seated := false


## The cabinet this cart is lying in, but only when its bay is a push tray. Null
## everywhere else, which is what keeps every other console's carts on plain
## click-to-take.
func push_tray_host() -> Node:
	if _grab_driver == null or not is_instance_valid(_grab_driver.primary):
		return null
	var zone := _grab_driver.primary.by as XRToolsSnapZone
	if zone == null:
		return null
	var host := zone.get_parent()
	if host != null and host.has_method("has_push_tray_bay") and host.has_push_tray_bay():
		return host
	return null


## True while a pushed-home tray is holding this cart down. Asked by every grab
## route BEFORE the socket lets go, because can_pick_up() cannot answer it: while a
## snap zone holds an object, that method answers "already held" whatever the
## object thinks, so a clamp expressed there would only be read once the zone had
## already released the cart.
func is_clamped() -> bool:
	var host := push_tray_host()
	return host != null and host.is_tray_down()


## How long after letting go a hand still feels what the cartridge does: a bay's
## snap zone takes it within a tick or two of the release.
const LET_GO_MS := 500

var _let_go_by: WeakRef = null
var _let_go_at := 0


func _on_released(_what: Node3D, by: Node3D) -> void:
	var ctrl := Haptics.controller_of(by)
	if ctrl != null:
		_let_go_by = weakref(ctrl)
		_let_go_at = Time.get_ticks_msec()


## The controller that has just let go of this, or null: the mouse, a peer or a
## restored room put it where it is, or it was let go too long ago.
func hand_that_let_go() -> XRController3D:
	if _let_go_by == null or Time.get_ticks_msec() - _let_go_at > LET_GO_MS:
		return null
	return _let_go_by.get_ref() as XRController3D


## The clamp again, for a route that reaches the cart directly rather than through
## the socket holding it.
func can_pick_up(by: Node3D) -> bool:
	if is_clamped():
		return false
	return super(by)


## Whether a click on this cart means something other than "pick me up" — true only
## while it is lying in a push tray. A cart on the floor, on a shelf, or in any
## ordinary bay answers false and is taken by a plain click, as everything else in
## the room is.
func desktop_click_available() -> bool:
	return push_tray_host() != null


## Desktop: a click on a cart lying in a push tray pushes it home, and a click on a
## pushed-home one lifts it back out. Pulling it out is the DRAG — see DesktopPickup.
func desktop_click_action() -> void:
	var host := push_tray_host()
	if host != null:
		host.toggle_cart_tray()


func _ready() -> void:
	if save_id.is_empty():
		save_id = "%08x%08x" % [randi(), randi()]
	if media_kind.is_empty():
		media_kind = MediaForm.kind_for(systemid, rom_path)
	_update_label()
	_apply_system_size()
	_apply_cart_model()
	_apply_label_art()
	# A Pico book wears its pages and pictures from the start (in the room and on a menu tile), not once seated.
	if systemid == PicoStoryware.SYSTEMID:
		PicoStoryware.dress(self)
	picked_up.connect(_on_picked_up)
	dropped.connect(_on_dropped)
	released.connect(_on_released)


# ── e-Reader cards ────────────────────────────────────────────────────────────
#
# A dotcode card is spawned as a cartridge, but it is one to two strip FILES
# rather than one ROM. It carries the first strip in rom_path and finds the rest
# from the library, so nothing extra has to be saved for a card to come back
# whole after a restore.


## The card this is, or {} when it is an ordinary cartridge.
##
## CardSwipeSlit and RetroSystem both read this; the strip a swipe selects is an
## index into its `strips`.
func get_card_data() -> Dictionary:
	if systemid != EReaderCards.SYSTEMID:
		return {}
	return EReaderCards.card_for_path(rom_path)


## The body size for this card — portrait TCG or landscape e-Reader.
func get_card_size() -> Vector3:
	return MediaDimensions.cart_size(systemid, rom_path)


## The real cartridge model this one spawns as, or "" for the procedural box.
##
## An N64 cartridge's body is regional: N64CartShell picks it per ROM. So is a
## Super NES one's: SnesCartShell gives a US ROM the latch of its first print and a
## Japanese or PAL ROM the Super Famicom shell. A Game Boy Color-only game's is the
## clear Game Boy Color shell (GbcCartShell), and the Game Boy Camera is its own
## body, head and all (GbCameraShell). Kept until the ROM or the forced body
## or shell changes: the size passes ask on every drop, and the Super NES and Game
## Boy answers read the ROM's header.
func _body_model() -> String:
	_pin_fallback_market()
	var key := "%s|%s|%s|%s|%s" % [systemid, rom_path, body_region, shell_preset, fallback_market]
	if key == _body_model_key:
		return _body_model_path
	_body_model_key = key
	_body_model_path = body_model_for(systemid, rom_path, body_region, shell_preset, fallback_market)
	return _body_model_path


## Pin the player's market on a cartridge whose ROM names none, once. A restored
## cartridge arrives with its pin already set and keeps it.
func _pin_fallback_market() -> void:
	if not fallback_market.is_empty() or rom_path.is_empty():
		return
	if not uses_fallback_market(systemid, rom_path):
		return
	fallback_market = RegionalNames.cart_market()
	if not fallback_market.is_empty():
		print("[Cartridge] %s names no region; pinned market '%s'" % [rom_path.get_file(), fallback_market])


## Whether a cartridge of this ROM takes its market from the player rather than
## from the ROM: only the shells that pick a body or colour by market ask.
static func uses_fallback_market(p_systemid: String, p_rom_path: String) -> bool:
	return ModCartShells.names_no_market(p_systemid, p_rom_path)


## The body GLB a cartridge with these properties wears, "" for the procedural
## box. Static so whatever builds a cartridge can have ModelWarmer pull the GLB
## in on the loader threads FIRST: _apply_cart_model loads it synchronously in
## _ready, which costs nothing once it is cached and was a 625 ms frozen frame on
## a Quest (an N64 cart in a room restore) when it was not.
static func body_model_for(p_systemid: String, p_rom_path: String, p_body_region: String,
		p_shell_preset: StringName, p_fallback_market := "") -> String:
	# Bodies that mods added alongside the system default are checked first. The player
	# may have forced one, or an added row may claim this ROM while the body is on Auto.
	var added := ModCartShells.added_model(p_systemid, p_rom_path, p_body_region)
	if not added.is_empty():
		return added
	# The Standard button keeps the added bodies off this cartridge. From here on it
	# means Auto, so the default body is picked from the ROM.
	if p_body_region == ModCartShells.STANDARD_BODY:
		p_body_region = ""
	# A mod's shells for this system stand in for the game's own, all of them. The
	# camera stays a camera: its ROM, or one of its colors, asks for the mod's camera
	# body, or the game's if the mod has none.
	if ModCartShells.has(p_systemid) and GbCartShell.is_shell(p_systemid) and p_body_region.is_empty() \
			and (GbCameraShell.is_preset(p_shell_preset) or GbCameraShell.is_camera_rom(p_rom_path)):
		return camera_body_for(p_systemid)
	# The mod's row, else the game's own shell for a system whose body is per ROM.
	if ModCartShells.picks_body(p_systemid):
		return ModCartShells.body_model(p_systemid, p_rom_path, p_body_region, p_shell_preset,
			p_fallback_market)
	return _CART_MODELS.get(p_systemid, "")


## This cartridge's real-world size: the system's, or its body's where a system's
## bodies differ (the Super Famicom shell is smaller than the North American one;
## the Game Boy Color shell's head is thicker than the Game Boy's).
func _cart_size() -> Vector3:
	return MediaDimensions.cart_size(systemid, rom_path, _body_model())


## Swap the procedural box for this system's real cartridge model when one ships.
##
## The GLB's body runs +Y from its connector with the label on +Z — the same
## frame the framework uses — so centring its AABB lands it correctly (connector
## -Y, grip +Y, label +Z) and everything downstream (snap pose, seated grab stub,
## insert animation) keeps working unchanged.
func _apply_cart_model() -> void:
	if _model_label != null or has_node("CartModel"):
		return
	var path := _body_model()
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var scene := load(path) as PackedScene
	if scene == null:
		return
	var glb := scene.instantiate() as Node3D
	glb.name = "CartModel"
	add_child(glb)
	var ab := _cart_model_aabb(glb)
	if ab.size.y <= 0.0001:
		return
	# Scale the (oversized) model to the system's real card dimensions, PER AXIS.
	# One uniform factor off width and height leaves depth to whatever proportions
	# the asset happens to have — the NES cart drew 12.2 mm against a real 17 — and
	# depth is the axis a bay's clearances are built on.
	var s := _cart_size()
	var k := Vector3(
		s.x / maxf(ab.size.x, 0.0001),
		s.y / maxf(ab.size.y, 0.0001),
		s.z / maxf(ab.size.z, 0.0001))
	glb.scale = k
	glb.position = -(ab.position + ab.size * 0.5) * k
	_add_overhang_shapes(glb)
	if path == ArcadeProfiles.BOARD_SCENE:
		ArcadeShadowBudget.trim(glb)    # a bare PCB: its chips and capacitors are all under 10 cm
	# Moulded plastic exported with a high metallicFactor reads as a dark mirror
	# rather than a grey shell — the NES cart ships metallic 0.76.
	var mod_shell := ModCartShells.is_mod_body(systemid, path)
	# A mod's body is its author's own PBR, like the game's own authored ones.
	if not _AUTHORED_MATERIALS.has(systemid) and not mod_shell:
		ModelMaterialFix.demetal(glb)
	if systemid == "n64dd" and Nintendo64DD.is_dev_disk(rom_path):
		Nintendo64DD.paint_dev_disk(glb)
	# Its shell's color, then whatever else that shell puts on (a PAL Super Famicom
	# cartridge's rear sticker); a camera has none.
	if not _paint_model(glb, path):
		ModCartShells.dress_body(glb, systemid, rom_path, path, fallback_market)
	for nm: String in _LABEL_MESHES:
		_model_label = glb.find_child(nm, true, false) as MeshInstance3D
		if _model_label != null:
			break
	# The procedural stand-ins are replaced by the real shell.
	for nm in ["CartridgeMesh", "LabelMesh", "GameLabel"]:
		var n := get_node_or_null(nm) as Node3D
		if n != null:
			n.visible = false
	# The floppy dress is applied by the sizing pass, which runs first.
	for nm in ["Shutter", "CompactFloppyShell"]:
		var worn := get_node_or_null(nm)
		if worn != null:
			worn.queue_free()


## Paint the body at `path` in the shell this cartridge asks for. True for the
## camera, the game's or a mod's, which wears the camera's own colors (GbCameraShell).
## Otherwise the mod's shell color (only where it said which of its materials are
## shell plastic; a body that named none keeps its own whatever was asked for), else
## the game's own shell's for this ROM.
func _paint_model(glb: Node3D, path: String) -> bool:
	if GbCartShell.is_shell(systemid) and GbCameraShell.is_camera_model(glb):
		_paint_camera(glb)
		return true
	var finish := ModCartShells.shell_finish(systemid, rom_path, path, fallback_market)
	if not finish.is_empty():
		_paint_shell(glb, str(finish["palette"]), StringName(str(finish["preset"])))
	return false


## Take another shell and paint the body already built in it: what the spawn
## menu's hold card does to its pictures while a color is picked or mixed
## (CartBodyPictures). CartridgeColor keeps every surface's own material, so a
## shell is painted over the last as over a new body. False, and nothing
## painted, when that shell goes with ANOTHER body (a Game Boy Color swatch on a
## Game Boy cartridge left on Auto): a body is built once, so the caller builds
## a new cartridge.
func reshell(preset: StringName, color: String, flake: bool) -> bool:
	var before := _body_model()
	shell_preset = preset
	shell_color = color
	shell_flake = flake
	var now := _body_model()
	if now != before:
		return false
	var glb := get_node_or_null("CartModel") as Node3D
	if glb != null:
		_paint_model(glb, now)
	return true


## The camera's color: a mixed one, else the one forced if it is the camera's or the
## Game Boy's, else the one its ROM came in (gold for the gold edition's, red for
## the Pocket Camera's). A Pocket Camera's ROM dresses it as a Japanese unit.
func _paint_camera(glb: Node3D) -> void:
	var header := GbCartShell.read_header(rom_path)
	var japan := GbCameraShell.is_japanese(header)
	if Color.html_is_valid(shell_color):
		paint_camera(glb, Color.html(shell_color), &"", japan)
		return
	var id := GbCameraShell.preset_for_header(header)
	var palette := CartridgeColor.get_palette(GbCameraShell.PALETTE)
	var gb := CartridgeColor.get_palette(GbCartShell.SYSTEMID)
	if palette.find(shell_preset) != null:
		id = shell_preset
	elif gb != null and gb.find(shell_preset) != null:
		paint_camera(glb, gb.find(shell_preset), shell_preset, japan)
		return
	paint_camera(glb, palette.find(id), id, japan)


## The camera body a Game Boy cartridge of `p_systemid` spawns as: a mod's, when the
## mod that brings that system's shells has one (a body whose id ends ":camera"),
## else the game's stand-in. A mod's shells for a system stand in for the game's,
## and without one of its own the camera would have lost its lens.
static func camera_body_for(p_systemid: String) -> String:
	for body: Dictionary in ModCartShells.bodies(p_systemid):
		if str(body.get("id", "")).ends_with(":camera"):
			return str(body["model"])
	return GbCameraShell.BODY


## Paint a camera body in `finish`: a CartridgeShellPreset (the camera's own, or the
## Game Boy's) or a mixed Color. On a real camera's two plastics the back takes it
## and the front stays charcoal, unless the preset is clear, which is clear front
## and back; the ball's halves follow them but are always opaque, a clear edition's
## in its own colors (GbCameraShell.CLEAR_BALL); the stand-in's one plastic takes it
## whole. The main board inside shows only through a clear shell, blurred by its
## frost as a clear cartridge's board is. `preset_id`
## picks the front label a mod's model prints for that color, if it has one, and
## `japan` asks a model that can (dress_region) for a Pocket Camera's labels and
## back. Here and not in GbCameraShell, which may name none of these classes.
static func paint_camera(model: Node, finish: Variant, preset_id: StringName, japan := false) -> void:
	if finish == null:
		return
	var clear: bool = (finish is CartridgeShellPreset and (finish as CartridgeShellPreset).opacity < 0.999) 		or (finish is Color and (finish as Color).a < 0.999)
	var color: Color = (finish as CartridgeShellPreset).color if finish is CartridgeShellPreset else Color(finish)
	var ball: Array = GbCameraShell.CLEAR_BALL.get(preset_id, [GbCameraShell.FRONT, Color(color, 1.0)]) if clear else []
	for s: Dictionary in CartridgeColor.shell_surfaces(model):
		var mi: MeshInstance3D = s["mesh"]
		var i: int = s["surface"]
		var source := CartridgeColor._source_of(mi, i)
		var plastic := StringName(source.resource_name) if source != null else &""
		var paint: Variant = finish
		if plastic == GbCameraShell.BALL_FRONT_PLASTIC:
			paint = ball[0] if clear else GbCameraShell.FRONT
		elif plastic == GbCameraShell.BALL_BACK_PLASTIC:
			paint = ball[1] if clear else finish
		elif plastic == GbCameraShell.FRONT_PLASTIC and not clear:
			paint = GbCameraShell.FRONT
		CartridgeColor._paint_surface(mi, i, paint)
	# the board may come in pieces (a mod's: its tab in the head, under the overhang): every one named for it
	for board: Node in model.find_children(GbCameraShell.BOARD_NODE + "*", "Node3D", true, false):
		(board as Node3D).visible = clear
	# and goes out of focus behind the frost, as a clear Game Boy Color cartridge's does: at half the
	# shell's, since a pale board (xenu.gbcart's is a scan) flattens to a smudge at full frost
	CartridgeColor._frost_interior(model, CartridgeColor._frost_of(finish) * 0.5, [GbCameraShell.BOARD_NODE])
	var art: Dictionary = {}
	if model.has_method("dress_region"):
		art = model.call("dress_region", japan)
	elif model.has_method("label_art"):
		art = model.call("label_art")
	var label := model.find_child(GbCameraShell.LABEL_MESH, true, false) as MeshInstance3D
	if label != null and art.has(preset_id) and ResourceLoader.exists(str(art[preset_id])):
		var mat := label.get_active_material(0) as BaseMaterial3D
		if mat != null:
			var printed := mat.duplicate() as BaseMaterial3D
			printed.albedo_texture = load(str(art[preset_id])) as Texture2D
			label.set_surface_override_material(0, printed)


## The shell the model wears: the colour the player mixed, else the preset they
## forced when `palette_id`'s palette holds it, else `own_preset`, the ROM's.
func _paint_shell(glb: Node3D, palette_id: String, own_preset: StringName) -> void:
	if Color.html_is_valid(shell_color):
		if shell_flake:
			CartridgeColor.apply_flake(glb, Color.html(shell_color), palette_id)
		else:
			CartridgeColor.apply_color(glb, Color.html(shell_color))
		return
	var preset := own_preset
	var held := CartridgeColor.get_palette(palette_id)
	if held != null and held.find(shell_preset) != null:
		preset = shell_preset
	CartridgeColor.apply_preset(glb, preset, palette_id)


## Bounds of a cart model, in the GLB root's own space.
##
## Must compose the FULL chain to the root, not the mesh's own `transform`: a GLB
## exported straight from Sketchfab nests its meshes several levels deep
## (Sketchfab_model / *.fbx / RootNode / part / mesh), so reading one level gave a
## fraction of the real size and scaled the cart to two metres across.
##
## A body's overhang is left out: these are the bounds the model is fitted to the
## cartridge's size by, and the overhang is not part of that size.
func _cart_model_aabb(root: Node3D) -> AABB:
	var to_root := root.global_transform.affine_inverse()
	var overhang := root.get_node_or_null(OVERHANG_NODE)
	var acc := AABB()
	var first := true
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or (overhang != null and overhang.is_ancestor_of(mi)):
			continue
		var ab: AABB = (to_root * mi.global_transform) * mi.get_aabb()
		acc = ab if first else acc.merge(ab)
		first = false
	return acc


## A box for a body's overhang to rest on and be taken by, and one for it to be
## aimed at, fitted to the meshes DIRECTLY under the overhang: its fixed housing.
##
## What is deeper is a moving part with a grab of its own (the camera's ball). It
## gets a box on the cartridge too, as it lies at rest, because the cartridge
## rests on it and is lifted by it: without one the ball sank 4 mm into whatever
## the camera was laid on. It gets none to be aimed at. A ray at it is for its own
## grab, which an aim box of the cartridge's would stand in front of.
##
## Separate nodes from the cartridge's own two shapes, which every size pass
## rewrites: cut down to the stub in a handheld's slot, the cartridge keeps its
## head in reach, and a hand takes it out by that as it would the real one.
func _add_overhang_shapes(model: Node3D) -> void:
	var overhang := model.get_node_or_null(OVERHANG_NODE) as Node3D
	if overhang == null or has_node(_OVERHANG_SHAPE) or has_node(_OVERHANG_MOVING_SHAPE):
		return
	var to_cart := global_transform.affine_inverse()
	var housing := AABB()
	var moving := AABB()
	var has_housing := false
	var has_moving := false
	for n in overhang.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var ab: AABB = (to_cart * mi.global_transform) * mi.get_aabb()
		if mi.get_parent() == overhang:
			housing = housing.merge(ab) if has_housing else ab
			has_housing = true
		else:
			moving = moving.merge(ab) if has_moving else ab
			has_moving = true
	if has_housing:
		_add_box(self, _OVERHANG_SHAPE, housing)
		var pointer := get_node_or_null("PointerArea")
		if pointer != null:
			_add_box(pointer, _OVERHANG_SHAPE, housing)
	if has_moving:
		_add_box(self, _OVERHANG_MOVING_SHAPE, moving)


func _add_box(holder: Node, shape_name: String, bounds: AABB) -> void:
	var box := BoxShape3D.new()
	box.size = bounds.size
	var col := CollisionShape3D.new()
	col.name = shape_name
	col.shape = box
	col.position = bounds.get_center()
	holder.add_child(col)


## Bounds of the flat face of a model's label mesh, in cartridge space.
##
## A label mesh is not always the flat quad the art wants to cover — a printed
## label that wraps over the shell's top edge gives an AABB straddling the whole
## depth, with its centre buried in the plastic. Keeping only the polygons facing
## along the label normal leaves the flat front the sticker actually lives on.
## Either sign counts: some models have the quad's winding inverted, and the
## polygon lies in the label plane either way.
##
## `axis` picks the face: 2 for the front, 1 for an edge strip.
##
## Remembered by mesh, face and placement. Reading a mesh's vertices back asks
## the renderer for them, and with the room drawn on a thread of its own that
## WAITS for the renderer: a frame or two of the main thread, on every cartridge
## built (25 to 50 ms each on a desktop, the whole cost of spawning one). Every
## cartridge of one body has the same label in the same place, so it is read once.
func _label_face_bounds(mi: MeshInstance3D, axis: int = 2) -> AABB:
	var xf := global_transform.affine_inverse() * mi.global_transform
	var full: AABB = xf * mi.get_aabb()
	var mesh := mi.mesh
	if mesh == null:
		return full
	var memo := "%d|%d|%s" % [mesh.get_rid().get_id(), axis, xf]
	if _face_bounds.has(memo):
		return _face_bounds[memo]
	var found := _read_label_face_bounds(mesh, xf, full, axis)
	_face_bounds[memo] = found
	return found


static func _read_label_face_bounds(mesh: Mesh, xf: Transform3D, full: AABB, axis: int) -> AABB:
	var acc := AABB()
	var first := true
	for s in mesh.get_surface_count():
		if not MeshArraysCache.has_normals(mesh, s):
			continue
		var arrays := MeshArraysCache.surface(mesh, s)
		var verts: PackedVector3Array = arrays[1]
		var norms: PackedVector3Array = arrays[2]
		if norms.size() != verts.size():
			continue
		for i in verts.size():
			if absf((xf.basis * norms[i]).normalized()[axis]) < 0.95:
				continue
			var p := xf * verts[i]
			if first:
				acc = AABB(p, Vector3.ZERO)
				first = false
			else:
				acc = acc.expand(p)
	if first:
		return full
	# Flat along `axis` by construction; degenerate only in the other two.
	var span := acc.size
	span[axis] = 1.0
	if span.x < 0.0001 or span.y < 0.0001 or span.z < 0.0001:
		return full
	return acc


func _update_label() -> void:
	var lbl := get_node_or_null("GameLabel") as Label3D
	if lbl:
		lbl.text = game_label
	var spine := get_node_or_null("SpineTitle") as Label3D
	if spine:
		spine.text = game_label
		if spine.has_meta(_TITLE_BOX):
			fit_title(spine, spine.get_meta(_TITLE_BOX))
	if lbl and lbl.has_meta(_TITLE_BOX):
		fit_title(lbl, lbl.get_meta(_TITLE_BOX))


const _TITLE_BOX := &"title_box"
## The title's largest glyph: the authored 16 px at 0.4 mm a pixel (6.4 mm).
const _TITLE_PIXEL_MAX := 0.0004
const _TITLE_PIXEL_MIN := 0.00004


## Wrap the title inside `box` (metres, the label's own X and Y) and shrink it until every
## line, and its longest word, fits there. Before this the label had a width and no wrap,
## so a long title ran off the cartridge in one line. Remembered on the label, so a later
## title change (_update_label) fits the same box.
static func fit_title(lbl: Label3D, box: Vector2) -> void:
	if lbl == null or box.x <= 0.0 or box.y <= 0.0:
		return
	lbl.set_meta(_TITLE_BOX, box)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var font: Font = lbl.font if lbl.font != null else ThemeDB.fallback_font
	var p := _TITLE_PIXEL_MAX
	if font != null and not lbl.text.is_empty():
		# The outline stands outside the glyphs on every side.
		var pad := float(lbl.outline_size)
		while p > _TITLE_PIXEL_MIN:
			var width_px := box.x / p
			var sz := font.get_multiline_string_size(lbl.text, HORIZONTAL_ALIGNMENT_CENTER,
				width_px - pad, lbl.font_size, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
				| TextServer.BREAK_ADAPTIVE)
			if (sz.x + pad) * p <= box.x and (sz.y + pad) * p <= box.y:
				break
			p *= 0.9
	lbl.pixel_size = maxf(p, _TITLE_PIXEL_MIN)
	lbl.width = box.x / lbl.pixel_size
	print_verbose("[Cartridge] title '%s' fitted in %.1f x %.1f mm: %.1f mm glyphs" % [lbl.text,
		box.x * 1000.0, box.y * 1000.0, lbl.pixel_size * lbl.font_size * 1000.0])


## Does this cartridge take its box from MediaDimensions.CART_SIZES? A disc of the arcade system
## does not, though its systemid has a row there: the row is the BOARD's.
func _has_box_size() -> bool:
	# A floppy too, on a system whose games are CDs (the FM TOWNS): MediaForm sizes it by its kind.
	if MediaDimensions.has_cart_size(systemid) or kind() in [MediaForm.KIND_TAPE, MediaForm.KIND_FLOPPY, MediaForm.KIND_FLOPPY_525]:
		return true
	# A cassette system's cartridge (a Spectrum's .rom) has its size in MediaForm's rows. Only
	# those: size_of_kind answers for any system, and a cartridge of none keeps its scene's box.
	return kind() == MediaForm.KIND_CART and MediaForm.DEFAULT_KINDS.has(systemid) \
		and MediaForm.CART_SIZES.has(systemid)


## Effective density of a moulded cartridge: a hollow shell with a board inside. Fitted to real
## weights against CART_SIZES (NES ~130 g, SNES ~115 g, Genesis ~70 g, GBA ~10 g all land within
## about 20%), so one number covers every system and a mod's shell.
const SHELL_DENSITY := 500.0


## The cart's real weight from its size. The scene sets none, so every cart weighed Godot's
## default 1 kg: it shoved whatever it hit and counted as a "support" HeldObjectPhysics lifts
## things out of.
func _apply_media_mass(s: Vector3) -> void:
	var kg := maxf(0.002, s.x * s.y * s.z * SHELL_DENSITY)
	if not is_equal_approx(mass, kg):
		mass = kg
		print_verbose("[Cartridge] %s (%s): mass %.3f kg from %s" % [name, systemid, kg, s])


## Resize the generic cartridge to this system's real-world dimensions
## (MediaDimensions.CART_SIZES). All mesh/shape resources are DUPLICATED before
## mutation — tscn sub_resources are shared across instances, so editing them
## in place would resize every cartridge in the room.
## How far above the box's face its label and title stand: a Pico book's card pages lie over the face, and its label
## is on the cover (PicoStoryware.build_cards).
func _over_face() -> float:
	return float(get_meta("pico_label_lift", 0.0))


func _apply_system_size() -> void:
	if not _has_box_size():
		return
	var s := _cart_size()
	_apply_media_mass(s)

	var body := get_node_or_null("CartridgeMesh") as MeshInstance3D
	if body and body.mesh is BoxMesh:
		var m := body.mesh.duplicate() as BoxMesh
		m.size = s
		body.mesh = m

	# The cart, exactly. This box is the RigidBody's own, so it is what the cart
	# RESTS on as well as what a hand grabs, and padding it puts the shell in the
	# air: a 7 mm Game Boy Advance cart inside a 40 mm box laid its label 16.5 mm
	# above the table it was supposedly lying on. Memory cards (memory_card.tscn,
	# 6 mm) have always matched their mesh here and are no harder to pick up,
	# because a hand's reach is XRToolsFunctionPickup's 125 mm grab sphere — the
	# old 25 mm of padding was ~10% of a reach that already dwarfed the card.
	# Aim padding, which a ray really does need, lives on PointerArea below.
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col and col.shape is BoxShape3D:
		var shape := col.shape.duplicate() as BoxShape3D
		shape.size = s
		col.shape = shape

	var label_mesh := get_node_or_null("LabelMesh") as MeshInstance3D
	if label_mesh and label_mesh.mesh is BoxMesh:
		var lm := label_mesh.mesh.duplicate() as BoxMesh
		if systemid == EReaderCards.SYSTEMID:
			# A dotcode card IS its printed face. There is no recessed sticker on
			# one, so a card given a cartridge's label region wears its own body
			# as a wide border no real card has.
			lm.size = Vector3(s.x, s.y, 0.0004)
			label_mesh.mesh = lm
			label_mesh.position = Vector3(0, 0, s.z / 2.0 + 0.0002)
			# And the body under it is card stock, not a moulded shell: any sliver
			# left by art of a different aspect should read as the card's margin.
			var card_body := get_node_or_null("CartridgeMesh") as MeshInstance3D
			if card_body != null:
				var bm := StandardMaterial3D.new()
				bm.albedo_color = Color(0.92, 0.90, 0.86)
				bm.roughness = 0.85
				card_body.set_surface_override_material(0, bm)
		else:
			lm.size = Vector3(s.x * 0.8, s.y * 0.62, 0.002)
			label_mesh.mesh = lm
			label_mesh.position = Vector3(0, s.y * 0.125, s.z / 2.0 + 0.001 + _over_face())

	# The title belongs to the procedural box only while there is no model. This pass runs
	# again on every drop and every leave of a handheld's slot, and once a model's label
	# face has taken the title (_title_on_model_face) putting it back at the box's place
	# floats it 3 cm off the board: the title came away from the sticker after the first
	# time the cart was put down.
	var lbl := get_node_or_null("GameLabel") as Label3D
	if lbl and _model_label == null:
		lbl.position = Vector3(0, s.y * 0.125, s.z / 2.0 + 0.0045 + _over_face())
		# The label region's 80% x 62% (above), less a margin.
		fit_title(lbl, Vector2(s.x * 0.8, s.y * 0.62) * 0.9)

	# The AIM target is the cart too, and nothing more. It was padded 40 mm across
	# and 25 mm through so a ray could find a small card from across the room, and
	# what that bought was a laser that stopped in the air beside every cartridge
	# and picked up the one next to the thing aimed at (2026-10-07).
	var pointer_col := get_node_or_null("PointerArea/CollisionShape3D") as CollisionShape3D
	if pointer_col and pointer_col.shape is BoxShape3D:
		var pshape := pointer_col.shape.duplicate() as BoxShape3D
		pshape.size = s
		pointer_col.shape = pshape

	_apply_floppy_shell()
	_apply_tape_shell()


## The kind this piece is, worked out if nothing set it yet (a piece built in code
## before _ready).
func kind() -> String:
	return media_kind if not media_kind.is_empty() else MediaForm.kind_for(systemid, rom_path)


## A cassette instead of a cartridge, for a tape game (MediaForm.KIND_TAPE: a C64
## .tap or .t64): the game's own Compact Cassette (CompactCassette, generic/
## audio-cassette) in place of the box, its side A on +Z like a cartridge's label
## and its head edge at -Y where a cartridge's connector is, so it goes into a
## Datasette head edge first. Its side A label carries the scraped art, or plain
## paper with the game's name written on it. Idempotent, like the disks' dress.
func _apply_tape_shell() -> void:
	if kind() != MediaForm.KIND_TAPE or has_node("CartModel"):
		return
	if get_node_or_null("TapeShell") == null:
		var tape := CompactCassette.new()
		tape.name = "TapeShell"
		add_child(tape)
		print_verbose("[Media] %s: a tape, wearing the compact cassette" % rom_path.get_file())
	for n: String in ["CartridgeMesh", "LabelMesh"]:
		var hide := get_node_or_null(n) as Node3D
		if hide != null:
			hide.visible = false
	var lbl := get_node_or_null("GameLabel") as Label3D
	if lbl != null and lbl.position != CompactCassette.TITLE_AT:
		CompactCassette.write_on_label(lbl)


## The cassette a tape piece wears, or null.
func tape_shell() -> CompactCassette:
	return get_node_or_null("TapeShell") as CompactCassette


## A 3.5-inch disk instead of a moulded cartridge, for the machines that loaded
## from one (MediaDimensions.FLOPPY_SYSTEMS; the 5.25-inch ones are dressed by
## _apply_minifloppy_shell instead). The body is already the right slab
## by the time this runs — what is left is what tells a disk from a cart at a
## glance: black shell, sprung metal shutter on the leading edge, paper label.
##
## Called from the tail of _apply_system_size rather than once from _ready,
## because that runs again on every drop and after a handheld stub is released,
## and it would otherwise put the cartridge's chunky 2 mm sticker back on.
## Everything here is therefore idempotent.
##
## Fresh materials, never the scene's: cartridge.tscn's Mat_cart and Mat_label are
## shared sub_resources, so tinting one would repaint every cartridge in the room.
func _apply_floppy_shell() -> void:
	var k := kind()
	if not k in [MediaForm.KIND_FLOPPY, MediaForm.KIND_FLOPPY_525, MediaForm.KIND_FLOPPY_3] or has_node("CartModel"):
		return
	if k == MediaForm.KIND_FLOPPY_525:
		_apply_minifloppy_shell()
		return
	if k == MediaForm.KIND_FLOPPY_3:
		_apply_compact_floppy_shell()
		return
	var s := _cart_size()

	# The shell and its shutter are built once; the Shutter node's absence is what
	# says this cartridge has not been through here yet.
	#
	# The shutter: 37 x 24 mm of stamped steel over the head window, a hair thicker
	# than the shell so it stands proud on both faces the way the real slider does.
	#
	# On +Y, the OPPOSITE end from a cartridge's connector, even though it is the
	# end that goes into the drive first. That is where a real disk has it, and the
	# three things a floppy shows cannot be satisfied any other way: hold one with
	# the label toward you and the title upright and the shutter is at the TOP, in
	# your fingers, pointing at the drive. Putting it at -Y instead forces the seat
	# basis to invert X to stay a rotation, which seats the disk with its title
	# mirrored. See FloppySeat in pc_tower.tscn.
	#
	# Metallic 0.45, not 1.0. No room in RetroXR has a reflection probe, so a fully
	# metallic material has nothing to mirror and renders as a dark hole; at 0.45
	# the diffuse term carries it and the specular still reads as bare metal.
	if get_node_or_null("Shutter") == null:
		var body := get_node_or_null("CartridgeMesh") as MeshInstance3D
		if body != null:
			var shell := StandardMaterial3D.new()
			shell.albedo_color = Color(0.12, 0.12, 0.14)
			shell.roughness = 0.55
			body.set_surface_override_material(0, shell)
		var shutter := MeshInstance3D.new()
		shutter.name = "Shutter"
		var sm := BoxMesh.new()
		sm.size = Vector3(0.037, 0.024, s.z + 0.0008)
		shutter.mesh = sm
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color(0.72, 0.73, 0.75)
		smat.metallic = 0.45
		smat.roughness = 0.28
		shutter.set_surface_override_material(0, smat)
		shutter.position = Vector3(0.0, s.y * 0.5 - 0.012, 0.0)
		add_child(shutter)

	# A paper sticker, not the cartridge's moulded-in label: the real 70 x 46 mm
	# one, 0.6 mm thick against a 3.3 mm disk. The generic label is 2 mm proud,
	# which on a slab this thin stands up like a second cartridge.
	#
	# Pushed against the trailing edge (-Y, away from the shutter), 4 mm short of
	# it, which is where the sticker goes and is what makes the disk read as one:
	# a seated disk shows only the half standing out of the drive, so a label
	# centred on the body would be the whole of what there is to see and the black
	# shell would never appear at all.
	#
	# Left alone once _apply_label_art has been there — it swaps the box for a
	# QuadMesh carrying the scraped art, and that is not ours to resize.
	var label_mesh := get_node_or_null("LabelMesh") as MeshInstance3D
	if label_mesh != null and label_mesh.mesh is BoxMesh:
		var lm := label_mesh.mesh.duplicate() as BoxMesh
		lm.size = Vector3(0.070, 0.046, 0.0006)
		label_mesh.mesh = lm
		label_mesh.position = Vector3(0.0, -s.y * 0.5 + 0.004 + lm.size.y * 0.5,
			s.z * 0.5 + 0.0003)
		var lmat := StandardMaterial3D.new()
		lmat.resource_local_to_scene = true
		lmat.albedo_color = Color(0.88, 0.86, 0.78)
		lmat.roughness = 0.85
		label_mesh.set_surface_override_material(0, lmat)
		var lbl := get_node_or_null("GameLabel") as Label3D
		if lbl != null:
			lbl.position = Vector3(label_mesh.position.x, label_mesh.position.y,
				label_mesh.position.z + 0.0007)
			fit_title(lbl, Vector2(lm.size.x, lm.size.y) * 0.9)


## The 5.25-inch disk instead, for the machines in MediaDimensions.FLOPPY_525_SYSTEMS:
## a black jacket with its brown disk showing at the hub and the head window, and a
## paper strip across the top. Idempotent for the same reason as the 3.5-inch dress
## above; the Minifloppy node's absence says it has not been built yet.
##
## Laid out on ECMA-70's drawing, the label side facing +Z and the label strip at
## +Y: the head window on the centre line below the hub, the index window right of
## it. The head window's edge goes into the drive first, so this disk leads with
## -Y, where a cart's connector is -- the other end from the 3.5-inch disk's
## shutter. See Floppy525Seat in pc_tower.tscn for what that does to the seat.
##
## The openings are discs and a stadium standing a hair proud of both faces, in the
## disk's oxide brown, rather than holes: the body is the cartridge's box and its
## collision too, and cutting it buys nothing at arm's length. They hang off
## CartridgeMesh, so a real shell that hides the jacket hides them with it.
func _apply_minifloppy_shell() -> void:
	var s := _cart_size()
	var body := get_node_or_null("CartridgeMesh") as MeshInstance3D
	if body != null and body.get_node_or_null("Minifloppy") == null:
		var jacket := StandardMaterial3D.new()
		jacket.albedo_color = Color(0.06, 0.06, 0.065)
		jacket.roughness = 0.62
		body.set_surface_override_material(0, jacket)
		var oxide := StandardMaterial3D.new()
		oxide.albedo_color = Color(0.21, 0.17, 0.14)
		oxide.roughness = 0.3
		var ring := StandardMaterial3D.new()
		ring.albedo_color = Color(0.66, 0.58, 0.44)
		ring.roughness = 0.6
		var hole := StandardMaterial3D.new()
		hole.albedo_color = Color(0.02, 0.02, 0.02)
		hole.roughness = 0.9
		var dress := Node3D.new()
		dress.name = "Minifloppy"
		body.add_child(dress)
		# The 39.7 mm window, the tan reinforcing ring (28.57..35 mm) and the disk's
		# 28.57 mm hole, each a step prouder than the one under it so that none of
		# them fights the next for the same depth.
		_minifloppy_disc(dress, "HubWindow", 0.01985, s.z + 0.0001, Vector2.ZERO, oxide)
		_minifloppy_disc(dress, "HubRing", 0.0175, s.z + 0.0002, Vector2.ZERO, ring)
		_minifloppy_disc(dress, "CenterHole", 0.014285, s.z + 0.0003, Vector2.ZERO, hole)
		_minifloppy_disc(dress, "IndexWindow", 0.003175, s.z + 0.0001,
			Vector2(0.02455, -0.00665), oxide)
		# 12.7 x 35 mm with round ends, 3.3 mm in from the leading edge: a slab and
		# two discs. Not a capsule pressed flat, whose section is an ellipse that
		# clears the jacket's faces only along its middle 4 mm.
		var r := 0.00635
		var head := MeshInstance3D.new()
		head.name = "HeadWindow"
		var slab := BoxMesh.new()
		slab.size = Vector3(2.0 * r, 0.035 - 2.0 * r, s.z + 0.0001)
		head.mesh = slab
		head.set_surface_override_material(0, oxide)
		head.position = Vector3(0.0, -s.y * 0.5 + 0.0033 + 0.0175, 0.0)
		dress.add_child(head)
		for i in 2:
			_minifloppy_disc(head, "End%d" % i, r, s.z + 0.0001,
				Vector2(0.0, (i * 2 - 1) * slab.size.y * 0.5), oxide)

	# ECMA's label area: a 105 x 31 mm strip, 2.5 mm under the top edge and 4 mm in
	# from the left, so it stops short of the write-enable notch on the right.
	# ScreenScraper's art for these disks is a strip of the same kind, 2.8 to 3.8
	# times as wide as it is tall, and _apply_label_art fits it inside this box
	# without stretching it. Left alone once that has swapped the box for its quad.
	var label_mesh := get_node_or_null("LabelMesh") as MeshInstance3D
	if label_mesh != null and label_mesh.mesh is BoxMesh:
		var lm := label_mesh.mesh.duplicate() as BoxMesh
		lm.size = Vector3(0.105, 0.031, 0.0002)
		label_mesh.mesh = lm
		label_mesh.position = Vector3(-s.x * 0.5 + 0.004 + lm.size.x * 0.5,
			s.y * 0.5 - 0.0025 - lm.size.y * 0.5, s.z * 0.5 + lm.size.z * 0.5)
		var lmat := StandardMaterial3D.new()
		lmat.resource_local_to_scene = true
		lmat.albedo_color = Color(0.92, 0.91, 0.87)
		lmat.roughness = 0.85
		label_mesh.set_surface_override_material(0, lmat)
		var lbl := get_node_or_null("GameLabel") as Label3D
		if lbl != null:
			lbl.position = Vector3(label_mesh.position.x, label_mesh.position.y,
				label_mesh.position.z + 0.0005)
			fit_title(lbl, Vector2(lm.size.x, lm.size.y) * 0.9)


## Amstrad's 3-inch disc instead (MediaForm.KIND_FLOPPY_3): its rigid case in place of the box
## (CompactFloppyShell), leading with +Y as the 3.5-inch disk does, its label at the rear edge.
## Idempotent for the same reason as the dresses above.
func _apply_compact_floppy_shell() -> void:
	if get_node_or_null("CompactFloppyShell") == null:
		add_child(CompactFloppyShell.build())
		print_verbose("[Media] %s: a 3-inch disc" % rom_path.get_file())
	var body := get_node_or_null("CartridgeMesh") as Node3D
	if body != null:
		body.visible = false
	var label_mesh := get_node_or_null("LabelMesh") as MeshInstance3D
	if label_mesh == null or not label_mesh.mesh is BoxMesh:
		return          # the game's art is on it already
	var lm := label_mesh.mesh.duplicate() as BoxMesh
	lm.size = CompactFloppyShell.LABEL
	label_mesh.mesh = lm
	label_mesh.position = CompactFloppyShell.LABEL_AT
	var lmat := StandardMaterial3D.new()
	lmat.resource_local_to_scene = true
	lmat.albedo_color = CompactFloppyShell.PAPER
	lmat.roughness = 0.85
	label_mesh.set_surface_override_material(0, lmat)
	var lbl := get_node_or_null("GameLabel") as Label3D
	if lbl != null:
		lbl.position = label_mesh.position + Vector3(0.0, 0.0, 0.0005)
		fit_title(lbl, Vector2(lm.size.x, lm.size.y) * 0.9)


## One round opening in the 5.25-inch jacket: a disc through it, `through` thick so
## it stands just proud of both faces, centred at `at` on the face.
func _minifloppy_disc(parent: Node3D, node_name: String, radius: float, through: float,
		at: Vector2, mat: Material) -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = through
	cyl.radial_segments = 48 if radius > 0.01 else 16
	cyl.rings = 0
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = cyl
	mi.set_surface_override_material(0, mat)
	# A cylinder stands on Y; this one lies in the jacket, its axis on Z.
	mi.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(at.x, at.y, 0.0))
	parent.add_child(mi)


## Seated in a console's bay the pointer target is the cart itself, re-centred.
## Loose it is the same box now; it used to be padded 40 mm, which stood 1.9 mm
## above an NES deck across most of its top face, so every aim at the console
## reached the cartridge first. A handheld's slot sizes it for its own mouth
## (see set_seated_grab_stub).
func _on_picked_up(_p: Variant) -> void:
	if _stub_seated:
		return          # a handheld slot has already sized this for its mouth
	if _snap_zone_holder() != null:
		_tighten_pointer_box()


func _on_dropped(_p: Variant) -> void:
	if not _stub_seated:
		_apply_system_size()
		# Sizing puts the title back over the box's label; on a disk's paper it goes
		# on the model's face again.
		if FloppyShell.is_body(_body_model()) and not has_node("ModelLabelArt") \
				and has_node("CartModel"):
			_title_on_model_face()


func _snap_zone_holder() -> XRToolsSnapZone:
	if not is_picked_up():
		return null
	return get_picked_up_by() as XRToolsSnapZone


## Pointer target on the cart itself, so nothing of it stands proud of the
## machine holding it.
func _tighten_pointer_box() -> void:
	if not _has_box_size():
		return
	var pcol := get_node_or_null("PointerArea/CollisionShape3D") as CollisionShape3D
	if pcol == null or not (pcol.shape is BoxShape3D):
		return
	var s := _cart_size()
	var shape := pcol.shape.duplicate() as BoxShape3D
	shape.size = s
	pcol.shape = shape
	pcol.position = Vector3.ZERO


## A cartridge made for another machine, in a console's own slot — a Game Boy
## cart in a Game Boy Advance. It goes in until its connector bottoms, as the real
## one does, not until its MIDDLE reaches the seat, which is where the slot's own
## cartridge has its middle: a Game Boy cart is 65 mm to a GBA cart's 35, so
## seated by its middle it sank 15 mm into the console instead of standing 30 mm
## proud of it. The host's model says where it goes (foreign_cart_seat, in this
## cart's frame); the point is switched off for every other slot, so a cart in its
## own machine still seats by its middle, exactly as before.
var _foreign_seat: XRToolsGrabPointSnap = null


func _get_grab_point(grabber: Node3D, current: XRToolsGrabPoint) -> XRToolsGrabPoint:
	_aim_foreign_seat(grabber as XRToolsSnapZone)
	return super(grabber, current)


func _aim_foreign_seat(zone: XRToolsSnapZone) -> void:
	var seat := Vector3.ZERO
	var sys: RetroSystem = null
	if zone != null:
		sys = zone.get_parent() as RetroSystem
	if sys != null and not systemid.is_empty() and sys.systemid != systemid \
			and zone == sys.get("_cartridge_slot"):
		var model: Object = sys.get("_model")
		if model != null and model.has_method("foreign_cart_seat"):
			seat = model.call("foreign_cart_seat", _cart_size())
	if seat == Vector3.ZERO:
		if _foreign_seat != null:
			_foreign_seat.enabled = false
		return
	if _foreign_seat == null:
		_foreign_seat = XRToolsGrabPointSnap.new()
		_foreign_seat.name = "ForeignSlotSeat"
		add_child(_foreign_seat)
		# By hand: XRToolsPickable collects its grab points in _ready.
		_grab_points.push_back(_foreign_seat)
	_foreign_seat.enabled = true
	_foreign_seat.position = seat


## While seated in a handheld's recessed slot only the grip end pokes out of
## the body — limit grabbing (VR hands, desktop reticle, laser) to that stub.
## The normal grab padding (a ≥5 cm box around a 3.3 cm card) otherwise pokes
## through the thin shell and swallows clicks meant for the device itself.
## `depth` is the exposed length along the cart's +Y (grip) end.
func set_seated_grab_stub(depth: float) -> void:
	if not _has_box_size():
		return
	_stub_seated = true
	var s := _cart_size()
	var stub_center := Vector3(0, s.y / 2.0 - depth / 2.0, 0)
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col and col.shape is BoxShape3D:
		var shape := col.shape.duplicate() as BoxShape3D
		shape.size = Vector3(s.x, depth, s.z + 0.004)
		col.shape = shape
		col.position = stub_center
	var pcol := get_node_or_null("PointerArea/CollisionShape3D") as CollisionShape3D
	if pcol and pcol.shape is BoxShape3D:
		var pshape := pcol.shape.duplicate() as BoxShape3D
		# The pointer target is the exposed stub and no more. It used to pad +1 cm
		# on every axis, and that +1 cm of DEPTH pushed the grab volume ~6 mm past
		# the slot mouth toward the screen — so pointing at the console just above
		# a seated cart grabbed the cart.
		pshape.size = Vector3(s.x, depth, s.z)
		pcol.shape = pshape
		pcol.position = stub_center


## Restore the normal (padded) grab shapes after leaving a handheld slot.
func reset_grab_shapes() -> void:
	_stub_seated = false
	if not _has_box_size():
		return
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col:
		col.position = Vector3.ZERO
	var pcol := get_node_or_null("PointerArea/CollisionShape3D") as CollisionShape3D
	if pcol:
		pcol.position = Vector3.ZERO
	_apply_system_size()


## A shell's moulded label face is blank, so with no art to put on it the title
## is all the cart has to say which game it is. The Label3D is authored against
## the procedural box, and the shell replaced that, so it has to be moved onto
## the shell's own label face — where the art would have gone.
func _title_on_model_face() -> void:
	if _model_label == null:
		return
	var lbl := get_node_or_null("GameLabel") as Label3D
	if lbl == null:
		return
	var ab := _label_face_bounds(_model_label)
	if ab.size.x <= 0.0001 or ab.size.y <= 0.0001:
		return
	var c := ab.get_center()
	lbl.position = Vector3(c.x, c.y, ab.position.z + ab.size.z + 0.0006)
	if label_reads_down(systemid):
		lbl.basis = Basis(Vector3.BACK, PI)
	fit_title(lbl, Vector2(ab.size.x, ab.size.y) * 0.9)
	lbl.visible = true


## A quad of `tex` fitted inside `area`, a flat patch of the model's label in
## cart space, standing 0.3 mm proud of it. `edge` lays it on a -Y strip instead
## of the +Z face.
func _lay_label_art(node_name: String, tex: Texture2D, area: AABB, edge := false) -> MeshInstance3D:
	# Fit-within, so art of any aspect is never stretched to the recess.
	var fit := Vector2(area.size.x, area.size.z if edge else area.size.y)
	# The scan's own shape: a compressed texture is padded to 4 px blocks (MediaArtCache).
	var scan := MediaArtCache.source_size(tex)
	var ar := float(scan.x) / maxf(float(scan.y), 1.0)
	if fit.x / maxf(fit.y, 0.0001) > ar:
		fit.x = fit.y * ar
	else:
		fit.y = fit.x / ar
	var art := MeshInstance3D.new()
	art.name = node_name
	var quad := QuadMesh.new()
	quad.size = fit
	art.mesh = quad
	add_child(art)
	var c := area.get_center()
	if edge:
		art.transform = Transform3D(_EDGE_BASIS, Vector3(c.x, area.position.y - 0.0003, c.z))
	else:
		art.position = Vector3(c.x, c.y, area.position.z + area.size.z + 0.0003)
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color.WHITE
	lm.albedo_texture = tex
	# A sticker cut to its own silhouette carries transparent corners (asked of what the texture was made from: a
	# compressed label cannot be read pixel by pixel, MediaArtCache).
	if MediaArtCache.has_alpha(tex):
		lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		lm.alpha_scissor_threshold = 0.5
	art.set_surface_override_material(0, lm)
	return art


## A paper label mesh: the sticker in the front recess, the spine image on the
## edge strip, and the title on the strip when no sticker names the game.
func _dress_spine_label(sticker: Texture2D) -> void:
	var paper := StandardMaterial3D.new()
	paper.albedo_color = _LABEL_PAPER
	paper.roughness = 0.85
	var strip_mi := spine_strip_mesh()
	for mi: MeshInstance3D in [_model_label, strip_mi]:
		for s in mi.mesh.get_surface_count():
			mi.set_surface_override_material(s, paper)
		PropLighting.material_changed(mi)
		mi.visible = true
	var glbl := get_node_or_null("GameLabel") as Label3D
	if glbl != null:
		glbl.visible = false
	var face := _label_face_bounds(_model_label)
	if sticker != null and face.size.x > 0.0001 and face.size.y > 0.0001:
		_lay_label_art("ModelLabelArt", sticker, face)
	var strip := _label_face_bounds(strip_mi, 1)
	if strip.size.x <= 0.0001 or strip.size.z <= 0.0001 or strip.size.y > 0.001:
		return
	var spine := MediaDimensions.load_spine_texture(systemid, rom_path, for_picture)
	if spine != null:
		_lay_label_art("ModelSpineArt", spine, strip, true)
	elif sticker == null:
		_title_on_spine(strip)


## The mesh a spine-labelled model's edge strip is on: its own index label
## (_SPINE_STRIP_MESH) when it has one, else the label mesh, which then covers
## the strip as well as the recess.
func spine_strip_mesh() -> MeshInstance3D:
	var model := get_node_or_null("CartModel")
	var strip := model.find_child(_SPINE_STRIP_MESH, true, false) as MeshInstance3D if model != null else null
	return strip if strip != null and strip.mesh != null else _model_label


## Does this system's cartridge carry its main label upside down in the slot
## (_LABEL_READS_DOWN)?
static func label_reads_down(p_systemid: String) -> bool:
	return _LABEL_READS_DOWN.has(p_systemid)


## The game's title on the end label of a cartridge whose main label faces away from the
## player: with art on the main label or without, the end label is the one they read.
func _dress_end_label() -> void:
	if not label_reads_down(systemid) or game_label.is_empty():
		return
	var model := get_node_or_null("CartModel")
	var strip := model.find_child(_SPINE_STRIP_MESH, true, false) as MeshInstance3D if model != null else null
	if strip == null or strip.mesh == null:
		print_verbose("[Cartridge] %s: no end label on %s, no title there" % [rom_path.get_file(),
			_body_model().get_file()])
		return
	var face := _label_face_bounds(strip, 1)
	if face.size.x <= 0.0001 or face.size.z <= 0.0001:
		return
	var lbl := get_node_or_null("SpineTitle") as Label3D
	if lbl == null:
		lbl = Label3D.new()
		lbl.name = "SpineTitle"
		lbl.modulate = Color.BLACK
		lbl.outline_modulate = Color.WHITE
		lbl.outline_size = 0
		lbl.double_sided = false
		lbl.font_size = 48
		add_child(lbl)
	lbl.text = game_label
	var c := face.get_center()
	lbl.transform = Transform3D(_END_BASIS, Vector3(c.x, face.end.y + 0.0004, c.z))
	fit_title(lbl, Vector2(face.size.x, face.size.z) * 0.9)


## The art painted onto a UV-mapped label mesh, or the title on the blank sticker
## when there is no art.
func _dress_uv_label(tex: Texture2D) -> void:
	_dress_end_label()
	var model := get_node_or_null("CartModel")
	var err := ERR_UNAVAILABLE if tex == null or model == null else CartridgeLabel.apply_texture(model, tex)
	if err != OK:
		print("[Cartridge] %s: the title goes on the sticker (art %s, model %s: %s)" % [rom_path.get_file(),
			"none" if tex == null else "%dx%d" % [tex.get_width(), tex.get_height()],
			_body_model().get_file() if model != null else "none", CartridgeLabel.describe_failure(model, err)])
		_title_on_model_face()
		return
	if not for_picture:
		print("[Cartridge] %s: label art %dx%d painted on %s" % [rom_path.get_file(), tex.get_width(), tex.get_height(),
			_body_model().get_file()])
	var glbl := get_node_or_null("GameLabel") as Label3D
	if glbl != null:
		glbl.visible = false


## The game's title along the edge strip, sized to fit it.
func _title_on_spine(strip: AABB) -> void:
	if game_label.is_empty():
		return
	var lbl := Label3D.new()
	lbl.name = "SpineTitle"
	lbl.text = game_label
	lbl.modulate = Color.BLACK
	lbl.outline_size = 0
	lbl.double_sided = false
	lbl.font_size = 48
	# Glyph height is font_size x pixel_size: half the strip's height, or less
	# when the title would run past 90% of its length at ~0.55 em a character.
	var glyph := minf(strip.size.z * 0.5,
		strip.size.x * 0.9 / (0.55 * float(maxi(game_label.length(), 1))))
	lbl.pixel_size = glyph / float(lbl.font_size)
	add_child(lbl)
	var c := strip.get_center()
	lbl.transform = Transform3D(_EDGE_BASIS, Vector3(c.x, strip.position.y - 0.0003, c.z))


var _label_loader: MediaLabelLoader = null
var _title_waits := false


## The scraped "support" label art, onto the label face (_dress_label_art). One already made (by the menu's baker for
## this object, or for another copy of the same game) goes on at once; otherwise the scan is decoded and compressed off
## the main thread (MediaLabelLoader, as a disc's is) and goes on when it lands: decoded here, a 600 px scan was
## ~25 ms of the frame a cartridge appeared in, and it stayed raw RGBA8 (1.6 MiB a Game Boy label on a Quest).
## A Pico book's cover from its Storyware pictures (<name>_0.png, PicoStoryware): its label from now on.
var _storyware_cover: Texture2D = null


func set_storyware_cover(tex: Texture2D) -> void:
	_storyware_cover = tex
	print("[Cartridge] %s: the Storyware cover is its label" % rom_path.get_file())
	_dress_label_art(tex)


func _apply_label_art() -> void:
	# An arcade board's sticker is composed from two pictures; one prepared for this very object is handed over once.
	if ArcadeProfiles.is_cabinet_system(systemid) or MediaDimensions.prepared_labels.has(rom_path):
		_dress_label_art(MediaDimensions.load_label_texture(systemid, rom_path, for_picture))
		return
	var paths := MediaDimensions.media_image_paths(systemid, rom_path, "label")
	var from_cover := false
	var from_other := false
	if paths.is_empty() and _label_from_cover_aspect() > 0.0:
		# A floppy with no label scan of its own wears, in this order, the game's title picture (its wheel: a logo
		# fits the paper as a title written on it) and then its cover cut to the label's shape. A game filed before
		# RomM's art was taken with it, or one no scraper has a disk scan of, still shows its own picture and not a
		# bare title.
		var wheel := MediaDimensions.media_image_paths(systemid, rom_path, "wheel")
		if not wheel.is_empty():
			paths = PackedStringArray([wheel[0]])
			from_other = true
		else:
			var cover := MediaDimensions.cover_for_label(systemid, rom_path)
			if not cover.is_empty():
				paths = PackedStringArray([cover])
				from_cover = true
				from_other = true
		if from_other and not for_picture:
			print("[Cartridge] %s: no label scan, its %s %s is the label" % [rom_path.get_file(),
				"cover" if from_cover else "wheel", paths[0].get_file()])
	if paths.is_empty():
		if not for_picture:
			print("[Cartridge] %s: no label scan in media/label of %s" % [rom_path.get_file(),
				RomLibrary.rom_dirs_for_system(systemid)])
		_dress_label_art(null)
		return
	var have: Texture2D = null
	if not from_other:
		have = MediaArtCache.find(MediaDimensions.media_key(systemid, rom_path, "label"), for_picture)
	if have != null:
		_dress_label_art(have)
		return
	var lbl := get_node_or_null("GameLabel") as Label3D
	if lbl != null and lbl.visible:
		lbl.visible = false                              # the scan is on its way: no title flashed before it
		_title_waits = true
	if _label_loader == null:
		_label_loader = MediaLabelLoader.new()
		_label_loader.name = "LabelLoader"
		_label_loader.picture = for_picture
		_label_loader.kind = "media:label"
		_label_loader.art_ready.connect(func(_slot: StringName, tex: Texture2D) -> void:
			if tex == null:
				print("[Cartridge] %s: its label scan would not decode" % rom_path.get_file())
			if _title_waits:
				_title_waits = false
				var title := get_node_or_null("GameLabel") as Label3D
				if title != null:
					title.visible = true
			_dress_label_art(tex))
		add_child(_label_loader)
	_label_loader.crop_aspect = _label_from_cover_aspect() if from_cover else 0.0
	_label_loader.request({&"label": paths[0]})


## The shape (width over height) a floppy's label takes a cover cut to, or 0 for anything that is not a floppy
## (a cartridge's label is a scan of the cartridge, and a cover on it would be wrong).
func _label_from_cover_aspect() -> float:
	var sizes := {MediaForm.KIND_FLOPPY: Vector2(0.070, 0.046), MediaForm.KIND_FLOPPY_525: Vector2(0.105, 0.031),
		MediaForm.KIND_FLOPPY_3: Vector2(CompactFloppyShell.LABEL.x, CompactFloppyShell.LABEL.y)}
	var k := kind()
	if not sizes.has(k):
		return 0.0
	var mesh := get_node_or_null("LabelMesh") as MeshInstance3D
	var size: Vector2 = sizes[k]
	if mesh != null and mesh.mesh is BoxMesh:
		size = Vector2((mesh.mesh as BoxMesh).size.x, (mesh.mesh as BoxMesh).size.y)
	return size.x / size.y


## Put `tex` (null: no scan) on the label face. Missing art keeps the existing generic label + title text fallback.
## Fresh material every time — never mutate the shared Mat_label sub_resource.
func _dress_label_art(tex: Texture2D) -> void:
	# A Pico book's own cover picture is its label, over a scraped one, whichever arrives last.
	if _storyware_cover != null:
		tex = _storyware_cover
	# A tape's art goes on its cassette's side A label; the title stays on the paper
	# when there is none.
	var tape := tape_shell()
	if tape != null:
		if not tape.is_node_ready():
			await tape.ready
		tape.set_label("LabelA", tex, _LABEL_PAPER)
		var title := get_node_or_null("GameLabel") as Label3D
		if title != null:
			title.visible = tex == null
		return
	if _model_label != null and _SPINE_LABELS.has(systemid):
		_dress_spine_label(tex)
		return
	var uv_label := ModCartShells.label_is_uv(systemid, _body_model(), _UV_LABELS.has(systemid))
	if _model_label != null and uv_label:
		_dress_uv_label(tex)
		return
	if tex == null:
		_title_on_model_face()
		return
	# Real cart model: cover the model's own label face with a quad of our own
	# rather than repainting theirs.
	#
	# Painting onto the author's quad means inheriting the author's UVs, and
	# imported models agree on no convention at all — normals point in or out, u
	# runs across the card on one and up the face on another. The label plane is
	# a flat quad in the cart's XY facing +Z on all of them, so building a fresh
	# quad over it from its measured bounds is right by construction and stays
	# right for models not imported yet.
	if _model_label != null:
		var ab := _label_face_bounds(_model_label)
		if ab.size.x > 0.0001 and ab.size.y > 0.0001:
			# A disk's label is paper the art is printed on: it stays under art that
			# does not fill it.
			if not FloppyShell.is_body(_body_model()):
				_model_label.visible = false
			_lay_label_art("ModelLabelArt", tex, ab)
		var glbl := get_node_or_null("GameLabel") as Label3D
		if glbl != null:
			glbl.visible = false
		return
	var label_mesh := get_node_or_null("LabelMesh") as MeshInstance3D
	if label_mesh == null:
		return
	# Dressed already (a scraped label, then a Pico book's own cover): the label region it was laid in, and it is not
	# moved onto the face again.
	var redress := label_mesh.mesh is QuadMesh and label_mesh.has_meta("label_region")
	if not redress and not (label_mesh.mesh is BoxMesh):
		return
	# Fit-within: shrink one axis of the label region to the texture's aspect so
	# the art is never stretched (region set by _apply_system_size or the scene).
	var region: Vector3 = label_mesh.get_meta("label_region") if redress else (label_mesh.mesh as BoxMesh).size
	label_mesh.set_meta("label_region", region)
	var scan := MediaArtCache.source_size(tex)
	var aspect := float(scan.x) / maxf(float(scan.y), 1.0)
	var fitted := Vector2(region.x, region.y)
	if region.x / maxf(region.y, 0.0001) > aspect:
		fitted.x = region.y * aspect
	else:
		fitted.y = region.x / aspect
	# QuadMesh, not BoxMesh: a BoxMesh atlases the texture across its six faces
	# (the front face would show only a crop). The quad faces +Z like the label.
	var qm := QuadMesh.new()
	qm.size = fitted
	label_mesh.mesh = qm
	if not redress:
		label_mesh.position.z += region.z / 2.0 + 0.0002   # sit on the old face plane

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.albedo_texture = tex
	label_mesh.set_surface_override_material(0, mat)
	PropLighting.material_changed(label_mesh)

	var lbl := get_node_or_null("GameLabel") as Label3D
	if lbl:
		lbl.visible = false


## Returns the ROM path — called by RetroSystem when the cartridge snaps in
func get_rom_path() -> String:
	return rom_path


## Toggle the floating save-management panel (mirrors PDFBook/VCR panels).
## Called by SpawnMenuController when the menu button is pressed while
## pointing at this cartridge.
func toggle_options_ui(camera: Node3D) -> void:
	# A Satellaview memory pack arrives here as an ordinary cartridge — the spawn
	# path builds one for any satellaview file that is not the BS-X shell — but it
	# is a MEDIUM, not a game. Saves, states and achievements are all meaningless
	# for it; what it holds is programmes across eight blocks of flash. Send it to
	# the panel that can say so.
	if systemid == "satellaview" and BsxPack.is_pack_path(rom_path):
		var pack_panel := ensure_pack_panel()
		if pack_panel == null:
			return
		if pack_panel.visible:
			pack_panel.hide_panel()
		else:
			pack_panel.show_for(self, camera)
		return
	var panel := ensure_options_panel()
	if panel == null:
		return
	if panel.visible:
		panel.hide_panel()
	else:
		panel.show_for(self, camera)


## The pack-contents panel, created on first use and parented here so it dies
## with the pack. Separate from _options_panel: a cartridge is one or the other
## for its whole life, so the unused one is never built.
func ensure_pack_panel() -> BsxPackPanel:
	if _pack_panel == null:
		_pack_panel = _instantiate_panel(PACK_PANEL_PATH)
		if _pack_panel:
			add_child(_pack_panel)
	return _pack_panel


## The cartridge's options panel, created on first use.
##
## Public because the core options panel borrows it: while a cartridge is in a
## machine, its Cartridge tab is driven by this same panel, so a save selected
## from the console and one selected from the cartridge in your hand are the
## same act on the same state rather than two copies that can disagree.
func ensure_options_panel() -> CartridgeOptionsPanel:
	if _options_panel == null:
		_options_panel = _instantiate_panel(OPTIONS_PANEL_PATH)
		if _options_panel:
			add_child(_options_panel)
	return _options_panel


## One of the cartridge's panels, or null with the reason logged.
func _instantiate_panel(path: String) -> Node3D:
	var scene := load(path) as PackedScene
	if scene == null or not scene.can_instantiate():
		push_error("[Cartridge] panel scene %s did not load (%s) for %s"
				% [path, scene, rom_path.get_file()])
		return null
	return scene.instantiate() as Node3D
