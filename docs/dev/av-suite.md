# §2c — the A/V suite

Moved verbatim out of `CLAUDE.md` on 2026-09-18; `CLAUDE.md` keeps the summary and links here.

### 2c. The A/V suite — the one thing here that is an actual test suite

`RetroXR/Tests/av_tests.tscn` — 62 cases over what reaches a television's inputs and
what it shows. Headless, ~90 s, **exits non-zero on failure**, so it is the one probe
that can be run as a gate rather than read.

```bash
"$godot" --headless --path RetroXR res://Tests/av_tests.tscn
"$godot" --headless --path RetroXR res://Tests/av_tests.tscn -- --only=display
```

Groups: `routing/` (real TV + VCR + composite leads — cords into the wrong sockets, a
crossed pair, two leads on one deck, a cord pulled — and, under `wiring/`, the aerial,
the RF switch's ANT socket and the Famicom's CH1/CH2 slide, see `tv-aerial.md`), `display/` (which input is shown,
what a blank input paints, a source that stops, a set switched off, snow on an
untuned aerial channel, a VGA monitor with no phono row, a source's own shader
stage, two sets sharing one machine), `guard/` (`can_paint` / `paint_screen` /
`release_screen`) and `audio/` (only the selected input is heard; a machine wired to
nothing is silent). Every case is a bug that shipped at least once.

Three things it took to make routing cases behave, all of them real behaviour rather
than test scaffolding:
- **Pulling a plug needs the whole panel shut.** Dropping one leaves it standing in a
  60 mm grab zone with four video sockets 18 mm apart around it, and the log reads
  `pulled VIDEO on TV` immediately followed by `seated VIDEO on TV`. `_unplug()` shuts
  every RcaPort in the room for the move.
- **And the plug frozen.** A live one falls back down past the panel and is caught by a
  socket on the way, ending up a perfectly good picture cord in the wrong input.
- **The phosphor accumulator hides the source.** With persistence on, the CRT material's
  `source_tex` is the ping-pong buffer, so the oracle is the set's own `_crt_source_tex`.

It is mutation-tested: reverting the deck to reading one cable, disabling the paint
guard, or restoring the frozen-frame bug each fails exactly the cases that name them.
Adding a case that cannot fail is worse than no case, so break the code and watch it go
red before believing a new one.

### A light gun aims at the picture, not at a plane (2026-10-15)

`LightGun` used to meet a flat plane through the screen mesh's origin and read x and y
off the mesh's bounds. The origin is the tube's RIM, and the glass bulges in front of
it (the stock tube 9 mm, the Panasonic CT-20D10B's 24.9 mm), so a ray from above ran
on past the point aimed at and the core was told a point below it. From a standing
desktop eye (1.65 m) 1.5 m from the Panasonic that was 40 px low on a 448-line frame,
61 px at 1.0 m, with a sideways error to match when standing off-axis. The stock set
added up to 11 px across: its 1.4:1 glass carries a 4:3 picture shrunk by `fit_scale`,
which the bounds knew nothing about.

`ScreenAim` (`Scripts/Objects/peripherals/screen_aim.gd`) meets the ray with the
glass's own triangles (`TriangleMesh`), interpolates the UV where it lands and runs it
through the CRT stage's own sums, `crt_warp` then `fit_scale`, read off the material on
the glass. A miss, a bar, or the glass seen from behind is offscreen. `LightGun` looks
it up every frame and rebuilds it only when the set or its tube changes. Three
`TriangleMesh` traps it met:
- **The triangle test is not watertight.** A ray straight down an edge two faces share
  meets neither; both tubes are grids with edges on the picture's centre lines, so the
  top middle of the picture fell through. A miss is retried 10 µm off the edge.
- **The returned normal faces whoever asked**, so it cannot tell front from back. The
  face's own normal, turned to +Z (every face of a tube bulging toward the player leans
  that way), is the front.
- `intersect_segment` falls through the same cracks; it is no way round the first.

`display/a light gun is told the picture point it is aimed at` holds the stock set to
half a pixel from a raised, off-axis eye, and to offscreen behind, past the edge and on
the bar. `DevTools/av/lightgun_aim_probe` (headless; `--shell=` any installed cabinet,
`--curvature=`) prints the old plane's error beside the new one for six eyes and fails
if the control shows none: Panasonic 61 px → 0.12, stock 26 px → 0.11. Dropping the fit
or the warp from `ScreenAim` fails it (13.7 and 24.4 px). The Wiimote's pointer
(`wiimote.gd`) still meets the old plane.

### Combination sets: a deck built into the cabinet (2026-10-21)

A cabinet carrying a `VcrSeat` / `DvdSeat` marker gets that deck built in (`TvDecks`,
`MediaTransport.build_into`). It is the ordinary `VCRPlayer` / `DVDPlayer`, instanced
under the set as `BuiltInVcr` / `BuiltInDvd`, rather than a second copy. Everything
the player touches is the deck's own code: the slot, the transport, the scan, the
remote and the netplay transport sync. What changes when it is built in:

- **Input.** It takes the composite slot after the cabinet's phono rows, so no
  `RetroTV.Source` value is added. That enum is on disk and on the wire
  (`EV_TV_SOURCE`). `TvPanel._builtin` files the deck there, because
  `_input_for_device` has no lead to find it by. The slot's sockets stay off, since
  `disable_absent_inputs` already turns off everything past the phono rows. SOURCE
  names the input with `RetroTV.source_name()`, which every banner and log now uses
  instead of `SOURCE_NAMES[...]`.
- **Body.** Not pickable, frozen STATIC (kinematic drifts under the host's rotation,
  as MediaSlot found), collision layer and mask 0. Its slot's `host` becomes the
  SET, so the media is collision-excepted against the body it is actually inside.
  Its `PointerArea` stays, so the remote targets it.
- **No lead.** Its A/V outputs are switched off, and `on_av_topology_changed` returns
  early. The feed is fixed: picture plus L/R onto speakers 0/1.
- **Save.** Its media is saved on the TV record as `"decks": {kind: {media, yaw}}`,
  and only when something is in a deck, so every other set writes the same bytes as
  before. The deck is never in `spawned`, and `_serialize_node` also refuses it, so
  ObjectSync cannot register it as an object of its own.
- **Netplay.** A node with no `net_id` but a registered ancestor goes on the wire as
  `{"$id": <set>, "$sub": "BuiltInVcr"}`. The old fallback was the absolute path,
  which named whatever the set happened to be called on the sending peer.
  `_media_state` gained a `sub` argument for the same reason (an RPC signature
  change; peers must be on the same build anyway). The heartbeat walks each
  registered set's decks.
