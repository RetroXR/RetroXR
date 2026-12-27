# Philips and Sony CD-i

Added 2026-12-26. Plain stand-ins at the real sizes: ten players, two portables, nine controllers and the Digital
Video Cartridge. The detailed models are mods (RetroXR-models `philips/cd-i`, `sony/cd-i`: `xenu.cdi`,
`xenu.cdiplayers`, `xenu.cdicompact`, `xenu.cdipad`, `xenu.cdipads`, `xenu.cdimice`, `xenu.cdidvc`), which wear
these and add no behavior.

| | |
|---|---|
| systemid | `cdi` |
| players | models `cdi910_primitive` (the default), `cdi210_`, `cdi220_`, `cdi220mk1_`, `cdi450_`, `cdi550_`, `cdi470_`, `cdi490_`, `cdi605_`, `cdi660_primitive`: `RetroSystemModelCdiPlayer` |
| portables | `cdi350_primitive`, `cdi_discman_primitive`: `RetroSystemModelCdiPortable` |
| pads | `cdi_touchpad`, `cdi_paddle`, `cdi_gamepad`: `CdiPad` |
| infrared | `cdi_commander`, `cdi_thumbstick`: `CdiRemote` |
| pointers | `cdi_mouse`, `cdi_sony_mouse`: `CdiMouse`; `cdi_trackball`, `cdi_roller`: `CdiBall` |
| cartridge | the `philips_dvc` unit, in the 210's, 220's, 450's and 470's bay |
| tests | `Tests/cdi_tests.tscn` |

## How it works

- **One script, many cases.** `kind` picks a row of the script's table (what opens, how far, which inlet) and a case of
  `CdiBody`. Where each moving part and socket is comes from `cdi_parts.gd`, which is made from the models: do not edit
  it by hand. The parts have the models' own names, so a mod only sets `shell_path` to its GLB, before `_ready`.
- **The input is a pointer and two buttons.** Every direction control is the D-pad, button 1 is RetroPad B, button 2 is
  RetroPad A, and a third button is both. The mice, the trackball and the roller are libretro mice; SAME CDi reads one
  only with `same_cdi_mouse_enable` on, which `ForcedCoreOptions.cdi_mouse` sets.
- The mapping is how MAME's libretro cores read those buttons. Seen running (2026-12-26, a 450 with the Touchpad, SAME CDi,
  *Zelda's Adventure*): button 1 presses PLAY on the player's own start screen and the disc starts. The other buttons and
  controllers have not been seen in a running game.
- **SAME CDi needs a complete `cdimono1.zip`**: `cdi200.rom` and the two controller chips, `zx405037p…` and `zx405042p…`. Sets
  going round without the chips fail with "Required files are missing"; `vmpega.rom` is optional.
- **Philips CD-i 2015 (`cdi2015`) crashes the whole game** about when the disc starts (access violation, twice of two tries;
  the cause is not known), so SAME CDi is the recommended core.
- **The portables are played in the hand** on their own screens but their rows are not flagged `handheld`: that flag is
  the whole platform's. A pad in their INPUT takes the port over (`HandheldInput.muted`).
- **Shown only**: the disc keys, the headphone volume knobs, the speed and hand switches, the 605's floppy drive, the
  210's RF socket (a round European one), the 350's S-VIDEO and RGB sockets, and the cartridge: neither core has a
  setting for one, so a disc runs the same with it in or out.
- **Mains**: C18 on the 910 and the first 220, C8 on the 210, 220, 470 and 490, C14 on the 605 and 660. The 450, the 550
  and the portables ran from adapters the room does not have, so they need nothing plugged in: their empty rows in
  `PowerProfiles` keep them from falling back to the 910's.
