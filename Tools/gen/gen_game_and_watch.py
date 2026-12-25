"""Writes the sixteen Game & Watches the gw core plays: the table GameAndWatchUnits
(RetroXR/Scripts/Objects/system_models/game_and_watch_units.gd) and a scene for each unit
(RetroXR/Scenes/Objects/system_models/game_and_watch/<unit>.tscn). Change a shape here and rerun, never those.

    python Tools/gen/gen_game_and_watch.py

The sizes, colors, controls and screens come from game_and_watch_measures.json beside this, which RetroXR-models writes
from its own measured shells (mods/tools/make_gameandwatch.py --game). Here is only how each family is made of boxes and
rods. mm throughout, in the shell's frame: +X the player's right, +Y the top edge, +Z out of the face
(docs/dev/game-and-watch.md).
"""
import json
import math
from pathlib import Path

HERE = Path(__file__).resolve().parent
GAME = HERE.parents[1] / "RetroXR"
UNITS_GD = GAME / "Scripts/Objects/system_models/game_and_watch_units.gd"
SCENES = GAME / "Scenes/Objects/system_models/game_and_watch"

DARK, STEEL, SILVER = [26, 26, 28], [170, 172, 174], [196, 197, 200]
RED, PILL = [214, 34, 32], [196, 202, 200]
PLATE = {"tl28": DARK, "sp30": [186, 172, 126]}         # the Wide Screens' face plates; the others' is brushed gold
GOLD = [172, 166, 144]
DOOR_PLAY = 0.3


def box(color, lo, hi, lean=0.0):
    return ["box", color, [round((a + b) / 2, 3) for a, b in zip(lo, hi)], [round(b - a, 3) for a, b in zip(lo, hi)], lean]


def cut(color, lo, hi, pocket):
    b = box(color, lo, hi)
    return ["cut", color, b[2], b[3], pocket]


def rod(color, middle, r, h, axis):
    return ["rod", color, [round(v, 3) for v in middle], [round(r, 3), round(h, 3)], axis]


def corners(b):
    """A box's eight corners, leaning or not."""
    _, _, m, s, lean = b
    c, n = math.cos(math.radians(lean)), math.sin(math.radians(lean))
    out = []
    for x in (-.5, .5):
        for y in (-.5, .5):
            for z in (-.5, .5):
                py, pz = y * s[1], z * s[2]
                out.append([round(m[0] + x * s[0], 2), round(m[1] + py * c - pz * n, 2), round(m[2] + py * n + pz * c, 2)])
    return out


def round_pocket(lo, hi, pocket):
    """The box `lo`..`hi` with its pocket left open, as boxes: a pointer finds the door and the cells in it."""
    x, y, w, h, d = pocket
    x1, y1, top = x + w, y + h, lo[2] + d
    out = [box("", [lo[0], lo[1], top], hi)]
    for a, b in (([lo[0], lo[1]], [x, hi[1]]), ([x1, lo[1]], [hi[0], hi[1]]), ([x, lo[1]], [x1, y]), ([x, y1], [x1, hi[1]])):
        if b[0] - a[0] > 0.2 and b[1] - a[1] > 0.2:
            out.append(box("", [*a, lo[2]], [*b, top]))
    return out


def bezel(color, picture, margin, z0, z1):
    """A dark frame's slab under a flat picture."""
    (x, y, _), r, d, _ = picture
    w, h = abs(r[0]) / 2 + margin, abs(d[1]) / 2 + margin
    return box(color, [x - w, y - h, z0], [x + w, y + h, z1])


def at_height(picture, z):
    return [[picture[0][0], picture[0][1], z], *picture[1:]]


def pocket_for(u, lo):
    """The hole the battery door closes, down past the cells: [x, y, width, height, depth]."""
    door, cells = u["parts"]["BatteryCover"], [u["parts"]["Cell1"], u["parts"]["Cell2"]]
    at = u["pivots"]["BatteryCoverPivot"][0]
    x0, x1 = max(at[0] + door[0][0] - DOOR_PLAY, lo[0] + 0.6), at[0] + door[1][0] + DOOR_PLAY
    y0, y1 = at[1] + door[0][1] - DOOR_PLAY, at[1] + door[1][1] + DOOR_PLAY
    top = max(u["pivots"][f"Cell{i + 1}Pivot"][0][2] + c[1][2] for i, c in enumerate(cells))
    return [round(v, 2) for v in (x0, y0, x1 - x0, y1 - y0, top + 0.5 - lo[2])]


