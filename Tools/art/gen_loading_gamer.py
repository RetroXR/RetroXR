#!/usr/bin/env python3
"""Make the loading card's pixel-art scenes: the robot gamer at home, cozy.

    python Tools/art/gen_loading_gamer.py [--aseprite] [--preview DIR] [--only NAME]

Each scene sits on the TOP EDGE of the loading card (Scripts/UI/widgets/loading_panel.gd):
a rug along its last two rows, and on it the robot (RetroXR-models' generic/robot-gamer)
doing one thing. The panel picks one scene at random per launch:

    crt       in the floor rocker under a blanket, a sunset game on the CRT, cocoa steaming
    handheld  sunk in a beanbag with a handheld, a floor lamp, a cat asleep on the rug
    vr        standing in a VR headset swinging its arms, the TV casting what it sees
    couch     from behind the couch: four robots playing a split-screen racer
    music     on a pouf in headphones, bobbing to a record, notes rising
    vhs       puts a tape in the VCR (once), then watches a snowy movie with popcorn
    magazine  reading in an armchair, magazines piled and scattered on the floor

Writes RetroXR/Textures/loading/robot_gamer_<name>.png per scene: a horizontal strip of
its frames, transparent, the last row the one that rests on the card. Frames before a
scene's loop_from play once, the rest loop. And writes
RetroXR/Scripts/UI/widgets/loading_gamer_variants.gd, the list the panel reads: do not
edit that by hand.

There is no cheer at 100 % and no failure pose: the card is gone the moment loading
finishes, and a failed load does not leave it up.

--aseprite also writes Tools/art/robot_gamer_<name>.aseprite (one layer per part, the
durations) through Aseprite's batch mode, for hand edits. Hand edits there do not flow
back here: re-export the strip from Aseprite if you make them.
"""
import argparse
import math
import random
import subprocess
import tempfile
from pathlib import Path

from PIL import Image

FRAME_H = 48
MAX_W = 256
ROOT = Path(__file__).resolve().parents[2]
TEX_DIR = ROOT / "RetroXR" / "Textures" / "loading"
VARIANTS_GD = ROOT / "RetroXR" / "Scripts" / "UI" / "widgets" / "loading_gamer_variants.gd"
ART_DIR = ROOT / "Tools" / "art"
ASEPRITE = Path(r"C:\Program Files (x86)\Steam\steamapps\common\Aseprite\Aseprite.exe")


def hexc(s):
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), 255)


PAL = {k: hexc(v) for k, v in {
    "K": "#1b1626",   # the one outline: warm near-black
    # robot (generic/robot-gamer: white armor, blue-gray straps, green phosphor eyes)
    "W": "#ffffff", "w": "#e4ebfa", "b": "#b9c5e0",
    "S": "#8090b3", "s": "#55628a", "D": "#3b3f57", "Dh": "#5c6182",
    "L": "#c9ffe9", "G": "#5cf0b8", "g": "#1cc98e", "E": "#053b2c",
    # TV glow on the robot's white, two strengths
    "O1": "#fff0dc", "O2": "#f6dcc2", "O3": "#dcc0ae",
    "Gl1": "#effbe4", "Gl2": "#d9ecd0", "Gl3": "#b8ceb2",
    # floor rocker: black vinyl, red side
    "C": "#2e2833", "c": "#4d4352", "R": "#d04a3c", "r": "#9a3232",
    # knitted blanket and pouf
    "Y": "#e8a33c", "y": "#b97628", "Q": "#f3dcae",
    # rug
    "P": "#b5523b", "p": "#86392c", "Pg": "#cf6a48",
    # mug and cocoa, steam
    "m": "#6b3f2a", "v": "#eadfd3",
    # CRT
    "T": "#3a3438", "t": "#262126", "U": "#5d5459", "B": "#141016", "led": "#7dffb0",
    # controller
    "X": "#b4acb8", "x": "#d8d0dc", "bR": "#e0503c", "bY": "#ffd86b",
    # plant
    "A": "#c0603e", "a": "#d9804e", "l": "#3f7a3a", "lL": "#6aa84f",
    # the game on screen: a sunset side-scroller
    "s1": "#5b3a7a", "s2": "#a24a72", "s3": "#e8735a", "s4": "#ffa860",
    "SU": "#ffd86b", "HL": "#6a3d6e", "GT": "#8a4a6a", "GR": "#3a2a48",
    # green rug, beanbag, lamp, cat, handheld
    "gr": "#5b7f5e", "gR": "#46664a", "gq": "#c9d6a0", "gL": "#7a9c6a",
    "bb": "#2f7a78", "bd": "#215856", "bh": "#4ea29c",
    "sh": "#f6e2b8", "sd": "#d8b884", "lg": "#fff2c8",
    "ca": "#e8924a", "cA": "#b8662e", "cq": "#f8c890",
    "hc": "#cfc9be", "hd": "#a09a90", "hs": "#9bbc0f", "hS": "#306230",
    # VR: headset, play mat and its boundary, cast picture
    "vw": "#f2f2f4", "vg": "#c4c6d0", "vf": "#2a2c3a",
    "mt": "#3d6e8c", "mT": "#2c5370", "bd2": "#5fe0ff", "pk": "#ff7ab0",
    "n1": "#1e1838", "n2": "#3a2d6e", "n3": "#8a5cff",
    # couch, friends
    "cu": "#8c5a3c", "cU": "#a86e4a", "cd": "#6a4230",
    "tm": "#d6f5e8", "pm": "#5cc9a0", "tp": "#fbe0ea", "pp": "#e07aa0",
    "ty": "#fbf1cc", "py": "#e0b040",
    "k1": "#7cc4ff", "k2": "#4a7a3a", "k3": "#7a7480",
    # headphones, record cabinet
    "hb": "#2e2833", "hp": "#e8734a", "hP": "#b8502e",
    "wd": "#8a5a36", "wD": "#6a4228", "wl": "#a87048", "rg": "#3a3440",
    # VCR, tape, popcorn, movie
    "vc": "#2a2c33", "vd": "#5cf0b8", "tl": "#f3e6d0",
    "pc": "#fff4d0", "ms": "#1e2a4a", "mS": "#2e3e66", "mw": "#eef2ff", "mo": "#ffd27a",
    # armchair, magazines
    "ac": "#4f7a5a", "aC": "#3a5c44", "ah": "#6a9a74",
    "mr": "#e0503c", "mb": "#3878f2", "my": "#ffd86b", "mg": "#5cc98a", "pg": "#f4efe6",
    "tx": "#8a8290",
}.items()}


