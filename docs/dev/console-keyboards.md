# The console makers' keyboards

`ConsoleKeyboard` (`Scripts/Objects/peripherals/console_keyboard.gd`, one scene) is a `RetroKeyboard` with a console
maker's own keys, case and plug, one row of `KINDS` each. The spawn token is `console_keyboard:<kind>`, the save keeps
`kind`.

| kind | keyboard | keys | port | core |
|---|---|---|---|---|
| `dc_us`, `dc_uk`, `dc_de` | HKT-7620, 7630, 7632 | 104, 105, 105 | controller | flycast |
| `dc_jp`, `dc_clear` | HKT-7600, HKT-4000 | 92 | controller | flycast |
| `ps2_en`, `ps2_jp` | SCPH-10240 | 103, 106 | **USB** | pcsx2 |
| `saturn_jp` | HSS-0129 | 89 | controller | mednafen_saturn |
| `saturn_us` | the Net Link's, with its adaptor MK-80120 | 104 | controller | mednafen_saturn |

**Every key is where the real one is.** `ConsoleKeyboardLayouts` is written by `Tools/gen/make_console_keyboards.py`
from RetroXR-models' GLBs and keymaps; the stand-in caps are baked from it, a scene a kind, by
`DevTools/gen/gen_console_keycaps.tscn`. Run both after a model changes. A key sends the code of its PLACE (its USB HID
usage), so the German Z sends what a US Y does: the game's own layout setting reads it.

**Which port the keys go to.** flycast takes the libretro keyboard callback, which has no port, and its handler fills
port A's keys only (`shell/libretro/libretro.cpp`, `kb_key[0]`): **a keyboard in ports B to D is announced there but
types nothing.** pcsx2 reads each USB keyboard on the port it was announced on, and Beetle Saturn each of its own (`by_port`), so
`_key_port()` gives `_core_key` the socket's number. The netplay schedule carries no port with a key: there the keys go to the machine's first.

**Keys that move and send nothing useful:**

- Yen, Ro, Muhenkan, Henkan and Kana: libretro has no code for them (code 0, never sent).
- flycast's map has no S1 to S3, Alt, or the extra key beside the European left SHIFT.
- Beetle Saturn's map (`input.c` `ss_keyboard_map`) has no Print Screen, Windows or Menu key.
- pcsx2's map has no number pad, Print Screen, Scroll Lock, Pause, Num Lock or that extra key.

**A mod dresses one** with `api.dress(&"ConsoleKeyboard", ...)`, returning unless `kind` is its own: its model goes
under `Shell` before the board is ready. Caps named as the layout names them (`Key_A`) become the keys, going straight
into the deck; the stand-in case and caps are then not made. It sets `plug_mesh_path` for the plug.

**The Net Link keyboard is a PS/2 one**, and the adaptor between it and the console is the plug on its cord: the two were
sold together. A mod's `plug_mesh_path` for it is the adaptor, with a `PlugAnchor` at its plug's shoulder and a
`SocketAnchor`, where the game seats its own PS/2 plug. The adaptor takes no other keyboard here.

`console_keyboard_tests` covers the keys, ports, typing, a mod's caps, the card rows and the save.
In a real game
(`DevTools/input/console_input_probe`): Quake III Arena takes the Dreamcast's, ENTER works its menus. **Not checked:** a
game reading the PlayStation 2's.
