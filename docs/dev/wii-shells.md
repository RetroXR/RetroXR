# The Wii Wheel and the Wii Zapper

`WiiWheel` (RVL-024) and `WiiZapper` (RVL-023): shells with no electronics that a Wii Remote
lies in, primitives on the Wii and Wii U cards. `WiiRemoteShell` is what they share. Nothing
in them reaches a core.

## The hands on the shell work what is in it

The shell tells the remote who holds it, `Wiimote.carried_by(shell, primary, secondary,
desktop, sideways)`, at every change of its own hold, and the remote reads those hands where
it reads the hands on itself (`_holding_ctrl`, `_get_secondary_ctrl`, `_desktop_held`,
`_is_held_in_two_hands`). `Nunchuk.carried_by` is the same with one hand. **That is the only
notion of a carrier there is: never copy bindings, stick or device-id code into a shell.** With
no carrier both are exactly what they were.

- **Wheel:** always the sideways remote (513, 2049 for a Remote Plus), with two hands, one or
  none. A Nunchuk in the remote still wins the id. Two hands steer by the line between them
  (`drive_aim`), not by their wrists.
- **Zapper:** the grip under the barrel has the trigger, which is the remote's B. The hand on
  it aims alone; the one behind is on the Nunchuk (stick, C, Z) and is only carried, so a thumb
  on its stick cannot move the aim. One hand alone always has the front grip; a second hand
  that closes on the front grip takes it over. The Nunchuk's cord must be in the remote: seated
  without it, it does nothing. A Zapper is never sideways.
- Both stay in the hand until the drop combo, as the remote does. The combo is the shell's to
  answer, whichever of the two runs first in the tree.
- On the desktop each rides in the remote's slot (`desktop_fps_snap`). A Nunchuk on the
  remote's cord that is NOT on the stand takes the second slot.

## The seats

- What is seated comes out only while nobody holds the shell (`reach_gate`): a socket outranks
  any pickable a hand touches, so a second hand would otherwise pull the remote out.
- **The seats are the MODELS' (RetroXR-models `nintendo/wii/wheel`, `/zapper`), turned once
  through where the xenu.wiimote and xenu.nunchuk models lie on the game's own remote and
  Nunchuk** (`REMOTE_MODEL_AT`, `NUNCHUK_MODEL_AT`), whose origins differ. Move a stand-in's
  walls, never a seat: a mod's shell uses the same ones. The script's header says what a mod
  hides and what it hangs where.
- The battery cover's own slot is off while seated, or the hand at the grip takes the cover. So
  SYNC needs the cover off beforehand.
- A strapped remote's strap hangs from the shell's `StrapExit`; a jacketed one does not go in
  (`wii-fittings.md`).
- **Neither takes a remote with a MotionPlus on, and none goes on a remote inside one.** Nintendo's
  MotionPlus manual (2009, European): it can stay on "unless you are using your Wii Remote with the Wii
  Zapper, Wii Wheel, or other accessories that attach in a similar way". A Remote Plus goes in. A room
  saved earlier with one in the wheel still loads so: a restore does not ask the seat.
- The stand-in wheel's rim is open at the right, where the real one is closed, for what is in the socket.

**Motion needs nothing special:** a body frozen in a snap zone reports the carry in
`linear_velocity` (measured 2026-12-25: a 1.88 m/s wave, no difference over 90 ticks).

A shell saves `remote` (and the Zapper `nunchuk`); each remote restores its own dongle and cord.

In a shared room a joiner gets what is seated with the snapshot. Seating one live has no event of its
own, as with the dongle and the GamePad cradle (NOT tried with two players).

`wii_shell_tests` has all of it. OWED: a headset, and a game (Mario Kart Wii, Link's Crossbow
Training).
