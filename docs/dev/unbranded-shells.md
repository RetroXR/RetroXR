# The consoles on our own unbranded shells

Since 2026-12-29 the NES, its controller and plug, the PlayStation, its two controllers, their plug and its memory card
wear RetroXR-models' UNBRANDED models (`nintendo/nes`, `sony/ps1`), as the N64 and the 64DD do (`n64-console.md`).
Before, they were CC BY downloads credited in ABOUT > 3D MODELS. The marked versions are the mods' (`xenu.nes`,
`xenu.nespad`, `xenu.psx`, `xenu.psxpad`, `xenu.dualshock`, `xenu.ps1card`).

What is left on them: what a socket or a key is called, a model number, a rating, and safety text. No maker's name, no
logo, no console's name.

**The GLBs are written by a script, never edited:** `python Tools/glb/prepare_unbranded_shells.py` (a RetroXR-models
checkout in `~/retroxr-models`, or `--src`; `--only=<kind>`), then an editor import, twice when a texture is new. It
shares `prepare_n64_hardware.py`'s `Out`: the pieces that never move are joined, one surface a material, and the ones
the game moves keep their names and hinges. **`--verify` after every new export**: it looks for the marks the "clean"
exports are meant to be without, and for a mark that IS there, or it would pass on nothing.

| file | triangles | parts the game finds by name |
|---|---|---|
| `nes_console.glb` | 16,500 | `NesDeck NesCradle NesLidPivot/NesLid ButtonPower ButtonReset PowerLight ChannelKnob`; empties `CartAnchor Port1Anchor Port2Anchor RfAnchor ChannelAnchor AcAdapterAnchor JackYellow JackRed` |
| `ps1_console.glb` | 26,600 | `Body DiscLid Spindle ButtonPower ButtonReset ButtonOpen PowerLED MemoryCardFlap1/2`; empties `DiscSeat ControllerPort1/2 MemoryCardSlot1/2 VideoOutPort AudioOutLPort AudioOutRPort SerialPortSeat ACInPort` |
| `nes_controller.glb`, `ps1_pad.glb`, `ps1_dualshock.glb` | 8,800 / 12,800 / 14,600 | the caps, by the names the pad scripts always used; `DPadPivot`, `CableAnchor` |
| `nes_plug.glb`, `ps1_plug.glb` | 2,200 / 2,000 | loaded as scenes, with a `CordExit`; there is no baked `.res` copy any more |
| `ps1_memory_card.glb` | 3,200 | the label is the game's `CardLabel` |

**Everything is placed from the shell's empties**, so a new export moves the sockets with it. The scene files hold only
the boxes a hand meets: the NES door's and carriage's.

## The Atari 2600, the Genesis, the Dreamcast, the N64 pad and the SNES Mouse

The second set, from `atari/2600`, `sega/genesis`, `sega/dreamcast`, `nintendo/n64` and `nintendo/snes`. The models'
own numbers are in RetroXR-models; what the game does with them:

| file | triangles | parts the game finds by name |
|---|---|---|
| `atari_2600_console.glb` | 10,000 | `Switch_Power Switch_GameReset`; empties `SlotMouth Port1Anchor Port2Anchor CableAnchor DCInPort` |
| `genesis_console.glb` | 30,500 | `ButtonPower ButtonReset PowerLight SlotFlapFront SlotFlapRear ExpansionLid EdgeCover`; empties `CartAnchor Port1Anchor Port2Anchor AvOutAnchor DCInPort` |
| `dreamcast_console.glb` | 29,300 | `PowerButton OpenButton PowerLED Lid`; empties `PortA..DAnchor AvOutAnchor AcInAnchor BaySeat` |
| `dreamcast_modem.glb`, the Broadband Adapter | 1,400 / 1,600 | the units of the bay |
| the CX40 stick, the CX30 paddle, their plugs, the 2600 cartridge | 6,400 / 13,100 / 5,900 / 800 | `Button Stick`, `KnobPivot` |
| `n64_controller.glb`, its plug | 22,300 / 2,200 | the caps, by the names the pad script always used |
| `snes_mouse.glb`, its plug | 16,300 / 1,800 | `LeftButton RightButton`; `CordExit` |

