# Clydeware GameTank

Added 2026-12-26. Plain stand-ins at the real sizes. The detailed models are mods (RetroXR-models
`clydeware/gametank`: `xenu.gametank`, `xenu.gametankpad`, `xenu.gametankcart`), which wear these and add no behavior.
The base class is described in [supracan.md](supracan.md).

| | |
|---|---|
| systemid | `gametank` |
| core | `gametank` |
| console | model `gametank_primitive` (`yields`), `RetroSystemModelGameTank` |
| pad | `gametank_controller`, `GameTankController` |
| cartridge | 60 x 57 x 16.15 mm (`MediaDimensions`) |
| adapter | `gametank_ac_adapter`: 6 V, center positive, a 5.5 x 2.1 barrel. No maker's adapter is known: a plain one |

## How it works

- **POWER** stays down while the machine runs and its cap is the lamp. No EJECT: a cartridge is pulled.
- **The ports are the Genesis's** (`de9_controller`), and take its pads. The core reads A on RetroPad A and C on Y; a
  Genesis pad sends them the other way about, so the model's `filter_port_input` swaps the two for a pad whose system is
  `genesis`. The GameTank's own pad on a Genesis is not swapped: A and C are crossed there.
- **Mono**: one yellow and one red jack, so its lead is the Mono Composite Cable.
- The expansion connector in the back (`ExpansionAnchor`) takes nothing.
- The case carries no maker's logo, here or in the mod.
