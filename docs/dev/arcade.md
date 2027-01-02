# §2z-arc — The arcade cabinet, its JAMMA board and the video geometry

## One system, many cores (2026-10-18)

Five systemids used to be named "Arcade (various)" in the Cores view — `mame`, `fbneo`,
`hbmame`, `daphne`, `dice` — while the room had ONE arcade machine. The tile followed the
EMULATOR, so the same `kof98.zip` could sit under two tiles, the names were identical and a
library was split by a choice the player never makes (they think "Street Fighter II", not
"a FinalBurn set"). The repo's own idiom is the other way round — the tile is the MACHINE and
cores are alternatives (gambatte/mGBA under `gb`; flycast serving `naomi` / `atomiswave` as
`secondary_systemids`) — and so is ES-DE's, whose arcade folders (`arcade mame fbneo fba cps*
model2/3 stv naomi* atomiswave …`) all carry `<platform>arcade</platform>` and each offer the
cores as a list (`neogeo` is the one platform of its own: FinalBurn Neo, **Geolith**, MAME).

Now: **`arcade`** is the one system for every MAME, HBMAME, FinalBurn Neo and FB Alpha core
(`SystemIds.MERGED` reads `mame` / `fbneo` / `hbmame` as it, wherever an old id still turns
up; `FOLDER_ALIASES["arcade"]` reads ES-DE's folders — `mame fbneo fba hbmame cps* model2 model3
stv mame-*` — and **never renames one**: `roms/mame/` holds the player's ROMs). `neogeo`
(Geolith + FinalBurn Neo as a secondary), `naomi`, `naomi2`, `atomiswave`, **`daphne`
("Arcade (Daphne)") and `dice` ("Arcade (DICE)")** stay systems of their own: the test is whether a
family has a core of its own, a BIOS / media of its own, or a different physical machine —
otherwise it is a folder alias of `arcade`. The names come from `CoreInfoDatabase.SYSTEM_LABELS`.
Every one of these was a cabinet in real life (Neo Geo AES, the home console, is why `neogeo`
is separate: MVS = cabinet with a cartridge bay, AES = console, same zips), so what changes between
families is the BAY (JAMMA today; JVS, MVS) and a cabinet scene, never a systemid.

- **Which emulator plays a set is the core's choice**, recommended `mame` (desktop) /
  `mame2003_plus` (Quest) — `CoreRecommendations["arcade"]`; FinalBurn Neo is picked by netplay
  (`NetplayCores`) because it is the one core vetted for rollback. A romset is built for ONE
  emulator version: a set a core refuses is the "This core refused the game" path below.
- **Saves are per CORE** (`SramPaths.PER_CORE_SYSTEMS` has `arcade`): MAME's and FinalBurn Neo's
  NVRAM / EEPROM layouts differ, and keyed by the system two cores would share one file.
- **Known limit — RomM.** A server's `arcade`, `mame`, `fbneo`, `cps2`… platforms all map to
  `arcade`, and `RommPlatforms.collapse_by_systemid` keeps the BIGGEST library and reports the
  rest as not shown (fixed by a `platform_overrides` entry), as it already did for the nine slugs
  that filed under `mame`. The sync is one `platform_id` and one index per systemid
  (`RommCatalog.sync_platform`), so merging several platforms is a catalogue change, not a
  mapping one. OWED.
- `mess2015` / `ume2015` (systemid `mame` in libretro's database, "Multi (various)") and the
  Neo-Geo-only builds `fbneo_neogeo` / `fbalpha2012_neogeo` followed their `.info` into `arcade`;
  none of them has been moved to a better tile.

Issue XargonWan/RetroXR#1. `mame` and `fbneo` (now both `arcade`, see below) used to be data only: a generic box, a
generic pad and a ROM spawned as an anonymous cartridge slab. They now play in a
**Morphing Arcade Cabinet**, and a ROM is drawn as a **JAMMA board**.

## What a cabinet is, in code

A real cabinet is a monitor, a control panel, a coin mechanism and a JAMMA harness; the
board is the computer. Modelling that literally means video and input flowing from a
"remote" machine to the cabinet, which is far bigger than the base concept, so **in code
the cabinet is the `RetroSystem` and the board is its media**, the way a handheld is its
own machine and a cartridge its media. For the player it is the same: pull the board and it
powers off (the existing cartridge-deck behaviour), a coin is a credit. The registry id
`arcade_cabinet_generic` is persisted in saved rooms and on the netplay wire (`ArcadeProfiles.CABINET_MODEL_ID`):
it is final. "Board = machine" stays open as an evolution and breaks nothing saved.

The cabinet draws its own body (`brings_own_body`), has its own screen and no video-out
lead (`_OWN_AV_LEAD` in `spawn_catalog.gd`). **Spawned, it is handed to the hand that asked for it, like any machine, and the
player stands it where they want it** (`spawns_on_floor()` is false; it used to be set on the floor a stride away, and the
hook stays for a model that wants it). It is NOT locked: it is carried by **holding the grab on it for one second** (`HoldToGrab`:
a ring fills, around the crosshair on desktop and at the hand in VR; an object opts in by answering `grab_hold_seconds()`, so a stray
squeeze or click never carries a 1.8 m box off; a spawn hands it over directly, no ring). While it is in a hand it is **see-through**
(`GeometryInstance3D.transparency`, dithered per instance: no sorting or blending of a huge surface, no material to swap) so the room
behind it can be seen, **not solid** (the held layer and no mask, for the cabinet and the bay, guns and plugs that ride with it; every loose pickable's mask
has that layer taken out, `HeldObjectPhysics`). On release the cabinet inherits the hand’s velocity and spin. Gravity and contacts act on its low center of mass. Origin on the floor at the centre of the base, front toward +Z,
0.66 x 1.80 x 0.87 m.

## The module contract (`ArcadeProfiles.CONTRACT_VERSION` = 1)

`RetroSystemModelArcadeCabinet` owns nothing specific to one cabinet. It collects every
`ArcadeModule` in its scene **by type** (never a node name) and each says what it is.
**Additive only**: a kind or a field may be added, never renamed; a cabinet missing an
optional module is valid. A module finds ITS OWN parts by name inside its own subtree.

| kind | script | parts it finds | what it does |
|---|---|---|---|
| `screen` | `ArcadeScreenModule` | `CabinetScreen` (quad) | paints the core's picture, fitted to the glass by the bridge's geometry (below) |
| `stick_buttons` | `ArcadeControlModule` | `Btn1`..`Btn6`, `Start` (caps), `StickPivot`, `PanelGrip` | one player's panel as ONE controller: the caps sink and the stick leans with the input. A headset's hands work the controls too (`ArcadePanelHands`, "Hands on the panel" below) |
| `coin` | `ArcadeCoinModule` | `CoinSlot` (ArcadeCoinSlot), `CoinReturn`, `ReturnCup` | a token pinched at a hand's fingertip is pushed into the slot, or a click flies one in from the view's corner; it slides in edge-on with a scrape, lands in the box with a clunk, and ONLY THEN says `coin_inserted(player)`; a coin given back (`return_coin`) says `coin_returned(player)` (a model cabinet takes it out of its cash box) and drops into `ReturnCup`, where it lies as an `ArcadeToken` to pick up |
| `bay` | `ArcadeBayModule` | `DoorPivot`, `DoorGrab` (VRHinge), `CartSeat`, `JammaSocket`, `PowerSwitch` | the lower door gates the cartridge slot; the door angle is the saved `lid_angle` |
| `sockets` | `ArcadeSocketModule` | `PortSeat1..N` | the front controller / light-gun sockets: places the system's own port zones |

`ArcadeProfiles` (`Scripts/Data/systems/arcade_profiles.gd`) is the data: `BAY_KINDS`
(`jamma` -> `arcade`), which joypad bit is which, the coin pulse length. A mod adds
a bay kind with `ModApi.register_arcade_bay_kind` (namespaced id, `romsets` as the shipped rows', withdrawn
with the mod: `ArcadeProfiles.drop_mod`).

**Adding a cabinet.** Cheapest first: (1) **a scene only** (1P, 4P, cocktail, tate) from the
same modules, as a registry row (or a mod's `register_model` / `override_model`); (2) a new
module kind (trackball, wheel + pedals, seat, card reader); (3) a data row; (4) a new bay
host (a Neo Geo MVS, JVS boards), which should reuse the repo's "unit in a bay" machinery
(`ExpansionCatalog` hosts, `expansion.gd`) rather than invent a second one.

The scene is **baked** by `DevTools/gen/gen_arcade_cabinet.gd` (and the board by
`gen_arcade_board.gd`, helpers in `arcade_gen_util.gd`); re-run it to change the geometry:

    "$godot" --headless --path RetroXR --script res://DevTools/gen/gen_arcade_cabinet.gd

Run `--editor --quit` first when you add a `class_name`: `--script` mode reads the class cache.
The materials go on the MESH, not as `material_override`, so a later surface override (a
board's sticker) is not shadowed. It is low detail on purpose: an example to be consolidated
by hand. No arcade model existed in the sources the project already uses (the only cabinet
found, Kenney's CC0 Mini Arcade in RetroQUEST, is a single toy mesh with no door or screen
to separate), so it is procedural; a GLB that keeps the module nodes replaces it.

## The JAMMA board

JAMMA (1985) is the cabinet wiring standard: a **56-contact edge connector**, 28 a side at
3.96 mm (about 111 mm of comb), into the harness's female connector. A board is therefore a
flat PCB with a gold comb on one short edge, chips and connectors on top, and no shell.
`Scenes/Objects/media/arcade_board.tscn` is one that stands for all of them (real boards
were every shape): 200 x 300 x 35 mm, `CART_SIZES["arcade"]`, cartridge frame
(connector on -Y, label on +Z), a `Label` sticker UV-mapped 0..1 that `CartridgeLabel` paints.
The label shows whatever the existing path gives (art in `<roms>/<systemid>/media/label/`,
else the printed title). **No new scraping.** Per-game boards are a later evaluation. (The cabinet itself wears the game's art, see "The game's art on the cabinet" below.)

The board stands in the socket facing the front; the slot is gated by the door and keyed by
`systemid`, like any cartridge ("JAMMA" is the contract for future bays, not a connector
type). The ROM is the `.zip` romset the core reads as-is (`RomCompat`): it is never unpacked.

## Input

**A player's panel is ONE controller you attach to** (`ArcadePanelGrip`, an Area3D over the stick and buttons): aiming
at the panel lights the WHOLE of it, player 1's or player 2's, whichever you aim at, as aiming at a controller lights the
controller; a press (a desktop click, the laser's trigger, a squeeze with a hand over it in VR) attaches you to it, as to a
pad you do not pick up, and another press lets go. Attaching to one panel lets go of the other (one controller plays one
player), and switching the machine off lets go. While attached, your OWN controller drives that player: the VR controllers
through the per-system `ControllerBindings`, the selected physical pad merged in, and the keyboard behind `ScrollLockCapture`
(`ArcadeInput` is an adapted copy of `HandheldInput`'s forwarding, which assumes the machine is in the hand); WASD and the
thumbsticks stop moving the player. The caps and the stick are pictures of what reached the core. That is how a keyboard or a
pad plays; a headset's HANDS can also work the controls themselves, no attaching first (2026-10-25, "Hands on the panel"). Everything leaves through `NetworkManager.netplay_route`, then `SetJoypadState`: bypassing it
breaks lockstep.

**A control's pointer shape is the CONTROL (2026-10-27).** The grip of a form with one thing to take hold of is the size of that thing, never of the console round it. After Burner II's stick had a box 0.32 m
across at its head (and a green plate that big): a laser aimed from the seat, or from behind it, at a coin slot 0.8 m in front met the box first, so nobody could put a coin in (`arcade_form_tests grip/`: from
behind the controls, at chest height, every slot and RETURN of a flight cockpit is the first thing a laser meets; it was 0 of 2 on both). Now a flight stick's grip is `STICK_GRIP_BOX` (0.10 x 0.24 x 0.10, its head
and grip), a racing cockpit's wheel is a RING (`ArcadePanelGrip.ring_radius`: twelve boxes along the rim, a hub and three spokes for the pointer, an annulus for the glow, the hole open to a laser as it is to the eye)
and the bars of a bike, a bicycle and a board's rail are a bar deep (`BARS_GRIP_DEPTH`, 9 cm, not 20). The caps and a deck's panel are on the panel's plane and stay as they were. A new form's grip follows the same
rule: measure the part, add a hand's margin, and aim at the coin slot from behind it.

**The pointer.** A ray stops at the nearest thing on the pointable layer, and the widgets share it with the
cabinet's `PointerArea`. One box over the whole cabinet therefore hid every door, button and coin slot
behind its front face (the desktop reticle selected the whole cabinet instead of the button). The
pointer boxes stand BEHIND everything that can be operated (`_build_pointer_shapes`: the lower block
behind the door's back face, the apron behind the sockets, the deck behind its back edge) and leave the bay
open, so a ray reaches the door's handle, the coin slot, a player's panel (as one thing), the power switch and the board's seat.
The door's `DoorGrab` rides the door (a child of the pivot), so an open door can still be taken hold of.
The door's `DoorGrab` covers only the HANDLE STRIP along its top edge: a box over the whole door made most
of the front a door, and aiming anywhere there worked the door instead of picking the cabinet up
(`DevTools/models/grab_map_probe` prints what a pointer aimed at each point would do). A slab behind the SHUT door
(`PointerDoor`, off while it is open) makes a ray at it find the cabinet, not the board behind it.
A hold-to-grab survives the aim wandering off for `HoldToGrab.AIM_GRACE` (0.35 s) while the control stays down.
**The options panel** stands to the cabinet's RIGHT at eye height (`options_panel_anchor`, a hook any tall machine
can use; the default is over the hardware's top, 2.5 m up for a cabinet), and the **System tab has a core
picker** (`CoreOptions2D.populate_cores`, a `VRDropdown`): the installed cores that serve the machine's system,
plus "Default" (the CORES panel's choice). The pick is the machine's own `core_name`, saved with the room;
changing it switches a running machine off first.
**Notices** (a refused game, an achievement) float in FRONT of the monitor, clear of the cabinet (`toast_anchor`
-> `RetroSystem.toast_anchor_world` -> `AchievementToast._place`): laid over a tilted monitor and a marquee a
toast is half inside the geometry. Any machine can name a spot the same way; the default is unchanged.
**The monitor** is built as on a real upright: the glass IS the cabinet's own slanted front edge (the side silhouette `PROFILE` runs from the control deck up to the marquee along it, so the pane lies ON that edge, never in front of it as a floating pane and frame), the tube sits `TUBE_DEPTH` (7 cm) behind the glass and the picture is painted on its face, and the whole monitor leans back about 27 degrees (`arcade_tests` pins all three: glass on the silhouette within 1 cm, picture more than 5 cm behind it, lean 20-35). The marquee overhangs only a little and is closed underneath (`MarqueeUnder`). Edit `DevTools/gen/gen_arcade_cabinet.gd` (`GLASS_A`, `GLASS_B`, `TUBE_DEPTH`) and re-bake; the `side` shot of the probe shows it. Notices hang PARALLEL to it (a `Transform3D` from `toast_anchor`, half a metre off the glass).
**Power** is the generic power button, seated inside the bay on the shelf beside the JAMMA socket (labelled
POWER): open the door, press it, and the machine starts
the board in the bay with the core of its system, as any machine does.

**A controller seated in a front socket owns its port**: the cabinet sends nothing for it, so
two writers never fight over one `SetJoypadState`. `port_count_is_fixed()` makes the
cabinet's own count (two) win over `SystemInfo.native_ports` (four).

**The coin is the only way to insert a credit.** The slot approach and slide are animated;
`coin_inserted(player)` keeps its existing timing and `ArcadeInput` holds SELECT for 0.1 s.
A model with `CashBoxLiftOff` also drops an `ArcadeToken` on acceptance. With no box seated,
it still drops at the normal deposit position inside the cabinet.
Refunds remove a banked token and keep the existing return-cup animation and pickup behavior.

**Three ways a credit went wrong (2026-11-17), each with a case that was broken and went red.**
- **A run that ends straight into the attract must still be ended.** `RetroSystem.attract_return`
  (nobody at the cabinet) switches off and attracts in one call, so `ArcadeInput._process` never saw
  "off" and `_run_base` kept the old run's value. The bridge's `GetFrameCount` runs on across starts
  (only an abandoned wrapper starts again), so the next game read as up on its first frame and its
  coin went into a board still booting. The attract branch now calls `_end_run(false)`: the run is
  over, the held coins stay held. `arcade_attract_tests coins/`.
- **A coin on the heels of another is held.** A coin into a game that is up went straight to
  `CoinPulse.insert()`, which only restarts the timer: two within 0.1 s were one long pulse, one
  credit, two coins banked. A straight coin now tells the escrow (`note_pulse`), and one that arrives
  inside that pulse and gap (`spacing()`) is held and let in by `next()` as any held coin is.
- **One push is one coin.** The slot takes a hand's token on either of two edges (the mouth's plane,
  the pointer box), and the box stands 17 mm out past the mouth. Which side the hand was on was not
  kept up during the 0.4 s refill, so a fingertip left in the slot was read afterwards against where
  it had been before the push: a second coin. `ArcadeCoinSlot.hand_step` now runs every frame,
  armed or not. `arcade_tests coin/`. A headset is still OWED.

### Loose cash-box coins (2026-11-16)

Coins stay dynamic: no carry freeze, per-tick transform copying, fixed spill angle or
automatic uprighting impulses. The beveled disc and corrected inertia remain. A balanced
coin may stand on its edge; gravity and contacts decide its resting pose.

`arcade_cash_physics.gd` lives on the box, independently of its cabinet. Held bodies are
intangible to ordinary objects, so a separate coin-only `AnimatableBody3D` supplies its
floor and four walls on layer 25 (`ArcadeCashTray`). Tokens include that layer in their
mask; held tokens have mask zero and can be taken out. Released boxes use their normal
20 mm outward collision shell. `HeldObjectPhysics` skips generic rider coupling for this
box: that query caps at eight and misses stacks.

**Fast hand motion needs contacts AND matching physics poses, and the BOX is never the
one slowed for them (2026-11-17).** `arcade_cash_physics.gd` only READS the box's pose:
the box is wherever its hand, ray or slot put it, at full speed, as any held thing is.
What may lag is the coin-only shell (`CashCoinCollider`), which nobody sees. Carried (a
hand, a ray), the shell follows the box: toward it at the speed its distance allows (eased
in over 30 ms when near, never faster than it can stop from, 3 m/s at most), its speed
changed by `MAX_CARRY_ACCEL` (8 m/s2) at most, and turned with a 30 ms critically damped
response capped at 12 rad/s, so a wall never crosses a coin between two steps; seated in a
snap zone it is eased the same way since 2026-12-08 (see "The shell eases into a seat too")
and is the box's own pose once it has arrived. It extends outward by its recent corner travel (four
times the step plus two coin thicknesses, at least 20 mm). There is no lid. CCD on coins
in a frozen box stalled their contact motion in this case; it is disabled there and
restored on spill or box release. The shell is top-level with `sync_to_physics` ON, so
its node is the solver's COMPLETED pose, a tick behind what it was sent: the pose the
coins' bodies are at. Abrupt stops can legitimately throw coins out of the open top.

- **Coins are drawn in the tray (`_draw_coins`).** Each coin inside the shell has its
  `Mesh` child (never its body) set, on the physics tick, to `box * shell^-1 * coin`: the
  place in the drawn tray that its body has in the shell. Drawn on their bodies they stood
  through the tray's floor and walls by the shell's lag (a tick at least: the "floor a
  whole physics tick ahead of the coins" of 2026-11-16; 66 mm at a 1.1 m/s carry). Nothing
  is done while shell and box coincide (seated at rest, held still). A coin that leaves
  the tray or is taken by a hand is drawn back onto its body over about 0.1 s. Sixty coins
  cost 55 us a tick on the desktop while the box moves and 0.5 us at rest (GDScript; a
  Quest figure is owed).
- **One rigid hand-off ends a carry (`_hand_off`).** Let go, or taken by a slot, the shell
  goes to the box at once and the coins in it go with it as one rigid thing, keeping their
  motion in the tray. It is the one place a coin's pose or velocity is written. Without it
  a box let go mid-swing left 19 of 60 coins where the shell had trailed, outside it.
- **Ask a coin's place in the tray through `tray_frame()`** (the tray as the shell has
  it), never through the drawn tray's transform: `watch()`, the suites and the probe do.
- **The shell is gentle because it can be (`MAX_CARRY_ACCEL`, 2026-11-17).** A seated box
  stays in its seat until the hand is some 10 cm out (the socket's hold, the grab driver's
  preview, as for every seated thing) and then catches the hand up at 2 to 6 m/s, faster
  than the hand. Eased by the 30 ms alone the shell went after it at 2 to 6 g, and an
  ORDINARY pull threw coins out of the tray (0 to 7 of 30) and against the cabinet. Held
  to 8 m/s2 it keeps all thirty through pulls of 0.8 s down to 0.15 s; 12 and 20 m/s2
  still lost one to four now and then. It plans to slow at 0.8 of that and takes no lead
  from the box's own speed, so it stays BEHIND the box, on the way the box came, and never
  runs past a box that stops (into a wall the box stopped short of). The price is distance:
  it trails by about v2 / 12.8 (8 cm at 1 m/s, 18 cm at 1.5 m/s) and arrives a few tenths
  of a second after a fast move ends. Translation can no longer throw a coin out; tipping
  the box still pours them. The turn is not limited this way (a tilt must pour at once).
- **A held box passes through the room, and so do the coins in it (2026-12-08).** The
  owner: "sometimes the coins fall through the wall of the box alot", while carrying a box
  or setting it down; asked what a held box's coins should do where the box passes through
  a table or a cabinet, "Coins stay in the box". While its box is held (in a hand, on a
  ray, seated in a cabinet that is itself carried, or still on its way into a seat) a coin
  in the tray is on `HELD_COIN_LAYER` (a layer no body's mask has: XRPickable, 19, where a
  hand's grab area finds it, and the tray's, by which the tray's coins meet each other)
  with the mask `HELD_COIN_MASK`, the tray's layer alone: it meets the shell and the other
  coins in the tray and nothing of the room. Over the rim (`RIM_CLEAR`, 4 mm) or out of the
  tray it has its own layer and mask again on that tick, so a poured coin lands on the
  table under it.
  - **What this replaced.** From 2026-11-17 the held coins met the room one-way (pushed by
    it, pushing nothing: the owner then, "the coins should have collision just like any
    other object") and whatever blocked one scraped it out through the tray's sheet at a
    rough 8 mm rule. A hand in a headset is stopped by nothing, so nearly every set-down
    dips the tray into the table top. `DevTools/models/arcade_cash_leak_probe`, before:
    `dip` (let go 1 to 6 cm into a table) lost 30 of 30 and 60 of 60, pushed up and out
    over the rim; `brush` (carried through a block as high as the tray's middle) lost 22 of
    30 and 56 of 60 through the wall. After: 0 on all fourteen legs at 30 and at 60 coins.
    The scrape rule, its settle limits and the look for a nearby slot's cabinet
    (`HOME_REACH`) are gone; a SEATED box's coins still do not meet their own cabinet
    (`_home`), whose collision stands within a millimetre or two of the box.
  - **Let go in a table, the box is lifted out onto it (`_let_go`).** On the box's
    `dropped`, before `HeldObjectPhysics`' escape looks: `HeldObjectPhysics.lift_out`, asked
    with the tray's whole bounds as one solid (its floor alone is a sheet, and the way out
    of a thick top is then as likely down), a support, upward, no further than the tray is
    tall. The coins come with it at the hold's end (`_hand_off`). Without it a box let go
    6 cm into a wide top was stepped 60 cm toward the player, still buried, and thrown out
    by the solver with its coins.
  - **A loose box that is PUT somewhere takes its coins (`_jump_coins`).** Its own walls
    hold them only while it moves as a body does. Moved more than 3 cm in a tick and more
    than twice what its speed accounts for (the escape's step out of world geometry, a
    fallen box brought back), its coins go with it as they lie.
  - **The shell eases into a seat too.** Until 2026-12-08 a seated shell was sent the box's
    own pose. A slot takes a box let go near it in one tick: 6 cm under its seat, the
    shell's floor came up through the pile and threw all thirty out (the probe's `seat`
    leg). Held either way, the shell is eased after the box (`_ease_to`); on the box, at
    rest, it IS the box's pose (`ARRIVED`), and the coins ignore the room until it is.
  - **`DevTools/models/arcade_cash_cabinet_probe`** is the only check on a MODEL cabinet (a
    suite boots with no mods): it stands the installed NAOMI Universal (or `--model=`) on a
    floor, banks thirty coins and pulls the box out.
- **A coin that comes to lie in a tray is that tray's (`adopt`, 2026-12-08).** Until then
  only the coins a slot banked were. The quarters and the yen are spawned loose, and one
  dropped into a box by hand lay there as the room's: not counted or saved, drawn on its
  body (which trails the drawn tray with the shell, so it showed through the tray's wall)
  and left where the shell had trailed when the carry ended (the probe's `hand_coins`: 3
  of 30 and 9 of 30 outside the box). `watch()` (4 Hz) and the start of every hold take
  every loose `ArcadeToken` that is not in a hand, not held still (a return cup's), under
  the rim inside the walls (`_lies_in`), and not another container's (`_owners`, by the
  coin's id: a cup stood in a pail). `cash_coins` and `cash_kinds` follow, so a save keeps
  them; one taken out or poured out leaves the count as before.
- **Round containers (`_round`).** `configure(tray, inner, round, steel)` with `round =
  {r0, r1, y0, y1, sides}` (the inside radius at the floor and at the rim, the inside floor
  and the rim, in the tray's frame with its axis +Y through the origin) makes the shell a
  disc and `sides` flat walls down the taper (`round_parts`, static: the container's own
  body wears the same parts). The walls' inner faces are INSIDE the round wall, their
  corners on it, so a coin against one never stands through what is drawn. `_near` and
  `_lies_in` are radial for a round one and the tray's bounds for a box.
- **The container holds its coins by rule, not only by its walls (`_contain`, 2026-12-09).**
  The owner, with the buckets in hand: "i'm still seeing a lot of coins fall through the cups
  and pails as i drop it on a table. is there a better approach here?". A coin is a 3 mm disc
  and a wall a few millimetres of collision: a container that lands at speed, or is thrown,
  moves further in a tick than either is thick, and the solver finds the coin on the far
  side. `DevTools/models/arcade_coin_bucket_drop_probe` (eight legs, cup and pail: dropped
  from 5 cm, 30 cm and 1 m, set down fast, tossed along the table, let go tilted, let go
  mid-swing, slammed down) lost 182 coins through walls and
  floors before, 0 after. Every physics tick, after the shell is placed, each coin known to
  be inside (`_inside`: it lay under the rim within the walls, `_lies_in`) is measured
  against the inner faces in the tray's frame, by its real outline (`_reach`: a disc with
  the body's bevel, at whatever angle it lies), the floor and the walls (the taper for a
  round one):
  - going OUT through a face faster than 5 cm/s and more than 1 mm in, or deeper than a pile
    rests (`CONTAIN_DEEP`, 7 mm, or its middle in the face, whichever is less): the body is
    put back on the face and loses its speed into it;
  - resting in a face by less than that: the body is LEFT (moving it every tick kept a full
    pail awake), and the coin is DRAWN on the face (`_nudge`, added to the mesh's offset in
    `_draw_coins`).
  A coin stops being inside over the rim (`RIM_CLEAR`) or out of reach (`CONTAIN_REACH`,
  8 cm: one carried off in a hand, or put somewhere by a test). The rule holds whether the
  container is held, loose or falling, so it is also why the coins stay in when it is shaken.
- **Why a coin was drawn through the floor: Jolt's penetration slop.** The owner: "it will
  visually clip through sometimes here, is this because of penetration slop?" Yes. Jolt lets
  two bodies rest up to 2 cm into each other before it pushes them apart (the project sets
  no other value), and under a pile's weight a 3 mm coin rests a millimetre or more into the
  shell's floor. Lowering the slop for the whole game was measured and not taken (every
  stack and seat in the room rests on it; `project.godot` is as it was). The coin is drawn
  on the face instead (`_nudge`): on `arcade_coin_squirm_probe` no coin is drawn more than
  0.6 mm through a floor or a wall.
- **A coin ignores the room only while it is INSIDE (`_inside`), not while it is near.**
  Until 2026-12-09 the held mask went by `_near` (in the tray's bounds with a margin). A
  coin poured over the rim of a held container close above a table was still "near" as it
  reached the table top, met nothing, fell through the floor, was brought back by
  `HeldObjectPhysics`' fall recovery and fell again: most likely the owner's "coins
  cointiniously falling in a loop" (not reproduced under the old rule; the suite's low pour
  passes either way). A coin past the rim is the room's on that tick (`_over_mouth` keeps
  the COUNT for one standing in the mouth).
- **A full container falls asleep.** The owner, of a pail with a few hundred coins in it:
  "they tend to squirm around a bit when its rather tight in there". Three causes, none of
  them a physics parameter: the shell's pose was sent to the physics server every tick
  whether it had moved or not, which wakes every body on it (a held pile never slept; now
  only a changed pose is sent, `_sync`); the first containment measured a square-edged disc
  against a beveled body and corrected resting coins by a fraction of a millimetre every
  tick; and a coin dropped into a loose container was not its coin until the 4 Hz `watch`,
  by when it could be part-way through the floor (a mouth `Area3D`, `_watch_mouth`, adopts
  on entry). `DevTools/models/arcade_coin_squirm_probe` (`--coins= --kind= --held`): a pail
  of 180 is asleep 3.7 s after it is filled, 1.8 s held; 300 in 17 s; a cup of 90 in 6.5 s,
  and no coin is drawn more than 0.3 mm through a face. Before, all 180 were awake at
  13 mm/s for as long as it ran.
- **A container that goes takes its coins (2026-12-09).** The owner: "when i loaded a room,
  there were already coins in a cup or bucket which was odd, and these coins had some odd
  behavior like they always had the same rotation when the fell and never bounced". The
  coins are bodies of the room's, not the container's children, and in no `spawned` group:
  `ScenePersistence.clear_scene` freed the pail and left its sixty coins in the air. The
  load built the pail again with its saved count, sixty more bodies in the very places the
  old ones lay, each exactly inside another: twice the coins, pushed apart by the solver
  along the same axis every time. Now `clear_scene` frees every `ArcadeToken` with the
  room; a container deleted on its own (`_exit_tree` while queued for deletion) frees the
  coins inside it; and a restore holds a container's coins still with it (`_hold_still`
  walks `CashPhysics.tokens`), so sixty coins' weight is not on a pail that has none yet.
  `DevTools/models/arcade_coin_bucket_load_probe` reads a save and restore.
- **A cabinet the PLAYER deletes takes everything in it (2026-12-30).** Reported: "deleted cabs are still dropping
  objects and they're tiny". Two causes. `Trash.delete_with_dependents` freed what was snapped into the thing deleted
  but not what was snapped into THAT: the board in the bay (and a JVS lead in its converter) was let go when the bay
  had already shrunk, and lay in the room at a tenth of its size. It now recurses. And the player's delete is `Vanish`,
  which takes the node out of the tree and is never `is_queued_for_deletion()`, so the rule above did not hold and the
  cash box's coins stayed. `Vanish.free_node` now calls `before_vanish()` down the node it is given, before it shrinks:
  **a thing that keeps bodies of the room's sends them away there, not in `_exit_tree` alone.**
  `arcade_bay_tests` `delete/`, by both deletes (the menu's shrink and the trash can's fall).

### Coin buckets (2026-12-08)

`ArcadeCoinBucket` (`Scripts/Objects/arcade/arcade_coin_bucket.gd`): a red token cup and a
galvanized coin pail (the owner: "for coins can you add a coin bucket"; asked which, "Do a
arcade cup and metal collection pail"). Models from RetroXR-models `generic/coin-cup` and
`generic/coin-pail` (Blender, three levels each, at `imported-assets/arcade/buckets/`: Y
up, the origin at the middle of the outside bottom, the pail's bail a node `Handle` with
its origin on the ears).

- **Built in code round the model**, as `ArcadeToken` is: the three levels by distance,
  a floor and flat walls 3 mm thick outward as its own collision (`CashPhysics.round_parts`),
  the same shell on the pointer's layer (open at the top, so a ray down into it reaches a
  coin), and a child named `CashPhysics` configured round. That name is what
  `HeldObjectPhysics.watch_riders` and the save key on. The inside numbers in `KINDS` are
  the models' `exports/asset_stats.json` `collision_mm`: change both together.
- **It spawns full or empty by its row's variant** (`fills()`): tokens (the row taken as it
  stands), quarters, 100 yen coins, each mod's coin (`ArcadeCoins.mod_kinds`, "Full of:
  <its label>", added to the rows by `SpawnCatalog._with_coin_fills` when a mod has one), or
  empty; 30 in the cup, 60 in the pail (the body cap, `LIMIT`). Each coin's DESIGN is drawn
  at random from its kind's (`ArcadeCoins.variants`; the owner, 2026-12-09: "have it be a
  random vary of the variants for yen and quarters or if any mods have variants"), so a pail
  of quarters is eagles, bicentennials and state quarters mixed. Spawn ids `coin_bucket:cup`
  and `coin_bucket:pail`, on every card the coins are on: arcade, Neo Geo, Daphne, DICE,
  Atomiswave (`_ARCADE_BAY_ROWS`), NAOMI and NAOMI 2 (`_NAOMI_ROWS`). The variant fills it ONCE, in `_ready`; a saved one carries `LOADED_META` and holds
  what it was saved holding (`ScenePersistence` type `arcade_coin_bucket`: `bucket`,
  `coins`, `coin_kinds`), so one emptied and saved loads empty.
- **The pail is carried by its bail, and swings (2026-12-09).** The owner: "Can you have
  physics on the handle as thats how its grabed and can swing". Taken by its upper part
  (the hand at least `BAIL_GRAB_OVER`, 87.5 mm, up the pail, or at range) the hold is ON THE
  BAIL'S GRIP: `constrain_grab` (the grab driver's hook) hangs the pail from the hand as a
  pendulum about the grip's axis (Verlet, `SWING_LENGTH` 0.21 m, lightly damped), so it
  swings as the hand moves and keeps that swing when let go (`_let_go` adds it to the
  release velocity). Taken by its lower half it is held as it stands, which is how it is
  tipped and poured; the bail then hangs by its own weight in the pail's frame, stopped by
  the rim at about 118 degrees each way with a small bounce. The other hand can take it
  (`second_hand_grab` SWAP): from the bail to the body to pour, and back. The cup has no
  handle and is held as any pickable.
- `arcade_coin_bucket_tests` (59): each kind full, empty, carried, shaken, tipped, poured
  low over a table, dropped three ways, saved and loaded; the bail; a room cleared and
  loaded again.

### A stack of coins in the hand (2026-12-09)

The owner: "add a button label 5 and 10 on the bottom of coins to spawn 5 or 10 coins in
stack thag are held". Every coin's row in the spawn menu (the token, the quarter, the
100 yen coin, a mod's `coin:<kind>`: `SpawnMenuSpawnView.is_coin_token`) carries two
buttons of its own, `Stack5` and `Stack10` (`_add_stack_buttons`): at the right-hand end
of a row, and in the picture's bottom corners over the name on a tile
(`_place_stack_buttons`, by offsets from the anchors: a position set before the tile has
its size put them under its bottom edge, clipped). A press on one is its own and never
the row's, so the row still gives one coin and, held, its designs. It asks
`spawn_stack_requested(token, n)` with the design the row shows; the controller
(`_on_spawn_stack_requested`, `_spawn_stack`) spawns the coin as ever and, once it is the
room's, `ArcadeCoinStack.attach` puts the rest under it. A full hand makes nothing, as
for any spawn; a netplay client gets the host's one coin.

`ArcadeCoinStack` (`Scripts/Objects/arcade/arcade_coin_stack.gd`), a node of the room's
beside its coins. Every coin of a stack is a real `ArcadeToken`. The hand holds the TOP
one as it holds any coin; the others ride under it, each a coin's thickness further down
its axis, frozen and on no layer (no hand takes one from the middle, no container adopts
one, nothing is pushed by them). Then:

- **let go**, they are that many loose coins where they rode, going as the top one went;
- **the held coin put in a slot** (`ArcadeCoinSlot.spend`: dropped, then freed) leaves the
  next one in the same hand (`_next`: the headset's pickup or the desktop's hand takes
  it as it takes anything), so a stack is fed in coin after coin; one of the others
  carried through a slot's mouth goes in too, and the stack closes up;
- **deleted** in the hand (`Vanish`), the whole stack goes; the top one stood in a snap
  zone, the rest fall loose.

`arcade_coin_stack_tests` (19): the stack made, carried and turned, let go onto a table,
ten fed into a slot, one taken from under the top, deleted, held in and dropped into a
pail, the tiles' buttons (which rows, what they ask, where they lie as a row and as a
tile) and the real controller's spawn into a desktop hand. A stack is not saved as one:
a loose coin is not saved at all, and a room cleared takes them.

- **The generated cabinet's vault has NO fixed collision across its mouth.** `ArcadeCashBox`
  cuts the room and the panel's thickness out of the cabinet's boxes and shuts the mouth to
  coins with a shape of its own on the cabinet's body (`CashPanelWall`), disabled while the
  panel is open, as the pointer slab is. The cut stopped at the panel's back face for a day
  (so that a shut panel held coins in), which left 12 mm of cabinet across the OPEN mouth.
- **A cash box is on a rail (`XRToolsSnapZone.preview_rail`, `CASH_RAIL`).** A thing taken
  out of its seat stays there until the hand has left the slot's reach (a cover's is under
  10 cm) and then catches the hand up in a tenth of a second, faster than the hand. A slot
  with a rail shows what is held at it on the line out of the seat (the zone's +Y) at the
  depth the hold has it: the box comes out with the hand from the first centimetre and goes
  back in with it. `preview_pose_for` takes the hold's own place for the object (`want`);
  the grab driver and the laser both pass it. A cabinet's mass is 1 kg and was left so:
  nothing in the game uses xr-tools' weighted hands and the upright control sets the turn
  directly, but everything else that pushes a cabinet would feel it.

**Why (the flip, 2026-11-17).** Until then the box itself was eased and then redrawn at
the shell's node pose, so the box's pose was both what the shell was sent to and what came
back from it a tick later. In a hand the easing rewrote the box every tick. Seated,
nothing did (a grab driver writes only when its destination changes, and stops ticking at
rest), so the box's last two poses traded places for ever: the seat, and where it had been
a tick before the last write (the owner: set in the cabinet and moved a bit, it "appears to
be jumping up in to the cabinet in an odd area and then back down every other frame"). The
shell is the coins' floor, so they were thrown each tick: a slot that dropped 5 cm in one
tick (a cabinet let go onto the floor) emptied the box. Carried, the box trailed its hold
by up to 246 mm and never passed 3 m/s. The suites seated the box where it already stood,
the one case that never showed it. A box seated in a slot that starts to move is still one
tick late on the first tick only: the zone wakes its resting grab driver after that tick's
pass, as for every seated thing.

**Coins belong to the box, not whichever cabinet last dressed it.** Loose saved boxes
restore their pile when dressed on load, before insertion. The helper restores only once;
redressing, seating or changing cabinets keeps the same bodies. Acceptance/refund asks the
box actually in the current slot. Each box watches spills, and saving flushes that watch
before reading `cash_coins`. Spilled bodies remain loose room objects and are not saved.
The existing limit of 60 physical tokens remains: excess accepted coins increase the
banked count without another visible body; refunds consume that overflow first.

**No box is not a missing coin (2026-11-16).** `_cash_source` is the hidden original
`CashBoxLiftOff` mesh that stays in the cabinet. With an empty slot, `_bank_coin` creates
a loose token using that mesh's current global transform and the same deposit volume as
the seated-box path (`_cash_drop_pose`). Moving or carrying the removed box cannot move
the spawn point; moving the cabinet does. These coins have ordinary CCD/gravity and no
box-owned saved count. `arcade_cash_no_box_tests` (6 checks) covers removal, one coin per
acceptance, placement, unchanged removed-box count, falling onto the floor and cabinet
movement. The actual-model probe accepts `--no-box --record` for the same checks.
The 60-body cap is an existing Quest performance precaution, not a measured safe limit;
this missing-box change does not alter it.


`arcade_cash_tests` covers ordinary acceptance, carry, release and tilt (26 checks).
`arcade_cash_fast_tests` checks translation and yaw with 60 coins, allowing escape through
the open top but rejecting solid-wall crossings, and that the box is on its hold at every
tick at the speed asked (9 checks). Requested motion peaks at 4.5 m/s translation and
675 degrees/s yaw; the carry limits apply to the shell, not to the box.
`arcade_cash_seated_tests` (28 checks) hands the box to its slot from elsewhere, moves the
slot and stops it, drops it 5 cm in one tick (the box still and on its seat each time, its
coins kept), jumps it 0.3 m to the hand in three ticks (the shell after it within its
limit, no coin thrown), then carries it at 1.1 m/s (the box on its hold, the shell
trailing, the coins drawn where they stand in the tray, between ticks too, and on the held
coins' layer), lets go mid-swing (all sixty in the box, on their own layer) and carries it
through a loose 1 kg block (the block not moved, coins scraped out onto the table).
`arcade_cash_vault_tests` (14 checks) is the one cash suite with a real cabinet: the room's
generic one standing on a floor, its panel opened, thirty coins banked and the tray pulled
0.4 m out in half a second. The tray comes out on its rail with the hand and goes back in;
the cabinet must not move (1 mm, 0.1 degrees) and every coin must come out in the tray;
then the tray is taken through the cabinet's deck, front and side (the cabinet not moved,
every coin in the tray or the room's); the mouth's wall stands shut, goes open and stands
again.
`arcade_cash_restore_tests` covers loose restoration, repeated dressing, cabinet changes,
acceptance/refund, saving spills and overflow (12 checks). Slot credit and return-cup
behavior remain covered by `arcade_tests` and `arcade_attract_tests`.

**Pickup must preserve the floor (2026-11-16 follow-up).** The first synthetic fixture bypassed
`CoverSlots`: it passed while the installed box still dropped all its coins. On leaving its
slot, `CoverSlots._refresh` changes the pointer margin, and `PortCover.set_pointer_margin`
called `_apply_size`, replacing the tray's floor with the cover's solid convex hull. Tokens
near the floor were pushed out through the bottom. Pointer-margin changes now call only
`_apply_pointer`; body geometry is updated only when size or shell geometry changes.

The corrected fixture uses `CoverSlots.wear`, a real cover snap zone, the seated/loose
refresh callbacks and a hand taking the box out of that zone. Without the fix it fails five
checks, including all 60 coins lost during lifting. With it, all 23 checks pass. Cover-slot
and battery-slot suites also pass (39 and 64 checks). Shaking is checked for retention;
a 35-degree tilt must move the pile relative to the tray below the old scripted 40-degree
release angle (a gentle shake alone can legitimately stick through static friction).

`DevTools/models/arcade_cash_probe` repeats the checks with the installed NAOMI Universal's
**actual cash-box mesh and cover orientation**, loaded from `--pack=<zip>` (default
`<data root>/mods/xenu.naomiuniversal.zip`). Run windowed with `--record` to save frames to
`build_out/coin_frames` (override with `--record-dir=res://../build_out/<folder>`);
`--fast` selects the fast-motion legs. The probe suspends the loading overlay. It keeps all 60 coins through
pickup, lifting, set-down and ordinary shaking; tipping empties it. This isolates the real
box and pickup machinery, not a complete cabinet or a human headset session. Headset/Quest
feel is still owed.

