# reStella View: the Satellaview's broadcast, inside RetroXR

reStella View (<https://github.com/XargonWan/reStella-View>, its wiki pages Protocol, Data-formats, SatellaWave
and Build-your-own-client) is an open Satellaview-style service: one global station and one UTC schedule, published as
static JSON on GitHub Pages (`https://xargonwan.github.io/reStella-View/api/v1`). The station publishes HASHES of the
programmes it airs and never a ROM: every file is `source: user_provided`, matched against the player's own dumps.
RetroXR's client follows the same protocol rules as the reference clients (the Go client in that repo's `client/`, the
130-line `docs/examples/minimal_client.py`). Added 2026-12-19.

What the player sees: the Satellaview unit's menu gains a **BIOS section** (the BS-X BIOS and every ROM the current
schedule needs, each Verified / Found, not verified / Missing), a **RomM row** when a RomM server is configured, the
**programme guide** (a book on the Satellaview card of the spawn menu), and a **short note at power-on** naming the
programmes on air they cannot receive. RetroXR's Satellaview has no bezels (the Go client draws them; here the BS-X runs on the
room's own TV).

## Where things are

| what | file (`RetroXR/Scripts/Data/satellaview/restella/` unless said) | pure? |
|---|---|---|
| ISO weeks, the fallback loop, what is on air | `restella_schedule.gd` (`ReStellaSchedule`) | pure |
| the player's files, by hash (copier header stripped, ZIPs read, size+mtime memo) | `restella_local.gd` (`ReStellaLocal`) | pure (reads files) |
| Verified / Found / Missing, the boot sentence, the panel's words | `restella_status.gd` (`ReStellaStatus`) | pure |
| the programme guide EPUB | `restella_pamphlet.gd` (`ReStellaPamphlet`) | pure (writes one file) |
| the on-disk cache and when each file is due | `restella_cache.gd` (`ReStellaCache`) | pure (reads/writes the cache) |
| one refresh, through an injected fetch | `restella_sync.gd` (`ReStellaSync`) | pure |
| matching against the synced RomM index, on-demand ids, where a BS-X save goes | `restella_romm.gd` (`ReStellaRomm`) | pure |
| everything off the main thread, as one function | `restella_refresh.gd` (`ReStellaRefresh`) | pure |
| **the only network code**: HTTPS GET of one station file | `restella_https.gd` (`ReStellaHttps`, on `RommHttp`) | network |
| the shell: tuning, the worker job, Activity, RomM downloads, the warning, reopening guides | `restella_service.gd` (`ReStellaService`, `Library.restella()`) | shell |
| the tuner (gates the network), the unit's menu rows | `Scripts/Objects/systems/satellaview_panel.gd` (`SatellaviewPanel`), `expansion.gd` `options_*` | shell |
| the guide on the spawn menu | `spawn_catalog.gd` (`satellaview` row `restella_pamphlet`), `spawn_menu_controller.gd` (the `restella_pamphlet` arm) | shell |
| the guide coming back with a saved room | `scene_persistence.gd` `_load_book` | shell |
| BS-X saves to RomM | `memory_card_controller.gd` `on_sram_flushed` -> `ReStellaRomm.route_flush` -> `RommSaveSync` | shell |

## The satellite module is the gate

**reStella goes on the network only while a Satellaview is bolted under a Super Famicom.** The unit's face
(`SatellaviewPanel`) already follows its console through the unit's `host_changed`; it calls
`ReStellaService.set_tuned(self, host != null)`, and `_exit_tree` / `_enter_tree` keep that true across a reparent.
With nothing tuned, `_params` never hands the worker a sync and `ReStellaRefresh.run` refuses one anyway (two locks,
each with a test): the BIOS section, the guide and the status are computed from the cache. A player with no
Satellaview plays their BS ROMs exactly as before, offline. While tuned, a 15-minute timer asks for a refresh and
`ReStellaCache` decides what is actually fetched.

## Network and cache

`user://restella/cache/` holds one file per resource (`schedules/2026-W51.json` -> `schedules_2026-W51.json`) and
`meta.json` (`{rel: {fetched_at, failed_at, revision}}`). The protocol's order: the index first (an unknown
`protocol_version` stops the refresh), then the station, the catalog, the fallback the index names (a name with a path
in it is ignored) and this ISO week and the next when the index lists them. Periods: index 30 min, a week 3 h, the rest
6 h; a failed file waits 10 min. A week is never replaced by a LOWER `revision` (rule 5). Writes are atomic
(`AtomicFile`), weeks that ended are pruned, a body over 8 MiB is cut off while it streams. HTTPS only (plain HTTP only
to localhost), three attempts with 1 s / 2 s backoff, RommHttp's timeouts. A request carries nothing about the player:
it is a GET of a public file. Offline is the normal case: the cache answers, and the panel and the guide say "offline:
the last schedule received". No cache at all still makes a guide, which says nothing was received yet.

**Never on the main thread.** One job at a time on the worker pool (`BackgroundTask`): the refresh, the hashing of
the player's files (`user://restella/hashes.json` memo: a second scan of 200 ZIPs took 159 ms against 3.2 s the first
time, measured with the live probe), the RomM match and the EPUB. The main thread gathers the paths (data root, the
core's system folder, RomM index files) and applies the answer. A refresh is an Activity job, `restella:sync`
("Checking the station...", then "N files updated", "Up to date", "Offline: the last schedule received is used", or a
failure).

## The BIOS section

The Satellaview unit opens the generic `ObjectOptionsPanel`; `RetroExpansion.options_info/choices/choose` hand the
question to the unit's face, and the face to the service. The rows are `ReStellaStatus.panel_rows` (pure, tested):

- `BIOS (required)`: `BS-X.bin` in snes9x's system folder (`FirmwareRequirements.destination`), Verified (1 MiB, the
  `Satellaview BS-X` title at 0x7FC0, copier header ignored, or a station-pinned SHA-256), Found, not verified (with
  why), or Missing (with where it goes; never where to get one).
