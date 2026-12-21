"""Draw the cover of reStella View's programme guide (the pamphlet RetroXR writes as an EPUB).

The cover wears the station's own look: the night blue of its website (website/style.css: --bg #090e27, the
#273467 glow at the top right), its official logo (website/logo.png, MIT, from github.com/XargonWan/reStella-View)
and the gold of its headings (--gold #ffdf53). The text is drawn here, once, because a page of the guide is laid
out by the game's text renderer and a cover is a picture:

    uv run --with pillow python Tools/gen/gen_restella_pamphlet_cover.py ~/gits/restella-view-bds/website/logo.png

Writes RetroXR/Textures/ReStella/restella_pamphlet_cover.png. The page's aspect is the EPUB page's
(EpubPageProvider: 0.65 x 1.0). The lettering is Michroma, the font the game already ships (--font when the checkout
does not hold RetroXR/fonts).
"""

import argparse
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "..", ".."))
OUT_DIR = os.path.join(REPO, "RetroXR", "Textures", "ReStella")
FONT = os.path.join(REPO, "RetroXR", "fonts", "Michroma-Regular.ttf")

W, H = 845, 1300
BG = (0x09, 0x0E, 0x27)
GLOW = (0x27, 0x34, 0x67)
PANEL = (0x14, 0x1C, 0x43)
LINE = (0x33, 0x40, 0x71)
GOLD = (0xFF, 0xDF, 0x53)
FG = (0xF5, 0xF6, 0xFF)
MUTED = (0xAE, 0xB8, 0xDB)
# The logo's underline: the three colours the website's progress bar runs through.
BAR = [(0x4F, 0x8D, 0xFF), (0xFF, 0x61, 0x70), (0x3C, 0xC0, 0x6B)]


def background() -> Image.Image:
    """The site's body: a radial glow at 75% across, just above the top, fading into the night blue by 42%."""
    img = Image.new("RGB", (W, H), BG)
    glow = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(glow)
    cx, cy, r = int(W * 0.75), int(-0.05 * H), int(0.42 * max(W, H))
    for i in range(r, 0, -4):
        d.ellipse((cx - i, cy - i * 0.8, cx + i, cy + i * 0.8), fill=int(255 * (1 - i / r) ** 0.8))
    img.paste(Image.new("RGB", (W, H), GLOW), mask=glow.filter(ImageFilter.GaussianBlur(30)))
    return img


def spaced(d: ImageDraw.ImageDraw, y: int, text: str, font: ImageFont.FreeTypeFont, fill, spacing: float) -> None:
    """Centred, letter-spaced text (the site's .eyebrow: wide tracking, heavy)."""
    widths = [d.textlength(c, font=font) for c in text]
    total = sum(widths) + spacing * (len(text) - 1)
    x = (W - total) / 2
    for c, w in zip(text, widths):
        d.text((x, y), c, font=font, fill=fill)
        x += w + spacing


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("logo", help="reStella View's website/logo.png")
    ap.add_argument("--font", default=FONT, help="Michroma-Regular.ttf")
    args = ap.parse_args()
    os.makedirs(OUT_DIR, exist_ok=True)

    img = background()
    d = ImageDraw.Draw(img)
    # The orbit the website draws round its planet, behind the logo.
    orbit = Image.new("L", (W, H), 0)
    od = ImageDraw.Draw(orbit)
    od.ellipse((60, 250, W - 60, 640), outline=200, width=5)
    orbit = orbit.rotate(-12, center=(W / 2, 445), resample=Image.BICUBIC)
    img.paste(Image.new("RGB", (W, H), (0x78, 0x99, 0xF2)), mask=orbit.point(lambda v: v * 0.55))

    logo = Image.open(args.logo).convert("RGBA")
    lw = int(W * 0.86)
    logo = logo.resize((lw, int(logo.height * lw / logo.width)), Image.LANCZOS)
    img.paste(logo, ((W - lw) // 2, 300), logo)

    eyebrow = ImageFont.truetype(args.font, 26)
    title = ImageFont.truetype(args.font, 58)
    small = ImageFont.truetype(args.font, 22)
    spaced(d, 150, "BROADCAST SATELLITE", eyebrow, GOLD, 9)

    # The guide's name on a panel like the site's.
    d.rounded_rectangle((70, 720, W - 70, 960), radius=26, fill=PANEL, outline=LINE, width=3)
    spaced(d, 760, "PROGRAMME", title, FG, 6)
    spaced(d, 845, "GUIDE", title, GOLD, 14)
    bar_w = (W - 220) // 3
    for i, c in enumerate(BAR):
        d.rounded_rectangle((110 + i * bar_w, 925, 110 + (i + 1) * bar_w - 6, 933), radius=4, fill=c)

    spaced(d, 1030, "THIS WEEK AND NEXT", small, MUTED, 6)
    spaced(d, 1075, "EVERY BUILDING, EVERY DAY", small, MUTED, 6)
    spaced(d, 1200, "ONE STATION. ONE SKY. ONE COMMUNITY.", ImageFont.truetype(args.font, 17), GOLD, 3)

    out = os.path.join(OUT_DIR, "restella_pamphlet_cover.png")
    img.save(out, optimize=True)
    print(out, os.path.getsize(out))


if __name__ == "__main__":
    main()
