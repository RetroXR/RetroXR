# The console makers' special controllers

`ConsoleController` (`Scripts/Objects/controllers/console_controller.gd`, one scene) is an `AnimatedController` with a
controller's own parts, one row of `KINDS` each. The spawn token is `console_controller:<kind>`, the save keeps `kind`
and `switches`.

| kind | controller | core | its device there | what a hand works |
|---|---|---|---|---|
| `dc_arcade_stick` | HKT-7300 | flycast | Arcade Stick | the stick, as a D-pad |
| `dc_twin_stick` | HKT-7500 | flycast | Twin Stick | two gripped sticks |
| `dc_fishing` | HKT-8700 | flycast | Fishing Controller | the reel's crank, the stick, the rod's own motion |
| `dc_race` | HKT-7400 | flycast | Race Controller | the wheel (90 degrees a side), its two levers |
| `saturn_mission_us`, `_jp` | MK-80104, HSS-0114 | mednafen_saturn | Mission Stick | the gripped stick, a throttle, autofire switches |
| `saturn_racer_us`, `_hss0115`, `_hss0141` | 80107, HSS-0115, HSS-0141 | mednafen_saturn | Arcade Racer | the wheel (60 degrees a side), its two paddles |
| `coleco_super_action` | 2491 | gearcoleco | the pad, and a core option | the roller; four triggers, stick, twelve keys |
| `coleco_wheel` (`ColecoWheel`) | 2413 | gearcoleco | the pad, and a core option | the wheel, no stops; the loose pedal |
| `coleco_roller` (`ColecoRoller`) | 2492 | gearcoleco | the pads, and a core option | the ball; the mode switch |
| `pce_avenue6`, `pce_arcade6` | NAPD-1002, PCE-TP1 | the PC Engine cores | a core option | autofire and mode switches |
| `jaguar_pro` | ProController | virtualjaguar | the pad | X Y Z L R, wired beside keypad 9 8 7 4 6 |
| `sms_sports_us`, `_jp` | 3040, SP-500 | genesis_plus_gx | Sports Pad | the ball; the US one's two switches |
| `sms_paddle` | HPD-200 | genesis_plus_gx | Paddle Control | the knob |
| `a2600_driving` | CX20 | stella | Driving | the knob, no stops |
| `a2600_trakball` | CX22 | stella | Trak-Ball | the ball; the mode switch |
| `a2600_keypad`, `a2600_kids` | CX50, CX23 | stella | Keyboard | twelve keys, sent as keyboard keys |

**The parts a hand moves** are `ControlHandles` (`control_handles.gd`): stick, wheel, knob, crank, ball. A small one is
taken with the trigger; one a fist closes round (`squeeze`) with the grip, which leaves that hand's trigger and thumb
for the buttons on it, and the controller is then not picked up there. Buttons are `ControlPoke`'s, as on every pad. A
hand on a handle presses nothing under its fingertip (`ControlPoke.busy`) and has no laser (`PokeTip.engage`). **The
feel numbers are estimated: no headset has tried them.**