- `reStella View`: the week, the fallback loop, offline, or "Not connected".
- the counts, then every programme of the current schedule worst first: Missing (region, revision), Found, not
  verified, Verified (local or on the RomM server). Past 40 rows the rest are one counting row.

The local scan reads `roms/satellaview/` (where RomM downloads of a programme land too).

## RomM, on demand

Nothing here talks to RomM to match. `RommCatalog` already keeps each synced platform as `index.jsonl` with
`sha1_hash` / `crc_hash`; `ReStellaRomm` reads `satellaview`'s and `snes`'s and matches by SHA-1, else CRC32 + size.
A programme RomM holds counts as present (Verified, on your RomM server), so it is not in the boot warning.

The RomM row (only with a server configured): "RomM: N of this schedule's ROMs are on your server", **Off / On
demand**, with a note saying each programme is downloaded shortly before it airs, one at a time. On demand is the
default (`ReStellaService.ARMED_DEFAULT`: no `romm_armed` in `user://restella/settings.json` means on; a saved choice is
kept, `armed_from`). While on, every status computes `ReStellaRomm.due_downloads`: the RomM-only files
of what is on air now or starts within 2 h, each asked of the EXISTING `RommDownloader` once a session, with the
SPAWN tab's Activity rows (`romm:dl:<id>`). A downloaded file is local the next status. Nothing is fetched from
anywhere but the player's own RomM server, and never the whole catalogue at once.

A RomM entry's NAME is never trusted (on the player's server rom 16465 is titled "Sutte Hakkun - 98 Fuyu Event
Version" but its only file is the plain "Event Version", sha1 6b0f69…; the real 98 Fuyu is rom 16462). Each due id
carries what it must be (`ReStellaRomm.expected_files`, status `due_expect`: the catalog programme whose ROM has that
row's SHA-1, else CRC32 + size, and its SHA-256): the Activity row and the log name that programme, and when the
download ends the file is kept only if its content SHA-256 is one of those (`ReStellaRomm.download_matches`, ZIPs read,
copier header stripped). A mismatch is deleted, its row fails with "Your RomM's file is a different ROM, not this
programme: removed", and it is not asked again that session.

## Two schedules: World and Japan

The station publishes the same timeline twice (`schedules/world/`, `schedules/jp/`; the unprefixed paths are the Japanese
one, kept for old clients). In World, content with no English version is replaced by blocks of English programmes
chosen by the scheduler. The client follows ONE of them, by one rule shared with the launcher and the Go client
(`ReStellaBios.variant_for`):

1. A manual setting (`world` / `jp`) is final.
2. `auto`: Japan when the system language is Japanese OR the BS-X BIOS in use is a known Japanese dump; World otherwise.
3. A BIOS is identified only by SHA-256 against `station.json` `bios` (`ReStellaBios.table`: the built-in rows, then the
   station's over them). A hash in no table says nothing about its language; it is never guessed from a name or header.

The choice is the first row of the Satellaview card (**Schedule: Automatic / World / Japan**, saved in
`user://restella/settings.json`, `schedule`). Only the followed variant is fetched (`ReStellaCache.effective_variant`; an
index without `variants`, an older station, is the flat layout). The card's *Schedule* line says which one and why.
`ReStellaStatus.check_bios_file` reports a shell as VERIFIED (known dump, with its language), FOUND (a BS-X whose hash is
unknown) or MISSING.

A schedule chosen while a refresh is under way is applied when it ends (`_queue` keeps it), and until the status
made for it lands the *Schedule* line reads "updating… (Japan)" (`ReStellaStatus.rows_for_setting`), never the old one.

## One BS-X cartridge per BIOS language

Each language of the BS-X shell is a cartridge of its own: Japanese, English and the DRM-free English build. The
Satellaview card lists all three every time (`SpawnCatalog._bsx_items` over `ReStellaBios.cart_rows`):

- The first row is the unit's own (`expansion:bsx_cart`, its shipped menu copy, the BIOS line when `BS-X.bin` is
  missing): the cartridge with no shell of its own, which runs the core's `BS-X.bin`, named for the language that file
  is ("BS-X (Japanese)"), or "BS-X" when its hash is unknown.
- Each other language is `as:bios_<kind>:expansion:bsx_cart`. Its shell is the first file of that kind, by hash, in
  the core's system folder (`system/snes9x`) then the satellaview ROM folder (`ReStellaBios.kinds_in`, main thread,
  memoised by size+mtime, so the card never waits on the background status). Not found: the row shows "BIOS missing:
  BS-X (En).bin (put it in ...)" with both folders, and a press only says so (Activity note); nothing spawns, because
  a cartridge with no shell would run `BS-X.bin` under another language's name.
- The spawned cartridge's `rom_path` is its shell (booted through the `expansion_rom:` subsystem pairing), its label
  and name in the room are "BS-X (English)", and its battery is `bsx_cart_en` (`ReStellaBios.unit_save_key`; RomM
  slot `unit:bsx_cart_en`). Japanese and an unknown shell keep `bsx_cart`, so no battery written before is orphaned.

Kinds come from the built-in table (`ReStellaBios.KNOWN`); a dump the station adds later is recognised by the status
pipeline (which reads `station.json`), not yet by the card.

## Translations and MSU-1 packs

`ReStellaStatus.check_rom` hashes only a manifest's ROM; an MSU-1 pack's `.msu` (`role: data`) and `.pcm`
(`role: audio`) are looked for beside the found ROM by exact name and size, as the Go client's `resolve.Check`. Missing
music never makes a programme MISSING (the card says "MSU-1 music incomplete"), a renamed or zipped ROM is booted
from a linked tree (below), and RomM matches the ROM only. A ZIP's companions are looked for beside the archive
(`zipped`; the Go client calls them all missing). `load_mode: rom` games are looked up by name in the snes ROM folder, never
by hashing it. The guide marks a translation World airs in an original's place "[English translation]".

