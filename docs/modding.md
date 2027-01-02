# Modding RetroXR

A mod is **one file** dropped in a folder. It can add consoles, whole platforms,
rooms, props, television cabinets and controllers — geometry, procedural animation
and code — or replace something RetroXR ships.

**Nothing here is frozen.** See [Stability](#stability) before you build anything
you intend to maintain.

## Installing one

**From inside RetroXR:** open the menu's **MODS** tab. The first time, it shows
mod.io's terms and asks nothing of mod.io until you agree to them. **Browse** then
lists the mods published for RetroXR on [mod.io](https://mod.io/g/retroxr); pick
one and press Download. It is fetched and checked, and you are shown what it
replaces before you install it. It then appears under **Installed**, where you
enable it and press **Apply now**.

**Packs** lists mod packs: lists of mods somebody put together on mod.io. One
press downloads a pack's mods and one answer installs them. Removing a pack
removes the mods it brought, and leaves any you had installed on its own.

**By hand:** put the file in the mods folder:

| platform | folder |
|---|---|
| Windows | `%USERPROFILE%\retroxr\mods\` |
| Linux, macOS | `~/retroxr/mods/` |
| Quest / Android | `/sdcard/Android/data/com.xenu.retroxr/files/mods/` (`adb push`-able) |

Then open **MODS → Installed** (it looks in the folder again each time it is
shown), enable it, and press **Apply now**.

**Apply now** loads a newly enabled mod without a restart. The room you are
standing in is rebuilt behind the loading screen, with everything in it put back
where it was, so your mod's hooks see the room being built just as they do at
launch. Switching off, updating or removing a running mod applies the same way,
and so does a pack's update: each mod in it is swapped for its new version, a mod
the pack now carries loads and one it dropped goes. A restart is still needed
(see [Limits](#limits)) for a mod that replaces a file RetroXR ships, a pack that
shares a mod with another installed pack, and an update whose scripts are still
in use; for those the button reads **Restart now**, and RetroXR restarts itself
and comes back to the same room. Neither works during a netplay session.

Mods are **disabled when they arrive**. A mod runs with the app's full
permissions — your ROMs, your saves, your RomM credentials, the network — and
Godot has no sandbox to put one in, so nothing loads until you say so. Enabling
is the whole of the trust decision, and it is yours.

RetroXR does not make or host mods. The Browse tab shows what authors have
published on mod.io, which scans what it hosts; a file you copy in by hand has
been through nothing but RetroXR's own checks. Either way the contents are
between you and whoever made it, and RetroXR never sends a mod from one player to
another.

Updating or removing a mod that is currently running, like enabling one, takes
effect the next time RetroXR starts.

## What a mod looks like

```
xenu.snes.zip
    res://mods/xenu.snes/mod.json        the manifest
    res://mods/xenu.snes/thumbnail.png   the preview image: 16:9, at least 512x288
    res://mods/xenu.snes/mod_main.gd     the entry script
    res://mods/xenu.snes/...             everything else it ships
```

`.zip` is the recommended format. Godot mounts a zip resource pack exactly as it
does a `.pck`, and a zip can be read member-by-member *without being mounted* —
which is how RetroXR shows you a mod's name, version and thumbnail while it is
still disabled. `.pck` works too, with one limit: its `mod.json` and thumbnail
must be stored uncompressed, or the pack is refused with a message saying so.

### mod.json

```json
{
  "id": "xenu.snes",
  "name": "Super Nintendo",
  "version": "1.0.0",
  "author": "Someone",
  "description": "An SNES, its pad and a cartridge.",
  "api_version": 1,
  "entry": "res://mods/xenu.snes/mod_main.gd",
  "priority": 0,
  "claims": [],
  "platforms": ["Windows", "Linux", "macOS", "Android"],
  "dependencies": ["someone.plugs>=0.1.0"]
}
```

- **`id`** — lower-case, `a-z 0-9 . _ -`. Must match the single `res://mods/<id>/`
  folder your pack contains; the loader takes the id from the file list rather
  than trusting the manifest.
- **`api_version`** — see [Stability](#stability).
- **`priority`** — load order, low first; ties broken by id. Only matters when two
  mods touch the same thing.
- **`claims`** — paths **outside** `res://mods/<id>/` your pack writes. Empty is
  the normal case and the safe one.
- **`platforms`** — omit for "everywhere".
- **`dependencies`** — other mods yours needs, by id: `"someone.plugs"`, or
  `"someone.plugs>=0.1.0"` for at least that version. Omit for none. See
  [Mods that need other mods](#mods-that-need-other-mods).
- `members` — optional; makes this a **pack**: the ids of the other mods this one
  container carries. See [Packs: several mods in one file](#packs-several-mods-in-one-file).

There is no field naming the pack file: the manifest is *inside* it.

### Mods that need other mods

A part many mods share, a plug model say, can be a mod of its own that the others
list in `dependencies`, rather than a copy in each: its scenes then name the
part by its path under `res://mods/<that id>/`. (Check the game first: the USB-A
and RJ45 plugs are the game's own, in `res://imported-assets/connectors/`, so a
cord that ends in one names
`plug_mesh_path = "res://imported-assets/connectors/usb_a_plug/usb_a_plug.glb"`
and needs no other mod. They were mods, `xenu.usba` and `xenu.rj45`, until
2026-11-14.) What a dependency
guarantees:

- **It is mounted first**, whatever either mod's `priority`, so its files are there
  when your entry script runs and when your scenes load.
- **Without it, your mod is not mounted at all.** Missing, too old, switched off,
  refused, or failed to load: your mod's page in the Mods tab says which, and
  nothing of yours runs half-dressed. (A path into another mod that is not there
  loads nothing, silently, so this is what keeps a plug from quietly turning into
  the generic one.)
- **Switching your mod on switches on what it needs**, and switching a dependency
  off switches off what needs it; the page says so beside the switch.
- **The in-game Mods tab downloads what your mod needs with it**, in the same
  review, from mod.io's own dependency list. So on mod.io, also add the mods it
  needs as **dependencies of your mod page** (Edit mod → Dependencies): the game
  asks mod.io, not your `mod.json`, what to fetch. The two lists should agree.
- A pack (collection) need not list them: installing it fetches what its mods need
  as well.

A mod that only carries parts for others registers nothing: its page says what
needs it. Two mods that need each other never load. Use another mod's files only
by the paths it documents: they are its, and it may move them in a new major
version, which is what `>=` in your `dependencies` is for.

### Packs: several mods in one file

A pack is one container carrying several mods, so a platform's console, pads,
plugs and cartridges are one download. Each member keeps its own folder
`res://mods/<member>/` with its own `mod.json` and entry script, and loads as the
mod it is: its ids, paths and per-mod settings are the same as when it was a file of
its own, so rooms saved with it load unchanged. The pack's own `mod.json` lists
them:

```json
{ "id": "someone.consolepack", "name": "My Console Pack", "version": "1.0.0",
  "api_version": 1, "members": ["someone.pad", "someone.padplug", "someone.cart"] }
```

- **One switch.** A member has no switch, file or mod.io page of its own: it is on
  when its pack is, and the Mods page lists the pack with what it carries.
- **The pack may have code of its own** (`entry`), or none: with members, `entry`
  may be left out. Its own id can be one of the mods it replaces, so the old page
  updates into the pack.
- **Every folder must be listed, and every listed member must be there.** A pack
  carrying `res://mods/<x>/` it does not list, or listing one it does not carry, is
  refused, as is a member that is itself a pack. The members' `claims` are the pack's.
- **Dependencies** between members need nothing: the pack carries both. A member's
  dependency outside the pack is the pack's (switching the pack on switches it on).
- **A mod also installed on its own is superseded** by a pack carrying it: its file
  is not loaded. One from mod.io is deleted; one copied in by hand is listed on the
  Mods page for the player to delete.
- **Two packs may carry the same mod.** It loads once, from one copy: the one in a
  pack switched on, then the newer version, then the pack first by id. That copy's
  files are the ones read, whichever pack mounted first. A pack switched on for the
  first time comes up on if any mod it carries was on.

### The namespace rule

Everything your pack ships lives under `res://mods/<id>/` (and, for a pack with
`members`, under each member's folder). A pack containing anything else is
**refused outright** unless that path is in `claims`.

This exists because a resource pack can silently replace any file in the game. A
mod that claims nothing is mounted with replacement switched off and provably
cannot touch a shipped file.

You need a claim only when a subsystem resolves by convention path — system icon
art is the usual case, since `SystemIcons` looks for
`res://Textures/SystemIcons/<systemid>.svg`. The Mods page splits your claims into
those that *add* a new file and those that *shadow* a shipped one, and shows the
second as a warning.

Three files can never be shipped, claimed or not: `project.binary`,
`project.godot` and `.godot/global_script_class_cache.cfg`. A mod exported from
its own Godot project picks these up automatically and any of them would replace
the running game's own — the class cache decides what every `class_name` in
RetroXR resolves to. Strip them, or use the packer below, which excludes them.

## The entry script

```gdscript
extends RetroMod

func register(api: ModApi) -> void:
    api.register_model({
        "id": "xenu.snes:snes",
        "platform": "snes",
        "label": "Super Nintendo",
        "scene": "res://mods/xenu.snes/snes.tscn",
        "requires": ["res://mods/xenu.snes/snes.glb"],
    })
```

`register()` is called once, while the room is still being built. A mod that
needs to act later asks for a hook rather than staying resident.

**Ids you introduce must carry your mod's prefix** — `xenu.snes:snes`, not `snes`.
Model ids, room ids and prop types are flat global namespaces that end up written
into save files, so an unprefixed id could collide with a shipped one or with
another mod, and the collision would surface as a save restoring the wrong object.
Registration refuses an unprefixed id.

Every call returns `false` and records a problem rather than throwing. Problems
appear on the Mods page against your mod's name.

## Adding a console

A row is `{id, platform, label, scene | script, handheld?, requires?}` — exactly
one of `scene` or `script`. `requires` lists assets that must be present for the
row to be offered; a row whose assets are missing is hidden rather than broken.

Your model script extends **`RetroSystemModel`**, which is the console extension
point: about forty-five optional virtual methods that `RetroSystem` calls in a
fixed order as it builds the machine. Override what you need and ignore the rest.

The reference implementation is `Scripts/Objects/system_models/nes_model.gd`. It
shows the shape of a detailed console: a GLB instanced as a child named `Shell`,
`Marker3D` seats for ports and cartridges, `VRHinge` / `VRSpringLatchedHinge` /
`VRSlider` for anything that moves, `create_tween()` for scripted travel, a
`PcmOneShot` pool for switch sounds, and `prep_power_light()` for the LED.

Two things you get free by using the shipped widgets rather than animating by
hand: your lid, flap and switches **save and restore automatically** (persistence
walks any spawned object for `VRHinge`/`VRKnob`/`VRSlider` and records them by
node path), and they replicate correctly in a shared room.

### Replacing a shipped console

```gdscript
api.override_model("nes", {...})
```

Replaces the row in place, keeping its id so existing saves still resolve to it.
No file replacement and no claim needed. This is the recommended route.

The alternative — claim a shipped asset path and ship a replacement, e.g. a new
`nes_console.glb` — keeps the shipped logic and swaps only the geometry.

A row you replace brings its own working parts: whatever the shipped scene had
that the room talks to is gone unless your scene has it too. Most are plain to
see (a link socket, a cartridge slot). One is not: **the Game Boy Color's
infrared port.** The shipped model carries an `IrPort` node
(`res://Scripts/Objects/cables/ir_port.gd`) on its window, and it is the only
thing that lets two of them link by pointing at each other. A replacement
without one has no infrared at all, and nothing says so. Put one on your
model's window, looking out of the top end along its own **-Z**, and light the
window from its `link_changed(live)` signal if you want the glow: `live` is
true only while both cores are on the bus. The Game Boy Color in RetroXR-models
(`xenu.gbc`, `_seat_ir_port`) seats it on its GLB's `IRWindow`, and lays its glow
OVER the window (`material_overlay`) because its own paint code owns the window's
material.

**Replacing ONE stand-in of a platform with several.** A model row of yours may name
`"replaces": "<shipped model id>"`. It then takes the place of that stand-in only: the
Amiga has three (`amiga500_wedge`, the default, `amiga1000_desktop` and `amiga1200_wedge`),
and a row for `xenu.amiga500` with `"replaces": "amiga500_wedge"` leaves the other two offered
beside it. A row with no `replaces` hides every stand-in of its platform, as before. The
id must be a shipped model's, or the row is refused (`SystemModelRegistry.validate_row`).

**The Amiga models' contract** (for `xenu.amiga500` / `xenu.amiga1000`). The shipped
primitives (`Scripts/Objects/system_models/amiga500_wedge_model.gd`,
`amiga1000_desktop_model.gd`) are built in RetroXR-models' GLB frame (meters, Y up from the
table, +Z the front, the plan's middle at x 0) and carry the GLB's empties BY NAME, so a
model scene with the same empties seats everything with no number restated:

- A500: `ControlPort1Anchor`, `ControlPort2Anchor` (DE-9, plugs in along +Z),
  `AudioRightAnchor`, `AudioLeftAnchor`, `VideoAnchor`, `DiskDriveAnchor` (the 1010's
  DB-23), `SerialAnchor`, `ParallelAnchor`, `PowerAnchor` (the square DIN), `RGBAnchor`
  (the A520's seat), `ExpansionPortAnchor`, `A501Seat` (the trapdoor card's seat),
  `EjectButtonPivot`, `TrapdoorPivot`, `ExpansionCoverPivot`, `FloppySeat` (a disk in along
  -X, label up, 24 mm left out: the GLB's `DiskAnchor` is all the way in); the lamps
  `PowerLed` and `DriveLed`; each key's cap `Key_<name>` on the empty `Key_<name>Pivot` at
  the middle of its top, pressed along the pivot's -Y (`keymap.json`'s names).
- A1000: `ControlPort1Anchor`, `ControlPort2Anchor`, `ExpansionAnchor`,
  `MemoryExpansionAnchor`, `DiskAnchor`, `KeyboardGarageAnchor`, `KeyboardAnchor` (KYBD,
  the keyboard's 4P4C, on the BACK as the model's README has it), `ParallelAnchor`,
  `DiskDriveAnchor`, `SerialAnchor`, `AudioRightAnchor`, `AudioLeftAnchor`, `RGBAnchor`,
  `TVModAnchor`, `VideoAnchor`, `PowerAnchor` (the C14), `PowerSwitchPivot`, `EjectPivot`,
  `MemoryCoverPivot`, `ExpansionCoverPivot`, `FloppySeat`.
- The units' built bodies (`Scripts/Objects/systems/unit_bodies/`) name what a unit shell
  of yours must carry: the 1010 `DiskAnchor`, `EjectPivot`/`EjectButton`, `BusyLED`,
  `PassThroughAnchor`, `CordExit`; the A501 `ConnectorAnchor`; the A520 `RGBAnchor`,
  `SwitchPivot`/`Switch`, `AudioInAnchor`, `VideoOutAnchor`, `RFOutAnchor`; the A1000
  keyboard `KeyboardJackAnchor` (its cord), `BadgeAnchor`, `LegLeftPivot`/`LegRightPivot`,
  and a cap `Key_<n>` under each `Key_<n>Pivot` (pressed along the pivot's -Y). A
  `keyboard` row's caps are found BY NAME in whatever shell the unit wears (`UnitKeyboard`),
  so a model's own caps are pressed and typed with; legends and the CAPS LOCK lamp are drawn
  only on the built body.

### Dressing a plain stand-in

The Vectrex, HyperScan, Arcadia 2001, Supervision, Mega Duck, Super A'Can, GameTank, Uzebox, TI-83, NC1020, Loopy, V.Flash,
game.com and CD-i players ship as plain stand-ins that already do everything: extend the stand-in's class (`RetroSystemModelVectrex`,
`RetroSystemModelHyperscan`, `RetroSystemModelArcadia2001`, `RetroSystemModelSupervision` and so on), override `_build_case()`
to load your model, and name its parts as the machine's page in `docs/dev/` lists them.

### A clear cover over a screen is dark

Give the see-through lens in front of a handheld's or a set's picture a near-black color
(20, 22, 22, or black) at a low alpha, never white. A white part at 6% alpha looks clear on an
empty bench, and in a lit room it takes the room's light and lays it over the picture as gray
haze: measured on a Quest in the Chicago room, black came out at 70 of 255 on a Game Boy
Advance SP and at 90 on a Game Boy Advance (10%), and Self-Lit Screen does not help, because
the haze is in front of the screen. The same cover in near-black leaves black at 0 and still
shines, since a surface's shine does not come from its color.

### A machine that is its game

A Game & Watch plays one game and takes nothing else. Such a model names it on its row:
`"games": ["Donkey Kong II (Nintendo, Multi Screen)"]`, the ROM file's name without its extension (more than
one when the same game goes by several names). Case, punctuation and spaces do not count.

- The game's tile then shows and spawns that machine, with the game sealed in it: nothing is seen in the slot
  and nothing can be taken out.
- The machine is not on its platform's Systems page: its game is where it comes from. It takes no other game. One
  in a room without its game (an older save) finds its own in the library; with no
  such file it still stands in the room, and switching it on says which file is missing.
- A platform whose models are all like this keeps its Primitive System, for the games that have no machine.
- In an older room, a unit with another game's cartridge in it is loaded with its own game, and the cartridge is
  left beside it.

`OwnGame` (`Scripts/Objects/systems/own_game.gd`) does this; the model needs no code for it. Leave the
cartridge slot somewhere inside the body, where no hand reaches it.

### Arcade cabinets

Every MAME and FinalBurn Neo core plays in one **Morphing Arcade Cabinet** (`arcade_cabinet_generic`), and a
ROM is drawn as a JAMMA board, and the cabinet takes the shape of the game in its bay (a shooting game's guns and
pedal, a four-player game's panels, a driving game's cockpit: `ArcadeCabinetSpecs.for_game`). Four more cabinets
ship, all the same upright with other controls and a bay for another system: the **Neo Geo MVS** (`arcade_cabinet_neogeo`, platform `neogeo`, four buttons), a
**laserdisc** cabinet (`arcade_cabinet_daphne`, platform `daphne`, a stick and one button) and its gun version
(`arcade_cabinet_daphne_gun`), and a **DICE** cabinet (`arcade_cabinet_dice`, platform `dice`, a paddle dial each).
A cabinet of your own (a 4-player upright, a cocktail table, a tate cabinet) is an ordinary row:
`api.register_model` (or `override_model` on a shipped id) with `platform: "arcade"` (or another system a bay takes)
and a scene whose root runs `res://Scripts/Objects/system_models/arcade_cabinet_model.gd`. The model finds the
cabinet's parts by **type**, never by node name: put an `ArcadeModule` for each part in the scene, each finding ITS
OWN parts by name inside its own subtree. The shipped ones are baked by
`DevTools/gen/gen_arcade_cabinet.gd -- --variant=<name>`.

| module (`res://Scripts/Objects/arcade/`) | `kind` | parts it finds |
|---|---|---|
| `arcade_screen_module.gd` | `screen` | `CabinetScreen` (a quad) |
| `arcade_control_module.gd` | `stick_buttons` | `Btn1`..`Btn6`, `Start` (caps), `StickPivot` (a stick), `DialPivot` (a paddle dial turned by LEFT/RIGHT), `PanelGrip`; all optional; set `player`. A `PanelGrip` with `momentary` is a START button, not a controller to attach to |
| `arcade_coin_module.gd` | `coin` | `CoinSlot` (an `ArcadeCoinSlot`: set its `insert_dir`, `slot_long`, `slot_length`), `CoinReturn` (VRButton), `ReturnCup`; set `player` |
| `arcade_bay_module.gd` | `bay` | `DoorPivot`, `DoorGrab` (a VRHinge), `CartSeat`, `PowerSwitch`; set `bay_kind` |
| `arcade_socket_module.gd` | `sockets` | `PortSeat1..N`, rolled 180 degrees about Z like the NES's; `Holster1..N` (where a gun hangs, aiming down its own -Z) make the cabinet's guns captive |
| `arcade_pedal_module.gd` | `pedal` | a foot pedal: drawn only, `active` stays false |

The contract is versioned (`ArcadeProfiles.CONTRACT_VERSION`) and **additive only**: a cabinet
that lacks an optional module is valid. The screen takes its shape from the core's reported
geometry, not from your quad's size, so give the glass its real `glass_size`; a vertical game
is pillarboxed in it. The door's angle is saved like any lid and the hinge replicates in a
shared room. `api.register_arcade_bay_kind("<mod_id>:<kind>", label, systems, romsets = true)` adds a
bay kind (which systems' boards a bay takes); a bay module names it as its `bay_kind`. `romsets`
false makes it a cabinet's own system, as the Neo Geo and laserdisc bays are, not one more of the
MAME/FinalBurn family. See `docs/dev/arcade.md`.

A cabinet you draw yourself **keeps the one form it has**: it names no row of the game's, so it
cannot take the shape of the game in its bay (no guns, panels or cockpit for the game). To change how
the game's own cabinet LOOKS and keep that, dress it instead.

A cabinet built for particular games can say which, and the Morphing Arcade Cabinet then **becomes it** when
one of them goes in: add `"romsets": ["tmnt"]` to its row (parent sets; a clone such as `tmntua` is found
through its parent). Put that board into the Morphing Arcade Cabinet and the cabinet is rebuilt as yours where
it stands, with the board, its cash and its leads (`ScenePersistence.rebuild_system`); put in a game no cabinet
claims and it turns back into the Morphing Arcade Cabinet, or into another mod's cabinet that claims that game.
A machine that is on changes when it goes off. A cabinet spawned as yours keeps its form whatever goes in. Only
the player alone or the host of a shared room makes the change; the others receive the new cabinet.
`SystemModelRegistry.cabinet_for_romset` answers which row claims a set (the first registered wins).

A cabinet whose model draws its own JAMMA board can make that board the game: give its games the board as their
cartridge body (`api.add_cart_bodies("arcade", {...})`, its `choose` claiming the romset and its clones) and set
`builtin_board = true` and `board_is_game = true` on the scene's `ArcadeCabinetFromModel`. The cabinet then seats no
bay unit, hides its drawn `JammaBoard` (and its `DipSw*` levers), and holds the game board in its own slot with its
middle where the drawn board's middle is, so the board shows in the spawn menu and in a hand, and leaves the wall
with the game (the Konami TMNT cabinets, `xenu.tmnt` and `xenu.tmnt2`).

### A cabinet from a model, and arcade boards' looks

A cabinet modeled elsewhere (a GLB) does not need hand-placed modules: give its scene's root
`arcade_cabinet_model.gd` and one child running `res://Scripts/Objects/arcade/arcade_cabinet_from_model.gd`
(`ArcadeCabinetFromModel`) with `model` (the GLB), `players`, `buttons`, `glass_size`, `bay_kind` and `tray_travel` (and `bay_roll_deg`, a turn of the board's mount about +Z for a board that stands on edge).
It builds the modules from the model's parts by name: `Stick<n>Pivot`, `P<n>Button<k>Pivot`, `Start<n>Pivot`, `Screen`
(UV 0..1 over the glass), `CoinSlot<n>`/`CoinReturn<n>`/`ReturnCup<n>` (the slot's way in and long side are the exports `coin_insert_dir` and `coin_slot_long`, in the model's frame: by default down through the top of a coin entry, front to back), `BoardDoorPivot`
(swinging about +Y), `BoardTrayPivot` (sliding along +Z), `BoardAnchor` (the bay's mount), and the NAOMI leads `VgaLead`,
`AudioLeadL`/`R`, `JvsLead`, `BoardPowerLead`, `JammaLead`. The model's frame: origin on the floor at the middle of the
front face, +Y up, the body back along -Z.

`api.override_arcade_bay_shell(kind, {shell, size, shell_lods, shell_offset})` dresses a board the game draws as a stand-in
-- a bay kind ("naomi", "jamma", ...) or one of `ArcadeBayShells.OTHER_KINDS` (the JVS-to-JAMMA converter, a JVS cabinet's
I/O board, the NAOMI's DIMM board, GD-ROM drive and key chip) -- in a model, fitted to `size`, or placed true to size by its
own frame with `origin` (the model's point on the object's origin) and `turn` (a Basis). The model's nodes named as the
stand-in's markers (`CartAnchor`, `VgaAnchor`, `JvsInAnchor`, `KeyAnchor`, `DiscAnchor`, ...) move them, so seats and sockets
sit where the model draws them. What the board does -- its sockets, its cords, the NAOMI's hookup (docs/dev/naomi-jvs.md) --
stays the game's.

### Coins

A cabinet's coin slots take the game's RETRO XR token, a US quarter and a 100 yen coin. A mod adds a coin of its own with
`api.add_coin(kind, row)`, and it then works as those do: any coin slot takes it, the slot shows it going in, a cash box
keeps it (and a saved room's box keeps it too), and a coin return gives the same coin back. Its row, with its designs to
pick from by holding it, goes on every card with a coin slot: arcade, Atomiswave, NAOMI and NAOMI 2.

```gdscript
api.add_coin("it_100_lire", {
	"label": "100 Lire",
	"glb": "res://mods/xenu.lire/model/it_100_lire_%s.glb",   # one per design; one file and no %s for a coin with none
	"diameter": 0.0278, "thickness": 0.0018, "mass": 0.008,   # metres and kilograms
	"variants": [{"id": "minerva", "label": "Minerva (1955-1989)"}, {"id": "small", "label": "Small (1990-2001)"}],
	"default": "minerva",                                     # optional: the first design when left out
})
```

The model lies with its faces along +Y and -Y, centered, at its real size in metres. A coin's kind has no colon or space
and cannot be one of the game's own. A saved cash box holding a coin whose mod is no longer installed gives back the
game's token in its place.

A new design for one of the GAME's coins (a Christmas quarter, a holiday token) is `api.add_coin_design(kind, row)`, `kind`
`"us_quarter"`, `"jp_100yen"` or `"token"`:

```gdscript
api.add_coin_design("us_quarter", {
	"id": "xmas",                                           # saved, so permanent; no colon
	"label": "Christmas Quarter",
	"glb": "res://mods/xenu.xmas/model/us_quarter_xmas.glb", # one file, laid out as above, at the coin's real size
	"color": Color8(170, 20, 30),                           # optional: its swatch
})
```

It is listed after the game's designs when the coin's row is held (the token, which has one design of its own, gains a
hold menu with its own first), and it is among the designs a coin bucket fills with and a coin slot deals at random. The
coin keeps the game's size and weight. Without your mod, a saved coin in your design comes out in its coin's default (the
token's own, for the token), and wears yours again when the mod is back.

### Dressing the arcade cabinet

`api.dress_arcade_cabinet("<mod_id>:<name>", row)` lays your look over the parts the cabinet builds,
by their names, after every build: when it arrives in the room and every time it takes a game's
shape. Every field is optional:

| field | what it does |
|---|---|
| `variants` | which cabinets: `["generic", "neogeo", "daphne", "daphne_gun", "dice"]`, `""` for a cabinet that names no row (yours). Missing = every cabinet |
| `shapes` | only forms of these body shapes (`"upright"`, `"wide"`, `"tall"`, ...: `ArcadeCabinetSpecs.shapes()`). Missing = all |
| `colors` | `{name: Color or "#rrggbb"}`, a plain paint |
| `materials` | `{name: Material or "res://mods/<id>/....tres"}` |
| `hide` | `[part names]`: drawn no more; the node stays, so nothing that finds it breaks |
| `parts` | `{part name: "res://mods/<id>/....tscn"}`, instanced under that part, at its origin and in its frame (the cabinet's axes: +Z out of the front, +Y up; a box part's origin is its centre) |

A name in `colors`/`materials` is a group of the builder's paints (`"body"`: the sides, rear, top,
coin face and apron; `"trim"`: the trim strips; `"dark"`: the kick plate and the undersides) or a
part's own name, and every part of that name is dressed, so `"Btn1"` paints button 1 on every
player's panel. The names are the builder's and do not move, because the controls and the hands find
the parts by them: `SideL` `SideR` `Rear` `Top` `CoinFace` `Apron` `ApronTrim` `KickPlate` `Marquee`
`MarqueeTrim` `Bezel` `Glass` `DeckPlate` `Plate` (a panel), `Btn1`..`Btn6` and their `Btn1Rim`..,
`Start` `StartRim` `StickBall` `StickShaft` `StickBase`, the bay's `DoorMesh` `DoorHandle` `DoorTrim`;
a cockpit, bike or stage adds its own (open the cabinet in the editor, or let the log tell you: a
dressing whose part is not in a form says `this form has no ...`). A painted `Marquee` still lights
when the machine is on. The game's marquee and side art (`MarqueeArt`, `SideArtL/R`) hang over your
paint while a game is in the bay.

```gdscript
api.dress_arcade_cabinet("acme.cabinets:woodgrain", {
	"variants": ["generic"],
	"materials": {"body": "res://mods/acme.cabinets/woodgrain.tres"},
	"colors": {"trim": "#c8a040", "Btn1": "#e02020", "Btn2": "#e02020"},
	"parts": {"Marquee": "res://mods/acme.cabinets/marquee_lamps.tscn"},
})
```

Dressings apply in id order, so two mods dressing one part always settle the same way (the later id
wins). They are cosmetic and local: never saved, never sent, withdrawn with the mod.

### Colors and editions on one row

A machine sold in ten colors is one row, not ten. Give the row a `variants` list
and the player holds the row to pick from a panel of swatches; pressing it spawns
the first, as before:

```gdscript
row["variants"] = [
    {"id": "indigo", "label": "Indigo", "color": Color8(56, 46, 118)},      # as it comes
    {"id": "jet_black", "label": "Jet Black", "color": Color8(40, 41, 45)},
]
```

`id` is what is saved, so it is permanent; `label` and `color` are the swatch. The
first entry is your model as it comes, and is saved as a row with no variant at all.

The game only carries the id to what it spawns. What it MEANS is yours, and there
are three places to read it, by what the row is:

- **Your console** (`register_model`, `override_model`): override
  `apply_variant(id)` on your model script. It is called once, after the model is
  in the tree, and only when a variant was asked for. Paint the WHOLE model, not
  the shell alone: a lid you hung on a hinge is no longer under the shell.
- **A row you add** (`add_peripherals`): put `variants` on the item. Your object
  has it as metadata before it enters the room: `get_meta(&"model_variant", "")`,
  readable from `_ready()`.
- **A prop you add** (`register_object`): put `variants` in its menu,
  `api.register_object("xenu.who:screwdriver", scene, {"label": "Sonic Screwdriver",
  "variants": variants})`, and read the same metadata from `_ready()`.
- **A row of the game's that you only dress** (`api.dress`): offer it the list by
  its spawn token, `api.offer_variants("n64_controller", variants)`, and read the
  same metadata in your hook. The token can be a card's row or a Furniture,
  Electronics or Objects row (`"floor_cushion_square"`, for a Christmas cushion).
  Offers ADD to the row, so two packs can each give the same cushion designs: a
  row's own colors (the speakers') stay first, else the first mod's list does, and
  each other mod's entries follow, its first ("as it comes") not listed twice. An
  id another mod already offered on that row is refused, and every mod sees every
  id on the thing: paint only yours, and leave it as it comes for any other. A hook
  from `on_node_added` runs as the thing enters the room, BEFORE its `_ready()`,
  and most of the game's furniture builds its model there: paint it from
  `node.ready.connect(...)`, not in the hook itself.

An id you do not recognize is a save that has outlived your list: leave the thing
as it comes. A variant can be more than paint. One that is a different shell (a
regional pad, a special edition with its own print) swaps the shell before your
script looks for its parts on it. One that is a different machine says so to the
game: a shell that makes the Wii Remote a Wii Remote Plus sets
`motion_plus_inside` on it, and the remote is announced to a console as one with
a MotionPlus whether or not the dongle is in its socket.

To retire rows you once shipped one per color, keep them registered with
`"unlisted": true`: old saves still resolve, and the card stops listing them.

## Adding a whole platform

A console model alone is not a usable platform. `api.register_platform()` takes
the lot and tells you which pieces are missing, because a platform assembled from
four of the six fails much later and far from the cause:

```gdscript
api.register_platform({
    "systemid": "my_console",
    "system_info": load("res://mods/xenu.mod/my_console.tres"),   # SystemInfo
    "models": [ {...} ],
    "pad_art": {...},          # or the Controls remap page has no anchors
    "media": {"cart_size": Vector3(0.09, 0.08, 0.01)},
    "scraper_id": 75,          # or its carts never get art — see below
    "core": {"core_name": "some_core", "extensions": ["bin"]},   # or it has no Games tile
    "bios": {"boot_rom": ["some_bios.bin"], "media_needs_boot_rom": true},
    "core_options": {"some_core_key": "value"},
})
```

**The Games tile.** The Games and Systems tabs list the platforms installed cores
serve, so a platform needs a core before it gets a tile. A mod cannot ship one,
but it can put its platform on a core the game already has:
`api.register_core_system(systemid, core_name, extensions)` (the `core` key above
calls it). The core then serves your platform as if its `.info` named it in
`secondary_systemids`: with the core installed the tile appears, the core becomes
the platform's default, and ROMs go in `roms/<systemid>/`. `core_name` must be in
the core database and every extension one that core reads; a platform the game's
own cores already serve is refused. A new model of a machine the game already
plays leaves `core` out. Remove the mod and the tile goes; the player's choice of
core comes back with it.

**Its BIOS.** `api.register_bios(systemid, row)` (the `bios` key) says what the
platform's BIOS is, for a platform on a core: `boot_rom` (any one of these
files), `also_needs` (all of these as well), `media_needs_boot_rom` (games will
not start without it, so power-on says the BIOS is missing instead of showing a
black screen), `splash` (core options that play the boot animation when it is
there) and `why`. Every file must be one the core's `.info` lists as firmware,
because those are the only files the core loads and the only ones checked. The
platform gets its own tile on Cores > BIOS, listing just those files. A mod
cannot ship the files: players supply their own, as for every machine. The rest
of the game's BIOS vocabulary (booting with no media, retiring files) was
measured core by core and is not open to mods.

**Its core options.** `api.register_core_options(systemid, {key: value})` (the
`core_options` key) pins options every run, after the game's own. Use it for what
makes the shared core your machine: the core's `.opt` file is shared with the
shipped machine it also runs, and that machine's last run would otherwise carry
over. Pinned keys show locked in that core's options panel, for every machine on
the core.

Tile art needs no call: ship `res://Textures/SystemIcons/<systemid>.svg` (the
Systems tile) and `<systemid>-content.svg` (the Games tile) as claims and
`SystemIcons` finds them. The tile's name is your SystemInfo's `display_name`.

## Cartridges, discs and scraped art

Three separate things, and only two are yours.

**Sizing** is `api.register_media(systemid, {...})`: `cart_size`, `floppy`,
`disc_diameter`, `disc_finish`, `slot_load`, `front_tray`. The *presence* of
`disc_diameter` is what makes a platform a disc system. Without this your carts
come out a default size and your discs do not exist.

**A system whose games came on several media** picks each game's by its file
(`MediaForm.kind_for(systemid, rom_path)`), one of `"cart"`, `"tape"`,
`"floppy525"`, `"floppy"` and `"disc"`. Every system has one medium unless it has
rows; the game ships the Commodore 64's (`crt` a cartridge, `tap`/`t64` a
cassette, `d81` a 3.5-inch disk, every other file a 5.25-inch disk; an `.m3u` is
its first entry's). A mod adds rows with `extensions`, alone or beside the other
keys; it changes nothing else about the system:

```gdscript
api.register_media("vic20", {"extensions": {"tap": "tape", "crt": "cart"}})
```

The piece is spawned as its medium (a tape wears the Compact Cassette, 100.4 x
63.8 x 12 mm, head edge at -Y), carries it in `media_kind` and keeps it in the
room's save. **A console model whose slot takes one medium** says which, and the
others are refused there (they go into the units for them):

```gdscript
func accepted_media_kinds() -> Array:
	return ["cart"]      # [] (the default) takes every kind
```

**One model that loads discs another way** than its platform (the PlayStation 3
Super Slim's sliding lid on `ps3`, whose other models draw the disc in through a
slot) says so from its model script, and the platform keeps its own:

```gdscript
func disc_loader() -> int:
	return MediaDimensions.LOADER_TRAY   # or LOADER_SLOT; -1 (the default) is the platform's
```

A lid then works as on every lid console: the OPEN button calls your `play_open()` /
`play_close()`, or, for a lid the hand moves (`has_eject_button()` false), your
`VRHinge` / `VRSlider` reports it with `host.request_tray_state(open)`. Save
`get_lid_angle_deg()` / `set_lid_angle_deg()` and answer `is_lid_open()` so a load
comes back with the lid where it was. The disc sits where the cartridge slot is put
(`configure_cartridge_slot`); a cartridge platform ignores the hook.

**A real cart model** is optional — with none, the cart is a procedural box sized
from `cart_size`. If you ship a GLB, two rules: the body runs **+Y from the
connector with the label on +Z**, and the swappable label face **must be named
`media_label`** or scraped art never lands on it.

**Scraped art is not yours to ship.** Box, wheel, label and manual art is the
player's own per-ROM data, living outside the game entirely under
`<roms>/<systemid>/media/`, fetched by the in-app scraper. What your platform
needs is to be **mapped**: `api.register_scraper_system(systemid, systemeid)`
against a screenscraper.fr system id. A platform with no mapping can never be
scraped, and the symptom is silent — the carts are simply blank, for ever.

### Cartridge shells, by game and region

The game gives its own cartridges the body and colour each game shipped in: a
Japanese N64 ROM gets the Japanese shell, the gold Zelda gets gold. A mod can do
the same for a system, with its own models:

```gdscript
func register(api: ModApi) -> void:
    api.register_cart_shell("n64", {
        "bodies": [
            {"id": "xenu.n64cart:usa", "label": "USA / PAL",
             "model": "res://mods/xenu.n64cart/usa.glb", "size": Vector3(0.116, 0.0754, 0.0186)},
            {"id": "xenu.n64cart:jpn", "label": "Japan",
             "model": "res://mods/xenu.n64cart/jpn.glb", "size": Vector3(0.116, 0.0754, 0.0186)},
        ],
        "tint": ["Shell_Front", "Shell_Back"],
        "palette": "res://mods/xenu.n64cart/shells.tres",
        "choose": _choose,
    })

static func _choose(info: Dictionary) -> Dictionary:
    var body := "xenu.n64cart:jpn" if info["market"] == "jp" else "xenu.n64cart:usa"
    return {"body": body, "preset": "xenu.n64cart:grey"}
```

- **`bodies`** are the shapes. The first is what a ROM gets when nothing chooses.
  `size` is the model's **true bounds** in metres: the fit is per axis, so a
  rounded number stretches the shell. A body's `id` is saved with a cartridge the
  player forced it on, so it is namespaced and permanent.
- **`choose`** is asked once per ROM and returns its body id and shell colour;
  leave either out, or return `{}`, for the default. It is handed
  `{systemid, rom_path, file, region, market}`: `region` is what the scraper
  wrote, `market` is `"us"`, `"eu"`, `"au"`, `"jp"` or `""` (for an N64 ROM the
  header is read when the scraper said nothing). Anything else, a header title
  say, read from `rom_path` yourself. **It must be a `static func`**: your entry
  object is not kept after `register()`. It may also return `"palette"`, the id
  of one of the **game's** palettes (`"n64"`, `"gb"`, `"gbc"`, `"gba"`, `"snes"`,
  `"nes"`): `preset` is then a colour from that palette, painted on the body this
  answer picked (a body the player forces wears your own palette). A branded
  Game Boy Color shell returns `{"body": ..., "palette": "gbc", "preset": "crystal"}`
  for Pokemon Crystal. An id the game has no palette for is logged and ignored.
- **`tint`** names the materials on your bodies that are shell plastic. Those, and
  only those, are what a colour is painted on: labels, contacts and screws keep
  their own. It is what makes your shells colourable at all. With it a held ROM row
  offers the colour mixer (and the metal flake switch); without it your models
  always wear their own materials and no colours are offered for them.
- **`palette`** is a `CartridgeShellPalette` resource: named colours, shown as
  swatches beside the mixer, and what `preset` names. It needs `tint`.
- **`mix`**: `false` leaves the color mixer out for your bodies, so the palette's
  colors are the only ones a player can pick. Use it for a shell that is only
  right in its own colors (a printed or two-shot shell that a flat color would
  ruin). It needs `palette`, and is `true` when left out. To offer no colors at
  all, leave `tint` out instead.
- **`uv_label`**: your label mesh is UV-mapped as the sticker itself (UV 0-1 is
  the art). Without it the art is laid over the mesh as a quad. Either way the
  mesh is called `Label`.
- **`kinds`**: the media kinds your bodies are for (see `extensions` above). Left
  out, the system's own medium wears them (a C64's 5.25-inch disk, not its tapes or
  cartridges). **A computer's cartridge shell passes
  `"kinds": ["cart"]`**, so its disks and tapes keep the game's 5.25-inch disk and
  cassette; `add_cart_bodies` rows take it too.

The model is in the game's cartridge frame: connector toward -Y, label on +Z.

With that the game does for your shells what it does for its own: fits each body
to its size, loads it before the cartridge spawns, puts the scraped label on it,
offers a **Body** row and your colours when a ROM row is held, and saves a body
or colour the player forced. A colour the player picks wins over the one
`choose` gave: a mixed colour first, then a swatch, then yours.

Two rules. It **replaces** the game's own shells for that system, all of them: a
mod for the N64 answers for every N64 cartridge. And **one mod holds a system**;
a second is told who has it on its page in the MODS tab and is not used. A
console seats a cartridge by the system's size, so bodies much larger than the
real cartridge will not sit in the slot. To add bodies alongside the system
default, use `add_cart_bodies` from the next section.

### Adding cartridge bodies alongside the system default

`add_cart_bodies` gives a system more bodies and keeps its default bodies. Use it
for a special edition, or for a new game that a publisher made for an old console
in a different shell. Several mods can add bodies to the same system. The
defaults are the game's shells, or the bodies of a mod that holds the system with
`register_cart_shell`.

```gdscript
func register(api: ModApi) -> void:
    api.add_cart_bodies("n64", {
        "bodies": [
            {"id": "you.cartmod:special", "label": "Special edition",
             "model": "res://mods/you.cartmod/special.glb", "size": Vector3(0.116, 0.0754, 0.0186)},
        ],
        "tint": ["Shell_Plastic"],
        "palette": "res://mods/you.cartmod/shells.tres",
        "choose": _claim,
    })

static func _claim(info: Dictionary) -> Dictionary:
    if "(Special Edition)" in info["file"]:
        return {"body": "you.cartmod:special", "preset": "you.cartmod:gold"}
    return {}
```

The row takes the same keys as `register_cart_shell`. Four of them work
differently here.

- **`bodies`** are your shapes. A ROM gets one only when your `choose` claims it
  or the player picks it. A ROM that nobody claims keeps its default body.
- **`choose`** returns one of your bodies for a ROM that came in it, and `{}` for
  every other ROM. The game ignores an answer that names another mod's body.
- **`palette`** colours only your bodies.
- **`tint`** names are looked up on every cartridge. Give your shell materials
  names that the default bodies do not use, or the game paints those too.

When a player holds a ROM row in the spawn menu, the Body row lists your bodies
after the defaults, each as a picture of the cartridge in it (or by name where
3D tiles are off). The colors offered always go with the body that is picked:
yours with your palette, without the mixer if you said `"mix": false`, and with
no color choices at all if you named no `tint`. Picking one shows your colours in place of the system's. The
player can put any ROM in your body this way, and their pick wins over every
claim. If the system has a single default body, the row also gets a Standard
button for it. The game saves the player's pick with the cartridge. If your mod
is removed later, the cartridge goes back to the body the game would choose.

### Toys-to-life figures

The game stands every amiibo, Skylander, Disney Infinity figure and Lego
Dimensions minifigure as a standee on its line's base. A mod gives one figure
its real model, by saying WHICH figure:

```gdscript
# Mario (Super Smash Bros.), by the id amiibo databases list (head + tail).
api.register_figure_model("amiibo", "0000000000000002", {
    "scene": "res://mods/you.figures/amiibo/mario.tscn",
})
# Spyro, every variant; and Dark Spyro, his variant 1, a model of its own.
api.register_figure_model("skylanders", "404", {"scene": "res://mods/you.figures/sky/spyro.tscn"})
api.register_figure_model("skylanders", "404/1", {"scene": "res://mods/you.figures/sky/dark_spyro.tscn"})
# Lego Dimensions and Infinity are matched by the dump's file name, standing on
# the game's own toy tag.
api.register_figure_model("legodimensions", "name:Batman", {
    "scene": "res://mods/you.figures/dims/batman.tscn",
    "on_base": true,
})
```

**The key is what the tag says the figure is, never a hash of the file.** A dump
holds its tag's serial number and the game's save (a Skylander's level and gold,
an amiibo's game data), so two copies of one character hash differently and a
copy's hash changes as it is played.

- **amiibo**: 16 hex digits, the figure's id (bytes 0x54-0x5B of the dump),
  which amiibo databases list as `head` then `tail`. Case, `0x` and separators
  are ignored. An amiibo **card** stays a card.
- **skylanders**: `"<character id>"` or `"<character id>/<variant id>"`, the
  little-endian words at 0x10 and 0x1C of the dump, decimal or `0x` hex. A
  variant's own model wins over its character's.
- **any line**: `"name:<file name>"`, the dump's name without its extension, any
  case. Infinity and Dimensions ids are encrypted on the tag, so these lines are
  matched by name for now. An id key wins over a name key.

The scene is **the whole figure, its base included**: origin at the middle of the
base's underside (that is where the tag is, and what a portal or touchpoint
reads), +Y up, front toward +Z, in metres. With `"on_base": true` it stands on
the game's base for that line instead, its origin on the base's top, and the
name stays printed round the base. The model is looks only: the figure's
collision is a box fitted to the model's meshes, and any physics body inside it
is switched off. One mod holds a key; a second is told who has it.

### Expansion units' shells, and the covers over their sockets

An expansion unit -- an e-Reader, a 32X, a network adapter -- is the game's, drawn
as a block. A mod gives it a real shell without changing what it is:

```gdscript
api.override_expansion_shell("gamecube_broadband_adapter", {
    "shell": "res://mods/xenu.gcbba/model/gc_bba_usa.glb",
    "size": Vector3(0.1093, 0.0486, 0.02215),     # the model's true bounds
    "jack": Transform3D(...),                     # a network adapter's RJ45, in the unit's frame
    "variants": {"jp": {"shell": "res://mods/xenu.gcbba/model/gc_bba_jpn.glb"}},
})
api.offer_variants("expansion:gamecube_broadband_adapter", markets)
```

The unit's frame is the shell centred on the middle of its bounds; it is seated by
its -Y face. `shell_offset` moves the shell off that middle (for a variant of
another depth), `connector`/`seat_yaw` place a unit that goes in a cartridge slot.
`jack` puts a network adapter's socket where the model's jack is: +Z out of the
mouth, +Y toward the plug's latch, the origin on the mouth's face. The socket then
draws nothing of its own. One mod holds a unit's shell.

**A unit the set is cabled to** (the CD-ROM² Interface Unit, the Super CD-ROM², the
AV Booster) has `dock_av`: its A/V OUT sockets, which carry the console docked in or
on it, and while they do the console's own outputs (its RF OUT) carry nothing.
The CD-ROM² and the AV Booster both have the three phonos below (a shell names their
mouths `VideoOutPort`, `AudioLOutPort`, `AudioROutPort`), so a booster is stereo; a mod's
Super CD-ROM² variant gives its DIN instead.

```gdscript
"dock_av": {
    "VideoOut":  {"connector": "composite_plug", "channel": "video"},
    "AudioLOut": {"connector": "composite_plug", "channel": "audio_l"},
    "AudioROut": {"connector": "composite_plug", "channel": "audio_r"},
}
# or one DIN: {"AvOut": {"connector": "pce_av_plug"}}
```

`connector` is `composite_plug` (one phono, `channel` `video`, `audio_l` or
`audio_r`; no `audio_r` means mono) or a multi-way socket (`pce_av_plug`). Each
socket goes where the shell has an empty named `<name>Port` (`VideoOutPort`,
`AvOutPort`, on the face of the jack's mouth), else at the spec's `at` (a `Vector3`
in the shell GLB's frame), else across the back of the box. It faces out of the
face of the unit's `size` box nearest that point (a DIN stands key up); add
`"drawn": false` to have the game draw the jack. Set it on
the row or per variant (`"variants": {"super": {"dock_av": {...}}}`).
**A card that goes in place of a cover** (a GameCube's Serial Port 1, a fat PS2's
EXPANSION BAY) is the console mod's business. Its model places the card's socket
in `configure_unit_socket(socket_id, socket)` and, if the shell has a cover there,
hides the shell's cover and calls

```gdscript
build_port_cover_slot(socket_id, socket, seat, size)
```

`seat` is the cover's middle in the model's frame with its +Y out of the console,
`size` its box. The game seeds a `PortCover` there on a fresh console (and on a
console from a room saved before the slot existed), in the console's
`model_variant`, and saves whether it is on. While it is on the socket takes no
card; while a card is in, the cover cannot go back. The cover is a plain block
until a mod dresses it: `api.dress(&"PortCover", socket_id, cb)`, and check
`cover.socket_id` in `cb`, which is called for every cover. It fits that socket and
no other. xenu.gamecube and xenu.ps2 are the worked examples.

**A unit on its own cord** stands free and joins its console by a plug
(`MOUNT_LEAD`): the Commodore 64's `c64_datasette` (plug `cbm_cassette`, the
12-way cassette edge; takes `tape`) and `c1541` (plug `cbm_serial`, the 6-pin
DIN; takes `floppy525`). Both are on the C64's card. Plugged in, the unit is the
console's, as a docked unit is: the machine boots the cartridge in its own port,
else the disk in the 1541, else the tape; a disk changed in a running 1541 goes
to the core through disk control. Pulled out, it is not. A shell for one reads
these empties (names in a row's fields, overridable by the shell):

| Empty | Unit | What it is |
|---|---|---|
| `CableAnchor` (`lead_anchor`) | both | where the cord leaves, along its -Z |
| `CassetteAnchor` (`media_anchor`) | Datasette | the seated cassette's origin and frame: side A +Z up, head edge -Y |
| `LidPivot` | Datasette | the door; opens `lid_open_deg` (35) about X, front edge up, spring-loaded like a disc lid |
| `DiskAnchor` (`media_anchor`) | 1541 | the seated disk's origin and frame; it slides in along the unit's -Z |
| `LeverPivot` (`lever_node`) | 1541 | turned `lever_closed_deg` (-90) about `lever_axis` (+Z) behind a disk |
| `DoorPivot` (`lever_node`) | Disk II | turned 90 about +X and moved 10.8 mm out behind a disk. A shell that draws its door shut sets `lever_drawn_shut` |
| `ActivityLED` (`led_node`) | 1541 | lit by the core's drive LED |

The Commodore 128's are the same kind: `c128_1571` (its lamp `DriveLED`, the cord from
`Serial1Anchor`, the lever as the 1541's), `c128_1581` (takes the 3.5-inch disk `floppy`;
no lever, an `EjectButton` mesh under `EjectPivot` is its press; `DriveLED`, the cord from
`SerialAnchor`), `c128_1541` and `c128_datasette` (the 64's), all on the C128's card. With
no shell each wears a built body with these empties and the GLB's other names
(`PowerLED`, `PowerSwitchPivot`, `PowerInletAnchor` ...).

**The Commodore 1351 mouse** (`C1351Mouse`, spawn id `c1351_mouse`, on the C64's and the
C128's cards) is a two-button `RetroMouse` for the DE-9 CONTROL PORT. Dress it as
xenu.snesmouse dresses the SNES mouse: `api.dress(&"C1351Mouse", key, cb)` (or
`on_node_added`), replace `MouseVisual/Model` with your shell (its feet on y 0, the cord
leaving along -Z), move `MouseVisual/CableAttachPoint` to the shell's `CordExit`, set
`plug_mesh_path` (with none, the mouse builds its own DE-9 female plug, the
RetroXR-models `mouse-1351-plug` sizes: the D 6 mm out, the 24 mm hood) and size
`CollisionShape3D`; meshes named `LeftButton` and `RightButton`
anywhere under `MouseVisual` sink when pressed. Plugged in, the machine tells VICE a 1351 is
in that port (`vice_joyport_type` 3, `vice_joyport`).

**The Nintendo 64 Mouse** (`N64Mouse`, spawn id `n64_mouse`, on the N64's card) is dressed the same way
(`api.dress(&"N64Mouse", key, cb)`; the same nodes and names). With no `plug_mesh_path` its plug is the plain
one every N64 pad here wears; a mod that puts an N64 plug's model on it turns it half round about Z, as on a pad.

`lead_length`, `lead_color`, `lead_plug_model` (a GLB on the plug, with `lead_plug_transform`
in the plug's frame: in along +Z, cord out along -Z, key +Y; a `CordExit` empty
in it is where the cord leaves) and the names above are shell fields of
`override_expansion_shell`. The disk drives' serial cable and the A1000 keyboard's
coiled cord come off at BOTH ends: the unit's own sockets are its shell's empties
named by the row's `lead_sockets` (`Serial1Anchor` and `Serial2Anchor`, the 1581's
`SerialAnchor` and `InterfaceAnchor`, the keyboard's `KeyboardJackAnchor`; +Z the
way the plug goes in, the mouth on the empty), also a shell field with
`lead_socket_roll_deg`, and `lead_plug_model` is worn at both ends. The console grows one `UnitLeadPort` per connector
(`CbmCassetteLeadSocket`, `CbmSerialLeadSocket`), across its back by default; a
console model puts them on its own anchors, whose +Z is the way the plug goes in:

```gdscript
func configure_lead_socket(connector: String, socket: Node3D, index := 0, count := 1) -> void:
	match connector:
		"cbm_cassette": place_lead_socket_at(socket, $Shell.find_child("CassetteAnchor"))
		"cbm_serial": place_lead_socket_at(socket, $Shell.find_child("SerialAnchor"))
		_: super(connector, socket, index, count)
```

The unit's save entry keeps its plug: where it lies, or the socket it is in.

**A unit the console has built in.** Any console can have units built in. If your
console has a unit on its board that the original takes in a socket, return the unit's
id from your model. This works for any unit that plugs into a socket on that console.
For example, an N64 clone with the Expansion Pak's memory on its board returns this.

```gdscript
func builtin_expansions() -> Array[String]:
    return ["expansion_pak"]
```

The console then has no socket for that unit, and the core is told the unit is there.
A fresh console gets nothing in that socket and no cover over it. On an N64 that means
no Jumper Pak and no bay lid. The game ignores an id that is not a unit with a socket
on your console's system and logs a warning. When a room saved
with an older version of your model loads, a unit of the built-in kind in that socket
is removed when nothing can be in it (a pak). Any other unit there, and a lid or cover
over that socket, is set down beside the console. In a netplay session every player
needs the same version of your model: a peer whose console lists different built-in
units is refused, because its core would be told different hardware.

## Rooms, props, cabinets and controllers

```gdscript
api.register_room({"id": "xenu.mod:attic", "path": "res://mods/xenu.mod/attic.tscn",
    "menu_title": "The Attic", "has_slots": true,
    "thumbnail": "res://mods/xenu.mod/attic_card.png"})
api.register_object("xenu.mod:crate", "res://mods/xenu.mod/crate.tscn",
    {"label": "Crate"})
api.register_object("xenu.mod:lamp", "res://mods/xenu.mod/lamp.tscn",
    {"label": "Floor Lamp", "tab": "furniture"})
api.register_tv_shell("xenu.mod:portable", "res://mods/xenu.mod/portable.tscn",
    "Portable TV")
api.add_peripherals("nes", [{"label": "My Pad", "spawn": "retro_controller"}])
```

A **room**'s own `.tscn` must set its `XRInit.scene_id` to the same namespaced id.
`has_slots` should be true for a room the player furnishes and false for one whose
contents you authored, or a save slot will restore spawned objects into a room
that already has its own.

A **room layout** is a room already furnished: it stands in that room's list on the
SCENE tab under Clean Room, read-only, and whoever loads it gets a save of their own
the first time the game saves. Furnish the room in the game, save it, then make the
file from your save and register it:

```bash
python Tools/make_room_layout.py bedroom "My Den" RetroXR/mods/xenu.mod/den --keep-mod-objects
```

```gdscript
api.register_room_layout({"id": "xenu.mod:den", "room": "bedroom", "name": "The Den",
    "path": "res://mods/xenu.mod/den/layout.json",
    "thumbnail": "res://mods/xenu.mod/den/card.png"})
```

`room` is `arcade`, `bedroom`, `chicago`, `passthrough` or a mod's room that keeps
slots (register that room first). The tool leaves out what other players would not
have: files from your library always, consoles unless `--keep-systems`, and things
that come from a mod unless `--keep-mod-objects` (list those mods in your
`dependencies`; without one, its things are simply missing from the room). Posters'
pictures are copied beside the layout, and the furniture and rugs are locked in place
(a player unlocks a piece from its menu; `--leave-unlocked` keeps your save's own
locks). An older RetroXR has no
`register_room_layout`: call it behind `api.has_method(&"register_room_layout")`.

A **room option** is a row on the SCENE tab's Room Options page: something the player can
change about the room, kept in their save, and the same for everybody in a session (the
host picks). A room with no option has no such page. Add them to your own room (register it
first) or to one of the game's:

```gdscript
if api.has_method(&"register_room_options"):
    api.register_room_finish("xenu.mod:roses", {"label": "Rose Wallpaper", "for": ["wall"],
        "texture": "res://mods/xenu.mod/roses.png", "meters": 0.6})
    api.register_room_options("xenu.mod:attic", [
        {"id": "xenu.mod:north", "type": "surface", "of": "wall", "label": "Window Wall",
            "group": "Walls", "meshes": ["Room/NorthWall"]},
        {"id": "xenu.mod:lamp", "type": "switch", "label": "Lava Lamp", "nodes": ["LavaLamp"]},
        {"id": "xenu.mod:weather", "type": "choice", "label": "Weather",
            "choices": [["Clear", "clear"], ["Rain", "rain"]]},
    ])
```

- **surface**: `meshes` are MeshInstance3Ds by path from the room's root, and `of` is `wall`,
  `floor` or `ceiling`. The player picks from every finish for that kind: the game's, every
  mod's, and pictures in their own `textures` folder. It works on Godot's own materials and
  on the game's room shader. If the finish runs backward or upside down on a mesh in the
  room shader, turn it with `sense`, such as `Vector2(-1, -1)`.
- **switch**: `nodes` are hidden and stopped while it is off. `default` is `true`.
- **choice**: at least two `[label, value]` pairs, each value a number, a string or a bool.
  `default` is the first.

`group` is the heading a row stands under and `hint` a line of help; both are optional. A
**finish** is a paint (`color`) or a `texture` with the `meters` one tile of it covers, and
may have `normal`, `roughness_tex`, `ao`, `roughness` and `swatch`, a small square picture for the
list. `glow: true` says the texture's alpha is fluorescent dye, 0 for none, which shines under the
Starlight Arcade's blacklights (import such a picture with Fix Alpha Border off). Finishes are
offered in every room.

To act on an option yourself, put a node of the room in the group `room_option_listener`:

```gdscript
func _ready() -> void:
    add_to_group(&"room_option_listener")
    const OPTIONS := "res://Scripts/Objects/room/room_options.gd"
    if ResourceLoader.exists(OPTIONS):    # an older RetroXR has none
        load(OPTIONS).tell(self)    # what was picked before this node was here

func set_room_option(id: String, value: Variant, _finish: Dictionary) -> void:
    if id == "xenu.mod:weather":
        $Rain.emitting = value == "rain"
```

It is told of every option in the room, so look at the id. **Option and finish ids are kept
in the player's saves: never rename one.** While your mod is off, what was picked is kept and
the room shows its own.

`thumbnail` is optional: a 16:9 picture for the room's card (640 x 360 is the
size a saved slot's own picture is drawn at). Once the player saves a slot in the
room, that slot's picture is shown instead. Without one, the card uses the pack's
own `thumbnail.png` (the one on its mod.io page). A path that does not exist is
ignored with a log line, and the pack's picture is used in its place.

The room gets a card in the SCENE tab after the shipped rooms: one with slots
opens its slot grid, one without switches straight to it. A mod mounted while the
game runs gets its card the next time the tab is opened. Its slots live in
`user://scenes/<room id, URI-encoded>/` (`xenu.mod%3Aattic`), since Windows
refuses a `:` in a folder name — **the room id is permanent once anyone has saved
in it**, like a prop's type.

A room's **wall switch** is the game's own `LightSwitch` (the bedroom's two-gang
plate is `res://Scenes/Objects/room/switch_plate_2gang.res` and
`switch_toggle.res`). Set `target = GROUP` and `group = &"xenu_mod_lamps"`, and a
throw calls `set_lit(on)` on every node in that group that has the method. It is
saved with the slot and replicated over netplay by its node path, like the
shipped switches, so keep the path stable.

A **prop**'s type string is written into save files — permanent once anyone has
used it. Renaming it orphans every copy in every slot.

A prop registered with a `label` is offered on the SPAWN menu, after the game's own
rows on its tab, sorted by label (`SpawnCatalog.tab_rows()`). `tab` picks the tab:
`"furniture"`, `"electronics"` or `"objects"` (the catch-all, and the default). Any
other value fails the registration, with the reason in the mod's log. Without
one it is only on a console's card, when it is a pad, gun or lead for that console
or a row you add with `add_peripherals`.

A prop on the `"furniture"` tab is a **furnishing**: the player's saved furnishings (the
Furnishings button on a room's card) hold it, and applying a layout takes it away or brings it.
Anything else counts as gear, which a layout leaves alone.

A prop that **does something when used** -- a figure that animates, a toy that
squeaks -- does it from `XRToolsPickable`'s `action()` (or its `action_pressed` /
`action_released` signals): in VR that is the **trigger** on the controller holding
it, and on a desktop **Shift + left-click while it is held** makes the same calls. A
plain click drops it and a left-click picks it up, as for anything.

```gdscript
extends XRToolsPickable

func _ready() -> void:
    super()
    action_pressed.connect(func(_p): $AnimationPlayer.play(&"Wave"))
```

A prop can **snap onto** another: give the host an `XRToolsSnapZone`
(`res://addons/godot-xr-tools/objects/snap_zone.tscn`) and the prop a group its
`snap_require` names, and a prop released over it is held there and moves with
it. A save records which zone holds each prop -- the host and the zone's path
inside it, or the zone's own path for one that is part of a room -- and a load
puts it back in that zone, so a stack of props comes back a stack.

The game's own objects work the same way in **your** zones: a console in your
stand, a pad on your rack. A zone counts as yours when it is inside a prop you
registered, or when it is in the `mod_zone` group -- put it there for a zone your
hook hangs on one of the game's objects, or one authored in your room. The
game's own sockets are not yours, and what sits in them saves as it always did.
A zone's `snap_filter` (`func(obj) -> bool`) narrows what it takes, e.g.
`func(o): return o is RetroSystem and o.systemid == "wii"`.

The zone's **path is part of the save**: rename or move it and what it held comes
back loose where it was left. So does anything whose host's mod is gone. Live
netplay does not yet send a snap as it happens; a player joining later gets it
from the room's snapshot.

A **cabinet** extends `RetroTVShell`: geometry plus `Marker3D` seats, while every
functional part stays on the television. Two optional overrides, both defaulting
to doing nothing:

- `screen_shader()` — **null means the stock CRT**, which is what you want unless
  your set genuinely looks different. A shader of your own should be `cull_back`,
  as the stock ones are: drawn double-sided, the far half of a curved tube shows
  through the near half to anyone standing at the side.
- `on_buttons_built(buttons)` — the bezel buttons, so you can adorn them or hang
  your own sounds off them. The stock sets have no button audio at all, so this is
  adding rather than overriding.

A cabinet can seed the stock CRT shader from its `_ready()` using
`(get_parent() as RetroTV).set_crt_defaults({"crt_mask_mode": 2})`.
A monochrome monitor sets `crt_phosphor`: 1 green, 2 amber, 3 white (a build without it draws color).
Only known CRT keys are merged; saved picture values and player edits take
priority, even when restored before the cabinet enters the tree. Use this instead
of `set_crt_params()` for defaults so loading a room cannot reset its picture.
Registered cabinets appear in **SPAWN > TVs** under their registration label.

A cabinet that puts its own tube on the set (`screen_mesh().mesh`, recentred on
the `ScreenSeat`) gets the picture on that mesh's FRONT faces only. Leave it
wound facing out of the cabinet, the way an exporter writes it; wound the other
way it is not drawn at all.

A cabinet that **builds the set's body out of several convex pieces** (to follow
a bowed front rather than fill the air in front of it with a box) must keep every
piece either **standing on the base or more than 20 mm above it**. Jolt pools the
contacts of all the pieces touching the table into one set of four points, and it
ranks a piece hovering a few millimetres up as highly as one touching. Hovering
pieces take the points, and the set sinks until they reach the table. Jolt then
leaves it there, since it does not push out an overlap under 20 mm. The Panasonic
CT-20D10B (`xenu.panasonic` 1.0.5) sat 15-19 mm into every table this way. A piece
stacked on another can stand on the base by adding a copy of its bottom edge at
base height, which changes nothing outside if the piece below already covers that
footprint. Laid on its side or face the same thing happens along other edges, so
also set `max_contacts_reported` to at least 1 on the set, once the pieces are in:
Jolt pools the points only for a body that reports none. The set's resize reads
every enabled `CollisionShape3D` directly under it, so its base stays put whatever
the pieces are.

A handheld built of several pieces gets that setting from the game. It can still sink
if its pieces are rounded: their facets are too small to hold it. Put flat supports
inside them (`mods/tools/rest_boxes.py` in RetroXR-models makes them) and lay it on all
six sides with `mods/probes/handheld_rest_probe`.

#### A cabinet's inputs

A set has exactly the inputs its cabinet declares, and the game builds their sockets.
Nothing is hidden. Override `input_layout()` in the shell's script and return one
entry per input:

```gdscript
func input_layout() -> Array:
	return [
		{"kind": "composite", "at": _seat("RearAv")},
		{"kind": "composite", "at": _seat("FrontAv")},
		{"kind": "hdmi", "at": _seat("Hdmi1")},
		{"kind": "hdmi", "at": _seat("Hdmi2")},
		{"kind": "rf", "at": _seat("Antenna")},
	]
```

- `kind` is one of `composite`, `rf`, `vga`, `hdmi`, `svideo`, `component`, `scart`,
  `dvi`, `displayport`, `dterminal` (Japan's D-Terminal), `jp21` (Japan's RGB21),
  `rgb_de9` (the Amiga 1080's DE-9 RGB INPUT) or `rgb_din6` (a 1084's 6-pin DIN LIN.
  RGB): the last two take only their own Amiga RGB leads. `rf`
  takes `"with": ["iec", "twinlead"]` for a Belling-Lee socket and VHF screw terminals
  beside its F-type.
  The second entry of a kind is that kind's input 2 ("HDMI 2"), and so on.
- `at` is the pose of the group's **first** jack along the panel, as that jack is
  seated: its +Z out of the cabinet, standing where a plug's face stops. For a phono
  jack that is 10 mm out from the panel, and for HDMI, S-Video and SCART it is their
  mouth. The other jacks of the group step off it by `step` (default 18 mm along its
  -X). For a model with a marker per socket, give `poses`, every jack's own pose in
  panel order. Panel order is VIDEO L R; for S-Video it is S-VIDEO L R; for
  component it is Y Pb Pr L R.
- The sockets keep the names they always had (`CompositePort`, `AudioLIn2`,
  `RfPort`, `HdmiPort`, a second HDMI `HdmiPort2`), so a script can find one with
  `get_node()` once the set is ready.
- The legends print round them unless `print_legends = false`.

A shell without `input_layout()` gets one derived from its older fields:
`av_inputs` composite groups off `PortSeat`, the aerial where `has_aerial` says, and
VGA, HDMI, S-Video, component or SCART where it carries `VgaPortSeat`, `HdmiPortSeat`,
`SvideoSeat`, `ComponentSeat` or `ScartSeat`. `xenu.panasonic` 1.1.0 is a worked
example: it declares its rear and front composite rows and the aerial, each jack on
its model's own socket marker, and keeps seating them by name only on an older
RetroXR, which never asks.

#### Dressing the Commodore monitors

The Amiga 1080 (`cbm_1080`) and the Commodore 1084S (`cbm_1084s`) are shipped cabinets
whose script (`Cbm1080Shell`, `Cbm1084sShell`, both `CommodoreMonitorShell`) works the
same whether it draws its primitive stand-in or wears a model. A mod gives one its
model **in place**, keeping the id, its spawn row and every save that names it:

```gdscript
extends RetroMod

func register(api: ModApi) -> void:
    api.override_tv_shell("cbm_1084s", "res://mods/xenu.c1084s/c1084s.tscn")
```

The scene's root is a `Node3D` with the game's script and its `model_levels` set to
your GLBs, nearest first (LOD0, LOD1, LOD2; shown by distance):

```
[ext_resource type="Script" path="res://Scripts/Objects/tv/cbm_1084s_shell.gd" id="1"]
[node name="Commodore1084S" type="Node3D"]
script = ExtResource("1")
model_levels = PackedStringArray("res://mods/xenu.c1084s/model/c1084s.glb", ...)
body_size = Vector3(0.35, 0.306, 0.387)
show_button_row = false
has_aerial = false
print_legends = false
```

Only shipped cabinets can be overridden, one mod at a time; a second mod is refused,
and switching the mod off puts the stand-in back. Every GLB is in glTF's metres, its
origin on the table under the middle of the width, the screen toward +Z, and must carry
these nodes by name (the RetroXR-models exports do):

- `Body`, and `Screen`: the tube's glass, which becomes the set's picture surface
  (recentred on `ScreenSeat`, wound facing out).
- `ScreenSeat`: the middle of the glass, its +Z out of it (the 1084S's leans back 3°).
- The jack anchors, each the middle of a socket's mouth, +Z out of the panel. 1080:
  `VideoAnchor`, `AudioAnchor`, `ChromaAnchor`, `RGBIAnchor` (the DE-9), `ACAnchor`
  (the C14), `PhonesAnchor`. 1084S: `CvbsAnchor`, `AudioLAnchor`, `AudioRAnchor`,
  `ChromaAnchor`, `AnalogRGBAnchor` (the 6-pin DIN), `TtlRGBAnchor`, `ScartAnchor`,
  `PhonesAnchor`, `CordExit` (where the mains cord leaves).
- The moving parts as `<Name>Pivot` nodes holding the part: `ControlDoorPivot`,
  `PowerButtonPivot` (and `PowerLamp`, lit while the set is on), the knobs
  (1080: `KnobHPositionPivot` ... `KnobVolumePivot`; 1084S: `KnobHuePivot` ...
  `KnobVolumePivot`), and the slides (1080: `VideoModePivot`, `RGBModePivot`; 1084S:
  `SignalSwitchPivot`, `LcaSwitchPivot`).

The plugs seat on those anchors exactly; a jack the model draws is not drawn again.
A missing anchor leaves its socket unplaced, with a warning in the log naming it.
`ChromaAnchor` is a live socket since 2026-12-16: the CHROMA jack of the LUMA/CHROMA
input, whose LUMA is the same phono as composite's (`CvbsAnchor` / `VideoAnchor`) and
whose switch is the 1084S's `LcaSwitchPivot` (at LCA) or the 1080's `VideoModePivot`
(at SEP.).

#### A TV/VCR or TV/DVD combination

A cabinet can have the VCR, the DVD player or both **built in**. Add a `Marker3D`
named `VcrSeat` and/or `DvdSeat` to the shell scene. Nothing else needs a script.

- The marker is where the deck's body goes: the centre of the stock deck's box,
  with its tape slot or disc tray 125 mm along +Z and its buttons on top. Put it
  where that box would sit inside your cabinet, its front flush with yours.
- The deck takes the composite input after your phono row: VCR first, then DVD.
  `av_inputs = 1` with both decks gives COMPOSITE 1, VCR, DVD. SOURCE shows the
  deck's name, and the back panel prints no sockets for a deck's input. Phono rows
  and decks share four inputs; a deck with none left is not built, and the log
  says so.
- The deck's grey box is hidden, because your cabinet is its housing. Its slot,
  buttons and the VCR's clock stay. Set `deck_housing = true` while laying out, to
  see where the boxes land.
- The stock decks keep their buttons on **top**, which is buried inside a
  cabinet. Add `VcrControls` / `DvdControls` to carry the panel out. The marker is
  the centre of the deck's top face, and its +Y is the way the caps face. Turned
  `R_x(+90)` (`.tscn` rows `1,0,0, 0,0,-1, 0,1,0`), it stands the panel up on
  the front, with the row nearest the deck's front edge lowest.
- The deck is part of the set. It cannot be picked up, carries no lead, is saved
  with the set and follows it over netplay. What is in its slot or tray is saved
  too. The remote and the options menu reach it by pointing at it, as they would
  a loose deck.

`res://Tests/fixtures/combo_tv_shell.tscn` is a complete example with both decks
and both control panels.

#### The remote-control window

Name a `Marker3D` (or a GLB empty) `IrReceiver` at the middle of your cabinet's
IR window, its +Z pointing out of the cabinet. The TV remote then aims at that
point: the 20° cone is measured to it, and the sight line that furniture and walls
can block runs to it. A remote behind the window's face does not reach the set.
Without the marker the remote aims at the set's middle from every side.

#### A headphone jack

A cabinet gets a working 3.5 mm headphone jack from a `PhonesSeat` marker (or a
`phones_seat()` override returning a `Transform3D`). The marker's +Z points out of
the cabinet, and its origin stands 2 mm proud of the face, where a seated plug
stops. A lead from it to a pair of powered speakers cuts the set's own speakers,
sends every machine on the set there in stereo whatever AUDIO OUTPUT says, and
makes the speakers' knob a second volume after the set's. A cabinet that moulds
its own jack hides the socket's collar: `_tv.panel().phones().get_node("TrsJack")`.

A machine's jack comes from its model: override `headphone_jack()` to return
`{"position": Vector3, "normal": Vector3}` in the model's own frame (the face's
point at the jack's mouth and its outward normal), or `{}` for none. The game puts
a `PhonesOut` TRS socket there on any machine with no phono sockets. While a lead
from it reaches a sink, that sink plays the sound and the machine's own speaker is
silent. A handheld stand-in can use `edge_jack(x_fraction, edge)`.

A machine whose sound leaves by an accessory socket instead, the Game Boy Advance
SP's EXT.2, answers `ext2_socket()` in the same form. The game builds an `Ext2Port`
there (connector `ext2_plug`), and the SP Headphone Adapter (`sp_phones_adapter`,
`PhonesAdapter`) plugs in: its jack end's `AdapterJack` speaks for the machine
while the adapter is seated. A mod dressing the adapter finds the plug at `PlugA0`
(nose on +Z, cord out of -Z) and the jack barrel at `PlugB0` (mouth on +Z at its
origin, the socket 2 mm proud).

A **controller** is a scene rooted at `RetroController`, and a **light gun** one
rooted at `LightGun`. Persistence already records its scene path and falls back
to the generic pad if your mod is gone; nothing extra is needed. What it plugs
into is below.

#### A pad on a lead (the DualShock 3)

A pad whose cord is a separate lead (a DualShock 3, a Move navigation controller,
a DualShock 4) has a **socket** instead of a cord. Set three exports on the pad's
root (`RetroController`, so `AnimatedController` too):

| export | what it does |
|---|---|
| `lead_socket` | the socket's connector: `"usb_mini_b"`, `"usb_micro_b"` or `"usb_c"`. Set, the pad grows no cord |
| `lead_socket_anchor` | the node, anywhere under the pad, the game builds that socket on (default `"LeadSocket"`): its origin at the socket's mouth, its +Z out of the shell, its +Y the connector's key (wide) side. A pad whose scene already has a `Port` of that connector uses it instead |
| `pairable` | pairs with the console, as a DualShock 3 does (below) |

```
[node name="DualShock3" type="RigidBody3D"]
script = ExtResource("ds3_pad.gd")    ; extends AnimatedController
systemid = "ps3"
connector = "usb_a"                   ; what the lead's far end fits: the card lists the pad on a USB-A console
lead_socket = "usb_mini_b"
pairable = true

[node name="LeadSocket" type="Marker3D" parent="Model"]
transform = Transform3D(-1, 0, 0, 0, 1, 0, 0, 0, -1, 0, 0.004, -0.032)   ; mouth on the top edge, facing out
```

The game's USB leads (USB-A to Mini-B, Micro-B, USB-C) carry the pad. With the lead's
USB-A end in a console controller socket that takes `usb_a` (a model whose
`get_controller_connector()` returns `"usb_a"`) and its other end in the pad, the pad is
that socket's pad, exactly as if its own plug were there: its player, its input, rumble.
Either end pulled lets it go; the order the two ends go in does not matter. A save
keeps the lead's two ends, and the pad comes back on the lead.

**Pairing.** A `pairable` pad pulled from a console that is ON (either end of the lead)
stays on that port over the air, as a DualShock 3 does once it has been on the console's
cable. It keeps the port until the console powers off or another pad is wired into that
socket. Plugged back in, it is on the lead again. A save keeps the paired port, and a
load pairs it again only to a console that is on (a loaded room's consoles are off, so
a pairing does not outlive the session).

### Doors that open

A room or a prop gets a door that opens with one node: a `Node3D` carrying
`res://Scripts/Objects/room/vr_door.gd` (`VRDoor`), at the bottom middle of the doorway,
its +Y up, X across the opening and Z through it. Set `hinge_side` (`POSITIVE_X` or
`NEGATIVE_X`) and `swing` (`TOWARD_POSITIVE_Z` or `TOWARD_NEGATIVE_Z`), and give it its
looks one of three ways:

- **A door model that is one mesh**, as most are (the jamb, the leaf and the knob as
  surfaces of it), as a child: name the leaf's and the knob's surfaces (or materials) in
  `leaf_surfaces` and `knob_surfaces`. The game takes them out at run time and sizes the
  door from the leaf. A name the mesh does not have is logged with the names it does.
- **Children named `Leaf` and `Knob`**, placed with the door shut, sized by `width`,
  `height` and `thickness`.
- **Nothing**: a plain leaf and a brass knob from those same numbers.

```
[node name="CellarDoor" type="Node3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 2, 0, -3)
script = ExtResource("vr_door")      ; res://Scripts/Objects/room/vr_door.gd
hinge_side = 1                        ; NEGATIVE_X
open_deg = 95.0
leaf_surfaces = PackedStringArray("DoorLeaf")
knob_surfaces = PackedStringArray("Brass")

[node name="Model" parent="CellarDoor" instance=ExtResource("cellar_door_glb")]
```

For an exit door, set `opener = 1` (`PUSH_BAR`): a crash bar across the face the door
swings away from (`bar_height`, `bar_length`, `bar_standoff`, or `bar_surfaces` /
a `Bar` mesh child). Pushing it 60% of the way in lets the latch go, and the same push
walks the door open. A fingertip pushes it too. `self_closing = true` gives the door an
overhead closer (`closer_speed_deg`, 12 by default): left alone, it eases shut and
latches.

A shop's front door has no latch: set `latching = false` too, and it is pushed open from
inside, by its bar (`opener = 1`, with a small `bar_travel`) or by the leaf itself
(`opener = 2`, `NONE`), and its closer brings it home without latching.

If your door's model loads after the room (a GLB picked at run time), build the VRDoor
with no model and hand it the meshes when they arrive: `door.dress_leaf(leaf_node)` and
`door.dress_opener(bar_mesh)`, each placed as it stands with the door shut.

A knob door is latched until its knob is turned (with the wrist, either way), and the
same pull then swings it. A press on the knob from the desktop or a laser opens or shuts it. It
latches again when it is let go near shut. In a ROOM it is saved in the slot and shared
in a session with nothing more to do. In a spawned PROP it is saved and shared as any
hinge and knob in the prop are. Keep the node's name and path once players have
saves: the save finds the door by its path. `docs/dev/doors.md` has the details.

A door that slides (a balcony door, a pocket door) is `res://Scripts/Objects/room/vr_sliding_door.gd`
(`VRSlidingDoor`): one node at the middle of the leaf where it stands shut, with `slide_axis`
(the way it opens), `travel` (how far, in meters) and `leaf_size`. Give it a child named
`Leaf` holding the leaf's meshes, or nothing for a plain slab. A hand takes it by its
handle (`handle_offset`) and runs it along its track; a press from the desktop or a laser
slides it all the way open or shut. It emits `moved(fraction)`, and in a room it is saved
and shared like a hinged door. An older game has no such script: check
`ResourceLoader.exists` before you load it, and leave the leaf shut (or slide it yourself)
when it is missing.

### Buttons a fingertip presses

Every button on a pad, handheld, VMU, Nunchuk or light gun can be pressed with a
fingertip as well as from the hand holding it (Options > "Press Controller
Buttons by Touch", on by default). The game finds the caps itself wherever it
already animates them, so a pad that fills `_buttons` / `_dpad` in
`_cache_meshes()`, a gun that fills `_anim_btns`, and a handheld shell that keeps
the detailed-shell rows (`_presses` as `[node, rest, bit, …]` pressing along -Z,
`_dpad` + `_dpad_rest` turned about -X for UP and +Y for RIGHT, shoulder rows in
`_hinges` or `_swings`, in a frame with +Z out of the face) need nothing more.

A control you move yourself, outside those lists, is invisible to it. Return it
from `func _extra_poke_targets() -> Array[Dictionary]` (pads, guns and handhelds
all have the hook; it needs no `super()`, so it is safe in a pack that still loads
in older builds, which never call it). Each target is a plain dictionary, every
vector in the control's PARENT frame:

```gdscript
{"node": cap, "rest": cap.transform, "dir": Vector3(0, 0, -1), "bit": ControllerBindings.JOYPAD_L}
{"node": home, "rest": home.transform, "dir": into, "depth": 0.0004}   # no input: it only goes in
{"node": cross, "rest": rest, "dir": into, "rocker": true, "pivot": rest.origin,
    "up": into.cross(turn_for_up), "right": into.cross(turn_for_right)}
```

`dir` is the way the cap goes INTO the shell. For a cross, the arm a turn sinks is
`dir × turn`, so pass the axis your own animation turns it about for UP and for
RIGHT (sign included) and the arms come out right. A handheld whose controls fit
none of the conventions above can override `_poke_targets()` whole instead (the
3DS packs do). `Tests/control_poke_tests.tscn -- --only=none
--extra=key|handheld|res://mods/<id>/<scene>.tscn` runs the game's checks on a
staged shell, including the one that drives your animation with each d-pad bit
and pokes the arm it sank.

### Hands on a controller

With Options > "Hands on Game Controllers" on, a held controller has a hand drawn on
it: wrist against the shell, a finger on each control, moving as the controls move. **A
pack needs nothing for this.** The game works the hold out from your shell and your
controls the first time the thing is held, and keeps the answer. It reads the same lists
a fingertip press does (above), plus `_trigger_pivot`, `_stick` / `_stick_rest`, `_knob` /
`_knob_rest` and any `VRButton`, and a finger follows the node itself, so whatever moves
the cap moves the finger.

It does need to know where the hand is: `HandLeft` and `HandRight` nodes in your scene (as
the shipped controllers have; they are also where a real hand grips it), or a `GrabPoint`
together with the function below. How the thing is held is guessed from its shape. To say
otherwise, answer:

```gdscript
func _hand_grip() -> Dictionary:
    return {"style": "grip", "home": "ButtonA"}
```

Every key is optional, and an older game never calls it.

| key | what it says |
|---|---|
| `style` | `"pad"` two hands, thumbs on top; `"remote"` along the palm; `"grip"` a fist round it; `"mouse"` palm down on it; `"palm"` flat on top (drums); `"shaft"` the right fist round a joystick's stick |
| `home` | the node name of the control the thumb rests on, or `[left hand's, right hand's]` |
| `controls` | controls the game cannot find itself: `[{"node": cap, "rest": cap.transform, "dir": Vector3.DOWN, "kind": "cap"}]`, `kind` one of `cap`, `rocker`, `stick`, `trigger`; `dir` is the way it goes in, in the control's PARENT frame |
| `skip` | `true` keeps your scene's own `HandLeft` / `HandRight` as you posed them |

To look at it: `DevTools/models/device_hand_probe.tscn -- --mods --only=<id> --fresh
--out=<folder>` writes a sheet of your controller from five sides, at rest and in use.

### Keys a console has

A console or computer model with keys of its own (a C64's case, the Odyssey 2's
membrane) gets told every key its core is sent, whatever sent it: the player's
real keyboard bound from the machine's menu, a RetroKeyboard in its port, a key
your model presses itself, a menu's tapped keys. Override the hook and move the
matching key; it only animates (the key is already on its way to the core):

```gdscript
func builtin_keyboard() -> bool:   # offers Controllers > Physical Keyboard in a headset
	return true

func on_core_key(retrok: int, down: bool) -> void:   # libretro RETROK_* code
	var key := _keys_by_code.get(retrok) as Node3D   # your own map, e.g. VICE's positions
	if key != null:
		key.position.y = _rest_y[retrok] - (0.002 if down else 0.0)
```

To press a key from your model (a key the player pokes in VR), call the host's
`_core_key(retrok, down)`, as `xenu.odyssey2` does; it goes through netplay, and
your `on_core_key` hears it too, so animate there, in one place. Never call
`_core_key` from inside `on_core_key` (it would reach the core twice; the host
does not call the hook again, so it cannot loop). Only state changes arrive, and
every press gets its release (unbind, power off, focus loss, despawn). A
SystemInfo `computer` system offers the keyboard row whatever `builtin_keyboard`
says; a model that has keys forces lockstep netplay. In netplay the hook fires on
the machine of the peer who typed, not on the others.

### Rows in the machine's menu

A console or handheld model can put rows of its own in the machine's menu for a
control the menu has never heard of, such as a contrast wheel or a backlight
switch, or give itself a whole tab of them. Return them from
`func menu_rows() -> Array` and take changes in
`func set_menu_row(id: String, value: Variant) -> void`. Both are plain overrides
on `RetroSystemModel`, so don't call `super()`. A pack that still loads in older
builds, which never call them, stays safe.

```gdscript
func menu_rows() -> Array:
	return [{"id": "contrast", "label": "Contrast", "value": _contrast_knob.value}]

func set_menu_row(id: String, value: Variant) -> void:
	if id == "contrast":
		_contrast_knob.set_value(clampf(float(value), 0.0, 1.0))   # as a thumb would
```

A row with no `tab` goes on the Controls tab, under Volume. A row with `"tab":
"Link"` goes on a tab of the model's own called Link, made when the first row names
it, kept before Debug, and removed once no row names it. Each row is a dictionary:

| key | |
|---|---|
| `id` | required, unique: what `set_menu_row` is handed |
| `label` | the row's name |
| `tab` | the tab it is on (none, or `"Controls"`: under Volume) |
| `kind` | `"slider"` (the default), `"toggle"`, `"choice"`, `"button"`, or the read-only `"header"` (a section title) and `"text"` (a label and its value) |
| `value` | slider: a float; toggle: a bool; choice: one option's value; text: the string shown |
| `min`, `max`, `step` | a slider's range (0, 1 and 0.01 by default) |
| `format` | a slider's readout: `"percent"` (the default, its share of min..max) or a format string such as `"%.1f"` |
| `options` | a choice's `[label, value]` pairs |
| `disabled` | shown, but not usable |

The menu reads `menu_rows()` again a few times a second while it is open and
compares what it gets whole. That keeps a row in step with a hand on the shell.
It also means the rows must hold values only, never nodes or callables. A change
to a value only moves that row's widget. A change to anything else (a label, a
range, the list of rows) rebuilds them, so keep the rest steady. In
`set_menu_row`, move the control itself rather than the effect behind it, so the
shell turns, the sound plays and netplay hears it as it would a hand. The Game
Boy packs (`xenu.gb`, `xenu.gbpocket`) offer their contrast wheels this way.

### Something the TV remote drives

The TV remote drives anything that says it can. There is nothing to register in
`mod.json` or the entry script: the object joins in its own `_init` and answers
two methods, which is exactly what the shipped set, VCR, DVD player and decks do.

```gdscript
func _init() -> void:
	RemoteTarget.join(self)

## The cells of the remote's floating grid, three columns wide:
## {id, col, row, span?} and a face, `glyph` (a TransportGlyphs key) or `text`.
func remote_layout() -> Array:
	return [
		{"id": "power", "glyph": "power", "col": 0, "row": 0, "span": 3},
		{"id": "playpause", "glyph": "play", "col": 0, "row": 1},
		{"id": "fan", "text": "FAN", "col": 1, "row": 1},
	]

func remote_activate(id: String) -> void:
	match id:
		"power": _on_power_pressed()     # the SAME path as your own button
		"playpause": RemoteTarget.toggle_play(self)
		"fan": _on_fan_pressed()
```

Optional, each with a sensible default when left out:

| method | what it is for |
|---|---|
| `remote_cell_enabled(id) -> bool` | grey a cell that does nothing right now (default: all live) |
| `remote_cell_face(id) -> Dictionary` | a STATE key's face now: `glyph`/`text`, `tint` (a `Color`; `RemoteTarget.TINT_ON`, `TINT_ALERT`), `lean` (-1..1). Asked every frame the grid shows: keep it cheap |
| `remote_cell_faces(id) -> Array` | every face a state key can wear, so it is sized for the largest and does not jump a type size |
| `remote_key_cell(cell) -> String` | which of your cells a handset key printed `cell` presses (the DVD player's PREV/NEXT are its chapter keys) |
| `remote_layout_key() -> Variant` | anything that changes when WHICH cells there are changes; the grid is rebuilt then |
| `remote_receiver() -> Variant` | your IR window as a WORLD `Transform3D`: the remote's cone and sight line aim at its origin, and a remote behind its +Z face does not reach you (`null`: your pointable body's origin, from every side). Not answered: the first node named `IrReceiver` under the device, a `Marker3D` or a GLB empty, its +Z out of the window; with none, the body's origin. A TV takes it from its shell's `IrReceiver` marker |

- **The handset's own keys press the cell with their printed id**: `power`,
  `source`, `vol_up`, `vol_down`, `mute`, `ch_up`, `ch_down`, `audio_mode`,
  `stereo3d`, `aspect`, `audio_out`, `eject`, `prev`, `playpause`, `next`, `rew`,
  `stop`, `ff`, `up`, `down`, `left`, `right`, `ok`, `menu`, `audio`, `subtitle`.
  Use those ids where they mean the same thing and the physical keys just work.
  A cell of your own id is reached through the grid (or `remote_key_cell`).
- **Do what your own button does, through the same function.** That is what saves
  the change and carries it to the other players in a session; the remote itself
  sends nothing over the network.
- **It has to be found**: a collider on the pointable layer (layer 21, the
  `PointerArea` body your object already has for the laser) somewhere under it,
  with clear line of sight. A `PickableHighlight` child gets the maroon outline
  while it is aimed at.
- A deck's play/pause: `RemoteTarget.play_face(self)` and
  `RemoteTarget.PLAY_FACES` read `is_playing` (and `is_paused()` if you have one).
- A cell off the three columns, with no id, or with neither `glyph` nor `text`
  is left out and logged once (`[RemoteTarget]`). A `glyph` the remote does not
  know prints as its own name.

### Sockets, plugs and what fits

Every socket and every plug in the room has a **connector**, and a plug goes into
a socket when the two name the same one. That string is the whole agreement: the
game does not have to have heard of it. You set it on the **node, in the scene**,
with no script of your own:

```
; a console's AV socket (in your console's port scene)
[node name="AvMultiOut" instance=ExtResource("snap_zone")]
script = ExtResource("multi_av_port.gd")   ; the game's class: picture + stereo
connector = "ps2_av_multi"

; the console end of a lead (in your lead's scene); the far ends are left as
; they come, "composite_plug", phono plugs for the set
[node name="PlugA0" type="RigidBody3D" parent="."]
script = ExtResource("rca_plug.gd")
connector = "ps2_av_multi"
```

The connector decides only **what fits**. What travels through it is the class
you use: `MultiAvPort` carries a picture and both audio channels through one
hole, `RcaPort` one signal, `LinkPort`/`PsxLinkPort` a link cable, and the plugs
are `RcaPlug` (an A/V lead) and `LinkPlug` (a link lead).

**The game's own connectors** -- use these to fit what the game ships:

| connector | what it is |
|---|---|
| `composite_plug` | a phono jack or plug (the default) |
| `coax_plug`, `vga_plug`, `trs_plug` | RF, VGA, 3.5 mm stereo |
| `toslink_plug` | optical (TOSLINK) audio: put `Scenes/Objects/cables/toslink_port.tscn` on the console with `direction = 0` (OUT) |
| `n64_av_plug` | Nintendo Multi Out (Super NES, Nintendo 64, GameCube) |
| `wii_av_plug` | the Wii's AV Multi Out (the same shell, other pins) |
| `dc_av_plug`, `genesis_av_plug` | Dreamcast AV OUT; Genesis Model 2 A/V OUT (a Saturn mod uses it too) |
| `pce_av_plug` | the PC Engine's 5-pin DIN AV OUT (SuperGrafx, CoreGrafx, the Super CD-ROM²): NEC's AV cable, `pce_av_cable`, video and stereo to three phonos. Put `Scenes/Objects/cables/pce_av_port.tscn` on the console (see below) |
| `ps2_av_multi` | PlayStation and PlayStation 2 AV MULTI OUT |
| `link_plug`, `gg_link_plug`, `ws_link_plug`, `comlynx_plug`, `ngp_link_plug`, `vb_link_plug` | handheld link sockets |
| `psx_link_plug`, `saturn_link_plug`, `jag_link_plug`, `ilink_plug` | console link sockets |
| `nema_5_15_plug`, `iec_c13_plug`, `iec_c7_plug`, ... | power |
| `barrel_3_5x1_35`, `barrel_5_5x2_1`, `barrel_5_5x2_5`, `eiaj_01`, `eiaj_02`, `eiaj_03` | DC barrel jacks, by the plug's standard (`snes_dc_plug`, `gc_dc_plug`, `wii_dc_plug`, `dsi_dc_plug`, `ext2_plug`, `n64_psu_dock` are keyed) |
| `<systemid>_controller` | a console's controller port, except those shared below |
| `playstation_controller` | PlayStation and PlayStation 2 |
| `gamecube_controller` | GameCube, and the Wii's GameCube ports |
| `de9_controller` | Atari's DE-9: Atari 2600, Master System, Genesis |
| `wii_extension` | a Wii Remote's expansion port |
| `usb_a` | a USB-A socket: the PlayStation 2's two on its front take a GunCon 2 |

A connector names an interchangeable family -- plugs that fit AND work -- not a
machine: a Super NES lead works on an N64, so they share one; a Wii lead fits the
same shell and gives no picture, so it has its own.

**Naming your own.** Inside one mod the name can be anything. Between two it has
to be the same, and nobody hands it out: if you model a console and somebody else
models its lead, you each derive it from the hardware the same way,
`<systemid>_<socket>` in lower case (letters, digits and `_ . : -`):
`saturn_av_out`, `neogeo_av_out`. A socket only your own mod should ever fit is
namespaced, `"<mod id>:<name>"`. Never rename one you have published: it is
inside every lead that fits it.

**A pad or a light gun** names the console it was made for with `systemid` on its
root node, and its plug is that console's controller port -- so it also goes into
every console that shares the port: a pad for `"ps2"` into a PlayStation, a
Genesis pad into a Master System. One whose plug is something else says so with
`connector` (`"wii_extension"` for a Wii Remote extension). A gun that names
neither fits every console's port, as the game's own does.

**A console** lists the cable sockets on its back panel on its row, by connector.
The spawn card reads the list, because it cannot build the console to look:

```gdscript
api.register_model({"id": "xenu.ps2:scph30001r", "platform": "ps2", ...,
    "sockets": ["ps2_av_multi"]})
```

`"composite_plug"` in the list means phono jacks; a row with no `sockets` at all is
taken to wear them, as the stand-in box does. A console whose A/V OUT is one
multi-way socket wears it from its model: `av_ports_are_multi_way()` true,
`av_multi_port_scene()` the socket's scene (`pce_av_port.tscn` for the PC Engine
DIN, +Z out of the panel, +Y down), `av_port_channels()` what its cords carry
(`[VIDEO, AUDIO_L, AUDIO_R]`), and `configure_av_ports(ports)` places `ports[0]` at
the model's marker; the row lists the connector (`["pce_av_plug"]`), which also
puts the game's lead on the card. An S-VIDEO OUT beside the phonos (the PC-FX's)
comes from `svideo_out_jack()`, returning `{"position", "normal"}` (and optionally
`"up"`, `"proud"`, `"drawn"`) in the model's frame; list `"svideo_plug"` and the
card offers the S-Video Cable. Its controller port is its
platform's and is not listed (a model whose ports are not overrides
`get_controller_connector()`). The first time the console is built, its mod's page
in the MODS tab says if the list and the console disagree.

**Wall outlets follow the player's region.** OPTIONS > General > Outlet Region
picks which region's plates the room's wall outlets and power strips are
(`MainsRegions`: a US duplex, a Schuko pair, a UK twin, ...), and a mains plug
goes into one only when it would on the hardware. A room puts one in by
instancing `res://Scenes/Objects/room/wall_outlet.tscn` (set `region_override`
to pin a plate to one region). The power strip becomes the one sold there -- a
Schuko six-way, a UK four-gang -- from its region's `strip` entry; a mod's region
whose strip names no body `size` keeps the US body with its own sockets. The
Universal Travel Adapter wears the region's prongs and takes every wall plug the
game ships. An AC adapter that should wear the plug of the player's region asks
for it, and hears when it changes:

```gdscript
var region := api.mains_region()            # "na", "uk", "jp", ...
api.on_mains_region_changed(func(r: String) -> void: _wear_plug_for(r))
api.register_mains_region("xenu.mains:ar", {...})  # a MainsRegions.REGIONS entry
```

**The player's Jellyfin and Subsonic / Navidrome connections** are RetroXR's own now
(OPTIONS > Connectors, `ModMediaServers`). A mod that plays from them -- a decoder, a hi-fi --
takes them instead of asking the player to sign in again, and its tapes, discs and
cassettes match the menu's. **An older RetroXR has no such call, so ask first and keep your
own sign-in as the fallback** (`API_VERSION` is not bumped for this on purpose: a bump would
make an older RetroXR refuse the mod rather than let it fall back):

```gdscript
if api.has_method("media_servers"):
    var ms = api.media_servers()
    if ms.is_configured("jellyfin"):
        var path := ms.video_path(item_id)          # "jellyfin://video/<id>", what you keep and save
        var url := ms.stream_url(path)              # the address to open NOW; never store or show it
        var carriers := ms.plan("Show - Season 1", entries, "vhs")   # cut by running time
        var manifest := ms.make_manifest(title, entries)             # the file a tape / disc holds
        # What to put on a screen for a track of a disc or a tape (its title, never the id in the address):
        var tracks := RomLibrary.music_tracks(album_path)            # reads the playlist, which names them
        var name := ms.track_title(tracks[0])
else:
    pass  # an older RetroXR: use the mod's own connection, as before
```

No method returns the access token or the password, but the addresses `stream_url` and
`open_url` hand out carry the credential (a player cannot send a header), and `request`
makes any call as the player: never store, log or show those addresses. A path names an item, and the
player's own server resolves it when it plays (a saved scene, a playlist and a netplay peer
carry the path only).

**A mod that is a whole client** (it browses a library, lists albums) is handed the connection's
*requests*, not its credential: the game makes each call as the player and returns the answer.
Such a mod shows no server or sign-in of its own on a RetroXR that has the method, and keeps its
sign-in for one that has not:

```gdscript
if api.has_method("media_servers"):
    var ms = api.media_servers()
    if ms.is_configured("jellyfin"):
        var me: Dictionary = ms.account("jellyfin")        # {user_id, user, device_id}; never a secret
        # `host` is a node in the tree: the request lives under it. Call with await.
        var views: Dictionary = await ms.request("jellyfin", self, "/Users/%s/Views" % me["user_id"])
        if views.ok:                                        # {ok, code, error, data}
            print(views.data)
        await ms.download("jellyfin", self, "/Videos/%s/%s/Subtitles/2/Stream.vtt" % [item, source], "user://sub.tmp")
        var open_now: String = ms.open_url("jellyfin", "/Videos/%s/stream?static=true" % item)  # for a player; never store it
    # Subsonic: the endpoint is the METHOD and the parameters a Dictionary:
    var albums: Dictionary = await ms.request("subsonic", self, "getAlbumList2", HTTPClient.METHOD_GET, {"type": "newest"})
```

`code` 0 means no answer and 401/403 (Subsonic error 40/41 in `data`) means the player's sign-in was
refused: tell the player to sign in again in OPTIONS > Connectors. When the connector is not set up
every call answers `{ok: false, code: 0, error: "<kind> is not set up"}` and `account()` is `{}`.

**An object that has to be got ready before it goes in** -- a PocketStation is
too thick for a card slot until its cover is lifted all the way -- says so
itself, without the socket having heard of it: set the `snap_gate` meta on the
object to a `func(zone) -> String`, returning `""` to let it in and otherwise the
reason it will not go. A zone asks it for the held preview and again when the
object is let go, so it may change its answer while already in reach; a refused
object shows no preview, drops where it is let go, and the reason goes in the
socket log. A restored room or a network peer seats it without asking.

```gdscript
unit.set_meta(&"snap_gate", func(zone: XRToolsSnapZone) -> String:
	if zone.snap_require != "memory_card" or _cover_open():
		return ""
	return "its cover is not lifted all the way")
```

### A picture on a television

A television does not need a console to show something. It asks whatever is on
its selected input for a texture and draws its own glass from it, with the CRT,
the inputs, SOURCE and the desktop fullscreen view all working as usual. A
capture box, a camera, a PC or anything else a mod makes can put a picture on a
set by answering the same few methods the VCR and DVD player answer. There is
nothing to register.

The device is an object of your own (see [Rooms, props, cabinets and
controllers](#rooms-props-cabinets-and-controllers)) with a VIDEO OUT socket in
its scene. That's the game's phono socket, with its local +Z pointing out of the
panel:

```
[ext_resource type="PackedScene" path="res://Scenes/Objects/cables/rca_port.tscn" id="rca_port"]

[node name="VideoOut" parent="." instance=ExtResource("rca_port")]
channel = 0      ; RcaPort.Channel.VIDEO (1 and 2 are AUDIO_L and AUDIO_R)
direction = 0    ; RcaPort.Direction.OUT
```

The player connects it to a set with the ordinary composite cord. The device's
script, on its root node:

```gdscript
extends RigidBody3D

var _tv: RetroTV = null          # the set this device's picture cord reaches
var _frame: Texture2D = null     # whatever you draw into

## The picture. Read by the set EVERY frame and never cached, so return a new
## object whenever you like (a resolution change) and null for no signal.
func get_video_texture() -> Texture2D:
	return _frame

## REQUIRED of every source (AvSourceContract): the set's volume, 0..1, and its
## mono switch. A silent device leaves them empty.
func set_audio_volume(_volume: float) -> void:
	pass

func set_audio_channel_mode(_mode: int) -> void:
	pass

## A plug moved on one of this device's sockets. REQUIRED: it is also how a
## socket finds the device it belongs to. Tell the set when the picture cord
## reaches it or leaves it.
func on_av_topology_changed(_links: Array) -> void:
	var feed := AvSource.resolve(self, true)
	var tv: RetroTV = feed.video_sinks[0] if not feed.video_sinks.is_empty() else null
	if tv == _tv:
		return
	if is_instance_valid(_tv):
		_tv.on_av_source_lost(self)
	_tv = tv
	if tv != null:
		tv.on_av_source_found(self)

## Despawned or deleted: let go of the set.
func _exit_tree() -> void:
	if is_instance_valid(_tv):
		_tv.on_av_source_lost(self)
	_tv = null
```

Optional, each asked with `has_method`:

| method | what it is for |
|---|---|
| `display_name() -> String` | the name in the set's SOURCE toast and menu |
| `sends_video_to(tv) -> bool` | false to keep the picture off a set the device is cabled to (an audio cord in the yellow socket already counts as no picture) |
| `get_video_stage(tv) -> Dictionary` | `{"shader": Shader, "params": {...}}`, a stage of your own that the set runs in a material it owns, as the VCR's VHS look does (`vcr_player.gd`); `{}` for none |

- **The texture is yours.** An `ImageTexture` you `update()` with new frames, a
  `ViewportTexture` from a `SubViewport` you render into, or anything else that
  is a `Texture2D` will work. The set samples it and draws nothing into it.
- **Sound** is the device's own. Play it from the device. If it should come out
  of the set, apply the volume `set_audio_volume` hands you, and give the device
  AUDIO_L/AUDIO_R OUT sockets (`channel = 1` and `2`).
  `AvSource.resolve(self, true)` reports where each one landed.
- **Cleanup is the cord.** Unplugged, the set forgets the device and shows its
  no-signal screen. Despawned, `_exit_tree` lets go. A device freed without
  calling `on_av_source_lost` drops off the glass too, but say it anyway.
  Nothing of the game's is replaced, so there is nothing to restore when the
  mod is disabled.
- **Frames from outside the game** have to arrive through something GDScript
  can read, because a mod cannot load native code (see [Limits](#limits)). A
  mod cannot capture another window or a capture card itself. It can read
  frames that a separate program serves on the local network, through
  `StreamPeerTCP`, `HTTPRequest` or `PacketPeerUDP`, decode them with
  `Image.load_jpg_from_buffer` / `load_png_from_buffer`, and `update()` its
  `ImageTexture`. The same route works from a PC to a headset over Wi-Fi.

`DevTools/av/video_source_probe.gd` builds a device like this one, cables it to a
set and checks each of the behaviors above.

### What the spawn card offers

Nothing above is said to the menu separately. The game reads each object a mod
registers -- its scene file, not its scripts -- and offers it on a card, whichever
mod brought the console:

- a pad or gun on the card of the console it was made for (its `systemid`). Only
  that one: a DualShock 2 still plugs into a PlayStation, but the PlayStation's
  card lists the PlayStation's own pads, and a Genesis pad is not listed on the
  Master System's;
- a lead on the card of every console that lists its connector among its
  sockets. A phono end fits every console with jacks, so it says nothing of which
  and is never matched; the Composite Cable is the game's answer to those.

`add_peripherals` still lists something on a card, for a label of your choosing,
colors (`variants`), or an accessory that plugs into nothing a card can see. The
card shows each object once.

**The stand-ins go by themselves**, as soon as something installed does their job:

- the **Primitive System** box leaves while a mod's console is on the card;
- the **Primitive Controller**, while a pad made for this console is installed;
- the generic **Light Gun**, while a gun made for it is;
- the **Composite Cable**, while no console on the card has phono jacks;
- the game's own lead for a socket (the table below), while an installed lead fits it.

| socket | the game's lead |
|---|---|
| `ps2_av_multi` | Primitive AV Cable |
| `n64_av_plug` | Stereo AV Cable |
| `genesis_av_plug` | A/V Cable |
| `wii_av_plug` | AV Cable |
| `dc_av_plug` | Stereo AV Cable |
| `toslink_plug` | Optical Audio Cable |

If nothing installed fits a console's socket -- no mod's lead and none of the
game's, its link cables included -- the console mod's page says so (`nothing installed fits its socket
'...'`). That is also how a misspelt connector shows up: test your console with
your lead mod enabled.

This is the **menu**. A room saved with a stand-in in it still loads one.

Until 2026-10-17 all of this was declared to the API (`av_connector`,
`replaces_standin`, a list of the socket names a mod could use). None of those
exist any more; a row with `av_connector` is refused with a pointer here.

## Console stands

A console stand is something a console is mounted IN, and it decides how the
console stands: a PlayStation 2 on its side, a Wii upright in its cradle. The
game ships two as primitive stand-ins (`wii_stand`, `ps2_vertical_stand`). A mod
can add a stand of its own, or give one of those its real model.

```gdscript
# A new stand. Offered on the card of every console it fits.
api.register_console_stand("xenu.mod:vb_stand", {
    "label": "Virtual Boy Stand",
    "fits": ["xenu.vb:virtual_boy"],     # systemids and/or model ids
    "face": "bottom",                   # bottom top left right back front
    "seat": Vector3(0, 0.25, 0),        # where that face's middle goes, metres
    "seat_rotation_deg": Vector3(-8, 0, 0),
    "parts": [{"box": Vector3(0.20, 0.01, 0.12), "position": Vector3(0, 0.005, 0)}],
    "scene": "res://mods/xenu.mod/vb_stand.tscn",
})

# Replacing a shipped primitive with the real model. Only what changes.
api.override_console_stand("wii_stand", {
    "scene": "res://mods/xenu.mod/rvl017.tscn",
    "seat": Vector3(0, 0.011, 0),
    "parts": [ ... ],
})
```

- **`face`** is a face of the console's box *as it sits in the room*, measured
  off its meshes, not as the hardware is drawn. The Wii in the room LIES flat, so
  it stands upright on its `right` face. Print the console's `body_aabb()` and
  its model's basis before choosing.
- **`seat`** puts the middle of that face at that point in your stand's frame
  (y up, front +Z). The console's front stays its front for the four side faces.
- **`parts`** (boxes and cylinders, `{"box": size}` or `{"cylinder": [radius,
  height]}`, each with a `position`) are always the stand's collision, and its
  look when there is no `scene`. Your `scene` is the look only: give it no
  bodies of its own.
- An override **keeps the stand's id**, so every room that already holds that
  stand gets your model. It is merged over the shipped row: send `scene` and
  whatever you measured differently, nothing else. One mod may override a stand;
  switching it off brings the primitive back.
- A new stand's id is permanent once anyone has saved a room with it. A save
  holding a stand whose mod is gone loads without it, and the console keeps its
  own saved place.

## AC adapters

The game ships every console's and handheld's AC adapter as a primitive box
(`PowerBrickCatalog`: the NES-002, the DOL-002, the N64's NUS-002 module, ...),
each in the models its regions sold (`usa`, `eur`, `ukv`, `aus`, `jpn`, `kor`,
`asia`). A mod gives one its real model; what it plugs into, its form and its
plug's standard stay the game's (docs/dev/power.md).

```gdscript
api.override_power_brick("nes_ac_adapter", {
    "plug_model": "res://mods/xenu.nesadapter/model/nes_ac_adapter_plug.glb",
    "variants": {
        "usa": {"model": "res://mods/xenu.nesadapter/model/nes_ac_adapter_usa.glb"},
        "eur": {"model": "res://mods/xenu.nesadapter/model/nes_ac_adapter_eur.glb"},
    },
})
```

- **Frames.** A wall wart's origin is the face its blades stand out of, blades
  along +Z (a wall plug's frame). An in-line brick, an inlet brick or a pack lies
  on its floor, its origin under its middle. A plug's origin is the face of its
  hood that stops against the jack, its barrel along +Z. A model framed otherwise
  passes `"model_offset": Transform3D(...)` in its variant (the N64's module).
- **Empties.** `DCCordAnchor` and `ACCordAnchor` are where the cords leave the
  body; `ACInAnchor` is an inlet brick's C8 mouth; the plug's `CordExit` is where
  its lead leaves. They are points: which way a cord goes is the face of the
  model's bounds it is on. Missing ones fall back to the primitive's.
- Only `plug_model`, and per variant `model`, `plug_model` and `model_offset`, may
  be given. A region the adapter was never sold in is refused, as is a scene that
  is not in the pack. A region you give no model keeps its primitive.
- One mod per adapter; switching it off brings the primitives back. Its boxes are
  fitted to what the model draws (a wall wart's stop at its face, not its blades).

### An adapter of your own

`api.register_power_brick` adds an adapter the game does not ship (a third-party one, or a
model of an adapter the game has no row for). It is spawned from the Power tab and the
cards it `fits`, saved like a shipped one, and a console row's `"power"` can name it as its
`brick`. The row is the same format as `PowerBrickCatalog`'s, checked when it registers:

```gdscript
api.register_power_brick("mymod:mk1602", {
    "label": "Sega AC Adapter (MK-1602)",
    "fits": ["genesis", "sega_cd"],     # the cards that offer it (systemids, model ids, expansion ids)
    "takes": "5.5x2.1",                 # its plug: a powerkit BARREL key, or "dc_plug": a connector
    "cord": Color8(26, 26, 28),         # its leads' colour
    "plug_mm": [9.6, 9.6, 40.0],
    "plug_model": "res://mods/mymod/model/mk1602_plug.glb",
    "variants": {                       # one per model, by the game's model names: usa jpn eur ukv aus kor asia
        "usa": {"form": "wall_wart", "size_mm": [57.0, 85.0, 69.0], "dc": [0.0, -46.0, -34.0],
                "model": "res://mods/mymod/model/mk1602_usa.glb"},
    },
})
```

- `form` is `wall_wart` (needs `dc`), `inline` (`dc` and `ac`), `inlet` (`dc` and `ac_in`),
  `dock` (`ac`) or `battery_pack` (`dc`); the frames and anchors are as in "AC adapters".
- An `inlet` brick's inlet is a C8, fed by a figure-eight cord; `"ac_inlet": "c14"` in a variant makes it a C14
  fed by a C13 cord (the Xbox 360's bricks, RetroXR-models' `xenu.xbox360adapter`).
- The model name decides its wall plug (`usa` a two-blade US plug, `ukv` a BS 1363, ...).
- Its id is saved: keep it. With the mod gone a saved one comes back as a plain box.

### A battery label of your own

`api.register_cell_label` adds a print for the cells, picked by holding the AA, AAA or C
Battery row on the Power tab. Paint it on the cell size's own layout (RetroXR-models
`generic/battery/artwork/label_<size>_template.png`, then scaled to 1024 px across as
`artwork/variants/make_game_textures.py` does); only the sizes you give offer it.

```gdscript
api.register_cell_label("mymod:green", {
    "label": "Green",
    "color": Color(0.2, 0.7, 0.3),      # the picker's swatch
    "textures": {"AA": "res://mods/mymod/labels/battery_aa_green.png",
                 "AAA": "res://mods/mymod/labels/battery_aaa_green.png"},
})
```

A cell keeps its label's id in a save; with the mod gone it wears the cell's own label.

### What a console's DC IN takes

A model row says what its machine runs on in `"power"`, the game's power-profile
fields, laid over its platform's row (or its stand-in's), so give only what differs.
Name a DC jack in RetroXR-models' own words with `takes`: a `common/powerkit.py`
`BARREL` key (`"3.5x1.35"`, `"5.5x2.1"`, `"5.5x2.5"`, `"EIAJ-01"`, `"EIAJ-02"`,
`"EIAJ-03"`) or a keyed plug's connector (`"snes_dc_plug"`, `"gc_dc_plug"`, ...).
Any adapter whose plug is that standard then fits, as on the hardware.

```gdscript
"power": {"inlet": "dc", "takes": "EIAJ-03", "brick": "psone_ac_adapter"},  # a PSone
"power": {"takes": "3.5x1.35"},   # a Game Boy shell: the stand-in's cells and bay stay
```

### The Virtual Boy's pack and tap

The pack (VUE-007) and the AC adapter tap (VUE-011) are the game's `VbPowerUnit`s,
clipped onto the controller's `PackMount`. A mod dresses them with
`api.dress(&"VbPowerUnit", "shell", cb)`: wait for the unit's `ready`, hide what
`unit.shell_meshes()` returns and hang your model on it. Its frame is RetroXR-models'
controller `BatteryPackPivot` (the pack's middle; +Y the face on the controller, -Z the
cord end), and its cell seats and the tap's jack are already where that model has them.
Their lids are `PortCover`s on the sockets `vb_battery_pack_lid` and `vb_ac_tap_lid`
(`api.dress(&"PortCover", socket, cb)`). The controller itself (`VbController`) finds its
controls on a reshelled Model by name (`ButtonA`, `ButtonB`, `Select`, `Start`,
`ShoulderL`, `ShoulderR`, `DPadL`, `DPadR`), a D-pad under a `*Pivot` node rocking about
that node; move its `PackMount` after `ready` if your pack sits elsewhere.
`xenu.vbpad` is the worked example.

## The menu: themes and pages

Four working examples are in `docs/examples/mods/`: copy one into `RetroXR/mods/`.
`xenu.theme_example` is a theme of colors alone, `xenu.theme_assets_example` one that
brings a font, a background, page icons and sounds, `xenu.menu_page_example` a page of
settings under OPTIONS, and `xenu.menu_shell_example` a theme with code (its own
frame and ABOUT page) plus a scene page of its own. See any of them without
packing it: `menu_look_probe -- --mods=<id> --theme=<theme id>` (windowed).

### A theme

```gdscript
api.register_menu_theme("you.mymod:amber", {
	"label": "Amber",
	"tokens": {
		"colors": {"accent": "#ffb000", "bg": "#1a1410", "switch_on": "#ffb000"},
		"metrics": {"radius": 18},
	},
})
```

The player picks it under OPTIONS > General > Menu Theme and presses Apply Theme,
and the menu is rebuilt with it. `tokens` has three tables, `colors`, `metrics` and `flags`; every name is
in `Scripts/UI/theme/menu_theme_tokens.gd` (`BASE`). What a theme leaves out is the
default theme's, so one that names an accent is the default menu in that color. A
color is `"#rrggbb"`, `"#rrggbbaa"` or `[r, g, b(, a)]`. A name the game does not
know is reported on the mod's page and ignored, so a theme written for a newer
build still loads. `"tokens_file": "res://mods/you.mymod/theme.json"` reads the
same tables from a file instead.

The flags change the layout, not only the paint: `top_nav` (a row of pages across
the top instead of the rail), `wrapping_tabs`, `setting_groups`, `spawn_tiles`,
`switch_captions`, `native_controls`.

A theme can bring files, each in your mod's own folder:

```gdscript
const DIR := "res://mods/you.mymod/"
api.register_menu_theme("you.mymod:dusk", {
	"label": "Dusk",
	"fonts": {"heading": DIR + "Display.ttf"},        # body, heading, icons
	"icons": {"spawn": DIR + "spawn.png"},            # by page id
	"background": DIR + "background.png", "background_opacity": 1.0,
	"sounds": {"press": DIR + "press.wav", "hover": DIR + "hover.wav"},
	"sound_volume_db": -10.0,
})
```

- **`fonts`**: `body` is the menu's text, `heading` its titles and group names. `icons`
  is a glyph font tried before the game's, so a glyph it has at one of the game's
  codepoints (`MenuIcons`) is drawn in place of the game's. `.ttf` / `.otf`.
- **`icons`**: a picture for a page's button, by page id (`spawn scene net cores mods
  controls graphics options about`, or a mod page's id). White on transparent: the menu
  tints it as it does a glyph. The built-in frames use it; your own shell gets it from
  `MenuShell.page_icon(page_id, glyph, px)`.
- **`background`**: a picture behind the whole menu, scaled to cover and cut to the
  panel's corners. It shows only through colors you make see-through (`page`,
  `surface`, `tile` with an alpha), and in a headset a busy picture behind text is
  hard to read: keep it dark and low in contrast.
- **`sounds`**: `hover`, `press`, `page` (the page changed), `open`, `close`. `.wav`,
  `.ogg` or `.mp3`, short. The game's own themes are silent. `sound_volume_db` is
  -40 to 6, default -8; a hover is played 6 dB under it.

A file that is missing or will not load is logged and gone without. The game ships
no fonts, pictures or sounds for you to reuse here: bring only what you have the
right to distribute.

A theme can also bring code:

- `"shell": "res://mods/you.mymod/my_shell.gd"`, a script that `extends MenuShell`
  and frames the menu itself. `build(menu, ctx)` is given `ctx.pages` (each
  `{id, label, short, icon, group, hint}`), the Controls to place (`ctx.banner`,
  `ctx.content`, `ctx.footer`) and two callables, `ctx.on_page` (call with a page
  id) and `ctx.on_close`. Also implement `set_active(page_id)`, and keep each
  page's button in `_buttons[page_id]`. The built-in `Rail` and `Top` in
  `menu_shell.gd` are the reference.
- `"pages": {"about": "res://mods/you.mymod/about.tscn"}`, a Control scene shown
  in place of a built-in page (`spawn scene net cores mods controls graphics
  options about`). A root with `setup_page(ctx)` is handed `{menu, page_id}`.

A theme with either is guarded. If the menu does not finish building with it, the
next menu uses the default theme and tells the player; a shell or page that will
not load falls back to the built-in one. Test a scripted theme at the smallest and
largest panel sizes (the player can resize the menu) and in a headset.

### A page of your own

```gdscript
api.register_menu_page("you.mymod:options", {
	"label": "My Mod",
	"under": "options",        # a tab beside General, Systems ...; "" = its own rail button
	"settings": [
		{"type": "switch", "key": "enabled", "label": "Do the Thing", "default": true,
			"hint": "Shown when the row is pointed at."},
		{"type": "slider", "key": "amount", "label": "How Much", "default": 0.5,
			"min": 0.0, "max": 1.0, "step": 0.05},
		{"type": "dropdown", "key": "style", "label": "Style", "default": "soft",
			"options": [["Soft", "soft"], ["Sharp", "sharp"]]},
		{"type": "text", "key": "name", "label": "Name", "default": ""},
		{"type": "note", "label": "Plain text."},
	],
})
```

`under` is `spawn`, `scene`, `net`, `mods`, `cores` or `options`, or empty for a
button on the rail (`"icon"` takes a `MenuIcons` codepoint). The rows are built by
the menu, so they wear whatever theme is on. Each is kept for your mod in
`user://mods/<id>/settings.json` and read back through `api.settings()`:

```gdscript
var settings := api.settings()
var amount: float = settings.get_value("amount", 0.5)
settings.changed.connect(func(key, value): ...)
settings.set_value("amount", 0.8)
```

For anything rows cannot do, give `"scene"` (a Control scene in your folder)
instead of `"settings"`; its root's `setup_page(ctx)` gets `{menu, settings,
page_id}`. Build it with `MenuStyle`'s helpers so it follows the theme.

A page appears and goes with its mod, in place.

A mod that adds only menu themes and menu pages, and asks for no hook, is left out of
the netplay mod check: players with different menus can still join each other.

## Attaching to existing code

```gdscript
api.on_node_added(&"RetroSystem", func(sys): ...)   # every console, as it spawns
api.on_scene_content_ready(func(scene_id): ...)     # a room, once it has restored
```

`on_node_added` matches engine classes, `class_name` scripts and connectors (a
plug or socket whose `connector` is the name given), and is how you decorate
something without editing it. It is connected only if a mod asks.

A mod that **dresses** a shipped object -- hides its stand-in mesh and hangs a
real shell on it -- uses `dress` instead, because only one mod can do that to one
thing:

```gdscript
api.dress(&"MemoryCard", "playstation2", _dress)   # false if another mod has it
```

The key says which of that class's objects you mean (a card's family, a pad's
systemid). A plug the game has no class of its own for is dressed by its
connector: `api.dress(&"n64_av_plug", "shell", _dress)`. The first mod to ask gets it, in priority order, and its callback is
called for every node of the class exactly as with `on_node_added`. A later mod
is told who has it on its own page in the MODS tab, and its callback is never
connected -- two shells are not drawn one inside the other.

Also available and needing nothing from this API: the `"spawned"` group (join it
or your object is not saved), `LoadingOverlay.begin(&"my_mod", ...)` for progress,
`QualityManager.configure_light()` so your lights obey the player's quality
settings, and `JsonStore` with `api.store()` for your own settings file.

## Authoring: work inside a checkout of RetroXR

**New to this? Start with [Making a mod](https://retroxr.app/guide/room/making-mods/)**
on the RetroXR site. It goes step by step from nothing installed to a mod on
mod.io (Godot, Python and the project, which folder is which, building, trying
it, publishing), and it lists fixes for the errors people hit first. This
section and the next keep the commands for reference.

Every command takes **`--path` as the folder holding `project.godot`**: the
inner `RetroXR/`, not the outer folder you cloned or unpacked. Use Godot's
`_console` program on Windows, so it waits and prints. Import the project once
before the first build, and again after adding or changing assets:

```powershell
Godot_v4.7.2-stable_win64_console.exe --headless --path D:\RetroXR-master\RetroXR --import
```

Start a mod with the scaffold script, which sits in the outer folder:

```powershell
python D:\RetroXR-master\Tools\mods\new_mod.py you.mymod --name "My Mod" --author "You"
# creates D:\RetroXR-master\RetroXR\mods\you.mymod\ with mod.json and mod_main.gd
```

### Why inside RetroXR

Working inside the game project is not a convenience. It is the only
arrangement in which a mod's scripts and scenes resolve correctly, for two
reasons:

- **Scenes record a `uid` as well as a `path`** for every script they reference. A
  uid minted in a separate project does not exist in RetroXR, so the reference
  survives only by falling back to the path — and working-by-fallback is not a
  foundation.
- **Copied stubs cannot resolve autoloads.** `RetroSystemModel`, the one class a
  console mod must extend, references `AvLegend`, `ProceduralDiscBay`, `VRButton`,
  `VRSlider` and the `NetworkManager` **autoload**. Autoloads come from
  `project.godot`, which a mod pack cannot add — so a stub tree resolves
  everything except the part that makes it work.

Working in the real project makes both problems vanish by construction: every
class, autoload, shader include and `.uid` is the genuine one.

`RetroXR/mods/` is gitignored and excluded from the app's export presets, so a mod
you are developing cannot end up inside a build of the game.

## Building a pack

Import first (above), then:

```powershell
Godot_v4.7.2-stable_win64_console.exe --headless --path D:\RetroXR-master\RetroXR --script res://DevTools/mods/pack_mod.gd -- --id=you.mymod
```

`--path` is the folder holding `project.godot`. `--script` is the packer's path
*inside* that project, which is why it starts `res://` rather than `D:\`.

That writes `you.mymod.zip` **straight into your mods folder**, so building is
also installing: open **MODS → Installed** in RetroXR, enable it and press
**Apply now**. Add `--out=D:\somewhere\you.mymod.zip` to write it elsewhere
instead. Either way the packer then **reads the result back through the
loader's own reader** and refuses to finish if the game could not load it, so a
pack that would silently fail to appear in the Mods list fails at build time
instead.

Models, textures and sounds go in as Godot imported them, both the desktop and
the Quest texture formats, so one pack runs everywhere. No export preset is
needed. An asset Godot has not imported yet stops the build with its name and
nothing is written: run the import again.

### The menu's previews of your things

The spawn menu stands a 3D copy of each thing in its tile, and a headset never builds a
thing to make one in front of the player: a pack that ships no copies has each thing it adds
or changes built once, behind the next loading screen, the first time the menu shows it.
To ship them, bake them into the finished zip (on a desktop, in a window, a few minutes):

```powershell
python D:\RetroXR-master\Tools\bake_mod_previews.py --packs D:\folder\of\zips --out D:\baked
```

Put every pack your players run beside yours in `--packs`: the copies say which other
mods they were made with, and a copy made without one that also changes the thing is not
used. A pack without previews, or with previews from another version of RetroXR, still
works the old way.

**Check the baked zip before you upload it.** `pack_mod.gd --check=<zip>` refuses a pack that
is not ready to ship: one with no previews, one whose files have changed since its previews
were baked (bake again), or with previews of a format this RetroXR would not use (RetroXR
changed how it stores them: bake again). Your mod's version number plays no part: the previews
carry a fingerprint of the pack's own files, and a version bump alone leaves them good. Without them every thing the pack adds or
changes is built on the player's machine the first time its tile shows, a long frame each,
and again whenever a mod it shares a thing with is updated. The order is build, bake, check:

```powershell
Godot_v4.8-retroxr_win64_console.exe --headless --path D:\RetroXR-master\RetroXR --script res://DevTools/mods/pack_mod.gd -- --id=you.mymod
python D:\RetroXR-master\Tools\bake_mod_previews.py --packs D:\folder\of\zips --out D:\baked
Godot_v4.8-retroxr_win64_console.exe --headless --path D:\RetroXR-master\RetroXR --script res://DevTools/mods/pack_mod.gd -- --check=D:\baked\you.mymod.zip
```

`--check=<zip> --no-previews` passes a pack with none, for one that is not for players.

### The preview image

Every pack needs `thumbnail.png` in its folder: **16:9, at least 512x288**
(1280x720 is the usual size). It is the tile RetroXR shows for your mod once it is
installed, and the same file is the logo you upload to its mod.io page, so the two
match. `pack_mod.gd` refuses to write a pack without one.

### Checking a pack

To check a zip you already have, made by the packer or some other way:

```powershell
Godot_v4.7.2-stable_win64_console.exe --headless --path D:\RetroXR-master\RetroXR --script res://DevTools/mods/pack_mod.gd -- --check=D:\full\path\to\you.mymod.zip
```

Give the zip's **full path**: Godot runs from inside the project folder, so a
bare `you.mymod.zip` is looked for there.

If you build with Godot's own `--export-pack` instead, set `thumbnail.png`'s import
type to **Keep File** in the Import dock first. Imported as a texture, the export
ships a compressed copy in its place and RetroXR, which reads the thumbnail
without loading the mod, finds nothing.

### When a command fails

Dozens of `Parse Error`s naming `ModManifest`, `JsonStore` or `ModPackReader`
mean Godot could not see the game's code: `--path` is not the folder holding
`project.godot`, or the project has never been imported. That and the other
common failures are listed under
[When a command fails](https://retroxr.app/guide/room/making-mods/#when-a-command-fails)
on the site.

## Publishing on mod.io

RetroXR's mod browser lists what is published at <https://mod.io/g/retroxr>.

- Upload a **`.zip`** — the pack itself, not a zip with a pack inside it. A `.pck`
  works when installed by hand but is not accepted from the browser.
- Use your `thumbnail.png` as the mod's logo.
- The name, summary and logo on your mod.io page are what players see before they
  download; your `mod.json` is what they see after.
- The file in the pack decides the mod's id and version. Keep the `id` the same
  across uploads and RetroXR treats a new file as an update to the one installed.
- If your mod is not for every platform, say so in `mod.json`'s `platforms`: a
  player on another one is told it was not built for theirs.
- If it has `dependencies`, add the same mods as dependencies on its mod.io page:
  that list is what the game downloads with it.

## Stability

**There is none yet, and that is deliberate.** RetroXR is young and moves fast;
the freedom to change internals is currently worth more than a stable mod ABI.
`RetroSystemModel`'s virtuals will keep growing, row shapes may gain fields, and
the classes under `Scripts/Objects/` are fair game.

`api_version` is a **break marker, not a compatibility promise**. It is bumped
whenever something a mod could depend on changes, and the loader refuses a mod
declaring an older one with a message naming what moved. Breakage is loud and
specific rather than silent.

**Expect your mod to break when RetroXR updates.** A mod that stops loading after
an update is the system working as intended, not a bug.

## Limits

- A mod **cannot add a GDExtension**. Mounting a pack does not register native
  code. Mods are GDScript and assets.
- A mod **cannot add an autoload** — `project.godot` is read before any pack is
  mounted.
- A pack **cannot be unmounted**. Disabling, updating or removing a running mod
  (or a pack of mods) withdraws what it registered and, for an update, mounts the
  new copy over the old, all with **Apply now**. A mod that replaces a shipped
  file, a pack sharing a mod with another pack, and an update to a script that
  something in the game still holds take effect on the next launch instead (the
  Installed page's **Restart now** does it for you).
- A mod loaded with **Apply now** registers after every mod loaded at launch,
  whatever its `priority`. Where two mods claim the same thing (`api.dress`, an
  overridden model row, a cartridge or expansion shell — first come, first
  served) the next launch may settle it the other way.
- Overriding a `preload`ed path is load-order dependent and unsupported.
- Two copies of the same mod are refused, both of them, rather than resolved by a
  rule you cannot see.
- On Quest, remember the mobile renderer: `RetroSystemModel.lamp_glow_supported()`
  is false there, and a tiny light close to a surface renders black or as a flat
  disc. Test on the device.

## One upload, more than one build

mod.io keeps one zip per mod. That zip is normally your pack. It can instead be a
**bundle**: a zip with no `mods/<id>/mod.json` of its own and your packs at its top
level, one per platform, each naming its platforms in its manifest. RetroXR opens
it and installs the one that runs on the device, so a desktop build and a Quest
build can each carry only its own texture formats. A `.pck`, which mod.io does
not accept on its own, is uploaded the same way: inside a zip.

Exactly one pack in a bundle must run on any given platform. None, or two, and
the download is refused with the reason.

## What a mod on mod.io may not contain

RetroXR will not install a download that carries a game or a program: any file
with an extension an emulator core loads as content (`.iso`, `.nes`, `.sfc`,
`.bin`, `.zip`, `.chd` and several hundred more), or native code (`.dll`, `.so`,
`.exe`). Text, pictures and sound are fine. **`.md` is refused**, because it is a
Mega Drive ROM as well as Markdown: ship your notes as `.txt`. RetroXR also waits
for mod.io's scan of your file to finish before offering it, so a new upload
shows as "Being scanned by mod.io" for a while.

## What you are responsible for

Everything in your pack is yours. RetroXR does not make or endorse mods. What is
listed on mod.io is subject to mod.io's terms and to moderation there, and a mod
can be reported from its page in RetroXR's browser.

If you intend to share a mod, ship only what you have the right to ship. Console
shells in particular carry wordmarks, logos and trade dress belonging to their
manufacturers. A practical warning from this project's own experience: a mark can
hide in a **normal map** with nothing in the albedo, so open every texture and
render every side before you publish.