## Video geometry and the libretro bridge

Raised by the maintainer, and true: the core's display shape never left C++. What was there:
rotation is applied by the bridge (`SET_ROTATION` -> `VideoHandler::SetRotation`; `QueueFrame`
rotates and swaps width and height, so a vertical game arrives as a PORTRAIT texture, a new
`ImageTexture` whenever the size changes); but `retro_game_geometry.aspect_ratio` was only
logged, and every screen assumed its own shape (`RetroTV` is a fixed 4:3 / 16:9 toggle). So a
rotated core was ALREADY shown stretched on a television. Arcade pixels are not square (CPS1:
384 x 224 for a 4:3 tube), so the frame's pixel ratio is the wrong answer anyway.

Now (`extensions/libretro-godot/src/VideoGeometry.hpp`, header-only and Godot-free, tested by
`tests/video_geometry_test.cpp`):

- `Libretro.GetVideoGeometry()` -> `{width, height, aspect, rotation, base_width, base_height,
  core_aspect}`; `GetVideoGeometrySerial()` moves whenever the answer would change, so a
  screen asks one integer a frame. `width`/`height` are the pixels GDScript receives, AFTER the
  rotation; `aspect` is width / height of the glass the picture is meant to be SEEN in.
- `DisplayAspect` takes the MAGNITUDE from the core and the ORIENTATION from the frame the bridge
  produced, so it is right whichever way a rotating core reports its aspect (before or after its
  own rotation; libretro does not say). 4:3 and 3:4 are the same shape either way.
- The initial geometry is read at load (`WrapperEmuThread`), and every `SET_GEOMETRY` /
  `SET_SYSTEM_AV_INFO` and rotation change updates it; the data is mutex-guarded (the emulation
  thread writes, the main thread copies).
- The rotation transform was lifted out of `QueueFrame` unchanged into `TransformFrame`, and
  pinned against an independent quarter-turn oracle: libretro's rotation 1 is 90 degrees
  COUNTER-clockwise, and the `flip_y` interaction (a GL framebuffer is bottom-up) is right.
- `ArcadeScreenModule` fits the picture inside the glass with the shader's `fit_scale`
  (`Shaders/arcade_screen.gdshader`; the TV tube shader is tied to `RetroTV`'s derived uniforms
  and is not reused). A build with no `GetVideoGeometry` (a platform not rebuilt) degrades to the
  frame's orientation and a 4:3 tube, with a warning, rather than failing at call time: **rebuild
  windows AND android**, the binaries are per platform and gitignored (`CLAUDE.md`).

`DevTools/models/arcade_cabinet_probe` (windowed) feeds the glass a test card drawn for a TUBE
(round on 4:3, an ellipse in pixels): it reads as a circle on a landscape frame and, pillarboxed,
on a portrait one.

Not done: feeding the same geometry to `RetroTV`, so vertical games stop stretching on a
television. Measured on no real core yet: whether FBNeo / MAME / mame2003+ report the aspect
before or after their own rotation (the code does not depend on it), and the rotation on a real
vertical romset (software and hardware paths).

## Board art, cores, and the merged `arcade` id

**The sticker.** ScreenScraper's `support-texture` for an arcade game is a render of its CABINET, and the
scraper used to put it in the label slot, so every board wore the cabinet. Now the scraper does not take it
for arcade games (it takes a `support-2D` label when there is one, `ScreenscraperClient._extract_media_urls`)
and a board's sticker takes the COVER first: the front of the `box-texture`, which is the box laid flat (the
right-hand end, `ArcadeProfiles.front_cover`), then whatever label was scraped, then the printed title
(`MediaDimensions.load_label_texture`). Files scraped before that still hold the cabinet in `label/`; the cover
wins over them, and a re-scrape fills the label slot properly.

**One `arcade` system.** `mame`, `fbneo` and `hbmame` are the one `arcade` system now (`SystemIds.MERGED`,
`canonical()`): the cabinet, the board, the sizes and the cores are all keyed on `arcade`, and every comparison
in the arcade code goes through `canonical()`, because a saved room, a binding or a core's `.info` may still say
`mame`. Comparing the raw strings is what left every arcade core out of the cabinet's core picker: the cores say
`arcade` and the machine said `mame`. The picker lists every installed core that can run a romset
(`RetroSystem.core_serves_machine`): MAME, FBNeo, the older MAME and FBAlpha cores.

## A game that will not start

A MAME / FBNeo set often needs files that are NOT in its own zip: a BIOS (`cps2.zip`, `neogeo.zip`) or a
device ROM set (`qsound.zip`, for every CPS-2 game with the QSound chip), which the core looks for in the
same roms folder (`roms/mame/`). Without them the core refuses the game, and the player used to be told only
"This core refused the game". The bridge now keeps the last ERROR lines the core reported
(`LogHandler::RecentErrors`) and adds them to the reason, so the toast reads
`This core refused the game. | dl-1425.bin NOT FOUND (tried in qsound_hle qsound dino) | ...`, plus a line for
arcade systems saying where such sets go (`RetroSystem._on_content_load_failed`). The files themselves are the
player's to supply; RetroXR does not download ROM sets. `DevTools/cores/arcade_load_probe` (needs a real core and
a romset) starts a set in the cabinet and prints the reason. Cadillacs & Dinosaurs (`dino.zip`) is the case that
found it: **current MAME** wants `qsound.zip`; FinalBurn Neo has the QSound DSP built in and runs the same zip. `arcade`'s default core is FinalBurn Neo on desktop (2026-10-20: the most games that start at once; MAME runs more sets but wants its own romset version and device ROMs), so pin the core anyway with `--core=fbneo|mame`. The probe's `--audio` (with `--play` for a coin and START) prints the loudest bus peak: a silent attract screen reads -200 dB and is not a fault (dino on FBNeo: -200 dB until a coin and START, then -14 dB; Bubble Bobble and SF2 sound at once). Needs a windowed run and the probe's own camera: a 3D voice nobody listens to also reads silence.

**A game that starts and then fails** (MAME throws on what it does not emulate: Daytona's polygon limit, Midnight Run's
I/O register) switches its own cabinet off with MAME's message on it; the room goes on (architecture.md, "A core that
throws").

## The title on the board

A cartridge with no art prints its title with a `Label3D` (`GameLabel`) placed on the model's label face
(`_title_on_model_face`). `RetroCartridge._apply_system_size` runs again on EVERY drop and every leave of a
handheld's slot, and used to put that label back where the old procedural box had it, 3 cm off the board, so
the title came away from the sticker the first time the cart was put down (any model with no art). It now
leaves the title alone once a model's label owns it.

## Tests, probe

`Tests/arcade_tests.gd` (groups `profiles input screen bridge board registry cabinet door seat
card ports coin keep`); each case was broken and watched go red. `extensions/libretro-godot/tests/run_tests.py`
runs `video_geometry_test.cpp`. The probe photographs front, three-quarter, panel, the bay with a
board and the door open, the monitor in both shapes, and a coin in the air. **A GLB-less checkout
(Git LFS not pulled) cannot run suites that need a console's GLB**; the arcade suite does not.

## Performance

How much a cabinet costs, what grows over minutes (nothing, measured), and what was kept: `performance.md`,
"Arcade cabinets". The probes are `DevTools/perf/arcade_scale_probe`, `arcade_soak_probe`, `arcade_mesh_census`.
`ArcadeShadowBudget` (parts under 10 cm cast no shadow) runs when a cabinet, a bay unit or a board is built; `arcade_tests perf/`.

## OWED

A headset and a Quest; a real game with a coin, START and the stick (no arcade ROM was available
here, so the bridge's geometry was measured on no real core); two peers in a session (the door
hinge and the input route are the existing paths, and are untested in a session); a light gun in
a front socket (a pad was seated; the gun shares the connector rule and is only offered); real coin
and door sounds; GLBs; the Neo Geo MVS (a bay host, not a cabinet); per-game boards and scraped
board art; a `ModApi` wrapper for bay kinds; the geometry for `RetroTV`. (A grabbable stick was owed here
behind an option; it is built, without one: "Hands on the panel".)

