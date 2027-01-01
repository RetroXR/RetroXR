# Pressing a controller's buttons with a fingertip (ControlPoke)

Every button on every pad, handheld, the VMU, the Nunchuk and the light gun can
be pressed with a PokeTip, as well as from the bindings of the hand holding it.
Options > General > "Press Controller Buttons by Touch" (`AppPrefs.poke_controls`,
default ON, read every frame) switches it off, the Wii Remote's face VRButtons
with it (not its POWER key).

## How it works

`Scripts/Objects/widgets/control_poke.gd` is a RefCounted per owner holding
TARGETS — the caps the owner already animates — and hit-tests the player's two
PokeTips against each cap's REST-pose box once a frame (`poll()`, cached per
process frame). The owner ORs the result into the state it sends:

| owner | where the poke joins | targets from |
|---|---|---|
| `AnimatedController` (every pad, pack pads too) | `_send_joypad` (so core, netplay and the animation all see it); unplugged, `_process` animates from it | `add_animator(_anim)` + `_extra_poke_targets()` |
| `RetroSystemModelHandheld` | `HandheldInput._send_joypad` → `model.poke_merge()`, before the unsupported-button mask | stand-in animator + `_poke_targets()` + `_extra_poke_targets()` |
| `VmuCard` | `VmuInput._process` (held or not) → `set_input` | its animator |
| `Nunchuk` | `get_state()` C / Z, on two private bits | its two caps, along each cap's own -Y |
| `LightGun` | `_pressed_now()`, bits are LIGHTGUN ids | `_anim_btns` + `_extra_poke_targets()` (the trigger is left out: the holding hand pulls it) |
| `RetroMouse` | `_poll_buttons()` (not under a PC capture): LEFT / RIGHT are caps with their own libretro mouse masks; the WHEEL is a `scroller` target, a tip on it moving along it turns it (`poll()["wheel"]` notches, forward = up), queued as two frames on / one off | `_bind_poke()` |

Not a VRButton per cap: a pad button is a HELD bit polled every frame, the caps
are 3-5 mm apart, and they already have an animator moving them. One test
against the animator's own entries keeps the two from disagreeing.

The TV remote is the other way round: its 26 keys each fire ONE action (a cell of
the remote grid), and the desktop ray and the laser must reach them too, so each is
a VRButton whose `press_gate` keeps a fingertip to that key alone (`av-suite.md`,
"The RETRO XR remote").

## Rules that cost a bug each

- **A target from an animator keeps the entry as `src` and reads bit/mask/
  stick_dir LIVE.** The Saturn pads re-assign C and Z's bits to the plugged-in
  core at run time.
- **A rocker's arms are DERIVED, never restated**: the arm a turn sinks is
  `dir × turn`, so a model passes the axes its own animation turns about for UP
  and RIGHT. Every model has its own convention (parent vs own frame, sign); the
  stand-ins, SP, 3DS and PSP each differ.
- **`AnimatedController` hands the animator `_dpad_pitch_sign()` only in
  `_animate`** — the poke binds in `_ready`, so `_bind_poke` copies it first. Bound
  without it, UP and DOWN came out swapped on the Famicom, VB and RetroPad pads.
- **The into-the-shell reach (20 mm) only KEEPS a press.** Applied to engaging
  too, a shoulder's reach ran under the face caps and pushing X or Y in pressed R.
