# The spawn menu

One `Control` scene (`Scenes/UI/spawn_menu.tscn`, `SpawnMenu2D`) built in code and drawn in
a SubViewport on an `XRToolsViewport2DIn3D` quad. The viewport is 2200x1800 at `ui_scale` 2,
so the menu is 1100x900 logical and 1 logical px is about 1 mm on the 1.1 x 0.9 m panel.
The player can resize the panel from 1600x1100 to 4000x2600 viewport px: **a layout is not
checked until it has been seen at both ends** (`menu_look_probe --size=`).

## Themes

- `Scripts/UI/theme/menu_theme_tokens.gd`: `BASE` (every token, and the old look) and `DARK`
  (the default, laid over it). Three tables: `colors`, `metrics`, `flags`.
- `MenuTheme` (static): `color()`, `metric()`, `flag()`, `theme()`, `use(id)`.
- `MenuThemeBuilder` builds ONE Godot `Theme` with type variations (`RailButton`, `Chip`,
  `Tile`, `RowButton`, `PrimaryButton`, `DangerButton`, `Card`, `ArtFrame`, `Badge`, `Group`, `GroupRow`,
  `HeaderLabel`, `HintLabel` ...). A view asks for a variation or a token, never a literal.
- `MenuStyle.COLOR_*` and `MenuIcons.TINT_*` are `static var`s refreshed from the theme.
- `MenuThemeCatalog` (on `ModOverlayTable`) holds the shipped themes and mods' themes.

**Flags pick the layout**, which is how the old menu is still a theme: `top_nav`,
`wrapping_tabs`, `setting_groups`, `switch_captions`, `spawn_tiles`, `native_controls`.

`RetroXR Classic` resolves over `BASE` alone; **every other theme resolves over the
default** (`MenuThemeTokens.resolve(..., over_default)`), so a mod theme of one color is the
default menu in that color.

**The menu wears its theme as it is built.** `SpawnMenu2D._choose_theme` reads
`AppPrefs.menu_theme` ("" = the default, whatever that becomes). A pick in OPTIONS >
General is saved at once and shows an Apply Theme button; pressing it emits
`theme_apply_requested` and the controller builds the menu again IN PLACE
(`SpawnMenuController._rebuild_menu`: the panel's scene is set again, which frees the old
menu, and the new one is wired by `_wire_menu`). **Not `reload_room`**: the rig, and the menu
on it, are carried across a room reload, so that rebuilt nothing. A live mods apply calls the
same rebuild when the mods changed the menu's pages or themes. Anything parked outside the
menu's own tree must leave with it (`MenuTileStage` frees itself when its list exits). There
is no live re-skin: views cache colors and pick layouts from flags as they build.

**A theme's files** (`MenuThemeAssets`, read from the theme's catalog row): `fonts`
{body, heading, icons}, `icons` {page id: picture}, `background`, `sounds`. Loaded on
first use, kept until the theme changes, tried as an imported resource and then as the
bare file (a pack may carry either). A file that fails is logged once and is null from
then on. `body` becomes the Theme's `default_font` and the base of `MenuIcons.symbols()`;
the `icons` font goes FIRST in the glyph fallbacks; `MenuIcons.refresh()` drops its cached
fonts on a theme change. The background is a `TextureRect` first in `MenuShell._backdrop`,
clipped by the panel (`CLIP_CHILDREN_AND_DRAW`). `MenuSounds` exists only under a theme
with sounds: it hears `node_added` and wires every `BaseButton` under the menu once (a
meta marks it, since recycled rows re-enter the tree), so no view plays anything itself.
The shipped themes name no files and are silent. Nobody has LISTENED to it yet.

**The guard.** A theme with a `shell` or `pages` runs a mod's code inside the menu. Before
building with one, the menu writes `user://menu_theme_pending`; it is removed a frame after
the build. Found at the START of a build naming the chosen theme, the last build never
finished: the default is used and a notice says so. The pref is not rewritten.

`MenuThemeCatalog.PAGE_IDS` restates the menu's page ids rather than asking `SpawnMenu2D`:
the menu's scripts read the theme while they load, and the reverse is a cycle
(`menu_layout_tests` holds the two lists equal).

## Shell, tabs, settings

- `MenuShell.create()` returns a theme's own shell, else `Top` (flag `top_nav`) or `Rail`.
  A shell only places `ctx.banner`, `ctx.content`, `ctx.footer` and makes the page buttons.
  The rail shows names beside its icons when the panel is wide enough and reads the menu's
  size when its deferred fit RUNS, not when it was queued.
- `TabStrip.wrap(tabs, groups)` is a one-row `ChipBar` (overflow arrows, grouped tabs get a
  second row) unless `wrapping_tabs`. Dispatch by tab title, never index.
- `MenuSettingGrid.arrange(page)` runs AFTER a page's rows are built and MOVES them into
  titled group panels, 1 to 3 columns by width (`COLUMN_MIN_WIDTH`). `MenuStyle.section()`
  starts a group. A row's small print is NOT drawn under it: it is stowed and read live by
  `MenuHintBar`, the bar at the foot, while the row is pointed at (under the row as well it
  was the same sentence twice).
  **A row's show-and-hide checks are its own method (`Row._sync`), never a lambda
  (2026-12-30).** A list's row looks again a moment after a child leaves, and closing the menu
  makes every child leave: as lambdas the checks ran once their rows were freed, and each quit
  or rebuild of the menu logged 234 `Lambda capture ... was freed` (117 checks, two captures
  each). Godot drops a queued call to a METHOD of a freed object without a word; it cannot do
  that for a lambda in a static function, which belongs to the script. `menu_layout_tests`
  holds every menu it closes to none.
- `ChipBar`'s deferred callbacks check `is_instance_valid`: a menu torn down mid-frame
  otherwise raises script errors in suites.

**A dropdown item may carry a font** (2026-12-30): the subtitle fonts are each written in themselves, in the panel's list, the
pop-out's and on the closed box (`subtitle_tests` `face/`).

