# R.O.B. (NES-012) and the Family Computer Robot (HVC-012)

Nintendo's Robotic Operating Buddy, its Gyro Set (Gyromite) and Block Set (Stack-Up). The robot has no cable: it
watches the television. The game flashes the screen, R.O.B. turns, raises or lowers its shoulders, opens or closes
its arms, and with the Gyro Set's hands carries gyros between the holder, the spinner and the gyro tray, whose caps
press controller 2's A and B. Code: `RetroXR/Scripts/Objects/peripherals/rob/`. Scenes:
`RetroXR/Scenes/Objects/peripherals/rob/`. Spawned from the NES card ("R.O.B. (NES-012)", "Gyro Set (Gyromite)",
"Block Set (Stack-Up)") and the Famicom card (the HVC versions, cream and maroon).

## The hardware (looked up, not invented)

- **The protocol** (nesdev wiki "R.O.B."): one bit per vertical sync, a black screen a 0 and a lit one a 1 (the
  official games' 1 is $2A green). A command is 13 bits, `0 0 0 1 0 1 w 1 x 1 y 1 z`; wxyz: 0101 up 2 stops, 1100
  up 1, 0010 down 1, 1101 down 2, 0100 left, 1000 right, 0110 close, 1010 open, 1001 LED on, 0001 reset (LED off,
  arms open, seek the rightmost and top stops, back to the middle). The wiki and the firmware disassembly write the
  frame differently, so it was **measured** (below), not taken from either.
- **The robot** (RetroXR-models `nintendo/nes/rob`, from design patent USD296347 at the published 240 mm): five
  turn stops facing slots 5 4 3 2 1 at -124.7 -53.9 0 53.9 124.7 degrees (+ toward its own left, +X); the shoulders
  ride the spine through six stops 14 mm apart (spacing not measured: spread evenly); the arms are parallelograms
  opening 0 to 13.5 degrees, the hands keeping their heading; the head tilts 22.5 degrees either way by hand; four
  AA under the base; an OFF/ON slide on the rear block.
- **The pieces** (`nintendo/nes/rob-parts`, from fan replicas read as rulers and photographs): the holder in
  slots 4 and 5, the tray in 2 and 3, the spinner in 1, a block tray per slot (the manuals). Every key is the
  robot's slot T, and every cup, cap and dish lies where the hands come down at a turn and lift stop (`reach/`
  proves it). The tray's red cap is A, the blue B (the US manual). The spinner runs on one D cell.
- **A gyro must spin to stand on a cap** (the manual has R.O.B. set "a spinning gyro" on the plunger arm).

## Measured on fceumm

`DevTools/input/rob_flash_probe` runs a game with libretro-godot's frame-luma watch armed and writes every
emulated frame's mean brightness (Gyromite and Stack-Up from the owner's RomM through
`DevTools/romm/nes_rob_romm_probe`, 2026-12-11):

