# Media servers: Jellyfin and Subsonic / Navidrome

Films, series and music from a server become **tapes, discs, cassettes and CDs** in the room.
Added 2026-12-09. Books (Kavita, Komga) are `books.md`'s; this is the other half.

## Where things are

| what | where |
|---|---|
| connection (URL, token, quality) | OPTIONS > Connectors > Jellyfin / Subsonic (`options_view.gd` `_build_jellyfin_options`), `JellyfinConfig` / `SubsonicConfig` (`<roms root>/jellyfin_config.json`, `subsonic_config.json`) |
| HTTP | `JellyfinClient`, `SubsonicClient` (`Scripts/Data/jellyfin/`, `subsonic/`), on `KavitaClient._raw` (no redirects, so a token never goes to another host) |
| what a library holds | `JellyfinCatalog`, `SubsonicCatalog` (`Scripts/Data/media_server/`): plain item Dictionaries (shape in `JellyfinCatalog`'s header) |
| a remote item as a path | `RemoteMedia`: `jellyfin://video/<id>`, `jellyfin://audio/<id>`, `subsonic://song/<id>` |
| cutting by time | `MediaSplitter` (pure), `RemoteCarriers.plan/build` |
| pictures | `RemoteArt` (one slot table, both servers) |
| keeping a copy | `RemoteDownloads` |
| pictures as posters | `RemotePosters` (Jellyfin Primary / Backdrop, Subsonic `coverArt`, Kavita and Komga covers), the Posters tab's chips |
| boxed sets | `MediaSets`, `spawn_menu_controller._spawn_media_case(..., set_paths)` |
| the menu | `MediaServerBrowser` on the Videos, DVDs, Cassettes, CDs, Records tabs (`spawn_view._populate_media_tab`, chips On this device / Jellyfin / Subsonic, pref `AppPrefs.media_sides`) |
| mods | `ModApi.media_servers()` -> `ModMediaServers` |
| netplay | `object_sync.gd`: `remote_manifest` (inline manifest, items only) |

**What is kept where (2026-12-10): a thing the player can own goes in the library, a piece that means nothing alone is cache.**
A playlist/manifest and its pictures (a tape, a disc, a cassette, a CD: they can be streamed assets, but the carrier is a
file the player can rename, edit or delete) -> the videos / dvd / music folders, `RemoteDownloads.root_for` (a half-way
"streams but is not in the folder" is what this rule rules out; only a manifest a PEER sent or a MOD made is under
`user://remote_media/`, `RemoteMedia.ROOT`). A poster (a single picture) -> `<data root>/posters/`, `RemotePosters.root()`.
A book or comic the player DOWNLOADED -> `<data root>/books/<Server> - <Name> [<id> <revision tag>].<ext>` (`MediaBrowser._book_path`;
flat, because the Books tab lists that folder flat; no budget touches it). Cache (`user://`): a streamed book's pages
(`pdf_cache/`), its saved shape (Komga), covers, and any book copy an EARLIER build downloaded into `kavita_cache/` /
`komga_cache/` (still found there while it exists, since a saved room names it by path; the LRU budget only ever
touches the cache folder).

## The one mechanism

**An item is a scheme, resolved when it PLAYS, never a URL with a token in it.** `RemoteMedia.playable(path)`
builds the URL from the CURRENT config (Jellyfin `api_key=`, Subsonic `u/t/s`: libVLC cannot send a header
and `VlcPlayer.set_media_options` allows no custom one). The token is therefore in no save, no netplay
snapshot, no manifest and no log.

**A carrier is a local extended-M3U manifest**: `<library folder>/<Title>.m3u` for a title the player streams
(`RemoteCarriers.build(..., into = RemoteDownloads.root_for(kind))`, so the tab "On this device" lists it, with its
pictures, and DELETES it: `RomLibrary.delete_library_entry` takes the pictures with it, and a download's episodes, but only
what carries `RemoteMedia.MARKER` / a `.artv`, never the player's own list; another list under the same title is never
overwritten, the name takes ` (kind)`), and `user://remote_media/<hash>/<Title>.m3u` for what a peer sent or a mod made
(`write_manifest` with no `into`). `RemoteMedia.is_manifest` is both. A manifest holds
`#RETROXR-SERVER`, `#PLAYLIST:`, `#EXTINF:<seconds>,<title>`, the scheme entries, `#SIDE B` for a tape. The object's own
`video_path` / `dvd_path` / `album_path` holds that path, so **save/restore, labels (`MediaTokens.label_of` =
the file name), the VCR's multi-recording tape, `music_sides` and the tile baker work unchanged**. `RomLibrary`'s
playlist code keeps entries that `RemoteMedia.is_remote` (it used to drop anything with `://`), `MusicLengths`
learns lengths from `#EXTINF`, and the three play sites (`VCRPlayer._open_recording`, `RetroAudioPlayer.play`,
`DVDPlayer.play`) call `playable()` and show a readable message when the server is not set up. A remote
entry weighs its SECONDS, not its bytes (a URL has none), in `VCRPlayer._ensure_recordings` and
`RetroAudioPlayer.album_progress`.

**The cut is by running time, never file size** (`MediaSplitter`): VHS T-120/160/180 SP minus 5 minutes
(fewest tapes, then least tape, ONE length for the whole set), DVD 180 minutes, CD 80, cassette C120, record (LP) two sides of 22
(2 x 60, cut as evenly as can be). An episode or a track is never cut; an over-long item is a carrier alone.
Titles: "Show - Season 1 - Tape 2 of 5" (`MediaSplitter.part_title`).

**Two buttons on a row: stream and download.** Stream spawns the object holding the manifest (nothing comes
down). Download keeps the ORIGINAL files in the library laid out as the same carriers
(`RemoteDownloads`: a film `<videos>/<Title>.<ext>` + its picture; a season a folder and a playlist per tape;
an album a folder with `cover.png`), so chapters/menus/subtitles a file holds are kept, and the result is an
ordinary local item. `.part`, disk-space check, an `Activity` job per title (`<server>:dl:<id>`).

## Pictures (`RemoteArt`)

One fallback chain per slot, the same table for both servers. A slot with NO candidate writes no file, and the
object's own painted label (`MediaLabelPainter`) stands in: nothing is blank. A season/episode with no
picture of its own wears its show's. Server bytes are sniffed (PNG/JPEG/WebP), never trusted to match a name.

| carrier | slot (sidecar) | Jellyfin, in order | Subsonic |
|---|---|---|---|
| VHS | face `Name.png` | Thumb, Backdrop + Logo laid on it, Primary on a painted ground | - |
| VHS | spine `Name spine.png` | Logo + the title beside it (`[LOGO] Title`, flat), Banner | - |
| DVD | front | Box, Primary | - |
| DVD | back `Name back.png` | BoxRear, Backdrop darkened | - |
| DVD | spine | the same row turned a quarter clockwise so it reads DOWN the keep case's 14 x 183 mm spine (logo at the top), Banner | - |
| DVD | disc face `Name disc.png` | Disc, Backdrop darkened with the Logo in the ring's top band, Primary (fills it), Logo alone on a dark ground | - |
| CD / cassette | front (side A; B shows A) | Primary | `coverArt` id of the item's own JSON (never made up) |

A show's Logo, Backdrop and Banner stand in for a season's or an episode's even when the season has a poster of its own
(`write_sidecars` keeps which item each type belongs to). The spine row is drawn by `MediaLabelPainter.spine_strip` (Michroma,
the title keeps its case) and turned by `RemoteArt.spine_from`; the disc is `DVDDisc`'s: it wears `Name disc.png` as
`AudioDisc` wears its cover (the hub is not printed, so a logo goes in the ring and never the middle) and a disc with no
such file keeps its title text. **A disc says what it holds**: a dark band in the ring's bottom ("Season 1" / "Episodes 1-6",
one line a season for a disc spanning several) drawn by `MediaLabelPainter.disc_caption` from `RemoteCarriers.disc_lines`, which
reads the `season` and `episode` every Jellyfin episode entry carries (`ParentIndexNumber`, `IndexNumber`); a Jellyfin `Disc`
picture is the server's own print and keeps none. **`RemoteArt.ART_VERSION` (beside each manifest as `Name.artv`) is bumped
whenever a layout changes**: a carrier made by an older one has every picture made again, or it would wear the old for ever. Streaming a title is a job on the Activity page from the press to the spawn
(`MediaServerBrowser._stream`: reading the list, then "n of m" carriers), since a series takes a while.

