#!/usr/bin/env python3
"""Make the robot gamer's cameos on the menu's tiles: a rare moment when it crosses one tile.

    python Tools/art/gen_robot_cameos.py [--preview DIR] [--only NAME] [--scale N]

Now and then, on one tile of the page, the robot gamer (RetroXR-models' generic/robot-gamer, the
loading card's robot) goes by once, in a second or two, and is gone:

    jetski   rides a jet ski across the bottom of the tile, spray behind, a hop over a wave
    vine     swings across on a jungle vine hung from above the tile, legs kicking

Each cameo is drawn over the WHOLE tile, frame by frame, so its motion is pixel exact: a
horizontal strip of SIZE x SIZE frames, transparent but for the robot and its ride. The menu
plays it once over the tile's picture (Scripts/UI/spawn_menu/tile_cameo.gd), cut to the tile's
shape like a cover, and MenuTileStage picks the moment and the tile.

Writes RetroXR/Textures/tile_cameos/<name>.png and RetroXR/Scripts/UI/spawn_menu/tile_cameo_variants.gd,
the list the game reads: do not edit that by hand.
"""
import argparse
import math
import random
from pathlib import Path

from PIL import Image

SIZE = 128
ROOT = Path(__file__).resolve().parents[2]
TEX_DIR = ROOT / "RetroXR" / "Textures" / "tile_cameos"
VARIANTS_GD = ROOT / "RetroXR" / "Scripts" / "UI" / "spawn_menu" / "tile_cameo_variants.gd"
TAU = math.tau


def hexc(s):
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), 255)


PAL = {k: hexc(v) for k, v in {
    # the robot (the loading card's): one outline, white armor, blue-gray straps, green eyes
    "K": "#1b1626", "W": "#ffffff", "w": "#e4ebfa", "b": "#b9c5e0", "S": "#8090b3", "s": "#55628a",
    "D": "#3b3f57", "G": "#5cf0b8", "g": "#1cc98e", "L": "#c9ffe9", "E": "#053b2c",
    # jet ski and water
    "hull": "#f4f4f6", "hullS": "#c9ccd6", "red": "#e0503c", "redS": "#a8382c", "seat": "#2e2833",
    "under": "#3b3f57", "bar": "#55628a",
    "wat": "#2f7fd0", "watD": "#215ea6", "crest": "#9ad8ff", "foam": "#ffffff",
    # vine
    "vine": "#3f7a3a", "vineD": "#2c5a2a", "leaf": "#6aa84f", "leafL": "#9ad46a",
}.items()}


