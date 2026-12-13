# Sega Pico

`RetroSystemModelPico` (`Scripts/Objects/system_models/sega_pico_model.gd`) runs the Pico on Genesis Plus GX, all on port 0:

| Pico | Core input |
|---|---|
| the Magic Pen over the pad | the pointer (the pad's full range), the mouse's left button while it touches |

The pad tracks the pen as a mouse does: a tip within 40 mm of it (`PicoPad.HOVER`, a guess), or a laser or reticle over it
with its button up, moves the cursor with the pen UP; touching, or the pointer's button, presses where the cursor already is.
With touch alone the cursor arrived in the same frame as the press, and Sonic's Gameworld took every click on its title
screen as its current choice (Accept), never the option under the pen (`pico_tests pad/`).

| the red button | the mouse's right button |
| the four keys | the joypad's directions |
| the book's page | the mouse wheel: one notch a page, down to turn on, up to turn back (the core counts them) |

## The book's pages

The Storyware book's six pages turn by hand on `PicoPageHinge` (grab a page's index tab and pull it over to the left;
only the top page of either stack moves; let go past upright and it falls over). A cartridge model's `PageHinge0..5`
empties are rigged as they are (`xenu.picocart`); a plain box cartridge gets card pages built on its face. The page is the
number of pages turned, 0 (closed) to 6, as the console's six sensors read it; the model sends the core one wheel notch a
frame until it agrees. Power on starts at the cover.

## Page pictures

The pages print PicoDrive's page pictures. No ROM holds them: they are scans of the printed books, which the player
supplies. RetroXR ships none.

| File | Goes on |
|---|---|
| `<name>_0.png` | the cover (square, 240 × 240 in the usual packs), unless the scraper gave the cartridge cover art |
| `<name>_1.png` to `<name>_6.png` | the open spreads (2:1, 480 × 240): the left half on the back of the page just turned (page n−1), the right half on the front of the next (page n) |

`_6`'s right half is the last page, the one fixed to the tray. A page without a picture stays white.

`page_art_files()` looks, off the main thread:

1. beside the ROM, for `<ROM file name>_<n>.png` (any case of `.png`): `roms/sega_pico/Magic Crayons (USA)_1.png`;
2. then in the ROM's folder and each folder in it (PicoDrive's older layout, as in the "Sega Pico Storyware" pack), for
   pictures named for the title in the ROM's header (the overseas title at 0x150, then the domestic at 0x120): the
   longest `<name>_<n>.png` whose name begins that title, case and spacing aside (`sonic the hedgehog's_1.png` for
   SONIC THE HEDGEHOG'S GAMEWORLD). A folder's `alias.txt` renames titles first, one per line,
   `HEADER TITLE = picture name` (`#` starts a comment).

So unpacking the pack as `roms/sega_pico/Sega Pico Storyware/` is enough.

libretro PicoDrive reads the same `<ROM file name>_<n>.png` files beside the ROM, but only in its own page-view mode,
where it draws the page instead of the game; Genesis Plus GX ignores them.

Tests: `Tests/pico_tests.gd` (`page/`, `book/`, `art/`).
