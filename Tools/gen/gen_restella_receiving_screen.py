"""Draw the static half of reStella View's "receiving broadcast" screen, the picture a Super Famicom with a tuned
Satellaview and a BS-X shows on its own screen while the schedule is fetched at power-on (ReStellaReceiveScreen).

The screen is a 256x224 Super Famicom frame: a banded night-blue gradient with sparse stars, the station's logo
(website/logo.png, MIT, from github.com/XargonWan/reStella-View) redrawn as pixel art (cropped above its tagline,
11 fixed colours, 1 px black outline), "BROADCAST SERVICE", the window with the dish, its title and the bottom line.
What changes while the broadcast arrives (the schedule line, the 16-block bar, the three phase lines) is drawn by
Godot over this picture, with the glyph strip written next to it:

    uv run --with pillow python Tools/gen/gen_restella_receiving_screen.py ~/gits/restella-view-bds/website/logo.png

Writes RetroXR/Textures/ReStella/restella_receiving_bg.png and restella_receiving_font.png. The glyphs are Pillow's
built-in bitmap font (6 x 11 cells), white on transparent; ReStellaReceiveScreen.GLYPHS lists them in this order.
"""

import argparse
import os
import random

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "..", ".."))
OUT_DIR = os.path.join(REPO, "RetroXR", "Textures", "ReStella")

W, H = 256, 224
# Keep in step with ReStellaReceiveScreen.GLYPHS and its CELL size.
GLYPHS = " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.:-/"
CELL_W, CELL_H = 6, 11
WHITE = (255, 255, 255)
PERIWINKLE = (160, 180, 255)
GOLD = (255, 223, 83)
# The logo's palette: what a Super Famicom sprite of it could hold.
PALETTE = [(0, 0, 0), (255, 255, 255), (255, 214, 40), (255, 240, 140), (240, 90, 120), (255, 150, 170),
           (220, 40, 40), (40, 170, 70), (40, 100, 230), (70, 70, 80), (150, 150, 165)]
# The window the dynamic text sits in (ReStellaReceiveScreen draws inside it).
WINDOW = (24, 92, 232, 204)


def logo_sprite(path: str, width: int) -> Image.Image:
    """The logo above its tagline, scaled to `width`, quantised to PALETTE with no dithering, outlined in black."""
    logo = Image.open(path).convert("RGBA")
    logo = logo.crop(logo.getbbox())
    logo = logo.crop((0, 0, logo.width, int(logo.height * 0.875)))
    th = round(logo.height * width / logo.width)
    small = logo.resize((width, th), Image.BOX)
    alpha = small.getchannel("A").point(lambda v: 255 if v > 110 else 0)
    pal = Image.new("P", (1, 1))
    pal.putpalette(sum(PALETTE, ()) + (0, 0, 0) * (256 - len(PALETTE)))
    rgb = small.convert("RGB").quantize(palette=pal, dither=Image.Dither.NONE).convert("RGB")
    out = Image.new("RGBA", (width + 2, th + 2), (0, 0, 0, 0))
    black = Image.new("RGBA", (width, th), (0, 0, 0, 255))
    for dx, dy in ((0, 1), (2, 1), (1, 0), (1, 2)):
        out.paste(black, (dx, dy), alpha)
    sprite = rgb.convert("RGBA")
    sprite.putalpha(alpha)
    out.alpha_composite(sprite, (1, 1))
    return out


def background(logo_path: str) -> Image.Image:
    font = ImageFont.load_default_imagefont()
    im = Image.new("RGB", (W, H), (0, 0, 40))
    d = ImageDraw.Draw(im)
    for y in range(0, H, 8):
        d.rectangle([0, y, W, y + 7], fill=(0, 0, 40 + y // 4))
    rnd = random.Random(7)
    for _ in range(50):
        x, y = rnd.randrange(W), rnd.randrange(H)
        d.point((x, y), fill=rnd.choice([WHITE, PERIWINKLE, GOLD]))

    def text(x: int, y: int, s: str, c) -> None:
        d.text((x + 1, y + 1), s, font=font, fill=(0, 0, 0))
        d.text((x, y), s, font=font, fill=c)

    def centred(y: int, s: str, c) -> None:
        text(int((W - d.textlength(s, font=font)) // 2), y, s, c)

    sprite = logo_sprite(logo_path, 176)
    im.paste(sprite, ((W - sprite.width) // 2, 6), sprite)
    centred(6 + sprite.height + 2, "BROADCAST SERVICE", WHITE)
    x0, y0, x1, y1 = WINDOW
    d.rectangle([x0, y0, x1, y1], fill=(16, 24, 120))
    d.rectangle([x0, y0, x1, y1], outline=WHITE)
    d.rectangle([x0 + 2, y0 + 2, x1 - 2, y1 - 2], outline=(96, 128, 255))
    cx, cy = 48, 122
    for r, c in ((6, GOLD), (10, GOLD), (14, PERIWINKLE)):
        d.arc([cx - r, cy - r, cx + r, cy + r], 220, 320, fill=c)
    d.rectangle([cx - 1, cy - 1, cx + 1, cy + 1], fill=GOLD)
    text(72, 108, "RECEIVING BROADCAST", WHITE)
    centred(211, "PLEASE DO NOT TURN OFF THE POWER", WHITE)
    return im


def glyph_strip() -> Image.Image:
    font = ImageFont.load_default_imagefont()
    im = Image.new("RGBA", (CELL_W * len(GLYPHS), CELL_H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for i, ch in enumerate(GLYPHS):
        d.text((i * CELL_W, 0), ch, font=font, fill=(255, 255, 255, 255))
    return im


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("logo", help="reStella View's website/logo.png")
    ap.add_argument("--out", default=OUT_DIR)
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    background(a.logo).save(os.path.join(a.out, "restella_receiving_bg.png"), optimize=True)
    glyph_strip().save(os.path.join(a.out, "restella_receiving_font.png"), optimize=True)
    print("wrote", a.out)


if __name__ == "__main__":
    main()
