## ModApi — what a mod is handed, and the only supported way for it to register.
##
## Every call RECORDS what it did, so the Mods page can report what a mod
## actually contributed rather than what its manifest claimed. For a system whose
## whole security story is informed consent, observed beats declared.
##
## Ids a mod introduces must be namespaced "<mod_id>:<name>". That is not
## tidiness: the shipped model ids, the room ids and the persistence type strings
## are flat global namespaces that end up in save files, so an unprefixed mod id
## could collide with a shipped one or with another mod — and the collision would
## surface as a save that restores the wrong object.
class_name ModApi
extends RefCounted

## Contribution kinds, in the order the Mods page lists them.
const KINDS := ["console", "platform", "room", "object", "tv_shell", "controller",
	"media", "scraper", "hook", "menu_theme", "menu_page", "room_layout", "room_finish", "room_option"]

var id: String = ""
var manifest: ModManifest = null

var _hooks: ModHooks = null
## kind -> Array[String] of human-readable labels.
var _record: Dictionary = {}
## Problems raised during this mod's own registration, shown on the Mods page.
var _problems: PackedStringArray = []
## The subset of those that were REFUSALS rather than warnings.
##
## Kept apart because the two mean opposite things for whether the mod loads: a
## platform registered without pad art is incomplete and still works, while a
## row the registry rejected is a contribution the mod believes it made and did
## not. Only the second is grounds for withdrawing the mod.
var _errors: PackedStringArray = []


## The callbacks this mod hung on SceneManager.scene_content_ready.
var _room_callbacks: Array[Callable] = []
## The wrappers this mod hung on AppPrefs.mains_region_changed.
var _mains_callbacks: Array[Callable] = []
## region id -> the entry this mod put in MainsRegions.extra (the very
## dictionary, so withdraw() takes back only an entry that is still its own).
var _mains_regions: Dictionary = {}


func _init(a_manifest: ModManifest, hooks: ModHooks) -> void:
	manifest = a_manifest
	id = a_manifest.id
	_hooks = hooks


# ── consoles ──────────────────────────────────────────────────────────────────

## Add a console model. `row` is a SystemModelRegistry row: platform, label, and
## exactly one of scene/script, plus optional handheld and requires.
##
## `sockets` lists the cable sockets on its back panel by connector -- the
## `connector` each socket node has in its scene: "composite_plug" for phono
## jacks, "ps2_av_multi" for a PlayStation 2's AV MULTI OUT, a link socket's.
## The card reads it, since it cannot build the console to look: a console with
## no phono jacks is not offered the Composite Cable, and every lead installed
## that fits one of its sockets is offered instead. A row with no `sockets` is
## taken to wear phono jacks. The first time the console is built, its page says
## if the list and the console disagree. Its controller port is its platform's
## (Connectors.CONTROLLER_PORTS) and is not listed.
##
## `games` names the one game a machine is (a Game & Watch), by its ROM file's name
## without the extension: that game spawns as this machine, which takes no other (OwnGame).
func register_model(row: Dictionary) -> bool:
	var model_id := str(row.get("id", ""))
	if not _namespaced(model_id, "model id"):
		return false
	if not _sockets_ok(row, "model %s" % model_id):
		return false
	row = _current_platform(row)
	var err := SystemModelRegistry.register_mod_row(model_id, row, id)
	if not err.is_empty():
		return _fail("model %s: %s" % [model_id, err])
	_note("console", "%s (%s)" % [row.get("label", model_id), row.get("platform", "?")])
	return true


## Replace a shipped console model in place. The recommended way to override
## hardware: no file replacement, no claim, and the row keeps its original id so
## existing saves still resolve to it.
## Ids of the game's own things a mod has given another look (a model, an AC
## adapter, an expansion's or an arcade bay's shell, a console stand, "arcade" for
## the cabinet's dressing): {id: mod}. The menu's shipped copy and picture of a
## thing that names one of them step aside (MenuThumbBaker.mods_touching).
static var touched_ids: Dictionary = {}


func _touch(thing_id: String) -> void:
	touched_ids[thing_id] = id


func override_model(model_id: String, row: Dictionary) -> bool:
	if not _sockets_ok(row, "override %s" % model_id):
		return false
	row = _current_platform(row)
	var err := SystemModelRegistry.override_mod_row(model_id, row, id)
	if not err.is_empty():
		return _fail("override %s: %s" % [model_id, err])
	_note("console", "%s (replaces shipped)" % model_id)
	_touch(model_id)
	return true


## Replace the shell an expansion unit wears -- an e-Reader, a 32X, a disk drive.
##
## `unit_id` is the unit's catalog id ("ereader_usa"), one call per unit, so a
## mod can dress one revision or all of them. `fields` is {shell, size} and,
## only for a model that is NOT in the same frame as the game's, the placements
## the game measured off its own: {connector, swipe_slit, seat_yaw}. `shell_lods`
## is [[model, metres], ...]; without it the shell has one level. `shell_offset`
## moves the shell off the middle of its bounds, for one whose locating part --
## the body that goes in a pocket -- is not the middle of the whole.
##
## `variants` is {variant id: fields}, for a unit sold as other moldings in other
## markets (the Super Game Boy's Super Famicom shell): a unit of that variant --
## its row held for it, as offer_variants offers -- wears that shell, each field
## laid over these. ExpansionCatalog.shell_key says which a unit reads.
##
## What the unit is does not change: its host, its media and the dump it runs
## stay the game's. One mod holds a unit; a second is told who has it.
func override_expansion_shell(unit_id: String, fields: Dictionary) -> bool:
	var holder := ExpansionCatalog.shell_owner_of(unit_id)
	if not holder.is_empty() and holder != id:
		_warn("%s's shell already comes from mod '%s'; this mod's is not used" % [unit_id, holder])
		return false
	var err := ExpansionCatalog.register_mod_shell(unit_id, fields, id)
	if not err.is_empty():
		return _fail("expansion shell %s: %s" % [unit_id, err])
	_note("console", "%s (shell)" % ExpansionCatalog.label_of(unit_id))
	_touch(unit_id)
	return true


## Dress an arcade bay in a model of the real board -- the NAOMI, say -- in place of the stand-in the
## game baked for its kind ("naomi", "jamma", "mvs" ...; ArcadeBayUnit.SCENES).
##
## `fields` is {shell, size} and optionally shell_lods ([[model, metres], ...]) and shell_offset, as an
## expansion's shell (override_expansion_shell): the model is fitted to `size` over the bay's box. Its
## nodes named as the bay's markers (CartAnchor for the seat, VgaAnchor, JvsAnchor, PowerAnchor ...)
## move them, so a cartridge seats and a cord plugs in where the model draws them. What the bay does --
## the boards it takes, its sockets, its cords -- stays the game's. One mod holds a kind (ArcadeBayShells).
func override_arcade_bay_shell(kind: String, fields: Dictionary) -> bool:
	var err := ArcadeBayShells.register_mod_shell(kind, fields, id)
	if not err.is_empty():
		return _fail("arcade bay %s: %s" % [kind, err])
	_note("console", "%s (model)" % str(ArcadeBayUnit.LABELS.get(kind, ArcadeBayShells.OTHER_KINDS.get(kind, kind))))
	_touch(kind)
	# The menu knows a bay by its spawn token ("arcade_bay_naomi"), not by its kind: touched only by the
	# kind, the NAOMI and NAOMI 2 bays' tiles kept the game's shipped copy, its stand-in box.
	if ArcadeBayUnit.SCENES.has(kind):
		_touch(ArcadeBayUnit.TOKEN_PREFIX + kind)
	return true


