"""Write RetroXR/Scripts/Objects/peripherals/rob/rob_geometry.gd from the R.O.B. models.

R.O.B. (NES-012) and its Gyro and Block Sets are modeled in RetroXR-models
(nintendo/nes/rob, nintendo/nes/rob-parts). The game's primitive stand-ins are built
from the SAME rig: every pivot and anchor's transform under its parent, and every
mesh's bounding box in its node's frame, read here straight out of each GLB's glTF
JSON (no Blender). So the primitive's pivots are where the model's are, the drive
turns the same nodes whichever is worn, and the xenu.rob mod only moves the model's
meshes onto them.

    python Tools/gen/gen_rob_geometry.py [--models ~/retroxr-models]

Meters, the GLB's frame (+Y up, the table at y = 0, R.O.B.'s face toward +Z).
"""

import argparse
import json
import math
import os
import struct

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "RetroXR", "Scripts", "Objects", "peripherals", "rob", "rob_geometry.gd")

ROB_GLB = "nintendo/nes/rob/exports/nes_rob_mobile_clean.glb"
PARTS = ["gyro", "holder", "tray", "spinner", "gyrohand_l", "gyrohand_r", "block",
         "blocktray1", "blocktray2", "blocktray3", "blocktray4", "blocktray5",
         "blockhand_l", "blockhand_r"]
PART_GLB = "nintendo/nes/rob-parts/exports/{p}/rob_parts_{p}_mobile_clean.glb"


def read_gltf(path):
    with open(path, "rb") as f:
        data = f.read()
    magic, _version, _length = struct.unpack("<III", data[:12])
    assert magic == 0x46546C67, path
    jlen = struct.unpack("<I", data[12:16])[0]
    return json.loads(data[20:20 + jlen])


def quat_to_cols(q):
    x, y, z, w = q
    # Rotation matrix columns (Godot's Transform3D takes basis COLUMNS).
    m = [
        [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
        [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
        [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)],
    ]
    return [[m[r][c] for r in range(3)] for c in range(3)]


def fmt(v):
    v = 0.0 if abs(v) < 5e-7 else v
    return ("%.6f" % v).rstrip("0").rstrip(".") if "." in ("%.6f" % v) else "%.6f" % v


def vec(v):
    return "Vector3(%s, %s, %s)" % tuple(fmt(c) for c in v)


def xform(node):
    t = node.get("translation", [0.0, 0.0, 0.0])
    q = node.get("rotation", [0.0, 0.0, 0.0, 1.0])
    s = node.get("scale", [1.0, 1.0, 1.0])
    cols = quat_to_cols(q)
    cols = [[c * s[i] for c in cols[i]] for i in range(3)]
    return "Transform3D(%s, %s, %s, %s)" % (vec(cols[0]), vec(cols[1]), vec(cols[2]), vec(t))


def mesh_aabb(j, mesh_index):
    lo = [math.inf] * 3
    hi = [-math.inf] * 3
    for prim in j["meshes"][mesh_index]["primitives"]:
        acc = j["accessors"][prim["attributes"]["POSITION"]]
        for i in range(3):
            lo[i] = min(lo[i], acc["min"][i])
            hi[i] = max(hi[i], acc["max"][i])
    return lo, [hi[i] - lo[i] for i in range(3)]


def rows(path):
    """[name, parent name ("" = the root), local transform, AABB or None], parents first."""
    j = read_gltf(path)
    nodes = j["nodes"]
    parent = {}
    for i, n in enumerate(nodes):
        for c in n.get("children", []):
            parent[c] = i
    root = j["scenes"][j.get("scene", 0)]["nodes"][0]
    out = []

    def walk(i):
        for c in nodes[i].get("children", []):
            n = nodes[c]
            par = "" if i == root else nodes[i]["name"]
            aabb = None
            if "mesh" in n:
                lo, size = mesh_aabb(j, n["mesh"])
                aabb = "AABB(%s, %s)" % (vec(lo), vec(size))
            out.append((n["name"], par, xform(n), aabb))
            walk(c)

    walk(root)
    return out


def emit_rows(lines, indent, data):
    for name, par, xf, aabb in data:
        lines.append('%s["%s", "%s", %s, %s],' % (indent, name, par, xf, aabb if aabb else "AABB()"))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--models", default=os.path.expanduser("~/retroxr-models"))
    args = ap.parse_args()
    lines = [
        "## WRITTEN by Tools/gen/gen_rob_geometry.py from RetroXR-models' R.O.B. (nintendo/nes/rob)",
        "## and its Gyro and Block Sets (nintendo/nes/rob-parts): change the generator or the",
        "## models, never this file. Each row is [node, parent (\"\" = the object's root), its",
        "## transform under the parent, the mesh's bounding box in its own frame (AABB() for a",
        "## node with no mesh)], parents first. Meters; +Y up, the table at y = 0, R.O.B.'s",
        "## face toward +Z.",
        "class_name RobGeometry",
        "extends RefCounted",
        "",
        "const ROB := [",
    ]
    emit_rows(lines, "\t", rows(os.path.join(args.models, ROB_GLB)))
    lines.append("]")
    lines.append("")
    lines.append("const PARTS := {")
    for p in PARTS:
        lines.append('\t"%s": [' % p)
        emit_rows(lines, "\t\t", rows(os.path.join(args.models, PART_GLB.format(p=p))))
        lines.append("\t],")
    lines.append("}")
    lines.append("")
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))
    print("wrote", OUT)


if __name__ == "__main__":
    main()