**Attaching claims the keyboard (2026-10-18).** `ArcadeInput` first copied `HandheldInput` but not the two things that made a pad's keys arrive: the system's key map in the global InputMap (`DesktopBindings.apply_for_system`, applied only while the capture holds it, as `RetroController._sync_desktop_scope`) and the capture itself. A pad needs Scroll Lock/F3 as well, but a panel you pressed has no other way to say it, so `_on_attach_changed` turns the capture on (`ScrollLockCapture.set_active(true)`; it needs the machine powered, which is why a panel attached to a machine that is off lets go). Pinned by `arcade_tests attach/` (a key plays only the attached player's port).

**The keyboard layout and the speakers (2026-10-19).** A cabinet with no key map of its own plays from `ArcadeProfiles.DESKTOP_KEYS` (MAME's: Ctrl, Alt, Space, Z, X, C for the six buttons and V, B, N, M for the four more a rhythm game has, START on 1, the coin on 5), applied by `DesktopBindings.apply_for_system` after the global layer and only when the player has saved no map for `arcade`. The stock map put the buttons on the numpad and the coin on Shift, so a keyboard with no keypad could not hit a button. Pinned by `arcade_tests input/` (no two actions share a key; the six buttons and START and the coin have one). **Speakers:** a cabinet's sound comes from a stereo pair in its own front, `SPEAKER_L`/`SPEAKER_R` (x ±0.22, y 0.34, z 0.44, facing the player), on the apron and kick panel either side of the coin door, and `SystemAudio` uses them when no TV is connected (it used to be the middle of the body, 9 cm apart). Upright cabinets carry a stereo pair low in the front; JAMMA itself is one mono channel, so a mono board drives both speakers at once. There is no centre or sub: that is not a cabinet layout. Pinned by `arcade_tests cabinet/` (a pair, left and right, low and in front). The wiring in `SystemAudio` is NOT pinned by a case; listening is OWED.

**BIOS and device sets are firmware (2026-10-19).** RetroXR knows a BIOS only if the core's `.info` declares it (`FirmwareRequirements`), and finds it on RomM's firmware list by file NAME (`RommFirmware`). FinalBurn Neo's declares 23 (all optional; 24 since 2026-10-27, below); MAME's vendored `.info` declared none, so `neogeo.zip`/`qsound.zip` were nowhere on the BIOS list and nothing could download them. `libretro-core-info-retroxr/mame_libretro.info` (a whole copy plus a firmware block) now declares fifteen, all optional and all `mame/bios/<name>.zip`: MAME searches the ROM folder, `SYSTEMDIR/mame/bios` and `SYSTEMDIR/mame/roms`, and a stand-in `neogeo.zip` in `system/mame/mame/bios/` was found by the core (the error changed from NOT FOUND to WRONG LENGTH, measured). The set follows FinalBurn's plus `qsound.zip` (every QSound game and every CPS-2 one, MAME only: FinalBurn has the DSP built in) and `stvbios.zip`. Which sets a given game wants is MAME's own information and is NOT derived from file names; a refused game still names the missing files in its notice. The notice now also fires for FinalBurn's "is required" wording. Pinned by `arcade_tests profiles/` (the overlay removed turns three cases red). Whether the files really arrive from a RomM that holds them is OWED: no server was reachable.

**The BIOS list is generated from MAME (2026-10-27).** The fifteen typed by hand left System 246, 256 and 573 (Taiko no Tatsujin 7 on, Tekken 4; DDR, GuitarFreaks, DrumMania), the whole of NAOMI (`naomi`, `naomi2`, `naomigd`, `awbios`, the F355 and House of the Dead 2 ones), Chihiro, Triforce, Lindbergh, Konami's Viper/Python/GX/GV/Twinkle, every Capcom/Sony ZN board, Taito G-Net/FX-1/Type Zero, Hikaru, HNG64, PlayChoice-10, the Nintendo Super System, Mega-Tech and Mega Play, Atari System 1... off the page, so a player with those games had nothing to download. `Tools/arcade/gen_mame_bios.py` (`python Tools/arcade/gen_mame_bios.py mame0289.xml`, `--check` prints the block and writes nothing) reads `-listxml` and rewrites the firmware block of `libretro-core-info-retroxr/mame_libretro.info`: **a BIOS** is every `isbios` machine a coin-taking game names as its `romof` (through its parent too), plus the arcade boards whose drivers take no coin yet and so look like nothing to that rule (`ALLOW`: System 246/256, Lindbergh, Triforce, Python, System Y2, ALG 3DO); a console, a toy or a PC that shares a driver file with one is `EXCLUDE`d with its reason. **A device set** is a device with ROMs of its own that at least `DEVICE_MIN` (20) coin-taking games use (QSound's DSP, the Namco I/O MCUs, Sega's JVS and MIE boards, the YM2413's patch ROM...), named for the device it is merged with when every ROM is (`qsound_hle` takes `qsound.zip`); the long tail is a computer's keyboard or a disk drive. 101 sets: the original fifteen first, in their order and words, then 62 BIOS by the games that want them, then 24 device sets. **No title is typed from memory**: the family of a well-known board is hand-written (`NOTES`) but its games are MAME shortnames the script resolves to MAME's own description, and a shortname that is not one of that BIOS's games stops the run; every other entry gets MAME's description, its maker and three well-known games (the parents with the most clones). FinalBurn Neo's list was checked the same way against its drivers (`BDF_BOARDROM` in `src/burn/drv`, and the third field of every `BurnDriver`, which names the board ROM a game needs): **its 22 non-console entries were complete but one**, `atarisy1.zip` (27 games name it), now in the overlay. Its console BIOS (`gba`, `astrocde`, the SNES DSPs) are not listed: no tile plays them with this core. The other MAME-family cores (`mame2003_plus`, `hbmame`...) declare none, as before. **The Quest's MAME has the list too (2026-10-28).** It is `mamearcade` ("MAME (Git)", the arcade half; below), not `mame`, and the list had been written for `mame` alone: a core that declares nothing is SILENT on the BIOS page (`rows.is_empty(): continue`, so as not to fill it with empty cores), so on a Quest the Arcade page showed FinalBurn Neo's sets and not one of MAME's, which read as the MAME list having vanished. The two builds are one code base (its `.info` says Android cannot take the whole set), so `libretro-core-info-retroxr/mamearcade_libretro.info` is the vendored entry whole plus the same block, and `gen_mame_bios.py` writes both (`TARGETS`; it makes the second from the vendored file if it is missing, rewording note [3] as `mame`'s entry already words it: the sets may also sit in `SYSTEMDIR/mame/bios`). `python Tools/arcade/gen_mame_bios.py --sync` copies `mame`'s block into the others without the 320 MB XML. **That `mamearcade` finds its sets in `system/mamearcade/mame/bios/` is the code base's (the nvram of the same core is in `save/mamearcade/mame/nvram/`, `arcade-backup-memory.md`), not something run on a Quest: OWED.** Pinned by `arcade_tests profiles/` (45 cases: no file twice, every one described by its own path and optional, the three the player named and twenty more by name, at least 90 sets, FinalBurn Neo's `atarisy1.zip` and the fourteen it already had); each was broken (the old list, a duplicate, `sys246` gone, FinalBurn's entry gone, one required) and went red; and 7 more for `mamearcade` (the same 101 sets as `mame`, entry for entry; the three cores on the `arcade` page; a folder of the Quest's library names -- `mamearcade_libretro_android.so` -- gives a section for MAME (Git) and for FinalBurn Neo, through `installed_cores_by_system(dir, suffixes, ext)`), each broken (no list, a short list, another page, other words, the naming and the folder ignored) and red. The names are MAME 0.289's: a later MAME adds and renames sets, which is why the script exists.

## The other cabinets (2026-10-19)

The generic upright is one of six, all the same shell: **never a fork of the model script**, only a scene (baked by
`DevTools/gen/gen_arcade_cabinet.gd -- --variant=<name>`, the variants are DATA in `_variants()`) and a registry row
(`model_registry.gd`; THE IDS ARE PERSISTED). Generic stays first of the `arcade` rows, so it is the tile's default.

| id | system | panel | bay | guns |
|---|---|---|---|---|
| `arcade_cabinet_generic` | `arcade` | stick + 6 buttons, x2 | `jamma` | sockets |
| `arcade_cabinet_neogeo` | `neogeo` | stick + 4 buttons (A B C D), x2 | `mvs` | sockets |
| `arcade_cabinet_daphne` | `daphne` | stick + the sword button, x1 | `laserdisc` | sockets |
| `arcade_cabinet_daphne_gun` | `daphne` | START alone, x2 | `laserdisc` | 2, holsters |
| `arcade_cabinet_dice` | `dice` | a paddle dial + START, x2 | `discrete` | sockets |

**Cabinet is not romset family.** `ArcadeProfiles.is_arcade_system` (the family: `core_serves_machine` lets the cores of one
run the others' games) stays `arcade`; `is_cabinet_system` is every system some bay takes (board art, the cabinet key layout,
the missing-BIOS notice). A bay row with `romsets: false` is a cabinet only. Putting Neo Geo in the family would have listed
geolith and neocd on the generic cabinet. `SystemInfo` for `daphne` and `dice` now exist; no core of either is installed
here, and no `roms/daphne` or `roms/dice` folder: nothing of either was run.

**Guns are captive, like the Famicom's pads.** The gun cabinets' `Sockets` module carries `PortSeat` (where the cord goes in)
and `Holster` markers; the model's `captive_controllers()` makes one `arcade_light_gun.tscn` per holster
(`DevTools/gen/gen_arcade_gun.gd`: the classic optical-gun shape, orange muzzle, no buttons, a 1.4 m cord) and `RetroSystem`
builds them with the machine, plugs them, locks the ports and keeps them out of `spawned`. What made it work, each one a bug
found on the way: **`LightGun` had no `captive`** (`pad.set("captive")` is silent on a property that is not there), so it
joined the group a save sweeps; **a snap zone seats an object by its GRAB POINT**, so the well is the holster marker times
`GUN_GRAB` (it hung 6.2 cm off before); **`LightGun` aimed only at a connected TV's glass**, so a cabinet's guns read off-screen
for ever (`_current_aim` now falls back to the model's built-in screen, and `ScreenAim` meets the quad through the CRT
shader's `fit_scale` like any other glass); **a gun rewrites its mapped buttons every frame**, so the cabinet's START and coin
go in through `LightGun.set_external_button`, ORed with the hand; the held-hint no longer hangs over a gun a holster took
(only a hand holding shows it). The cord is laid down the front, round a U and back up (`captive_cord_routes`, solved against
the rope's length, `CaptiveCord`, shared with `RetroController`) and was measured settling asleep 14 cm off the floor.
**START on a gun cabinet is a `momentary` `PanelGrip`** (a press holds it; there is no controller to attach to) and reaches the
core as the gun's own `LIGHTGUN_START`, the coin as its `LIGHTGUN_SELECT`. UNVERIFIED with a real core: that MAME/FinalBurn read
a lightgun port's START/SELECT as start and coin (no light-gun romset was at hand).

**The pedal** was drawn and not active until 2026-10-25; it is player 1's button 2 now ("The pedal" below).

**What the research could and could not say** (a web search, thin: arcade-museum, StrategyWiki, Wikipedia, a parts seller):
guns hang in HOLSTERS, not mounted (Point Blank); HotD2's panel lists one "Fire" button and reloads off-screen; Time Crisis is
one player with one pedal; Area 51 has a trigger and a grenade input; Operation Wolf's gun has a grenade button. NOT FOUND, so
the numbers here are choices, not facts: where the holster sits, the cord's length, the guns' real size and colour, the
pedal's place. Virtua Cop 2's cabinet was listed at 109 x 90 x 185 cm, a seller's figure. The panel layouts of the laserdisc
(Dragon's Lair: a stick and the sword button) and DICE (Pong: a dial) are from general knowledge, not looked up.

**Not done, and cabinets that are missing:** Naomi / Naomi 2 / Atomiswave (flycast; JVS cabinets, the Atomiswave's own small
one), Sega Model 2 and 3 and ST-V (all `arcade`-folder systems today, but their cabinets are sit-down or wide), racing
cabinets with a wheel, pedals and a seat (a seat/wheel/pedal module set and an analog input struct), dance and drum cabinets,
a Neo Geo MVS with two, four or six slots (the cabinet has the one-slot unit), the laserdisc
player as a visible unit in the bay, and a cocktail table. Pinball and claw machines are not libretro-shaped. OWED for all six: a
real game, the headset, the Quest cost (the boot warms every row without `requires`: five cabinets now), and netplay.

**The Neo Geo MVS is a box with a cassette, not a JAMMA board (2026-10-19).** A Neo Geo game spawns as `neogeo_cart.tscn`
(`DevTools/gen/gen_neogeo_cart.gd`): a plastic cassette with the board's edge standing out of the bottom, a red band, a recessed label
and grip ribs, cart frame as every cart (connector -Y, label +Z, `Label` UV-painted). The `mvs` bay holds a RECTANGULAR unit
(`_build_mvs_unit`: a metal tray, the green motherboard, chips and a power block) with the cartridge slot standing up from its
middle, the cassette's edge 20 mm into it, label to the front (a vertical-slot MVS). **What is documented and what is guessed:** the
connector is documented (wiki.neogeodev.org: 240 contacts, 2 rows x 60 a side, 2.54 mm pitch, so about 152 mm; the cassette draws
exactly 240); the cassette's 200 x 130 x 22 mm, its charcoal colour, the band and ribs, and the unit's 340 x 200 mm are ESTIMATES: the
two research passes (a Haiku agent, then pages read by hand) found no dimensions, colour or insertion detail. The naming is real: MV0
(no slot, JAMMA-style edge), MV1 (one slot, listed as horizontal H or vertical V by revision: this models a V one), MV2, MV4, MV6.
Replace the numbers with a measured cartridge and board when there are photos with a ruler. `arcade_variants_tests neogeo/` pins the
shape's invariants (240 contacts, size table = the scene, wider than tall, edge into the slot, no JAMMA socket).

## Shooter fixes, the Neo Geo console and the names (2026-10-19, later)

**The guns did not work under MAME.** Current MAME reads a gun only when `mame_lightgun_mode` says so (default `none`: values none,
lightgun, touchscreen) and lists NO light-gun device among its controllers (`arcade_load_probe --controllers`: RetroPad, Keyboard,
None), so announcing device 4 did nothing. FinalBurn Neo lists "Lightgun" (id 4) and needs nothing. `ForcedCoreOptions.lightgun` pins
`mame_lightgun_mode = lightgun` for the run while any port holds a gun (`RetroSystem._has_lightgun`); other MAME-based cores name it
differently and are NOT covered. **The coin did not count on a gun cabinet:** a port with a gun was given the cabinet's START/coin only as the
gun's own `LIGHTGUN_START/SELECT`; the cores read a credit from the JOYPAD's SELECT (the extension answers a joypad query whatever device
the port announced), so `ArcadeInput` now sends both: the gun's buttons AND the START/SELECT bits of the joypad state on that port (the gun
writes no pad, so nothing fights).

**The shooter is another body.** `gen_arcade_cabinet.gd` has two `_shapes()`: `upright` (every older cabinet, byte-for-byte its numbers) and
`wide` (the gun cabinets): 0.90 wide, 1.90 tall, the glass STRAIGHT (vertical, at z 0.30), a 0.72 x 0.54 tube (35", half as wide again as the
upright's 0.44 x 0.33; a 29" tube was the usual size and a 50" projection the big one, which is what the research found for House of the
Dead), the holsters 90 mm in from the sides. The model reads the shape from its scene (`cabinet_width`, `cabinet_height`, `marquee_bottom`,
`glass_back_z`, `marquee_front_z`, `screen_front_z`: collision, pointer boxes, speakers and the options panel follow it, and a straight
screen gets a collision box of its own for the coin face it leaves open). A marquee title longer than "ARCADE" is set smaller to fit.
**A gun let go goes back in its holster:** `LightGun.captive_well` (the system hands it the zone it built) and `_return_to_well`, deferred, so
a hand taking it out (the zone lets go, then the hand picks it up, one frame) is not undone. (Only a gun in a HOLSTER: a gun on a post or a rifle is
fixed to its swivel and has no well, "Guns on a swivel".)

**The consolized Neo Geo MVS is a console** (`neogeo_mvs_console`, `RetroSystemModelNeoGeoConsole`, `DevTools/gen/gen_neogeo_console.gd`): a
rectangular dark box (340 x 220 x 60 mm, an ESTIMATE) that takes the same MVS cassettes in a slot on its roof, two controller ports and POWER/RESET
on the front, three phono jacks on the back, so the card offers the composite lead like a SNES. **No such console was ever sold by SNK:** the
research found only community builds and kits (the Orthros MCS-01, a 2023 Kickstarter "MVS Consolizer Kit"); the official home machine was the
Neo Geo AES (325 x 237 x 60 mm, 19 x 14 x 2.5 cm cartridges that do NOT fit an MVS, RF/composite/RGB out, removable memory card), which is not
modelled. AES and MVS carry the same game data (the cores take one romset for either; the BIOS differs: sp-s2.sp1 against neo-epo.sp1; MAME's
AES is a separate software list). The Neo Geo tile now offers the cabinet (still the default) AND the console; the cabinet row says
`"sockets": []` so the card offers the lead only for the console, and `neogeo` left `_OWN_AV_LEAD`. **Names:** RomM lists `neogeomvs` and
`neogeoaes`; ES-DE has one `neogeo` folder. Both RomM names and both folders are the one `neogeo` system (`SystemIds.FOLDER_ALIASES`,
`RommPlatforms.SLUG_MAP`): one system, one romset. Replace the estimates with measurements when photos with a ruler exist.

## Quest 3 findings (2026-10-21)

Five things found with the cabinets in a headset; what was done and what is still open.

- **The gun always shot the middle.** The Quest's arcade core is `mame2003_plus` (`CoreRecommendations`), and every MAME core
  before current MAME reads a game's X-Y from the MOUSE unless an option says otherwise: a gun that never moves a mouse leaves
  the crosshair, and every shot, in the middle. `ForcedCoreOptions.LIGHTGUN_OPTION` now pins it for the run while any port holds
  a gun: `mame` `mame_lightgun_mode`, `mame2003_plus` `mame2003-plus_xy_device`, `mame2010` `mame_current_xy_type` (names read out
  of the cores' binaries; MAME 2010's values `mouse|lightgun|none` were read from the core itself, 2003-Plus's `lightgun` is from
  its documentation, NOT measured: a probe of the real core's option table crashed in this sandbox). `mame2003` and
  `mame2003_midway` have only a mouse-device option and are not covered. Along the way: `ScreenAim.picture_at` ignored the
  arcade monitor's `fit_scale`, so a pillarboxed (vertical) game aimed off by the bars; and `light_gun.gd` carried two
  `cable_instance()` (a rebase artefact: two commits had both added it), which is a parse error that takes `LightGun` and
  `system.gd` with it. `arcade_variants_tests aim/` and `pedal/` pin all three.
- **The holster held on.** A snap zone is taken by a hand only inside its `grab_distance`, measured to the zone's origin, and the
  gun wells were 6 cm: the hand had to be put right on the seat. A gun's well is `RetroSystem.GUN_WELL_REACH` (13 cm) now. Not
  measured in a headset: if it still feels sticky, the number is the lever.
- **Every arcade core on Android.** Checked against the buildbot's `android/latest/arm64-v8a` listing (read 2026-10-21): every
  arcade core it publishes files under `arcade` except `fbalpha` (the last full FB Alpha), which libretro's core-info set has no
  entry for; `libretro-core-info-retroxr/fbalpha_libretro.info` adds it. `mamemess` is `mess`, a softlist build, and was left out.
  `arcade_tests cores/` walks the list by its Android file names.
- **No sound from the MAME cores on Quest: NOT FOUND.** The cabinet's routing (`SystemAudio`) was read end to end: it is not
  socketed, its speakers are `audio_speaker_positions()`, and the Meta XR voices take a pose and a distance gain like any
  machine's. Nothing arcade-specific explains silence there, and desktop plays (FBNeo `--audio` measured). Open leads: a core
  too slow for the Quest (mame2015/2016 on a System 12 game would be) never fills the sink; and the single-sample
  `retro_audio_sample` path pushes frames at the core's rate without resampling. `bind()` now logs one line
  (`[SystemAudio] … bound N Meta XR voices, live=…, level=…`); the next logcat answers whether the voices were bound and live.

### Second Quest pass (2026-10-21, from the logcat)

The first fixes shipped, the run was read off the headset (`adb logcat -d`), and four things were still wrong:

- **The Quest's current MAME is `mamearcade`**, not `mame` (the buildbot's Android name; MAME 0.289, 28 options, the same as `mame`
  on the desktop). `ForcedCoreOptions.LIGHTGUN_OPTION` only knew `mame`, so no gun option was pinned. It now has `mamearcade` and
  `mamemess`.
- **Which MAME cores read a gun, measured** with `arcade_load_probe --options` (a core running `sf2.zip` on the gun cabinet; one core
  per process): `mame` `mame_lightgun_mode` none|lightgun|touchscreen (default **none**); `mame2003_plus` `mame2003-plus_xy_device`
  mouse|pointer|lightgun|disabled (default **mouse**); `mame2010` `mame_current_xy_type` mouse|lightgun|none (default **mouse**); FinalBurn Neo
  lists a "Lightgun" device (id 4) and needs nothing. All of those are pinned and the run held the pinned value. `mame2003` has NO
  gun value (`mame2003_mouse_device` mouse|pointer|disabled): it is pinned to `pointer` and `LightGun` reports its aim as a pointer
  too (`ForcedCoreOptions.GUN_AS_POINTER`); `mame2003_midway` the same on its own key. Neither of those two was run with a gun game
  (the only gun romsets here are modern). `mame2000` registered no options. NOT checked, no core to hand: `mame2015`, `mame2016`,
  `hbmame` (Android-only builds), whose option names are unknown.
- **START did not work on the gun in MAME 0.289.** A gun in a hand sends its stick click as the gun's own START and the grip as SELECT;
  `mame2003_plus` reads those, MAME 0.289 reads a start and a credit off the JOYPAD only. `ArcadeInput` now also sends the HAND's START
  and SELECT as the joypad's on that port (`LightGun.hand_button`), as it already did for the cabinet's own panel. A game that shows
  nothing and plays no sound in attract mode until a credit and a start (many do, Point Blank 2 among them probably) looked "silent"
  because it could not be started: the audio report of the same run may be this. `SystemAudio` now logs a health line 4 s and 14 s
  after a bind (sink fill, brake, mixer underruns, active voices, gains) to tell a quiet game from a broken bridge.
- **A cabinet's gun is held like any object.** The console gun's toggle-hold (the grip lets go and the gun is picked straight up again
  until the drop combo) felt stuck on a cabinet, and the "back in the holster from anywhere" made it magnetic. A captive gun now falls
  when let go and goes back only if it is let go AT the holster, whose snap zone takes it (`holster` group).
- **Holding a cabinet's gun held its coin down (found 2026-10-25).** The grip is SELECT on a console's gun, which stays in the hand by
  itself. A captive gun is held only while the grip is (`press_to_hold`), so its SELECT, sent as the gun's own and, since the START fix
  above, as the joypad's credit, was held all the while: every grab was a credit and the coin switch stayed down. A captive gun's grip
  is the hold and nothing else now (`LightGun._pressed_now`); a cabinet's credit is its coin door's. `arcade_variants_tests fire/`.
- **Held cabinets are a dithered ghost on the mobile renderer, and cheap.** The `ALPHA_HASH` copies did not show on the Quest (cause not
  found; the first logcat had no line to say whether the code ran, so there is one now: `[ArcadeCabinet] grabbed…` and
  `held: N surfaces dithered…`). The copies are now ONE shared unshaded flat-colour shader that discards pixels in a screen-space
  pattern (no alpha, no light, no texture), and the cabinet's shadow casting is switched off while it is held and restored after.

## The bay is its own object (2026-10-20)

**What changed.** The bay (slot, board seat, harness socket) used to be baked into the cabinet. It is an `ArcadeBayUnit` now
(`Scripts/Objects/arcade/arcade_bay_unit.gd`, one scene per kind in `Scenes/Objects/peripherals/arcade_bay_<kind>.tscn`, baked by
`DevTools/gen/gen_arcade_bay.gd -- --kind=jamma|mvs|laserdisc|discrete`; labels "JAMMA / Neo Geo MVS / Laserdisc / DICE Arcade Bay"). It is
a pickable like the 32X's spacer, in the `arcade_bay` group, saved as `arcade_bay_<kind>` (`ScenePersistence.PLAIN_SCENES`) with the
board standing in it (`"board"`). Every cabinet card offers all four kinds and the JAMMA lead.

**The cabinet is still the machine.** It runs the core, takes the panels' and the guns' input, shows the picture, owns the saves and
the netplay identity. Only two things follow the bay (`RetroSystem.link_bay` / `unlink_bay`): WHERE the board stands (`_cartridge_slot`
becomes the bay's snap zone; the cabinet's own, kept as `_home_slot`, is shut) and WHICH system it plays (`systemid` becomes the bay
kind's first). So a generic cabinet with an MVS bay plays Neo Geo and refuses JAMMA boards, and the other way round: the frankenstein.
Taking the bay away stops the game (`_on_cartridge_removed`) and the board STAYS in the bay; a bay that arrives with a board in it
makes the cabinet hear it (`_swap_cartridge_slot` calls `_on_cartridge_inserted` for a board already there, because a snap zone says
nothing about one that was there first).

**Two ways to be joined, never both.** (1) *Docked*: the cabinet's `BayMountZone` (a snap zone at the `BayMount` marker on the
compartment floor, built by `RetroSystemModelArcadeCabinet._build_bay_mount`) holds the bay rigid, so moving the cabinet moves it; the
door gates the docked bay's slot as it gated the old one (`ArcadeBayModule.set_gated_slot`). A FRESH cabinet seeds its own kind of bay
in the mount (deferred; never on a restore, which is the whole truth about what is in there), as an expansion's default occupant.
(2) *Cabled*: a `JammaCable` (`jamma_cable.tscn`, derived from the i.LINK lead; connector `jamma_plug`) between the cabinet's
`JammaPort` (its back, +Z out) and a free bay's (`JammaPort`, `Scripts/Objects/cables/jamma_port.gd`). `JammaCable._resolve` joins them
with `link_bay(bay, CABLE)`; a docked bay is never cabled, and a cabinet that has a bay takes a second one by cable only after the
first is out. A docked bay replaces a cabled one. The cabled bay's slot is never gated (no door in the way).
Both ends of the lead wear the JAMMA harness plug (RetroXR-models `generic/jamma-plug`, `imported-assets/connectors/jamma_plug`): the
56-way socket with its key at position 7, its origin on the slot's bottom (a board edge's tip, where every JAMMA port stands), and
its harness fanning UP off the numbered side into a 14 mm loom, so the rope leaves along the plug's -Y (`start_exit_axis`,
`end_exit_axis`): the Blast City and the Aero City stand their harness socket 85 mm in front of the converter's edge, facing it,
and plugs whose wires ran straight back would run through each other.

**A cabinet scene with no `BayMount` is the old format** and keeps the old behaviour (a `CartSeat` inside its bay): nothing breaks for a
mod's cabinet that drew its own.

**Phono IN on the bay.** Three sockets on the back (`VideoIn`, `AudioLIn`, `AudioRIn`, direction IN). A machine cabled to VIDEO IN shows
on the cabinet's screen while no board is running (`ArcadeBayUnit.external_picture`, found through `AvGraph.links_for`, asked when a
cord moves; `RetroSystemModelArcadeCabinet.host_picture`), in the picture's own aspect (the board's geometry describes the board).
**Sound is NOT routed yet:** the external console's audio goes wherever its own cord sends it. There is no BOARD/EXT switch: a running
board wins, otherwise the cabled machine.

**Saved** the cabinet's entry carries `"bay"` when the bay is docked and no `"cartridge"` (the board is the bay's); a cabled bay is
restored by the lead's plugs; the bay's entry carries `"board"`. `_restore_entry` restores the bay first, so the board lands in the
bay's slot and not in the cabinet's shut one.

**OWED.** None of this was run: the sandbox this was written in cannot load the GDExtensions, so only the baked scenes and the files
that need no extension were compiled. Run `arcade_bay_tests`, `arcade_tests` and `arcade_variants_tests` first. Netplay does not
replicate docking or the cable (each peer seeds its own default bay on a restored room's cabinet only when it is a fresh one; a
bay moved by hand is local until `EV_*` events are added), the external sound, a headset, a Quest, and the plug/port geometry (boxes,
estimates) are all still to do. The jamma plug is the i.LINK scene's with bigger boxes, not a measured connector.

## The game's art on the cabinet (2026-10-21)

When a board (or MVS cassette) goes into the bay, the cabinet dresses itself in the game's scraped art; pulling it
undresses it. **Marquee**: the WHEEL (a logo, with alpha), else the cover, else the baked title as before (the
`MarqueeTitle` Label3D is hidden only while a picture is up). **Sides**: the COVER on the outside of each panel.
Cover = the front of the scraped `box` (`ArcadeProfiles.board_art`), else the scraped `label`, else a RomM cover the
spawn menu already cached (`media/romm/<id>_s.*`, id found by file name in the platform's `.romm/index.{ids,fsnames,exts}`
sidecars, `ArcadeCabinetArt.romm_id`). **Nothing is fetched or scraped for this**: a game with none of them leaves the cabinet plain.

- **Slots** are baked by `gen_arcade_cabinet.gd` `_build_art` into every variant, hidden. `MarqueeArt` (child of `Marquee`, 6.8 mm in front of its
  face) is a UNIT quad with a `box` metadata (metres); `_hang` scales the NODE to the picture's proportions inside it (the QuadMesh is a sub-resource
  shared by every instance of the scene, so never resize the mesh). `SideArtL`/`SideArtR` are the side's own SILHOUETTE (`_side_art_mesh`, 0.5 mm outside
  the panel, normal out, UV 0..1 over the silhouette's bounds, the front on the right of the left flank and on the left of the right one) and FILL the
  whole flank: `_fill` crops the picture to the flank's `aspect` metadata (uv1_scale/offset, centred, what does not fit is cut, never stretched).
  Each puts a per-instance `material_override` on its slot. The extruded sides have no UVs and a BoxMesh cannot show one picture across a face,
  which is why these are separate meshes.
- **Hook**: `RetroSystem._on_cartridge_inserted` / `_on_cartridge_removed` call the model's `on_media_inserted(cart)` / `on_media_cleared()`
  (behind `has_method`; every drop, saved-room restore and re-dock reaches them through `_swap_cartridge_slot`). `apply_art(wheel, cover)`
  is the part a suite drives with its own textures (`ArcadeCabinetArt.test_art` hangs art on a ROM path without touching the data root).
- **Materials are StandardMaterial3D.** The marquee art takes `emission_texture` = its own picture, switched with `_light_marquee`, so it glows
  with the machine like the marquee did; the sides do not.
