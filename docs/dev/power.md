# Power: devices run only when plugged in

The room has had the mains side for a long time: wall outlets (`WallOutlet`, a plate per
region from `MainsRegions`), power strips (`PowerStrip`), extension cables (`ExtensionCable`, a one-outlet `PowerStrip`
with an inline head, its socket facing away down the cord, whose cord is cut to the length the Power tab row's hold picker asked for), travel adapters
(`TravelAdapter`),
the regional cords (`PowerCord`, seventeen baked `*_cord.tscn`, C7/C13 appliance ends) and
`MainsSplice` keeping plugs seated through a change of region. Since 2026-11-01 something
CONSUMES it: a console, a handheld, a set, a deck or a cabinet switches on only when a live
supply reaches it, and pulling the plug switches it off.

**The rule is opt-in.** Options > General > **Enable Power Simulation**
(`AppPrefs.power_simulation`) ships OFF, which is exactly the old behaviour: everything
powers whatever its cords do. Switching it ON turns on the rule, and cuts at once whatever
is running with no supply. A room with **no wall outlet at all** (passthrough,
most mod rooms) powers everything either way (`MainsPower.room_has_mains`),
because nothing in it could ever be plugged in. The Arcade Room and the bedroom have outlets.

## The pieces

| piece | file | what it is |
|---|---|---|
| `MainsPower` | `Scripts/Objects/cables/power/mains_power.gd` | Static resolver, no autoload (IrBus's arrangement). `socket_live(port)`, `plug_live(plug)`, `seated_live(plug)`, `room_has_mains`, `changed(tree)`. |
| `PowerInput` | `Scripts/Objects/cables/power/power_input.gd` | A device's intake, a child named `PowerInput` (`PowerInput.on(host)`). Live when ANY source is: an inlet holding a live plug, its own cord's plug in a live socket (or the cord hidden), every cell bay filled, a built-in battery, a deck it is built into (`follow`). `evaluate()` gives `{live, supplied, supply}`; `describe()`/`why_not()` are the words the menu and the toast say. |
| `SystemPower` | `Scripts/Objects/systems/system_power.gd` | RetroSystem's component: builds the PowerInput with the model, the inlet from `PowerProfiles`, a handheld's battery bay; reacts to the supply coming or going. |
| `PowerProfiles` | `Scripts/Data/catalogs/power_profiles.gd` | Per model id, then systemid: `inlet` (c8 / c8p / c14 / dc / dock), the DC `plug`, `brick`, `internal`, `bay`. No row = no supply modelled = always on. |
| `CaptiveMainsCord` | `Scripts/Objects/cables/power/captive_mains_cord.gd` | A deck's or the amplifier's own cord from its `PowerCordExit`, plug in the region's two-pin (or, grounded, three-pin) shape. Child of the current scene, freed with its host, never `spawned`. |
| `ApplianceMains` | `Scripts/Objects/power/appliance_mains.gd` | `hook_up(host)` gives a deck or the amplifier its PowerInput and its own cord; `hook_up_inlet(host, search, "c8"/"c14")` gives a set (C8) its inlet where the model's cord would leave; `follow(deck, set_input)` for a built-in deck. |
| `PowerBrickCatalog` / `PowerBrick` | `Scripts/Data/catalogs/power_brick_catalog.gd`, `Scripts/Objects/power/power_brick.gd`, `Scenes/Objects/power/power_brick.tscn` | Every AC adapter as a primitive built from its row: wall wart, in-line, inlet, dock (N64), battery pack (DMG-03), battery case (DMG-05, its own C-cell bay). Its leads take the row's `cord`: the real part's colour, read off the RetroXR-models item's `*_Cord` material (black for most; the Wii's and 3DS's light gray, the PSone's blue-gray; the DMG-03's is black by its research notes, though its plug is gray). A row's `shape` names a drawn body in place of the box (`BrickBodyShape`: `c128_310416`, the C128's supply with its cover, grooves, vents, grommets and feet), and `DcPlugShape.SQUARE_DINS` draws the square 5-pin DIN (`c128_power_plug`). The Amiga 500's 312503-01 (2026-12-14) is `a500_312503` with its own square DIN (`amiga500_power_plug`, a taller hood and ROUND pins in a groove: a SQUARE_DINS row's optional tenth field is the hood height, `SQUARE_DIN_PINS` the pins); a 312503 does not fit a C128 nor a 310416 an A500. Neither the A500 nor its 312503-01 has a power switch (RetroXR-models `commodore/amiga500/psu`, SPEC S10: none in any photograph; the European -02/-03/-05 are unphotographed): the real machine came on when its brick was plugged in, so a power strip's master switch (`PowerStrip.rocker()`) is its authentic switch, and the game's POWER button, the lamp window, is a convenience. The Amiga 1200's 391029-02 (2026-12-27) is `a1200_391029` on the A500's plug (`amiga500_power_plug`: the two supplies interchange, as the real ones do); its rocker switch is drawn and does nothing. The Amiga 1000 takes a kettle lead in a C14 (internal supply). `power_tests amiga/`. Atari's four (2026-12-24: `atari800xl_`, `atari1050_`, `atari520st_` and `atari_sf354_power_supply`) are plain boxes with captive cords; the 800XL's, the 520ST's and the SF354's round DIN plugs are `DcPlugShape.ROUND_DINS`, three connectors, since the two 7-pin ones have different pinouts. The 1010 recorder runs off the 1050's supply (the same 9 V AC barrel). A worn model still wins. |
| `BatteryBay` | `Scripts/Objects/power/battery_bay.gd` | A primitive handheld's compartment from its `bay` row, CUT INTO the body (2026-11-01): the body's box becomes the same box with a pocket in its back (`pocketed_box`), the cells inside, contacts, `BatteryAA<n>` seats (CellSlots) and a lift-off cover per compartment (CoverSlots) flush with the back, in the shell's colour. A seated cover is aimed at by a box of its own width standing `POINTER_REACH` (7 mm) out of the back, past the console's grab box (body + 5 mm), or the desktop ray and the laser took the console instead (`DevTools/room/battery_bay_probe`, which checks both). **A GRIP takes a seated cover off from anywhere over it** (2026-11-24, every CoverSlots slot whose cover is at most 15 cm a side: `CoverSlots.set_hand_reach`, a snap-zone `reach_box` of the cover plus 12 mm beside it and 5 cm out of its face while its object is in a hand, 2.5 cm while it is loose, never behind it). Before, only the slot's 2.5 cm ball round the cover's MIDDLE counted, and the grip point is the middle of a closed fist, so the Wii Remote's 8 cm cover came off to almost no grip and every other one took the remote (`cover_slots_tests --only=grip`). Headset feel OWED. |
| `Subwoofer` / `RockerSwitch` | `Scripts/Objects/audio/subwoofer.gd`, `Scripts/Objects/widgets/rocker_switch.gd` | The RETRO XR subwoofer's own cord (`ApplianceMains.hook_up` from its model's `PowerCordExit`) and its LATCHING rocker: a `VRLever` that rests only at its ends (snaps to the nearer when let go), pushed by a fingertip on either half (push only: drawing the finger back does not pull it), toggled by a press of the ray, saved and synced as a lever. `is_sounding()` = rocker ON and the supply live; SpeakerRig obeys it (surround.md). Starts ON. |
| `PowerMenuRows` | `Scripts/UI/panels/power_menu_rows.gd` | The Power section of a device's System tab: status, supply line, Show Power Cord. |
| `VbPowerUnit` | `Scripts/Objects/power/vb_power_unit.gd`, `Scenes/Objects/power/vb_battery_pack.tscn`, `vb_ac_tap.tscn` | The Virtual Boy's VUE-007 battery pack (six AA behind an end lid) and VUE-011 AC adapter tap (a DC jack), each a primitive of the pack's measured outline that clips onto the controller's `PackMount`. |

## Rules

- **Power flows one way, wall to appliance.** A wall plug never carries power out; a
  strip plugged into one of its own sockets is dead (the walk keeps a `seen` set). Any
  lead, fixture or brick takes part by answering `mains_live_at(at, seen)` (and
  `mains_noun()`, `mains_wall_plug()` for the words).
- **Every change goes through `MainsPower.changed()`**, coalesced to one
  `call_group("mains_consumer", "on_mains_changed")` at the end of the frame: a seat or pull
  on any `PowerPort` or `DcPort` (`Port._mains_moved`), a cell in or out (`CellSlots`), the
  option (`AppPrefs.set_power_simulation`), a cord shown or hidden. A PowerInput emits
  `power_changed` only when its answer moves.
- **The gate is the machine's own power path, never a second one.** `RetroSystem.power_on()`
  asks `SystemPower.allows_power_on()` right after its early return and BEFORE the attract
  branch (an unplugged cabinet shows no attract either); `toggle_power()` asks too, because a
  host starting lockstep goes `netplay_start_host` -> `net_start_core` and never reaches
  `power_on`. `net_start_core` is not gated (that would desync peers). A client's press is
  not gated locally; it reaches the host, whose cords decide. A refusal says why on the
  machine's notice card ("No power").
- **A supply lost under a running machine switches it off** through the same path a press
  takes (`netplay_stop("unplugged")` for the session's machine, else `power_off()` and
  `EV_SYS_POWER_STATE`). Saves drain as on any stop.
- **The subwoofer's rocker latches too** (2026-11-10): left ON with no supply, the sub sounds again when the supply
  comes back (`power_tests --only=sub`).
- **A latched switch stays where the hand left it.** A slide (`latching_power_switch()`:
  a handheld's authored `PowerSwitch`, a console's `build_power_slider`) left ON with no
  supply brings the machine on when the supply arrives, and after a pull it is still ON. A
  push button and a spring-return slide never latch.
- **A MAIN POWER switch cuts a machine's supply** (2026-12-17, `PowerInput.main_switch`,
  `RetroSystemModel.build_main_power_rocker`): the rocker on a fat PS2's and a PS3's back
  (xenu.ps2, xenu.ps3), and on the modular PC's power supply (pc.md), is not POWER but the switch between the supply and the console.
  OFF, `PowerInput.evaluate()` says no power whatever reaches it, so the front button refuses ("No power")
  and a running console goes off as unplugged. It starts ON and, unlike POWER, is saved
  where it was left (a lever). Only set on a machine (a model under a menu stage gets none).
  **With power simulation off it cuts nothing** (2026-12-26, the owner's call; it did before):
  the rocker and its menu row still move, and turning the simulation on makes an OFF one count.
  `power_tests main/` (mutation-tested).
- **Pointed at, every `RockerSwitch` shows its state** (2026-12-26): the power-on mark in green, the
  power-off one in red (md-power_on / md-power_off), in place of the hand a hinge shows.
- **A power strip has a master switch** (2026-12-17, `PowerStrip.rocker()`): a lit rocker at
  the cord end, its sockets live only while it is ON (`mains_live_at`), its cap glowing only
  while ON with power at the strip's plug (`on_mains_changed`, a `MainsPower.CONSUMER_GROUP`
  member). The US body's GLB draws it (`Switch`, `make_power_strip.py`, modelled ON); a
  region body draws it as its ONE emissive surface in MainsRegions' "switch" room, split out
  of the mesh at run time (`_split_switch`) to move; a body with none (Japan, the UK,
  Australia, Switzerland) has no switch. One `RockerSwitch` for the strip's life, re-hung by
  every region change, so `Body/RockerFrame/RockerPivot/PowerRocker` is what a save (a lever,
  through `_base`) and ObjectSync know. A new strip is ON. The body's pointer box stops at the
  body's top so a ray from above meets the rocker. `ExtensionCable` has none.
  `power_tests strip/`.
- **A console's power ROCKER latches as a slide does** (2026-12-17,
  `RetroSystemModel.build_power_rocker`, `POWER_SWITCH_GROUP` so it is never saved as a
  pose; `power_rocker()`, read by `SystemPower._rocker`): the Amiga 1000's ON/OFF and the
  C64's, C128's and VIC-20's (`RetroSystemModelC64Wedge.configure_buttons`, upper half in
  for ON, 4 degrees each way); each was the generic push button, sinking and springing back.
  **Any rocker goes on its model's cap through `RockerSwitch.adopt_cap`** (the subwoofer's
  too), as a button goes on its cap through `VRButton.set_button_mesh`: give the face's
  outward normal and the ON half, never an axle (it is square to both) nor a pivot basis.
  The frame's -Z is the face and +Y the ON half, which is what the switch's fingertip push
  reads: the first A1000 build had the face along +Z and a finger on its I half was refused.
  A GLB that draws its cap at an end passes `drawn_deg` (the Commodore GLBs: C64 / VIC-20
  drawn ON, C128 / A1000 OFF, measured), or the cap tilts twice; a cap on a GLB's
  `...Pivot` (PowerSwitchPivot, PowerRockerPivot) rocks about that pivot. **The arcade cabinets'
  `PowerSwitchRocker`** (every candy and Konami cabinet, `RetroSystemModelArcadeCabinet._rocker_hold`)
  is one too since 2026-12-17 (it was a button that tipped the cap): attract counts as ON, both in
  the rocker's handler and in `RetroSystem._update_power_button_visual`, which stands every model's
  rocker where the machine is. The mods' CD32 and SG-1000 POWER use it (`build_power_rocker`
  behind `has_method`; the SG-1000's was a slide that turned the cap, the CD32's a button). `Tests/power_rocker_checks.gd` (lean and a
  fingertip push) in `amiga_tests`, `c64_wedge_tests`, `c128_flat_tests`,
  `vic20_wedge_tests`; `amiga_probe -- --rocker` (windowed).