- **Buttons.** The old box decks carried them on top, and `VcrControls` / `DvdControls`
  carry that whole panel, rigidly, from the top face's centre to the marker. The RETRO
  XR decks (below) are FRONT-panel (`MediaTransport._front_panel`): seated flush, their
  keys are already on the cabinet's face beside their own slot and display, and they
  ignore the controls marker (carried to it, they parted from both). Their seat puts the
  deck's front on the cabinet's face: the VCR's is 135 mm along the deck's +Z, the DVD
  player's 145. `_housing()` is the model's `Body` / `BodyPrint` (and the VCR's lamp and
  POWER, which `build_into` takes out of play with `set_active(false)`): the VCR's flap
  and holder and the DVD's tray stay, so media still goes in through them.
  `ButtonRow` (the set's own caps) is different: the caps keep their basis and the
  row walks the marker's axes, so that marker must NOT be turned. A turned one sent
  rows two to four into the cabinet in the first photo.

`combo_tv_tests` (13 cases) uses the reference cabinet
`Tests/fixtures/combo_tv_shell.tscn`, plus a copy with three phono rows written to
`user://` for the "no input left" case. `DevTools/av/combo_tv_probe` (windowed,
`--out=`, `--housing` the control that shows the decks' boxes) is the picture.

Headless runs of a set with a VCR and a DVD player sometimes print
`Initializing already initialized RID` and a few dummy `mesh_storage` null errors. A
stock set with LOOSE decks does the same (1 run in 8), so it is not the built-in
path. Not chased further.

### The RETRO XR decks: models, mechanism and display (2026-10-30)

`vcr_player.tscn` and `dvd_player.tscn` wear RetroXR-models' `generic/vcr` and
`generic/dvd-player` (`res://imported-assets/appliances/`, three mobile levels, their
contracts beside them) through an `ApplianceModel` node placed before
`PickableHighlight`. Every node the scripts, saves and netplay name is kept; only what
is drawn changed (`VCRBody` / `DVDBody` and the old clock are hidden, kept as nodes).

- **Keys.** `DeckFace.adopt_front_key` puts each scene `VRButton` on the model's key
  (`ApplianceModel.adopt_button`) and turns its frame a quarter about X, so the cap
  faces its +Y like every other cap and presses along -Y: the combo code and its tests
  read a key's facing off +Y. `set_color` would paint over a model key's own material,
  so the VCR no longer tints its keys and the DVD's box-button refresh skips adopted
  ones (`state_tint`). The VCR gained REC (no recording: a log and an OSD line) and
  POWER (the display and lamp to standby; the deck has no power state).
- **Sockets.** `DeckFace.seat_port` puts each RcaPort 1 mm out from the model's jack
  empty (10 mm proud of the panel, where a seated plug's origin goes) with
  `show_jack` off. The models print their own AV OUT legends: no `AvLegend`.
- **VCR mechanism.** `MediaSlot.ride_driver` lets a host ride the media itself. The
  VCR's `TapeSlot` is at the door where the holder grips a tape (35 mm of spine out),
  and Load runs from frame 24 (after the contract's hand push) with the tape on the
  contract's `tape_center` each frame and the model held at the same time
  (`ApplianceModel.seek`), so door, holder and tape move as one; the cassette's own
  flap follows `tape_door`. A restore is laid seated at once. With nothing in the
  slot, a tape a HAND holds at the mouth, flat and flap first, pushes the deck's flap
  by the contract's `door_vs_tape`, and it falls shut behind (`_follow_hand`).
- **The tape** is the real cassette (`VhsCassette`, ported from the model's demo):
  188 x 104 x 25 mm, wound by where the tape stands on its T-n, its flap, the face
  art on its 80 x 48 label and the spine art and a `SpineTitle` on the spine.
  The game draws the item's CLEAN chain (no VHS logo). **A mod swaps the MODEL only**,
  never the code: a hook on `VhsCassette` entering the tree sets `level_paths` before its
  `_ready` loads them (the `xenu.vhs` mod, 0.2.0+, puts on the BRANDED chain, the VHS logo
  moulded into the flap's lip; the replacement must carry the same nodes), and a path that
  does not load falls back to the game's own. A mod that draws the WHOLE tape (a `Shell` on
  `VCRTape`, or the `VCRTape`/`shell` dress claim: `xenu.vhs` 0.1.x did) has the game's
  `Cassette` step aside, and `SpineTitle` under the mod's `SpineLabel`, as the audio
  cassette does; before 2026-11-14 the tape drew twice. `deck_model_tests vhs/`;
  RetroXR-models `mods/probes/vhs_probe` (run with `-- --no-mods`, or an installed copy
  of the mod is mounted first and wins).
- **DVD tray.** `DiscSlot` is on the tray's `DiscSeat` when it is OUT, and on only
  while the tray is out, still and empty. OPEN/CLOSE opens or closes an empty tray,
  or ejects / reloads a disc (`MediaSlot.toggle_eject` through the ride driver, which
  lays the disc on `DiscSeat` through Open / Close). A disc laid on the open tray
  closes it, as a disc dropped in the old slot rode straight in.
- **Display.** A `VfdDisplay` over each model's `Display` (whose mesh is hidden),
  redrawn only when what it shows changes (the VCR's counter once a second). VCR:
  VIDEO / SP, the cassette (lit with a tape in), the tape counter H:MM:SS in seven
  segments (the time the old clock showed: the recording's, running on into blank
  tape), ST / SAP and REC PLAY PAUSE FF REW lit from `is_playing`, `_paused`,
  `_scan_dir` (or, stopped, `_wind_dir`). DVD: play or pause, TITLE nn CHP nn H:MM:SS from libVLC, or one word:
  OPEN, CLOSE, NO DISC, LOADING (1.5 s after taking a disc in), STOP, MENU.
- **A VCR with no set winds its tape from stop** (2026-11-03). REW from stop used to go
  through `play()`, which refuses with no TV, so a deck with nothing plugged in could not
  rewind at all. Now, stopped with no `connected_tv` (or no libVLC), REW / FF set
  `_wind_dir` and `_run_wind` moves the tape's place (blank, recording, playlist entry) at
  `WIND_SPEED` (60 s a second: a T-120 in two minutes), with no player and no picture,
  stopping at the cassette's ends; the key again stops it, the other turns it round,
  STOP / PLAY / eject / a lost supply end it. A recording's length comes from its header
  (`VCRTape.file_length`), else the tape's measured total shared out by size; one nothing
  measures is wound back past as if it took no tape and stops a wind going on into it.
  With a set connected, REW from stop is still the picture search (and FF from stop still
  does nothing there). A session gets `wind` and the tape's `place` in `net_get_state`.
  `deck_tests --only=wind` (`vcr_wind/`).

`deck_model_tests` pins all of it (keys on the model and facing out, sockets on the
jacks, the display, a restored tape seated and its flap open, eject to the mouth, a
load through the door, the flap pushed by a held tape and not by one held spine
first, the DVD tray empty and with a disc, a restored disc at its saved spin, the
words). `DevTools/av/deck_model_probe` (windowed, `--out=`, `--combo` for the cabinet
alone) is the picture and writes the mechanism's frames.

### The RETRO XR television: the set's stock cabinet (2026-10-30)

The spawn menu's **TV** is now `tv:retroxr_crt`: `tv.tscn` wearing the RetroXR-models
`generic/crt-tv` set (380 x 330 x 400 mm, origin at the body centre). The old box is still
**Debug TV** (`tv_model ""`), and every room that places a set keeps it, because the
arcade was laid out round that box. The three `tv_mobile*.glb` and
`tv_contract.json` live in `imported-assets/appliances/crt_tv/` (never edit a GLB; after a
re-import, put the extracted textures back to VRAM Compressed and the GLBs back to
`generate_lods=false`). **Godot never overwrites a texture it already extracted from a GLB**: a
new GLB whose atlas moved shows the old atlas's colors until its embedded pictures are written
over the `<glb>_<image>.png` files.

`RetroXRCrtShell` (`Scripts/Objects/tv/retroxr_crt_shell.gd`,
`Scenes/Objects/tv_models/retroxr_crt.tscn`) is an ordinary `RetroTVShell`. The model's own
ScreenSeat / PortSeat / SpeakerOutSeat / VgaPortSeat / AmbilightSeat place the tube and
sockets through `TvFit`, so the scene carries no hand-measured pose. On top of that:

- **Sockets.** The model marks each socket's mouth with an empty named like the socket.
  The shell renames each one `<name>Mouth`, so a recursive find on the set never meets an
  empty before the real `RcaPort`. It also names `RfPortSeat` from the aerial's mouth.
  `TvFit` now seats `RfPort` (`rf_port_seat()`, which any shell may name): without that it
  stayed at the stock pose, inside this deeper body. Four AV inputs stand in a column
  (`av_group_step` (0, 0.04, 0)).
- **Jacks.** The model molds its own phono jacks, so the shell hides the one each `RcaPort` draws
  (`_hide_own_jacks`, only where the port is within 2 mm of the model's mouth): 20 on this set, 15
  on the 27-inch. It runs on the set's `ready`, because the inputs are built after the shell is
  worn; run at once it found 6 of 20 (`av_tests` "draws no jack its model already molds").
- **Printing.** The model prints its own legends, so `print_legends = false` on the shell
  stops `TvPanel` printing a second set over them.
- **Keys.** `TvFit` now really calls `on_buttons_built` (it was documented but never
  called). The shell `adopt_button`s all twelve bezel buttons onto the model's keys.
  `VRButton.set_color` leaves a button with `state_tint` off alone, or the set's state
  colours repaint an adopted key.
- **Key door.** A push-push flap on a hinge of its own (`TvKeyDoor`, 2026-11-08; "The key
  door" below). While it is shut, and until it stands 60 deg open, the five keys behind it
  (AUDIO MODE, AUDIO OUT, CRT, ASPECT, STEREO) are not interactive. Saved and synced.
- **Lamp.** `PowerLed` takes a material of its own, lit while `is_on()`.

`DevTools/av/tv_model_probe` (windowed, `-- --out=`) checks the twenty sockets on their mouths
with +Z out of the back, the tube on ScreenSeat, the keys, the door, the lamp, a lead in
AV1 and a 1.5x resize. It renders front, open door, back with leads, and resized. Taking
out `RfPort`'s or the tube's seat in `TvFit` turns it red. Headset feel and the Quest are
OWED.

**Where the mains cord leaves (2026-10-30).** The VCR, DVD player, amplifier, record player and RETRO XR television models each carry a `PowerCordExit` empty, on every level, at the tip of the AC cord's strain relief on the back (`ApplianceModel.part("PowerCordExit")`; `power_cord_exit` in each `*_contract.json`). Its basis is identity, so a cord leaves along its local -Z, out of the back, as every cord anchor here does; the socket-mouth empties point the other way (+Z out). Nothing draws a cord from it yet.

**Where the remote aims (2026-11-15).** The RETRO XR television, VCR, DVD player, CD player and cassette deck models each carry an `IrReceiver` empty on every level (`ir_receiver` in each `*_contract.json`), identity basis, so its +Z points out of the front. On the decks it sits in the display window's mouth at its right end, the receiver behind the smoked glass; the television has a 12 x 7 mm smoked window of its own under the logo. `TVRemote._cone_pick` measures its 20° cone to that point and casts the sight line there (`RemoteTarget.receiver`: a device's `remote_receiver()`, else the first `IrReceiver` node under it; a set asks its shell's seat), and a remote behind the window's face does not reach the device. The record player has none and is aimed at in its middle, as is the bare stock body.

**Which devices the remote can aim at is RemoteTarget's group, never a physics query (2026-11-15).** `_cone_pick` used to gather devices with an 8 m sphere `intersect_shape(q, 64)` on the pointable layer, but every VRButton in the room is on that layer too (the remote's own 26 keys among them), so in a room of five sets and their decks the cap filled before some devices were reached: a player aiming at the sets in front of them got "aimed at nothing" while only the sets behind them were in range. `_aim_candidates` now walks `RemoteTarget.GROUP` (each device's own pointable bodies cached on it for 2 s by `_pointables`), so there is no cap. A key pressed at nothing logs why (`_explain_miss`: every device in reach, degrees off the 20° cone, IR window or behind it, what blocks the sight line), and taking a new target logs `now aimed at`. `tv_remote_tests crowd/` (a device behind 300 other pointable bodies; red on the old query).

**EJECT and VOL-/VOL+ on the CD player and cassette deck (2026-11-20).** `RetroAudioPlayer.remote_layout` puts EJECT on its own top row when the deck answers `remote_can_eject()` and a VOL-/VOL+ row under the transport when it names a `remote_level_knob()`; the record player answers neither and keeps the plain grid. EJECT is the deck's own open key (the CD's `_on_open_pressed`, the cassette's `DeckDrawer.press`). VOL± step that knob 0.05 (the TV's step) through `VRKnob.set_value`, eased over 0.15 s so the cap is SEEN to turn, which is also what sets the level, saves it and sends it to peers; a press mid-turn steps on from where the knob is going; greyed at either end. The CD's knob is its PHONES LEVEL (the only level it has), the cassette's is VOLUME. The DVD's EJECT is no longer greyed with no disc in: it is OPEN/CLOSE, and the front key opens an empty tray. `tv_remote_tests keys/`.

**"Nothing on the screen on Quest" was every key firing twice (2026-11-08).** The set's picture was never the
problem: the Quest's `files/logs/godot.log` showed every press of the RETRO XR set's keys TWICE (`[RetroTV] TV: pressed
POWER`, `pressed POWER`), so POWER switched the set on and straight off again, and MUTE, VOL and SOURCE undid
themselves. Only a FINGERTIP does it (the desktop ray and the laser go through `pointer_event`), which is why the
desktop and every render looked right, and the Debug TV's keys carry no fingertip gate, which is why it worked. Two
faults in `ApplianceModel.footprint_gate`, the gate every adopted key has had since 33500b15:
- **It judged the finger against the cap as DRAWN.** A pressed cap sinks 1.5 mm, so a finger drawing back passed
  `hover` over the sunk cap and was let go; the cap rose, the same finger was on the face again, and the key fired a
  second time. It now judges against where the cap RESTS (`ApplianceModel.cap_rest`: the cap's own turn, read at call
  time because `DeckFace.adopt_front_key` turns a front key's cap AFTER its gate is made, at the button's recorded
  `_mesh_local_origin`).
- **A finger through the key was let go.** In a headset a finger goes on through the cap and the cabinet; past the
  key's back (or the release radius, once `CONTACT_GRACE` ran out) the press dropped and came back on the way out.
  The gate is now a column 8 cm deep behind the face (`ApplianceModel.DEPTH`), and `VRButton.gate_holds` keeps a
  press held for as long as its gate allows the tip, whatever the distance. A NEW press still needs the tip within
  `trigger_radius`, so nothing reaches a key from behind the set.
The TV remote's own `_key_gate` had both faults and has both fixes. `appliance_pointer_tests` `poke/` now pushes the
fingertip 3 cm through every key, holds it there past the grace, and draws it out: each key must have fired ONCE.
Judging from the sunk cap fails 11 of the set's keys, and taking away `gate_holds` fails 11.

**The 27-inch set** (`tv:retroxr_crt27`, "27-inch TV" in the menu, 2026-12-22; RetroXR-models `generic/crt-tv-27`,
665 x 580 x 500 mm) is the same cabinet made bigger for the corner TV stand: `RetroXRCrt27Shell` extends
`RetroXRCrtShell` and names its own GLBs (`level_paths()`); every key, seat and the key door have the 14-inch set's
node names. Two things differ. Its back tapers to clear the corner's walls, so its body is the model contract's six
`solid` boxes (`body_boxes()`, `SOLID`), the door's pocket carved out of the front one. And it has ONE pair of speaker
outputs and no VGA: `RetroTVShell.speaker_out_count` (6, here 2) switches the outs past it off in
`TvPanel.disable_absent_inputs`, and AUDIO OUTPUT then offers TV SPEAKERS and STEREO only. `av_tests` "the 27-inch set"
holds it to the contract; `tv_key_door_tests` and `appliance_pointer_tests` run on both sets;
`tv_model_probe -- --model=retroxr_crt27` is the look.

### The key door: a push-push catch (2026-11-08)

The RETRO XR set's door over the five keys in the bezel's bottom right works as the front
doors of CRT sets did: a **push-push catch** (push to open, push to close) holds it shut;
a press on the shut door lets the catch go and a spring swings it out, usually slowed by a
damper; pushed back up until it clicks, the catch takes it again (US5877939A, a television
"snap door" that a press on the closed door unlatches and springs out; Hitachi 31CX5B's
manual, "push on the door"; the push catches sold for AV equipment's control flaps:
https://patents.google.com/patent/US5877939, https://www.manualslib.com/manual/502107/Hitachi-31cx5b.html?page=12,
https://allfixelectrical.com.au/products/small-push-catch-for-furniture-audio-video-equipment-part-dl1902).
Some sets had a pull tab instead (Sharp's "PULL-OPEN"); the RETRO XR model has none.

- **The rig** (`RetroXRCrtShell._build_door`): `KeyDoorPivot` stands on the door's own
  origin, its bottom edge, about whose X the model's `DoorOpen` turns it (+X is outward
  and down, 100 deg); `attach_part` hangs every level's `KeyDoor` under it, and
  `KeyDoorHinge` (a `TvKeyDoor`, which is a `VRSpringLatchedHinge` with `push_push`) has
  ONE box: the door as drawn in the pivot's frame, no margin, so it turns with the door.
  `DoorOpen`/`DoorClose` are no longer played. The old `KeyDoorButton` is gone.
- **Poked shut:** a fingertip on the outer face (`poke_close_faces` +Z) drives the door IN
  (overtravel, `push_push_overtravel_deg` = the angle that moves its top edge 2 mm); 2 mm
  past the FACE the catch lets go (`TvKeyDoor._on_poke_started` measures from the face:
  `VRSpringLatchedHinge` measured from wherever the tip came within `poke_face_margin`,
  12 mm, so the catch let go before the finger touched). The door then rides the finger
  out and falls open, damped (`_step_spring_open`: 7/s of what is left, at least 25 deg/s,
  about 0.7 s).
- **Open:** the same outer face, now facing down, is pushed UP by a fingertip; 3 deg past
  shut it latches. A finger taken away part-way lets it fall open again. A hand's trigger
  or a laser drags it (VRHinge), and home it latches there and then (`TvKeyDoor._process`,
  `HOME_DEG` 0.5, once it has been more than `AWAY_DEG` 5 from home: a trigger that
  unlatches it holds it AT home). Let go of part-way, it falls open.
- **Desktop:** a press on the shut door unlatches it (nothing is held, so the release
  asks nothing). On the open door, a press takes it WITH THE MOUSE (VRSlider.mouse_drag's
  arrangement, b8d67bfb): `_input` moves it by the mouse motion along its free edge's
  on-screen path (never under 360 px for the swing) and marks the motion handled, so the
  view does not turn. Home, it latches with the button still down.
- **Keys:** live while the door is unlatched and at least `KEYS_LIVE_DEG` 60 open
  (`_update_door_keys`, every frame, logged on change).
- **Saved and synced** as every spring-latched hinge is: `VRHinge._init` joins
  `ScenePersistence.CONTROL_GROUP`, the save records `value` + `latched` at
  `.../KeyDoorPivot/KeyDoorHinge`, ObjectSync sends both.
- Log: `[TV] key door: unlatched by <a fingertip|a hand|pointer>`, `pushed shut by ...`,
  `latched`, `fell open (...)`, `open (100 deg)`, `the five keys behind it are live|dead`.

`tv_key_door_tests` (build/ pointer/ mouse/ poke/ keys/ save/, a tracked fingertip and real
mouse motion), and `appliance_pointer_tests` tv: the ray takes the door shut and open, and
the keys once it is open. `DevTools/av/tv_door_probe` (windowed) films it. Headset feel OWED.

### The ray meets what the model draws: no padding (2026-10-30)

Every box the desktop ray (or a hand) meets on the RETRO XR VCR, DVD player, amplifier,
record player and television is what the model draws, with NO margin. Before, bodies and
`PointerArea`s stood 5-20 mm past the models and `adopt_button` padded every key 1.5 mm a
side. The padded shell stood in front of the television's twelve keys and the amplifier's
SURROUND MODE key by more than `InteractionResolver.ENCLOSURE_DEPTH` (5 mm), so the desktop
ray could not press them at all.

- `ApplianceModel.bounds(space, except)` / `node_bounds(node, space)` give what the close
  level (or a part hung under a pivot) draws in a frame. `fit_box` makes a shape exactly a
  box, duplicating it first (scene sub_resources are shared), and `fit_shapes` fits a
  body's and its `PointerArea`'s. `adopt_button` makes a key's box the key.
- **A control deeper than 5 mm needs a pocket.** `carve(box, pocket)` returns the box less
  the pocket (up to six boxes), and `fit_collision` lays them as `<shape>Carve<n>` siblings.
  The television's five door keys sit 7.6 mm into the bezel: the pocket runs from the caps'
  BACKS out through the front. A pocket floor level with the key faces ties with the key,
  and the shell wins the tie (the resolver returns the first of two non-controls). The door
  is left out of the body: it hangs on its own hinge, whose box is the door (`TvKeyDoor`).
- **The record player's plinth stops under the 33/45 caps.** The model's `Body` also
  carries the tonearm base, 48 mm higher. The dust cover's lever box is the whole cover, the
  body's `CoverShape` is the cover shut, and the tonearm's lever box is the whole arm. With
  the cover shut, the 33/45 keys are taken from the front, and the arm not at all.
- **The DVD player's keys are the remote's (2026-10-30)**: dark rubber caps with a word over an icon,
  and the navigation keys a round four-way RING (25 mm across, `common/applkit/geom.ring_arc`, the
  remote's arcs) round OK, in one round opening. Arcs and OK would overlap as boxes, so
  `adopt_button(..., exact = true)` (`DeckFace.adopt_front_key`'s `exact`, `DVDPlayer.RING_KEYS`)
  gives each its own triangles as its shape and a `footprint_gate`: a fingertip presses a key only
  over its own face, with no reach (the slots are 0.6 mm). `appliance_pointer_tests` `dvd/ring` checks
  that rays and fingertips in the gaps take no key. As boxes, 14 checks fail.
- `appliance_pointer_tests` checks it all: every key's box is its key, no body or pointer box
  is bigger than the model, and the desktop ray along a control's facing takes THAT
  control, with the set's door shut and open and the deck's cover open and shut. Putting
  the 3 mm key margin back fails 39 cases; dropping the television's carve fails the door
  keys. `DevTools/av/appliance_ray_probe` prints the same numbers for every direction.

### The RETRO XR remote: a handset with real keys (2026-10-30)

`tv_remote.tscn` wears RetroXR-models' `generic/tv-remote` (`imported-assets/appliances/tv_remote/`,
LOD0 inside 1 m, LOD1 to 2.5 m): a 175 x 50 mm two-AAA handset, keys up (+Y), the window along -Z,
100 mm ahead of the origin (the grip end 75 mm behind it: it was cut 25 mm shorter under the logo and the origin
stayed, so the keys and the tip did not move; `GrabPoint` and the hand poses went to z 0.055).
Its 26 keys are the grid's cells (`TVRemote.KEY_CELLS`; PREV/NEXT are `prev_ch`/`next_ch` on a
DVD); the stick now walks the keys themselves, and the floating grid is an option (below).

- **The remote names no device (`RemoteTarget`, 2026-11-09).** What it can aim at is any Node3D in
  `RemoteTarget.GROUP` (joined in `_init`) that answers `remote_layout()` + `remote_activate(id)`; the
  cells, the greying (`remote_cell_enabled`), a state key's face/tint/lean (`remote_cell_face`, sized over
  `remote_cell_faces`), a handset key's remap (`remote_key_cell`: the DVD's chapters) and when the grid is
  rebuilt (`remote_layout_key`: the set's 3D key) are the DEVICE's, in `tv.gd`, `vcr_player.gd`,
  `dvd_player.gd` and `audio_player.gd`. A new kind of target -- a mod's included (`modding.md` "Something
  the TV remote drives") -- touches no line of `tv_remote.gd`; do not bring a class check back into it.
  `RemoteTarget.layout` drops (and logs once) a cell off the 3-column grid or with no id/face; an unknown
  glyph prints as its key. `tv_remote_tests target/` (16) drives a device built in the test; the group
  check is mutation-tested. A remote that is a mod's own object (the aiming lifted into a reusable
  emitter) is NOT done yet.

- **Every key is a VRButton** under `Keys`, built in `_dress_keys` and dressed by `adopt_button`
  (1.5 mm travel along the key's -Z: the long end of a rubber keypad's 0.8-1.5 mm stroke, Diamond HMI's
  design guide, so a press is seen from arm's length; only the cap moves, the shape stays put). A key does what its cell does on the device the grid is
  showing, or, with no grid up (the remote lying on a table), on whatever `IrTip` points at;
  a cell the grid would grey or leave out does nothing, and the line says which.
  `press_key()` is that path; the grid's highlight moves to the cell pressed.
- **Shapes are what is drawn, with no margin:** each key's is its own triangles (the ring's four arcs and OK
  overlap as boxes), the `PointerArea`'s the shell's triangles, the body's the shell's convex
  hull (186 points from LOD0, made per remote: a shape kept in a static crashed the exit; Jolt takes it, and `simplify` pads it 1.6 mm).
- **A fingertip presses one key:** `press_gate` (`_key_gate`) keeps a touch to the key's
  footprint +1 mm and no higher than 3 mm over its face, and goes by angle round the ring's
  centre for the arcs and OK. `trigger_radius` 12 mm only reaches the widest key's corner.
  **The path that presses is VRButton's own touch** (not ControlPoke): `PokeTip.tip_of` of every
  `XRController3D`, by distance and the gate, with no physics query, so the held layer (17) never
  enters into it, and a cap sinking under the finger cannot pull a collider out from under it.
  The hand HOLDING the remote presses nothing (`PokeTip.is_poking` is false while its pickup holds
  something); the other hand pokes the held remote's keys as it pokes one on a table.
- **A cell pressed on the floating grid sinks its key** for `KEY_FLASH` (0.15 s, `_flash_key`,
  `set_latched_pressed`), DVD chapter cells included, so a press is seen on the handset however it
  was made; a key a finger or the laser is already holding is left alone.
- `IrTip` replaces the scene's `Tip` transform; the cone and the desktop crosshair are unchanged.
- `tv_remote_tests` (67): dress, shapes, the desktop ray at every key from above and tilted
  (and the 2 mm gap and the shell take no key: a 3 mm-padded box took the gap), touch, the
  key-to-cell map on a set, VCR, DVD and record player, aiming with no grid, every key's click
  sinking it alone along its own -Z, `poke/` (a REAL fingertip: an `XRController3D` on an
  `XRPositionalTracker` the suite registers, so VRButton's own path runs) pushed into every key
  lying down and seven held tilted in an active second hand whose thumb on STOP presses nothing,
  and `grid/`. Mutation-tested: travel back to 1.2, no grid flash, no press gate (VOL - fires
  beside POWER), the holding hand poking. `DevTools/av/remote_poke_probe` (windowed) records a
  fingertip poking six keys for an mp4.
  `DevTools/av/remote_model_probe` (windowed) renders it held at the RETRO XR set, a key down, the handset
  from above and the bay open with its cells. Headset feel and Quest cost (29 draws at LOD0, 3 at LOD1/2)
  are OWED.
- **The battery bay is the room's battery bay** (`_dress_battery_bay`): the model's `BatteryCover` becomes a
  `CoverSlots` cover (`tv_remote_battery_cover`, outer face down), taken off whole by hand, laser or mouse and put
  back, saved and synced as a Game Boy's is. The model's cover is hidden on every level and the slot's cover
  wears LOD0's (`CoverSlots.wear` on seating), so it is drawn at any distance. `BatteryAAA1/2` are `CellSlots`
  seats, shut in while the cover is on. **A remote fresh from the spawn menu comes with two AAA cells in**
  (`_seed_cells`, real `BatteryCell`s that can be taken out); a restored one (`CoverSlots.RESTORING`) has what its
  save says. The cover is left out of the shell's laser shape, so with it off the bay is open to the ray. A cell
  is taken from below through the body's convex hull only because `battery_aaa.tscn`'s pointer cylinder is 5 mm
  proud of the cell (radius 10.1 against 5.1); the model's real motion (press the latch tongue, slide toward the
  grip end, lift off) is documented on the node, not animated. `tv_remote_tests bay/` (10), mutation-tested:
  no seeding, the cover left in the laser shape, the far levels' covers drawn each go red.
  `CoverSlots._refresh` takes a `Variant`: a cover freed before its deferred refresh ran failed the typed parameter.
- **The keys are the menu; the floating grid is off by default** (2026-10-30). Held, the remote lights one of its
  own keys with the laser's hover outline (`VRButton.set_selected`, ORed into `_sync_outline`; starts on OK and
  keeps the last key from hold to hold). The holding hand's stick walks the light (`move_key`): to the nearest
  key in that direction by the keys' real places on the face, no further aside than 1.5x ahead, side distance
  counted 3x, never wrapping; on the ring it goes round the ring while another of its keys lies that way (left
  from the top arc is the left arc, not REW above it) and leaves it past the top and bottom arcs. Keys that do
  nothing on the aimed device are SKIPPED (`key_live`, the grid's own greying), the way the grid skips greyed
  cells; aimed at nothing every key is live. A stick click (or A/X) holds the lit key down while held, at least
  `KEY_FLASH`, and does its cell through `press_key` (a dead key still goes down and does nothing, as a real
  one would). Desktop: the arrows walk it, Enter holds it down. **The remote's own menu** (Tab / pointer
  menu, the generic `ObjectOptionsPanel` through `options_choices`, titled "TV Remote") has a "Floating
  button menu" Off/On row, `AppPrefs.remote_button_menu`, AUTOMATIC until the player picks (on at a desk, where the mouse hand has no
  stick to light keys with; off in a headset — `MenuStyle.is_vr_mode()`, read live). Only a pick is saved, under
  `remote_button_menu_choice`: the old `remote_button_menu` key was written on every save, so its `false` is the
  old default, not a choice, and is ignored. An APP preference, not saved on the
  remote and not synced — how the player likes to drive a remote, kept for every remote and every room, the
  way "Press Controller Buttons by Touch" is. On, the grid is exactly as before (the stick and arrows walk
  it, its presses flash the key) and no key is lit. `tv_remote_tests stick/` (33): the default, the outline,
  ten neighbours (ring, rows, no wrap, dead keys passed on a set), the REAL stick and click through a tracker
  (VOL- one step down, sunk while held, alone, back up), a dead key, a DVD's PREV/MENU, the desktop arrows and
  Enter, the menu row switching the grid on (shown, no key lit, the stick walks the grid) and off, and the
  prefs file written (the player's real file, restored byte for byte). Mutation-tested: default on, no ring
  rule, no dead-key skip, no sink, a key lit under the grid, not saved, no outline each go red.
  `DevTools/av/remote_stick_video_probe` (windowed, `--fixed-fps 30`) records it at the RETRO XR set and stills
  the menu.

**Every appliance key is pressed by a fingertip only over its own face (2026-10-30).** VRButton's touch is a
sphere round the key's centre (10 mm by default), so on the DVD's front panel a finger on the up arrow also
pressed MENU above it. `adopt_button` now gives every key `footprint_gate` (the cap's outline + 1 mm, no higher
than 3 mm over its face; the ring's arcs 0 mm), and widens `trigger_radius` to reach a wide key's corners (the
amplifier's 38 mm SURROUND MODE). `footprint_gate(..., face_axis)` takes the axis the face looks along: the record
player's 33/45 lie on the deck and press along -Y. `appliance_pointer_tests` `poke/` pushes a tracked fingertip
into every live key of the VCR, DVD, amplifier, record player and television (and the door keys with the door
open): each sinks its full travel, fires once, alone, and comes back up. Taking the gate off box keys fails it.

### The RETRO XR cassette deck and CD player (2026-10-30)

`cassette_player.tscn` and `cd_player.tscn` wear RetroXR-models' `generic/cassette-deck` (concept 1) and
`generic/cd-player` (concept 2), copied into `imported-assets/appliances/{cassette_deck,cd_player}/` as the other
decks are. Every node the saves and netplay name is kept; the old box, slit, lid and well are gone.

- **The mechanism is `DeckDrawer`** (`Scripts/Objects/media/deck_drawer.gd`), the DVD player's tray generalised: the
  model's `Open` / `Close` carry the medium on a seat the model marks (`TapeSeat` on the door, `DiscSeat` on the
  tray) through `MediaSlot.ride_driver`, the seat's turn included (the door tips 22 degrees). The slot's zone is put
  on the OPEN seat at setup and takes a medium only while the drawer is out, still and empty. The open key goes to
  `press()`: a full drawer ejects (or, parked, takes it back), an empty one opens or shuts. A restore lands shut.
- **Cassette:** it stands in the door as front-loaders take one (the playing side out, the exposed tape edge down).
  The spindles (`ReelL` / `ReelR`) stand at the angle of a drawn cassette's own hubs (`HubSupply` / `HubTakeup`, what
  the `xenu.cassette` mod draws; the deck runs after the shell, `process_priority` 1), or turn at the tape's speed for
  the stand-in box. The Compact Cassette itself is now the base game's too (see below), stepping aside for a mod's. The counter is the tape's place, a side's worth 0-999, from the last COUNTER RESET. REC
  presses and logs: the deck plays, it does not record. Its one knob is VOLUME (once REC LEVEL; see PHONES below). The meters read the PCM the deck pumps
  (`RetroAudioPlayer.wants_levels` / `levels`) and redraw at most 12 Hz. **They read in dB on their printed scale** (2026-11-07, `CassettePlayer.meter_fraction`): each mark's level lights the bar to that mark, piecewise between marks, a digital full-scale peak reads +6 (the meter's 0 is 6 dB under full scale), and the bars fall back at 0.9 bar lengths a second; before, the bar was linear in amplitude and the marks were print only. They read the PCM before VOLUME, as a deck's do. `deck_tests drawer/`.
- **CD:** the tray is the DVD player's (a trimesh `TrayBody` riding the drawer). The model has no REW / FF: those
  buttons stay for the remote's scan, out of play on the box. REPEAT and SHUFFLE choose what plays next through
  `RetroAudioPlayer._track_after` (SHUFFLE plays each track once, then ends unless REPEAT); they are the host's own in
  a session, not synced. OPEN mid-play stops. The display says OPEN / CLOSE / NO DISC / LOADING, else TRACK, m:ss,
  the two lamps and the 20-track calendar. PHONES and LEVEL are live (see below).
- **Collision:** the body and PointerArea are the model less the door / tray, and stop at the fascia
  (`ApplianceModel.fit_shapes(..., front)`): the molded knobs are merged into the close level's Body and stand 9-11 mm
  proud, which put the keys 9 mm inside the box and out of the desktop ray's reach. An open door has no collision of
  its own; the tape in it does once it is out.
- Both have a LINE OUT phono pair (`AudioLOut` / `AudioROut`) on the model's jacks, and a `PowerCordExit`.
- Tests: `deck_tests drawer/` (both mechanisms, the zone, the seat and its tilt, REPEAT / SHUFFLE, REW / FF off the box,
  the counter and its reset, REC, the spindles, the meters; mutating the seat's turn, the zone, REPEAT and REW / FF each
  fail it) and `appliance_pointer_tests` (every key: box, desktop ray, fingertip). How they look and run:
  `DevTools/av/audio_deck_video_probe` (windowed, `--deck=cassette|cd --album=<folder>`).

### Headphone jacks, and the RETRO XR headphones (2026-10-30)

**The jacks** (commit e744ce16). A handheld with no phono sockets wears a 3.5 mm TRS socket, `PhonesOut` (OUT,
`Channel.AUDIO_STEREO`), where its model's `headphone_jack()` says (`SystemAvPorts.build_phones`); a set's shell
names one with `PhonesSeat` (`TvPanel.seat_phones`). The jack is not in `ports`: a handheld plays from its own body
until the jack's lead reaches a SINK, and only then does `phones_carry_sound()` cut its speaker
(`audio_route()["socketed"]`). A sink is anything `get_device()` finds that answers `get_speaker_positions()`
(SpeakerPair, a set, now the headphones); the SOURCE owns its voices and puts its left channel at speaker 0 and its
right at speaker 1 every frame. A set's jack carries everything the set plays (`RetroTV.get_speaker_positions` hands
over the jack sink's), and the sink's `get_volume()` is folded into the set's level. The SP has no jack: its
`PhonesAdapter` in EXT.2 lends it one.

**The headphones** (`Scenes/Objects/appliances/headphones.tscn`, `Headphones` / `HeadphonesBody` / `HeadphonesPlug`;
model RetroXR-models `generic/headphones-portable`, assets `imported-assets/appliances/headphones/`). Spawned as
`headphones` (Objects, and every card with a jack). A `CompositeCable`, like the Antenna, with the difference that its
captive end HAS a plug: `PlugA0` sits for good in the headset's own hidden IN jack (`Body/LineIn`, on the left cup's
`CordExit`), so a jack's lead resolves to the headset as a sink by the ordinary path, and the whole routing above is
unchanged. `PlugB0` wears the model's plug and is the only connector a player touches.

- **Sound.** The host's two Meta XR voices go to the two pads, left channel left, right channel right. Dry: the game
  never calls `MetaXRAudioServer.set_room`, so no voice has a reverb or reflections send (`headphones_tests` checks no
  script calls it). One level and one law: the headphones push `Headphones.LEVEL` (0.7) at their source as a speaker
  knob does, and answer `get_audio_unit_size()` = 0.12 m, which `SystemAudio`, `MediaTransport` and (through the set)
  `RetroTV.get_audio_unit_size()` use in place of their own: full level within 12 cm of the head, 1/d past it. Worn,
  the cups' middle IS the head's middle, so gain 1.0; a metre off on a desk the same pair plays at 0.084, 0.12 of worn
  (-18 dB), the leak of open foam headphones. `hold_off_head` still holds each voice 25 cm out along its own
  direction, so worn they are hard left and hard right without the HRTF's near-field dulling.
- **Worn** is placement only. VR: let go within 0.28 m of the view point; grab to take off. Desktop: "On your head"
  in the headset's menu (`ObjectOptionsPanel` rows through `HeadphonesBody`), or the PLUG's menu once worn (the camera
  is inside the band, so the pointer cannot reach the headset). Saved (`carried_body_pose()["worn"]`); not sent to
  peers, who would otherwise put the headset on their own heads: they see it where its synced pose is.
- **Band size** (Small / Medium / Large: each ear piece 0 / 8 / 16 mm out of its slider) rides a hidden `VRSlider`
  (`Body/BandSize`), so the articulated-control walk saves and syncs it, as the turntable's SpeedSwitch does.
- **Collision** is what the model draws: boxes along the band's arch (the padded strip in them where it runs), the two
  sliders, and per side the pivot, strip, cup and pad as cylinders, on the body and its PointerArea alike; the open
  middle of the band is empty. The plug's box is its mesh's.
- `headphones_tests` (scene, jack, tv, sound, wear, save, ray; 49 checks). The sound group drives the real
  `SystemAudio.update_position` with a recording stand-in for the SDK (headless has none).
  `DevTools/av/headphones_probe` (windowed) renders the headset and records its plug going into a Game Boy Color's jack.
  Listening (the probe runs no core), the Quest and a real session are OWED.
- Not yet: the record/cassette/CD players (`audio_player.gd`) do not read a sink's `get_audio_unit_size`, so through a
  set's jack they are heard at their own law; the CD player's PHONES jack is not a socket yet.

**`WornHeadset`** (`Scripts/Objects/audio/worn_headset.gd`, 2026-12-24) is what the headphones share with the N-Gage's
headset: the captive end, the sink contract, worn and off, the save. `Headphones` and `Earphones` extend it and say where
the ears are (`_ear_points`), how it sits on a head (`_worn_offset`) and what moves when it goes on (`_on_worn_changed`).
**`Earphones`** (`ngage_headset`, `ngage.md`) is two buds, a button and a cord in one of two fixed layouts, lying or worn;
nothing in it hangs or swings. Its plug is 2.5 mm (`trs_2_5_plug`), a connector of its own: a model's `headphone_jack()`
may carry `"connector"`, and `TrsPort.take()` makes the socket that one's before it is ready.
**`DsHeadset`** (`ds_headset`) is the DS's: one speaker, so both channels play at the left ear, and a microphone on an arm
(`microphones.md`).

### The 3.5 mm TRS to stereo RCA adapter (2026-11-17)

`trs_rca_adapter` (Electronics tab, "3.5 mm to RCA Adapter"; `Scenes/Objects/cables/trs_rca_adapter.tscn`,
`TrsRcaAdapter`; model RetroXR-models `generic/trs-rca-adapter`, model `mini`, on `trs-plug`'s lathe; asset
`imported-assets/connectors/trs_rca_adapter/`). The molded black block: a 3.5 mm stereo plug (`trs_plug`) out of a
smaller, chamfered face at one end, the left (white, +X) and right (red, -X) phono jacks out of the other.
RfModulator's arrangement: a `CompositeCable` of ONE plug and no rope, `PlugA0` the whole block, its jacks
`AdapterRcaPort`s (`RcaL`/`RcaR`, AUDIO_L/AUDIO_R) on the model's `RcaJackL`/`RcaJackR` mouths, so a phono pair from
them is, to AvGraph and AvSource, a pair from whatever the plug is in, and is saved under the adapter. The jacks take
the DIRECTION of the socket the plug is in, set in `_resolve`: OUT in a PHONES (a deck's, a handheld's, whose own
speaker is then cut), IN in the PC speakers' line in (a deck's phono line out plays through them).

The models item also builds a 1/4" (6.35 mm) model (`quarter`), which the game does not ship: nothing in it takes a
1/4" plug. `av_tests phones/` (four cases, each with a loose-adapter control); `DevTools/av/trs_rca_adapter_probe`
(windowed) is how it looks, loose and in a CD player's PHONES with a phono pair in it. The headset and the Quest are OWED.

### Optical (TOSLINK) audio (2026-12-01)

`toslink_cable` (Electronics tab, "Optical Audio Cable"; `Scenes/Objects/cables/toslink_cable.tscn`): a 1.5 m black
4 mm cord, a JIS F05 plug at each end (connector `toslink_plug`, "an optical (TOSLINK) plug"), the plug model
RetroXR-models `generic/toslink-plug` (`imported-assets/connectors/toslink_plug/`). One cord, both channels, as the
3.5 mm lead. The model's clear `DustCap` is hidden on both ends in the scene: a lead in the room is one in use, no
other plug models a cap, and a blended cap is a transparent draw per plug on the Quest. Keyed: both grab points are
a turn about Y (HDMI's), so the plug's flat side (+Y) stays up with the socket's and its chamfered corners down.

`ToslinkPort` (`toslink_port.gd`, `.tscn`): an RcaPort, `channel` pinned to AUDIO_STEREO, `direction` from the scene
(IN by default; a console's DIGITAL OUT sets 0). AvSource routes AUDIO_STEREO -> AUDIO_STEREO as it does a TRS lead,
so nothing downstream knows it is optical. Its mouth (`ToslinkJack`) is a primitive: a 12 x 10 x 1 mm bezel and a
dark 6.2 mm F05 opening, chamfers toward -Y; the zone stands on the bezel, 1 mm proud of the panel, where the plug's
body face stops. The repo's console jacks (PS2/PS3 `optical_jack`) are about 0.4 mm narrower than F05, so a seated
plug may poke 0.4 mm through a modelled jack's walls; nothing compensates.

The amplifier's **OPTICAL IN** (`OpticalIn` on `surround_amp.tscn`, between AUDIO IN and SPEAKERS at x 0.115, a
turn about Y so it stays flat side up; an `OpticalLegend` label over it). Same sink as AUDIO IN: two machines, one
on each input, are both the amplifier's sources and both play at the knob's level. The receiver model has no
optical jack yet, so the port draws its own bezel; the model should get one (then `show_jack` off, as on the RCAs).

The game's lead is `Connectors.GAME_LEADS["toslink_plug"]`, not ROOM, so a console mod listing `toslink_plug` in its
`sockets` is offered it. `av_tests optical/` (registered, seats right way up and capless, save round trip),
`speaker_tests amp/... OPTICAL IN`, `mod_tests` sockets (offered on the card).

### The base game's Compact Cassette, and the CD player's PHONES (2026-10-31)

(2026-11-08) The album's pictures go on the labels the cassette's shell draws, the game's or a mod's: a mod shell's
`LabelA` / `LabelB` are painted by `CompactCassette.paint_label` as the game's are; the stand-in quads are only for a
cassette with no shell labels (`mods.md` "A mod's shell still takes the album's pictures", `audio_cassette_tests art/`).

**The audio cassette wears a real Compact Cassette in the base game** (`CompactCassette`,
`Scripts/Objects/media/compact_cassette.gd`): RetroXR-models' own `generic/audio-cassette` (the same model the
`xenu.cassette` mod ships, so no new credit), its three mobile levels in `imported-assets/appliances/audio_cassette/`.
It is a port of the model's own Godot script: the packs are blend shapes and the hubs and tape runs follow the tape's
place (`AudioCassette.tape_progress`, eased 0.25 s), so the deck's spindles, which read `HubSupply` / `HubTakeup`,
follow it as they followed the mod's. The stand-in box and label block are hidden (the scene stays whole), the
collision box stays the body's 100.4 x 63.8 x 12 the slot was cut for (the drawn side ribs are 102.4 across), the
album's name is written on side A's paper and the album's pictures go on the model's two labels (else the stand-in's
cream). **A mod dressing the cassette wins:** AudioCassette puts its shell on in `_ready` only while no mod holds
`AudioCassette/shell` (`ModManager.dresser_of`) and no `Shell` is on it yet (a mod's hook runs as the node enters the
tree, before `_ready`), so a tape is never dressed twice; `[Cassette] audio cassettes dressed by <who>` says which,
once. `audio_cassette_tests` (shell, tape, mod: a claim, a claiming hook, a hook with no claim; dropping either check
fails it). A probe that must show the stock cassette passes `-- --no-mods` (mods.md).

**The CD player's PHONES is a live 3.5 mm jack** (`PhonesOut`, a TrsPort OUT on the model's `PhonesOut` mouth; the
model's jack is now 3.5 mm, the size of the RETRO XR headphones' plug) and **LEVEL a live knob** (`LevelKnob`, a VRKnob
turning the model's `PhonesLevel`, which keeps its own node on every level; saved and synced as every knob). In
`audio_player.gd` a lead in PHONES takes the deck's sound INSTEAD of its line out and its own speakers
(`phones_sink()`, `_via_phones`), at the LEVEL knob's level on both channels (`set_phones_level`). Every deck now reads
its sink's `get_audio_unit_size()` each frame, so through headphones, or a set whose jack has headphones in it, the
disc, tape or record plays at the headphones' near-ear law.
`headphones_tests cd/` (PHONES over a line out to a set, the distance law, LEVEL, pulled back to the line out, a set's
jack); `appliance_pointer_tests` checks the knob's box is the knob. How it looks: `DevTools/av/bring_in_probe`
(windowed, `-- --no-mods`).

**The volume knobs turn with a ROLL OF THE WRIST** (2026-11-20, `VRKnob.follow_roll` in the scene): the CD player's
LEVEL, the cassette deck's VOLUME, the computer speakers' and the surround amp's VolumeKnob. A fingertip walked round a
20 mm cap was the old way, and the hand can barely do it. Take hold with the trigger and roll the hand: clockwise is
louder, 1:1, and letting go and taking hold again ratchets it. A LASER holding one of these knobs follows the wrist too,
polled each frame, because the ray hardly moves on the cap as the wrist turns (`knob_tests roll/`; `deck_tests out/`
checks all four scenes keep the flag). Headset feel OWED.

**The cassette deck has PHONES too (2026-11-07)**: RetroXR-models `generic/cassette-deck` gained the CD player's
3.5 mm jack (`Phones`, the `PhonesOut` mouth) in the column between the door and the transport keys, under EJECT and
level with the keys' middle (x -51 mm, z -22). **It has no knob of its own: the deck has ONE knob, VOLUME** (the
model's old REC LEVEL, relabelled; `LevelKnob`, the output level, persisted by path), which sets the line out and
PHONES alike, so `CassettePlayer` holds `phones_level` at 1.0. The dressing is one function for both decks,
`DeckFace.dress_phones(deck, model, knob_path, tag)` (the jack seated `PHONES_SEAT_BACK` behind the mouth; with a
`knob_path` the model's PhonesLevel hung on that knob, as the CD player's; an empty path, the jack alone).
`headphones_tests cassette/` (the `cd/` checks, run by one `_deck_phones` helper on LevelKnob, plus one knob only, no
PhonesLevel drawn, the headphones' own level at full); `bring_in_probe` shoots `headphones_in_deck_phones.png`,
`deck_phones_close.png` and `deck_volume_close.png`.


### Side A and side B (2026-11-07)

**Where side B begins is the album's playlist**: a `#SIDE B` line before its first track
(`RomLibrary.playlist_side_marker`: trimmed, any case, `#SIDE: B` too; `#SIDE A` is read as nothing).
`RomLibrary.music_sides()` cuts `music_tracks()` there, counted over the entries `playlist_entries` kept, so a
missing file does not move it; no playlist or no marker puts every track on side A and leaves side B blank.
`music_tracks()` is unchanged: the CD plays the whole album.

**Which side plays is how it went in** (`MediaSide`): a cassette and an LP record the hand's release pose
(`let_go` / `release_basis_in`, RetroDisc's arrangement: the snap zone squares the body before the slot sees
it) and say which local axis is side A's face (`side_a_axis`: the cassette's +Z out of the deck, the LP's +Y up)
and what they turn over about (`flip_axis`: the cassette's upright, so the exposed edge stays down; the LP's
X). `MediaSlot` / `MediaTray._accept` seat side B turned half round and keep `seated_side`; `restore()` takes
the side from a save (`media_side` on the deck's entry, left out for side A) or the insert event (`side`).

**The deck plays that side** (`RetroAudioPlayer.plays_sides()`, the cassette deck and the record player):
`_tracks` is the side's, laid out by real lengths (`TapeSides`, from `MusicLengths`: VlcPlayer.probe_length_ms,
libVLC's local preparser, on a worker, cached in `user://music_lengths.json` by size + mtime, an estimate from
the size until then). **Only once laid out** (`_laid_out()`: lengths for every track and a side length) do the
side rules apply; a track list set by hand keeps the one-run behaviour, which is what the old `wind/` cases
drive. An album with no tracks on either side has no sides.

- **A cassette** is the shortest C46 / C60 / C90 / C120 holding the longer side plus 5 s
  (`TapeSides.tape_minutes`, written onto `AudioCassette.tape_minutes`, which `CompactCassette` winds its packs
  and gauge to). **The tape has ONE place**, `tape_progress` (0 = side A's start = side B's end): side A winds it
  up, side B down, so a new tape turned over stands at side B's END (rewind first), and side A stopped at 60 %
  is side B at 40 %. `tape_track` / `tape_time` are exact for the side they were written on (`tape_side`); a
  flipped tape is placed from `tape_progress`. After a side's last track the tape runs on as **blank tape**
  (`_blank`, seconds into it; `_track_idx` = the track count; a faint hiss, `TAPE_HISS`) to the side's end and
  parks there; FF winds off the last track into it and REW back out of it into the last track. Spindles pair by
  POSITION (turned over, ReelL carries HubTakeup, its angle negated), the counter is the side's share, the VFD
  prints `A` / `B` between its arrows, and `tape_speed` is negative on side B.
- **An LP**: the arm's band is the LONGER side's music, each track its share BY LENGTH (it was equal shares);
  a needle past a shorter side's music is in the run-out groove and plays nothing (`_track_at` -1).
- **Netplay**: the insert event carries `side`; `net_get_state` carries `blank`, so a client follows the host
  through blank tape; the album manifest marks side B's first entry (`side_b`) and a peer that assembles the
  album writes `#SIDE B` back into its playlist (`NetObjectSync.assembled_playlist_text`).

`tape_sides_tests` (marker, model, seat, deck, record, save, net; mutations: no flip, no marker, no blank run).
Rebuilt `vlc-godot` is needed for measured lengths (a build without `probe_length_ms` estimates, warned once).
Headset feel (turning a cassette over in the hand), a real album on the Quest and a two-peer session OWED.


### RetroXR's own labels (2026-11-09)

A cassette's or an LP's side with NO picture of its own (`MediaLabelArt.album_side` found none) wears a label
RetroXR draws: `MediaLabelPainter`. The design is the mock-up the player approved: a cassette's cream label with the
album's name on the writing strip (two lines at most), warm stripes on side A and cool on side B split about the
window's middle line, the side in a circle and the tape (`TapeSides.tape_name`, e.g. C46) in a plate of the same size
either side of the window, and RETRO XR / SIDE A · STEREO along the foot; an LP's round label, red for side A and
blue for side B, with up to three lines of name above the spindle.

- **The name is fitted by a pure function** (`fit_name`, with `cassette_name_fit` / `lp_name_fit` for the two boxes):
  one line (not under 3/4 size), then one line without its trailing `(...)` / `[...]`, then 2 (3 on an LP) even lines
  by words, then cut at a WORD with "..." at the smallest size. `audio_cassette_tests name/`.
- **It is drawn once on a SubViewport and READ BACK** (with mipmaps), then the canvas is freed; cached by what it shows,
  and a second ask waits for one already being drawn. **The read is checked against a pixel the label must have** (a
  cassette's paper corner, an LP's ground): a canvas read before it drew held the freed GPU memory of a deck's VFD,
  which came back as an LP's label (measured). So it draws for three frames and retries a wrong read twice.
- **Headless there is no renderer to read**: the painter returns a plain card of the label's size and colour, so the
  suites exercise everything that wears one; how it looks is a windowed probe's.
- The loader says NOTHING for a slot whose path is "" (`MediaLabelLoader.request` skips an unchanged empty path), so a
  medium takes "no picture" from the path itself (`_missing_a` / `_missing_b`). A found picture always wins; side B
  with only side A's picture now wears RetroXR's label, not side A's picture.
- **The cassette knows its tape before any deck** (`AudioCassette._measure_tape`, the same `TapeSides.tape_minutes`
  over `MusicLengths`), and `tape_minutes`' setter redraws the label when a deck measures differently.
- `CompactCassette.fit_on_paper` passes a picture already the label's shape through as it is (no squeeze to 512).
- `deck_tests label/` and `audio_cassette_tests shell/` hold the new rule (a 1024 x 462 cassette label, a 512 LP).

### A music CD's and a DVD's case (2026-11-25)

A row in the spawn menu's CDs list and its DVDs list has a **case button** left of the name (as a disc game's row
has): the album in a jewel case, the DVD in the black polypropylene keep case, its disc on the hub. Both are
`RetroGameCase` (`media_kind` "cd" / "dvd", `media_path` the album or the DVD, both saved); the plain variants,
`MediaCaseArt.CASES`. A case's hub takes ANY 12 cm disc now (a game's, a music CD, a DVD: the group `case_disc`
their scenes carry), as a real case does.

**The paper is the player's own pictures, found by name** beside the album or the DVD (png, jpg, jpeg or webp;
`MediaCaseArt.paths`). They get there as any file does: copied into the library, or sent through the web file manager.