class Canvas:
    def __init__(self, w=SIZE, h=SIZE):
        self.img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.px = self.img.load()
        self.w, self.h = w, h

    def set(self, x, y, c):
        x, y = int(math.floor(x)), int(math.floor(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[x, y] = PAL[c] if isinstance(c, str) else c

    def rect(self, x0, y0, x1, y1, c):
        for y in range(int(y0), int(y1) + 1):
            for x in range(int(x0), int(x1) + 1):
                self.set(x, y, c)

    def ellipse(self, cx, cy, rx, ry, c):
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                if ((x + 0.5 - cx) / (rx + 0.3)) ** 2 + ((y + 0.5 - cy) / (ry + 0.3)) ** 2 <= 1.0:
                    self.set(x, y, c)

    def poly(self, pts, c):
        ys = [p[1] for p in pts]
        xs = [p[0] for p in pts]
        for y in range(int(min(ys)) - 1, int(max(ys)) + 2):
            for x in range(int(min(xs)) - 1, int(max(xs)) + 2):
                px, py = x + 0.5, y + 0.5
                inside = False
                j = len(pts) - 1
                for i in range(len(pts)):
                    xi, yi = pts[i]
                    xj, yj = pts[j]
                    if (yi > py) != (yj > py) and px < (xj - xi) * (py - yi) / (yj - yi) + xi:
                        inside = not inside
                    j = i
                if inside:
                    self.set(x, y, c)

    def line(self, x0, y0, x1, y1, c):
        n = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 1
        for k in range(n + 1):
            t = k / n
            self.set(round(x0 + (x1 - x0) * t), round(y0 + (y1 - y0) * t), c)

    def outline(self, c="K"):
        src = self.img.copy().load()
        for y in range(self.h):
            for x in range(self.w):
                if src[x, y][3]:
                    continue
                if any(0 <= x + dx < self.w and 0 <= y + dy < self.h and src[x + dx, y + dy][3]
                       for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    self.px[x, y] = PAL[c]
        return self


def rrect(cv, x0, y0, x1, y1, r, c):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            cx = min(max(x, x0 + r), x1 - r)
            cy = min(max(y, y0 + r), y1 - r)
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r + 0.5:
                cv.set(x, y, c)


def robot_head(cv, x, y, blink=False, happy=False):
    """The head turned to the right, 13 x 8: the headset shell, an ear pad, one green eye."""
    rrect(cv, x, y, x + 12, y + 7, 2, "W")
    for xx in range(x, x + 13):
        if cv.px[xx, y + 7][3] if 0 <= xx < cv.w and 0 <= y + 7 < cv.h else False:
            cv.set(xx, y + 7, "w")
    cv.rect(x + 1, y + 2, x + 2, y + 5, "S")
    if happy:
        # ^ eyes: it is having the time of its life
        cv.set(x + 8, y + 4, "G"); cv.set(x + 9, y + 3, "G"); cv.set(x + 10, y + 4, "G")
        cv.set(x + 9, y + 2, "L")
    elif blink:
        cv.rect(x + 8, y + 4, x + 10, y + 4, "g")
    else:
        cv.rect(x + 8, y + 2, x + 10, y + 5, "G")
        cv.rect(x + 8, y + 4, x + 10, y + 5, "g")
        cv.set(x + 9, y + 2, "L")


# ── the jet ski ───────────────────────────────────────────────────────────────

JET_FRAMES = 48
JET_FPS = 12


def jetski_frame(i):
    """Frame i of the ride: in from the left along the bottom, a hop in the middle, out right."""
    t = i / (JET_FRAMES - 1)
    cv = Canvas()
    water_y = 104
    x = -48 + (SIZE + 96) * t
    bob = round(1.2 * math.sin(TAU * i / 4))
    # the hop: up over a wave a little past the middle, down with a splash
    hop_t = (t - 0.55) / 0.11
    hop = 0 if abs(hop_t) >= 1 else round(13 * (1 - hop_t * hop_t))
    y = water_y - 3 + bob - hop
    nose_down = 1 if 0 < hop_t < 1 else (-1 if -1 < hop_t < 0 else 0)

    # the water it rides on: a patch of sea that goes with it, crests rolling back
    for k in range(-30, 26):
        ww = water_y + round(1.2 * math.sin(TAU * (k / 14 + i / 6)))
        fade = 1.0 - max(0, -k - 18) / 12.0
        if fade <= 0:
            continue
        cv.set(x + k, ww, "crest" if (k + i) % 5 == 0 else "wat")
        cv.set(x + k, ww + 1, "wat")
        if abs(k) < 20:
            cv.set(x + k, ww + 2, "watD")
        if abs(k) < 12:
            cv.set(x + k, ww + 3, "watD")
    # the wake: two white lines trailing behind, broken up
    for k in range(6, 34):
        if (k + i * 2) % 7 < 4:
            cv.set(x - k, water_y + (k // 12), "foam")
    # spray from the stern, a fan of drops thrown up and back
    r = random.Random(i)
    for d in range(7 if hop == 0 else 3):
        age = ((i * 0.37 + d / 7) % 1.0)
        sx = x - 14 - age * 16 - r.random() * 2
        sy = water_y - 2 - math.sin(age * math.pi) * (6 + d % 3 * 2)
        cv.set(sx, sy, "foam" if d % 2 else "crest")
    # a splash when it lands
    if 0.95 < hop_t < 1.9:
        k = hop_t - 0.95
        for side in (-1, 1):
            for d in range(4):
                cv.set(x + side * (6 + d * 3 + k * 6), water_y - 1 - (4 - d) * (1.2 - k * 0.6), "foam")

    # the jet ski, facing right
    ski = Canvas(40, 20)
    ski.poly([(2, 12), (30, 12), (37, 9), (33, 15), (6, 16)], "hull")
    ski.poly([(6, 15), (33, 15), (31, 17), (8, 17)], "under")
    ski.rect(8, 13, 31, 13, "red")
    ski.rect(8, 14, 30, 14, "redS")
    ski.rect(4, 15, 32, 15, "hullS")
    ski.rect(9, 10, 20, 11, "seat")
    ski.line(26, 11, 29, 6, "bar")
    ski.rect(27, 6, 30, 6, "bar")
    # the robot, sitting, leaning into the ride, its hand on the bar
    robot_head(ski, 10, 0, happy=(0.45 < t < 0.75))
    rrect(ski, 12, 7, 19, 11, 1, "W")
    ski.rect(19, 7, 19, 10, "w")
    ski.line(18, 9, 27, 7, "S")
    ski.rect(17, 11, 23, 12, "W")
    ski.rect(22, 12, 23, 13, "D")
    ski.outline()
    if nose_down:
        ski.img = ski.img.rotate(-6 * nose_down, resample=Image.NEAREST, center=(20, 14))
    cv.img.alpha_composite(ski.img, (int(x) - 20, int(y) - 14))
    return cv.img


# ── the vine ──────────────────────────────────────────────────────────────────

VINE_FRAMES = 48
VINE_FPS = 12
# Hung high above the tile, long, so the bottom of the swing comes down past the middle
ANCHOR = (64, -72)
VINE_LEN = 150
SWING = math.radians(52)


def hanging_robot(kick, trail):
    """The robot hanging from both hands, upright, 20 x 28: the hands at (10, 1).

    It stays upright (turning pixel art scrambles it); its legs trail `trail` pixels behind the swing
    and kick by `kick`.
    """
    cv = Canvas(20, 28)
    # arms up to the grip
    cv.line(7, 12, 9, 2, "S")
    cv.line(13, 12, 11, 2, "s")
    cv.rect(9, 0, 11, 2, "W")
    robot_head(cv, 3, 3)
    rrect(cv, 6, 11, 13, 17, 1, "W")
    cv.rect(13, 11, 13, 16, "w")
    # legs, kicking for more swing, swept back
    for side, k in ((-1, kick), (1, -kick)):
        lx = 9 + side * 2
        fx = lx + k + trail
        cv.line(lx, 18, fx, 23, "W" if side > 0 else "w")
        cv.rect(fx - 1, 24, fx + 1, 24, "D")
    return cv.outline().img


def vine_frame(i):
    """Frame i of the swing: in from high on the left, through the bottom of the arc, out high right."""
    t = i / (VINE_FRAMES - 1)
    cv = Canvas()
    # half a pendulum's way (fastest at the bottom), half steady: a pendulum alone spends
    # most of its time slowing at the ends, and the ends are outside the tile
    theta = -SWING * (0.5 * math.cos(math.pi * t) + 0.5 * (1.0 - 2.0 * t))
    ex = ANCHOR[0] + VINE_LEN * math.sin(theta)
    ey = ANCHOR[1] + VINE_LEN * math.cos(theta)
    # the vine from above the tile down to its hands, leaves along it
    n = VINE_LEN
    for k in range(n):
        f = k / n
        vx = ANCHOR[0] + (ex - ANCHOR[0]) * f
        vy = ANCHOR[1] + (ey - ANCHOR[1]) * f
        # it bows a little behind the swing
        bow = math.sin(f * math.pi) * 3 * math.sin(theta * 2)
        vx -= bow * math.cos(theta)
        cv.set(vx, vy, "vine")
        cv.set(vx + 1, vy, "vineD")
        if k % 11 == 5 and 0.1 < f < 0.95:
            side = 1 if (k // 11) % 2 else -1
            cv.set(vx + side * 2, vy, "leaf")
            cv.set(vx + side * 3, vy - 1, "leaf")
            cv.set(vx + side * 2, vy - 1, "leafL")
    kick = round(1.5 * math.sin(TAU * i / 6))
    # legs swept back from the way it is going: most at the bottom, where it is fastest
    trail = -round(3 * math.sin(math.pi * t))
    body = hanging_robot(kick, trail)
    cv.img.alpha_composite(body, (int(ex) - 10, int(ey) - 1))
    return cv.img


CAMEOS = [
    ("jetski", jetski_frame, JET_FRAMES, JET_FPS),
    ("vine", vine_frame, VINE_FRAMES, VINE_FPS),
]


def write_variants():
    lines = [
        "## The robot gamer's cameos on the menu's tiles (tile_cameo.gd, MenuTileStage).",
        "## GENERATED by Tools/art/gen_robot_cameos.py: do not edit, run it.",
        "##",
        "## sheet: a horizontal strip of `frames` frames, each SIZE square, played once at `fps`",
        "## over the whole tile.",
        "extends RefCounted",
        "",
        f"const SIZE := {SIZE}",
        "",
        "const ALL := [",
    ]
    for name, _, n, fps in CAMEOS:
        lines.append(f'\t{{"name": "{name}", "sheet": "res://Textures/tile_cameos/{name}.png", '
                     f'"frames": {n}, "fps": {fps}}},')
    lines.append("]")
    VARIANTS_GD.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    print("wrote", VARIANTS_GD.relative_to(ROOT))


def preview(name, frames, fps, folder, scale):
    """Over a stand-in tile: the menu's gray, a block where the thing stands."""
    folder.mkdir(parents=True, exist_ok=True)
    out = []
    for f in frames + [Image.new("RGBA", (SIZE, SIZE))] * fps:
        bg = Image.new("RGBA", (SIZE, SIZE), (34, 37, 44, 255))
        block = Image.new("RGBA", (78, 96), (186, 184, 196, 255))
        bg.alpha_composite(block, (25, 16))
        bg.alpha_composite(f)
        out.append(bg.convert("RGB").resize((SIZE * scale, SIZE * scale), Image.NEAREST))
    board = Image.new("RGB", (out[0].width * 6, out[0].height))
    for k, o in enumerate(out[::max(1, len(out) // 6)][:6]):
        board.paste(o, (k * out[0].width, 0))
    pal = board.quantize(colors=255, method=Image.MEDIANCUT)
    q = [o.quantize(palette=pal, dither=Image.NONE) for o in out]
    q[0].save(folder / f"cameo_{name}.gif", save_all=True, append_images=q[1:],
              duration=1000 // fps, loop=0)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", type=Path, help="also write a GIF per cameo into this folder")
    ap.add_argument("--only", help="build just this cameo")
    ap.add_argument("--scale", type=int, default=3)
    args = ap.parse_args()
    TEX_DIR.mkdir(parents=True, exist_ok=True)
    for name, make, n, fps in CAMEOS:
        if args.only and name != args.only:
            continue
        frames = [make(i) for i in range(n)]
        # it comes in from outside the tile and leaves it: nothing of it on the first or last frame
        assert frames[0].getbbox() is None or frames[0].getbbox()[2] <= 2 or name == "vine", name
        sheet = Image.new("RGBA", (SIZE * n, SIZE), (0, 0, 0, 0))
        for k, f in enumerate(frames):
            sheet.paste(f, (k * SIZE, 0))
        sheet.save(TEX_DIR / f"{name}.png", optimize=True)
        print(f"{name}: {n} frames at {fps} fps ({n / fps:.1f} s)")
        if args.preview:
            preview(name, frames, fps, args.preview, args.scale)
    write_variants()


if __name__ == "__main__":
    main()