- **`MediaDimensions.load_media_image` searches every `RomLibrary.rom_dirs_for_system` folder**, not only the primary one: a game scraped
  from the `mame` tile has its art in `mame/media` while `arcade/` exists, is the primary, and is empty (the board's sticker could not find it either).
- A scene baked before the slots (a mod's cabinet) has no such nodes: the calls are no-ops.
- `arcade_variants_tests` `art/` (106 checks over the six variants: slots hidden and facing out, wheel/cover/fallbacks, power glow, ghosting, the real
  seat/pull path). Look: `DevTools/models/arcade_cabinet_probe` shots `artfront`/`artright`/`artleft` (`--rom=sf2.zip`, windowed). Measured with SF2's real
  wheel and cover (both sides read the same way round, so neither is mirrored). Headset, Quest and a game with only a RomM cover OWED.
- Not done: third-party consoles on the composite input; the scraper does not fetch marquee/screenshot art (`screenmarquee`, `ss`) and RomM's are not parsed.

### The DIP Switch tab and the "Cabinet Art" toggle (2026-10-21/22)

- **DIP Switch tab** in the cabinet's menu (`CoreOptions2D`, hidden on every other machine: `RetroSystem.has_dip_tab`, `populate_dip`). There is NO
  physical DIP button (a first version had one beside the power switch, reusing the reset button; it was dropped, the reset button is hidden again).
  What the tab holds depends on the core:
  - **MAME** has the "DIP Switches" screen on the game's own screen, so the tab is one button, "Open DIP Switches" (`RetroSystem.toggle_core_dip_menu`):
    it taps Tab, Down, Return into the core on port 0 (`DIP_MENU_KEYS`, libretro `RETROK_` codes, through the netplay key schedule like a keyboard;
    0.12 s held, 0.25 s apart) and the button then reads "Close DIP Switches", which taps Tab. MEASURED with `DevTools/cores/arcade_dip_probe` (sf2,
    `--keys=tab,down,return`): Tab opens MAME's menu (Input Settings, **DIP Switches**, Bookkeeping Info...), the sequence lands on the DIP screen.
    `_core_menu_open` is tracked, cleared on power-off; if the player closed the screen with Esc the next press opens the main menu, harmless.
  - **FBNeo** has no such screen (Tab, F2 and F3 do nothing visible, measured on dino). Its DIPs are core options (`fbneo-dipswitch-<game>-...`,
    `DIP_OPTION_MARK`), so the tab LISTS those rows, and only those, with the same stepper as the Options tab (the same `option_changed` path).
  - A core that publishes no DIPs, or a cabinet that is off with no options read yet, gets a one-line note. Another core's DIP screen is a row in
    `DIP_MENU_KEYS` once measured with the probe. Look: `DevTools/models/dip_tab_probe` (windowed). The tab's real behaviour against a running MAME
    through the in-room menu is OWED (the keys are measured through the probe; the tab calls the same code).
- **Cabinet Art** (System tab, on by default): off takes the wheel and cover off the marquee and sides (title back) whatever is in the
  bay, and on hangs them again from the textures kept (`_art_wheel`/`_art_cover`), with no second read of the disk. `RetroSystem.cabinet_art_enabled`
  is saved in the room as `cabinet_art` ONLY when off (a default room file does not change), restored before the model is built. The row is
  shown only when the model has `set_art_enabled` (`supports_cabinet_art_toggle`), through `CoreOptions2D.populate_system`'s two trailing arguments.


## Attract mode: a cabinet that is on shows its game instead of running it (2026-10-22)

`feat/attract-mode`. **ON by default** since 2026-11-01 (`AppPrefs.arcade_attract_mode`; Options > the toggle under "Override BIOS Boot Options"). It shipped
off, because a video decode per cabinet looked heavy and unstable, most of all on a Quest; in use it was neither, so its author asked for it on.
A player's saved choice still wins: `prefs.json` keeps the value it was saved with. Each cabinet has its own say over it (System tab > "Attract Mode": Follow global / Always on / Always off,
`RetroSystem.attract_override`, saved in the room as `attract` ONLY when not "follow").

- **When it applies** (`ArcadeAttract.wanted`, `RetroSystem.attract_applies`): the option is on for this cabinet, a board is in the bay (or its docked/cabled bay), no console is cabled
  to its A/V input (`external_picture_active`) and no netplay session is running. No game or bay: the cabinet behaves exactly as before ("No game inserted").
  `power_on` then does NOT call `StartContent`: it sets `RetroSystem.attracting` (`is_powered_on` stays **false**, which is what every "is a core running" reader means) and
  the cabinet's `ArcadeAttract` child shows the game. The power button reads STOP, the marquee is lit.
- **What it shows**: the video snap (`media/video/<rom>.mp4`, any of mp4/mkv/webm/avi/mov) when this build can PLAY one (`ArcadeAttract.can_play_video`: macOS has no libVLC), else the
  `title` image (the game's title screen; ScreenScraper's in-game `ss` stands in when it has no `sstitle`, never ahead of a real one), else the `wheel`, else the cover (`box` front, else
  `label`) -- `ArcadeAttract.resolve_media`. The scraper is asked for whatever is MISSING (`ArcadeAttract.missing_media`: the video when this build can play one, the title always), so a
  game with only a video still gets its title; a title that lands while the video plays becomes the still at once (2026-10-25: the title used to be asked for only when there was no video,
  so a build without VLC showed the wheel, a logo). A still costs nothing per frame. The screen module fits the picture at its OWN shape (`attract_picture_active`; the core's geometry says nothing yet),
  and `ArcadeCabinetModel.host_picture()` is where the swap happens.
- **When the game really starts** (`ArcadeInput.first_use`, one signal, handled by `RetroSystem.attract_first_use`, which sets `_attract_released` for ONE `power_on`): a coin that DROPS
  (`ArcadeCoinModule.coin_inserted`), a panel attached (`attach_changed`), or a gun/pad in a HAND (polled: `ArcadeInput.held_by_hand`; a gun lying in its holster is picked up by the
  zone, not by a hand, and a pad merely plugged in is nobody). The coin that started it is HELD until the game can count it (see "Coins wait for the game" below; it used to be
  delivered after a fixed 2 s of room time, which a board still loading or testing itself never saw).
  `ArcadeInput` keeps panels attached while attracting (it used to let go whenever `is_powered_on` was false).
- **Back to the attract**: libretro has NO game-over / back-to-title signal and neither MAME nor FinalBurn Neo expose one, so it is a plain idle timer
  (`ArcadeAttract.IDLE_SECONDS` = 120): nobody at the cabinet (no panel attached, no gun or pad in a hand, no coin) -> `RetroSystem.attract_return` stops the core and the attract
  resumes. Only for a core the attract started (`attract_session`); a game started with the option off is never put away. A player attached but standing still never times out (intended).
  An arcade game has no save to lose.
- **What it costs** (`ArcadeAttract.plan`, every 0.15 s for all attracting cabinets; nothing runs for a cabinet that is off or that the option does not apply to -- the node only exists once a cabinet has attracted).
  Reworked 2026-12-30: a Quest 3 player with ~30 cabinets reported that the room breaks down once half are on. **The room has `video_cap()` videos and no more**: Options > "Attract Videos at Once"
  (`AppPrefs.arcade_attract_videos`: a number the player types, as shipped 32 on a PC and 16 on a Quest, 0 = pictures only, `ATTRACT_NO_LIMIT` = its No Limit button), none of them farther off than "Attract Video Distance" (`arcade_attract_range`, 30 m as shipped, or no limit; seen or heard; one that plays keeps on for `RANGE_SLACK` 0.5 m more). The screens in view get them first, ranked by `weight` (distance, more the farther a
  screen is from the middle of the gaze, less while it plays, so two alike do not take turns); what is left goes to cabinets out of view within hearing (`MAX_AUDIO` 15 m, `HEARD` 4) for their sound; the rest show the title.
  - **A cabinet that plays keeps its place until it has been without one for `HOLD_MSEC` (1.5 s) on end** (`keep_places`, 2027-01-01), within the limit: the newcomer waits. A player's log
    (Quest 3, beta.4, about 30 cabinets, never more than three videos at once) had the two cabinets beside the game being played stop and start some twenty times in one game: each lean put
    another screen in view, and the place went at once. A limit turned down and a walk out of range still count at once. The log says the limits in force (`[Attract] the room plays ...`).
  - **With more screens in view than places, one with a wall or another cabinet before all of its glass comes after those in plain
    sight** (`_is_covered`: five rays, cast only then; 2026-12-31). It is ranked lower, never ruled out: with a place left it plays, so a
    window pane with a collider cannot switch a cabinet off.
  - **A paused player holds its decoder** (a Quest has `DECODERS_ANDROID` 16), so on a Quest only as many stay paused as those that play
    leave over, and a video waits for a decoder still being let go of (`_awaits_decoder`). A video that finds none is the CPU's for as long as it plays.
  - **A cabinet has a `VlcPlayer` only while it has a place** (wanted 0.3 s before one is opened; paused when it loses the place, closed after 8 s or when more are paused than play). Before, every cabinet opened one
    as it was switched on and started decoding, and was only paused by the next ranking.
  - **A player is opened, looped and closed on a worker** (`_hand_over`): while it is there the main thread does not touch it (`_vlc` is null, `_coming` holds the hand-over), and its last reference is let go on the main thread.
    `_exit_tree` waits for what is still in a worker's hands. The snap loops inside libVLC (`input-repeat`, allowed in `VlcPlayer.cpp`; a library built before that says `refused media option` and is opened again at each end, as it was).
  - **Its files are looked for, and its still decoded, on a worker too** (`load_media` -> `_search` -> `_show_media`): right after `start()` there is no picture and `_has_video` is false, so a test or a probe waits for the answer (`_workers_done`). Only a suite's `test_still` answers at once. What the scraper should fetch comes back to the machine the same way (`ask_missing` -> `RetroSystem.on_media_missing`).
  - What is in view is read through the real projection of each EYE (`screen_in_view`: a headset's two, asymmetric and far wider than a flat screen's, from `XRServer.primary_interface`; the camera's own on a desktop; a glass wider than the view, or half out
    of it, counts as seen; it must also face the head). Asked every frame of a cabinet that plays, by the ranking of the others. **Never rank by distance alone**: the first Quest build gave its ONE video to the nearest cabinet, which was not the one in front.
  - On a Quest a cabinet that only shows its game has a headset layer only within 1.5 m (`ArcadeScreenModule.ATTRACT_LAYER_M`): four of them at 0.6 ms each went to screens nobody was at.
  - Sound is ONE mono voice per playing cabinet (`SpatialAudioEmitter`, `speaker_separation` 0) at `VIDEO_VOLUME` 70% (at 100 it covered the cabinets that were running), pulled EVERY frame: the voice keeps a short queue, and a pull every 0.1 s left it dry (heard on the Quest as stutter).
  - A cabinet nobody has seen for `LINGER_MSEC` and that plays for its sound alone lets go of its picture (`VlcPlayer.set_video_enabled(false)`: the video track off, no decoder held); it is back 0.2 s after the glass is seen, at the sound's place, the last picture standing meanwhile (2026-12-31). Measured: performance.md, "Arcade cabinets in attract". A Quest 3 takes about 16 in hardware; past that they fall to the CPU and run late.
- **Scraping, on demand** (`ScreenscraperClient.extra_media` / `media_filter`, `AutoScraper.request_media`): the scraper normally fetches only wheel/box/label/manual. With the attract on, inserting
  a board that has no video asks for THAT game's `video` and `title` (ScreenScraper `video`, `sstitle`) -- arcade games only (`ScreenscraperClient._extract_media_urls` checks the system is arcade, `request_attract_media`
  checks `ArcadeProfiles.is_cabinet_system`), one request, only those two files, and only when Auto-scrape is on (no request leaves the app unasked). The cabinet reaches the scraper through the
  `attract_media_listener` group (`SpawnMenu2D.request_attract_media`) because the scraper lives in the menu, and is told when a file lands (`arcade_attract` group, `on_media_arrived`) so a still gives way to the video.
  A cabinet restored already switched on asks BEFORE the menu (and its scraper) exists, so a want with nobody to hear it waits in `ArcadeAttract.pending_media` and the menu takes it in `_init_scraper`
  (the first AppImage lost every such request: no cabinet scraped anything, 2026-10-22). A game already waiting for an ordinary scrape joins it (`ScrapeQueue.add_extra_media`, item key `extra`: fetches the usual art AND the extras);
  one already running does not. Every step logs (`[Attract]`, `[AutoScraper]`): "asking for", "auto-scrape is off", "file is not there", "already queued".
  **ScreenScraper files many arcade games under a SUB-system** (Point Blank answers as 155 "Namco Classics", `parentid` 75): `_parse_jeu` judged the game by 155 alone, found it no arcade game and dropped the extras without a word -- the second real run scraped nothing again. It is arcade/cabinet now by the system it answers under, that system's PARENT, or the system the scrape asked about (`_requested_systemeid`; `ScreenscraperSystems.is_cabinet_systemeid` adds the Neo Geo MVS). This also moves the LABEL of such games from the cabinet render (`support-texture`) to `support-2D`, which is what the board sticker wants. `video-normalized` (2.6 MB for Point Blank) is preferred to `video` (6.9 MB). Pinned by `scrape_tests cabinet_media/`; found by running the real parser on a saved real response, which is the way to check the next media type.
  **Reconsider this if video scraping is ever structured and switched on for everything**: it is deliberately narrow now to save data.
- **The power button is a SWITCH while the attract applies** (2026-10-23; `RetroSystem.power_is_switch` = `attract_applies()`, so only with the option on (or the cabinet forced on) AND a game in the bay): it stays DOWN
  while the cabinet is on (`VRButton.set_latched_pressed`), reads ON / OFF and is lit green when on, dark red when off (`POWER_SWITCH_ON/OFF`); otherwise it is the green START / red STOP it always was. It is redrawn when a board
  comes or goes, on `set_attract_override` and when the Options toggle changes (`refresh_power_switch`, called through the `spawned` group). **The room remembers it**: `attract_on` is saved ONLY while a cabinet whose button is a switch
  is on (attracting or running), `begin_attract_restore` marks the restored cabinet, the arrival of its board (`_on_cartridge_inserted`: the bay's own entry can come after the cabinet's) switches it on again into the attract, and
  `finish_attract_restore` at the end of the restore (`_report_restored`, sync and async) gives up on a cabinet that never got a board. So switching every cabinet on and saving the room finds them all showing their games when it loads.
  A cabinet a player had started for real (a coin) is saved as on too and comes back attracting, not mid-game. `arcade_attract_tests switch/`; picture `arcade_cabinet_probe --shots=switch` (windowed).
- **A game that will not start puts the cabinet back to showing it** (2026-10-24; `_return_to_attract_if_idle`): after `attract_first_use` starts the real game (a refusal at once -- a disc game with no disc, a missing BIOS -- ends `power_on` with nothing running) and from `_on_content_load_failed` (the core's refusal a moment later). The notice still says why. With the option off nothing changes. `arcade_attract_tests fail/`.
- Tests: `arcade_attract_tests` (groups `rules players media state screen use idle leave keep switch panel fail`; each case was broken and watched go red -- note a made-up ROM makes the core refuse and power the machine off a moment later,
  so the suite disconnects `content_load_failed` and reads `attract_session` in the `first_use` handler), `scrape_tests cabinet_media/`. How it LOOKS and SOUNDS is not in the suite.
- OWED: the Quest (what 3 videos cost, whether it could have more), a headset, listening to a far cabinet, a real ScreenScraper video download, two peers (attract is off in a session).

## Games with a disc: CHD, the CD-ROM bay (2026-10-24)

A few arcade games (MAME) need a hard-disc / CD-ROM image beside their board: `roms/arcade/thisgame.zip` and
`roms/arcade/thisgame/anything.chd`. **`ArcadeDiscs` (`Scripts/Data/systems/arcade_discs.gd`) is the one answer to
"what disc goes with this board"**: by NAME and PLACE (the folder beside the zip, never a table of games), so a hand-copied
pair works exactly as a downloaded one. A board needs a disc exactly when that folder holds a `.chd`.

- **RomM lists two entries** (the zip, and the folder as a multi-file ROM). **The list shows one, the zip's**:
  `RommCatalog.compute_hidden_flags(.., disc_folders)` hides a row with no extension whose stem a `.zip`/`.7z` row also carries,
  on the arcade platform ONLY (`ArcadeDiscs.applies`, a legacy `mame` reads as `arcade`); a folder with no zip beside it stays a row of
  its own. `disc_row_for(i)` answers the hidden folder's row for a board's. The badge count agrees (`index.meta.json` `disc_folders`;
  an index counted before it is recounted when warmed). The pairing uses the catalog's lowercase stem sidecar, so a set name with a dot
  in it would not pair: MAME's never have one.
- **Download / delete take both.** The row's download (and its tap) queues the zip and then the folder (`_enqueue_game`; the
  downloader runs one at a time). The folder unpacks INTO `roms/arcade/<folder>/` whether or not RomM's archive carries the folder name
  (`_archive_plan(.., prefix)`; `romm_tests prefix/`), and merges no gamelist row (the board's stands for it). Delete removes the zip,
  the cache group of the folder and the folder (`ArcadeDiscs.delete_for`). A board whose disc is gone (cache eviction is per group, so
  it can happen) offers "Download the disc" instead of the bin: the game cannot start without it.
- **Tapping a game that has a disc opens a choice**, Spawn JAMMA Board / Spawn Disc (`_show_arcade_game_choice`), instead of spawning
  at once. The disc is a `RetroDisc` under the `arcade` systemid with the `.chd` path: `_has_box_size()`/`_apply_cart_model` keep it off
  the board's PCB model and box (`CART_SIZES["arcade"]` is the BOARD's). `ArcadeDiscs.is_disc_object` is the test everywhere; **a disc
  must never be accepted where a board stands** (`ArcadeBayUnit.accepts_board`, `RetroSystem._accepts_media`).
- **The JAMMA bay is one block with a CD-ROM bay under it** (`gen_arcade_bay.gd`: `DriveCase`, a `Deck` node carrying the old shelf, board
  seat and sockets lifted by `DRIVE_H` 50 mm; the origin is still the floor, so docking is unchanged). Only the JAMMA kind has one; mvs,
  laserdisc and discrete do not. `DiscSeat` is the slot's mouth: `ArcadeBayUnit._build_drive` puts a snap zone there and hands it to the
  same `MediaSlot` a console's slot is (the disc rides in flat, label up; 85 mm in so a 120 mm disc is wholly inside a 300 mm drive).
  **EJECT** (`EjectButton`, a `VRButton` on the face) is `toggle_eject`: the disc rides to the mouth and waits, half out, grabbable;
  pressed again it is drawn back. A parked disc is NOT read (`get_disc()` is null). The bay's pointer box is set back 10 mm from the face
  or it hides the button from a ray. The LED lights while a disc is in.
- **The cabinet will not start a disc game without both halves** (`RetroSystem.arcade_disc_gap()`, checked in `power_on` and, a
  moment after a board or disc arrives, announced once through the machine's toast): board only -> "This game also requires a Disc,
  please insert Disc."; disc only -> "...requires a JAMMA Board, please insert JAMMA Board."; the wrong game's disc -> "This Disc
  belongs to another game...". The delay (`DISC_GAP_DELAY`) is so a room being restored, which seats the board and the disc in turn, is
  not told a game is missing the half that arrives a frame later. Attract mode needs no disc (it runs no core); the coin that starts the
  real game does. **A restored room saves the disc in the bay's entry** (`"disc"`, only while loaded).
- **A disc folder already on disk is not fetched again** (`RommDownloader.disc_folder_on_disk`): the worker first asks RomM for the folder's
  file list (names, sizes, `folder_files_of`) and, when every file is under `<folder>/` at that size, registers the cache group and finishes
  at once (a board deleted and downloaded afresh, a disc copied in by hand). Sizes only (a CHD is a container MAME checks itself); an
  unreachable server or an empty list downloads as before. `romm_tests held/ again/` (the second runs the worker against a server that only
  answers the file list and would hang if it asked for the content).
- Tests: `arcade_bay_tests disc/` (each case was broken and watched go red), `romm_tests disc/ prefix/`.
- OWED: a real RomM holding a game with a CHD (the layout of RomM's multi-file archive is handled either way, never seen), a real game
  with a CHD in the core (which MAME sets need which file is MAME's), the look of the drive in a headset, the Quest, netplay (the disc is
  not sent; since 2026-11-03 a session REFUSES a peer whose disc folder differs, by name and size: `netplay.md` "Arcade cabinets"),
  cache eviction pairing the two groups.

## Cost of a cabinet (2026-10-24)

`arcade_mesh_census` counts a cabinet's parts. **Godot's default CylinderMesh is 64 sides and 4 rings, 768 triangles for a button 3 cm
across, and a cabinet has dozens of them, each a draw call, in a room that may hold twenty cabinets in attract.** The generators'
`ArcadeGenUtil.cylinder` now gives a part the sides its size can show (12 at 1.5 cm up to 40 at 5 cm, one ring) and the stick ball is
24 x 12: a cabinet went from 86,184 to 21,072 triangles (64,680 before the CD-ROM bay and the button rims), draw calls unchanged (226;
the bay and the rims added 28). Re-bake every `gen_arcade_*` after touching the helper. What is left is draw calls, not triangles:
merging the small parts of a panel is the next lever, and nobody has measured the room of twenty on a Quest.

### The insides of a shut cabinet (2026-12-30)

A cabinet draws nothing of what is inside it while every door, tray and lift-off panel is shut (`ArcadeInsides`, one a machine,
made by `RetroSystemModelArcadeCabinet`: the generated Morphing ones and the ones built from a model alike). Nothing is listed:
**a part is hidden only if, from its outermost points, 48 ways out are ALL stopped by the shell** (`sealed`, on a worker), so the
VGA cord that comes out through a New Net City's back stays, and a new mod needs nothing. See-through materials stop nothing; the
floor under the cabinet does.

- **It is hidden at the rendering server (`instance_set_visible`), never by `visible`**, which saves, snap zones and `ShadowMerge` read.
- Back at once when a hinge or drawer signals or a cover drops; within 0.25 s for what has no signal (a door posed by a save, the
  cabinet carried, a head put through the shell). Hidden again a second after all is still and shut. A hidden part that moves is drawn by itself.
- A hinge with a throw under 30 degrees (the main switch's rocker) is not a door. The log says which part keeps a cabinet open.
- A cabinet's own shadow proxy is never hidden: it stands within the walls and its shadow falls outside.
- `form_changed` starts it over. Meshes the caches do not know are read back one surface a frame.
- **A test that asks the server must give each mesh a `custom_aabb`**: the headless server has no mesh bounds.

`arcade_insides_tests`; `DevTools/perf/cabinet_insides_probe` (windowed, `--model=`) photographs the shut cabinet from 96 places with
each part a color of its own and fails on a hidden part that
shows more than 100 pixels of 490,000. What does show is seams a pixel wide round panels (27-82 pixels at most), and on the Aero City
one small opening under the deck where a bit of the board bay is seen in 1 picture of 96: the dark wall behind it is seen instead. Figures: performance.md. Headset and Quest OWED.

Three things set cabinets asking over and over (2026-12-31; in a room of sixteen only 9 to 11 ever settled): a neighbor's side within the
bounds (a part is counted only if its middle is inside the cabinet's own box), bounds stretched to the spawn place by a hidden
`top_level` outline (`_mesh_bounds_in` leaves those out), and every hidden part looked at each time (an eighth a look now; a loose
thing, a board, coin or cord, still every time).

**A screen on a headset layer is seen through a hole that lies ON its glass, and the glass is one of the walls** (2027-01-01, "videos are
cutting out mid game": a player at Asteroids Deluxe on an Aero City). `ScreenLayer`'s hole was asked about as a thing inside, was sealed by
the curved glass it lies on, and was hidden: the bare recess showed, the game went on, and the next layer brought the picture back for a few
seconds. An Aero City and a Blast City (bulging tubes) had it, the Morphing one (a flat glass) did not. A hole says what it is now
(`ScreenLayer.META_HOLE`, set in `hole_over`) and is left out. `arcade_insides_tests` box; on a Quest 3 `attract_room_probe --stand
--model=xenu.aerocity:cabinet`: 608 of 860 frames with no picture without it, none with.

**What the log says of it**: `[ScreenLayer] Screen of <machine> (<rom>) has NO PICTURE: something hid the hole…` (the server is asked once a
second, `_check_holes`, as a node hidden there still says visible; on a worker, since waiting for the server cost the main thread up to
5.9 ms on a Quest), how long it lasted once it is back, a reason on every `down:`, and
`[Arcade] … also out of sight, not of its own model: <names>` for what a cabinet hides that is neither its own nor in a body.

### A shut cabinet is drawn joined (2026-12-31)

On a headset (the mobile renderer) what is left of a shut, still cabinet is drawn as a few meshes (`ArcadeJoin`, asked by
`ArcadeInsides`): **80 draws to 20 for one, 1,021 to 268 for sixteen**. Opaque parts with no texture and no glow become ONE mesh whatever
their colors (color in the vertices, metal and roughness in a small shared map, `PropLighting.META_FINISH`); the rest one mesh for each material that several
surfaces wear. Nodes keep their place and `visible`; the server is told, as for the insides.

- **What moves in play is a piece apart**, by `ShadowMerge.MOVER_WORDS`: at the first movement (`ArcadeControlModule` calls `stir`) the real
  parts are drawn, and they are joined again a second after they rest where they were. A part that moves and was not known to is found within
  two seconds and drawn by itself from then on.
- **A part that swaps its material, or that another script draws on, sets `ArcadeJoin.META_OUT`** (the screens, the lens, the A/V LED).
- `PropLighting.authored(mi, i)` is the material the owner gave; only one marked `META_MADE` is a translation of ours. Taking any
  ShaderMaterial for one left the screens dark.
- `ArcadeJoin.enabled = false` is the switch for comparing, `forced` joins on a desktop for a suite. `arcade_insides_tests` `join/`;
  `arcade_mesh_census --join=<dir>` photographs both. What differs is hairlines where two panels' edges meet.

## Buttons (2026-10-24)

A button on the deck is the cap AND a flange of the same colour round it (`<name>Rim`, a short cone 22% wider than the cap, fixed): the
cap sinks into it when its bit is held (`CAP_PRESS` 6 mm, the flange 5 mm proud), as a moulded pushbutton does. The cap tapers a little
toward its top. `gen_arcade_cabinet.gd _cap`; the control module still finds only `BtnN` and `Start`.

## A cabinet is carried and dropped like everything else (2026-11-13)

The floor rectangle (`GroundPlacement`, 2026-10-24: aim a held cabinet at the floor and a release stood it there, upright, facing
the player) and the see-through ghost while held or moving (`_set_ghost_materials`, a screen-space dither) were removed at the
owner's request: a cabinet now behaves like any other object in the hand and falls where it is let go. It keeps its low center of
mass and spin damping.
`ground_footprint` / `FOOTPRINT_META` stay as the description of the form's base (the form tests read them).

## The cabinet follows the game in its bay (2026-10-22)

A fixed panel (stick + six buttons, x2, two coin doors) is wrong for most games. `ArcadeGameProfile`
(`Scripts/Data/systems/arcade_game_profile.gd`) says what THIS game needs and the modules draw only that: a one-player game has no second
panel, a two-button game two caps, a gun game no stick, a one-coin game one door, and FBNeo's own words on the caps. **Only what is DRAWN
follows the game; the input is never filtered**, so a cap hidden by a wrong guess still plays from a controller or the keyboard.

- **Two sources, the second wins where it speaks.** (1) MAME's `-listxml`, boiled down by `Tools/arcade/gen_game_index.py` into
  `ArcadeGameTable` (28,701 romsets / 1,328 profiles from MAME 0.289, 299 KB as one string constant; a profile is `p<players>c<coins>b<buttons>w<ways>:<kinds>`,
  kinds `joy twin stick paddle pedal gun touch dial ball btn other`, then since 2026-10-25 the attributes of the cabinet the game came in: `r` the
  monitor's rotation, `s` its screens, `g` its light guns, `t` its form, `o` a cockpit's roof, `f` a gun pedal, `a` one panel for alternating players,
  `v` the game reads a service / test switch (MAME's `<input service="yes">`: 14,977 of the 28,701 romsets, Silent Scope and Street Fighter II among them,
  Time Crisis and Pac-Man not), `m` the tube's class, and since 2026-10-26 `h` (a dial that is a steering wheel: Bad Lands), `n` (a stage's arrows when not four: DDR Solo's six) and `i` (which rhythm
  controller a `music` cabinet has: `ideck ipopn iguitar idrums itaiko iconga`); every clone tied to its parent (`sf2=sf2ua`, `sf2ce<sf2`); the lists and which of it is MAME's are in the
  script's docstring. `python Tools/arcade/gen_game_index.py mame0289.xml`, the XML from the release's `mame0289lx.zip`, checksum-verified against
  its SHA256SUMS). (2) The core's `SET_INPUT_DESCRIPTORS` through `Libretro.GetInputDescriptors()` (`[{port, device, index, id,
  description}]`; the C++ already stored them in `InputHandler::m_devices`, nothing read them). `RetroSystemModelArcadeCabinet._poll_descriptors` asks twice a second from power-on until the
  first non-empty answer.
- **MEASURED (`DevTools/cores/arcade_descriptors_probe`, one core per process): FBNeo describes THIS game** (sf2: 14 pad ids per port named "Weak Punch" ... "Coin"; dino: "Attack",
  "Jump"), **MAME describes the whole RetroPad for every game** (160 rows, all 16 ids, "A", "B", "Joy Left"). So a port that publishes all sixteen ids is ignored
  and the table stands. FBNeo calls pad id 2 **"Coin"**: that CONFIRMS `ArcadeProfiles.COIN_BIT` = SELECT (it was a standard guess). The ports and
  caps follow the descriptors when they speak; `ptblank` and `hotd` give FBNeo no descriptors at all (not its games), so the table does it.
- **Where it applies.** `on_media_inserted` for the `arcade` family only (the Neo Geo, Daphne and DICE cabinets keep their own panels); an unknown romset leaves the cabinet whole.
  `ArcadeControlModule.apply_profile` (panel, stick, caps, labels), `ArcadeCoinModule.set_door_enabled`. A panel the game does not use is out of the pointer's reach
  (`ArcadeModule.set_pointable`) and refuses `set_attached`. A coin door uses `VRButton.set_interactive`.
- **Labels** are printed on the DECK, not on the caps (a cap is 31 mm and tilts away; words on it were unreadable in the first picture): the monitor-side row of caps is labelled above, the
  rest below (`_mean_cap_y`), or the top row's words land on the bottom row's caps. Two lines of six letters (`ArcadeGameProfile.shorten`). The panel's cap order is the historic bit order
  (B A Y X L R), so a fighter's kicks and punches are not in a tidy row: the labels make that visible, they do not change it.
- Tests: `arcade_tests game/` (profiles: table, descriptors in both flavours, the control leg of MAME's generic pad; cabinet: caps, panels, doors, labels, board out). Mutation-tested
  (`button_visible`/`panel_visible` forced true: 7 cases red). Picture: `arcade_cabinet_probe --shots=game` (windowed).
- **Since 2026-10-25 the cabinet also takes the game's SHAPE** (its panels, guns, cockpit or stage, its monitor): "The cabinet takes the shape of the game" below. What this section
  describes is still what a cabinet does inside its form, and all of it a cabinet does that has no row to follow (a mod's, an unknown romset). The Quest is OWED: Android was not rebuilt, so `GetInputDescriptors`
  does not exist there until it is (the cabinet does not check `has_method`: rebuild both targets).

## Coins wait for the game; RETURN gives one back (2026-10-25)

A coin is a pulse on SELECT; a board that is still loading or running its power-on tests never sees it. **A coin the game cannot count yet
is HELD** (`ArcadeInputState.CoinEscrow`): the one that starts a game from the attract, and any put in while the core is still coming up.
They go in once the core has run **one wait, the same for every game, in its own frames** (`ArcadeProfiles.COIN_WAIT_SECONDS`, 4 s at the core's
own rate `GetDeclaredFps`, counted in `Libretro.GetFrameCount`, emulated frames, so a slow load or a Quest running below full speed waits as long
as the game does). MAME does not say when a game counts a coin; **the table holds no boot time per game** (there was a per-driver estimate, `k`,
until 2026-10-25: nobody had measured it, so it went), and 0 would let a coin in on the first frame. One at a time, a pulse and `COIN_GAP_SECONDS`
apart (a game counts the EDGE). **START lets them in at once** on a game that has run `COIN_MIN_FRAMES` (a player who knows the game is up), and START itself is
held back until the credit has landed and `START_AFTER_COIN_SECONDS` more: a START tapped meanwhile is queued and sent once, after it. The
slot's lamp blinks while a coin is held. (`GetFrameCount` is the bridge's own counter, which the pace trace reads too; a bridge without it would count the room's time instead.)

The coin door's RETURN cap is a button (`ArcadeCoinModule.return_pressed`): it gives back a HELD coin, which drops into the cup with a rattle
of its own (synthesised, `rattle()`). A coin put into a switched-off cabinet rolls straight out; switching off with coins held rolls them all
out. **Nothing a game has counted comes back**: no core has a refund input, and on the hardware the button is mechanical (it frees a jammed
coin). `arcade_attract_tests coins/`, `arcade_tests input/ game/ coin/`, the probe's `--shots=return`. OWED: real cores (does 4 s hold for a
CPS3 or a NAOMI on Flycast, which take longer?), the Quest, a game that counts coins on a level rather than an edge.

## The cabinet is built from a spec (2026-10-25)

`ArcadeCabinetBuilder` (`Scripts/Objects/arcade/arcade_cabinet_builder.gd`) builds a cabinet's nodes from a SPEC, a Dictionary
(`ArcadeCabinetSpecs`, `Scripts/Data/systems/arcade_cabinet_specs.gd`): the body (`shape`: `upright`, `wide`, `racer`), the look, the bay
kind, a panel per player, the coin doors, front sockets or guns, what stands in front. **The same code bakes the shipped scenes**
(`DevTools/gen/gen_arcade_cabinet.gd` is a thin wrapper now; `ArcadeParts` holds the primitives, `ArcadeGenUtil` delegates to it) **and builds a
form again in the room** (`build_form`). The baked scenes were re-baked and diffed with the unique ids normalised: identical but for 1-ulp float
noise, so they were left as they were. Every top-level node a form owns carries `FORM_META`; the bay, the JAMMA socket and the composite input
are built only when baking and never rebuilt (a board, a docked bay, a cord and the power button hang on them). The baked scene names its row
(`VARIANT_META`), which is how a cabinet in the room knows its own spec. **Change a part in the builder, then re-bake every variant; never
hand-edit a cabinet scene.**

## The cabinet takes the shape of the game (2026-10-25)

`ArcadeCabinetSpecs.for_game(base, profile)` turns the cabinet's own row and the game's profile (`ArcadeGameProfile`, from the table) into the
spec of the cabinet the game came in; `RetroSystemModelArcadeCabinet.morph_to(spec)` builds it in place of the one standing. A game that wants
exactly what the cabinet is (Street Fighter II in the generic cabinet: two panels of six, two doors) gets the cabinet's own row back and
**nothing is rebuilt** (`_same_form`). The look (body colour, trim, marquee, title) and the bay are the cabinet's and never change.

- **Players and panels** (`layout_panels`): a panel per player, each the kind of control the game has (`panel_kind`: two sticks `twin`, a
  trackball `ball`, a paddle `dial`, `buttons` alone, else a `stick`) with exactly its buttons (`button_grid`: a row of up to three, Neo Geo's
  arched four, three over two, two rows of three). Two players stand where the generic cabinet's always did (the layout reproduces its numbers
  exactly, which is what keeps a six-button two-player game from rebuilding); three to six make the BODY wider (`body_width`: the panels' span and
  8 cm, at least 30 cm of deck a player: 0.90 m for three, 1.20 for four, 1.92 for six, as the real ones were: Konami's four-player was 1.2 m,
  the monitor in the middle and the marquee as wide as the body). **Never a plate with wings on a standard upright**: that was the long ugly bar
  of 2026-10-25 and its wings are gone. A form never rebuilds the bay (it is baked with the cabinet, `door_width` is the door's own, 0.60 m on the
  generic one), so a body wider than the door is closed beside it (`LowerFaceL/R`); the same closes a gun cabinet's 0.90 m front. Coin doors stand
  under their player's panel when there is one for each (a game with fewer slots, Cotton 2's two, spreads them over the body), and so do the pad
  sockets (otherwise spread over the apron). `arcade_form_tests wide/`. **An alternating game** (the table's `a`: Pac-Man, Donkey Kong, Kuri Kinton) has ONE panel in the middle, labelled
  1P, and a momentary START labelled 2P beside it, which is player 2's START (MAME reads player 1's controls for both turns on an upright).
  A front socket per player, up to the four ports a machine has (`socket_count`).
- **Coin doors**: as many as the game has coin slots, no more than it has panels, up to four, each to its own player's port (a game with more
  doors than panels still has each door's coin sent: `ArcadeInput._door_ports`). One for an alternating game.
  **A door the new form has not takes its coin entry unit with it** when that is the cabinet's stock one; one set for another coin (the player's choice)
  is set down in front (`ArcadeCoinEntries.release_held`). Both were set down until 2026-12-30, and a load stands the cabinet in its OWN form before its
  board is in, so a one-door game's second door was seeded and lost on every load: one more unit on the floor each time, and the save kept them.
  `arcade_coin_entry_tests` loads a room twice with Pac-Man (one door) and TMNT (four) in the cabinet. Units already on the floor of an old save stay.
  **A board that turns the cabinet into another one (`rebuild_system`) sees to them the same way**: each cabinet says when its doors are built
  (`ArcadeCoinEntries.doors_built`), and the old one's units with no door on the new one are released, "stock" being the OLD cabinet's coin. Until
  2026-12-30 they lay loose inside it: two of the TMNT cabinet's four, each time another game turned it back into the Morphing Cabinet. The release is
  deferred, so a four-player board's own form is built first and its doors take theirs.
- **The monitor** (`screen`: `ArcadeCabinetBuilder.tube_for`): stood on its side for a vertical game (the table's `r`), several side by side for a
  game with several screens (`s`), and of the game's class (`m`: 19 inches before 1985): the body's own tube is its `inches`
  (upright 25, wide 40, racer 27; a CRT's picture is about 87% of its class), and a game's is scaled from it, then made to fit the glass the
  body has, whole, never squashed. The screen module's `glass_size` follows, so the picture is fitted to the tube it is in.
  **A monitor on its side gets its own body, `tate`** (2026-10-25, `ArcadeCabinetSpecs.shapes()`): the upright's lower body, deck and 27 degree
  lean with the glass 0.65 m up the slant instead of 0.51 and the marquee above it (1.92 m tall), and a 0.48 x 0.36 tube (a true 25 inch
  class) stood up, 0.36 x 0.48 m. On the upright's glass a tate game's picture was 0.30 x 0.40 m, floating in a landscape recess; that was
  the whole complaint ("the screen does not adapt to the game"). **The window is cut to the tube in every build**: the pane is the tube and
  3 cm round it (`Glass`, so the picture is seen through a tall narrow opening or a small one), and what is left of the front is the
  cabinet's OWN board (`FrameSide*`/`Frame*`, the body's colour, not the black recess the first bakes had), so the shape of the picture is the shape
  of the opening. The five baked cabinets were baked again for it (the node ids in a scene are drawn at random each bake, which is the
  whole of the churn in the diff). `arcade_form_tests` group `tate/` pins it: every body is one silhouette (glass edge and marquee meet at
  its corner, the height is the top), the tall body is the upright's with a longer glass up the same slope, which games get it, the window
  is the tube and 3 cm, and a board pulled gives the upright back.
  **A wide body gets a picture to match** (2026-10-26, `ArcadeCabinetSpecs.wide_picture`, `arcade_form_tests picture/`): three and four player cabinets
  were drawn on a deck 0.9 to 1.5 m wide with the upright's own 0.44 x 0.33 m tube, a picture 49% of the body (3 players) down to 29% (4 players
  with four buttons) where a two-player upright's is 67%: "Cadillacs and Dinosaurs and Turtles in Time have a mini screen". The picture now takes
  `PICTURE_SHARE` (58%) of the body's width, never less than the upright's, never more than the glass holds with its 3 cm of black round it
  (`PICTURE_FRAME`): up to a 29 inch class the body stays the upright; past it the **`tall` body** (the tate body with the glass `TALL_EXTRA` = 0.10 m
  longer again, 0.75 m of glass, 2.01 m of cabinet, a 0.77 x 0.58 m / 40 inch class at most; `ArcadeCabinetSpecs.lengthened` derives it, so a change
  to the tate body is a change to this one). A monitor on its side keeps the tate body however wide the panels make it.
  | players x buttons (stick) | body | picture | share |
  |---|---|---|---|
  | 2 (any) | 0.66 | 0.44 x 0.33 | 67% (as before) |
  | 3 x 2 (Cadillacs and Dinosaurs) | 0.90 | 0.52 x 0.39 | 57% (was 49%) |
  | 3 x 3 (Alien vs. Predator) | 0.98 | 0.58 x 0.43 | 59% (was 45%) |
  | 4 x 2 (TMNT, Turtles in Time, Simpsons, Captain Commando) | 1.20 | 0.69 x 0.52 | 57% (was 37%) |
  | 4 x 3 (Gauntlet Legends) | 1.29 | 0.75 x 0.56 | 58% (was 34%) |
  | 6 x 3, two screens (X-Men) | 1.92 | 1.54 x 0.58 | 80% (was 46%) |
  What the research does and does not say (`research/multiplayer_cabinets.md`, `research/seat_cabinets.md`, web summaries only, nothing opened in full): real
  four-player cabinets were about 0.93 to 0.94 m wide (TMNT's panel 0.94 m, Gauntlet Legends 0.93 m with a 25 inch tube), about 47% picture; **no source
  gives the monitor of Cadillacs and Dinosaurs, TMNT or the Simpsons**, and X-Men is two ordinary CRTs joined by a mirror into one double-wide picture,
  size unknown. So the 58% is a proportion (a bigger upright, not a small screen in a long box), not a measurement. **The deck itself is wider than the
  real one**: `PANEL_PITCH_MULTI` is 30 cm a player where TMNT's panel was 23.5 cm; tightening it is a separate decision (hands, sockets and coin doors
  follow the pitch). **Mounted-gun cabinets** (Operation Wolf, Beast Busters, Line of Fire, Rail Chase 2) were given a 25 inch tube in the 40 inch
  frame of the wide body (`screen_inches` lacked `FORM_GUN_MOUNTED`); they have the body's whole 0.72 x 0.54 m now, as every other gun cabinet.
- **Guns** (`gun`, `gunm`, `rifle`): the WIDE body, as many guns as the game has light guns (up to 3), START alone for each. `holster`: hung on
  the apron (one gun on the right, as Time Crisis's); `mounted`: resting level on a post on the deck's front edge, aimed at the screen (one in the
  middle: Operation Wolf's Uzi, Terminator 2, Beast Busters' three); `rifle`: one rifle on a taller post in the middle (Silent Scope, Golgo 13),
  `Scenes/Objects/peripherals/arcade_light_rifle.tscn` (`gen_arcade_gun.gd -- --variant=rifle`: the pistol's grip, trigger and cord boss in the
  same place, so the cabinet seats and cords it with the pistol's numbers; a barrel, a forestock, a stock and a scope tube; its muzzle stops 3 cm
  short of the glass). **A gun on a post is FIXED to it** (2026-10-25: it used to be taken off the post like a pistol and put back; the real ones
  are bolted to the cabinet and only turn in their housing): see "Guns on a swivel" below. **Pedals only where the game had them** (`f`: Time Crisis): one under each gun, or one in the middle for one gun;
  each its player's button 2 ("The pedal"). Three guns put the coin doors either side of the middle holster.
  **Every shooter is one, MAME's own typing or not** (2026-10-26): MAME files a light gun only where its driver reads one, so Time Crisis 3 and 4
  and Vampire Night (a System 246 driver that declares no controls at all, so no profile existed and the cabinet stayed an upright), House of the
  Dead III and 4, Ghost Squad, Virtua Cop 3, Let's Go Jungle, Ninja Assault and the Atomiswave hunters (a joystick panel) and Alien3, Jurassic Park,
  Gunblade NY, Rail Chase 2 (analog sticks, like Terminator 2) and World Combat's 4P sets (two buttons in MAME: its gun axes are an undefined TODO there) were plain uprights. `UNTYPED_GUNS` in `gen_game_index.py` names them, by parent
  romset, with their form and number of guns; MAME's own `g` wins where it counts guns, and a driver with no `<input>` is given a profile
  (players and coin doors to a gun). `arcade_tests game/` pins a roster of 69 shooters (the form and the pedal), and a census over the whole
  table: **no profile that names a light gun is left an upright** (bar five whose "gun" is a hammer, a seat or a stage: `odd`).
  **A gun MAME reads as an analog stick is also the pad's left stick** (`ArcadeGameProfile.aims_as_stick`: a gun game with the `stick` kind):
  libretro-mame binds `IPT_AD_STICK` to the pad's LEFT stick and a light gun to the light-gun device alone (`ah_assignmenthelper.cpp`, `input_retro.cpp`),
  so a rifle or a mount sending only a light-gun position aimed nothing in Silent Scope, Terminator 2 or Operation Thunderbolt. `ArcadeInput._gun_axes`
  sends `LightGun.last_aim` (the light gun's own coordinates; y grows downward in both) as `alx`/`aly` on the gun's port while the gun is in it.
  Not run against a core (none in the sandbox): that a game reads the aim there, and the sensitivity, are owed.
- **A sit-down driving cockpit** (`race`; `ArcadeCabinetBuilder._build_cockpit`): the `racer` body (a lower monitor, leaning back, its middle at
  1.1 m for a SEATED driver) and in front of it, clear of the bay door's swing, a platform, the seat, a dash holding the wheel, the gas and brake
  pedals in the footwell, a gear lever by the right hand and START on the dash; a ROOF over the seat for the Model 3 twins (`o`: Scud Race, Le
  Mans 24, Daytona 2...). The driver's controls are ONE controller (Player1, taken hold of at the wheel), as a panel is.
  **The seat is a seat** (2026-10-25, `CockpitSeat`, seats.md "A cockpit's own seat"): press the cushion to sit; **the eyes are at the height of
  the middle of the glass** (1.12 m: the `racer` body is built for it; MAME says nothing of where a driver sat, so the screen is what a seat is
  fitted to) and a sitting adult's eye height (0.72 m, the racing seat furniture's) above the cushion; you get up beside it on the driver's side.
  **The monitor stands under a HOOD** (2026-10-26, the shape's `hood`): the platform and the dash must start where the bay door's swing ends (0.80 m
  out), which put the glass 1.6 m from the seated eyes and made the picture fill 16 degrees of the view ("the screen is too far or too small", After
  Burner). The `racer` body's glass now starts at the front lip of a shelf (0.34 m deep, 0.80-0.88 m up: over the door, never in it) so the
  wheel stands 0.36 m from the glass's lower edge and the eyes (`SEAT_Z` 1.58) 0.96 m from the picture: 26-28 degrees, a real cab's about 30. **Anything
  that moves the seat, the dash or the glass must keep that**: `arcade_form_tests hood/` measures the distance, the angle and that nothing stands in the line
  of sight. The hood and the glass's wedge are SOLID (`solid_boxes` -> `SOLID_BOXES_META` -> the model's collision, the glass cut into four steps along its
  slope) but are NOT a pointer box: over the coin doors one would stand between a laser and their slots (`reach/`). The cabin's walls carry the glass's line
  up to the roof and down to the platform. `DevTools/models/arcade_cabinet_probe --forms=daytona` takes the view from the seat (`formseat_`).
  **The pedals** (both gun and driving) are real-pedal shaped since the same day: a gun pedal is a pressed-steel base with a cheek each side of
  the hinge pin, a tread hinged at its heel (toward the player) with its toe toward the screen raised 22 degrees, a matt black ribbed rubber face and
  a toe lip, and a boot and a cord to the cabinet; a driver's two are organ pedals on one axle over a footplate with a heel mat, brake (left) the
  wider pad, rising 32 degrees toward the screen. Every proportion is an estimate: no photograph of Namco's or Sega's pedals could be fetched
  from here (the egress proxy). `arcade_form_tests pedals/`.
- **A sit-down flight cockpit** (`fly`: After Burner II, G-LOC, Galaxy Force II, Space Harrier, Thunder Blade, Night Striker, 41 romsets, 2026-10-26; `arcade-cabinets.md` 2b is the catalogue):
  the driving cockpit's platform, dash and seat, with **a stick between the knees** (`StickPivot`, a frame standing up, a 30 cm shaft, the first two buttons on the grip's head) and **a throttle lever by
  the left hand** (`ThrottlePivot`, the next two buttons on its knob) for a game whose driver reads a Z axis (the table's `z`, read out of the driver sources by `Tools/arcade/cockpits.py`), in
  a **cabin** where the game's had one (the table's `q` flag `c`: slanted side panels, a roof running forward over the monitor, five lock-on lamps). `q` is also read by the driving
  cockpit (Out Run, Power Drift, Super Monaco GP, which MAME's DIP calls "Moving") and by the gun rides. **What MAME's Cabinet DIP offers (Moving, Cockpit, Deluxe) says a sit-down cabinet existed even when its
  factory setting is an upright**, which is why Out Run was filed `stand` before. The throttle is the right stick's Y (forward up), and **stays where it was left** (`ThrottleGrab`: a hand moves it, and the
  larger of the lever and a pad's right stick is what is sent).
- **A moving base** (`MotionPivot`, `q` flag `m`): the platform, the dash, the seat, the controls and the cabin of a cockpit are one node that `ArcadeControlModule.tick` tilts about the platform's centre:
  banked into the turn (4 degrees at full stick or wheel), nosed up with a pull or the gas (3 degrees), eased at 4 a second, level again when the run ends. **Options > Cabinet Motion** (`AppPrefs.arcade_motion`):
  automatic (on at a desk, off in a headset), always, never. `CockpitSeat` carries a seated player with the seat (`SeatSitting.follow`: position only, the view never turns with the base; seats.md). The
  base is driven by the stick and the wheel, not by the game: the API gives the cabinet nothing of the game's own motion.
- **A driving cockpit with guns** (`racegun`: Lucky & Wild, 2026-10-26; `arcade-cabinets.md` section 2): the `race` cockpit with TWO seats, a driver on the left (wheel and pedal) and a gunner on the right, 0.90 m wide,
  a START at each end of the dash (the gunner's is player 2's own controller) and **a gun each in a holster on the dash's face** (`gun_style` `dash`: a plate, a cup and a strap, the cord into a grommet beside it). The
  game is filed by hand (`RACEGUN` in the generator) because no MAME control says "a driver and a gunner"; `is_gun()` and `is_driving()` both answer for it. `arcade_form_tests racegun/`, `seat_tests pair/`.
- **A bench for a ride** (`bench`: Rail Chase, The Lost World, Jurassic Park, Line of Fire): a platform in front of the guns (which stay on the deck) and a seat a gun, two at most, side by side on it
  (`CockpitSeat`, eyes capped at 1.20 m: a 1.33 m glass would make a stool). It does not move.
- **A stand-up driving cabinet** (`stand`: Pole Position, Out Run, Final Lap): the wheel stands out of the panel, a gear lever beside it, and the
  two pedals on the floor in front, clear of the bay door (the real ones were on the kick panel: the door is there). **Road Blasters' is a yoke** (2026-10-27, the table's `yhelm`, `arcade-cabinets.md` 9.2d): a bar with a grip at each end, 135 degrees
  each way, A / X and B / Y of the holding hand its two buttons, one gas pedal, caps for buttons 2 and 3 only (`u23`); its three "cockpit" sets are the seated cockpit with the same yoke.
- **A ride-on bike** (`bike`: Hang-On, Harley-Davidson, Manx TT): a motorbike on a stand in front of the `racer` body; it LEANS with the steering
  (`LeanPivot`), the rider takes hold of it at the bars. **The saddle is a seat** (2026-10-26, `RiderSeat`, a `CockpitSeat`: press the saddle to sit, the eyes 0.68 m above it, 1.05 m from the
  picture, getting up onto the floor beside the stand): **NOT on the part that leans** (a bike that leaned its rider 14 degrees would swing a head 30 cm; the rider's body does the leaning),
  and **no pointer box over the saddle** (the machine's boxes stop under it: a box over it would stand between the laser and the cushion). A bicycle's saddle is one the same way (`cycle`).
- **A ride-on bicycle** (`cycle`: Prop Cycle, 2026-10-25): a bicycle on a stand in front of the WIDE body (its own 40 inch tube: a rider's head is above the saddle),
  one controller taken hold of at the bars. `BarsPivot` turns and tips with the LEFT stick (X steers 28 degrees about the stem, Y tips the grips 12; pulled toward the rider is DOWN),
  `CrankPivot` pedals with the RIGHT stick's Y, up being forward and the deflection the pedalling SPEED (MAME's `AD_STICK_Z` "Cycle Pedal"; libretro-mame binds it to the right stick's Y);
  START on the bars' clamp. The pointer box of the stand stops under the bars or a laser could not reach their grip.
- **A rider standing on a rocking board** (`skate`, `snow`, `ski`: Top Skater, Alpine Surfer, Alpine Racer and Ski Super G, 2026-10-26; `arcade-cabinets.md` 2f): the WIDE body's big screen at standing height and, 0.84 m out, a stand with a plate rocking on a lengthwise axle
  (`LeanPivot`, leaned by the steering as a bike is) carrying a skateboard, a snowboard or two skis and a rail the rider holds (posts, side rails and a crossbar in front with START on it, 1 m above the floor). The rail leans with the plate and its grips are what a hand takes
  (`BarsGrab`, as a bike's bars: sideways 15 cm is a full lean); **the bars' middle is the middle of the two grips**, so a full throw is within the let-go distance. One rider a machine, no seat, no collision; the pointer box is the stand's and stops under the rail.
- **A hologram window** (`holo`: Time Traveler): the upright with its monitor's picture `HOLO_DEPTH` (30 cm) behind the glass at the far end of a black tunnel cut to the window, a plinth
  in front of it for the props (the real cabinet threw its CRT's picture on a curved mirror; the picture is drawn where the image appeared).
- **Two levers in one slot** (`slot`: Panic Park): the tall body (a 33 inch class screen, table `m33`) with a `SlidePivot` carriage on a shared `SlotRail` for each player (red and blue), `SLOT_TRAVEL` 14 cm either side of where it
  rests, so that both reach the middle and neither passes it; the lever's position is the left stick X (an analog position: MAME's port has `CENTERDELTA(0)`). The handle is a flat dome 9 cm across
  and START a big round button in the player's colour.
- **A dance stage** (`dance` four arrows, `pump` Pump It Up's five panels, DDR **Solo's six**: the table's `n6`): the wide body, a square of nine 30 cm panels per dancer (one or two),
  a safety bar behind each; each dancer's arrows belong to that player's panel (`Pad<Dir>` sink with the directions, Pump's `Btn1..5` with the
  buttons; Solo's up-left and up-right corners, on the screen's side, are `PadUpLeft` and `PadUpRight`, MAME's buttons 3 and 4: ksys573.cpp's `ddrsolo` ports name them "P1 Up-Left 1/2" and
  "P1 Up-Right 1/2"; which panels were the real six is the research's: the four arrows plus up-left and up-right), taken hold of at its START on the deck.
  **The platform is 10 cm high (`STAGE_H`, 2026-10-27; it was 2 cm, which sank into a floor that was not dead flat and left the arrows half buried: the base may clip at its foot, the arrows
  may not), with the panels flush on its top, and it is walked on or stood on** ("Feet and the standing seat", `arcade-cabinets.md` 9.2b).
- **Music** (`music`, the table's `i` says which) has a controller of its own for six instruments: a beatmania deck (turntable and five keys, a deck a player), pop'n music's nine domes, a GuitarFreaks guitar a player, DrumMania's five pads and the
  bass drum's pedal on the floor, a Taiko drum a player (four zones, sectors of a ring) and Mambo a Go-Go's three drums of three pads (`ArcadeInstruments`, `ArcadeCabinetBuilder._build_instrument`, `arcade-cabinets.md` 2c). The panel has ten buttons
  for them (`ArcadeProfiles.BUTTON_COUNT`: MAME's buttons 7 to 10 are the pad's L2, R2, L3, R3, an estimate), a cap may move its own way (`press_offset`) and a fingertip zone may be a sector (`sector`).
  **The remaining rhythm games** (beatmania IIDX and III, Keyboardmania) **and the unique cabinets** (`odd`) are uprights until they have a module of their own: `arcade-cabinets.md` lists each with MAME's own control names.
- **What the panel shows moving** (`ArcadeControlModule.show_state(mask, axes)`, fed the axes now as well as the mask): a wheel turns (left stick X,
  else LEFT/RIGHT, 120 degrees to lock), the gas and brake tip with R2 and L2 (MAME's PEDAL and PEDAL2, which the extension sends as digital
  buttons: it does not answer ANALOG_BUTTON), the lever with button 1, a bike leans, a trackball rolls, a second stick leans with the right stick
  or the face buttons (Robotron's fire stick is the diamond), a dancer's arrows sink. Eased, and a settled part is not written again.

**How a form changes** (`RetroSystemModelArcadeCabinet._request_form` -> `morph_to`):
- **A form is built on a stage that is NOT in the tree and moved onto the cabinet whole** (`ArcadeCabinetBuilder.build_form`). A node scripted
  AFTER it entered the tree never runs its `_ready`, and a baked scene never shows it (its scripts and properties are saved, so `_ready` runs
  fully set up on load): the grip that makes itself pointable in `_ready`, the coin slot and RETURN buttons, a hinge. Built directly under the
  cabinet, as the first morph was, every panel, wheel, bike bar and coin button a morph built was DEAD: it could not be aimed at, lit or taken
  hold of, the RETURN gave nothing back, and only the baked cabinet's could (found 2026-10-25: Cotton's panels, every wheel; `arcade_form_tests
  reach/` casts a laser at every panel and coin button of every form). Never `set_script` on a node that is already in the tree.
- **Deferred and coalesced**: built at the end of the frame, once; never inside the callback that asked (a snap zone handing over a board does it
  while the tree is busy with the nodes it moves: removing a form there failed with "Parent node is busy"). **Never under a running core**: its
  ports and the guns on them are in use; a form asked for then is built when it stops (`on_power_off`). The attract runs no core, so a board in
  an attracting cabinet changes it at once.
- What hangs on the parts follows: the attached panel lets go (that panel is gone; `ArcadeInput.rewire`, coins held stay held), the guns on the
  old holsters are unplugged the way a hand would (`RetroSystem.before_cabinet_form`: the port is unbound, the core told) and freed, and after the
  build (`after_cabinet_form`) the port zones go on the new sockets, a pad in a socket the form does not have (or one a gun now takes) comes out,
  the guns of the new form are built and plugged in, the collision and pointer boxes are laid again (removed first: `configure_collision` and
  `_build_pointer_shapes` run again on every morph), and the art and the game's profile are hung again.
- **No collision for what the form adds** (a cockpit, a stage): a player walks into a cockpit and sits on their own chair, steps onto
  a stage with their own feet. Those parts are POINTER boxes (`FORM_BOXES_META`, aimed at they are the cabinet, to hold and carry) and the footprint
  (`FOOTPRINT_META`, a Rect2 in x/z: a cockpit's base reaches 2 m forward).
- **Pulling the board gives the cabinet its own form back.** A clone takes its parent's form (the table gives it the same key).
- **There is no shooting cabinet row** (held on the menu, the Morphing Cabinet offers one as a shape; the `arcade_cabinet_lightgun` row, scene and variant were removed 2026-10-25): a gun game in the generic
  cabinet's bay makes it one. The laserdisc gun cabinet stays: Daphne is not MAME, so nothing tells the generic one what the game is.
- **There is no switch for it in the room** (the shape is picked as it is spawned: "Spawned as a shape", below; the System tab's "Cabinet Shape" was removed 2026-10-25, with its `cabinet_shape` key in the room): the cabinet
  always follows the game. A cabinet baked from no row (a mod's) keeps its form, and the model keeps `set_morph_enabled(false)` as a seam for the
  tests and the probes, which look at what the profile alone hides.
- **A mod's look that keeps the morph is a DRESSING** (2026-11-02, `ArcadeDressing`, `ModApi.dress_arcade_cabinet`, `docs/modding.md` "Dressing the
  arcade cabinet"): paints, hidden parts and instanced scenes laid over the builder's parts BY NAME, matched by the cabinet's baked `variant` and the
  form's `shape`. `ArcadeDressing.apply` runs in the model's `_ready` and in `morph_to`, each time BEFORE `_collect_modules`, so the marquee the
  model lights is the dressed one: a mod's marquee material is shared by every cabinet, so `_collect_modules` gives this cabinet a copy
  (`arcade_own_copy`) before it touches emission. A paint goes where the builder put its own (`material_override` on the sides and stick balls,
  else a surface override), never on the mesh's material, which a baked scene shares. A scene is a child named `ModDress_<id>` and is never
  added twice: the bay is not rebuilt by a morph and is dressed again after one. Never saved, never on the wire. `arcade_dress_tests`.
- **Netplay**: the form is derived from the board, so two peers build the same one (it decides whether a port is a gun or a socket);
  `arcade_netplay_tests form/` builds it on two cabinets with different local settings. The host's DIP switches and the disc manifest go with
  the game (`netplay.md` "Arcade cabinets"). Not measured with two peers.
- Tests: `arcade_form_tests` (groups `specs layout build board reach guns ports input animate running boxes footprint bezel odd seating hood scope racegun grip stage helm`; `arcade_tests game/`
  switches the shape off through the seam and keeps testing the hiding). Mutation-tested: 19 breaks of the code, each turned a case red (the first pass found eight
  that did not, among them a duplicate collision box Godot had renamed out of the count and a freed gun that compared equal to null). Pictures: `arcade_cabinet_probe --forms=sf2,pacman,tmnt,...`
  (windowed; `form_<romset>.png` and `formside_<romset>.png`).
- **The test games asked for** (none run here: no ROMs, no cores; each has its own entry in `arcade-cabinets.md`): `timetrv` is `holo`, `propcycl` `cycle`, `panicprk` `slot` (Panic Park is NOT
  working in MAME 0.289), `sscope`/`sscope2` the rifle (NOT working in MAME 0.289: its two displays arrive as one frame, the monitor shows the first and the scope's lens the second, "Several screens"), `finalap3` a sit-down cockpit (the real one is a
  twin: two seats, two screens; MAME runs one unit), `kurikint` an alternating upright (one panel and a 2P START).
- OWED: a headset (taking hold of a wheel, a stage under the feet), the Quest (building a cockpit at run time on device), real cores for which pad ids the
  driving and dance games read, two peers, the twin cockpits (Final Lap 3, Daytona's linked twins) and the multi-screen games on a real core ("Several screens").

## Spawned as a shape (2027-01-01)

Hold the Morphing Arcade Cabinet on the Arcade card and it asks which cabinet to spawn: "Follows the Game" (as a plain press gives) or one of 29 shapes,
each a form the cabinet already takes for some game (`ArcadeCabinetShapes.ROWS`: an id, a name and the romset whose cabinet it is; nothing new is modelled).

- **They are the row's `variants`** (heading `variants_heading`, "Cabinet Shape"), so the card, the tile's Q / E turn, MAKE DEFAULT, the pictures, the save and a
  session's spawn are the ones a console's colors have: the shape is the machine's `model_variant`. **The ids are PERSISTED.** A mod that overrides the cabinet's row brings
  a cabinet with no row to morph from, and its row lists no shapes.
- **Built before the machine is wired** (`apply_variant` -> `_stand_form`, the model's half of `morph_to`): ports, guns and collision are made for it once, as for a
  baked cabinet. Going through `morph_to` there would hang every gun twice.
- **A picked cabinet keeps its shape and all its parts** whatever board goes in (`_keeps_shape`: `apply_profile(profile, true)`, every coin door), and no mod's cabinet for the
  game takes its place (`_swap_target`). A game from the very same kind of cabinet brings its own version (`own_version`: Out Run's cockpit in "Sit-Down Driving"), and
  the board out, the shape picked stands again. Never for an upright, whose player count is what was picked, nor for a `fixed` row (three screens, the ring, the bench).
- **The player's choice can be one a game cannot be played on**: a gun cabinet has no pad sockets, so a joystick game in it has no joystick.
- `arcade_shape_tests` (`rows/ stand/ keep/ save/`). A headset, a Quest and two peers OWED.

## The monitor's look: the Monitor tab (2026-11-07)

`arcade_screen.gdshader`'s two settings a player would want, `scanlines` and `gain` (Brightness), are on the
machine menu's **Monitor** tab: the same tab a Game Boy calls LCD (`core_options_2d.gd` `populate_screen_settings`,
rows built from the model's `screen_param_specs()`, titled by `screen_settings_title()`). The values live on the
CABINET MODEL (`ScreenSettings`), never on `ArcadeScreenModule`: a morph builds a new monitor, and
`_collect_modules()` hands it the look again (`_apply_screen_look`), its bank's wings too. A scope's lens takes the
brightness and never the scanlines (it is an eyepiece). Per cabinet, saved as `screen_params` (changes only), not
sent in netplay, as a TV's CRT settings. `fit_scale`, `view_rect`, `quad_aspect` and `scope_reticle` are the game's
geometry, not tastes, and stay off the menu. `arcade_form_tests --only=monitor`.

## Several screens: where each one goes (2026-10-26)

**The core hands over ONE frame.** libretro-mame draws the first of the game's views that shows EVERY screen (`render_target::view_for_screen`, `render.cpp`): the layout the driver names
(`GAMEL(...)`'s last argument, else `set_default_layout(layout_...)` in its machine configuration, the configurations it builds on followed), else what MAME generates
(`Left-to-Right`: every screen in a unit square, a 4:3 one 1 x 0.75, a rotated one 0.75 x 1, 1% apart). So a two-screen game arrives as two pictures in one frame, and which part is which
is the LAYOUT's. `Tools/arcade/layouts.py` reads that out of MAME's driver sources and `.lay` files (`<MAME src/mame> <-listxml>`, output `layouts.json`, committed) and
`gen_game_index.py` writes it into the table as `c`: each screen's `x,y,w,h` in the layout's own units, in screen order, `c0,0,4,3/4.03,0,4,3` for two side by side, `c0,0,4,3/0,-3.03,4,3` for the second
over the first. `ArcadeGameProfile.screen_rects()` / `screen_frame()` / `frame_aspect()` / `screen_part(i)` (as fractions of the frame, y down) read it; 356 machines have it, none of the table's
multi-screen games is without (a view that nests its items in groups or repeats, like the CES golf machines', is not evaluated and falls back to the generated one).

| MAME layout (the first view with every screen) | frame w:h | romsets | the cabinet |
|---|---|---|---|
| `dualhsxs` Dual Side-by-Side (and the generated Left-to-Right for two) | 2.68 | 175 | the tube is two screens wide, the body at least 1.0 m; a four-player pair (Run and Gun) grows to take 80% of its body |
| `playch10`, `dualhuov` Dual Under-Over (PlayChoice-10, Mega-Tech) | 0.66 | 104 | a portrait tube in the `tall` body (0.38 x 0.58 m, two screens over one another) |
| `dualhovu` Dual Over-Under (Punch-Out!!, Hang Pilot, Armwrestling) | 0.66 | 13 | the same |
| `cdi` Main Screen + LCD (Quizard) | 1.24 | 17 | a 0.78 m body, the tall glass |
| `triphsxs` and kin: Darius, Ninja Warriors, TX-1, Buggy Boy, Race Drivin' Panorama, Driver's Eyes | 4.0 | 18 | a 1.1 to 1.6 m body (a racing housing widens, there is no taller glass for it); the driving ones are **a bank of three monitors turned toward the player** (below) |
| `firebeat` Dual Side-by-Side of portrait screens (Keyboardmania), `default-rr` | 1.51 | 5 | the tate body, 0.85 m |
| the custom ones: `nbmj8688` (a mahjong table: a screen with two LCD strips), `rocknms`, `spbactnp` (two stacked), `spdheat` (2 x 2), `ppsatan`, `aquastge`, a five-screen row | 0.46 to 6.7 | 27 | each in the shape of its own frame |

**The tube takes the shape of the frame** (`ArcadeCabinetSpecs.tube_for`, `screen.aspect`): n screens' worth of glass in the frame's shape (area-preserving: the old "n screens side by side" for
two is the same 0.88 x 0.33 m), scaled down whole if the glass cannot hold it, never squashed. **The body follows it** (`screens_body`): the first of upright, `tall` (the tate body with the glass 0.10 m longer) whose
glass is tall enough, and wide enough for the pictures between its sides; a pair over one another (PlayChoice-10: 56 romsets, Mega-Tech 48, Punch-Out) fits the usual 0.66 m. Before, every multi-screen game was drawn as "n
screens side by side" whatever its layout: the 120 stacked ones got a 2.7:1 tube for a 0.66:1 frame, a picture a third of the glass. `arcade_form_tests screens/`.

**Silent Scope puts its second screen in the scope.** `hornet.cpp`'s `sscope` configuration (every Silent Scope, 44 romsets, builds on it) has `lscreen` 512 x 384 and `rscreen` 768 x 236 "for scope", in that
order; the layout is `dualhsxs`, so the frame is 8.03 x 3 units with the monitor's picture in the left half and the scope's in the right. The table says `l1` (the lens is screen 1). The monitor shows the left half
alone, 4:3 on the wide body's whole 0.72 x 0.54 m tube; the rifle's eyepiece (a cup flaring to 10 cm) carries a 7.4 x 5.5 cm screen (`ScopeScreen`, baked by `gen_arcade_gun.gd --variant=rifle`, facing the eye) that shows the right half.
`ArcadeScreenModule` does the cutting with the shader's `view_rect`, found by name among the cabinet's parts, **and only while the core's frame is the shape the table expects** (`crop_applies`, 4%): any other
view (a layout of the player's own artwork) shows the whole frame on the monitor and a dark lens, rather than the wrong part. Every Silent Scope set is `MACHINE_NOT_WORKING` in MAME 0.289, so none has been
seen to run; the cut is made from MAME's layout numbers, not from a picture. Golgo 13's rifles (and Silent Scope EX's, `sscopex`) have one screen and no second one to show, so their scope is a
DIGITAL one: the lens shows the part of the monitor's own picture the rifle points at, 3 times (`scope_zoom`, `ArcadeScreenModule.follow_rect`; `arcade-cabinets.md` Silent Scope), in a round field with a reticle.

**A bank of monitors turned toward the player** (2026-10-27; TX-1, Buggy Boy's sit-down sets, Race Drivin' Panorama, Driver's Eyes: the table's `dfan`). These four are cockpits whose three screens were three separate
monitors on one panorama, and the glass of the cockpit was one flat wide picture, the way Darius's and Ninja Warriors' mirror makes one: a player asked for the side screens to face the driver and not stand flat in a row like a widescreen. `ArcadeCabinetSpecs.bank_layout` stands three monitors, each as tall as the tube and as wide as ITS part of the frame is in the frame's own shape (`tube.y * frame aspect * part width`): the centre one
square to the glass, **a wing each side hinged on the centre one's edge and turned in by `BANK_YAW_DEG` (30 degrees: TX-1's side screens are "tilted 30 degrees" in a Wikipedia summary, which does not say which way; in is
the way a bank wraps round a driver and the only way the outer edges stay in the window)**, so the centre monitor is set BACK behind the glass by `max(wing width) * sin(yaw)` (19 cm for 4:3 monitors 0.48 m wide) and the
outer edges stand on the plane a flat picture would. Each is in a dark case behind its picture, along the picture's OWN normal (a wing's case pushed straight back in the cabinet's frame has its face in front of the
picture: the first build showed two grey boxes where the wings were, found by looking, and `arcade_form_tests bank/` now measures it). `ArcadeScreenModule` lights them: `bank_parts` (left, centre, right, the profile's
`bank_parts()`, sorted by where each stands in MAME's frame because Race Drivin' Panorama's first screen is the middle one) and `bank_frame_aspect`, and **only while the core's frame is that shape** (`crop_applies`, 4%: a
layout the table did not foresee shows the whole frame on the centre monitor and the wings stay dark, the scope's rule); the wings' own materials (`CabinetScreenL`, `CabinetScreenR`) take `view_rect` and `fit_scale` when
the frame's shape changes, not every frame; attract, a picture from another machine and no picture at all put the wings out. The generator marks the bank (`BANK` in `gen_game_index.py`) and also makes the sit-down Buggy
Boy sets a cockpit (MAME's descriptions "(cockpit)"; the Junior stays a stand-up). **Not built**: Darius and Ninja Warriors as separate monitors (a half-silvered mirror merges them into one picture; one wide glass is
that picture), Cyberball 2072's four-player cabinet tilted 45 degrees with a strip between (one summary, no source), a tilted Run and Gun / PlayChoice / Punch-Out pair (nothing says the pair was angled), a mirror at all.
`arcade_form_tests bank/` (42 checks), `arcade_tests game/`; picture `--forms=tx1,buggyboy,racedrivpan,driveyes` (the probe feeds a frame of three coloured test cards, one number of bars each, so which monitor shows which is unmistakable).

OWED: a real run of any of it (Silent Scope does not run in MAME 0.289; a PlayChoice-10 or Mega-Tech could be tried with a core and the ROMs), a headset to look into the scope, the real cabinets' monitor sizes (no source
gives them; the pairs are drawn at the class of two upright tubes), and whether the real scope's LCD showed the whole second screen (the lens shows all of it).

## Bezels (2026-10-25)

**The scraped bezels are not taken.** ScreenScraper's six bezel types (`bezel-4-3`, `bezel-16-9`, `bezel-16-9-v`, `bezel-4-3-v`, `bezel-16-9-cocktail`,
`bezel-4-3-cocktail`; PNG, each with the hole as `posx posy posw posh` on a 1920x1080 or 1024x768 canvas) are community overlays for a TELEVISION:
captured responses for different games all carry posx 246 / posw 1431, one 16:9 template with a 4:3 hole, and no entry says who made it or from what.
The Bezel Project is the same (measured: sf2 and 3countb share one generic CRT frame with the game's art laid into its wings). A cabinet in a room
already has the frame round its tube; what it wants is the print on the real cabinet's glass.

**MAME's artwork is that print**: a zip (or a folder) per romset (Mr. Do's scans, the progettoSNAPS "Official" pack), whose layout (`<set>.lay`, else
`default.lay`) names each picture, where it stands and where the screen is, and whose credits say whether the bezel was SCANNED ("Scanned bezel provided
by Mr. Do") or drawn ("Realistic bezel by ...", "Custom Widescreen"). `ArcadeBezel` (`Scripts/Objects/arcade/arcade_bezel.gd`) reads the player's
`<data root>/artwork/` the way MAME does: the romset's own, else its PARENT's (the game table ties every clone to its parent now: `tokens_of`,
`ArcadeGameProfile.parent_of`, 6.5 KB more). Of a layout's views it takes the bezel round the screen (the old `<bezel element>` item, or a version-2
`<element ref>` drawn over the screen or named bezel; a picture under the screen is a backdrop), passes over a widescreen or cocktail view and a 16:9
canvas, and takes nothing when the credits call the bezel drawn. The hole is the screen's bounds inside the bezel's. Loaded off the main thread
(a scan is several MB of PNG; every task is waited for once it is done, or Godot aborts at exit), kept at 1024 pixels on its longest side.
The screen module hangs it just behind the glass, scaled so the hole holds the whole tube and centred on it, cut to the monitor's opening; the black
frame makes way while it hangs (`ArcadeScreenModule.set_bezel`). "Cabinet Art" off takes it down; pulling the board too; a morph hangs it on the new
tube. **Nothing is downloaded and nothing ships**: the art is the games' makers', and Mr. Do's terms forbid reproduction for sale.
Not read: `<group>`s and `<repeat>`s of version-2 layouts (a bezel inside a group is not found), overlays and backdrops, the marquee art in the
pack, the Arcade Database's `url_image_bezel` (unknown origin) and its artwork previews (a screenshot with the bezel composited in: no hole).
`arcade_form_tests bezel/`. OWED: a real Mr. Do pack (none was available here), how one looks in a headset, the Quest's decode time.

## Unusual cabinets (2026-10-25)

Moved to `arcade-cabinets.md` (2026-10-26): the seven named games one by one, every form that is built, what a MAME control becomes in libretro-mame, and every cabinet that is not built, with the
survey this section held, and each control's name read in MAME's own driver sources.

## Guns on a swivel (2026-10-25)

**Silent Scope's rifle is fixed to the cabinet and turns about its pivot; so are Operation Wolf's Uzi, Terminator 2's and Beast Busters'** (the
`mounted` and `rifle` forms). Verified against what could be read: the search summaries the research could reach say the rifle is "affixed directly to
the cabinet" (Giant Bomb's wiki: "a hefty plastic rifle fixed onto the machine itself"; KLOV/MOG: "a sniper rifle fixed to the cabinet") and that the game
"learns where it points from the analog hard mount beneath it"; none of them says it comes off, and Operation Wolf's is "a fixed swivel mounted light gun
controller attached to the cabinet". What no source gave: the mount's type, its travel in degrees, its height and the cabinet's dimensions. **Every
number here is an estimate** (the web research for this was blocked twice: the egress proxy refuses the arcade sites, and the search budget of the turn was
spent), and a photograph of the real cabinet is still wanted before the 3D structure is called faithful.

- **How it is built** (`ArcadeCabinetBuilder._gun_mount`): a post on the deck's front edge, a collar and a BALL on its head (no cradle: a cradle's cheeks
  were in the way of a turning gun), and the `Pivot<n>` marker at the ball's middle, which the gun is bolted to; `Holster<n>` is where the gun's origin
  lies at rest, a rifle's grip 25 cm behind the pivot (a pistol-shaped gun's 8 cm), so the gun's body lies in the same place as before.
- **How it is held** (`LightGun.fix_to_mount`, `constrain_grab`; RetroSystem calls it for a gun with a mount instead of building a well): the gun has NO
  snap zone, is `FROZEN` on release (it never falls, never goes anywhere), cannot be called from afar and ignores a second hand. A hand that takes it
  turns it about the pivot: **the grab driver asks the gun where the hold puts it** (`XRToolsGrabDriver`, a RetroXR patch before the pose is pushed:
  `constrain_grab(destination)`), and the answer is the gun with its pivot on the post and turned by yaw (40 degrees either way) and pitch (12 down, 28 up) to
  where the hand aims it, never rolled. A VR hand holding a RIFLE turns it by where the hand IS (the lever: the barrel runs from the hand through the pivot,
  so a few centimetres of the hand are a few degrees, as on a real stock); a hand within 18 cm of the pivot, a short gun, and the desktop (the camera's way)
  go by the way the hand points. Let go, the gun stays as it was aimed and goes with its cabinet (`LightGun._physics_process` pins it to the mount while no
  hand holds it). Carried off by the hand it cannot be: the pivot stays on the post whatever the hand wants (`arcade_form_tests mount/` drives the real
  grab driver with a hand two metres off).
- **Every fixed gun aims by its TRAVEL in a headset** (`MountAim`, `LightGun._update_aim`): the ends of its yaw and pitch are the picture's edges, as the real mount's
  potentiometers read. A ray from the barrel cannot do it: the glass is almost above the post (59 degrees up against 28 of travel), so it met only the bottom edge. The
  rifle had this from 2026-10-29; the short guns kept the ray until 2026-12-30, and each of a pair (Terminator 2, Operation Thunderbolt) reached its own bottom corner and
  was off screen elsewhere. The desktop still aims by the camera. `arcade_form_tests mount/` turns the guns of a two and a three gun cabinet to the ends of their travel.
- **A gun freed in a hand takes its driver with it** (2026-11-11): the driver is the gun's SIBLING, and it went on calling the freed gun's `constrain_grab`,
  which a release build does not check -- the Quest crashed in `Object::_call_bind` (tombstones 2026-11-09). `XRToolsGrabDriver._physics_process` now frees
  itself first thing once its target is gone (`[Grab] driver ...` in the log); `arcade_form_tests mount/` frees a held light gun (a debug run of the old
  driver logs `Cannot call method 'call' on a previously freed instance`, which fails the run).
- **Not changed:** a pistol in a holster is still taken out and carried (Time Crisis, Point Blank, House of the Dead), and its well still puts it back where it
  was let go near. The cord follows the gun's cord boss as before.
- **What a fixed gun looks like** (2026-10-27, the spec's `gun_scene`, `ArcadeCabinetSpecs.GUN_SCENES`, the table's `y` on a gun game): the pistol by default, else `stick` (Rail Chase's: a joystick-like handle)
  or `blaster` (Laser Ghost's: a 40 cm gun with a laser imaging unit on its back). Each is the pistol's scene with its own parts (`gen_arcade_gun.gd --variant=stick|blaster`) and the SAME cord boss, grab point and cord, so
  the mount, the wells and the cord route need nothing of their own; the post's height and how far ahead of the grip the swivel is depend on the shape (`_gun_mount`: blaster 16 cm and 22 cm, stick 10 and 5, pistol 13 and 8, rifle 20 and
  25) so the muzzle rests short of the glass (`arcade_form_tests guns/` measures it). A gun game whose player also works a stick (`j`: Gunbuster) has a stick and two buttons beside each gun, and those
  bits reach the core on the gun's port (`_gun_stick_bits`): `arcade-cabinets.md` 9.2c.
- **Owed:** a real hand on a real headset (the lever's feel, the travel, how the hidden controller reads); a second hand on the forestock; that the 2-screen game
  shows its second screen in the SCOPE and not beside the main picture (the cabinet draws two tubes side by side for `s2`); photographs of the real cabinet.

## Service switches (2026-10-25)

**TEST and SERVICE stand in the compartment, on the side opposite the power switch** (`ArcadeServiceModule`, kind `service`, baked with every
cabinet; the module contract grew one kind, additive as the contract says). Every JAMMA cabinet had them, inside the coin door or on a bracket in
the cabinet: TEST toggles the game's own operator menu (a Silent Scope cabinet wants it to set the scope up) and SERVICE puts a credit in without a
coin. They are VRButtons that stand up out of the compartment's floor as the power switch does (at x -0.22 and -0.12 against the power switch's +0.17), so a
hand or a laser reaches them from above once the door is open; a small bracket carries them and a legend lies flat in front of each.

- **When they are there.** MAME says whether the game reads a service switch: `<input service="yes">` in `-listxml`, the table's `v`
  (`ArcadeGameProfile.has_service`). A game that reads none has them taken away and out of the pointer's reach
  (`ArcadeServiceModule.set_enabled`, from `apply_game_profile`, as an unused coin door is); no game, or one the table does not know, shows both.
  MAME's `tilt` is not a switch a player works (a pendulum in the cabinet) and is not built.
- **What a press does** (`RetroSystem.press_core_service`, then `ArcadeServiceKeys`). **What the core calls it is believed over a guess**: the
  descriptors (`Libretro.GetInputDescriptors`) are searched for words that say test (`Test`, `Diagnostic`, `Service Mode`) or service (`Service`,
  `Service 1`, which are never the test input), joypad ids and keyboard keys only. A pad id is held on its port for 0.12 s through the cabinet's input
  (`ArcadeInput.tap_pad_bit`, so a gun port gets it too); a key is tapped through the same path the DIP screen's keys take (`_tap_core_keys`, netplay-aware).
  A core that names nothing gets MAME's own keys: F2 (`IPT_SERVICE`, Service Mode) and 9 (`IPT_SERVICE1`). No core running, nothing is pressed.
- **The words are white, outlined in black** (2026-10-26: they were near-black on the grey bracket and could not be read), and **a second bracket in front of
  the two carries the operator's SELECTOR**: LEFT, DOWN, UP, RIGHT and ENTER (`LeftButton`...`EnterButton`, five VRButtons at z 0.305, 4.5 cm apart). Most games'
  test menus are worked with the first player's stick and button 1 (a JVS I/O board had its own Up Select, Down Select and Enter for the System 23 games), and a
  cabinet with a wheel, a gun or a dance stage has neither: the selector sends one tap of the first player's direction, or of button 1 for ENTER, on port 0
  (`ArcadeServiceKeys.selector_bit`, `RetroSystem.press_core_service`, through `ArcadeInput.tap_pad_bit`: a gun port gets it too). Sega's menus want TEST to
  select and SERVICE to step (Out Run's TEST is `PORT_SERVICE_NO_TOGGLE`, a momentary press, and SERVICE is `IPT_SERVICE1`): the two buttons do exactly that.
  A game that reads no service switch shows none of the seven.
- **Pressing TEST or SERVICE while the cabinet only shows its game starts it, as a coin does** (`RetroSystem.press_core_service` while `attracting`:
  `attract_first_use(&"service")`), and the press WAITS for the game like a held coin: `ArcadeInput.hold_service` keeps it until `game_ready()` (the core has
  run `COIN_WAIT_SECONDS` of emulated frames: a board still testing its RAM reads no switch), then makes it, one every half second, in the order they came. A press that
  waited for a run that stopped, or for a game the core refused, is let go. The selector starts nothing (no menu is open yet).
- **TEST is also how a game's own memory is put right** (Silent Scope's BACKUP DATA ERROR: it is Konami's check of its Timekeeper chip, not a MAME error). The cabinet says so on the
  first start of a game whose default memory is hand built, and **Options > DIP Switch > Game memory** sets a memory aside or puts one back: `arcade-backup-memory.md`.
- **NEVER RUN AGAINST A CORE here** (the sandbox has no core and no ROM). Measured elsewhere in this file: FBNeo does nothing visible on F2 on dino and its pad
  descriptors for sf2 do not include a service input (`arcade_cabinet_probe`'s recorded lists end at the six buttons and the directions); whether it names the
  service input on a key descriptor, and what Silent Scope does with F2 under MAME, are OWED to a real run with `DevTools/cores/arcade_descriptors_probe`.
- Tests: `arcade_form_tests service/` (the flag for Silent Scope, Street Fighter II, Time Crisis, Pac-Man and an unknown romset; the descriptor lookup; the
  switches on the other side of the compartment from the power switch, on its floor; there for Silent Scope, gone for Time Crisis and back for the next; F2 and 9 with
  nothing named, a pad id and a key when the core names them, a tap that lets go; nothing with no core; the white words, the selector's place and its taps);
  `arcade_attract_tests service/` (TEST starts a showing cabinet, a game still coming up is not pressed, SERVICE and two in order, a press let go with a refused game and with a
  run that ends). Each case was broken and watched go red.

## The pedal (2026-10-25)

**A gun game's foot pedal is its player's button 2, and a headset reads no feet.** What MAME 0.289's source says: Time Crisis
(`namco/namcos22.cpp`, `timecris`) and Time Crisis II and Crisis Zone (`namco/namcos23.cpp`) name `IPT_BUTTON1` "Gun Trigger" and
`IPT_BUTTON2` "Foot Pedal". libretro MAME's gun device (`src/osd/modules/input/input_retro.cpp`) makes the gun's Aux A its item
`BUTTON2`, and P1 BUTTON2's default sequence (`inpttype.ipp`) holds `GUNCODE_BUTTON2_INDEXED(0)`: a gun's Aux A IS its player's pedal.
The joypad device maps RetroPad A to BUTTON2 (`button_mapping`, B A Y X L R; none of the three games is in its remap lists). The note
that stood here, "MAME maps it to a keyboard-style input that a lightgun port does not carry", was wrong. The table's `f`
(`GUN_PEDAL` in `gen_game_index.py`): `timecris`, `timecrs2`, `crszone`, each ONE gun (a System 22/23 board is one player's; the twin
cabinets are two boards linked), and `timecrs3` and `timecrs4` (System 246, two guns and a pedal under each: their driver declares no controls, so the
guns and the pedals are the curated list's, not MAME's).

**Three kinds of switch (2026-10-27, the table's `f<kind>`, `ArcadeGameProfile.pedal_kind()`)**, all on a gun's own `claim_button`, all worked by the same gestures below:
- `cover` (`f`, Time Crisis, Crisis Zone): DOWN while the player is out of cover, taking cover lifts it. Everything below is written for this one.
- `action` (`fa`, **Virtua Cop 3**: the research, three agreeing snippets, says a foot pedal switches the ES mode on and the sources name one pedal; one under each gun is assumed,
  as for Time Crisis): the other way round. Up with the gun in a hand, and the SAME gestures (A or X, `arcade_pedal`, the free hand's trigger, ducking) step on it. Its hint says "Hold {g} to step on the pedal"
  (`pedal_act*`). An ES mode that is on for the whole game would be a game played in bullet time.
- `sensor` (`fs<n>`, **Golgo 13** `golgo13` `g13knd` on MAME's button 2 "Sensor", Juusei no Requiem `g13jnr` on button 3 "Scope Sensor"): a rifle's proximity switch in the scope, not a pedal at all (no plate:
  a small box on the deck beside the post, `ScopeSensor`, with a lamp, `SensorLamp`, that lights while it is on). **MAME's own comment on it** (`namcos10.cpp`): "If the player is 10cm or closer then this will be on.
  For playability, make it so that the player has to explicitly toggle the scope to be off to simulate stepping away from the scope instead of always having to hold the scope sensor button". That is why Golgo 13
  "only fired in the menus": the game's shooting waits for the sensor and nothing sent it (`arcade-cabinets.md` Golgo 13). It is on while the rifle is in a hand (a headset reads no eye, a desktop no head: the gestures above take the
  eye OFF the scope, the way they take cover), and **while the head is within 10 cm of the eyepiece's lens, kept to 13, whatever the hands do** (`ArcadeInput._eye_at_scope`, `SCOPE_NEAR`). The pad bit is the MAME
  button's (`ArcadeProfiles.button_bit`: button 2 is the pad's A and the gun's Aux A, button 3 the pad's Y and the gun's Aux B). Estimated: what the game does with the sensor off (nothing found says), that a held rifle should mean "sensor on".

- **How it is worked** (`ArcadeInput._step_pedal`, since 2026-10-25 later; first it was pressed by a held A/X or key, which tired
  the thumb for the whole game): **while that player's gun is in a hand the pedal is DOWN, out of cover, and taking cover lifts it**;
  with no gun in a hand it is up. `AppPrefs.arcade_pedal_mode` (Options, Systems, "Gun Game Pedal") says what takes cover:
  - in every mode the gun hand's A or X (the gun's own Aux A, so it follows the light gun bindings; on the desktop its key) and
    `arcade_pedal` (`ArcadeInput.PEDAL_ACTION`: Space in `project.godot`, rebindable on the Controls page beside the trigger; RB on
    the player's pad, `DesktopPad`; a foot switch that types the key, stepped on to HIDE: NOT tried);
  - `button` (the default): nothing else;
  - `free_hand`: the other hand's TRIGGER as well, when it is tracked and holds nothing. Its laser is off meanwhile
    (`VrPointerBlock`, given back when the mode changes, the gun is let go or the cabinet goes off), or the squeeze would click
    whatever it pointed at. Not the grip: it is the grab, and held on the cabinet for a second it picks the cabinet up (`HoldToGrab`);
  - `duck`: the head 18 cm under the highest it has been since the gun was taken, back out above 12 (`DUCK_DEPTH`,
    `DUCK_HYSTERESIS`), over the `XROrigin3D` the camera stands in. The highest, not its height at the grab: a gun taken from a low
    holster would otherwise ask for a duck under that. Measured afresh at every grab; seated, A/X is the way.
- **The cabinet takes the gun's Aux A over** (`LightGun.claim_button`): the game must hear the PEDAL, which the hand's Aux A only
  lifts, so a claimed button's hand press no longer reaches the core (`LightGun._told`) and the cabinet's own does
  (`set_external_button`). A gun on a port with no pedal keeps its Aux A.
- **The hint**: a gun at a wired pedal carries a held-hint row per mode (`LightGun.set_cabinet_hint`, ids `pedal_cover`,
  `pedal_cover_free_hand`, `pedal_cover_duck`, `pedal_cover_desktop`, each learned on its own), declared while the cabinet is off as
  well, so the grab that starts the game shows it. `HeldHint.glyph_name` has two new tokens for it: `{ax}` the holding hand's A or X,
  `{other}` the other hand; on a pad the desktop row names RB (`DesktopPadService.PAD_ROWS`).
- **What it sends**: the pedal as the gun's Aux A AND the joypad's A on that port (`_send`, through `netplay_route`), as START and
  the coin already go twice, so button 2 is pressed whichever device MAME reads it from.
- **The plate** (`ArcadePedalModule`): `show_pressed` with what was sent, eased 15 degrees down about `PedalHinge` in 0.08 s (toe first,
  the heel on its pin) and back to exactly where it rested. Local: a peer does not see another player's foot.
- **Wiring**: a pedal is a switch on its player's button 2, as on a real cabinet converted to another game: `active` (true unless a
  scene says otherwise) and `port()`, its player, or player 1 for one that names none (a mod's). A form builds a pedal only for a game
  that had one (`for_game`; no shipped cabinet has one of its own any more). Switched off or only showing its game, every pedal comes up and no gun keeps it pressed.
- **The ways that were weighed and not built**: holding A/X to step OUT (the first version; tiring), aiming the gun off the screen to
  hide (no button, but every hide costs the aim). The free hand's grip (see above). Ducking is the most natural and the most tiring:
  hundreds of hides a game.
- `arcade_variants_tests pedal/` (up in the holster, down in a hand; the gun hand's A through the real binding and a fake tracker
  taking cover with the hand's own Aux A not sent; the key; an unwired pedal and player 2's gun keeping their Aux A; the free hand
  in either hand, its laser off and given back; ducking with its hysteresis, the highest head and a fresh grab; the hints per mode;
  the setting saved and an unknown one read as the default; let up when switched off), `arcade_form_tests guns/` (the morph's pedal
  wired to the input), `desktop_pad_tests map/` and `rows/`, `binding_tests` (the arcade's Controls page). Mutation-tested. OWED: a
  real Time Crisis romset on MAME (none here: that the core takes button 2 from the gun, the joypad or both is read from its source,
  not measured), a headset (how ducking and the free hand feel, the hint), the Quest, two peers.

## Hands on the panel (2026-10-25)

**A headset's hands work the controls themselves**: a fingertip presses a cap, the trigger takes hold of a stick, a wheel, a dial, a
trackball, a gear lever, a motorbike's bars. No attaching first. Attaching (`ArcadePanelGrip`) stays, and is how a keyboard or a pad
plays; the two add up. `ArcadePanelHands` (one per `ArcadeControlModule`, made in `attach`) does it; `ArcadeInput` adds what it holds to the
player's state BEFORE the state is sent (`_with_hands`), so it leaves through `netplay_route` like an attached controller's, through the
player's own stick bindings (`_map_sticks`, factored out of `_direct_state`: a hand-held stick is the LEFT thumbstick, a second stick the RIGHT,
a wheel, bars, dial and trackball the left stick's X or XY, so "left+dpad" sends the analog axis and the D-pad bits, "dpad" only the bits).

- **Fingers** (`Poke`): a fingertip (`PokeTip.tip_of`) inside a cap's own mesh box, grown `POKE_SIDE` (5 mm) at the side, `POKE_OUT`
  (10 mm) above the face and `POKE_IN` (25 mm) through it, presses it, and HOLDS while the finger stays (a Wii Remote's 1 and 2, `VRButton.is_held`'s contract,
  with its slack: `RELEASE_SCALE` 1.8 and `CONTACT_GRACE` 0.05 s). A hand presses ONE cap, the nearest the tip is to the middle of, and a finger
  rolled onto the next cap lets the first go at once. A hand that holds a gun or a pad (`PokeTip.is_poking`) or a control presses none; a cap
  the game does not use (hidden by `apply_profile`) cannot be pressed and a press on one that becomes hidden is let go. **The zone is where
  the part RESTS, not where it is drawn**: a pedal under a finger goes down 16 degrees and a zone that went with it would let go of the finger
  pushing it. The racer's two pedals (`GasDeck`, `BrakeDeck`: R2, L2) and the dance stage's arrows are the same thing. The caps are 52 mm
  apart and 31 mm across, so the zones of two never meet.
- **Feet** (2026-10-27): nothing tracks feet, so the body is the HEAD's place on the floor (`ArcadeInput._body_point()`: the camera's x and z, the XR origin's y, or 1.6 m under the camera
  where there is none). A panel of a dance stage (`stage_panel` meta on the plate, `Poke.foot`) is pressed while that point is over its square grown by `FOOT_MARGIN` (2 cm) and the floor
  under the player is within `FOOT_BELOW` (18 cm) under the panel's top (walking up from the room's floor onto the platform) to `FOOT_ABOVE` (6 cm) over it (`ArcadePanelHands.foot_on`, pure).
  `update_body(Vector3.INF)` (nobody to ask: no camera) lets every arrow up. The press joins the hands' (`buttons()`, `active()`), so the panel needs no attaching for it and the
  netplay route is the same as a fingertip's.
- **Taking hold** (`ControlGrab` and its kinds): the TRIGGER's rising edge (`TRIGGER_ON` 0.6, off at 0.4) with the tip within the handle's reach: `STICK_REACH`
  5 cm of the ball, `DIAL_REACH` 4.5 of the knob, `BALL_REACH` 6, `LEVER_REACH` 5.5, `BARS_REACH` 7 of a grip, the wheel on its rim (0.45..1.4 of
  its radius, within 7 cm of its plane). **A trigger already held on the way in takes hold of nothing**: only the edge does, or sweeping a hand past
  with a held trigger would pick things up. Let go with the trigger, when the hand loses `is_poking` (it picked something up), or when it is
  `LET_GO_DISTANCE` (35 cm) from the handle (a stuck trigger, a lost tracker). **There is deliberately no grip** (but for a pair of bars, 2026-10-27, "A bicycle's bars follow the hands"): a squeeze is how a hand picks a
  pickable up, a cabinet IS one (`HoldToGrab`, a second on the cabinet carries it), and on a panel a squeeze is the ATTACH; VRKnob's rule, for the same reasons.
- **What each does with the hand**: *stick* leans where the hand takes it from where it was taken (`STICK_THROW` 3 cm is a full lean; the ball itself
  travels 23 mm, so it follows within 7 mm), from the lean it had (a key holding it over does not snap it), a square gate, a dead zone of `STICK_DEAD` 6%,
  and the ball is drawn at the hand's lean with no easing; let go, it springs back as it always did. *wheel* turns with the hand about the axle, to the lock
  (`WHEEL_LOCK_DEG`) and no further: it is accumulated a step at a time and clamped, so **a hand that goes past the lock winds nothing up**, and
  turning back turns the wheel back at once; the wheel is NOT the hand's absolute angle (a test pins that), and a tip near the axle has no angle so it
  is ignored; let go, it comes back to centre by itself. *dial* turns freely; the SPEED it is turned at is the deflection (one turn a second is full), as
  holding LEFT or RIGHT turns it, because that is what the games read; held still it sends nothing. *trackball* rolls where the hand pushes it, the
  surface speed under the hand against `BALL_SPEED` times the ball's radius (what the picture rolls at full deflection); a speed too. *lever*: past 60% of its throw it is in
  high gear and STAYS there when let go (a gear lever stays), pulled back under 40% the same way; what high gear SENDS is the game's (one tap of the game's own shift
  button for a toggle, the button held for a held shifter, `up`/`down` taps for a sequential box: `arcade-cabinets.md` section 2, Final Lap 3). *bars*: a MOTORBIKE leans by the sideways push (`BARS_THROW` 15 cm
  is a full lean, 14 degrees at the 62 cm the bars stand over the stand); a BICYCLE's bars (Prop Cycle) are turned about the stem by the hand and tipped by its lift, taken by a squeeze as well
  as the trigger, with a hand on each grip (the stick's Y, pulled being DOWN: "A bicycle's bars follow the hands" below), with their own let-go distance (`BARS_LET_GO`, the grips stand 30 cm out); *crank*: the trigger at a pedal (`CRANK_REACH` 6 cm) and the hand turns it like a dial: the
  SPEED it is turned at is the right stick's Y (forward up), and a hand on the axle has no angle; *slide*: a lever in a slot (Panic Park) taken at its ball (`SLIDE_REACH` 5.5 cm) and pushed along it,
  `SLOT_TRAVEL` 14 cm being all the way (the left stick's X); the bars' handle is the middle of the bars, not the pivot the bike leans about (the
  hands are 60 cm above it and the let-go distance took hold of nothing); *throttle* (a flight cockpit's lever): taken at its knob (`THROTTLE_REACH` 6 cm), pushed or pulled
  (`THROTTLE_THROW` 10 cm is all of it) and **left where the hand left it** (`ThrottleGrab.value`, sent as the right stick's Y while it is anywhere but the middle; a run that ends puts it back, `reset_latched`, ONCE from `ArcadeInput._end_run`:
  while the machine stays off a hand leaves it where it likes); a flight STICK's throw grows with its shaft (`StickGrab._throw`: 3 cm for the deck's 8.5 cm, 9.5 cm for the cockpit's 36 cm: the grip stays with the hand).
- **Clockwise seen by the player is RIGHT**, for the wheel, the dial and the bars. The dial used to turn the other way (a turn about +Z, which is toward the
  player, is counter-clockwise); `_dial_angle` is now clockwise-positive and drawn `Basis(BACK, -angle)`. Holding RIGHT and a hand agree.
- **The laser** (`VrPointerBlock`): an empty hand within `LASER_OFF` (12 cm) of ANY control of the panel, caps included, has none until it is `LASER_ON` (15 cm) away (2026-12-30: it flicked on between the controls and got in the way; close up a squeeze is the attach, and a dance stage's arrows do not count). So has a hand within `REACH_SCALE` (1.5x) of a control it could take, or holding one (back the moment it is
  not), or the trigger it pulls for the stick would also click whatever the laser was on. And `ArcadePanelGrip` takes no press from a hand that is
  reaching (`ArcadeControlModule.hand_reaching`, asked afresh from the hand's place, not from last frame's state: the pointer's press can come before the panel's step). A finger on a cap keeps
  its laser. The reticle (no hand) attaches as before. Everything a hand held or blocked is given back by `release_all`: the panel hidden
  or freed (`_exit_tree`, a morph under a held stick), a hand lost (the machine off is NOT one: below). An owner that leaves a laser blocked leaves it dead for the session, so this is pinned.
- **The fist round a control is the control's** (the squeeze, not the trigger): `RetroSystem.can_pick_up` is false for a hand that holds or reaches for a control
  of the cabinet (`RetroSystemModelArcadeCabinet.hand_busy`), or the squeeze that goes round a stick would start the carry ring (`HoldToGrab`) and, held a second,
  pick the whole cabinet up under the player's hand; and `ArcadePanelGrip` takes no squeeze from it either (a squeeze round the stick does not attach). A squeeze on the
  panel clear of the controls attaches as it always did, and every other hand picks the cabinet up as before. `reaching` is the one test all three ask (the laser, the
  press, the squeeze, the carry), from where the hand is now. For the wheel the "reach" is the rim's own radius and a wider band off its plane, not 1.5 times the radius
  (that would be the whole panel).
- **Somebody is at the cabinet**: `ArcadeInput.engaged()` is true while a hand presses a cap or holds a control (`hands_busy`), or a hand-only player's attract
  game would be put away after 120 s (`ArcadeAttract._watch_idle`), and a finger on a cap or a hand on a stick starts the game from attract as a coin or an
  attached panel does (`first_use` `&"panel"`). Hands step in every state, attracting included (so that they can start the game): see the next item for the machine off.
- **A hand on a control takes the sticks with it (2026-10-27).** While a hand HOLDS a control (a stick, the wheel, a lever; a finger on a cap is not a hold) the
  controllers' thumbsticks and buttons are the GAME's, as if attached to that panel (`ArcadeInput.held_players`, set in `_step_hands`: player -> the hands holding),
  and neither stick walks or turns the player (the same `LocomotionManager` block `playing` takes, `_update_locomotion_block`); let go, and they are the player's again.
  It is not an attach (`playing` and the keyboard's capture are untouched). The TRIGGER of a holding hand is the hold itself, so it is left out of the button bindings
  (it was also R2, with the stick in the hand); an attached player gets the same. `arcade_hand_tests transfer/`.
- **A cabinet that is switched off still has its controls worked (2026-10-28).** The hands used to be let go the moment the machine was not on (`live`), so in a headset a
  cabinet that was off could not be touched at all: no cap gave, no stick moved. They now step in EVERY state (`ArcadeInput._step_hands`, no `live`; `ArcadePanelHands.update(delta, ctrls)`
  only lets go of a panel that is hidden or outside the tree), and a cabinet that is off shows what the hands alone hold (`_show_hands_only`: `_with_hands` on an empty state, the SAME mapping a
  running cabinet uses, into `ArcadeControlModule.show_state(mask, axes, running=false)`). What that means and does not:
  - **Seen, not sent.** Caps sink under the fingers, the stick, the wheel, the dial, the pedals, the lever and the throttle follow the hand and come back as they do running. Nothing reaches a core
    (`_send` is in the powered branch only; `last_sent` stays empty), and the coin, START and the panel's own attach are not part of it. A laser press on the panel still attaches and the next
    frame lets go (`playing` while off): the panel is one controller you attach to, which a machine that is off has nobody to play.
  - **`running=false` in `show_state`**: the game's gear is not followed (`_shift_high` stays false, so a lever thrown by hand goes back to first when let go, and is in no gear while held) and the
    moving base, a motor, is not driven (`_motion_target` zero, so a flight stick leaned on a cabinet that is off leaves the cockpit level). `running` is part of "nothing changed" in `show_state`'s
    early out, or a hand that stays on a stick across the power switch would leave the base level when the machine comes on.
  - **The run's reset is once.** `_end_run` ran every frame the cabinet stayed off, resetting the gear and the throttle (`reset_shift`, `rest`) each time, so nothing a hand moved could stay. It now does it
    when a RUN ends (`_run_base >= 0`), once; a throttle pushed forward with the power off stays there, as a throttle does, and the next run starts from wherever it is.
  - **A hold holds the player back, powered or not** (`held_players`, the locomotion block): it was released with the power, which let a thumbstick push walk the player away from a stick still in the hand;
    it now goes on until the trigger lets go. The thumbstick goes nowhere while off. A dance stage's arrows are pressed by the body off as on (`update_body`).
  - Attract (`attracting`) is unchanged: the hands step there too and a finger or a hand STARTS the game. With the cabinet off nothing starts: the power switch does.
  `arcade_hand_tests off/` (24: a cap sinks and lifts, the stick's outline and no laser at it, it leans and comes back, the wheel and a pedal, the gear lever and its spring, a flight cockpit's base stays
  level and plays when switched on, a throttle stays put; each "nothing is sent"), `arcade_form_tests stage/` (an arrow of a stage that is off), the cases that pinned the old rule rewritten
  (`caps/` a hidden panel lets go, `laser/` the same, `input/` and `transfer/` the finger and the hold survive the switch). 10 mutants (the hands not stepped, not shown, shown as nothing pressed, sent
  as well, the base driven, the gear followed, `running` out of the early out, the reset every frame, the hidden panel not let go, the stage's body not asked) each turned a case red. Photographed
  windowed (`arcade_cabinet_probe --shots=hands,handsoff`: the stick leaned and button 2 sunk with the machine off, `last_sent` empty). OWED: a headset; whether a lever that springs back when let go on a
  machine that is off feels right (a real one stays in its gear), and whether walking should stay held while a hand holds a control of a cabinet that is off.
- **Hover**: a control a hand could take is outlined YELLOW (`WidgetOutline.SELECT_COLOR`, `PickableHighlight.ray_color`'s: the green is gone) and has NO outline at all while a hand
  holds it (`WidgetOutline`, made the first time a hand is near, one per control). The panel's own grip (`ArcadePanelGrip`) is a yellow FRAME round the panel (`frame_mesh`),
  where it was a green wash over it, and stays while attached; the seat's trigger tints yellow too. A pressed cap shows
  by sinking, and the fingertip's contact disc lands on the face it presses (`PokeTip.claim_box_face`). Haptics: a click on a press and a take, a softer one on a release,
  a tick as a stick crosses the point its switch would close (`HAPTIC_KEY`).
- **Not built**: grip-held sticks (above); hands on the foot pedal of a gun game (it is down while the gun is in a hand; there is nothing to press); the stick's
  8-way gate (a hand that drifts across the 35% line gets a diagonal; MAME's `ways` is in the table and could snap it); two hands on one wheel (the first holds it);
  hands for the desktop (it attaches, and the keyboard plays).
- `arcade_hand_tests` (167 checks, no core and no headset: a fake hand, an `XRController3D` on a tracker, puts a tip and a trigger where the case says, on panels
  the cabinet really builds): the pure zone; caps (press, hold, grace, slide, two hands sharing, hidden caps and panels, a hand holding something, a lost
  controller); pedals; the stick (reach, edge, directions, diagonal, dead zone, the 35% line, drawn at once, spring back, a key's lean kept, one hand, 35 cm, hidden);
  twin sticks; the wheel (rim only, the sign, the lock, no wind-up, drawn at once, back to centre); the dial's sign and speed; the trackball; the lever's latch;
  the bars; a bicycle's bars and crank and Panic Park's two levers (`cycle/`, `slot/`); a flight cockpit's stick and throttle (`fly/`: the throw by the shaft, the lever staying put, a pad's larger deflection winning, put back when the run ends); the port (a cap on the right port, the cap sinks, the bindings apply, off sends nothing, a pad and a hand add up); a cabinet that is off (`off/`: the controls are worked all the same and nothing is sent); the laser (off, on, given back by a release, the
  power, a morph) and the panel's press; the carry (a hand on a control cannot pick the cabinet up, the other hand can; the squeeze); attract. Mutation-tested (48 mutants of the
  hand code, every one caught: the tests that let three through, a pedal zone that followed the pedal down, the dial's direction under a key and a swapped gas and brake bit,
  were made to catch them; and 20 more for the bicycle's bars and crank and the slot's levers, 19 caught and one that cannot be: the crank's `end()` clearing a speed that `begin()` clears too). **OWED: a headset.** Every number above is an estimate: reach, throw, zones, speeds. They are consts so the feel can be tuned on
  a device, and nothing here says how it feels. Also owed: hand tracking (Capsense's index tip and pinch trigger go through the same `PokeTip` and `trigger`, not tried), the Quest's cost
  (a few distance tests a frame a panel when a hand is within 2 m, none otherwise), two peers.

## Captive gear: a Taiko drummer's sticks (2026-10-27)

A Taiko player had a drum and no sticks. The cabinet is now wired to a pair of bachi a player, one in a cradle each side of the drum, taken out and put back as a gun is ("Guns are captive", above: the same
rules for a thing that is not a gun and plugs into no port). The mouse plays them on the desktop and a swing or a button plays them in a headset. **Never run on a core or a ROM, in a headset or on a Quest**;
every size, speed and place below is an estimate (see the end).

- **Data and build.** `ArcadeInstruments._taiko` gives each panel two `gear` rows (`{kind: "drumstick", side, pos}`; `STICK_X` 0.245 m out of the drum's middle, `STICK_Y` -0.105 forward) and widens the panel to
  +-0.31 m; `ArcadeInstruments.GEAR` names the scene and the cord (0.95 m). `ArcadeCabinetBuilder._gear_rest` builds, for each, a cradle (`GearCradle<L|R>`, with its two lips), a `GearRest<L|R>` marker (the stick's
  rest pose; meta gear/side/scene/cord) and its `Entry` child, a node on the apron's face 6 cm under the deck's front edge, straight out from the cradle, where the cord goes in. The panel's grip box (`PanelGrip`) is narrowed to
  the drum with `grip_x` (`gx0/gx1`): at the panel's full width it covered the cradles and a laser at a stick hit the panel instead (the suite found it: `sticks/` "a laser aimed at a stick in its cradle").
  `RetroSystemModelArcadeCabinet.captive_gear()` lists the rows; `RetroSystem` builds them after the form (`after_cabinet_form` -> `_spawn_captive_gear`) and takes them away before the next one and in `_exit_tree`.
- **`ArcadeGearRack`** (one per machine) turns a row into a stick: an `ArcadeDrumstick` (`DevTools/gen/gen_arcade_drumstick.gd` bakes `Scenes/Objects/peripherals/arcade_drumstick.tscn`: 32 cm, the grip's middle is the
  origin and the grab point, the head along -Z, the cord ring at +Z 0.092 m) laid on its rest and held by a cradle, which is a snap zone (`GearWell<n>`, `snap_require "arcade_gear"`, `snap_filter` = ITS stick only: the
  four sticks of two players are not interchangeable, each has its cord; 10 cm reach, `WELL_REACH`), the mates paired (`mate`), and the cord: a `VerletRope` from the stick's `CableAttachPoint` to the `Entry`, laid hanging
  down the front by `CaptiveCord.hanging_route` (a U `STAND_OFF` 4 cm in front of the apron whose depth is solved against the cord's length, so a long cord lies on the floor in slack and a short one hangs short).
  Sticks are **captive**: set before `add_child`, so they never join "spawned" (nothing saves or syncs them as objects; the cabinet builds them again) and held only while the grip is (`press_to_hold`).
- **The cord does not hold the stick** (a rope never carries a loose body's weight, `rope.md`). `ArcadeHeldGear._tether` closes the loop as every cord's owner does: a hand that takes a stick further than the cord
  reaches + 10 cm LETS GO (it falls and hangs), and a stick lying beyond the reach is reeled in (`PlugTether.reel_in`, swept).
- **A hit** is a tap (`ArcadeInput.tap_pad_bit`, 70 ms, on the stick's own player's port) of the pad bit of one of the drum's four zones, MAME's `BUTTON1` to `BUTTON4` (face left 3, face right 2, rim left 4, rim right 1). The
  zones are the sector caps (`ArcadeDrumstick.zones_of`: caps with the `sector` and, new, `part` meta). Every way of hitting ends in `strike(kind, half)`, so the game, the cap that sinks and netplay see a hit as they see a
  finger. **VR, swung**: the head's end (`TIP`) goes DOWN through a sector's face at no less than `HIT_SPEED` (0.45 m/s along the face's normal), inside the sector (`ArcadePanelHands.sector_reading`): a swept test between
  two frames, so a fast swing cannot go through the drum, the zone with the smallest reading wins where the rim and the face overlap, and the head must rise `REARM_HEIGHT` (12 mm) over the face before it hits again (a head
  resting on the drum or lowered gently hits nothing). **VR, pressed**: the trigger (latched 0.6 / 0.4) or B / Y is a don and A / X a ka, on the drum's half that is the HAND's own side (a left controller hits the left half
  whichever stick it holds). **Desktop**: left click a don, right click a ka (a first pad's left trigger is the middle button, which is a ka too); the first stick taken is the LEADER (`_leader`, static) and reads the mouse for
  both, and the pair take turns so a roll goes left, right, left; Shift + click is the room's drop (DesktopPickup).
- **On the desktop** a stick is an FPS-snap object (`desktop_fps_snap`): it rides in the lower right of the view, and its `desktop_companion()` (the mate) in the lower left, as a Wii Remote's Nunchuk does. The mate is
  taken out of its own cradle for the hand (a thing a snap zone holds is not for the taking: with the first draft the second stick stayed in its cradle and every click was on one stick; the windowed probe found it).
  The held hint says the mouse buttons and the headset's (`don_pc` / `ka_pc` with `mouse_left_outline` and the new `mouse_right_outline` glyph, `don_vr`, `ka_vr`, `swing_vr`), without the rotate rows
  `HeldObjectPhysics` teaches every desktop grab (`RAY_HOLD_ROWS`: they do nothing for a thing that rides in the corner of the view).
- **Somebody is at the cabinet** while a stick is in a hand (`ArcadeInput.engaged()` reads `captive_gear()`), so a cabinet showing its game starts it (`first_use` `&"grab"`) when one is taken and its idle clock
  does not put the core away. A stick lying in its cradle is nobody's.
- **Two findings in the engine's fork that were not the drumsticks'.** (1) *The cradle's preview covered the drum.* `XRToolsGrabDriver` shows a held thing blended onto a socket whose grab distance + the thing's
  bounding radius reaches the hand, and a stick's shapes are all length (0.25 m past the grip), so the preview reached 0.35 m: over the whole drum, the held stick was drawn back in its cradle and a swing could not
  hit anything. A target may now say its own radius (`preview_radius()`, asked by the grab driver and the pickup function's ray preview; `ArcadeHeldGear.PREVIEW_RADIUS` 0.03 m): the preview is 13 cm. (2) *A stick
  let go can hang asleep in the air.* The second of a pair let go together with the first was, 4 times in 5 under the windowed probe, dynamic, awake for one step and then asleep with gravity on it and nothing
  under it; `sleeping = false` did not wake it, a velocity did. This is the open "controller that will not drop" (`quest-device.md`), reproduced: `ArcadeHeldGear._wake_if_hung` watches a stick let go of for four
  steps and pushes one that is asleep with nothing within 4 cm under it (0.3 m/s down); the probe, with the push removed, hung the stick every time (control) and with it never. The root cause is NOT found and is not
  the drumsticks' alone: the fix is theirs only.
- **Silent Scope's reticle in a headset (2026-10-29): a rifle on its pivot tells the game its TRAVEL.** In VR it sat at the bottom of the picture whatever the hand did, on the desktop it worked, and free pistols too. Cause: a VR
  gun's aim is where a ray from the barrel meets the glass, and the rifle's pivot is on a post at the deck's edge with the glass almost ABOVE it (59 degrees up at its middle, 17 cm back) while the rifle turns 28 degrees up at most:
  the ray met the glass only at its bottom edge. The desktop's aim is the CAMERA's ray, which has no such limit. `LightGun._update_aim` for a mounted gun taken by its lever (the rifle) now sends `MountAim.picture(yaw, pitch)`:
  the travel spread over the whole picture (yaw left to right, pitch bottom to top, the middle of the travel the middle of the picture), as the real one's potentiometers are "an analog hard mount". Pure, `mount_aim_tests`
  (6 cases). The laser dot is off for it. Other mounts (an Uzi, a yoke) keep the ray. Sent as the pad's left stick as before (`ArcadeInput._gun_axes`); a headset and a real game OWED.
  **Silent Scope 2 lags on a Quest 2: not found.** Nothing here per frame is big (the rifle looked its lens up with `find_child` every frame as a pedal-switch: cached now); the board it emulates (Konami Hornet: a PowerPC, two
  SHARC DSPs and a 3dfx Voodoo) is the heaviest this app is asked to run, and a Quest 2's CPU is a fraction of a Quest 3's. Whether it is the core or the room can only be read from a Quest log (`[Perf]` lines for the
  sticks and guitars only; the core's own speed is not logged for an arcade board).
- **The drum stands lower (2026-10-29).** It stood too high once tilted. `TAIKO_TILT` is now 15 degrees ON TOP of the deck's own slope of about 11 (about 26 off the horizontal in all, a real one's) and `TAIKO_LIFT` 0: the
  near edge is sunk into the deck plate, hidden by it, and every zone still clears the deck (4 mm, `arcade_form_tests`). Face middle about 1.02 m over the floor, far edge 1.07, near 0.97: about 6 cm lower. **No official
  height was found**: a rental listing gives the drum unit 1210 mm high overall and a fan guide puts the head's top at about 1200 mm, both higher than this; the number is the player's judgement, so it is TAIKO_LIFT / TAIKO_TILT to
  change, not the deck (lowering the deck is shared by every cabinet's silhouette and was not attempted).
- **ANY part of the stick strikes the drum, red or blue, left or right (2026-10-29).** The top crossing (`crossing`: the head going DOWN through a face or a rim zone) used the tip alone; only the side used the whole
  stick. `ArcadeDrumstick._read_swing` now tries every one of the seven `SIDE_POINTS` (tip to hand) for both (`crossing_any`: the fastest point's hit), keeps one hit at a time, and lets the struck zone go when the
  LOWEST point of the stick is 12 mm above its face again (it was the tip). The speed (0.45 m/s along the face's normal) is the same for every point, so a shaft near the hand, which a swing moves slowest, still
  needs a real stroke to count. Case in `arcade_form_tests sticks/` (not run here).
- **A stick strikes the SIDE of the drum too (2026-10-29), by ANY part of it.** The rim zones are a ring 4 cm wide and a head brought in from the side found nothing to land in. `DrumSide` (`drum_side.gd`, pure,
  `drum_side_tests`): a point of the stick that goes from outside the shell's wall (+ `MARGIN` 1.5 cm) to inside it, at the shell's height (`UNDER` 3 cm below, `OVER` 5 cm above), moving IN across the drum's face at `SPEED`
  0.30 m/s and no more along its normal than across (a head coming DOWN near the edge is the top's hit), is a ka on the half (left or right of the drum's middle) it came in at. **Every one of seven points from the tip to the
  hand (`ArcadeDrumstick.SIDE_POINTS`, 3.7 cm apart) is tried**: the drum can also be played with the hands in a headset, so a shaft brushing the side means the same as a tip. The head must go `REARM` 3 cm off
  the wall to strike it again. The first version tried the tip alone, at 0.45 m/s and 3 cm over the shell: "not sensitive at the sides". The top crossing is tried first.
  **A free hand strikes the side too** (`ArcadePanelHands._side`, `hand_points`: the fingertip, the middle of the hand and its base): the same `DrumSide` rule, a ka held `SIDE_HOLD` 0.10 s on that half's pad bit
  (through `buttons()`, so the cap sinks, the game hears it and netplay routes it as any hand's press) and a haptic pulse; one strike until the hand has come off the wall; a hand that holds a stick or a control
  strikes nothing (the stick's own points do), and one not seen the frame before has no path to cross with. `arcade_hand_tests drumside/` (not run here: native extensions); the head's feel OWED.
- **Coin doors come forward with the shelf over them (2026-10-29).** `ArcadeCabinetBuilder._coin_door_forward`: where the deck is deeper than an ordinary one (`apron_z`: a Taiko's 0.25 m, DrumMania's 0.20, Mambo's 0.12,
  a slot's 0.07) or a hood stands over the doors (`hood.z1` 0.84: the sit-down cabinets), the door stands 7 cm behind the shelf's edge, as on an ordinary cabinet, on a `CoinDoorBlock` out of the body's face. It stood on the
  face (z 0.40), a third to nearly half a metre back under a shelf a hand's depth above the slot. The baked variants have no extra, so they are unchanged. `arcade_form_tests sticks/` checks the Taiko's. Hood cabinets: not measured.
- **The drum is tilted (2026-10-29).** A flat drum was wrong: a real Taiko's head leans toward the player. `ArcadeInstruments.TAIKO_TILT` (20 degrees, an estimate) turns the shell and its four zones about the drum's middle on the
  deck, X axis, and `TAIKO_LIFT` raises it so the edge nearest the player rests on the deck (`_instrument_part`: any part may say `tilt`, `tilt_lift`, `press`). The zones' own frames carry the turn, so a finger
  (`ArcadePanelHands` pokes), a stick's crossing (`ArcadeDrumstick.crossing`, the speed along the face's own normal) and the sink all follow it; a pressed zone sinks along the DRUM's normal by `TAIKO_PRESS` 10 mm
  (the cap's `press_offset` meta). The cradles and START stay flat on the deck. Looks and the headset OWED.
- **A stick's hit is SEEN (2026-10-29).** `ArcadeDrumstick._make_hit` taps the pad bit for the game (70 ms) and now also `ArcadeInput.flash_pad_bit` (`FLASH_SECONDS` 0.16): the cap is DRAWN sunk for that long, in every
  mode (a cabinet that is off, where `_taps` is cleared every frame, drew nothing). Nothing but the drawing uses the flash; the core hears the tap as before. Each hit logs `[Arcade] stick <player>/<side>: <zone> on
  player <n>'s drum (pad id <bit>)`, which is also how to read the second player's drum (**the second player is reported not working and was NOT found: the data, the port, the bits and the hit path read the same for both players; it needs a run with a core and a log**).
- **Lag on taking sticks or guitars in a headset (2026-10-29), what was found.** (1) `ArcadeGuitar._free_hand` called `PadInputShared.find_rig`, which walks EVERY node of the room for the controllers, every physics frame a guitar was
  held in one hand: now looked up once (`_rig`, retried once a second while a hand is missing); no other holdable did this (the rest ask once, deferred). (2) `ArcadeInput._watch_for_use` said "somebody is at the cabinet" EVERY
  frame a hand stayed on it, and a cabinet showing its game starts the real one on that: a game that will not start (a missing ROM or BIOS) goes back to showing it and the next frame asked again, each a core loaded and
  refused. It is now said once per use (`_use_seen`, let go when nobody is at the cabinet any more). (3) `ArcadeDrumstick._zones` was rebuilt (the cabinet's modules, every cap) every frame a stick was held: cached. (4) the snap
  preview of a held thing near its seat (below) is gone for these seats. **A frame of a stick's or guitar's own work over 2.5 ms logs `[Perf] <kind> <player>/<side>: its frame took N ms`** (once a second at most): if the lag
  stays, that line in a Quest log says whether it is theirs. Not profiled: nothing here has run in a headset.
- **No preview, ever, for the seats (2026-10-29).** A held thing near its holster or cradle was DRAWN seated in it (the grab driver's snap preview), which read as having gone in by itself. `XRToolsSnapZone.show_preview` (a local
  patch, default true) is false for every seat `Holster.prepare_seat` makes (guns, sticks, guitars, console pads): the thing is taken only if it is LET GO within the zone's reach, and falls otherwise; on the desktop the drop
  asks `Holster.stow` (below). A thing a ray holds is no longer shown seated either.
- **The drum is not a mouse's to take (2026-10-29).** A crosshair on the drum lit the whole panel and a click attached to it, as to a pad; a drum is for sticks (the cradles' own pickables) and, in a headset, hands and fingers, so
  the Taiko layout says `desktop_grip: "start"` and in DESKTOP mode (`not get_viewport().use_xr`, read in `ArcadePanelGrip._ready`) the grip's pointable box, its lit frame AND its origin shrink to `desktop_rect`, a 10 x 8 cm
  area round START (`ArcadeCabinetBuilder.DESKTOP_START_GRIP`): START is still how a keyboard attaches to the panel. A headset keeps the whole panel (a squeeze still attaches, a laser still lights it), and the drum's touch
  (`ArcadePanelHands`, `sector_reading`) never went through the grip, so poking and swinging at it work with the machine off and in any mode. `arcade_form_tests sticks/` `drum:`; **not run** (it needs the native extensions).
- **Putting them back (2026-10-29): `Holster`** (`Scripts/Objects/holster.gd`), ONE rule for everything a machine is wired to and that goes back where it came from (a cabinet's guns in their holsters, these sticks and the guitars
  in their cradles; the thing carries `captive_well`, its snap zone). **It goes back only when it is LET GO near its seat and falls when let go anywhere else; coming near does nothing.** The seat is a DROPPED zone, never RANGE
  (`Holster.prepare_seat`, called where the rack and the captive pads build one: a RANGE zone took whatever walked into its reach, which is how a player ended up with a gun in a holster they had only passed). A headset's hand lets
  go AT the seat and the zone takes it by its own grab distance (a hand's reach: 10 cm a stick, 13 a gun, 20 a guitar). The desktop's hand rides half a metre from the camera in the corner of the view and never gets there, so
  `DesktopPickup._drop` (Shift + click, LB + RT on a pad) asks `Holster.stow` for each thing it lets go of, the companion's too, with `Holster.DESKTOP_REACH` 0.6 m from the thing to where its seat would lay it: standing at the
  machine it goes back, across the room it falls. Each by its OWN seat and distance, so one stick can go back and the other fall. A held hint row says it (`holster_pc`). The first version of this was a gaze test (look at the cradle and drop);
  it was wrong: nothing aimed is ever put anywhere in a headset, and "I looked at it" is how a thing ends up put away by mistake. 0.6 m is a guess from the hand's 0.54 m offset (`FPS_SNAP_LOCAL`). Headset feel and a windowed look OWED.
- **Tests.** `arcade_form_tests sticks/` (47 checks, headless: the data, the cord's lay, the build on a real cabinet, the lie in the cradles, the mates, the cradle's gate, the cords, the laser, the grip, every zone's bit
  on every stick's port, the swing's crossing, the rearm, the mouse (leader, turns, Shift, the middle button), the let-go and the hand-over, the reach and the reel-in, the hung stick pushed, the morph) and
  `arcade_hand_tests sticks/` (22 checks: a fake hand on a tracker takes a stick out of its cradle through the real pickup function; trigger, A, B on each hand and each stick, the latch, the hand's own side, the second
  player's port, a stick that reads its hand every frame, a swing that is slow (nothing) and fast (a don) and again after rising, the stick held over the drum NOT drawn back, shown in its cradle with the grip there and seated
  on release, a stick in a hand starting an attract game). 37 mutants of the new code (hit mapping, speed, rearm, ports, leader, Shift, turns, tether, reel-in, groups, mates, the cradle's gate, the rest basis, the grip,
  `engaged`, the cord's stand-off and depth, the hand's side, the latch, the buttons, the preview radius, the tick, the push), each turned a case red; the two that first survived (a crossing from below that the
  speed check hid, a cradle gate whose failure was a script error) got stronger cases. **Probe** `DevTools/models/taiko_desktop_probe` (WINDOWED, bare room with the real player rig): the crosshair on a stick, a click
  takes it and its mate, the sticks ride lower right and lower left, the clicks give the right bits, Shift + click lets go and both fall. In a suite the loading overlay's panel is still up and covers a 64 px window, so a
  synthetic click must be pushed at a point outside the viewport (it was swallowed by the GUI before `_unhandled_input`).
- **Estimates and OWED.** The stick's size (32 cm, 2 cm), the cradles' place, the cord's 0.95 m, the 0.45 m/s, the zone sizes, the 70 ms, the hand-side rule, the haptic (0.7 for 30 ms), that B / Y and the trigger
  are a don and A / X a ka. **Not built**: the stick's pose in a VR hand (the controller model stays visible), a hit's own sound (the game's), a gamepad's stick as a swing (a pad plays by its
  triggers). **OWED**: a headset (the swing's feel above all), a Quest (cost of four ropes and four zones per cabinet), a real game and a real core
  (whether Taiko reads a 70 ms tap the way a drum is hit), two peers.

## Captive gear: GuitarFreaks' guitars (2026-10-27)

GuitarFreaks had a guitar drawn lying on the deck and a wail button. The cabinet is now WIRED to a guitar a player (`ArcadeGuitar extends ArcadeHeldGear`, the Taiko sticks' machinery above), hung in a bay each side
of the screen at its height, taken down by the body, held as a guitar is (the body in one hand, the neck in the other) and put back. **Never run on a core or a ROM, in a headset or on a Quest**; every size, pose,
speed and key below is an estimate (see the end).

- **The cabinet.** `ArcadeCabinetSpecs.for_game` gives a game whose instrument is `guitar` the `wide` shape (a vertical glass) at `GUITAR_BODY_W` (1.44 m: the deck between the bays 2 x 0.36, a bay 0.34 each side, the
  side panels), a `bays` list (`guitar_bays`: two, the first player's on the left; `guitar` false for the second of a game of one) and a picture of `GUITAR_INCHES` 38 (4:3, 0.65 m, which fills the deck between
  the guitars and never reaches a guitar's body: the table's 25 inch looked lost in a body this wide). `"bays"` is in `_same_form`. The panels are START and a pedal each (`ArcadeInstruments._guitar`: no parts,
  `grip_x` +-0.04 so a laser finds the cups and the coin doors, `pedal` = MAME's wail, `BUTTON7`, on the floor 0.78 m out), the coin doors under them.
- **A bay** (`ArcadeCabinetBuilder._build_bays`, one `Bays` form node): a dark plate on the front panel behind the guitar, a boom (`BayArm`) out of it to a clip round the NECK below the frets (`BayClipBack`, `BayClipL/R`),
  a shelf (`BayShelf`) jutting 0.065 m past the guitar's line out over the deck's lip with a cup on it (`BayCupBack`, `BayCupL/R`: three walls, open toward the player), a black disc where the cord drops through
  the shelf (`BayHole`), a grommet on the apron's face (`BayGrommet`) and the `GearRestBay<n>` marker (meta gear/side/scene/cord/player/front) with its `Entry` child. A bay of a one-player game keeps its hardware and has no marker.
  The marker's frame is the guitar's own: upright, its face toward the player, its waist at `GUITAR_BAY_Y` 1.16 m and `GUITAR_BAY_Z` 0.54 m out: the lowest end of it 0.95 m, the head 1.63 m, under the marquee.
- **Why it hangs OVER the deck's lip, and why the entry looks the way it does.** A cord hangs in the plane of its two ends. With the guitar at the deck's own height (z 0.44) the cord hung INSIDE the cabinet: the rope has no
  collision with the body, and the windowed probe's samples were at z 0.23 to 0.35 behind a 0.40 m face. Two more things the samples showed: **a rope leaves a node along its local -Z** (the `Entry`'s default
  -Z points INTO the cabinet, so the up-leg arrived from behind: the entry is turned about Y so its -Z points out of the face; the guitar's `CableAttachPoint` is turned about X so its -Z is the guitar's own down),
  and a lay far from the equilibrium plane swings through the body. The cord now drops from the jack straight down in front of the apron (z 0.53 to 0.58) and goes in on the apron's face under the bay.
  `arcade_form_tests guitar/` "both cords hang IN FRONT of the apron once settled" is the oracle.
- **The generalisation of the rack that came with it.** `ArcadeGearRack._build_well` stands the cradle at `rest * grab_point.transform`: a snap zone seats a thing at its OWN transform times the point's inverse
  (`XRToolsSnapZone.snap_pose_for`), a stick's point is the identity and a guitar's is where a hand holds it, so without it the guitar hung at the hand's pose. A gear's `well_reach()` is its cradle's reach (the stick's 0.10 m,
  the guitar's 0.20), `kind` is the table's name, the marker may name its player and the face the cord goes into (`captive_gear()` finds `GearRest*` markers anywhere in the model), `hint_height()` and `_prepare_hint(by)` let a thing
  declare its hint rows when a hand arrives, `held_pad_bits()` and `held_sticks()` are what it holds down, and `ArcadeInput._with_hands` ORs them into its player's state (the buttons, and the knob on the left stick's X, the
  axis a panel's dial uses: `DialGrab.stick(0)`) beside what the panel's own hands hold.
- **The places a hand takes it by** (`ArcadeGuitarGrab`, five of them in `arcade_guitar.tscn`, each the pose of a controller on the guitar): `BodyR` and `NeckL` (the body in the right hand, the neck in the left), `BodyL` and
  `NeckR` (the mirror) and `Desktop`. The FIRST hand takes the nearest place of ITS side; the SECOND (`second_hand_grab = SECOND`; the driver averages both poses) takes the OTHER end with the other hand; the cradle seats it
  by `BodyR`; the desktop's pivot takes `Desktop` alone. Held, the neck lies out to the player's left (right for the mirror), forward and 17 degrees up, the face forward and up, the hands 0.33 m apart.
  **Held at its bay it is shown hanging in it** (the grab driver's snap preview, as any seated thing is): a hand takes it away from the bay to play, and an upright neck would read as raised.
- **Playing it.** The neck hand's trigger, X/A and Y/B are the red, green and blue frets (BUTTON1 to 3, held; the trigger latched 0.6 / 0.4); the body hand's trigger strums (a tap of BUTTON6, 70 ms, `tap_pad_bit`, once a
  squeeze, a flick of the pick bar, a haptic); its stick up is the wail (BUTTON7, latched), its stick sideways the effect knob (dead zone 0.15), and the neck RAISED past 25 degrees (latched at 20) is the wail too, the tilt
  switch of a real one. **One hand** on it works the frets and a free hand's trigger strums. The pedal is the wail's too (MAME has none for GuitarFreaks: the one button a foot can work while the hands are busy). **Desktop**:
  Z, X, C are the frets and V the wail (`arcade_fret_r/g/b`, `arcade_wail` in the InputMap, in `DesktopBindings.JOYPAD_ACTIONS` so the player can rebind them, X / Y / RB and LT on a pad through `DesktopPad`), a left click strums,
  the right or middle button wails, the wheel turns the knob (a notch dies away in 0.25 s); the guitar rides in the lower right (`FPS_SNAP_LOCAL`) lying across the view with its face to the eye (`Desktop`'s pose: its
  waist 0.28 m farther off and 0.10 m lower than the pivot, so a 0.65 m guitar is not all of the view). The held hint names the hands it is held in (`neck_side()` from the first hand's place) in the headset's glyphs and the keys
  on the desktop.
- **Tests.** `arcade_form_tests guitar/` (the data, the cabinet, the bays, the guitars' build and hang, the cradle's pose and gate, the cords and where they settle, the pedals, the colours, the parts standing on one another,
  the five places and the matrix of who takes which, how it lies in a hand, the hint's glyphs and keys, the desktop hand's keys, click, wheel and buttons, the one-player bay, the form's removal) and `arcade_hand_tests guitar/`
  (a fake hand on a tracker takes it by the real pickup function, the second hand takes the neck, frets, strum, wail with its hysteresis, the knob, the tilt, what reaches the port through `_with_hands`, the left-handed way about,
  an attract game started by taking it). Probe `arcade_cabinet_probe --forms=gtrfrk3m` (WINDOWED): `form_`, `formbay_` (the bays from the front), `formbaysid_`, `formcord_` (the cord), `formguitar_` / `formstrum_` (the desktop's
  view with it in the hand and two frets down).
- **Estimates and OWED.** Everything's size and place (the guitar's 0.65 m, the bays, the 1.16 m, the 0.20 m reach, the cord's 1.6 m), the grip poses (nothing has put a guitar in a headset: the numbers are a guess at how
  one is held), the 25 degrees, the knob's dead zone and the key choices, that the wail is a button on the pedal and the pad, and the picture's 38 inches (the table says 25). **The user's "due pedaliere"** was read as a pedal a
  player (two on the floor); if they meant a second pedal each, the second has no MAME input to be. **Not built**: the guitar's visible hand pose (the controller model stays), a sound for the pick, a strap, a
  guitar for a third player. **OWED**: a headset (how it holds, whether the neck hand's buttons are reachable with the fingers curled), a Quest, a real game and core (whether `BUTTON7` as L2 reads as the wail, and a 70 ms
  tap as a pick), two peers.

## A bicycle's bars follow the hands (2026-10-27)

The bars of Prop Cycle's bicycle (and a motorbike's) were taken by the trigger only and moved by pushing the hand SIDEWAYS: a bar 15 cm over was a full turn. Nobody turns handlebars by pushing them sideways,
and a squeeze, which is how a hand takes hold of handlebars, did nothing (a player asked to take the bars and move them with the hands). **Never run in a headset**; the feel is OWED.

- **Taking them.** `ArcadePanelHands` takes a control on the TRIGGER's rising edge, as before, and now the bars also on the SQUEEZE (`ControlGrab.takes_grip()`, only `BarsGrab`; a squeeze near a stick, a wheel
  or a dial takes nothing: the project's old rule for the others, that a squeeze begins a carry or an attach). A hand lets go when what took it lets go (`_taken_with`: the squeeze's release for a hand that squeezed,
  the trigger's for one that pulled), or when it is `BARS_LET_GO` (55 cm) from the middle of the bars. A hand reaching for the bars has no laser and the panel takes no press from it, as for any control, so the
  squeeze cannot also begin the carry or the attach.
- **Two hands.** A second hand takes the OTHER grip (`takes_second_hand`; a grip a hand is already on, within 14 cm, is not free: `BarsGrab._occupied`); a second hand at a stick a hand holds takes nothing.
  `ControlGrab` gained `attach_hand` / `drag_hand` / `detach_hand` / `release`, which every control other than the bars leaves at the old one-hand behaviour. A hand that joins or leaves moves nothing: the deflection
  so far is folded into the base (`_fold`), every hand's reference is where it is, and the hand that is left goes on from there.
- **A bicycle's bars turn about the stem.** One hand: the angle of the hand about the stem's axis since it took hold, in the bike's frame (`BarsGrab._yaw`), so the grip stays under the hand up to the lock
  (`ArcadeControlModule.BARS_YAW_DEG` 28 degrees = steer 1): the right grip toward the rider is a turn to the right, the left grip away from the rider the same. A hand on the axis (within `BARS_AXIS_MIN`, 8 cm)
  says nothing, and a hand moving ALONG the bar says nothing (it is not on the arc). Two hands: the angle of the LINE between them, one grip forward and the other back (a line that was shorter than
  `BARS_PAIR_MIN`, 15 cm, when they took hold falls back to the first hand's arc). **Tipping**: the lift of the hands (10 cm up, `BARS_PITCH_THROW`, is all the way back, the stick's down) and, with both on the
  bars, their push or pull (toward the rider is +Z, 10 cm is all of it); a single hand's push or pull is the turn, so it cannot be a tip as well.
- **A motorbike's bars** keep the sideways push (they are leant, not turned, about a pivot 60 cm below the hands) with the squeeze and the second hand: the mean of the hands' push.
- **Outlines.** BOTH grips are outlined (`BarsGrab.show_outline`): amber with a hand within 14 cm of it, green while the bars can be taken; one outline for a pair of hands said that one grip was the way in.
- **Tests.** `arcade_hand_tests cycle/` (21 checks: the arc to half the lock with each grip, along the bar and at the stem nothing, the lift, the draw of the bars and the stick sent) and `handlebars/` (37:
  squeeze and trigger let-go rules, the squeeze's edge, a second hand on the other grip and not the same one, two hands by the line and by their push, joining and leaving without a jump, one letting go
  leaves the bars where they are turned and tipped, release, a hand a metre off, a squeeze on a stick takes nothing, a second hand cannot take a stick, a short line (white box), both grips outlined, a motorbike's
  squeeze and two hands). 31 mutants of the new code, five of which survived the first tests (joining and leaving moved nothing because the bars were centred when they happened; the release and the
  squeeze's edge were unexercised). Probe `arcade_cabinet_probe --shots=handsbars,handscycle` (windowed).
- **Estimates and OWED.** The 28 degrees (`BARS_YAW_DEG`) as the lock, the 10 cm of lift and push, the 15 cm and 8 cm limits, the squeeze thresholds; a headset's feel of taking bars by a squeeze and of the arc.

## Control prompts (2026-10-27)

A panel's controls were silent: the bicycle's bars said nothing about a squeeze or the crank being a pedal, a stick or a wheel nothing about being taken, and which buttons a GAME has (not every game uses every
button: the panel hides the caps the game does not use) was found by trying. A panel now says it, with a hint (`HeldHint`, a child of the `ArcadeControlModule`, made the first time it has something to say). The
rows are `ArcadePrompts`' (`Scripts/Data/systems/arcade_prompts.gd`, pure and tested without a cabinet).

- **A control taken by a hand** (`ArcadePanelHands._take` -> `ArcadeControlModule.prompt_control`): what it is for, in the glyph of the button of THAT hand (`ArcadePrompts.CONTROLS`: the trigger, or the squeeze for
  bars; stick, wheel, dial, trackball, gear lever, bars, a motorbike's or a board's lean, crank, slide, throttle). The bicycle's bars say three lines (turn them, a hand on each grip, lift or push to tip it), the
  crank "take a pedal, then turn it forward", a throttle that it stays where it is left. The hint floats 22 cm over the control (`PROMPT_LIFT`, `HeldHint.pin_to_host`), where the hand and the eyes are. A second hand
  joining a pair of bars is the same take (`ControlGrab.hands_on`), so nothing is said or counted twice.
- **What THIS game has** (`is_game_row`: ids that begin `ap_buttons` or `ap_pedals`): the buttons the panel shows (`shown_buttons`, `cap_shown`), in the core's words when it gave them ("1 Punch, 2 Kick") and by
  number when it did not or when there are more than four ("buttons 1 to 6"), and the gas and brake pedals of a wheel. **Said once for a game, not at every take of its stick** (`_prompted_game`, the rows'
  own words as a signature), and said afresh when the game changes, the way a morph or another board changes it: a player who has been told which buttons Street Fighter II has does not need them at every
  take, and one who goes to a game with four does. A cabinet with no button shown (Prop Cycle, a driving cockpit) says nothing of buttons. Fingertips on a button say nothing: no hand has taken a control.
- **A panel attached to** (`ArcadeInput._on_attach_changed` -> `prompt_attached`): with a headset's controller, which stick moves and which of the controller's buttons are start and the coin and each of the
  game's, **by the player's own map for this machine** (`ControllerBindings.BUTTON_SOURCE_LABELS`: "Right A", three to a row); with the keyboard, the KEYS of the cabinet's own map, said without applying it
  (`DesktopBindings.display_name_for_system`, which shares `_layers_for` with `apply_for_system`: the InputMap belongs to whoever holds the keyboard, and `binding_tests` checks the two say the same for every
  scope there is). A cabinet with no map of its own says MAME's layout (Ctrl Alt Space, Z X C, 1 start, 5 coin).
- **A verb is learned by doing it** (`HeldHint.LEARNED_AFTER`): each verb row's id counts one use per take and the row is gone after three, so nobody is told the same thing for ever; the rows about the game
  are never counted. `AppPrefs.show_hints` switches all of it off. Counting writes `AppPrefs.hint_uses` to the player's real file: the suites switch the writing off (`HeldHint.persist_uses`) and the `prompts/`
  group keeps the counts in memory and puts them back.
- **Tests.** `arcade_hand_tests prompts/` (39 checks; 41 mutants of the new code across it and `binding_tests`, one survived the first pass -- the project's own key being the answer when nothing is saved -- and got a
  case) and `binding_tests desktop/` (the display names). Probe `arcade_cabinet_probe --shots=handsprompts` (windowed): the bicycle's bars, Street Fighter II's stick, the keyboard attached.
- **Estimates and OWED.** The words; how long a hint stays (HeldHint's 5 s and 0.8 s fade); the 22 cm; whether it is where the eyes are when a hand is on a control (a standing player looks at the glass, not at the
  deck); how wide it reads in a headset (three to a row keeps a long list in lines of about forty characters); that a desktop pad's prompts (`DesktopPadService.pad_row`) show the keyboard's words, there being
  no glyph in them. **Not done**: a fingertip on a button says nothing (no hand has taken a control); the pedals' line is said when the FORM has pedals (a wheel's), whatever the game does with them.
