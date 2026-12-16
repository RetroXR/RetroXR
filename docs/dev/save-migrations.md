# Save migrations

Every place RetroXR moves, renames, splits or re-reads a player's saved data that an older
build left in an older shape. Collected 2026-12-16 from the code; the code is the authority.
**When you add a migration, add it here.**

Rules every one of them keeps: nothing is deleted (an old copy is set aside, under `legacy/`
or beside the winner with a suffix), nothing is overwritten, and a failed move is retried on
the next launch.

## At boot, in order

`Scripts/boot_scene.gd` `_ready()` runs these before any room is built, so nothing composes a
save path before saves have moved. `RoomMigration` runs earlier still, from `SceneManager`'s
`_ready()` (an autoload).

| # | Class (`Scripts/Data/persistence/`) | Since | What moves | Guard ("done" means) |
|---|---|---|---|---|
| 0 | `DataRootMigration` + `DataRootMove` (`Scripts/UI/data_root_move.gd`) | 2026-10-18 `941fdc184` | The WHOLE data root, to the folder the player picked in Options > Storage > Change data folder (desktop only). File by file: rename on one volume, else copy, size-check, then delete the source; a file already at the destination is skipped and its source kept. | Only when `DataPaths.migration_mode()` (a pending move in `user://data_root.json`). Runs first, with a progress/retry screen; re-runnable after an interruption. |
| 1 | `RoomMigration` (from `SceneManager._ready`) | 2026-12-01 `07b70cb42` | A room's save SLOTS when the room changes id. One entry in `MOVED`: `xenu.starlightarcade:arcade` -> `arcade` (`user://scenes/xenu.starlightarcade%3Aarcade/` -> `user://scenes/arcade/`). Manifest entries merged; a clashing slot name from the room already there gets ` (old arcade)`. | The old folder being gone. No marker. |
| 2 | `SaveMigration` | layout 2: 2026-09-16 `bf7c6de79`; layout 3: 2026-11-27 `ca1860746` | Cartridge batteries. **Layout 1 -> 2**: `save/<core>/<stem>/<save_id>.srm` and a unit's `save/<core>/<expansion_id>/<expansion_id>.srm` -> `save/carts/<systemid>/...`, the systemid taken from the saved room holding that `save_id`, else the ROM library folder holding that stem; neither, it stays and `SramPaths.resolve_cart_save` still finds it. Two cores' copies: the newer keeps the name, the older becomes `<save_id>.<core>.srm`. Each move rekeys its RomM ledger record. **Layout 2 -> 3**: an N64's one-block `.srm` is SPLIT into its media (`.eep`/`.sra`/`.fla` under `save/carts/n64/<stem>/`), newest holder wins, a differing copy kept as `<save_id>.<core>.<ext>`, an all-one-value medium (a core's blank) gets no file, and the block goes to `save/<core>/legacy/<stem>/`. | `save/.retroxr_save_layout.json` `"layout" >= 3`; not written while any move failed. |
| 3 | `WiiUCoreMigration` | 2026-11-22 `0f5858047` | The Wii U's files from core `cemu` (RetroXR's old Cemu fork) to `parallel_gx2`: `save/cemu/Cemu/mlc01` is RENAMED (only where the new core has none; both holding one is logged and left), and `system/cemu/Cemu/{cafeLibs,keys.txt,titles}` are copied file by file where missing. | The old core's files being gone. No marker. |
| 4 | `SystemIdMigration` | 2026-09-18 `ee14c411b` | Folders named by a systemid that was renamed to ES-DE's (`SystemIds.LEGACY`, 1:1, ~65 entries): `save/carts/<old>/` moved file by file through `SaveMigration`'s placement (ledger follows), and `roms/<old>/` moved WHOLE, only when nothing is at the new name. A ROM folder that cannot move (an adb-made one on a Quest) is reported and still read under its old name. `SystemIds.MERGED` (`mame`/`fbneo`/`hbmame` -> `arcade`) moves nothing. | Key `"systemids" >= 1` in the same `.retroxr_save_layout.json`; a failed SAVE move holds it back, a failed ROM folder does not. |

## When a machine starts (lazy, per core)

These run in a storage class's `stage_before_start`, not at boot, because they only matter
for a machine that is used.

| Class | What | How |
|---|---|---|
| `SaturnStorage` (`Scripts/Objects/systems/`) | Cartridge `.bcr` files from before the cartridge had a manifest | `set_aside_unclaimed` moves any `.bcr` no manifest claims into `save/<core>/legacy/`; a NEW cartridge then `adopt_legacy`s them (newest first, as far as they fit) and renames each used one `.imported`. |
| `SegaCdStorage` | The core's own BRAM files from before RetroXR staged them | Same pattern: unclaimed -> `legacy/`; a new memory unit of the right family adopts the most recent, renamed `.imported`. |
| `ThreeDoStorage` | Opera's per-game NVRAM (`shared/*.srm`) and the old `3DO.nvram` | Unclaimed -> `legacy/`; a new console's NVRAM is built from every one, newest first, each renamed `.imported`. |
| `N64SaveMedia.adopt_core_disk_save` (`n64_save_media.gd`) | A 64DD disk's writes kept in the core's own `.disk_save` (mupen beside the disk; parallel under `system/parallel_n64/`) | The first run with no `.ndd` COPIES the newest one in. The original stays. (`saves.md`) |

## Read-time re-keys (nothing on disk moves)

Data an autoload has already read before any migration can run is translated as it loads and
written back in the new form only when next saved; it is never rewritten at boot.

- **Systemids** in saved rooms (`ScenePersistence`: `systemid`, `cart_systemid`), `AppPrefs`
  (handheld holds, hidden systems), `BindingStore`, `CoreDefaults`, `RommConfig`,
  `RommCacheManifest` (`SystemIds.canonical_path`) and the save-sync ledger's rom ids, all
  through `SystemIds.canonical()`. (`systemids.md`)
- **Room ids** in `SceneManager`'s prefs (the slot each room stands on, the room to open in,
  the carry room) through `RoomMigration.current_id()`.
- **The N64's legacy `.srm`** (`SramPaths.legacy_core_save`) is still served to a build of the
  extension without save regions; layout 3 above is what reads it.

## Not saves, but the same idea

- `ModManager._migrate_switches` (`Scripts/Mods/mod_manager.gd`): a pack seen for the first
  time comes up enabled when a mod it carries was enabled on its own.
- `ArcadeBackupMemory` sets a MAME `nvram/<romset>/` folder aside under `nvram_quarantine/`,
  but that is a repair, not a migration (`arcade-backup-memory.md`).
- Identifiers that look like systemids but are persisted and did NOT move: card `family`,
  expansion ids, `model_id`s (`systemids.md`).
