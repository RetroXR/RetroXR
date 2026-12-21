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
- **The head does NOT turn** (Nintendo's patent US 4,729,563, Yokoi, 1985): "the head 106 is supported by the fixed
  shaft 132 ... therefore the image receiving part 108 thereof can be maintained all the time in the state of facing
  ... the screen ... even if the robot main unit 104 is rotated". The shaft is hollow (the head's wires run down it)
  and the main unit turns on a sleeve round it, the shoulders riding racks cut in that sleeve; the manuals' DIRECT
  controls turn "the arms", and the player aims the head at the set once, in TEST. **The model's rig is wrong here**
  (RetroXR-models `nintendo/nes/rob` nests HeadPivot under TurnPivot, its SPEC S19): `NesRob._mount_head` moves the
  head onto the robot, and the cap and cradle under it into `ShaftTop` (the model draws those on the turning spine,
  so with xenu.rob they still turn under the head: fix the rig in the model, OWED).
- **The pieces** (`nintendo/nes/rob-parts`, from fan replicas read as rulers and photographs): the holder in
  slots 4 and 5, the tray in 2 and 3, the spinner in 1, a block tray per slot (the manuals). Every key is the
  robot's slot T, and every cup, cap and dish lies where the hands come down at a turn and lift stop (`reach/`
  proves it). **The tray's BLUE cap is A, the red B**: measured in the game (Gyromite GAME A on
  fceumm, `rob_flash_probe --steps=...:2:a`: controller 2's A lowers the blue gates, B leaves them) and what the
  tray's shape gives (levers side by side, never crossing; the pad face to them, cord edge up). It was red A,
  blue B from the first build to 2026-12-13, taken from no measurement. The spinner runs on one D cell.
- **Putting a piece back is a LET-GO by a hand OR the laser** (2026-12-13: a player could not put anything back
  on). `function_pickup`'s ray carry (the laser, and the desktop's hand) never emits `picked_up`/`dropped`, only
  `ray_grabbed`/`ray_dropped`, and `is_picked_up()` is false all the while: every piece listens to both and asks
  `RobPiece.player_holds()` (a grab OR a `ray_holder`), and so does the gyro tray watching for a pad. The reaches
  are generous because a hand in a headset misses a few centimeters and nothing shows the target: a slot 10 cm and
  60 degrees, a seat 6 cm, a hand attachment 8 cm (only where its OWN hand is the nearer), the pad 12 cm. Every
  piece's menu also says it (`options_choices`): R.O.B. Loose / On R.O.B. (a block tray takes the nearest FREE
  slot), Seat, the tray's Controller, the spinner's and R.O.B.'s Power. `rob_tests laser/ menu/`.