| the thing | front | back | spine |
|---|---|---|---|
| a folder (an album of tracks, a DVD's folder), inside it | `cover` / `folder` / `front` / `album` | `back` | `spine` |
| a file (one track, a playlist, an `.iso`), beside it | `Name.png` | `Name back.png` | `Name spine.png` |

- The front is the picture the disc's own face already uses (`MediaLabelArt.album_side`).
- **A front wider than tall is the whole sleeve** in one picture, back | spine | front, the way a DVD's cover is
  scanned (`SLEEVE_ASPECT`); a jewel case's is laid out as a game's wrap is.
- **A CD's back wider than 5:4 is its whole tray card** (150.5 x 118 mm): the spine is cut from its left strip
  when there is no spine picture, and neither strip is left on the back.
- **Whatever is missing is RetroXR's own paper** (`MediaLabelPainter.case_sheet`: the name on the front and turned
  down the spine, the stripe band round all three), drawn once per name at the widths `GameCaseModel.panel_widths`
  gives and cut into the panels that are wanted. A case with no pictures at all still reads as that album's.
- The pictures are decoded and joined on a pool thread (`MediaCaseArt.decode`), read when the case appears (a
  spawn, a restore): one added afterwards shows on the next case. The DVD's own disc still has no printed face.
- **Any case by itself**: OPTIONS > General > *Cases in the Objects List* (`AppPrefs.cases_in_objects`, off by
  default) puts a row for every case there is a model of on SPAWN > Objects (`SpawnCatalog.case_rows`, read
  from the contracts, so a new model lists itself; token `game_case:<family>:<variant>`). Each spawns that
  case empty, its paper blank. The list follows the switch at once. `spawn_menu_tests case_rows/`.