def wide(u):
    lo, hi = [-56, -33.6, -5.6], [56, 33.6, 4.2]
    pocket = pocket_for(u, lo)
    screen = u["pictures"]["Screen"]
    u["pictures"]["Screen"] = at_height(screen, 4.95)
    return {"Shell": [cut("case", lo, hi, pocket), box("face", [-52.5, -30, 4.2], [52.5, 30, 4.5]),
                      bezel("dark", screen, 3.2, 4.5, 4.8)]}, [box("", lo, hi)], round_pocket(lo, hi, pocket), []


def multi(u):
    v = u["fold"] == "v"
    if v:
        lo, hi, l0, l1 = [-57.5, -70.7, -13.4], [57.5, -2.8, -1.5], [-56.5, 2.8, -10.8], [56.5, 71.7, -1.5]
        hinge = rod("steel", [0, 0, -1.4], 2.6, 108, "x")
        lower, upper = "Screen_Lower", "Screen_Upper"
    else:
        lo, hi, l0, l1 = [-87, -48, -12], [-2.8, 48, -1.5], [2.8, -48, -12], [86.8, 48, -1.5]
        hinge = rod("steel", [0, 0, -1.4], 2.6, 88, "y")
        lower, upper = "Screen_Left", "Screen_Right"
    pocket = pocket_for(u, lo)
    face = lambda a, b: box("face", [a[0] + 3, a[1] + 3, -1.5], [b[0] - 3, b[1] - 3, -1.2])
    shell = [cut("case", lo, hi, pocket), face(lo, hi), bezel("dark", u["pictures"][lower], 2.6, -1.2, -1.0), hinge]
    lid = [box("case", l0, l1), face(l0, l1), bezel("dark", u["pictures"][upper], 2.6, -1.2, -1.0)]
    for k in (lower, upper):
        u["pictures"][k] = at_height(u["pictures"][k], -0.85)
    return {"Shell": shell, "Lid": lid}, [box("", lo, hi)], round_pocket(lo, hi, pocket), [box("", l0, l1)]


def panorama(u):
    lo, hi = [-41, -67.7, -0.5], [41, -11.5, 11.2]
    pocket = pocket_for(u, lo)
    rails = [box("dark", [x0, -67.7, -0.5], [x1, 65.4, 14]) for x0, x1 in ((-44.1, -41), (41, 44.1))]
    shell = [cut("case", lo, hi, pocket), box("silver", [-38, -65, 11.2], [38, -15, 11.5]),
             box("dark", [-36, -39, 11.5], [36, -19, 11.7]), box("case", [2, -53.6, 11.5], [29.5, -47, 11.8]), *rails]
    # The mirror's plate, in its pivot's frame (0, -6.75, 4.5), and the lid's, in its own (0, 71.15, 4.3 off that).
    mirror = [box("case", [-40.6, -4.2, -4.2], [40.6, 73.6, -2.6]), box("dark", [-40.6, -4.2, -2.6], [40.6, 73.6, 3.3])]
    lid = [box("case", [-43, -71.5, 3.4], [43, 2.6, 9.6]), box("dark", [-39, -68, 2.4], [39, -4, 3.4]),
           rod("case", [0, 0, 0], 2.8, 78, "x")]
    u["pictures"]["Screen_LCD"] = at_height(u["pictures"]["Screen_LCD"], 2.2)
    u["pictures"]["Screen"] = at_height(u["pictures"]["Screen"], 3.45)
    return {"Shell": shell, "MirrorPlate": mirror, "Lid": lid}, [box("", lo, hi), *[box("", *corner_pair(r)) for r in rails]], \
        [*round_pocket(lo, hi, pocket), *[box("", *corner_pair(r)) for r in rails]], [box("", [-43, -71.5, 2.4], [43, 2.6, 9.6])]