No TMDB/scraper (out of scope): TODO comments in `media_label_art.gd`, `ScrapeQueue._run_item`, `RomLibrary.scan_videos`.

## Posters (`RemotePosters`)

The Posters tab has the media tabs' chips: the posters folder, and a side for each of Jellyfin, Subsonic, Kavita,
Komga and RomM that is set up AND whose "Show on the Posters tab" switch is on (each connector's `posters_enabled`,
OPTIONS > Connectors, saved in its config, OFF by default; `SpawnView._offers_posters`, the Posters tab only: the
other tabs still take a server that is set up) (`_populate_posters_tab` is `_populate_media_tab(..., "posters", MediaServerBrowser.POSTER, ...)`;
`_media_servers(POSTER)` adds the book servers). A Poster reads a LOCAL file by extension, so a picked picture is written
once as a PNG in the player's posters folder, `<data root>/posters/<server>_<title>_<hash>.png` (a poster is a single
picture the player owns: it can be renamed, replaced or deleted there; the hash is item + picture type + tag, so a changed
picture is a new file and the same one picked twice is one) and that path goes to `spawn_poster_requested`. Posters made
before 2026-12-10 are in `user://remote_media/posters/` (`RemotePosters.LEGACY_ROOT`): they still open from there (a room
saved the path), and asked for again one is COPIED into the posters folder, never moved.