**Dropdowns (2026-12-05).** A `VRDropdown`'s list is its own quad in front of the panel
(`DropdownPanel`), and four rules go with that. **Every dropdown on a host panel opens its list in
the SAME quad** (`DropdownPanel.shared_on`, 2026-12-23): each had its own, and the menu built 44 of
them in the frame after it first opened. A dropdown `take`s the quad as it opens and may only
`let_go` of its own list: one that closes itself (new options, its row made again) must not put away
the list another has open. The Options page's two `VRPriorityDropdown`s, a game's menu and the hold
card have quads of their own. **It covers nothing in the panel**: the tiles'
"is something over us" rule asks `VRDropdown.open_in_panel()` (true only for a list drawn IN the
panel, where there is no Viewport2Din3D), not "is one open", which turned every 3D tile on a page
flat for as long as a filter's list was. **It closes when its dropdown goes out of sight**
(`NOTIFICATION_VISIBILITY_CHANGED`, both dropdown classes): the quad hangs off the host panel, so
hiding the page did not hide it and it stayed over the next page. **It is drawn at the host's
scale**: the toggle's rect goes to the popout in the host's own pixels, ORIGIN AND SIZE through
its transform (the unscaled size was half the toggle, so the list opened over the toggle and to
its left), and `DropdownOptions2D.set_density` lays the list out in logical pixels and draws it
doubled, as `SpawnMenu2D.ui_scale` does the menu, with the toggle's own text size, rows as tall
as the toggle, `RowButton` rows and the chosen one held down in the accent. A card of ACTIONS (a
game's menu) shares the class and keeps density 1 and its own buttons. `menu_layout_tests
dropdown/`; `game_menu_probe -- --games=psx --live --source=downloaded --dropdown` (dropdown.png,
left.png, grid.png).

**The cartridge hold card (2026-12-05).** A cartridge's Body and Shell questions
(`SpawnMenuSpawnView._show_cart_spawn_options`) are built from these parts, and a new body or
palette goes through them, never back to painted bars.

- **Bodies wrap in an `HFlowContainer`** (`Bodies`), so any number fit. With Live 3D tiles on
  each is a **`CartBodyTile`** (`Scripts/UI/widgets/cart_body_tile.gd`): a picture of the
  cartridge itself, this ROM's label on it, in that body and in the shell chosen so far; a
  system with one body gets that one picture (`ShellPreview`). Otherwise they are `Chip`
  toggles. Either way the Button's `text` is the body's name.
- **`CartBodyPictures`** (`Scripts/UI/spawn_menu/cart_body_pictures.gd`) keeps the tiles true:
  it builds each cartridge through the baker (`MenuThumbBaker.build_medium` +
  `stand_for_picture`, lit by the shared `dress_stage`), and on every shell change
  **repaints the cartridges already built** (`RetroCartridge.reshell`: `CartridgeColor` keeps
  each surface's own material, so a shell is painted over the last) and has each tile draw
  ONE frame (`UPDATE_ONCE`, never `UPDATE_ALWAYS`). `reshell` answers false when the shell
  brings ANOTHER body (a Game Boy Color swatch on the Auto tile): that tile gets a new
  cartridge. It is told through `chosen["on_shell"]`, which `_pick_shell` calls. **It is a
  child of the VIEW, not of the card's rows**: a node freed while one of its own awaits is out
  cannot be resumed, so it outlives the rows by that await and frees itself.
  `CartBodyPictures.wanted()` is the gate: Live 3D on, a real renderer, and
  `MenuThumbBaker.may_build_now()`, so **a headset keeps the chips unless Build 3D Tiles Right
  Away is on** (nothing is built in front of the player). Measured on a desk: 15-90 ms a
  cartridge, the Game Boy Camera 290; a Quest is OWED.
- **The colors go with the body** (`_body_takes_color`, asked as the cartridge decides what it
  paints: the camera, else a non-empty `ModCartShells.shell_finish` for the body's model).
  `ShellSection` (heading, swatches, mixer) is hidden for a body that takes none, and a color
  picked before it is dropped: a mod's body that named no `tint`, per body where mods ADD
  bodies to a system (`ModApi.add_cart_bodies`). The swatches are refilled by
  `ModCartShells.palette_key` (an added body offers its row's palette alone), and the Custom
  swatch is shown by `_body_mixes` (`ModCartShells.mixes`: a row's `mix: false` is "my
  palette only", and a color mixed before is dropped).
- **A shell is a `ShellSwatch`** (`Scripts/UI/widgets/shell_swatch.gd`): a 56 px square of the
  plastic, a two-tone shell its two halves, a clear one a lighter inner edge, a metal-flake one
  its flakes, `AUTO` and the hue-ringed `CUSTOM` beside each other in `ShellOwn`. Its `text` IS
  the shell's name but is never drawn (clear ink), which is why the suites still find a shell
  by its text; the name is read on `ShellName`, beside the Shell heading, while a swatch is
  pointed at, and goes back to the chosen one's (`ShellSwatch.name_on`, the label's `chosen`
  meta; the swatch's own methods, not lambdas holding both nodes). A palette is one wrapping
  run, standard / released / never-used with a gap between, titled only where there are
  several (a Game Boy's two shells).
- **The mixer (`ShellMixer`) is visible only while Custom is the choice**, and on a row that
  is name, slider, value on one line the SLIDER takes the row's room (names one width, sized
  to the card's text by `_dress_options_card`).
- **SPAWN goes in `SpawnOptionsCard.foot()`**, under the scroll (`_spawn_options_foot`; on
  Classic's page it is still the last row). The card was 951 px of content with SPAWN below
  the fold; an N64's is 410 with its three body pictures.
- `_dress_options_card` skips `CartBodyTile` and `ShellSwatch` (it makes any button 60 px tall
  or more a 40 px row).

`spawn_menu_tests hold/` (`CartBodyPictures.forced = 1` builds the pictures headless);
`game_menu_probe -- --games=n64 --search=<a downloaded game> --hold=@game [--pick=Blue|@custom]
[--point=<name>] [--no-mods] [--theme=retroxr_classic] [--add-bodies --body=<name>]`
(game_card.png, game_card_body.png, game_card_pick.png; `--add-bodies` adds a palette-only
body and a no-tint body to the system as two mods would, plain boxes, for the run).

**The color and region cards are pictures too (2026-12-06).** On the pop-out card
(`_card_pictures`: the card, not the page laid over the menu, which keeps its bars and rows),
`_show_model_spawn_options` (a console's, pad's, card's or battery's colors) and
`_show_region_spawn_options` (a cord's or adapter's regions) make each choice a `CartBodyTile`
through `_picture_choice`: the picture is the choice's own SPAWN TOKEN's, the one its menu tile
wears (`get_or_request_token`, registered in `_spawn_tile_art` so `_fill_spawn_tiles` lands it),
so nothing is stood on the card. Until it is in, and where none is made (a headset that puts
the build off), the tile shows a square of the color (`CartBodyTile.plain`, a child named
`Blank`). A color with no shipped or saved picture is baked the first time the card is opened (ten of
an N64's thirteen on a desk, a few seconds). `game_menu_probe -- --system=n64 "--hold=Nintendo 64"` (card.png; it waits
for the pictures and prints how many never came). The speaker cable's and the extension cable's
cards (lengths, plug colors) still use `_swatch_button` bars. A headset is OWED. One
shell choice is ONE color: a front and a back picked apart is not expressible yet. Pointer
hover on the card in a headset is OWED.

## Mod pages

`MenuPageCatalog`: `register_mod_page`, `pages_under(host)`, `add_tabs(host, tabs, menu)`
(called by the six views that hold tabs, just before `TabStrip.wrap`), and `build()`. Rail
pages (`under == ""`) are added by `SpawnMenu2D._all_pages` / `_build_mod_pages` and shown
through `_extra_pages`, which is also where a theme's replacement pages go. `ModSettings`
keeps a mod's values in `user://mods/<id>/settings.json`.

**A menu-only mod is not in the netplay mod check** (`ModApi.menu_only`: every contribution
a menu theme or page, no hook, nothing dressed; `ModManager.fingerprint` and
`session_detail` pass it over). A mod that registered nothing is still counted.

## Systems and games

- `SystemMakers` rolls the system grids up by manufacturer (collapsible; search is flat).
- `SpawnGameTiles` builds and binds game tiles on a `VirtualRowList` grid (`columns`, `gap`).
  Picture press spawns the default form; the corner column is Scrape (only while
  unscraped), the variant stack, and the other form. The game's menu is a pop-out card
  (`DropdownPanel.show_actions_for`).
- `MenuThumbBaker`: ONE SubViewport with its own World3D, `UPDATE_ONCE`, an async GPU
  read-back made on the render thread, a disk cache (`user://menu_thumbs/`), a guard for
  kinds that are slow to build, and shipped pictures in `Textures/menu_thumbs/`. With a
  separate render thread, `surface_get_arrays` and `ViewportTexture.get_image()` stall the
  main thread: neither belongs on a tile's path (`cartridge.gd` caches its label bounds).
- `MenuTileStage` (Live 3D on Tiles, `AppPrefs.menu_live_3d`): the real object stands in a
  box let into the panel. The tile shows a `Hole`, a rect drawn with `blend_disabled` that
  writes zero alpha, so the panel is see-through there; an open five-wall box and the object
  sit exactly behind it, placed with `CurvedPanel.surface_pose`. **A tile cut by the list's
  edge keeps its thing** (2026-11-29; it went flat before): at rest a thing and its box are
  wholly behind the panel's face, the list clips the hole, and the shell's backdrop is
  painted SOLID whatever the theme's `bg` alpha (at 0.97 a cut row's boxes showed faintly
  behind the header). A cut tile is never lifted or turned, the two that come forward out of
  the panel. **And only where the panel reaches past the cut by the box's own depth**
  (`_hidden_by_panel`): the list runs to the panel's bottom edge, and a box cut there hung out
  under the menu, seen from above (Quest, 2026-11-29), so a tile cut there shows its picture.
  `game_menu_probe --system=snes --live --scroll=330 [--curved]` photographs a cut row straight
  on, from below and from above. The panel must be drawn with its picture's alpha. Off, a tile shows its flat 2D art.
