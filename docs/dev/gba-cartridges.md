# §2y — Game Boy Advance cartridges

### 2y. Game Boy Advance cartridges — one tintable body, solid or clear plastic

`RetroCartridge` builds a `gba` cartridge from
`imported-assets/carts/game_boy_advance/gba_cart.glb` (`GbaCartShell.BODY`): the
no-logos `gba_cartridge_tintable.glb` from `RetroXR-models/nintendo/gba/cart`
(`build_tintable.py`), 60 × 35 × 9 mm, copied in unchanged. Nine meshes:

- `Front_Shell`, `Rear_Shell` (materials `Tintable_Front_Plastic` /
  `Tintable_Rear_Plastic`: colour factor + normal + ORM, no colour texture). The
  rear marking panel ("MODEL NO. AGB-002") is part of `Rear_Shell`, so it tints
  and goes clear with it. It used to be an opaque plate baked dark from the grey
  cart photographed: the black rectangle on the back of a clear cart.
- `Interior_PCB` (component side, trace side, green edge), `Interior_ROM_Chip`,
  `Interior_RTC_Chip`, `Interior_Save_Battery`: the AGB-E05-01 board Ruby and
  Sapphire use, from FexCollects' photos (gbhwdb, CC BY-SA 4.0, credited in the
  About panel and `LICENSE-gba-cart.txt`), 1024 × 650, "Nintendo" silkscreen
  removed, and the photographed background beyond the board filled with board
  green (no white fringe, no mipmap halo). It continues from z = −9.45 to +15 mm;
  the component side faces the label, as the scanned contact strip's gold does.
  Board size, notch (3.3 mm) and part heights are fitted to the photos, not
  measured.
- `Connector_PCB`: the scanned contact strip (its geometry is the part fitted to
  the slot), now wearing the same two photos at the same scale, so the
  silkscreen and the photographed gold contacts run on across the join.
- `Opaque_Internal_Details`: the tri-wing screw.
- `Label`: the sticker, 43.0 × 22.0 mm (the front recess reshaped to match; it was
  45.4 × 22.8), a white placeholder the scraped art is laid over, fitted inside
  without stretching (not UV-mapped).

**Frost: foggy plastic.** Real moulded clear plastic scatters a little, so what is
inside looks out of focus and flat, and the plastic itself is patchy and satin
rather than glassy. `CartridgeShellPreset.frost` (0 glass, 1 fully frosted; the
clear three 0.40–0.45, FireRed and LeafGreen 0.85) drives three cheap effects, no
screen copy:

- the inside (`FROSTED_PARTS`: `Interior_*`, `Connector_PCB`) goes onto
  `cartridge_frosted_interior.gdshader` while the shell is clear: its texture
  sampled `frost × FROST_BLUR` (6) mip levels down, and `frost × FROST_FLATTEN`
  (0.55) of the way to its own average colour. Only ever seen through the shell,
  so blurring the parts is the whole effect. A solid shell or a reset puts every
  part back on exactly its own material.
- both clear passes share `cartridge_clear_cloud.gdshaderinc`: patches about
  1.8 mm across (three octaves) vary the filter's density and the surface's
  scatter by `min(frost × FROST_CLOUD, 1)` (FROST_CLOUD 1.6), matching the fine
  blotchy look of a real Ruby.
- the surface's roughness gets the moulded finish: a 0.3 mm grain of ±
  `CLEAR_GRAIN` (0.2), fading to the preset's roughness once a grain is under a
  pixel, and milkier patches a little more matte. The model's own ORM roughness
  is a flat 0.42, so the grain is procedural. FireRed and LeafGreen are
  roughness 0.55, the clear three 0.35.

A plain translucent colour (`apply_color` with alpha) does not frost.

**The rear marking panel** is one surface of `Rear_Shell`, joined to the recess wall
by a narrow rim under its edge (no floor under it, which tinted twice and read as a
darker rectangle; and no gap, which once let the board show round it as a green
line even on a solid cart). Checked by casting 12,444 rays from behind across all
four edges: none reaches the interior. Where the rim sits under the edge, a clear
shell tints twice, which reads as the thin darker outline of a moulded recess.

