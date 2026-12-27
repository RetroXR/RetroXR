# Funtech Super A'Can

Added 2026-12-26. Plain stand-ins at the real sizes. The detailed models are mods (RetroXR-models
`funtech/super-acan`: `xenu.supracan`, `xenu.supracanpad`, `xenu.supracancart`, `xenu.supracanadapter`), which wear
these and add no behavior.

| | |
|---|---|
| systemid | `supracan` |
| core | `funacan`, recommended: the buildbot has no V-Bear to download. Its four BIOS files go in `system/funacan/funacan/` |
| console | model `supracan_primitive` (`yields`), `RetroSystemModelSuperACan` |
| pad | `supracan_controller`, `SuperACanController` |
| cartridge | 121.8 x 89.4 x 23.1 mm (`MediaDimensions`) |
| adaptor | `supracan_ac_adapter`: 8.5 V 1.2 A, center negative, a 5.5 x 2.1 barrel |

## How it works

- **POWER** slides 4 mm back for ON. **EJECT** lifts the cartridge out; the slot's door turns 88 degrees down as one
  goes in.
- **The ports are DE-9s with a pinout of their own**, so the port is its own (`supracan_controller`): no Atari or Sega
  pad fits.
- **The buttons** are matched to the RetroPad by position: A bottom (B), B right (A), X left (Y), Y top (X). The core's
  list names them; no game has been played to confirm it.
- **TURBO** is on the pad's back. ON, a held face button goes on and off `TURBO_HZ` times a second. The real rate is not
  known: 12 is a guess.
- The bay in the right side (`ExpansionPort`) takes nothing.

## Where things are

| | |
|---|---|
| `Scripts/Objects/system_models/anchored_model.gd` | what this console, the GameTank and the Uzebox share: buttons, lamp, slot and sockets found by the names of the case's parts, so a mod's GLB with the same names drops in (override `_build_case()`) |
| `Scripts/Objects/system_models/super_acan_model.gd` | the door, the slide, EJECT |
| `Scripts/Objects/systems/unit_bodies/anchored_body.gd`, `super_acan_body.gd` | the plain bodies |
| `Tests/supracan_tests.gd`, `Tests/anchored_console_suite.gd` | the suite, and the checks the three share |
