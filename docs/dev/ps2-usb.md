# PlayStation 2 USB sockets and the GunCon 2

The PlayStation 2 has two USB-A sockets on its front, and the GunCon 2 plugs into
one of them, not into a controller port. The room models it that way.

## How it is wired

- **Sockets.** `RetroSystem._build_usb_ports()` builds `UsbPort1`/`UsbPort2` for a
  console with USB (`Connectors.USB_PORTS`: `ps2` has 2; a model can override with
  `get_usb_port_count()`). They are snap zones taking a plug whose connector is
  `usb_a` (`Connectors.USB_A`) and nothing else; the controller ports refuse one.
  On the stand-in box they sit on the front face below ports 3/4 with a dark
  `UsbRecess`; a model moves them onto its own shell in `configure_usb_ports()` and
  hides the recess (the PS2 mods use the GLB's `USBPort1`/`USBPort2` markers, rolled
  180 degrees about Z like the controller ports so the plug sits the right way up).
- **The core.** RetroXR's PS2 core (LRPS2 fork) offers "GunCon 2" on each of its two
  input ports. Choosing it on port k plugs an emulated GunCon 2 into its USB port k
  and KEEPS the emulated DualShock 2 on that port's SIO slot ("The GunCon is a USB
  peripheral, so it does not displace the emulated SIO DualShock 2",
  `PAD.cpp` `retro_set_controller_port_device`). Pad and gun read the same frontend
  port, one as joypad, one as light gun; libretro-godot's `InputHandler` answers by
  the device QUERIED, so the two never overwrite each other.
- **So USB socket k is core port k.** `_on_usb_snapped` announces the plug's device
  on port k (`core_device_id` finds the core's "GunCon 2" by the gun's
  `device_names`) and the gun sends its aim and buttons as port k's light gun input.
  A device in USB socket k wins the port's announcement over the pad in controller
  port k, whichever went in first (`_bind_port`, `_unbind_port`, `_announce_port`,
  `_reannounce_port_devices`); taking the gun out announces the pad again.
- **No extra ports.** An earlier idea gave USB its own frontend ports 3/4; that
  collides with how a multitap numbers ports. Not needed: the core's own split
  above does it.
- **Saved and sent as `USB_SLOT_BASE + k` (16 + k).** `cabinet_port_of`,
  `restore_controller_plug` and `net_release_controller_port` all take that number,
  so a room restores the gun into its USB socket and a netplay peer sees it seated
  there. Netplay hands a port to whoever HOLDS its pad; a USB gun's number maps to
  no netplay port, so its input follows whoever owns core port k. Not validated.

## What a game does with it (measured)

`DevTools/input/guncon2_usb_probe` boots a disc with no pad in any controller port and
a gun in USB socket `--usb=1|2` (or none, `--usb=0`, the control), aims at the centre
and presses buttons, writing the picture every 5 s. Run windowed.

Time Crisis II (USA), 2026-10-17:

| gun | at boot |
|---|---|
| none | skips calibration, goes to the memory card screen |
| USB socket 1 | GunCon 2 calibration, "calibrate **2P** side" |
| USB socket 2 | GunCon 2 calibration, "calibrate **1P** side" |

So which player a gun is, is the GAME's decision by USB port, as on the hardware --
here USB 2 is player 1 (PCSX2 reports Endgame doing the same). With the calibration
shot the game showed "Is the gun sight aligned correctly?" with the shot dead centre:
aim and trigger reach the game through its USB port.

## The calibration shot

The core takes a GunCon 2's calibration as START + SELECT held together
(`usb-guncon2-input.cpp`: frontends read the old LIGHTGUN_PAUSE through Start, so the
chord stands in for it, and is withheld from the game). The trigger alone does not
calibrate: a run without the chord sat on the calibration screen. On desktop the
START and SELECT keys make the chord. **In VR it is stick click + grip**: the
default light gun map (`ControllerBindings.DEFAULT_LIGHTGUN_MAP`) has Start on the
stick click and Select on the grip. A held gun stays held without the grip, and the
drop combo is grip + trigger + stick click, so the chord neither fires nor drops it
(`binding_tests` `calibrate/`). It had no Select at all until 2026-10-17. A player
whose bindings file was saved before then keeps the grip unassigned until they
press Reset on the Controls page (a saved map is written whole and shadows the
defaults).

