# Repo-root Tools/

Moved verbatim out of `CLAUDE.md` on 2026-09-18; `CLAUDE.md` keeps the summary and links here.

## Tools

Reusable, out-of-band scripts live in the repo-root `Tools/` (distinct from `RetroXR/DevTools/`,
which holds in-editor probe scenes like `netplay_spike`).

What they need is declared in `Tools/requirements.txt` — numpy, pillow, scipy and
the imageio pair — so a fresh checkout does not discover them one ImportError at a
time: `python -m pip install -r Tools/requirements.txt`. Blender's `bpy`/`bmesh`/
`mathutils` are deliberately absent: `Tools/glb/*.py` run inside
`blender --background --python`, never as plain Python.

`RetroXR/imported-assets/` holds the CC BY / CC0 room and prop assets, which carry
LICENSE files and are credited in the About panel. The hardware wears the procedural
stand-ins in `RetroXR/Scenes/Objects/system_models/`.

**Only add 3D assets this project has the right to ship.** Everything in the repo must
be either our own work or licensed for redistribution, with its licence and attribution
carried alongside it.
- **`Tools/download/download_pdfium.sh`** — fetches prebuilt PDFium from bblanchon/pdfium-binaries into
  `extensions/godot-pdfium/external/pdfium/`. All five packages by default (`-p
  linux|win|mac|mac-x64|android` for one, `-r <tag>` to pin a release, `-n` to dry-run).
  Bash, so it runs on Linux, WSL, macOS and Git Bash; it superseded
  `Tools/download/download_pdfium.ps1`, which had no Linux or macOS platform at all. The `.ps1` is
  still in the tree but is NOT maintained — use the `.sh`. The
  `include/` headers are shared by all packages, so a **partial** run leaves them alone by
  default (`--headers` to force) — new declarations against an unrefreshed binary is how you
  get a link error on the platform you weren't building. Each `lib/<plat>/` carries a `VERSION`
  stamp of the release it came from, and the top-level one belongs to `include/`; they are
  allowed to differ, and the script prints them so you can see when they do.
- **Controller art** — three sources feed the Controls remap diagrams, and the
  licence of each is recorded in `RetroXR/Textures/Controllers/ATTRIBUTIONS.txt`.
  `bake_controller_art.py` bakes the Quest Touch art from a glTF (MIT), because a
  Touch controller's shape cannot be guessed. `gen_gamepad_art.py` DRAWS its pad —
  circles, capsules and a cross on a symmetric body — which keeps the anchors as
  chosen coordinates that cannot drift from a render; it is an Xbox *layout* and
  deliberately not an Xbox, so there is no mark being borrowed. The NES pad is a
  Wikimedia Commons drawing by Fant0men used under **CC BY-SA 3.0** with the
  Nintendo wordmark's eleven paths deleted — the repo's ONLY share-alike asset,
  so it carries two live obligations: the About panel must keep crediting it,
  and the modified file stays CC BY-SA (it does not relicense anything else).
  Its anchors are MEASURED out of a Godot render by
  `Tools/art/nes_pad_anchors.py` (red discs → A/B, black cross → d-pad, black pills →
  Select/Start) rather than chosen. That tool also counts leader-line
  intersections over a sweep of panel sizes, and the count must stay 0.
  ```bash
  python Tools/art/nes_pad_anchors.py RetroXR/probe_out/nes_colour_raw.png
  ```
  **A console pad's art is drawn inside `_draw()`, not parented as a TextureRect**
  — a Control renders its own `_draw()` behind its children, so a child texture
  hides the leader lines and anchor dots. Invisible with line art, whose body is
  nearly transparent; total with a colour illustration.
- **`Tools/gen/gen_gblink_rom.py`** — builds the four Game Boy ROMs the link probes run,
  two at the Game Boy's clock and two at the Game Boy Color's. Ours, so they ship
  freely; the header logo carries only its first four bytes, which is the signature
  a loader matches to decide a file is a Game Boy ROM at all (mGBA refuses one
  without them) and not the artwork.
