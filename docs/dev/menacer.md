# The Menacer (MK-1658) and its receiver (1658-50)

Sega's light gun for the Genesis / Mega Drive, as two room objects: the cordless
**gun** (`Menacer`, `Scripts/Objects/peripherals/menacer/menacer.gd`, a
`LightGun` with no cord) and its infrared **receiver** (`MenacerReceiver`, the
thing in the console's port, on `IrGunReceiver`, the base it shares with
`SuperScopeReceiver`: never a subclass of that, because a mod dresses a class and
every class under it (`ModHooks._matches`), and the Menacer's receiver wore the
Super Scope mod's shell when it was one). Both are primitive
stand-ins built in code; the `xenu.menacer` mod (RetroXR-models
`sega/genesis/menacer`) dresses them. Offered on the Genesis card: "Menacer
(MK-1658)" (four variants: with stock and sight, pistol only, with stock, with
sight), "Menacer Receiver" and an AAA battery row. The generic Light Gun row stays
on the card, standing in for Konami's Justifier.

It is the Super Scope's arrangement (docs/dev/super-scope.md) on another console:
read that first.

## Why not a dressing of the generic gun

The Light Phaser (`xenu.smsphaser`) is a dressing of `LightGun` because the real
one has a cord into the port. The Menacer has none: the console's port holds the
RECEIVER, and Genesis Plus GX models exactly that -- "MD Menacer" is a device of
its second port only (`libretro/libretro.c`, `port_2`), id
`RETRO_DEVICE_SUBCLASS(RETRO_DEVICE_LIGHTGUN, 1)` = **516**. A corded gun in port
1 would be told nothing. So the gun pairs with a receiver, as the Super Scope does.

## The hardware

Sources: Wikipedia (three parts, six AAA cells, no power switch, off after 30 s
unused, the receiver in port 2 on top of the TV), the RetroXR-models build's
references (Commons photographs, Time Extension's close-ups, The Liberator's
receiver photographs), a 2009 alt.sega.genesis thread (the cells go in at the
rear, where the sight's mount slides on), Almar's Guides ("the front bottom button
pauses").

| what | fact | where from |
|---|---|---|
| parts | the pistol (Master Module), the skeletal shoulder stock (Stabilizer Module), the twin-tube sight (Binocular Module); stock and sight come off | Wikipedia, box ("four ways to play") |
| controls | the red trigger at the top of the grip loop's opening; three dark buttons on the FRONT grip's front face; the bottom one pauses | Time Extension photos, Almar's Guides |
| cells | six AAA, in the rear block | Wikipedia, the forum thread |
| power | no switch: it switches itself off after 30 s unused | Wikipedia |
| receiver | a black box about 90 x 72 x 22 mm, a round disc on top, a window across the front, on the TV, in control port 2 | The Liberator's photographs, Wikipedia |

**ESTIMATES** (named constants): the infrared range (0.3-5 m; Sega's figure is
that it plays best about 8 ft away), its beam (30 degrees each way) and the
receiver's acceptance (60 degrees), which of the two upper buttons is B and which
C, and the stand-in's battery bay (six AAA across under the rear block, where the
real cells load from behind, along the gun).

## The core (measured in `~/libretro-cores-retroxr/Genesis-Plus-GX`)

`menacer_read` (`core/input_hw/lightgun.c`) reads TRIGGER as A, AUX_A as B,
AUX_B as C and START as START. The hand's stock light-gun map already sends those
four, so nothing is claimed or translated (the Super Scope's turbo toggle has no
counterpart here).

## How the room does it

- **The receiver is the port.** Its captive cord's plug carries `device_type` 4,
  `device_names` ["menacer"] and `strict_device_names`: in socket 2 the core is
  told 516, in socket 1 NONE, and the receiver toasts "works in controller port 2".
- **The gun pairs** with the nearest seated `MenacerReceiver` no other Menacer has
  (`_repair`: on every receiver seat/unseat, once a second, on spawn). The two
  receivers are kept apart by group (`IrGunReceiver._own_group` /
  `_gun_group`, overridden): a Super Scope never pairs with a Menacer's receiver,
  nor the reverse (`menacer_tests pair/`).
- **The infrared is a gate on what is sent**, as the Super Scope's: asleep, the
  cells dead or missing (with power simulation on), no receiver, out of range, out
  of the beam, behind the receiver or a wall between them: every button released
  and the aim off the screen. Every change is logged (`[Menacer] link down: ...`).
- **Sleep.** 30 s with nothing pressed and the gun is asleep (link down); a press
  wakes it and is sent (whether the real gun swallows the waking press is not
  known).
- **The stock and the sight** are flags on the gun (`has_stock`, `has_sight`,
  `set_parts`), shown or hidden with their meshes and the grab box resized; the
  spawn variant picks them (`model_variant`, `PARTS_VARIANTS`); a save's flags win
  (`PARTS_SAVED`). They are not separate objects.
- **Controls.** ButtonB (AUX_A), ButtonC (AUX_B), ButtonStart (START) are
  `_anim_btns` caps pressed square to the front grip's face (`BUTTON_DIR`), so a
  fingertip presses them too (`ControlPoke`); the trigger is `TriggerPivot`.

**Saved:** `menacer` (pose, `menacer_stock`, `menacer_sight`, set before `_ready`)
and `menacer_receiver` (its console and socket, `_super_scope_receiver_fields`).
The cells are the bay's.

## Tests and probes

- `Tests/menacer_tests` (66 cases): `port/` (516 in socket 2, NONE in socket 1),
  `pair/` (including the Super Scope kept apart both ways), `gate/` (a wall,
  turned away, out of range, behind, asleep and woken), `buttons/`, `parts/` (the
  four variants), `bay/`, `save/`, `spawn/`.
- RetroXR-models `mods/probes/menacer_probe` (windowed, `mods/run_probe.py`): the
  `xenu.menacer` shells on both objects, the caps, trigger, cells, the cord's plug,
  the pairing and the link in a Genesis's port 2, pictures from every side; with
  `--suite` the game's suite on dressed objects.

## OWED

A real Menacer game played through (the Menacer 6-Game Cartridge, T2: The Arcade
Game: none on this machine) and the core's own crosshair seen through the room;
a headset; the Quest; a real two-peer session.