- **A shut menu's stages do nothing a frame** (2026-12-23). Closing the menu hides the panel in the ROOM; the list
  stays `is_visible_in_tree()` in the panel's own SubViewport, so the stage goes by its OWN visibility (it is the
  panel's child): `_process` is on only while it can be seen, and `_wake()`, never `set_process(true)`, starts it.
  Before, six stages placed every tile four times a second in a room nobody had opened the menu in, in the slowest
  frames of every Perfetto capture. Quest 3, full bedroom, the welcome page up: 1.28 -> 0.91 late frames a second;
  opening the menu unchanged (worst frame 195 -> 194 ms, median of 37 openings). Things still to be built are
  still asked for while it is shut (`_retry_soon`).
- **No tooltip is on a tile** (2026-12-14): a `HeldHint` (and anything under a top_level node) is
  left out of a copy and a thing's box (`MenuThumbBaker._drawn_under`), hidden and stopped on a
  built thing (`MenuTileStage._strip`, `MenuThumbBaker.hide_hints` before a picture). A captive pad
  seated in its console's holster showed its "Drop" hint, and the xenu.intellivision and
  xenu.famicom packs' baked copies carried two of them floating over the console; packs baked
  before then keep them until re-baked. `spawn_menu_tests copy/`.
- **A mod's change to a thing reaches its tile only if the mod TOUCHES the thing's token**
  (`ModApi._touch`, matched against the token's colon-separated parts): an arcade bay's token is
  `arcade_bay_<kind>`, and `override_arcade_bay_shell` touched only `<kind>`, so the NAOMI and
  NAOMI 2 tiles kept the shipped copy of the stand-in box with their mods running (2026-12-14;
  `arcade_bay_tests naomi:`). A new override must touch the token its thing is spawned by.
- **A tile whose thing has a COPY (a pack's, the shipped one, this machine's twin) is never
  in the builds' line** (`MenuThumbBaker._start_copies`, 2026-11-29). Copies are read
  `copy_slots()` at once (2 on a Quest, of its FOUR pool threads; up to 6 on a desk) and put
  on their tiles the moment they land: no rest between them, no two-frame wait, and no
  scroll quiet (`note_scroll` holds BUILDS only). Read, made and readied on a worker, and on
  Vulkan the meshes, textures and pipelines are made on that worker too
  (`RenderingServerDefault::mesh_create_from_surfaces`), so this thread pays ~0.3 ms a tile
  to enter the tree. A Game Boy page of 12: 1.7 s one by one before, 0.27-0.34 s now
  (`game_menu_probe --games=gb --live` prints `page filled`). Two engine facts behind it:
  **Godot runs LOW-priority pool tasks on at most 30% of the pool** (`worker_thread_pool.cpp`,
  `low_priority_thread_ratio`), ONE thread on a Quest, so copy reads go in at high priority
  and `copy_slots()` caps them; and **a debug build flushes the log at every print**
  (`flush_stdout_on_print.debug`), ~15 ms a line on a desk: two lines a tile were most of
  what each tile seemed to cost. The copies log ONE line a page (`N copies on their tiles in
  X ms`) and name only a read over `COPY_SLOW_MS`. Never put a print back on a per-tile path.
- **A refresh of the open page (a scrape landing, a download) builds it again in the SAME call, keeping the
  scroll** (`SystemGridBrowser.refresh_detail`): so `open_system` must `remove_child` the old page before it frees it.
  Only queued, the old list stood in the vbox until the frame's end, the new one was laid out under its whole height
  and bound the rows for the top of the page, then moved up with no resize or scroll to bind it again: a BLANK page
  until the system was reopened (2026-12-03; `spawn_menu_tests refresh/`).
- **A tile's case is rebuilt when its BOX art or panels land, not only its wheel/label** (`spawn_scrape_ui`), and
  it holds its discs as pictures (`RetroGameCase.picture_discs`: under the case, frozen, in no group). A game
  downloaded from RomM gets its tile before its auto scrape finishes; it kept a blank, empty case (2026-12-03).
- **A CD-ROM or floppy downloaded from RomM arrives with its pictures** (`RommDiscArt`, 2026-12-10; the film
  analogue is `RemoteArt`, `media-servers.md` "Pictures"). The download's worker, before it announces the game,
  asks `GET /api/roms/{id}` ONCE (the synced list keeps only the cover on purpose: provider blobs bloat a 59 000-row
  index) and files what the SERVER holds into the empty `media/` slots the scraper writes and every consumer reads:
  a disc gets `box_front` (box2d of ScreenScraper, LaunchBox, the gamelist, then the cover large/small), `box_back`,
  `box_side` and `label` (the provider's `physical` disc scan, else the cover cut to its centred square); a floppy
  gets `label` only (the physical scan, else a LANDSCAPE cover: a portrait one on a label is a stamp, the title
  text is better). **Only an EMPTY slot is written** (a scrape or the player's file is never replaced; a later
  scrape replaces ours as it replaces any: its disc scans are the real thing). A candidate that 404s, is an error
  page or will not decode is skipped for the next; a slot with none stays empty and the object's title text stands
  in. **A provider's own `*_url` is never fetched** (another host's, or a `file://` of the machine that scanned:
  it would hand a third party the player's address); `/assets` needs no authorization. The kind is decided on the
  main thread (`kind_of`: disc / floppy, arcade boards and cabinets excluded), the fetch never fails a download
  and logs `[RommArt]`. **A case with a front but not all three panels nor a wrap wears the front with RetroXR's
  own paper for the rest** (`RetroGameCase.partial_art_paths` -> `MediaCaseArt.decode(.., found)`, as a CD's or a
  DVD's does); it used to wear nothing unless the scrape got all three. `romm_disc_art_tests` (in-process HTTP
  server; mutation-checked). **What the object wears when its `label` slot is EMPTY is decided when it is built, not
  when it is downloaded** (a game already on disk, or one no provider has a scan of, gets it too): a floppy takes its
  `wheel` (the title logo, whole, on the paper), else its cover cut to the label's shape (`MediaLabelArt.crop_band`,
  the whole width from near the top, via `MediaLabelLoader.crop_aspect`), else the title text; a CD/DVD disc takes
  its cover cut square and printed from the hub's band out (`MediaDimensions.cover_for_label`, `AudioDisc.PRINT_FROM`),
  else RetroXR's own face with the game's name (`MediaLabelPainter.cd`): the arrangement an album's CD has. A real
  label scan always wins. `romm_disc_art_tests cover/`, `game_case_tests`, `DevTools/cases/floppy_cover_label_probe`
  (windowed). OWED: a live RomM server's real field names and paths (read from RomM's source:
  `ss_metadata.box2d_path`, `physical_path`, `path_cover_large`, `/assets/romm/resources/` prefix), the look of a
  partial sheet (windowed probe), per-disc labels of a multi-disc game (`physical_extra_discs`), a headset.

