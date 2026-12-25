# Controller haptics

Two kinds of buzz share the controllers:

- **The plain pulse** (`Haptics.pulse` / `click` / `hold`, through `XRToolsRumbleManager`): one strength for one
  duration. Meta ignores its frequency.
- **A shaped effect** (`Haptics.play(ctrl, HapticEffect.…)`): strength and pitch over time with sharp clicks on
  top, through OpenXR's `XR_EXT_haptic_parametric`. Where the headset, the library or the player's switch says no,
  the same call is the effect's own plain pulse (`fallback_magnitude`, `fallback_ms`), which is what the control
  played before.

| file | what it is |
|---|---|
| `extensions/haptics-godot` (`ParametricHaptics`) | the bridge only: asks OpenXR for the extension, says whether the headset has it, plays, stops |
| `Scripts/XR/haptic_effect.gd` | the effects, as data, and `problem()`: the specification's validation rules |
| `Scripts/XR/haptic_driver.gd` | what has a controller now: an effect, a two-motor rumble, or nothing |
| `Scripts/XR/haptics.gd` | what a control calls |

OPTIONS > General > **Detailed Controller Vibration** (headset only, `AppPrefs.detailed_haptics`, on by default)
switches between the two live, which is how to compare them. The player's haptics strength scales both.

## Rules

- **A controller plays ONE thing, and starting anything cancels what was on it.** `XRToolsRumbleManager` fires a
  0.1 s pulse every frame an event is alive, so it would cut an effect off a frame in. It asks its `driver`
  first (a LOCAL PATCH in the fork) and stays quiet while `take()` says the hand is busy.
- **An effect beats a rumble**, which comes back after it as a NEW stream.
- **Two motors are one curve.** The strengths are blended as before and the pitch leans to the motor doing more
  (`STRONG_PITCH` low, `WEAK_PITCH` high). Both at once is a pitch between, not two vibrations: the API has one
  strength and one pitch per controller.
- A rumble is a stream given `LEAD_INTERVALS` ahead: longer and a change is felt late, shorter and a late frame
  leaves a hole.
- A Touch controller before Quest 3 has one pitch: it keeps the strengths and the clicks.
- **The extension registers its wrapper at CORE.** OpenXR collects the extensions its wrappers want as it starts, at
  SERVERS: registered later, the request is never made and nothing says so.
- A new effect is a function in `HapticEffect` and a line in `haptics_tests` `effects/`. Give it a fallback.

## Where it is used

- An NES cartridge going in (`NESModel.play_cartridge_insert`), timed on the recorded inserts. The hand has let go
  by then, so the cartridge remembers which one it was (`RetroCartridge.hand_that_let_go`, 0.5 s).
- An arcade panel's caps, down and up (`ArcadePanelHands`).
- A `VRKnob` with `haptics` on: its detents and its ends. The boomboxes' FUNCTION and BALANCE knobs have it on now.
- Game rumble (`PadInputShared.Rumble`): pads, light guns, handhelds.

## Checking it

`haptics_tests` plays everything at a fake runtime that keeps the specification's rules. On a headset, push
`{"haptics": true}` as `vrsprobe.cfg` (quest-device.md): it plays every effect and a rumble sweep on both controllers
and logs whether the runtime took each. A refusal is logged once, `[Haptics] the runtime refused …`.

Measured on a Quest 3 (2026-12-25): the headset has the extension, and took all five effects on both controllers. It
wants a frame every 36 ms, a first frame of at least 72 ms, and has pitches from 55 to 200 Hz. The first rumble was
refused: a `Vector2` holds 32-bit floats, 0.072 s came out 3 ns short of itself, hence `FIRST_FRAME_MARGIN`. The fake
runtime has the Quest 3's figures now, and goes red without it. With it the rumble streamed on both controllers for
179 of 180 frames and nothing was refused. **OWED:** how any of it feels, in a hand.
