# The Nintendo 64 Mouse

`N64Mouse` (`Scripts/Objects/peripherals/n64_mouse.gd`, spawn id `n64_mouse`, on the N64's card) is the NUS-017,
sold in Japan with Mario Artist: Paint Studio: a two-button `RetroMouse` on an N64 controller plug. It reports on
the port it is in. The mod `xenu.n64mouse` dresses it.

**What a game is told.** The port is announced `RETRO_DEVICE_MOUSE` (2). A core that knows it answers the joybus
as the real mouse does: type `02 00` (relative counters, where a controller is `05 00`), status 0, no pak. Left is
A, right is B, and the two stick bytes are the travel since the last read, right and UP positive, a signed byte
each. `InputHandler` latches the deltas once a frame, so a game that reads twice in a frame is told the move twice.

| core | mouse |
|---|---|
| `parallel_n64` (desktop's pick) | yes, any port |
| `mupen64plus_next`, `mupen64plus_next_gles3` (the Quest's pick) up to v10 | NO: the id is unknown to it and the port stays a controller |
| the same with `docs/patches/libretro/mupen64plus-next-n64-mouse.patch` | yes, any port. Not released yet: it is for the fork's next tag, and `CoreSources.known_tag` moves with it |

**It must be in before POWER.** Both cores choose what a port IS when the content loads. Plugged in later the
buttons and travel do arrive, but the port still says it is a controller, and a game made for the mouse looks for
one. Turn the console off and on.

**A core with no mouse says so.** `RetroSystem._warn_n64_mouse` runs when the core has published its device lists:
with an `N64Mouse` in a port whose list has no mouse, the machine shows a notice (`n64_mouse_unread_port`).

**How it was checked.** `DevTools/cores/n64_port_rom.py` writes a bare ROM that asks each port 00 and 01 and
leaves the answers in RDRAM; `n64_port_host.c` loads a core, sets port 2 to a mouse and prints them (2026-12-25,
both cores built from source on Linux, interpreter and Angrylion). Both gave type `0200`, both buttons, and
(5, -3) as (5, 3); ±4000 clamps to 127 / -128; plugged in late, `0500`. **Still owed:** a real mouse game (Mario
Artist on the 64DD) in the headset, for the feel of `sensitivity` 2400, which is the Super NES mouse's.

`n64_mouse_tests` covers the object: its shape, the port it fits, the notice, its card row and its save.
