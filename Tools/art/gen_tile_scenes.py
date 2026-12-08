#!/usr/bin/env python3
"""Make the little worlds behind the menu's tiles: layered pixel-art scenes, looping.

    python Tools/art/gen_tile_scenes.py [--preview DIR] [--only NAME] [--aseprite] [--scale N]

A game or spawn tile in the menu is a box let into the panel with the thing standing in it
(Scripts/UI/spawn_menu/menu_tile_stage.gd). Behind the thing, at the back of the box, stands
one of these scenes: four to six flat layers, each at its own depth, so a head that moves sees
round them the way it sees round a diorama. On a flat screen the same layers are drawn behind
the tile's picture (tile_scene_backdrop.gd). Each tile keeps one scene, picked by its key.

    sakura    a park in spring: Fuji far off, a pagoda, cherry trees, petals falling
    prairie   a farmhouse, a red barn and a windmill turning in a wheat field
    lighthouse a lighthouse on a cliff at dusk, its beam sweeping the sea
    cabin     a log cabin in the snow at night, smoke rising, the aurora moving
    mesa      desert buttes at sunset, saguaros, a tumbleweed rolling by
    rooftops  city roofs in the rain at night, neon flickering, windows going on and off
    creek     an autumn creek under maples, leaves coming down
    terraces  rice terraces in the mist, a thatched farmhouse

Every scene loops in LOOP_S seconds and nothing in it jumps when it does. A layer is
either a strip of frames (sway, a turning windmill, a beam) whose cycle divides LOOP_S, or one
picture that tiles and scrolls (clouds, petals, snow, rain) by a whole number of its own
widths per loop, or both. Each animated layer is drawn from its phase (2*pi*i/n), so frame n
is frame 0; main() checks that, and that the whole scene at LOOP_S is the scene at 0.

Writes RetroXR/Textures/tile_scenes/<scene>_<layer>.png (a horizontal strip of its frames),
RetroXR/Textures/tile_scenes/robot_walk.png (the robot gamer's cameo: walking, then looking
round) and RetroXR/Scripts/UI/spawn_menu/tile_scene_variants.gd, the list the game reads: do
not edit that by hand.

--aseprite also writes Tools/art/tile_scene_<name>.aseprite (one layer per layer, one frame per
preview frame) for a look in Aseprite. Hand edits there do not flow back: change this script.
"""
import argparse
import math
import random
import subprocess
import tempfile
from pathlib import Path

from PIL import Image

S = 96                      # scenes are laid out in these units across a layer
SP = 128                    # and drawn this many art pixels across: 1 unit = K pixels
K = SP / S
LOOP_S = 24.0               # every scene loops in this many seconds
PREVIEW_FPS = 8
ROOT = Path(__file__).resolve().parents[2]
TEX_DIR = ROOT / "RetroXR" / "Textures" / "tile_scenes"
VARIANTS_GD = ROOT / "RetroXR" / "Scripts" / "UI" / "spawn_menu" / "tile_scene_variants.gd"
ART_DIR = ROOT / "Tools" / "art"
ASEPRITE = Path(r"C:\Program Files (x86)\Steam\steamapps\common\Aseprite\Aseprite.exe")
TAU = math.tau


def hexc(s):
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), 255)


def lerp_c(a, b, t):
    return tuple(round(a[k] + (b[k] - a[k]) * t) for k in range(3)) + (255,)


BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


# ── drawing ───────────────────────────────────────────────────────────────────

def new():
    return Image.new("RGBA", (SP, SP), (0, 0, 0, 0))


class Pix:
    """Pixel drawing on one layer frame, wrapping round its edges when `wrap` (a tiling layer).

    Every coordinate is in layout units (S across); shapes cover the art pixels their units
    cover. A line is one art pixel wide, and `set`/`dot` put ONE art pixel, so the small
    things (a petal, a star, a blade of grass) stay as fine as the grid allows."""

    def __init__(self, img, wrap=False):
        self.img = img
        self.px = img.load()
        self.wrap = wrap

    def pix(self, x, y, c):
        """One art pixel, in pixels."""
        x, y = int(x), int(y)
        if self.wrap:
            x %= SP
            y %= SP
        if 0 <= x < SP and 0 <= y < SP:
            self.px[x, y] = hexc(c) if isinstance(c, str) else c

    def set(self, x, y, c):
        self.pix(math.floor(x * K), math.floor(y * K), c)

    def dot(self, x, y, dx, dy, c):
        """The art pixel at unit point (x, y), moved (dx, dy) whole pixels."""
        self.pix(math.floor(x * K) + dx, math.floor(y * K) + dy, c)

    def cell(self, x, y, c):
        """The whole unit square at (x, y)."""
        self.rect(x, y, x, y, c)

    def rect(self, x0, y0, x1, y1, c):
        for y in range(math.floor(y0 * K), math.ceil((y1 + 1) * K)):
            for x in range(math.floor(x0 * K), math.ceil((x1 + 1) * K)):
                self.pix(x, y, c)

    def ellipse(self, cx, cy, rx, ry, c):
        cx, cy, rx, ry = cx * K, cy * K, rx * K, ry * K
        for y in range(int(cy - ry) - 2, int(cy + ry) + 3):
            for x in range(int(cx - rx) - 2, int(cx + rx) + 3):
                if ((x + 0.5 - cx) / (rx + 0.3)) ** 2 + ((y + 0.5 - cy) / (ry + 0.3)) ** 2 <= 1.0:
                    self.pix(x, y, c)

    def poly(self, pts, c):
        pts = [(x * K, y * K) for x, y in pts]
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
                    self.pix(x, y, c)

    def line(self, x0, y0, x1, y1, c):
        x0, y0, x1, y1 = (x0 + 0.5) * K, (y0 + 0.5) * K, (x1 + 0.5) * K, (y1 + 0.5) * K
        n = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 1
        for k in range(n + 1):
            t = k / n
            self.pix(math.floor(x0 + (x1 - x0) * t), math.floor(y0 + (y1 - y0) * t), c)


def gradient(img, stops, y0, y1, bands=3):
    """Sky: bands of color between the stops, each boundary dithered a little (4x4 Bayer)."""
    cols = []
    for a, b in zip(stops, stops[1:]):
        for k in range(bands):
            cols.append(lerp_c(hexc(a), hexc(b), k / bands))
    cols.append(hexc(stops[-1]))
    px = img.load()
    nb = len(cols) - 1
    y0, y1 = math.floor(y0 * K), math.ceil((y1 + 1) * K) - 1
    for y in range(y0, y1 + 1):
        u = (y - y0) / max(1, y1 - y0) * nb
        for x in range(SP):
            off = (BAYER[y % 4][x % 4] / 15.0 - 0.5) * 0.7
            k = min(nb, max(0, int(math.floor(u + off + 0.5))))
            px[x, y] = cols[k]


def ridge(p, base, terms, c, bottom=S - 1):
    """Hills that tile: a sum of sines with whole frequencies across the layer."""
    for xp in range(SP):
        x = (xp + 0.5) / K
        h = base - sum(a * math.sin(TAU * f * x / S + ph) for a, f, ph in terms)
        for yp in range(int(round(h * K)), math.ceil((bottom + 1) * K)):
            p.pix(xp, yp, c)


