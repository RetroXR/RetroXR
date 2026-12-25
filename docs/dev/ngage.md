# §2u⁗ — Nokia's N-Gage and N-Gage QD

Added 2026-12-24. Two phones on one core, EKA2L1's libretro port, as primitive stand-ins with their
batteries, charger, game card and headset. The detailed ones are mods (RetroXR-models `nokia/n-gage`:
`xenu.ngage`, `xenu.ngagebattery`, `xenu.ngagecard`, `xenu.ngageadapter`, `xenu.ngageheadset`).

| | |
|---|---|
| systemid (ES-DE folder) | `symbian` (`ngage` reads as it: `SystemIds.LEGACY`) |
| core | `eka2l1`, the buildbot's |
| content | `sis sisx n-gage eka2l1`, and `zip 7z rar`: a card kept as an archive of its own folders |
| firmware | a dump of a phone (an RPKG, or a ROM with its ROFS) in `system/eka2l1/eka2l1/firmware/`; nothing runs without it |
| savestates | none, so no rewind and no netplay |
| RetroAchievements | none (`RaConsoles.UNSUPPORTED`) |
| in the room | `ngage_primitive`, `ngage_qd_primitive` (`RetroSystemModelNGage`), both persisted |

The overlay `.info` (`libretro-core-info-retroxr/eka2l1_libretro.info`) exists for the archive
extensions: the core declares them and libretro-super's entry does not, and an archive a core does not
declare is unpacked by `RomCompat`, which looks for ONE file in it. The doubled `eka2l1/` in the firmware
path is the core's own folder inside the system directory it is handed, as Vita3K's is.

## The keys

What EKA2L1 gives the RetroPad, and so what each cap sends (`RetroSystemModelNGage._KEYS`):

| pad | key | pad | key |
|---|---|---|---|
| D-pad | the control pad | L, R | left and right soft key |
| A | OK | L2, R2 | `*`, `#` |
| B | 5 | L3, R3 | Menu, End |
| Y | 7 | START | Send |
| X | 0 | SELECT | Clear |

The other digits have no button. The core reads them off the keyboard, so a finger on one sends its
RETROK key through `RetroSystem._core_key` (`_hold_digit`, once down and once up), and a keyboard's digit
moves the cap (`on_core_key`). Edit, Music and Radio have no input behind them: they give and send nothing.
The N-Gage has no OK key of its own; its pad presses in for it (the mod's shell shows that, the stand-in's
bars do not). A key added to a shell goes in with `_add_cap`, never a second pass.

## The back: battery and card

- **Battery.** `BL5C` and `BL6C` are `CellSlots` sizes that lie FLAT (`FLAT`): the seat's +Z is toward the
  contacts and its +Y out through the cover, so a pack seats face out however it was held. Each phone takes
  its own only. The bay is EMPTY on a fresh spawn, as every handheld's is (`power.md`).
- **The charger only charges** (`PowerProfiles` `charges_only`): its jack is not an inlet, so a phone with no
  battery in it is dead on the charger. `nokia_ac_adapter`, a 3.5 mm barrel (`barrel_3_5x1_35`).
- **The N-Gage's card** is a MultiMediaCard beside its battery, so the slot, and the card in it, are shut while
  the cover is on (`_gate_card`). (On the hardware the battery comes out too; here the cover is enough.)
  Bared, the card is found by a pointer box that stands out of the back past the phone's own grab box.
- **The QD's card** goes in through the bottom edge, with the phone running.

A detailed shell overrides `_build_bay` (its own seat marker, its own cover through `CoverSlots.shell_cover`),
`_press_dir`, `headphone_jack` and `configure_cartridge_slot`; what is gated and sent stays here. Socket ids
`ngage_battery_cover` and `ngage_qd_battery_cover` are saved.

## The headset

`ngage_headset` (`Earphones`, a `WornHeadset`: `av-suite.md`) on a right-angle **2.5 mm** plug,
`trs_2_5_plug`: it fits a phone's jack and no 3.5 mm one, nor the other way about. `headphone_jack()` names the
connector and `TrsPort.take()` sets it. The real one has a second plug, black, for the N-Gage's radio; it is not
made, and neither is the N-Gage's second jack a socket. The answer button is not worked: no core reads one.

## The stand-ins

Scenes come from `Tools/gen/gen_ngage_primitives.py`: change the generator, then run it. The body is
`PocketedSlab` (one mesh: a rounded slab with the battery's pocket cut in its back), because `BatteryBay`'s cut
box has square corners. Nokia's drawings on the keys, its name and the packs' labels are left off.

Tests: `ngage_tests` (tables, body, keys, battery, card, headset). For the eye:
`DevTools/models/ngage_render_probe` (windowed) writes `probe_out/ngage/`.

## Owed

- **A game played.** No firmware and no game were at hand: the core has never been run in the room. The key
  table and the firmware folder are read off the core's source.
- The Quest, and a session with two players.