- `game_case_tests` ("a music CD and a DVD come in their own cases", "a media case's paper is the player's
  pictures") and `spawn_menu_tests media_list/`. Headset look OWED.

### Pass-throughs: a device in the middle of the signal (2026-11-02)

The 32X has an A/V IN and an A/V OUT (`expansion-carts.md` 2j″): the console's lead goes
INTO it and the set's lead comes OUT of it. Nothing before it stood in the middle of a
picture -- the RF switch is a lead, not a device -- so `AvGraph.links_for` now splices
one out, and every reader of the graph is unchanged:

- A device answers `av_through_in()`, `av_through_out()` and `av_passes()` to be a
  pass-through (`RetroExpansion`, through `ExpansionAv`). `AvGraph.is_through`.
- A **source** whose output reaches a pass-through's IN is also given the
  pass-through's onward links, with the source's own socket as their `out`. So
  `AvSource.resolve(console)` finds the set as its sink, `TvPanel._input_for_device`
  files the console on the set's input, and the console's own menu finds the set it
  is wired to.
- A **sink** whose input is cabled to a pass-through's OUT sees the socket feeding the
  pass-through as the `out` (`AvGraph.source_of`). The arcade cabinet's VIDEO IN, the
  amplifier's `_notify_upstream` and the set's `miswired` all read their source as
  `out.get_device()`, and get the console, not the 32X.
- The pass-through itself reads its OWN sockets unspliced (`AvGraph.own_links`): it is
  asking what feeds it. A spliced link carries `via` (the pass-through).
- Not passing (`av_passes()` false) or nothing in its IN: the link stays as it is, its
  `out` the pass-through's own socket, whose device no sink takes a picture from.
- The cord index carries over unchanged. Right for every pairing that can be cabled
  today (the console's socket and the 32X's are all `MultiAvPort`s, one cord-to-signal
  map, and one mini-DIN lead between two of them carries all of it); a pass-through
  between sockets with different maps would need a mapping here.
- **The pass-through must tell its feeder when to look again.** A cable tells only the
  devices its own ends sit in, and the set's lead on the 32X's A/V OUT never touches
  the console. `ExpansionAv.on_topology` tells everything cabled to the unit (and what
  was, last time), guarded against two pass-throughs cabled into each other.

`av_tests` `routing/` holds it: `a Genesis reaches the set through the 32X's A/V OUT`
seats the set's lead first (the control: no Genesis on the set), then the Video Link
Cable, and pulls and re-seats each; `an unpowered 32X passes nothing`. Mutation-checked:
no splice fails 8 checks, a 32X that tells nobody 4, a 32X that always passes 2.

### The Dreamcast's VGA Box: sockets behind a switch (2026-12-29)

`VgaBox` (`dc_vga_box.tscn`, spawn and save kind `dc_vga_box`) is an `AvAdapter`: its plug goes in the
console's AV OUT, and the box's sockets speak for the console (`AvAdapter.device_of`). They are a VGA
(`AdapterVgaPort`) and a 3.5 mm stereo (`AdapterTrsPort`) on one side, S-Video and phonos on the
other. `AvAdapter.jack_live(jack)` is the hook for a switch: at PC only the VGA has the picture, at
TV only the S-Video and the yellow phono. The sound is on both sides either way (not measured).
The switch is a `VRSlider`, saved with the articulated controls; the leads in the box are saved
under it (`save_owner`).

flycast is told which cable it is on (`reicast_cable_type`, read at load) only while a box is on the
console: "VGA" at PC, "TV (Composite)" at TV (`ForcedCoreOptions.dreamcast_cable`). With none it is the
player's own setting, and since a forced value is written into the shared file, `RetroSystem` hands
the player's back at power-off (`_displaced_options`, as the N64's renderer pin). So the switch moved
during a game changes which socket has the picture at once and the core's cable at the next start.