- **Inlets.** A model's own `PowerPort`/`DcPort` is its inlet (the PC tower's C14, a
  handheld's `DcInPort`). Otherwise `SystemPower` builds `PowerInlet` (never renamed: saves
  name the socket) on the back of the body from the profile: a C8 for an internal supply
  (`iec_c8_port.tscn` / `iec_c8_polarized_port.tscn`; a plain C7 also fits the polarized
  inlet, `Connectors.ALSO_FITS`), a C18 for profile "c18" (`iec_c18_port.tscn`, the C14's
  outline with no earth pin: the Philips CD-i's MAINS A.C.; it takes the two-pin C17 lead,
  `nema_1_15_to_c17_cord`, the Power tab's "Power Cord (C17)" row, and a C13 kettle lead
  too, while a C17 does not go into a C14: `power_tests --only=c18`), a barrel jack
  (`barrel_dc_port.tscn`, connector set at run time) for an adapter. A model can place its real one with `power_inlet_transform()`.
  **A detailed model's own inlet wins** (2026-11-01, `SystemPower.seat_on_model_inlet`):
  RetroXR-models marks each mouth with an empty whose name differs by model (`ACIn`,
  `ACInPort`, `AcInAnchor`, `DCIn`, `DCInPort`, `DCPort`, `DcInAnchor`, `PowerInPort`,
  `AcAdapterAnchor`: `SystemPower.MODEL_INLETS`); the socket goes there, facing out of the
  nearest face of the body, set in as deep as the stand-in's inlet is, and the stand-in's
  drawing of it is hidden. A mod's shell for a handheld that drops the stand-in's DC IN gets
  it back from the profile's `dc_jack`, in the model's inlet. The N64's mouth is its
  `PsuSeat` (`MOUTH_OUT` -Z: the bay's open back, the module's back face ends there), on
  the xenu.n64 model AND the stand-in, which has the real rear bay cut into its base
  (113.6 x 42.7 x 73.4, 70 mm left of the middle seen from the front, open underneath) --
  before 2026-11-02 the stand-in had none and the module stood off the back. The
  primitive module (`PowerBrick._make_dock`) reaches +Z from the plug's origin: a seated
  plug's +Z points INTO its socket, and built toward -Z it hung 73 mm off any back. The
  shipped Dreamcast GLB draws its AC IN (C8P, above SERIAL) with no empty, so
  `dreamcast_model.gd` adds `ACIn` at the pins' middle, measured off an orthographic render
  (move it into `prepare_dreamcast.py` at the next export). A model without an empty (the
  shipped NES and PlayStation GLBs predate theirs) keeps the built inlet.
  **Every built inlet is set in flush** (`ApplianceMains.inlet_proud`: the C8's drawn body
  stands 6 mm out of its socket point; its face is left 0.5 mm proud so it does not
  z-fight), and on a model with no `PowerCordExit` it goes on the drawn surface, found by
  a ray into the model's own triangles (`ApplianceMains.back_surface`: a CRT's back tapers,
  so the bounds' back is the tube's hump; a steep face such as a stand's rim moves the
  search toward the middle). The Panasonic set's inlet floated behind its corner before.
  **A built inlet keeps clear of the A/V row** (2026-11-03, `SystemPower._back_panel_rects`):
  the generic spot (low, right seen from the front) is where a primitive's phono row and its
  AV OUT legend go too, and the Jaguar's jack stood behind the printed plate; when the spot
  meets a back-facing socket, or the legend under a phono jack, the inlet goes to the other
  end of the back. **The Dreamcast's `ACIn` is in the SHELL's frame** (its origin is 29.8 mm
  above the machine's bottom): the first measurement, taken from the bottom, put the plug
  25 mm above the drawn inlet; re-measured at 6000 px/m off an orthographic render.
  **A primitive that draws its own inlet uses `ConnectorShapes.iec_inlet`** (2026-12-16):
  C14, C18, C8 and C8P by PowerProfiles' inlet kind, to RetroXR-models' `common/iec_inlet.py`
  and `powerkit.c8_inlet` numbers, mouth at z 0, the C14's chamfers and earth on +Y, the
  C8P's squared lobe on +X (where the game's C7P plug, turned in to the inlet, has its own).
  Either flush in a cutout the host leaves open (`iec_cutout(kind)`; the Amiga 1000's step)
  or standing `proud` on a solid face (the recess then only that deep). The host puts an
  `ACInPort` empty at the mouth, so `seat_on_model_inlet` seats the built C14 there and
  hides its baked `Inlet`.
  `power_tests iecdraw/`, `amiga_tests` "a1000/the C14 drawn". **The built C14 and C18 are the
  same drawing, baked** (2026-12-26, `gen_power_connectors -- --c14`), standing 1.5 mm out of
  the face they are on; the C8s are still their own bake.
  **The C13 and C17 plugs are RetroXR-models' `generic/iec-c13-plug`** (2026-12-26,
  `extract_mains_plugs -- --c13`, then `gen_mains_cords`): **a plug's origin is the inlet's MOUTH
  when it is home, its front 12 mm inside it.** The old plug was wider than the opening and only
  stopped against it, its socket 8 mm further in. So a C14 or C18 socket point stands at the
  mouth: `inlet_proud` is NEGATIVE for a mesh with the `stands` meta, and the socket goes that far
  OUT of the face (flush, the face would cover the opening). The chamfers and the earth are +Y on
  both; a socket turned by `Rx(180)` puts the plug in upside down, use `Ry(180)`.
  **A model's cord anchor that predates the contract is aimed out of the back**
  (`ApplianceMains._aimed_out`): the Panasonic CT-20D10B's `CableAnchor` has its -Z UP, so
  its cord rose out of the boot; the cord now leaves along whichever of its axes points
  most out of the set's back.
