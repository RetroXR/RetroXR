# HyperScan

Mattel's HyperScan (`hyperscan`, HyperScanEmu) in primitives: `hyperscan_primitive`
(`RetroSystemModelHyperscan`), `HyperscanPad`, a `SystemCard` of kind `hyperscan_card`, and
`hyperscan_ac_adapter`. xenu.hyperscan, xenu.hyperscanpad, xenu.hyperscancard and
xenu.hyperscanadapter put RetroXR-models' `mattel/hyperscan` on them.

- **Parts by name.** `RetroSystemModelStandIn._build_case()` makes a node `Shell` holding the parts and
  markers under the model's own names; everything else finds them with `_part()`. A mod's model overrides
  `_build_case` with `_load_case(<glb>)` and nothing more. `StandInSolids` draws the plain solids (mm).
- **The disc lid** has no button: `LiftHinge`, held anywhere on its free half, 0 to 76 degrees; the disc
  goes in and out past 38. The menu's Open and Close move it too.
- **The scan half** folds over it: `FoldHinge`, 0 to 180, half at each of the bar's two axes; let go, it
  falls the way it leans. Folding puts the lid down and stops its hinge; Open unfolds first. Its collision
  boxes (`Body3`) follow it.
- **Hinge frames.** `VRHinge` measures about its target's local X, so each hinge turns a hidden `...Swing`
  frame on the real line, and its `rotation_changed` turns the part.
- **Cards are for show.** The core takes a card only as a 120-byte image in its own save memory, switched
  by L3 on port 1; the game has no way to put one there, so a card on the plate does nothing. The pads
  never send L3. Real scanning would need the frontend to write that image and pulse L3.
- **Picture** on the game's captive composite lead; no sockets. No RESET.
- Firmware: `hyperscanemu/spg290.bin` and `hyperscan.bin`. Not run here with the core or a game.

`Tests/hyperscan_tests.tscn`.