def corner_pair(b):
    return [m - s / 2 for m, s in zip(b[2], b[3])], [m + s / 2 for m, s in zip(b[2], b[3])]


# The Table Top's hood leans back: its front goes up and back from FOOT, UP along it and BACK along its top.
LEAN = -31.0
FOOT = (-43.0, 90.0)
BACK = (math.cos(math.radians(LEAN)), math.sin(math.radians(LEAN)))
UP = (-BACK[1], BACK[0])


def hood(color, x0, x1, v0, v1, u0, u1):
    """A box of the hood: across, back from its front, and up it."""
    v, w = (v0 + v1) / 2, (u0 + u1) / 2
    return ["box", color, [round((x0 + x1) / 2, 3), round(FOOT[0] + BACK[0] * v + UP[0] * w, 3), round(FOOT[1] + BACK[1] * v + UP[1] * w, 3)],
            [round(x1 - x0, 3), round(v1 - v0, 3), round(u1 - u0, 3)], LEAN]


def table(u):
    lo, hi = [-62, -52, 5.8], [62, 86, 40]
    pocket = pocket_for(u, lo)
    m, right, down, _ = u["pictures"]["Screen"]
    lean = math.degrees(math.atan2(-down[2], -down[1]))
    c, n = math.cos(math.radians(lean)), math.sin(math.radians(lean))
    # The mirror lies on a dark slab as wide as the hood is inside, just under it.
    slab = ["box", "dark", [0, round(m[1] + n * 2.2, 3), round(m[2] - c * 2.2, 3)], [115, 62, 4], round(lean, 3)]
    deck = box("dark", [-61, -115, 0], [61, -52, 36])
    neck = box("case", [-58, -20, 40], [58, 80, 84])
    whole = hood("", -62, 62, 0, 120.5, 0, 102)
    shell = [deck, box("print", [-57, -111, 36], [57, -58, 36.4]), cut("dark", lo, hi, pocket),
             box("dark", [-40, 60, 0], [40, 72, 5.8]), neck,
             hood("case", -62, -58, 0, 120.5, 0, 102), hood("case", 58, 62, 0, 120.5, 0, 102), hood("case", -58, 58, 0, 120.5, 99, 102),
             hood("case", -58, 58, 0, 120.5, 0, 3), hood("case", -58, 58, 117.5, 120.5, 3, 99),
             hood("dark", -58, 58, 3, 114.5, 90, 99), hood("dark", -58, -57.4, 2, 114.5, 3, 90), hood("dark", 57.4, 58, 2, 114.5, 3, 90),
             hood("dark", -57.4, 57.4, 110.5, 114.5, 3, 90),
             hood("dark", -58, 58, -2, 2, 82, 100), hood("dark", -58, 58, -2, 2, 2, 17), hood("dark", -58, -50, -2, 2, 17, 82),
             hood("dark", 50, 58, -2, 2, 17, 82), slab]
    body = [deck, neck, whole]
    return {"Shell": shell}, [*body, *round_pocket(lo, hi, pocket)], [*body, *round_pocket(lo, hi, pocket)], []


FAMILIES = {"wide-screen": wide, "multi-screen": multi, "panorama": panorama, "table-top": table}


def cap(name, least, greatest, color):
    """A control, in its pivot's frame."""
    m = [(a + b) / 2 for a, b in zip(least, greatest)]
    s = [b - a for a, b in zip(least, greatest)]
    if name == "DPad":
        arm = s[0] * 0.17
        return [box(color, [least[0], m[1] - arm, least[2]], [greatest[0], m[1] + arm, greatest[2]]),
                box(color, [m[0] - arm, least[1], least[2]], [m[0] + arm, greatest[1], greatest[2] - 0.05])]
    if name == "Stick":
        return [rod(color, m, s[0] * 0.32, s[2], "z"), rod(color, [m[0], m[1], least[2] + 1.5], s[0] / 2, 3, "z")]
    if abs(s[0] - s[1]) < 0.3:
        return [rod(color, m, s[0] / 2, s[2], "z")]
    return [box(color, least, greatest)]