- **DC connectors are the plug's STANDARD** (2026-11-02: every barrel is, the handhelds'
  too): `barrel_3_5x1_35` (Game Boy, Lynx), `barrel_5_5x2_1` (Famicom, Super Famicom,
  Jaguar), `barrel_5_5x2_5` (NES: the NES-002 is 5.5 x 2.5 in every market; it was
  5.5 x 2.1 in the US, so a Famicom adapter fitted an NES), `eiaj_01` (GBC), `eiaj_02`
  (PSP), `eiaj_03` (Genesis 2, 32X, PSone, slim PS2, and the US Game Gear, whose jack is
  the MK-2103's -- the 5.5 x 2.1 `gamegear_ac_adapter` is Japan's and Europe's and fits
  none of the game's machines but the 5.5 x 2.1 ones, so it is only on the Power tab).
  Consoles that take the same barrel take each other's adapter. Voltage and polarity are
  not modelled. Keyed plugs keep their own names (`snes_dc_plug`, `gc_dc_plug`,
  `wii_dc_plug`, `dsi_dc_plug`, `ext2_plug`, `n64_psu_dock`). A 5.5 x 2.5 plug goes over a
  2.1 pin (loosely), not the reverse. Where each fact comes from: an adapter's plug is its
  RetroXR-models item's `plug` `barrel=` (a `common/powerkit.py` `BARREL` key); a console
  mod's row says what its jack takes in the same words, `"power": {"takes": "EIAJ-03"}`
  (`Connectors.BARRELS` / `of_takes`, `PowerProfiles.plug_of`; `takes` wins over `plug`),
  and a mod row's `power` is laid OVER its platform's or stand-in's row, so a handheld shell
  naming its jack keeps the stand-in's cells and bay. As with link cables, the models carry
  geometry and an empty at the mouth; the CONNECTOR is the game's (`Connectors`), named on
  the node or, for power, by these rows. `power_tests standards/`.
- **Mods add adapters and battery labels** (2026-11-02): `ModApi.register_power_brick` puts a
  validated row in `PowerBrickCatalog.extra` (`register_mod_brick`: fields, plug by
  connector or BARREL key, variants by the known model names, each form's anchors, scenes
  that exist); everything downstream already read the table. `ModApi.register_cell_label`
  adds to `BatteryCell._mod_labels`; `variants_for(size)` is what the cell rows offer and
  `label_texture` what a cell wears. Both are withdrawn with the mod. `power_tests
  modbrick/`, `cell_slots_tests labels/`.
- **D, 9V and coin cells** (2026-12-01): `battery_d`, `battery_9v`, `battery_cr2032`,
  `battery_cr2025`, BatteryCells of sizes "D", "9V", "CR2032", "CR2025" (`CellSlots.SIZES`),
  on the Power tab after the C. Nothing has a slot for them yet (BatteryBay knows the D's
  size). RetroXR-models generic/battery (D), generic/battery-9v, generic/coin-cell. The D
  and the 9V come in Black & Gold too; a coin cell's face is etched steel (one tone, a
  roughness map), which a cell wearing another print (a mod's) drops. A coin cell's physics disc has
  a beveled rim and 8x a real disc's inertia, or Jolt gives it a metre ball's and it lands
  on its rim (ArcadeToken). A mod can paint every size. `cell_slots_tests kinds/`. The LR44 and
  LR43 button cells (`battery_lr44`, `battery_lr43`, 2026-12-23; 11.6 x 5.4 and 4.2 mm) are made
  the same way, for bays such as the Game & Watch's.
- **Every object with a supply shows it on its menu.** A panel draws the Power section
  (`PowerMenuRows`) for whatever answers `power_input()`; the generic `ObjectOptionsPanel`
  asks every object it opens. The Game Boy Printer, the NES Satellite, the Super Scope,
  the Virtual Boy's pack and tap and `RetroExpansion` (the 32X, Sega CD, Disk System; a
  unit run off its console returns null and gets none) had a `PowerInput` and no
  `power_input()`, so their menus said nothing about it (2026-11-08). A new powered
  object needs the method too: `power_tests menus/`.
