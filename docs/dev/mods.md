# Mods — maintainer notes

Moved verbatim out of `CLAUDE.md` on 2026-09-18; `CLAUDE.md` keeps the summary and links here.

## Mods

A mod is ONE file — a `.zip` (recommended) or `.pck` resource pack — in
`<data root>/mods/`. It can add consoles, platforms, rooms, props, TV cabinets and
controllers, or replace something shipped. `docs/modding.md` is the author-facing
guide; this section is what a maintainer needs.

`Scripts/Mods/` holds the loader: `mod_manager.gd` (the `Mods` autoload, placed
before `AppPrefs`), `mod_manifest.gd`, `mod_pack_reader.gd`, `mod_api.gd`,
`retro_mod.gd`, `mod_hooks.gd`, `mod_shaders.gd`.

**A shipped script a pack names BY PATH is mod API: never move or rename it.** A pack's
`.tres`/`.tscn` carry `res://` paths, so a moved script breaks every installed pack that uses
it, and the suites cannot see it (they boot with no mods; a probe does). On 2026-11-20 the
installed packs named `Scripts/Data/cartridge_shell_palette.gd`, `cartridge_shell_preset.gd`
and `scene_persistence.gd` (each says so in its header). Before moving anything under
`res://Scripts/`, scan the packs in `RetroXR/mods/` and `<data root>/mods/` for the old path.

**The load order is the design.** A pack is opened, listed, its `mod.json` and
thumbnail read, and its inventory checked — all WITHOUT mounting — before anything
is loaded. That matters because `ProjectSettings.load_resource_pack` cannot be
undone: mounting to find out what a mod is would commit to every mod on disk.
Reading without mounting is also what lets the Mods page show a disabled mod's
name and art, which is when the player is deciding whether to trust it. A pack
that was never mounted can still be mounted later in the session (see "Applying
without a restart" below). One that IS mounted can be switched off, removed or
updated live too (2026-10-22) unless it replaces a shipped file -- its pack stays
mounted, unread, and the file move waits for the next launch.

**`ModPackReader` handles both containers.** Zip is `ZIPReader`. Pck parses the
pack directory and reads members at their recorded offsets — written against a
pack this engine actually produced, because **Godot 4.7 writes pck format 4**,
whose header differs from the 4.0-era format 2 (flags, then `file_base`, then a
`dir_offset` the directory must be SEEKED to; paths stored without the `res://`
prefix; offsets relative to `file_base` when the `REL_FILEBASE` flag is set). A
`.pck` storing `mod.json` compressed is refused rather than decompressed.

**The namespace rule is the enforcement.** Everything a pack ships must live under
`res://mods/<id>/`; anything else must be in the manifest's `claims`, or the pack
is refused. A mod claiming nothing is mounted with `replace_files` off and
provably cannot touch a shipped file. This is also what stops an author's stale
copy of `vr_hinge.gd` replacing the real one, and `project.binary` /
`global_script_class_cache.cfg` are refused even if claimed.

**Overlays, never edits.** The shipped `const` tables stay the base layer and each
gained a `static var` overlay merged by a small accessor: `SystemModelRegistry`
(plus `validate_row()`, extracted from `model_registry_probe` so probe and loader
share one definition), `SystemInfo`, `ConsolePadArt`, `MediaDimensions`,
`ScreenscraperSystems`, `SpawnCatalog`, `ScenePersistence.PLAIN_SCENES`,
`RetroTV._SHELL_SCENES`, `RoomCatalog`.

**Mod models are deliberately kept out of `ModelWarmer`'s boot work** and loaded
lazily on first spawn, so boot time is not a function of how many mods are
installed. (Since 2026-09-30 the boot warms no stand-ins at all; it still pre-loads the
bespoke shells' GLBs.) `stand_in_ids()` / `bespoke_ids()` / `shell_assets()` read `_ROWS`
directly for that reason — do not "fix" them to use `_table()`. A shipped row a mod
replaces IN PLACE (`override_mod_row`, the `xenu.*` console mods) is left out of
`bespoke_ids()` / `shell_assets()` too (`_warms_shipped`, 2026-12-02): the warm used to load
and hold its shipped GLB, which nothing ever draws, and draw the row, which is the MOD's
model (45-70 MiB of texture with the six console mods, performance.md "Memory census").

**`RoomCatalog`** (`Scripts/Data/catalogs/room_catalog.gd`) replaced four hand-synced tables
for one fact: `SceneManager.SCENE_PATHS` / `SCENE_TITLES` / `SLOT_ROOMS` and
`scene_view.gd`'s `ROOM_TITLES`. Those three consts are GONE, not shimmed.

**Room options and finishes (2026-12-25).** `register_room_options` and `register_room_finish` fill the overlays of
`RoomOptionCatalog` and `RoomFinishes`; `withdraw` drops both. A value whose mod is off stays in the slot and is not
applied (room-layouts.md, "Room Options").

**Several mods for one console (2026-10-06).** Two authors modelling the same
machine was always legal -- ids are namespaced, both rows are listed -- but three
things around it were not handled, and each has one home now:

- *Connectors (2026-10-17).* Every socket and plug has a `connector` set on the node
  in its scene (RcaPort/RcaPlug and their subclasses, PowerPort; controller plugs take
  their controller's via `Connectors.of`, `systemid` -> `Connectors.CONTROLLER_PORTS`).
  `Connectors` (Scripts/Objects/cables) holds what the game knows: labels, ALSO_FITS,
  the controller-port table, `ROOM` (connectors that fit nothing in particular) and
  `GAME_LEADS`. It is not a list of allowed names -- it was once (`ModConnectors.KNOWN`,
  refusing any other bare name), and a third author could not share a socket without
  a game release. Only spelling is checked.
- *The card reads objects, mods declare nothing to it.* `ConnectorScan` reads a mod
  object's scene FILE AS TEXT -- never `load()`, which pulls in everything the scene
  names: for the DualShock 2 that was its model and textures (200 ms) and its script
  compiled (46 ms), against 0.6 ms for the text. A node's script is followed by its
  `extends` line to the game class it ends at (never loading the mod's script); a text
  sub-scene is read, a model is not. It finds its root's role (`RetroController`,
  `LightGun`) and every `RcaPlug`'s connector, cached by path for the run (each FILE is read once too, however many leads are
  built of it). **They are read AHEAD, on a worker, once the packs are mounted** (`read_ahead`, from
  `load_data_root` and `apply_live`): every read out of a pack opens its .zip again, ~2 ms each on a
  Quest, and the first tile page did 60 of them. The engine's table of packs must not change while
  a thread reads through it, so **anything that mounts a pack calls `ConnectorScan.stop_reading()`
  first** (`mod_tests scan/`). A plug class
  that sets its connector in `_init` (LinkPlug) is asked by making one. Only a binary
  scene falls back to a load, and the mod packer never makes one. `items_for` offers
  a mod's pads and guns on the card of the console they are MADE FOR (the scan's
  `systemid`, `mod_objects_made_for`) and its leads on every card whose rows list their
  connector (`mod_objects_fitting`, ROOM connectors never matching). Fitting and listing
  are apart on purpose (2026-10-17): a pad plugs into every console that shares its port,
  but listing by fit put Genesis pads on the Master System's card and took its stand-in
  pad away. Each stand-in goes while nothing installed does its job: box while a mod row
  is on the card, pad/gun while one made for this console is installed, Composite Cable
  while no row wears `composite_plug` (a row with no `sockets` does), a `GAME_LEADS` lead
  while no mod lead fits its socket. This replaced
  `replaces_standin`, `av_connector` and the uncommitted `provides_lead`. Nothing a
  script sets at run time is seen: the rule for authors is "set it on the node". `ModApi.problems()` adds
  `SpawnCatalog.socket_problems_for` live (a socket nothing fits; a row whose `sockets`
  disagree with the built console, noted by `RetroSystem._check_listed_sockets`).
  `ModHooks._matches` also matches a node's `connector`, which is how a mod dresses a
  plug whose class went (N64AvPlug and the other name-only scripts were removed).
- *Dressing.* `ModApi.dress(cls, key, cb)` is `on_node_added` with a first-come
  claim held in `ModHooks._dressers`. The loser gets a problem line (not a failure)
  and no watcher.
- *The row's token (2026-10-13).* A console row is asked for as
  `model:<systemid>:<model_id>`, and a mod's model id has a colon of its own.
  `SpawnMenuController` split the token at EVERY colon, so `xenu.sfc:shvc001` arrived
  as `xenu.sfc`, matched no row, and `resolve` handed back the platform's first row.
  A mod's console therefore spawned right while it was the only console on its card
  (which is why nobody saw it) and wrong beside any other: the Super Famicom beside
  the Super NES, a second row from the same mod. `SpawnCatalog.model_of_token` is now
  the one reader, next to `spawn_token`, which writes it.
  `spawn_menu_tests --only=tokens`.

The spawn card marks the row `SystemModelRegistry.resolve("", platform)` would pick
with `default` whenever it offers more than one console. Which mod that is follows
from priority and load order; the mark is the only place a player can see it.
`mod_tests --only=standins`.

**A row's colors (2026-10-13).** A row on a spawn card may carry `variants`:
`[{id, label, color}]`, the first the thing as it comes. Such a row can be HELD, the
hold the cartridge rows already had, for a panel of swatches; pressed, it spawns the
first as before. The game paints nothing: what a color IS belongs to the mod. There
is one path and three ways onto it:

- *A mod's console row* lists them on the row it registers (`register_model`,
  `override_model`). `SystemModelRegistry.variants_error` is part of `validate_row`.
