# Bedroom decor: lamps, plants, clocks, and the boomboxes

Twenty-one pieces on ONE script, `BedroomDecor` (`Scripts/Objects/decor/bedroom_decor.gd`), one scene each in
`Scenes/Objects/decor/<id>.tscn`, from RetroXR-models `generic/bedroom-decor`. What a piece does is what its contract
says it has: `light` + `switch` a lamp, `display` an LED clock, `hands` a wind-up one, `wall` a thing that hangs, `picture` a frame, none of them a prop. The ids are
`ScenePersistence.BEDROOM_DECOR_IDS` (persisted: never rename one); the spawn cards are on the Objects tab. The three boomboxes are of the same model set and
stand in the same folder, on a script of their own (below).

## Lamps

- **`LampSwitch` extends `VRSlider`** (travel 0), so on/off (and the halogen's LOW) saves and syncs as a slider does. A
  pointer press on the switch OR the shade steps it; a fingertip steps it on ARRIVAL. A hand that was holding something
  counts as already on it, or letting go of the touch lamp by its stand would switch it.
- **A lamp lights the room only where that is affordable** (`lights_the_room()`: not the Mobile renderer, not
  `ShellLighting`). A Quest gets the glow alone: every light in reach is paid for by every pixel it reaches. An omni in a
  table lamp's shade, a spot out of a desk lamp's head; the contract's `cone_deg` is the WHOLE cone and Godot's
  `spot_angle` is half of one (whole, it was 110 degrees to a side and lit the wall behind).
- **A lamp's own light meets none of the lamp.** The bulb is inside it: the shade shut the light in, and the wire that
  holds the shade, 5 cm from the bulb, was a rope across the wall. The model casts nothing, and its lightest level casts
  for it as SHADOWS_ONLY on render layer `1 << 14`, left out of its own light's `shadow_caster_mask`, so the ceiling light
  still throws the lamp's shadow.
- They take no part in the power simulation: no cord is modeled, and a lamp works with the option on.

## The boomboxes

`Boombox` (`Scripts/Objects/media/boombox.gd`, a `RetroAudioPlayer`; ids `ScenePersistence.BOOMBOX_IDS`, persisted, props
until 2026-12-23): the silver one (stereo, BALANCE), the CD one (cassette and CD) and the red one (mono, no PAUSE). What
one has is what its scene has a node for. No radio: the tuner, AM/FM and the aerials were taken off the models.

- **Two media, one transport.** The base plays one medium; `select(TAPE / CD)` stops what plays and hands it the other
  (`_let_go`, `_media_loaded`), which stays where it is. FUNCTION, or a key of the other half, does it. Both media are
  saved (`media`, `media_side`, `disc`, `disc_yaw`); which half has the transport is the FUNCTION knob's own saved value.
- **The keys are a portable's.** PLAY / REW / FF / PAUSE stay down while they act; STOP on a still tape opens the door
  (STOP/EJECT); OPEN stops the disc and lifts the lid; PLAY with either open shuts it first (`_play_when_shut`). Nothing
  plays by being put in. The doors are springs and need no power.
- **The door carries the tape** (`HingeDrawer`, a `DeckDrawer` with no animation in the GLB: it turns the part on every
  level). The CD lid is a `MediaTray` lid.
- **It is its own speaker**: no line out. Two voices as far apart as its cones, or `_speaker_spread()` 0 for the red
  one's single voice with both channels in it. BALANCE is the emitter's channel gains.
- **Power**: cells in its bay (6 D, 6 C, 4 AA, spawned separately) or a Power Cord in the C8 inlet on its back. The model
  has a hole for the inlet: on a solid back all but its pins were buried.
- **A pointer meets the drawn case** (triangles on `PointerArea`, `POINTER_BY_AREA`): a box round the CD one stood in
  front of the keys on its rounded brow, and of the battery bay.
- **Net**: a client's key sends `use_tape` / `use_cd` before its own command; `EV_AUDIO_REMOVE` carries `medium`, or a
  peer would take out whichever half it was playing.

`boombox_tests` (12 breaks, each turns a case red); `DevTools/room/boombox_probe` (windowed; `--frames` for a clip).
Headset feel, the Quest, a real two-peer session OWED.

## The rubber plant

`plant_rubber` stands on the floor (1.44 m, 14 kg); its leaves are met by a pointer only, as the snake plant's
are, so a hand goes in among them and the pot alone stands on things.

## What hangs: the string lights, the picture frames and the corkboard (the wall shelf is `furniture.md`'s)

- **`WallHanger`** (a contract's `wall`; the origin is the middle of the BACK) hangs a piece on what it is let go
  against, through the Poster's `SurfaceStick`: 0.35 m from a hand, across the room on a beam. A yellow box shows where.
  It hangs level or a quarter turn round (`SurfaceStick.roll_step`), never at a beam's slant. Saved as `stuck`; a restore
  finds the wall again as a poster does.
- **What rides a body is no surface to it** (`SurfaceStick._cast` leaves out the body's own children's bodies): a frame
  taken down with its picture in it stuck to the picture.
- **A Poster let go against a frame is its picture** (`Poster._sit_in_frame`, `BedroomDecor.picture_size`): centered,
  upright, as big as fits, its edge under the rails (`UNDER_RAILS`), or the pale backing board shows as a dashed line
  round it. A Game Boy print keeps its size.
- **The string lights light no room** (`light.kind` `glow`), on a desktop either: 24 bulbs are not one point.

The microwave (its door opens) and the storage basket are of the same model set but are `DrawerFurniture`
(`ScenePersistence.DECOR_FURNITURE_IDS`, scenes in `Scenes/Objects/furniture/`, `vr_drawer_tests living/`).

## Clocks

The machine's own time, read once a second (`time_source`, a test's own). The LED clocks draw through `VfdDisplay` over
the model's stand-in 7:42, redrawn only when the minute changes; twelve-hour, no leading zero. The alarm rings never.

## Collision

Each part is the contract's convex `hull` (`BedroomDecor.solid_shape`, the boomboxes too), written by RetroXR-models'
`tools/collision.py`: change that, never a contract. **They were boxes until 2026-12-26, and a box round anything turned
has empty corners**: a 3.5in floppy lay on the corner of the gooseneck lamp's round base, 42 mm over the desk, and looked
to float (`decor_tests` `corner/`; fifteen pieces of eighteen had it). The cuts are made AT the flat faces, or a base and the
collar on it are one cone. `centre` / `size` stay the box round the hull, which is what the pointer and finger boxes use.
**A piece on feet is one hull down to the ground**: the twin-bell clock on its own three 14 mm feet sank into the table
and went over, and the robot leaned on 18 mm soles. **Leaves are met by a pointer only**: a pothos trails over a shelf's edge.
The center of mass is a fifth of the way up.

- **The corkboard** (`corkboard`) is a frame with no `picture`: its cork is a surface like any other, so a Poster let go
  against it is pinned where it was let go, at its own size, and goes with the board.
- **A body given a new parent is met by NO ray until the physics has stepped** (measured 2026-12-24: only the reparent
  does it, not the pose, the freeze or the collision exception). A frame hangs itself up again after a load, and the
  picture in it, asking in the same frame, went onto the wall BEHIND it and stayed there when the frame was taken down.
  `Poster._repark_after_restore` asks two physics ticks later, from where it was saved (`decor_tests pinned/`).

## Checks

`decor_tests` (mutation-tested: 21 breaks, each turns a case red). How they look is `DevTools/room/decor_probe`
(windowed; `--rendering-method mobile` for the Quest's look). A change to a model, scene or contract makes the menu's
copy stale (`menu_copy_fresh_tests` says what to run). Headset feel, Quest cost and a two-peer session OWED.