- **A cap with no input behind it** (3DS/PSP HOME, the SP's light button) is a
  target with a `depth` and no bit: ControlPoke moves it itself.
- Sticks (thumbsticks, the 3DS circle pad and C-Stick, the PSP nub) are pushed,
  not pressed, and are not targets. The N64's C buttons are: they push the RIGHT
  STICK (`stick_dir`), never their L/R-aliased bits.
- **A shell pack must not call `super()` into anything new**: it still loads in
  older builds. That is why the hooks are `_extra_poke_targets()` (no super
  needed) and why the packs return plain dictionaries, never `ControlPoke.*`.
  The handheld default reads the detailed-shell rows by NAME and only rows of the
  `[node, rest, bit, …]` shape — the 3DS XL packs keep dictionaries under the
  same names.
- **A switched-off handheld's caps still go in** (`HandheldInput._animate_powered_off`):
  the poke and the cap animation run, nothing reaches the core or the wire. It
  animates for `OFF_SETTLE` (1 s) after the last poke or after switching off and
  is idle otherwise, so a room of handhelds that are off costs one poll each.
  Before, `_process` returned on power-off and a cap would not move at all.
- The hand holding the object never pokes it (`PokeTip.is_poking`), and nothing
  is tested unless a tip is within 0.35 m of the owner.

- **A fingertip gate on a VRButton judges the finger against where the cap RESTS, never the sunk cap, and holds a
  press for as long as the finger stays in the key's column** (`ApplianceModel.footprint_gate` + `cap_rest`,
  `VRButton.gate_holds`, 2026-11-08). Measured from the sunk cap, a finger backing off let go and pressed again, and
  a finger pushed through the key was dropped at the release radius and pressed again on the way out: every key of
  the RETRO XR appliances fired twice in a headset (the set's POWER switched itself back off). A suite's poke must
  push THROUGH the key and hold there past `CONTACT_GRACE`, or it cannot see either fault (av-suite.md).

## A laser stops at the room (`PointerSight`, 2026-12-26)

The laser's RayCast meets only the pointable layers, so a wall was nothing to it: from the high-rise's living room the
bedroom's things were lit, pressed and grabbed through the partition. `function_pointer.gd` (LOCAL PATCH
`_stop_at_the_room`) now asks for one World-layer ray up to what it met, and **cuts the RayCast itself short** at a wall, a
floor or a shut door, because the ray grab and its highlight (`function_pickup.gd`) read that RayCast too. A ray that
meets nothing asks nothing. A refused press says so (`[Pointer] press not sent to ...`).

- **Only the room counts.** A World body under an `XRToolsPickable` is seen through: a first version let every object's
  boxes stand in the way, a console hid its own buttons, and it was backed out (`cdbaeb16d`). So is `RealRoomSurface`,
  the player's scanned room (boxes round the furniture, a mesh some centimeters off).
- **What is set into a wall is met**: `SET_IN`, 5 cm past the surface (outlets, plates, a poster). A thing deeper in than
  that, or a wall thinner, would need it changed; the high-rise's partition is 11 cm.
- A menu drawn over the room is met through whatever it is drawn over (`MenuOnTop`).
- The desktop's crosshair always stopped at walls: World is in its one mask.
- `pointer_wall_tests`: `rule/` on the real laser and pickup, `rooms/` that everything in the three furnished layouts is
  still reached. Headset OWED.

## A hand on a control has no laser (`PokeTip.engage`, 2026-12-10)

