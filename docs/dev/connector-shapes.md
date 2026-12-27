# Drawing a connector on a primitive (`ConnectorShapes`)

`RetroXR/Scripts/Objects/cables/connector_shapes.gd` (`class_name ConnectorShapes`) draws real
connectors in code: the sockets on a primitive stand-in's panels and the plugs on leads. It
started with the Commodore primitives (2026-12-15) and was made generic on 2026-12-16, so
any console's stand-in can use the same shapes. Its numbers are RetroXR-models' shared
builders' (`common/dsub.py`, `common/din.py`, `commodore/common/square_din.py`,
`common/iec_inlet.py`, `common/powerkit.py`, `commodore/amiga/common/amiga_ports.py`), so
a stand-in's port matches the detailed model's.

A plug GLB in `imported-assets/connectors/` wins where one ships (`UnitLead.PLUG_GLBS`,
the mice's `PLUG_MODEL(S)`). The built plug is the fallback and the stand-in look, so keep
it right.

## The frame

Every builder works in **millimetres** in one frame:

- the face looks along **+Z**;
- **z = 0** is a socket's mouth, or a plug's **mating stop** (the face that stops against
  the socket). A plug's contacts are on +Z and its hood and cord are behind it on −Z;
- **+Y** is the D's wide side, a DIN's key, or the square DIN's notch and groove;
- **+X** is to the right as the face is seen. A socket's contacts are given as its face is
  seen, and a plug's are the mirror (`din_spots(layout, plug)`, the female D's holes).

A plug's frame is the game's plug frame (`ControllerPlug`, `UnitLead`, `PlugExit`): the
connector on +Z, and the cord leaving along the CordExit's −Z.

## The `Sink`

The triangles go into a `ConnectorShapes.Sink`: one `SurfaceTool` per **role**, the
transform from the connector frame (scaled to metres) into the host, and optionally a
colour per role for a host that paints by vertex. The roles:

| role | what |
|---|---|
| `metal` | shells, skirts, flanges, screws |
| `core` | the black insulators and inserts |
| `cavity` | unlit holes and deep recesses (`_role_material` draws it unshaded) |
| `pin` | contacts (falls back to `metal`) |
| `gold` | gold contacts (falls back to `pin`) |
| `insulator` | a phono's coloured ring (falls back to `core`) |
| `body` | a plug's moulding |
| `light` | a lighter moulding: the 1351's D, the Datasette plug's insert (falls back to `body`) |
| `clear` | clear plastic (falls back to `body`) |
| `groove` | dark grooves and the C= well on a hood (no fallback) |
| `rubber`, `wire_*` | a modular plug's cord stub and its wires (`MODULAR_PAINT`) |

A role the host lacks falls back along `Sink.FALLBACK`, or is dropped. So a host that
only wants the dark parts gives a Sink with only `cavity`.

A host with no SurfaceTools of its own uses **`mesh_of(draw, paint, frame)`**. It makes
one ArrayMesh with a surface per role drawn, each on `_role_material(role, paint)`:

```gdscript
var b := ConnectorShapes.mesh_of(func(s: ConnectorShapes.Sink) -> Dictionary:
	ConnectorShapes.din_socket(s, "262", 0.8, 0.5)
	return {}, {}, Transform3D(Basis(Vector3.BACK, PI), Vector3(0, 0, 0.0008)))
# b.mesh, b.tris (plus whatever the builder returned: a plug's exit and size)
```

## Sockets

A socket on a SOLID face must stand proud of it. A bore drawn behind the host's face is
hidden by that face, as the first Genesis jack bake found. Every socket takes how far it
stands out (`proud`) and how deep its insert sits.

| builder | one-line example |
|---|---|
| `dsub_socket(s, size, male, flange_front, standoffs)` | `ConnectorShapes.dsub_socket(s, "E", true, -6.0, false)`: a DE-9 male, its flange 6 in |
| `din_socket(s, layout, proud, core_back)` | `ConnectorShapes.din_socket(s, "262", 0.8, 0.5)`: the C64's AUDIO/VIDEO on a flat back |
| `square_din_socket(s, proud)` | `ConnectorShapes.square_din_socket(s, 0.0)`: the C128's POWER |
| `rca_jack(s, proud, bore, hole, outer)` | `ConnectorShapes.rca_jack(s, 4.0, 3.2, 1.6)`: the C64's RF |
| `sio_socket(s, proud, depth, outer)` | `ConnectorShapes.sio_socket(s, 7.0, 7.0)`: Atari's 13-pin SIO, seven pins along the wide foot and six over them |
| `modular_jack(s, proud, mouth_depth)` | `ConnectorShapes.modular_jack(s, 1.5, 1.45)`: the A1000 keyboard's 4P4C jack |
| `pin_header(s, rows, count, pitch, body, depth)` | `ConnectorShapes.pin_header(s, 2, 28, 2.54, Rect2(-36, -3, 72, 6), 3.0)` |
| `iec_inlet(s, kind, proud, in_cutout)` | `ConnectorShapes.iec_inlet(s, "c14")`: in a host's `iec_cutout("c14")` hole |