## Mods' previews (2026-11-29)

A headset never builds a thing just to show it on a tile. The game ships a copy and a
picture of each of its own things (`Textures/menu_copies/`, `Textures/menu_thumbs/`, made by
`menu_look_probe --pictures --ship --copies --no-mods --fixed-fps 60`; the game's things
that its pages offer only with a mod running are listed in
`DevTools/room/menu_extra_tokens.json`). A **mod's pack ships its own** under
`res://mods/<id>/menu_copies/`: `manifest.json`, one `.scn` and one `.pic` (WebP bytes) a
thing, `parts/` (`ModPreviews`, `Scripts/UI/spawn_menu/mod_previews.gd`, has the format).

**An engine move renames shipped parts.** `MenuCopyShipper` names a part by a hash of its
mesh's arrays AND a text form of its materials' settings, and a new Godot's materials carry
other properties: the first re-ship under 4.8 (2026-12-04) wrote 376 new parts for meshes
already shipped, and left 328 old ones nothing referred to (8.5 MB). The shipper never removes
a part, so after a re-ship list the parts nothing names and delete those: search every `.scn`
AND every part (a mesh part names its texture parts) for both kinds, `m_<20 hex>.res` (meshes)
and `t_<20 hex>.res` (textures); all are zstd-compressed `RSCC` files, so decompress before
searching. `menu_copy_fresh_tests` fails on a part that is gone (a first try that searched for
`m_` alone removed every texture part, and it said so).

- **Made on a desk by `Tools/bake_mod_previews.py`**, from finished packs, as a FAMILY
  (every pack of the folder), windowed, one Godot process per set of mods
  (`DevTools/mods/bake_previews`, `--bake-mods=<folder>` makes ModManager run exactly
  those packs). `RetroXR-models/mods/build_mod.py --zip --previews` runs it.
- **A hook matches far more than it changes.** With the xenu mods 290 of the game's 385
  things were "touched" by some mod (`xenu.spphones` watches every jack, so every power
  cord), and that is what made a Quest build 356 things behind its loading screen. The bake
  builds each thing with nothing, with each mod alone (plus what it depends on), with the
  sets of mods that shape it together and with every mod, compares what each draws
  (`MenuCopyShipper.signature`), and writes down per pack what it CHANGES (a copy, `with`
  the mods that shape it) and what it only MATCHES (`noop`).
- **The game takes a pack's copy only when the mods that shape the thing here (those that
  match it, less those that say noop) are exactly its `with`, at those versions, with its
  `needs` running and the game's own thing unchanged since (`base` = the game manifest's
  `s`).** Anything else (an old pack with no manifest, another format, a mod nobody baked
  with) has no copy and is built behind a curtain as before. **What a pack with no previews
  (`ModPreviews.unbaked`) ADDS is built only once its tile has asked** (wanted, then built
  behind the next curtain). The boot walk through every page for it (`_want_mods_things`)
  was REMOVED on 2026-11-29: it built a whole menu's worth once per mod list, for the one
  legacy pack left (`xenu.ps1pad`), and that walk ran a Quest out of memory. Never bring it back.
- **The bake must be repeatable or it proves nothing**: `--fixed-fps 60`, no gravity on the
  stage, `seed()` by token, 45 frames' settle (`SHIP_SETTLE_FRAMES`), a font compared by
  name (its settings hold the glyph cache) and a TV's per-instance glass-wear flip left out.
  A thing that still draws differently from the every-mod run is NOT written (`NOT BAKED`):
  on 2026-11-29 38 of 893 (the N64's colors with all mods, the NAOMI cabinets, three memory
  cards), the Quest's set builds 33 instead of 356 (`bake_previews --verify`).
- Runs are kept under `--work` by what the packs ARE (their CRCs, previews aside), the
  tokens and the game's tree hashes; `--reuse` takes them whatever the commit.

## Build 3D Tiles Right Away (2026-12-01)

