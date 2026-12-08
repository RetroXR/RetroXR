#!/usr/bin/env python3
"""Make the robot gamer's cameos on the menu's tiles: a rare moment when it crosses one tile.

    python Tools/art/gen_robot_cameos.py [--preview DIR] [--only NAME[,NAME...]] [--scale N]

Now and then, in one tile of the page, the robot gamer (RetroXR-models' generic/robot-gamer, the
loading card's robot) goes by once, in a few seconds, and is gone: on a jet ski, swinging on a
vine, under a bunch of balloons, in a soap bubble... (CAMEOS at the bottom lists them all).
The game shows it BEHIND the tile's thing: on a card at the back of the thing's box, or under
the tile's picture (Scripts/UI/spawn_menu/tile_cameo.gd); MenuTileStage picks the moment.

Each cameo is drawn over the WHOLE tile, frame by frame, so its motion is pixel exact: SIZE x
SIZE frames, transparent but for the robot and its ride, laid out COLS across in a sheet. Every
cameo starts and ends with an empty frame (it comes in from outside the tile and leaves it):
the script checks that. A wide tile shows the bottom of the square, a tall one its middle
(MenuTileStage.crop_for), so the ground is near the bottom and a cameo that flies keeps to the
middle rows.

Writes RetroXR/Textures/tile_cameos/<name>.png and RetroXR/Scripts/UI/spawn_menu/tile_cameo_variants.gd,
the list the game reads: do not edit that by hand.
"""
import argparse
import math
import random
from pathlib import Path

import numpy as np
from PIL import Image

SIZE = 128
COLS = 8
FPS = 12
ROOT = Path(__file__).resolve().parents[2]
TEX_DIR = ROOT / "RetroXR" / "Textures" / "tile_cameos"
VARIANTS_GD = ROOT / "RetroXR" / "Scripts" / "UI" / "spawn_menu" / "tile_cameo_variants.gd"
TAU = math.tau
# Where things stand: near the bottom, which every tile shows.
GROUND = 112


def hexc(s):
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), 255)


PAL = {k: hexc(v) for k, v in {
    # the robot (the loading card's): one outline, white armor, blue-gray straps, green eyes
    "K": "#1b1626", "W": "#ffffff", "w": "#e4ebfa", "b": "#b9c5e0", "S": "#8090b3", "s": "#55628a",
    "D": "#3b3f57", "G": "#5cf0b8", "g": "#1cc98e", "L": "#c9ffe9", "E": "#053b2c",
    # rides and things
    "hull": "#f4f4f6", "hullS": "#c9ccd6", "red": "#e0503c", "redS": "#a8382c", "seat": "#2e2833",
    "under": "#3b3f57", "bar": "#55628a", "metal": "#a9b3c8", "rubber": "#2b2a33",
    "wat": "#2f7fd0", "watD": "#215ea6", "crest": "#9ad8ff", "foam": "#ffffff",
    "vine": "#3f7a3a", "vineD": "#2c5a2a", "leaf": "#6aa84f", "leafL": "#9ad46a",
    "wood": "#b0743f", "woodD": "#7a4a26", "woodL": "#d39a5e",
    "yel": "#ffd35a", "yelS": "#d9a52c", "blue": "#4a8ff0", "blueS": "#2f62b8", "grn": "#5fcf6a",
    "grnS": "#3a9a48", "pink": "#ff8fc8", "pinkS": "#d9619f", "purp": "#7b4bb8", "purpS": "#55318a",
    "gold": "#ffcc4d", "orng": "#ff9a3c", "orngS": "#d06a1c",
    "fy": "#fff3a0", "fo": "#ffb03a", "fr": "#ff5a2a",
    "smoke": "#c8ccd8", "smokeD": "#9aa0b2", "dust": "#d8c8a8",
    "snow": "#f4f8ff", "snowS": "#c9d6ea", "cloud": "#ffffff", "cloudS": "#d6dff0",
    "card": "#c8955a", "cardD": "#8f6236", "tape": "#ead7ab",
    "glass": "#9fe3ff", "glassL": "#eafcff", "rope": "#d9c7a0", "string": "#d4dae8",
    "slug": "#b5e08a", "slugD": "#82b25f", "shell": "#d0843f", "shellD": "#8a4f22",
    "cartG": "#9a9aa6", "cartS": "#6f6f7c", "cartL": "#c4c4ce",
    "zz": "#cfe0ff",
}.items()}


# ── drawing ───────────────────────────────────────────────────────────────────