Companions are verified in the background (`ReStellaCompanions`, Go's `resolve/verify.go`): a status only LOOKS UP
a companion's SHA-256 in `user://restella/companions.json` (keyed by path, checked against size and mtime) and calls it
Unverified, Verified or Bad. A status reporting some pending (`companions_pending`) makes the service queue one
`verify` job: `ReStellaRefresh` streams each pending companion of the schedule's packs through SHA-256 on the worker
(1 MiB chunks, abortable), stores it and checks again; a pass never asks for another (`ReStellaService.needs_verify`),
and only files beside the schedule's pack ROMs are read, never the console's library. A Bad one is in `audio_bad`, not
in `companions` (never handed to the core), and the card says "N file(s) are not the published ones and are left
out"; a companion the station publishes no hash for stays Unverified and asks for no pass.

MSU-1 packs come from the player's own RomM (`ReStellaPack`, Go's `romm.FetchPack`). With on-demand downloads on, a
programme on air or starting within `ReStellaRomm.HORIZON` whose music is missing beside its ROM (or whose ROM is on
RomM only) and whose ROM the RomM index holds is due as a pack (`ReStellaRomm.due_packs`; its ROM is then dropped from
the plain `due` list). The service fetches each once a session on the worker: `/api/roms/<id>` for the entry's file
list, then every file by id (`/api/roms/<id>/content/<name>?file_ids=<n>`, never the entry's zip), into
`<satellaview ROM folder>/<ROM name without extension>/` under the manifest's names (`ReStellaPack.pack_dir`: one
game a folder, the layout RomM uses for a multi-file game; `SystemInfo` satellaview has `folder_content`, so
RomLibrary lists the folder as one row and the ROM inside is the content, companions beside it). The ROM is kept only if its content SHA-256 is the
published one, a companion only with its exact size and SHA-256; a mismatch is deleted, an absent one reported
missing, a file already right is not fetched again; caps 16 MiB per ROM, 2 GiB per track. An entry with no files of its
own falls back to the plain ROM download. Requests go only to RommConfig's `base_url` with its auth headers
(`ReStellaPack.romm_api`); `named_files` also looks in `<snes dir>/<programme id>/`, where older builds kept packs
(they are not moved: no ledger says they are ours). Each pack is an Activity row
(`restella:pack:<id>`). Tests drive `fetch` with an injected fake RomM (`FakeRomm`); `romm_api` over a real socket is
not exercised by a test.

A renamed or zipped pack ROM boots from a tree under the pack's names (`ReStellaLaunch`, Go's `resolve.Launchable`):
at power-on a Super Famicom asks `ExpansionLaunch.msu_content(cart_rom, content)` (only when no broadcast was staged;
`cart_rom` is `rom_path` before `_resolve_content` unpacks it), which calls `ReStellaService.launchable`: the cartridge's
file is hashed once a session (one ROM, at most 16 MiB, on the main thread) and matched by content to a cached
catalog manifest with companions; companions' states come from the background memo, never hashed here. A ROM under
the pack's name with no Bad track boots as it is. Otherwise `user://restella/msu/<sha256[:16]>-<names key>/` gets the
ROM (symlinked, or written out of the ZIP) and every good companion SYMLINKED under the manifest's names (a Bad track
is left out), and that path is booted; `rom_path`, SRAM and the player's files are unchanged. Godot has no hardlink API
and tracks are never copied. Where `DirAccess.create_link` fails (Android, Windows without symlink rights) the small ROM
alone is copied beside its tracks under the pack's name ("beside"), never over another file of that name, and not at
all with a Bad track (then it boots as it is, silent). Tested in `launch/`; not run in the real emulator.

## Translation patches: the English BIOS and translations made from your originals

What a file of the satellaview folder is comes from its content (`SatellaviewMedia.kind_of`, memo per path+size+mtime):
a dump in the BS-X BIOS hash table or carrying the "Satellaview BS-X" header is the shell (spawns as `bsx_cart`), a
`.bs` or a `.sfc`/`.smc` with a BS header Snes9x accepts (`BsxPack.is_pack_image`) is a Memory Pack, any other
`.sfc`/`.smc` is a standalone game (a translation, an MSU-1 pack) that spawns and boots as a Super Famicom cartridge
(systemid `snes`, the snes core). Used by the spawn menu, the thumbnail baker, the shelf rows, the scrape queue,
`MediaDimensions.cart_size` and the cartridge's pack panel; suite `restella_tests` `media/`.

Port of reStella View f1cb277, d3d4851, a738e66, a028537 (last Go commit ported: 550de74). `ReStellaFanPatch`
(`restella_fan_patch.gd`) fetches, verifies and applies third-party English patches to the player's OWN files; the
BPS applier and the header checksum fix are `ReStellaBiosPatch.apply_bps` / `fix_checksum` (Go `biospatch`).

