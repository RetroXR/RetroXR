# The console makers' mice

`ConsoleMouse` (`Scripts/Objects/peripherals/console_mouse.gd`, one scene) is every console maker's own mouse that
a shipped core reads, one row of `KINDS` each. The spawn token is `console_mouse:<kind>`, the save keeps `kind`.
The N64's, the Super NES's and the computers' mice are classes of their own.

| kind | mouse | port | core | third button (B) | fourth (stick's click) |
|---|---|---|---|---|---|
| `dreamcast` | HKT-4500 | controller | flycast | side button | - |
| `pcengine` | PI-PD6 | controller | mednafen_pce | RUN | SELECT |
| `pcfx` | FX-MOU | controller | mednafen_pcfx | - | - |
| `3do` | FZ-JM1 | controller | opera | middle | - |
| `ps2` | SCPH-10230 | **USB** | pcsx2 | wheel's press | - |
| `psx` | SCPH-1030, 1090 | controller | pcsx_rearmed | - | - |
| `saturn`, `saturn_white` | HSS-0102, HSS-0139 | controller | mednafen_saturn | middle | START |
| `megamouse` | MK-1645 | controller | genesis_plus_gx | center | START |
| `segamouse` | HAA-2651 | controller | genesis_plus_gx | - | - |
| `loopy` | XN-110 | controller | gloopy | - | - |

Trigger is left and A is right on all of them, and every button takes a fingertip. A physical mouse bound to the
port turns the wheel of those that have one.

**Which bit a button sends is the core's choice, not the button's place.** Read from each core's source:

- genesis_plus_gx reads the CENTER button off the wheel-down bit and START off the middle one.
- mednafen_saturn reads START off buttons 4 and 5.
- mednafen_pce reads RUN off the middle bit and SELECT off the same port's JOYPAD: `SetJoypadExtraButtons`, which
  netplay does not carry, so SELECT is local.

**The PlayStation 2's is a USB device.** `connector` is `usb_a`; USB socket k is core port k (`ps2-usb.md`), and
announcing `RETRO_DEVICE_MOUSE` there plugs an emulated HID mouse in and leaves the DualShock 2 where it is.

**A mod dresses one** with `api.dress(&"ConsoleMouse", ...)`, returning unless `mouse.kind` is its own: it replaces
`MouseVisual/Model` (buttons under the names in `KINDS`, each in its `<name>Pivot`), moves `CableAttachPoint` to the
model's `CordExit` and sets `plug_mesh_path`. The stand-in shells are built at the sizes of the measured models.

`console_mouse_tests` covers shape, port, bits, card rows and the save. In a real game
(`DevTools/input/console_input_probe`): Quake III Arena takes the Dreamcast's, moving it chooses in its menus.
**Not checked:** a game reading any of the others.