## Add or replace a console's hardware descriptor.
func register_system_info(info: SystemInfo) -> bool:
	if info == null or info.systemid.is_empty():
		return _fail("register_system_info needs a SystemInfo carrying a systemid")
	info.systemid = SystemIds.canonical(info.systemid)
	var err := SystemInfo.register_mod_info(info, id)
	if not err.is_empty():
		return _fail("descriptor %s: %s" % [info.systemid, err])
	_note("platform", "%s descriptor" % info.systemid)
	return true


# ── whole platforms ───────────────────────────────────────────────────────────

## Everything a genuinely new platform needs, in one call.
##
## The separate calls all exist, but a platform registered with four of the six
## pieces fails much later and far from the cause — no remap diagram, or carts
## that never get art — so this reports what is missing at registration time.
##
## Keys: systemid, system_info, models, pad_art, media, scraper_id, and core --
## {core_name, extensions}, see register_core_system. A platform no core of the
## game's serves needs `core` for a Games tile; one the game already plays
## (a new model of a shipped machine) leaves it out. With `core`, also `bios`
## (register_bios) and `core_options` (register_core_options).
func register_platform(spec: Dictionary) -> bool:
	var systemid := SystemIds.canonical(str(spec.get("systemid", "")))
	if systemid.is_empty():
		return _fail("register_platform needs a systemid")
	var missing := PackedStringArray()
	# A piece that is PRESENT and refused is a different failure from one that
	# was never supplied, and this used to discard every sub-call's answer — so
	# a platform whose pad art was rejected outright still reported success and
	# was noted as registered.
	var ok := true
	if spec.has("system_info"):
		ok = register_system_info(spec["system_info"] as SystemInfo) and ok
	else:
		missing.append("system_info")
	if spec.has("models"):
		for row: Variant in (spec["models"] as Array):
			ok = register_model(row as Dictionary) and ok
	else:
		missing.append("models")
	if spec.has("pad_art"):
		ok = register_pad_art(systemid, spec["pad_art"] as Dictionary) and ok
	else:
		missing.append("pad_art (no Controls remap diagram)")
	if spec.has("media"):
		ok = register_media(systemid, spec["media"] as Dictionary) and ok
	else:
		missing.append("media (carts come out the wrong size)")
	if spec.has("scraper_id"):
		ok = register_scraper_system(systemid, int(spec["scraper_id"])) and ok
	else:
		missing.append("scraper_id (carts never get art)")
	if spec.has("core"):
		var core := spec["core"] as Dictionary
		ok = register_core_system(systemid, str(core.get("core_name", "")),
			core.get("extensions", []) as Array) and ok
	elif CoreInfoDatabase.shared().get_by_systemid(systemid).is_empty():
		missing.append("core (no core plays it, so it has no Games tile)")
	# Both ride the core, so they come after it.
	if spec.has("bios"):
		ok = register_bios(systemid, spec["bios"] as Dictionary) and ok
	if spec.has("core_options"):
		ok = register_core_options(systemid, spec["core_options"] as Dictionary) and ok
	if not missing.is_empty():
		_warn("platform %s is incomplete: %s" % [systemid, ", ".join(missing)])
	if not ok:
		return false
	_note("platform", systemid)
	return true


## The pad drawing behind this platform's Controls remap page.
func register_pad_art(systemid: String, row: Dictionary) -> bool:
	systemid = SystemIds.canonical(systemid)
	var err := ConsolePadArt.register_mod_row(systemid, row, id)
	if not err.is_empty():
		return _fail("pad art %s: %s" % [systemid, err])
	_note("platform", "%s pad art" % systemid)
	return true


## Cartridge and disc sizing. Without it a platform's carts come out the wrong
## size, and its discs do not exist at all.
func register_media(systemid: String, dims: Dictionary) -> bool:
	systemid = SystemIds.canonical(systemid)
	var err := MediaDimensions.register_mod_media(systemid, dims, id)
	if not err.is_empty():
		return _fail("media %s: %s" % [systemid, err])
	_note("media", systemid)
	return true


## The cartridge shells for a system, and which one a ROM wears.
##
## `row` is {bodies, choose, tint, palette, mix, uv_label}:
##
##   bodies    [{id, label, model, size}]: each shape a cartridge can be. `id` is
##             namespaced and is saved with a cartridge the player forced it on;
##             `size` is the model's true bounds in metres (the fit is per axis,
##             so never round it). The first is what a ROM gets when nothing
##             chooses.
##   choose    func(info) -> {body, preset}: this ROM's body id and shell colour.
##             `info` is {systemid, rom_path, file, region, market}. Optional,
##             and either key may be left out. It must be a STATIC function: the
##             mod's entry object is not kept after register(). A third key,
##             `palette`, names one of the GAME's palettes (CartridgeColor's
##             PALETTE_PATHS id, "gbc" say) that `preset` is read from on the body
##             it picked, in place of the mod's own: a branded clear body wears
##             the game's Crystal.
##   tint      the names of the bodies' materials that are shell plastic. Those
##             are what a colour is painted on; with none the models keep their
##             own materials and the spawn menu offers no colours for them.
##   palette   a CartridgeShellPalette resource of shell colours, the swatches
##             beside the colour mixer. Needs `tint`.
##   mix       false leaves the color mixer out for these bodies: the palette's
##             colors are the only ones offered (a printed shell a flat color
##             would ruin). Needs `palette`. True when left out.
##   uv_label  the bodies' label mesh is UV-mapped as the sticker itself.
##
## It replaces the game's own shells for that system, all of them, and one mod
## holds a system: a second is told who has it and is not used. A mod that wants
## to add bodies alongside the system default should call add_cart_bodies.
func register_cart_shell(systemid: String, row: Dictionary) -> bool:
	systemid = SystemIds.canonical(systemid)
	var holder := ModCartShells.owner_of(systemid)
	if not holder.is_empty() and holder != id:
		_warn("%s cartridge shells already come from mod '%s'; this mod's are not used"
			% [systemid, holder])
		return false
	var err := ModCartShells.register(systemid, row, id)
	if not err.is_empty():
		return _fail("cartridge shell %s: %s" % [systemid, err])
	_note("media", "%s cartridge shells (%d)" % [systemid, ModCartShells.bodies(systemid).size()])
	return true