- **The Satellaview set** (2026-11-28): the unit takes the Super NES's fat plug in its own DC IN
  (PowerProfiles `satellaview`: `plug` "snes_dc_plug", `brick` "shvc032_ac_adapter", the SHVC-032 desk
  brick) and has a DC OUT (`dc_out`): `PowerOutlet` under a `DcOutlet`, which answers `mains_live_at`
  with whether the unit's DC IN has power. The SHVC-033 relay is a brick of form `relay`: its body is its
  5.5 x 2.1 plug, it has no mains side, and seated in a console's DC IN it is live while the DC OUT of an
  expansion under that console is, with nothing else in it (`PowerBrick.relay_outlet`). Binding or
  unbinding a unit announces `MainsPower.changed`. The unit's BS IN is a `signal_jacks` socket (the
  expansion row's `{name: {connector, at}}`), taking the AV selector lead's `satellaview_bs` pin; the
  row's `power_out_jack` places the DC OUT. The AV selector (SHVC-030, `SatellaviewSelector`) has the
  SHVC-032's DC IN and passes it on down its twin lead (`SatellaviewAvLead`, its far plugs captive in the box):
  the lead's DC plug asks the lead, the lead the captive socket, the socket the box. Its TV cable is a plain
  composite lead captive in three hidden OUT jacks; `av_through_map` gives them the front trio (the Super
  Famicom's) while it has power and a live machine there, else the back's. Tests: `satellaview_set_tests`.
  (2026-11-30) **A seated relay's DC OUT is TAKEN**: the relay's second connector is in it, so the jack's
  `snap_filter` (`DcOutlet.accepts`, from `relay_claimant`) refuses any other plug while a relay in the
  console over the unit draws from it. A restore or network seat still bypasses the filter, and the old
  "another plug in the DC OUT: the relay has no power" rule stays for that. **The selector's captive
  ends** (three leads now: the TV cable, the twin lead and `SatellaviewPinLead`, the thin black lead out
  of the model's `TunerCordAnchor` hole ending in the `satellaview_bs` pin, with no tuner behind it):
  each captive socket is moved as its plug seats so the plug's `cable_anchor` lands on the model's cord
  anchor (`_fit_cord`: a snap zone holds a plug at zone * grab point^-1). The plug is buried in the box
  and its shapes are disabled. The lead takes the cable's jacket colour (`CompositeCable.set_wire_color`;
  `wire_color` is the JACKET, `cord_colors` only tints plugs) and leaves as ONE cable
  (`CompositeCable.bundle_end`: the trunk anchors at that end's first plug, with no tails). Three tails
  pinned 4.4 mm apart in the box drove the rope non-finite. The ribbon lay is then held by the boot
  (`VerletRopeRender`: a trunk whose start is a breakout takes the end connector's roll whole), or it
  rolled about itself at the boot. **The lead's plugs are dressed through `RcaPlug.set_connector`**: a
  plain `connector =` after the plug's `_ready` left it in the phono groups, so both plugs seated in the
  Super Famicom's RF OUT.
- **Expansions with a supply of their own** (2026-11-02, `ExpansionPower`): the 32X
  takes its own MK-2103 in its ADAPTOR jack, beside the Genesis's. PowerProfiles keys
  such a unit by its expansion id (`sega_32x`: `inlet` "dc", `takes` "EIAJ-03", `brick`);
  a unit with no row runs off its console (64DD, Super Game Boy). The jack,
  `PowerInlet` on the unit, goes in the shell's own marker (a `SystemPower.MODEL_INLETS`
  name, RetroXR-models' newer 32X export has `DCInPort`), else the row's `power_jack` (a
  point in the shell's GLB frame: the shipped scanned shell predates its marker), else
  low on the back of the box; on a shell its drawing is hidden. The CONSOLE decides:
  `SystemPower.allows_power_on` refuses while a unit on it has no supply (the card names
  the unit and its adapter), a unit losing its supply under a running console switches it
  off (`on_expansion_power`, the same `_switch_off` as the console's own), and one getting
  it back with the console's switch left ON switches it on. A save records a plug in the
  unit's jack against the unit (`DcPort.get_device` falls back to the nearest spawned
  ancestor: the unit has no signal path). The **Sega CD** (Model 1 and 2) takes the
  Genesis Model 1's MK-1602, 5.5 x 2.1 centre negative (`sega_mk1602_adapter`; one forum
  post has a Model 2 on an MK-2103, every other source the MK-1602); the **Disk System's
  drive** takes its own HVC-025 (`hvc025_ac_adapter`: plug taken to be the HVC-002's
  5.5 x 2.1, UNVERIFIED) or six C cells in a bay cut into its underside (`ExpansionPower`
  builds the profile's `bay`; where the real drive's is was not verified). The C cell
  (`battery_c`, `CellSlots` size "C", seats `BatteryC<n>`) is RetroXR-models'
  generic/battery, its label painted by Codex in the AA's style. Neither the MK-1602 nor
  the HVC-025 has a model yet: primitives sized from the MK-2103 and the HVC-002,
  ESTIMATED. Both units are boxes, so the jack is on the back of the box. The **Game Boy
  Printer** runs on six AA only, no jack (Nintendo's support page): `GbPrinter` builds a
  BatteryBay under its body (`BATTERY_BAY`, cover `gb_printer_battery_cover`), refuses to
  switch on without all six, and goes off when one comes out. `power_tests expansion/`
  `units/`, `DevTools/room/expansion_power_probe` (windowed). **Each unit's adapter is on
  the card it is spawned from** (2026-11-03, `SpawnCatalog._unit_power_items`): an
  expansion's own card (sega32x, segacd, fds) returns before the console path that lists
  adapters, so the 32X's card offered a unit that will not start and not the MK-2103.
  It now lists the adapter each unit's PowerProfiles row names, plus any brick whose
  `fits` names the card. `power_tests spawn/`.
- **The AV switch** (`AvSwitch`, `av-suite.md`): its own mains cord, as the decks have (`ApplianceMains.hook_up`
  from the model's `PowerCordExit` strain relief, low at the back's left corner seen from behind; Show Power Cord on the
  System tab). Its supply lights the four label windows and nothing else: the slide is mechanical and routes the
  picture with no supply at all, so power simulation on with the cord loose is dark windows and a working switch.
  Until 2026-11-07 it had a 5.5 x 2.1 DC IN and a 9 V wall wart (`retroxr_av_adapter`); both rows are gone, and a
  room saved with that adapter drops it on load (`ScenePersistence.RETIRED_AV_ADAPTER`, logged `[AvSwitch]`).
  `av_switch_tests power/`.
- **Handhelds.** Cells in EVERY bay, or a live DC adapter where the hardware runs off one,
  or a built-in pack (GBA SP, DS, 3DS, PSP: treated as always charged, so the machine is
  always powered; their jack only charges, so it is not an inlet).
  **The N-Gages** (`ngage.md`, 2026-12-24) are between the two: a pack that comes OUT (`BL5C`, `BL6C`, flat
  packs) and a jack that only charges it (row key `charges_only`), so an empty bay is a dead phone on the
  charger or off it. `power_tests`, `ngage_tests battery/`.
  An object with bays counts only its cells; cells carry no charge level (a drain model is a
  follow-up). Base-game primitives get their bay from `PowerProfiles` `bay`
  (`BatteryBay`); a mod's shell that builds its own seats (xenu.gb) keeps them. **A fresh
  spawn's bay is empty** with its cover on: cells are the Power tab's AA/AAA rows. (It
  was seeded full for a day, 2026-11-03, from a misread note: the user's "the battery
  pack for the Game Boy should have batteries" meant the DMG-05 case below, and they
  want a handheld's own bay EMPTY.)
- **The DMG-05 Battery Case** (`dmg_battery_case`, form `battery_case`, 2026-11-03): Nintendo's
  Japan-only case of four C cells on a cord into the Game Boy's DC IN (the DMG-03's plug).
  Its row carries a `bay` (BatteryBay's spec), cut into the underside of its body; the
  seats and cover are the BRICK's, not its body's (`CoverSlots.HOST_META` on the body names
  the brick, which is what a save records). It is live at its plug only with every seat
  filled (`PowerBrick.bay_full`), and it is the one thing that comes FULL: a fresh spawn
  (in "spawned", not `CoverSlots.RESTORING`) gets `BatteryBay.fill`, cover on. Its size is
  an ESTIMATE (64 x 36 x 120 mm: four C side by side and the walls round them; no
  measured model). The DMG-03 stays a sealed, charged pack. `power_tests case/`.
- **A set has a cord of its own, as the decks do** (the user's call, REVERSED 2026-11-01:
  it was a C8 inlet): `ApplianceMains.hook_up(tv, shell)` from the RETRO XR model's
  `PowerCordExit`; a model with none (the Classic box, a mod's set like the Panasonic) gets
  an exit on the back it really has (`ApplianceMains._exit` -> `back_surface`), never the
  bounds' rearmost point, where a CRT's tapered back left the cord hanging in the air. A
  save from before has the set's plug recorded in a `PowerInlet` that is gone; the cord
  comes back loose. **Arcade cabinets keep a C14 inlet** (`PowerProfiles` row "c14", built
  by `SystemPower` on the back of the body and re-placed when the cabinet changes form) for
  the spawnable Power Cord (C13), which the arcade card offers. The TV's `_tv_enabled` is its switch position (a push-push switch latches):
  `is_on()` is switch AND power, so a pull darkens it and a replug brings it back.
- **Decks and the amplifier** (VCR, DVD, CD, cassette, record player, surround amp) have a
  cord of their own from their model's `PowerCordExit`. They go dead (nothing plays, display
  dark, amp silent) and come back. One a room AUTHORS (not `spawned`) starts with its cord
  hidden: furnished, plugged in behind the furniture.
- **A cord carried past its reach lets go of the outlet cleanly** (`CaptiveMainsCord`): a
  plug carried by hand past its cord's reach and seated was pulled out every tick and
  dropped AT the outlet, where the duplex's other socket took it back, so it traded sockets
  every frame. The pull goes through `MainsSync.release` (clear of the socket, which is shut
  for two ticks) and the tether reels it toward the appliance.
- **The spawn menu says where a model was sold and what its plug is**: a power row and its
  region tiles show the region's flag and the outlet of the variant's REAL wall plug
  (`MainsRegions.PLUG_OUTLETS`, `plug_glyph`, `flag_of`; `PowerSpawnRows.mark_of`), with
  "Type A" etc. on the tile and tooltip. It showed the region's own outlet, so a North
  American adapter (a Type A plug) wore North America's Type B.
- **Show Power Cord** (the device's System tab, devices with a cord of their own only): off
  puts the cord away, the plug out of its socket, and the device counts as plugged in out of
  sight. Saved on the host's `mains_cord` record and sent as `EV_MAINS_CORD_HIDDEN`.
- **The Virtual Boy runs on what is on its controller** (2026-11-01). The console has
  neither a switch nor a supply: its `PowerProfiles` row says `through: "controller"`, so
  its PowerInput reads (`PowerInput.through`) the intake of the controller in its port,
  which reads the unit on its back (`VbController.PackMount`), which reads its six cells or
  its jack. A supply line says the chain ("Controller: Battery pack: Batteries (6 AA)").
  The pack is the real one's outline (RetroXR-models `nintendo/virtual-boy/controller`
  MEASUREMENTS.md `pack`, 56.4 x 34.2 x 64 mm) in that model's `BatteryPackPivot` frame,
  its cells loaded end-on through the lid end in three columns of two exactly where the
  model's `BatteryAA1-6` are (front layer + toward the lid, back layer + away, as the lid's
  plates and springs have them), the lid a CoverSlots cover. The tap is the same box split
  as the model splits it: a base with a channel, the gray jack standing in it 19.8 mm
  toward the cord end with its socket facing the lid, and the lid (the box's back) a
  CoverSlots cover. **While the tap's lid is on, its jack takes no plug and the plug in it
  cannot be pulled** (CellSlots' rule for a bay, `VbPowerUnit._refresh_jack`); it goes
  back on over a plug, as the real one closes over the SNS-002's (a longer universal plug
  keeps a real one from closing; ours goes through it). The US tap takes the Super NES SNS-002's `snes_dc_plug`, the Japanese one the
  Famicom HVC-002's `barrel_5_5x2_1` (by the outlet region at spawn, saved as `variant`).
  The controller's POWER slide is the machine's latching switch (`SystemPower._latch`
  falls back to a port controller's `latching_power_switch()`). A fresh controller comes
  with its pack on, empty and shut, as one did out of the box; the card and the Power tab
  offer a second pack and the tap, and the card the SNES and Famicom adapters.
- **Bricks keep the region they were bought in.** A spawned brick is the Options region's
  variant (or the row's MAKE DEFAULT); a later region change does not re-form it, and
  `MainsSplice` splices a travel adapter in for its prongs as for any wall plug.

## Netplay

- Every mains lead (`PowerCord`, `PowerStrip`, `TravelAdapter`, `PowerBrick`) announces its
  seats as `CompositeCable` does, diffed against the last seating it reported
  (`MainsSync.report`, `EV_RCA_PLUG` / `EV_RCA_UNPLUG`, its own `net_seat_plug` /
  `net_release_plug`). Before 2026-11-01 mains plugs had no live event at all.
- An appliance's own cord is not an object on the wire: it is named by its appliance
  (`EV_MAINS_CORD_PLUG`, `EV_MAINS_CORD_UNPLUG`, `EV_MAINS_CORD_HIDDEN`, appended to
  `NetEvents.Event`, never renumber).
- Power itself is the host's: only the host (or an offline machine) gates and cuts
  (`SystemPower._on_power_changed` does nothing on a client). The mains region is a local
  preference, so a client may see a plug that does not fit its wall; the host decides.

## Saves

- A brick is a `composite_cable` entry, `kind` "power_brick", with `brick`, `variant`, its
  plugs and its body's pose.
- An appliance's cord is the `mains_cord` field of its OWN entry (`hidden`, the plug's pose,
  `device` + `port`), restored in pass 2 (`_restore_mains_cord`). An entry without it is from
  before appliances had cords: the cord comes back loose behind it.
- Bays and covers are CellSlots' and CoverSlots' fields, as for every object with them.
- A Virtual Boy pack is a `vb_battery_pack` entry and a tap a `vb_ac_tap` with its
  `variant` (PLAIN_SCENES: a pose, and their cells and lid as above). Which controller one
  is on is the CONTROLLER's `power_unit`, written even when null; a controller entry with no
  `power_unit` key is from before packs were their own and gets a fresh pack.

## Tests and probes

- `Tests/extension_cable_tests`: each region's head and outlet, power through it (and
  through a strip into it), its four lengths, a change of region, a save round trip, its
  token and its Power tab row (mark, hold picker, MAKE DEFAULT). Heads are baked by
  `gen_wall_outlet.gd -- --extension`.
- `Tests/power_tests` (headless, no core): the graph (wall, strip, a strip in itself,
  travel adapter), PowerInput's answer and words, cells, the option and a room with no
  outlets, a console's built inlet / gate / pull / push button, a handheld's latching
  slide, the Arcade Room's plates read off the scene, the TV's cord (plug, pull, remote,
  hide, menu, region), the decks' and amp's gates, a Game Boy's bay (seats, cover, cells,
  a cell pulled while running), the bricks (wall wart, in-line PAL with its 2.5 mm plug,
  inlet brick fed by a C7 cord, battery pack), a save round trip, the Power tab's rows and
  token, the cabinet's cord and an authored set's hidden cord, and the Virtual Boy (`vb/`:
  no controller, an empty pack, the lid, five cells and six under a switch left ON, the
  pack pulled, the tap and the SNES adapter, the controller unplugged, a save round trip
  and an old save, Japan's tap).
- `DevTools/room/power_probe` (windowed): unplugged / plugged in / the outlet close up / the
  set's plug pulled (frames for an mp4) / the cord hidden / a Game Boy's bay shut, open and
  full / the set's System tab. With mods mounted, a Game Boy may wear a mod's shell and its
  own bay; the primitives' bays render under `res://Tests/` (no mods).
- `DevTools/room/vb_power_probe` (windowed): a Virtual Boy controller face down with its pack
  on, the pack off with its lid off and six cells in (front layer's + ends at the lid),
  and the tap on the controller with the SNS-002's plug in its jack.

## The pretty models (mods)

The primitives stay the game's; RetroXR-models' adapters dress them as MODS
(`ModApi.override_power_brick`, docs/modding.md "AC adapters"): a GLB per region the
adapter was sold in (`model`), the plug's (`plug_model`), and for the N64's module a
`model_offset`. `PowerBrickCatalog.override_brick` validates and holds them per mod
(`drop_mod` on withdraw); `PowerBrick` wears them: the box (or a wall wart's blades
and box) gives way to the model, its collision and pointer boxes are fitted to what it
draws (a wall wart's stop at its face), the cords leave from the model's
`DCCordAnchor` / `ACCordAnchor`, an inlet brick's C8 sits at its `ACInAnchor` with the
model's pocket as its look, and the DC plug's lead leaves at its `CordExit`, ALONG its
-Z (`PowerBrick._dc_exit_axis` sets the rope's `end_exit_axis`, 2026-11-03; the rope's
default is the plug's own -Z, so an L plug -- the DMG-03's, the PSone's, the PSP's, primitive
or model -- laid its lead out of the back at right angles to the boot turning down). The
mods are generated in RetroXR-models by `mods/tools/make_power_mods.py` (sixteen,
`xenu.nesadapter` ... `xenu.3dsadapter`), checked and thumbnailed by
`mods/probes/powerbrick_probe` through `mods/tools/build_power_mods.sh`.
`power_tests models/` covers the game side with stand-in scenes.

## Not done / OWED

- A headset, the Quest and a real two-peer session: nobody has played with the rule on.
- The pretty models ship as mods (above); without them a brick is its primitive box. The
  N64 module's `model_offset` is read off its README (ConsoleSeat), not measured on a
  console with the model.
- The AGB-008 (a module IN the GBA's bay with a DC jack of its own) has no working form
  yet: the GBA runs on cells. The N64's NUS-002 docks into the console's rear bay (the
  module IS the plug); the stand-in's bay and module are primitives.
- The Virtual Boy's pack and tap are primitives in the base game; `xenu.vbpad`
  (RetroXR-models) dresses the controller, both units and both lids in the model's. Seating
  one is not announced in netplay (as the N64 paks are not). Both lids lift off where the
  real ones swing on hinges. Holding the model's controller (its hands on its grips, which
  run back from the pads where the stand-in's hang down) is OWED in a headset.
- No ModApi call registers a mod's `PowerProfiles` row or `PowerBrickCatalog` row yet (both
  have a static `extra` table to layer over the shipped one).
- Not gated: loading a tape or a disc, the CD tray, the cassette door (mechanical on some
  decks, motorised on others). Cells carry no charge level.
- The bay's walls take the shell's colour; the covers are CoverSlots' plain blocks.
- Consoles with no `PowerProfiles` row (no facts looked up yet) are always on.