class Layer:
    def __init__(self, name):
        self.name = name
        self.px = {}

    def set(self, x, y, c):
        if 0 <= x < MAX_W and 0 <= y < FRAME_H:
            self.px[(x, y)] = c

    def get(self, x, y):
        return self.px.get((x, y))

    def rect(self, x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.set(x, y, c)

    def disc(self, cx, cy, r, c):
        for y in range(int(cy - r) - 1, int(cy + r) + 2):
            for x in range(int(cx - r) - 1, int(cx + r) + 2):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r + r * 0.5:
                    self.set(x, y, c)

    def ellipse(self, cx, cy, rx, ry, c):
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                if ((x - cx) / (rx + 0.35)) ** 2 + ((y - cy) / (ry + 0.35)) ** 2 <= 1.0:
                    self.set(x, y, c)

    def rrect(self, x0, y0, x1, y1, r, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                cx = min(max(x, x0 + r), x1 - r)
                cy = min(max(y, y0 + r), y1 - r)
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r + r * 0.5:
                    self.set(x, y, c)

    def poly(self, pts, c):
        ys = [p[1] for p in pts]
        xs = [p[0] for p in pts]
        for y in range(int(min(ys)), int(max(ys)) + 1):
            for x in range(int(min(xs)), int(max(xs)) + 1):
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

    def line(self, x0, y0, x1, y1, c, r=0.0):
        n = max(abs(x1 - x0), abs(y1 - y0)) * 2 + 1
        n = int(math.ceil(n))
        for i in range(n + 1):
            t = i / n
            x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            if r <= 0:
                self.set(round(x), round(y), c)
            else:
                self.disc(x, y, r, c)

    def stamp(self, x, y, rows, legend=None):
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch == ".":
                    continue
                key = legend.get(ch, ch) if legend else ch
                self.set(x + i, y + j, key)

    def outline(self, c="K"):
        add = []
        for (x, y) in self.px:
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if (x + dx, y + dy) not in self.px:
                    add.append((x + dx, y + dy))
        for x, y in add:
            self.set(x, y, c)
        return self

    def where(self, fn, c):
        for k, v in list(self.px.items()):
            if fn(k[0], k[1], v):
                self.px[k] = c

    def drop_below(self, row):
        for k in [k for k in self.px if k[1] > row]:
            del self.px[k]
        return self


def rgba(v):
    return PAL[v] if isinstance(v, str) else v


FLOOR = 45          # the last row objects stand on: the rug is the two rows under it


# ── shared robot parts ────────────────────────────────────────────────────────

EYE_A = {
    "open": ["..KKKK..", ".KGGGGK.", "KGLGGGGK", "KggggggK", "KGGGGGGK",
             "KggggggK", "KGGGGGGK", ".KggggK.", "..KKKK.."],
    "down": ["..KKKK..", ".KGGGGK.", "KGGGGGGK", "KggggggK", "KGGGGGGK",
             "KggggggK", "KGLGGGGK", ".KggggK.", "..KKKK.."],
    "blink": ["..KKKK..", ".KEEEEK.", "KEEEEEEK", "KEEEEEEK", "KEEEEEEK",
              "KGGGGGGK", "KEEEEEEK", ".KEEEEK.", "..KKKK.."],
    "happy": ["..KKKK..", ".KEEEEK.", "KEEEEEEK", "KEEGGEEK", "KEGEEGEK",
              "KGEEEEGK", "KEEEEEEK", ".KEEEEK.", "..KKKK.."],
}
EYE_B = {
    "open": ["..KKK..", ".KGGGK.", "KGGGGGK", "KgggggK", "KGGGGGK",
             "KgggggK", "KGGGGGK", ".KgggK.", "..KKK.."],
    "down": ["..KKK..", ".KGGGK.", "KGGGGGK", "KgggggK", "KGGGGGK",
             "KgggggK", "KGGGGGK", ".KgggK.", "..KKK.."],
    "blink": ["..KKK..", ".KEEEK.", "KEEEEEK", "KEEEEEK", "KEEEEEK",
              "KGGGGGK", "KEEEEEK", ".KEEEK.", "..KKK.."],
    "happy": ["..KKK..", ".KEEEK.", "KEEEEEK", "KEEGEEK", "KEGEGEK",
              "KGEEEGK", "KEEEEEK", ".KEEEK.", "..KKK.."],
}
EAR = [".SS.", "SSSs", "SSSs", "SSSs", "SSss", ".ss."]


def head_side(x0, y0, eyes, name="head", phones=False):
    """The head three-quarter, turned to the right: the side and an ear pad toward us."""
    L = Layer(name)
    L.rrect(x0, y0, x0 + 25, y0 + 15, 5, "W")
    L.where(lambda x, y, v: x <= x0 + 6, "b")
    L.where(lambda x, y, v: x == x0 + 7, "w")
    L.where(lambda x, y, v: v == "W" and y >= y0 + 13, "w")
    L.where(lambda x, y, v: v == "b" and (y <= y0 + 1 or x == x0 + 1 and y <= y0 + 4), "w")
    L.stamp(x0 + 1, y0 + 5, EAR)
    L.stamp(x0 + 9, y0 + 3, EYE_A[eyes])
    L.stamp(x0 + 18, y0 + 3, EYE_B[eyes])
    L.outline()
    if phones:
        P = Layer(name + "_phones")
        for x in range(x0 + 3, x0 + 22):                    # the band, over the top
            P.set(x, y0 - 1, "hb")
            P.set(x, y0 - 2, "hb")
        P.rect(x0 + 2, y0 - 1, x0 + 3, y0 + 3, "hb")
        P.rrect(x0 - 1, y0 + 3, x0 + 6, y0 + 12, 2, "hp")    # the near cup over the ear pad
        P.where(lambda x, y, v: v == "hp" and (x >= x0 + 5 or y >= y0 + 11), "hP")
        P.rect(x0 + 1, y0 + 5, x0 + 1, y0 + 9, "Q")
        # the far cup is on the far side of the head: drawn under it, only its rim peeks past
        F = Layer(name + "_phones_far")
        F.rect(x0 + 21, y0 - 1, x0 + 23, y0 + 4, "hb")
        F.rrect(x0 + 22, y0 + 4, x0 + 27, y0 + 11, 1, "hP")
        return [F.outline(), L, P.outline()]
    return [L]


def head_front(x0, y0, eyes, name="head", glint=2):
    """The head straight on: both eyes, both ear pads."""
    L = Layer(name)
    L.rrect(x0, y0, x0 + 25, y0 + 15, 5, "W")
    L.where(lambda x, y, v: y >= y0 + 13 or x >= x0 + 24, "w")
    L.where(lambda x, y, v: v == "w" and x >= x0 + 23 and y >= y0 + 12, "b")
    L.stamp(x0 - 2, y0 + 5, EAR)
    L.stamp(x0 + 24, y0 + 5, EAR)
    for ex in (x0 + 4, x0 + 14):
        L.stamp(ex, y0 + 3, EYE_A[eyes])
        if eyes in ("open", "down"):
            # the lit pixel scans the page: put it where it is looking
            for gx in range(1, 7):
                if L.get(ex + gx, y0 + 3 + (6 if eyes == "down" else 2)) == "L":
                    L.set(ex + gx, y0 + 3 + (6 if eyes == "down" else 2), "G")
            L.set(ex + glint, y0 + 3 + (6 if eyes == "down" else 2), "L")
    return L.outline()


def head_back(x0, y0, tint, pad, name):
    """A small head seen from behind (the couch friends): no face, the vents."""
    L = Layer(name)
    L.rrect(x0, y0, x0 + 13, y0 + 9, 3, tint)
    L.where(lambda x, y, v: y >= y0 + 8, "b" if tint == "W" else pad)
    L.rect(x0 - 1, y0 + 3, x0, y0 + 6, pad)
    L.rect(x0 + 13, y0 + 3, x0 + 14, y0 + 6, pad)
    L.rect(x0 + 5, y0 + 3, x0 + 8, y0 + 3, "s")
    L.rect(x0 + 5, y0 + 5, x0 + 8, y0 + 5, "s")
    return L.outline()


def warm_glow(layers, strength, side=1, tint="warm"):
    """A screen lights the robot from one side: warm the white near those rims."""
    if strength <= 0:
        return
    taken = {}
    for L in layers:
        taken.update(L.px)

    def open_air(x, y):
        # outside the robot, or its outline with nothing beyond: not an eye's bezel
        return (x, y) not in taken or taken[(x, y)] == "K" and (x + side, y) not in taken

    warm = {"W": "O1", "w": "O2", "b": "O3"} if tint == "warm" else {"W": "Gl1", "w": "Gl2", "b": "Gl3"}
    for L in layers:
        for (x, y), v in list(L.px.items()):
            if v in warm and any(open_air(x + d * side, y) for d in range(1, strength + 1)):
                L.px[(x, y)] = warm[v]


def rug_strip(name, x0, x1, base, under, dot, fringe, every=6, glow=None):
    L = Layer(name)
    for x in range(x0, x1 + 1):
        L.set(x, 46, dot if x % every == 0 else base)
        L.set(x, 47, dot if x % every == every // 2 else under)
    for x in (x0 - 3, x0 - 2, x0 - 1, x1 + 1, x1 + 2, x1 + 3):
        for y in (46, 47):
            if (x + y) % 2 == 0:
                L.set(x, y, fringe)
    if glow:
        gx0, gx1, gc = glow
        for x in range(gx0, gx1 + 1):
            if L.get(x, 46) == base:
                L.set(x, 46, gc)
    return L


def tv_box(x0, y0, x1, y1, feet=True, name="tv"):
    """The CRT (generic/crt-tv): charcoal, a receding right side, a chin with its LED."""
    L = Layer(name)
    for i, x in enumerate(range(x1 + 1, x1 + 7)):
        shrink = i // 3
        L.rect(x, y0 + 1 + shrink, x, y1 - 1 - shrink, "t")
    L.rrect(x0, y0, x1, y1, 2, "T")
    L.rect(x0 + 1, y0, x1 - 1, y0, "U")
    L.rect(x0 + 1, y1, x1 - 1, y1, "t")
    L.rrect(x0 + 2, y0 + 2, x1 - 2, y1 - 5, 2, "B")           # bezel
    L.rect(x0 + 2, y1 - 4, x1 - 2, y1 - 4, "U")                # the chin's hairline
    for x in range(x0 + 3, x0 + 11):                            # RETRO XR, as a smudge
        if x % 3 != 2:
            L.set(x, y1 - 2, "U")
    L.set(x0 + 13, y1 - 2, "led")
    for x in range(x0 + 16, x1 - 3, 2):
        L.set(x, y1 - 2, "U")
    if feet:
        L.set(x0 + 3, y1 + 1, "t"); L.set(x0 + 4, y1 + 1, "t")
        L.set(x1 - 4, y1 + 1, "t"); L.set(x1 - 3, y1 + 1, "t")
    return L


def glass(px, sx, sy, w, h, name="screen"):
    """A CRT picture: rounded corners, a glint, scanlines."""
    for (x, y) in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)):
        px[(x, y)] = "B"
    px[(1, 1)] = "W"
    px[(2, 1)] = "W"
    px[(1, 2)] = "W"
    out = Layer(name)
    for (x, y), c in px.items():
        if not (0 <= x < w and 0 <= y < h):
            continue
        col = rgba(c)
        if y % 2 == 1 and c != "B":
            col = tuple(int(v * 0.86) for v in col[:3]) + (255,)
        out.set(sx + x, sy + y, col)
    return out


def outline_together(layers, name):
    """One outline round several layers drawn as one object (a TV and its picture)."""
    both = set()
    for L in layers:
        both |= set(L.px)
    o = Layer(name)
    for (x, y) in both:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            if (x + dx, y + dy) not in both:
                o.set(x + dx, y + dy, "K")
    return o


def plant_at(f, x0, y0):
    """A potted plant whose pot top is at (x0, y0)."""
    L = Layer("plant")
    L.rect(x0 + 1, y0, x0 + 6, y0 + 4, "A")
    L.rect(x0, y0, x0 + 7, y0, "a")
    sway = 1 if (f // 6) % 2 else 0
    L.stamp(x0 + sway, y0 - 6, ["..l...l.", ".lL..lL."], {"L": "lL"})
    L.stamp(x0, y0 - 4, [".lLl.Ll.", "..lLlL..", "...lLl..", "....l..."], {"L": "lL"})
    return L.outline()


def lamp(x, top, base_y=FLOOR, name="lamp"):
    """A floor (or table) lamp: a cream shade lit from inside, a thin pole, a round foot."""
    L = Layer(name)
    L.rect(x - 4, base_y, x + 4, base_y, "T")
    L.rect(x - 3, base_y - 1, x + 3, base_y - 1, "T")
    L.rect(x, top + 8, x, base_y - 2, "T")
    for i, y in enumerate(range(top, top + 8)):
        half = 4 + i // 2
        L.rect(x - half, y, x + half, y, "sh")
        L.set(x + half, y, "sd")
    L.rect(x - 7, top + 7, x + 7, top + 7, "sd")
    L.outline()
    L.rect(x - 5, top + 8, x + 5, top + 8, "lg")
    return L


# ── crt: the rocker, the blanket, the sunset game ─────────────────────────────

def chair():
    L = Layer("chair")
    pts = [(10.5, 15), (9.6, 20), (9, 26), (9, 31), (10, 36), (12.5, 40),
           (17, 42), (23, 42), (29, 41.4), (33.5, 38.5)]
    dense = []
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        n = 8
        for i in range(n):
            t = i / n
            dense.append((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, x1 - x0, y1 - y0))
    dense.append((*pts[-1], pts[-1][0] - pts[-2][0], pts[-1][1] - pts[-2][1]))
    for x, y, dx, dy in dense:
        d = math.hypot(dx, dy) or 1
        nx, ny = dy / d, -dx / d                     # the inner side: the seat's surface
        L.disc(x + nx * 1.2, y + ny * 1.2, 2.6, "C")
    for x, y, dx, dy in dense:
        d = math.hypot(dx, dy) or 1
        nx, ny = dy / d, -dx / d
        L.disc(x - nx * 0.8, y - ny * 0.8, 2.6, "R")
    # the red side shades toward the floor and the back, the vinyl catches the light on top
    L.where(lambda x, y, v: v == "R" and ((x - 1, y) not in L.px or (x, y + 1) not in L.px), "r")
    L.where(lambda x, y, v: v == "C" and (x, y - 1) not in L.px, "c")
    return L.drop_below(FLOOR).outline()


def mug(x0=47, name="mug"):
    L = Layer(name)
    L.rect(x0, 41, x0 + 4, 45, "Q")
    L.rect(x0 + 1, 41, x0 + 3, 41, "m")
    L.rect(x0, 43, x0 + 4, 43, "R")
    L.stamp(x0 + 5, 42, ["QQ", ".Q", "QQ"])
    return L.outline()


def steam(f, x0=48, top=39, name="steam"):
    L = Layer(name)
    for base_x, phase in ((x0, 0), (x0 + 2, 6)):
        for k in range(10):                          # k = height above the rim
            t = (k + f + phase) % 12
            if t < 5:
                x = base_x + round(math.sin((k + f + phase) * 0.6))
                L.set(x, top - k, "v")
    return L


def seated_body(lean, ox=0, name="body"):
    L = Layer(name)
    L.rrect(14 + lean + ox, 29, 24 + lean + ox, 38, 3, "W")
    L.where(lambda x, y, v: x >= 23 + lean + ox or y >= 37, "w")
    L.rect(15 + lean + ox, 36, 23 + lean + ox, 36, "S")
    # thigh, knee, shin, boot: the boot on the rug
    L.rect(22 + ox, 35, 31 + ox, 38, "W")
    L.disc(31 + ox, 37, 2, "S")
    L.rect(31 + ox, 37, 35 + ox, 41, "w")
    L.rrect(31 + ox, 40, 41 + ox, FLOOR, 2, "W")
    L.rect(32 + ox, FLOOR, 41 + ox, FLOOR, "D")
    L.where(lambda x, y, v: v == "W" and y >= 43 and x <= 33 + ox, "w")
    return L.outline()


def blanket():
    L = Layer("blanket")
    pts = [(19, 37), (24, 33.5), (31, 32), (35.5, 33), (38, 36), (38.5, 41),
           (35, 41.5), (31, 40.5), (24, 40.5), (19.5, 40)]
    L.poly(pts, "Y")
    L.where(lambda x, y, v: y in (35, 38) and v == "Y", "Q")       # two cream stripes
    L.where(lambda x, y, v: v == "Y" and x % 2 == 1 and y % 2 == 0, "y")   # knit rib
    L.where(lambda x, y, v: (x, y + 1) not in L.px or (x + 1, y) not in L.px, "y")
    for x in range(32, 39, 2):                                      # tassels at the hem
        if (x, 41) in L.px or (x, 40) in L.px:
            L.set(x, 42, "Q")
    return L.outline()


def pad_hands(f, lean, ox=0, py=30):
    """The near arm, both hands and the pad, thumbs mashing out of step."""
    L = Layer("hands")
    L.rrect(18 + lean + ox, py, 27 + ox, py + 3, 1, "W")
    L.where(lambda x, y, v: v == "W" and y == py + 3, "w")
    L.set(19 + lean + ox, py + 1, "S"); L.set(19 + lean + ox, py + 2, "s")
    L.rect(29 + ox, py + 1, 35 + ox, py + 3, "X")         # the pad, light gray
    L.rect(29 + ox, py + 1, 35 + ox, py + 1, "x")
    L.set(30 + ox, py + 2, "D"); L.set(31 + ox, py + 2, "D")
    L.set(33 + ox, py + 2, "bR"); L.set(34 + ox, py + 2, "bY")
    L.rrect(26 + ox, py, 29 + ox, py + 3, 1, "D")        # near hand
    L.set(27 + ox, py, "Dh"); L.set(26 + ox, py + 1, "Dh")
    L.rect(35 + ox, py + 1, 36 + ox, py + 3, "D")         # far hand
    L.set(30 + ox, py if f % 2 == 0 else py + 1, "Dh")
    L.set(33 + ox, py if f % 2 == 1 else py + 1, "D")
    return L.outline()


HOP = [0, 1, 2, 3, 3, 2, 1, 0, 0, 0, 0, 0]


def sunset_game(f, w=22, h=17):
    px = {}
    for y in range(h):
        for x in range(w):
            px[(x, y)] = "s1" if y < 4 else "s2" if y < 7 else "s3" if y < 10 else "s4"
    for y in range(h):                               # the sun, half down behind the hills
        for x in range(w):
            if (x - 15) ** 2 + (y - 8) ** 2 <= 11:
                px[(x, y)] = "SU"
    # hills, ground and coin all scroll a whole period in 12 frames, so the loop is seamless
    for x in range(w):
        t = ((x + f) % 12) / 12 * 2 * math.pi
        top = 11 + round(1.6 * math.sin(t))
        for y in range(top, 13):
            px[(x, y)] = "HL"
    for x in range(w):
        px[(x, 13)] = "GT"
        for y in (14, 15, 16):
            px[(x, y)] = "GR"
        if (x + 2 * f) % 6 == 0:
            px[(x, 15)] = "GT"
    hop = HOP[f % 12]
    for y in range(3):
        for x in range(3):
            px[(5 + x, 10 + y - hop)] = "G"
    px[(7, 10 - hop)] = "L"
    cx = (21 - 2 * f) % 24
    if cx < w:
        px[(cx, 6)] = "SU"
    return px


def scene_crt(i):
    bob = [0, 0, 0, 1, 1, 1, 0, 0, 0, 1, 1, 1][i]
    lean = 1 if 5 <= i <= 8 else 0
    eyes = "blink" if i == 10 else "open"
    glow = [2, 2, 1, 2, 2, 2, 1, 2, 2, 2, 1, 2][i]
    hd = head_side(9 + lean, 13 + bob, eyes)
    hn = pad_hands(i, lean)
    bd = seated_body(0)
    bl = blanket()
    warm_glow([bd, *hd, hn], glow)
    tv = tv_box(58, 20, 85, 44)
    sc = glass(sunset_game(i), 61, 23, 22, 17)
    rug = rug_strip("rug", 6, 97, "P", "p", "Q", "Q", glow=(52 - glow * 2, 93, "Pg"))
    return [rug, chair(), mug(), steam(i), bd, bl, *hd, hn, tv, sc,
            outline_together([tv, sc], "tv_outline"), plant_at(i, 78, 15)]


# ── handheld: the beanbag, the lamp, the cat ──────────────────────────────────

def scene_handheld(i):
    bob = [0, 0, 0, 0, 1, 1, 1, 1, 0, 0, 0, 0][i]
    eyes = "blink" if i == 7 else "down"
    rug = rug_strip("rug", 6, 97, "gr", "gR", "gq", "gq", every=5, glow=(66, 92, "gL"))
    bag = Layer("beanbag")
    bag.poly([(10, 45.9), (8, 38), (11, 30), (17, 25), (27, 24), (36, 28), (43, 34),
              (47, 40), (48, 45.9)], "bb")
    bag.where(lambda x, y, v: (x + 1, y) not in bag.px or (x, y + 1) not in bag.px or
              (x + 2, y + 1) not in bag.px, "bd")
    bag.where(lambda x, y, v: v == "bb" and ((x - 1, y - 1) not in bag.px or
                                             (x, y - 2) not in bag.px), "bh")
    for (x, y) in ((20, 33), (30, 40), (14, 40), (38, 36)):     # seams
        if bag.get(x, y) == "bb":
            bag.set(x, y, "bd")
    bag.outline()
    body = Layer("body")
    body.rrect(19, 27, 30, 37, 3, "W")
    body.where(lambda x, y, v: x >= 29 or y >= 36, "w")
    body.rect(27, 34, 37, 37, "W")                    # thigh, over the bag's lip
    body.disc(37, 36, 2, "S")
    body.rect(37, 36, 40, 41, "w")
    body.rrect(37, 40, 46, FLOOR, 2, "W")
    body.rect(38, FLOOR, 46, FLOOR, "D")
    body.where(lambda x, y, v: v == "W" and y >= 43 and x <= 39, "w")
    body.outline()
    hd = head_side(13, 10 + bob, eyes)
    hands = Layer("hands")
    hands.rrect(22, 28, 33, 31, 1, "W")               # the arm, held up
    hands.where(lambda x, y, v: v == "W" and y == 31, "w")
    hands.set(23, 29, "S"); hands.set(23, 30, "s")
    # the handheld (the robot model's generic warm gray brick), its screen to the robot's
    # eyes: we see its back, the cartridge standing up out of the top, a battery cover.
    # It jiggles a pixel as the thumbs mash on the far side.
    j = i % 2
    hands.rect(35, 21 + j, 39, 23 + j, "X")           # the cartridge
    hands.rect(36, 22 + j, 38, 22 + j, "bR")
    hands.rrect(34, 24 + j, 40, 33 + j, 1, "hc")
    hands.rect(40, 25 + j, 40, 32 + j, "hd")
    hands.rect(35, 24 + j, 39, 24 + j, "hd")
    hands.rect(35, 29 + j, 39, 32 + j, "hd")          # the battery cover
    hands.rect(36, 30 + j, 38, 31 + j, "hc")
    hands.rrect(32, 28, 35, 32, 1, "D")               # near hand, fingers round the back
    hands.set(33, 28, "Dh")
    hands.rect(40, 28 + j, 41, 32 + j, "D")           # far hand
    hands.outline()
    # the screen lights the robot's face from the device's side, a faint phosphor green
    warm_glow([body, *hd, hands], 1, tint="green")
    lp = lamp(78, 8)
    cat = Layer("cat")
    breathe = 1 if (i // 3) % 2 else 0
    cat.ellipse(60, 43 - breathe * 0.5, 6, 2.5 + breathe * 0.5, "ca")
    cat.where(lambda x, y, v: y >= 44, "cA")
    cat.rect(57, 43, 66, 43, "cq")
    cat.rect(64, 44, 68, 44, "cA")                     # tail curled round
    cat.set(68, 43, "cq")
    # the head on its paws, asleep: ears, shut eyes, a pale muzzle
    cat.stamp(51, 39, ["c...c", "aaaaa", "aKaKa", "aaqaa", "aaaaa"],
              {"a": "ca", "c": "cA", "q": "cq"})
    cat.drop_below(FLOOR).outline().drop_below(FLOOR)
    zz = Layer("zz")
    if i % 6 < 4:
        zx, zy = 50 - (i % 6), 35 - (i % 6)
        zz.stamp(zx, zy, ["vvvv", "..v.", ".v..", "vvvv"], {"v": "v"})
    return [rug, bag, body, *hd, hands, lp, cat, zz]


# ── vr: the headset, the swing, the cast ──────────────────────────────────────

ARM_POSES = [((38, 9), (70, 31)), ((35, 17), (74, 23)), ((39, 30), (69, 9)), ((35, 22), (74, 17))]


def scene_vr(i):
    pose = ARM_POSES[i % 4]
    prev = ARM_POSES[(i - 1) % 4]
    shift = [0, 1, 0, -1][i % 4]
    bob = 1 if i % 2 == 1 else 0
    rug = Layer("mat")
    for x in range(12, 92):
        rug.set(x, 46, "mt")
        rug.set(x, 47, "mT")
        if (x + i) % 4 == 0:
            rug.set(x, 46, "bd2")
    # a tall potted plant in the corner of the play space
    couch = Layer("plant_big")
    couch.rect(12, 36, 23, 37, "a")
    couch.rrect(13, 37, 22, FLOOR, 1, "A")
    couch.where(lambda x, y, v: v == "A" and x >= 20, "r")
    couch.line(17, 35, 17, 22, "l")
    couch.line(17, 30, 12, 24, "l")
    couch.line(18, 28, 23, 21, "l")
    sway = 1 if (i // 4) % 2 else 0
    for cx, cy, rx, ry, c in ((10, 23, 4, 2.2, "l"), (24 + sway, 19, 4.5, 2.4, "l"),
                              (16 + sway, 15, 3.2, 4.5, "lL"), (21, 27, 4, 2, "lL"),
                              (12, 30, 3.5, 1.8, "lL"), (13 + sway, 18, 3, 2, "lL")):
        couch.ellipse(cx, cy, rx, ry, c)
    couch.outline()
    x0 = 43 + shift
    body = Layer("body")
    body.rrect(x0 + 6, 19 + bob, x0 + 19, 30 + bob, 3, "W")
    body.where(lambda x, y, v: x >= x0 + 18 or y >= 29 + bob, "w")
    body.rect(x0 + 7, 28 + bob, x0 + 18, 28 + bob, "S")
    step = i % 2
    body.rect(x0 + 7, 31 + bob, x0 + 11, 39, "W")
    body.rect(x0 + 14, 31 + bob, x0 + 18, 39, "w")
    body.rect(x0 + 7, 35, x0 + 11, 35, "S")
    body.rect(x0 + 14, 35, x0 + 18, 35, "S")
    body.rrect(x0 + 5, 40 - step, x0 + 12, FLOOR - step, 2, "W")
    body.rect(x0 + 6, FLOOR - step, x0 + 12, FLOOR - step, "D")
    body.rrect(x0 + 13, 40, x0 + 20, FLOOR, 2, "w")
    body.rect(x0 + 13, FLOOR, x0 + 19, FLOOR, "D")
    body.outline()
    hd = head_front(x0, 3 + bob, "open")
    vr = Layer("headset")
    vr.rrect(x0 + 2, 5 + bob, x0 + 23, 14 + bob, 3, "vw")       # the visor over the eyes
    vr.where(lambda x, y, v: y >= 13 + bob or x >= x0 + 22, "vg")
    vr.rect(x0 + 4, 13 + bob, x0 + 21, 13 + bob, "vf")
    for cx, cy in ((x0 + 4, 7), (x0 + 20, 7), (x0 + 4, 11), (x0 + 20, 11)):
        vr.set(cx, cy + bob, "vf")
    vr.rect(x0 + 10, 2 + bob, x0 + 15, 4 + bob, "vg")           # the top strap
    vr.rect(x0 - 2, 8 + bob, x0 + 1, 10 + bob, "vg")
    vr.rect(x0 + 24, 8 + bob, x0 + 27, 10 + bob, "vg")
    vr.outline()
    arms = Layer("arms")
    trail = Layer("trail")
    for (sx, sy), (hx, hy), (px_, py_), col in ((
            (x0 + 6, 22 + bob), (pose[0][0] + shift, pose[0][1]), (prev[0][0] + shift, prev[0][1]), "bd2"),
            ((x0 + 19, 22 + bob), (pose[1][0] + shift, pose[1][1]), (prev[1][0] + shift, prev[1][1]), "pk")):
        arms.line(sx, sy, hx, hy, "W", 1.1)
        arms.rrect(hx - 2, hy - 2, hx + 2, hy + 2, 1, "D")      # the controller in the hand
        arms.set(hx - 1, hy - 2, "vg"); arms.set(hx, hy - 3, "vg"); arms.set(hx + 1, hy - 2, "vg")
        for k in range(1, 6):                                    # the swing's trail
            t = k / 6
            tx = round(px_ + (hx - px_) * t)
            ty = round(py_ + (hy - py_) * t)
            if (tx - hx) ** 2 + (ty - hy) ** 2 > 9:
                trail.set(tx, ty, col)
    arms.outline()
    tv = tv_box(78, 22, 99, 38, feet=False)
    stand = Layer("stand")
    stand.rect(78, 39, 102, 40, "wl")
    stand.rect(79, 41, 80, FLOOR, "wD"); stand.rect(100, 41, 101, FLOOR, "wD")
    stand.outline()
    px = {}
    w, h = 16, 12
    for y in range(h):
        for x in range(w):
            px[(x, y)] = "n1" if y < 5 else "n2"
            if y >= 6 and ((x - 8) * (y - 4) // 3 + i) % 3 == 0:
                px[(x, y)] = "n3"
    cz = i % 4
    cs = 1 + cz
    for y in range(4 - cz // 2, 4 - cz // 2 + cs):
        for x in range(8 - cs // 2, 8 - cs // 2 + cs):
            px[(x, y)] = "pk" if i % 8 < 4 else "bd2"
    sc = glass(px, 81, 25, w, h)
    return [rug, couch, stand, tv, sc, outline_together([tv, sc], "tv_outline"), body, hd, vr,
            arms, trail]


# ── couch: four robots, one split screen ──────────────────────────────────────

FRIENDS = [("W", "S"), ("tm", "pm"), ("tp", "pp"), ("ty", "py")]


def scene_couch(i):
    rug = rug_strip("rug", 4, 99, "P", "p", "Q", "Q")
    tv = tv_box(30, 1, 72, 26, feet=False)
    stand = Layer("stand")
    stand.rect(28, 27, 80, 29, "wD")
    stand.outline()
    w, h = 37, 18
    px = {}
    for qy in range(2):
        for qx in range(2):
            n = qy * 2 + qx
            for y in range(9):
                for x in range(18):
                    sky = y < 3
                    c = "k1" if sky else ("k3" if 3 <= y <= 7 else "k2")
                    if not sky and y in (3, 7):
                        c = "k2"
                    if y == 5 and (x + i * 2 + n * 3) % 6 < 2:
                        c = "W"
                    px[(qx * 19 + x, qy * 9 + y)] = c
            kx = qx * 19 + 6 + round(2 * math.sin((i + n * 3) * math.pi / 6))
            ky = qy * 9 + 4
            tint = FRIENDS[n][1]
            for yy in range(2):
                for xx in range(4):
                    px[(kx + xx, ky + yy)] = tint
    for y in range(h):
        px[(18, y)] = "B"
    for x in range(w):
        px[(x, 9)] = "B" if x != 18 else "B"
    sc = glass(px, 33, 4, w, h)
    couch = Layer("couch")
    couch.rrect(4, 30, 89, FLOOR, 3, "cu")
    couch.rect(5, 30, 88, 30, "cU")
    for x in (26, 47, 68):
        couch.rect(x, 32, x, FLOOR - 1, "cd")
    couch.rect(4, FLOOR, 89, FLOOR, "cd")
    couch.outline()
    heads = []
    xs = [10, 30, 51, 71]
    for n, (tint, pad) in enumerate(FRIENDS):
        lean = round(1.2 * math.sin((i + n * 2.5) * math.pi / 6))
        bob = 1 if (i + n) % 4 < 2 else 0
        hx = xs[n] + lean
        hy = 21 + bob
        sh = Layer(f"friend{n}_body")
        sh.rrect(hx + 1, hy + 9, hx + 12, hy + 14, 2, tint)
        sh.outline()
        heads.append(sh)
        if n == 3 and 5 <= i <= 8:                              # yellow is winning: pad up
            # arms up past the sides of the head (drawn under it), the pad over the top
            up = Layer("cheer_arms")
            up.line(hx - 1, hy + 9, hx + 1, hy - 3, tint, 0.9)
            up.line(hx + 14, hy + 9, hx + 12, hy - 3, tint, 0.9)
            up.rrect(hx + 3, hy - 6, hx + 10, hy - 4, 1, "X")
            up.rect(hx + 4, hy - 6, hx + 9, hy - 6, "x")
            up.set(hx + 5, hy - 5, "D"); up.set(hx + 8, hy - 5, "bR")
            up.rrect(hx + 1, hy - 5, hx + 3, hy - 3, 1, "D")
            up.rrect(hx + 10, hy - 5, hx + 12, hy - 3, 1, "D")
            up.outline()
            heads.append(up)
        heads.append(head_back(hx, hy, tint, pad, f"friend{n}"))
    table = Layer("side_table")                                  # at the couch's end
    table.rect(91, 33, 102, 34, "wl")
    table.rect(92, 35, 93, FLOOR, "wD"); table.rect(100, 35, 101, FLOOR, "wD")
    table.rect(93, 40, 100, 40, "wd")
    table.outline()
    bowl = Layer("popcorn")
    bowl.rrect(92, 29, 101, 32, 1, "bR")
    bowl.rect(92, 30, 101, 30, "Q")
    for x, y in ((93, 28), (95, 27), (97, 28), (99, 28), (94, 28), (96, 28), (98, 27), (100, 28)):
        bowl.set(x, y, "pc")
    pop = i % 6
    if pop < 4:
        bowl.set(96 + (pop // 2), 26 - pop, "pc")
    bowl.outline()
    return [rug, stand, tv, sc, outline_together([tv, sc], "tv_outline"), *heads, couch, table, bowl]


# ── music: the pouf, the headphones, the record ───────────────────────────────

NOTE = ["..X", "..X", "..X", "XXX", "XX."]


def scene_music(i):
    beat = 1 if i % 4 in (1, 2) else 0
    rug = rug_strip("rug", 6, 97, "gr", "gR", "gq", "gq", every=5)
    pouf = Layer("pouf")
    pouf.ellipse(24, 40, 14, 5, "Y")
    pouf.where(lambda x, y, v: y >= 43, "y")
    pouf.where(lambda x, y, v: v == "Y" and x % 3 == 0, "y")
    pouf.drop_below(FLOOR).outline()
    for k in [k for k in pouf.px if k[1] > FLOOR]:
        del pouf.px[k]
    body = Layer("body")
    body.rrect(15, 25 + beat, 26, 35, 3, "W")
    body.where(lambda x, y, v: x >= 25 or y >= 34, "w")
    body.rect(16, 33, 25, 33, "S")
    body.rect(24, 32, 33, 35, "W")
    body.disc(33, 34, 2, "S")
    body.rect(33, 34, 36, 41, "w")
    tap = 1 if i % 2 == 1 else 0
    body.rrect(33, 40 - tap, 42, FLOOR - tap, 2, "W")
    body.rect(34, FLOOR - tap, 42, FLOOR - tap, "D")
    body.outline()
    hd = head_side(10, 8 + beat, "happy", phones=True)
    hand = Layer("hands")
    hand.rrect(20, 28 + beat, 29, 31 + beat, 1, "W")
    hand.rrect(28, 30 + beat - tap, 31, 33 + beat - tap, 1, "D")   # tapping on the knee
    hand.set(29, 30 + beat - tap, "Dh")
    hand.outline()
    cab = Layer("cabinet")
    cab.rect(58, 31, 96, 43, "wd")
    cab.rect(58, 31, 96, 31, "wl")
    cab.rect(60, 33, 75, 41, "wD")
    for k, c in enumerate(["mr", "my", "mb", "mg", "pp", "mr", "Q", "mb"]):   # record spines
        cab.rect(61 + k * 2, 34 + (k % 2), 61 + k * 2, 41, c)
    cab.rect(77, 33, 94, 41, "wD")
    cab.rect(78, 34, 93, 40, "wd")
    cab.set(85, 37, "SU")
    cab.rect(59, 44, 60, FLOOR, "wD"); cab.rect(94, 44, 95, FLOOR, "wD")
    cab.outline()
    tt = Layer("turntable")
    tt.rect(62, 27, 88, 30, "wl")
    tt.rect(62, 30, 88, 30, "wd")
    tt.ellipse(73, 27, 9, 1.6, "K")
    tt.ellipse(73, 27, 6, 1, "rg")
    tt.rect(72, 27, 74, 27, "bR")
    a = (i % 8) / 8 * 2 * math.pi                     # the shine going round
    tt.set(round(73 + 7 * math.cos(a)), round(27 + 1.4 * math.sin(a)), "tx")
    tt.line(86, 25, 79, 27, "vg")
    tt.rect(85, 24, 87, 25, "vg")
    tt.outline()
    notes = Layer("notes")
    for n, (col, ph) in enumerate((("SU", 0), ("G", 4), ("pk", 8))):
        t = (i + ph) % 12
        if t < 9:
            nx = 44 + n * 4 + round(2 * math.sin(t * 0.8 + n))
            ny = 24 - t * 2
            notes.stamp(nx, ny, NOTE, {"X": col})
    return [rug, pouf, cab, tt, body, hand, *hd, notes, plant_at(i, 88, 22)]


# ── vhs: the tape goes in once, then the movie loops ──────────────────────────

def vhs_stand():
    st = Layer("stand")
    st.rect(56, 30, 98, FLOOR, "wd")
    st.rect(56, 30, 98, 30, "wl")
    st.rect(59, 33, 95, 42, "wD")
    st.rect(56, FLOOR, 98, FLOOR, "wD")
    st.outline()
    return st


def vcr(on, blink):
    v = Layer("vcr")
    v.rect(61, 35, 93, 41, "vc")
    v.rect(61, 35, 93, 35, "c")
    v.rect(66, 37, 80, 38, "K")
    v.rect(67, 37, 79, 37, "t")
    v.rect(84, 37, 91, 39, "B")
    if on:
        v.stamp(85, 38, ["G.GG.G" if blink else "G.GG.."], {"G": "vd"})
    else:
        if blink:
            v.stamp(85, 38, ["vvvvvv"], {"v": "vd"})
    v.rect(62, 40, 64, 40, "U")
    return v.outline()


def snowy_movie(f, w, h):
    px = {}
    for y in range(h):
        for x in range(w):
            px[(x, y)] = "ms" if y < 7 else "mS"
    for y in range(9, h):                           # snowy ground
        for x in range(w):
            px[(x, y)] = "mw"
    for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1)):  # the moon
        px[(4 + dx, 3 + dy)] = "pc"
    for y in range(5, 9):                           # a cabin, its window lit
        for x in range(12, 19):
            px[(x, y)] = "m"
    for x in range(11, 20):
        px[(x, 4)] = "wD"
    for x in range(12, 19):
        px[(x, 3)] = "wD" if 13 <= x <= 17 else px[(x, 3)]
    px[(14, 6)] = "mo"; px[(15, 6)] = "mo"
    rnd = random.Random(5)
    flakes = [(rnd.randrange(w), rnd.randrange(24)) for _ in range(9)]
    for fx, fy in flakes:
        y = (fy + f) % 12
        if y < h and px.get((fx, y)) != "mo":
            px[(fx, y)] = "W"
    return px


def scene_vhs(i):
    """Frames 0-5 once: the tape goes in, the VCR wakes, static. Then 6-17 loop: the movie."""
    rug = rug_strip("rug", 4, 99, "P", "p", "Q", "Q")
    st = vhs_stand()
    tv = tv_box(58, 6, 96, 28, feet=False)
    sw, sh = 33, 15
    if i < 4:
        px = {(x, y): "B" for x in range(sw) for y in range(sh)}
        px[(1, 1)] = "B"
    elif i < 6:
        rnd = random.Random(i)
        px = {(x, y): rnd.choice(["n1", "U", "x", "U"]) for x in range(sw) for y in range(sh)}
    else:
        px = snowy_movie(i - 6, sw, sh)
    sc = glass(px, 61, 9, sw, sh)
    tvo = outline_together([tv, sc], "tv_outline")
    layers = [rug, st, vcr(i >= 3, i % 2 == 0), tv, sc, tvo]
    sleeve = Layer("sleeve")
    sleeve.rect(84, 43, 93, FLOOR, "mr")             # the tape's sleeve, in front of the stand
    sleeve.rect(86, 43, 91, 43, "my")
    sleeve.outline()
    # the cushion it will sit on, and the popcorn waiting on it: there from the first frame
    f = i - 6
    dip = f in (2, 3, 4)
    cushion = Layer("cushion")
    cushion.ellipse(20, 43, 14, 2.5, "ac")
    cushion.where(lambda x, y, v: y >= 44, "aC")
    cushion.drop_below(FLOOR).outline().drop_below(FLOOR)
    bowl = Layer("popcorn")
    bowl.rrect(10, 39, 21, 44, 2, "bR")
    bowl.rect(10, 41, 21, 41, "Q")
    for x, y in ((11, 38), (13, 37), (15, 38), (17, 37), (19, 38), (12, 38), (16, 37), (18, 38),
                 (14, 38), (20, 38)):
        bowl.set(x, y, "pc")
    pop = f % 6
    if i >= 6 and pop < 3 and not dip:
        bowl.set(14 + pop, 35 - pop, "pc")
    bowl.outline()
    layers.append(cushion)
    if i < 6:
        # kneeling at the VCR: knee down in front, shin and boot flat behind, reaching in
        body = Layer("body")
        body.rrect(36, 25, 46, 35, 3, "W")
        body.where(lambda x, y, v: x >= 45 or y >= 34, "w")
        body.rect(37, 33, 45, 33, "S")
        body.line(43, 35, 48, 41, "W", 1.6)                 # thigh, down to the knee
        body.disc(48, 42, 1.6, "S")
        body.rect(38, 42, 48, 44, "w")                      # shin along the floor
        body.rrect(32, 40, 39, FLOOR, 2, "W")               # boot, toe down behind
        body.rect(32, FLOOR, 38, FLOOR, "D")
        body.rect(38, FLOOR, 49, FLOOR, "w")
        body.outline()
        hd = head_side(30, 10, "down" if i < 3 else "open")
        hx = [57, 59, 62, 63, 60, 56][i]                    # the hand, pushing the tape in
        arm = Layer("hands")
        arm.line(42, 29, hx - 1, 36, "W", 1.2)
        arm.rrect(hx - 2, 34, hx + 1, 37, 1, "D")
        arm.set(hx - 1, 34, "Dh")
        tape_end = 65                                       # the slot's mouth
        if hx + 2 <= tape_end and i < 3:
            tape = Layer("tape")
            tape.rect(hx + 2, 34, tape_end, 37, "c")
            tape.rect(hx + 3, 35, tape_end - 1, 36, "tl")
            layers += [tape.outline()]
        return layers + [bowl, sleeve, body, *hd, arm.outline()]
    bob = 1 if f in (4, 5, 6, 7) else 0
    body = seated_body(0, ox=-2)
    hd = head_side(7, 13 + bob, "blink" if f == 9 else "open")
    # the popcorn on the cushion at its side, in front of it: a short dip of the hand
    hand = Layer("hands")
    if dip:
        hand.rrect(15, 31, 21, 34, 1, "W")
        hand.line(17, 33, 17, 36, "W", 1.0)
        hand.rrect(15, 35, 18, 38, 1, "D")
    else:
        hand.rrect(17, 30, 25, 33, 1, "W")
        hand.rrect(24, 30, 27, 33, 1, "D")
    hand.outline()
    warm_glow([body, *hd, hand], 2)
    return layers + ([body, *hd, hand, bowl, sleeve] if dip else [body, *hd, bowl, hand, sleeve])


# ── magazine: the armchair, the piles ─────────────────────────────────────────

def mag_stack(name, x0, base_y, widths, colors):
    L = Layer(name)
    y = base_y
    for k, (w, c) in enumerate(zip(widths, colors)):
        off = (k * 2) % 3 - 1
        L.rect(x0 + off, y - 1, x0 + off + w, y, c)
        L.rect(x0 + off + 1, y, x0 + off + w, y, "pg")
        y -= 2
    return L.outline()


def scene_magazine(i):
    rug = rug_strip("rug", 4, 99, "gr", "gR", "gq", "gq", every=5)
    chair_ = Layer("armchair")
    chair_.rrect(25, 13, 59, 38, 5, "ac")
    chair_.where(lambda x, y, v: x >= 56, "aC")
    chair_.rrect(28, 34, 56, 41, 2, "aC")
    chair_.rrect(19, 27, 28, 42, 3, "ah")
    chair_.rrect(56, 27, 65, 42, 3, "ac")
    chair_.where(lambda x, y, v: v == "ac" and x >= 63, "aC")
    chair_.rect(21, 43, 22, FLOOR, "wD"); chair_.rect(62, 43, 63, FLOOR, "wD")
    chair_.outline()
    look = "blink" if i == 5 else "down"
    glint = 1 + (i % 6)
    hd = head_front(29, 6, look, glint=glint)
    boots = Layer("boots")
    for bx in (34, 44):
        boots.rect(bx + 2, 38, bx + 5, 41, "w")
        boots.rrect(bx, 40, bx + 7, FLOOR - 1, 2, "W")
        boots.rect(bx + 1, FLOOR - 1, bx + 7, FLOOR - 1, "D")
    boots.outline()
    body = Layer("body")
    body.rrect(34, 21, 51, 33, 3, "W")
    body.where(lambda x, y, v: x >= 50, "w")
    body.outline()
    mag = Layer("magazine")
    mag.rect(30, 24, 41, 35, "mb")              # its back cover, toward us
    mag.rect(32, 26, 39, 26, "pg"); mag.rect(32, 28, 37, 28, "pg"); mag.rect(32, 30, 39, 30, "pg")
    mag.rect(42, 24, 54, 35, "my")              # the front cover
    mag.rect(42, 24, 54, 27, "mr")
    mag.rect(44, 25, 52, 25, "pg"); mag.rect(44, 26, 49, 26, "pg")
    mag.ellipse(48, 31, 3, 2, "SU")
    mag.rect(43, 33, 53, 34, "mg")
    mag.rect(41, 24, 41, 35, "pg")
    mag.outline()
    hands = Layer("hands")
    hands.rrect(27, 28, 31, 32, 1, "D"); hands.set(28, 28, "Dh")
    # the right hand holds the cover, then lifts the page over the top and lays it left
    turning = {8: (51, 21), 9: (40, 20), 10: (31, 21), 11: (45, 22)}.get(i)
    arm = Layer("arm")
    if turning:
        tx, ty = turning
        arm.line(50, 30, tx + 2, ty + 3, "W", 1.2)    # from behind the magazine
        arm.outline()
        hands.rrect(tx, ty, tx + 4, ty + 4, 1, "D"); hands.set(tx + 1, ty, "Dh")
    else:
        hands.rrect(53, 28, 57, 32, 1, "D"); hands.set(54, 28, "Dh")
    hands.outline()
    turn = Layer("page")
    if i >= 8:
        stage = i - 8
        # seen from behind the covers, only the turning page's edge shows over the top
        if stage == 0:
            turn.poly([(46, 24), (53, 24), (53, 22), (46, 22.5)], "pg")
        elif stage == 1:
            turn.rect(40, 20, 42, 23, "pg")
        elif stage == 2:
            turn.poly([(31, 24), (38, 24), (37, 22.5), (31, 22)], "pg")
        if turn.px:
            turn.outline()
    lp = lamp(78, 12, base_y=29, name="lamp")
    table = Layer("table")
    table.rect(70, 30, 87, 31, "wl")
    table.rect(71, 32, 72, FLOOR, "wD"); table.rect(85, 32, 86, FLOOR, "wD")
    table.rect(72, 38, 85, 39, "wd")
    table.outline()
    piles = [
        mag_stack("pile_left", 4, FLOOR, [12, 11, 12, 10, 11], ["mr", "mb", "my", "mg", "pp"]),
        mag_stack("pile_table", 73, 37, [10, 9], ["mg", "mr"]),
        mag_stack("pile_floor", 74, FLOOR, [9, 10, 8], ["my", "mb", "pp"]),
        mag_stack("pile_right", 90, FLOOR, [10, 9, 11, 9, 10, 9], ["mb", "mr", "Q", "my", "mg", "mr"]),
    ]
    flat = Layer("open_mag")
    flat.rect(64, 44, 71, FLOOR, "pg")
    flat.rect(64, 44, 67, 44, "mr")
    flat.rect(68, 45, 71, 45, "tx")
    flat.outline()
    return [rug, *piles[:1], chair_, body, hd, boots, arm, mag, turn, hands, table, lp, *piles[1:],
            flat]


# ── the list ──────────────────────────────────────────────────────────────────

# name, frame width, scene, frame count, ms a frame, first frame of the loop
SCENES = [
    ("crt", 104, scene_crt, 12, 100, 0),
    ("handheld", 104, scene_handheld, 12, 110, 0),
    ("vr", 104, scene_vr, 8, 110, 0),
    ("couch", 104, scene_couch, 12, 100, 0),
    ("music", 104, scene_music, 12, 125, 0),
    ("vhs", 104, scene_vhs, 18, 130, 6),
    ("magazine", 104, scene_magazine, 12, 150, 0),
]


def flatten(layers, w):
    img = Image.new("RGBA", (w, FRAME_H), (0, 0, 0, 0))
    for L in layers:
        for (x, y), v in L.px.items():
            if x < w:
                img.putpixel((x, y), rgba(v))
    return img


LUA = r"""
local dir = app.params.dir
local names = {}
for n in string.gmatch(app.params.layers, "[^,]+") do table.insert(names, n) end
local durs = {}
for d in string.gmatch(app.params.durs, "[^,]+") do table.insert(durs, tonumber(d)) end
local spr = Sprite(tonumber(app.params.w), tonumber(app.params.h), ColorMode.RGB)
for i = 2, #durs do spr:newEmptyFrame() end
local base = spr.layers[1]
for li, name in ipairs(names) do
  local layer = (li == 1) and base or spr:newLayer()
  layer.name = name
  for fi = 1, #durs do
    local path = dir .. "/" .. name .. "_" .. fi .. ".png"
    local f = io.open(path, "r")
    if f then
      f:close()
      local img = Image{ fromFile = path }
      spr:newCel(layer, fi, img, Point(0, 0))
    end
  end
end
for fi, d in ipairs(durs) do spr.frames[fi].duration = d / 1000 end
local loop_from = tonumber(app.params.loop_from)
if loop_from > 0 then
  local intro = spr:newTag(1, loop_from)
  intro.name = "intro"
end
local tag = spr:newTag(loop_from + 1, #durs)
tag.name = "loop"
spr:saveAs(app.params.out)
"""


def write_aseprite(name, w, frames, ms, loop_from):
    # one stack for every frame: a layer first seen in a later frame goes just above the one
    # under it there, so the stack draws each frame in the order the frame was composed
    names = []
    for layers in frames:
        prev = None
        for L in layers:
            if L.name not in names:
                names.insert(names.index(prev) + 1 if prev else 0, L.name)
            prev = L.name
    out = ART_DIR / f"robot_gamer_{name}.aseprite"
    with tempfile.TemporaryDirectory() as tmp:
        for fi, layers in enumerate(frames, 1):
            merged = {}
            for L in layers:
                merged.setdefault(L.name, Layer(L.name)).px.update(L.px)
            for lname, L in merged.items():
                if L.px:
                    flatten([L], w).save(f"{tmp}/{lname}_{fi}.png")
        script = Path(tmp) / "build.lua"
        script.write_text(LUA)
        subprocess.run([str(ASEPRITE), "-b",
                        "--script-param", f"dir={Path(tmp).as_posix()}",
                        "--script-param", f"layers={','.join(names)}",
                        "--script-param", f"durs={','.join(str(ms) for _ in frames)}",
                        "--script-param", f"w={w}", "--script-param", f"h={FRAME_H}",
                        "--script-param", f"loop_from={loop_from}",
                        "--script-param", f"out={out.as_posix()}",
                        "--script", str(script)], check=True)
    print("  wrote", out.relative_to(ROOT))


def write_variants_gd():
    lines = [
        "## The robot gamer scenes on the loading card, one picked per launch (loading_panel.gd).",
        "## GENERATED by Tools/art/gen_loading_gamer.py: do not edit, run it.",
        "##",
        "## sheet: a horizontal strip of `frames` frames, each `size` pixels. Frames before",
        "## loop_from play once when the card goes up, the rest loop.",
        "extends RefCounted",
        "",
        "const ALL := [",
    ]
    for name, w, _, n, ms, loop_from in SCENES:
        lines.append(
            f'\t{{"name": "{name}", "sheet": "res://Textures/loading/robot_gamer_{name}.png", '
            f'"size": Vector2i({w}, {FRAME_H}), "frames": {n}, "frame_s": {ms / 1000:.3f}, '
            f'"loop_from": {loop_from}}},')
    lines.append("]")
    VARIANTS_GD.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("wrote", VARIANTS_GD.relative_to(ROOT))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--aseprite", action="store_true", help="also write the layered .aseprite files")
    ap.add_argument("--preview", type=Path, help="also write scaled GIFs into this folder")
    ap.add_argument("--only", help="build just this scene")
    ap.add_argument("--scale", type=int, default=4)
    args = ap.parse_args()
    TEX_DIR.mkdir(parents=True, exist_ok=True)
    for name, w, scene, n, ms, loop_from in SCENES:
        if args.only and name != args.only:
            continue
        frames = [scene(i) for i in range(n)]
        imgs = [flatten(layers, w) for layers in frames]
        sheet = Image.new("RGBA", (w * n, FRAME_H), (0, 0, 0, 0))
        for k, im in enumerate(imgs):
            sheet.paste(im, (k * w, 0))
        path = TEX_DIR / f"robot_gamer_{name}.png"
        sheet.save(path)
        print(f"wrote {path.relative_to(ROOT)}  {n} frames x {ms} ms, loop from {loop_from}")
        if args.preview:
            args.preview.mkdir(parents=True, exist_ok=True)
            s = args.scale
            out = []
            for im in imgs:
                canvas = Image.new("RGBA", (w + 16, FRAME_H + 12), (19, 20, 24, 255))
                canvas.paste(Image.new("RGBA", (w + 16, 12), (28, 30, 36, 255)), (0, FRAME_H))
                canvas.alpha_composite(im, (8, 0))
                out.append(canvas.convert("RGB").resize((canvas.width * s, canvas.height * s),
                                                        Image.NEAREST)
                           .quantize(colors=255, method=Image.MEDIANCUT))
            # the intro once, then the loop three times, so a viewer sees both
            seq = list(range(loop_from)) + list(range(loop_from, n)) * 3
            out[seq[0]].save(args.preview / f"{name}.gif", save_all=True,
                             append_images=[out[k] for k in seq[1:]],
                             duration=[ms] * len(seq), loop=0)
        if args.aseprite:
            write_aseprite(name, w, frames, ms, loop_from)
    if not args.only:
        write_variants_gd()


if __name__ == "__main__":
    main()