## A mod calls add_cart_bodies to add cartridge bodies alongside a system's
## default bodies. The defaults come from the game's shells, or from a mod that
## called register_cart_shell for the system. Several mods can add bodies to the
## same system.
##
## `row` takes the same keys as register_cart_shell, and four of them work
## differently here.
##
##   bodies    A ROM gets one of these only when choose claims it or the player
##             picks it. A ROM that nobody claims keeps its default body.
##   choose    Return one of the row's bodies for a ROM that came in it, and {}
##             for any other ROM. The game ignores an answer that names another
##             row's body.
##   palette   These colours are offered only on the row's bodies.
##   tint      The game looks these material names up on every cartridge, so they
##             must not match material names on the default bodies.
##
## The Body row in the hold menu lists the added bodies after the defaults. The
## player can pick one for any ROM, and that pick wins over every claim. Calling
## this again for the same system replaces the mod's earlier row.
func add_cart_bodies(systemid: String, row: Dictionary) -> bool:
	systemid = SystemIds.canonical(systemid)
	var err := ModCartShells.add_bodies(systemid, row, id)
	if not err.is_empty():
		return _fail("cartridge bodies %s: %s" % [systemid, err])
	_note("media", "%s cartridge bodies (%d)" % [systemid, (row.get("bodies", []) as Array).size()])
	print("[Mods] %s added %d cartridge bodies to %s" % [
		id, (row.get("bodies", []) as Array).size(), systemid])
	return true


## A toys-to-life figure's own model: an amiibo, a Skylander, a Disney Infinity
## figure or a Lego Dimensions minifigure, in place of the standee the game
## stands it as. `systemid` is the figure's line (amiibo, skylanders,
## disneyinfinity, legodimensions) and `key` says WHICH figure, by what its tag
## says it is (never a hash of the dump, which holds the tag's UID and its save):
##
##   amiibo        16 hex digits, the id amiibo databases list (head + tail)
##   skylanders    "<character id>" or "<character id>/<variant id>"
##   any line      "name:<file name>", the dump's name without its extension
##
## `row` is {scene, on_base}: `scene` the whole figure, base included, its origin
## the middle of the base's underside, +Y up, its front toward +Z; `on_base` true
## stands it on the game's own base instead. ModFigureModels has the details.
## Call once per figure; one mod holds a key.
func register_figure_model(systemid: String, key: String, row: Dictionary) -> bool:
	systemid = SystemIds.canonical(systemid)
	var holder := ModFigureModels.owner_of(systemid, key)
	if not holder.is_empty() and holder != id:
		_warn("%s figure %s already has a model from mod '%s'; this mod's is not used"
			% [systemid, key, holder])
		return false
	var err := ModFigureModels.register(systemid, key, row, id)
	if not err.is_empty():
		return _fail("figure model %s %s: %s" % [systemid, key, err])
	_note("media", "%s figure %s" % [systemid, ModFigureModels.normalize_key(systemid, key)])
	return true


## Play this platform on a core the game already has, reading `extensions`.
##
## What gives a platform its Games tile: tiles are the platforms installed cores
## serve, and this makes `core_name` serve one more, as if its .info named it in
## `secondary_systemids`. With the core installed the tile appears and the core
## becomes its default; without it the tile waits for the core, like any other.
## ROMs go in roms/<systemid>/. The tile is named by this platform's SystemInfo
## (register_system_info) and drawn from res://Textures/SystemIcons/
## <systemid>.svg and <systemid>-content.svg, which a pack may add.
##
## A mod cannot ship a core, so `core_name` must be one the core database knows,
## and every extension one that core reads. One mod holds a platform, and a
## platform the game's own cores serve already cannot be taken.
func register_core_system(systemid: String, core_name: String, extensions: Array) -> bool:
	systemid = SystemIds.canonical(systemid)
	var err := CoreInfoDatabase.register_mod_system(systemid, core_name, extensions, id)
	if not err.is_empty():
		return _fail("core %s: %s" % [systemid, err])
	_note("platform", "%s on %s" % [systemid, core_name])
	return true


## Say what BIOS this platform needs, for a platform on a core
## (register_core_system). `row`:
##   boot_rom              files, any ONE of which is the BIOS
##   also_needs            files that must ALL be there as well (optional)
##   media_needs_boot_rom  true when games will not start without it: power-on
##                         then stops with "missing BIOS" instead of a black
##                         screen. Leave it out when the BIOS is only a splash.
##   splash                core options that play the boot animation when the
##                         BIOS is there (optional)
##   why                   a line saying what it is for (optional)
## Every file must be one the core's .info lists as firmware -- the only files
## its presence is checked for, and the only ones the core loads. The platform
## then has a tile of its own on Cores > BIOS listing just those files. A mod
## cannot ship them: the player supplies their own, as for every machine.
func register_bios(systemid: String, row: Dictionary) -> bool:
	systemid = SystemIds.canonical(systemid)
	var err := BiosBoot.register_mod_row(systemid, row, id)
	if not err.is_empty():
		return _fail("bios %s: %s" % [systemid, err])
	_note("platform", "%s BIOS" % systemid)
	return true


## Core options this platform pins every run, for a platform on a core
## (register_core_system): {key: value}, both strings, as the core spells them.
## What makes the shared core this machine -- its .opt file is the shipped
## machine's too, and that machine's last run would otherwise carry over. Applied
## after the game's own pins, and shown locked in the core's options panel.
func register_core_options(systemid: String, options: Dictionary) -> bool:
	systemid = SystemIds.canonical(systemid)
	var err := ForcedCoreOptions.register_mod_options(systemid, options, id)
	if not err.is_empty():
		return _fail("core options %s: %s" % [systemid, err])
	_note("platform", "%s core options (%d)" % [systemid, options.size()])
	return true


## Map this platform to a screenscraper.fr system id so its ROMs can be scraped
## at all. A platform absent from that table gets no art, ever.
func register_scraper_system(systemid: String, systemeid: int) -> bool:
	systemid = SystemIds.canonical(systemid)
	var err := ScreenscraperSystems.register_mod_system(systemid, systemeid, id)
	if not err.is_empty():
		return _fail("scraper %s: %s" % [systemid, err])
	_note("scraper", "%s to %d" % [systemid, systemeid])
	return true


# ── rooms, props, cabinets ────────────────────────────────────────────────────

## Add a room reachable from the SCENE tab.
## Keys: id, path, title, menu_title, has_slots, thumbnail (a 16:9 picture for
## its card, shown until the player saves a slot of their own there).
func register_room(spec: Dictionary) -> bool:
	var room_id := str(spec.get("id", ""))
	if not _namespaced(room_id, "room id"):
		return false
	var err := RoomCatalog.register_mod_room(room_id, spec, id)
	if not err.is_empty():
		return _fail("room %s: %s" % [room_id, err])
	_note("room", str(spec.get("menu_title", room_id)))
	return true