| server | browser | row buttons | picture |
|---|---|---|---|
| Jellyfin | `MediaServerBrowser`, `kind = POSTER` (every library, video and music) | poster (Primary), backdrop (only where the item has one); the title opens a container | `/Items/<id>/Images/<type>?maxWidth=1024`; a season/episode with none wears its show's |
| Subsonic | the same | poster (the cover) | `getCoverArt` at `size=1024`: album, playlist, artist, a song's album |
| RomM | `RommPosterBrowser` (a `script` side with `live`: it holds SpawnView's own `romm_config` and `romm_art`, never reads the file again, which would drop a basic sign-in's password; shown while RomM is switched on and has an address) | a game's poster button; a platform picker and a name search over the SYNCED indexes (`GameSearch.search_all` / `RommCatalog.search_dir`, on a worker, nothing asked of the server; an empty needle lists a platform from its top, 60 rows) | `RemotePosters.from_romm`: `cover_large` (else small) off `/assets`, no sign-in, the same query encoding as `RommArtCache.cover_url`; a platform never synced has no row |
| Kavita, Komga | the Books tab's `MediaBrowser` with `poster_mode = true`: rows only, no tiles button, never a book to read or delete | a series' row has a poster button; a book's row is its cover | the cache's own `.img` file (`KavitaArtCache.cover_file`, fetched first if it is not on disk), decoded by its bytes |