- **`Tools/glb/decimate_glb.py`** — Blender-headless triangle reduction for a downloaded shell.
  Sketchfab assets arrive subdivided for renders: the first Atari 2600 console shipped 1,080,733
  triangles and 57.7 MB (it is RetroXR-models' own now, `unbranded-shells.md`). **Weld first** — these exports are
  triangle soup (that console was 230,787 disconnected islands, median one triangle), and
  Collapse cannot reduce an isolated triangle, so without the weld the body floors at 54 k
  however low you aim. Also drop the custom split normals and re-derive shading by angle:
  carried through a 98% cut they describe a surface that is gone, which showed up as a smeared
  cartridge slot and starburst facets across flat panels.
  ```bash
  "/c/Program Files/Blender Foundation/Blender 5.1/blender.exe" --background \
    --python Tools/glb/decimate_glb.py -- --in <src>.glb --out <dst>.glb --target 25000
  ```
  `Tools/glb/glb_report.py` dumps a GLB's node tree, world AABBs and triangle budget;
  `Tools/glb/glb_diff.py` compares two and is the check that matters — every model's seat,
  port and jack constant is a hand-measured position in the GLB's frame, so a round trip has
  to preserve names, hierarchy, world placement and image names. Note the GLBs are **Git LFS**,
  so `git show HEAD:<path>` yields a pointer: pipe it through `git lfs smudge` to get a
  baseline to diff against.
- **`Tools/glb/decimate_glb_mesh.py`** — decimate only the named meshes of a GLB
  (`--mesh <node>=<triangles>`, the node holding the mesh or its parent) and change nothing else
  in the file: no import/export round trip, so node names, their order, materials and images stay
  byte for byte (a scene that names an imported part, as the bedroom's `GlowMesh` names the fan's
  `defaultMaterial4`/`5`, keeps working). The mesh's normals are re-derived by angle and its
  tangents rebuilt; the old data stays in the buffer unreferenced. Check the result with
  `glb_diff.py` and a render: the fan's housing lost its stepped rings at 300 of its 464
  triangles, so it was left whole, and its spiral bulb needs 700 of 2,086 to stay a spiral.
- **`Tools/glb/prepare_unbranded_shells.py`** (and `prepare_n64_hardware.py`) — writes the NES,
  PlayStation, Atari 2600, Genesis, Dreamcast, N64 and SNES Mouse models from RetroXR-models'
  unbranded exports; `--only=<kind>`, `--verify`. See `unbranded-shells.md`.
- **`Tools/glb/prepare_genesis_textures.py` + `prepare_genesis.py`** — HISTORY since 2026-12-29:
  they made the earlier `genesis_console.glb` from a Model 2 download (recipe in the second file's docstring;
  the download is modelled 16 mm too flat, and `HEIGHT_KNOTS_MM` raises it to Sega's 59 mm by
  a piecewise remap fitted to Sega's design patent D349,520, which keeps the ports and the
  round rear sockets their true shape -- a uniform stretch turns the sockets oval;
  finish with `decimate_glb.py --target 30000`). The marks on this shell are PRINTED, not
  modelled, so they come out of the textures: each is a UV box refilled by a Coons blend of
  its own border on the base colour, normal AND metallic-roughness maps — skip the normal map
  and the logo stays embossed in the plastic. The source ships three UV sets per mesh; keep
  only the first, or Godot logs "Invalid array format for surface" once per mesh.
  `RetroXR/DevTools/models/genesis_render_probe` (windowed, `--room` for colour) is the check.
  **Colour maps must be RGB:** Godot samples a grayscale albedo without the sRGB decode, so
  the shell's 15/255 black rendered as a 6% grey until the cleaner stopped keeping `L` mode.
  The A/V lead's console end is `RetroXR/DevTools/gen/gen_genesis_av.gd` (the 9-pin mini-DIN),
  sized to the SHELL's 6.2 mm socket rather than the 9.5 mm standard, with its origin on the
  moulded head's face — the face that stops on the panel at z = -0.1043.
- **`Tools/glb/prepare_sega32x.py`** — builds `consoles/sega_32x/sega32x.glb` from
  RetroXR-models' debranded, laser-scanned 32X (`sega32x_unbranded_lod1.glb`, 24.7 k triangles,
  1024 px maps), and copies its Genesis Model 2 spacer (`sega32x_model2_spacer.glb`) beside it
  as `sega32x_spacer.glb`, the spacer accessory's model. Pure JSON surgery, no Blender: it strips
  the `_LOD1` names and adds the `PlugSeat` and `CartFloor` markers read off the geometry.
  Recipe in its docstring;
  `RetroXR/DevTools/models/sega32x_probe` (windowed) prints the seat numbers and writes stills.
  See `expansion-carts.md` §2j′.

