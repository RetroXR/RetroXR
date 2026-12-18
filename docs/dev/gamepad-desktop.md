# The first gamepad, off a headset

**Status: BUILT (2026-10-21), no real pad tried.** `DesktopPad` (autoload, `Scripts/Desktop/desktop_pad.gd`,
class `DesktopPadService`) makes the first pad the player's input. The spec is the player's; the mapping
below is the ASSUMED default I chose, so a correction is cheap. Tested with synthetic events only
(`Tests/desktop_pad_tests`, 72 cases; `DevTools/room/pad_hand_probe`, windowed, through the real hand): **no
real pad has been plugged into this work**, so feel (look speed, dead zones, the trigger thresholds) and
the real `Input.get_joy_*` path (`held_state` -> `GamepadBindings.poll`) are OWED.

## The spec

Off a headset:

1. **Controller 1 is treated as the keyboard is**: movement and main game control.
2. **Keyboard and controller are interchangeable on the fly.** The help prompts follow the LAST input:
   a key press shows keyboard prompts, a controller press shows controller prompts, instantly.
3. The controller still has its **adapter** (the spawnable `PadReceiver`) for being connected explicitly as
   an EXTERNAL controller, for a player who wants keyboard and controller at once.
4. Spawning the adapter for controller 1 from the menu first shows a **warning**: this treats the
   controller as external, so it stops being the main movement until the item in the game is put away.

## How it works

The pad is made into the input the game already reads, not given code paths of its own.

- **`main_device`**: the first of `GamepadBindings.usable_pads()`, or -1 when a headset is on, there is
  no pad, or **a `PadReceiver` for that pad is in the room, or a controller it plays** (the adapter rule, 3-4: one place decides it,
  so the keyboard-only fallback is automatic while the item exists, and the pad is the player's again the
  moment it is freed). `would_go_external(guid, ordinal)` is what the menu asks.
- **`last_is_pad`** / `device_changed(pad)`: a key, mouse button or mouse move over 2 px is the keyboard; a
  joypad button or an axis past 0.5 on `main_device` is the pad. The events the pad makes itself carry
  `SYNTH_DEVICE` and are skipped, or the pad would read as the mouse. No main pad: always the keyboard.
- **InputMap actions** get the pad's events ADDED while a pad is main and taken off after: the left stick
  walks (`desktop_move_*`), Start `desktop_spawn_menu`, Back `desktop_tv_fullscreen`, B `action_crouch`, L3
  `action_walk`, RB `arcade_pedal` (held, it takes cover in a gun game, lifting its foot pedal,
  `ArcadeInput.PEDAL_ACTION`: LB is Shift, so LB + RT would drop the gun, and LT is the middle button, which
  holds the look still). Everything in the engine that already reads these needs no change.
- **The hand and looking round read the MOUSE**, so the pad sends mouse events: RT = left button (grab,
  press a control, drop on release, left-drag turns with that option on), LT = middle button (turn the held thing), D-pad up /
  down = wheel up / down (push / pull / catch; held, it repeats), the right stick = mouse motion
  (`LOOK_SPEED` 750 px/s, ~150 deg/s; `TURN_SCALE` 0.4 while LT), LB = Shift on all of it (roll; LB + RT
  drops a gun). `MovementDesktopTurn` already ignores the mouse while a button is held; it reads mouse
  motion, so the look and the turn needed nothing either.
