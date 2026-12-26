# Steam Frame controllers

**Nobody on the project has a Frame: none of this has run on one (2026-12-18).** It is
checked with simulated input and against Godot's own profile.

Valve's OpenXR profile is `/interaction_profiles/valve/frame_controller_valve`
(`XR_VALVE_frame_controller_interaction`, not in the published spec yet). Godot 4.8 has it
built in. The left controller has a D-pad and View, the right ABXY (A at the bottom) and
Menu; both have a stick inboard, a bumper over a trigger, and a grip.

- **A held pad or handheld reads its own bindings layer for a Frame**, `frame_buttons`
  (`ControllerBindings.DEFAULT_FRAME_BUTTON_MAP`), chosen per hand from the tracker's profile
  (`FrameController.is_frame`). It is a gamepad's: D-pad, face buttons by POSITION (Frame A is
  the RetroPad's B), bumpers L/R, triggers L2/R2, stick clicks L3/R3, Menu START, View SELECT;
  the grips only hold. Its sticks are in the layer too (`stick_left`, `stick_right`), and the
  left one is the analog stick ALONE, not "+ D-pad" as on a Touch: a machine with no analog
  stick is played on the D-pad. The Touch layer is untouched by it, stored and edited apart.
- **Everywhere else a Frame answers as a Touch does**: the lowest face button of a hand is
  `ax_button` and the three upper ones are all `by_button`, which is how SteamVR itself maps a
  Touch game onto one. That includes light guns, the Wii Remote, the Nunchuk and arcade panels,
  which still read their Touch-shaped maps.
- So **the right B has an action of its own, `b_button`**, beside `x_button`, `y_button`,
  `dpad_*` and `shoulder`: `by_button` cannot tell B from X or Y.
- **View is two buttons while the left hand holds something**: let go within 500 ms it is a tap,
  sent for 100 ms once it is over (so Select cannot be held on it; bind a grip for that), and
  held it is the spawn menu's (`_tick_view_button`), which the left stick click cannot open
  then. With the left hand free a press is the menu verb at once.
- `SpawnMenuController.disabled` set true twice must not hide the menu again: a held thing says
  it on every change of its hands, and letting one hand go to point at a menu opened by View
  closed it.
- **The bumpers are `input/shoulder`, not `input/bumper`**: Godot renamed them 2026-09-22, while
  Valve's documentation page still said bumper on 2026-12-18. A path the runtime does not know
  loses the WHOLE profile (`xrSuggestInteractionProfileBindings`), so if a Frame comes up as a
  Touch or dead, look here first: run with `--verbose` and grep `Interaction profile`.
- **The hand that is drawn** (2026-12-25). The controllers sense each finger. Valve documents that
  data for OpenVR (Skeletal Input) and says nothing about OpenXR; SteamVR gives an Index's as
  `XR_EXT_hand_tracking` joints, and a Frame's are EXPECTED the same way, not confirmed. Nothing
  found says SteamVR has Meta's hand MESH extension, so `CapsenseHand` puts joints with no mesh on
  the game's own hand (`TouchHand.follow_joints` -> `JointHandPose`): only the joints' POSITIONS are
  read (their axes are a convention the model does not share), bones turn and never move, and the
  whole hand is sized once by its palm. The fingertip that is SEEN is then the one that pokes. With
  no joints either, the same hand is posed from the touch sensors, the three grip fingers as one:
  X, Y and the whole D-pad are `by_touch`/`ax_touch`, View and Menu `menu_touch`, a bumper
  `shoulder_touch`. The log says which: `[Hands] left: ...`. `touch_hand_tests`;
  `DevTools/vr/touch_hand_probe` (windowed) photographs six poses. A skeleton outside the tree
  never marks a moved bone, so a test must add the hand to it before reading one.
- Controls page: `ControllerDiagram.FRAME`, shown while a Frame is in either hand as the page
  is built. Art and anchors: `Tools/art/gen_frame_controller_art.py` (drawn, not traced).

`frame_controller_tests`; `DevTools/input/controls_menu_probe` `--page=xbox --xr --frame`
(windowed) photographs the page.

OWED: everything on a real Frame (whether finger joints arrive and how the hand looks on them, also on an Index, the profile accepted, the hold's 500 ms, the hand's angle:
`XRTools.grip_rotations` has no row for it), and arcade panels reading the D-pad and ABXY.