class Canvas:
    def __init__(self, w=SIZE, h=SIZE):
        self.img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.px = self.img.load()
        self.w, self.h = w, h

    def set(self, x, y, c):
        x, y = int(math.floor(x)), int(math.floor(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[x, y] = PAL[c] if isinstance(c, str) else c

    def get(self, x, y):
        x, y = int(math.floor(x)), int(math.floor(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.px[x, y]
        return (0, 0, 0, 0)

    def rect(self, x0, y0, x1, y1, c):
        for y in range(int(math.floor(y0)), int(math.floor(y1)) + 1):
            for x in range(int(math.floor(x0)), int(math.floor(x1)) + 1):
                self.set(x, y, c)

    def ellipse(self, cx, cy, rx, ry, c, half=None):
        """Filled; half 'top' or 'bottom' for half of it."""
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            if half == "top" and y + 0.5 > cy:
                continue
            if half == "bottom" and y + 0.5 < cy:
                continue
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                if ((x + 0.5 - cx) / (rx + 0.3)) ** 2 + ((y + 0.5 - cy) / (ry + 0.3)) ** 2 <= 1.0:
                    self.set(x, y, c)

    def ring(self, cx, cy, r, width, color_at):
        """A ring, its color by angle: color_at(angle) -> palette key."""
        for y in range(int(cy - r) - 2, int(cy + r) + 3):
            for x in range(int(cx - r) - 2, int(cx + r) + 3):
                d = math.hypot(x + 0.5 - cx, y + 0.5 - cy)
                if r - width <= d <= r:
                    self.set(x, y, color_at(math.atan2(y + 0.5 - cy, x + 0.5 - cx)))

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

    def line(self, x0, y0, x1, y1, c, every=1, keep=None):
        """A line; every > 1 dots it, keep(k) -> bool picks which of its pixels show."""
        n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        seen = set()
        for k in range(n + 1):
            t = k / n
            p = (round(x0 + (x1 - x0) * t), round(y0 + (y1 - y0) * t))
            if p in seen:
                continue
            seen.add(p)
            if k % every == 0 and (keep is None or keep(len(seen))):
                self.set(p[0], p[1], c)

    def paste(self, img, x, y):
        self.img.alpha_composite(img, (int(math.floor(x)), int(math.floor(y))))

    def outline(self, c="K"):
        """A one-pixel outline round everything drawn, in the four directions."""
        a = np.array(self.img)
        solid = a[:, :, 3] > 0
        near = np.zeros_like(solid)
        near[1:, :] |= solid[:-1, :]
        near[:-1, :] |= solid[1:, :]
        near[:, 1:] |= solid[:, :-1]
        near[:, :-1] |= solid[:, 1:]
        edge = near & ~solid
        a[edge] = PAL[c]
        self.img = Image.fromarray(a, "RGBA")
        self.px = self.img.load()
        return self


class Frame:
    """A frame built in layers, each outlined or not, put together in order."""

    def __init__(self):
        self.layers = []

    def layer(self, outlined=True):
        cv = Canvas()
        self.layers.append((cv, outlined))
        return cv

    def image(self):
        out = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
        for cv, outlined in self.layers:
            if outlined:
                cv.outline()
            out.alpha_composite(cv.img)
        return out


def rrect(cv, x0, y0, x1, y1, r, c):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            cx = min(max(x, x0 + r), x1 - r)
            cy = min(max(y, y0 + r), y1 - r)
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r + 0.5:
                cv.set(x, y, c)


def lerp(a, b, t):
    return a + (b - a) * t


def ease(t):
    return t * t * (3 - 2 * t)


# ── the robot ─────────────────────────────────────────────────────────────────
#
# Drawn facing right on its own 48 x 48 canvas, the top-left of its head at (HX, HY), then
# outlined, and mirrored for one facing left. It is put by the middle of its body (x) and the
# top of its head (y): place(). From the top of the head: the head 8 tall, the body to +12
# (the hips), the feet at +18 standing.

HX, HY = 17, 12
BODY_X = HX + 5.5


def robot_head(cv, x, y, eye="open"):
    """The head turned to the right, 13 x 8: the headset shell, an ear pad, one green eye."""
    rrect(cv, x, y, x + 12, y + 7, 2, "W")
    for xx in range(x + 1, x + 12):
        cv.set(xx, y + 7, "w")
    cv.rect(x + 1, y + 2, x + 2, y + 5, "S")
    if eye == "happy":
        # ^: it is having the time of its life
        cv.set(x + 8, y + 4, "G"); cv.set(x + 9, y + 3, "G"); cv.set(x + 10, y + 4, "G")
        cv.set(x + 9, y + 2, "L")
    elif eye in ("blink", "closed"):
        cv.rect(x + 8, y + 4, x + 10, y + 4, "g")
    elif eye == "wide":
        cv.rect(x + 7, y + 1, x + 10, y + 5, "G")
        cv.rect(x + 7, y + 4, x + 10, y + 5, "g")
        cv.set(x + 8, y + 2, "L"); cv.set(x + 9, y + 2, "L")
    elif eye == "down":
        cv.rect(x + 8, y + 3, x + 10, y + 6, "G")
        cv.rect(x + 8, y + 5, x + 10, y + 6, "g")
        cv.set(x + 9, y + 3, "L")
    else:
        cv.rect(x + 8, y + 2, x + 10, y + 5, "G")
        cv.rect(x + 8, y + 4, x + 10, y + 5, "g")
        cv.set(x + 9, y + 2, "L")


def robot(eye="open", arms=((-2, 4), (2, 4)), legs=((-1, 6), (1, 6)), feet="shoe", scarf=None,
          flip=False):
    """The robot: `arms` (back, front) and `legs` (back, front) as where each hand and foot is
    from its shoulder or hip; `feet` 'shoe' or 'skate'; `scarf` a flap (dx, dy) behind its neck."""
    cv = Canvas(48, 48)
    hx, hy = HX, HY
    shoulders = ((hx + 4, hy + 9), (hx + 7, hy + 9))
    hips = ((hx + 4, hy + 12), (hx + 7, hy + 12))

    def arm(i, c):
        sx, sy = shoulders[i]
        ex, ey = sx + arms[i][0], sy + arms[i][1]
        cv.line(sx, sy, ex, ey, c)
        cv.set(ex, ey, "W")

    def leg(i, c):
        sx, sy = hips[i]
        ex, ey = sx + legs[i][0], sy + legs[i][1]
        cv.line(sx, sy, ex, ey, c)
        cv.line(sx + 1, sy, ex + 1, ey, c)
        if feet == "skate":
            cv.rect(ex - 1, ey, ex + 2, ey, "red")
            cv.set(ex - 1, ey + 1, "D"); cv.set(ex + 2, ey + 1, "D")
        else:
            cv.rect(ex, ey, ex + 2, ey, "D")

    arm(0, "s")
    leg(0, "w")
    if scarf is not None:
        dx, dy = scarf
        cv.line(hx + 3, hy + 8, hx + 3 + dx, hy + 8 + dy, "red")
        cv.line(hx + 3, hy + 9, hx + 3 + dx, hy + 9 + dy, "redS")
    rrect(cv, hx + 2, hy + 7, hx + 9, hy + 12, 1, "W")
    cv.rect(hx + 9, hy + 8, hx + 9, hy + 11, "w")
    cv.set(hx + 5, hy + 10, "G")
    leg(1, "W")
    if scarf is not None:
        cv.rect(hx + 2, hy + 8, hx + 9, hy + 8, "red")
    robot_head(cv, hx, hy, eye)
    arm(1, "S")
    cv.outline()
    img = cv.img
    if flip:
        img = img.transpose(Image.FLIP_LEFT_RIGHT)
    return img, flip


def place(cv, sprite, x, y):
    """Put a robot() with the middle of its body at x, the top of its head at y."""
    img, flip = sprite
    bx = (47 - BODY_X) if flip else BODY_X
    cv.paste(img, x - bx, y - HY)


def hand_at(x, y, arm, flip=False, front=True):
    """Where a placed robot's hand is, for a string or a stick to meet it."""
    sx = (HX + 7 if front else HX + 4) - BODY_X
    dx = sx + arm[0]
    if flip:
        dx = -dx
    return x + dx, y + 9 + arm[1]


def walk_legs(i, period=4, stride=2):
    a = math.sin(TAU * i / period) * stride
    return ((-a, 6), (a, 6))


def walk_arms(i, period=4, swing=2):
    a = math.sin(TAU * i / period) * swing
    return ((a, 4), (-a, 4))


def bob(i, period=4):
    return -1 if (i % period) in (1, 3) else 0


# ── shared props ──────────────────────────────────────────────────────────────

def water(cv, x0, x1, y, i, deep=4, fade=10):
    """A patch of sea from x0 to x1 (its ends thinning out), crests rolling."""
    for xx in range(int(x0), int(x1) + 1):
        edge = min(xx - x0, x1 - xx)
        if edge < 0:
            continue
        ww = y + round(1.2 * math.sin(TAU * (xx / 14 + i / 6)))
        cv.set(xx, ww, "crest" if (xx + i) % 5 == 0 else "wat")
        for d in range(1, deep + 1):
            if edge >= d * fade / deep:
                cv.set(xx, ww + d, "wat" if d == 1 else "watD")


def puff(cv, x, y, r, c, seed=0):
    """A soft round puff, dithered at its edge."""
    rnd = random.Random(seed)
    for yy in range(int(y - r) - 1, int(y + r) + 2):
        for xx in range(int(x - r) - 1, int(x + r) + 2):
            d = math.hypot(xx + 0.5 - x, yy + 0.5 - y)
            if d <= r - 0.6 or (d <= r + 0.4 and rnd.random() < 0.5):
                cv.set(xx, yy, c)


def wheel(cv, cx, cy, r, angle, rim="rubber", spoke="metal"):
    for k in range(int(cy - r) - 1, int(cy + r) + 2):
        for j in range(int(cx - r) - 1, int(cx + r) + 2):
            d = math.hypot(j + 0.5 - cx, k + 0.5 - cy)
            if r - 1.3 <= d <= r + 0.2:
                cv.set(j, k, rim)
    for s in range(3):
        a = angle + s * TAU / 3
        cv.line(cx, cy, cx + (r - 1.5) * math.cos(a), cy + (r - 1.5) * math.sin(a), spoke)
    cv.set(cx, cy, "D")


def fading_line(cv, x0, y0, x1, y1, c, i, n, fade=4):
    """A line there for the cameo only: it comes and goes over `fade` frames, dithered."""
    k = min(i, n - 1 - i)
    if k <= 0:
        return
    if k >= fade:
        cv.line(x0, y0, x1, y1, c)
        return
    cv.line(x0, y0, x1, y1, c, keep=lambda m: (m * 7) % fade < k)


def speed_lines(cv, x, y, n, length, i, direction=1, c="string"):
    for k in range(n):
        yy = y + k * 4 - n * 2
        off = ((i * 3 + k * 5) % 8)
        x0 = x - direction * (4 + off)
        cv.line(x0, yy, x0 - direction * length, yy, c)


def sparkle(cv, x, y, i, c="yel"):
    if i % 4 < 2:
        cv.set(x, y, c); cv.set(x - 1, y, c); cv.set(x + 1, y, c); cv.set(x, y - 1, c); cv.set(x, y + 1, c)
    else:
        cv.set(x, y, "W")


def zee(cv, x, y, c="zz"):
    cv.rect(x, y, x + 2, y, c)
    cv.set(x + 1, y + 1, c)
    cv.rect(x, y + 2, x + 2, y + 2, c)


# ── the cameos ────────────────────────────────────────────────────────────────
# Each: f(i, n) -> the frame i of n (an RGBA image SIZE square).

def c_jetski(i, n):
    """Rides a jet ski along the bottom of the tile, spray behind, a hop over a wave."""
    t = i / (n - 1)
    f = Frame()
    sea = f.layer(False)
    water_y = 104
    x = -48 + (SIZE + 96) * t
    bob_ = round(1.2 * math.sin(TAU * i / 4))
    hop_t = (t - 0.55) / 0.11
    hop = 0 if abs(hop_t) >= 1 else round(13 * (1 - hop_t * hop_t))
    y = water_y - 3 + bob_ - hop
    nose_down = 1 if 0 < hop_t < 1 else (-1 if -1 < hop_t < 0 else 0)
    water(sea, x - 30, x + 25, water_y, i)
    for k in range(6, 34):
        if (k + i * 2) % 7 < 4:
            sea.set(x - k, water_y + (k // 12), "foam")
    r = random.Random(i)
    for d in range(7 if hop == 0 else 3):
        age = ((i * 0.37 + d / 7) % 1.0)
        sea.set(x - 14 - age * 16 - r.random() * 2, water_y - 2 - math.sin(age * math.pi) * (6 + d % 3 * 2),
                "foam" if d % 2 else "crest")
    if 0.95 < hop_t < 1.9:
        k = hop_t - 0.95
        for side in (-1, 1):
            for d in range(4):
                sea.set(x + side * (6 + d * 3 + k * 6), water_y - 1 - (4 - d) * (1.2 - k * 0.6), "foam")
    ski = Canvas(40, 20)
    ski.poly([(2, 12), (30, 12), (37, 9), (33, 15), (6, 16)], "hull")
    ski.poly([(6, 15), (33, 15), (31, 17), (8, 17)], "under")
    ski.rect(8, 13, 31, 13, "red")
    ski.rect(8, 14, 30, 14, "redS")
    ski.rect(4, 15, 32, 15, "hullS")
    ski.rect(9, 10, 20, 11, "seat")
    ski.line(26, 11, 29, 6, "bar")
    ski.rect(27, 6, 30, 6, "bar")
    robot_head(ski, 10, 0, "happy" if 0.45 < t < 0.75 else "open")
    rrect(ski, 12, 7, 19, 11, 1, "W")
    ski.rect(19, 7, 19, 10, "w")
    ski.line(18, 9, 27, 7, "S")
    ski.rect(17, 11, 23, 12, "W")
    ski.rect(22, 12, 23, 13, "D")
    ski.outline()
    img = ski.img
    if nose_down:
        img = img.rotate(-6 * nose_down, resample=Image.NEAREST, center=(20, 14))
    f.layer(False).paste(img, int(x) - 20, int(y) - 14)
    return f.image()


ANCHOR = (64, -72)
VINE_LEN = 150
SWING = math.radians(52)


def c_vine(i, n):
    """Swings across on a jungle vine hung from above the tile, legs kicking."""
    t = i / (n - 1)
    f = Frame()
    cv = f.layer(False)
    # half a pendulum's way (fastest at the bottom), half steady: a pendulum alone spends most
    # of its time slowing at the ends, and the ends are outside the tile
    theta = -SWING * (0.5 * math.cos(math.pi * t) + 0.5 * (1.0 - 2.0 * t))
    ex = ANCHOR[0] + VINE_LEN * math.sin(theta)
    ey = ANCHOR[1] + VINE_LEN * math.cos(theta)
    for k in range(VINE_LEN):
        fr = k / VINE_LEN
        vx = ANCHOR[0] + (ex - ANCHOR[0]) * fr
        vy = ANCHOR[1] + (ey - ANCHOR[1]) * fr
        bow = math.sin(fr * math.pi) * 3 * math.sin(theta * 2)
        vx -= bow * math.cos(theta)
        cv.set(vx, vy, "vine")
        cv.set(vx + 1, vy, "vineD")
        if k % 11 == 5 and 0.1 < fr < 0.95:
            side = 1 if (k // 11) % 2 else -1
            cv.set(vx + side * 2, vy, "leaf")
            cv.set(vx + side * 3, vy - 1, "leaf")
            cv.set(vx + side * 2, vy - 1, "leafL")
    kick = 1.5 * math.sin(TAU * i / 6)
    trail = -3 * math.sin(math.pi * t)
    # hung by both hands from the vine's end, its legs swept back from the way it goes
    body = robot(arms=((2, -8), (-1, -8)), legs=((-1 + kick + trail, 6), (1 - kick + trail, 6)))
    place(f.layer(False), body, ex, ey + 0)
    return f.image()


def c_skateboard(i, n):
    """Skates across the bottom, with an ollie in the middle."""
    t = i / (n - 1)
    f = Frame()
    x = lerp(-30, 158, t)
    u = (t - 0.45) / 0.15
    h = 12 * math.sin(math.pi * u) if 0 < u < 1 else 0
    tilt = 2 if 0 < u < 0.35 else 0
    by = GROUND + 2 - round(h)
    fx = f.layer(False)
    if h == 0:
        for k in range(3):
            puff(fx, x - 12 - k * 4 - (i % 3), GROUND + 1 - k, 1.2, "dust", seed=i + k)
    board = f.layer()
    board.rect(x - 8, by, x + 8, by, "red")
    board.rect(x - 8, by + 1, x + 8, by + 1, "redS")
    board.rect(x - 10, by - 1 - tilt, x - 9, by - tilt, "red")
    board.rect(x + 9, by - 1, x + 10, by, "red")
    for wx in (x - 6, x + 5):
        board.rect(wx, by + 2, wx + 1, by + 3, "rubber")
        board.set(wx + (i % 2), by + 2, "metal")
    body = robot(eye="happy" if h > 4 else "open", arms=((-6, -2), (5, -1)), legs=((-3, 6), (3, 6)))
    place(f.layer(False), body, x, by - 1 - 18)
    return f.image()


def c_jetpack(i, n):
    """Flies across on a jetpack, a wavy line, a trail of smoke puffs."""
    t = i / (n - 1)
    f = Frame()

    def at(tt):
        return lerp(-34, 198, tt), 56 + 9 * math.sin(TAU * tt * 1.5)

    x, y = at(t)
    smoke = f.layer(False)
    for k in range(1, 7):
        sx, sy = at(t - k * 0.025)
        puff(smoke, sx - 7, sy + 17 + k * 0.6, 0.8 + k * 0.35, "smoke" if k < 4 else "smokeD", seed=i * 7 + k)
    pack = f.layer()
    pack.rect(x - 9, y + 7, x - 6, y + 14, "metal")
    pack.rect(x - 9, y + 7, x - 9, y + 14, "S")
    pack.rect(x - 9, y + 6, x - 6, y + 6, "red")
    flame = f.layer(False)
    ln = 3 + (i % 3)
    for k in range(ln):
        c = "fy" if k == 0 else ("fo" if k < ln - 1 else "fr")
        flame.rect(x - 8, y + 15 + k, x - 7, y + 15 + k, c)
    body = robot(eye="happy", arms=((4, -1), (6, 0)), legs=((-4, 5), (-2, 6)))
    place(f.layer(False), body, x, y)
    return f.image()


def c_balloon(i, n):
    """Drifts up across the tile in a hot-air balloon, waving."""
    t = i / (n - 1)
    f = Frame()
    bx = lerp(-24, 150, t) + 2 * math.sin(TAU * t * 2)
    by = lerp(132, -38, t)
    env = f.layer()
    env.ellipse(bx, by, 13, 15, "red")
    for xx in range(int(bx - 14), int(bx + 15)):
        if ((xx - int(bx) + 2) // 4) % 2 == 0:
            for yy in range(int(by - 16), int(by + 16)):
                if env.get(xx, yy)[3]:
                    env.set(xx, yy, "yel")
    env.poly([(bx - 8, by + 11), (bx + 8, by + 11), (bx + 4, by + 18), (bx - 4, by + 18)], "red")
    env.set(bx - 7, by - 8, "W"); env.set(bx - 8, by - 6, "W"); env.set(bx - 6, by - 10, "W")
    ropes = f.layer(False)
    ropes.line(bx - 4, by + 18, bx - 6, by + 24, "rope")
    ropes.line(bx + 4, by + 18, bx + 6, by + 24, "rope")
    flame = f.layer(False)
    if i % 3:
        flame.set(bx, by + 18 + (i % 2), "fo"); flame.set(bx, by + 19, "fy")
    wave = (3, -6) if (i // 3) % 2 else (5, -4)
    place(f.layer(False), robot(eye="happy", arms=((-2, 3), wave)), bx, by + 15)
    basket = f.layer()
    basket.rect(bx - 7, by + 24, bx + 7, by + 30, "wood")
    basket.rect(bx - 7, by + 24, bx + 7, by + 24, "woodL")
    for xx in range(int(bx - 6), int(bx + 7), 3):
        basket.set(xx, by + 27, "woodD")
    return f.image()


def c_umbrella(i, n):
    """Floats down under an umbrella, swaying side to side."""
    t = i / (n - 1)
    f = Frame()
    y = lerp(-44, 150, t)
    x = 64 + 26 * math.sin(TAU * t * 1.1)
    arm = (1, -9)
    hx, hy = hand_at(x, y, arm)
    top = f.layer()
    cx, cy = hx, hy - 9
    top.ellipse(cx, cy, 13, 7, "red", half="top")
    for xx in range(int(cx - 13), int(cx + 14)):
        if ((xx - int(cx) + 13) // 5) % 2 == 1:
            for yy in range(int(cy - 8), int(cy) + 1):
                if top.get(xx, yy)[3]:
                    top.set(xx, yy, "W")
    top.set(cx, cy - 8, "D")
    stick = f.layer(False)
    stick.line(cx, cy, hx, hy + 1, "D")
    stick.set(hx - 1, hy + 2, "D")
    swing = 2 * math.sin(TAU * t * 2.2)
    place(f.layer(False), robot(arms=((-4, 2), arm), legs=((-1 + swing, 6), (1 + swing, 6))), x, y)
    return f.image()


def c_paper_plane(i, n):
    """Rides a big paper airplane across, a gentle swoop."""
    t = i / (n - 1)
    f = Frame()
    x = lerp(-44, 168, t)
    y = 54 + 10 * math.sin(TAU * t)
    lines = f.layer(False)
    speed_lines(lines, x - 16, y - 1, 3, 6, i)
    wave = (3, -6) if (i // 3) % 2 else (4, -4)
    place(f.layer(False), robot(eye="happy", arms=((5, 1), wave), legs=((5, 2), (6, 2))), x - 2, y - 18)
    plane = f.layer()
    plane.poly([(x + 18, y), (x - 15, y - 5), (x - 11, y + 1)], "W")
    plane.poly([(x + 18, y), (x - 11, y + 1), (x - 13, y + 5)], "w")
    plane.line(x - 11, y + 1, x + 17, y, "b")
    return f.image()


def c_surf(i, n):
    """Surfs a wave along the bottom of the tile."""
    t = i / (n - 1)
    f = Frame()
    x = lerp(-34, 178, t)
    sea = f.layer(False)

    def surface(xx):
        return 108 - 8 * math.exp(-((xx - x + 3) / 10.0) ** 2) + math.sin(TAU * (xx / 12 + i / 6))

    for xx in range(int(x - 40), int(x + 32)):
        edge = min(xx - (x - 40), (x + 32) - xx)
        sy = surface(xx)
        for yy in range(int(sy), 128):
            if yy - sy > min(edge * 0.6 + 2, 9):
                break
            sea.set(xx, yy, "crest" if yy == int(sy) else ("wat" if yy - sy < 3 else "watD"))
    for d in range(6):
        a = (i * 0.3 + d / 6) % 1
        sea.set(x - 10 - a * 10, surface(x - 6) - 3 - math.sin(a * math.pi) * 6, "foam")
    sy = surface(x)
    board = f.layer()
    board.poly([(x - 11, sy - 1), (x + 11, sy - 3), (x + 9, sy - 1), (x - 10, sy + 1)], "yel")
    board.line(x - 9, sy, x + 9, sy - 2, "orng")
    wob = math.sin(TAU * i / 8)
    place(f.layer(False), robot(eye="happy", arms=((-6, -2 + wob), (6, -2 - wob)), legs=((-3, 6), (3, 6))),
          x, sy - 3 - 18)
    return f.image()


def c_bicycle(i, n):
    """Pedals across on a little red bicycle."""
    t = i / (n - 1)
    f = Frame()
    x = lerp(-30, 158, t)
    a = x / 5.0
    gy = GROUND - 7
    bike = f.layer()
    wheel(bike, x - 10, gy, 7, a)
    wheel(bike, x + 10, gy, 7, a)
    frame_ = f.layer()
    seat = (x - 3, gy - 10)
    bars = (x + 7, gy - 13)
    crank = (x, gy)
    head_tube = (x + 6, gy - 8)
    for p, q in (((x - 10, gy), seat), (seat, crank), (crank, (x - 10, gy)), (seat, head_tube),
                 (head_tube, crank), (head_tube, (x + 10, gy)), (head_tube, bars)):
        frame_.line(p[0], p[1], q[0], q[1], "red")
        frame_.line(p[0], p[1] - 1, q[0], q[1] - 1, "red")
    frame_.rect(seat[0] - 2, seat[1] - 1, seat[0] + 1, seat[1] - 1, "seat")
    frame_.rect(bars[0], bars[1], bars[0] + 2, bars[1], "D")
    hy = seat[1] - 1 - 12
    hip = (x - 3 + 0.5, hy + 12)
    legs = []
    for k in (0, 1):
        pa = a * 2 + k * math.pi
        fx_, fy_ = crank[0] + 3 * math.cos(pa), crank[1] + 3 * math.sin(pa)
        legs.append((fx_ - hip[0], fy_ - hip[1] - 1))
    arm = (bars[0] - (x - 3 + 1.5), bars[1] - (hy + 9))
    place(f.layer(False), robot(arms=((arm[0] - 1, arm[1] + 1), arm), legs=tuple(legs)), x - 3, hy)
    return f.image()


def c_unicycle(i, n):
    """Wobbles across on a unicycle, right to left, arms going round."""
    t = i / (n - 1)
    f = Frame()
    x = lerp(152, -28, t)
    w = 2 * math.sin(TAU * t * 3)
    gy = GROUND - 5
    uni = f.layer()
    wheel(uni, x, gy, 6, -x / 6.0)
    post = f.layer(False)
    post.line(x, gy, x + w, gy - 12, "metal")
    post.rect(x + w - 2, gy - 13, x + w + 2, gy - 13, "seat")
    s = math.sin(TAU * t * 6)
    hy = gy - 13 - 12
    feet = ((-1 + 1.5 * s, 7), (1 - 1.5 * s, 7))
    place(f.layer(False), robot(eye="wide" if abs(w) > 1.6 else "open",
                                arms=((-5, -3 + 3 * s), (5, -3 - 3 * s)), legs=feet, flip=True), x + w, hy)
    return f.image()


def c_pogo(i, n):
    """Bounces across on a pogo stick, four hops."""
    t = i / (n - 1)
    f = Frame()
    x = lerp(-24, 152, t)
    u = (t * 4) % 1
    h = 16 * math.sin(math.pi * u)
    squash = 2 if u < 0.08 or u > 0.92 else 0
    fy = GROUND - 7 - h + squash
    hy = fy - 18
    fx = f.layer(False)
    if squash:
        puff(fx, x - 2, GROUND, 1.2, "dust", seed=i)
        puff(fx, x + 4, GROUND, 1.2, "dust", seed=i + 1)
    place(f.layer(False), robot(eye="happy" if h > 10 else "open", arms=((3, -2), (5, -2)),
                                legs=((-2, 6), (2, 6))), x, hy)
    stick = f.layer()
    sx = x + 3
    stick.rect(sx, hy + 6, sx + 1, fy + 1, "red")
    stick.rect(sx - 3, hy + 6, sx + 4, hy + 6, "D")
    for k in range(int(fy + 2), int(fy + 7 - squash)):
        stick.rect(sx, k, sx + 1, k, "metal" if k % 2 else "S")
    stick.rect(sx - 3, fy + 1, sx + 4, fy + 1, "D")
    stick.rect(sx, fy + 7 - squash, sx + 1, fy + 7 - squash, "rubber")
    return f.image()


def c_kite(i, n):
    """Runs across flying a kite, the kite high ahead, its tail waving."""
    t = i / (n - 1)
    f = Frame()
    x = lerp(-62, 186, t)
    kx, ky = x + 34, 34 + 5 * math.sin(TAU * t * 2)
    hy = GROUND - 18 + bob(i)
    arm = (3, -7)
    hx, hyy = hand_at(x, hy, arm)
    string = f.layer(False)
    steps = 20

    def pt(s):
        return lerp(hx, kx, s), lerp(hyy, ky + 8, s) + 6 * math.sin(math.pi * s)

    for k in range(steps):
        p, q = pt(k / steps), pt((k + 1) / steps)
        string.line(p[0], p[1], q[0], q[1], "string")
    tail = f.layer(False)
    for k in range(14):
        tx = kx - k * 0.6 + math.sin(TAU * (k / 8 - t * 4)) * 1.5
        tail.set(tx, ky + 8 + k, "pink")
        if k % 5 == 4:
            tail.rect(tx - 1, ky + 8 + k, tx + 1, ky + 8 + k, "yel")
    kite = f.layer()
    kite.poly([(kx, ky - 10), (kx + 7, ky - 2), (kx, ky + 8), (kx - 7, ky - 2)], "yel")
    kite.poly([(kx, ky - 10), (kx + 7, ky - 2), (kx, ky - 2)], "pink")
    kite.poly([(kx, ky + 8), (kx - 7, ky - 2), (kx, ky - 2)], "pink")
    kite.line(kx, ky - 9, kx, ky + 7, "woodD")
    kite.line(kx - 6, ky - 2, kx + 6, ky - 2, "woodD")
    place(f.layer(False), robot(eye="happy", arms=((-3, 3), arm), legs=walk_legs(i, 4, 3)), x, hy)
    return f.image()


def c_sled(i, n):
    """Sleds down across the tile, a red scarf flying, snow spraying."""
    t = i / (n - 1)
    f = Frame()
    x0, y0, x1, y1 = -30, 50, 204, 130
    x, y = lerp(x0, x1, t), lerp(y0, y1, t)
    ln = math.hypot(x1 - x0, y1 - y0)
    dx, dy = (x1 - x0) / ln, (y1 - y0) / ln
    snow = f.layer(False)
    # the track it leaves, down the slope behind it
    for k in range(4, 40):
        if (k + i) % 3:
            snow.set(x - dx * k, y - dy * k + 4, "snow" if k < 22 else "snowS")
    for k in range(5):
        a = (i * 0.4 + k / 5) % 1
        snow.set(x - 12 - a * 8, y - 2 - math.sin(a * math.pi) * 5, "snow")
    flap = (-5 - (i % 2), 1 + (i % 2))
    place(f.layer(False), robot(eye="happy", arms=((3, 2), (5, 1)), legs=((5, 3), (6, 3)), scarf=flap),
          x - 1, y - 14)
    sled = f.layer()
    # the sled laid along the slope, its runner curled up at the front
    def along(s, up):
        return (x + dx * s + dy * up, y + dy * s - dx * up)
    sled.poly([along(-10, 3), along(9, 3), along(9, 0), along(-10, 0)], "red")
    sled.line(*along(-10, 3), *along(9, 3), "redS")
    r0, r1 = along(-10, -2), along(10, -2)
    sled.line(r0[0], r0[1], r1[0], r1[1], "D")
    tip = along(12, 1)
    sled.line(r1[0], r1[1], tip[0], tip[1], "D")
    return f.image()


def c_roller_skates(i, n):
    """Skates right to left on roller skates, long strides."""
    t = i / (n - 1)
    f = Frame()
    x = lerp(154, -28, t)
    s = math.sin(TAU * i / 12)
    legs = ((-2 - 3 * max(s, 0), 6 - max(s, 0)), (1 + 3 * min(s, 0), 6 + min(s, 0)))
    place(f.layer(False), robot(arms=((-3 * s, 4), (3 * s, 4)), legs=legs, feet="skate", flip=True),
          x, GROUND - 20)
    return f.image()


def c_balloons(i, n):
    """Floats up through the tile holding a bunch of balloons, legs kicking."""
    t = i / (n - 1)
    f = Frame()
    y = lerp(188, -76, t)
    x = 48 + 22 * t + 10 * math.sin(TAU * t * 1.5)
    arm = (1, -9)
    hx, hyy = hand_at(x, y, arm)
    tops = [(-8, -21, "red"), (-1, -26, "yel"), (6, -22, "blue"), (-5, -15, "grn"), (3, -16, "pink")]
    strings = f.layer(False)
    balloons = f.layer()
    for k, (bx, byy, c) in enumerate(tops):
        bx += math.sin(TAU * (t * 2 + k / 5)) * 1.2
        cx, cy = hx + bx, hyy + byy
        strings.line(cx, cy + 5, hx, hyy, "string")
        balloons.ellipse(cx, cy, 4, 5, c)
        balloons.set(cx - 2, cy - 3, "W")
        balloons.set(cx, cy + 5, c)
    kick = 1.5 * math.sin(TAU * i / 6)
    place(f.layer(False), robot(eye="happy", arms=((-3, 1), arm), legs=((-1 + kick, 6), (1 - kick, 6))), x, y)
    return f.image()


def c_inner_tube(i, n):
    """Floats across in a swim ring, at its ease, eyes closed."""
    t = i / (n - 1)
    f = Frame()
    x = lerp(-40, 168, t)
    wy = 108
    b = round(math.sin(TAU * i / 12))
    sea = f.layer(False)
    water(sea, x - 34, x + 34, wy, i, fade=14)
    back = f.layer()
    back.ellipse(x, wy - 2 + b, 11, 4, "red", half="top")
    place(f.layer(False), robot(eye="closed", arms=((-2, -5), (-1, -5)), legs=((3, 3), (4, 3))),
          x - 1, wy - 18 + b)
    front = f.layer()
    front.ellipse(x, wy - 2 + b, 11, 4, "red", half="bottom")
    for k in range(-10, 11):
        if (k + 10) // 4 % 2 == 1:
            for yy in range(int(wy - 2 + b), int(wy + 3 + b)):
                if front.get(x + k, yy)[3]:
                    front.set(x + k, yy, "W")
    rip = f.layer(False)
    r = 13 + (i % 12) / 2
    rip.line(x - r, wy + 2, x - r + 3, wy + 2, "crest")
    rip.line(x + r - 3, wy + 2, x + r, wy + 2, "crest")
    return f.image()


def c_hang_glider(i, n):
    """Glides across under a striped hang glider, coming down a little."""
    t = i / (n - 1)
    f = Frame()
    x = lerp(-40, 168, t)
    y = 30 + 22 * t + 2 * math.sin(TAU * t * 2)
    wing = f.layer()
    pts = [(x + 17, y - 3), (x - 19, y - 11), (x - 15, y + 1)]
    wing.poly(pts, "blue")
    # stripes along it, back to front
    for yy in range(int(y - 12), int(y + 2)):
        for xx in range(int(x - 20), int(x + 18)):
            if wing.get(xx, yy)[3]:
                band = int((yy - (y - 11) - (xx - (x - 19)) * 0.22) // 3) % 3
                wing.set(xx, yy, ("blue", "yel", "red")[band])
    frame_ = f.layer(False)
    frame_.line(x - 1, y - 2, x - 6, y + 12, "metal")
    frame_.line(x - 1, y - 2, x + 4, y + 12, "metal")
    frame_.line(x - 6, y + 12, x + 4, y + 12, "metal")
    trail = -2 - math.sin(TAU * i / 8)
    place(f.layer(False), robot(eye="happy", arms=((-3, -6), (2, -6)), legs=((-4 + trail, 5), (-3 + trail, 6))),
          x - 1, y + 9)
    return f.image()


def c_hamster_ball(i, n):
    """Walks across inside a rolling clear ball."""
    t = i / (n - 1)
    f = Frame()
    x = lerp(-28, 156, t)
    r = 12
    cy = GROUND - r
    place(f.layer(False), robot(legs=walk_legs(i, 4, 2), arms=walk_arms(i)), x, GROUND - 2 - 18 + bob(i))
    glass = f.layer(False)
    glass.ring(x, cy, r, 1.4, lambda a: "glass")
    # a seam round the ball, turning as it rolls
    ang = x / r
    for k in range(-r + 2, r - 1):
        half = math.sqrt(max(r * r - k * k, 0)) - 1
        glass.set(x + half * math.cos(ang), cy + k, "glassL" if abs(k) < 4 else "glass")
    glass.set(x - 6, cy - 7, "W"); glass.set(x - 7, cy - 6, "W"); glass.set(x - 5, cy - 8, "W")
    return f.image()


def c_rowboat(i, n):
    """Rows a little boat across, right to left."""
    t = i / (n - 1)
    f = Frame()
    surge = math.sin(TAU * t * 4 - 0.5)
    x = lerp(172, -42, t) - surge * 2
    wy = 108
    sea = f.layer(False)
    water(sea, x - 34, x + 34, wy, i, fade=14)
    s = math.sin(TAU * t * 4)
    arm = (-4 + 3 * s, 2)
    hand = hand_at(x, wy - 20, arm, flip=True)
    oar_a = 0.6 + 0.5 * s
    tip = (hand[0] + 16 * math.cos(oar_a), hand[1] + 16 * math.sin(oar_a))
    place(f.layer(False), robot(arms=((arm[0] + 1, 3), arm), legs=((4, 3), (5, 3)), flip=True), x, wy - 20)
    oar = f.layer(False)
    oar.line(hand[0], hand[1], tip[0], tip[1], "woodD")
    oar.rect(tip[0] - 1, tip[1] - 1, tip[0] + 1, tip[1], "wood")
    if s > 0.6:
        for k in range(3):
            oar.set(tip[0] + k * 2 - 2, wy - 2 - k % 2, "foam")
    boat = f.layer()
    boat.poly([(x - 13, wy - 6), (x + 13, wy - 6), (x + 10, wy), (x - 9, wy)], "wood")
    boat.rect(x - 13, wy - 6, x + 13, wy - 6, "woodL")
    boat.line(x - 10, wy - 3, x + 11, wy - 3, "woodD")
    return f.image()


def c_magic_carpet(i, n):
    """Flies across on a rippling magic carpet, sparkles behind."""
    t = i / (n - 1)
    f = Frame()
    x = lerp(-38, 178, t)
    y = 58 + 9 * math.sin(TAU * t * 1.3)
    spark = f.layer(False)
    for k in range(4):
        sparkle(spark, x - 18 - k * 6 - (i % 4), y + 2 + ((k * 5 + i) % 5) - 2, i + k, "gold")
    place(f.layer(False), robot(eye="happy", arms=((4, 2), (5, -1)), legs=((4, 4), (5, 4))), x, y - 18)
    carpet = f.layer()

    def wave(k):
        return y + round(1.4 * math.sin(TAU * (k / 16 - t * 3)))

    for k in range(-14, 15):
        yk = wave(k)
        carpet.set(x + k, yk, "gold")
        carpet.set(x + k, yk + 1, "purp")
        carpet.set(x + k, yk + 2, "purpS" if (k + 14) % 4 == 0 else "purp")
        carpet.set(x + k, yk + 3, "gold")
    for k in (-15, 15):
        yk = wave(k)
        carpet.set(x + k, yk + 1, "gold"); carpet.set(x + k + (1 if k > 0 else -1), yk + 2, "gold")
    return f.image()


def c_cloud_nap(i, n):
    """Naps on a little cloud drifting across, z's rising."""
    t = i / (n - 1)
    f = Frame()
    x = lerp(-36, 164, t)
    y = 52
    nod = 1 if (i // 10) % 3 == 2 else 0
    place(f.layer(False), robot(eye="closed", arms=((3, 3), (4, 3)), legs=((5, 3), (6, 3))), x - 2, y - 17 + nod)
    cloud = f.layer()
    for cx, cy, r in ((-10, 2, 5), (-3, 0, 7), (5, 1, 6), (12, 3, 4), (0, 4, 6)):
        cloud.ellipse(x + cx, y + cy, r + 1, r, "cloud")
    for xx in range(int(x - 16), int(x + 18)):
        for yy in range(int(y + 4), int(y + 12)):
            if cloud.get(xx, yy)[3] and not cloud.get(xx, yy + 2)[3]:
                cloud.set(xx, yy, "cloudS")
    zs = f.layer(False)
    for k in range(2):
        a = ((i / 24) + k * 0.5) % 1
        zee(zs, x + 6 + a * 6, y - 22 - a * 14, "zz" if a < 0.7 else "cloudS")
    return f.image()


def c_scooter(i, n):
    """Kicks across on a scooter."""
    t = i / (n - 1)
    f = Frame()
    x = lerp(-30, 158, t)
    gy = GROUND - 2
    sc = f.layer()
    sc.rect(x - 7, gy - 1, x + 6, gy - 1, "blue")
    wheel(sc, x - 6, gy + 1, 2, 0, spoke="rubber")
    wheel(sc, x + 6, gy + 1, 2, 0, spoke="rubber")
    sc.line(x + 6, gy - 1, x + 8, gy - 15, "metal")
    sc.rect(x + 6, gy - 16, x + 10, gy - 16, "D")
    k = (i % 12) / 12
    kick = math.sin(math.pi * k / 0.5) if k < 0.5 else 0
    legs = ((-2 - 6 * kick, 6 - kick), (1, 6))
    hy = gy - 2 - 18
    arm = (x + 8 - (x + 1.5), gy - 16 - (hy + 9))
    place(f.layer(False), robot(arms=((arm[0] - 1, arm[1] + 1), arm), legs=legs), x, hy)
    return f.image()


def c_go_kart(i, n):
    """Zooms across in a go-kart, right to left, puffs behind."""
    t = i / (n - 1)
    f = Frame()
    x = lerp(168, -44, t)
    gy = GROUND - 3
    fx = f.layer(False)
    for k in range(3):
        puff(fx, x + 14 + k * 5 + (i % 3), gy - 2 - k, 1 + k * 0.5, "smoke", seed=i + k)
    speed_lines(fx, x + 16, gy - 8, 3, 6, i, direction=-1)
    place(f.layer(False), robot(eye="happy", arms=((-6, 2), (-7, 1)), legs=((-5, 2), (-6, 2)), flip=True),
          x + 2, gy - 17)
    kart = f.layer()
    kart.poly([(x - 12, gy - 3), (x + 11, gy - 4), (x + 12, gy), (x - 11, gy)], "red")
    kart.rect(x - 1, gy - 3, x + 3, gy - 1, "W")
    kart.set(x + 1, gy - 2, "red")
    kart.line(x - 7, gy - 4, x - 9, gy - 8, "D")
    wheel(kart, x - 8, gy + 1, 3, -x / 3)
    wheel(kart, x + 8, gy + 1, 3, -x / 3)
    return f.image()


def c_parachute(i, n):
    """Comes down by parachute, swaying, out through the bottom."""
    t = i / (n - 1)
    f = Frame()
    y = lerp(-46, 170, t)
    x = 64 + 22 * math.sin(TAU * t * 0.9)
    tilt = 2 * math.cos(TAU * t * 0.9)
    cx, cy = x + tilt, y - 15
    canopy = f.layer()
    canopy.ellipse(cx, cy, 16, 9, "orng", half="top")
    for xx in range(int(cx - 16), int(cx + 17)):
        if ((xx - int(cx) + 16) // 6) % 2 == 1:
            for yy in range(int(cy - 10), int(cy) + 1):
                if canopy.get(xx, yy)[3]:
                    canopy.set(xx, yy, "W")
    lines = f.layer(False)
    arms = ((-3, -7), (2, -7))
    hb = hand_at(x, y, arms[0], front=False)
    hf = hand_at(x, y, arms[1])
    for ex in (-15, -6, 6, 15):
        to = hb if ex < 0 else hf
        lines.line(cx + ex, cy, to[0], to[1], "string")
    swing = 1.5 * math.sin(TAU * t * 2)
    place(f.layer(False), robot(arms=arms, legs=((-1 + swing, 6), (1 + swing, 6))), x, y)
    return f.image()


def c_zipline(i, n):
    """Whizzes down a zipline across the tile, legs swinging."""
    t = i / (n - 1)
    f = Frame()
    a, b = (-14, 18), (142, 88)
    line = f.layer(False)
    fading_line(line, a[0], a[1], b[0], b[1], "string", i, n)
    u = lerp(-0.25, 1.25, ease(t))
    px, py = lerp(a[0], b[0], u), lerp(a[1], b[1], u)
    pul = f.layer()
    pul.rect(px - 1, py - 1, px + 1, py, "metal")
    pul.set(px, py + 1, "D"); pul.set(px, py + 2, "D")
    swing = 3 * math.sin(TAU * t * 2)
    place(f.layer(False), robot(eye="happy", arms=((1, -7), (-1, -7)), legs=((-2 + swing, 6), (0 + swing, 6))),
          px, py + 3)
    return f.image()


def c_soap_bubble(i, n):
    """Floats up in a soap bubble, which pops; it drops out the bottom, surprised."""
    t = i / (n - 1)
    f = Frame()
    pop = 0.68
    top = (92, 40)
    if t < pop:
        u = t / pop
        x = lerp(6, top[0], u) + 4 * math.sin(TAU * u * 2)
        y = lerp(150, top[1], u)
        r = 16
        place(f.layer(False), robot(eye="happy", arms=((3, 2), (4, 1)), legs=((4, 3), (5, 3))), x, y - 10)
        bub = f.layer(False)
        sq = 1 + 0.06 * math.sin(TAU * i / 6)
        cols = ("pink", "glass", "yel", "glassL", "glass")
        for yy in range(int(y - r * 2), int(y + r * 2)):
            for xx in range(int(x - r * 2), int(x + r * 2)):
                d = math.hypot((xx + 0.5 - x) / sq, (yy + 0.5 - y) * sq)
                if r - 1.1 <= d <= r:
                    ang = math.atan2(yy - y, xx - x) + t * 6
                    bub.set(xx, yy, cols[int((ang / TAU) * 10) % len(cols)])
        bub.set(x - 6, y - 8, "W"); bub.set(x - 7, y - 7, "W"); bub.set(x - 5, y - 9, "glassL")
    else:
        u = (t - pop) / (1 - pop)
        x = top[0] + 4 * math.sin(TAU * 2)
        y = top[1] - 9 + (u ** 2) * 150 - 6 * math.sin(math.pi * min(u * 3, 1))
        if u < 0.25:
            dots = f.layer(False)
            for k in range(10):
                a = k / 10 * TAU
                rr = 16 + u * 24
                dots.set(x + rr * math.cos(a), top[1] + rr * math.sin(a), "glassL" if k % 2 else "pink")
        place(f.layer(False), robot(eye="wide", arms=((-3, -7), (3, -7)), legs=((-2, 6), (2, 5))), x, y)
    return f.image()


def c_cartridge(i, n):
    """Carries a game cartridge as big as itself across, over its head."""
    t = i / (n - 1)
    f = Frame()
    x = lerp(-28, 156, t)
    hy = GROUND - 18 + bob(i)
    cart = f.layer()
    cx, top = x, hy - 18
    cart.rect(cx - 9, top, cx + 9, top + 15, "cartG")
    cart.rect(cx - 9, top, cx + 9, top + 1, "cartL")
    for k in range(4):
        cart.rect(cx - 7 + k * 4, top + 2, cx - 6 + k * 4, top + 2, "cartS")
    cart.rect(cx - 6, top + 4, cx + 6, top + 12, "blue")
    cart.rect(cx - 6, top + 10, cx + 6, top + 12, "blueS")
    cart.set(cx, top + 6, "yel"); cart.set(cx - 1, top + 7, "yel"); cart.set(cx + 1, top + 7, "yel")
    cart.set(cx, top + 8, "yel")
    cart.rect(cx - 9, top + 15, cx + 9, top + 15, "cartS")
    place(f.layer(False), robot(arms=((-2, -9), (1, -9)), legs=walk_legs(i, 6, 2)), x, hy)
    if (i // 18) % 2 == 1 and i % 18 < 8:
        drop = f.layer(False)
        drop.set(x - 8, hy + 2 + (i % 18) // 2, "glass")
    return f.image()


def c_butterfly(i, n):
    """Hops along after a butterfly, reaching for it."""
    t = i / (n - 1)
    f = Frame()
    x = lerp(-52, 172, t)
    hop = abs(math.sin(TAU * t * 4)) * 6
    hy = GROUND - 18 - hop
    bx = x + 22 + 6 * math.sin(TAU * t * 2)
    by = GROUND - 40 + 10 * math.sin(TAU * t * 3)
    fly = f.layer()
    if (i // 2) % 2:
        fly.poly([(bx, by), (bx - 6, by - 6), (bx - 7, by + 1), (bx - 3, by + 4)], "pink")
        fly.poly([(bx + 1, by), (bx + 7, by - 6), (bx + 8, by + 1), (bx + 4, by + 4)], "pink")
        fly.set(bx - 4, by - 2, "yel"); fly.set(bx + 5, by - 2, "yel")
        fly.set(bx - 5, by - 3, "pinkS"); fly.set(bx + 6, by - 3, "pinkS")
    else:
        fly.poly([(bx, by), (bx - 2, by - 6), (bx - 1, by + 3)], "pink")
        fly.poly([(bx + 1, by), (bx + 3, by - 6), (bx + 2, by + 3)], "pink")
    fly.rect(bx, by - 1, bx + 1, by + 3, "D")
    fly.set(bx - 1, by - 3, "D"); fly.set(bx + 2, by - 3, "D")
    legs = ((-2, 5), (1, 6)) if hop > 2 else walk_legs(i)
    place(f.layer(False), robot(eye="happy", arms=((2, -7), (4, -7)), legs=legs), x, hy)
    return f.image()


def c_robot_dog(i, n):
    """Walks a little robot dog across, right to left, its tail wagging."""
    t = i / (n - 1)
    f = Frame()
    x = lerp(178, -52, t)
    hy = GROUND - 18 + bob(i)
    dx = x - 22
    dy = GROUND - 7
    arm = (4, 3)
    hand = hand_at(x, hy, arm, flip=True)
    leash = f.layer(False)

    def pt(s):
        return lerp(hand[0], dx + 3, s), lerp(hand[1], dy + 1, s) + 3 * math.sin(math.pi * s)

    for k in range(10):
        p, q = pt(k / 10), pt((k + 1) / 10)
        leash.line(p[0], p[1], q[0], q[1], "red")
    dog = f.layer()
    dog.rect(dx - 4, dy, dx + 5, dy + 4, "W")
    dog.rect(dx - 4, dy + 4, dx + 5, dy + 4, "w")
    dog.rect(dx - 8, dy - 4, dx - 3, dy + 1, "W")
    dog.set(dx - 7, dy - 2, "G")
    dog.rect(dx - 4, dy - 6, dx - 4, dy - 4, "S")
    dog.rect(dx - 9, dy, dx - 8, dy, "D")
    st = i % 4 < 2
    for lx, ph in ((dx - 3, st), (dx - 1, not st), (dx + 3, not st), (dx + 5, st)):
        dog.rect(lx, dy + 5, lx, dy + 6 + (0 if ph else -1), "S")
    up = 2 if i % 3 else 0
    dog.set(dx + 6, dy - up, "S"); dog.set(dx + 6, dy - 1, "S"); dog.set(dx + 7, dy - up - 1, "S")
    place(f.layer(False), robot(arms=((-2, 4), arm), legs=walk_legs(i), flip=True), x, hy)
    return f.image()


def c_tightrope(i, n):
    """Walks a tightrope across the tile, a balancing pole tipping."""
    t = i / (n - 1)
    f = Frame()
    x = lerp(-28, 156, t)
    ry = 76
    rope = f.layer(False)
    k_ = min(i, n - 1 - i)
    for xx in range(-2, 131):
        if k_ <= 0 or (k_ < 4 and (xx * 7) % 4 >= k_):
            continue
        rope.set(xx, ry + 3 * math.exp(-((xx - x) / 18.0) ** 2), "rope")
    sag = ry + 3
    th = 0.25 * math.sin(TAU * t * 2.5)
    hy = sag - 18 - 1
    pole = f.layer()
    pcx, pcy = x, hy + 12
    ex, ey = 16 * math.cos(th), 16 * math.sin(th)
    pole.line(pcx - ex, pcy - ey, pcx + ex, pcy + ey, "woodD")
    pole.rect(pcx - ex - 1, pcy - ey - 1, pcx - ex, pcy - ey, "D")
    pole.rect(pcx + ex, pcy + ey - 1, pcx + ex + 1, pcy + ey, "D")
    legs = walk_legs(i, 8, 1.5)
    place(f.layer(False), robot(eye="down", arms=((-2, 3 - ey * 0.2), (2, 3 + ey * 0.2)), legs=legs),
          x + 0.6 * math.sin(TAU * t * 5), hy)
    return f.image()


def c_snail(i, n):
    """Rides a snail that is somehow very fast: speed lines, dust."""
    t = i / (n - 1)
    f = Frame()
    x = lerp(-48, 178, t)
    gy = GROUND
    fx = f.layer(False)
    speed_lines(fx, x - 16, gy - 10, 4, 10, i)
    for k in range(3):
        puff(fx, x - 18 - k * 6, gy - 1 - k, 1.5 + k * 0.4, "dust", seed=i + k)
    snail = f.layer()
    snail.poly([(x - 14, gy), (x + 12, gy), (x + 14, gy - 4), (x + 10, gy - 5), (x - 12, gy - 2)], "slug")
    snail.line(x - 13, gy, x + 12, gy, "slugD")
    snail.line(x + 11, gy - 5, x + 13, gy - 11, "slugD")
    snail.line(x + 9, gy - 5, x + 9, gy - 11, "slugD")
    snail.set(x + 13, gy - 12, "D"); snail.set(x + 9, gy - 12, "D")
    shell = f.layer()
    sx, sy = x - 2, gy - 9
    shell.ellipse(sx, sy, 8, 7, "shell")
    for k in range(40):
        a = k / 40 * TAU * 1.6
        rr = 6.5 - k * 0.14
        shell.set(sx + rr * math.cos(a), sy + rr * math.sin(a), "shellD")
    place(f.layer(False), robot(eye="wide", arms=((6, 4), (7, 3)), legs=((4, 3), (5, 3)), scarf=(-5 - i % 2, 1)),
          sx - 1, sy - 22)
    return f.image()


def c_box_sneak(i, n):
    """Sneaks across under a cardboard box; stops, peeks out, sneaks on."""
    t = i / (n - 1)
    f = Frame()
    stop_a, stop_b = 0.42, 0.64
    if t < stop_a:
        x = lerp(-24, 64, t / stop_a)
    elif t < stop_b:
        x = 64
    else:
        x = lerp(64, 154, (t - stop_b) / (1 - stop_b))
    walking = not (stop_a <= t < stop_b)
    gy = GROUND
    if stop_a + 0.04 <= t < stop_b - 0.03:
        # its head out of the box's side, looking about, half of it still behind the box
        peek = Canvas(20, 14)
        robot_head(peek, 3, 3, "open" if (i // 4) % 3 else "blink")
        peek.outline()
        out = min(1.0, (t - stop_a - 0.04) / 0.03) * 7
        f.layer(False).paste(peek.img, x + 1 + out - 3, gy - 4 - 13 - 3)
    legs = f.layer()
    for k, lx in enumerate((x - 4, x + 3)):
        lift = (1 if ((i // 2) + k) % 2 else 0) if walking else 0
        legs.rect(lx, gy - 5, lx + 1, gy - 1 - lift, "W")
        legs.rect(lx, gy - lift, lx + 2, gy - lift, "D")
    box = f.layer()
    by = gy - 4 - (1 if walking and i % 2 else 0)
    box.rect(x - 10, by - 16, x + 10, by, "card")
    box.rect(x - 10, by - 16, x + 10, by - 16, "cardD")
    box.rect(x - 1, by - 16, x + 1, by - 9, "tape")
    box.line(x - 10, by - 16, x - 13, by - 19, "card")
    box.line(x + 10, by - 16, x + 13, by - 19, "card")
    box.rect(x - 8, by - 5, x - 6, by - 4, "cardD")
    if stop_a + 0.08 <= t < stop_a + 0.14:
        mark = f.layer(False)
        mark.rect(x + 14, by - 30, x + 15, by - 26, "yel")
        mark.rect(x + 14, by - 24, x + 15, by - 24, "yel")
    return f.image()


# name, draw, frames
CAMEOS = [
    ("jetski", c_jetski, 48),
    ("vine", c_vine, 48),
    ("skateboard", c_skateboard, 48),
    ("jetpack", c_jetpack, 48),
    ("hot_air_balloon", c_balloon, 66),
    ("umbrella", c_umbrella, 60),
    ("paper_plane", c_paper_plane, 48),
    ("surf", c_surf, 48),
    ("bicycle", c_bicycle, 52),
    ("unicycle", c_unicycle, 52),
    ("pogo", c_pogo, 48),
    ("kite", c_kite, 60),
    ("sled", c_sled, 40),
    ("roller_skates", c_roller_skates, 48),
    ("balloons", c_balloons, 66),
    ("inner_tube", c_inner_tube, 72),
    ("hang_glider", c_hang_glider, 52),
    ("hamster_ball", c_hamster_ball, 52),
    ("rowboat", c_rowboat, 64),
    ("magic_carpet", c_magic_carpet, 52),
    ("cloud_nap", c_cloud_nap, 72),
    ("scooter", c_scooter, 48),
    ("go_kart", c_go_kart, 30),
    ("parachute", c_parachute, 66),
    ("zipline", c_zipline, 40),
    ("soap_bubble", c_soap_bubble, 66),
    ("cartridge", c_cartridge, 60),
    ("butterfly", c_butterfly, 60),
    ("robot_dog", c_robot_dog, 66),
    ("tightrope", c_tightrope, 72),
    ("snail", c_snail, 36),
    ("box_sneak", c_box_sneak, 72),
]


def write_variants():
    lines = [
        "## The robot gamer's cameos on the menu's tiles (tile_cameo.gd, MenuTileStage).",
        "## GENERATED by Tools/art/gen_robot_cameos.py: do not edit, run it.",
        "##",
        "## sheet: `frames` frames, each SIZE square, COLS across and as many rows as it takes,",
        "## played once at `fps` over the whole tile.",
        "extends RefCounted",
        "",
        f"const SIZE := {SIZE}",
        f"const COLS := {COLS}",
        "",
        "const ALL := [",
    ]
    for name, _, n in CAMEOS:
        lines.append(f'\t{{"name": "{name}", "sheet": "res://Textures/tile_cameos/{name}.png", '
                     f'"frames": {n}, "fps": {FPS}}},')
    lines.append("]")
    VARIANTS_GD.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    print("wrote", VARIANTS_GD.relative_to(ROOT))


def board(name, frames, folder, scale):
    """A contact sheet over a stand-in tile: the menu's charcoal, a block where the thing stands."""
    picks = list(range(0, len(frames), max(1, len(frames) // 12)))[:12]
    out = Image.new("RGB", (SIZE * len(picks), SIZE), (34, 37, 44))
    for k, fr in enumerate(picks):
        bg = Image.new("RGBA", (SIZE, SIZE), (34, 37, 44, 255))
        bg.alpha_composite(frames[fr])
        out.paste(bg.convert("RGB"), (k * SIZE, 0))
    out.resize((out.width * scale // 2, out.height * scale // 2), Image.NEAREST).save(folder / f"board_{name}.png")


def gif(name, frames, folder, scale):
    out = []
    for fr in frames + [Image.new("RGBA", (SIZE, SIZE))] * 6:
        bg = Image.new("RGBA", (SIZE, SIZE), (34, 37, 44, 255))
        bg.alpha_composite(fr)
        out.append(bg.convert("RGB").resize((SIZE * scale, SIZE * scale), Image.NEAREST))
    q = [o.quantize(colors=128, method=Image.MEDIANCUT, dither=Image.NONE) for o in out]
    q[0].save(folder / f"cameo_{name}.gif", save_all=True, append_images=q[1:], duration=1000 // FPS, loop=0)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", type=Path, help="also write a contact sheet and a GIF per cameo here")
    ap.add_argument("--only", help="build just these cameos (comma separated)")
    ap.add_argument("--scale", type=int, default=3)
    args = ap.parse_args()
    only = set(args.only.split(",")) if args.only else None
    TEX_DIR.mkdir(parents=True, exist_ok=True)
    if args.preview:
        args.preview.mkdir(parents=True, exist_ok=True)
    failed = []
    for name, make, n in CAMEOS:
        if only and name not in only:
            continue
        frames = [make(i, n) for i in range(n)]
        # It comes in from outside the tile and leaves it: nothing of it on the first or last frame.
        for k in (0, n - 1):
            if frames[k].getbbox() is not None:
                failed.append(f"{name}: frame {k} is not empty ({frames[k].getbbox()})")
        rows = (n + COLS - 1) // COLS
        sheet = Image.new("RGBA", (SIZE * COLS, SIZE * rows), (0, 0, 0, 0))
        for k, fr in enumerate(frames):
            sheet.paste(fr, ((k % COLS) * SIZE, (k // COLS) * SIZE))
        sheet.save(TEX_DIR / f"{name}.png", optimize=True)
        print(f"{name}: {n} frames ({n / FPS:.1f} s)")
        if args.preview:
            board(name, frames, args.preview, args.scale)
            gif(name, frames, args.preview, args.scale)
    write_variants()
    if failed:
        raise SystemExit("\n".join(["NOT EMPTY AT THE ENDS:"] + failed))


if __name__ == "__main__":
    main()