GRAPHICS > Menu, on a headset only (`AppPrefs.tiles_build_now`, ON by default since
2026-12-01, the player's call; off brings the wanted list back). On, a
headset builds a thing with no copy the moment its tile comes on screen, as a desk does:
`MenuThumbBaker.headset_rules()` answers false, so nothing is put on the wanted list, a kind
that has proved slow is still built, and `_prepare_menu` holds no loading screen for
previews. A tile already put off this session is asked for again (`_put_off`). The cost is
the one the wanted list hides: each build is its whole `_ready` on the main thread, a late
frame or several. Not measured on a Quest with the option on.

Off, one curtain builds at most `PREBUILD_MOST` (100) things and leaves the rest for the next
launch, the list is saved as it goes, and an entry asked for under another mod list, or that a pack
has since shipped a copy of, is dropped (`_curtain_jobs`, 2026-12-19). It was the whole list at once,
saved only at its end: 739 things ran a Quest out of memory about 500 in, every launch began them
again, and each change of mods left the old list beside the new (1304).

With it on nothing is left for a loading screen: the wanted list is cleared, in memory and
on disk, when it is read at startup and again at the next `prebuild` (`_drop_wanted`), and no
curtain is held to build previews.

**A tile whose thing is being made says so**: "3D" on a dark disc in a ring going round, in
the middle of its flat picture (`MenuTileStage._mark_making`, asked of
`MenuThumbBaker.is_making_thing` / `is_making_token` at every placing). A tile whose thing is
NOT coming now (put off to a loading screen, or failed) wears none. `game_menu_probe --making`
photographs it.

GRAPHICS > Menu also says what the tiles have saved on the device, 3D copies and 2D pictures,
counted off the main thread (`MenuThumbBaker.saved_sizes`).

## A copy this machine saves is small (2026-12-01)

A copy made on the player's machine (a "twin", `user://menu_thumbs/twins/`: a game's
cartridge, case or disc, a mod's thing with no pack copy) was saved as it stood, with every
mesh and every painted picture in it. Measured on 300 of them: 293 MB, of which 96 MB was
the same bodies written again for each game and 148 MB labels and covers as raw RGBA with
mipmaps (3 MB a cover). `MenuTwinParts.lighten` runs on the save's worker before the pack:

- **A mesh is written once** under `twins/parts/`, named by what it is (the ship step's
  rule), and each copy refers to it: one body on disk and, once loaded, one in memory for
  every tile that draws it. A mesh whose OWN material holds a painted picture is one game's
  and stays in its copy.
- **A painted picture stays in its copy, compressed** (lossy WebP 0.85, lossless for a
  normal map). It is not a part: it goes when its copy does, so parts never need collecting.
- **A game's own art (box art, disc and cartridge labels) is made at a tile's size, 512 px at
  most, and kept GPU-compressed** (`MediaArtCache`, `TWIN_VERSION` 4, 2026-12-03): a thing built
  `for_picture` (a case, its hub discs, a cartridge or disc from the baker) asks for the small
  one. Nine PlayStation games on their tiles drew 26.0 MiB of art at the full scans, 2.0 MiB
  now (`game_menu_probe --games=psx --live` prints the sum).
- **Nothing live is changed**: a material is duplicated before its picture is swapped, and a
  mesh is saved without its path being taken (unlike `MenuCopyShipper`, which is offline).
- **One copy at a time** (`MenuTwinParts._one`). Several at once ended the process with a
  segmentation fault twice on a desk; which call it was is not known. Do not take the lock out
  without finding that.

Twelve Game Boy and five Super NES copies: 3.6 MB with their 26 parts (about 17 MB before).
Copies saved before this stay as they are until their thing is built again. How many are
kept is the player's: OPTIONS > Storage > 3D tiles kept (`AppPrefs.tile_copies_kept`, 1500 by
default, 50 to 50000; it was a fixed 300, which a library reached and then lost its oldest
copies at every launch). Lowered, the oldest go at once (`MenuThumbBaker.trim_twins`).
Not run on a Quest.

**Clear saved 3D tiles** beside it (asks twice) deletes every twin and every shared part
(`MenuThumbBaker.clear_twins`, `MenuTwinParts.clear` under `_one`, which also forgets
`_known`); the shipped copies stay. Tiles on screen keep what they stand; each is built again
when next asked. The Storage page's descriptions are on the hint bar and as tooltips
(`_explain`), not under the rows: small wrapped print in a row would be stowed into the bar
by `MenuSettingGrid._floor_labels`, so the saved-sizes figure beside the button is one
unwrapped line.

**SPACE USED and CACHES** (2026-12-06, `StorageCaches`, `storage_caches_tests`). CACHES is one
row per thing kept only to save time (`StorageCaches.ORDER`: netplay files received, rendered
book pages, core copies and partial BIOS downloads, menu tile pictures, the mesh cache, Kavita
covers, mod.io pictures, RA badges + patched Satellaview games, the shader cache, old logs),
each with its size and a Clear that asks twice; SPACE USED is the player's own data (cores,
BIOS, saves, states, RomM games, scraped art, Kavita books, prints), measured and never
offered. Nothing a press takes is the player's. What a press leaves is decided by
`_clearable`: a core copy under a minute old (it may be between its copy and its load: Core.cpp
holds a mutex for that window GDScript cannot share), a `.part` under an hour old, the running
`godot.log`, and every page folder of a book open in the room (`keep_for`, read on the main
thread from `PDFBook.page_cache_dir()`); netplay files refuse in a session (`busy_reason`).
Clearing the menu pictures tells every live `MenuThumbBaker` to forget its saved list
(`forget_saved_pictures`, group `menu_thumb_bakers`). **Sizes are `FileAccess.get_size`, never
an open**: opening each file was 16 ms a file on Windows (5264 mesh files, 84 s; SPACE USED
95 s), the static call 0.2 ms (caches 4.5 s, SPACE USED 4.5 s, one desktop library). The
caches are measured first and filled in, then SPACE USED. Leftover core copies are also swept
once at launch (`sweep_core_copies_at_launch`, BootScene, before any room), on top of
Core.cpp's own sweep at every core start. The Vulkan pipeline cache is NOT a row: the engine
writes it back from memory at quit, so a clear from inside the process does nothing. Windowed
look: `menu_look_probe --only=OPTIONS --tabs=STORAGE --tab-wait=25 --scrolls=3`. Quest sizes
and a headset OWED.

## A spawn flies out of its tile (2026-12-01)

Pressing a tile makes the object as before (`SpawnMenuController._place_spawned`: in the
pressing hand in a headset, held on the crosshair ray at a desk) and what stood in the tile
flies out to it (`SpawnFlight`, `Scripts/Effects/spawn_flight.gd`).

- **The tile's thing is what travels, never the object.** It is a copy of the object's
  meshes with no script and no body, so it cannot become the object, and a body is never
  scaled. The object is in place from the start, undrawn; the copy goes from where it stood
  to the object's LIVE transform (a hand moves), its size going from the tile's to 1, in
  `SpawnFlight.DURATION`; then the object is drawn and the copy freed.
- **The tile says it was pressed** (`MenuTileStage.note_press(tile, same)`, ahead of the
  spawn signal: game tiles connect it before the spawn on the same signal, spawn tiles on
  `button_down`, forgotten on a `button_up` away from the tile: a button says `pressed`
  BEFORE `button_up`, and noted on the way up it was heard after the spawn, so the NEXT
  thing spawned flew out of that tile) and the controller collects with `take_pressed(obj)`. The
  controller is still told nothing but data; a press that came to nothing calls
  `forget_press`.
- **`same` is false when the press makes something other than the tile shows.** A disc
  game's tile shows its CASE where it has case art, and a plain press makes the DISC
  (`AppPrefs.tile_spawns_disc` on; off, the default since 2026-12-01, the press makes the case). Then the case stays in its box and a copy made of the
  object itself (`MenuThumbBaker.make_twin`) leaves the tile's face. The same when no thing
  stands in the tile. With Live 3D off there is no stage and no flight.
- **The box refills.** The key is marked `_regrow`: its box stays open and empty (not back
  to the flat picture), the tile asks for its thing by the usual path, and the one that
  arrives grows from nothing (`_grows`, `GROW_TIME`). Nothing arriving in `REGROW_KEPT_MS`
  puts the picture back.
- **What goes INTO a spawned thing waits for `SpawnFlight.landed`** (`_landed`): a case's
  discs made while the case was undrawn hung in the air where it was going.
- **A lead flies to the part the hand takes** (`SpawnFlight.start(..., toward)`): a cable
  is a root holding its plugs, the root stays where the spawn began and the plug is in
  the hand. Flown to the root, its copy went off to a spot by the menu.
- **The flier is in the room's light**, off the stage's light layer, from the moment it
  leaves: under both it flew out washed white and landed dark.
- **Where a spawn starts is `spawn_spot`: `SPAWN_IN_FRONT` on the PLAYER's side of the
  panel (its +Z).** It was `-basis.z * 0.5`, half a meter behind the menu, under a comment
  that said "in front": a thing no hand took appeared back there.
- Not flown: a spawn from the hold menu (shells and colors) and rows that are not tiles.