- **Held near where it goes, a piece is DRAWN there, outlined orange, as a snap zone's preview** (2026-12-13). The
  fork's grab driver asks a held object's `seat_preview(want) -> Variant` (or a callable in
  `XRToolsGrabDriver.seat_previewers`) when no snap zone answers, and draws the answer as it draws a zone's
  (`own_seat_pose`; the laser's `_apply_socket_preview` too). `RobPiece.find_place` is the ONE answer for both the
  preview and the let-go (`settle` takes it), so where it is drawn is where it lands. The gyro tray registers a
  previewer for a pad held by its rail. **A piece (or pad) TAKEN out of a place is not offered that place again
  until carried out of every reach once** (`RobPiece._left`, the tray's `_pad_left`): a gyro lifted off the
  spinner was otherwise drawn straight back into its cup, so on a desk, where the hold pose hardly moves, it could
  not be lifted out at all, and let go it went back in. `rob_tests preview/` (the driver's own `_preview_step`,
  mutation-tested).
- **The pad stands ALONG the rail, not in its middle** (`RobGyroTray.pad_stand`, 2026-12-13): slid until the
  middle of its own A and B is at the rail's middle, where the two levers' heads are (the model's pins, 9 mm either
  side), 33 mm for the stock NES pad, its d-pad end out past the rail's end, as photographs of the set show. This
  is the game's pose, so the `xenu.rob` model's lever heads now face A and B too (the model's ControllerAnchor
  "pose assumed" put the pad's middle there, its pins on SELECT and START).
- **The stand-in tray's pushers meet the pad's own caps** (2026-12-13; the stand-in's two levers both ended at the
  rail's middle, behind the pad, and its spine ran on through the pad). Per button a white pin straight out of the
  spine's end (the levers' heads, `HEAD_OUT` 19 mm short of the rail's middle) square onto the pad's face, its tip
  0.5 mm off the cap, sliding in by the gap plus the cap's own press depth when its cap is down. (A first version
  stood the pad in the rail's middle and reached sideways to its buttons on links from the caps.) Where it stands
  is read off the PAD in the rail (`_fit_pushers` ->
  `_pad_cap`: `AnimatedController._anim.buttons`, the cap node's meshes measured at rest; the stock pad's `BtnA`
  is an empty over `BtnA_Controller_0`, 7.2 mm off its origin), so the stock pad, a mod's or a Famicom pad all
  line up. The model's own levers still turn by `LEVER_TIP`. `rob_tests pusher/`. The model (the `xenu.rob` mod)
  is unchanged.
- **The bodies are on the laser's layer too** (`collision_layer` 1048580, 2026-12-21): a VR hand's laser meets only layers
  21 and 23, and the pieces have no `PointerArea`, so only the desktop's pointer could take them. `rob_tests laser/`.
- **A gyro set back right where it was taken goes back** (`BACK_REACH`, 2.5 cm): the taken-from place is not drawn,
  but a let-go over it seats it (lifted a little and set down on the spinner, it used to drop through). The robot's
  own placing never used that rule: Gyromite DIRECT mode on the stand-in, holder -> spinner (spun up) -> red cap,
  passes (`rob_game_probe`, 2026-12-13).
- **A gyro goes down WITH the cap** (`RobPiece.seat_xform`, the tray's override): the cap sank 2.5 mm and the gyro
  stayed where it had been. `rob_tests grip/`.
- **The gyro hands STOP on a gyro** (`NesRob._step_lift` / `_lift_floor`, `RobGyro.CLAW_FLOOR`, 2026-12-13): over
  a gyro standing on a seat (or the held one once set on a seat), the body comes down only until the hands'
  undersides are on its disc, their claws 4.2 mm down the tube; the drive's stop count goes on (a slipping
  clutch), so the next UP first takes that slack back. `_apply_pose()` is a pose SET (it snaps the shown lift to
  the motor's); the per-tick path is `_show_pose()`. Before, a stop too low at the holder the hands stood in the
  gyro's disc and closed on nothing. With it a gyro is taken from EITHER stop next under its grip, so Gyromite
  plays on DIRECT's two-stop moves with no trip to the bottom (`rob_game_probe --plain`): the spinner's cup
  (stop 1) is put down on from the top stop (it falls 16.5 mm in) and taken from stop 2; the caps (stop 5) are
  put down on from stop 4 (14 mm over) and taken after one more DOWN.
- **What else stops the gyro hands** (`_lift_floor`, 2026-12-13 review): an EMPTY cup's rim (the spinner's stands
  in their way from stop 3 down; they went through its tower), and, carrying a gyro, its point on the top of one
  already seated (the two passed through each other). A robot stopped short saves where it stands (`lift_at`) and
  loads there, waiting 30 ticks for its pieces before the lift is let down. `rob_tests loose/`.
- **Let go of means loose** (the same review, each found by reading and confirmed red before the fix): a pad the
  tray gives up (its menu's None, another pad stood in, the tray deleted) is unfrozen (`release_pad`; it hung
  frozen in the rail or in the air); a hand attachment pulled off while the hands hold something drops it after
  `UNFIT_TICKS` (it stayed between bare hands; the wait is for a loaded room, which may put the held piece back
  before the hands); and only a robot that comes back ON with the room skips its trip home (`_skip_home_until`:
  saved switched off, it skipped homing at the next switch-on, however much later). Checked and NOT a bug: a keyed
  piece set loose from its menu comes out of the robot's base without a shove.
- **Hands on a piece's own axis never knock it** (`_sweep`: within 18 mm across, any height): closed a stop over a
  gyro in the holder the claws nicked its top and knocked it out of its cup (the player's log: "closed on
  nothing", then "hit", "knocked off RobGyroHolder", over and over). The gyro's axle shape stops at the tube's
  top (the open hands turning away at the top stop clipped the pin of a gyro on the spinner).
- **Two z-fights on the stand-ins**: a hand attachment's sleeve began flush with the hand block's inner face
  (now 0.4 mm inward of it), and the tray's spine and arms had one top (the spine's is 0.6 mm higher).
- **Let go over a seat from above, a piece FALLS INTO it** (`RobPiece._let_fall` / `_fall_step`, 2026-12-13): for
  1.5 s after a let-go (the robot's hands opening, or a player's hand that seated it nowhere), a loose upright
  piece coming within 12 mm above a free seat, 15 mm across, is seated (swept between ticks: 18 mm a tick after a
  6 cm fall). Only a LET-GO arms it: a piece knocked off, toppled or taken off from its menu is never caught by the
  seat it left. Why: Gyromite's DIRECT mode moves two stops at a time and the spinner's cup is at stop 1, so a
  player brings the gyro round at the top stop, 16.5 mm over the cup, 1.5 mm past the 15 mm the robot sets down
  from. Opened there the gyro was left loose, and a still, upright, spinning gyro was at once STOOD by `_stand` on
  whatever its ray found below, the motor box 4 cm down, the spindle through its disc (the player's own log:
  "no seat under the hands; it drops", "stands on its point"). Three fixes: the fall above; `RobGyro._stand` stands
  a gyro only on a surface within `STAND_GAP` (8 mm) of its point, never one let go in the air; and the spinner's
  spindle and cup are solid (`SpindleShape`; the box alone let a loose gyro rest inside the spindle).
- **Lowered past a seat, a held piece RESTS on it** (`RobPiece._rest_on_seat`): the hold coming down through a free
  seat's height within 15 mm across latches the seat, and the piece stays at it while the hands go on down (a
  gyro's claws slide down its tube), until they come back up to it or turn away. Before, a gyro lowered to stop 2
  over the spinner sank 11.5 mm into the cup while held, and at stop 3 (25.5 mm under) was let go inside the motor
  box. A piece taken from a seat by hands closed below it stays on the seat until they lift it. `rob_tests fall/`.
- **The power switches**: R.O.B.'s OFF/ON slide is on the BACK of its base on its right (beside the coil cord), the
  spinner's on its FRONT at the bottom; both small, as the real ones; both also on their menus. On the stand-ins
  the model's knob was buried (R.O.B.'s 4 mm inside the solid rear block, the spinner's 0.2 mm proud): R.O.B.'s
  rear block has the switch's pocket let in and both knobs reach out of their faces.
- **The five block trays are ONE part** ("NES-014 Block Trays (5)", consumer part 222 "Block Trays (5)": any tray in
  any slot; the numbers are on R.O.B.'s base), so the game has ONE `RobBlockTray`: let go at any free slot it keys
  in. The model, fitted to the robot's model, draws one arm per slot (`blocktray1` to `5`, its README: the hands come
  down 50.1 mm out at slots 1 and 5, 56.6 at 2 and 4, slot 3's T 5.6 lower), so a keyed tray WEARS its slot's
  (`tray_slot`, `set_shape` -> `RobPiece._rebuild`, which says `reshaped`: the xenu.rob mod dresses it again), loose
  the middle one's; the dish (`BlockSeatAnchor`) is the same on all five, so a block on it rides along. The menu
  offers one Block Tray; a default kept as `block_tray_<n>` still builds it.
- **A gyro must spin to stand on a cap** (the manual has R.O.B. set "a spinning gyro" on the plunger arm).
- **Stack-Up starts with ONE stack on tray 3**, "from top to bottom ... red, white, blue, yellow and green" (its
  manual, DIRECT and MEMORY alike). Its DIRECT mode is Professor Hector jumping on a 3 x 3 panel of keys with the
  d-pad (LEFT UP RIGHT / three blanks / OPEN DOWN CLOSE, starting in the middle): the key he lands on is the
  command sent, so a key is repeated by hopping off and back on. MEMORY writes up to 100 keys and plays them back.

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
  facing the robot, with nothing of layers 1 and 3 between (IrBus's mask). The head stays on its fixed shaft, so
  turning the body never takes the set out of view (with the head on the turntable, as the model rigs it, the robot
  went blind after its first LEFT in the first windowed run). The machine read is the set's selected input that `sends_video_to` it (as `TvDisplay`). Several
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
- **The cells are on the models' own seats**: R.O.B.'s four AA on `BatteryAA1-4` (two rows of two end to end, +
  ends alternating, the game's seat convention, which the model follows), under a `CoverSlots` cover the model's
  `BatteryCover` size at `BatteryCoverPivot`, flush with an underside left open over it (`RobPrim.floor_with_hole`,
  a dark well inside); the spinner's D on `BatteryD1` under its door at `BatteryDoorPivot`, its body cut by
  `BatteryBay.pocketed_box` (`RobPrim.build_bay`). The xenu.rob mod draws neither model cover: the game's are the
  ones a hand takes off. With power simulation on, an empty bay is a dead supply (a room with no wall outlet powers
  everything anyway, `MainsPower.room_has_mains`).
- **Knocking things over** (`NesRob._sweep`): each tick the motors move, the hands (the model's `HandL/R` boxes), the
  hand attachments and whatever the hands carry (with what stands on it) are swept against the loose objects' layer,
  every shape shrunk 1.5 mm so resting contact (a block taken off the one it sat on) is not a hit. A SEATED piece
  met is knocked off with everything standing on it (`RobPiece.knock`), a loose one pushed. Not swept: the robot,
  what it keys and wears, what it carries, and the piece the hands are round. So, as on the hardware, the robot must
  LIFT before it turns and lower onto its target: turned in at a block's height, a hand sweeps it off (the Stack-Up
  sequences in `rob_tests stack/` and the probe were written turning in low, and the sweep caught them). The arms'
  bars and the body's pods are not swept (ESTIMATE). A block taken out of a stack lifts the blocks on it.
- **A loose gyro is a top** (`RobGyro._stand`): once it rests near upright spinning above STAND_RPM it stands on its
  point, KINEMATICALLY (frozen on its tip at the surface a ray finds), leaning in a precession wobble that widens
  from 1.5 to 12 degrees as it slows; below STAND_RPM it is handed back to physics with a tip-over spin the way it
  leaned, comes to rest on its rim and point (about 11 degrees over: a low wide disc over a short point), and rubs
  to a stop fast. Physics could not stand it: Jolt let any small point compounded with the disc sink about 8 mm
  into the table onto the disc (the project's 2 cm penetration slop), measured with plain bodies too.
- **The coiled cord** (the model leaves it out, marking `CordExitBody` on the shoulder block's back and
  `CordExitBase` at the base's grommet, each leaving along its -Z) is drawn by `NesRob` for both bodies: 22 turns
  along a sagging curve between the two ends, rebuilt when the body moves, so it stretches as the shoulders rise and
  swings round as the body turns. Coil size, turns and sag are ESTIMATES.
- **`RobGyro`**: spun to 2000 rpm on a running spinner (800 rpm/s), runs down 22 rpm/s, is BRAKED in a holder's
  rubber cup (`CUP_BRAKE` 1400 rpm/s: still in about 1.4 s from full speed; an estimate, 2026-12-13; it ran down
  there as slowly as in a hand), topples off a cap below
  600 rpm (ESTIMATES: about a minute on the cap). Shown turning at most 3 rev/s.
- **Saves**: `nes_rob` (variant, turn, lift, arms, LED) and one row for the piece family (`rob_hand` side and kind,
  `rob_block` color, `rob_block_tray` slot, and `rob_mode`/`rob_host`/`rob_anchor`, the tray's `rob_pad`). The
  switches and the head tilt are controls (CONTROL_GROUP).
- **Sets** (`RobSets`): a set token spawns every piece, keyed onto the nearest robot within 2 m as the manuals lay
  them out (gyros in the holder; the blocks in one stack on tray 3, red on top; the hands on), else in a row.
  **Held, a set's tile offers its pieces one at a time** (the row's `variants`, `RobSets.*_PIECES`, the whole set
  first as a plain press gives it; `variants_heading` "Piece" names the card's choices): a piece comes to the hand
  (`RobSets.piece_for`) and keys into a free slot, onto a hand or into a seat where it is let go. A set's tile
  pictures the whole set laid out round a robot (`RobSets.picture_piece`), a piece's the piece. A picture request gets one piece.
  **The green "Goes onto the R.O.B." on a set's tile is asked again every 0.5 s while the menu is out**
  (`SpawnMenuSpawnView._refresh_good_notes`; such a row carries its label hidden): asked only when the page was
  built, it never lit for a robot spawned after, since the menu keeps its pages (2026-12-16). And it says so only
  while the set would go on WHOLE (`RobSets.fits_on`: all five slots and both hands free; both sets use every
  slot, so with a set already on, a new one is laid out beside it and the line is off). `rob_tests fits/`.
- **A robot being deleted is gone to its pieces at once** (`Vanish.is_vanishing(host)` in `RobPiece._physics_process`):
  a deleted object shrinks to 0.001 and sinks 0.44 m through the floor for 0.3 s before it leaves the tree, and the
  keyed pieces followed it, the gyro tray's pad with them. They were set loose UNDER the floor, the pad's cord
  stretched up to the console (the player's "the controller wire floats around"). A tray being deleted gives up its
  pad the same way. `rob_tests trash/`.

## The Debug tab (2026-12-18)

R.O.B.'s menu (the generic `ObjectOptionsPanel`) has an **Options / Debug** tab strip. The strip is generic: any
object on that menu answering `debug_state()` (the `[[section, [[label, value], ...]], ...]` every Debug tab uses,
`DebugRows`) gets it, with optional push buttons from `debug_actions()` (`[{caption, items, note}]`) sent back as
`debug_act(row, item)`. Facts are read every 0.25 s while the tab shows, buttons only when they change. Lock,
delete and power rows stay under both tabs; nothing in the menu may be a `ScrollContainer` (PowerMenuRows takes
the first one it finds), the page grows to fit.

- **Manual control**: Turn Left/Right, Shoulders Up 2/Up 1/Down 1/Down 2, Arms Open/Close, LED on, Reset. Each is
  the screen's command (`RobDecoder.*`) queued on the same `RobDrive`, so it moves, sounds, grips and knocks exactly
  as a game's flash does; switched off (or with no power) it is refused, logged `[ROB] ... manual ... refused`.
- **Sight**: the set it reads (model and node name), the input it is on (`RetroTV.source_name`), what that input
  shows, whether frames are being read, the aim stream, the last command read and how many since power-on.
- **Sets in the room**: every set, nearest first, `SEEN` or the first rule it fails (`off`, `too far`,
  `outside the cone`, `faces away`, `blocked`) with its distance and angle off the eyes. `RobEye.survey` is that
  list and `pick_tv` takes the nearest seen one from it, so the tab cannot disagree with the robot.
- **Motors**: the slot it faces, lift stop, arms, LED, queue, hands, what it holds.
- `rob_tests debug/` (30 cases; mutation-checked: a button that does not command, a wall not reported as blocked).

## The modeled pieces (xenu.rob)

RetroXR-models `mods/xenu.rob` dresses every class by its rig: each model mesh goes into the stand-in's holder of
the same name (identity transform) and what was there is hidden. The files carry their standard editions (robot
NES gray, pieces Famicom cream); the other edition is a tint by material name plus the other picture (the robot's
`prints_hvc`, the gyro's English sticker). Probes mount it in-process from `RetroXR/mods/xenu.rob.zip`
(`rob_game_probe.mount_rob_mod`, which must KEEP the RetroMod and its ModApi: both RefCounted, a dropped one
dresses nothing and says nothing).

## Motor sounds (2026-12-13)

R.O.B.'s three motors and the gyro spinner are heard. The sounds are SYNTHESIZED (`RetroXR/Audio/rob/`, 39
takes, 48 kHz mono 16-bit, `compress/mode=0`), by `Tools/gen/gen_rob_motor_sounds.py`, which rebuilds them bit for
bit and checks them (`--verify`); its targets were measured from a third-party video of a real R.O.B. playing
Gyromite, which is not shipped (`LICENSE-audio.txt`). What the video showed: the turn is a flat, chattering grind
(2.1 s a step on the real robot), the lift and the arms a brighter whine (~3.4 s), the lift carrying a gyro duller
and slower, the spinner a comb whose spacing glides 52 -> 73 Hz up and 82 -> 46 Hz down; a motor started ~0.17 s
after the screen's flash. Banks: `rob_{turn,lift,lift_loaded,arm}_{start,loop,stop}_0{1-3}` (start 0.25 s, loop
2 s seamless, stop 0.35 s) and `rob_spinner_{spinup,loop,rundown}_01` (10 / 2 / 13 s).

- **`RobMotorSounds`** (a child of `NesRob`, `motor_sounds()`): a motor sounds while it TRAVELS. `NesRob._hear_motors`
  hands over the drive's turn/lift/arm before and after each tick (after the block grip's stop), so a command the
  drive clamps (UP at the top), an LED step and a load's `set_pose` sound nothing, and a power cut mid-move is
  heard coasting down. One engagement is spin-up, loop for as long as it turns, coast-down, one take (never the one
  before) throughout. Steps queued back to back are ONE engagement (the drive starts the next in the tick the last
  ends; `GRACE` 0.05 s bridges an LED step between). The lift plays `lift_loaded` while `held_piece()` is not
  `is_resting()`, swapping loops mid-move with a crossfade. Stopped during its spin-up, a motor coasts down from the
  level it had reached; started during its coast-down, it picks the spin-up up at the level it had fallen to: the
  level curves are the generator's contours (`START_DB`, `STOP_DB`), **change them with the generator**.
- **`RobSpinnerSound`** (a child of `RobGyroSpinner`, `spinner_sound()`, fed `is_spinning()`): keeps the spinner's
  SPEED as the comb's pitch; switched off part way up it enters the run-down where it is at that speed, on again part
  way down it enters the spin-up there (never back at rest, never at full speed).
- **`PcmLoopVoice`** (`Scripts/Audio/`, reusable): plays a clip, hands over to its successor (start -> loop) and
  wraps a loop by itself, every change an equal-power 10 ms crossfade; spans are copied natively, only fades and
  gains loop per sample; keeps 80 ms queued (filling the fallback emitter's 0.25 s would make every coast-down late).
  `render(n)` is the whole mixer, so suites and the probe drive it with no device.
- **Phases are on PHYSICS time** (a suite reads them headless); the voices play what they are told.
- **Tuning**: `RobMotorSounds.VOLUME` / `UNIT_SIZE` / `MAX_DISTANCE` (0.5 / 0.5 m / 3 m) and the same three on
  `RobSpinnerSound`: ESTIMATES, unheard in a headset. The relative levels of the banks are in the files.
- **Where they come from** (ESTIMATED): the turn in the base (`Base`), lift and arms with the body on the spine
  (`LiftPivot`), the spinner from its body; all follow the robot.
- A room loaded with the spinner switched on spins it up again (10 s) rather than starting at speed.
- `rob_tests audio/` (35 cases; mutation-checked: never loaded, no crossfade, spinner restart from rest each turn one
  red). `DevTools/av/rob_motor_render_probe` (headless) runs the video's pick-and-place and the spinner on/off/on at the
  game's speeds, mixes every voice's `render()` and writes `build_out/rob_motor_ingame.wav` to LISTEN to, logging each
  clip change. Measured on it: no join clicks (crest at the 42 joins 3-7.5; the turn loops 01/03 carry their own
  gear-chatter transients, crest 16, by the generator's design), peak -9.5 dBFS with every motor's voice.

## Estimates (no source)

Motor speeds (45 deg/s, 20 mm/s, 18 deg/s), the eye's cone and reach, the gyro's spin-up, run-down and standing
speed, the queue's length, the six lift stops' even spacing (the model's), and that a gyro on the spinner reaches
it from lift stop 1 (the model's accepted 102.5 mm spinner).

## Checks

- `rob_tests` (288 cases + `audio/` 35): `decode/` (the measured frames), `drive/`, `rig/` (the head on the robot, still while
  the arms turn), `reach/` (every seat under the hands at a stop), `eye/`, `grip/` (the whole Gyromite cycle; the
  pad's A seen on port 2 by an input filter), `stack/` (Stack-Up's opening stack; red off the top onto tray 4, white
  onto it), `fall/` (the played sequence: taken at the holder, up to the top, round to the spinner, open, and the gyro
  is in the cup, never under it; lowered past the cup it rests on it and the hands stop on its disc; closed a stop over it nothing is
  knocked; a hand's let-go 10 cm over; knocked or
  taken off it is not caught; a spinning gyro let go in the air is not stood there), `loose/` (the review's cases above), `knock/` (turned low into the stack, blue and all on it fall,
  yellow and green stay), `top/` (a loose spinning gyro stands, slow it falls onto its rim and rubs to a stop; parked in the holder it is braked), `bay/` (four AA and one D on the models' seats, dead empty, live filled), `cord/` (from boot to
  grommet, following the body down and round), the head's tilt in `rig/` (22.5 each way, measured off the eyes),
  `hand/`, `key/`, `save/`, `spawn/`, `debug/` (the menu's Debug tab). Mutation-tested: the pad hook removed, the caps swapped and the head
  left on the turntable each go red.
- libretro-godot `tests/frame_luma_test.cpp`.
- `DevTools/room/rob_game_probe` (windowed, real fceumm on a real set, `--game=gyromite|stackup`, `--mod`,
  `--leg=off` the control): Gyromite's DIRECT mode drives the robot through the gyro cycle and B (the red cap's) reaches port 2;
  `--plain` the same on two-stop moves alone, as a player does it (PASS 2026-12-13);
  Stack-Up's DIRECT panel, walked by Hector, moves red then white off the stack onto tray 4, lifting clear before
  every turn, and checks nothing was knocked. `DevTools/room/rob_physics_probe` (windowed, `--leg=top|knock`). `DevTools/models/rob_render_probe`
  (stills, `--mod`; `--details`: the bays open
  with cells in, the cord at the top and bottom stops, the head tilted, the switch).

## Traps met

- Gyromite's DIRECT mode moves only 2 stops; the holder is at an even stop (4), the spinner and caps at odd ones
  (1, 5). A 2-stop move clamped at the bottom (or the top) flips the parity, as on the hardware. Play does not
  need it since the hands stop on a gyro (above); the heights are the model's choice ("chosen so a gyro on a cap
  or in a cup is gripped at one of the robot's lift stops", its README), not the hardware's, whose spinner the
  photographs put 2.5 to 7.5 mm lower.
- Python `open(..., "w")` on Windows writes CRLF: give it `newline="\n"`.
- **A probe that drives a game pads by the CORE's frames** (`rob_game_probe._press_core`, Stack-Up's
  `STACKUP_PRESS_GAP` 400): paced by the room's physics frames under a windowed render, Stack-Up's menu dropped
  presses and its panel walk went astray half way; on the core's own count every jump landed, as in
  `rob_flash_probe`. Stack-Up takes no press while Hector is in the air or while it waits out a move.

## OWED

A headset (the switch, the head tilt, hands putting pieces on), a Quest run (the frame-luma watch on android), a
real two-peer session (each peer reads its own picture; only the tray's pad owner's press reaches the core, so the
session stays consistent, but pieces may differ between peers), the motor sounds HEARD (in a headset and on a Quest: levels, places, the
turn's chatter), the model's rig fixed (head and shaft
top off TurnPivot), a full Gyromite or Stack-Up game played through, LED_ON and RESET seen from a game, finger presses on the tray's caps.