- **The Atari's levers are modeled as the console left the factory**, so POWER's own pose is OFF. A 2600 cartridge stands
  with its MAIN label toward the television, upside down, and the player reads the END label: `RetroCartridge`'s
  `_LABEL_READS_DOWN` gives it a title there and turns the menu's picture over (`MenuThumbBaker.medium_kind`).
- **The Genesis's slot has two doors**, each on its outer edge, folded flat by a cartridge.
- **The Dreamcast's bay is an opening** (`dreamcast_bay`), so a fresh one comes with the modem in it and either adapter
  slides in there. A room saved before this has no modem in it and shows the empty bay.
- **The N64's D-pad leans 8 degrees with its shell.** Anything that asks where its top is asks the box's face at that
  point, never the box's highest corner (`control_poke_tests` did, and poked air).
- **The SNES Mouse's shape was fitted to thirteen photographs together** (RetroXR-models `nintendo/snes/mouse/gauntlet`).

Names a mod's script declares on these, never to declare in the base:
**Atari** `MODEL_PATH TV_CABLE_LENGTH AXIS_ON PANEL_NORMAL THROW INSERT_DEPTH PLAN DECK_TOP HUMP_TOP RAMP_FRONT RAMP_BACK
PLATEAU_BACK HUMP_HALF_W`; **Genesis** `MODEL_DIR MODEL DEFAULT_REGION BODY LODS CASE BODY_TOP DECK_TOP DECK_FRONT SLOPE
POWER_THROW RESET_TRAVEL BUTTON_TRAVEL SLIDE_THROW PORT_INSET AV_PROUD DOOR_OPEN DIN_SOCKET BAY_X BAY_Z0 BAY_Z1
LED_EMISSION LED_GLOW LED_GLOW_ENERGY LED_LIT _region _card_origin _tip_origin`; **Dreamcast** `MODEL_PATH FLOOR_LIFT
PANEL_FACE_Z PANEL_R AV_FACE_Z BED_Y DISC_LIFT FOOTPRINT_X FOOTPRINT_Z BASE_TOP LID_BOXES BAY_X BAY_FRONT_Z BAY_TOP
BAY_BOXES DC_BAY BAY_FOOT BAY_REACH _lid_boxes`.

## Mods stand on these scenes

- **`xenu.nes` EXTENDS `RetroSystemModelNES`** and names its shell `Shell` too. Never declare in `nes_model.gd` a name
  the mod declares (GDScript refuses the mod's whole script): `MODEL_PATH CASE LID_GRAB LID_POKE_TOP LID_POKE_FRONT
  CRADLE_POKE_SIZE CRADLE_POKE_FRONT CRADLE_POKE_ABOVE`, `_add_seats _box_shape _add_lid_boxes _add_cradle_box`. It reads
  `_glb _rf_out _ch_knob _ch_slider RCA_PORT_SCENE CH_THROW SWITCH_PROUD COLLISION_PATHS _bay_mouth _carve_bay _box
  _build_flap_plug _on_channel_slider_changed` and sets `CRADLE_DROP`, which is 0 here and stays for it.
- **`xenu.nesdogbone` extends `nes_controller.gd` and `xenu.ds2` extends `Ps1DualShock`**: the `PRESS_*`, `_rocker`,
  `_dpad`, `_stick_l/r` and `LED_COLOR` they use stay.
- **`xenu.psxpad` and `xenu.dualshock` move the pads' hands by an offset**, not to a place. So the scenes' hands stay
  where they were, and the game's own shell moves them at run time (`Ps1Controller.settle_shell`), only when it is worn.
- `xenu.ps1card` leaves a card that has a child called `Shell` alone: the card's body stays `Model`.

## The PlayStation's lid

`DiscLid` hangs from a `LidPivot` on its hinge line, turned half round, so `VRSpringLatchedHinge` turns the lid's own
frame: a hand is measured in the frame it sees. The collision is four boxes, and the lid's is off while the lid is up,
or the pointer meets a slab of air over the disc.

## Checks

`nes_ps1_body_tests` and `unbranded_body_tests` (every key, lamp, flap, socket and seat, on a console turned off the
room's axes; the pads button by button; the second extends the first for its helpers); `DevTools/models/unbranded_render_probe` (windowed, `--part=nes|psx|pads`, with and without `--no-mods`).
After a change ship the menu's pictures again (`menu_copy_fresh_tests` says how) and film the welcome page's second clip
again (`welcome.md`), which shows this NES. A headset and a Quest are owed.