- Where the patches come from. The Go client embeds them; their authors state no licence (each `LICENSE-NOTICE.md`
  in the station's `station/translation-patches/` says "No licence found"), so RetroXR does not ship them. Like the
  station's other files they are fetched only while a Satellaview is tuned, from the station's repository (raw GitHub,
  beside their licence notices): the manifest's `patches[].url` for a programme, `PATCH_BASE` + the patch's path for
  the BIOS (the author's own archive on project.satellaview.org as fallback, archive and member hashes checked). A
  patch is kept in `user://restella/patches/<sha256>.<bps|ips>` only if it hashes to the published SHA-256.
  `ReStellaHttps.fetch` takes absolute `https://` URLs for this (their own host, one connection kept).
- English BIOS. A Japanese BS-X BIOS whose SHA-256 is the No-Intro Rev 1 (`3ce32149...`) becomes English on the worker:
  LuigiBlood's v1.3 BPS (output `a49827b4...` checked), then our header checksum fix (`35a2a862...` = "BS-X (En)
  (DRM-Free)" checked), cached as `user://restella/translated/bios/<sha256>.bin`; the town staging
  (`ReStellaBiosPatch.boot`, Go `town.BootBIOS`) reads that, then applies the text fixes as before, so the copy in
  `user://restella/town/` is `a9f32dab...`. The player's file is never written. Any failure boots the Japanese BIOS
  as it is and the Activity log says why. Verified in a scratch run on the player's real Japanese BIOS (hashes above;
  188 ms for the BPS, 32 ms from the cache).
- Setting: card row "English BIOS (fan translation)" Automatic / On / Off (after BIOS text fixes; RomM is row 4).
  Automatic translates for the World schedule (`ReStellaBios.translation_on`), and a translatable Japanese BIOS counts as
  English for the automatic schedule choice unless the setting is Off (`ReStellaBios.boot_language`, Go
  `station.BiosLanguage`). The BIOS section has an "English BIOS" row (boots in English / ready / not ready and why),
  and a missing English cartridge shell says the Japanese one is enough.
- Translations from your originals (Go `resolve/patched.go`). A scheduled programme whose manifest carries
  `patches[]`, whose translated ROM the player does not have and whose Japanese original (`applies_to_sha256`) is among
  their ROMs (folders, ZIPs, RomM downloads) is made on the worker: patch fetched (tuned), applied to a copy, kept in
  `user://restella/translated/<result sha256>/<manifest ROM name>` only at the manifest's ROM hash. That folder is
  scanned like a ROM folder (refresh and town staging), so the status, the town export and later sessions find it by
  hash. The card says "made from your Japanese original with the <id> patch" per title and counts them; a title whose
  patch has not arrived says it can be made. Verified in a scratch run on the player's real originals (all 19 catalog
  translations, Dec 2026: BPS on BS dumps, a shared patch, a pack-dump `program_header` title): every result
  hash equals its manifest's. A standalone (`load_mode: rom`/`rom_patched`) translation made this way is then copied
  loose into the satellaview ROM folder as `<satellaview dir>/<manifest ROM name>`, where RomM files such games under
  its satellaview platform (SatellaviewMedia spawns it as a Super Famicom cartridge; its MSU-1 music is looked for
  beside it; `ReStellaFanPatch.place_standalone`). Copies an older build placed in the snes folder are moved there
  (`migrate_placed`: only ledger entries that still hash to what we placed, never over a file at the new path). Idempotent; a file of another
  hash at that path is the player's and is never overwritten. Each copy is listed in
  `user://restella/translated/placed.json`; when no manifest of the synced catalog publishes that result any more the
  copy is removed, only if it still hashes to what was placed. That withdrawal runs before placing, so a translation
  the station republishes (a newer patch, another `result_sha256`, the same ROM name: e.g. Albert Odyssey in fc0f37c)
  is made again from the original and replaces our old copy in the same pass (Go d5c98c1's "UPDATE" case: the Go
  client embeds its patches and needs a client update; RetroXR fetches them from the station, so it just remakes it).
  The old `translated/<sha>/` folder is left on disk.

## The broadcast (BS-X town)

A BS-X cartridge booted under a **tuned** Satellaview now receives the station's broadcast: a port of the Go client's
`client/internal/town` + `client/internal/bsx` (SatellaWave's "Export BS-X" subset), all pure GDScript in
`Scripts/Data/satellaview/restella/`:

- `restella_town.gd` (`ReStellaTown`): what is on air NOW, from the cached schedule. Welcome message (Satebo, Japanese
  for the `jp` variant), town status from the scheduled `town` state covering now (fountain, season, residents;
  fallback states mapped onto the current loop like its entries; this month's default with Dr. Hiroshi and Otakuman
  when none), one folder per slot (building, greeting) with at most 10 programmes on air now, each with its local-time
  window (a window crossing local midnight keeps its real end, 23:30-0:30, as the real BIOS accepts; only a day or
  more is clipped to 23:59, `end_clock`, Go 54b3488), its dialogue as description and "At home" unless it is a SoundLink game; one NPC folder
  per resident in the street, line rotating every two hours, seasonal greetings (Japan time). Listed only when every
  file is the player's own and found by SHA-256 (ZIP members read out of the archive); `load_mode: rom` games never.
  `stage()` writes it all, offline, from the cache.
- `restella_bsx_export.gd` (`ReStellaBsxExport`): the `BSX<LCI>-<n>.bin` files (32 KiB fragments), BS header
  handling, directory/town/map limits, the channel map `BSX0124-0.bin` (LCI 0124 never given to a channel).
- `restella_sjis.gd` + generated `restella_sjis_table.gd`: a Shift-JIS encoder (Godot has none) with Go's limits
  (`cut`, `dialogue`: 32-byte lines). The table is the WHATWG Shift_JIS index Go's x/text uses, generated from Python's
  cp932 minus PUA/U+0080/six best-fit mappings (`Tools/gen/gen_restella_sjis_table.py`); checked equal to Go over
  the whole BMP. A character outside it is 0x1A, as in Go.

Wiring: at power-on, when the subsystem load is not taken, `System` asks `ExpansionLaunch.broadcast_content`, which
for a `bsx` stack calls `ReStellaService.stage_town(rom_path)`: untuned, or not a BS-X shell (a memory pack booted
alone), changes nothing; otherwise the broadcast goes into `user://restella/town/` beside a copy of the shell
(`BS-X Town.sfc`) and that copy is booted, because libretro snes9x reads the broadcast from the directory of the
content (`g_rom_dir`). An empty `rom_path` (no shell of its own) stages the core's `BS-X.bin`.

A Memory Pack in the bay boots through the `bsx` subsystem (`retro_load_game_special`). RetroXR's snes9x (the
`retroxr` branch of RetroXR/snes9x, the core RetroXR ships) sets `g_rom_dir` there from the subsystem's FIRST path,
the shell, so that boot receives the broadcast too: `ExpansionLaunch.start_subsystem_content` passes its paths through
`ReStellaService.broadcast_paths`, which swaps the shell for the staged `BS-X Town.sfc` in `user://restella/town/`
and leaves the pack (second path, the `SetPackPath` flash with its battery and saves) where it is, uncopied. Untuned,
no shell or a failed export: the pairing is handed over unchanged (`ReStellaService.with_broadcast`, tested in
`town/pack:`). Stock snes9x does not set `g_rom_dir` on that load; RetroXR does not ship it.