`av_tests` `wiring/a Dreamcast on its VGA Box` holds it. Quake III Arena was started at both settings
(`console_input_probe --vga-box=pc|tv`) and runs at both. A game that refuses VGA has not been tried.

### A machine is filed again when its cords move between inputs (2026-12-16)

A set holds ONE host an input (`TvPanel._connected_systems`), and a source tells its sinks
only when one ARRIVES or LEAVES (`SystemAvPorts.apply_feed`, the decks' `_apply_av_feed`, a
mod's box). So a machine whose cords moved between two inputs of the SAME set was never told
again and stayed on the input it reached first, and the last source to announce took an
input whatever it brought there. A player's Commodore 1702 report ("When I plugged in 2
things, the display completely broke", v0.18.0; every set, not the 1702's code):

- a C64's white plug in the rear AUDIO, then its yellow in the front VIDEO: FRONT showed
  blue, REAR nothing, until every plug was pulled;
- a C64's yellow in the front VIDEO, then a VIC-20's white in the front AUDIO and its
  yellow in LUMA: FRONT showed the VIC-20, REAR nothing, and the C64 was on no input.

**`TvPanel.refile_sources()`** files every source announced to the set (`_found`, added in
`source_found`, dropped in `source_lost`) on the input its cords reach NOW, off the graph
(`_reach`: input, and whether a PICTURE reaches it), on every topology change of the set
and after each found/lost. One host an input: a picture beats sound only, otherwise the
host already there keeps it. A captive lead's host (`on_plug_snapped`) keeps its input.
Each move logs `[TV] <set>: COMPOSITE 1 <none> -> C64`.

`av_tests` `routing/sound in first, the picture on another input after` and `routing/a
second machine's sound cannot take the input a first one's picture is on` (a VCR; both
red with the old panel, and with the topology-change re-file taken out);
`DevTools/av/monitor_two_inputs_probe` (windowed; `--real` a C64 and a VIC-20 on VICE,
`--lead=` plug by plug, `--shell=` any cabinet, the 1702 from its installed mod).

### A unit that takes the console's place on the set: NEC (2026-12-04)

The PC Engine CD-ROM² and the AV Booster are not pass-throughs: nothing is cabled from
the console into them. Docked, the console's picture and sound leave by the UNIT's
sockets (`ExpansionDockAv`, the row's `dock_av`), and its own RF OUT carries nothing.

- The unit's sockets are `DockAvPort` (phono) / `DockMultiAvPort` (the PC Engine's
  5-pin DIN, `pce_av_plug`): `get_device()` is the docked console while the unit
  carries it (`ExpansionDockAv.carrier`: docked and `ExpansionAv.passes`), else null;
  saved under the unit (`save_owner`). HostLineOut's arrangement.
- `AvGraph.own_links` drops a link whose `out` is `superseded`: an OUT of a console
  whose `av_out_unit()` is a unit carrying it. Every reader of the graph then sees the
  console only on the unit's leads.
- Docking or undocking moves the console's outputs with no plug moving, so the unit
  re-announces every cable in its sockets and in both consoles' (`settle`), and the
  console has every set it reaches file it again (`refile_av_sinks`: lost, then found),
  since a set stays on the input it first filed a machine on.
- Stereo follows the unit: an AUDIO R jack or a DIN is stereo (`SystemAvPorts.is_stereo`).
  The AV Booster has VIDEO, AUDIO L and AUDIO R, as the PI-AD2 does: the EXT BUS carries
  the CPU's Audio-L and Audio-R (pce.nesdev.org's EXT BUS pinout; Audio-C is mixed only
  into the console's own mono output), so it is stereo (it had one mono AUDIO until
  2026-12-04). Its white jack is marked L (MONO); a lone L cord is not summed to mono,
  as on any stereo source.
- **A unit that ADDS an output (2026-12-14): the Amiga A520.** A row with `dock_av_adds`
  true keeps the console's own sockets live: `ExpansionDockAv.superseded` is false for an
  `adds` unit (`ExpansionDockAv.adds(unit)`), so an A500 with an A520 on its RGB port
  reaches a set by the A520's composite VIDEO OUT AND by its own VIDEO/AUDIO jacks, and
  `SystemAvPorts.is_stereo` is the console's stereo OR the unit's. The A520's RF OUT and
  AUDIO IN are drawn only. `amiga_tests units/` (mutation: without `adds` it fails).
- The two share the EXT BUS (row `bus` = `pce_ext_bus`): a console with one takes no
  other (`SystemExpansions.bus_taken`, `RetroExpansion._accepts_host`). The booster's
  console socket is `pce_ext_bus`; a model without the bus says
  `has_unit_socket("pce_ext_bus")` false and grows none.

Also: NEC's AV cable (`pce_av_cable`, DIN to three phonos) is a GAME_LEADS lead for
`pce_av_plug`. The Commodore primitives work the same way (2026-12-14): the C64 wedge's
and the C128's 8-pin VIDEO DIN and the VIC-20's 5-pin A/V DIN are one `MultiAvPort` each
(`c64_av_port.tscn`, `c128_av_port.tscn`, `vic20_av_port.tscn`, connectors
`c64_av_plug`, `c128_av_plug`, `vic20_av_plug`), and their GAME_LEADS leads
(`c64_av_cable`, `c128_av_cable`, `vic20_av_cable`, each "A/V Cable") carry video and
mono audio from the DIN to a yellow and a white phono; the card offers that lead, not the
Composite Cable. And a console model's `svideo_out_jack()` builds an S-VIDEO OUT the
S-Video Cable takes to the set's S-VIDEO IN. `av_tests` `routing/` holds all of it (the
PC Engine cases, the Super CD-ROM²'s DIN on a mod shell's variant, the booster in stereo
and the EXT BUS exclusivity, `an S-VIDEO OUT on a console ...`).

The Neo Geo's A/V OUT (2026-12-14) is the same arrangement: an 8-pin DIN wired as the
Genesis Model 1's (pin 1 mono audio, 3 composite, 5-8 RGB and sync), `neogeo_av_port.tscn`
(connector `neogeo_av_plug`, its `PanelJack` hidden until a model calls `draw_jack(true)`),
and its GAME_LEADS lead `neogeo_av_cable` ("Neo Geo AV Cable", yellow picture and white
mono sound). A composite lead fills only the five lower pins, which both machines wire
alike, so SNK's and Sega's Model 1 leads go into either socket (`Connectors.ALSO_FITS`,
both ways); NEC's 5-pin does not. The AES (`xenu.neogeo`) wears it as its one A/V socket;
the Neo Geo CD (`xenu.neogeocd`) builds it beside its phonos, under its model, as
`AvDinOut`. `av_tests` `routing/` (the two `Neo Geo` cases).

### The RETRO XR loudspeakers (2026-11-10)

The satellite, subwoofer, both stands and the computer pair wear their RETRO XR models; the details (the phono jack in
the satellite's cup, the sub's rocker and cord, the stands' four boxes, the pair's grommets, LINE IN and LED) are in
surround.md "The RETRO XR loudspeakers". appliance_pointer_tests walks them like the decks: no box past the model, the
ray takes the pair's knob from the front and the sub's rocker from behind, and a fingertip throws the rocker.

### The RETRO XR AV switch: four inputs, one TO TV (2026-11-07)

`AvSwitch` (`Scripts/Objects/av/av_switch.gd`, `Scenes/Objects/appliances/av_switch.tscn`, the Electronics tab's
"AV Switch", saved as `av_switch`) wears RetroXR-models `generic/av-switch` (concept B: every jack on the back, one
four-position slide under four backlit windows on the front; 280 x 42 x 120 mm, sizes and sources in that item's
MEASUREMENTS.md). Copy the three `avswitch_mobile*.glb` + `avswitch_contract.json` into
`imported-assets/appliances/av_switch/`; never edit a GLB.

- **Routing is a pass-through of several sockets** (`AvGraph` "Several sockets through"): the switch answers
  `av_through_map()`, `{VideoOut: Input<n>Video, AudioLOut: Input<n>AudioL, AudioROut: Input<n>AudioR}` for the
  selected input n, and AvGraph's walks (`source_of`, `_onward`, `feeding_at`) read every pass-through through
  `through_map()`, the 32X's single pair being a map of one. So a console on the selected input resolves the set on
  TO TV as its own sink and the set files it on its input exactly as if cabled directly; an amplifier on TO TV hears
  it. Nothing downstream has code for a switch.
- **The switch tells everyone when to look again** (`_notify`, ExpansionAv's arrangement): a cord moved on one of its
  sockets, or the slide moved, tells every device cabled to it now AND last time; another switch forwards it. A
  static `_busy` set stops two switches telling each other for ever, and every AvGraph walk carries a `seen` set.
- **Chains and loops**: a switch on another's input works (the walk goes through both). Two switches cabled into each
  other's selected inputs is a loop: `loop_refused()` (walked socket by socket: a switch upstream standing on an
  EMPTY input is a dead end, not a loop), no machine on that input, its label dark, `LOOP refused` in the log and the
  Debug tab.