## Add a furnished layout of a room: a saved room anybody can load from that room's
## list on the SCENE tab, read-only beside Clean Room. Make its file with
## Tools/make_room_layout.py.
## Keys: id, room ("bedroom", "arcade", "chicago", "passthrough" or a mod's room that
## keeps slots), name, path (the layout.json), thumbnail (16:9, optional).
func register_room_layout(spec: Dictionary) -> bool:
	var layout_id := str(spec.get("id", ""))
	if not _namespaced(layout_id, "room layout id"):
		return false
	var err := RoomLayouts.register_mod_layout(layout_id, spec, id)
	if not err.is_empty():
		return _fail("room layout %s: %s" % [layout_id, err])
	_note("room_layout", str(spec.get("name", layout_id)))
	return true


## Add something a wall, a floor or a ceiling can be made of: a paint, a wallpaper, a carpet. Every room's Room Options
## page offers it for the surfaces it is `for`.
## Keys: label, for (a list of "wall", "floor", "ceiling"), and color (paint) or texture + meters (how much one tile covers),
## with normal, roughness_tex, ao, roughness and swatch (a small square picture for the list) if it has them. A texture
## with a `color` too is dyed to it, and then needs `mean`, its own average color. `glow` true: its alpha is dye that shines
## under the arcade's blacklights. The id is kept in saved rooms.
func register_room_finish(finish_id: String, spec: Dictionary) -> bool:
	if not _namespaced(finish_id, "room finish id"):
		return false
	var err := RoomFinishes.register_mod_finish(finish_id, spec, id)
	if not err.is_empty():
		return _fail("room finish %s: %s" % [finish_id, err])
	_note("room_finish", str(spec["label"]))
	return true


## Add to what a room lets the player change on its Room Options page: your own room (register it first) or one of the
## game's ("bedroom", "chicago", "arcade", "passthrough"). A room with no option has no such page.
## `options` is a list of rows, each with an id ("<your mod>:something", kept in saved rooms), a type, a label, and
## optionally a group (its heading) and a hint:
##   "surface"  a wall, floor or ceiling that takes a finish: of ("wall", "floor", "ceiling") and meshes, the
##              MeshInstance3Ds that wear it by path from the room's root
##   "switch"   a thing that is there or not: nodes, by path; default (true)
##   "choice"   choices, [[label, value], ...], and default (the first)
## An option with no meshes or nodes is yours to act on: see set_room_option in docs/modding.md.
func register_room_options(room_id: String, options: Array) -> bool:
	var fine := true
	for entry: Variant in options:
		if not entry is Dictionary:
			fine = _fail("room options for %s: a row is a Dictionary" % room_id)
			continue
		var option_id := str((entry as Dictionary).get("id", ""))
		if not _namespaced(option_id, "room option id"):
			fine = false
			continue
		var err := RoomOptionCatalog.register_mod_option(room_id, option_id, entry, id)
		if not err.is_empty():
			fine = _fail("room option %s: %s" % [option_id, err])
			continue
		_note("room_option", "%s: %s" % [RoomCatalog.menu_title_of(room_id), str(entry["label"])])
	return fine


## Add a spawnable prop. `type` is the persistence key written into save slots,
## so it must be namespaced and must never change once players have used it.
## `menu` puts it on the SPAWN menu: `label`, and `tab` -- "furniture", "electronics"
## or "objects" (the default). An unknown tab fails the registration. `variants`
## ([{id, label, color}], the first the prop as it comes) lets the row be held to pick
## one; the prop is given the id picked before it enters the room, and keeps it in a
## save: SystemModelRegistry.variant_of(self) (or get_meta(&"model_variant", "")) in
## its `_ready()`.
func register_object(type: String, scene_path: String, menu: Dictionary = {}) -> bool:
	if not _namespaced(type, "object type"):
		return false
	var err := ScenePersistence.register_mod_object(type, scene_path, id)
	if not err.is_empty():
		return _fail("object %s: %s" % [type, err])
	if not menu.is_empty():
		var menu_err := SpawnCatalog.register_mod_spawnable(type, menu, id)
		if not menu_err.is_empty():
			return _fail("object %s: %s" % [type, menu_err])
		_note("object", "%s (%s tab)" % [str(menu.get("label", type)),
			str(menu.get("tab", SpawnCatalog.DEFAULT_SPAWN_TAB)).to_lower()])
		return true
	_note("object", type)
	return true


## Add a television cabinet, spawned by the existing "tv:<shell>" token.
func register_tv_shell(shell_id: String, scene_path: String, label: String) -> bool:
	if not _namespaced(shell_id, "tv shell id"):
		return false
	var err := RetroTV.register_mod_shell(shell_id, scene_path, label, id)
	if not err.is_empty():
		return _fail("tv shell %s: %s" % [shell_id, err])
	_note("tv_shell", label)
	return true


## Give a SHIPPED television cabinet (RetroTV._SHELL_SCENES: "cbm_1080", "cbm_1084s") its
## model in place: the id, its spawn token and every saved set wearing it are kept, and
## the cabinet is `scene_path` while this mod is on (withdrawn with it). What the set
## does stays the game's: a scene whose script is the stand-in's own class given the
## model's levels (CommodoreMonitorShell.model_levels) keeps its controls and sockets.
## One mod per cabinet. docs/modding.md "Commodore monitors".
func override_tv_shell(shell_id: String, scene_path: String) -> bool:
	var err := RetroTV.override_shipped_shell(shell_id, scene_path, id)
	if not err.is_empty():
		return _fail("tv shell %s: %s" % [shell_id, err])
	_note("tv_shell", "%s (replaces shipped)" % shell_id)
	_touch(shell_id)
	return true


## Add a console stand: a thing a console is mounted in, which decides how it
## stands (StandCatalog's row format: `fits`, `face`, `seat`, `parts`, and an
## optional `scene` for its look). Spawned as "console_stand:<stand_id>" and
## offered on the card of every console it fits.
func register_console_stand(stand_id: String, row: Dictionary) -> bool:
	if not _namespaced(stand_id, "console stand id"):
		return false
	var err := StandCatalog.register_mod_stand(stand_id, row, id)
	if not err.is_empty():
		return _fail("console stand %s: %s" % [stand_id, err])
	_note("object", str(row.get("label", stand_id)))
	return true


## Change one of the game's own console stands in place -- give a primitive
## stand-in its real model. `changes` is merged over the shipped row (any of
## `scene`, `seat`, `seat_rotation_deg`, `parts`, `label`, `fits`, `face`, ...),
## and the stand keeps its id, so every save that names it gets the new one.
## Give a shipped AC adapter (PowerBrickCatalog, docs/dev/power.md) its model in
## place of the primitive box: `changes` is {"plug_model": the DC plug's scene,
## "variants": {"usa": {"model": scene, "plug_model"?, "model_offset"?}, ...}}, a
## variant per region's model the adapter comes in (PowerBrickCatalog.variants_of).
## Only the look: what it fits, its form and its plug's standard stay the game's.
func override_power_brick(brick_id: String, changes: Dictionary) -> bool:
	var err := PowerBrickCatalog.override_brick(brick_id, changes, id)
	if not err.is_empty():
		return _fail("power brick %s: %s" % [brick_id, err])
	_note("object", str(PowerBrickCatalog.row(brick_id).get("label", brick_id)))
	_touch(brick_id)
	return true