- A command **blanks the screen for its 13 frames**: each 0 pure black (mean luma 0.00), each 1 the green (0.64),
  between ordinary screens (Gyromite's playfield 0.16-0.26, its title 0.10). Every frame matched the nesdev
  layout. Gyromite's DIRECT mode sends UP and DOWN as 2-stop moves, LEFT, RIGHT, A = OPEN, B = CLOSE; Stack-Up's
  DIRECT sends 1-stop moves (up1, down1 measured) and CLOSE/OPEN.
- Both games' TEST mode send the **aiming stream**: black and a dim 0.13 on alternate frames, for ever.
- LED_ON and RESET were sent by neither game's menus: their codes are the wiki's, **unmeasured**.
- So **black decides, not a brightness threshold** (`RobDecoder`): <= 0.03 is a 0, >= 0.08 a 1, between (and an
  unread frame, -1) holds. A fixed 0.3 missed TEST's 0.13; a running midpoint read game-screen noise as bits.
  Gameplay never shows the three black frames a command starts with. The control leg (`brix.nes`) decodes nothing.

## How the room does it

- **libretro-godot `FrameLuma.hpp`**: `SetFrameLumaWatch(bool)` / `TakeFrameLuma()` on `Libretro`. While armed,
  `VideoHandler::RefreshCallback` takes a 24 x 18 grid mean of every SOFTWARE frame on the emulation thread
  (a duplicated frame repeats the last value; a netplay replay frame is skipped; a hardware frame queues -1 and
  says so once). A bit is one vsync and the room draws at 72/90 Hz with late readback, so the texture cannot be
  sampled instead. The video handler is rebuilt per core start: `NesRob` re-arms the (idempotent) watch on every
  look. Rebuilt for windows AND android.
- **`RobEye`**: the set a robot sees is switched on, its glass inside a 15 degree cone of the eyes, within 3 m,
  facing the robot, with nothing of layers 1 and 3 between (IrBus's mask). **The view is judged from where the eyes
  look with the body at its middle stop** (`NesRob.eyes_home_xform`, the head's tilt included): the head turns with
  the body, and the games turn the robot through 250 degrees and keep talking to it, so the real sensor reads the
  set's light in the room. Judged from the turned head, the robot went blind after its first LEFT (the first
  windowed run). The machine read is the set's selected input that `sends_video_to` it (as `TvDisplay`). Several
  robots on one machine share each tick's drain (`frames_for`, `claim`/`unclaim`). `RetroTV.GROUP` finds the sets.
- **`RobDrive`**: the motors, plain data stepped each physics tick. Commands queue (at most 8) and run in order.
  Power-on runs the reset routine unless the room was LOADED with the robot on (`_skip_home`).
- **`NesRob`** (XRToolsPickable): its rig is the model's (`RobGeometry`, WRITTEN by `Tools/gen/gen_rob_geometry.py`
  from the GLBs' glTF JSON: every node's transform and every mesh's bounding box), so the primitive is the model's
  size and the xenu.rob mod only moves meshes onto it. Grip: as the arms FINISH closing, with a matched pair of
  hand attachments, the piece whose GripAnchor is within 12 mm across and 9 mm up or down of the claws' middle is
  held; when the arms open past the stop it is released into the seat under it (15 mm) or falls.
- **`RobPiece`** and its kinds: FREE, SEATED (on another piece's seat), KEYED (in a robot's slot), ON_HAND, HELD.
  A follower is frozen and put where its holder says each tick, with a collision exception against its holder (a
  kinematic key inside the robot's base box otherwise shoved the robot). Let go by a hand: key (5 cm, 35 degrees),
  slip onto a robot hand (4.5 cm), or stand in a free seat (3.5 cm).
- **The tray presses the pad it holds**: any NES or Famicom pad let go standing near `ControllerAnchor` stands in
  the rail; `AnimatedController.set_external_buttons(source, mask)` ORs the caps' A/B into the pad's own
  `_send_joypad`, so it goes through the pad's port filter, `netplay_route` and cap animation as a thumb does.
- **`RobGyro`**: spun to 2000 rpm on a running spinner (800 rpm/s), runs down 22 rpm/s, topples off a cap below
  600 rpm (ESTIMATES: about a minute on the cap). Shown turning at most 3 rev/s.
- **Saves**: `nes_rob` (variant, turn, lift, arms, LED) and one row for the piece family (`rob_hand` side and kind,
  `rob_block` color, `rob_block_tray` slot, and `rob_mode`/`rob_host`/`rob_anchor`, the tray's `rob_pad`). The
  switches and the head tilt are controls (CONTROL_GROUP).
- **Sets** (`RobSets`): a set token spawns every piece, keyed onto the nearest robot within 2 m as the manual lays
  them out (gyros in the holder, a block on each tray, the hands on), else in a row. A picture request gets one piece.

## The modeled pieces (xenu.rob)

RetroXR-models `mods/xenu.rob` dresses every class by its rig: each model mesh goes into the stand-in's holder of
the same name (identity transform) and what was there is hidden. The files carry their standard editions (robot
NES gray, pieces Famicom cream); the other edition is a tint by material name plus the other picture (the robot's
`prints_hvc`, the gyro's English sticker). Probes mount it in-process from `RetroXR/mods/xenu.rob.zip`
(`rob_gyromite_probe.mount_rob_mod`, which must KEEP the RetroMod and its ModApi: both RefCounted, a dropped one
dresses nothing and says nothing).

## Estimates (no source)

Motor speeds (45 deg/s, 20 mm/s, 18 deg/s), the eye's cone and reach, the gyro's spin-up, run-down and standing
speed, the queue's length, the six lift stops' even spacing (the model's), and that a gyro on the spinner reaches
it from lift stop 1 (the model's accepted 102.5 mm spinner).

## Checks

- `rob_tests` (137 cases): `decode/` (the measured frames), `drive/`, `rig/`, `reach/` (every seat under the hands at
  a stop), `eye/`, `grip/` (the whole Gyromite cycle; the pad's A seen on port 2 by an input filter), `hand/`,
  `key/`, `save/`, `spawn/`. Mutation-tested: the pad hook removed and the caps swapped each go red.
- libretro-godot `tests/frame_luma_test.cpp`.
- `DevTools/room/rob_gyromite_probe` (windowed, real fceumm + Gyromite on a real set, `--mod`, `--leg=off` the
  control): DIRECT mode drives the robot through the cycle; A reaches port 2. `DevTools/models/rob_render_probe`
  (stills, `--mod`).

## Traps met

- Gyromite's DIRECT mode moves only 2 stops; the holder is at an even stop (4), the spinner and caps at odd ones
  (1, 5). A 2-stop move clamped at the bottom (or the top) flips the parity, as on the hardware.
- Python `open(..., "w")` on Windows writes CRLF: give it `newline="\n"`.

## OWED

A headset (the switch, the head tilt, hands putting pieces on), a Quest run (the frame-luma watch on android), a
real two-peer session (each peer reads its own picture; only the tray's pad owner's press reaches the core, so the
session stays consistent, but pieces may differ between peers), motor sounds (none recorded), a full Gyromite or
Stack-Up game played through, LED_ON and RESET seen from a game, finger presses on the tray's caps.