- **The slide** is the scene's `Selector` (a `VRSlider`, `steps` 4, `travel` 96 mm, INPUT 1 at value 0), moved onto
  the model's `SlideTab` in `_dress_slide`: the close level's tab is its knob, the other levels' follow it, and its box
  is the tab EXACTLY (`fit_box` of the tab's bounds, `set_knob_collision` so it rides the tab). Hand, laser, desktop
  ray and fingertip take it as any slider. Saved and synced as every slider is (the articulated controls;
  `ObjectSync._bind_articulated_controls`), so every peer routes the same: a peer's move arrives through `value_changed`
  like a hand's. The menu's INPUT 1-4 buttons call `select()`, which is `set_value`: sent the same way.
- **Working it (2026-11-08).** Measured first: a desktop click on the tab did NOTHING (`VRSlider` jumps the knob to
  where the ray meets it, and the ray only ever meets the tab where the tab already is); a click elsewhere along the
  slot hit the body and picked the switch up; only a press-and-turn-the-view drag moved it, a detent per 32 mm of
  sweep (~3.7 deg at half a metre), ending the moment the crosshair left the switch (the pointer sends EXITED). A
  first fix (click a label window to select, click the tab to step) was replaced the same day at the player's word:
  **press on the tab and drag it with the MOUSE**, as a UI slider. `VRSlider.mouse_drag` (new, default off; the
  scene sets it), desktop only (`_vr()` false):
  - a desktop pointer's PRESS on the knob takes it, and from then `VRSlider._input` reads `InputEventMouseMotion`
    itself: the motion's component along the slot AS PROJECTED ON SCREEN (`_slot_on_screen`, both ends of the travel
    through the viewport's camera, so any viewing angle) moves the knob continuously, unsnapped, the whole travel
    taking the slot's on-screen length but never fewer than `MOUSE_TRAVEL_MIN_PX` (360), so a far or edge-on switch
    is not twitchy (`mouse_px_per_travel()`; 120 px a position at the minimum, ~200 in `av_switch_drag_probe`'s view from 0.35 m);
  - it calls `set_input_as_handled()` on that motion, so `MovementDesktopTurn._unhandled_input` never sees it: the
    view does not turn, and the desktop hand, which trails the gaze, stays put;
  - it is CAPTURED until the button comes up: the pointer's EXITED (crosshair off the switch) no longer drops it and
    its MOVED hits are ignored while held; RELEASED, or the left button coming up seen by `_input` itself (the
    pointer's target gone), ends it and SNAPS to the nearest detent (`_set_from_raw`);
  - a laser in VR still tracks its hit point and a hand still slides the tab, both as before.
  Every way is the same slider value, so saving and sync are untouched. The log names what moved it:
  `[AvSwitch] slide 1 -> 3 by drag / hand / menu`, `(from a peer)` when it came off the wire (`VRSlider.last_input`;
  `select(index, source)`); `[VRSlider] … held by the mouse / let go by the mouse` bracket a drag. The first time a
  pointer lands on the switch a `HeldHint` row says how (desktop "Hold on the switch and drag it with the mouse", VR
  "Hold on the switch and slide it"), once. The menu's INPUT 1-4 buttons stay.
- **The labels**: a window lights while a LIVE source reaches its input through any chain (`source_live`: a
  `RetroSystem` `is_powered_on` or `attracting`; else the device's `mains_live()`; else its `PowerInput`), and the
  selected one is brightest (emission 2.4 against 0.55). Selected with nothing live is dark. Sources do not say when
  they are switched on, so the states are polled twice a second and a window is redrawn only when its state CHANGES.
  Each input has one material, set on the `AVS_LabelWindow` surface of every level's `Label<n>` (found by NAME).
- **Power**: its own mains cord, like the decks' (`ApplianceMains.hook_up` from the model's `PowerCordExit`, a strain
  relief low past TO TV; Show Power Cord on the System tab puts it away, `set_mains_cord_hidden`). The supply lights
  the labels ONLY. **The slide is passive and routes with or without it**, as a real mechanical selector does; power
  simulation on with the cord loose leaves every window dark and the picture going through. Simulation off: always
  powered. It had a DC IN and a 9 V adapter until 2026-11-07; a room saved with that adapter drops it on load.
- **The menu** (`AvSwitchOptionsPanel` / `AvSwitchOptions2D`, VCROptionsPanel's arrangement, opened from the spawn
  menu's options on the object): Options (INPUT 1-4, each with what is on it and its label), **Debug**
  (`AvSwitch.debug_state()` into `DebugRows`, re-read once a second while it is the tab showing, and at once on any
  change the switch sees), and the Power rows. The Debug tab shows, per input, each jack's lead and its far end, the
  source machine and its path, whether it is sending and the label state; the slide; what TO TV is cabled to and what
  it resolves to; the mains cord and the outlet it is in, the supply and the simulation; the chain (fed by / feeds a switch, a refused loop); netplay
  role and whether the last slide move came off the wire (`NetworkManager.is_event_applying()`). The `[AvSwitch]`
  log lines (`describe_wiring()`, the label line) say the same things.

`av_switch_tests` (routing/ labels/ unplug/ chain/ save/ power/ ray/ debug/ panel/ drag/; a real set, VCR and Genesis
through its own A/V Cable; the Genesis "on" is its `is_powered_on` set by hand, there being no core). Mutation-checked:
a map that ignores the slide, a switch that tells nobody, labels that ignore the supply, a selected label no brighter,
a switched-off source counted live, a Debug row that says empty, "any switch upstream is a loop", a tab box padded
3 mm: each goes red; `drag/` presses the tab through `InteractionResolver.resolve_desktop` and the pointer's own
events, then pushes real `InputEventMouseMotion` (positioned OFF the viewport, or the loading overlay swallows it):
from two cameras 0.30 of the travel along the projected slot is 0.30 unsnapped, motion across the slot moves nothing,
and on to 0.76 and let go is input 3 exactly; a `_unhandled_input` spy sees no motion while it is held and does once
it is let go (and with nothing held, the control); EXITED mid-drag keeps it, a bare button-up ends and snaps it. No
`set_input_as_handled`, EXITED ending the drag, no snap at let-go, `mouse_drag` off: each goes red.
`appliance_pointer_tests` has the switch (`avswitch`). Windowed renders and the slide video:
`DevTools/av/av_switch_probe` (`debug_tab.png` is its menu shot); the mouse drag on film, 1 -> 4 -> 2 with the set
following: `DevTools/av/av_switch_drag_probe` (a drawn cursor; a root-viewport camera mirrors the filming one, since
the slider projects through its own viewport). Headset, Quest and a real two-peer session OWED.

### A power cycle must preserve the fitted tube (2026-11-02)

`TvDisplay.play_power_on_anim` and `stop_power_on_anim` used to reset ScreenMesh
scale to ONE. The RETRO XR cabinet seats it at (0.8, 0.84, 0.9), so pressing POWER
made the picture 25% wider and hid its edges and OSD behind the bezel. Capture the
fitted scale before the startup animation, collapse only its Y axis, and restore
that scale on completion or interruption. Stopping without a tween must leave the
shell's pose alone. `av_tests` display/power covers stock, VGA and RETRO XR shells,
including interruption. The new case failed eight checks before the fix.
`DevTools/av/tv_picture_fit_probe` renders a power cycle with four coloured picture
edges and MUTE, with and without the cabinet; windowed, `-- --no-mods --out=`.

## HDMI (2026-11-21)

`RetroTV.Source.HDMI` (7, appended after VGA) is the Classic (stock) set's HDMI IN: `HdmiPort` (`hdmi_port.tscn`,
`connector = "hdmi_plug"`, an `RcaPort` pinned to VIDEO) authored ON in `tv.tscn` in the speaker row's line. A fitted
shell turns it off unless it carries an `HdmiPortSeat` (`TvPanel.seat_hdmi_port`, as VGA's), and none does yet. Its
legend is RF's arrangement (`_print_hdmi_legend`, "HDMI 1" / "HDMI IN") with `standoff` 0.6 mm: the socket's zone
is 0.8 mm off the panel, not a phono jack's 10, and the default standoff put the plate inside the cabinet.

**Picture and sound on one plug:** a console's HDMI OUT is an `HdmiPort` with `rf_feed`, so `AvSource.resolve` gives
the set its sound on both speakers unless a phono or Multi-Out audio cord took it (the RF modulator's rule; no new
channel).
- **The lead:** `hdmi_cable.tscn` is one cord (CompositeCable's single-cord path) wearing the clean HDMI plug at both ends.
- **The models:** both come from RetroXR-models. The plug is `generic/hdmi-plug` (cartkit). The socket is
  `generic/hdmi-socket`, built by a short Blender script from `common/hdmi.py`.
- **Only console:** the Wii U is the one console with an HDMI OUT (`wiiu.md`).
- **Tests:** `av_tests` `_r_hdmi` (filed on HDMI, picture and sound reach the set) and `_d_hdmi_cabinets` (on the stock set, off a
  shell without its seat). `wiiu_render_probe` shows the lead seated at both ends and an empty socket.

### S-Video and component: the Debug TV's better inputs (2026-11-21)

The stock (Classic) set has two more inputs on a third back-panel row, appended after HDMI:
`RetroTV.Source.SVIDEO` (8) and `COMPONENT` (9), each with its own L and R. A fitted shell
turns them off unless it carries an `SvideoSeat` / `ComponentSeat` (the first jack's pose; the
rest step off it by `av_socket_step`), as VGA and HDMI opt in. No shipped shell has either.

- **S-Video** is `SvideoPort` (`svideo_port.tscn`, connector `svideo_plug`): RetroXR-models
  `generic/svideo-socket`, its mouth AT the zone and its bezel 1.2 mm behind on the panel, so
  `tv.tscn` stands `SvideoIn` 1.2 mm off the panel, turned about Y (key up). The plug is
  `generic/svideo-plug` (both built on `common/minidin.py`'s 4-pin, whose layout that commit
  re-measured). A mixed group's legend plate stands at the group's MEAN depth
  (`AvLegend._panel_frame`), hence `_print_svideo_legend`'s averaged standoff.
- **Component's Y is a plain VIDEO jack** with `RcaPort.jack_tint` green. Pb and Pr are
  `RcaPort.Channel.VIDEO_PB` / `VIDEO_PR` (9, 10, APPENDED: the int is on disk and the wire).
  In `_av_ports` they come AFTER L and R (`[Y, L, R, Pb, Pr]`), so `[1]`/`[2]` stay the audio
  for every input; `audio_ports` is `slice(1, 3)`.
- **The lead decides the signals, not the console's socket**: `MultiAvPort.CORD_CHANNELS` is
  Y/L/R/Pb/Pr, so a three-cord composite or S-Video lead reads as before and the five-cord
  component lead (`wii_component_cable`, `ps2_component_cable`: green, white, red, blue, red)
  carries the color difference on cords 3 and 4. The S-Video leads (`n64_svideo_cable` for the
  Super NES / N64 / GameCube, `ps2_svideo_cable`, and the Wii's `wii_svideo_cable`, Nintendo's
  RVL-010, which also fits the Wii U) are the composite leads with PlugB0 swapped for
  the mini-DIN. They are `Connectors.BETTER_LEADS`, offered BESIDE a socket's `GAME_LEADS` lead
  on every card whose console names the socket; no mod lead replaces them. **"Names the socket"
  means its `ModelRegistry` row lists it in `sockets`, and that goes for the SHIPPED rows too**
  (the primitive box names its Multi Out through `SpawnCatalog._BOX_MULTI_OUT`). From 2026-11-21
  to 2026-12-02 no shipped row listed any, so on a stock install the Wii, Wii U, N64, Super NES
  and Genesis cards had only their composite lead (`av_tests cards/`).

**What the picture does: `TvSignal`.** The player's "Composite blend" (`crt_notch`) and
"Smear" (`crt_smear`) describe THIS SET'S composite; the selected input's kind scales them in
`TvDisplay.apply_crt_params` (composite 1/1, S-Video 0/0.6, component 0/0.15, VGA/HDMI 0/0; RF
is composite). And `crt_chroma` (`Shaders/crt_chroma.gdshaderinc`, in both tiers, applied with
the tube stage OFF too): FULL; MONO when nothing correct reaches Pb/Pr from the device on Y (a
yellow cord in the green jack, a color cord pulled); SWAPPED when Pb and Pr are crossed. Nothing
on Y is FULL, or the no-signal blue would go gray. Worked out on a source change and on every
A/V topology change (`refresh_signal`), never per frame. **Composite ships with its artifacts
on** (notch 1.0, smear 0.5, 2026-11-21; they were 0, which drew composite as clean as
S-Video). A saved room stores every CRT value, so a set saved before keeps its zeros; a
cabinet's `set_crt_defaults` (the Panasonic's 0.20 / 0.10) still wins over these. The
Quest's `crt_mobile` tier has neither stage.

`av_tests` (`_d_better_inputs`, `_r_component`, `_r_yellow_in_y`, `_d_signal_scale`);
`DevTools/av/tv_inputs_render_probe` (windowed): the leads seated, the empty row, and a test card
through `crt_effect.gdshader` as each input draws it. A real core on either input, headset feel,
the Quest and netplay are OWED.

### SCART on the Debug TV (2026-11-21)

`RetroTV.Source.SCART` (10, appended) is the stock set's 21-pin SCART socket, on the
component / S-Video row left of S-Video (`ScartIn`; a fitted shell opts in with a `ScartSeat`).
`ScartPort` is a `MultiAvPort` built as an INPUT (the 32X's A/V IN arrangement), connector
`scart_plug`: one socket, `channel_for(cord)` reads cords 0-2 as VIDEO, L, R, so the machine is
heard on the set's own speakers with no phono pair (`audio_ports(SCART)` is empty). `TvSignal`
draws it as RGB.

- **A lead with one plug at each end and three signals inside** is `CompositeCable.inner_cords
  = 3`: both ends are shared, and the rope is one round jacket (the one-cord path), not a ribbon.
- RGB SCART leads off every Multi Out the game knows (`n64_`, `wii_`, `ps2_`, `dc_`,
  `genesis_scart_cable`, in `Connectors.BETTER_LEADS`): the composite lead's console end, PlugB0
  the SCART plug (RetroXR-models `generic/scart-plug`, `common/scart.py`'s face shared with
  `generic/scart-socket`). Mods dress the console ends by connector (`xenu.ps2av` and friends).
- **A socket whose insert sits at the panel plane is hidden by its own legend plate** (0.5 mm
  proud). The S-Video socket's insert is about 1.2 mm inside its mouth, so `SvideoIn` stands
  2.4 mm off the panel (`TvPanel.SVIDEO_PROUD`); SCART's contact block is 1.7 mm proud of the panel
  at `SCART_PROUD` 3.2 and reads. A legend plate stands at its group's MEAN depth, so a mixed group
  averages the standoffs.
- **A legend round a large socket** sets `AvLegend.jack_extent` (half width / height); the plate
  and title were sized for a phono jack's 4.8 mm and the SCART bezel covered its own title.
  av_tests keeps every two plates 2 mm apart, which is what moved SCART off the speaker row.

`av_tests` (`_d_scart_input`, `_r_scart`); `tv_inputs_render_probe` (a Wii on its SCART lead, the
socket empty, the S-Video socket close). A real core, headset, Quest and netplay are OWED.

### A set has the inputs it declares (2026-11-21)

**No set carries a fixed bank of sockets any more.** `tv.tscn` authors no input socket.
`TvPanel.build_inputs(layout)` builds exactly the inputs the set declares, once the shell is
worn: `TvInputKinds.stock_layout()` for the stock body, `RetroTVShell.input_layout()` for a
cabinet (`RetroTV.input_layout_override`, set before `_ready`, is the test seam). The seven
`seat_*` hide-and-disable functions are gone, and a second HDMI or a fifth composite is one
more layout entry.

- **`TvInputKinds`** is the per-kind table: each kind's jacks (scene, channel, tint, node name,
  `proud`, `turn`), its panel order, OSD and legend names, `TvSignal` kind, and the id formula.
- **Ids stay the ints that are on disk and the wire.** Each kind's FIRST input keeps its
  `RetroTV.Source` value (Composite 1-4 = 0-3, RF 5, VGA 6, HDMI 7, S-Video 8, component 9,
  SCART 10). Any further one is `32 + 16 * code + n` (HDMI 2 = 82), the same on every peer.
  `_av_ports`/`_connected_systems`/`_snapped_plugs` stay arrays indexed by id, sized to the
  largest declared id and never smaller than the legacy range.
- **Node names are kept** (`CompositePort`, `AudioLIn2`, `RfPort`, `HdmiPort`; instance n > 1
  appends n). Saved leads, console captive plugs and mods find sockets by name.
- **A shell with no `input_layout()` derives one** (`TvInputKinds.derived_layout`) from
  `av_inputs`/`PortSeat`/`av_*_step`, `has_aerial`/`RfPortSeat` and the VGA/HDMI/S-Video/
  component/SCART seats, so every cabinet written before builds what it had. A layout entry may
  give `poses` (each jack's own pose) for a model with a marker per socket.
- **SOURCE, the menu and `_source_available`** walk `available_sources()`: the declared ids plus
  any deck built in on a composite id. An unknown id lands on the first available (id order).
- `xenu.panasonic` 1.1.0 declares its rear and front composite rows and the aerial on its model's
  socket markers (RetroXR-models `mods/xenu.panasonic`), and keeps its seat-by-name path for an
  older build.

`av_tests` `inputs/` (ids round-trip and never collide; a declared two-HDMI set has exactly its
five inputs and no other socket; a Wii U on HDMI 2 is filed, shown, saved and restored on 82);
`DevTools/av/tv_layout_probe` (windowed, `--shell=` stock / `retroxr_crt` / `crt_plain` /
`xenu.panasonic:ct20d10b`: prints every input and checks the Panasonic's sockets sit on its markers).

**A block in a set's socket (a SCART adaptor, SNSP-015) wears the set's INPUTS.** Its phono jacks
are `AdapterRcaPort`s, direction IN, whose `get_device()` is the set its plug is in;
`host_socket()` is that socket, and `TvPanel.input_of_port` files a jack through it on the
socket's input (`_input_for_device` and `miswired` both go through it). A jack's
`signal_kind` (a `TvSignal.Kind`, -1 none) is what the picture arriving through it is, so a
composite cord into a SCART block draws as composite, not the SCART input's RGB
(`TvDisplay.refresh_signal`). Pulling the block re-resolves the leads in its jacks
(`AvAdapter._resolve`), or the console stays filed on the input. `av_tests`
`_r_scart_block` builds one from the conversion lead's `AvAdapter`; the real block is a mod's.

### DVI, DisplayPort, D-Terminal, RGB21 and the aerial's other sockets; the Debug TV's layout (2026-11-21)

New kinds in `TvInputKinds`, each a row: `dvi` (11, `DviPort`, connector `dvi_d_plug`),
`displayport` (12, `DisplayPortPort`, sound on the plug as HDMI's: the source's OUT is `rf_feed`),
`dterminal` (13, Japan's one-plug component, its L/R on phonos beside it, drawn as component and
always full color), `jp21` (14, RGB21: SCART's shell with Japan's pins, so `jp21_plug`, which a
SCART socket refuses and the reverse; a `MultiAvPort` input, RGB). The aerial kind has OPTIONAL
jacks a layout asks for with `"with"`: `iec` (`IecAerialPort`, Belling-Lee) and `twinlead`
(`TwinLeadPort`, the 300-ohm VHF screw terminals); all feed the one RF input, `aerial()` looks in
every aerial socket and through an adaptor seated there, and `audio_ports` keeps only L/R. A
layout entry's `extent` sizes its legend round its largest jack.

**The DVI family keys by `Connectors.ALSO_FITS`**: a DVI-D or DVI-A plug also fits a DVI-I socket;
a DVI-D socket takes DVI-D alone. The PC tower's graphics card has a DVI-D OUT and a DisplayPort
OUT (`DviOut`, `DisplayPortOut`, rf_feed); `dvi_cable` and `displayport_cable` are on a computer's
card and the Electronics tab. RGB21 leads off the Nintendo, PS2 and Genesis Model 2 Multi Outs.

**The Debug TV's back is laid out by what each input is** (`TvInputKinds.stock_layout`, every
plate 2 mm from the next): composite 1-4 and the aerial at y -0.15; S-Video, component,
D-Terminal at -0.088; SCART and RGB21 (tall plates) then HDMI, DVI, DisplayPort at -0.015; the
speaker outputs at 0.06 (`tv.tscn`). A kind whose socket scene is not in the build is left off
the stock body (`_built`), not half built. Saved leads find their sockets by NAME, so moving a
socket moves nothing in a save.

**A KEYED plug's `SnapGrabPoint` turns it half round about Y, never X** (2026-11-21). A snap zone
seats a plug at the zone times its grab point's inverse; the phono plugs' grab point (about X)
points the plug into the socket and flips its top, which a round plug does not show. Every keyed
plug the room had (HDMI, S-Video, SCART, RGB21, DVI, DisplayPort, the SCART adapter) sat upside
down in its socket until `av_tests keys/` measured it: the plug body's +Y must lie along the
socket model's +Y and its +Z against the socket's. A new keyed lead or adapter goes in that list.

**The aerial's adaptors**: the 75-300 ohm balun (`balun_75_300`, its spade lugs under a US set's
VHF terminals) and the F to Belling-Lee adapter (`f_to_iec_adapter`) are `AvAdapter`s with an F
female `AdapterCoaxPort` (`FJack`, IN); an aerial or RF switch lead in it is the set's aerial
(`TvPanel.aerial` walks into adapter jacks by duck type, `host_socket`). The balun is rigid, no
cord. D-Terminal leads hang off the Wii and PS2 Multi Outs (`*_dterminal_cable`, Japan).

### DVI, HDMI and DisplayPort variants (2026-11-21)

- **DVI**: the set's DVI IN is a **DVI-I** socket (`DviIPort`, `dvi_i_plug`), the tower's card
  a DVI-D one (`DviPort`, `dvi_d_plug`). Plugs: DVI-D dual and single link (`dvi_cable`,
  `dvi_sl_cable`: both sockets), DVI-I (`dvi_i_cable`: the set's only; a real DVI-D card refuses
  it), DVI-A (`dvi_a_vga_cable`, a VGA plug at its other end: the card's VGA OUT onto the set's
  DVI). All from RetroXR-models `generic/dvi-plug`'s five models and `generic/dvi-i-socket`.
- **Mini HDMI and Micro HDMI** (`HdmiMiniPort`, `HdmiMicroPort`, sound on the plug as HDMI):
  sockets for a mod's device, and `hdmi_mini_cable` / `hdmi_micro_cable` to a full HDMI plug.
  Nothing the game ships has one.
- **Mini DisplayPort** (`MiniDisplayPortPort`): `MiniDisplayPortOut` on the tower's card,
  `mini_displayport_cable` to a full DisplayPort plug.
- `av_tests` `_r_variants` (what fits what, the DVI-A and Mini DP routes) and `keys/`;
  `DevTools/av/tower_video_outs_probe` (windowed).
- **VGA is the exception to the keyed rule**: its plug keeps the about-X turn, because its jack
  mesh is authored wide edge DOWN to key against it (`DevTools/gen/gen_vga.gd`), so `keys/` leaves
  it out; the DVI-A to VGA lead keeps that turn on its VGA end.

### The Commodore monitors and the Amiga's RGB port (2026-12-15)

**Two cabinets the spawn menu offers on the Amiga card** (and the 1084S on the C128's): the
Amiga 1080 (`cbm_1080`, RetroXR-models `commodore/c128/monitor-1902` model `a1080`) and the
Commodore 1084S-P (`cbm_1084s`, `commodore/amiga/monitor-1084s`), in `RetroTV._SHELL_SCENES` and
`SHELL_LABELS`. Both are `CommodoreMonitorShell`s (`Scripts/Objects/tv/`): a primitive stand-in
built in code from the models' measurements, every jack, pivot and seat at the GLB's own empty,
and the same script wears the model when a mod sets `model_levels` and calls
`ModApi.override_tv_shell` (`RetroTV.override_shipped_shell`: shipped ids only, one mod at a time,
`drop_mod_shells` puts the stand-in back). The contract a mod's GLB must meet is in
`docs/modding.md` "Dressing the Commodore monitors".

- **Two new input kinds, appended**: `rgb_de9` (Source 15, `Cbm1080RgbPort` `RgbDe9In`, the 1080's
  RGB INPUT) and `rgb_din6` (16, `Cbm1084RgbPort` `RgbDinIn`, the 1084's LIN. RGB, key down),
  both drawn as RGB. The 1080 is `[0, 15]` (VIDEO + AUDIO; its one AUDIO jack is the group's L,
  `AudioRIn` tucked away and disabled), the 1084S `[0, 10, 16]` (CVBS + AUDIO L/R, SCART, LIN.
  RGB). TTL RGB is drawn only: nothing here sends digital RGB. (CHROMA was drawn only too
  until LUMA/CHROMA was wired on both, below; they are `[0, 15, 17]` and `[0, 10, 16, 17]` now.)
- **The computer's RGB OUT is an `AmigaRgbPort`** (`AmigaRgbOut`, a DB-23 male, connector
  `amiga_rgb_plug`), built by `SystemAvPorts.build_rgb_out()` where the model's `rgb_out_jack()`
  says (the A500 and A1000 at their `RGBAnchor`). **It shares its socket with the A520**: the
  A520 seats on the unit socket `amiga_rgb` at the same place, and `SystemAvPorts.share_socket`
  switches whichever is empty OFF while the other holds something (`enabled`, so the snap refuses).
- **Two leads**: `amiga_1084_cable` ("CABLE 1084 (6 TO 23)", DB-23 female to a 6-pin DIN male) and
  `amiga_1080_cable` (DB-23 female to a DE-9 female), plug bodies RetroXR-models' (2026-12-17:
  Commodore's die-cast DB-23 and DE-9 backshells, the 1084's beige key-down DIN, the beige cord of the one
  original photographed; `imported-assets/connectors/amiga_rgb_plug`), the
  keyed rule (SnapGrabPoint about Y) held by `amiga_tests monitors/` (`_seated_true`), not by
  `av_tests keys/`, whose rows need the stock set's sockets. Both are save-file `LEAD_SCENES`.
- **A new one is on RGB** (`RetroTVShell.default_source()`, 2026-12-21: the 1080's RGB INPUT, the 1084S's LIN. RGB);
  a save says its own. Off the C64's or C128's card the 1084S starts on LUMA/CHROMA (the row's `input`, pressed as
  `tv:cbm_1084s@17`, `SpawnCatalog.press_token` -> `RetroTV.start_source`).
- **Sound is a phono lead**: the Amiga's AUDIO L/R into the 1084S's AUDIO L/R (stereo), or one
  cord into the 1080's AUDIO. The RGB lead carries no sound.
- **Controls**: POWER (latched, lamp lit while on), the door (a `VRHinge`; the controls behind
  it work only past its reach angle), the knobs (VOLUME is the set's volume, BRIGHTNESS its
  brightness, the rest turn only), and the INPUT slide, which and the set's source follow each
  other (1084S CVBS/RGB: RGB is LIN. RGB, or SCART when only it is filled; 1080 VIDEO MODE: its
  last third is RGB). The 1080's RGB MODE moves and routes nothing; the 1084S's CVBS / LCA
  slide and the 1080's SEP. pick LUMA/CHROMA since 2026-12-16 (below).
- **The same controls on the set's System tab** (2026-12-17, `CabinetControlRows`, a section
  beside Power): every `VRKnob` and every non-power `VRSlider` on the cabinet, found by TYPE so a
  mod's cabinet (xenu.c1902, xenu.c1702) gets its rows with no code of its own. A row moves the
  CONTROL (`set_value`), so the cabinet's own handler applies it and ObjectSync sends it, as a
  hand does; the door gates a hand, not the menu. Names come off the nodes (`KnobVHoldControl`
  -> "V Hold"); a cabinet may name rows and a slide's printed positions
  (`cabinet_control_labels()`: the 1080's COMP. / SEP. / RGB, the 1084S's CVBS / RGB).
- **Power**: a cabinet with a C14 says so (`RetroTVShell.takes_kettle_lead()`, 2026-12-17; it was a
  list of ids in `RetroTV.is_monitor`, which left xenu.c1902's 1902 with a cord of its own coming
  out of its drawn C14): the 1080 and the 1902 take a C13 kettle lead at their `PowerCordExit`,
  the 1084S has its own cord out of its `CordExit`.
- `amiga_tests monitors/`, `av_tests display/the Commodore monitors' ...`, `power_tests tv/`,
  `mod_tests tvshell/`; `DevTools/models/amiga_probe -- --monitors` (windowed: each Amiga cabled
  to its monitor; the glass shows a TEST CARD the probe hands the RGB input, since no core runs).
  A real Kickstart through either, a headset and the Quest OWED.

### The Commodore 1942 and its VGA lead (2026-12-27)

`cbm_1942` (`Cbm1942Shell`, a `CommodoreMonitorShell`; RetroXR-models `commodore/amiga/monitor-1942`)
is the Amiga 1200's bi-sync monitor, offered on the Amiga card with a VGA cable. An Amiga reaches it
through the 390682-01 adapter on its VIDEO port (expansion-carts.md, `amiga_vga_adapter`).
- **One input, VGA with sound**: `TvInputKinds`' `vga` kind takes OPTIONAL sound phonos
  (`VgaAudioLIn` / `VgaAudioRIn`), which a cabinet asks for with `"with": ["audio"]` in its layout
  entry; one that does not is as before. The VGA lead carries no sound, so the Amiga's AUDIO L/R
  go to these by a phono lead. The real monitor's picture lead is fixed; here it is a cable of its
  own, and the socket stands where the real one comes out.
- **Its POWER button is on the back** and presses along +Z. The door on the front hides the wheels;
  VOLUME is the set's volume and BRIGHTNESS its brightness, the rest turn only.
- `CommodoreMonitorShell._volume_part`: any of these monitors' volume knobs now follows a volume set
  from elsewhere (the remote, the menu).
- `amiga_tests a1200/`; `DevTools/models/amiga_probe -- --a1200` (windowed). OWED: headset, Quest.

### Separated video: the Commodore 1702's LUMA / CHROMA, the Monitor Cable and the Y/C adapters (2026-12-16)

A player's report: the 1702's rear LUMA and CHROMA are S-Video in disguise (Wikipedia,
"S-Video": "an S-Video device to the Commodore 1702 monitor's LCA jacks"). Built so.

- **Two signals, APPENDED** (on disk and on the wire): `RcaPort.Channel.VIDEO_Y` (11, luma with
  sync) and `VIDEO_C` (12, chroma); `RcaPort.is_picture(ch)` is VIDEO or VIDEO_Y. Luma is a picture
  wherever composite is (AvSource, `TvPanel._reach`, `miswired`: luma and composite in each
  other's jack are not "crossed"); chroma alone is never one. `MultiAvPort.CORD_CHANNELS` gains
  cords 5 (Y) and 6 (C), `CORD_Y` / `CORD_C`; `SvideoPort.channel_for` answers them too, cord 0
  staying the mini-DIN's VIDEO, so every shipped S-Video lead routes as before.
- **The LUMA/CHROMA input** is its own kind, `TvInputKinds` `luma_chroma` (code 13, id 17 =
  `RetroTV.Source.LUMA_CHROMA`): `LumaIn` (VIDEO_Y), `AudioLInY`, `AudioRInY`, `ChromaIn` (VIDEO_C),
  panel LUMA CHROMA L R, signal SVIDEO, OSD "LUMA/CHROMA". A kind is its SOCKETS (component and
  D-Terminal share a signal and are two kinds); the mini-DIN `svideo` kind is untouched. Only the
  1701 / 1702 mods declare it (0.2.0), their front a `composite` entry named plain "COMPOSITE" by
  the layout's new optional `osd` key (`TvPanel.osd_name`; an older build ignores it).
- **What it draws follows the wiring** (`TvSignal.luma_chroma`, from `TvDisplay.refresh_signal`
  on every source and topology change, never per frame), settled by the 1701/1702 service
  manual (PN-314004-01, April 1985, the 1702T schematic p.51 and block diagram p.8): the SIGNAL
  SELECTOR at REAR feeds LUMA to the same luminance amplifier as the front with the 3.58 MHz
  trap switched OUT (Q251 "SWITCHER" shorts T201), and the chroma decoder (IC301 HA11247, with
  its colour killer) from CHROMA alone.

  | on LUMA (or an adapter's Y) | on CHROMA | drawn |
  |---|---|---|
  | luma | that machine's chroma | SVIDEO, FULL |
  | luma | nothing, or another machine's | SVIDEO (no trap: sharp), MONO |
  | composite | anything | SVIDEO, **DOTS**: black and white with the subcarrier left in |
  | luma in a plain composite jack (no CHROMA beside it) | | COMPOSITE (the trap runs), MONO |

  `TvSignal.Chroma.DOTS` (3, appended) is drawn by `crt_chroma_apply_at` (crt_chroma.gdshaderinc,
  all four call sites, both tiers): the chroma's amplitude and phase ride on the luma as a stripe
  of 140 cycles across the picture that flips half a cycle a line. The dots' strength is an
  ESTIMATE (the schematic says nothing of it). The Quest's `crt_mobile` tier has no notch or smear
  stage, so S-Video and composite look alike there; MONO and DOTS do show.
- **Commodore's Monitor Cable** (`c64_lca_cable`, `c128_lca_cable`, "Monitor Cable (Luma/Chroma/
  Audio)"): the 8-pin DIN to a yellow (pin 1, luma), a white (pin 3, audio) and a red (pin 6,
  chroma) phono, as the 1702 manual wires it. `CompositeCable.link_cords` [5, 1, 6] names the
  cord each plug's LINKS report (routing only: seating, saves and the wire keep plug indices,
  so a sparse cord set needs no sparse plugs). Offered beside the A/V Cable on the 64 and 128
  cards (`Connectors.BETTER_LEADS`); not the VIC-20's (its 5-pin has no chroma).
- **S-Video to 2 phono** (`svideo_rca_adapter`, `SvideoRcaAdapter`): a body with a female mini-DIN
  (an `SvideoPort` IN, `PlugA0/SvideoIn`), a 200 mm cord, a luma and a chroma phono. A lead whose
  end A is a body, not a plug: its cords leave from a hidden `YcSplitPort` (`ThroughOut`,
  `CompositeCable._end_port`), and the adapter is a PASS-THROUGH with a **cord map**
  (`av_cord_map` {0: 5, 1: 6}: its own cords in the feeding socket's numbering). `AvGraph._trace`
  and `_onward` map the cord at every pass-through that has one; `own_links` of an in-line lead
  that is a pass-through includes its own cords. It tells everyone cabled to it now and last time
  when either side moves (`_notify`, guarded). Offered on every card that offers an S-Video lead.
- **2 phono to S-Video** (`rca_svideo_adapter`, `RcaSvideoAdapter`, an `AvAdapter`): a male mini-DIN
  on a 150 mm cord to a body with `YIn` (VIDEO_Y) and `CIn` (VIDEO_C) `AdapterRcaPort`s, IN, filed
  on the input whose socket the plug is in. `TvPanel.luma_jack` / `chroma_jack_beside` find them,
  so the same table applies on any set's S-VIDEO IN. On the 64 and 128 cards.
- **Old saves and older peers.** The 1702's rear was Composite 2 (id 1, `CompositePort2`,
  `AudioLIn2`). Re-keyed as they are READ, nothing rewritten at boot: `TvPanel.moved_input` reads
  input 1 as 17 on a set that has no Composite 2 and does have LUMA/CHROMA (`set_source`,
  `accept_plug_restore`, `release_input`; logged), and `moved_socket` maps the three old socket
  names for a lead whose saved socket is gone (`CompositeCable.port_named`, logged). Netplay adds
  no event: a seat travels as EV_RCA_PLUG by socket NAME and every peer derives the picture from
  the same graph; an older peer's EV_TV_SOURCE 1 lands on 17 the same way.
- **Primitives, sizes estimated**: both adapters' bodies (retail adapters, none measured); the
  plugs are the room's phono and `generic/svideo-plug` models.

`av_tests` `ychroma/` (11 cases: the C64's Monitor Cable on the rear in colour, the red plug
pulled, the yellow in the front, another machine's chroma, composite into LUMA, a Wii's RVL-010
through adapter (a) and its C plug pulled, a C64 through adapter (b) on the stock S-VIDEO IN,
crossed plugs named, the cards, a save round trip and a save in the OLD names) and `keys/`
(adapter (b)'s mini-DIN, adapter (a)'s socket); `mod_tests tvshell/`; `netplay_tests avsignal/`
(two rooms, the host's seats replayed through `net_seat_plug`). The 64 in the suite is the stand-in
box re-keyed to `c64_av_plug` (the lead and the set are the subject). Mutation-checked: dropping
the same-host check, the cord map, `link_cords`, Y-as-picture on a composite jack, and DOTS each
fail their cases. `DevTools/av/c1702_svideo_probe` (windowed, real VICE and mupen64plus_next, one
leg a process: `lca luma composite adapter svset front`) writes the glass, the OSD and the rear.
Headset feel, the Quest and a real two-peer session OWED. The 1084S's and 1080's CHROMA are
wired since (next section).

### The 1084S's and 1080's LUMA/CHROMA: one phono, two inputs (2026-12-16)

**What the manuals say** (scans in RetroXR-models `commodore/amiga/monitor-1084s/references/cache/docs/`
and `commodore/c128/monitor-1902/references/cache/docs/`):
- **1084** user's guide ("Commodore Color Monitor ... MODEL 1084", 3138 105 22163; the mono 1084,
  the 1084S's cabinet and rear): rear item 1, "NTSC LCA Switch for separate Luma-Chroma Audio (LCA)
  8 pin DIN cable or for composite video (NTSC) signals 5 pin DIN cable"; item 2, the CVBS phono,
  "NTSC (Composite video Signal) or Luminance (Luma-Chroma Audio) Input"; "make sure that the
  NTSC/Luma-Chroma Audio Switch is in Luma-Chroma Audio position when utilizing the monitor in
  separated (Luma-Chroma Audio) video output"; the C64's 8-pin LCA cable came in the box. The
  front button picks RGB or the phonos. One AUDIO phono on the 1084; the 1084S has AUDIO L / R.
- **1084S-P service manual** (PN-314890-01, July 1988, the Philips NAP 6523 chassis): its schematics
  have CVBS, AUDIO, TTL and LIN. RGB and NO LCA path or CHROMA jack (its leftmost rear switch is
  COMB DEFEAT), so it cannot say what composite or luma alone does at LCA.
- **Amiga 1080** instruction manual (1985) and **1080A service manual** (PN 314041-02, 1986):
  "Video Mode Switch (Comp./Sep./RGB)", rear "Audio/Video/Chroma IN"; the manual's RGB mode takes
  the DE-9 RGB INPUT with sound still on the one AUDIO phono. The **1902 user's guide** (315048-01,
  the same Fujitsu cabinet and jacks) says it in words: the yellow into VIDEO, the red into CHROMA,
  the white into AUDIO, "Set the VIDEO MODE SWITCH to SEP (for separated luma and chroma)". The
  1080A schematic routes VIDEO and CHROMA through a TC4053 switch (S201 COMP-SEP-RGB) into the
  TA7644 decoder; no switched 3.58 MHz trap could be read off the scan.
- **Neither set's papers say what composite or luma alone shows in LCA / SEP.** The game draws it as
  the 1702's service manual settled for that set (`TvSignal.luma_chroma`: luma alone black and
  white, composite in LUMA black and white with DOTS). An ESTIMATE on these two.

**The design: both inputs declared, sharing the jack** (a layout entry's `shares`, `TvPanel`
`_shared` / `select_shared`), not one input whose kind changes with the switch:
- The phono IS one jack. A kind is its sockets, so the input has to be two inputs (OSD COMPOSITE
  or LUMA/CHROMA, the 1702's `luma_chroma` kind, `TvSignal.luma_chroma`) on one socket; swapping
  an input's kind under a seated plug would mean rebuilding sockets or renumbering an input.
- The socket keeps its first input's name (`CompositePort`, `AudioLIn`, `AudioRIn`), pose and
  channel, so **no save changes**: Composite stays input 0, a lead in CVBS is where it was, and
  the only new socket is `ChromaIn`. No migration (`av_tests ychroma/` loads a room saved before).
- `luma_chroma`'s entry says `"shares": {"LumaIn": "CompositePort", "AudioLInY": "AudioLIn",
  "AudioRInY": "AudioRIn"}`; the panel builds only CHROMA and files the shared ports under both.
  `input_of_port` of a shared port is the LIVE sharer, which `RetroTV.set_source` sets
  (`select_shared`, then `refile_sources`), so what is cabled to the jack is filed, drawn and heard
  on the input the switch says; `chroma_jack_beside` finds CHROMA only through that input, so at
  CVBS / COMP. the Monitor Cable's luma is composite black and white (CHROMA unread). A captive
  lead in a shared picture socket moves with the live input (untested: no console with a captive
  phono lead is cabled to these in a suite). The socket's signals are connected once (`tv.gd`).
- **The switches** (`CommodoreMonitorShell._follow_source`): 1084S front CVBS / RGB at CVBS shows
  COMPOSITE or LUMA/CHROMA by the rear CVBS / LCA (`_on_rear_slide`; with the front at RGB the rear
  moves and nothing shows until the front comes back), and SOURCE to either moves both slides. 1080
  VIDEO MODE COMP. (0) COMPOSITE, SEP. (0.5) LUMA/CHROMA, RGB (1) the RGB INPUT, and back. OSD:
  "COMPOSITE" (the layout's `osd`) and "LUMA/CHROMA".
- Sound: the same AUDIO L / R (1084S) or the one AUDIO (1080, its R tucked) in either mode.
- The stand-ins no longer draw CHROMA; the set's own phono is it. The mods (`xenu.c1084s`,
  `xenu.a1080` 0.1.0) declare no jacks (their scene is the game's script with `model_levels`), so
  their `ChromaAnchor` seats the live jack unchanged and they were not bumped; their mod.io
  descriptions still say CHROMA is "there to look at".
- The Monitor Cable and both Y/C adapters work into them unchanged; the 1084S is on the C64 card too
  (it came with the 64's LCA cable), beside the cable `BETTER_LEADS` already offers.

`av_tests ychroma/` (4 cases: the 1084S's LCA slide both ways and SOURCE moving it, composite at
CVBS and at LCA, the 1080's three VIDEO MODE positions, a save at LCA and a room saved before),
mutation-checked (a shared port filed on its first input, CHROMA looked up in the first group, the
rear slide not following: each fails); `amiga_tests monitors/`. `DevTools/av/c1702_svideo_probe
-- --set=cbm_1084s|cbm_1080 --leg=lca|luma|composite|cvbs|front|flip` (windowed, real VICE).
Headset, Quest, a real two-peer session OWED.

### The Atari ST's monitors: the SM124 and the SC1224 (2026-12-24)

`tv:atari_sm124` and `tv:atari_sc1224` (`AtariStMonitorShell`, on `CommodoreMonitorShell`), stand-ins
at the sizes of the models repo's `atari/520st/monitor-sm124` and `monitor-sc1224`, both on the ST's
card. Each has one input, `atari_st` (Source `ATARI_ST` 18, OSD MONITOR), declared by these two alone.

- **The cable** (`atari_st_monitor_cable`) is the same 13-pin DIN at both ends and carries picture and
  sound, as SCART does. It is loose; the real monitors' was captive. Its sockets are `MultiAvPort`s
  with the `13` layout, so a seated plug's +Y is the zone's -Y, as every PanelJack's.
- **The 520ST has no television jack.** Any set with SCART takes it by `atari_st_scart_cable`, the
  row `GAME_LEADS` puts on the ST's card.
- **The monitor decides the machine** (`TvShell.is_monochrome`, `RetroSystem.atari_st_monitor`,
  `hatari_monitor_type`): the SM124 gives 640 x 400 high resolution, anything else color. It is read
  at a power on, as the ST reads its monitor-detect line at a reset; to change it, switch off and on.
- The knob that switches the set on is its volume too, off at the bottom, as the real ones'.

`atari_computer_tests`; `DevTools/models/atari_computer_probe` for the pictures; the core probe's
`stmono` leg reads the machine's own monitor bit with the SM124 on it.

### The MSX's RGB and its monitor, the KX-14CP1 (2026-12-25)

- The HB-75P has two picture outputs: VIDEO AUDIO, a DIN (`msx_av_plug`, lead `msx_av_cable` to a
  yellow and a white phono), and **a SCART socket of its own** (`RetroSystemModel.scart_out_jack()`,
  `SystemAvPorts.build_scart_out()`, node `ScartOut`), which takes `scart_cable`, the same plug at both
  ends. Any set with a SCART input takes it. `BETTER_LEADS` offers it on the computer's card.
- `tv:sony_kx14cp1` (`SonyKx14cp1Shell`, on `CommodoreMonitorShell`): SCART (RGB) and composite, all in
  the well in its right side. RGB/RVB and VIDEO pick the input and light their lamp; seven knobs, VOLUME
  and BRIGHTNESS the set's, the rest turn only; the mains cord is its own.
- `CommodoreMonitorShell._side_knob` is a knob that turns about X; the SM124 and SC1224 use it too.

### The Amstrad CPC's monitors, which power it (2026-12-26)

- `tv:amstrad_gt65` (green) and `tv:amstrad_ctm644` (color), `AmstradMonitorShell`: one input, source 19
  `AMSTRAD_CPC` (socket `AmstradIn`), and a 5 V outlet (`AmstradMonitorOutlet`, `DcOutlet/PowerOutlet`).
- `amstrad_monitor_cable` carries both: a picture plug and a 5 V plug at each end. The outlet is live
  while the set is on and plugged in; an outlet's owner may answer `mains_fault()`, which says why not. A
  `PowerProfiles` row's `remedy` replaces the "No power" card's advice.
- `amstrad_scart_cable` takes the picture to a set's SCART and **carries no 5 V**: the monitor is still
  needed. With power simulation off, or no outlet in the room, the CPC runs regardless.
- The green is the core's (`cap32_scr_tube`), set as the lead moves (`RetroSystem.refresh_cpc_monitor`).
- Not known: which of the CTM644's two holes is which. Its socket is where the lead leaves the real one.

### The NEC PC-KD854n, the PC-9801's monitor (2026-12-27)

- `tv:nec_kd854n`, `NecKd854nShell`: one input, source 20 `PC98_RGB` (kind `pc98_rgb`, socket `Pc98RgbIn`,
  a female DA-15). It has no loudspeaker input; the PC-9801RX2 speaks for itself.
- `pc98_rgb_cable` is the DA-15 at both ends. `pc98_vga_cable` is a DA-15 to a DE-15 and puts the computer
  on any set with a VGA jack.
- The real monitor's picture lead is captive. Here the lead is loose, so the cabinet draws a socket where
  that lead comes out, on a mod's cabinet too (`MonitorSocket`).
- Assumed: which of the two wheels is brightness, and that the lamp is green.

### The Sharp X68000's monitor (2026-12-27)

- `tv:sharp_cz600de`, `X68000MonitorShell`: ANALOG RGB (source 21 `X68000`, kind "x68000", code 17, the
  menu says "RGB") and composite with one AUDIO phono. The door under the screen opens on drawn knobs.
- Its picture covers 0.94 of the glass (`RetroTVShell.picture_share`): the machine draws from the first dot
  of the first line, which the tube's rounded edge would cut off. VIDEO still fills it.
- `x68000_monitor_cable` is the 15-pin lead, picture only: **the computer's sound is its own
  loudspeaker's**, or whatever is in PHONES. `x68000_scart_cable` takes the picture to a SCART set.
- **Drawn and not wired**: DIGITAL RGB, TV CONTROL, VIDEO CUT, the antenna posts and the tuner. The gray
  bar (analog/digital) changes its lamp only.

### The FM TOWNS' gray 14-inch monitor (2026-12-27)

- `tv:fmtowns_monitor`, `FmTownsMonitorShell`: one input, source 22 `FMTOWNS_RGB` (kind `fmtowns_rgb`, socket
  `FmTownsRgbIn`, a female DA-15). It has no loudspeaker input: the 20F speaks for itself, and its AUDIO OUT
  phonos take the sound elsewhere.
- `fmtowns_rgb_cable` is the DA-15 at both ends. `fmtowns_vga_cable` is a DA-15 to a DE-15, for any set with a
  VGA jack.
- The real monitor's picture lead is captive. Here it is loose, so the cabinet draws a socket where it leaves.
- Not known: the model number, and everything behind the front 215 mm.