Checks: `menu_layout_tests` `stage/fly/`; `game_menu_probe -- --live --spawn` (the plain
press) and `--spawn=other` (the corner button), windowed with `--fixed-fps 60`, which
record the frames and print where the object ended as the panel sees it (PASS needs +z).
Headset feel and the Quest's cost are OWED.

## Activity: what is going on in the background (2026-12-01)

Downloads (games, cores, BIOS and extras, mods and mod packs, netplay content), a RomM
sync and the scrape queue used to say what they were doing as one line of text on a toast
quad floating in front of the menu: away from the thing it was about, gone in seconds,
with nothing to press. They are JOBS on one record now, and a line with no job behind it
("Drop Item From Hand First") is a NOTE.

- **`Activity`** (autoload, `Scripts/Data/activity/activity.gd`, class `ActivityLog`). A
  job: `queue` / `begin` / `update` / `done` / `fail` / `cancelled`, with a kind, a group,
  a title, a detail line, a figure, progress, and the `cancel` / `retry` / `open` Callables
  given by WHOEVER STARTS IT (it holds the catalog row or the key; no service lists its
  own jobs or keeps what became of them). `note(text, tone, seconds, key)`; a key lets a
  later note replace it and `clear_note` take it down. History is the session's, 50 rows.
  An autoload because the menu is built again on a theme or mod change and leaves the
  tree with the player on every room change.
- **A RomM sync that must wait is a QUEUED job** (2026-12-05). RomM is asked for one platform
  at a time and `RommCatalog.sync_platform` IGNORES a call made while it is busy, so every ask
  goes through `SpawnMenuOptionsView.queue_romm_sync`, which says each waiting platform on the
  record (`_say_queued`: "Waiting for <the one in front> to finish", its Cancel takes it out of
  the queue; the sync starting begins the same job). Before, Retry on a failed sync pressed
  while another ran changed nothing on the page, and a platform page opened during another's
  sync called the catalog directly and was never synced at all (it sat empty under "Syncing
  from RomM...", which was the other platform's). The page now says "Waiting to sync from
  RomM: <platform> is syncing first." `activity_tests queue/`. The memory card panel's own
  first sync (`memory_card_panel.gd`) still calls the catalog directly.
- **Callables are methods, never lambdas**, on anything that can be freed (a view, the
  menu): a method's connection and its Callable go dead with their object; a lambda that
  captured it does not, and the record outlives every menu.
- **`update` says something only when the percent or the words change.** A download
  reports every 256 KB; nothing downstream may rebuild per tick.
- **The scrape queue is ONE job** (done / total, running and failed in its detail); its
  cancel drops what is waiting. A mod PACK is one job too, its members not jobs of their
  own.
- **A job can carry PARTS** (`ActivityLog.set_parts`: `{title, detail, figure, progress}`,
  never logged, no part of the summary, emptied when it ends), and the page gives such a job
  **Details**, which opens them out as indented rows. The scrape job's parts are each game
  being scraped (`ScrapeQueue.running_items`: reading the file, asking ScreenScraper, or its
  files by `media_to_fetch`, each waiting / downloading / done / failed, named by
  `ScreenscraperClient.MEDIA_WORDS`) and a last "N waiting" row naming the next five
  (`SpawnMenu2D.scrape_parts`, pushed on `item_changed` and `progress`). Gaining parts is a
  change of the page's SHAPE (`+p`), or the row never grows its button.
- **Building 3D tiles is a job** (`MenuThumbBaker.ACTIVITY_KEY`, kind `build`): how many
  things wait to be BUILT (no copy to read), which is being built, or how long until the
  next (a slow kind rests 6 x 900 ms on a Quest), and Details naming them by `build_line`.
  The line holds a page the player has LEFT too, which nothing said: a Quest with thirty
  adapter mods and no previews in them spun the Power tab's tiles for minutes while the
  player looked at Electronics (2026-12-02). Cancel (`drop_builds`) lets the waiting builds
  go; a tile on screen asks again. The job leaves the page when the line is empty, and
  when the baker leaves the tree.
- **A held tile with no colors wears the palette** (`SpawnMenuSpawnView._mark_hold`): the
  speaker cable, the power rows and the extension cable open a picker when held and said
  nothing of it; the game tiles' mark is the one used.
- **Per-key cancel and retry** were added where a row needs them: `RommDownloader.cancel`
  / `retry`, `CoreDownloadManager.cancel` / `retry`, `FirmwareInstaller.retry` (it had
  `cancel`), each with a `*_queued` signal for a job that has to wait. A BIOS cell's cancel
  called `cancel_current()`, which stopped whichever firmware job was RUNNING: a cell whose
  file was still waiting stopped a stranger's download. A mod download has no retry here
  (its Download button is the retry).
- **`MenuStatusLine`** (`Scripts/UI/spawn_menu/menu_status_line.gd`), added by the shell
  under the page in both shells: the jobs' summary and a hairline that fills with them, a
  note in its tone's color for its time, an unseen failure, or nothing. Always the same
  height. It hears the record's signals and has a `_process` only while a timed note is
  up. The floating toast quad is gone from the spawn menu.
- **`MenuToasts` / `ToastPanel` remain** for the view-following HUD (`HudToasts`: netplay,
  update available, and now how a job ENDED while the menu was closed,
  `SpawnMenuController._say_outcome_on_hud`) and for the memory card panel's own stack.

Checks: `activity_tests` (the record and the line); `DevTools/room/activity_look_probe`
(windowed, made-up jobs; `--theme`, `--size`, `--page`); `DevTools/perf/download_ui_probe`
times a job's tick.

**Progress on the thing itself.** A game's tile wears a `ProgressRing` round its percent
while it comes down, and a pause mark with an empty ring while it WAITS behind another
download (it looked like any game still on the server; `RommSpawnSync.is_waiting`, read
from the job). A rom row says "waiting" and a press takes it out of the queue
(`RommDownloader.cancel(rom_id)`). The scrape button tells being scraped NOW from waiting
(`ScrapeQueue.is_running`; both were an hourglass emoji). A core's row button reads the
percent, and a mod's tile and open page say "Downloading 42%": the LABEL is written at
each new percent, the tile is not built again. A core row's cancel is on the Activity page,
not the row: every click on the panel arrives twice, so a press there cannot mean cancel.
`game_menu_probe -- --romm --downloads` shows a tile at 42% and one waiting.

**The services that fetch are the `Library` autoload's** (`LibraryServices`,
`Scripts/Data/library/library_services.gd`): the RomM catalog and downloader, the core
and firmware downloaders and the scrape queue, with the one RomM config, cache manifest,
scraper config and gamelist manager they share. They were children of the menu, which
leaves the tree with the player on EVERY room change, and each stops its work when it
leaves the tree: a download was cancelled by walking through a door, its job left
"running" on the record for ever, and a menu built again threw them all away. The menu
TAKES them (`SpawnMenu2D._init_*`, `cores_view`) and must connect METHODS to them, never
lambdas. Made on first use (`Library.ensure()`), not at startup: BootScene may still be
moving the data root. `activity_tests` `library/` reads the menu's source for a `.new()`
or `add_child` of one. Still the menu's: the RomM SYNC QUEUE (`options_view`; a menu
built again drops syncs that had not started) and `AutoScraper`. A real download carried
through a room change has not been run: OWED.