def outline(img, c, wrap=False):
    """A 1-pixel rim of `c` round everything drawn, outside it."""
    src = img.copy().load()
    px = img.load()
    rgba = hexc(c)
    for y in range(SP):
        for x in range(SP):
            if src[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if wrap:
                    nx %= SP
                    ny %= SP
                if 0 <= nx < SP and 0 <= ny < SP and src[nx, ny][3]:
                    px[x, y] = rgba
                    break
    return img


def canopy(p, cx, cy, blobs, dark, mid, light, sway=0.0, phase=0.0):
    """A tree's crown: blobs of leaves, shaded from below right, lit from above left."""
    for (bx, by, r) in blobs:
        dx = round(sway * math.sin(phase + bx * 0.21))
        p.ellipse(cx + bx + dx + 1, cy + by + 1, r, r * 0.85, dark)
    for (bx, by, r) in blobs:
        dx = round(sway * math.sin(phase + bx * 0.21))
        p.ellipse(cx + bx + dx, cy + by, r - 0.6, r * 0.85 - 0.6, mid)
    for (bx, by, r) in blobs:
        dx = round(sway * math.sin(phase + bx * 0.21))
        if r >= 3:
            p.ellipse(cx + bx + dx - r * 0.3, cy + by - r * 0.35, r * 0.45, r * 0.35, light)


def trunk(p, x, top, bottom, c, dark, lean=0):
    for y in range(top, bottom + 1):
        t = (y - top) / max(1, bottom - top)
        w = 1 + round(t * 1.5)
        xc = x + round(lean * (1 - t))
        p.rect(xc - w // 2, y, xc - w // 2 + w, y, c)
        p.cell(xc - w // 2 + w, y, dark)


def pine(p, x, base, h, c, dark, snow=None):
    for k in range(h):
        y = base - k
        w = max(0, round((h - k) * 0.38))
        if (k % 4) == 3:
            w = max(0, w - 1)
        p.rect(x - w, y, x + w, y, c)
        if w > 0:
            p.rect(x + max(1, w // 2), y, x + w, y, dark)
        if snow and k % 4 == 0 and w > 0 and k > 1:
            p.rect(x - w, y - 1, x - w + max(1, w // 2), y - 1, snow)
    p.cell(x, base - h, c)
    p.rect(x, base + 1, x, base + 2, "#4a3428")


def scatter(seed, n, x0=0, x1=S - 1, y0=0, y1=S - 1):
    r = random.Random(seed)
    return [(r.randint(x0, x1), r.randint(y0, y1), r.random()) for _ in range(n)]


# ── a layer ───────────────────────────────────────────────────────────────────

class L:
    """One layer: `draw(i, n)` makes frame i of n. `depth` 0 is the box's back wall, 1 its
    front (still behind the thing). `cycle` seconds per n frames; `scroll` art pixels per loop."""

    def __init__(self, name, depth, draw, n=1, cycle=LOOP_S, scroll=(0, 0)):
        self.name, self.depth, self.draw, self.n, self.cycle = name, depth, draw, n, cycle
        self.scroll = scroll


def cyc(i, n):
    """How far through its cycle frame i of n is, 0 to 1: exactly 0 again at i = n."""
    return (i % n) / n


def still(fn):
    return lambda i, n: fn()


# ── scenes ────────────────────────────────────────────────────────────────────

def clouds_layer(name, depth, puffs, light, shade, period=1, sy=0, flat=False):
    """Cumulus that tile across the layer and drift one width per loop (or `period` widths)."""
    def draw(i, n):
        img = new()
        p = Pix(img, wrap=True)
        for (x, y, r) in puffs:
            rx = r * (2.4 if flat else 1.6)
            ry = r * (0.45 if flat else 0.8)
            p.ellipse(x, y + 1, rx, ry, shade)
            p.ellipse(x - r * 0.5, y - (0 if flat else r * 0.35), rx * 0.62, ry * 0.85, light)
            if not flat:
                p.ellipse(x + r * 0.6, y - r * 0.1, rx * 0.5, ry * 0.75, light)
        return img
    return L(name, depth, draw, scroll=(S * period, sy))


def falling_layer(name, depth, seed, count, colors, size=1, sx=1, sy=2, flutter=True, streak=0):
    """Things that fall and tile: petals, leaves, snow, rain. `flutter` turns each over
    in four frames a second."""
    pts = scatter(seed, count)

    def draw(i, n):
        img = new()
        p = Pix(img, wrap=True)
        for k, (x, y, r) in enumerate(pts):
            c = colors[k % len(colors)]
            if streak:
                for s in range(streak):
                    p.dot(x, y, -(s // 2), -s, c)
                continue
            ph = (cyc(i, n) + r) % 1.0 if flutter else 0.0
            dx = round(math.sin(TAU * (cyc(i, n) + r)) * 1.0) if flutter else 0
            if size == 1:
                p.dot(x, y, dx, 0, c)
            else:
                wide = ph < 0.25 or 0.5 <= ph < 0.75
                p.dot(x, y, dx, 0, c)
                p.dot(x, y, dx + (1 if wide else 0), 0 if wide else 1, c)
                if size > 2 and k % 3 == 0:
                    p.dot(x, y, dx + 1, 1, c)
        return img
    return L(name, depth, draw, n=4 if flutter else 1, cycle=1.0 if flutter else LOOP_S,
             scroll=(S * sx, S * sy))


def birds_layer(name, depth, seed, count, c, y0, y1, laps=2):
    pts = scatter(seed, count, y0=y0, y1=y1)

    def draw(i, n):
        img = new()
        p = Pix(img, wrap=True)
        for x, y, r in pts:
            up = ((i + round(r * 4)) % 4) < 2
            wing = -1 if up else 1
            for dx, dy in ((-2, wing), (-1, 0), (0, 0), (1, 0), (2, wing)):
                p.dot(x, y, dx, dy, c)
        return img
    return L(name, depth, draw, n=4, cycle=0.5, scroll=(S * laps, 0))


# Sakura: a park in Japan in spring ------------------------------------------------

def sakura():
    sky = L("sky", 0.0, still(lambda: _sky(["#7fb3e3", "#b9d6ee", "#e9eef4", "#fbe0e6"], 0, 70)))
    clouds = clouds_layer("clouds", 0.1, [(10, 14, 5), (44, 22, 4), (74, 10, 6), (92, 30, 3)],
                          "#ffffff", "#e3e9f4")

    def far():
        img = new()
        p = Pix(img)
        # Fuji, far and blue, snow on its shoulders
        p.poly([(-6, 66), (20, 30), (30, 30), (58, 66)], "#9aaed2")
        p.poly([(20, 30), (30, 30), (37, 39), (33, 37), (29, 41), (25, 37), (21, 40), (15, 37)], "#f4f6fb")
        p.poly([(25, 30), (30, 30), (34, 35), (30, 34)], "#dfe6f2")
        ridge(p, 66, [(2, 2, 0.4), (1.5, 5, 1.0)], "#a9bcd8")
        # a pagoda on the far hill, right
        for k, (w, y) in enumerate([(8, 52), (6, 46), (5, 41), (4, 36)]):
            p.rect(80 - w, y, 80 + w, y, "#6d7fa8")
            p.rect(80 - w + 2, y + 1, 80 + w - 2, y + 4, "#8597bf")
        p.rect(80, 30, 80, 35, "#6d7fa8")
        ridge(p, 70, [(1.5, 3, 2.0), (1, 7, 0.3)], "#b8cbe0")
        return img

    def mid(i, n):
        img = new()
        p = Pix(img)
        ph = TAU * cyc(i, n)
        ridge(p, 74, [(1, 2, 0.7)], "#8fc77a")
        # a red torii, small, left of the middle
        p.rect(30, 58, 31, 74, "#c8402e")
        p.rect(42, 58, 43, 74, "#c8402e")
        p.rect(27, 56, 46, 57, "#d8503a")
        p.rect(26, 55, 47, 55, "#3a2a2a")
        p.rect(29, 61, 44, 61, "#c8402e")
        p.rect(36, 57, 37, 61, "#c8402e")
        trunk(p, 10, 46, 76, "#5c3a3a", "#3e2628", lean=2)
        trunk(p, 86, 44, 76, "#5c3a3a", "#3e2628", lean=-2)
        p.line(10, 54, 2, 46, "#5c3a3a")
        p.line(86, 52, 94, 45, "#5c3a3a")
        blobs = [(-8, 0, 6), (0, -4, 7), (8, 0, 6), (-3, 5, 5), (5, 5, 5), (-12, 6, 4), (12, 6, 4)]
        canopy(p, 10, 40, blobs, "#d77a9a", "#f4a7c0", "#ffd5e2", sway=1.0, phase=ph)
        canopy(p, 86, 38, blobs, "#d77a9a", "#f4a7c0", "#ffd5e2", sway=1.0, phase=ph + 1.3)
        return outline(img, "#5a3446")

    def near(i, n):
        img = new()
        p = Pix(img)
        ph = TAU * cyc(i, n)
        ridge(p, 80, [(1.5, 1, 0.0), (0.8, 3, 1.1)], "#7cbd66")
        ridge(p, 86, [(1, 2, 2.0)], "#68a956")
        # the stone path into the park
        for k, (x, y, w) in enumerate([(54, 82, 4), (58, 86, 5), (63, 90, 6), (69, 94, 7)]):
            p.ellipse(x, y, w, 1.5, "#d9cfbd")
            p.rect(x - w + 2, y + 1, x + w - 2, y + 1, "#b8ac98")
        # a stone lantern, right
        p.rect(83, 72, 87, 73, "#9a9a9e")
        p.rect(84, 74, 86, 77, "#b4b4b8")
        p.rect(85, 75, 85, 76, "#ffe08a")
        p.rect(82, 78, 88, 79, "#9a9a9e")
        p.rect(84, 80, 86, 86, "#b4b4b8")
        p.rect(83, 87, 87, 88, "#8a8a8e")
        # fallen petals and tufts that bend
        for x, y, r in scatter(11, 40, y0=82, y1=95):
            p.set(x, y, "#ffc4d6" if r < 0.6 else "#f4a7c0")
        for x, y, r in scatter(12, 18, y0=80, y1=94):
            b = round(math.sin(ph + x * 0.3) * 1.0)
            p.dot(x, y, 0, 0, "#4f9a48"); p.dot(x, y, b, -1, "#5fae52"); p.dot(x, y, b, -2, "#5fae52")
            p.dot(x, y, b, -3, "#76c264")
        return img

    petals = falling_layer("petals", 0.95, 5, 16, ["#ffc4d6", "#f4a7c0", "#ffe1ea"], size=2, sx=1, sy=2)
    return dict(name="sakura", robot_y=74, walls=("#b9d6ee", "#7cbd66"), layers=[
        sky, clouds, L("far", 0.25, still(far)), L("mid", 0.55, mid, n=8, cycle=4.0),
        L("near", 0.8, near, n=8, cycle=4.0), petals])


def _sky(stops, y0, y1, bottom=None, extra=None):
    img = new()
    gradient(img, stops, y0, y1)
    if y1 < S - 1:
        Pix(img).rect(0, y1 + 1, S - 1, S - 1, stops[-1])
    if extra:
        extra(Pix(img))
    return img


# Prairie: a farm in the Midwest ---------------------------------------------------

def prairie():
    def sun(p):
        p.ellipse(76, 30, 7, 7, "#fff1c4")
        p.ellipse(76, 30, 5, 5, "#fffbe6")
    sky = L("sky", 0.0, still(lambda: _sky(["#3f86d6", "#7fb6ea", "#c4e0f4", "#f6e6c6"], 0, 66, extra=sun)))
    clouds = clouds_layer("clouds", 0.1, [(8, 18, 6), (40, 10, 4), (62, 24, 5), (90, 14, 3)],
                          "#ffffff", "#dbe6f2")
    birds = birds_layer("birds", 0.2, 21, 3, "#3a3f57", 20, 40)

    def far():
        img = new()
        p = Pix(img)
        ridge(p, 66, [(0.6, 3, 0.5), (0.4, 8, 1.0)], "#9fb6a8")
        # a grain elevator far off, left, and a line of trees
        p.rect(14, 48, 19, 66, "#a7b3c2")
        p.rect(20, 54, 23, 66, "#97a3b2")
        p.poly([(13, 48), (16.5, 44), (20, 48)], "#97a3b2")
        for x, y, r in scatter(31, 14, x0=26, x1=95, y0=64, y1=65):
            p.ellipse(x, y, 2 + r * 2, 1.5 + r, "#86a08c")
        for k in range(5):
            x = 34 + k * 14
            p.rect(x, 58, x, 66, "#8a8f9e")
            p.rect(x - 1, 59, x + 1, 59, "#8a8f9e")
        return img

    def mid(i, n):
        img = new()
        p = Pix(img)
        ridge(p, 72, [(0.8, 1, 0.2)], "#c9a85a")
        # the red barn, left
        p.rect(2, 56, 24, 74, "#b8392e")
        p.poly([(0, 57), (6, 47), (20, 47), (26, 57)], "#5a2b2a")
        p.rect(9, 63, 17, 74, "#8f2a24")
        p.line(9, 63, 17, 74, "#f2efe6"); p.line(17, 63, 9, 74, "#f2efe6")
        p.rect(9, 63, 17, 63, "#f2efe6"); p.rect(9, 63, 9, 74, "#f2efe6"); p.rect(17, 63, 17, 74, "#f2efe6")
        p.rect(11, 51, 15, 54, "#f2efe6"); p.rect(12, 52, 14, 53, "#3a2a2a")
        p.rect(20, 56, 24, 74, "#9a2f26")
        # the windmill, its wheel turning (twelve vanes: a twelfth of a turn per cycle)
        p.line(34, 40, 30, 74, "#7a7f8e")
        p.line(36, 40, 40, 74, "#7a7f8e")
        for y in range(45, 75, 5):
            t = (y - 40) / 34
            w = 1 + t * 4
            p.line(35 - w, y, 35 + w, y, "#8a8f9e")
            p.line(35 - w, y, 35 + w + 0.8, y + 5, "#8a8f9e")
        ang0 = TAU / 12 * cyc(i, n)
        for k in range(12):
            a = ang0 + TAU * k / 12
            p.line(35, 36, 35 + math.cos(a) * 7, 36 + math.sin(a) * 7, "#e8e4dc")
        p.ellipse(35, 36, 2, 2, "#5a5f6e")
        p.poly([(37, 35), (45, 33), (45, 38), (37, 37)], "#c8c4bc")
        # the farmhouse, right: white boards, a gray roof, a porch
        p.rect(60, 54, 92, 74, "#f2efe6")
        p.rect(88, 54, 92, 74, "#d3cdbf")
        p.poly([(57, 55), (66, 44), (86, 44), (95, 55)], "#6b5d5a")
        p.rect(84, 38, 86, 46, "#8a5a46")
        for wx in (64, 74):
            p.rect(wx, 58, wx + 4, 63, "#5a6e8a"); p.rect(wx + 2, 58, wx + 2, 63, "#f2efe6")
        p.rect(80, 62, 84, 74, "#8a5a46")
        p.rect(58, 66, 94, 67, "#d3cdbf")
        for px_ in range(60, 94, 6):
            p.rect(px_, 67, px_, 74, "#d3cdbf")
        return outline(img, "#3b3138")

    def near(i, n):
        img = new()
        p = Pix(img)
        ph = TAU * cyc(i, n)
        ridge(p, 79, [(1, 1, 1.0), (0.6, 4, 0.0)], "#d9b056")
        for y in range(80, S):
            for x in range(S):
                if (x + y * 3) % 7 == 0:
                    p.set(x, y, "#b9893a")
        # wheat heads bending in a wave that runs across the field
        for x in range(0, S, 2):
            b = round(1.3 * math.sin(ph - TAU * x / 48))
            base = 79 + round(1 * math.sin(TAU * x / S + 1.0))
            h = 5 + (x * 7) % 3
            p.line(x, base, x + b, base - h, "#c99a45")
            p.set(x + b, base - h, "#f6dc8a"); p.set(x + b, base - h - 1, "#e9c66a")
        # a fence, left
        for fx in (3, 13, 23):
            p.rect(fx, 74, fx + 1, 86, "#8a5a36")
        p.rect(2, 77, 25, 77, "#a87048"); p.rect(2, 81, 25, 81, "#a87048")
        return img

    return dict(name="prairie", robot_y=73, walls=("#7fb6ea", "#d9b056"), layers=[
        sky, clouds, birds, L("far", 0.3, still(far)), L("mid", 0.55, mid, n=8, cycle=2.0),
        L("near", 0.85, near, n=8, cycle=4.0)])


# Lighthouse: a cliff over the sea at dusk -----------------------------------------

def lighthouse():
    sky = L("sky", 0.0, still(lambda: _sky(["#26356a", "#5a4a8a", "#d0707a", "#ffb07a", "#ffd79a"], 0, 60)))
    clouds = clouds_layer("clouds", 0.1, [(12, 20, 4), (50, 12, 3), (78, 26, 5)], "#f4a2a2", "#b8687e",
                          flat=True)
    gulls = birds_layer("gulls", 0.25, 41, 2, "#2a2440", 18, 34)

    def sea(i, n):
        img = new()
        p = Pix(img)
        p.ellipse(30, 60, 9, 9, "#ffe2a0")
        p.ellipse(30, 60, 7, 7, "#fff2cc")
        p.rect(0, 60, S - 1, S - 1, "#38568a")
        for y in range(61, S):
            if y % 3 == 0:
                p.rect(0, y, S - 1, y, "#2f4a7a")
        # glints that come and go, and the sun's road on the water
        for x, y, r in scatter(51, 30, y0=61, y1=95):
            on = (math.sin(TAU * (cyc(i, n) + r)) > 0.3)
            if on:
                p.rect(x, y, x + 1 + round(r * 2), y, "#7aa0d0")
        # the sun's road: broken dashes, wider toward us, each wavering on its own beat
        for y in range(61, 84, 2):
            spread = 2 + (y - 61) * 0.45
            for k in range(3):
                r = ((y * 7 + k * 5) % 11) / 11
                x = 30 + (k - 1) * spread * 0.9 + math.sin(TAU * (cyc(i, n) + r)) * 1.5
                ln = 1 + round(spread * 0.35 * (0.6 + 0.4 * math.sin(TAU * (cyc(i, n) * 2 + r))))
                p.rect(x - ln / 2, y, x + ln / 2, y, "#ffd890" if k == 1 else "#ffb870")
        return img

    def mid(i, n):
        img = new()
        p = Pix(img)
        # the cliff, right
        p.poly([(52, 96), (60, 64), (68, 58), (96, 56), (96, 96)], "#5a4a5a")
        p.poly([(60, 64), (68, 58), (96, 56), (96, 60), (70, 62)], "#6e8a5a")
        p.poly([(56, 96), (62, 70), (66, 72), (62, 96)], "#4a3c4c")
        # the lighthouse: stripes, gallery, lantern room
        for y in range(28, 58):
            t = (y - 28) / 30
            w = round(3 + t * 2)
            c = "#f2efe6" if ((y - 28) // 6) % 2 == 0 else "#c8402e"
            p.rect(80 - w, y, 80 + w, y, c)
            p.cell(80 + w, y, "#b8b0a8" if c == "#f2efe6" else "#962e24")
        p.rect(75, 26, 85, 27, "#2a2440")
        p.rect(77, 20, 83, 25, "#ffe08a")
        p.rect(77, 20, 77, 25, "#2a2440"); p.rect(83, 20, 83, 25, "#2a2440")
        p.poly([(76, 20), (80, 15), (84, 20)], "#2a2440")
        p.rect(68, 50, 74, 57, "#f2efe6"); p.poly([(67, 50), (71, 46), (75, 50)], "#c8402e")
        # the beam: a turning light seen from the side, long when it points across
        a = TAU * cyc(i, n)
        reach = round(abs(math.cos(a)) * 70)
        side = 1 if math.cos(a) > 0 else -1
        if reach > 4:
            for k in range(reach):
                x = 80 + side * (4 + k)
                spread = 1 + k // 10
                for dy in range(-spread, spread + 1):
                    if (x + dy) % 2 == 0 or abs(dy) < spread:
                        p.cell(x, 22 + dy, "#fff2b0" if abs(dy) < spread else "#ffe08a")
        return outline(img, "#2a2440")

    def near(i, n):
        img = new()
        p = Pix(img)
        ph = TAU * cyc(i, n)
        ridge(p, 84, [(2, 1, 2.2), (1, 3, 0.0)], "#e2c48a")
        ridge(p, 90, [(1, 2, 1.0)], "#c9a46a")
        for x in range(0, 40, 2):
            b = round(1.2 * math.sin(ph + x * 0.4))
            base = 84 + round(2 * math.sin(TAU * x / S + 2.2))
            h = 4 + (x * 5) % 4
            p.line(x, base, x + b, base - h, "#8a9a4a")
            p.set(x + b, base - h, "#b4c06a")
        for fx in (44, 52, 60):
            p.rect(fx, 80, fx, 88, "#8a6a4a")
        p.line(44, 82, 60, 83, "#a88a6a")
        return img

    return dict(name="lighthouse", robot_y=58, walls=("#5a4a8a", "#38568a"), layers=[
        sky, clouds, gulls, L("sea", 0.3, sea, n=8, cycle=4.0), L("mid", 0.55, mid, n=16, cycle=6.0),
        L("near", 0.85, near, n=8, cycle=4.0)])


# Cabin: snow at night under the aurora --------------------------------------------

def cabin():
    def stars(i, n):
        img = _sky(["#081028", "#122248", "#203a6a", "#36588a"], 0, 70)
        p = Pix(img)
        for x, y, r in scatter(61, 46, y0=0, y1=56):
            on = math.sin(TAU * (cyc(i, n) + r)) > -0.6
            p.set(x, y, "#ffffff" if on and r > 0.5 else ("#a8b8e0" if on else "#4a5a8a"))
        p.ellipse(74, 16, 6, 6, "#f4f0d8")
        p.ellipse(76, 15, 5, 5, "#122248")
        return img

    def aurora(i, n):
        img = new()
        p = Pix(img, wrap=True)
        ph = TAU * cyc(i, n)
        for x in range(S):
            y = 22 + 6 * math.sin(TAU * x / S * 2 + ph) + 3 * math.sin(TAU * x / S * 3 - ph)
            h = 6 + round(3 * math.sin(TAU * x / S + ph * 2))
            for k in range(h):
                if (x + k) % 2 == 0 or k < h // 2:
                    p.cell(x, y + k, "#5cf0b8" if k < 2 else ("#2bb88a" if k < h - 2 else "#3a6a9a"))
        return img

    def far():
        img = new()
        p = Pix(img)
        ridge(p, 58, [(6, 1, 0.5), (3, 3, 1.4)], "#c8d6ec")
        ridge(p, 62, [(5, 2, 2.1), (2, 5, 0.3)], "#9fb2d4")
        for x, y, r in scatter(71, 22, y0=66, y1=68):
            pine(p, x, y, 6 + round(r * 4), "#1c2c48", "#16223a")
        return img

    def mid(i, n):
        img = new()
        p = Pix(img)
        ph = TAU * cyc(i, n)
        ridge(p, 74, [(1, 1, 0.4)], "#dfe8f8")
        # the cabin, left: logs, a snowy roof, warm windows
        for y in range(58, 75):
            p.rect(6, y, 36, y, "#6a4228" if y % 3 else "#55341f")
        p.poly([(2, 59), (12, 48), (30, 48), (40, 59)], "#eef4ff")
        p.poly([(2, 59), (40, 59), (38, 61), (4, 61)], "#b8c8e4")
        p.rect(28, 40, 31, 50, "#5a5f6e")
        p.rect(27, 39, 32, 40, "#eef4ff")
        flick = 0.5 + 0.5 * math.sin(ph * 2) * math.sin(ph * 3 + 1)
        warm = lerp_c(hexc("#ffcf6a"), hexc("#ffa94a"), flick)
        for wx in (10, 24):
            p.rect(wx, 63, wx + 5, 68, warm)
            p.rect(wx + 2, 63, wx + 3, 68, "#55341f"); p.rect(wx, 65, wx + 5, 66, "#55341f")
        p.rect(17, 64, 21, 74, "#3e2618")
        # smoke rising from the chimney, puffs drifting up and right
        for k in range(4):
            t = (cyc(i, n) + k / 4) % 1.0
            sx_ = 30 + t * 10 + math.sin(TAU * t) * 1.5
            sy_ = 37 - t * 26
            r = 1.2 + t * 2.4
            p.ellipse(sx_, sy_, r, r * 0.8, "#8a9ab8" if t > 0.5 else "#a8b6d0")
        # snowy pines, right
        pine(p, 70, 74, 20, "#24405a", "#1a3048", snow="#eef4ff")
        pine(p, 86, 74, 26, "#24405a", "#1a3048", snow="#eef4ff")
        return outline(img, "#0e1830")

    def near(i, n):
        img = new()
        p = Pix(img)
        ridge(p, 82, [(1.5, 1, 1.5), (0.8, 3, 0.2)], "#eaf1fe")
        ridge(p, 88, [(1, 2, 0.6)], "#c8d6ee")
        # a snowman, left of the middle
        p.ellipse(48, 82, 4, 3.5, "#ffffff")
        p.ellipse(48, 76, 3, 2.5, "#ffffff")
        p.ellipse(49, 83, 3, 2.5, "#dfe8f8")
        p.set(47, 75, "#1b1626"); p.set(49, 75, "#1b1626"); p.set(50, 76, "#f08a3a")
        p.rect(46, 78, 50, 78, "#c8402e"); p.set(50, 79, "#c8402e")
        p.line(44, 80, 41, 77, "#6a4228"); p.line(52, 80, 55, 77, "#6a4228")
        # warm light from the windows on the snow
        for x in range(8, 36):
            if x % 2 == 0:
                p.set(x, 83 + (x % 4 == 0), "#ffe7b0")
        return img

    snow = falling_layer("snow", 0.95, 81, 26, ["#ffffff", "#dfe8f8"], size=1, sx=1, sy=2, flutter=True)
    return dict(name="cabin", robot_y=74, walls=("#122248", "#dfe8f8"), layers=[
        L("sky", 0.0, stars, n=8, cycle=4.0), L("aurora", 0.1, aurora, n=12, cycle=8.0, scroll=(S, 0)),
        L("far", 0.3, still(far)), L("mid", 0.55, mid, n=12, cycle=4.0),
        L("near", 0.8, still(lambda: near(0, 1))), snow])


# Mesa: the desert at sunset -------------------------------------------------------

def mesa():
    def sun(p):
        p.ellipse(26, 48, 13, 13, "#ffcf6a")
        for k, y in enumerate(range(44, 62, 3)):
            p.rect(13, y, 39, y + k // 3, "#ff9a50")
    sky = L("sky", 0.0, still(lambda: _sky(["#2e2260", "#7a3a7a", "#d0507a", "#ff8a5a", "#ffc87a"], 0, 64, extra=sun)))
    clouds = clouds_layer("clouds", 0.1, [(20, 22, 4), (58, 14, 3), (84, 30, 4)], "#c86a8a", "#8a4a7a",
                          flat=True)

    def far():
        img = new()
        p = Pix(img)
        for (x0, x1, top, c) in [(44, 70, 44, "#8a3a52"), (2, 18, 52, "#9a4058"), (74, 94, 50, "#9a4058")]:
            p.poly([(x0 - 4, 70), (x0, top + 2), (x0 + 1, top), (x1 - 1, top), (x1, top + 2), (x1 + 4, 70)], c)
            p.rect(x0 + 1, top, x1 - 1, top + 1, "#c0606a")
        ridge(p, 68, [(1, 2, 0.0), (1, 5, 1.0)], "#b0505a")
        ridge(p, 72, [(1, 3, 2.0)], "#c86a5a")
        return img

    def mid():
        img = new()
        p = Pix(img)
        ridge(p, 76, [(1, 1, 0.3)], "#d08a50")

        def saguaro(x, base, h, arm_l, arm_r):
            p.rect(x - 1, base - h, x + 1, base, "#3d7a4a")
            p.rect(x + 1, base - h + 1, x + 1, base, "#2a5a38")
            p.set(x, base - h - 1, "#3d7a4a")
            if arm_l:
                y = base - arm_l
                p.rect(x - 5, y, x - 2, y + 1, "#3d7a4a")
                p.rect(x - 5, y - 6, x - 4, y, "#3d7a4a")
            if arm_r:
                y = base - arm_r
                p.rect(x + 2, y, x + 5, y + 1, "#3d7a4a")
                p.rect(x + 4, y - 7, x + 5, y, "#2a5a38")
        saguaro(10, 76, 24, 12, 16)
        saguaro(84, 76, 28, 18, 11)
        saguaro(66, 76, 12, 0, 6)
        return outline(img, "#3a2030")

    def near():
        img = new()
        p = Pix(img)
        ridge(p, 84, [(2, 1, 0.8), (1, 3, 2.0)], "#e0a060")
        for x, y, r in scatter(91, 30, y0=86, y1=95):
            p.set(x, y, "#b87840")
        for (x, y, w) in [(16, 86, 5), (76, 88, 6)]:
            p.ellipse(x, y, w, 3, "#8a6a6a")
            p.ellipse(x - 1, y - 1, w - 2, 1.5, "#a88888")
        return img

    def tumbleweed(i, n):
        img = new()
        p = Pix(img, wrap=True)
        a = TAU * cyc(i, n)
        cx, cy = 20, 80 - abs(round(2 * math.sin(a)))
        for k in range(10):
            t = a + TAU * k / 10
            p.line(cx, cy, cx + math.cos(t) * 4, cy + math.sin(t) * 4, "#b8885a")
        p.ellipse(cx, cy, 3, 3, "#9a6a40")
        for k in range(6):
            t = -a + TAU * k / 6
            p.set(cx + math.cos(t) * 4, cy + math.sin(t) * 4, "#d8a86a")
        return img

    return dict(name="mesa", robot_y=76, walls=("#7a3a7a", "#e0a060"), layers=[
        sky, clouds, L("far", 0.3, still(far)), L("mid", 0.55, still(mid)),
        L("near", 0.85, still(near)), L("tumbleweed", 0.9, tumbleweed, n=8, cycle=2.0, scroll=(S, 0))])


# Rooftops: a city in the rain at night --------------------------------------------

def rooftops():
    sky = L("sky", 0.0, still(lambda: _sky(["#0c0a1c", "#1c1438", "#34225a", "#4a2e6e"], 0, 70)))

    def city(i, n):
        img = new()
        p = Pix(img)
        r = random.Random(101)
        x = 0
        while x < S:
            w = r.randint(8, 14)
            top = r.randint(30, 56)
            p.rect(x, top, x + w - 1, S - 1, "#2a2350")
            p.rect(x + w - 2, top, x + w - 1, S - 1, "#211b42")
            p.rect(x, top, x + w - 2, top, "#4a3a7a")
            for wy in range(top + 3, 80, 4):
                for wx in range(x + 2, x + w - 3, 3):
                    seed = (wx * 131 + wy * 71) % 997 / 997
                    on = seed > 0.55 and math.sin(TAU * (cyc(i, n) + seed * 3)) > -0.4
                    if on:
                        p.rect(wx, wy, wx + 1, wy + 1, "#ffd27a" if seed > 0.8 else "#7cc4ff")
            x += w + r.randint(0, 2)
        return img

    def mid(i, n):
        img = new()
        p = Pix(img)
        ph = TAU * cyc(i, n)
        p.rect(0, 66, S - 1, S - 1, "#2c2540")
        # a water tower, left
        p.rect(8, 40, 24, 54, "#4a3a4a")
        for x in range(8, 25, 3):
            p.rect(x, 40, x, 54, "#3a2c3a")
        p.poly([(7, 40), (16, 33), (25, 40)], "#3a2c3a")
        for lx in (10, 22):
            p.rect(lx, 55, lx, 66, "#2a2030")
        p.line(10, 58, 22, 64, "#2a2030"); p.line(22, 58, 10, 64, "#2a2030")
        # a neon sign, right: two strokes of light that flicker
        p.rect(76, 30, 90, 62, "#1a1428")
        flick = (i % 8) not in (3, 5)
        pink = "#ff5ca8" if flick else "#7a2a5a"
        cyan = "#5cf0ff"
        for k, y in enumerate(range(33, 60, 7)):
            p.rect(79, y, 87, y, pink)
            p.rect(79 + (k % 2) * 4, y + 1, 83 + (k % 2) * 4, y + 3, pink)
        p.rect(77, 31, 77, 61, cyan); p.rect(89, 31, 89, 61, cyan)
        p.rect(82, 62, 83, 66, "#2a2030")
        # an antenna with a red light that blinks
        p.rect(46, 30, 46, 66, "#3a3448")
        p.line(42, 40, 50, 40, "#3a3448"); p.line(43, 46, 49, 46, "#3a3448")
        p.set(46, 29, "#ff4a4a" if math.sin(ph) > 0 else "#5a2a2a")
        return outline(img, "#0c0a1c")

    def near(i, n):
        img = new()
        p = Pix(img)
        p.rect(0, 80, S - 1, S - 1, "#3a3250")
        p.rect(0, 80, S - 1, 81, "#5a4e72")
        # puddles holding the neon, rings spreading in them
        for (cx, cy, w) in [(70, 88, 10), (24, 91, 8)]:
            p.ellipse(cx, cy, w, 2, "#2a2240")
            p.rect(cx - w // 2, cy, cx + w // 2, cy, "#ff5ca8")
            t = (cyc(i, n)) % 1.0
            rr = 1 + t * (w - 2)
            for k in range(-int(rr), int(rr) + 1, 2):
                p.set(cx + k, cy - 1 + (abs(k) > rr - 2), "#8a7ab0")
        return img

    rain = falling_layer("rain", 0.95, 111, 24, ["#8ab0e0", "#6a8ac0"], sx=1, sy=12, flutter=False, streak=3)
    return dict(name="rooftops", robot_y=66, walls=("#1c1438", "#3a3250"), layers=[
        sky, L("city", 0.25, city, n=8, cycle=8.0), L("mid", 0.55, mid, n=8, cycle=2.0),
        L("near", 0.85, near, n=6, cycle=1.5), rain])


# Creek: an autumn wood -----------------------------------------------------------

def creek():
    sky = L("sky", 0.0, still(lambda: _sky(["#6aa6dc", "#a8ccea", "#e8e4d0", "#f4dcb4"], 0, 60)))
    clouds = clouds_layer("clouds", 0.1, [(18, 16, 4), (54, 24, 5), (82, 12, 4)], "#ffffff", "#e0e4ec")

    def far():
        img = new()
        p = Pix(img)
        ridge(p, 56, [(4, 1, 0.3), (2, 3, 1.0)], "#b8806a")
        for x, y, r in scatter(121, 60, y0=54, y1=68):
            p.ellipse(x, y, 2 + r * 2, 2, ["#d0702e", "#e0a030", "#a03a2e", "#c88a3a"][int(r * 4)])
        ridge(p, 68, [(1, 2, 0.0)], "#8a6a4a")
        return img

    def mid(i, n):
        img = new()
        p = Pix(img)
        ph = TAU * cyc(i, n)
        ridge(p, 72, [(1, 1, 0.8)], "#9a8a4a")
        # the creek coming down from the back, glints running along it
        for y in range(72, S):
            t = (y - 72) / (S - 72)
            cx = 48 + 10 * math.sin(t * 3.0)
            w = 3 + t * 14
            p.rect(cx - w, y, cx + w, y, "#4a8ec0")
            # glints that run down the stream, one row a frame (eight rows apart)
            if (y - i) % 8 == 0:
                gx = cx - w + ((y * 13) % max(1, int(2 * w)))
                p.rect(gx, y, gx + 2, y, "#c8ecff")
            elif (y - i) % 4 == 2:
                p.set(cx + w * 0.4 - (y % 3), y, "#8ac8e8")
        trunk(p, 8, 44, 74, "#4a3428", "#33241c", lean=1)
        trunk(p, 88, 40, 74, "#4a3428", "#33241c", lean=-1)
        blobs = [(-8, 2, 6), (0, -3, 7), (8, 2, 6), (-4, 7, 5), (5, 7, 5)]
        canopy(p, 8, 36, blobs, "#a03a2e", "#d0602e", "#f0a040", sway=1.0, phase=ph)
        canopy(p, 88, 32, blobs, "#b0502a", "#e08a30", "#ffc860", sway=1.0, phase=ph + 2.0)
        return outline(img, "#3a2418")

    def near(i, n):
        img = new()
        p = Pix(img)
        ph = TAU * cyc(i, n)
        p.poly([(0, 80), (30, 84), (34, 96), (0, 96)], "#7a6a3a")
        p.poly([(96, 78), (68, 84), (64, 96), (96, 96)], "#7a6a3a")
        for (x, y, w) in [(30, 86, 4), (66, 88, 5), (40, 93, 3)]:
            p.ellipse(x, y, w, 2.5, "#8a8a92")
            p.ellipse(x - 1, y - 1, w - 2, 1, "#aaaab2")
        for (x, b0) in [(6, 82), (12, 84), (86, 82), (92, 81)]:
            for k in range(-2, 3):
                bend = round(math.sin(ph + x) * 1)
                p.line(x, b0, x + k * 2 + bend, b0 - 5 + abs(k), "#5a8a3a")
        for x, y, r in scatter(131, 24, y0=84, y1=95):
            if not (26 < x < 70):
                p.set(x, y, ["#d0702e", "#e0a030", "#a03a2e"][int(r * 3)])
        return img

    leaves = falling_layer("leaves", 0.95, 141, 12, ["#d0702e", "#e0a030", "#a03a2e"], size=3, sx=1, sy=2)
    return dict(name="creek", robot_y=72, walls=("#a8ccea", "#7a6a3a"), layers=[
        sky, clouds, L("far", 0.3, still(far)), L("mid", 0.55, mid, n=8, cycle=4.0),
        L("near", 0.85, near, n=8, cycle=4.0), leaves])


# Terraces: rice fields stepping down a misty hill --------------------------------

def terraces():
    sky = L("sky", 0.0, still(lambda: _sky(["#a6c4d2", "#c4d8de", "#e6eee8"], 0, 50)))
    mist = clouds_layer("mist", 0.15, [(10, 40, 4), (40, 46, 5), (72, 38, 4)], "#f4f8f4", "#dfeae6",
                        flat=True)

    def far():
        img = new()
        p = Pix(img)
        ridge(p, 40, [(8, 1, 2.0), (4, 2, 0.5)], "#93b0b0")
        ridge(p, 50, [(6, 1, 0.6), (3, 3, 1.8)], "#7a9a9a")
        ridge(p, 58, [(3, 2, 1.0)], "#6a8c88")
        return img

    def mid(i, n):
        img = new()
        p = Pix(img)
        # terraces: steps of still water that hold the sky, green bunds between
        steps = [(56, 3.0), (62, 3.5), (68, 4.0), (75, 4.5)]
        for k, (y0, amp) in enumerate(steps):
            for x in range(S):
                top = y0 + amp * math.sin(TAU * x / S * 1 + k * 0.7)
                bot = top + 6
                for y in range(int(top), int(bot)):
                    p.cell(x, y, "#c6dce2" if y > top + 1 else "#4f8a46")
                if (x * 7 + k * 13 - i * 3) % 24 == 0:
                    p.rect(x, int(top) + 3, x + 2, int(top) + 3, "#eef6f8")
        for y in range(80, S):
            p.rect(0, y, S - 1, y, "#4f8a46")
        # a thatched farmhouse, left
        p.rect(8, 46, 22, 56, "#a8845a")
        p.poly([(4, 47), (15, 37), (26, 47)], "#c8a46a")
        p.poly([(4, 47), (26, 47), (24, 49), (6, 49)], "#9a7a4a")
        p.rect(13, 50, 16, 56, "#5a3a2a")
        return outline(img, "#3a4a3a")

    def near(i, n):
        img = new()
        p = Pix(img)
        ph = TAU * cyc(i, n)
        p.rect(0, 84, S - 1, S - 1, "#5a9a46")
        for row, y in enumerate(range(84, S, 4)):
            for x in range(1 + row % 2 * 2, S, 4):
                b = round(math.sin(ph - x * 0.15 + row) * 1.0)
                p.line(x, y, x + b, y - 4, "#7ac25a")
                p.set(x + b, y - 4, "#a8e07a")
        return img

    return dict(name="terraces", robot_y=80, walls=("#c4d8de", "#5a9a46"), layers=[
        sky, mist, L("far", 0.3, still(far)), L("mid", 0.55, mid, n=8, cycle=4.0),
        L("near", 0.85, near, n=8, cycle=4.0)])


SCENES = [sakura, prairie, lighthouse, cabin, mesa, rooftops, creek, terraces]


# ── the robot's cameo ─────────────────────────────────────────────────────────

RW, RH = 16, 20
ROBOT_PAL = {k: hexc(v) for k, v in {
    "K": "#1b1626", "W": "#ffffff", "w": "#e4ebfa", "b": "#b9c5e0", "S": "#8090b3", "s": "#55628a",
    "D": "#3b3f57", "G": "#5cf0b8", "g": "#1cc98e", "L": "#c9ffe9", "E": "#053b2c"}.items()}


def robot_frame(kind, i, n):
    """The robot gamer, small: walking to the right (8 frames), or stopped and looking at us."""
    img = Image.new("RGBA", (RW, RH), (0, 0, 0, 0))
    px = img.load()

    def put(x, y, c):
        if 0 <= x < RW and 0 <= y < RH:
            px[x, y] = ROBOT_PAL[c]

    def rr(x0, y0, x1, y1, r, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                cx = min(max(x, x0 + r), x1 - r)
                cy = min(max(y, y0 + r), y1 - r)
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r + 0.5:
                    put(x, y, c)

    if kind == "walk":
        ph = TAU * cyc(i, n)
        swing = round(2 * math.sin(ph))
        bob = 0 if abs(math.sin(ph)) > 0.7 else 1
        top = 2 - bob + 1
        # far leg and arm first, darker
        put(7 - swing, top + 12, "S"); put(7 - swing, top + 13, "S"); put(7 - swing, top + 14, "D"); put(8 - swing, top + 14, "D")
        put(7 + swing, top + 8, "s"); put(7 + swing, top + 9, "s")
        rr(4, top + 7, 10, top + 12, 1, "W")
        for y in range(top + 7, top + 13):
            put(10, y, "w")
        put(7 + swing, top + 12, "w"); put(7 + swing, top + 13, "W"); put(7 + swing, top + 14, "D"); put(8 + swing, top + 14, "D")
        put(7 - swing, top + 8, "S"); put(7 - swing, top + 9, "S"); put(7 - swing, top + 10, "S")
        rr(1, top, 13, top + 7, 2, "W")
        for x in range(1, 14):
            if px[x, top + 7][3]:
                put(x, top + 7, "w")
        for y in range(top + 2, top + 6):
            put(2, y, "S"); put(3, y, "S")
        for y in range(top + 2, top + 6):
            put(9, y, "G"); put(10, y, "G"); put(11, y, "g" if y > top + 3 else "G")
        put(10, top + 2, "L")
    else:
        # stopped: turned to the front, both eyes; it blinks once in the middle
        top = 3
        rr(5, top + 7, 10, top + 12, 1, "W")
        put(5, top + 13, "W"); put(5, top + 14, "D"); put(10, top + 13, "W"); put(10, top + 14, "D")
        put(4, top + 8, "S"); put(4, top + 9, "S"); put(11, top + 8, "S"); put(11, top + 9, "S")
        rr(1, top, 14, top + 7, 2, "W")
        put(0, top + 3, "S"); put(0, top + 4, "S"); put(15, top + 3, "S"); put(15, top + 4, "S")
        blink = i == n // 2
        for ex in (3, 9):
            for y in range(top + 2, top + 6):
                for x in (ex, ex + 1, ex + 2):
                    put(x, y, "E" if blink and y != top + 4 else ("G" if y < top + 4 else "g"))
            if not blink:
                put(ex + 1, top + 2, "L")
    # the one outline
    src = img.copy().load()
    for y in range(RH):
        for x in range(RW):
            if src[x, y][3]:
                continue
            if any(0 <= x + dx < RW and 0 <= y + dy < RH and src[x + dx, y + dy][3]
                   for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                px[x, y] = ROBOT_PAL["K"]
    return img


ROBOT_WALK = 8
ROBOT_LOOK = 6


def robot_strip():
    frames = [robot_frame("walk", i, ROBOT_WALK) for i in range(ROBOT_WALK)]
    frames += [robot_frame("look", i, ROBOT_LOOK) for i in range(ROBOT_LOOK)]
    strip = Image.new("RGBA", (RW * len(frames), RH), (0, 0, 0, 0))
    for k, f in enumerate(frames):
        strip.paste(f, (k * RW, 0))
    assert list(robot_frame("walk", ROBOT_WALK, ROBOT_WALK).getdata()) == list(frames[0].getdata())
    return strip


# ── building ──────────────────────────────────────────────────────────────────

def frame_at(layer, t):
    return int(math.floor(t / layer.cycle * layer.n + 1e-6)) % layer.n


def scroll_px(layer):
    """How far the layer scrolls per loop, in art pixels."""
    return (round(layer.scroll[0] * K), round(layer.scroll[1] * K))


def offset_at(layer, t):
    """The scroll at time t, snapped to whole art pixels as the shader snaps it."""
    sx, sy = scroll_px(layer)
    return (int(math.floor(sx * t / LOOP_S + 1e-6)) % SP, int(math.floor(sy * t / LOOP_S + 1e-6)) % SP)


def placed(layer, img, t):
    """The layer's frame at time t as it is seen: scrolled, wrapped round."""
    ox, oy = offset_at(layer, t)
    if not (ox or oy):
        return img
    tiled = Image.new("RGBA", (SP, SP), (0, 0, 0, 0))
    for dx in (0, -SP):
        for dy in (0, -SP):
            tiled.paste(img, (ox + dx, oy + dy))
    return tiled


def composite(layers, frames, t, robot=None):
    out = Image.new("RGBA", (SP, SP), (0, 0, 0, 255))
    for k, layer in enumerate(layers):
        out.alpha_composite(placed(layer, frames[k][frame_at(layer, t)], t))
        if robot is not None and robot[0] is not None and layer.name == "mid":
            out.alpha_composite(robot[0], robot[1])
    return out


def rows_of(layer, frames):
    """The rows any frame of the layer draws on: the sheet keeps only those. A layer that
    scrolls up or down keeps them all, to tile."""
    if layer.scroll[1]:
        return 0, SP
    top, bottom = SP, 0
    for f in frames:
        box = f.getbbox()
        if box:
            top, bottom = min(top, box[1]), max(bottom, box[3])
    return (0, SP) if bottom <= top else (top, bottom - top)


def check(scene, layers, frames):
    for layer, fr in zip(layers, frames):
        assert abs((LOOP_S / layer.cycle) - round(LOOP_S / layer.cycle)) < 1e-9, \
            f"{scene}/{layer.name}: a {layer.cycle} s cycle does not divide the {LOOP_S} s loop"
        sx, sy = scroll_px(layer)
        assert sx % SP == 0 and sy % SP == 0, \
            f"{scene}/{layer.name}: scroll {layer.scroll} is not whole widths per loop"
        if layer.n > 1:
            again = layer.draw(layer.n, layer.n)
            assert again.tobytes() == fr[0].tobytes(), \
                f"{scene}/{layer.name}: frame {layer.n} is not frame 0, the loop would jump"
    a = composite(layers, frames, 0.0)
    b = composite(layers, frames, LOOP_S)
    assert a.tobytes() == b.tobytes(), f"{scene}: the scene at {LOOP_S} s is not the scene at 0"
    assert layers[0].scroll == (0, 0) and frames[0][0].getbbox() == (0, 0, SP, SP) and \
        frames[0][0].getchannel('A').getextrema() == (255, 255), f"{scene}: the sky must fill the back wall"


def write_variants(built):
    lines = [
        "## The little worlds behind the menu's tiles (menu_tile_stage.gd, tile_scene_backdrop.gd).",
        "## GENERATED by Tools/art/gen_tile_scenes.py: do not edit, run it.",
        "##",
        "## A scene is SIZE art pixels square and loops in LOOP_S seconds. A layer's sheet is a",
        "## horizontal strip of `frames` frames, each SIZE wide and rows.y tall: the rows from",
        "## rows.x down that the layer draws on (the rest of it is empty). The frames play through",
        "## once every `cycle_s` seconds, and the whole layer scrolls `scroll` art pixels per loop",
        "## (whole sizes, so it tiles). `depth` is where it stands in the box: 0 its back wall, 1",
        "## just behind the thing. The first layer is the sky: opaque, the whole square.",
        "## robot_y is the row the robot's feet are on when it walks through on the mid layer.",
        "extends RefCounted",
        "",
        f"const SIZE := {SP}",
        f"const LOOP_S := {LOOP_S:.1f}",
        f'const ROBOT := {{"sheet": "res://Textures/tile_scenes/robot_walk.png", "size": Vector2i({RW}, {RH}), '
        f'"walk": {ROBOT_WALK}, "walk_s": 0.125, "look": {ROBOT_LOOK}, "look_s": 0.25, "speed": 10.0}}',
        "",
        "const ALL := [",
    ]
    for sc in built:
        lines.append(f'\t{{"name": "{sc["name"]}", "robot_y": {round(sc["robot_y"] * K)}, '
                     f'"wall_sky": Color("{sc["walls"][0]}"), "wall_ground": Color("{sc["walls"][1]}"), '
                     f'"layers": [')
        for layer in sc["layers"]:
            sx, sy = scroll_px(layer)
            r0, rh = sc["rows"][layer.name]
            lines.append(
                f'\t\t{{"name": "{layer.name}", "sheet": "res://Textures/tile_scenes/{sc["name"]}_{layer.name}.png", '
                f'"frames": {layer.n}, "cycle_s": {layer.cycle:.3f}, "rows": Vector2i({r0}, {rh}), '
                f'"scroll": Vector2({sx}, {sy}), "depth": {layer.depth:.2f}}},')
        lines.append("\t]},")
    lines.append("]")
    # LF, as the project's scripts are (write_text writes CRLF on Windows)
    VARIANTS_GD.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    print("wrote", VARIANTS_GD.relative_to(ROOT))


LUA = r"""
local dir = app.params.dir
local names = {}
for n in string.gmatch(app.params.layers, "[^,]+") do table.insert(names, n) end
local count = tonumber(app.params.frames)
local spr = Sprite(tonumber(app.params.w), tonumber(app.params.h), ColorMode.RGB)
for i = 2, count do spr:newEmptyFrame() end
for li, name in ipairs(names) do
  local layer = (li == 1) and spr.layers[1] or spr:newLayer()
  layer.name = name
  for fi = 1, count do
    local img = Image{ fromFile = dir .. "/" .. name .. "_" .. fi .. ".png" }
    spr:newCel(layer, fi, img, Point(0, 0))
  end
end
for fi = 1, count do spr.frames[fi].duration = tonumber(app.params.ms) / 1000 end
spr:saveAs(app.params.out)
"""


def write_aseprite(name, layers, frames, count):
    out = ART_DIR / f"tile_scene_{name}.aseprite"
    with tempfile.TemporaryDirectory() as tmp:
        for k, layer in enumerate(layers):
            for fi in range(count):
                t = fi / PREVIEW_FPS
                placed(layer, frames[k][frame_at(layer, t)], t).save(f"{tmp}/{layer.name}_{fi + 1}.png")
        script = Path(tmp) / "build.lua"
        script.write_text(LUA)
        subprocess.run([str(ASEPRITE), "-b",
                        "--script-param", f"dir={Path(tmp).as_posix()}",
                        "--script-param", f"layers={','.join(l.name for l in layers)}",
                        "--script-param", f"frames={count}", "--script-param", f"ms={1000 // PREVIEW_FPS}",
                        "--script-param", f"w={SP}", "--script-param", f"h={SP}",
                        "--script-param", f"out={out.as_posix()}",
                        "--script", str(script)], check=True)
    print("  wrote", out.relative_to(ROOT))


def robot_at(t, strip, robot_y):
    """The preview's cameo: in from the left, a stop just in from the left edge to peek out
    at us (the thing fills the middle), then on and out. The game runs the same walk
    (menu_tile_stage.gd, CAMEO_STOP)."""
    speed = 10.0
    stop_x = SP * 0.04
    look_s = ROBOT_LOOK * 0.25
    x = -RW + speed * t
    if x < stop_x:
        k = int(t / 0.125) % ROBOT_WALK
    elif x < stop_x + speed * look_s:
        k = ROBOT_WALK + min(ROBOT_LOOK - 1, int((x - stop_x) / speed / 0.25))
        x = stop_x
    else:
        x -= speed * look_s
        k = int(t / 0.125) % ROBOT_WALK
    if x >= SP:
        return (None, None)
    return (strip.crop((k * RW, 0, (k + 1) * RW, RH)), (int(x), robot_y - RH + 1))


def preview(name, layers, frames, folder, scale, strip, robot_y):
    folder.mkdir(parents=True, exist_ok=True)
    count = int(LOOP_S * PREVIEW_FPS)
    out = []
    for fi in range(count):
        t = fi / PREVIEW_FPS
        img = composite(layers, frames, t, robot_at(t, strip, robot_y))
        out.append(img.convert("RGB").resize((SP * scale, SP * scale), Image.NEAREST))
    # one palette for the whole loop, taken from frames spread through it (the robot included)
    picks = out[::max(1, len(out) // 12)]
    board = Image.new("RGB", (out[0].width * len(picks), out[0].height))
    for k, o in enumerate(picks):
        board.paste(o, (k * out[0].width, 0))
    pal = board.quantize(colors=255, method=Image.MEDIANCUT)
    q = [o.quantize(palette=pal, dither=Image.NONE) for o in out]
    q[0].save(folder / f"{name}.gif", save_all=True, append_images=q[1:],
              duration=1000 // PREVIEW_FPS, loop=0)
    out[0].save(folder / f"{name}.png")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", type=Path, help="also write a looping GIF per scene into this folder")
    ap.add_argument("--only", help="build just this scene")
    ap.add_argument("--aseprite", action="store_true", help="also write a layered .aseprite per scene")
    ap.add_argument("--scale", type=int, default=3)
    args = ap.parse_args()
    TEX_DIR.mkdir(parents=True, exist_ok=True)
    strip = robot_strip()
    strip.save(TEX_DIR / "robot_walk.png")
    built = []
    for make in SCENES:
        sc = make()
        name = sc["name"]
        layers = sc["layers"]
        frames = [[layer.draw(i, layer.n) for i in range(layer.n)] for layer in layers]
        sc["rows"] = {layer.name: rows_of(layer, fr) for layer, fr in zip(layers, frames)}
        built.append(sc)
        if args.only and name != args.only:
            continue
        check(name, layers, frames)
        total = 0
        for layer, fr in zip(layers, frames):
            r0, rh = sc["rows"][layer.name]
            sheet = Image.new("RGBA", (SP * layer.n, rh), (0, 0, 0, 0))
            for k, im in enumerate(fr):
                sheet.paste(im.crop((0, r0, SP, r0 + rh)), (k * SP, 0))
            sheet.save(TEX_DIR / f"{name}_{layer.name}.png", optimize=True)
            total += sheet.width * sheet.height * 4
        print(f"{name}: {len(layers)} layers, {sum(l.n for l in layers)} frames, "
              f"{total / 1024:.0f} KiB in memory, loop {LOOP_S:.0f} s: checked")
        if args.preview:
            preview(name, layers, frames, args.preview, args.scale, strip, round(sc["robot_y"] * K))
        if args.aseprite:
            write_aseprite(name, layers, frames, int(LOOP_S * PREVIEW_FPS))
    write_variants(built)


if __name__ == "__main__":
    main()