## The gun's other buttons

The light gun ids are libretro.h's (`binding_tests` `ids/` reads them out of the
header). Until 2026-10-17 they were numbered by hand straight on from Start, so
Aux C went as the retired PAUSE (5) and the thumbstick d-pad was one button askew:
up sent Aux C, down sent up, left sent down, right sent left and nothing sent
right. The GunCon 2 reads all of them (`usb-guncon2-input.cpp`): Trigger, A, B, C,
Start, Select, the d-pad and RELOAD.

RELOAD (id 16) is an off-screen shot: the core sends the trigger with the position
(0, 0). The extension used to answer it with its bit, which an `int16_t` truncates
to 0, so no core was ever told a reload (`ButtonFromMask`, libretro-godot
`tests/button_mask_test.cpp`; the joypad's R3, bit 15, came back as -32768 the same
way). Nothing binds it by default: aiming off the glass and firing does the same.
The Controls page offers it, and on desktop the pad's Y key is Reload and X is Aux C.

Measured 2026-10-17 with `guncon2_usb_probe --usb=2 --then=trigger|offscreen|reload`
(calibrate at 30 s, then hold that button to the end). Time Crisis II's "Is the gun
sight aligned correctly?" screen draws the gun's live cursor: the trigger leg keeps it
centred, the offscreen leg has none, and RELOAD held at the middle takes it away as
the offscreen leg does. The same RELOAD leg on the extension before the fix keeps it
centred. The calibration screen comes up at about 24 s: a chord before it is lost,
which is why `--then` calibrates at 30.

## The EyeToy

Sony's USB camera (SLEH-00031) is a room object, `EyeToy`
(`Scripts/Objects/peripherals/eye_toy.gd`, `Scenes/Objects/peripherals/eye_toy.tscn`,
spawned from the PS2's card as "EyeToy USB Camera"). It is a PRIMITIVE stand-in: the
ridged black head, the lens and its focus ring, the LED, the round top plate, on a
foot and a yoke whose cheeks carry the head on an axle through its middle. The whole
is Wikipedia's 44 × 53 × 89 mm (58 wide with the cheeks); every other size, the tilt
range (25° up, 15° down) and the angle of view are ESTIMATES. The head tilts on the
trigger (a `VRHinge`, `TiltGrab`, saved and synced as every control is); the grip
carries the camera. Its lead is the toy bases' captive USB-A lead (`toy_base_cable.tscn`).

**It sends no input.** Its plug carries `device_type` 0 (`RETRO_DEVICE_NONE`), and
`SystemPorts.usb_plug_at` skips such a plug, so the pad in the controller port of the
same number keeps its libretro port; a GunCon 2 in the other socket is unaffected.
What reaches the core is an OPTION, pinned both ways from which sockets hold one
(`ForcedCoreOptions.eyetoy`): RetroXR's LRPS2 `pcsx2_usb{1,2}` and ARMSX2
`armsx2_usb{1,2}`, `eyetoy` or `none`. Both cores read it live, so a camera plugged
in or pulled while a game runs is plugged into the emulated USB port then
(`RetroSystem.refresh_eyetoy_option`, called by the camera when its console changes).
pcee2 has no EyeToy and is told nothing.

**The picture is the room**, by the libretro camera interface (env
`GET_CAMERA_INTERFACE`, `RETRO_CAMERA_BUFFER_RAW_FRAMEBUFFER`, 320 × 240 XRGB8888).
The lens is an `EyeToyEye`, a `CameraEye`: the Game Boy Camera's feed
(`gb-cartridges.md` §2x-cam), lifted into a base class both lenses share (the
viewport, the rate, the read back, passthrough). The core starts its camera when the
game opens the EyeToy, and the lens films only then; the LED lights with it. A core
has ONE camera interface, so with a camera in each socket both are EyeToys to the
game and the lower socket's lens is the picture (`EyeToy.feeds_camera`).

**In the cores** (both in `~/libretro-cores-retroxr/`):
- LRPS2 (`ps2/`, branch `retroxr`) had no EyeToy at all: `pcsx2/USB/libretro-usb/`
  now carries ARMSX2's OV519 + OV7648 device (`usb-eyetoy.cpp`, without its
  microphone) beside the GunCon 2, created by `USB.cpp`'s `USB_DEV_EYETOY` when
  `USBSetEyeToy` says so, and `cam-libretro.cpp` is its `VideoDevice`. It makes MPEG
  (jo_mpeg) and the Capture Eye's YUV400; it has no JPEG encoder and says so once. Released as
  `retroxr-pcsx2-libretro-v8` (`CoreSources`), the first LRPS2 with the EyeToy: v7 and
  older have no `pcsx2_usb{1,2}` and film nothing.