**The Activity page** (`SpawnMenuActivityView`, the tenth built-in page, id `activity`):
RUNNING (a bar, a figure, Cancel where the job gave one; more than `FOLD_PAST` of a group
are one row with Show all / Cancel all), NEEDS ATTENTION (why, Retry where given, Dismiss;
kept until then) and FINISHED (Clear finished). A job that only MOVED is patched in its
row; the rows are built again only when their shape changes (`_shape_now`), once a frame,
and never out of sight. Showing the page marks the failures seen.

- `activity` and `about` are the rail's FOOT (`"foot": true` in `SpawnMenu2D.PAGES`); a
  mod's rail pages go above them. `MenuThemeCatalog.PAGE_IDS` names the same ten.
- **Its button says the summary** (`MenuShell.set_activity`): on the rail a `ProgressRing`
  (`Scripts/UI/widgets/progress_ring.gd`) round the glyph and a count at the corner, red
  with the number of failures nobody has looked at; in the Top shell the tab reads
  "ACTIVITY (3)" or "(! 1)". Pressing the status line opens the page.

## Media as tiles (2026-12-01)

A book, a tape, a DVD, an album (as a CD, a cassette or a record) and a poster are tiles in
a theme with `spawn_tiles`, as a game is: a baked picture until the thing itself stands in
the tile's box, and pressed, it flies out to the room.

- **A medium has a spawn token: `media:<kind>:<path>`** (`MediaTokens`,
  `Scripts/Data/library/media_tokens.gd`; kinds `book video dvd cd cassette record poster
  case_cd case_dvd`). It had none, each was a path on one of eight signals, so its row
  could be nothing but a line of text. With a token, everything a spawn tile does is the
  SAME code: `_as_spawn_tile`, the baker's token jobs, `MenuTileStage.assign_token`, the
  saved copy, `SpawnFlight`. It names a file on this machine: never shipped
  (`_collect_tile_tokens` leaves them out), saved or sent.
- **`SpawnMenuController._spawn_medium(token, capture)` makes every medium**, for the room
  or for a picture; the eight `_on_spawn_*_requested` handlers call it, so a row and a tile
  make the same thing. A case for a picture is `for_picture` (closed, empty), as a game's.
- **The grid is pooled** (`_add_media_tiles`, a `VirtualRowList` with columns): a tile is
  made a spawn tile the first time it is bound and only re-pointed after that
  (`_bind_media_tile`); on a scroll the baker keeps only what is on screen (`keep_only`).
  `spawn_menu_tests media_tiles/` holds 5000 tapes to a few dozen tiles.
- **A CD and a DVD follow the games' rule** (`AppPrefs.tile_spawns_disc`): the tile is the
  case and its corner button the bare disc, or the other way about
  (`media_tile_kind` / `media_other_kind`). The corner's spawn flies out as a copy of what
  it made (`note_press(btn, false)`). Delete is the tile's other corner, two taps as before.
- **The baker waits for a medium's own pictures** (`_await_late_art`): a disc's label, a
  tape's sleeve and a book's cover are decoded off the main thread after the thing enters
  the tree (`MediaLabelLoader.is_busy`, `PDFBook.picture_pending`); stopped and copied two
  frames in, it was a blank disc for ever. A medium's token key holds its file's time, so a
  changed cover is another picture.
  **The wait is by the clock (`LATE_ART_SECONDS`, 20 s) and a thing whose pictures never
  came is not kept** (2026-12-06): it was 180 frames, and a book reported EVERY page being
  rendered, the fifteen fetched ahead included, so a book never read before (one just
  downloaded from Kavita) was taken with its "Loading page" cover and saved that way for
  good. `PDFBook.picture_pending()` is now its file still opening or one of its two boards'
  pages; a give-up frees the thing, saves nothing and fails the job for the session
  (`book_tests preview/`). A book's key carries `|cover`, so pictures made before are made again.
- **The Books tab has a side per server that is set up** (2026-12-06, Komga added 2026-12-08): a row of chips
  under the media's own, "On this device" (the books folder), "Kavita" and "Komga"
  (`_populate_books_tab`'s `BookSources`, `ChipBar.plain_chip`), each with the page to
  itself; Kavita was under every book of the folder. The side last shown is
  `AppPrefs.books_source` (a pick whose server is switched off shows the folder and is kept). Each
  browser (`MediaBrowser`) stays in the tree on the folder's side, hidden
  (`shown`), so a download carries on, and asks its server nothing until its
  side is opened. None set up, there are no chips. **OPTIONS > Connectors** (2026-12-08) is one chip over
  the RomM, Kavita, Komga, Jellyfin and Subsonic pages (`SpawnMenuOptionsView.TAB_GROUPS`, the spawn tab's `ChipBar` groups;
  the Classic theme's wrapping pills show all five), each server its own page with its logo (Jellyfin's, and Navidrome's for Subsonic). The Videos / DVDs /
  Cassettes / CDs / Records tabs have the same chips for Jellyfin and Subsonic (and the Posters tab, for those and Kavita, Komga and RomM: `RemotePosters`) (`_populate_media_tab`, `MediaServerBrowser`, docs/dev/media-servers.md); a tab
  already showing is built again when the player comes back from OPTIONS with a server switched on or off (`_refresh_media_sides`, by what is set up, never by
  a folder rescan), and a server switched on with no sign-in says so in a hint (`MediaHint`). `spawn_view` names no browser class (a cycle): it loads the scripts. `spawn_menu_tests books_sides/`.
- **The Books tab's head does not scroll** (2026-12-06): the tab is a box of `Head` (the
  two sides' chips, then Kavita's back / title / reload / tiles-or-rows / filter / status,
  `KavitaBrowser.pin_head`) over the `List` scroll, as the games' toolbar is kept above the
  games. Kavita's header button swaps tiles for rows from what the page already holds
  (`AppPrefs.book_tiles`, `_set_tiled`); a theme without tiles has rows and no button.
- **Kavita's pages on the Books tab are the same tiles** (`KavitaBrowser`, 2026-12-06): the
  libraries, a library's series under their covers and a series' books, one pooled grid a
  page. A book's tile says where the book is as a game's does: its cover with a keep-a-copy
  corner where Kavita serves its pages (press = read it from the server), dimmed under the
  download glyph where it must come down first (EPUB), a percent in a `ProgressRing` while
  it does, and **a copy on this device stands in the tile as a book**
  (`SpawnMenuSpawnView.stand_on_tile` with its `media:book:<path>` token, the Books tab's
  own stage), with delete in its corner. `stand_on_tile(tile, hole, art, "")` takes the
  thing out again: a pooled tile calls it at every bind. A right-to-left book leaves as a
  copy of what was made (`note_press(tile, false)`), since the one standing was built left
  to right. Books of a series that share a title are named by their volume first
  (`_name_apart`). `kavita_tests tiles/`; `game_menu_probe -- --tab=Books --live
  --kavita=<library> [--kavita-keep]` shoots the pages against the server OPTIONS > Connectors > Kavita
  names (seen 2026-12-06 on a desk: four libraries, five series, a PDF kept and standing).
  A headset and a Quest OWED.
- In a theme without tiles (Classic) the rows are as they were.

`game_menu_probe -- --tab=CDs` (Videos, Records, Tapes, DVDs, Books, Posters) shoots a tab
on the 3D panel with the things standing in it. Seen with one album and two videos; DVDs,
books and posters have not been looked at (none on the dev machine), nor a headset.

## A game's medium by its file (2026-12-08)

A system whose games came on several media chooses each game's by its file:
`MediaForm.kind_for(systemid, rom_path)` (`Scripts/Data/library/media_form.gd`) is
`cart`, `tape`, `floppy525`, `floppy` or `disc`. With no rows for a system it is the
system's one medium (`system_kind`: a disc system's disc, `FLOPPY_525_SYSTEMS` the
5.25-inch disk, `FLOPPY_SYSTEMS` the 3.5, else a cartridge), so nothing else changed. The
game ships the C64's rows (`crt` cart; `tap`, `t64` tape; `d81` the 3.5-inch disk, since a
1581 disk is one; `d64 d71 d80 d82 g64 g41 x64 nib nbz prg p00` the 5.25; anything else the
system's); an `.m3u` is its first entry's; mods add rows with `register_media`'s
`extensions`.