## Add an AC adapter of the mod's own (PowerBrickCatalog's row format, docs/modding.md
## "AC adapters"): `label`, `fits` (the cards that offer it), its plug as `takes` (a
## RetroXR-models BARREL key: "5.5x2.1", "EIAJ-03", ...) or `dc_plug` (a connector),
## `plug_mm`, `cord` (its leads' colour), `plug_model`, and `variants`, one per model
## it comes in, keyed by the game's model names (usa, jpn, eur, ukv, aus, kor, asia:
## the name decides its wall plug), each {form, size_mm, dc / ac / ac_in anchors,
## model?, plug_model?, model_offset?}. Spawned from the Power tab and the cards it
## fits like a shipped one; a console row's `"power"` may name it as its `brick`.
func register_power_brick(brick_id: String, row: Dictionary) -> bool:
	if not _namespaced(brick_id, "power brick id"):
		return false
	var err := PowerBrickCatalog.register_mod_brick(brick_id, row, id)
	if not err.is_empty():
		return _fail("power brick %s: %s" % [brick_id, err])
	_note("object", str(row.get("label", brick_id)))
	return true


## Add a battery label: another print for the cells, picked on the Power tab by
## holding a cell's row. `spec`: {label, color (the picker's swatch), textures:
## {size -> a texture laid out as that size's label}}, a size one of CellSlots.SIZES
## ("AA", "AAA", "C", "D", "9V", "CR2032", "CR2025", "LR44", "LR43", "BL5C", "BL6C"; RetroXR-models has each one's
## template). A coin or button cell's is its printed + face, the square image's circle the
## face, painted with the steel showing (it is worn as print, not the model's etched steel).
## Only the sizes given offer it. Saved on each cell by its id; a cell whose label's mod is gone wears the
## model's own.
func register_cell_label(label_id: String, spec: Dictionary) -> bool:
	if not _namespaced(label_id, "cell label id"):
		return false
	var err := BatteryCell.register_mod_label(label_id, spec, id)
	if not err.is_empty():
		return _fail("cell label %s: %s" % [label_id, err])
	_note("object", "%s battery label" % str(spec.get("label", label_id)))
	return true


func override_console_stand(stand_id: String, changes: Dictionary) -> bool:
	var err := StandCatalog.override_stand(stand_id, changes, id)
	if not err.is_empty():
		return _fail("console stand %s: %s" % [stand_id, err])
	_note("object", StandCatalog.label_of(stand_id))
	_touch(stand_id)
	return true


## Dress the game's arcade cabinet without taking its morph away (ArcadeDressing, docs/modding.md
## "Dressing the arcade cabinet"). A cabinet drawn for itself (register_model / override_model) keeps
## the one form it has; a dressing repaints, hides or adds to the parts the cabinet BUILDS, by their
## names, after every build, so it still takes the shape of each game in its bay. `row`: any of
## `variants` (["generic", "neogeo", ...]; "" a cabinet that names none), `shapes` (["upright", ...]),
## `colors` ({"body"|"trim"|"dark"|part name: Color or "#rrggbb"}), `materials` (the same keys:
## Material or res:// path), `hide` ([part names]) and `parts` ({part name: res:// .tscn, instanced
## under that part in its frame}). Cosmetic and local, never saved or sent.
func dress_arcade_cabinet(dress_id: String, row: Dictionary) -> bool:
	if not _namespaced(dress_id, "arcade dressing id"):
		return false
	var err := ArcadeDressing.register(dress_id, row, id)
	if not err.is_empty():
		return _fail("arcade dressing %s: %s" % [dress_id, err])
	var variants: Array = row.get("variants", [])
	_note("object", "arcade cabinet dressing (%s)" % ("every cabinet" if variants.is_empty()
		else ", ".join(PackedStringArray(variants))))
	_touch("arcade")
	return true


## Add a kind of arcade bay: which systems' boards it takes (ArcadeProfiles.bay_kinds). A cabinet or
## bay unit names it as its bay module's `bay_kind`. `romsets` false makes it a cabinet's own system
## (a laserdisc's, a Neo Geo's), true one more of the MAME/FinalBurn family, whose cores serve it.
func register_arcade_bay_kind(kind_id: String, label: String, systems: Array, romsets: bool = true) -> bool:
	if not _namespaced(kind_id, "arcade bay kind id"):
		return false
	if ArcadeProfiles.bay_kinds().has(kind_id):
		return _fail("arcade bay kind %s is already registered" % kind_id)
	if systems.is_empty():
		return _fail("arcade bay kind %s takes no system" % kind_id)
	ArcadeProfiles.register_bay_kind(kind_id, label, systems, romsets, id)
	_note("object", "%s arcade bay" % label)
	return true


## Add rows to a console's spawn card — its pads, leads and accessories.
##
## A mod controller is simply a scene rooted at RetroController; persistence
## already records and restores its scene path, and falls back to the generic pad
## when the mod is gone, with no help needed from here.
func add_peripherals(systemid: String, items: Array) -> bool:
	systemid = SystemIds.canonical(systemid)
	var err := SpawnCatalog.register_mod_peripherals(systemid, items, id)
	if not err.is_empty():
		return _fail("peripherals %s: %s" % [systemid, err])
	var objects: Array = _record.get("object", [])
	for item: Variant in items:
		_note("controller", str((item as Dictionary).get("label", "?")))
		# A row spawning one of this mod's menu-less objects names it: drop the object's bare id from the Mods page.
		var spawn := str((item as Dictionary).get("spawn", ""))
		if spawn.begins_with("mod:"):
			objects.erase(spawn.substr(4))
	if _record.has("object") and objects.is_empty():
		_record.erase("object")
	return true