- *A row a mod adds* lists them on the item it passes to `add_peripherals`.
- *A game-owned row a mod only dresses* (the N64 controller, the Wii Remote) is
  offered them by its spawn token: `ModApi.offer_variants(spawn, variants)`, kept in
  `SpawnCatalog.register_mod_row_variants` and withdrawn with the mod.

The token is `model_as:<variant>:<systemid>:<model_id>` for a console and
`as:<variant>:<the row's own token>` for anything else. `SpawnCatalog.spawn_token`
writes both and `variant_of_token` / `plain_token` / `model_of_token` read them. The
first swatch asks with the plain token, so the thing as it comes is saved exactly as
it was before any of this.

What is spawned is told its color BEFORE it enters the room, which is what lets a
node-added hook read it. A console gets `RetroSystem.model_variant` and calls its
model's `apply_variant(id)` once, after the model is added; an expansion cover has
the same property. Everything else gets metadata, `SystemModelRegistry.VARIANT_KEY`
(`variant_of`, `set_variant_of`), set in `SpawnMenuController._place_spawned`.
`ScenePersistence.serialize_node` / `deserialize_object` (the underscore names still forward, for the packs' probes) wrap every kind and keep
`"model_variant"`, so no kind has a field of its own for it. An id the mod no longer
has, or a save loaded with the mod gone, is ignored.

A row marked `"unlisted": true` stays resolvable, for the saves that name it, and is
left off the card: how `xenu.gbc` retired the four rows it had before it had colors.

`spawn_menu_tests` (`_group_colors`), `system_tests` (`_test_model_variant`). Still
OWED: the panel and the translucent shells' filter gain on a headset.

**Cartridge shells from a mod (2026-10-06).** `ModApi.register_cart_shell` /
`ModCartShells` is `N64CartShell` and its siblings handed to a mod: bodies, an
optional palette, and a function from a ROM to `{body, preset}`. It is consulted
FIRST in the four places the shipped classes are named, and nowhere else:
`RetroCartridge.body_model_for` (static, so the warm before a spawn and the room
restore get the mod's GLB too), `MediaDimensions.cart_size(..., body_model)` /
`has_cart_size`, `CartridgeColor.get_palette`, and the hold menu
(`_has_spawn_options`, the Body row). A mod shell is never `demetal`led.
**What is painted is the mod's `tint` list**, not `EXTERIOR_PLASTIC`: the names are
the author's, so `CartridgeColor._source_of` asks `ModCartShells.is_tint` beside the
game's list (a union over every mod shell, not per system -- `_source_of` has no
system to ask about). No `tint` means no paint, no Shell section in the hold menu,
and a palette without it is refused: a picker that silently does nothing is what
this replaced.
`body_region` and `shell_preset` already were strings in the save, so a forced mod
body is saved with no new field; with the mod gone the id matches nothing and the
game's own choice returns. The function's answers are cached per ROM (it may open
the file, and a cartridge asks for its body on every drop) and it must be static,
for the reason every mod callback must. `cart_size` WITHOUT a body model still
answers from `CART_SIZES` where the game has a row, so a mod for a shipped system
moves no seat or bay constant. `mod_tests --only=cartshell`. The first real one is
`xenu.n64cart` in RetroXR-models (the branded N64 Game Pak, 2026-10-06): its
`n64cart_probe` mounts the pack, feeds it header-only ROMs and renders the result.
Still OWED: a cartridge mod for a system the game has NO body for, one whose bodies
differ in size, and any of it on a Quest -- that mod's bodies are 72 mesh nodes
each, against the shipped Quest tier's 9.

**What a body is offered is the body's own answer (2026-12-05).** The hold card asks per
chosen body, never per system: `SpawnMenuSpawnView._body_takes_color` (a non-empty
`ModCartShells.shell_finish` for the body's model, which is `{}` for a row with no `tint`)
shows or hides the whole Shell section, `_fill_shell_swatches` refills the swatches by
`palette_key`, and `ModCartShells.mixes(systemid, model)` (a row's `mix`, default true; false
needs a palette) shows or hides the Custom swatch and its mixer. A choice the new body does
not offer goes back to Auto. `mix` is the menu's rule only: a cartridge already carrying a
mixed color still wears it. One shell choice is still ONE color (`shell_preset` or
`shell_color` + `shell_flake`): a row cannot declare parts to color apart.
`mod_tests cartadd/`, `spawn_menu_tests hold/`.

**Mods can add cartridge bodies alongside the system default (2026-11-27).**
`ModApi.add_cart_bodies` passes a mod's row to `ModCartShells.add_bodies`, and any number
of mods can add rows for one system. The default bodies come from the game's shells, or
from the mod that holds the system. An added row claims a ROM when its `choose` returns
one of the row's bodies. The game ignores an answer that names another row's body, and a
ROM that no row claims keeps its default body.

`RetroCartridge.body_model_for` asks `ModCartShells.added_model` first. `added_model`
works through these cases in order.

1. The player forced an added body, and that body wins.
2. The Body row is on Auto, and the first added row that claims the ROM wins.
3. The player forced some other body, and `added_model` returns `""` without asking any
   row.

The Standard button sends `STANDARD_BODY` (`"standard"`). The Body row shows it when the
system has a single default body and mods have added others. It falls under case 3, and
after that `body_model_for` treats it as Auto.

`ModCartShells.palette_key` gives each added row's colours the key
`<mod id>@<systemid>`, and `CartridgeColor.get_palette` resolves that key. A row's palette
is therefore used only on that row's bodies. Tint names work differently. The game
matches them by material name on every cartridge, and a holding mod's tint names are
matched the same way. A default body with a material of the same name would be painted
too. The hold menu lists added bodies after the defaults and rebuilds the swatches when
the pick moves to a body with a different palette. The game does not run `demetal` on an
added body, and it does not add the extras that its shells put on a body. A PAL Super
Famicom cartridge's rear sticker is one of those extras. A holding mod's bodies are left
alone in the same way. Cases are in `mod_tests --only=cartadd`.

**The app downloads mods from mod.io, and from nowhere else** (reversed
2026-10-06; this paragraph used to say "no in-app browser, no download"). The old
objection was that the moment the app becomes the transport it owns what is inside
one. What changed is that the transport is now a host that scans uploads and that
the game's admin moderates, and the app's own vetting runs on every file before it
is installed. Netplay is unchanged: it still sends only a fingerprint
(`id@version`) in the `_register` handshake and rejects a mismatch rather than
shipping the pack to the peer — a pack handed from one player to another has been
through neither check.

**A refused joiner is told what to get (protocol 13, 2026-10-25).** Netplay predates
mod.io in the app, so a refusal used to be one sentence ("mods do not match: you are
missing …") and the player went hunting. Now the host sends the refused peer its
LIST (`_mods_refused`, `ModManager.session_detail()`: `{id, version, name, modio_id}`
per running mod, the mod.io id from `sources`) just before `_reject`, on the same
reliable channel -- the order is load-bearing: sent after, it never arrives, the
session already gone (`netplay_tests mods/` has the mutant). The joiner keeps it in
`NetworkManager.mod_refusal` (cleared by the next join; `sanitize_mod_list` bounds a
peer's word: 256 entries, every field coerced) and emits `mods_refused`.
- **`ModSessionPlan` decides, on the joiner** (pure; `netplay_tests mods/`): host list x
  `Mods.installed_detail()` x mod.io's current file versions. `get` (mod.io has the
  host's version, or a file stating none), `host_update` (mod.io is NEWER than the
  host: a download would still not match), `not_on_modio` (the host is newer than
  mod.io, or mod.io dropped it), `by_hand` (no mod.io id), `switch_on`, `switch_off`.
  The version check works because `modio_upload.py` uploads each file with its
  manifest's version.
- **The NET view's panel** (`net_view.gd` `_refill_mods_box`, under the status line)
  leads with `summary()` and the buttons, then `grouped()` sections of four names and
  "…and N more": a player with a large collection runs dozens of mods a host may not,
  and listing them first pushed every button off the page (measured with ~85 here).
  It redraws on `Mods.mods_changed`, so rows go as mods arrive and are switched.
- **Get is the MODS tab's own download** (`SpawnMenuModsView.fetch_for_session`, one
  `fetch_mods`, then `_download_fresh` for each whose mod.io version is the host's):
  scan, needs, review, landing OFF, applied from the MODS bar. `session_versions`
  asks mod.io the versions for the panel. **Both need mod.io consent**: without it
  the panel's button opens MODS on the terms instead, and nothing is sent.
- **Switch** uses `Mods.set_enabled` (cascading needs) and opens MODS for its bar,
  which knows whether the change needs a restart. The button names its direction
  ("Switch off 84"): switching off dozens of the player's mods is not a mistake to
  make by accident. **Join again** repeats the last join, by code or by IP.
- `NetworkManager.mods_override` stands in for the Mods autoload so `netplay_tests`,
  whose NetworkManagers share one process and one set of mods, can disagree.
- `RetroXR/DevTools/net/mods_refused_probe` (windowed) is the picture: a staged host
  list against the machine's REAL installed mods.
- Owed: a real two-machine refusal, a real Get through mod.io, a headset.

## The mod browser (MODS tab)

`Scripts/UI/spawn_menu/views/mods_view.gd`, over four services owned by the
**`Modio` autoload** (`Scripts/Net/modio/modio_service.gd`, declared after `Mods`;
`autoload_order_tests` holds that): `ModioClient` (`Scripts/Net/modio/`),
`ModDownloader` (`Scripts/Net/modio/`), `ModArtCache` (`Scripts/UI/spawn_menu/`)
and `ModReviews` (`Scripts/Mods/`). The menu only borrows them.

**They are an autoload because the menu leaves the tree on every room change.**
As children of `SpawnMenu2D` their `_exit_tree` fired there, and the downloader's
cancels every download. It matters twice over for the install hook: bound to the
menu's view, it died with the menu, and a download that finished afterwards fell
back to `Mods.install` — installed with no review. `ModReviews.stage` is the hook
now and lives as long as the downloader does. Three sub-tabs: **Browse** (mod.io's
catalogue as tiles), **Packs** (its collections, `mods_packs_page.gd`) and
**Installed** (what was Options > Mods, moved whole).

- **A page keeps its tiles, and only the page being looked at is drawn** (`ModTileKeeper`,
  2026-12-22). Every change used to throw all three pages away and make them again: with 50
  mods installed, one more was 146-329 ms of one frame on a desktop and half a second on a
  Quest, the menu closed or not. A page now says what it wants shown (`lay`), each tile with
  a SIGNATURE of everything it draws, and only a tile whose signature changed is made again.
  **So anything new a tile draws must go into its signature** (`_browse_want`, `_pack_want`,
  `_installed_sig`), or the tile goes on showing the old thing. A tile starts as an empty
  shell of its size and is filled when it comes within `MARGIN` of the view. A change to a
  page nobody can see marks it stale (`_page_changed`) and it is drawn when next shown
  (`_draw_stale`; the menu tells the page through `on_menu_shown` / `on_menu_hidden`).
  `mod_browser_tests keeper/`.
- **Tiles share a row** (`ModTileGrid`, `Scripts/UI/spawn_menu/mod_tile_grid.gd`, on all three
  pages, 2026-12-09): the tile's own width (`TILE_W`) still decides how many fit, so a wider
  menu fits more instead of stretching three, but the row's spare width is shared among
  them (never past `GROW` = 1.3x) and the picture keeps its 16:9. They were one fixed size
  in a centred HFlowContainer, which left a gutter either side at most panel widths. A tile
  is the theme's `Tile` button: where the mod stands is a pill on the picture's corner
  (`Badge`, `set_tile_badge`), a download is a bar along the picture's foot
  (`set_tile_progress`; the label and bar alone are written per percent), and the foot row
  holds one short line beside the tile's ONE control. A Browse tile's control is its own
  button (`_tile_action`, 48 px tall, drawn in the Nerd Font: Download or Update, Cancel
  while it comes down, Review once it waits); it goes through the same `_download` as the
  mod's page, and the tile is redrawn IN PLACE on every job event (`_refresh_tile`);
  `_rebuild_grid` would throw the page back to its top. An Installed tile's control is the
  mod's SWITCH (`TileSwitch`, the page's own `set_enabled`; none for a refused mod or one
  being removed). A control inside the tile takes the click before the tile does.
- **Filters are chips, and mod.io does the narrowing** (2026-12-09, `mod_browser_tests
  filters/`). Browse's Show row is All / Not installed / Installed / Updates (N), one at a
  time (`set_show`); its Tags row is mod.io's tag list, any number at once (`toggle_tag`).
  `browse_query` turns them into `ModioClient.list_mods_where`: Not installed is
  `id-not-in=<the installed mods' mod.io ids>`, Installed is `id-in=`, several tags are
  `tags-in=` (a mod under ANY of them; one tag stays `tags=`). All three were measured
  against the live API (86 mods: `id-in` of 3 gave 3, `id-not-in` 83; Console 52 +
  Controller 5 = `tags-in` 57). **Never hide tiles from a page to filter it**: the page
  comes up short or empty and "Page N of M" lies. The one local filter, "No other mods
  needed", says how many it hid on the status line for that reason. Updates is
  `fetch_mods` of every installed mod (one request, no paging) kept where
  `browse_state` is `"update"`, with the search and tags applied here (`_matches_here`).
  A filter on the installed mods with none of mod.io's installed asks NOTHING
  (`browse_query` returns `{}`). The status line names what is shown ("12 mods, not
  installed, tagged Console or TV"). A failed listing keeps the tiles that were there and
  shows the reason with a Try again button (`_fetch_failed`); while the first page is on
  its way the grid holds blank tiles (`_show_waiting_tiles`).
- **One update check a session** (`_check_updates`, from `ensure_fetched` after consent, and
  again on Refresh): `fetch_mods` of the installed mod.io ids, kept in `_latest` (mod.io id ->
  its mod as last told, also filled by every listing). `updates_known()` / `update_for(rec)`
  read it, which is what the two Updates chips count, what marks an Installed tile "Update
  available" and what gives an installed mod's page its Update button with the file's
  changelog. Nothing is downloaded by it; withdrawing consent clears it.
- **The Installed page has a search box and its own Show chips** (All / On / Off / Updates /
  Problems, each with its count over EVERY mod, `installed_matches`, `has_problem`). The
  bar is built once and only `_installed_body` is redrawn (`_fill_installed_body`): a
  search box rebuilt per keystroke loses its caret. Two mods replacing one shipped file
  are said at the top of the list (`ModCollectionPlan.conflicts(installed_claims())`).
- **A mod's page shows what its author wrote**: `parse_mod` keeps `description`
  (`description_plaintext`), `images` (`media.images`, thumb + the 1280 copy) and
  `changelog` (`modfile.changelog`), all in the LISTING's reply, so no request is made for
  them. The page folds a long description behind Show more, shows the pictures as a strip
  (a press puts one in the big frame), "What changed in <version>", the update date, the
  mods it needs BY NAME with where each stands (`_fill_needs`: one `list_dependencies` per
  mod a session, only for a mod that says it needs something), and its tags as chips that
  go back to the catalogue narrowed to that tag (`show_tag`). The head is a flow: on a
  narrow panel the facts go under the picture.
- **Compact view** (the Compact chip on each page, `AppPrefs.mods_compact`, one setting for
  all three): `_make_tile` hands over to `_make_row`, a 76 px row with the picture small at
  its left, and every `ModTileGrid` is reshaped (`set_shape`, `ROW_W` 400 stretched up to
  `ROW_GROW`, so two share an 1100 px panel). A row's parts keep a picture tile's names
  (`Badge`, `State`, `Progress`, `Foot`), so `set_tile_badge` and the in-place redraw do
  not care which it is. A suite's view never reads the pref (`create(null)`).
- **Installed is grouped by pack to begin with** (the Group by pack chip,
  `AppPrefs.mods_group_packs`): a pack that carries mods is one full-width row with ITS
  switch (members follow their pack's, `ModManager.switch_of`) and an "N mods" button that
  opens the list of what it carries (`_pack_group`, `_open_groups`); mods that are no pack
  follow in the usual grid. A search that names a carried mod brings its pack up, opened on
  the mods it named (`member_hits`, `installed_shows`). Off, it is the one grid it was.
- **The apply bar counts a long plan** (`live_summary(plan, BAR_NAMES)`): a pack's mods are
  the pack, named once (`_top_names`), and past three names it reads "Load 9 mods (A, B, C
  and 6 more)", with Show all beside Apply now. Spelled out mod by mod, 45 packs' parts
  took the top third of the panel. `bar_plan_override` is the probe's seam for it.
- **The tab draws from the menu's theme** (`mod_browser_tests look/` reads the three
  files and fails on `add_theme_stylebox_override` or a `Color(` literal): primary and
  danger buttons are `PrimaryButton` / `DangerButton`, tiles `Tile`, the picture frame
  `ArtFrame`, the pill `Badge`, the amber is `MenuStyle.COLOR_WARN`. It used to set a
  "normal" box by hand on eleven buttons, which no theme could reach and which left their
  hover and pressed states the default button's.
- **Update all** (Browse, on the status line under the toolbar, `update_all`): every installed mod with a mod.io
  source (`modio_installed`: not already staged, coming down or waiting for review) is
  asked about in ONE request (`ModioClient.fetch_mods`, `id-in`, 100 a page; a listing
  fetched that moment carries download addresses as fresh as `fetch_mod`'s -- one
  `fetch_mod` per mod made the first download wait a round trip per mod), and each
  whose file differs
  (`browse_state` == `"update"`) goes through `_download_fresh` -- the scan, what it
  needs, the queue -- and still waits for its own review. `browse_state` takes the
  loader to ask, so `mod_browser_tests tiles/` runs it against a scratch one.
- **Install all** (beside Update all, shown only while something waits: "Install all
  (N)") installs every download parked for its review that is ready and answered for
  by no one else (`installable_reviews`: not a pack's member, not another mod's need,
  nothing it needs still coming down), each through `_install_reviewed` -- the review's
  own Install, lifted out. They land as a download always does, OFF unless the mod was
  already on, so the switch under Installed is still the player's consent; the single
  review stays the place to read what a mod claims. `mod_browser_tests installall/`.
- **The apply bar is on all three pages** (`_fill_banner` fills `_installed_banner`,
  `_browse_banner` and `_packs_banner` from one plan): a mod installed from the browser can
  be loaded where it was installed. A download lands OFF and an off mod is not in
  `apply_plan`, so the bar ALSO lists the mods installed this session that are still off
  (`switched_off_new`, from `_just_installed`, which `finish_review` fills for NEW mods
  only -- an update keeps the player's switch) with **Enable and apply now** (switch them
  on, then the bar's own Apply) and **Leave off**. Before this the player had to find
  each one under Installed and switch it on before there was anything to apply. Install
  toasts take their next step from the same plan (`next_step`), so they cannot disagree
  with the bar (a running mod's update said "apply" where the bar said Restart now).
- **A parked download is answered by whoever asked for it** (`_review_from_tile`): a
  pack's member in the pack's review, what a mod needs in that mod's. Its tile's Review
  (and its page's Review and install) used to open its OWN review, and answering it
  there pulled it out from under the pack: `_confirm` then read a review that was gone,
  died mid-install with `hold_changes` still held, and nothing was saved or redrawn for
  the rest of the session. `_confirm` and `_fill_review` also skip a member whose review
  is gone.
- **`_needed_for` is dependency -> EVERY mod that needs it.** It held the last one only,
  so when two downloads needed the same mod the first was never told it arrived (its
  Install stuck on "Downloading what it needs…", left out of Install all, its parked
  review holding off Restart now). `_drop_needs` cancels a dependency only when no mod
  still needs it, and quietly (`_quiet_cancel`: one toast for the mod, not one each).
- **Withdrawing consent drops what was in flight** (`_consent_serial`): a press's
  `fetch_mod`, `fetch_needs` and Update all's answer that land after it are ignored even if
  the player has agreed again by then; `_enqueue` and a pack's `_install_mods` refuse
  without consent; a download that finishes after it is discarded, not parked behind the
  terms gate. `_withdraw` also clears the need bookkeeping and redraws both buttons. A
  terms change says what it discarded (a toast), where it used to be silent.
- **An update keeps who wanted the mod**: a single install of a mod that is HERE goes
  through `ModCollectionPlan.source_after_update` (only the file changes), not
  `source_after_single`, which marked a pack's mod as wanted on its own so removing the
  pack left it behind. A member a pack skipped because it was already coming down is
  recorded as the pack's once both have landed (`_pending_tags`, `tag_pending`).
- `busy_reason` says where the waiting downloads are asked about (`review_place`:
  Browse, Packs, or both). `mod_browser_tests holes/` (20 cases, three mutation-checked).
- **Second review (2026-10-22, `mod_browser_tests holes2/`):**
  - Every download of a mod lands at the SAME path (`incoming/modio-<id>.zip`), so a second
    one while the first waits must not `discard` the first's file: that was the file just
    vetted (`ModReviews.stage` only forgets the old entry when the paths match), and a
    mod waiting for its review is never fetched again (`_download_fresh`).
  - **Enable and apply never restarts unannounced**: when switching on needs a restart (a
    shipped file replaced, or another change waiting) it stops at the bar's Restart now;
    a mod that cannot run (a need missing) is toasted with `dependency_problem`.
  - A mod whose removal is staged is not updated (`modio_installed`) and its tile treats
    it as gone: installing it again silently cancelled the removal.
  - A dependency that fails or is cancelled drops its OWN needs (`_drop_needs`), and a
    dependency with nobody left to answer for it is reviewed on its own, never stranded
    under a gone owner holding off Restart now.
  - A quiet cancel is spent by the next start or finish of that key (cancel only stops
    a transfer still running; one that landed anyway is discarded).
  - `drop_tags_for` forgets a pack's claim on a member whose own download failed or was
    discarded; a pack with nothing to confirm settles its tags in `_finish_batch`.
  - `_rebuild_grid(true)` keeps the scroll for a change made in place (an install);
    `scroll/` checks it with the view laid out in the tree (headless lays out, it only
    does not draw), a new page of results still starting at the top.
  - **`ModManager._swap_in`**: a container being replaced is moved ASIDE (`.old`) and
    deleted only once the new file is in; a failed move puts it back. `_apply_pending`
    keeps an op it could not make (and its staged file, which the sweep skips) for the
    next launch; `_recover_aside` puts back a `.old` a crash left with nothing in its
    place. Both moves used to delete the old file first.
  - `room_ready_override` (tests): a suite has no room, so "applied" and "blocked" looked
    the same.
- **mod.io game 14432**, `https://g-14432.modapi.io/v1`, REST from GDScript. The
  only maintained Godot plugin is a desktop-only Rust extension with no Android
  build. mod.io's C++ SDK is not used: it builds for Android only through CMake
  and JNI, and would be an eighth GDExtension.
- **API key only.** mod.io's docs describe a game key as "limited to read-only GET
  requests, due to the limited security it offers", sent by the client in the
  query string — so it is a constant in `modio_client.gd`, not a secret. No login
  means no subscribing, rating or commenting; those need OAuth and are not built.
  Nor is a mod's rating shown (2026-12-18): `parse_mod` drops mod.io's rating text.
- **Consent comes before everything.** mod.io's game terms ask for the player's
  agreement to its Terms and Privacy Policy "before using any mod.io
  functionality, such as on startup, or before launching any UGC browsers"
  (docs.mod.io/terms), which covers anonymous browsing. Browse and Packs show
  mod.io's own text, buttons and links (`GET /authenticate/terms`, the one request
  allowed first) and nothing else until it is accepted. **The gate is in
  `ModioClient._fetch_json`**, not in the page, so a page that forgets to ask
  cannot send a request. `ModioConsent` keeps the answer in
  `user://modio_consent.json` with the text's MD5; once a session the terms are
  re-read and changed wording asks again. Withdrawing (the button under Browse)
  cancels downloads, discards what was waiting, and clears both pages. Installed
  never asks. mod.io's text says an account "will be created for you"; that is
  their wording for the sign-in case, so the gate adds that RetroXR signs nobody in.
- **`X-Modio-Platform` is sent** (`windows`/`linux`/`mac`, and `oculus` on a Quest).
  The game has no platforms configured, so it changes nothing yet (measured
  2026-10-06: same reply with and without). Whether a sideloaded build may claim
  `oculus` is unanswered; `android` is the fallback.
- **The tag filter is mod.io's own list** (`GET /games/<id>/tags`, flattened; one
  group, "Object", when this was written).
- **What mod.io's game terms require is on the page**: its name beside the
  catalogue, and a Report button on every mod (it opens
  `https://mod.io/report/mods/<id>/widget`, which takes a report without a login).
  Remove neither.
- **Nothing reaches mod.io until the tab is first opened** (`ensure_fetched`).
- **Every exchange with mod.io is logged**: `[ModioClient]` for each API GET (sent,
  OK with bytes/rows/ms, failed with result/code/retry-after and the first 300 bytes
  of mod.io's error body, or not sent because the terms are not agreed),
  `[ModDownloader]` for each download hop, redirect, response, retry and outcome,
  `[ModioConsent]` for agree/withdraw/terms changed, `[ModArtCache]` for failed
  images only. The API key is logged as `api_key=…` (`ModioClient.loggable`) and a
  download's signed query string as `?…` (`ModDownloader._loggable`): a signature
  is a credential while it lives. On a Quest: `adb logcat -s godot:* | grep Modio`.
- **A download address is asked for again at the press** (`fetch_mod`), never taken
  from the listing: mod.io signs each one and lets it expire.
- **The redirect is followed on the GET**, not probed with a HEAD as
  `FirmwareInstaller` does for GitHub: a CDN signature made for a GET need not
  answer a HEAD. `RommHttp.download_to_file` returns the response headers on an
  HTTP error for this.
- **Uploads are zip only.** mod.io stores a zip; the app fetches it into
  `mods/.incoming/` and installs it as `mods/<id>.zip`, as-is. A `.pck` is still
  fine dropped in by hand.

### What a download has to get through

Three checks, in this order, and then the player. **What a pack may CARRY is
mod.io's to police** (2026-11-17): the game's old `ModContentPolicy` refused any
file whose extension some core loads, which also refused files that only shared
an extension with a ROM format.

1. **mod.io's scan.** `ModioClient.scan_problem`: only `virus_status == 1` with
   `virus_positive == 0` is fetched, asked of the FRESH reply at the press. A file
   never scanned is refused with the rest — it is the one check the game cannot
   make itself — and its tile reads "Being scanned by mod.io".
2. **mod.io's MD5**, in the downloader.
3. **The loader's own vetting** (`inspect`).
4. **The review.** The downloader's install hook is `ModReviews.stage`, so a
   vetted file is parked, not installed. The review shows the full-access
   warning, what the mod **Replaces**, any file two mods both replace, and an
   "Enable" switch that starts OFF (applied from Installed). Discard deletes the file.
   **A download nobody answered for is deleted at the next launch**
   (`_sweep_incoming`, after `_apply_pending`); a `.part` is kept so it can resume.

**Step 3 runs on the DOWNLOADER'S thread** (2026-11-10). On the main thread,
each finished download was a visible hitch, one per member of a pack: opening the
pack, listing it, decoding its thumbnail and, for a bundle, inflating and writing
every build. `ModManager.vet_file` is static and touches no loader state; it returns
the thumbnail as `thumbnail_image`, and `with_texture()` makes the texture on the
main thread. The answer goes to a three-argument hook (`stage`/`install`) with
`staged`, the download it was asked of. A bundle's `path` is the extracted build,
so `install()` accepts an answer that names the file either way. A two-argument
hook still vets for itself. `[Mods] Vetted <file> in N ms` logs the cost.
`mod_browser_tests offthread/` (mutation-tested: with the worker vet off, 4 cases fail).

**Room is checked before the first byte** (`ModDownloader.space_problem`): twice
the file plus 16 MiB, less what a partial already holds — twice because a bundle
is opened beside the download before the download is deleted. A size mod.io did
not state, or a volume that reports 0 free, is not refused: unknown is not full.
`get_space_left` on a Quest's `/sdcard` path is UNMEASURED.

**A bundle is one upload holding a build per platform** (`ModManager._unwrap`,
through `vet`). mod.io stores one zip per mod; a zip with no manifest of its own
and containers at its top level is opened, each is inspected, and the one that
runs here is what gets reviewed and installed — which is also how a `.pck`, which
mod.io will not take bare, travels. None that fits is refused with each build's
reason; MORE than one that fits is refused too, rather than picked by a rule the
author cannot see. Only the top level is searched. `vet()` returns `path`, the
pack to install, and every caller must use it and not the download's own name.

**A failed request used to raise instead of reporting.** The error path handed a
bare `[]` to a callback typed `Array[Dictionary]`, which Godot refuses outright, so
the page never saw the error. `_no_rows()` is typed for that reason.

### Packs — mod.io collections

A pack is a mod.io **collection**; "pack" is the menu's word and `collection` the
code's, because a pack is also the `.zip`/`.pck` container. The endpoints answer
with only the game key (measured 2026-10-06, on an empty catalogue):
`/games/<id>/collections` and `/collections/<cid>/mods`.

- `ModCollectionPlan` is pure and holds every decision: what to fetch, what is
  already here, what is skipped and why, which shipped files two mods both replace,
  and what removing a pack removes.
- **Installing** fetches each member exactly as a single mod is fetched, then asks
  ONE question for the lot (`SpawnMenuModsPacksPage._fill_review`): each member's
  Replaces, conflicts between members and with installed mods, what was skipped,
  and "Enable all", OFF. A member that fails is skipped; the rest
  carry on.
- **Packs QUEUE** (2026-10-21; it used to refuse with "Another pack is being
  installed."). The page keeps `_batches` in the order Install was pressed and
  hands every member to `ModDownloader` at once, which already fetches one file at
  a time; a member another queued pack is already bringing is skipped ("comes with
  X, queued before it"). Each pack's question opens in turn: a pack that finishes
  while another's is on screen waits `ready` (its page offers Review and install),
  and answering one opens the next (`_after_review`). A queued pack has Remove from
  queue, a started one Cancel; one cancelled part way still offers what came down.
  One toast per pack (`mods:pack:<id>`). `mod_browser_tests packqueue/` drives the
  page with a stub downloader.
- **A mod's `source` records who wants it**: `collections` (pack ids) and
  `individual`. A mod that was here before a pack named it is the player's own.
  **Removing a pack removes only what it alone brought** (`plan_remove`).
- Ids come back from `mods.json` as FLOATS; `collections_of` reads them as ints.
- A collection's members are capped at 500 (`MEMBER_PAGES_MAX`); mod.io's own
  count is shown when a pack is cut short.
- **There is no Subscribe.** That needs a login.

### Dependencies (2026-10-17)

`mod.json` `dependencies`: `["id"]` or `["id>=x.y.z"]` (`ModManifest.parse_dependency`,
`version_at_least` compares number by number). A malformed entry or a mod naming
itself refuses the manifest.

- **`ModManager.dependency_problem(rec)`** is the one rule: every dependency
  installed, not refused, new enough, switched on, not mounted-and-failed, and
  able to run itself (recursive; a cycle answers "needs X, which needs it in
  turn"). Asked at boot before each mount (`_load_enabled`), by `apply_live`
  before each mount, and after every install, removal, rescan and switch
  (`_refresh_dependencies`).
- **A blocked mod is never mounted**: FAILED with `blocked_by_dependency`, unmounted,
  so the mark comes off by itself when the dependency arrives (it goes back to
  PENDING). `_status_for` stays static; the refresh is what knows the others.
- **Load order is priority-then-id with each mod's dependencies placed just ahead of
  it** (`_in_load_order`, a DFS). `apply_plan` keeps a mod out of `live` unless every
  dependency is loaded or `live` too (a dependency that needs a restart holds back
  what needs it).
- **Switches cascade** (`set_enabled`): on takes `switched_on_with` (everything it
  needs, installed and off), off takes `switched_off_with` (everything on that needs
  it, through `needed_by(id, true)`). The Installed page shows both beside the
  switch, one line per dependency (`SpawnMenuModsView.dependency_lines`, orange only
  where that mod stands in the way), and "Needed by".
- **mod.io**: `parse_mod` reads the Mod Object's `dependencies` boolean;
  `ModioClient.list_dependencies` is `/mods/<id>/dependencies?recursive=true`, whose
  rows are full Mod Objects (fresh download addresses, scan state). The game
  downloads from mod.io's list, not the manifest's. A single download that needs
  others fetches the missing ones with it (`_fetch_with_needs`), answers for them in
  its own review (`_with_needs`, `_needed_for`), holds Install until the last is in,
  installs them first, and Discard throws them away (not ones that were already on
  their way on their own, `adopted`). A pack adds its members' needs as members
  (`ModCollectionPlan.with_needs`). Not tested headless: `mods_view_probe`'s
  detail_needs / review_needs / review_needs_ready are the pictures.
- **The game's mod.io settings must allow dependencies** (the game's Dependency
  option, `Dependency_Enum`: 0 disallows them, so a mod page cannot list any).
  It was 0 until 2026-10-17, then set to **2, allowed with opt-out** (a mod is
  offered as a dependency unless its author opts out), read back the same day with
  `GET /games/14432` on the game's own `g-14432.modapi.io` domain (`api.mod.io` now
  answers 404 "deprecated"). With 0 no mod page could list one, the MODS tab saw
  none, and a GunCon 2 downloaded alone arrived "Needs another mod".
- Measured end to end with the real packs: RetroXR-models'
  `mods/probes/usba_deps_probe` (the GunCon 2 alone is never mounted and names
  `xenu.usba`; with the plug, one switch takes both, Apply mounts the plug then the
  gun, and the spawned gun's plug is the plug mod's model; since 2026-11-14 the plug is
  the game's own and the GunCon 2, 0.7.0, depends on nothing, so the probe tells the old
  packs' story). `mod_browser_tests`
  `depends/` and the dependency cases in `apply/` and `catalogue/`/`download/` are
  the suite.

### Install, update, remove — `ModManager`

**A test suite boots with no mods** (`_is_test_run()`: a `res://Tests/` scene on the
command line). The state is read but nothing pending is applied and nothing is
discovered or mounted. `mod_browser_tests` never used the autoload — it builds its own
managers with `mods_root_override` / `state_path_override` — so it is unaffected.
A probe (Tools/) keeps the player's mods, except with `-- --no-mods` (2026-10-31), for a probe that must show the
stock game: the base audio cassette, which a mod dressing it would otherwise hide.

**The game's own dressing steps aside for a mod's (2026-10-31).** `ModManager.dresser_of(cls, key)` (and
`ModHooks.dresser_of`) say which mod holds a `ModApi.dress` claim. AudioCassette wears the base game's Compact
Cassette (`CompactCassette`, named `Shell`) in `_ready` only while no mod holds `AudioCassette/shell` AND no `Shell`
is on it already: a mod's hook runs as the node enters the tree, before `_ready`, so the mod's shell is always first
and a tape is never dressed twice (`xenu.cassette` claims it and checks `has_node("Shell")` itself).
`audio_cassette_tests mod/` covers a claim, a claiming hook and a hook with no claim.

**A mod's shell still takes the album's pictures (2026-11-08).** A cassette's pictures (`cover` / `back`) go on
whatever `LabelA` / `LabelB` meshes the `Shell` carries, the game's or a mod's (`AudioCassette._lay_art` through
`CompactCassette.paint_label`): xenu.cassette wears the same RETRO XR model, so its labels fill with the picture and
keep the window cut out. Before, a mod's shell fell through to the old stand-in box's quads (80 x 30 mm, solid, 12 mm
up), which shrank the picture and hid the reels. Only a cassette with no shell labels at all still gets the quads.
A mod that colours its labels (`wear_paper`) does it as it dresses, before the pictures load, so the two never fight.
`audio_cassette_tests art/`.

`install(staged, source)`, `vet(path)`, `remove(id)`, `inspect(path)`,
`remove_unreadable(path)`, `source(id)`, `set_source(id, source)`,
`find_by_source(key, value)`, and the `mods_changed` signal. There was no such API
before; the loader only ever read.

- **`install` is the boot's own vetting on one file** (`inspect`: reader, manifest,
  inventory, platform). A pack that would be refused at the next launch is refused
  now, with the same sentence, deleted, and never reaches the mods root.
- **A download lands DISABLED** unless that id was already enabled. Fetching is not
  consent; the switch is, and its page shows what the mod claims.
- **One container per id.** The new file is `<id>.zip`, and whatever held that id
  before goes — a hand-installed `My Cool Mod v1.zip`, or both halves of a double
  install — because two files with one id refuse both at the next boot.
- **A MOUNTED pack is not touched in-session.** The engine keeps a mounted container
  open until exit (Windows refuses the delete; elsewhere the old copy would go on
  being read). The update is parked in `mods/.incoming/`, the move recorded in
  `user://mods.json` (`pending`), and `_apply_pending` makes it at the next launch
  before discovery. The record keeps describing what is mounted, so the netplay
  fingerprint stays true for the session; `update_staged` / `removal_staged` carry
  what is waiting. `ModRecord.mounted` is the flag — true for FAILED as well as
  LOADED.
- **`pending` is read from a JSON file**, so every name in it is reduced to its last
  component and must be a `.zip`/`.pck`: it cannot reach outside the mods root.
- `user://mods.json` also holds `sources` (`{modio_id, file_id, profile_url}` per
  mod id), which is how a Browse tile knows it is installed and whether mod.io now
  offers a different file.

### Applying without a restart (2026-10-14)

**2026-10-22: off, removed, updated and shipped-resource mods go live too.** A
mounted pack still cannot be unmounted, but every way a mod changes the game goes
through `ModApi` and `withdraw()` takes all of it back (the tables, `ArcadeDressing` and `ArcadeProfiles`' bay kinds among them, the node
hooks, and now its `on_scene_content_ready` connections, which it used to leave
connected). So `apply_plan()` returns `unload` and `update` beside `live`:

- **unload** -- a running mod switched off or removed that replaces no shipped file:
  `_unload_live` withdraws it and marks the record `unloaded` (mounted, nothing of it
  read). `_status_for` reads that as DISABLED, or PENDING once switched on again --
  and then it registers again live from the pack still mounted. A removal's file
  still goes at the next launch; its op is marked `live` and asks for no restart.
  `fingerprint()` drops it at once (it keys on `loaded`).
- **update** -- a running mod whose update is parked, neither copy replacing a
  shipped file (`install` marks the op `live_ok`): `_update_live` mounts the new
  copy OVER the old (a later `load_resource_pack` with `replace_files` wins for the
  same paths), withdraws the old registrations, brings what of the mod is cached up
  to date (`_refresh_cached`: resources by `CACHE_MODE_REPLACE`, which the engine
  applies IN PLACE through `Resource::copy_from`; scripts by setting `source_code`
  from the newly mounted file and `reload()`, because `copy_from` does not carry a
  script's source), and registers the new entry script loaded past the cache
  (`CACHE_MODE_IGNORE_DEEP`). A script that cannot be reloaded -- the engine refuses
  while instances of it live -- marks the op `live_failed`, says so on the record,
  and the update waits for Restart now. **Applied in place, a mesh or a scene is the SAME
  object with other contents**, so whatever is remembered under it goes stale without a word:
  `_refresh_cached` ends by dropping `MeshArraysCache` (its bounds, points and shared
  shapes), `ConnectorScan`, `SpawnAssets`' and `PcmClip`'s answers. A new cache keyed by a
  resource or a path a mod can replace is dropped there too, and NOT in `_mount_container`:
  a boot mounts the packs one by one, and clearing at each made the first tile page read
  every scene again (`mod_browser_tests live/`).
- **update, a pack** (2026-12-16; packs always waited for a restart before, though
  switching one off and on again was already live): the same mount, once, with every
  member withdrawn first. `_swap_members` keeps the record of a member still carried
  (the pages hold it) with its new manifest, seats a member new to the pack, and drops
  one it no longer carries; then the pack and each member switched on register in
  load order (`_block_if_needed` first). The install op records the new copy's
  `members`, and `_pack_swaps_live` lets it go live only when every member old or new
  is this pack's alone (not in `_spares`, not installed on its own: which copy runs is
  settled at a launch) and nothing outside the pack still loaded needs a member it
  drops. A pack op saved before `members` was recorded waits for a restart.
  `mod_browser_tests apply/` updates a three-member pack (two updated, one dropped,
  one added), then a third version with a member's helper script held by an object
  (`live_failed`, its reason names the script).
- **live** now also takes a NEW mod that replaces shipped files, as long as none of
  them is a script (`_claims_live_ok`): after its `replace_files` mount each claim
  already in the cache is updated in place, so what the game already holds becomes
  the mod's.
- Still a restart: switching off, removing or updating a mod that replaces shipped
  files (its replacements stay mounted and the originals cannot be re-read), a
  script claim, a mounted mod that failed, a mod staying loaded that needs one
  going out, an update `live_failed`, and a pack's update that `_pack_swaps_live`
  refuses (a member shared with another pack or installed alone, a dropped member
  still needed).

The bar says what Apply now will do (`SpawnMenuModsView.live_summary`: "Load A;
update B to 2.0; switch off C"), and the controller does not report an unloaded mod
as one that "did not load". `mod_browser_tests apply/` mounts real fixture packs for
all of it (`_group_apply_unload_update`, which replaces the shipped
`capsule.tres` for the rest of the run -- apply/ stays the last group). Still OWED:
`mods_apply_probe` driving an unload and an update in the real app.

The Installed page has ONE button over everything waiting (`_fill_banner`, drawn
above the list AND above a mod's own page, which is where its switch is):

- **Apply now** when every waiting change is in `ModManager.apply_plan()`'s
  `live`: switched on, never mounted, and with no claim that shadows a shipped file.
  The controller closes the menu and calls `SceneManager.reload_room(prepare)`,
  whose `prepare` is `Mods.apply_live()`, run inside `_run_transition` once the old
  room is freed and before the new one loads. That is the state a boot is in when
  the autoloads run, and it is the point: hooks fire on `node_added` before a
  node's `_ready` (the n64pad reshell has to run before the controller looks for
  its controls), so dressing a room that is already standing is NOT equivalent.
  The room is rebuilt and the player stays where they stood (`_seat_player_rig`
  `keep_place`). `mods_applied` then rebuilds what was read once: the spawn menu's
  TVs tab, both grids (`refresh_after_core_change("")`) and the local scan cache.
  `SystemIcons.forget()` drops its cached misses.
- **Restart now** for the rest: what the list above still sends there (a
  `_pending` move not marked live), a mounted pack that failed, or a mod whose claims shadow a
  shipped file. Its replace-files mount could not displace a copy already in the
  resource cache. `SceneManager.restart_app()` carries the room and quits:
  - **Desktop: a waiter, not `set_restart_on_exit`.** `relaunch_command` starts
    `powershell Wait-Process -Id <pid>; Start-Process ...` (Windows) or a
    `sh` `kill -0` loop (Linux/macOS) before the quit, so the new process starts
    once the old one has GONE, however it went. `set_restart_on_exit` only fires
    at the very end of `Main::cleanup`, and **quitting with things in the room
    sometimes dies in teardown** (measured 2026-10-14 on Windows, mods or none: 4
    of 7 quits with consoles or a set spawned exited 139, 0 of 3 with the room
    empty; nothing reached the event log and stdout is lost with the process, so
    the faulting module is UNKNOWN). With the engine's restart that was no
    relaunch at all; with the waiter it relaunched 3 of 3, including a run whose
    parent crashed. Waiting also keeps two instances off one OpenXR session.
    `set_restart_on_exit` stays the fallback if the waiter cannot start.
  - **Android: `set_restart_on_exit`**, which it honours though Godot's docs say
    otherwise: `_terminate` -> `Main::cleanup` -> `OS_Android::create_instance` ->
    `GodotActivity.onNewGodotInstanceRequested` -> `ProcessPhoenix.triggerRebirth`
    (engine 4.7.2, unpatched there). **Measured on a Quest 3, 2026-10-14**
    (`mods_apply_probe`, one run, nobody wearing it): the `:phoenix` activity
    lived 0.15 s, the old process exited with no native crash, and the new one
    reached `XR_SESSION_STATE_FOCUSED` 10 s after the press -- immersive, back in
    the arcade with the room carried. Between the two it goes through Horizon's
    ordinary app-launch transition, and Horizon did place a volumetric window
    for the `:phoenix` activity; whether a wearer sees it is not known. A
    teardown crash there would cost the relaunch (no waiter on Android); the
    carry is still marked in the prefs, so the next launch comes back to the
    room either way.
  - `restart_args` passes nothing on Android (the activity re-adds its `_cl_`
    line) and re-adds `--path` from an editor binary. Consoles power off and flush
    SRAM on the way out as on any quit.

**The room is carried, not saved.** Both paths call `SceneManager.carry_room()`:
the room is written as it stands to `<room>/_carry.json` (beside the slots, in no
manifest), the room id goes in `prefs.json` as `"carry"`, and the next restore OF
THAT ROOM (`SpawnMenuController._autoload_slot`, which a boot comes through too)
loads it instead of the slot, once, then deletes it. A failed carry falls back to
the slot. The leave-save a room change makes is not enough: it is skipped in a
Clean Room, with the autosave switch off, and in rooms with no slots.

**Refused:** in a netplay session (`apply_plan`'s `blocked`, and again inside
`reload_room`/`restart_app`). Peers compared fingerprints once, at the handshake,
and a host's room change tells its clients to change to the room they are already
in, which does nothing. The button is also disabled until the room's content has
settled, and a restart is refused while any download runs or a mod review waits
(`SpawnMenu2D.busy_reason`): every downloader cancels on exit and
`_sweep_incoming` deletes parked reviews at the next launch.

**`ModRecord.loaded`** is "this mod's code is running this session". `status`
follows the switch (`_status_for`): flipping a switch back is not a change any more
(it used to leave the mod PENDING and ask for a restart that changed nothing), and
**`fingerprint()` keys on `loaded`**, because a running mod switched off goes on
running until the restart and a peer must still be told it is there.

**`rescan()`** runs whenever Installed is shown, so a pack dropped in by hand, by
adb or over the LAN server appears without a restart. Only NEW ids get records; a
second container for a known id is left for the next boot's duplicate rule, since
re-recording a running mod mid-session would rewrite what netplay reads.
Unreadable files are read again (an adb push may have been mid-copy).

**A live mod registers after every boot mod**, whatever its priority. Where two
mods claim one thing first-come (`dress`, `override_model`, cart and expansion
shells) the next launch can settle it the other way. Documented, not fixed. And a
mod that was off at boot already had its props pruned from the restored room
(`_prune_unknown_types`); applying it does not bring them back.

`mod_browser_tests` `apply/` (classification, rescan, and a REAL mount of a
fixture pack under its own namespace, from a folder outside `_dir` because Windows
holds a mounted zip open), `scene_tests` `carry/` and `restart/`,
`spawn_menu_tests` `tvs/`. A restart is never driven from a suite: a mutation that
broke its refusal would relaunch the suite for ever.

**`DevTools/mods/mods_apply_probe`** is the end-to-end check, in the real app,
WINDOWED, against a scratch `APPDATA` and `USERPROFILE` (it refuses to run without
`probe_home.txt` in both): it boots BootScene, furnishes the room, presses Apply
now on a mod that claims nothing (`-- --mod=`, default `xenu.panasonic`), checks
the room, the player and the TVs tab, spawns the mod's set, switches the mod off
and presses Restart now. The relaunched process is the probe again (its scene is
on the command line) and reports phase 2 in `result2.txt`; it never restarts from
there. Passed 3 of 3 on Windows, 2026-10-14, and 1 of 1 on a Quest 3 (Apply now
rebuilt the arcade in 9 s with every object in place; the restart as above).

On a Quest it is a probe-only export (quest-device.md): `project.godot` names it
for the feature `modsapplyprobe`, and `export_presets.cfg` has the preset,
`Quest mods apply probe`, under its OWN `package/unique_name`
(`com.xenu.retroxr.maprobe`), so it installs beside the real app. Launch it once so the app makes its own folders (it refuses: no
markers), then `adb push` `probe_home.txt` to its `files/` and the mod into
`files/mods/`, put the other marker in `user://` with `run-as <pkg> sh -c 'echo
probe > files/probe_home.txt'`, launch again, and read
`files/mods_apply_probe/result1.txt` / `result2.txt` through `run-as`. The room
PNGs come back ALL BLACK on a Quest (the XR view does not read back); the menu
PNG is real. The checks and `XR_SESSION_STATE_*` in logcat are the proof there.
Uninstall the package after.

### Preview images

A Browse tile shows the logo the author uploaded to mod.io (the app cannot open a
pack it has not downloaded); an Installed tile shows the pack's own
`res://mods/<id>/thumbnail.png`, read without mounting. `pack_mod.gd` **refuses to
write a pack without one** — 16:9, at least 512x288, mod.io's own floor, so the
same file serves as both — and `--check=<pack>` puts an `--export-pack` pack
through the same verification. The LOADER never insists: a pack from before the
rule still loads and gets a placeholder tile.

**An exported pack only carries the raw PNG if its import type is "Keep File".**
Imported as a texture, the export ships a `.ctex` in its place and the loader finds
no thumbnail. `xenu.ps2.pck` has none: it is built by `mods/build_mod.py` in the
RetroXR-models repo, whose source ships no `thumbnail.png` yet.

### Still owed

- **A real download, measured 2026-10-06** with the first mod published (the
  PlayStation 2, mod 6431594, a 4.7 MB zip from RetroXR-models' `build_mod.py
  --zip`). `DevTools/mods/modio_live_probe` is the check: the real client and
  downloader against mod.io, into a scratch loader, touching nothing of the
  player's. What it and curl showed:
  - `binary_url` is `…/mods/<id>/files/<fid>/download` and answers **302** to
    `binary.modcdn.io/…zip?verify=…`. It needs **no token and no API key**.
  - The CDN answers `Accept-Ranges: bytes` and a Range request with 206, and the
    first hop answers a HEAD (302), so following on the GET was caution, not need.
  - mod.io's scan had passed (`virus_status` 1) within minutes of the upload, and
    the file's MD5 matched what was built.
  - The pack passed the deny-list as built: `.ctex`, `.scn`, `.import`, `.gd`,
    `.tscn`, `.json` and `thumbnail.png`.
  - `logo.thumb_1280x720` answered 307 while the two smaller sizes answered 200:
    sizes are made on demand. `ModArtCache` marks a failed address dead for the
    session, so a logo asked for too soon after an upload stays blank until a
    restart. Seen once, on the 640 size, minutes after the upload; not reproduced.
- **The 2026-12-09 browser, seen on a desk only** (`mods_view_probe` at 800x550, 1100x840
  and 2000x1300, Dark and Classic, and `-- --live`): the chips, the switch on an
  installed tile and the 48 px tile button have not been pressed by a laser in a headset.
  **No mod on mod.io has a screenshot yet** (86 mods, `media.images` empty on each), so
  the Pictures strip has only been seen with the probe's seeded ones, and its large copy
  is `thumb_1280x720`, the size that answered 307 above. A "works on this device" filter
  was left out: the game has no platforms configured on mod.io, so there is nothing to
  filter by.
- **Curation is ON now**: an uploaded mod is "Pending" until a game admin presses
  Activate on its page, and is not listed before that.
- **Still unmeasured:** a Quest, a large file on a slow link, and a resume.
- **Four suites assume no mod is loaded**, and run against the player's own
  `Mods` autoload: with the PlayStation 2 mod enabled on the machine, `mod_tests`
  (the empty fingerprint), `link_tests` (it finds the shell's `ILinkPort` MARKER
  by name before the socket) and `system_tests` (a PS2 no longer wears the box)
  each fail one case. CI has no mods. Turn them off before reading a local run.
- **A real pack.** No collection existed either, so the Mod Collection fields are
  read off mod.io's schema page, not a live reply, and no pack has been installed
  end to end. `mod_browser_tests` `collection/` is the plan, not that proof.
- **The game's mod.io settings**: curation was `0` (uploads go live unreviewed, and
  collections have a curation switch of their own) and no platforms were
  configured.
- **A pack install does not survive the menu.** The downloads do, and each lands
  in `ModReviews`, but the batch that ties them into one question is the Packs
  page's: lose the menu mid-pack and its members come back as single reviews,
  with no record of the pack.
- **A room change with a download running**, on a headset. The autoload is the
  reason it should survive; nobody has watched it do so.
- **The Quest's mods folder may be unwritable** if it was ever made by `adb push`
  (owned by shell). The downloader says so; it cannot fix it.
- The tab in a headset, and nine nav buttons on the bar (they fit by measurement:
  839 of 1072 px).
- **Both buttons as a WEARER sees them.** On a Quest 3 the probe passed and the
  relaunch came back FOCUSED (above), but nobody had the headset on: whether the
  0.15 s `:phoenix` window shows, and what the ~10 s through Horizon's launch
  transition looks like, are unseen. One Quest run, so whether a Quest ever
  shares the desktop's teardown crash is not settled either.
- **The teardown crash itself** (see Restart now above): an ordinary quit with
  things in the room exits 139 about half the time on Windows. Unfixed and not
  located; consoles power off first, so whether a save is ever lost to it is not
  known either.

**A mod's lead saves as a lead.** A mod prop is written to a slot as its type and
pose, which is all a crate needs. A lead (`CompositeCable`, `PowerCord`, `PowerStrip`)
registered through `register_object` used to be written the same way, so a room came
back with the lead on the floor and nothing plugged in. `_serialize_node` now gives a
mod lead the ordinary lead entry (`plugs`, `cord_length`, `body`) under the MOD's type;
both restore passes already read a lead by class. `mod_tests` `objects/` holds it, with
a shipped lead standing in for the mod's scene.

**A mod's pad saves as a pad.** The same short-circuit wrote a mod-registered
`RetroController` as a bare pose, so it came back as the right pad, unplugged. A mod
object that is a controller is now left to the controller branch, which records the
scene it came from (how every pad is told apart) and the port it is in;
`is_known_controller_scene` already allowed a scene a mod registered.

`RetroXR/Tests/mod_tests.tscn` is 203 headless checks and needs no mod installed;
fixtures are built into `user://` at run time. Almost none of it mounts anything,
for the reason above. **It asserts that NO mod is loaded** (`netplay/no mods means
an empty fingerprint`), so it fails by one on a machine with a mod enabled.

`RetroXR/Tests/mod_browser_tests.tscn` is 149 checks on install / update / remove,
the pending moves, the catalogue parser, the thumbnail rule and a download over a
loopback server (redirect, checksum, resume, a server that ignores `Range`, a pack
the loader refuses). Each case builds its OWN `ModManager`, never added to the
tree, over a scratch root (`mods_root_override`, `state_path_override`): the
`Mods` autoload and the player's mods folder are never touched, and `mounted` is
set by hand rather than by mounting.

```bash
python Tools/mods/new_mod.py xenu.snes --name "Super Nintendo"
"$godot" --headless --path RetroXR --script res://DevTools/mods/pack_mod.gd -- --id=xenu.snes
"$godot" --headless --path RetroXR res://Tests/mod_tests.tscn -- --only=removal
```

**Mods are authored INSIDE a checkout of RetroXR**, in `RetroXR/mods/<id>/`
(gitignored, and excluded from every export preset). Not a convenience: a `.tscn`
records a `uid` as well as a path, and a uid minted elsewhere does not exist here;
and a stub tree cannot resolve `NetworkManager`, which `RetroSystemModel` needs and
which is an autoload a pack can never add.

**Two invariants that were documented but unenforced, and both were already
broken** — `mod_tests` `consistency/` now checks them. `SystemInfo.media_type` is
read by NOTHING (`MediaDimensions.disc_loader` is what the cabinet uses) and had
drifted: `ps2` and `psp` claimed `DISC_INSERT` though a
sliding tray and a hinged UMD door are both `DISC_TRAY`, and `scummvm` claimed
`CARTRIDGE` though it is deliberately a CD system. `DISC_INSERT` means the Wii and
only the Wii.

## A pack is not ready to ship without its menu previews (2026-12-05)

`pack_mod.gd --check=<zip>` REFUSES a pack whose previews are not baked into it
(`ModPreviewCheck.pack_problem`: no `menu_copies/manifest.json`, a format this build would not
use, or a pack whose own files have changed since its previews were baked: the manifest carries
their fingerprint, `content`, which `--check` takes again from the zip). **No version number is
compared, at the packer or in the game** (the same day's second thought): `ModPreviews.mod_id`
reads a copy's `with` and `needs` as mod ids, where "id@version" was matched whole, so one
mod's bump threw away every other pack's copy of each thing it shapes and a pack rebuilt with
only its number changed lost its own. A version is a label, not a look. `--id` cannot bake (the bake works
on the finished zip) and ends by saying the pack is not ready; the order is build, bake
(`Tools/bake_mod_previews.py`), check. Found the day it was added: all 272 loadable packs in
the checkout carried previews of an OLDER format (twin 3 / picture 26 against 4 / 28), which
the menu refuses whole, so the game said `0 of 297 running mods ship previews` and built every
mod-made thing on the main thread. **Bumping `MenuThumbBaker.TWIN_VERSION` or `VERSION` makes
every published pack's previews dead: the packs must be baked and published again.**
`ModPreviewCheck` restates those numbers because the packer runs as `--script`, before any
autoload, where `ModPreviews` and `MenuThumbBaker` do not compile (`spawn_menu_tests previews/`
holds them equal). The bake itself needs every pack in `--packs` to LOAD: one that does not
(`xenu.starlightarcade`, absorbed by the game; `xenu.robotgamer`, a shipped object type now)
fails the first run and the bake then writes nothing for any mod.

**The packer ran NOTHING under `--script` until 2026-12-05, and still exited 0.** It named
`RomLibrary` (for the default `--out`), which names half the game; under `--script` there are no
autoloads yet, so `AppPrefs`/`QualityManager`/... are "Identifier not found", the script never
compiles, and Godot exits 0 having printed no verdict: `--check` passed every pack. It uses
`DataPaths` now. **A check that passes ends with `[pack] READY`; no verdict line means nothing
was checked.** Anything new `pack_mod.gd` names must compile under `--script` (test it the way
it is run). `--check=<folder>` checks every zip in one launch (300 packs, 83 s). **A platform pack
is checked as the loader reads it** (`ModManager._manifest_from`, restated in the packer because
`ModManager` does not compile under `--script`): the manifest listing `members`, holding the others,
no entry needed of its own, and EVERY member's previews checked against that member's files.
Taking the first `mod.json` judged 13 of 31 packs as one of their members ("writes into another
mod's namespace" on the pack's own files). Controls: the old unbaked `xenu.nes` refused, the new
one with `xenu.famicom`'s previews taken out refused as `member xenu.famicom`.

**Installing on a Quest is an upload through the game's own server** (quest-device.md), never
`adb push`; replacing a mounted pack is safe (the server writes `.part` and renames it; the
running game keeps the old file until it restarts). A Quest holds MEMBER zips, a desktop the
platform packs: give each what it has. A file list written by Python on Windows ends each name
in `\r`, which curl reads as part of the name (`(26) Failed to open/read local data`).

**Bake inputs are the models repo's MEMBER zips** (`~/RetroXR-models/mods/packs/*.zip`, the
packs a platform pack is built from), never the single-mod builds in this checkout's
`RetroXR/mods/*.zip`. **A bake's base pass rewrites `Textures/menu_copies/manifest.json`'s `s`
(the game's signature of each thing it ships) and that file must be committed WITH the baked
packs**: every mod copy records the game signature it was measured against (`base`), and the menu
refuses one whose `base` differs from the shipped manifest ("the game's own thing has changed
since"). It goes stale whenever what a tile build draws changes (`d65af5cbb`, no hover outlines
on a tile's build, changed 252 of 417), which `menu_copy_fresh_tests` does not look at.

**Speed: a launch is ~25 s of startup for under a second a thing** (performance.md "Why a
launch takes 44 s"), so the bake puts many mods' runs in ONE launch (`Family.merged`): two runs
share a process only if neither's mods are in the other's things' matching set (the game's own
rule, from the full pass), with no shared token and distinct owners; each owner's copies are
still written under its own folder (`MenuThumbBaker.ship_dir` per group), a copy that refers
into another owner's folder is refused as `stray`, and a merged launch that fails is run again
one run at a time. 2026-12-05, 300 member packs, 10 at a time: 228 per-mod runs in 40 launches,
111 + 252 trial runs in 26 + 25, the whole bake ~35 min (it was hours one run a launch). Most
launches still hold ONE mod: a mod that hooks a widely used class matches ~150 things and can
share with nothing. **A stopped bake leaves its staged copies in `RetroXR/mods/<id>/menu_copies`
and `_bake_*` folders**: run `take_away(fam)` under `Lock()` (moves them to `--work/_written`)
and delete `_bake_*`, or the next bake's `bring_back` refuses to start.

**A mod can change a thing by a way the menu's rule does not match** (2026-12-19): a board's model
inside a cabinet (`xenu.naomi`, `xenu.jvsio`, `xenu.jvsjamma`), a memory cartridge whose tile is
`<unit>_memory_card` where the mod touches `<unit>`. The bake finds them by the files the thing
loads with every mod on (`hidden`), and one that leaves no file (sizes only) by halving the mod
list (`hunt`). **The menu's rule was NOT widened to see them: a mod that newly matches a thing makes
every pack already published say nothing about it, and all their copies are refused.** A copy made
with such a mod has it in `needs`; one made without names it in `not`, which 0.19.0 and older do not
read, so the copy with it is written first.

**What unbaked packs cost** (2026-12-19): 25 mods published with no previews, and others baked alone
(`--one`) from a zip that had lost its last manifest, so their `noop` lists were gone
(`xenu.sfc`: 626 to 90), left a headset 802 of 1432 things to build and a Quest out of memory.
`bake_previews --verify --tokens=walk` over the packs as published counts it; after the family bake
it was 23. `pack_mod.gd --check` sees a pack with no previews, not one with a lost `noop` list.

**One mod is `--one <id>` (2026-12-06), not the family; `build_mod.py --previews` uses it.**
`--only` still runs the list, the base and the every-mod pass over all 300 packs, each keyed on
every pack's contents, so ONE changed pack makes them again whatever `--reuse` keeps:
`xenu.gbcart` 0.3.0 took an hour to be told it has no menu thing at all. `--one` is ONE launch
with the mod and what it depends on (`bake_previews.gd --mine=<id>`: the walk, then only the
things that mod matches or adds are built) against the signatures the game ships
(`manifest.json`'s `s`, the ones a copy's `base` is held to): 50 s for a mod of one thing, 70-85 s
for a console pack of 32-45, 133 s for `xenu.spphones`' 160. Measured against the family bake's
own output on six packs (gbcart, dcpad, dreamcast, gamecube, ps2, spphones): the WHOLE manifest
equal on each, and the six pass `pack_mod.gd --check`. Three things made that true:
- **The walk queues a build for every tile it passes** (~400): the mod's own things waited behind
  them and the probe's 90 s stall guard gave up. `--mine` drops the queue after the walk.
- **What only the family can see is carried over from the mod's last manifest** (in the zip as
  given, else `--work/_manifests/<id>.json`, which every bake now writes): its `noop` entries for
  things this run did not build, which are the things OTHER mods add and a few of the game's own
  that a mod is only seen to match once the thing is built (`rumble_pak`, the N64 and GBA
  consoles for `xenu.gamecube`). Without them, running the mod beside another has the menu refuse
  the other's copy and build the thing.
- **A platform with no card on the desk** (a scratch `user://` knows no cores: "0 systems") had its
  pads and mice on no page, so a mod that only dresses one (`xenu.loopypad`) was told it had no menu
  thing. `--mine` also looks through everything the shipped manifest lists (2027-01-01).
- **What looks changed is drawn again without the mod** (2027-01-01): on the Linux desk 16 of the
  game's own things (PCs, CD-i players, `tv_remote`) draw otherwise than the signatures it ships, and
  `xenu.gamecom`, whose cover hook matches them, was given a copy of each.
- **A kept `--one` run is keyed by `ONE_RUN`**: raise it when `--mine` changes what a launch does
  (runs kept from before the queue fix were taken again and proved nothing).
Left to the family bake, and said per thing or in the carry-over line: a copy for a thing shaped
together with ANOTHER mod (none of those six has one), a new mod's `noop` for other mods' things
(it has no last manifest), and the check against every mod running.