def main():
    data = json.loads((HERE / "game_and_watch_measures.json").read_text(encoding="utf-8"))
    SCENES.mkdir(parents=True, exist_ok=True)
    rows = []
    for name, u in data.items():
        if name.startswith("_"):
            continue
        fam = u["family"]
        c = {k: v for k, v in u["colors"].items() if v}
        c.setdefault("dark", DARK)
        c.setdefault("face", PLATE.get(name, GOLD))
        c.setdefault("button", [44, 46, 50] if fam == "multi-screen" else RED)
        c.setdefault("pill", [60, 60, 62] if fam == "multi-screen" else PILL)
        c.setdefault("stick", c["button"])
        c.update(steel=STEEL, silver=SILVER, print=[12, 12, 13])
        shapes, body, pointer, lid = FAMILIES[fam](u)
        on = {"Lid": "LidPivot", "MirrorPlate": "MirrorPivot"}
        x, y, z = u["acl"]
        shapes["Shell"].append(rod("steel", [x, y, z - 1.2], 0.9, 2.4, "z"))
        for part, (least, greatest) in u["parts"].items():
            if part.startswith("Cell"):
                continue                                # the game's own cells go there
            color = "case" if part == "BatteryCover" else "pill" if part in u["aux"] else "stick" if part == "Stick" else "button"
            if part == "BatteryCover" and fam == "table-top":
                color = "dark"
            shapes[part] = cap(part, least, greatest, color)
            on[part] = part + "Pivot"
        used = {s[1] for v in shapes.values() for s in v}
        # A parent before what is on it.
        pivots = sorted(([k, *v] for k, v in u["pivots"].items()), key=lambda p: (0 if not p[2] else 1 if p[2] == "MirrorPivot" else 2))
        row = {k: u[k] for k in ("label", "game", "family", "frame", "fold", "screens", "presses", "rockers", "aux", "acl", "cells", "plus")}
        row.update(colors={k: v for k, v in c.items() if k in used}, pivots=pivots, on={k: v for k, v in on.items() if k in shapes},
                   shapes=shapes, pictures=u["pictures"], body=[corners(b) for b in body], pointer=[corners(b) for b in pointer],
                   lid=[corners(b) for b in lid])
        rows.append((name, row))
        (SCENES / f"{name}.tscn").write_text(f"""[gd_scene format=3]

; {u['label']}. Made by Tools/gen/gen_game_and_watch.py: do not edit by hand. The script builds the body.
[ext_resource type="Script" path="res://Scripts/Objects/system_models/game_and_watch_model.gd" id="1_model"]

[sub_resource type="QuadMesh" id="QuadMesh_screen"]
size = Vector2(0.05, 0.03)

[node name="GameAndWatch" type="Node3D"]
script = ExtResource("1_model")
unit = "{name}"

[node name="HandheldScreen" type="MeshInstance3D" parent="."]
visible = false
mesh = SubResource("QuadMesh_screen")
""", encoding="utf-8", newline="\n")
    out = ["## The sixteen Game & Watches the gw core plays. MADE by Tools/gen/gen_game_and_watch.py: change that, never this.",
           "##",
           "## game: its file's name without the extension. screens: x, y, w, h as shares of the core's whole picture. aux: where",
           "## the core draws each button, the same way. presses, rockers: which pad button each cap is. acl: the pin, mm. plus: which",
           "## way each cell's + lies. body, lid: convex collision pieces, mm, in the frames of the Shell and Lid nodes; pointer: the",
           "## body's for a pointer, its battery bay open. The rest is the stand-in's shell (GameAndWatchShell).",
           "class_name GameAndWatchUnits", "extends RefCounted", "", "const ROWS: Dictionary = {"]
    for name, row in rows:
        out.append(f'\t"{name}": {{')
        out += [f"\t\t{json.dumps(k)}: {json.dumps(v)}," for k, v in row.items()]
        out.append("\t},")
    out += ["}", "", "", "## A unit's row, the caller's to change; {} for none.", "static func row(unit: String) -> Dictionary:",
            "\treturn (ROWS.get(unit, {}) as Dictionary).duplicate()", ""]
    UNITS_GD.write_text("\n".join(out), encoding="utf-8", newline="\n")
    print("wrote", UNITS_GD.name, "and", len(rows), "scenes")


if __name__ == "__main__":
    main()
