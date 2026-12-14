# Sega Pico

`RetroSystemModelPico` (`Scripts/Objects/system_models/sega_pico_model.gd`) runs the Pico on PicoDrive (the recommended
core since 2026-12-13, RetroXR's build reading the pen) or Genesis Plus GX, all on port 0:

| Pico | Core input |
|---|---|
| the Magic Pen over the pad | the pointer (the pad's full range), the mouse's left button while it touches |
| the red button | the mouse's right button |
| the four keys | the joypad's directions |
| the book's page | the mouse wheel: one notch a page, down to turn on, up to turn back (the core counts them) |

The pad tracks the pen as a mouse does: a tip within 40 mm of it (`PicoPad.HOVER`, a guess), or a laser or reticle over it
with its button up, moves the cursor with the pen UP; touching, or the pointer's button, presses where the cursor already is.
With touch alone the cursor arrived in the same frame as the press, and Sonic's Gameworld took every click on its title
screen as its current choice (Accept), never the option under the pen (`pico_tests pad/`).

## Touching the book

The real tablet reads the pen over the open Storyware book too, below the pad. RetroXR's Genesis Plus GX build (fork,
`libretro.c` `pico_pen_position`) reads **pointer 1, while pressed, as the pen over the book**: X 0x03c-0x17c as on the
pad, Y in the Storyware band 0x2f8-0x3f3 (PicoDrive's storyware pen starts at 0x2f8; the band is the pad's span). A
frontend that never presses pointer 1 gets the stock core. In the room `PicoBook` (built on the seated cartridge's
`PageHinge0` by `_build_book_touch`) is the whole open spread, spine in the middle, u across and v down as PicoDrive's
page pictures are; the model sends pointer 1 from `over()` (touching, a tip hovering, or the reticle on it) and the pen's
press from either surface. Its pointer box stands at the cartridge's face, short of the index tabs. `pico_tests book/`;
`DevTools/cores/pico_book_probe` (windowed, real core, one leg per process: `book` `pad` `red` `turn` `none`
`sweep_book` `sweep_pad`; `--core=picodrive`, `--hover=N`).

**The pen is AWAY unless it is over the pad or the book, and its tip waits for it to settle.** Both RetroXR builds
(Genesis Plus GX and PicoDrive, `RetroXR/picodrive`) read pointer 0 pressed as the pen over the pad, pointer 1 pressed
as the pen over the book, the mouse's left button as its tip, and NEITHER pointer as the pen lifted off the tablet: both
coordinates read with bit 15 set, the stock PicoDrive port's "pen up" (Genesis Plus GX masks the high byte, `input.analog`
is int16). The room sends each surface's `over()` (touching, a tip hovering within `PicoPad.HOVER`, a hovering reticle)
as its pointer, and holds a tip press back until the pen has been over a surface `PEN_SETTLE_MS` (0.1 s), delivering a
quicker click for at least `PEN_MIN_PRESS_MS`.

**Why, measured 2026-12-13 on Sonic's Gameworld (J Rev 1), `pico_book_probe`:** opened to page 1 the game shows the
floor's framed picture ("Game Mode" over the carnival) and waits there for ever on BOTH cores while the pen is always
present (no press on the book or pad moved it, and the red button did not). With the pen away until it comes over a
surface, a touch on the book's printed RACE wheel (u 0.11, v 0.19) starts the Car Race ("do you know the rules?"), on
Genesis Plus GX and on PicoDrive alike; the same press on the pad, or none, leaves it on "Game Mode". A press in the
very frame the pen appears is ignored (`--hover=0`; 5 frames over it first works), hence the settle. On the cover the
title gives way to the options menu by itself.

## The pen's tip

The tip is the pen's button (sega/pico/controller): while the pen is pressed (`_pen_down`, or the press the console was
given, `_tip_down`) `PicoPen.set_tip_pressed` sinks every `TipPivot` of the model (the stand-in's `TipCone`) 0.8 mm toward
the cord, the model's own estimate of its travel. Only what is drawn moves. `pico_tests pen/`.

## The keyboard on desktop

While the desktop hand holds the Pico's pen and the Pico is on, Scroll Lock or F3 takes the keyboard (`ScrollLockCapture`,
as a held handheld; WASD stops walking while it lasts): the `RETRO_JOYPAD_` directions (WASD by default) are its four
keys and A or B (Numpad 2 / 1) its red button, their caps shown down (`set_latched_pressed`), and the Pico's own key
profile is the InputMap meanwhile (`DesktopBindings`). Letting go of the pen or switching off gives the keys back.
The shoulder actions (Q / E by default) turn the book's top leaf back / on (`turn_book_page`: tipped past upright, it falls the
rest of the way, so the room's book and the page the console reads stay one thing). `pico_tests keyboard/ book/`.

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