- ARMSX2 (`ARMSX2/`, RetroXR/ARMSX2 branch `retroxr`, unreleased: the buildbot's ARMSX2 has
  none of this) keeps its own device; for a libretro build `pcsx2/CMakeLists.txt`
  swaps the DirectShow / V4L2 / AVFoundation / no-op backends for
  `usb-eyetoy/cam-libretro.cpp`, which also makes JPEG (libjpeg). `armsx2_usb{1,2}` set
  `USB{n}/Type = webcam` through `ApplySettings`.
- Both ask for the camera at load, start it from `retro_run` while a device has it
  open and stop it when none has (libretro calls start/stop only from `retro_run`),
  scale the frontend's frame to what the game asked for by nearest sample, and flip it
  when the game sets the sensor's mirror bit. The first picture after an open is
  black, as a webcam backend's is. Logged at WARN as `(EyeToy) libretro camera …`.

**Measured** (2026-12-05, `DevTools/cores/eyetoy_feed_probe`, windowed, scratch home,
EyeToy: Play (USA) on LRPS2). The game opens the camera at 15 s (JPEG, then MPEG with
the mirror on); the setup film before its first camera screen ignores the pad, and
that screen, the memory card's Yes / No drawn over the live picture, comes about 170 s
in. Two walls, a bright quarter on each on the camera's right: the default leg shows
the front wall's yellow quarter top LEFT (the game mirrors), `--away` (camera turned
round) the back wall's cyan quarter bottom left, `--none` the game's "EyeToy USB camera
… not detected". The probe gives port 0 a joypad (`SetControllerPortDevice`): with no
pad plugged in it is NONE and the core reads no buttons.

**Played by motion** (2026-12-05, `--wave=S`: a pale hand-sized patch waving side to
side in front of the camera where the game draws its top-right button). EyeToy: Play:
Yes, Single Player Game, Beat Freak, the track "Bangin'", and points scored on the
top-right speaker (225, 500, 980; 1111 the next round), every step by the hand; the
same run without the hand never left the Yes / No screen in 400 s. EyeToy: Play 2:
the camera opens at 18 s (MPEG), its save prompt sits over the live picture for two
minutes untouched, and the hand at 150 s confirms it and goes on to the main menu.
MPEG only on both: LRPS2's missing JPEG encoder is not needed by either game.

**In a furnished room**: `--room=bedroom --furnish` loads the bedroom WITHOUT its player
rig (the rig restores the player's last save slot from `user://`, which a scratch
USERPROFILE does not redirect), so the room is bare and the probe stands the game's
own sofa, bookcase, coffee table, TV stand and TV in front of the camera, and the
camera on a nightstand. `--preview` writes what the lens sees and the camera in the
room, with no core, to choose a framing (`--at`, `--look`). EyeToy: Play shows that
room live, mirrored, behind its title, its Playroom and its menus.

**Netplay**: no PS2 core is vetted for a session (`NetplayCores`), but a console with
an EyeToy plugged in is refused one anyway (`net_boot_spec` answers `{}`, and the
player is told why), as the Game Boy Camera is: each peer would film its own room.
`eye_toy_tests` checks both ways against a disc the same console WOULD share. How it looks:
`DevTools/models/eye_toy_render_probe` (windowed). `eye_toy_tests`.

OWED: ARMSX2 on a Quest (the only place its libretro core builds besides Linux; its
x86 Linux build stops in the recompiler, `iCore.cpp`, upstream of this, so only the
two changed files were compiled), a headset, passthrough filming the real room, a
real person playing, the other EyeToy games, and the real camera's microphone.