Everything that shapes a piece asks it: `SpawnForm.is_disc`, `FloppyShell.cart_body` (the
5.25 or 3.5 body, else none), `MediaDimensions.cart_size` (a tape is
`MediaForm.TAPE_SIZE`, a C64 cartridge 68.47 x 88.87 x 20.1 mm) and `ModCartShells`
(a shell row's `kinds`). The spawner and the tile baker set `RetroCartridge.media_kind`;
the room saves it as `medium` on a several-media system's pieces only, and an entry
without it is worked out again in `_ready`. A tape piece wears `CompactCassette` as
`TapeShell` (head edge -Y, side A +Z, its title on side A's paper, the scraped label on
`LabelA`). Slots filter by it: `RetroSystemModel.accepted_media_kinds()` on a console's
own slot (`RetroSystem._takes_media_kind`), a unit row's `media_kinds` on its bay.
Tests: `spawn_menu_tests form/`, `bay_tests floppy/`, `mod_tests media/` and `cartshell/`.

## Menus drawn over the room (2026-12-22)

An open spawn menu or object menu is never covered by the room: `MenuOnTop`
(`Scripts/UI/widgets/menu_on_top.gd`), OPTIONS > General > "Keep Menus in Front"
(`AppPrefs.menus_on_top`, default ON). A menu calls `MenuOnTop.watch(panel)` when it is shown
(`FloatingObjectPanel3D` does it for every object panel) and nothing else.

- **Only while something is in the way.** Ten times a second, and at once on opening, the volume
  from the eye to the panel is asked for bodies (world, pickables, pointer bodies). Not counted:
  menus, the player, the seat sat on, hidden things, what a HAND holds (a thing in a socket
  counts). It lets go after 0.3 s clear. With nothing in the way nothing is altered.
- **It is `z_clip_scale` (0.1), not `no_depth_test`**: only the depth-buffer value moves, so the
  menu keeps its place in each eye, and its panel, cards, grip and bin still sort among
  themselves. `depth_draw_mode` goes to ALWAYS with it, or nearer glass drawn later blends over.
- **Each open menu has a state of its own** (`is_on_top(panel)`; it was one for all until
  2026-12-24, and an object's menu left open in a wall kept the spawn menu flat for eleven
  minutes). One standing IN FRONT of a menu that is over the room goes over it too, or the farther
  one would be drawn on it. Lasers and EMPTY
  hands are scaled too; a hand holding something is not. A hand's shared material is copied,
  never altered.
- **Its shaders are kept** (`MenuOnTop.prepare`, called as the menu is built; 2026-12-24). Both
  settings are part of a material's shader, and Godot frees a built-in shader with the last
  material that uses it, so EVERY covered opening compiled 36-44 pipelines: 34-72 ms, 1.3-1.7 s
  the first time. A hidden copy of each kind of material, in both states, holds them; a kind met
  later is held from its first use. The menu's dropdown panel is built with the menu for the same
  reason. `menu_on_top_probe -- --time` fails on any covered opening that compiles something a
  frame waits for.
- **Live 3D tiles go flat while THEIR menu is over the room** (`_hidden_reason`): the obstacle would show through
  their holes.
- **The laser meets the menu first**: the bodies of EVERY open menu gain physics layer 26 (`MenuOnTop`) meanwhile;
  `function_pointer.gd` (LOCAL PATCH), `InteractionResolver` and the wheel ray ask it before the
  room. A new pointer path must go through `MenuOnTop.pointer_mask` or `menu_hit`.
- Limits: in stereo the eyes see the menu BEHIND what it is drawn over (pull it closer by its
  grip); a thing with no collision does not set it off; an object menu left open behind a wall
  shows through it; a held thing is drawn over while it is on; an empty hand BEHIND a menu that is
  not over the room shows through it while another one is.

`menu_on_top_tests`; `DevTools/room/menu_on_top_probe` (windowed, Forward+ and
`--rendering-method mobile`; each leg has the option off as its control). OWED: a headset (stereo
comfort, real hands and controllers) and the cost on a Quest.

## Checks

`menu_layout_tests`, `spawn_menu_tests` (`previews/`). Windowed probes: `DevTools/room/menu_look_probe`
(`--out --only --size --theme --mods --games --pictures`), `DevTools/room/game_menu_probe`
(`--games --game --press --live --orbit`).

OWED: a headset and a Quest for all of it (legibility, the rail, tiles, the boxes' cost and
look), pointer clicks on the pop-out card, the curved panel, scrolling with live tiles.
- **Tile pictures are compressed too** (2026-12-03): shipped ones import VRAM Compressed with no
  mipmaps (`texture_import_tests thumbs/`: re-check the `.import` after `menu_look_probe --ship`,
  which writes new ones that Godot imports Lossless), baked and saved ones go through
  `MediaArtCache.compress_flat` on a worker. A quarter of RGBA8 each.

## A size inside a scroll never comes from the row's own width

The scroll bar takes 34 px of the width, and it comes and goes with the content's HEIGHT. The SCENE tab's room cards took
their height from their own width (16:9), so at some menu sizes the bar and the cards chased each other for ever inside
one frame: containers sort through the deferred queue, the queue filled, and Godot aborted (a crash on opening the tab,
2026-12-26; "Message queue out of memory", or nothing at all in the log). Work the size out from the SCROLL's width with
the bar always taken off, as `SpawnMenuSceneView._fit_room_cards` and `MenuSettingGrid._columns_for` do.
`room_options_tests cards/` sweeps the menu's height at four widths.

## A seated part left behind in front of the menu (2026-12-26)

A thing built for a tile (no shipped copy) is moved from the picture stage to its tile with its sockets still holding
(`MenuThumbBaker.keep_seats`). What a socket holds is placed by a grab driver in the WORLD's frame, and the thing is stopped, so
the driver put a PC's side panel back where the picture was taken, full size. `rest_drivers` unhooks them in `_hand_over`. Shipped
copies have no drivers: reproduce with `XENU_NO_TWINS=1` and `game_menu_probe --system=<id> --live`. `menu_layout_tests stage/`.
