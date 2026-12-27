# Arcadia 2001

Emerson's Arcadia 2001 (`arcadia`, AmiArcadia) in primitives: `arcadia2001_primitive`
(`RetroSystemModelArcadia2001`), its two wired `Arcadia2001Pad`s, a `SystemCard` of kind
`arcadia_overlay`, and `arcadia2001_ac_adapter`. xenu.arcadia, xenu.arcadiacart and xenu.arcadiaoverlay
put RetroXR-models' `emerson/arcadia-2001` on them. Parts by name: see hyperscan.md.

| Control | Sent as |
|---|---|
| Keys 1, 4, 5, 6, 0, Clear, Enter | B, Y, X, R3, R, L3, R2 |
| Keys 2, 3, 7, 8, 9 | the right stick: down, down-right, up-left, up, up-right |
| ACTION (both) | A (the core's key 2) |
| Disc and stick | the D-pad (and the left stick) |
| Console START, SELECT, OPTION | START, SELECT ("Console A"), L ("Console B") on player 1's pad |

- **Not confirmed:** which of SELECT and OPTION is the core's Console A and which Console B.
- SELECT, OPTION and START go through `AnimatedController.set_external_buttons(&"console", ...)`, held at
  least 0.1 s. RESET is the game's own reset.
- **RF only,** by a captive TV cord (`captive_rf_lead`), channel 3 or 4 at the back.
- **The slot** is set for the 97.6 mm cartridge; one in a longer body raises it by half the difference
  (`play_cartridge_insert`), so its foot goes no deeper.
- **An overlay** lies in a zone on the pad, and is then pointed at only by its top edge: the keys under it
  still take a pointer.
- The 12 V adapter was never measured: its size is a guess.
- Not run here with the core or a game.

`Tests/arcadia_tests.tscn`.