## Add a coin a cabinet's coin slots take, beside the game's token, quarter and 100 yen: a row for it, with its designs,
## goes on every card with a coin slot (arcade, Atomiswave, NAOMI, NAOMI 2), and it works as theirs do: any coin slot takes
## it, the slot shows it going in, a cash box keeps it, a coin return gives it back.
##
## `kind` names the coin (no colon or space: "it_100_lire"). `row`:
##
##   label      the spawn menu's row ("100 Lire")
##   glb        its model: one file, or with variants one per design, %s standing for the variant's id
##              ("res://mods/<id>/model/it_100_lire_%s.glb"). Faces along +Y and -Y, centered, real size in metres.
##   diameter   metres (0.010 to 0.050)
##   thickness  metres (0.0005 to 0.006)
##   mass       kilograms (0.0005 to 0.05)
##   variants   optional [{id, label}], its designs; the hold menu picks one
##   default    optional, the variant a coin with none named is (the first when left out)
##   entry      optional, its coin entry unit's model (a GLB or scene): the lit entry a coin goes in by and the mechanism behind
##              it, as a coin door's slot takes it (ArcadeCoinEntry). Its frame: +Z out of the entry's face, X to the right of a
##              player facing it, the origin at the middle of the entry's back (where it seats on the door), real size in metres.
##              Left out, the coin's unit is the game's generic one, printed COIN. Either way a "Coin Entry" row is added.
##   entry_slit optional Vector3, the middle of the entry's slit on its face in that frame (the game's: -0.0086, 0, 0.0025)
##
## A coin whose mod is gone becomes the game's token where a saved cash box holds it, and its coin entry the token's.
func add_coin(kind: String, row: Dictionary) -> bool:
	var err := ArcadeCoins.register_mod_coin(kind, row, id)
	if not err.is_empty():
		return _fail("coin %s: %s" % [kind, err])
	var item := {"label": str(row["label"]), "spawn": ArcadeCoins.MOD_SPAWN_PREFIX + kind}
	if not (row.get("variants", []) as Array).is_empty():
		item["variants"] = (row["variants"] as Array).duplicate(true)
	var unit := {"label": ArcadeCoinEntry.label_for(kind), "spawn": ArcadeCoinEntry.SPAWN_PREFIX + kind}
	for card: String in ArcadeCoins.COIN_CARDS:
		err = SpawnCatalog.register_mod_peripherals(card, [item, unit], id)
		if not err.is_empty():
			return _fail("coin %s on %s: %s" % [kind, card, err])
	_note("coin", str(row["label"]))
	print("[Mods] %s added the coin %s (%d designs)" % [id, kind, (row.get("variants", []) as Array).size()])
	return true


## Add a design to one of the game's coins: `kind` "us_quarter", "jp_100yen" or "token" (a coin of your own is add_coin).
## `row`: `id` (no colon; saved, so permanent), `label`, `glb` (its model, one file: faces along +Y and -Y, centered, at the
## coin's real size, which stays the game's), optional `color` (its swatch). It is listed after the game's designs on the
## coin's spawn row, and is among those a bucket fills with and a slot deals at random. Without the mod, a saved coin in it
## comes out in its coin's default design (the token's own, for the token), and wears it again when the mod is back.
func add_coin_design(kind: String, row: Dictionary) -> bool:
	var err := ArcadeCoins.register_mod_design(kind, row, id)
	if not err.is_empty():
		return _fail("coin design %s on %s: %s" % [str(row.get("id", "?")), kind, err])
	SpawnCatalog.revision += 1
	_note("coin design", "%s (%s)" % [str(row.get("label", "")), kind])
	print("[Mods] %s added the design %s to the coin %s" % [id, str(row.get("id", "")), kind])
	return true


## Offer colors for a row this mod does not own: something of the game's that
## the mod only dresses (the N64 controller, the Wii Remote, a floor cushion), named
## by the spawn token its row has on the card or on a SPAWN tab ("n64_controller",
## "floor_cushion_square"). The row can then be held to pick one, as a
## console's row with `variants` can, and what it spawns is given the id picked
## before it enters the room: SystemModelRegistry.variant_of(node) reads it, in
## the hook that dresses the thing and after a load alike.
##
## `variants` is [{id, label, color}], the first the thing as it comes. Offers ADD:
## a row with colors of its own (the speakers) keeps them first, else the first mod's
## list does, and every other mod's entries after its first follow, so several mods
## can give one row designs. An id another mod already offered there is refused. Paint
## only the ids you listed, and leave the thing alone for any other. A row this mod
## ADDS lists them on its own item instead (add_peripherals); a coin's design is
## add_coin_design.
func offer_variants(spawn: String, variants: Array) -> bool:
	var err := SpawnCatalog.register_mod_row_variants(spawn, variants, id)
	if not err.is_empty():
		return _fail("variants %s: %s" % [spawn, err])
	_note("variants", "%s (%d)" % [spawn, variants.size()])
	return true


## offer_variants for one card's row alone, when its token is shared by rows that
## spawn different things: every console's "Memory Card" row spawns
## "memory_card", the card of that console's own family, so a PlayStation 2
## card's colors are offered with `systemid` "ps2" and appear on that page only.
func offer_variants_on(systemid: String, spawn: String, variants: Array) -> bool:
	var err := SpawnCatalog.register_mod_row_variants(spawn, variants, id, systemid)
	if not err.is_empty():
		return _fail("variants %s on %s: %s" % [spawn, systemid, err])
	_note("variants", "%s on %s (%d)" % [spawn, systemid, variants.size()])
	return true


# ── services ──────────────────────────────────────────────────────────────────

## A built-in display shader by name — "crt", "vcr", "static", "window",
## "gameboy_lcd", "vb_stereo", "phosphor_decay", "screen_pixel_aa".
##
## Only needed by a mod that wants one DELIBERATELY. A TV shell that returns null
## from screen_shader() already gets the stock CRT material.
func shader(shader_name: String) -> Shader:
	return ModShaders.get_shader(shader_name)


## Call `cb(node)` for every node of class `cls` added from now on — the way to
## decorate a RetroSystem, a RetroTV or any pickable without editing it.
func on_node_added(cls: StringName, cb: Callable) -> void:
	_touches_room = true
	_hooks.watch_nodes(id, cls, cb)
	_note("hook", "watches %s" % cls)


## on_node_added for a mod that DRESSES a shipped object -- hides its stand-in
## mesh and hangs a real shell on it -- which only one mod can do to one thing.
##
## `key` says which of that class's objects: a memory card's family
## ("playstation2"), a pad's systemid. The first mod to ask gets it (mods
## register in priority order) and `cb` is called for every node of `cls`, as
## with on_node_added; a later mod is told who has it, on its page in the Mods
## tab, and its callback is never connected. Returns whether this mod got it.
func dress(cls: StringName, key: String, cb: Callable) -> bool:
	_touches_room = true
	var holder := _hooks.claim_dress(id, cls, key)
	if not holder.is_empty():
		_warn("%s (%s) is already dressed by mod '%s'; this mod's is not used"
			% [cls, key, holder])
		return false
	_hooks.watch_nodes(id, cls, cb)
	_note("hook", "dresses %s (%s)" % [cls, key])
	return true


## Call `cb(scene_id)` once a room has finished restoring its saved contents —
## the right moment to add something to a finished room.
func on_scene_content_ready(cb: Callable) -> void:
	_touches_room = true
	var sm := _scene_manager()
	if sm == null:
		_warn("on_scene_content_ready: SceneManager is not available")
		return
	sm.scene_content_ready.connect(cb)
	# Kept, so withdraw() can take it back: a mod unloaded live (switched off,
	# removed, or updated) would otherwise go on being told about every room.
	_room_callbacks.append(cb)
	_note("hook", "waits for a room")