**The shells export solid** (`OPAQUE`, alpha 1): a cartridge is clear only when a
preset makes it so. An earlier export was 82 % opaque and blended by default; if
one ever is again, make it solid before it goes in. The imported grey is sRGB
`(0.4614, 0.4731, 0.4845)` — glTF's linear 0.18/0.19/0.20, which Codex meant as a
dark charcoal and is far too light. **The standard shell is therefore NOT the
model's own colour**: the `grey` preset ("Charcoal (standard)") is the real
cart's plastic, sRGB `(0.196, 0.22, 0.239)` = (50, 56, 61), the median shell
colour of the photographed atlas (`RetroXR-models/nintendo/gba/cart/cartridge_optimized_no_logos/
gba_cartridge.glb`, `Cartridge_Atlas.001`). From 2026-09-22 to 2026-09-30 the preset
matched the imported 0.46 instead, and every standard cart (Golden Sun...) was mid
grey rather than near black. `reset_to_default` still shows the lighter imported
grey; a spawned cart always gets a preset.

**The shell** is chosen by `GbaCartShell` from the ROM header (0xC0 bytes, never
hashed), from `Resources/gba_cartridge_shells.tres`. Maker code `01` at 0xB0 and the
first three letters of the game code at 0xAC (the fourth is the language, so every
market matches):

| Game code | Game | Shell |
| --- | --- | --- |
| `AXV_` | Ruby | `ruby`, clear red |
| `AXP_` | Sapphire | `sapphire`, clear blue |
| `BPE_` | Emerald | `emerald`, clear green |
| `BPR_` | FireRed | `fire_red`, clear orange-red |
| `BPG_` | LeafGreen | `leaf_green`, clear leaf green |
| `F__` + market ≠ `J` | Classic NES Series / NES Classics | `nes_grey`, solid NES grey |
| anything else, or not maker `01` | | `grey`, solid charcoal: the photographed cart's plastic |

FireRed/LeafGreen codes and maker are pret's `pokefirered/config.mk`.

**Classic NES Series.** Every NES reissue has a game code beginning `F`, maker `01`
whoever made the original (read 2026-09-28 off 45 ROMs in a No-Intro `gba` set:
Classic NES Series `F__E` (FZLE Zelda, FADE Castlevania, FSME...), Europe's NES
Classics `FADP`, Japan's Famicom Mini `F__J`). The US/European carts are NES grey;
the Famicom Mini ones (`J`) keep the standard grey, as their colour was not
checked. `nes_grey` is the room's own NES cartridge plastic (`nes_cart.glb`
`NES_Shell_Plastic`, linear 0.2685 = sRGB 0.555), and `gba_cart_tests` holds the two
equal, so a Classic NES cart beside an NES cart is the same grey; it is lighter
and more neutral than the GBA's standard grey. Rendered side by side: NES cart
face ~169, Classic NES GBA ~165, standard GBA ~143 (sRGB, 8-bit).