**One press, one thing.** The trigger that takes a control with the fingertip (a page, a lid, a knob, a
slider, a drawer, a trigger-mode button) is also that hand's laser press, and the VR laser sees no Area3D,
which is what every one of these is. It went straight through the control and pressed whatever stood behind:
taking a page of a book on a sofa sat the player down on the cushion. The rule now lives in ONE place, the
laser (`function_pointer.gd`'s LOCAL PATCH `_hand_busy`): a hand that is `PokeTip.is_engaged` neither presses
nor shows its beam. A hand is engaged for the frame it is claimed and the next, so nothing is released and
nothing leaks (unlike `VrPointerBlock`'s count, which stays for objects HELD in a fist).

- **What engages a hand:** `PokeTip.engage(ctrl)`, or any contact claim (`set_contact`, `claim_box_face`).
  A control calls it from the same test that decides the tip is ON it, BEFORE the trigger (the laser's press
  comes on the same pull), and every frame it is latched, however far the hand roams. `PageGrab`, `VRHinge`
  (trigger region, latched, finger-pushed), `VRKnob`, `VRSlider` and `VRDrawer` (trigger mode), `VRButton`
  (trigger mode; its contact disc already claimed hover) do.
- **A new control** that reads the trigger at a fingertip must do the same. `poke_engage_tests scan/` fails
  on any script under `Scripts/` that reads the trigger and `PokeTip.tip_of` and claims nothing; a script
  whose trigger only works while the thing is HELD says so with `# poke-engage: exempt (why)` (the Vita's
  rear pad). The scan sees only that a claim EXISTS (the hinge passed it before this fix, through its
  finger-push contact): `widget/` is the behavioural check, a case per control.
- The desktop never had this: its resolver walks areas and bodies nearest first. Its cord grab did (a click
  on the Datasette's door took the wire behind it), fixed in rope.md.

## Struck, not poked: the DK Bongos (`DkBongos`, 2026-12-22)

A slap crosses a drum head in one frame, and ControlPoke's test asks for a tip inside a box, so only START/PAUSE is
poked. Each head is a plane 4 mm over it: a tip that was over the plane and is now on or under it, inside the head's
radius where it crossed, is a strike, held at least `TAP_SECONDS` and while the hand stays. The half nearer the player
is the front switch. A tip that moved over half a meter in a frame (tracking lost, a teleport) strikes nothing.

| | front | rear |
|---|---|---|
| left head | B | Y |
| right head | A | X |

START/PAUSE is START. A clap is R (R2): two empty hands closing to 14 cm at 0.5 m/s or more, within 1.5 m of the
sensor and not over the heads. It is read from the hands, not heard through the microphone.

**The core must be told they are bongos** (`device_names`, 2026-12-31). Donkey Konga reads a STANDARD pad in another
layout: A, B, X and Y are all the right drum, the stick or D-pad is the left, L/R/Z the clap. Announced as a pad, every
strike was the right drum and only the clap worked (a player's report). RetroXR's Dolphin lists "DK Bongos" (3073,
`RETRO_DEVICE_GC_BONGOS`, the same id on a GameCube and a Wii) and puts Dolphin's own TaruKonga device in the socket;
an older core lists none and is still told of a pad, with that fault. Not tried with Donkey Konga (no dump here). How
the strikes and claps feel in a headset is OWED. Suite: `Tests/dk_bongos_tests` (`core/` holds the announcement).

## Widgets out of reach sleep (PokeWake, 2026-11-04)

`VRButton`, `VRSlider` and `VRKnob` each asked `PokeTip.any_tip_within` every frame,
in reach or not: 168 polling in the Starlight Arcade autosave (137 buttons, 18
sliders, 13 knobs), 0.44 ms a frame timed directly; the scanner costs 0.0055 ms. A
small saving: the room's on/off frame A/B (one process) cannot see it under ~17 ms,
and the 0.5-1.3 ms an earlier single-script A/B suggested was noise. They are Area3Ds on the pointable
layer (bit 20), so Jolt's broadphase already indexes them and follows every carried
console. `PokeWake` (`Scripts/Objects/widgets/poke_wake.gd`, a root child made on
first use, not an autoload) runs one `intersect_shape` sphere a fingertip a frame
(`WAKE_RADIUS` = `WIDGET_NEAR` + 0.1 m, areas only, mask bit 20) and switches on the
widgets it finds; each widget, idle for `SLEEP_AFTER` (30) frames, switches its own
`_process` off (`PokeWake.tick` at the end of its `_process`). Their code is
unchanged while they run.

- **A widget the query cannot find never sleeps** (`can_sleep`: pointable bit set, a
  shape owner with a shape and not disabled, the scanner's World3D). Otherwise it is
  a button that ignores a finger.
- **Busy keeps it awake**: a press, an armed trigger, a laser hovering
  (`pointer_event` wakes it first thing), `set_selected(true)`, a drag.
- **Something that switches a widget off must say so**, or a fingertip switches it
  back on: `VRButton.set_interactive(false)` sets `PokeWake.META_OFF`, focus mode's
  `_suspend` sets `META_SUSPENDED`, and `PokeWake.wake` refuses either. A bare
  `set_process(false)` is only safe with the pointable layer cleared too (the TV's
  hidden stereo key does both).
- **Anything that moves by itself keeps itself awake until it stops** (`_keep_awake`):
  a drawer coasting, a knob springing back (`DoorKnob`), and every `VRSpringReturnSlider`
  while it returns home (2026-11-11; a slow spring used to stop part way once the hand
  had been gone 30 frames, `door_tests bar/spring`).
- New controllers are picked up from `node_added`, so a hand made after the widgets
  (a late rig, a test's tracked finger) is scanned from its first frame. A widget
  woken this frame runs from the next: a finger put straight onto a sleeping key
  still presses it once (`poke_wake_tests press/`).
- `PokeWake.enabled = false` is the kill switch and the control leg: nothing sleeps.
- **Plain `VRHinge`s, `ArcadeCoinSlot`s and `ArcadePanelGrip`s sleep too** (2026-12-31: 64, 63 and 70 of them with 32 cabinets). A hinge that is
  held, hovered or still swinging stays awake, and **a KIND of hinge (any script that extends VRHinge, a mod's too) never sleeps unless its
  `_sleeps()` says so**: its spring, closer or lid may move with no hand near, which the base knows nothing of.
- `ControlPoke.poll` itself returns at once with no hand within `NEAR` and nothing held, once
  `SETTLE_FRAMES` (45) have let a released cap ease back: it walked every cap of every handheld
  for nobody, 1.63 ms a frame in the Starlight Arcade, 0.26 ms after (`control_poke_tests` `idle_*`).
  `poke_wake_tests` (20 cases; the wake and can-sleep paths mutation-tested).

## Testing

`Tests/control_poke_tests.tscn` (no mods): per object, `cover/` (every cap-like
mesh is a target, a widget's, or in `SKIP` with a reason), `press/` `push/`
`clear/` `off/` per cap, per handheld `powered_off/` (through a real HandheldInput), and per d-pad `pivot/` plus `arm_*` — the model's OWN
animation is driven with one bit, the arm it sank is found, and a tip there must
give that bit back. `--extra=key|kind|res://mods/<id>/<scene>.tscn` runs the
same on a staged shell pack (`RetroXR-models/mods/build_mod.py <id> --keep-stage
--project <checkout>`). Packs dressed onto the game's own scenes at run time
(NES, N64, PS1, DualShock/DS2, Wiimote, Nunchuk, VMU) have no scene of their own
to load this way.

How it feels in a headset — margins (2 mm engage, 6 mm release), the 0.05 s grace
and the d-pad dead zone — is OWED.

## Knobs: thumbwheels and haptics (`VRKnob`, 2026-11-08)

A `VRKnob` follows the hand ROUND ITS AXLE by default: the fingertip's angle about
the axle (`_angle_at`), right for a dial on a panel. That is wrong for a handheld's
edge THUMBWHEEL, whose axle is inside the shell with only a sliver of rim showing:
a straight swipe from an 8 mm rim can never pass 90 degrees (atan of distance over
radius), turns about 7 degrees per mm near the rim and next to nothing a few cm out,
so a 270-degree volume wheel took three strokes or more. `rim_drag` turns the cap by
the distance moved along the rim's TANGENT instead (Z x the radial to the knob's
first CollisionShape3D, so the box must sit over the showing rim, as every handheld
model script puts it), geared so `rim_travel` (4 cm) is the whole sweep whatever its
degrees. Incremental against the clamped cap, so there is no dead travel coming back
off an end. Laser drags use it too. `follow_roll` (the blinds' wand) is the third mode.

`haptics` (off by default) adds: a `Haptics.click` on latch and release, a tick
(`detent_magnitude`) per detent crossed (`detents` across the sweep), a bump
(`end_magnitude`) on ARRIVING at either end, never for pushing on and never for
coming off, and an optional stronger centre detent (`center_magnitude`, the DMG's
contrast). Every pulse is one 10 ms event and detent ticks closer than 30 ms are
dropped: the rumble manager holds the motor ~0.1 s per frame an event lives, so
more smears a swipe into a buzz. Only a holding controller rumbles: `set_value`
(netplay, restore) and the desktop wheel never do. `detent_felt` is emitted with
each pulse.

On: the game's GBA volume wheel, and in RetroXR-models the DMG's volume and contrast,
GBC, GBA, Pocket and Game Gear volume, and the Lynx's volume and brightness (all
`rim_drag`, `haptics`, 16 detents). Panel dials (speakers, decks, the camera's ball,
the WaveBird channel) keep the angle mode and no haptics. `knob_tests`.

**A widget's outline on a HELD object (2026-11-15).** Where the stencil may not be drawn (the Quest's mobile renderer, foveation on) the outline is a depth-tested hull, and each outlined object carves its own middle with a primer that stamps its whole screen footprint at the NEAR plane (`outline_hull_primer.gdshader`, `PickableHighlight.MASK_RENDER_PRIORITY`). A hand-held pickable is outlined, so its stamp covered every widget on its face and any hull drawn after it failed the depth test: a held TV remote's stick-lit key, and every button armed on a held pad, showed no ring on a Quest. `WidgetOutline`'s hull path now draws its primer and ring BELOW that priority (`MASK_RENDER_PRIORITY - 2` / `- 1`), so the ring is in the colour buffer before the stamp lands; the stencil path is unchanged. `DevTools/vr/remote_light/remote_light_probe` (windowed, `--rendering-method mobile`, `--held` the held outline on, `--none` the control).

## A hand holding a stylus

A `Stylus` (DS, 3DS, Wii U GamePad) and the Pico's pen (`PicoPen`) carry two nodes:

- **`HeldToolTurn`**: the holding hand's stick turns the tool in the hand, 40 degrees a second at full stick, about the
  middle of the hold. `AppPrefs.stylus_tilt` / `stylus_turn` are one hold for every such tool, 75 and -60 to begin with, a pencil's (the left hand's turn is
  mirrored), saved when the stick comes to rest and shown live in OPTIONS > General. The stick is blocked from walking
  that hand's way (`LocomotionManager`) and from the push-out gesture; over a menu's panel it still scrolls. The grab
  driver reads its grab's own copy of the hold (`grab.transform`), so that is what is written, not the grab point alone.
- **`HeldToolHand`**: the hand drawn on the tool as one holds a pencil, the xr-tools model posed "Pinch Tight" and seated
  by its own bones (`pencil_line`, `seat`). The hand at the controller is not drawn then (`CapsenseHand.hand_is_full`).
  OPTIONS > General "Hide Hand Holding a Stylus" (on by default since 2026-12-21) draws neither. **Off the trigger, the index finger lifts and pokes from
  its own tip** (`finger_of`, which `PokeTip` asks): not on a controller whose trigger has never told a touch, not while
  the tip is pressed on something, and not with the hand hidden.

Pushed past a surface, `HeldToolPlant` puts back what is drawn of the tool, `CableAttachPoint` included: left out, the
Pico pen's cord end went on down through the pad with the hand (`stylus_tests` `plant/`).

Both need a grip pose: with none (a camera-tracked hand, a desk) the tool points along the hand as before.
`stylus_tests` (`turn/`, `hand/`, `finger/`); `DevTools/room/pencil_hand_probe` draws the hand at several holds.

A stylus with no silo is a `LooseStylus` (`ds_stylus`, the DSi XL's big pen): a `Stylus` the room saves, where a console's own
is rebuilt with the console.

## The wheel: a target that is ROLLED, not pressed (2026-12-13)

`ControlPoke.scroller(node, axis, notch, margin)`: a fingertip on it (the margin is wider than the mesh, a finger is wider than a
wheel) that moves along `axis` turns it one notch per `notch` metres, and `poll()["wheel"]` is the signed notches since the last
poll. Travel is read in the PARENT's frame, so the object moving under a still finger scrolls nothing (`mouse_vr_tests`), and a
hand that has just arrived has no last position. The owner turns the notches into whatever its core reads (the mouse queues them as
`WHEEL_UP_BIT` / `WHEEL_DOWN_BIT`, two frames on and one off, so every edge is seen) and turns the mesh ABOUT ITS OWN MIDDLE
(the mesh node's origin is on the top of the disc).

`scroller(..., press_mask, press_depth)` makes the wheel a button too: a tip `press_depth` (3 mm) into it holds `press_mask`
until it is back to half that, and a notch turned in the last `PRESS_QUIET` (0.15 s, WALL clock: a poll that sat idle has no frame
delta) holds a new press back, so rolling the wheel while sinking is a roll and not a click. `live_hands()` is the public list of hands
that may poke, for an owner that also reacts to a hand laid on it (the mouse's palm push).