## The player's Jellyfin and Subsonic / Navidrome connections (ModMediaServers). A mod that must
## also run on an older RetroXR asks `api.has_method("media_servers")` first.
func media_servers() -> ModMediaServers:
	return ModMediaServers.new()


func _scene_manager() -> Node:
	var loop := Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("SceneManager") if loop != null else null


## The player's mains region (a MainsRegions id, such as "na", "uk" or "jp"):
## which wall outlets the room has, so an AC adapter can wear the plug that fits.
func mains_region() -> String:
	return MainsRegions.resolve(AppPrefs.mains_region)


## Call `cb(region: String)` whenever the player changes the mains region.
func on_mains_region_changed(cb: Callable) -> void:
	_touches_room = true
	var wrapper := func(region: String) -> void:
		cb.call(MainsRegions.resolve(region))
	AppPrefs.mains_region_changed.connect(wrapper)
	# Kept for withdraw(), as the room callbacks are.
	_mains_callbacks.append(wrapper)


## Offer a mains region of this mod's own on the OPTIONS dropdown, keyed and shaped
## like a MainsRegions.REGIONS entry. A shipped region of the same id is replaced.
func register_mains_region(region_id: String, spec: Dictionary) -> bool:
	var problem := Connectors.problem(region_id)
	if not problem.is_empty():
		return _fail("register_mains_region: " + problem)
	var entry := spec.duplicate(true)
	MainsRegions.extra[region_id] = entry
	_mains_regions[region_id] = entry
	_note("mains_regions", region_id)
	return true


# ── the menu ──────────────────────────────────────────────────────────────────

## Add a menu theme, for the player to pick under OPTIONS > General > Menu Theme.
##
## `spec` is {label, tokens}: `tokens` is what the theme changes, as three
## tables -- `colors`, `metrics`, `flags` (MenuThemeTokens lists every name) --
## and everything it leaves out is the game's default. A color is "#rrggbb",
## "#rrggbbaa" or [r, g, b(, a)]. `tokens_file` names a JSON file of the same
## in the mod's folder instead, which is the whole of a theme that has no code.
##
## It may bring files of its own (MenuThemeAssets): `fonts` {body, heading,
## icons}, `icons` {page id: picture} for the page buttons, a `background`
## picture with `background_opacity`, and `sounds` {hover, press, page, open,
## close} with `sound_volume_db`. One that will not load is gone without.
##
## A theme may also bring code: `shell`, a script that extends MenuShell and
## lays the menu's frame out itself, and `pages`, {page id: scene} to show a
## Control scene of its own in place of a built-in page ("about", "graphics" ...).
## A theme with either is guarded: if the menu does not come up with it once,
## the next menu is the default theme's.
func register_menu_theme(theme_id: String, spec: Dictionary) -> bool:
	if not _namespaced(theme_id, "menu theme id"):
		return false
	var row := spec.duplicate()
	var file := str(spec.get("tokens_file", ""))
	if not file.is_empty():
		if not file.begins_with("res://mods/%s/" % id) or not FileAccess.file_exists(file):
			return _fail("menu theme %s: tokens_file must be a file in res://mods/%s/" % [theme_id, id])
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
		if not (parsed is Dictionary):
			return _fail("menu theme %s: %s is not a JSON table" % [theme_id, file])
		row["tokens"] = parsed
	for key: String in ["shell"]:
		var path := str(row.get(key, ""))
		if not path.is_empty() and not path.begins_with("res://mods/%s/" % id):
			return _fail("menu theme %s: its %s must be in res://mods/%s/" % [theme_id, key, id])
	var pages: Variant = row.get("pages", {})
	if pages is Dictionary:
		for page_id: String in pages:
			if not str(pages[page_id]).begins_with("res://mods/%s/" % id):
				return _fail("menu theme %s: its page for '%s' must be in res://mods/%s/"
					% [theme_id, page_id, id])
	# Every file a theme names is one of the mod's own.
	var files: Dictionary = {"background": str(row.get("background", ""))}
	for table: String in ["fonts", "icons", "sounds"]:
		var named: Variant = row.get(table, {})
		if named is Dictionary:
			for key: String in named:
				files["%s.%s" % [table, key]] = str(named[key])
	for what: String in files:
		var path := str(files[what])
		if not path.is_empty() and not path.begins_with("res://mods/%s/" % id):
			return _fail("menu theme %s: its %s must be in res://mods/%s/" % [theme_id, what, id])
	var err := MenuThemeCatalog.register_mod_theme(theme_id, row, id)
	if not err.is_empty():
		return _fail("menu theme %s: %s" % [theme_id, err])
	# What it names that the game does not know is said, not refused: a theme
	# written for a newer build still loads on this one.
	var unknown := PackedStringArray()
	MenuThemeTokens.resolve(MenuThemeCatalog.tokens_of(theme_id), unknown)
	for line: String in unknown:
		_warn("menu theme %s: %s (ignored)" % [theme_id, line])
	_note("menu_theme", str(row.get("label", theme_id)))
	return true


## Add a page to the spawn menu: the mod's settings, or anything else.
##
## `spec` is {label, under, icon, scene | settings} (MenuPageCatalog). `under`
## is "" for a page of its own on the rail, or the page it is a tab of: "spawn",
## "scene", "net", "mods", "cores" or "options". The page is a Control `scene`
## of the mod's, or `settings`: rows the menu builds and keeps for it, each
## {type, key, label, default, hint}, read and written through settings().
func register_menu_page(page_id: String, spec: Dictionary) -> bool:
	if not _namespaced(page_id, "menu page id"):
		return false
	var scene := str(spec.get("scene", ""))
	if not scene.is_empty() and not scene.begins_with("res://mods/%s/" % id):
		return _fail("menu page %s: its scene must be in res://mods/%s/" % [page_id, id])
	var err := MenuPageCatalog.register_mod_page(page_id, spec, id)
	if not err.is_empty():
		return _fail("menu page %s: %s" % [page_id, err])
	var under := str(spec.get("under", ""))
	_note("menu_page", "%s (%s)" % [str(spec.get("label", page_id)),
		"its own page" if under.is_empty() else "under %s" % under])
	return true


## This mod's settings: named values kept between runs, shared with a page of
## `settings` rows registered above (ModSettings).
func settings() -> ModSettings:
	return ModSettings.for_mod(id)


## A writable folder of this mod's own, for settings. Use it with JsonStore.
func store() -> String:
	var dir := "user://mods/%s" % id
	DirAccess.make_dir_recursive_absolute(dir)
	return dir


func log_line(msg: String) -> void:
	print("[mod:%s] %s" % [id, msg])


# ── what this mod did ─────────────────────────────────────────────────────────

## kind -> Array[String], for the Mods page. Observed, not declared.
func contributions() -> Dictionary:
	return _record.duplicate(true)


## What a mod may add and still be nobody else's business in a session: how
## this player's menu looks and what pages it has.
const MENU_KINDS := ["menu_theme", "menu_page"]

