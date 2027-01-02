# Tiger game.com

Added 2027-01-01. Tiger's 1997 handheld: a plain stand-in at the size of the RetroXR-models one (`tiger/gamecom`, from
photographs). The detailed models are mods (`xenu.gamecom`, `xenu.gamecomcart`), which wear this and add no behavior.

| | |
|---|---|
| systemid | `gamecom` |
| core | `cubspielecom` |
| handheld | `gamecom_primitive` (`yields`), `RetroSystemModelGamecom` on `RetroSystemModelShellHandheld` ([supervision.md](supervision.md)) |
| cartridge | 41 x 39.8 x 10.905 mm (`MediaDimensions`) |
| power | 4 AA in the back, or DC IN in the top edge: 9 V (`gamecom_ac_adapter`); the plug's size is not known |

- **The screen is touched**, by a finger, a laser or the pen: a `HandheldTouchPad` on the picture, to the core's pointer.
  The pen comes out of its trough (`Stylus`; `StylusBay` is its blunt end, made by the model where the shell has none).
- **ON/OFF is a push button**, so there is no `PowerSwitch`. Each press switches over.
- **The keys are an assumption.** The core's page says only that it takes touch and the right stick; it publishes no list of
  buttons. `RetroSystemModelGamecom.KEYS` has A, B, C, D on A, B, X, Y, MENU on SELECT, SOUND on L, PAUSE on START. Check it
  with the core and change it there.
- **Two slots, one cartridge.** The cartridge goes sideways into CARTRIDGE 1, label to the back. CARTRIDGE 2 stays empty,
  though the core has a subsystem for two.
- **With no cartridge it does not start.** The real one has software of its own and the core says it runs without content,
  but `BiosBoot` takes only measured rows.
- The coin cell's door and the COM PORT's cover are fixed.
- **Not run here with the core or a game.**

`Tests/gamecom_tests.tscn`.
