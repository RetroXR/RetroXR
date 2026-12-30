# The Nintendo 64's own body

`nintendo_64_primitive.tscn` + `nintendo_64_model.gd` (`RetroSystemModelNintendo64`): what an N64 looks like with no
mod installed. Since 2026-12-29 it wears RetroXR-models' UNBRANDED console (`nintendo/n64/console`,
`n64_mobile_clean.glb`): the real shape, a blank badge, no logo, and only what the sockets and switches are called. The
`xenu.n64` mod draws the marked one. The 64DD (`n64dd_drive.glb` and two lower levels) comes from the same repository's
unbranded chain, in place of the branded CC BY drive the game shipped before.

**The GLBs are written by a script, never edited:** `python Tools/glb/prepare_n64_hardware.py` (a RetroXR-models
checkout in `~/retroxr-models`, or `--src`), then an editor import. It

- joins the console's 79 pieces that never move into `Body`, one surface a material, and keeps the ones the game moves
  (`PowerSwitch ResetButton CartridgeFlapFront CartridgeFlapRear PowerLED EXTCover`) as nodes on their hinges: about
  38,700 triangles in 16 surfaces;
- makes the memory bay's lid a file of its own, one mesh (`n64_lid.glb`, worn by `expansion_cover.tscn`);
- leaves out what only a translucent shell shows;
- **takes out the marks the "clean" exports still carry**: a Nintendo oval in an unused corner of the lettering texture
  and the VCCI mark on the drive's rating label. `--verify` looks for both (and for lettering where there is some, or
  the test would pass on nothing). Run it after every new export;
- **leaves out the export's own empties.** The scene has its markers, and `SystemPower` takes the FIRST `PsuSeat` it
  finds: the export's is the bay's plug, the game's is where the supply's back rests, and with both the supply stood
  buried in the console and out through its side.

**The mod EXTENDS this class**, and its shell is a child called `Shell` too. So:

- whatever touches a part of this shell asks `_own_part(name)` first, which is null unless the `Shell` is the game's own
  file (`_own_shell()`), and does nothing without it;
- never declare a member here that the published mod declares (GDScript refuses the mod's script): among them
  `MODEL_PATH BASE_BOX SHOULDER_BOX HUMP_BOX POWER_TRAVEL RESET_TRAVEL FINISH LID SEATS`,
  `_glb _power_button _flap_tween`, `_part _paint _add_box _swing_flaps _fit_to_cap`. That is why the constants here
  start with an underscore;
- the mod's lid hides the direct mesh children of `ExpansionCover` and hangs its own, so the game's lid must import with
  its mesh as the scene's root (`GODOT_single_root`; the root must be glTF node 0 or Godot ignores it).

**Collision is three boxes** (base, the deck round the keys, the hump). One box to the full height covered POWER and
RESET and neither could be pressed; `shell_enclosure_audit` finds that, and `expansion_tests --only=n64body` holds it.

**The cover over EXT is only drawn**: it goes while the console stands on the 64DD, whose plug goes up there
(`block_port_cover`), and cannot be taken off by hand. The mod's is a thing of its own, a `PortCover`.

**The 64DD**: `size` is the shell's true bounds (the fit is per axis), the deck is the shell's `DeckSeat`, the slot's
sprung door is the row's lever (`SlotDoorPivot`, in 90 degrees while a disk is in), and the development unit's blue lip
is `shell_paint` (expansion-carts.md, "A unit's finishes").

**Checks.** `expansion_tests --only=n64body` and `--only=disk`; `DevTools/models/n64_console_render_probe` (windowed,
every side, lid off, cartridge in, on the 64DD, the drive by itself and its development unit; without `-- --no-mods` the
same pictures of the mods' shells). After a change ship the menu's pictures again (`menu_copy_fresh_tests` says how). A
headset, and what 38,700 triangles cost on a Quest, are owed: the console has one level only.
