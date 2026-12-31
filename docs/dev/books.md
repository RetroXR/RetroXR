# Books (§2v)

`PDFBook` (`RetroXR/Scripts/Objects/books/pdf_book.gd`, scene
`Scenes/Objects/media/pdf_book.tscn`) is a PDF or CBZ you can hold, open and page
through. This doc covers how the paper is built and how it hangs in the hand. Page
grabbing is in the header of `page_grab.gd`; the dead-zone bug is the header of
`Tests/book_tests.gd`.

## The frame everything is written in

Book-local: the **gutter is the line x = 0, running along Y** (the spine axis); pages face
**+Z**. A *side* is `dir = +1` (right) or `-1` (left). Every page surface's centre sits at
`x = ±(_book_width/2 + SPINE_WIDTH/2)`.

There is **no hinge node and no open angle**. `CLOSED` / `OPEN` / `LAST_PAGE` are three
snapped layouts (`_set_state`); covers flip by `rotation_degrees.y = 180`. `_current_leaf` is
the spread index: left page `= leaf*2 + 1`, right page `= (leaf+1)*2`.

## Paper is deformed in the vertex stage, never rebuilt

Every sheet is a subdivided `QuadMesh`; every block a `BoxMesh`. Nothing is an `ArrayMesh`
and no mesh is touched per frame — the CPU only writes uniforms. Three layers, applied in
this order in `Shaders/paper.gdshader`:

1. **Rest shape** — `paper_rest.gdshaderinc`: gutter dive, fore-edge sag, bow, edge curl.
   Shared with `page_edge.gdshader` (the block) so the two cannot disagree.
2. **Fold** — the hand-driven cylinder wrap of the one turning leaf (`_update_fold_from_hand`
   solves the fold line; the shader wraps).
3. **Flop** — `paper_flop.gdshaderinc`: the whole half hanging from the binding. Last,
   because it carries the other two with it.

**The rule that has been broken twice already:** anything that moves a sheet must move the
block under it by the same amount, from the same numbers, or the block surfaces through the
page. That is why each layer is an include shared by both shaders, and why `_push_flop`
writes one side's numbers to all of that side's materials in one place.

Vertex displacement does not move culling bounds. Every paper surface **and both blocks**
carry a `custom_aabb` a full page-width deep (`_set_paper_aabb`, `_refresh_flop`) — a half
hanging off a raised spine swings its fore edge that far. It used to be 16 cm, sized for the
fold alone.

## Flop: how the book hangs

`book_flop.gd` (`BookFlop`, a pure `RefCounted`) is **not a cloth solver**. Per half it is two
damped pendulums about the gutter — a loose **hinge** at the binding and a stiffer **bend**
over the page — and one more per loose leaf of the fan. Its whole output is four numbers
per side, `(angle at the gutter, page curvature, support distance, gutter displacement)`,
which the shader wraps the geometry round as three pieces in series out from the gutter — a
tight arc at the binding, a straight run to the supporting hand, a long shallow arc over the
rest (arcs conserve paper length exactly, the same trick the fold uses) — then moves the half
with the gutter. Angles are **positive toward +Z**: positive is a half closing over the
other, negative is it drooping under a book held face-up.

Why this and not the obvious alternatives:

- **Not `VerletRope`.** It is a world-space, `top_level` 1-D chain that owns a tube mesh and
  has no sheet constraint. A half's droop is an angle, not a chain. (It is the right tool for
  a ribbon bookmark, the `BeadPullCord` way.)
- **Not a CPU mesh rebuild.** That is the cost the rope's C++ port exists to remove
  (~460 µs/tick + ~157 µs/frame per object in GDScript). Doctrine is in
  `blind_slat.gdshader`: motion in the vertex stage costs the CPU nothing.

Things that are easy to get wrong:

- **The body is FROZEN while held** and driven by `XRToolsGrabDriver` (physics priority −80),
  so `linear_velocity` / `angular_velocity` read zero. Motion is differentiated from the pose:
  effective gravity on a half is `basis⁻¹ · (g − a)`, where `a` is the second difference of
  that half's own rest centre — one number that already contains swing, shake and rotation.
  It is low-passed and capped; tracking jitter differentiated twice is loud.
- **Only a hand makes a book hang.** `_flop_holder()` excludes `XRToolsSnapZone`: a book filed
  on a shelf is supported. Not held → no drive at all, the springs ring down to flat.
- **The tick is default-off** (`set_physics_process(false)` in `_ready`), armed by
  `picked_up`, and disarms itself once the book is put down and `is_settled()`. It then
  `reset()`s so the book is *exactly* flat and the shaders take their no-bend branch. A room
  holds many books; one on a shelf costs nothing.
- **Where the hand is matters.** The root is rigidly tied to the hand, so the spine is the
  frame. The half the hand is on is *supported* from the gutter out to the hand
  (`set_support` → `support(dir)`): its hinge locks and it only bends beyond the hand. The
  other half hinges freely. Held within 2 cm of the spine, both flop.
- **A shut book has no free hinge.** It bends as one block (both covers on one side). Hinging
  is opening, opening is a page turn, and that is synced, saved state — physics never changes
  `BookState`.
- **Stiffness is linear in leaf count**, not cubic: leaves slide on each other. A 4-leaf manual
  flops; a 300-leaf book barely moves. `floppiness` (export, 0–1) scales the drive; `0` is the
  old rigid book.