**The colours are fitted, not picked.** `DevTools/models/gba_cart_fit_probe` (windowed; re-run whenever the model's interior or the clear shaders change) renders each preset lying on a
white surface under flat front light (ortho camera, near/far 0.1–0.3 m: the
default 4 km far plane lets the recess floor, 0.47 mm behind the label, win the
depth test and tint the label), took the per-channel median colour of the shell outside the
label (the board showing through, as it does on the real cart), and scaled the
preset colour until that median met the photo's: Ruby `#653634`, measured the
same way from a flat scan; Sapphire `#2c3aa6`, Emerald `#2cbf3c`, FireRed `#e45a4c`,
LeafGreen `#4d9a5c`, read off photos the user supplied. Opacity is from the same photos: Ruby 0.65,
Sapphire 0.6 and Emerald 0.55 are clear; FireRed and LeafGreen are FROSTED, 0.9,
milkier and hiding more of the inside. Re-fit rather than retune by eye.
Assumption open: the Japanese releases are clear too. All five were re-fitted on
2026-09-30, when the clear passes got a fixed draw order (below): the old fits had
been made in whichever order the sort happened to give, and the fixed order moved
every median by a lot (Ruby rendered `#825555` with the filter first and `#46211e`
with the gloss first, either side of its `#653634`).

**Clear plastic.** `CartridgeShellPreset.opacity` (default 1). Below 1 — or
`apply_color` with a colour whose alpha is below 1 — `CartridgeColor` puts the
surface on `cartridge_clear_plastic.gdshader` with
`cartridge_clear_plastic_surface.gdshader` as its next pass, NOT an alpha blend:

- the filter pass (`blend_mul`, unshaded) multiplies what is already drawn behind
  by the preset colour raised to `density / facing`, so the silhouette reads
  thicker. `density` = opacity × `CLEAR_DENSITY`. The colour is used as the wall's
  real transmittance: normalising it so the dye's own channel passed whole (tried)
  made every red shell a bright fire-engine red, far off the real Ruby.
- the surface pass (`blend_add`, lit) adds the gloss with the half's normal map,
  and `haze` = opacity × `CLEAR_HAZE` of lit dye colour. Roughness is the preset's
  (0.35; a plain colour gets `CLEAR_ROUGHNESS`).

**The surface pass draws first and the filter after it**, every frame:
`CartridgeColor` gives the filter a `render_priority` one higher than its next
pass. Multiplies commute with each other and adds with each other, so the two
halves and stacked carts need no sorting among themselves, but a multiply and an
add do not commute: filter-then-surface is the board tinted plus untinted haze and
gloss, a milky white; surface-then-filter tints the haze and gloss too, clear
colored plastic. Until 2026-09-30 the two passes shared one sort key, and the sort
swapped them as a cart moved, so a clear shell jumped between the two looks (the
user saw it on Pokemon Crystal and the GBA carts, in the headset and on desktop).
The fixed order is the clear one. **Both passes sort BELOW the highlight's mask**
(`CartridgeColor.CLEAR_FILTER_PRIORITY` = `PickableHighlight.MASK_RENDER_PRIORITY` − 1:
filter 0, surface −1). The mask (priority 1) throws away a filter drawn after it
where they overlap — the stencil mask on desktop, the near-plane depth primer on a
Quest — and at the same priority the two were depth-sorted, so a HELD or aimed-at
Pokemon cart flipped as it moved between dyed clear and an untinted green board under
milky haze (seen 2026-11-03; found by hiding the mask's `stencil_mode` line, which kept
the filter). The stencil mechanism itself is not understood (the filter's pipeline
has stencil off); the order is what is relied on. Neither pass writes depth. What an alpha blend
got wrong, and why this replaced it: it washed the background toward the shell
color instead of filtering it (a gray, milky look), faded the reflections with the
body, and depended on draw order throughout. No screen texture is read, so it costs a Quest
two cheap passes. At 1 the plain `StandardMaterial3D` path is untouched. Metal
flake ignores opacity. The two shell materials are in
`EXTERIOR_PLASTIC` and `OWN_ROUGHNESS` (the solid path keeps the ORM map's
roughness). `demetal` skips them: they carry a metallic map.

**Forcing a shell**: `_has_spawn_options` includes `gba`, so a held ROM row opens
`_show_cart_spawn_options` with the GBA swatches, as for GB, and its Custom colour.
A mixed colour is always solid (the sliders have no opacity), and a flake mix
borrows the N64 gold's flakes because this palette has no metal flake preset.

`gba_cart_tests` (80 cases): resources, model, surfaces, color, clear, kept,
lookup, cartridge, forced. Mutation-tested: sending clear shells down the solid path fails 11
cases, dropping the maker check fails `lookup/a Pokemon game code from another maker`,
dropping the Japan check fails `lookup/Famicom Mini Zelda, Japan`.

### The console it goes into — the detailed Game Boy Advance

`game_boy_advance` is the platform's ONLY model of the original GBA, as the Game
Boy has one (the SP is its own row): a mod (`xenu.gba`) replaces it in place. Its scene, `system_models/game_boy_advance.tscn`, bakes
`imported-assets/consoles/game_boy_advance/gba_console.glb` as `Shell`: RetroXR-models/nintendo/gba/console's
**debranded mobile LOD0**, own work (the shell is fitted to a laser scan of a
real GBA), 35,227 triangles with baked 2048/1024 atlases, copied in unchanged
(see `LICENSE-gba-console.txt` beside it). It is the same id the unbundled GBA had,
so a save from before that model was removed spawns this one.

**The frame.** The GLB is upright (+Y up the face, +Z out of the screen), so
`Shell` is `R_x(-90)` plus a 1.06 mm offset that centres its bounds, 144.5 × 82.0
× 26.9 mm, on the model — the handheld base's collision, pointer box and grips
all assume a centred body.

**The seat is the GLB's own `CartridgeSocket`**, not a pose dialled in by eye.
That node is where `gba_cart.glb` (the same cartridge GLB, same frame) sits at
identity; RetroXR-models fitted it to the scanned slot, 61 mm wide and 7.85 mm front
wall to back wall. The cart body goes in with 0.3 mm spare in front and 0.15 mm
behind, and the thicker grip stands above the back wall, 6.4 mm proud of it and
flush with the front top. `CartSeat` is that socket carried through the Shell
transform: centre (0, −7.863, −23.799) mm in the model, label down (toward the
back), grip out of the top edge (−Z).

For that to hold, **`MediaDimensions` `gba` is the cartridge model's shell,
60 × 35 × 9 mm** (it was 58 × 36 × 7, which scaled the body per axis to a 7 mm
thick cart). The GB and N64 entries are their models' shells the same way.

`DevTools/models/gba_seat_probe` spawns the model, seats a cart through
`restore_cartridge()` and checks the cart GLB against the socket (0.003 mm, no
turn, unit scale), the screen, the EXT socket, the video-out lead, the power
switch, wheel, LED and buttons; windowed it renders four views of the seated
cart. It writes the seated pose to `probe_out/gba_seat/cart_in_console.json`; an
intersection sweep of `gba_cart.glb` at that pose against the console GLB, 0 to
40 mm withdrawn in 1 mm steps, found no contact with the mobile shell (at least
0.10 mm clear at the seat). Re-run both if either GLB is re-exported.

**Controls are the GLB's own meshes** (`game_boy_advance_model.gd`), each about its
real pivot in the GLB frame: A, B, START and SELECT press 0.8 mm straight in; the
D-pad rocks 0.07 rad; the shoulder caps turn ±0.06 rad about their inner hinges;
`PowerSwitch` is a 2-step `VRSlider` that slides the real cap 4 mm along its
track (17.8° up the bottom edge, +X is ON); `VolumeSlider` is continuous, and the
wheel turns by the distance its rim moves (louder is +X, where the moulded ramp
is tall). The GLB's LCD quad is hidden and its unlit material worn by
`HandheldScreen`, which sits exactly on it; `PowerLED` lights green while the
machine runs. The EXT `LinkPort` is on the real socket (x = 8.7 mm, 1 mm proud of
the rim) with its placeholder jack hidden, and the video-out lead leaves from the
headphone jack on the bottom edge — the handheld default (back edge, 30 % of the
width) is inside the R button on this shell.

The block stand-in (`game_boy_advance_primitive`) is RETIRED (2026-11-28): it sat
on the card beside this shell, no mod replaced it, so a modded room still had a
primitive GBA. `SystemModelRegistry.RETIRED` maps its id here, and a machine saved
or sent with it adopts `game_boy_advance` (`RetroSystem._load_system_model`), so
its power profile is the GBA's and not the SP's, which the stand-in fallback in
`PowerProfiles._base_for` would otherwise pick.

**Game Boy and Game Boy Color cartridges** (`_MEDIA_COMPAT`: a GBA takes both) go in
until their connector bottoms, like the real ones: a GB cart stands **30 mm** out of
the top edge (the user's measurement; 65 mm against a GBA cart's 35). The slot's
seat is where a GBA cart has its MIDDLE, so a cart of another size must not seat by
its middle — seated that way a GB cart sank 15 mm in. `RetroCartridge._get_grab_point`
turns on a `ForeignSlotSeat` snap point only in a console's own cartridge slot when
the cart is another system's, placed where the model's `foreign_cart_seat()` says
(handheld default: connector edges level; the detailed GBA also centres it on the
slot, 0.875 mm off the GBA cart's grip-biased middle). Everywhere else the point is
off, so a cart in its own machine seats by its middle exactly as before. Swept 0–30
mm withdrawn against the console GLB: no contact, 0.11 mm clear.

**Taking a seated cart with the desktop pointer.** The pointer takes the nearest hit,
and on this shell the cart's exposed end lies inside the body's bounds (the slot is in
the back half of the top edge; a GBA cart ends 0.3 mm past the front top). The base
handheld's body and pointer boxes therefore sat in front of it from every direction
and the console won every click. `configure_handheld_body` carves the slot out of both
— four boxes round an empty notch (61 mm wide, behind the slot's front wall, above
the back wall's top at z = −33.2 mm), as `nes_model.gd` carves its bay — and the grab
stub is what shows above that wall (a GB cart's 38 mm, not the default 28 % of a GBA
cart). `gba_seat_probe` resolves the pointer from behind, over the back wall and end on
(the cart) and from above and at the screen (the console); with the carve removed the
three cart cases return the console.
