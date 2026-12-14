# Where RetroXR keeps its files

RetroXR writes to two places, and which one holds what matters when you want to change something by hand:

1. **The app's own folder** (Godot's `user://`). Preferences, bindings, mod state, the rooms' saved objects, logs and caches.
2. **The data root**. Your ROMs, books, videos, mods, and the **libretro tree** (cores, BIOS, battery saves, savestates).

Everything below is checked against `upstream/master` (commit `d41cffb1c`, 2026-12-14). The
source of each path is named so you can confirm it when the code moves.

> **Quit RetroXR before you edit anything.** It rewrites these files as you play and when it
> closes, so a hand edit made while it runs can be overwritten. Keep a copy of what you change.

## Where each folder is, per platform

| | App folder (`user://`) | Data root | libretro tree |
|---|---|---|---|
| **Linux** (and AppImage) | `~/.local/share/godot/app_userdata/RetroXR/` | `~/retroxr/` | `~/retroxr/libretro/` |
| **Windows** | `%APPDATA%\Godot\app_userdata\RetroXR\` | `%USERPROFILE%\retroxr\` | `%USERPROFILE%\retroxr\libretro\` |
| **macOS** | `~/Library/Application Support/Godot/app_userdata/RetroXR/` | `~/retroxr/` | `~/retroxr/libretro/` *(not checked on a Mac)* |
| **Quest** | `/data/user/0/com.xenu.retroxr/files/` (internal) | `/sdcard/Android/data/com.xenu.retroxr/files/` | `/data/user/0/com.xenu.retroxr/files/libretro/` (internal) |

Notes:

- **The desktop data root can be moved.** Options > Storage > Change data folder. The chosen
  folder is saved in `user://data_root.json` (the app folder above), and the old one is moved
  on the next start. On Quest the data root is fixed.
- **Quest's internal folder is reachable only from a debug build**, through
  `adb shell run-as com.xenu.retroxr` (`docs/dev/quest-device.md`). The external folder is
  reachable with `adb pull`, and uploads go through the app's Web File Manager.
- `user://` on Windows and Linux is the Godot folder named after the app. If your machine
  differs, look for a `RetroXR` folder under Godot's `app_userdata`.

## I want to change… → look here

| What | Where | Platform notes |
|---|---|---|
| **A room's saved objects** (what you put where, and the saved slots) | `user://scenes/<room>/` (desktop: app folder; Quest: internal) | Per room: `manifest.json`, one `<id>.json` per slot, one `<id>.png` picture per slot. |
| Which room loads at start | `user://scenes/prefs.json` | Key `room`. |
| The arcade room's saves | `user://scenes/arcade/` | Its own directory. The mod-era `xenu.starlightarcade` slots were moved here at launch. |
| General options (the Options screen) | `user://app_prefs.json` | Also holds the hidden-systems list. |
| Graphics settings | `user://graphics_prefs.json` | |
| Netplay settings | `user://net_prefs.json` | |
| Controller bindings | `user://controller_bindings.json`, `user://gamepad_bindings.json`, `user://desktop_bindings.json` | One per input family. |
| Mods: which are enabled, and pending moves | `user://mods.json` | Mod packs themselves are in `<data root>/mods/`. |
| The data root pointer | `user://data_root.json` | Desktop only. |
| **Battery saves** (a cartridge's SRAM) | `<libretro>/save/carts/<systemid>/<game stem>/<save_id>.srm` | Keyed by system, not core, so they survive a core change. |
| Saves of per-core systems (FDS, arcade, the old N64 block) | `<libretro>/save/<core>/<game stem>/` | |
| N64 saves, one file per medium | `<libretro>/save/carts/n64/<stem>/` (`.eep`, `.sra`, `.fla`), `…/n64dd/` (`.ndd`) | A Controller Pak's file is its own. |
| Memory cards (PS1, PS2, …) | `<libretro>/save/memcards/<family>/` | |
| Savestates | `<libretro>/states/<core>/<game stem>/` | Each core's own format. |
| BIOS and firmware | `<libretro>/system/<core>/` | One folder per core. |
| The cores themselves | `<libretro>/cores/` | The downloaded libraries (`.dll`, `.so`, …). |
| The core manifest | `<libretro>/` | Not in `cores/`, so it is not mistaken for a library. |
| ROMs | `<data root>/roms/<systemid>/` | |
| Books, videos, DVDs, music, posters, TV playlists | `<data root>/books/`, `videos/`, `dvd/`, `music/`, `posters/`, `tv/` | `tv/` holds `*.m3u` playlists. |
| Arcade artwork (bezels) | `<data root>/artwork/` | MAME's own layout. |
| Game Boy Printer output | `<data root>/prints/` | |
| RomM sync state (save sync) | `<libretro>/save/romm_sync.json` | |
| Logs | `user://logs/godot.log`; `user://logs/pace_trace.log` when `XENU_PACE_TRACE=1` | Attach `godot.log` to a bug report. |

### Caches (safe to delete; rebuilt when needed)

`user://pdf_cache/`, `user://music_lengths.json`, `user://net_cache/`, `user://kavita_cache/`,
`user://komga_cache/`, `user://tv_lineup_cache.json`, `user://tv_m3u_cache.json`,
`user://menu_thumbs/`, `user://shader_cache/`, `user://modio_art/`.

**Do not delete `user://remote_media/`.** It is not a cache. It holds the manifests of
streamed Jellyfin and Subsonic tapes, discs and cassettes, and the posters of Kavita and Komga.
Deleting them removes those items from the library.

## Worked example: manipulating a room's saves

1. Quit RetroXR, and copy the whole folder somewhere safe.
2. Open `user://scenes/<room>/`. Use the room's name as the folder name (`arcade`, `chicago`).
3. Each slot is `<id>.json` with a `<id>.png` beside it. `manifest.json` lists the slots.
   The format is `VERSION` 2 (`Scripts/Data/scene_persistence.gd`).
4. Editing a slot's JSON is possible but unsupported. A slot records objects by their node
   path (`Set/ExitDoor`, `Outlets/Outlet0/*`), so renaming a node in a room breaks every slot
   that names it.
5. On restore, an object that is not in the room is logged as `[ScenePersistence]` and skipped,
   and a missing slot file logs a warning. Check `godot.log` after a restore that looks wrong.

## Where this is decided in the code

- `Scripts/Data/paths/data_paths.gd`: the data root, the platform switch, `libretro_root()`.
- `Scripts/Data/cores/core_download_manager.gd`: `default_core_root()`, and the `system/<core>/` folder.
- `Scripts/Data/paths/sram_paths.gd`, `Scripts/Data/paths/state_paths.gd`: battery saves and savestates.
- `Scripts/Data/scene_persistence.gd`: rooms, `user://scenes/`.
- `Scripts/Data/app_prefs.gd`, `Scripts/Data/bindings/*.gd`, `Scripts/Mods/mod_manager.gd`: the preference files.