**The maracas** (HKT-9700, `DreamcastMaracas`, spawn and save type `dreamcast_maracas`, flycast's Maracas) are three
bodies of one class. The bar is the object: it has the cord, the plug and the port, builds the two maracas beside it and
frees them, and its entry in a save holds where they lie (`maracas`). Each maraca's cord ends in the bar with its sensor
box riding the middle. A swing past `SHAKE_ON` (or the trigger) is the shake, B for the right one and A for the left; A or
X on the hand is its button, START and X; its place is a stick, measured from the player's head (`place_of`). With one in
a hand the other is reported lost. The bar sends one frame for both. A mod dresses all three by `role` (`bar`, `right`,
`left`), a maraca's own `SensorBox` child before `_ready`.

**A kind with a scene of its own** (`scene` in its row) is a subclass: make one with `ConsoleController.make(kind)`.

**The ColecoVision's spinners** are gearcoleco's "Spinner Support" option, one for the whole machine, set from what is in
port 1 as it is plugged in (`ForcedCoreOptions.coleco_spinner`). The core takes the movement from the mouse, sets it anew
each frame, and gives a pulse for each read of the port that finds four or more left, taking a quarter each time. The
BIOS's scan takes two reads and its interrupt routine must find some left to know the direction, so
`mouse_for(pulses)` sends the count that leaves the BIOS that many. A game with a read order of its own counts a little
more or less. In port 2 the core reads no spinner, and over netplay none is sent. **Estimated:** the pulses per turn (24 Super
Action, 96 wheel) and per meter of ball (500).

**Super Action Controller.** Its two upper triggers are the pad's fire buttons; the lower two are the core's purple and
blue. Keys 9 and 0 have no RetroPad button: the core has them on the left stick.

**Steering wheel.** The pedal (`ColecoPedal`) is a body of its own on a cord, saved with the wheel (`pedal`). It comes in its
well; lifted out, it stands on the floor and a fingertip (or B, or the trigger of a hand on the wheel) presses it. The well then
takes a hand controller (group `colecovision_pad`), as the gear shift: that one plugs into port 2 as always.

**Roller Controller.** Two leads (`SecondLead`, shared with the taps), #1 and #2. A hand controller's plug in socket 1 or 2 is on
the port of that lead, and the Roller filters both ports (`filter_port_input`) so that its own buttons and the pad's end in one
frame. Its switch: ROLLER; JOYSTICK, the ball as player 1's stick; CARTRIDGE leaves the ball out here, as nothing found says what
the real one does. That the right pair of buttons is mirrored is inferred. The real one needs its own power; the game does not.

`DevTools/input/coleco_spinner_probe` runs all three in the real core on a cartridge of its own and reads the counts back.

**Arcade Racer.** The shaft's height and tilt lever are not worked. Its 60 degrees a side is estimated.

**L2 and R2 as analog buttons.** `Libretro.SetJoypadTriggers(port, l2, r2)` is what a core gets when it asks for one
that way (the wheel's levers, the reel). 0 there, and every other button, is the button in full.

**Six buttons on the PC Engine** are a core option, `<pce|pce_fast|sgx>_default_joypad_type_pN`, set from what is plugged in as the
game starts; the pad's mode switch then sends the core's own toggle (L2).

**The Mission Stick needs beetle-saturn-libretro's `input_mission.h`** (release v9, which `CoreSources`
names). Before it the core packed the axes for a layout its device no longer read: the buttons worked; the stick, its
D-pad copy and the throttle did not. The throttle's direction is the core's own and no game here has shown it.

**The Activator** (Genesis, `SegaActivator`, spawn and save type `sega_activator`) is a ring of eight panels on the floor. A hand
over a panel breaks its beam: low under 0.95 m, high above. Genesis Plus GX v12 has a device for it, "MD Activator",
RetroPad ids 0 to 15 as panel 1 low, 1 high, 2 low and so on; it is asked for by name when the ROM's header lists the letter L
among its controllers ($190). To any other game the ring is a three-button pad: 1 Up, 2 B, 3 Right, 4 A, 5 Down, 6 A, 7 Left,
8 C, and 4 with 6 is START. It reads nothing while carried or not level. On a desktop its panels are the pad's directions
and buttons, high with L or R. The heights and reach are estimated; which way its switch is ON is not known, so it does not move; no
game that reads the panels has been tried. `sega_activator_tests`.

**Model.** `Tools/gen/make_console_controllers.py ../RetroXR-models [kind...]` writes the stand-ins from RetroXR-models'
GLBs. Node names are the real model's, so a mod's takes the same rows: `api.dress(&"ConsoleController", ...)`, returning
unless `kind` is its own, adds the model under `Model`; parts, cord (`CordExit`) and VMU slot (`VmuSeat`) are found by
name. It sets `plug_mesh_path`. A Dreamcast kind with no `VmuSeat` has no slot.

`coleco_controller_tests` covers the three ColecoVision ones. `console_controller_tests` covers size, port, bits, handles, switches, a mod's model, the card rows and the save.
In a real game (`DevTools/input/console_input_probe --controller=<kind>:<port>`):

- Arcade stick: Quake III Arena, START, A and the stick work the menus.
- Mission Stick: The Need for Speed, START, A and the stick work the menus (with the core fix).
- Race Controller: Quake III Arena, START, + and - work the menus.
- Maracas: Quake III Arena, START and the right one's shake work the menus. Their places are not checked (no Samba de Amigo).
- **Not checked:** the wheel, levers, reel and Twin Stick in a game that reads them, and every other kind in any game.
