# Hands on a held controller (HeldDeviceHand)

Options > "Hands on Game Controllers" (`AppPrefs.controller_hands`, `ControllerModel.draw_hands`) draws a hand on
the controller being held. Until 2026-12-25 it showed the scene's `HandLeft` / `HandRight`, one stock pose placed by
hand, touching nothing and never moving. Now the hand is FITTED to each device, mod packs included, with no pack rebuilt.

| file (`Scripts/Interaction/hands/`) | what it is |
|---|---|
| `held_device_hand.gd` | the node on the device (`FittedHandLeft` / `Right`): asks for a fit, wears it, moves it |
| `hand_grip_solver.gd` | where the wrist and every joint go; plain numbers, runs on a worker |
| `hand_rig.gd` | the xr-tools hand as joint angles: limits, forward kinematics, a finger's IK |
| `hand_controls.gd` | every control a device animates, read off the lists it already keeps |
| `hand_grip_body.gd` | the shell as spans along three axes (4 mm), for "how deep" and "how far" |

## How it works

- **The scene's `HandLeft` / `HandRight` stay, hidden and not moved.** They are where a REAL hand grips the thing
  (`RetroController.grip_anchor`), and the fit starts from them. A device with a `_hand_grip()` and no such nodes (Super
  Scope, Menacer) uses its `GrabPoint` (`anchor_of`).
- The search tries each of a style's `LEANS` and keeps the best: resting fingertips on their controls, palm on the
  shell and not in it, each hand on its own side. The fingers left over close joint by joint until they touch.
- A control out of reach has a wrist of its own (`slide`): the hand shifts to it, with the other finger kept at home.
- **A press is read off the MODEL** (`HandControls.in_use`: the node has left its rest), never off the input, so a
  button, netplay and a mod's own code all move the finger. A cap a FREE hand's fingertip has down is not followed.
- **A cross is judged by its arms, not its middle** (`_arms`: up is the thumb's full stretch), and a joint at its limit
  drops out of the IK step (`HandRig.solve`): clamped after the step, it left the thumb 26 mm off an 8 mm arm.
- A control more than `TOO_FAR` (10 cm) from the finger is the other hand's and is left alone: the buttons at the
  front of a GunCon, GunCon 2 and Saturn gun, the Super Scope's Fire and Pause.
- A joystick (`TALL`): the right fist is on the stick and leans with it, the left holds the base.
- Fits are kept in `user://device_hands/`, keyed on the shell, the controls, the anchor and `HandGripSolver.VERSION`.
  **Bump VERSION on every change to the solver or the rig**, or the old answer is what you are looking at.
- The mod hook, `_hand_grip()`, is documented in `docs/modding.md` ("Hands on a controller").

## Testing

`Tests/device_hand_tests.tscn` fits every shipped device and holds each fingertip to its control, at rest and pressed.
The probe also presses every control by
itself and names those over 4 mm (`alone`; all 40 controller packs, 2026-12-25). **It cannot say a hold looks natural**: look at `DevTools/models/device_hand_probe` (windowed; `--only=`, `--mods`,
`--fresh`). Two far-apart controls held at once by one hand can leave one finger several millimeters short.

OWED: a headset (how it looks from inside, the hand shifting to a far control), a Quest's fit time and frame cost.
