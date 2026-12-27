# Watara Supervision

Added 2026-12-26 (a gray box with a screen before that). Plain stand-ins at the sizes of the RetroXR-models ones
(`watara/supervision`); no unit was measured, those come from photographs. The detailed models are mods
(`xenu.supervision`, `xenu.supervisioncart`, `xenu.tvlink`), which wear these and add no behavior.

| | |
|---|---|
| systemid | `supervision` |
| core | `potator` |
| handhelds | `supervision` (the 9205, bending neck) and `supervision_flat` (the GB-2000); both `yields`. Rooms are saved with the first id |
| script | `RetroSystemModelSupervision`, `look` = `bend` or `flat` |
| cartridge | 56.84 x 58.4 x 10.6 mm (`MediaDimensions`) |
| power | 4 AA in the back, or DC IN on the left side: 6 V, 5.5 x 2.1 (read off photographs) |
| TV-Link | expansions `supervision_tvlink_adaptor` and `supervision_tvlink` |

## The shared base

`RetroSystemModelShellHandheld` (also the Mega Duck's) reads a handheld off its shell's node names: screen, keys, POWER,
the two thumbwheels, lamp, covers, cells, jacks, the cartridge's seat. A model gives only the numbers (`spec()`). The shell
is a `HandheldShellBody` (UnitBody) or a mod's GLB with the same names (`_make_shell()`), so a mod writes no behavior.
The core draws black and grays on pure white; on the handheld its white is the bare panel's green (`segment_lcd.gd`, shared
with the NC1020). A colored `potator_palette` shows as picked, and the TV-Link's picture is the core's own.

CONTRAST is a film over the picture: no core has the control. Which way a real wheel runs is not known.

## How it works

- **The neck** bends 0 to 30 degrees: take the strip above the screen, or the menu's Screen angle. The five folds share
  the turn; the cartridge, DC IN and the collision go with the screen half (`_case_moved`). The two legs behind it open to 70.
- **Keys** go to the core as an ordinary pad's. Not checked with a running game.
- **TV-Link**: the cartridge goes in the handheld's slot, its cable in CONNECT SUPERVISION on the base's back, the game
  card in the base, label down, under the front. While the base has power (4 AA or DC 9V) its VIDEO and AUDIO jacks carry
  the handheld (`dock_av`), and the LCD goes dark. The sound is mono.
- **Not built**: the thin lead from the connection cartridge to the handheld's DC IN, which ran the handheld off the base. Here
  the handheld keeps its own supply.
- **Drawn only**: COMM on both, the base's RF OUTPUT and its OFF/ON slide.
- `PowerProfiles` `shell_bay` and `lamp` were added for the base: an expansion's bay and power lamp drawn by its shell.
