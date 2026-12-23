# Bedroom decor: lamps, boomboxes, plants, clocks

Twenty-four pieces on ONE script, `BedroomDecor` (`Scripts/Objects/decor/bedroom_decor.gd`), one scene each in
`Scenes/Objects/decor/<id>.tscn`, from RetroXR-models `generic/bedroom-decor`. What a piece does is what its contract
says it has: `light` + `switch` a lamp, `display` an LED clock, `hands` a wind-up one, `wall` a thing that hangs, `picture` a frame, none of them a prop. The ids are
`ScenePersistence.BEDROOM_DECOR_IDS` (persisted: never rename one); the spawn cards are on the Objects tab.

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

## The rubber plant

`plant_rubber` stands on the floor (1.44 m, 14 kg); its leaves are met by a pointer only, as the snake plant's
are, so a hand goes in among them and the pot alone stands on things.

## What hangs: the string lights and the picture frames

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

The boxes are the contract's. **A piece on feet is one box down to the ground**: the twin-bell clock on its own three
14 mm feet sank into the table and went over. **Leaves are met by a pointer only**: a pothos trails over a shelf's edge.
The center of mass is a fifth of the way up.

## Checks

`decor_tests` (mutation-tested: 21 breaks, each turns a case red). How they look is `DevTools/room/decor_probe`
(windowed; `--rendering-method mobile` for the Quest's look). A change to a model, scene or contract makes the menu's
copy stale (`menu_copy_fresh_tests` says what to run). Headset feel, Quest cost and a two-peer session OWED.