## Textures on 3D models import VRAM Compressed

**A GLB copied over its older self keeps wearing the OLD textures**: Godot extracts them once and never again while
the files are there, and nothing says so (the boomboxes stood in each other's colors, 2026-12-23). Run
`python Tools/glb/sync_glb_textures.py <the glbs>` after the copy and before the import (`--check` only reports).

A GLB's extracted textures arrive as **Lossless** with "Detect 3D" on, which flips them to
VRAM Compressed the first time the EDITOR draws them. Imported headless, or never opened,
they never are: by 2026-09-30, 101 textures from that month's cartridges and consoles had
shipped lossless, so a Quest decoded each from PNG on the CPU at load and uploaded RGBA8
(~532 MiB of them; ~100 MiB compressed). `texture_import_tests` now fails CI on any raster
texture under `imported-assets/` that is not VRAM Compressed with mipmaps and an ETC2/ASTC
file, or a normal map (by name: `_normal`, `NormalGL`) not imported as one.

Set what the editor would: `compress/mode=2`, `mipmaps/generate=true`, `compress/normal_map=1`
on normal maps (two-channel RG11 on a Quest; the engine rebuilds Z, and so do the project's
PBR shaders), `detect_3d/compress_to=0`. `--editor --quit` then reimports, because the
`.import` file's MD5 changed. 2D UI art (the SVG icons, `Textures/Controllers/quest_touch_plus_*`,
the app icons) stays lossless.

**High Quality** (`compress/high_quality=true`: ASTC 4x4 on a Quest, BPTC on desktop) is for a
texture whose ETC2 shows. Judged by compressing with Godot's own etcpak (the importer's
encoder) and taking the WORST 64-px block's PSNR, not the mean: under ~31 dB went High
Quality. That was every packed ORM / metallic-roughness map (ETC2 encodes RGB jointly, so
three unrelated channels suffer: 20-23 dB worst block, 40-48 dB as ASTC) plus labels, stickers
and PCB photos, 21 of the 101. Score the SHIPPED file (`CompressedTexture2D.load()` its
`.etc2.ctex`) to see what a Quest gets, and mind three traps that each faked a bad score: an
alpha texture's invisible pixels are rewritten by `fix_alpha_border` (compare premultiplied
colour), ETC2 PADS a side that is not a multiple of 4 while ASTC STRETCHES it (align by crop
and by resize respectively), and GDScript prints booleans in lower case.

## The spawn menu's shipped pictures and copies

Every thing the menu's pages show (each spawn tab, each system's page, every color
a tile turns to) ships with the game twice: a flat picture
(`res://Textures/menu_thumbs/`, WebP) and a COPY of what it draws
(`res://Textures/menu_copies/`, Git LFS), which a headset stands on its tile from
the first launch: it never builds a thing in front of the player, so without one a
tile stays flat. Re-run the ship step after adding or changing a model the menu
shows, then the editor's import, and commit both folders:

```bash
"$godot" --path RetroXR --resolution 640x480 --position 20,20 \
    res://DevTools/room/menu_look_probe.tscn -- --pictures --ship --copies --no-mods --out=/tmp/ship
```

A new picture gets its import settings from the ship step (VRAM Compressed, no mipmaps; `_import_compressed`, 2026-12-29). Before,
Godot made each one Lossless and three batches in a row had to be corrected by hand after `texture_import_tests` went red.