- **R3 sends F3**, the keyboard's own "this device has my keys" (`ScrollLockCapture`). While a held device
  has them (`ScrollLockCapture.any_active()`, which asks each capture whether it is still eligible) the pad
  stops sending hand events AND its InputMap events come off (Start would otherwise open the spawn menu
  over the game it pauses, B crouch, A jump), **the pad is the game's**:
  `handheld_input.gd` and `retro_controller.gd` merge `DesktopPad.held_state(...)` (the same
  `GamepadBindings.poll` a `PadReceiver` uses, the machine's own pad map) into what the keyboard drives, the
  left stick not walking because capture already blocks locomotion.
- **Prompts**: `HeldHint` draws its desktop rows again in the pad's glyphs on `device_changed`
  (`DesktopPadService.pad_row`: `PAD_ROWS` rewrites a row whole -- rotate, hand hold, capture, drop -- and
  `PAD_GLYPHS` maps any other keyboard / mouse glyph one for one). **Only the Xbox set is whole** in
  `Textures/InputPrompts` (PlayStation lacks the face buttons, Switch the triggers and sticks), so one set
  serves every pad; `pad_family` from `Input.get_joy_name` is for when those fill in.
- **The warning**: `spawn_view._pad_receiver_row`. The first press on the main pad's receiver row swaps it
  for the explanation and Continue / Cancel; a row for any other pad spawns at once.

### Mapping

| keyboard / mouse | controller 1 |
|---|---|
| WASD | left stick |
| mouse look | right stick |
| left click: grab / press a control / drop on release | RT |
| wheel: push / pull / catch | D-pad up / down |
| middle button: turn the held thing (with mouse motion) | LT + right stick |
| Shift: roll / drop a gun | LB |
| F3 / Scroll Lock: the held device has the keys | R3 |
| Tab: spawn menu | Start |
| crouch | B |
| walk | L3 |
| Space, held: take cover in a gun game (lifts its foot pedal) | RB |
| F11: TV full screen | Back |
| a held handheld / controller, captured | the pad plays it (A is NOT the left button: it is a game button) |

Not mapped: jump (`ui_accept` is also the GUI's accept), menu navigation by pad (the menu is a pointer UI,
RT works it), a second pad (any other pad stays external: only a `PadReceiver` takes it to a console, or a
controller's own menu).

### Known limits

- Godot's `InputMap` does not tell two pads apart for an action, so with TWO pads the second also walks
  the player and presses crouch (the mouse events and the capture merge ARE per device).
- A wheel notch is sent as a press AND its release, as a real wheel's is (a press alone left the wheel's
  bit in `Input`'s button mask).

## What there is now

| piece | where | what it does today |
|---|---|---|
| `PadReceiver` | `Scripts/Objects/controllers/pad_receiver.gd` | a spawned object plugged into a console port; drives that port from ONE named physical pad (`pad_guid` + `pad_ordinal`). The spec's "adapter". |
| a controller's Physical controller | `RetroController.options_choices` (the generic object menu) | any pad object can be played by ONE named physical pad (`pad_guid` + `pad_ordinal`, saved on the pad), as a handheld's Controllers tab does: merged into what it sends from the hands or keys, so its caps move with it (`AnimatedController`), plugged in or not. One pad, one controller: choosing it frees any other. |
| `GamepadBindings` | `Scripts/Data/bindings/gamepad_bindings.gd` | the physical-pad -> RetroPad map, `poll(map, stick_map, device)`, `usable_pads()`, `resolve_device(guid, ordinal)`, `identify_device`. Reads raw `Input.get_joy_*`. |
| keyboard for a game | `DesktopBindings`, `ScrollLockCapture`, `RetroController` | the keyboard drives ONE controller at a time, the one that took the capture; handhelds take it while held (`HandheldInput._desktop_held`). |
| locomotion | `xr-tools` `MovementDesktopDirect` (actions `desktop_move_*`), `MovementDesktopTurn` (mouse motion), crouch/sprint/jump nodes | keyboard + mouse only. No joypad event is bound to any action. |
| the hand | `desktop_pickup.gd` | mouse only: left = grab/click, release = drop, wheel = push/pull/catch, middle-drag = turn, shift = roll. |
| menu | `spawn_menu_controller.gd` | Tab / mouse; a joypad press is read only while capturing a rebind. |
| prompts | `HeldHint` rows with `PLATFORM_DESKTOP` or `PLATFORM_VR` and Kenney `InputPrompts` glyph names; `Textures/InputPrompts/` already holds `xbox_*` (32), `playstation_*`, `switch_*`. | keyboard/mouse glyphs on desktop; no gamepad set is ever chosen. |

The old "merge the pad into whatever you hold" is gone on purpose (`pad_receiver.gd` header): both hands were
occupied and two pads could not be two players. This is a different thing -- the pad as the PLAYER's input, not
a prop's -- and must not bring that merge back.

## Not testable here

No pad is attached to the development machine, and Godot's `Input.get_joy_*` reads the OS state, which a
synthetic event does not move. The service reads events and InputMap actions (which synthetic events do
drive), so the main pad, the last device, the map, the mouse events it sends, the prompts and the merge are
all tested; `held_state` -> `GamepadBindings.poll` (the held game actually reading a real pad) and the feel
of the sticks are not, and stay OWED a real pad.

## The keyboard's binding, for a headset (`PhysicalKeyboard`, 2026-12-08)

**Status: BUILT, tested with synthetic events only (`Tests/keyboard_binding_tests`); no Bluetooth or USB
keyboard has been paired to a Quest with this work.** The keyboard's answer to a controller's "Physical
controller" row. In a headset, a home computer's (SystemInfo `computer`) or a keyed console's
(`RetroSystemModel.builtin_keyboard()`) machine menu has **Controllers > Physical Keyboard** (None /
Keyboard), a `VRDropdown` built like the handheld's "Physical Controller" row and placed above the port
rows; a `RetroKeyboard`'s own object menu has the row "Physical keyboard", as a pad's has "Physical
controller". Choosing Keyboard binds the real keyboard there: every key the machine knows types on it and
moves its key, nothing held, no capture. One keyboard, one target (binding another frees the first, its
held keys let go). **NOT saved with the room** (2026-12-18, from PR #35): a binding restored at load was
live at once on a desktop and took the player's keys (no walking) and, a mouse's, the look, before they did
anything; an old save's `physical_keyboard` is read past. The machine's own settings for it are saved
(`f11_to_game`). A bound machine or a machine whose model has keys forces lockstep
netplay (`_requires_lockstep_input`): keys ride the lockstep event tail, never rollback.

**On a desktop too** (this paragraph said "not on a desktop" until 2026-12-17; the code offered the row
and bound it there long before): the row shows, and **pointing the crosshair at the machine and pressing
F3 or Scroll Lock binds it** (`DesktopKeyboardBind` -> `PhysicalKeyboard.desktop_toggle`; the hover hint
says so), again unbinds it. While a binding is live, walking (WASD) is blocked. A held RetroKeyboard able
to capture has F3 / Scroll Lock first. **While the binding is live, a TAP of F3 / Scroll Lock is the
machine's own key and a HOLD (`HOLD_MS`, 0.6 s) lets go** (2026-12-18, from PR #35: one rule on every
machine): the press is held back until it comes up or is held long enough, then sent down and, `TAP_DOWN_MS`
later, up (down and up in one frame a core can miss). Not live (switched off, unplugged), F3 on the target
lets go at once, as before. **F3 aimed at a keyboard OBJECT put down binds the real keyboard to it** (anything
with `set_physical_keyboard`, so a mod's keyboard joins by having it; its hint row is put-down only, the
held board's capture row held-only). **On a computer the same press binds the real mouse too**
(`PhysicalMouse`, below) and unbinds it with the keyboard. The capture path goes through
`RetroSystem._core_key` too, so the machine's model hears those keys as well.

- **One key path.** `RetroSystem._core_key(code, down, character = 0)` is where every key to a core goes:
  this binding, a RetroKeyboard (VR caps, capture, binding), a `KeyboardReceiver`, the model's own keys
  (the Odyssey 2's), the DIP and service taps. It calls `RetroSystemModel.on_core_key(retrok, down)` first
  (a model calling `_core_key` back from inside the hook gets no second call, so no loop), then the netplay
  schedule (`netplay_queue_key`), else `SetKeyState(0, ...)`. A remote peer's typing reaches the core
  through the C++ gate, not `_core_key`, so the other peers' models do not animate it.
- **Live** = in XR, the target can take keys (machine powered on; board plugged in), not typing into a
  text field (`TypingGuard`), no held device's capture on, not paused. Polled each frame; going not-live
  releases every key.
- **Only changes**: echoes, a second press of a held key and a release of a key never pressed send
  nothing (echoes are still consumed). Every key down is released on unbind, power off, unplug, pause,
  window focus loss (`NOTIFICATION_APPLICATION_FOCUS_OUT` / `WM_WINDOW_FOCUS_OUT`) and leaving the tree
  (despawn, scene change, reparent). The RetroKeyboard's capture path now also tracks its real keys
  (`_os_down`) and lets them go when capture ends; before, a key held as capture ended stayed down.
- **Out**: F3 / Scroll Lock HELD, or Ctrl+F12 at once. Not Escape (the C64's RUN/STOP). (Before
  2026-12-18 Scroll Lock tapped let go, and F3 was the C64's key only.)
- **Quest delivery (unverified)**: Godot's Android input handler turns a hardware keyboard's key events into
  ordinary `InputEventKey`s on the main input path; nothing in RetroXR's GDScript consumes keys before
  `_unhandled_key_input` except a focused text field. Owed on a headset: that a paired keyboard reaches
  the app while immersive at all, `location` for left/right Shift and Ctrl (GodotKeyToRetroKey returns 0
  for a Shift with no location), and Escape: `application/config/quit_on_go_back` is at its default (on),
  so a keyboard whose Escape Android reports as BACK may close the app.
- Logs: `[Keyboard]` (bind, unbind, live changes with the reasons, releases), `[CoreOptions2D]` /
  `[CoreOptionsPanel]` for the row.

## The mouse's binding (`PhysicalMouse`, 2026-12-17)

**Status: BUILT, tested with synthetic events only (`Tests/mouse_binding_tests`); no core has been run
with it, no Bluetooth mouse paired to a Quest, and nobody has played a desktop game with it.** The
keyboard's binding for the mouse, asked for "like the keyboard does it, and the wedge computers".
Two rows:

- A computer's (SystemInfo `computer`: the C64, C128, VIC-20, the Amigas, the PC towers) machine menu has
  **Controllers > Physical Mouse** (None / Port 1 / Port 2 / ..., one per controller socket,
  `PhysicalMouse.sockets_for`), under the keyboard's row. **The port matters, so the row names it**: the
  binding is a mouse IN that socket. Its moves go through `RetroSystem._core_mouse(socket, dx, dy,
  buttons)` to `SystemPorts.libretro_port_for(MOUSE, socket)` (port 0 for VICE, DOS and ScummVM; the
  Amiga's per port), and `c1351_port()` / `amiga_mouse_port()` answer the bound socket when no mouse is
  seated, so VICE is pinned `vice_joyport_type` 3 in that port and PUAE "double" for port 2, live on a
  running core (`refresh_vice_mouse_option` / `refresh_amiga_mouse_option`, deferred). On VICE the port is
  then a mouse's: a joystick in it is not read meanwhile. A console offers no row: bind its mouse object.
- A held mouse's own panel (`MouseOptions2D`, every `RetroMouse`: the generic one, SNES, 1351, Amiga) has
  **Physical mouse** (None / Mouse). Its counts are fed to that mouse (`RetroMouse.feed_physical`) and go
  out of the port it is plugged into on its own report path (`_take_move`, shared with the 1351's
  override), 1:1 (Sensitivity scales metres of hand travel, not a real mouse); its buttons are ORed into
  `_poll_buttons`, so a two-button shell masks the middle and its keys sink. The wheel is left out there.

One mouse, one target (binding another, or another port, frees the first, its buttons let go). **NOT saved**
(2026-12-18, the keyboard's reason; an old save's `physical_mouse` is read past). The port last chosen IS, as
a setting: `mouse_port` on the machine's entry when it is not port 1, which F3 binds into again
(`PhysicalMouse.SOCKET_META`, `default_socket`). A machine bound directly forces lockstep netplay (`_requires_lockstep_input`), as a seated
held mouse already did: a mouse's deltas are drained by the lockstep schedule.

- **Live** = the target can take it (powered on; plugged in), not typing into a text field, and **on a
  desktop** the cursor captured and no menu up (`PhysicalMouse.menu_up`: any visible node in the
  `pointer_menu` group, which `FloatingObjectPanel3D` and the spawn menu's quad join). Live on a desktop,
  its events are marked handled in `_input`, so `MovementDesktopTurn` (mouse-look) and `DesktopPickup` see
  none: the player does not turn or grab while the mouse is the machine's. Unlike the keyboard it is
  offered on a desktop too.
- **Out**: Ctrl+F12 (the keyboard's chord, not consumed, so one press gives back both), F3 held on a computer
  (it lets go of both), Esc (xr-tools frees the cursor, which takes the binding off without unbinding it), a
  menu opened, or None in the row.
- **The shell slides with the real mouse** (2026-12-18, from PR #35): bound to a held mouse, its drawn shell
  travels over the desk by the counts over its Sensitivity (`RetroMouse._desk_travel`), at most
  `DESK_TRAVEL_LIMIT` (15 cm) from its spot, and drifts back at 12 cm/s after a second still. On a surface the
  slide is laid in by `_apply_stick_visual` and taken OUT of the surface travel it measures (`_desk_world`), or
  the real mouse's motion would be sent twice; bound, the hand's surface travel is not sent at all. Off a
  surface it is the visual's local offset. `mouse_binding_tests desk/`. The on-a-surface (held) path has no
  check: only the loose one is driven.
- **F3 / Scroll Lock pointed at a computer binds the mouse WITH the keyboard** (the player's choice,
  2026-12-17: one press is the whole machine; the mouse-look is gone until it is unbound), and again
  unbinds both (`PhysicalKeyboard.desktop_toggle`). Its port is `PhysicalMouse.default_socket`: the one it
  is in, else the one last chosen on that machine (`SOCKET_META`, a meta on the machine, not saved), else
  port 1. A keyed console with no mouse (`offered_for` false) takes the keyboard alone. The hint says
  "bind keyboard and mouse". `mouse_binding_tests point/ keyed/ chord/`.
- **F3 / Scroll Lock pointed at a held MOUSE binds the real mouse to it**, and again unbinds it, the keyboard
  untouched (`PhysicalKeyboard.pointed_target`: a computer that offers the keyboard, or a `RetroMouse`; its
  hint says "or F3 — bind mouse"). `mouse_binding_tests mouse/`.
- **The glyph is nf-md-mouse (U+F037D)**, the keyboard glyph's sibling. On a machine it stands on the table
  in front, to the RIGHT of the keyboard's when both are bound; on a held mouse it hangs on the drawn shell
  (`RetroMouse.glyph_anchor`, the visual, top_level on a surface while the body follows the hand) past its
  palm end (+Z, toward the player), as a held keyboard's sits past its near edge. It was never made visible
  until 2026-12-17 (`_update_glyph` set only its alpha). `mouse_binding_tests glyphs/ menu/ mouse/`.
- **A declined F3 says why** (`[Keyboard] F3: nothing to bind under the crosshair`, or the gate that held
  it). Right after an unbind the crosshair ray can find nothing for a moment (seen only under a loaded test
  run): the suite waits until it finds the machine again. Not looked into in the room.
- **Buttons are libretro's ids as bits** (`1 << RETRO_DEVICE_ID_MOUSE_*`: LEFT 2, RIGHT 3, MIDDLE 6), and a
  wheel bit is ONE NOTCH each time `SetMouseState` sees it (`InputHandler::SetMouseButtons`), so notches are
  queued and sent one a frame, and never in a session (the schedule holds a button across frames).
  **`MouseReceiver` had 1 << 0/1/2** (the ids of X, Y and LEFT) from the start: the VR receiver's left and
  right clicks never reached a core and its middle was a left. Fixed with this; `mouse_binding_tests bits/`.
- **A tab rebuilt twice in a frame renamed its rows**: `populate_keyboard` then `populate_mouse` each rebuild
  the Controllers tab, and a `queue_free`d row still in the tree made the new one `@VBoxContainer@n`,
  losing `PhysicalKeyboardRow`. `_refresh_controllers` takes old rows out of the tree first.
- OWED: a real VICE/PUAE/DOS core moved by it, a desktop session's feel (look blocked, the reticle stays),
  a Quest with a paired mouse (does Android hand relative motion while immersive at all), a session.
- Logs: `[Mouse]` (bind, unbind, live changes with the reasons, releases), `[CoreOptions2D]` /
  `[CoreOptionsPanel]` / `[MouseOptions2D]` / `[MouseOptionsPanel]` for the rows.