- **A mesh's own frame is not the book's.** Covers are turned 180° about Y (their +Z is the
  book's −Z → `flop_z_sign`); a spread page is the child of a Z-scaled block
  (→ `flop_origin_z` from `_book_xform`, and `z_scale` in the block shader, which also has to
  take the normal through the inverse scale). `s`, the distance from the gutter, comes from
  `spine_sign * VERTEX.x`, which is already rotation-proof.
- **The turning leaf crosses the gutter.** Its flap lies on the far half, so paper materials
  carry `flop_far` as well as `flop_own`, and a negative `s` takes the far side's bend.
- **The fold solver works on the FLAT page.** The hand goes back through the bend first
  (`_leaf_local`), and the grab zones are carried round it (`_seat_page_grab`) — on a
  drooping book a zone left on the flat plane hangs in the air above its page.
- **A LIFTED sheet cannot take the binding's tight bend.** `z` above a bend of radius `R` it
  is on the outside of the curve and has to cover `(R + z) / R` times the paper it has: 5 cm
  over a drooping spine, 3.7×. A page being turned was stretched into a flat tongue longer
  than the page, and the hand carrying it slid centimetres off the paper as it crossed the
  spine. The turning leaf — `flop_cross = 1`, and **only** it, since a sheet lying on its block
  must agree with the block — spreads the same turn over an arc that widens with height
  (`hinge_len_at` / `flop_hinge_len`, `LIFT_SPREAD` × z): 1.26×. On the page plane that is
  `HINGE_LEN` again, so a landed page lies exactly on its block. The two halves' maps meet at
  the gutter (the turn starts from zero there), so nothing is blended — blending
  the two was tried first, on the wrong diagnosis (a seam at the gutter), and left 2.8×. The hand uses `bend_over` /
  `unbend_over`; the inverse is a real Newton step with a measured Jacobian, because this map
  is not a rotation (the arc depends on the point's own height) and the rotate-the-residual
  shortcut `unbend()` gets away with stalled 16 mm off. The leaf's own hinge is undone after
  it, as a plain rotation.
- **Turning a page does not hold the half up.** There used to be a `DRAG_DRIVE` that cut the
  drive on the side being turned to 0.4, to keep hand-tracking error small; the half popped up
  from 50° to 20° the moment a page was touched. The turning hand holds one leaf, not the
  half. With the inverse exact there is nothing for it to paper over, so it is gone.

### The turning page: a bend, a hinge, and the hand

**It bends (`_fold_shape`).** The turn used to be an origami fold: flat sheet, a half-cylinder
of radius `min(up / 2, across / π)` with a 3 mm floor, and a flap flipped a full 180° lying
flat on top. The instant a page was gripped and moved a few millimetres, `across` was tiny, the
radius hit the floor, and a sliver of page **snapped** over into a crease that then slid along.
Now the sheet may wrap *less* than half way round, with the grip still on the curve. A point
carried through an angle φ round radius r moves

    across = r (φ − sin φ),   up = r (1 − cos φ)

— a cycloid, which inverts in closed form up to one scalar solve (`up / across` fixes φ, then
r). A small pull is a huge radius and a barely-lifted sheet; the curl tightens and rolls over
as the hand carries it across. At φ = π it *is* the old rolled-over flap (`up = 2r`,
`across = πr`), so a hand low over the page still gets the flap and the two meet with no seam.
`CURL_MIN` is 9 mm, not 3: paper does not crease by being pulled.

**It hinges (`_leaf_lift`, `_solve_leaf_lift`).** The curl starts from a line on a sheet lying on
the book, and the paper is **bound**: that line cannot be behind the gutter. A hand pulling a
page nearly straight up wants a curl so broad it would have to start there — and then the sheet
is simply an arc that begins *at* the gutter, leaving it at a tilt. That tilt is closed-form:
the arc's length is known (paper from gutter to grip) and so is where it ends (the hand), so
`chord / length = sin h / h` gives the half-angle `h` and the arc leaves the gutter `h` short of
the hand's bearing. Zero or less → the curl fits and the sheet lies on the book: every ordinary
turn, untouched (`page_grab_probe`'s fold-direction cases give the same numbers).
- **Paper cannot stretch.** A hand further from the gutter than there is paper gives `h = 0`:
  the leaf taut, pointing straight at a hand it cannot reach. The gap that remains is real.
  So is the part of a gap that lies *along* the spine: a bound page cannot slide on its binding.
- **The lift is a RIGID hinge on the flat book, with the droop applied on top**
  (`bend_over(point, dir, lift, pivot_z)`, `flop_lift` in the shader, applied before
  `paper_flop`). It was first folded into the droop as one more angle over the widened arc,
  which gave the high parts of the sheet only a fraction of the lift: the "leaf's frame" was
  then not a frame, the solver wanted curls starting 6 cm behind the binding, and the grip sat
  37 mm from the hand. As a true hinge the flat frame is exact for every point — the page on its
  block and a hand 25 cm above it alike — and the grip lands **0.0 mm** from a hand pulled up.
- **Do not search for the lift.** The first version bisected "does the curl fit at this lift?"
  over the whole range, where it is not monotone: it found a different root every frame, the
  page jittered between 90° and 140°, then dropped out into a roll — a snap, again. One smooth
  function of where the hand is, or nothing.
- **Paper is stiff (`LIFT_BOW_STIFFNESS`).** An ideal limp sheet turns its first hair of slack
  into a bow — the half-angle goes as the *square root* of the slack — so where the hand's
  distance from the gutter equals the paper's length, 0.9 mm of hand moved mid-page 11.6 mm.
  `h² / (h + h₀)` is linear near taut. The grip still lands on the hand exactly: the curl is
  solved in the leaf's own frame whatever the lift is, and this only decides how the turn is
  shared between hinge and bow. **Judge continuity by the paper, not the lift angle** — near
  taut the tangent at the binding legitimately turns degrees for a fraction of a millimetre.
- **The lift hands over to the roll — as the hand comes DOWN** (`LIFT_HANDS_OVER_FROM/TO` in
  the hand's bearing about the gutter, 90° = straight over it, **times** `LIFT_LANDS_BELOW` →
  `LIFT_HELD_ABOVE`, 2 → 5 cm of height above the far page). Bearings run −90°…270°: wrapping at
  180° dropped the lift from 105° to nothing in one frame over the far side of a drooping book.
  - **It must hand over, and it must not hand over by bearing alone.** Removed entirely, a
    lifted and bowed page set down on the far half sinks **30–34 mm through the far block** at
    either end of a thick book — that, not the old stated reason, is what it is for (after the
    lift the shader re-measures from the gutter and a point past it DOES take the far bend).
    By bearing alone, a page merely leaning past upright went limp: the roll laid it flat and
    the grip trailed the hand by 11–22 cm, well inside the paper's reach (Quest, 2026-09-20).
  - **It is a trade, measured, not a fix.** The lift and the roll put the grip on the hand as
    two very different shapes — a page standing part-way up and bowed, against one lying flat
    with a curl — so somewhere the page must change between them. Quick = a settle as it lands;
    slow = a half-lifted leaf pointing at nothing, worse than either. Far half, old → now:
    held 5 cm up 109 → 8 mm, held 10 cm up 219 → 32 mm (the near half's own reach limit),
    held 3.5 cm up 70 → 169 mm, landing 1.4 → 5.4 mm of page per 0.5 mm of hand, and at the
    front of a thick book it now dips 2.7 mm into the far block half-way through the hand-over
    (it swings about its thin side's height). Every other band followed a page held at 5 cm
    WORSE than the old one, because 5 cm fell inside it — and 5 cm is where a page is carried.
    `spine/` pins all of it; don't retune without re-running the sweep.
- A raised leaf is being lifted, not corner-folded: the hand's drift *along* the spine stops
  steering the fold (`LIFT_STEERS_STRAIGHT`). Before, a hand that mostly rose gave an in-plane
  displacement of a few millimetres pointing wherever it drifted, the binding rule refused it,
  and the page did nothing until the hand had travelled.
- **Solve and wrap with the same crease.** The shader loosens the curl toward the spine by
  `curl_taper`; the solver used one radius and the shader another, and the grip sat 11 mm
  short. The solver works with the radius *at the grip* and hands the shader the fore-edge
  figure that tapers to it.
- **Progress is how far the GRIP has been carried** (`_grip_travel`, 0.5 = over the gutter), or
  `lift / π` if larger — not how far the curl line has travelled. A page lifted by its edge
  starts curling from right beside the binding while it has gone nowhere, and would have
  committed on release.

Measured with a marker on the gripped paper (`book_flop_probe` segment 6f): before any of
this the paper was 11 mm from a hand pulling over, 116 mm from one pulling out past the fore
edge and 355 mm from one pulling up and away, lying on the book throughout. Now 0 mm over,
0 mm up, and the two out-of-reach legs sit at what the paper's length allows.

### Hands: where a book is held, and by how many

- **A book is held WHERE it was taken** (`PDFBook.pick_up`, `_grip_point`). pickable.gd's local
  patch pulls a grab-point-less object's *origin* into the hand — right for a cartridge, wrong
  for a book, whose origin is the spine: every hold was a hold by the spine and a hand could
  never be on an end. The override keeps the patch's purpose (nothing dangling at arm's length)
  by flying the book in only until the *nearest point of the book* is in the hand, a little
  in from the edge. A shut book only exists on one side of the gutter, so the clamp uses the
  per-state collision box. Laser (ranged) pickups and snap zones are left to their own rules.
- **Two hands** (`second_hand_grab = SECOND`): GRIP takes hold, TRIGGER is still the page. The
  second grab also **aims** (`drive_aim = 1`): two hands that each merely vote on the pose
  average a raised hand into a half-height lift; aiming tilts the book toward it.
  `set_support` takes both grips — each supports the half it is on, so a hand on each end
  locks both hinges and leaves only the strip beyond each hand to droop. That is the fix for
  "too limp to read", and it is the player's to apply. The sim is fed the **grip points**
  (`_flop_grips`, `grab.transform.origin`), not the hands, which two-handed drift off them.
- **The grip quick-flip is gone.** The other hand's GRIP near a held book used to turn the
  page; that grip is now the second hand taking hold, and every two-handed grab flipped a
  page on the way in. The trigger drag turns a page with the same hand; desktop keeps E / Q.
- **Sag between two hands.** The hands do not move, so the grips stay put and the *gutter*
  drops between them; each half then slopes up from the gutter to its hand by
  `asin(drop / distance to that hand)`. One scalar — `BookFlop._sag`, the gutter's
  displacement along book Z — is the whole degree of freedom, and it is the one number both
  halves share (`params().w`), which is what keeps them joined at the binding when the hands
  are at different distances from it: one drop, two slopes, the nearer hand's half the
  steeper. Live only with a hand supporting **each** half of an open soft-cover spread (boards
  held at both ends hold the joint up). It stiffens with leaf count and with a *shorter*
  span. Two traps: (1) liveness tests the support **targets** as well as the support points —
  a hand that has let go leaves its point sliding home for a fraction of a second, still
  above zero, and dividing the drop by that shrinking distance whipped the slope to 30°;
  the hand distances are *remembered* (`_sag_hand`) so a released sag eases out over what
  it was hanging between. (2) The binding is the one rigid piece, so no shader moves it —
  `_push_flop` moves `_spine_node` by the sag, from `_spine_rest_z`, which the two layout
  functions record. The paper in each hand shortens toward the gutter by `s(1 − cos slope)`
  (~2 mm at 10°); that is left alone rather than opening a gap at the binding.
- No headless suite drives a real grab (none in the project does — see CLAUDE.md on
  godot-xr-tools). `_grip_point`, the flag and the two-grip support are tested; the feel of
  the two-handed pose is a headset check.

### Reading direction (2026-11-25)

`PDFBook.reading_direction` is `LEFT_TO_RIGHT` by default and `RIGHT_TO_LEFT` for manga. The
player sets it with a dropdown in Book Settings. It is saved as `"right_to_left"` and sent over
netplay as `EV_BOOK_DIRECTION`, because it changes which page is where, as half pages do.

The page turn is not mirrored. The book keeps its geometry, and `_content_index(p)` counts
content from the far end. A right-to-left book starts shut in `LAST_PAGE` (`_start_closed`),
resting on its back board, so the spine is on the right and the cover is content page 0.
Reading forward calls `turn_page_backward`, and a spread shows content 1 on the right and
content 2 on the left. With an odd content count, the book adds one blank page as its back
cover (`_content_count` < `_page_count`, `_blank_page`). The page cache is keyed by CONTENT
index, so switching the direction renders no page again, except with half pages: a
right-to-left book reads each scan's RIGHT half first (`_crop_to_half`), so its halves are
cached in `_half_rtl/` (`_cache_suffix`). `book_tests` `rtl_half/` checks it, left to right
the control. The spine strip comes from the
cover's RIGHT edge (`_spine_strip_from(src, right_edge)`), and the back board updates it.
`book_tests` `rtl/` covers it.

### Hardback

`PDFBook.hardback` (export, **default off**, the "Hardcover" row of the book's
options panel, saved as `"hardback"` in the room; **not** sent over netplay — cosmetic and
each player's own, unlike size and half-page mode, which change the shared layout).
`BookFlop.hardback`: the boards do not bend (`bend` is *zeroed*, not stiffened — a spring
stiff enough to look rigid would outrun the step, and switching it on mid-hang must remove
the bend that is already there), and the joint stops them at `HARDBACK_ANGLE_MIN` (−6°), so a
hardback held level by the spine lies open instead of drooping. They still swing toward shut
when the book is turned over, and the pages inside still fan: they are paper. Shut, a
hardback is rigid.

**A hardback's cover also turns as a rigid board** (2026-11-25). Before that, only the flop
knew about hardback, so a mouse or key turn rolled the cover over like paper. `_spawn_leaf`
sets `_leaf_rigid` for a cover leaf (the plan's `"hide"`) on a hardback. A hand or pointer
drag goes through `_turn_board`, which points the lift at the hand about the gutter and keeps
the fold line off the fore edge, so the cover does not curl. `_settle_leaf` always carries a
board over on its hinge (the falls-over path), which also handles a key or click turn
(`_play_turn`). `book_tests` `hardback/` checks it, with hardback off as the control.

### The fan

Up to 3 loose leaves per side (2 on Quest) lie on each block of an **open** spread. Each is a
light pendulum with **one-sided contact**: it cannot pass the block or the leaf under it.
Face-up, gravity pins the whole fan at *exactly* zero and no leaf is drawn. Tip the book past
vertical and they peel off; each deeper leaf is held a little tighter by the binding
(`FAN_W2_SPREAD`), which is the only reason a fan fans instead of moving as one sheet.

**A page being turned comes down ONTO the far half's top loose leaf and RESTS there**
(2026-10-26). Only the side a page is turned FROM was ever shut (`suppress_fan`): on a tipped
book the far side's leaves floated on, the incoming page came down onto the BLOCK straight
through them, and on landing `_update_spread_textures` re-dealt them a page over while they
were still in the air, so every loose leaf in view swapped its picture at once. The first fix
pressed them flat under the page; the player's verdict was that a page should just land on the
one before it, wherever that is, and that is what it does now:
- **It rides the top leaf** (`BookFlop.ride_params` = `fan_params(far, 0)`, pushed every tick in
  `_push_leaf_flop`, and used by `bend_over`'s far branch so the hand's solve agrees). With no
  leaf up those are the block's own numbers, so a face-up book turns exactly as before.
- **Plus a clearance at the binding** (`_ride_clearance`, `set_ride_extra`): a sheet crossing the
  gutter takes the binding's turn over an arc that widens with its height (`hinge_len_at`), and
  the leaf under it does not, so the high loop of a sheet in mid-roll came out 4–10 mm UNDER the
  leaf it rode. The extra angle is measured from the sheet and the leaf as they are, never from
  the extra already applied, so nothing ratchets. It is iterated (up to six passes), because an
  angle added at the binding only reaches a point fully past the (widened) hinge arc: one pass
  left 1.6 mm, three left 1.2 mm on a page falling over. It is 0 once the sheet lies flat, and
  faded in over the first `FAN_SHOW` of peel. Three things it has to include, each found as a
  landing page drawn UNDER the top leaf and popping on top as the turn finished:
  - **The rest shape** (`_paper_rest_z`, paper_rest.gdshaderinc on the CPU), on both sheets. A
    page let go held up FALLS over (lift -> PI) and its hinge turns its 2.5 mm bow over with it,
    bowing down into the leaf that bows up to meet it. A rolled page never turns its rest shape
    (the fold adds to it unrotated), which is why only hand-released turns showed it.
  - **Heights**: `FAN_LIFT` is derived so the top leaf lies under where a page lands
    (`(LEAF_LIFT - LEAF_Z_GAP) / FAN_LEAVES_DESKTOP`); at 0.3 mm it sat 0.9 mm up, 0.3 mm above a
    landing page, which no angle at the binding can fix near the spine.
  - **Now, not last tick**: the turn's tweens move the sheet between physics ticks, so
    `_push_fold_into` re-pushes the ride (`_push_ride`) with every fold. **Never lid the far side instead**: the page follows the leaf, so a lid measured from
  the page presses the leaf, which lowers the page, which lowers the lid, and they ratchet flat.
- **It lands as the new top leaf** (`_rest_on_fan` → `BookFlop.push_fan_leaf`, from
  `_finish_turn` and `_land_flight`): leaf 0 takes the peel the page rested at, and every page
  under it goes one place deeper STARTING where it hung, so the re-deal of pictures moves no page
  in view; the deeper place's stiffer spring then brings each down to where the leaf below it
  was. The leaf NEAREST the block is pushed out of the fan (`push_fan_leaf` returns its peel) and
  LIES DOWN onto the block over `FAN_SETTLE_TIME` on a sheet of its own (`_fan_settle`,
  `_settle_fan_leaf`), wearing its page, which by then is the block's top page too, so it simply
  becomes the block (the player asked for exactly this: the fan shifts down a place and the
  nearest leaf goes into the stack, rather than every leaf swapping its picture). Placed, it
  must `reset_physics_interpolation()`: the first time, it was drawn for a frame half-way from
  the book's origin, standing up between the halves. `configure`
  keeps the peels of the leaves still up when a turn changes how many may fan (it used to zero
  them all).
- **A page is taken off its fan where it floats** (`BookFlop.pop_fan_leaf`, from `_spawn_leaf`
  and `_launch_flight`). It was the top loose leaf; the leaves under it each come up a place as
  they hang. Its own half rides `turn_params` = `fan_params_at(dir, peel taken)` plus its own
  clearance over the leaves left under it (`_ride_clearance(leaf, dir, dir, ...)`, `_turn_extra`):
  a loose curl up there took the binding's turn over the widened arc and came out 19 mm under
  the leaf below. Those leaves are LIDDED at the peel it was taken at (`_update_fan_lids`) and do
  not follow it, so nothing ratchets. While it is in the air that side's fan and block skip it
  (`_update_spread_textures`, `_relay_turning_leaf`, which `_spawn_leaf` now ends with: laid as
  the plain page beyond the leaf, the block showed the page on the top loose leaf over it). A
  page let go short of the spine, or a grab aborted, goes back in where it came from
  (`_rest_on_fan(dir, own peel)`). It used to `suppress_fan` the side first, which laid every
  leaf on it flat and then turned a page off a flat block; `suppress_fan` is now the control
  path only (`rest_on_fan = false`).
- **The leaves left under a turning page are kept a margin below it** (`TURN_LID_MARGIN`, 0.05 rad
  at the binding) **and seated lower than it** (`_seat_fan_under`, every fold push). Held AT its
  peel the next leaf came to rest exactly where the page was; and a sprung page comes down
  towards the block it lands on as it rolls (0.3 mm here) while the leaves sat 0.45-0.9 mm up,
  so the strip of it still on its own half by the spine went under the page it was uncovering
  as it began to lift (the player's report). `fan_lid/` checks the own side right down to the
  spine (3% of the page) with a slow hand lift first, and allows NO dip at all there. The
  clearance samples the page every eighth across: at quarters a curled page lifting slowly
  came out 1.8 mm under between the samples.
- **The block shows the page UNDER a leaf settling into it** until that leaf is flat on it
  (`_settling`). It showed the settling leaf's own page from the start, so that page was in view
  twice.
- **Pages are kept rendered as far as a tipped book can show** (`_page_window`, used by both
  `_prefetch_nearby_pages` and `_trim_texture_cache`): every loose leaf, the settling leaf and the
  page under it, from this spread and the one a turn away. With the spread's prefetch alone the
  block under a full fan asked for a page nobody had rendered and showed the LOADING sheet as a
  page landed (the player's "flicker"; ~90 frames of it in `fan_lid/` with the old window). A riffle's landing side indexes its
  fan from `_flight_shown`, as its block does: indexed from the stepped spread, its top leaf wore
  the page still in the air.
- `fan_lid/` in `book_flop_tests`: a leaf against the page as angles about the gutter, from the
  leaf's own `fan_params` and the suite's own fold replay; picture continuity is counted by PAGE,
  not by leaf, since a landing moves every page a leaf deeper on purpose, and a page that leaves
  view while still up counts as a jump (the settling leaf is what keeps that at zero). The control
  (`rest_on_fan = false`, no lid) goes 42–48 mm through and jumps a page. `book_flop_probe
  --only=fanturn [--nolid]` films it.

**Page textures are capped at `MAX_PAGE_PX` (2048) on the long side** (2026-09-30).
`render_dpi` 150 suits an ordinary page (letter 1275 x 1650) and never reaches it; a scan
stored at its paper size does — the Ocarina of Time manual is 15.5 x 22.5 in, 2325 x 3375,
30 MiB of RGBA8 a page. The arcade's five books (that manual four times, plus Rush 2)
prefetched 2.6 GiB of them at boot on a Quest 3, leaving 350 MB free and the loading
screen up ~14 s longer; capped it is 1.1 GiB. `_fit_dpi` picks the render dpi from
`get_page_size` (points; half-page mode caps the half), and a page already in
`user://pdf_cache/` at the old size is shrunk on the worker and written back atomically
(temp file + rename, because copies of one book share the directory). Still open, and a
design call rather than a bug: a CLOSED book prefetches eleven pages for the fan it shows
when tipped, and each copy of the same manual keeps its own texture of every page.

**On a mobile GPU pages are ETC2 with mipmaps** (`compress_pages`, 2026-09-30): 1.4 MiB for a
1411 x 2048 page instead of 11 MiB of RGBA8, plus a third for mipmaps, which the page shaders
sample (`filter_linear_mipmap`) and pages never had, so distant text no longer aliases. Done
on the worker by `_finish_page` (convert to RGB8, mipmaps, etcpak ~30 ms a page on desktop)
and cached beside the PNGs as `page_NNN.etc2`, a small header plus the blocks exactly as
uploaded, written atomically; a page read before is then a file read and an upload with no
decode, and no PNG is written where pages are compressed. A damaged or old-version blocks
file is deleted and the page rendered again. The cover's spine strip is taken on the worker
BEFORE compression (a compressed image cannot be read per pixel), and `_update_spine_strip`
uses it. Desktop keeps RGBA8: its GPUs do not take ETC2. **It needs the patched engine**:
stock Godot registers its encoders in editor builds only (`godot-4.7.2-etc2-encoder-android.patch`),
and `_can_compress_pages()` compresses a 4x4 image once to ASK, because a page converted for
ETC2 and then left uncompressed (RGB8 with mipmaps) is bigger than before; that is exactly
what the first on-device run did. Quest, arcade (five books): boot texture growth 1,140 ->
255 MiB, curtain 25 -> 20 s. The trade, seen in a render: identical at reading distance,
smoother far away, and at ~10 cm faint 4x4 blotching in pale flat areas where the scan
already had JPEG blocks. ASTC 4x4 would be cleaner but encodes at 1-2 s a page.

Leaf `k` carries the pages that were on top of the block (`_update_spread_textures`, the one
place spread textures are written), and the block shows the page under the last visible
leaf. `prefetch_pages = 6` covers three leaves either side; `_prefetch_nearby_pages` reaches
**one page further right** than the spread needs, for the page under a fully opened fan —
rendered on demand it was a blank sheet the first time a book was tipped over. Taking a
page (`_spawn_leaf`) shuts that side's fan first: the turning leaf *is* the top of it, and
two things would otherwise drive the block's top sheet.

### What the pages meet

Added 2026-10-30 (the player: "book pages affected by other objects like thermal paper is").
While a HAND holds the book its halves and loose leaves meet the room and fingertips the way
the Game Boy Printer's paper does (`gb-printer.md`, "The room" and "Fingers"), on a sim whose
only freedoms are angles about the gutter:

- **The room is found by short rays and kept in the ROOM** (`PDFBook._meet_room`). One row a
  tick (`_look_at_room`: each half's top and bottom edge in turn, so all four are fresh every
  four ticks and no tick casts more than eight rays): from the binding to each contact point and
  on to the next along the block (what the half runs into), and down from each point, from the
  LOWEST sheet there — cover, page, or a loose leaf hanging under a book turned over (what it
  hangs over). Hits are world positions and normals; `_place_room` puts every kept one into the
  book's frame every tick, so a book swung onto a table meets it that tick, not when its row is
  next cast. Mask is layers 1 and 3 (`ROOM_MASK`, the infrared window's line of sight): not
  hands, not the player's body, and nothing HELD (layer 17), which the hand holding it would
  drag through the pages.
- **Nothing near, no rays.** Each round of the rows starts with one sphere query
  (`_room_near`: a page's width plus `ROOM_DROP` round the binding); empty, the rows are dropped
  and nothing is cast until the next round. A book held up in the air pays 3.6 µs a tick for it,
  not the ~50 µs of rays.
- **Points side by side on one flat surface are one patch** (`_same_surface`: the same body, the
  same way up, in its plane to a millimetre), carrying a centre per column, so a table is four
  patches, not sixteen.
- **Every surface found reaches 2.5 cm across itself** (`ROOM_REACH`), about half the distance
  between contact points, as the printer's do. A hit between two points first reached 4 cm, and
  a book laid with its binding just inside a table's edge clipped the corner from the binding to
  its first point: that patch held the half past the edge out level over nothing (-17.6°, where
  it hangs at -49.9°). `room/` lays the real book at a real table's edge.
- **Fingertips** (`_place_fingers`): every active controller's poke tip that `PokeTip.is_poking`
  — so never the hand holding the book, which holds something — and not the hand turning a page
  of it (`_grab_ctrl`). A round obstacle of `FINGER_RADIUS` (9 mm, the printer's).
- **The sim pushes each sheet's OWN angles** (`BookFlop._collide`, once a step after the
  springs): each sheet is tested at `CONTACT_S` (a quarter of the page to the fore edge) on the
  two rows `CONTACT_ROWS` (the page's top and bottom edges: the bend is one along the spine, so a
  flat surface meets an edge first), on whichever face meets the surface (the cover a surface the
  sheet faces away from, the page one it faces), and every loose leaf that is up. A point inside
  is pushed out by a position step on that sheet's freedoms — the half's hinge (only while it
  swings free) and bend (never a hardback's), or a leaf's peel — with the gradient taken by
  finite difference through `bend_sz`, and the angular speed carrying the point in is removed
  (kept, it built up against the table every tick and the half leapt away at it when the table
  went: 0.062 rad in the first tick against 0.005). Then the hard stop and the fan's stacking
  (`_hard_stop`, `_stack_fan`, lifted out of the step unchanged) apply again. **Nothing moves
  that the shaders do not already move**: the block and the sheet on it still take one side's
  numbers from `_push_flop`, so the rule this doc opens with holds by construction.
- **Bent once per column, on the middle plane** (`_point`, `_on_face`). `bend_sz` is linear in
  the height off the sheet's plane, so a face is the middle point plus its height along the
  sheet's way up; the bend is one all along the spine, so a row only adds its y. Points are
  cached per sheet version (`_stale`): a push moves on that sheet's version (the block's moves
  every leaf's, which hang from it) and only the points read again are bent again. GDScript
  prices this (desktop): a `bend_sz` 1.7 µs, `params()` 1.0 µs, a cached read 0.55 µs. Bending
  every point afresh for every surface made the sim TEN times its no-contact cost.
- **No point is pushed clearer than its binding** (`keep = offset + min(skin, binding's
  clearance)`). A book held resting on a table had its halves pushed a skin's width UP off a
  table the cover already touched. A surface the binding is deeper in than the patch's depth
  (the hand has pushed the book into it) is skipped as an early-out; the same rule would leave it
  alone anyway (mutating the skip out changes no case, and cannot: every point deeper than the
  binding is past the depth too).
- **A half whose binding rests on a surface is SUPPORTED by it**, as a hand supports it
  (`_rest_clamp`, one more target for `_clamp`, worked out in `_gather`): out to the last contact
  point, from the binding, that touches it on both rows (`REST_GAP`, 3 mm), the hinge locked and
  only the strip beyond allowed to bend. Without it, a half resting on its binding and its fore
  edge stood up off the table between them: gravity and two springs balance ONE contact at the
  edge with a hump (tip angle -0.064 rad, measured). With it, held flat on a table the book lies
  flat, and held at a table's edge the half past the edge hangs over it. It is not a hand for the
  sag: `_step_sag` reads the hands' targets, which stay as they were.
- **A finger keeps the side it pushes from** (`_finger_side`, per finger, side and sheet), so a
  flick faster than a page may be pushed (`CONTACT_SPEED`, 1 m/s, the printer's terminal speed
  doubled) carries the page along instead of coming out on top of it, flipping the push and
  throwing the page down through the finger. Forgotten once the finger leaves the sheet's
  outline; let go once it is `FINGER_SLIP` (3 cm) through.
- **Only while held.** Put down, `_meet_room(false)` empties the patches and fingers and the book
  relaxes flat as it always has, so a book at rest still costs nothing and still `reset()`s
  exactly flat. A book LYING over a table edge therefore still does not droop (below, Not done).
- Logs on change only: `[PDFBook] pages meet something: … surfaces near: Table` when contact
  starts, `pages clear of everything again` after `CONTACT_LOG_QUIET` ticks with none.

Checks: `book_flop_tests` `contact/` (the pure sim against flat surfaces, each with a control that
goes through), `finger/` and `room/` (the real book over a real `StaticBody3D`, a layer-17 slab
between them that the rays must not see, and at the table's edge) and `turn/` (pages turned by
hand, let go high and low, and by key, both ways, with the sim stepped against a table every
frame, hanging onto it and resting on it: every turn finishes, lands ON the far page, and the
halves never go through the table; 2026-11-02). Mutation-tested 2026-10-30,
each mutation turning its own case red: contact off; clearance not measured from the binding; no
rest support; finger side forgotten; approach speed kept; contact turning a held hinge; rays
seeing held things; leaves not pushed; a crossed surface reaching 4 cm; no look before casting;
hits never merged; the page meeting every surface. Filmed: `book_flop_probe --only=table
[--nocontact]`, which also prints the worst tick-to-tick turn of a fore edge while held still
(0.0002° resting on a table, 0.018° at its edge: nothing buzzes). A headset, the Quest's cost and
pages against a wall or a console are OWED — the film is a table and a ball.

### What it costs

`DevTools/perf/book_flop_bench` (windowed — a real RenderingServer behind
`set_shader_parameter`), one **held** book, per 90 Hz physics tick, timed around the calls
the way `rope_bench` is. Desktop, 2026-09-18:

| held book | sim | push to shaders | total | of one core |
|---|---|---|---|---|
| one hand, hanging | 19 µs | 18 µs | 38 µs | 0.34 % |
| turned over, 6 leaves fanned | 19 µs | 26 µs | 45 µs | 0.40 % |
| two hands, sagging | 20 µs | 17 µs | 37 µs | 0.33 % |
| hardback | 20 µs | 18 µs | 37 µs | 0.34 % |
| shut | 7 µs | 15 µs | 22 µs | 0.19 % |
| **not held** | — | — | **0** | tick is off |

Meeting the room (2026-10-30, the same bench with a "room" column for `_meet_room`; that day the
machine read the no-contact rows 5-7 µs higher than above, so compare within one run):

| held book | room | sim | push | total | of one core |
|---|---|---|---|---|---|
| one hand, no room asked | 1.7 µs | 24 µs | 27 µs | 53 µs | 0.48 % |
| held up in the air, nothing near | 3.6 µs | 25 µs | 27 µs | 56 µs | 0.50 % |
| hanging onto a table 8 cm below | 47 µs | 115 µs | 29 µs | 191 µs | 1.72 % |
| lying on a table | 47 µs | 111 µs | 28 µs | 186 µs | 1.67 % |
| turned over 13 cm above one, leaves on it | 60 µs | 254 µs | 43 µs | 357 µs | 3.22 % |

Contact is paid only by a held book with something within reach; the printer's paper, for
comparison, is ~1 ms an update in its dense-contact case (`gb-printer.md`).

For scale, the GDScript rope this project replaced was ~460 µs/tick + ~157 µs/frame per
cable. At most two books are ever held. **Quest is not measured** — expect a small multiple
of these; run the bench on device before quoting a figure. The GPU side is a sin/cos pair
per vertex over ~600 vertices (Quest grid) and is not visible to a script.

### When a book cannot open it must not pretend

Reported from a Quest, 2026-09-20: a spawned Ocarina of Time manual was "a purple/blackish
cover, no pages, odd collision". All three are **one** thing — the book never loaded — and none
of them is a texture problem, which is the trap. Read the symptoms this way:

| what you see | what it means |
|---|---|
| **navy/purple cover** | the authored `Mat_cover` (`Color(0.15,0.15,0.4)`) in `pdf_book.tscn`. The paper shader is installed by `_configure_meshes()`, which only `_apply_dimensions()` calls, and that returns immediately on `_page_count == 0`. |
| **cream cover** | the opposite case — the book DID load and `_loading_texture` is standing in until a render lands. |
| **no pages at all** | both stacks are authored `visible = false`; only `_set_state()` shows them. A loaded CLOSED book always shows the right-hand block. |
| **collision beside the cover** | the authored boxes are an open spread centred on the SPINE, and `_update_collision_shape()` is only reached from `_set_state()`. |

So **cream = loading, navy = failed**. A book not read yet (spawning, or failed) has plain
paper between its navy boards, the scene's `UnreadBlock` (2026-12-06: the boards stood apart
with nothing between them); `_apply_dimensions()` removes it for the real page stacks, so
**a book that still has `UnreadBlock` never loaded**. The
`user://pdf_cache/<md5>/` directory is the other tell: `load_pdf` creates it the moment the
file opens (`pdf_book.gd:440`), so if it is absent the load died before that line.

Each of the five failure returns (three PDF, two CBZ) now calls `_show_load_failure()`, which
fits the body and pointer boxes to the one mesh still drawn — the cover quad, `.duplicate()`d
first because a failed book never reached the shared-sub-resource duplicate in
`_configure_meshes()` and would otherwise resize every other book in the room — and puts the
reason on the book with `net_set_download_status()`. **A `push_error` cannot be read from
inside a headset**, and a silent slab is indistinguishable from one still loading.

A manual is very often scraped moments before it is spawned, and a file still being WRITTEN
opens as a truncated one — `scraped_manual_path()` only asks whether the file exists, and a
scrape a second from finishing looks exactly like one that finished. That used to be permanent:
`pdf_path` is assigned before the load is attempted (`pdf_book.gd:385`), so the setter's
equality guard makes re-assigning the same path a no-op and nothing ever looked again.
`_fail_or_retry()` now gives such a file `LOAD_RETRIES` (4) more goes, backing off a second at a
time, showing "Opening…" while it does and the real reason once it gives up. Reproduce it by
truncating a good PDF to 55 %: `DevTools/vr/manual_probe.gd --file=<path>`.

**The 2026-09-20 Ocarina of Time manual was NOT this**, though it looked identical. The file was
whole and opened fine on desktop; the Quest's `godot-pdfium` binary was 18 days stale and still
bound the method as `load`, so `open()` did not exist on that platform and every PDF manual had
been failing since. That trap, and how to spot it, is in `extensions.md` — check the binary
before you blame the file.

### What the turning page shows, and what is under it

- **Every sheet has a place in its half's pile, and the shader draws the upper one on top
  wherever two come within a fraction of a millimetre** (`stack_layer` in `paper.gdshader`,
  `STACK_*` in `pdf_book.gd`: block page 1, settling leaf 1.5, loose leaves 2 upward with the top
  one highest, the page being turned above them all; covers 0). By the spine every sheet comes
  down to the same line, and no amount of per-case geometry kept them in order there: the
  turning page's widened hinge, the gutter dive and a tilt moving the fan each let the lower
  sheet through (the player: "still happening near the spine as I tilt the book down"). Each
  sheet is drawn moved towards the eye by its place x `STACK_STEP` (0.5 mm ACROSS the paper:
  along the eye ray that is divided by the view's cosine, `STACK_GRAZE` capping it, because at a
  grazing look into the gutter 0.8 mm across was several mm along the ray and a flat nudge lost),
  from the side its half faces up — "up" from the BLOCK's bend (`stack_own`/`stack_far`), never
  the sheet's own, or a page taken off a fan 44° up disagreed with the leaf under it about which
  side the eye was on; AWAY from the eye seen from underneath, nothing edge-on. A 20x boost at
  the binding was tried and drew pages over the block's edges in a side view: the nudge must stay
  below the gap to anything really in front, so the binding has to be right in GEOMETRY: Only `POSITION` moves: lighting, the bend and every CPU
  mirror of it are untouched, and depth is still written by the rasteriser (no early-z loss).
  **`POSITION` must be written on every path**: Godot draws nothing for a vertex of a shader
  that writes it elsewhere, and the covers (place 0) vanished while it was inside an `if`.
  The geometry still has to be right to within that margin; this only decides near-ties.
- **The binding, in geometry** (found with `book_flop_probe --solid --pages=200`: flat
  colour pages far apart, so a page where another should be is plain, and a thick block):
  - **Every sheet of a half leaves the binding on its BLOCK's bend** and peels off it over
    `BIND_SPREAD` (2 cm; `BookFlop.bound`, the shader mirrors it): there they are ordered by
    height alone, which is the pile's order. On their own bends a page and the leaf under it, a
    centimetre off the book's middle on a thick block, swung through each other by millimetres
    (every bend pivots on the middle).
  - **Columns are gathered toward the spine** (`spine_density`: 0.75 at rest, 0.5 on the turning
    page; UV moves with the vertex). A loose leaf's 12 even columns (1.4 cm apart) drew the
    binding's hinge, the gutter dive and the blend as one or two straight chords, up to ~3 mm off
    the curve the CPU mirrors compute and off the turning page's 32 columns: the leaf came up
    through the page in a band along the spine as a turn began (measured by lowering the leaves
    3 mm: the band went). No CPU mirror changes; the shape is the same function of u.
  - **A turning page dives into the gutter by the block it lies on**: its own block's while on
    its own half (following its height as it comes down), the far block's as it falls over
    (`_push_ride`). Kept from the half it left, a page falling over from a thick half plunged its
    spine strip 9.6 mm into a far valley 0.2 mm deep: 15 mm through the leaves there.
  - **On a page on its hinge the dive goes on AFTER the hinge** (`hinged_dive` in the shader,
    `after_lift` in `BookFlop.bend_over`): turned with it, a page falling over swung its 9 mm
    dive out sideways and landed it 3.6 mm from the spine, under the page it came down on.
  - The oracles carry the shader's arc-length shift (half the dive, toward the spine) and skip
    points within 3% of the page of the binding's pivot, where "above" has no meaning (a
    millimetre is a radian there); `fan_lid/thick` turns a 400-page book by hand.
  `book_flop_probe --only=spine [--nostack]` films it close up (the tilt, S1-S2, is the only
  part where the two legs' frames line up: the turns are tweens on real time).

- **A page on its hinge turns its rest shape with it as `cos(flop_lift)`** (`rest_turn` in
  `paper.gdshader`, and in both CPU mirrors: `_ride_clearance` and the suite's
  `_leaf_point_world(..., true)`). A page let go held up FALLS over (lift -> PI), and with its rest
  shape applied unturned before the hinge it lay on the far page bowing DOWN into it while that
  page bows up: 5.8-5.9 mm through on every fall-over landing, thin book and thick, flat on a
  table and held, until the turn finished and it popped on top (the player's "clips through as
  it lands" with the mouse). A sheet bows up off whatever it lies on, so: itself on its own
  half, none standing upright, back up once on the far half. `release/` never saw it because
  `_against_far` compared a page with no rest shape to a flat far page; it now puts the rest
  shape on BOTH, and a fall-over landing is -0.6 mm (on top).

- **A mid-turn refresh must not re-lay the spread.** `_spawn_leaf` puts the page BEYOND the leaf
  on the block's top sheet under it; `_update_spread_textures` lays the plain spread, whose page
  on that side IS the page on the leaf. Anything refreshing mid-turn put the page being turned
  back underneath it, and it flashed up as the next page until the turn finished — constantly
  for a fast reader, because `_drain_uploads` refreshes every frame it lands a page.
  `_relay_turning_leaf()` puts back what belongs under a turning page, and lets the leaf pick up
  a page that was still rendering when it lifted (it wore the placeholder for the whole turn).
- **At either END the leaf is a cover.** Turning the last page forward or the first page back
  left a blank white sheet in the book for the length of the turn: only the two turns that start
  from a SHUT book (open the cover, close the back) lifted the cover mesh with the leaf. The two
  from an open spread left the cover and its one-leaf block behind, and the block showed as a
  bare page. `_leaf_plan` now marks them with `hide` and `hide_block`. `ends/` checks each end
  turn leaves exactly the surfaces its REVERSE turn does — an oracle that names the stray.
- **A page let go finishes the way it was being turned** (`SETTLE_FALLS_OVER_ABOVE`, 5°). On
  release `_settle_leaf` used to roll the fold closed AND wind the lift down to 0 alongside it —
  harmless while a page past the spine had already given its lift to the roll. Once a held page
  kept its lift, the two fought: the hinge swung it back toward its own side while the roll
  carried it over, and it slid **24 mm under** the page it should land on, only popping on top as
  the turn ended (Quest, 2026-09-20). Now a page released with any real lift **falls over** —
  the lift carries on to π, the curl eases flat, and the leaf's z (its pivot, `flop_origin_z`) is
  brought onto the far page — and only a page with no lift left finishes by the roll. Even 22° of
  lift unwound by the roll dipped 2.6 mm at the end of a thick book, hence 5°, not 30°.
  `release/` checks every frame of the settle, on the thin suite book AND the 400-page one:
  never under the far page, and at the end lying on it, most of it over the far half. All three
  are needed — a page that never turned passes "never under" trivially, and a landing at the
  wrong height hides in a thin book whose blocks differ by 0.2 mm.
- **The loading placeholder says what it is.** It was a plain cream square, in a headset
  indistinguishable from a blank page. Now an hourglass and "Loading page", drawn ONCE per app
  into one shared `ImageTexture` with the engine's fallback font and the project's own icon font
  (no new asset or licence), updated **in place** so every surface already wearing it picks the
  drawing up and `_loading_texture` keeps its identity. Skipped under `--headless`, where the
  dummy renderer returns a blank image (and an updating SubViewport would hang the run).

### What a page TURN costs, and why it used to hitch

The flop above is the cheap part. The expensive thing a book does is produce page textures,
and until 2026-09-19 a turn did it on the main thread.

`_get_page_texture()` has always had two branches. A page with no PNG in `user://pdf_cache/`
goes to `WorkerThreadPool` and the caller gets `_loading_texture` until it lands. A page that
IS on disk looked free — no render needed — so it was read **inline**:
`Image.load_from_file()` plus `ImageTexture.create_from_image()`. That is 14 ms for a
1200×1600 page (11 ms decode, 3 ms upload), against an 11 ms frame at 90 Hz. A turn asks for
the two new pages, every raised fan leaf, and then prefetches a fifteen-page window
(`prefetch_pages` 6), and `_trim_texture_cache()` drops the pages behind as it goes — so the
window kept refilling off the disk.

The cache dir outlives the app, which is the trap: **the first read of a book was smooth and
every read after it hitched**, which is the opposite of what a cache is supposed to do.
Measured with `DevTools/perf/page_turn_probe` (windowed — `--headless` skips the upload and
shows only the decode), on pages smaller than a 150-DPI Letter page:

| a turn | desktop before | desktop after | **Quest 3** before | **Quest 3** after |
|---|---|---|---|---|
| reading straight through | 28–34 ms | 0.2–0.3 ms | 50–112 ms | 0.4–0.6 ms |
| the book reopened, nothing in RAM | 150–220 ms | 0.3 ms | 256–378 ms | 0.4–0.7 ms |
| pages already in RAM | 0.3 ms | 0.3 ms | 0.7 ms | 0.5 ms |

The headset was about twice as bad as the desktop — **4.9 dropped frames on an average
turn**, a third of a second to reopen a book. Measured on device, not scaled from the
desktop figures: a probe-only APK (`Quest page turn probe` preset, its own package
`com.xenu.retroxr.ptprobe`, so it never replaces the real app), the "before" leg built by
putting the inline read back and changing nothing else.

Both branches go to the pool now, and the disk branch decodes there instead of re-rendering.
What is left on the main thread is the upload alone, which cannot move: `_on_page_rendered`
parks the image in `_upload_queue` and `_drain_uploads()` spends a couple of them per frame
from `_process`, **nearest the open spread first** — a finished prefetch window is fifteen
images, and drained in arrival order the reader would watch the placeholder while pages they
cannot see went up ahead of it. Prioritised, the spread is up in **1 frame** on desktop and
**3** on a Quest after a cold start; the rest of the window fills in behind it, invisibly.

**The cap is per-platform, and the Quest figure is the reason.** An upload is 3 ms on desktop
but **6–7.5 ms on a Quest 3**, against an 11.1 ms frame — two in one frame drops it outright,
which would have moved the stutter rather than removed it. `UPLOADS_PER_FRAME_DESKTOP` 2,
`UPLOADS_PER_FRAME_QUEST` 1 (`QualityManager.is_desktop()`, the same split as the mesh
densities). A draining frame then measures **7.5 ms on device** — under budget, but only just,
and two pages enter the window per turn so two frames carry it. **The remaining lever is
pixels, not scheduling**: the upload scales with them, and a book of 3000×3000 scans is ~4.7×
the page measured here. Addressed 2026-09-30, by the two paragraphs on page size and
ETC2 further up (`MAX_PAGE_PX`, `compress_pages`).

A page therefore stays in `_pending_renders` until its texture actually exists, not until its
worker finishes. That is deliberate: it keeps `_pending_renders.is_empty()` meaning
"everything asked for is in `_texture_cache`", which is what every suite's `_drain_renders`
waits on.

The cost that remains is real but off the frame: decoding is ~11 ms of worker time per page on
desktop and ~17.6 ms on a Quest, so a book of big scans spends proportionally more of the pool.

Re-measure with `DevTools/perf/page_turn_probe`, windowed on desktop. On device it needs the
probe-only export (`run/main_scene.pageturnprobe`); the run recipe is in `quest-device.md`,
and the probe carries a 900 s give-up timer because nothing on a headset would close it.

### The pick-up outline bends with the book

`PickableHighlight` draws its outline from a flat, smoothed **copy** of each source mesh, kept
on the source node's transform. The bend exists only in the page shaders, so the outline
stayed where the flat book would be — an empty rectangle floating in the air — while the book
drooped away under it.

- The book's highlight has `bends_with_parent = true` (`pdf_book.tscn`), which swaps in
  `outline*_bent.gdshader`: the same four shaders with `outline_flop()`
  (`outline_flop.gdshaderinc`, which calls the very same `paper_flop`) run on the vertex before
  the hull is inflated.
- **The four outline shaders are not touched, and not restructured.** Their headers record what
  changing their *shape* has done to a Quest's GPU (VRS + stencil, a constant-folded fragment
  output). Every other object keeps byte-for-byte the shader it had; only the book gets copies,
  **generated** by `Tools/gen/gen_bent_outline_shaders.py` with the additions between two marker
  lines. A copy of a fragile file drifts, so the suite strips the marked lines back out and
  compares each copy with its original to the character — edit an `outline*.gdshader`, rerun
  the tool, or CI goes red. **The copies are untested on a Quest**: filmed on desktop in both
  variants (`book_flop_probe --outline`, and `--hull` for the depth-carved hull a foveated
  session draws).
- The highlight shares ONE material across all of an object's overlays, and each overlay hangs
  by its own side's bend, so the numbers are **per-instance uniforms** (`flop_own`,
  `flop_frame`, `flop_page`), set through `PickableHighlight.set_source_param()`. It *keeps*
  them as well as forwarding them, because overlays are rebuilt from scratch when the meshes
  change and a rebuilt one would come back flat. `_push_flop` sends `flop_own` with the rest;
  `_refresh_flop` sends where each mesh sits (a cover turned 180°, a block scaled on Z).
- The rigid binding's overlay is given nothing (all-zero = no bend) and follows the sag because
  it follows its node. Page sheets, the turning leaf and the fan are `outline_exclude`.

### What a pointer meets: the book as drawn, no padding

The body box, the `PointerArea` box and the two page zones' boxes are fitted to the book AS
DRAWN in each state (`_drawn_z_span()`; x/y the visible outline): the desktop resolver walks
the body (layer 3) as well as the pointer layer, the XR laser only the latter. Each used to
stand out past the book — the `PointerArea` 2 cm past every edge, the body padded to a 4 cm
floor (`MIN_COLLISION_DEPTH`, "keeps thin books stable"; a 2.2 mm book dropped flat, edge-first
and tilted from up to 1.5 m lands and sleeps on the floor without it), and each page zone 3.5 cm
off both faces because its shape was sized from `reach`, which is the POKE TIP's volume and is
checked analytically, not through the shape. A zone's box now runs from 1 mm under its page to
`PAGE_GRAB_LIFT` (1 mm) over the TOP of the book: it must still be the first thing the laser
meets on its page, and on the thinner half of an open book the other half's block — and the
`PointerArea` with it — stands higher. Mid-book turns refit through `_update_stack_thickness`.
`book_tests` rays just past each edge and just over/under each face, in all three states.
Collision does not follow the flop bend.

### A finger on a page has no laser

The trigger that pinches a page (the fingertip in a `PageGrab` zone) is also the hand's laser
press, and the VR laser sees no Area3D: the zones, the `PointerArea` and the book's pick-up
body (layer 3) are all invisible to it, so it went straight through the book and pressed what
stood behind. Reported 2026-12-10: taking a page of a book lying on a sofa sat the player down
on the cushion (`SeatTrigger`'s `LaserBody`). `PageGrab` now ENGAGES every hand whose tip is
in the zone or that has the page latched (`PokeTip.engage`, the rule every fingertip control
follows: control-poke.md), and the laser of an engaged hand is off; the tip leaving, the
trigger letting go, the zone switched off or freed gives it back (`book_tests laser/`). A
headset run OWED. **The laser goes off over the WHOLE half, not only the band a page is taken by**
(`PageGrab.laser_off`, 2026-12-30: gutter to 3 cm past the edges, 8 cm over the paper; reported as
pointers in the way of a turn), while `reach` alone still decides what takes a page. The desktop resolver walks areas and bodies nearest first, so it never had this.

### A page dragged with a pointer

The desktop reticle and the VR laser latch a page with PRESSED and used to move it on MOVED —
and a pointer only reports a position while its ray is on something that takes pointer events.
The grab zone covers the outer 65 % of a page (so the laser can still pick the book up by the
rest), so across the inner strip, the gutter and the far page's inner strip the ray was on the
book's pick-up body, which does not: **the page stood still across the whole middle of the
book**. Now `PageGrab` keeps the latching pointer and, every frame, asks the book where its
ray puts the hand (`drag_point` → `_page_drag_point`): the ray meets the plane of the pages,
and the height is an arch over the gutter (`POINTER_LIFT_EDGE` → `POINTER_LIFT_GUTTER`),
because a ray has no height of its own and a page dragged flat across the book rolls tight
where a hand would lift it over. Worked out on the flat book and taken through the leaf's
bend, so the fold solver sees exactly that point. Both pointers cast along a child
`RayCast3D` named `RayCast`.

Related: turn progress (`_grip_travel`) is measured on the **flat** book (`_hand_across`), not
in the leaf's tilted frame — over the gutter the leaf is up on its hinge, the hand is
foreshortened across it, and the turn read 0.42 and stalled for the width of the gutter.

### Thick books

Everything above was built and filmed on a 24–28 page booklet, a 1.2 mm block, where a
surface's height off the neutral plane is nothing. A 400-page book is a 2 cm block: opened in
the middle its top page and its cover sit **5–6 mm either side** of the plane the bend is
written about, and the turning leaf hinges from 5 mm up (`pivot_z`). Checked, not assumed
(`thick/` in the suite, `book_flop_probe --pages=400`, front and back):

- It droops 14° where the booklet droops 50° (stiffness is linear in leaf count), and the
  two-hand sag is 6 mm rather than 25.
- **The invariant:** the binding turns over an arc `HINGE_LEN` long, so its radius is
  `HINGE_LEN / |gutter angle|`; a surface `z` off the plane on the inside of that turn is on
  radius `R − z`. If the block's half-thickness plus its cover reached `R`, the inside of the
  block would fold through itself. Under 2500 ticks of 60 m/s² shaking the tightest radius is
  15.2 mm against 6.5 mm of block and cover. Thick books are safe *because* they are stiff; if
  `HINGE_W2_PER_LEAF` is ever lowered, this is the case that goes red.
- The fan and the spread take their pages from the middle of the book (leaf 99: pages 200 /
  206 on the right, 199 on the left), and the gripped paper still lands 0.0 mm from the hand.
- CBZ pages must be named so they SORT (`page_%04d`): at 400 pages `page_100` sorts before
  `page_11`.
- Not like a real book: turned over, only `FAN_LEAVES` (3, or 2 on Quest) loose leaves fall
  out of a thick book, where hundreds would. The cap is for cost.

### Look at the BACK of the book

Every view of a book in normal use is of its pages, and two bugs lived on the side nobody
films. `book_flop_probe --only=back` goes round: from underneath a hanging book while pages
turn above, from behind one held up to read, from above one turned over. `--hide=covers|
blocks|tops|fan` takes a family of surfaces out of the picture, which is how to find out what
a patch of white actually *is* — reasoning about it got nowhere; hiding the blocks took one
run.

- **A white band down the fore edge of both covers, in every open pose.** The block takes the
  sheet's fore-edge droop (`REST_DROOP`, 1.5 mm) and the covers were left flat a millimetre
  under it, so over the outer fifth of each half the block's cream underside hung *through*
  its cover. Older than the flop work; invisible from the front. The covers now sag exactly
  as far as the block on them (`_set_cover_droop`, from `_update_gutter_depth`, and zeroed by
  `_set_spine_closed` because a shut book's block does not droop). The rest shape is applied
  along the **book's** +Z (`flop_z_sign`), not the mesh's: a cover turned 180° about Y would
  otherwise sag *up into* its block.
- **One whole side flashes white for a single frame as a page turn lands.** The project runs
  with **physics interpolation on**: a child's transform set from `_process` is eased in over a
  tick, while a shader uniform lands at once. When a turn finishes the blocks change their Z
  scale, and the block shader is told that scale (`z_scale`) to take the bend out through it
  and back. For one frame the shader divided by the new scale and the node applied the old
  one; the error grows with distance from the gutter, so on a drooping book the block splayed
  out from the binding through its cover (or, on the other block, through the page on top).
  `_snap_layout()` calls `reset_physics_interpolation()` on the book's children after every
  layout change — **not** on the book itself, which would snap a held book to its hand.
  **No headless suite can see this one**: it is a render-order fault. The back-view film is
  its only check.

### Covers are printed inside

A cover's inner face carries the page printed on it (`_update_cover_texture` →
`_apply_back_texture`, pages 1 and `count − 2`, both kept out of the cache trim). The sheet
shader's back face otherwise defaults to blank **white**, which a rigid book always hid behind
its block; a book that hangs, fans and is turned over shows its covers from angles it never did.

### Cosmetic and local

Flop changes no collision shape and no `PointerArea`, and puts nothing on the wire — each
peer hangs its own copy from the held pose it is already sent, for the same reason the fold
is never streamed (`_animate_page_step`'s comment). The only thing saved is the `hardback`
choice; the angles themselves never are, and a restored book starts flat. What the pages meet
is each peer's own too: its own rays in its own room, and only its own fingertips (a peer's
hand pushing the page another peer is holding is not seen by the holder).

### EPUB and Kavita (2026-12-05)

**EPUB** (`Scripts/Data/epub/`): `EpubPackage` reads the container, package and spine
straight from the ZIP; `xhtml_to_bbcode.gd` turns a chapter into the BBCode subset a
`RichTextLabel` draws (a hand-rolled tokenizer, not `XMLParser`, so one bad tag does not
blank a chapter); `TextPageRenderer` lays a chapter out once at page width and draws a page
through its own `SubViewport` (`UPDATE_ONCE`, read back once). A chapter that is only
pictures (an `<img>` or an SVG `<image>`) is a page per picture; a book mostly of pictures
takes their shape. Headings are sized from the body size the renderer sets (`body_px`);
named entities are HTML's Latin-1 set and common punctuation, decoded in one pass.
**Pages go through the page cache like a PDF's** (`_render_epub_page`): pictures decode on
the pool, text is drawn on the main thread and saved/compressed on the pool, and the cache
name carries the file's time and `EpubPageProvider.LAYOUT_VERSION` (bump it when the
converter or the page layout changes). Laying out every chapter at open is still main-thread
work, a chapter a frame. `epub_tests`.

**Kavita** (`Scripts/Data/kavita/`, the Books tab's `KavitaBrowser`, OPTIONS > Connectors > Kavita):
`KavitaClient` sends the Auth Key as `x-api-key` (0.8.9+); an older server refuses it and
the key is exchanged for a JWT at `/api/Plugin/authenticate`. OPTIONS > Connectors > Kavita can also **sign in
with a username and password** (`KavitaClient.sign_in`, `/api/Account/login`): sent once, the
answer's `apiKey` is saved as the Auth Key and the password is written nowhere (the field is
cleared on the press; a refusal is never retried, as Kavita locks an account after a few). **A JWT runs out: a 401 on
the token is a new exchange**, and only a 401/403 from the exchange is remembered as a
refused key. Redirects are never followed (they would carry the key). A comic or PDF
streams (`kavita://chapter/<id>?rev=<...>`, `KavitaPages`): its page cache is named from the
server, the chapter and its revision (`KavitaPages.cache_key`), never the chapter id alone,
which is only unique on its server. A download (an `Activity` job) keeps a copy under
OPTIONS > Connectors > Kavita's budget (`KavitaCache`, least recently used first, never a book open in
the room; the Books tab's covers, `covers/` in the same folder, count against it and go
FIRST, oldest first: they were neither counted nor removed, 245 MB on one library, 2026-12-06); a CBR/CB7/CBT is saved as a CBZ of Kavita's page images, and a page in a format
Godot cannot decode (GIF, AVIF) is left out and counted, not a failed download. A Manga
library or a right-to-left reading profile spawns the book right to left. `kavita_tests`
(fake servers); `DevTools/net/kavita_live_probe` runs the client against a real server
(`KAVITA_URL`, `KAVITA_KEY`). A real EPUB from Kavita, a headset and a Quest are OWED.

**Komga** (2026-12-08; `Scripts/Data/komga/`, the Books tab's `KomgaBrowser`, OPTIONS > Connectors > Komga,
`komga_config.json`): a second server on the same browser. **`MediaBrowser`** (`Scripts/UI/spawn_menu/`)
holds everything that is not a server call (tiles, rows, filter, the download queue, delete,
`open_book_paths`) and `KavitaBrowser` / `KomgaBrowser` fill in the hooks (`_make_config`, `_make_art`,
`_download`, `_stream_path`, `_open_library/_open_series`, `_describe_error`). **Ids are Variant (Kavita
int, Komga string): compare them with `MediaBrowser._same`**, never `==`. Auth is `X-API-Key` (header
only: covers and pages carry no key in the URL), or username + password once (`KomgaClient.sign_in`:
Basic auth makes an API key, `POST /api/v2/users/me/api-keys`; only the key is kept). Pages stream as
`komga://book/<id>?rev=<...>` (`KomgaPages`, `RemotePages` picks the reader for a path; `PDFBook`
`_Format.REMOTE`): page numbers are 1-based, **a page is asked for with `Accept: image/jpeg, image/png,
image/webp`** (Komga renders a PDF's pages as images only then), and **a page's width/height are null
until the library analyses dimensions, so page 1 is measured and handed to the first `fetch_page(0)`**.
**Komga serves pages only for a book it has ANALYSED (media status READY)**: the others get no row and the
series page says how many and what to do. The revision is `sizeBytes:fileLastModified`, **never
`lastModified`, which a rescan rewrites on every book** (it would make every download a new, unseen copy).
A CBZ streams and may be kept; a RAR/CB7 comic streams but is not downloadable (there is no packer for
Komga's pages); an EPUB downloads only. A book the player DOWNLOADS goes into the library's books folder
(`Komga - Name [id rev].cbz`, `MediaBrowser._book_path`; no budget touches it); `user://komga_cache/<md5(url+key)>/` keeps its
covers and the copies an earlier build downloaded, listed apart on the Storage page and counted by the same LRU
(`KavitaCache`, root as a parameter). `komga_tests`
(fake server, mutation-tested), `DevTools/net/komga_live_probe` against a real server (`KOMGA_URL`,
`KOMGA_KEY`; `KOMGA_USER`/`KOMGA_PASS` add the sign-in leg). OWED: the in-room browser with a real server,
the password sign-in on a real server, a Komga EPUB, a headset, a Quest and a netplay session (a peer streams
the same `komga://` path from its own server if configured identically).

### Not done

- Bending **along** the spine axis (a magazine held by its bottom edge folding over at the
  top). Paper cannot bend two ways at once, so this needs a stiffness coupling, not a second
  independent bend.
- A book LYING over a table edge does not droop — not held means supported, and the tick is
  off. Held at the edge it does (What the pages meet); lying there would need the tick armed
  for an unheld book that overhangs, and a settled pose that is not flat.
- Pages meet the room and fingertips only where they are tested: two rows (the page's edges)
  and four columns. A narrow thing between the rows (a pen under the middle of a page) is not
  met, and the turning page and its flights meet nothing (the hand has them).

## Testing

- `Tests/book_flop_tests` — the sim with a fixed `dt` (signs and orderings, not tuned
  magnitudes), the CPU/GPU bend staying one function (`FLOP_HINGE_LEN` is pinned against
  `BookFlop.HINGE_LEN`; `unbend(bend(p)) = p`; arc length conserved), and the wiring on a
  real book built from a CBZ. The suite's book is frozen and unheld, so it steps
  `book._flop` and calls `_push_flop` itself — the same code the tick runs. Two traps met
  while writing it: **a suite whose script does not parse HANGS** (the scene loads bare, so
  the watchdog inside the script never starts — run new cases under `timeout`), and asking
  `_get_page_texture()` for a page a worker is still rendering races it (the PNG can be on
  disk before the main thread adopts the texture, and a second one is loaded from the file):
  `_drain_renders` first.
- `DevTools/perf/book_flop_bench` — the CPU cost table above.
- `DevTools/vr/book_flop_probe` — **windowed**, poses one book through nineteen segments (one
  hand, two hands sagging, pages turned on a hanging book through the real
  begin/move/end grab calls, a hand pulling a page over / up / out / away with a RED dot on
  the hand and a GREEN one on the gripped paper and the gap printed per leg, soft cover,
  hardback, shut, put down; `--only=follow` runs just the page-following leg; `--only=table`
  holds it over a real table, at its edge, under a fingertip and turned over onto it, with
  `--nocontact` the control that goes through) and writes
  frames; `python Tools/book_flop_video.py <dir>` makes the mp4 and a contact sheet. This,
  and the headset, are the only judges of how it looks and feels.
- `DevTools/vr/page_grab_probe` — the fold-direction oracle; needs a real PDF.