**A copy is frozen as it was built, and so is everything a picture adds to it.** A
lead's copy holds its plugs' meshes by path (a file of their own is referred to where it
is) and the stub of cord on each plug as a plain mesh at the place the rope had that cord
fixed (the plug's `cable_anchor`, which `PlugExit` reads from the model's `CordExit`). Re-bake
a plug (`extract_mains_plugs.gd`, `extract_rca_plug.gd`) and every copy that wears it draws
the NEW plug with the OLD stub: the Wii's adapter was shipped with a cord hanging beside its
redesigned mains plug until the step was run again (2026-12-01). The thing in the room was
right throughout. Re-run the ship step after any connector re-bake. The stub also leaves along the rope's
exit axis, which since 2026-12-14 is the plug's `CordExit` -Z TURN as well as its point
(`RcaPlug.cable_exit_axis`, `CompositeCable._aim_end`, `LinkCable._wire_cord`): the JAMMA
lead's shipped copy still has its stubs along -Z until it is re-shipped. A node a mod hangs
on a lead as `top_level` (xenu.gbalink's ferrite, which rides the rope) is left out of a
copy only since 65079d2a5; a copy baked before it holds the ferrite where the bake's rope
was, 45 cm off, and that box drew the GBA link lead tiny in its tile until the pack was
re-baked (xenu.gbalink 0.2.1).

**A stale copy fails CI** (`menu_copy_fresh_tests`, 2026-12-01). The manifest keeps, for each
thing, the files it was built from (`f`: the scenes it is instanced from and the meshes,
materials, textures and shaders it DRAWS with, hidden parts left out) and a digest of what
was in them (`d`, `MenuCopySources`; text files are hashed without their line ends). The
suite reads them again and names every thing whose files have changed. Ship just those:

```bash
"$godot" --path RetroXR --resolution 640x480 --position 20,20     res://DevTools/room/menu_look_probe.tscn -- --pictures --ship --copies --stale --no-mods --out=/tmp/ship
```

Add `--disable-vsync` to either command when nobody is at the desk: with the monitor asleep Windows
hands a vsynced window about four frames a second (13 s a thing), and without vsync the probe and the
mods' bake pace themselves at 60 by the clock.

`--stale` builds only the stale things and those with no copy, and leaves every other copy,
picture and manifest row as it is (one lead: 17 s, against 8 minutes for all 402). It writes
in place, so a failed run has no old set to put back: run the whole step then. What it
cannot see is a change in a SCRIPT that shapes a thing (a catalog row, the pose a lead's
picture is given), a shader include or an import setting: a script digest would call every
copy stale on every commit. After such a change run the whole step.
`--match=ps4,dualshock4` beside `--stale` ships only the tokens that hold one of those words (a new
machine's, while other copies are stale for someone else's unfinished work). A machine whose core is
not on the desk has no card, so the walk misses it: name its tokens in `menu_extra_tokens.json`.

**It takes nothing away.** The parts of the copies it replaced stay in `menu_copies/parts/`, and
a thing no page offers any more keeps its row. When a texture they draw with is deleted the
suite's `parts/` case names them (`MISSING`): delete those parts, and a retired thing's copy,
picture, `loads.json` entry and manifest row, or run the whole step (the NES, PlayStation and
64DD shells, 2026-12-29: 44 parts).

The ship step also learns what each thing loads FRESH now. It used to keep what an earlier
session on the same machine had learned, mods and all, and the game shipped a Wii adapter
whose list named a mod's model.

**The walk opens the pages of the systems that have a default core** (`core_defaults.json` in
the libretro root), and a profile that has never run the game has none: the log then says
`0 systems` and every console is passed over without an error (2026-12-25). For a run in a clean
home, write `{"defaults": {"<systemid>": "<core>"}}` there first; the core itself is not needed.

**A painted texture must be shipped with `keep_compressed_buffer` on.** A texture with no
file of its own (a label painted at run time, a deck's display, a set's screen) is kept as
a `PortableCompressedTexture2D` part, and outside the editor that class throws its
compressed data away once the GPU has it: `ResourceSaver` then wrote a texture of no size
(362 bytes) and the thing drew the missing-texture magenta. 24 parts and 45 copies shipped
that way (the decks, the sets, the arcade cabinets, every placeholder console) until
2026-12-01. `-- --pictures --ship --repair-parts --no-mods` puts such parts right and
nothing else: only the things that draw with an empty part are built, each part is written
again under the name it has, and no copy, picture or manifest is touched. It says so when
a part is still empty (its thing paints differently now: that one wants the full step).

It refuses to run with a mod mounted (`--no-mods`: a mod may dress the game's own
things), clears the old copies, and builds every thing for real (476 s for 396
things on a desk, 2026-12-01; it was about 90 s for the first 236). `MenuCopyShipper` writes each mesh and texture with no file of its own ONCE
under `parts/`, named by its content, and every copy refers to it: 236 copies are
20 MB, where saving each whole was 557 MB for 394. A copy that is stale (its model
changed since) still loads and shows the old look until the step is re-run.
`FLAG_CHANGE_PATH` does not set a saved resource's path in 4.7.2: the shipper calls
`take_over_path`, without which every copy embedded its meshes again.
