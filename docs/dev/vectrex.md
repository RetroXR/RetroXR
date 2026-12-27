# The Vectrex

Added 2026-12-26. GCE's console with its own tube, as primitive stand-ins with its control panel, a screen
overlay, the light pen, the 3-D Imager with a color wheel, and the carrying case. The detailed ones are mods
(RetroXR-models `gce/vectrex`: `xenu.vectrex`, `xenu.vectrexpad`, `xenu.vectrexplug`, `xenu.vectrexpen`,
`xenu.vectreximager`, `xenu.vectrexoverlay`, `xenu.vectrexcase`; the cartridge is `xenu.vectrexcart`).

| | |
|---|---|
| systemid | `vectrex` |
| core | `vecx`; its BIOS is inside it. It does not start without content |
| content | `vec bin` |
| in the room | `vectrex_primitive` (`RetroSystemModelVectrex`), its class for every shell |
| tests | `Tests/vectrex_tests` |

## No video output

The tube is the only picture. `RetroSystem.has_no_video_out()` asks the model: such a machine makes no lead,
`supports_video_out_toggle()` is false for it and `video_out_enabled` stays false whatever a save or a peer
says. The sound is its own speaker's (`audio_gate`). The core's picture is 330 x 410 on a 3:4 glass, so its
width fills the glass and a little of its top and bottom is black.

The model pins `vecx_use_hw` to `Software` (`get_forced_core_options`). The core's own default draws on the
graphics card, and here (Windows, 824 x 1024) only the lower left corner of that picture arrived.

With a file that is no Vectrex game in the slot (4 KB of zeros), the BIOS starts Mine Storm, the game built
into the console. That is how `mods/probes/vectrex_probe` in RetroXR-models plays with no ROM.

## One knob

OFF, ON and VOLUME are one knob on the hardware. `VolumeControl` (a `VRKnob`) is the knob; its first
`CLICK` of a turn is OFF. The switch's STATE is a two-step `VRSlider` nobody sees or touches
(`PowerSwitch`, `_power_slider`): the menu, a cut supply and a save already speak to that, and the knob
follows it. A knob a save puts back (`net_restore_in_progress`) starts nothing: it keeps the volume and goes
back to OFF.

## The control panel

The core reads A, B, X and Y as buttons 1 to 4, and the stick. Its D-pad bits mean full deflection AND
override the stick, so `VectrexControlPanel.own_frame` never sends them: a D-pad's press goes out as a full
push of the stick.

It folds into the bay by `HingePoint`, a grab point that answers only to the bay's zone
(`VectrexPanelBay`). Its cord stays in its port.

## The overlay

`VectrexOverlay` lies in `VectrexOverlaySeat`. Bare it is clear. On a console with a game in, it takes
`roms/vectrex/media/overlay/<the game's file name>.png` (or `.jpg`, `.webp`) and keeps it. A picture with
transparency of its own is laid over the tube; one without colors the light through it (`BLEND_MODE_MUL`), so
its white parts are the clear ones and the vectors are never hidden.

## The light pen and the 3-D Imager

`VectrexLeadGear`: controllers for their cord, plug and port, that send nothing. **The core reads neither.**
They go in port 2, as they did. The Imager's wheel seats on its shaft (`WheelSeat`), the button between the
eyes lets it go, and its latch swings; the motor does not turn.

## The carrying case

The console stand `vectrex_carrying_case` (`console-stands.md`); its look, `VectrexCarryingCase`, has the flap
and the two handles as `VRHinge`s. A mod's scene is that script on a root with the model as a child `Shell`.

## A detailed shell

- Console: extend `RetroSystemModelVectrex` and override `_build_case` alone. Parts by name: `Screen`,
  `ResetButton`, `VolumePivot`, `BrightnessPivot`, `LatchPivot`.
- Everything else builds only while its `Model` is empty, so a `dress` that fills it first is enough.
  Panel: `Button1` to `Button4`, `StickPivot`. Imager: `WheelButton`, `LatchPivot`. Overlay: `Label`.

The zones hang on the machine and the gear, never on the shell, and are in `ScenePersistence.MOD_ZONE_GROUP`,
so what lies in them comes back whichever shell is on.
