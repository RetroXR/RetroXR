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

**L2 and R2 as analog buttons.** `Libretro.SetJoypadTriggers(port, l2, r2)` is what a core gets when it asks for one
that way (the wheel's levers, the reel). 0 there, and every other button, is the button in full.

**Six buttons on the PC Engine** are a core option, `<pce|pce_fast|sgx>_default_joypad_type_pN`, set from what is plugged in as the
game starts; the pad's mode switch then sends the core's own toggle (L2).

**The Mission Stick needs beetle-saturn-libretro's `input_mission.h`** (commit 21133c1 on `retroxr`, in no release
yet). Before it the core packed the axes for a layout its device no longer read: the buttons worked; the stick, its
D-pad copy and the throttle did not. The throttle's direction is the core's own and no game here has shown it.

**Model.** `Tools/gen/make_console_controllers.py ../RetroXR-models [kind...]` writes the stand-ins from RetroXR-models'
GLBs. Node names are the real model's, so a mod's takes the same rows: `api.dress(&"ConsoleController", ...)`, returning
unless `kind` is its own, adds the model under `Model`; parts, cord (`CordExit`) and VMU slot (`VmuSeat`) are found by
name. It sets `plug_mesh_path`. A Dreamcast kind with no `VmuSeat` has no slot.

`console_controller_tests` covers size, port, bits, handles, switches, a mod's model, the card rows and the save.
In a real game (`DevTools/input/console_input_probe --controller=<kind>:<port>`):

- Arcade stick: Quake III Arena, START, A and the stick work the menus.
- Mission Stick: The Need for Speed, START, A and the stick work the menus (with the core fix).
- Race Controller: Quake III Arena, START, + and - work the menus.
- Maracas: Quake III Arena, START and the right one's shake work the menus. Their places are not checked (no Samba de Amigo).
- **Not checked:** the wheel, levers, reel and Twin Stick in a game that reads them, and every other kind in any game.
