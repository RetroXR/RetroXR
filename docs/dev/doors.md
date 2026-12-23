# Doors — `VRDoor`

A door that opens: a leaf on a vertical hinge, held shut by its latch until its knob is
turned. First used on the 90s bedroom's closet (`BedroomScene.tscn`
`Furniture/ClosetDoor`, 2026-11-11), built to be dropped into any room or mod.

| file | what |
|---|---|
| `Scripts/Objects/room/vr_door.gd` | `VRDoor`: one node builds the whole rig, decides the latch, saves/syncs |
| `Scripts/Objects/widgets/door_hinge.gd` | `DoorHinge extends VRSpringLatchedHinge`: the leaf, latched, no spring |
| `Scripts/Objects/widgets/door_knob.gd` | `DoorKnob extends VRKnob`: turns either way, follows the wrist, springs back |
| `Scripts/Objects/room/door_model_split.gd` | `DoorModelSplit`: takes leaf and knob out of a one-mesh door model |
| `Tests/door_tests.gd` | the suite (65 cases) |

## Using one

Put a `Node3D` with `vr_door.gd` at the **bottom middle of the doorway**: +Y up, X across
the opening, Z through it. Set `hinge_side` (±X) and `swing` (the face it opens toward).
That is all; `_ready` builds the rig. The leaf comes from, in order:

1. **A one-mesh model under the node** (`interior_door.glb`'s `Door` is one mesh of seven surfaces): name
   the leaf and knob surfaces in `leaf_surfaces` / `knob_surfaces` (surface or material
   name). The leaf's own bounds then size everything and the knob sits where the model
   has it; `width`/`height`/`thickness` are ignored. A name the mesh lacks is logged with
   the names it has.
2. **Authored children `Leaf` and `Knob`** (any Node3D, placed shut), sized by the exports.
3. **Nothing**: a plain box leaf and a brass ball knob from the exports.

   Two more lists are optional: `leaf_hardware_surfaces` swing with the leaf without
   sizing it (the hinges' leaf halves), and `pin_surfaces` stay on the frame and set the
   hinge line at the middle of their bounds (else it is the leaf's hinge corner).

The bedroom closet: `model = "Model/Door"`, `leaf_surfaces = ["Door_Leaf"]`,
`knob_surfaces = ["Lockset"]`, `leaf_hardware_surfaces = ["Hinge_Leaf"]`,
`pin_surfaces = ["Hinge_Pin"]`, hinge +X, swings +Z (into the room), `open_deg` 105. Its
model's `CasingBack` is hidden: inside the closet it would run into the side panels.

## How a hand works it

- **Shut, the leaf cannot be taken**: `_can_engage` is false and the grab box is off.
  Only the knob lets it go.
- **The trigger at the knob takes the knob, never the leaf**: `DoorHinge` refuses any
  fingertip in the knob's reach (`DoorKnob.in_reach`). The knob's reach is a capsule
  along its axle on both faces, so one spindle serves both sides, as on a real door.
- **The knob follows the wrist** (`follow_roll`), either way, ±60°. Past `unlatch_turn`
  (0.6 of that) the latch lets go and **the same hand is handed on to the leaf**
  (`DoorHinge.grab_with`, which skips VRHinge's re-arm guard). One pull turns and swings.
  The knob springs back when let go and keeps itself awake until it is home, because
  PokeWake would otherwise freeze it half-turned.
- **Unlatched, the leaf stays where it is left** (no spring). It can be taken anywhere:
  with the trigger, with the grip at its edge, or pushed with a fingertip on either
  face (torque faces, with release momentum).
- **A fingertip only PUSHES** (`VRHinge.poke_push_only`, on for `DoorHinge`). The leaf
  moves while the touched face goes away from the tip, never back toward it, and a
  pull-off carries no momentum. Before 2026-11-15 a torque poke followed the tip both
  ways until it was 25 mm off the face, so drawing the finger back pulled the door
  shut after it. `door_tests poke/` (with the flag off, the leaf comes back 50 -> 30 deg).
- **The bolt drops back in by itself:**
  - Let go within `close_latch_deg` (3°), it latches (the parent's `_on_released`).
  - Swung home on its own momentum, it latches once armed (opened past 3° since it was
    unlatched).
  - Knob let go with the door still at the strike, it latches (VRDoor).
- **A leaf swung into a fingertip stops on it.** A finger in the way is a poke, as a
  real door stops on a hand.
- **Desktop or a laser:** a press on the knob is `toggle()`. A shut door opens to
  `desktop_open_deg` (80°) on a tween; an open one swings shut and latches.

**The hinge axis cannot be a rolled pivot.** VRHinge writes `target.rotation.x`, which is
the middle term of a Y-X-Z Euler, so its axis is the parent's yawed X: always
horizontal. VRDoor therefore builds a `HingeFrame` whose basis maps X to the vertical,
`X = Y × Z` with `Y` = swing normal and `-Z` = hinge→latch. The `HingePivot` under it
turns at an otherwise identity rotation. `door_tests geometry/` checks every
side × swing pair on a door yawed 30°, by where the knob ends up.

## The crash bar (`opener = PUSH_BAR`)

An exit door's panic bar, first meant for the Starlight Arcade's STAFF ONLY door (2026-11-11). That door opens 30
degrees onto the game's old arcade room, shown only while the door is off its latch (`starlight-arcade.md`).

- **`DoorPushBar extends VRSpringReturnSlider`**, the spring-loaded switch the PSP's
  power slide uses. It springs home when nobody pushes it, and reports an intent
  (`toggle_requested`) once per push past `active_threshold` (0.6). The hold times are
  0, so the latch goes the moment the bar is 60% in. It unlatches only on that
  engaged-only edge, never on `value_changed`, so a restore or a remote `set_value`
  cannot open a door.
- **The face push.** A slider's own touch mode answers within a few cm of its middle;
  a bar is 76 cm long. So `_process_touch_mode` is replaced:
  - Any free fingertip in the bar's box footprint (grown 2 cm), at its face (8 mm
    slack) or already in it, takes the bar, which then sits as deep as the tip.
  - Drawing back 12 mm off the face, or sliding off an end, lets go.
  - Value 0 is the bar OUT, where it is modelled (`_raw_value_at` override, and the
    KnobMesh is re-anchored at 0).
- **Placement.** The bar goes on the face the door swings AWAY from, its +Z into the
  door, at `bar_height`, standing `bar_standoff` off the face, `width − 0.16` long. It
  can be taken whole from a model (`bar_surfaces`), from a `Bar` MeshInstance3D child,
  or built as a plain aluminium box.
- **Push-through.** On the edge, the latch opens and `DoorHinge.push_with(ctrl)` lets
  the same hand walk the leaf open. It follows FORWARD only, needs no button held, and
  lets go when the tip falls 3° behind the leaf, leaves the leaf's width, or goes
  inactive. Its speed carries on as the release momentum the fingertip pokes use.
  While pushing, `_can_engage` is false, so the leaf's own grab and poke stay out of
  it. The leaf leaves a tip in the bar's reach to the bar (`opener.in_reach`, as with
  the knob).
- **A door closer** (`self_closing`, `closer_speed_deg` 12): an unlatched leaf nobody
  is moving, and no longer coasting, eases shut, slowing to 40% over the last 10°. The
  armed auto-latch then drops the bolt. It is slow on purpose: a real overhead closer
  takes seconds, and the user asked for exactly that.
  - Held off while a desktop tween or a remote update moves the door (`closer_hold`).
  - Held off for `swing_seconds + 2` after a desktop open, so the door stands open a
    moment.
- **The VRSpringReturnSlider fix that rode with it:** the switch now keeps itself
  awake while it springs home (`_keep_awake` = `value > 0`). Before, PokeWake slept
  it 30 frames after the hand left, and a slow return stopped part way (the mutation
  left it at 0.91). The PSP, Atari and handheld switches had the same latent bug.
- **Dressing a door after it is built** (`dress_leaf`, `dress_opener`): a mod whose
  door model loads late hands its meshes over, placed as they stand with the door SHUT,
  and the plain stand-ins hide. A bar is dressed with a MeshInstance3D (it becomes the
  slider's knob mesh); a knob with any Node3D (it goes under KnobPivot).
- Checks: `door_tests` `bar/` and `closer/`. Mutations that go red: no keep-awake, a leaf
  that follows the hand both ways, no closer, a 0.3 threshold. How it looks:
  `DevTools/room/door_probe` (windowed, `--opener=bar|knob --deg=`).

## Saved and synced

- **A room's door** (no `"spawned"` ancestor; `is_room_door()`):
  - **Slot:** `ScenePersistence` writes `"doors": [{path, deg, latched}]` beside
    `"switches"`. It is omitted for a room with none, so old slots keep their bytes,
    and it is restored with them.
  - **Netplay:** `NetEvents.EV_DOOR {door, deg, latched}` (appended), sent at most
    every 125 ms while it swings, once when it stops, and on every latch change. A
    receiver eases toward the angle at 360°/s. A late joiner gets a `"door"` record in
    `_capture_room_state`.
  - A hand on the door wins over a remote update. A remote update is never echoed
    back: the reported state is synced as it is applied.
- **A door inside a spawned object or mod prop** reports none of that. Its `DoorHinge`
  (a `VRSpringLatchedHinge`, latch included) and `DoorKnob` are articulated controls
  that the object's own entry already saves and syncs. `DoorHinge.drive_to` emits
  `rotation_changed` for that reason.

## The model split

`DoorModelSplit` copies the named surfaces into new ArrayMeshes and rebuilds the frame's
mesh without them. The GLB is never edited.

- **The knob surfaces are split again by triangle.** Triangles wholly outside the leaf's
  two faces turn with the knob; the rest (the latch bolt in the edge, the spindle
  through the bore) stay on the leaf. A model's lockset material is usually the whole
  lockset.
- **A copied surface must carry its custom-channel format bits** (`surface_get_format`
  into `add_surface_from_arrays`'s flags), or the surface is refused with
  `p_arrays[ai].get_type() != PACKED_BYTE_ARRAY`.
- interior_door.glb result: 5 leaf, 2 knob and 4 frame surfaces (`split/`).

## Push doors (`latching = false`, 2026-11-11)

A shop's front door has no latch at all: it is pushed open from inside and its closer
brings it home.

- **`latching = false`.** `DoorHinge.has_latch` is false, so the door never latches:
  - not when released near shut (`_on_released` skips it);
  - not when it swings home armed;
  - not through `latch_closed()`, which only drives it to 0;
  - not by a restore or a remote update (`latched` is forced false).

  `latched_at_start` is ignored.
- **Opener.** With `opener = PUSH_BAR` the bar is a fixed push bar: give it a tiny
  `bar_travel` (the Starlight's are 6 mm), and the threshold edge hands the hand
  straight to `push_with`. With `opener = NONE` there is nothing to push but the leaf
  itself: a fingertip on either face (poke torque) or a hand on it (trigger / grip).
- **Checks:** `door_tests push/`. Break both guards (the auto-latch's `has_latch` and
  `latch_closed`'s) and "does not latch" goes red; either guard alone holds it.

## The latch bolt, and the invisible wall (2026-11-11)

- **The lockset splits by PIECE, not by triangle.** `DoorModelSplit.pieces` welds
  vertices by position and unions triangles. Then:
  - A piece wholly out of a leaf face turns with the knob (knobs and roses).
  - The biggest piece CROSSING the latch edge is the bolt: in interior_door.glb it
    runs 12.7 mm out of the edge and on into the bore.
  - Everything else stays on the leaf: the faceplate, mortised flush in the edge, and
    its screws.
- **Two wrong versions came first.** The triangle split sent the part of the tongue
  that stood past the room face round with the knob (the user saw the latch spin).
  The first piece rule, "the biggest piece wholly past the edge", picked the
  FACEPLATE and slid it. A close render of the edge (knob at rest and turned) told
  the two apart; the suite's numbers alone could not.
- **The bolt (`Bolt` under HingePivot) slides along the door's X** into the edge as
  the knob turns, or as the bar goes in. It is fully in exactly at the latch's let-go
  point (`unlatch_turn`, or the bar's `active_threshold`), and springs back out with
  them. `bolt_in()` reports 0 to 1. A plain door with no model has no bolt.
- **`LeafBody` had `sync_to_physics` on, which made an invisible wall.** An
  AnimatableBody3D in that mode follows only its OWN local transform. This one is
  carried by its parent (HingePivot) turning, so its collider stayed where the shut
  leaf stood: an invisible wall across the open closet. It is now off.
  `geometry/... the doorway is clear` casts a ray through each open doorway; with the
  flag back on, all four go red.

## The bedroom closet

`SouthWallCol` used to be one solid slab across the opening. It is now three pieces,
W, E and Head, matching the wall meshes. The closet now collides: back, sides, top,
base, the **shelf** (things can be set on it) and a **threshold** strip. The strip
fills the 7.5 cm gap between the room floor (ends at z 2.2) and the closet base (starts
at 2.275), which the shut door used to hide and the open one showed as a black seam.

## Checks

- `door_tests` (headless): geometry, latch, turning and pulling with one hand, a short
  turn (the control leg), release, swinging home, the pointer toggle, the split, save and
  netplay.
- Mutations that go red (checked 2026-11-11):
  - the latch gate off;
  - every door counted as a room door;
  - no hand-off from the knob;
  - no knob spring.
- How it looks: `bedroom_probe -- --mode=stills --stills=closet --empty-room --door=95`,
  or `--door-sweep=48` for the frames of an mp4 (`bedroom-probe.md`).
- **OWED:** headset feel (the turn-and-pull above all; the 60° turn and 0.6 threshold
  are guesses), the Quest, a real two-peer session, a door in a mod room, and the
  baked shell lighting on the open leaf.

## RetroXR's own door (2026-11-21)

The bedroom's room and closet doors are `imported-assets/room/interior_door.glb`, built
by `rooms/door/interior_door.py` in RetroXR-models: a six-panel molded leaf 36 x 80 in,
full-depth jambs, stop, colonial casing, three 3-1/2 in brass butt hinges and a brass
knobset. It replaced a CC BY trim kit, whose credit left the About page with it.

- **5.4k triangles (2026-12-09; it was 10.1k, nine tenths of it hinges and knobs).** The hardware is revolved
  at 12 sides (knuckles, pin tips, screw heads, no underside where it sits on a plate) and the knobs at 20; the
  leaf's molded panels are untouched. The Chicago room's `EntryDoor` is the same model.

- **The hinges are split between leaf and jamb.** Knuckles 1, 3 and 5 and the jamb
  plates are `Brass_Frame`; knuckles 2 and 4, the leaf plates and their screws are
  `Hinge_Leaf`. The pin's two button tips (`Hinge_Pin`) mark the hinge line, 9.5 mm out
  from the swing face in the middle of the 3.3 mm hinge gap. Swung about it, the leaf's
  knuckles turn in place round the pin; swung about the leaf's corner (the old rule)
  they would wobble 1 cm off it. `split/` checks that every `Hinge_Leaf` vertex keeps
  its distance from the pin at 90°.
- **The latch:** a 2-3/8 in backset, knob 36 in up, a beveled bolt 1/2 in out of a
  mortised faceplate, and a strike plate with a lip over a real 16 mm pocket in the
  latch jamb (`Strike_Hole`), so the bolt has somewhere to go.
- **Fits the bedroom's rough openings**, 956 x 2095 mm in its 150 mm walls; the
  baseboards stop at the casings' outer edge, 45.5 mm past the opening.
- **Gray when open on a headset (fixed 2026-12-01).** Half the leaf was wound inward
  (its T-junctioned skins defeated `recalc_face_normals`), so the open door showed back
  faces, and the double-sided prop shader rebuilt its normal-mapped normal from the
  unflipped varying: those faces lit as facing away from the room. The model now winds
  the leaf explicitly and the shader bends the flipped `n` (`prop_lighting_tests`
  `double-sided/`). The baked volume was never the cause: at the open leaf it matches
  the room's lamps to within 0.03.

## Sliding doors: `VRSlidingDoor` (2026-12-01)

A door that slides instead of swinging: a patio or balcony door, a pocket door. One node
again (`Scripts/Objects/room/vr_sliding_door.gd`), at the **middle of the leaf where it
stands shut**, +Y up, with `slide_axis` (the way it opens, this node's frame), `travel`
and `leaf_size` (across, up, through). The leaf is a child named `Leaf` (at the node's
origin, its meshes placed with the door shut) or, with none, a plain slab.

- **In a hand it is a `VRDrawer`** (`DoorHandle`, a child): the trigger or the grip in
  `handle_box` at `handle_offset` takes it, the leaf follows the hand along its track
  from where it was taken, it coasts against `friction` and draws itself shut over the
  last `soft_close_zone`. The box is deep enough (`handle_box.z`) to reach a pull on
  either face of the leaf.
- **A pointer press runs it the whole way** (`toggle`, `slide_seconds`), open or shut:
  the desktop crosshair and a laser alike. The handle's own soft close is off while it
  is being run (starting from shut it drew the leaf back each frame, and the door said
  opened and closed three times).
- **`LeafBody`** is the collision, an `AnimatableBody3D` on layer 1 moved by the handle;
  `leaf_collision = false` leaves it off.
- **The hinged door's hand glyph** (`DoorHint`, a `Label3D` with `VRHinge`'s glyphs and
  look): the open palm while a pointer is on the handle or a fingertip is in its box, the
  amber fist while a hand holds it or a pointer's button is down. The door moves it with
  the leaf each frame (the handle's Area3D stays where the door stands shut);
  `hint_offset` shifts it from the handle, and an authored `DoorHint` keeps its own look.
- **Saved and synced beside the hinged doors.** A room's sliding door is one more record
  in the slot's `"doors"` (`{path, open}`, 0..1), one more `kind: "door"` in a late
  joiner's room state, and it is announced on `EV_DOOR` with `deg` carrying how far open
  it is. A report goes out a few times a second while it slides and once, exactly, when
  it stops. Inside a spawned object it reports nothing: its handle is a VRSlider that
  object already saves and syncs.
- **With a `tray` it is a room's own drawer** (2026-12-22, the Chicago kitchen's): an `AABB`, the
  inside of the drawer in this node's frame, shut. The leaf is its front, `LeafBody` gains a floor
  and three walls that carry what is put in, and a fingertip pushes the front in, or from inside
  out (`VRDrawer`'s two faces). Use this and not a bare `VRDrawer` in a room: a room's `VRDrawer`
  is saved by nothing.
- `moved(fraction)`, `opened`, `closed`; `slide_to(fraction, animate)`, `toggle()`,
  `get_open_fraction()`, `apply_state(fraction)`.
- `Tests/vr_sliding_door_tests.gd` (58 checks). First used by the Chicago High-Rise's
  balcony door (`chicago-high-rise.md`).
- **OWED:** headset feel, the Quest, a real two-peer session.
