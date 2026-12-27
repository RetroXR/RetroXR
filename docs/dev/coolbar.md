# The MORAL i9 (Coolbar)

Nicai's "DaDa" i9, a Chinese touch phone sold as the MORAL i9, as the Coolbar platform's machine. The detailed one is a mod
(RetroXR-models `nicai/i9`: `xenu.morali9`). The script it shares is in `ti83.md`.

| | |
|---|---|
| systemid | `coolbar` |
| core | `coolbaremu` |
| content | `cbe`, needed; no firmware |
| in the room | `nicai_i9_primitive` (`RetroSystemModelNicaiI9`), persisted |

**Not tried with the core running**: it was on no machine this was written on. What the keys send is from the core's
source.

- **The screen** is a `HandheldTouchPad` on the picture, port 0, index 0. The picture is fitted to the panel in its own shape;
  a wide one is turned, its top to the phone's right, and the touch turns with it (`fit_picture`).
- **The keys**. The core reads a keypad phone's keys off a RetroPad: left soft key A, OK START, right soft key B, the arrows,
  `*` X, `#` Y. The i9 has three keys under the glass, and Call, the middle one and End are given the two soft keys and OK:
  **this game's choice**, not something found out about the phone. The pad's other buttons reach the core as they are.
- **Power** is End: a press switches the phone on, a second and a half switches it off. The battery is inside.
- **The rocker** is the volume (0.1 a press); the camera key does nothing.
- **A game** is a microSD card in the left side, below the sockets. Where the real phone took its card is not known: no
  picture shows a slot, and the back has no door's line.
- **Sound** also leaves by a 3.5 mm jack in the left side.
