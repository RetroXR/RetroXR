"""The Room Options page's wallpapers, paneling, brick and tile (RoomFinishes, docs/dev/room-layouts.md).

    python Tools/gen/gen_room_finishes.py            # write every texture and swatch
    python Tools/gen/gen_room_finishes.py brick      # one of them
    python Tools/gen/gen_room_finishes.py --means    # the average color of the room textures finishes are tinted from

Every picture is drawn here from numbers, so there is nothing to license. Each tiles in both directions: patterns are laid
on a whole number of repeats, and the noise is made in the frequency domain, which repeats by construction.
Pictures are the right way up (RoomOptions lays them that way) and normal maps are OpenGL's, green up.

The textures import VRAM compressed on the PLAIN importer: the room shaders work their UVs out from position, so streaming
would leave them at the smallest mip (performance.md, "Texture streaming").
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

PROJECT = Path(__file__).resolve().parents[2] / "RetroXR"
OUT = PROJECT / "imported-assets" / "room_finishes"
SWATCHES = PROJECT / "Textures" / "Rooms" / "finishes"
ASSETS = PROJECT / "imported-assets"
MEANS = ["bedroom/materials/Plaster001_1K-JPG_Color.jpg", "bedroom/materials/Carpet016_1K-JPG_Color.jpg",
         "chicago_tower/tex/wall.png", "chicago_tower/tex/ceiling.png", "chicago_tower/tex/floor.png",
         "chicago_tower/tex/concrete.png"]
SWATCH_PX = 64


def noise(size, seed, falloff=1.6, stretch=(1.0, 1.0)):
    """Tiling noise, mean 0 and deviation 1. `stretch` (y, x) above 1 draws it out along that axis."""
    rng = np.random.default_rng(seed)
    fy = np.fft.fftfreq(size)[:, None] * size * stretch[0]
    fx = np.fft.fftfreq(size)[None, :] * size * stretch[1]
    f = np.sqrt(fy * fy + fx * fx)
    f[0, 0] = 1.0
    spectrum = np.fft.fft2(rng.standard_normal((size, size))) / f ** falloff
    spectrum[0, 0] = 0.0
    n = np.real(np.fft.ifft2(spectrum))
    return n / n.std()


def canvas(size, color):
    return np.ones((size, size, 3)) * np.array(color, dtype=float)


def blend(img, color, mask):
    return img + (np.array(color, dtype=float) - img) * mask[..., None]


def paper(img, seed, amount=0.012):
    """The grain of printed paper, so a flat color does not read as plastic."""
    size = img.shape[0]
    return img * (1.0 + amount * noise(size, seed, 0.4)[..., None] + amount * 0.8 * noise(size, seed + 1, 1.4)[..., None])


def normal_map(height, metres):
    """`height` in meters over a tile `metres` wide, as an OpenGL normal map (green toward the picture's top)."""
    step = metres / height.shape[0]
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / (2 * step)
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / (2 * step)
    n = np.stack([-dx, dy, np.ones_like(height)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True) * 0.5 + 0.5


def paper_stripes():
    s = 512
    x = (np.arange(s) + 0.5) / s * 4 % 1.0
    img = canvas(s, (0.87, 0.83, 0.73))
    col = np.ones((s, 1)) @ x[None, :]
    img = blend(img, (0.45, 0.56, 0.58), (np.abs(col - 0.5) < 0.25).astype(float))
    for at in (0.19, 0.81):
        img = blend(img, (0.7, 0.58, 0.36), (np.abs(col - at) < 0.012).astype(float))
    return {"paper_stripes.jpg": paper(img, 11)}


def paper_diamonds():
    s = 512
    y, x = np.mgrid[0:s, 0:s] + 0.5
    u, v = x / s * 4, y / s * 3
    a, b = (u + v) % 1.0, (u - v) % 1.0
    line = np.minimum(np.minimum(a, 1 - a), np.minimum(b, 1 - b))
    img = canvas(s, (0.45, 0.2, 0.24))
    img = blend(img, (0.52, 0.25, 0.28), np.clip((line - 0.12) / 0.03, 0, 1))
    img = blend(img, (0.79, 0.67, 0.45), np.clip((0.03 - line) / 0.012, 0, 1))
    # a small four-petaled mark in the middle of each diamond
    ca, cb = a - 0.5, b - 0.5
    petal = np.abs(ca) ** 0.7 + np.abs(cb) ** 0.7
    img = blend(img, (0.79, 0.67, 0.45), np.clip((0.3 - petal) / 0.05, 0, 1))
    return {"paper_diamonds.jpg": paper(img, 21)}


def paper_plaid():
    s = 512
    sett = [(0.0, 0.3, (0.17, 0.28, 0.24)), (0.3, 0.36, (0.76, 0.69, 0.52)), (0.36, 0.64, (0.23, 0.27, 0.4)),
            (0.64, 0.7, (0.76, 0.69, 0.52)), (0.7, 1.0, (0.17, 0.28, 0.24))]
    t = (np.arange(s) + 0.5) / s * 2 % 1.0
    band = np.zeros((s, 3))
    for lo, hi, color in sett:
        band[(t >= lo) & (t < hi)] = color
    band[np.abs(t - 0.5) < 0.014] = (0.62, 0.24, 0.22)
    band[(t < 0.014) | (t > 0.986)] = (0.62, 0.24, 0.22)
    y, x = np.mgrid[0:s, 0:s]
    over = (((x + y) // 4) % 2).astype(float)[..., None]  # the twill: warp over weft, then weft over warp
    img = band[None, :, :] * over + band[:, None, :] * (1 - over)
    img = img * 0.75 + (band[None, :, :] + band[:, None, :]) * 0.125
    return {"paper_plaid.jpg": paper(img, 31, 0.016)}


def paper_squiggles():
    s, up = 1024, 2
    big = s * up
    im = Image.new("RGB", (big, big), (226, 221, 232))
    d = ImageDraw.Draw(im)
    colors = [(38, 150, 156), (226, 96, 128), (240, 186, 66), (98, 82, 168), (52, 58, 88)]
    rng = np.random.default_rng(41)
    n = 6
    cell = big / n
    kinds = ["wave", "triangle", "zig", "ring", "dots", "wave"]

    def everywhere(draw):
        for ox in (-big, 0, big):
            for oy in (-big, 0, big):
                draw(ox, oy)

    for row in range(n):
        for col in range(n):
            cx = (col + 0.5 + (0.5 if row % 2 else 0.0) + rng.uniform(-0.13, 0.13)) * cell
            cy = (row + 0.5 + rng.uniform(-0.13, 0.13)) * cell
            turn = rng.uniform(0, 2 * np.pi)
            color = colors[(row * 2 + col * 3) % len(colors)]
            kind = kinds[(row * 5 + col) % len(kinds)]
            r = cell * 0.27
            t = np.linspace(-1, 1, 90)
            if kind == "wave":
                px, py = t * r * 1.25, np.sin(t * 2.4 * np.pi) * r * 0.3
            elif kind == "zig":
                k = np.linspace(-1, 1, 7)
                px, py = k * r * 1.15, np.where(np.arange(7) % 2, 1, -1) * r * 0.32
            elif kind == "triangle":
                a = np.array([0, 2, 4, 6]) * np.pi / 3
                px, py = np.cos(a) * r * 0.75, np.sin(a) * r * 0.75
            elif kind == "ring":
                a = np.linspace(0, 2 * np.pi, 60)
                px, py = np.cos(a) * r * 0.55, np.sin(a) * r * 0.55
            else:
                g = np.array([-1, 0, 1])
                px, py = (np.repeat(g, 3) * r * 0.42, np.tile(g, 3) * r * 0.42)
            qx, qy = px * np.cos(turn) - py * np.sin(turn), px * np.sin(turn) + py * np.cos(turn)

            def draw(ox, oy, qx=qx, qy=qy, kind=kind, color=color, cx=cx, cy=cy):
                pts = [(float(cx + ox + a), float(cy + oy + b)) for a, b in zip(qx, qy)]
                w = int(cell * 0.055)
                if kind == "dots":
                    for a, b in pts:
                        d.ellipse([a - w * .6, b - w * .6, a + w * .6, b + w * .6], fill=color)
                elif kind == "triangle" and (row + col) % 2:
                    d.polygon(pts, fill=color)
                else:
                    d.line(pts, fill=color, width=w, joint="curve")
                    for a, b in (pts[0], pts[-1]):
                        d.ellipse([a - w / 2, b - w / 2, a + w / 2, b + w / 2], fill=color)
            everywhere(draw)
    img = np.asarray(im.resize((s, s), Image.LANCZOS), dtype=float) / 255
    return {"paper_squiggles.jpg": paper(img, 42)}


def wood_panel():
    s, metres = 1024, 1.2
    rng = np.random.default_rng(51)
    widths = np.array([0.2, 0.13, 0.17, 0.1, 0.2, 0.13, 0.15, 0.12])
    edges = np.concatenate([[0], np.cumsum(widths)]) / widths.sum()
    x = (np.arange(s) + 0.5) / s
    img = np.zeros((s, s, 3))
    groove = np.minimum.reduce([np.minimum(np.abs(x - e), 1 - np.abs(x - e)) for e in edges]) * metres
    for i in range(len(widths)):
        cols = (x >= edges[i]) & (x < edges[i + 1])
        # one plank's grain: bands bent slowly along its length, and pores drawn out along it
        bend = noise(s, 60 + i, 2.2, (6.0, 1.0))
        y_grain = noise(s, 80 + i, 1.0, (26.0, 1.0))
        rings = np.sin((x[None, :] * metres * 95 + bend * 1.6) * 2 * np.pi * 0.35)
        tone = 1.0 + rng.uniform(-0.1, 0.1) + 0.09 * rings + 0.07 * y_grain
        plank = np.array([0.47, 0.3, 0.17]) * tone[..., None] ** np.array([0.9, 1.05, 1.25])
        img[:, cols] = plank[:, cols]
    dark = np.clip(1 - groove / 0.0035, 0, 1)
    img *= (1 - 0.72 * dark)[None, :, None]
    height = -0.0035 * dark[None, :] * np.ones((s, 1)) + 0.00004 * noise(s, 90, 1.0, (26.0, 1.0))
    return {"wood_panel.jpg": img, "wood_panel_normal.png": normal_map(height, metres)}


def _brick(size=1024):
    """Running bond, four bricks across and twelve courses up in 81.28 cm: a US modular brick, 8 x 2 2/3 in with its joint."""
    metres, across, courses, joint = 0.8128, 4, 12, 0.0095
    y, x = (np.mgrid[0:size, 0:size] + 0.5) / size
    row = np.floor(y * courses).astype(int)
    u = (x * across + 0.5 * (row % 2)) % across
    col = np.floor(u).astype(int)
    w, h = metres / across, metres / courses
    fx, fy = (u - col - 0.5) * w, (y * courses - row - 0.5) * h
    wobble = 0.0011 * noise(size, 101, 1.5)
    edge = np.minimum(w / 2 - joint / 2 - np.abs(fx), h / 2 - joint / 2 - np.abs(fy)) + wobble
    face = np.clip(edge / 0.0025, 0, 1)
    rng = np.random.default_rng(102)
    each = rng.uniform(-1, 1, (courses, across, 3))[row, col]
    rough, fine = noise(size, 103, 1.3), noise(size, 104, 0.5)
    height = 0.006 * face ** 0.6 + 0.0005 * rough * face + 0.00018 * fine
    return metres, face, each, rough, fine, height


def brick():
    metres, face, each, rough, fine, height = _brick()
    red = np.array([0.5, 0.24, 0.18]) * (1 + 0.17 * each[..., :1] + np.array([0.02, 0.05, 0.05]) * each[..., 1:2])
    red = red * (1 + 0.07 * rough + 0.05 * fine)[..., None]
    mortar = np.array([0.6, 0.57, 0.53]) * (1 + 0.05 * rough + 0.05 * fine)[..., None]
    white = np.array([0.86, 0.85, 0.82]) * (1 + 0.012 * each[..., :1] + 0.014 * rough[..., None])
    white = white * (0.84 + 0.16 * face)[..., None]
    f = face[..., None]
    return {"brick.jpg": mortar + (red - mortar) * f, "brick_white.jpg": white, "brick_normal.png": normal_map(height, metres)}


def tile_checker():
    s = 1024
    y, x = (np.mgrid[0:s, 0:s] + 0.5) / s * 2
    dark = ((np.floor(x) + np.floor(y)) % 2)[..., None]
    veins = np.clip(1 - np.abs(noise(s, 111, 2.0)) * 9, 0, 1) * 0.5
    cloud = noise(s, 112, 1.8)
    light = np.array([0.87, 0.86, 0.82]) * (1 + 0.018 * cloud - 0.07 * veins)[..., None]
    black = np.array([0.1, 0.1, 0.11]) * (1 + 0.09 * cloud + 0.9 * veins)[..., None]
    img = light + (black - light) * dark
    seam = np.minimum(np.minimum(x % 1, 1 - x % 1), np.minimum(y % 1, 1 - y % 1)) * 0.3048
    return {"tile_checker.jpg": blend(img, (0.32, 0.31, 0.3), np.clip((0.0014 - seam) / 0.0007, 0, 1))}


FINISHES = {"paper_stripes": paper_stripes, "paper_diamonds": paper_diamonds, "paper_plaid": paper_plaid,
            "paper_squiggles": paper_squiggles, "wood_panel": wood_panel, "brick": brick, "tile_checker": tile_checker}
# swatch -> (its texture, how much of the tile it shows)
SWATCH_OF = {"paper_stripes": ("paper_stripes.jpg", 0.5), "paper_diamonds": ("paper_diamonds.jpg", 0.5),
             "paper_plaid": ("paper_plaid.jpg", 0.5), "paper_squiggles": ("paper_squiggles.jpg", 0.5),
             "wood_panel": ("wood_panel.jpg", 0.5), "brick_red": ("brick.jpg", 0.34),
             "brick_white": ("brick_white.jpg", 0.34), "tile_checker": ("tile_checker.jpg", 1.0)}


def means():
    for name in MEANS:
        a = np.asarray(Image.open(ASSETS / name).convert("RGB"), dtype=float) / 255
        lin = np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4).reshape(-1, 3).mean(0)
        srgb = np.where(lin <= 0.0031308, lin * 12.92, 1.055 * lin ** (1 / 2.4) - 0.055)
        print(name, "Color(%.3f, %.3f, %.3f)" % tuple(srgb))


def main():
    args = sys.argv[1:]
    if "--means" in args:
        return means()
    unknown = [a for a in args if a not in FINISHES]
    if unknown:
        sys.exit("no finish called %s; there are %s" % (", ".join(unknown), ", ".join(FINISHES)))
    OUT.mkdir(parents=True, exist_ok=True)
    SWATCHES.mkdir(parents=True, exist_ok=True)
    made = {}
    for name in args or FINISHES:
        for file, img in FINISHES[name]().items():
            im = Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8))
            im.save(OUT / file, **({"quality": 92} if file.endswith(".jpg") else {}))
            made[file] = im
            print("wrote", OUT / file, im.size)
    for swatch, (file, part) in SWATCH_OF.items():
        if file in made:
            im = made[file]
            px = int(im.width * part)
            im.crop((0, 0, px, px)).resize((SWATCH_PX, SWATCH_PX), Image.LANCZOS).save(SWATCHES / (swatch + ".png"))


if __name__ == "__main__":
    main()