Sizes: `DSUB` (E, A, B, B23; A is the PC's DA-15 game port), `DIN_LAYOUTS` (`262` the 8-pin, `240-6` the 6-pin, `240` the
5-pin, `270-7` the 7-pin, `180` the ordinary 5-pin), `DIN_SPOTS` (`13` and `14`, the Atari ST's
Monitor and Floppy Disk, whose pins are on no one circle), the `SQ_*`, `KBD_*`, `IEC_*` constants. The primitives under
them (`walls`, `face`, `band`, `ring_band`, `post`, `box`, `slab`, `dot`, `d_outline`,
`rrect`, `circle`, `square_to_circle`) are public: a connector not listed is built from
them in the same frame.

**PanelJack**: a `MultiAvPort` whose connector is a full-size round DIN names its layout in
`jack_din_layout` (the C64 and C128 `262`, the VIC-20 `240`). `draw_jack(true)` then draws
`din_socket` as a `DinSocket` child, turned half round so its key is on the port's −Y,
where a seated plug's key is. The plain `Ring`/`Face` cylinders stay in the scene, hidden.
The Atari ST's Monitor jack is `13`.
The mini-DIN jacks (PC Engine, Neo Geo, the Genesis's baked `genesis_av_jack.res`) have
no generic counterpart yet and keep their own.

## Plugs

Each draws into a Sink in the plug frame and returns `{"exit": Transform3D` (the CordExit,
metres), `"size": Vector3` (the box a collider fits, from the origin back), `"tris"}`.
`opts` overrides a default; each builder's doc comment names them all.

| builder | one-line example |
|---|---|
| `dsub_plug(s, size, male, opts)` | `ConnectorShapes.dsub_plug(s, "E", true, {"hood": "straight", "screws": true})` |
| `din_plug(s, layout, opts)` | `ConnectorShapes.din_plug(s, "262", {"body": "boxy", "body_size": [16.0, 16.0, 30.0, 2.0]})` |
| `square_din_plug(s, opts)` | `ConnectorShapes.square_din_plug(s, {"hood": [16.5, 15.0, 30.5], "relief": [14.0, 10.0, 7.2]})` |
| `modular_plug(s, contacts, opts)` | `ConnectorShapes.modular_plug(s, 8)`: 4P4C, 6P6C or 8P8C (`MODULAR_PLUGS`) |
| `edge_plug(s, width, contacts, opts)` | `ConnectorShapes.edge_plug(s, 44.0, 24, {"pitch": 2.54, "keys": [-6.35]})` |

- **D-sub**: male is a metal pin shell, the flange and its screw bosses (the origin on the
  insulator's face). Female is a metal socket shell (`front`, `nose`), or `"molded": true`
  for one plastic D (the 1351's). Hood styles: `straight` (ribbed, tapering, the relief
  out of its end), `right_angle` (a block with the cord out of a neck at its bottom),
  `diecast` (shoulders, front bar, drawing-in body, thumbscrews), `block` (collar, front
  block, box hood with flutes), `none`. `"screws": true` puts thumbscrews behind a male's
  flange holes.
- **Round DIN**: the skirt with its key channel on +Y, the insert, and a pin per
  `din_spots(layout, true)`. `body`: `round` (the serial plug's barrel) or `boxy`.
  `relief` takes segments `[r at start, r at end, length]`, the last one capped.
- **Square DIN**: the tin skirt with its groove pressed into the top wall, five round pins
  (`SQUARE_DIN_PLUG_PINS`), the hood stepped in halfway, and the ribbed relief narrowing
  to the cord. It also returns `body`, the hood and relief's AABB, which `DcPlugShape`'s
  collider takes.
- **Card edge**: `width` is the board's slot. `contacts` is the ways; half of them are on
  the seen (lower) side under the light insert.

The **presets** are thin calls with their own numbers: `plug_mesh(connector)` for the
Amiga 1010's DB-23 (`dsub_plug` B23 male, diecast), the serial bus's 6-pin DIN (`din_plug`
`240-6`), the Datasette's edge plug (`edge_plug(s, 31.5, 12)`) and the A1000 keyboard's
4P4C (`modular_plug(s)`), plus `amiga_mouse_plug(edition)` (female E, straight with the
C= mark, or right-angle). Outside this file, `C1351Mouse.plug_shape()` is the molded female
E with the block hood, and `DcPlugShape._square_din` is the C128 and A500 supplies' plugs.
`DcPlugShape` keeps barrel and keyed DC plugs, which have no generic counterpart. A new
console's plug should be a preset too, not a new one-off builder.

**What moved on 2026-12-16, and the three looks that changed on purpose:**

- the 1351's plug had its D wound inside out, so only its nine holes showed, floating in
  front of the block (430 triangles now, 1236 before, mostly CylinderMesh caps);
- the square DIN's relief widened toward the cord, against its own comment and
  `square_din.py`, with its ribs floating off it. It narrows now (600 triangles, 1944
  before, and the pins have 8 sides, not 20);
- the Datasette plug drew a stray dark disc 26 mm under itself (376 triangles, 386 before).

The rest is the same to the vertex. `connector_shapes_tests presets/` holds their sizes
and exits.

The MSX's (2026-12-25): `sony_msx_plug("joystick")` and `("mouse")`, the JS-55's female E with the cord
out of its side and the MOS-1's straight one; `plug_mesh("msx_av_plug")` (`240-6`); `_msx_tape_plug`, the
recorder's. `BuiltPlug` (`Scripts/Objects/cables/built_plug.gd`) puts such a mesh on a cable scene's plug.

The Amstrad CPC's (2026-12-26): the monitor lead's 6-pin DIN and 5.5 mm barrel, `amsoft_jy2_plug()` and
`plug_mesh("amstrad_ddi1_ribbon")`, the drive end of the DDI-1's 34-way ribbon.

The NEC PC-9801's (2026-12-27): `pc98_rgb_plug` (the male DA-15 of ANALOG RGB), `pc98_keyboard_plug` (an
8-pin mini-DIN on a right-angle hood, its cord off to one side) and `pc98_mouse_plug()` (a male DE-9).

The Sharp X68000's (2026-12-27): `x68000_rgb_plug`, the 15-pin DA-15 of the monitor lead (picture only),
and the keyboard's 7-pin and the mouse's 5-pin mini-DIN. The mouse's socket is an accessory connector
(`Connectors.ACCESSORY_PORTS`) marked `silent`: the core is told of no device for it.

The FM TOWNS' (2026-12-27): `fmtowns_rgb_plug` (the male DA-15 of ANALOG RGB, seated on end),
`fmtowns_keyboard_plug` (a round plug on a right-angle hood, its cord off to the left along the front) and
`fmtowns_controller` (the DE-9 female the pad and the mouse share).

## Quest budget

These connectors are seen up close, but a room holds dozens. Measured counts:

| builder | triangles |
|---|---|
| `dsub_socket` E male / E female with standoffs / B23 female | 322 / 278 / 390 |
| `din_socket` 262 | 286 |
| `square_din_socket` | 150 |
| `rca_jack` | 174 |
| `modular_jack` | 114 |
| `pin_header` 2 x 28 | 572 (10 a pin, 12 the body) |
| `iec_inlet` c14 / c18 / c8 / c8p | 242 / 232 / 376 / 369 |
| `dsub_plug` E male straight / with screws | 542 / 662 |
| `dsub_plug` B23 male diecast (the 1010) / B | 906 / 942 |
| `dsub_plug` E female: the A500 mouse (straight, with its C= mark) / the A1000 mouse (right-angle) / the 1351 (molded, block) | 374 / 444 / 430 |
| `din_plug` 240-6 round (serial) / 262 boxy | 878 / 546 |
| `square_din_plug` | 600 |
| `modular_plug` 4 / 6 / 8 | 188 / 232 / 276 |
| `edge_plug` 31.5 mm, 12 ways | 376 |

Guidance:

- **Keep a socket under ~400 and a plug under ~1000 triangles.** A whole primitive panel
  (a C64's rear, ten connectors) is then a few thousand, about one detailed controller.
- **A plug mesh is built once per connector and shared** (`plug_mesh`, `amiga_mouse_plug`
  cache in `_plugs`): every lead of that kind costs one draw per surface, not a rebuild.
  A builder called per instance (`C1351Mouse.plug_shape`, `DcPlugShape.build`) should be
  cached by its caller if it is ever spawned in numbers.
- **Holes are flat dots** standing a hair proud of their insert (`dot`, 6-8 sides), never
  bores. Pins have 6 sides, round bodies 16, rings and knobs 12. Never draw what a seated
  plug or the host's face hides.
- **Each role is a surface, so a draw call.** A plug with seven roles is seven draws.
  Prefer an existing role over a new one: a host that wants fewer draws gives its Sink
  fewer tools, and the fallbacks fold the rest in.
- **No two coplanar faces**: a dot or a groove stands 0.02-0.1 mm proud of the face under
  it, and a hood's front face overlaps the part ahead of it by 0.01, never exactly.

## Tests and probes

`connector_shapes_tests` (`dsub/ din/ square/ modular/ edge/ presets/ jack/`): each kind's
contact count, where its contacts and key are, and the frame. All twelve of its mutations
go red (2026-12-16). How the connectors look is the windowed probes: `amiga_probe`,
`c128_flat_probe`, `c64_wedge_probe`, `vic20_wedge_probe`.
