# Keyboard capture (passthrough)

On a desktop, a machine can take the player's real keyboard and mouse: every key (WASD and F3 included) reaches the core,
the real mouse's motion is the machine's pointer, and the crosshair, mouse-look and walking go quiet. One system serves
every keyboard in the room. A headset never uses it (`KeyboardCapture.eligible` is false under XR): there the
`PhysicalKeyboard` / `PhysicalMouse` bindings are the way.

## What is taken: what the machine has

| the machine has | taken |
|---|---|
| keys of its own (`RetroSystem.has_keyboard`: a SystemInfo `computer`, or a model whose `RetroSystemModel.has_keyboard()` is true: C64, VIC-20, C128, Amiga) or a keyboard plugged in (`RetroKeyboard`) | the keyboard; walking is blocked |
| a mouse plugged in (`RetroMouse`, `C1351Mouse`, `AmigaMouse`, `SnesMouse`...) | the mouse (counts, buttons, wheel) |
| both | both |
| a mouse alone | the mouse; the keys stay the player's (walking too), and F3 / Scroll Lock pressed lets go |
| nothing | nothing to capture |

`KeyboardCapture.takes_keys(system)` / `takes_mouse(system)` answer it, live: plugging or pulling a device mid-capture
changes what is taken. Objects join by name: anything answering `has_keyboard()` true is a keyboard.

## Pieces

| piece | job |
|---|---|
| `KeyboardCapture` (static) | one state per SYSTEM: `begin/end/exit`, `register/unregister` of the plugged keyboard and mouse, `eligible`, `aimed_toggle` (F3 on an aimed keyboard or mouse), `pointed_toggle` (F3 on the machine itself; it is its own holder when nothing is plugged in), hint rows |
| `KeyboardCaptureHub` (a child of the machine while captured) | reads `_input` ahead of every `_unhandled_input`, sends keys to the plugged keyboard (its caps sink) or straight to `_core_key`, motion/buttons/wheel to the plugged mouse; Alt held lends the mouse back to the look; the pad can point (`AppPrefs.pc_pad_mouse`) |
| `KeyboardExitGesture` (pure) | the way out: F3 / Scroll Lock HELD (a tap is the machine's key) or a Ctrl+Alt / Right Ctrl chord pressed and released alone |
| `KeyboardVirtualKeys` (pure) | a virtual keyboard's character-only key events become real key events (US layout) |

Ways in: grab the keyboard or the mouse with the desktop hand (`AppPrefs.pc_auto_capture`), or aim at the keyboard, the
mouse or the machine and press F3 / Scroll Lock. `PhysicalKeyboard.desktop_toggle` hands the key to
`KeyboardCapture.pointed_toggle`; a machine bound from its menu is unbound by it instead.

The prefs keep their `pc_*` names (`pc_auto_capture`, `pc_exit_hold`, `pc_exit_chord`, `pc_mouse_desk_travel`,
`pc_pad_mouse`, `pc_system_keyboard`) so saved settings survive.

## Nothing of it is saved

A capture lives only in memory (no save field). The `PhysicalKeyboard` / `PhysicalMouse` bindings are not saved either:
one restored at boot took the player's keys and mouse before they did anything, and they could not walk. An old save's
`physical_keyboard` / `physical_mouse` fields are read past.

Tests: `keyboard_capture_tests` (gesture, capture, `builtin/`, `devices/`, hub, virtual keys, mouse, aim, desk, pad,
prefs), `keyboard_binding_tests point/`, `mouse_binding_tests point/ keyed/ save/`.