Downloads go to the Memory Pack like SatellaWave's default, never PSRAM (Go 7c10cf5,
`ReStellaBsxExport.destination`): destination 3 (the pack's free space) up to 512 KiB, 2 (the whole pack) above.
Destination 1 (PSRAM) failed on "view now" with Error 09 in the real BIOS on stock Snes9x and the RetroXR fork.

Every text the town writes is pre-wrapped and indented (Go ef276ae, `ReStellaTown.apply_margin` +
`ReStellaSjis.margin`): the BIOS boxes have no inner padding, so each line starts with one space (a full-width space
for Japanese text), within the same byte limits; item descriptions (one line) are only indented. `dialogue` keeps a
paragraph's leading spaces and a glyph with no space before it costs no gap, as Go's `wrap`.

Program numbers start at 1 (`ReStellaTown.FIRST_PROGRAM`, Go `town.FirstProgram`): the real BS-X BIOS never lists
a file carrying program number 0 (SatellaWave's first allocation), so the first building would look empty.

Memory Pack dumps (Go 1cbe3ba, a718561): a dump of a whole pack keeps each programme in the 128 KiB blocks its
header bitmap lists (Tamori no Picross 8-13: 0x87 = blocks 0, 1, 2, 7), so the exporter gathers a non-contiguous
bitmap in pack order instead of reading the size linearly (`ReStellaBsxExport.program_blocks`; a contiguous bitmap,
an extracted file's old bitmap or a block past the file keep the linear read). A manifest file may select one
programme of a combined dump: `program_header` (offset of its BS header in the content, copier header stripped) and
`program_blocks` (bit i = block i, overrides a stale bitmap; the copy's bitmap then names its blocks contiguously).
`ReStellaTown.programme_data` hands the BS-X that programme alone (`selected_program` ->
`ReStellaBsxExport.select_program`), and a selector that finds no programme makes the ROM missing, in the town and in
`ReStellaStatus.check_rom` alike (Go `resolve.Check`). Covered by Go's cases and digests and by the town golden's
`dump.sfc` (first programme gathered, second by `program_header`, whole file by `program_blocks: 255`, a wrong
selector left out), the shape of the station's second-programme manifests (f82ad39).

A full Memory Pack with no BS header the BIOS accepts (an interrupted download erased its header block) would stop
the BS-X at "Error 08, Memory pack not correctly inserted" on every start. Before the subsystem load
(`ExpansionLaunch.start_subsystem_content`) `BsxPack.replace_unusable` renames such a pack to `<pack>.corrupt-<unix>`
beside it (kept, never deleted, no `.bs` so no shelf lists it) and writes a blank formatted pack in its place, as the
Go client's `libretro.LoadBSX`. Only an image of exactly 1 MiB is judged. The wiring itself is not covered by a test
(no fake libretro node with `SetPackPath`); `packs/` covers the rule.

Every town preparation advances a rolling revision (Go f87ff6b/47f92fa, SatellaWave's lastExportID): one byte in
`user://restella/cache/town-revision` (`ReStellaTown.REVISION_FILE`, kept outside the town folder each preparation
wipes), +1 per preparation, wrapping at 256, 1 when nothing usable is stored, saved only after a successful export.
It is the directory's first byte and the town status' bytes 1-2 (`export_id` in the broadcast dictionary); the golden
case `world_en_revision` checks the bytes against Go with revision 200.

The Satellaview card shows what the BS-X was last handed (`ReStellaService.offered_info`, Go 037be07/6d80606): a
"BS-X broadcast" row with the time, revision and programme count. The identity is `ReStellaTown.broadcast_key`
(variant + per slot the entry on air: content id, start, end), kept by `stage_town` and by every live swap that
delivered, and compared with `ReStellaTown.current_key` read from the cache at draw time, so it follows the clock,
not the refresh interval. When the schedule moved on, `ReStellaService.card_state` decides: a live swap that
delivered the new generation already moved the key (nothing to say), while the swap is due the row reads "Updating
to the programmes on air now.", and only a running town that could not be updated (the swap failed) gets "Live update
failed. Save your game, then switch the BS-X off and on to receive it." A console that is off restages at its next
power-on, so it gets no warning.

Below that row each file the town was handed is listed under the building it was really exported in (`<title> to
HH:MM`), and an export with no programme says "No native programmes exported at HH:MM" (Go 0c81cc6). A ready
programme's row says "BS-X files ready", or "standalone only" for `load_mode: rom` games, which play as a cartridge
and are never in the town's directory (Go f8189a0).

Residents (Go ae26b63, 923808c, 24f4a6f): `ReStellaTown.RESIDENTS` is the shared roster of ids and names only; a flag
is raised only for those (44/45 are script triggers). Lines come from the station's dialogue, `npc_<id>_1..n`
rotating one per 2-hour block, else `npc_<id>`, else a plain hello, in Japanese on the jp variant. Seasonal greetings
and Saint Lucy's Day for the Kimono Girl (13 December, Japan time) are prefixed by `festive_line`, as in Go. The
golden fixture carries rotating, single and broken (`npc_18_2` without `_1`) lines and a script id.

Event people (Go 5c62a9c): the schedule's `npcs` may also name Fisher Take (46) and Mr. Money (56/57/58,
`ReStellaTown.EVENTS`). They raise their town flag only, with no dialogue folder: the BIOS runs them itself (Mr.
Money pays 500/1000/5000G). The golden fixture raises 56.

Idle lines (Go 891cd7e, station data of 46a4fba): a building with nothing on air shows one of its slot's `idle`
lines instead of the greeting (`ReStellaTown.idle_message`), in the player's language else English, rotating every 2
hours; `{on_air}` names up to three titles the other buildings air now (filler and its own slot excluded), else "the
station interlude". The News Wall's news stand in World is such a building. The golden carries an idle and a
greeting-only empty building.

A programme's manifest may carry its own BS-X portrait (`mugshot` 0..16, Go 1c2e482): the first programme listed in a
building sets that building's face; out of range or absent keeps the slot's. Covered by the golden (a valid, an
out-of-range and a second-in-folder portrait).

Not done / known limits:
- The pack boot with the broadcast is not yet run in the real emulator from RetroXR (only the paths are tested).
- Live updates (Go 5e52cb9, 8dbe1e9, d0b8b81; `ReStellaLive`, `ReStellaTown.live_update`,
  `ReStellaService.check_live`): while the console a town was staged for stays powered on (`town_running_on`, called
  by `ExpansionLaunch` after staging), every minute and after every refresh that changed the cache the service
  compares the broadcast key with the one it handed the BS-X; when a programme started or ended, the next generation
  is exported into `user://restella/town.next` with the next revision (never the one the BIOS holds, else it ignores
  the change), an LCI the running generation used for other data is never reused, a dropped programme's fragments
  are carried one generation (a download under way completes), and the folder is swapped in place with Go's portable
  two-rename swap (Godot has no RENAME_EXCHANGE: the folder is missing for an instant, the core then finds no file,
  never a mix). The BS-X shows the new list once the player walks out into town and back home (BIOS evidence in the
  Go client). A swap that fails (Windows refusing to rename a folder with an open file) leaves the running folder as
  it was, is not retried for the same broadcast, and a reboot restages. Not run with the real BIOS in RetroXR.
- The Event Plaza (slot `event_plaza`) is left out of the directory while nothing is on air there and no plaza
  building is on air (Go 076fcef, 2f92623).
- Linked include files (Go c50650a, f93335e, c1ecffc, 4d8882c): a file's `includes` (one level; a nested chain is
  refused, as Go and the Python launcher's 899faf2 do) are linked through the last bytes of each directory entry,
  listed in one extra hidden "Include" folder, and come before their parent in the channel map. Only the exporter
  has them: no station data feeds them yet (Go `town.Build` never sets any), so they are checked against Go's
  `bsx.Export` alone with `Tests/fixtures/restella_town/export_fixture.json` -> `export_golden.json` (same script).
- Shop item records (Go bade108, c780fff): a folder with purpose 1 lists `items` ({id, name, desc, usage, price,
  one_use}, `ReStellaBsxExport.item_entry`, 171 bytes each, the price as twelve digits) and never files; mixing them
  or a price over twelve digits fails as in Go. Each item is also listed in the channel map, as a file channel
  1.3.0.0 with LCI 0000 before its folder's files, as SatellaWave does (Go 8fc96c7). Exporter only, like includes (no station data carries a shop yet);
  the exporter golden has a shop (English and Japanese items) and both refusals. Python's 66b43a3 (shop items in the
  SatellaWave repository XML) is a launcher-only path.
- ROM item shops (Go a34b171): the four sellers the BIOS knows (`ReStellaTown.SHOPS`: building 8 Convenience Center
  6-24, 6 Beach House 9-19, 20 Sewerage 21-3, person 1 Dr. Hiroshi 13-18, JST, editorial hours) get a shop folder
  (purpose 1) while open, each with one text-only souvenir (`SOUVENIR_PRICE` 100, texts from the station's
  `shop_<key>_*` dialogue; no item text = closed). The BIOS adds its own ROM items to these folders; ROM items are
  never broadcast. Dr. Hiroshi raises his flag in place of the last of five residents and gets no chat folder. The
  golden fixture opens the Convenience Center.
- **Not run in the real emulator from RetroXR.** The files are byte-exact with the Go exporter
  (`Tests/fixtures/restella_town`, regenerated by `Tools/gen/gen_restella_town_golden.sh <reStella-View checkout>`), and
  the Go/Python export was verified in RetroArch + snes9x earlier, but no BS-X has been booted in RetroXR with them.

## The Event Plaza from the station

The station publishes reconstructed Event Plaza buildings (protocol 05f435f): `api/v1/plaza/index.json` lists
`{id, event_id, title, start, end, sha256, url: "plaza/<id>.xml", reconstructed: true, credit}`, each file one
SatellaWave `<eventplaza>` element. RetroXR receives them through the same refresh as the schedule
(`ReStellaSync._plazas`, Go `station.loadPlazas`): the index is OPTIONAL (an older station has none: a failure is
never a refresh failure and never makes the client offline), asked every 30 minutes; every plaza whose window has not
ended and starts within 8 days is downloaded when the cached copy does not hash to the index's `sha256`, and kept only
when it does (`ReStellaPlaza.verified`). A `url` outside `plaza/<id>.xml` is ignored. `ReStellaCache.plazas` hands the
verified ones to the town (bundle key `plazas`), so a rebuild works offline.

`ReStellaTown.build` exports the plaza whose window holds now (`ReStellaPlaza.on_air`, Go `PlazaOnAir`): the
`event_plaza` folder is listed while it is on air, and the directory ends with the expansion chunk
(`ReStellaPlaza.expansion_packet`/`encode`, ports of Go `expansionPacket`/`EncodePlaza`, themselves of SatellaWave's
EventPlaza export) instead of the single 0 byte. Outside every window nothing is exported: the BIOS shows whatever the
directory carries. Tests: SatellaWave's own export of three synthetic plazas (`Tests/fixtures/restella_plaza`, the Go
client's `testdata/plaza`, goldens named `*.bin.golden`) byte for byte, the inputs SatellaWave refuses, the index
fetched by hash, and the town golden case `world_en_plaza` against Go's `town.Build`.

## Standalone games are never launched from town

Deliberately not supported, a design decision: in RetroXR the BS-X town is always where you go, as on the real
Satellaview, and RetroXR never launches a game chosen there. The Go client's Extended Broadcast (Go 0719757,
2c2d441: a marker program in the building, its WRAM signature, the client launching the game it names) is not ported;
the port that was kept switched off has been removed. `load_mode: rom` games (translations, MSU-1 packs) are never in
the town's directory: they play as a cartridge of their own, and the card says "standalone only" for them.

## The broadcast received at power-on

A player switching on a console with a tuned Satellaview **under it** and a BS-X (plain, or with a Memory Pack in the
bay) does not boot at once: `RetroSystem.toggle_power` asks `ExpansionLaunch.broadcast_receiver`
(`ReStellaReceive.wants_boot_refresh`: a `bsx` pairing, `ReStellaService.tuned_on(console)`, no netplay), and
`ReStellaService.receive_for_boot` queues a refresh on the worker as usual, then waits for it frame by frame for at
most `ReStellaReceive.BOOT_WAIT_SECONDS` (3 s; at least `MIN_SHOW_SECONDS` once done, so it never flashes). Then
`power_on` runs as before and stages the broadcast from whatever the cache holds. Offline, slow or failing: the wait
just ends and the last broadcast received airs; no dialog. A press while it waits, or a `power_off`, calls the boot
off. Save-state loads, disc restarts and netplay call `power_on` directly and never wait.

While it waits, the console's screens show the receiving screen (`ReStellaReceiveScreen`, handed out by
`RetroSystem.get_video_texture` in place of the core's picture): a 256x224 frame whose static half is
`Textures/ReStella/restella_receiving_bg.png` and whose schedule line, 16-block bar and three phase lines are drawn
with the glyph strip `restella_receiving_font.png` (both from `Tools/gen/gen_restella_receiving_screen.py <logo.png>`).
The phases follow the real refresh: each file the worker asks for (`_on_fetching`) and the end of the fetch
(`ReStellaRefresh` `on_synced`) and of the job. SIGNAL = index and station, TOWN NEWS = the weekly schedules,
PROGRAMS = catalog, fallback and the status. Offline it says NO SIGNAL / STORED. The rule is pure and tested
(`receive/`, `boot/` in restella_tests); the screen in a real room and a real BS-X boot after it are not run.

### ROMs on air from RomM at power-on, the rest in the background

When the status the power-on refresh lands lists programmes **on air now** whose ROM only the player's RomM holds
(`due_now`: `ReStellaRomm.due_downloads` with horizon 0, plus `due_originals`, the Japanese original a translation is
made from; `packs_now`: MSU-1 packs), the service asks for exactly those at once (`ReStellaService.pick_downloads`)
and the receiving screen keeps waiting, for at most `ReStellaReceive.ROM_WAIT_SECONDS` (60 s) instead of 3: PROGRAMS
reads `RECEIVING 1/2` and the bar's last blocks follow the downloads (`download_progress`). When every one ended, the
next status job (`boot_settle`, asked with `patches` so a translation's patch is fetched while tuned) makes the
translations and settles the wait; then the town is staged with them. A press of the power button
(`RetroSystem._call_off_receiving` -> `cancel_boot_wait`) or the 60 s end the wait; the boot goes on with what is
there, and a ROM that arrives later is offered to the running town live (`_refresh_live`: the next status forces a
`check_live` restage). After the boot, what airs within `ReStellaRomm.HORIZON` comes down in the background with low
priority: one at a time, in air order, only while no other download (ours or the player's) is under way; each one's end
asks the next. Never on the main thread: the downloads run on RommDownloader's thread, statuses on the worker pool.
Tests drive it with a fake RomM index, `FakeDownloader` and a fake clock (`boot/rom:`, `pick/`); the real
RommDownloader, a real BS-X boot after the wait and the MSU-1 pack leg at power-on are not run.

## The boot warning

When a tuned Satellaview's console switches on (the face's POWER lamp edge), `program_started` shows, once a
session, an Activity note (WARN, 10 s, key `restella:missing`) about the programmes **on air at that moment** only,
from the status that follows the power-on fetch (`ReStellaStatus.boot_warning`). Never the week's schedule: upcoming
programmes come down on demand and only their download rows (`romm:dl:<id>`) show them.

- Missing on air, not on the player's RomM: "Not in your ROMs, so it can't be received now: A, B." (at most 3 titles,
  then "and N more"); with no RomM configured it adds "Connect RomM to fetch it from your own server."
- On air only on RomM: silent while downloads are On demand (its download row says it); with them Off it is named too,
  plus "Set RomM to On demand on the Satellaview card to fetch it."
- Nothing missing on air: no note. A FOUND file counts as present. The program starts either way; nothing is blocked.

The Go client has no power-on note (its Home tab shows a SETUP block and "Connect RomM in Settings to fetch what is
missing"), so the wording is ours; the RomM hint follows Go's.

## The programme guide (pamphlet)

A `PDFBook` on the EPUB `ReStellaPamphlet` writes (`user://restella/restella_programme_guide.epub`): a front page
(on air in every building now, and what follows), this week and next week (events, premieres, series parts, the
SoundLink hour). The book pipeline is unchanged; the guide is an ordinary `book` in saves.

- **Spawned** (Satellaview card, "reStella Programme Guide"): `write_pamphlet_now()` rewrites the file from the
  cache BEFORE the book is made (no network in that job, so a spawn never waits on the station), then a refresh runs
  if tuned; a schedule that changed rewrites it again.
- **A saved room restoring one**: `_load_book` puts the book in `ReStellaPamphlet.GROUP` and asks for a rewrite.
- **Reopened**: every book in the group is `load_pdf`ed on the new file and put back on its page (`set_page`). The page
  cache keys on the file's mtime, so new pages are drawn.

## Several memory packs

Already modelled: a pack is its own `.bs` (the file IS the flash, `SetPackPath`), the satellaview shelf's New Memory
Pack mints `MEMORY PACK`, `MEMORY PACK 2`, ... (`BsxPack.unique_name`), and each spawns as its own cartridge. The BS-X
cartridge's bay holds one at a time, as the hardware does; a pack swapped out keeps what was written on it.
`restella_tests packs/` holds the shape to that (three packs, a programme written onto one leaves the others empty).
What this change adds is that each pack backs up to a RomM slot of its OWN (below); before, a pack's flush went to
the battery's slot.

## Saves: how the BS-X maps to RomM

The bridge reports both files of a BS-X run through `sram_flushed`: the cartridge's battery
(`save/carts/snes/bsx_cart/bsx_cart.srm`, slot `unit:bsx_cart`) and the memory pack (`roms/satellaview/<pack>.bs`).
`ReStellaRomm.route_flush` decides each:

| file | RomM entry (rom id) | slot | file name on RomM |
|---|---|---|---|
| BS-X battery | the **BS-X cartridge**: the RomM row whose SHA-1 is the player's `BS-X.bin` (the BS-X cartridge's dump, in the `satellaview` or `snes` platform) | `unit:bsx_cart` | `unit:bsx_cart.srm` |
| a memory pack RomM served (it has a RomM id of its own in the gamelist) | that programme | `BS-X Memory Pack <file name>` | `<slot>.bs` |
| a minted pack (`MEMORY PACK 2.bs`) or one RomM does not hold | the BS-X cartridge | `BS-X Memory Pack <file name>` | `<slot>.bs` |
| a BS game played on its own (the `snes|satellaview` row) or any other game | its own RomM id, as before | its save id | `<save id>.srm` |

The sync is `RommSaveSync`'s (three-way by content hash, a conflict forks, nothing overwritten silently), with one
addition: `on_sram_flushed` / `enqueue` take the file's extension, so a pack is uploaded as a `.bs`. The battery always
goes to the BS-X cartridge's entry whatever pack is in the bay (the battery is the cartridge's). No BS-X entry on the
server (the platform never synced, or no dump of the BS-X cartridge there) means a minted pack and the battery are not
synced; the BIOS must be on disk for its SHA-1 to be known. Savestates are `RommStateSync`'s, unchanged: a game with
a RomM id backs its states up from its cartridge menu; the BS-X cartridge has no states menu, so a BS-X run's states
are not synced (OWED).

## The trusted clock

Every World player must see the same programme at the same UTC instant, so the broadcast never reads the system
clock directly: `ReStellaClock.now()` (port of reStella View `client/internal/clock`) is the `now` of the schedule,
the status/refresh job, the town export, live swaps, expiry, seasons, plazas and resident timing; `zone_bias()` is
the machine's real zone, read once before anything touches `$TZ`.

- **Network first.** Every station GET (`ReStellaHttps`) hands the response's `Date` header to
  `observe_headers` (+0.5 s, the header is truncated to the second), offset = server - midpoint of the request
  (RTT/2 corrected). When no sample is fresh (`stale()`, 6 h) and the network is allowed (a Satellaview tuned), the
  worker runs `sync()` before the refresh: HEAD `api/v1/index.json`, then `https://api.github.com/`, then SNTP
  (`pool.ntp.org`). A sample with RTT > 30 s is dropped; within 10 min of a sync only a shorter RTT replaces it.
- **Monotonic within the session.** Once synced, now = trusted time at the sync + `Time.get_ticks_usec` elapsed:
  changing the system clock mid-session changes nothing.
- **Offline fallback.** The last network offset is kept in `user://restella/clock.json` (`{"offset_ms",
  "synced_at"}`) and used at the next start (source cached) until a sample arrives; with nothing saved, the raw
  local clock.
- **Status.** The Satellaview card's `Clock` row: `network (offset +3s)`, `last network offset (+30s, offline)`,
  `local (offline)` or `fixed test time`; past |offset| > 2 min it adds `- your system clock is off by ...`.
- **Satellite time for the BIOS.** The core reads `localtime(time(NULL))` itself, so `stage_town` calls
  `apply_core_tz()`: the process `$TZ` becomes a fixed zone (`RSV-01:00:05`) folding zone + offset, restored on
  quit (and when the offset drops under 1 s). Cores run in-process, so this works where the C runtime re-reads
  `$TZ` (Linux, macOS); on Windows the core keeps the system clock. Other cores started later in the session see
  the trusted time too. `ReStellaTown.local_zone` reads the player's original `$TZ`, not the replaced one.
- **Test override.** `$RESTELLA_NOW` (RFC 3339 or `2006-01-02T15:04`, UTC) or `ReStellaClock.set_fixed(t)`:
  time starts there and advances, network samples are ignored. The service functions' `now` parameters work as
  before. `restella_tests` `clock/` covers offset math, Date/SNTP parsing, persistence, the override, the core TZ.

## Tests

`restella_tests` (`"$godot" --headless --path RetroXR res://Tests/restella_tests.tscn`), 400 cases, all offline, the
count pinned by `EXPECTED_CASES`:
`schedule/` `local/` `status/` `bios/` `pamphlet/` (before), `cache/` (URL policy, file names, due/backoff, validation,
revision rule, cap, store, prune), `sync/` (a fake station: first refresh, nothing re-asked, a lower revision kept out,
offline from the cache, no hammering, unknown protocol, a body that is not JSON), `memo/`, `romm/` (SHA-1 / CRC
matching, on-demand window, BS-X entry, `route_flush`), `panel/`, `refresh/` (the whole worker pipeline: tuned,
untuned with zero requests, RomM-served, an empty cache's guide), `packs/`, `service/` (the node in a tree: zero
requests untuned, a refresh on tuning with its Activity job, the boot warning once, the pamphlet written offline, a
freed unit untunes, the sync gate in `_params`), `sjis/` `bsx/` (against values printed by the Go exporter), `town/`
(two broadcasts byte-exact with Go's `town.Build` + `bsx.Export`, town states, festive lines, `stage` from a cache,
no staging untuned). Mutation-checked: dropping either network gate, the armed check, the
pack slot or the revision rule each turns cases red.

`DevTools/net/restella_live_probe` runs `ReStellaRefresh` + `ReStellaHttps` against the REAL station into a scratch
cache, then again with every request refused (`-- --roms=<dir> --bios=<dir>`). Run 2026-12-19: 6 files over HTTPS in
3.2 s on the worker, 162 programmes Verified against the player's own dumps, BIOS Verified, then the same from the
cache offline in 159 ms.

## OWED (not run)

The unit's menu, the guide's spawn and its reopening, the warning and the RomM row in a real room (the worktree this
was written in is a sparse checkout without the import cache: the integration scripts were compile-checked in a
scratch copy, not run), a headset, the Quest, a real RomM server (on-demand downloads, BS-X saves, the pack slot), a
netplay session (a peer's guide is its own `user://` file: a peer without one shows a failed book), and states of a
BS-X run on RomM.