## Set by anything that reaches into the room without leaving a contribution.
var _touches_room := false


## True for a mod that adds to the MENU and nothing else: every contribution is
## a menu theme or a menu page, and it asked for no hook and dressed nothing.
## Such a mod is left out of the netplay mod check (ModManager.fingerprint):
## two players whose menus look different are playing the same game. A mod that
## registered nothing at all is NOT one: what it does, it does unseen.
func menu_only() -> bool:
	if _record.is_empty() or _touches_room:
		return false
	for kind: String in _record:
		if not MENU_KINDS.has(kind):
			return false
	return true


func problems() -> PackedStringArray:
	# Socket lines are asked for, not stored: the lead that fits may come from a
	# mod that registers later, or be switched on later.
	var out := _problems.duplicate()
	out.append_array(SpawnCatalog.socket_problems_for(id))
	return out


## True when some contribution this mod tried to make was refused.
func failed() -> bool:
	return not _errors.is_empty()


func errors_text() -> String:
	return "; ".join(_errors)


## Take back everything this mod registered.
##
## The rollback the registries' own drop_mod docs describe — "only used when a
## mod fails part-way through register(), so a half-registered mod leaves
## nothing standing" — which until now nothing outside the tests called, so a
## mod that failed half way through kept the half that worked.
##
## Every table a mod can reach is named here rather than in mod_manager, so
## adding a register_* method and forgetting to make it withdrawable is one
## file's mistake instead of two.
func withdraw() -> void:
	var sm := _scene_manager()
	if sm != null:
		for cb: Callable in _room_callbacks:
			if sm.scene_content_ready.is_connected(cb):
				sm.scene_content_ready.disconnect(cb)
	_room_callbacks.clear()
	var unhooked := 0
	for wrapper: Callable in _mains_callbacks:
		if AppPrefs.mains_region_changed.is_connected(wrapper):
			AppPrefs.mains_region_changed.disconnect(wrapper)
			unhooked += 1
	_mains_callbacks.clear()
	var dropped := PackedStringArray()
	for region_id: String in _mains_regions:
		# A later mod that registered the same id owns it now: leave theirs.
		if MainsRegions.extra.has(region_id) 				and is_same(MainsRegions.extra[region_id], _mains_regions[region_id]):
			MainsRegions.extra.erase(region_id)
			dropped.append(region_id)
	_mains_regions.clear()
	if unhooked > 0 or not dropped.is_empty():
		print("[Mods] %s withdrew %d mains-region callback(s) and region(s) [%s]"
			% [id, unhooked, ", ".join(dropped)])
	SystemModelRegistry.drop_mod(id)
	SystemInfo.drop_mod(id)
	ConsolePadArt.drop_mod(id)
	MediaDimensions.drop_mod(id)
	ModCartShells.drop_mod(id)
	ModFigureModels.drop_mod(id)
	ExpansionCatalog.drop_mod(id)
	ArcadeBayShells.drop_mod(id)
	ScreenscraperSystems.drop_mod(id)
	CoreInfoDatabase.drop_mod(id)
	BiosBoot.drop_mod(id)
	ForcedCoreOptions.drop_mod(id)
	RoomCatalog.drop_mod(id)
	RoomLayouts.drop_mod(id)
	RoomFinishes.drop_mod(id)
	RoomOptionCatalog.drop_mod(id)
	SpawnCatalog.drop_mod(id)
	ScenePersistence.drop_mod_objects(id)
	RetroTV.drop_mod_shells(id)
	StandCatalog.drop_mod(id)
	PowerBrickCatalog.drop_mod(id)
	BatteryCell.drop_mod(id)
	ArcadeDressing.drop_mod(id)
	ArcadeCoins.drop_mod(id)
	ArcadeProfiles.drop_mod(id)
	MenuThemeCatalog.drop_mod(id)
	MenuPageCatalog.drop_mod(id)
	_hooks.drop_owner(id)
	for thing_id: String in touched_ids.keys():
		if touched_ids[thing_id] == id:
			touched_ids.erase(thing_id)


## "2 consoles, 1 room, 4 props" — the one-line summary on a mod's list row.
func summary() -> String:
	var parts := PackedStringArray()
	for kind: String in KINDS:
		var n: int = (_record.get(kind, []) as Array).size()
		if n > 0:
			parts.append("%d %s" % [n, _plural(kind, n)])
	return ", ".join(parts) if not parts.is_empty() else "nothing"


static func _plural(kind: String, n: int) -> String:
	var word: String = {
		"console": "console", "platform": "platform", "room": "room", "room_layout": "room layout",
		"object": "prop", "tv_shell": "TV cabinet", "controller": "peripheral",
		"media": "media format", "scraper": "scraper mapping", "hook": "hook",
		"menu_theme": "menu theme", "menu_page": "menu page",
		"room_finish": "room finish", "room_option": "room option",
	}.get(kind, kind)
	return word if n == 1 else word + "s"


func _note(kind: String, label: String) -> void:
	if not _record.has(kind):
		_record[kind] = []
	(_record[kind] as Array).append(label)


func _fail(msg: String) -> bool:
	_problems.append(msg)
	_errors.append(msg)
	push_warning("[mod:%s] %s" % [id, msg])
	return false


func _warn(msg: String) -> void:
	_problems.append(msg)
	push_warning("[mod:%s] %s" % [id, msg])


## A model row's `sockets`, if it lists any, must each be spelled as a connector
## can be. Which names they are is the mod's business -- see Connectors.
func _sockets_ok(row: Dictionary, what: String) -> bool:
	if row.has("av_connector"):
		return _fail("%s: av_connector is gone; list the console's sockets in `sockets`" % what)
	var listed: Variant = row.get("sockets", [])
	if not (listed is Array):
		return _fail("%s: sockets must be an array of connector names" % what)
	for socket: Variant in listed:
		var err := Connectors.problem(str(socket))
		if not err.is_empty():
			return _fail("%s: %s" % [what, err])
	return true


## A mod-introduced id must carry its own mod's prefix.
## A mod written before the systemids were renamed names its platform the old
## way ("super_nes"). It is a file the player chose and nobody here can rewrite,
## so every systemid a mod hands over is read through SystemIds. A model row's
## OWN id is not one and is left alone.
func _current_platform(row: Dictionary) -> Dictionary:
	if not row.has("platform"):
		return row
	var out := row.duplicate()
	var platform: Variant = row["platform"]
	if platform is Array:
		var ids: Array = []
		for p: Variant in platform:
			ids.append(SystemIds.canonical(str(p)))
		out["platform"] = ids
	else:
		out["platform"] = SystemIds.canonical(str(platform))
	return out


func _namespaced(value: String, what: String) -> bool:
	if value.begins_with(id + ":") and value.length() > id.length() + 1:
		return true
	_fail("%s '%s' must be named '%s:something'" % [what, value, id])
	return false