At most 2048 px a side (the Poster's own cap; 1024 on a Quest). A poster carries no link to its server: it is a file,
like one the player dropped in the folder (not part of netplay, a saved scene keeps the path). The folder is a cache the
player can clear; a poster already hanging in a saved scene needs its file. Tests: `jellyfin_tests` / `subsonic_tests`
`poster/`, `komga_tests poster/`, `remote_media_tests posters/`, `spawn_menu_tests poster_sides/`.

## Boxed sets

`MediaSets`: the smallest keep (DVD: single/double/triple/multi5) or jewel (CD: single/double/fatbox4) case with a
seat per disc; a set bigger than the biggest case is split EVENLY over boxes ("Big (Box 1 of 2)"). The discs are
separate objects named for themselves ("Show - Season 1 - Disc 2 of 3", `RetroGameCase._spawn_media_disc`).
`media_sets_tests` checks every variant the table names has that many seats in its own contract.
**Tapes and cassettes of a set spawn loose; the disc binder (pages, two discs a page) and a VHS slipcase /
cassette box are NOT built.**

## Netplay

A carrier is a manifest of items, so the host sends its small text inline (`remote_manifest`) and **hashes and
serves nothing**. A peer takes in only the lines that are items of a server (`RemoteMedia.clean_manifest_text`:
a file path or an address the host names is dropped, so a manifest cannot make a peer read a file or fetch a URL
of the host's choosing) and resolves them against ITS OWN server config. A peer without that server sees the
"not signed in" message when it plays. Pictures are not sent: a peer's carrier wears the painted label.
(`PEER_PATH_FIELDS` still lacks `dvd_path` and `album_path`: older, not changed here.)

## Progress sent back to the server (`ProgressSync`)

A comic read from Kavita/Komga, a film or episode from Jellyfin and a song from Subsonic tell their server
where the player got to, so its own "continue" lists and played marks stay true. **The `ProgressSync` autoload**
(`ProgressReporter`, `media_server/progress_sync.gd`) is the one sender: the transport (`KavitaClient._raw`) makes an
HTTPRequest a CHILD of its host and answers "menu closed" once the host leaves the tree, so a book put away or a deck
switched off would lose its last report from anywhere else. Never `await` it from a player (`stop()` must not).
- **Switch**: `send_progress` on all four configs (default ON, OPTIONS > Connectors > each, "Send progress to the
  server"). Off = no request. Only a REMOTE thing reports (`kavita://` / `komga://` book, `jellyfin://` /
  `subsonic://` entry); a local file, a downloaded copy and an EPUB have no server to tell.
- **Netplay**: only the host (or no session) reports; a guest sends nothing and nothing applied from the wire does
  (`ProgressReporter.allowed`: `is_event_applying`, `is_client`).
- **Best effort**: one attempt, no retry, nothing kept for the next launch. A 401/403 (Subsonic: error 40/50) stops that
  connector until its sign-in changes. Logged `[Progress]`; never a URL or credential (Subsonic's rides in the query).
- **Books**: `PDFBook._report_progress` from `_report_page` (a turn the reader made; never `set_page`, a restore or a
  peer's turn; a book put back SHUT reports nothing) -> `book_page(pages, content_page)`, sent 2 s after the last turn,
  flushed at `_cleanup` / PREDELETE. Komga `PATCH /api/v1/books/{id}/read-progress {page (1-based), completed}`; Kavita
  `POST /api/Reader/progress {libraryId, seriesId, volumeId, chapterId, pageNum (0-based)}` (`KavitaPages` keeps the ids
  from `chapter-info`), a finished chapter told as the page count. Finished = the last content page was on show.
- **Video / music**: `media_started(key, entry, reader)` at VCR `_open_recording`, DVD `_open_title` and the audio decks'
  `play`; `media_stopped(key[, finished])` at each `stop()`, the end-of-recording / disc / track handlers and
  `MediaTransport._exit_tree` / `RetroAudioPlayer._exit_tree` (a room change). One key per deck; starting another entry
  ends the first. Jellyfin: `/Sessions/Playing`, `/Sessions/Playing/Progress` every 10 s (position in 100 ns ticks,
  `IsPaused`), `/Sessions/Playing/Stopped`, one `PlaySessionId`; played to the end reports the whole length. Subsonic:
  `scrobble submission=false` at the start and `submission=true` ONCE after half the song or four minutes **listened**
  (wall time not paused, each tick credited at most 30 s: a scan to the end, a pause and a sleeping headset are no play).
- Facts that come from memory of the APIs and are UNVERIFIED on a live server: Kavita's "finished" number, Komga's PATCH
  body, Jellyfin's session calls (`PlayMethod`, `EventName`).

### Reading it back (phase 2)

- **Markers, always on, nothing starts by itself**: a Kavita/Komga row and tile say `page 42 / 180` or `read`
  (`MediaBrowser.progress_note`; `read_page`/`read_done` from Kavita's `pagesRead` and Komga's `readProgress`, which
  `_book_of` used to drop); a Jellyfin film or episode says `watched` or `stopped at 52 min`
  (`MediaServerBrowser.progress_note`; `played`/`resume_seconds` from `UserData`, which comes with any item asked for as
  a user and is NOT a `Fields` name: asking for it as one is a 400 on some servers). Subsonic has none.
- **Resume, its own switch "Resume from the server" on Kavita, Komga and Jellyfin, OFF by default**, and never for a
  netplay guest. Asked at the moment of use, so it is where ANY client left it a moment ago:
  - **A book is bookmarked, not opened** (`PDFBook._fetch_bookmark` after `_load_remote`; `KavitaPages` / `KomgaPages`
    `.fetch_progress`): it spawns shut as always and the FIRST opening lands on the spread holding that page
    (`_take_bookmark_leaf`, once; RTL counts from the other end). Never for a book that came back from a saved room or a
    peer (`_pending_page` was set: its own place wins), none for a book never opened, finished, on page 1 or on its last.
  - **A Jellyfin film seeks** (`ProgressSync.media_resume_seconds`: GET `/Users/{u}/Items/{id}` UserData): the VCR sets
    its own `_resume_at` (so the deck's `_resume_tape` does the seek; a tape with a place of its own keeps it), the DVD
    seeks once libVLC knows the length (a disc has no place of its own; each title of a disc asks for ITS entry, so an
    episode series resumes per episode). None for watched-to-the-end, under 60 s, past 95 %, a song or a local file.
- Headset feel of the bookmark (the first opening jumps from the cover to the spread; a hand-driven first turn animates
  leaf 0 and then lands there) and a real server are OWED.

## Sign-in, logos and labels

- **Jellyfin Quick Connect** (`JellyfinClient.quick_connect`, a third "Sign in with" mode, `AUTH_QUICK`): the server makes a code, the page and an Activity note show it, the player enters it in Jellyfin (profile > Quick Connect) and the poll (every 3 s, up to 5 min, cancel = press again) ends with the token. The anonymous calls go out with `auth_headers(false)`: the kept token is never blanked while waiting, so a save in the meantime cannot lose it. Quick Connect off on the server answers 401.
- **Logos**: Jellyfin's own icon (`Textures/Jellyfin/`, CC BY-SA 4.0, credited in About) and Navidrome's logo for Subsonic (`Textures/Navidrome/`, GPL v3), on the options pages and the tab chips (`MenuIcons.jellyfin_mark/navidrome_mark`).
- **A row with no cover wears a glyph of what it is** (`MediaServerBrowser.glyph_of`: artist, album, playlist, movie, series, season, episode, song, folder), so no row is an empty box.
- **An album or a song's carrier is named "Artist - Title"** (`RemoteCarriers.title_of`): the cassette and CD labels have one line, and a bare "1986" says nothing.
- **A cover that does not reach the cassette label's edges has them filled with a darkened blur of itself** (`CompactCassette.fit_on_paper`), for every cassette, not bare cream.

## Mods

`xargon.jellyfin` (decoder) and `xargon.subsonic` (hi-fi) stay separate mods. On a RetroXR that has
`api.has_method("media_servers")` they attach to the central connection (`ModMediaServers`: kinds,
is_configured, server_url, path builders, `stream_url` for playing NOW, `plan`, `make_manifest`; never the token
or the password); on an older one they keep their own sign-in. `ModManifest.API_VERSION` is NOT bumped (a bump
makes an older RetroXR refuse the mod). No `ABSORBED_MODS`, no login import. `docs/modding.md` has the snippet.

**A whole CLIENT mod gets the connection as a request proxy, never the credential** (2026-12-09): `account(kind)`
(Jellyfin `{user_id, user, device_id}`, Subsonic `{user}`; `{}` when not set up), `await request(kind, host, endpoint,
method, body)` and `await download(kind, host, endpoint, to_path, params)` (the game makes the call as the player:
`JellyfinClient.request_json` / `download`, `SubsonicClient.request_json` / `download`; Jellyfin's `endpoint` is the path
with its query, Subsonic's the method name with `params`; `{ok, code, error, data}`, `code` 0 = no answer, 401/403 =
the player's sign-in refused, a Subsonic failure carries its error code), and `open_url(kind, endpoint, params)` for the
one address a player opens NOW (libVLC cannot send a header: Jellyfin appends `api_key`, Subsonic signs it; never stored,
logged or shown). No method returns a token, and a mod_tests case keeps every method name free of "token"/"password";
but `stream_url`/`open_url` addresses CARRY the credential and `request` takes any endpoint and method, so an installed
mod can act as the player on the server (and read the credential out of an address): it is trusted, not fenced.
`xargon.jellyfin` 1.2 / `xargon.subsonic` 0.5 use it: on a build with `media_servers()` they connect by themselves when the
player has set the connector up, show NO server/sign-in controls (a note pointing to OPTIONS > Connectors), and say
"set up in OPTIONS > Connectors" while it is not; the own sign-in stays for builds without the method. A mod's suite that
mounts it in the game must clear its adopted connection (`Central.ms = null`) to test the old flow: the mounted mod has
taken the player's REAL one. Tests: `progress_sync_tests modapi/` (the four calls, "not set up" never reaches the player's server),
and each mod's `tests/central_tests`.

## Traps

- A tile bakes its picture from the manifest's mtime; the sidecars are not in the key. Write art first.
- `MediaLabelArt` reads sidecars when the object is built: art that arrives later is not seen by a built one.
- Subsonic answers errors as HTTP 200 with `status:"failed"`; `download` must look inside the body.
- A lambda takes a COPY of a plain local: count through a Dictionary (`RemoteDownloads.download`'s `state`).
- A `class_name` new to a suite needs `--editor --quit` once, or the suite parse-fails.

## Tests

`remote_media_tests` (paths, posters, manifest round trip, play-time URL, no token in a saved string), `media_splitter_tests`,
`jellyfin_tests` / `subsonic_tests` (scripted server: catalog, entries, carriers, art slots, downloads),
`media_sets_tests`, `spawn_menu_tests media_sides/`, `mod_tests media_servers/`, `object_sync_tests remote/`,
`menu_layout_tests` (five Connectors pages), `progress_sync_tests` (progress back to each server), `komga_tests poster/` (the Books browsers in poster mode). `DevTools/net/media_server_live_probe` reads the servers' addresses
and credentials from the environment ONLY (never written to the repo).

## OWED (nothing below has been seen or run)

A real Jellyfin and a real Subsonic/Navidrome, libVLC http streaming on a Quest, what a real library's art looks like
on the objects, the tab chips/rows/buttons in a headset, the Posters tab against a real server of each of the four kinds (poster on a wall), the 3D object tiles with server art in the menu (the tabs list
rows with a flat cover), the disc binder and the tape/cassette boxes, a netplay session with a remote carrier,
Jellyfin chapters as chapter marks, the two mods' central mode (`request`/`download`/`open_url`) against a real server and in a headset, and progress sent to a real server of each of
the four kinds (a Continue Reading / Continue Watching list showing it) with the switches in a headset.
