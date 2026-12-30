#!/usr/bin/env python3
"""The Nintendo 64 and the 64DD drive RetroXR ships: RetroXR-models' own unbranded ones
(nintendo/n64/console and nintendo/n64/64dd, their mobile_clean exports).

The console is joined to be cheap to draw: every part that never moves goes into one
mesh, Body, a surface per material, and the many flat-colored materials share two (Parts,
Metal) with the color on the vertices. What moves keeps its node, its name and its hinge:
POWER, RESET, the two dust flaps, the lamp, the EXT cover. The memory bay's lid is an
object of its own in the game (expansion_cover.tscn), so it goes to n64_lid.glb, its
origin on its seat. Parts only a translucent shell shows are left out.

The drive's three levels keep their meshes and nodes.

No marks. The exports are unbranded, and what they still carried is taken out here:
  * the console's lettering atlas has the Nintendo oval in a cell nothing uses: blanked,
    in the color, the alpha and the normal map;
  * the console's blank oval pad (NintendoOval) is left out;
  * the drive's rating label has the VCCI council's mark: painted over.
--verify reads the written files back and fails if any of the three is there.

Textures are written beside the GLBs, which name them, so the drive's levels share one
set. Their .import files are written once (VRAM Compressed, streamed) and then Godot's.

    python Tools/glb/prepare_n64_hardware.py [--src ~/retroxr-models/nintendo/n64] [--verify]
"""
from __future__ import annotations

import argparse
import io
import json
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from prepare_n64_pad import read_glb, write_glb  # noqa: E402

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CONSOLES = os.path.join(REPO, "RetroXR", "imported-assets", "consoles")
CONSOLE_DIR = os.path.join(CONSOLES, "nintendo_64")
DRIVE_DIR = os.path.join(CONSOLES, "nintendo_64dd")

# Shown only by a translucent shell (the xenu.n64 mod's colors).
INNER = {"ShellLiner", "UpperInner", "LowerInner", "Interior", "HeatSpreader"}
# The blank oval pad, and a legend whose UVs are one transparent texel.
DROPPED = INNER | {"NintendoOval", "UndersideVoltage"}
# node: what is baked into it. Each keeps its own origin.
MOVING = {"PowerSwitch": [], "ResetButton": [], "CartridgeFlapFront": [], "CartridgeFlapRear": [],
          "PowerLED": [], "EXTCover": ["EXTCoverLegend"]}
LID = ("ExpansionCover", ["ExpansionCoverMouldCircles", "MemoryCoverMouldCode"])

# The same plastic under several names (its inside, its edges): one surface.
SAME = {"CharcoalInside_ABS": "Charcoal_ABS", "CharcoalPartition_ABS": "Charcoal_ABS", "CharcoalOpen_ABS": "Charcoal_ABS",
        "BaseInside_ABS": "Base_ABS", "BasePartition_ABS": "Base_ABS", "BaseOpen_ABS": "Base_ABS",
        "FrontFoot_ABS": "Base_ABS", "FrontFootInside_ABS": "Base_ABS"}
# Flat colors that go on the vertices of one shared material: (metallic, roughness, brightest).
PARTS = {"Connector_Insulator", "ControllerSocket_ABS", "ControllerSocket_CavityMid", "ControllerSocket_Cavity",
         "Feet_Rubber", "PCB_Green"}
METAL = {"Shield_Steel", "Shield_Steel_Dull", "Contact_Alloy", "Contact_Nickel_Dull", "Fastener_YellowChromate"}
SHARED = {"Parts": (0.0, 0.52, 0.5), "Metal": (0.85, 0.34, 0.6)}
GOES = {**{n: "Parts" for n in PARTS}, **{n: "Metal" for n in METAL}}

# The atlas cell the oval is in, as fractions of the picture (left, top, right, bottom).
OVAL_CELL = (0.505, 0.79, 1.0, 0.93)
# The VCCI mark's box on the drive's rating label.
VCCI_BOX = (0.862, 0.44, 0.965, 0.625)

# image in the source: (file, width; None = as it is, is a normal map, High Quality)
CONSOLE_IMAGES = {"plastic_normal": ("n64_grain_normal.png", None, True, False),
                  "emboss_normal": ("n64_emboss_normal.png", 512, True, False),
                  "emboss_atlas": ("n64_emboss.png", 512, False, False),
                  "onoff_marks": ("n64_onoff_marks.png", 240, False, True),
                  "serial": ("n64_serial.png", 1024, False, True)}
DRIVE_IMAGES = {"grain_normal": ("n64dd_grain_normal.png", 128, True, False),
                "rating_label_clean": ("n64dd_rating_label.png", 932, False, True),
                "serial_sticker": ("n64dd_serial_sticker.png", 480, False, False),
                "molded_clean_normal_512": ("n64dd_molded_normal.png", 512, True, False)}

IMPORT = """[remap]

importer="streamed_texture_2d"
type="StreamedTexture2D"

[deps]

source_file="res://{res}"

[params]

compress/high_quality={hq}
compress/hdr_compression=1
compress/normal_map={normal}
compress/channel_pack=0
roughness/mode=0
roughness/src_normal=""
streaming/min_lod_override=0
streaming/max_lod_override=0
"""

DTYPE = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


# ── reading ──────────────────────────────────────────────────────────────────

def accessor(gltf: dict, blob: bytes, i: int) -> np.ndarray:
    a = gltf["accessors"][i]
    v = gltf["bufferViews"][a["bufferView"]]
    w = WIDTH[a["type"]]
    t = DTYPE[a["componentType"]]
    if v.get("byteStride", w * t().nbytes) != w * t().nbytes:
        raise SystemExit(f"accessor {i} is interleaved")
    return np.frombuffer(blob, t, a["count"] * w, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, w)


def picture(gltf: dict, blob: bytes, i: int) -> Image.Image:
    v = gltf["bufferViews"][gltf["images"][i]["bufferView"]]
    at = v.get("byteOffset", 0)
    return Image.open(io.BytesIO(blob[at:at + v["byteLength"]]))


def matrix(node: dict) -> np.ndarray:
    m = np.eye(4)
    x, y, z, w = node.get("rotation", [0, 0, 0, 1])
    m[:3, :3] = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                          [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                          [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]) \
        @ np.diag(node.get("scale", [1, 1, 1]))
    m[:3, 3] = node.get("translation", [0, 0, 0])
    return m


def worlds(gltf: dict) -> dict[int, np.ndarray]:
    out: dict[int, np.ndarray] = {}
    stack = [(i, np.eye(4)) for i in gltf["scenes"][gltf.get("scene", 0)]["nodes"]]
    while stack:
        i, up = stack.pop()
        out[i] = up @ matrix(gltf["nodes"][i])
        stack += [(c, out[i]) for c in gltf["nodes"][i].get("children", [])]
    return out


# ── the pictures, without marks ──────────────────────────────────────────────

def pixels(box: tuple, size: tuple[int, int]) -> tuple[int, int, int, int]:
    return (int(box[0] * size[0]), int(box[1] * size[1]), int(np.ceil(box[2] * size[0])), int(np.ceil(box[3] * size[1])))


def without_marks(name: str, img: Image.Image) -> Image.Image:
    img = img.copy()
    if name == "emboss_normal":
        img = img.convert("RGB")
        img.paste((128, 128, 255), pixels(OVAL_CELL, img.size))
    elif name == "emboss_atlas":
        img = img.convert("RGBA")
        img.paste(img.getpixel((0, 0))[:3] + (0,), pixels(OVAL_CELL, img.size))
    elif name == "rating_label_clean":
        img = img.convert("RGBA")
        box = pixels(VCCI_BOX, img.size)
        img.paste(img.getpixel((box[0] - 2, box[1] - 2)), box)
    return img


def write_images(out_dir: str, gltf: dict, blob: bytes, table: dict, clean=without_marks) -> None:
    """The pictures `table` names (any other of the source's is left out), each through `clean`."""
    for i, im in enumerate(gltf["images"]):
        name = im["name"]
        if name not in table:
            continue
        file, width, normal, hq = table[name]
        img = clean(name, picture(gltf, blob, i))
        if width and img.width != width:
            img = img.resize((width, round(img.height * width / img.width)), Image.LANCZOS)
        # A block-compressed picture is whole blocks of 4.
        fit = tuple((n + 3) // 4 * 4 for n in img.size)
        if fit != img.size:
            img = img.resize(fit, Image.LANCZOS)
        path = os.path.join(out_dir, file)
        img.save(path, optimize=True)
        if not os.path.exists(path + ".import"):
            res = os.path.relpath(path, os.path.join(REPO, "RetroXR")).replace(os.sep, "/")
            with open(path + ".import", "w", newline="\n") as f:
                f.write(IMPORT.format(res=res, hq=str(hq).lower(), normal=1 if normal else 2))


# ── writing ──────────────────────────────────────────────────────────────────

class Out:
    """A GLB being written: its buffer, and the materials it uses of the source's.

    `shared` are the materials flat colors are gathered into, with the color on the vertices:
    (metallic, roughness, brightest). `goes` says which source material goes into which of
    them, `same` which source material is drawn as which other, `paint` the color of one whose
    own is in a picture that is not shipped. `turn_faces` turns each triangle to face the way
    its normals do."""

    def __init__(self, src: dict, table: dict, shared: dict, goes: dict[str, str], same: dict[str, str],
                 generator: str = "RetroXR prepare_n64_hardware.py", paint: dict | None = None,
                 turn_faces: bool = False) -> None:
        self.src = src
        self.table = table
        self.shared = shared
        self.goes = goes
        self.same = same
        self.paint = paint or {}
        self.turn_faces = turn_faces
        self.blob = bytearray()
        self.g: dict = {"asset": {"version": "2.0", "generator": generator}, "scene": 0,
                        "nodes": [], "meshes": [], "materials": [], "accessors": [], "bufferViews": [],
                        "images": [], "textures": [], "samplers": [{"magFilter": 9729, "minFilter": 9987}]}
        self._mats: dict[str, int] = {}
        self._tex: dict[str, int] = {}

    def add(self, arr: np.ndarray, target: int, normalized: bool = False) -> int:
        self.blob += b"\0" * (-len(self.blob) % 4)
        self.g["bufferViews"].append({"buffer": 0, "byteOffset": len(self.blob), "byteLength": arr.nbytes, "target": target})
        self.blob += arr.tobytes()
        code = {np.dtype(v): k for k, v in DTYPE.items()}[arr.dtype]
        kind = "SCALAR" if arr.ndim == 1 else "VEC%d" % arr.shape[1]
        a = {"bufferView": len(self.g["bufferViews"]) - 1, "componentType": code, "count": len(arr), "type": kind}
        if normalized:
            a["normalized"] = True
        self.g["accessors"].append(a)
        return len(self.g["accessors"]) - 1

    def texture(self, info: dict) -> dict:
        name = self.src["images"][self.src["textures"][info["index"]]["source"]]["name"]
        if name not in self._tex:
            self.g["images"].append({"name": name, "uri": self.table[name][0]})
            self.g["textures"].append({"sampler": 0, "source": len(self.g["images"]) - 1})
            self._tex[name] = len(self.g["textures"]) - 1
        return {**info, "index": self._tex[name]}

    def material(self, name: str) -> int:
        if name in self._mats:
            return self._mats[name]
        if name in self.shared:
            metal, rough, top = self.shared[name]
            m = {"name": name, "pbrMetallicRoughness": {"baseColorFactor": [top, top, top, 1.0], "metallicFactor": metal,
                                                         "roughnessFactor": rough}}
        else:
            m = json.loads(json.dumps(next(x for x in self.src["materials"] if x["name"] == name)))
            pbr = m.get("pbrMetallicRoughness", {})
            for key in ("baseColorTexture", "metallicRoughnessTexture"):
                if key in pbr:
                    pbr[key] = self.texture(pbr[key])
            for key in ("normalTexture", "occlusionTexture"):
                if key in m and self.src["images"][self.src["textures"][m[key]["index"]]["source"]]["name"] in self.table:
                    m[key] = self.texture(m[key])
                else:
                    m.pop(key, None)
        self.g["materials"].append(m)
        self._mats[name] = len(self.g["materials"]) - 1
        return self._mats[name]

    def write(self, path: str) -> None:
        for key in ("images", "textures", "samplers"):
            if not self.g["textures"]:
                self.g.pop(key)
        self.g["buffers"] = [{"byteLength": len(self.blob) + (-len(self.blob) % 4)}]
        write_glb(path, self.g, bytes(self.blob))


def joined(out: Out, src: dict, blob: bytes, parts: list[tuple[int, np.ndarray]]) -> int:
    """One mesh of these nodes' meshes, each moved by its matrix: a surface per material."""
    groups: dict[str, list[dict]] = {}
    for ni, m in parts:
        turn = np.linalg.inv(m[:3, :3]).T
        for prim in src["meshes"][src["nodes"][ni]["mesh"]]["primitives"]:
            mat = src["materials"][prim["material"]]
            at = prim["attributes"]
            pos = accessor(src, blob, at["POSITION"]) @ m[:3, :3].T + m[:3, 3]
            nor = accessor(src, blob, at["NORMAL"]) @ turn.T
            nor /= np.maximum(np.linalg.norm(nor, axis=1, keepdims=True), 1e-12)
            idx = accessor(src, blob, prim["indices"]).reshape(-1).astype(np.uint32)
            if np.linalg.det(m[:3, :3]) < 0:
                idx = idx.reshape(-1, 3)[:, ::-1].reshape(-1)
            if out.turn_faces:
                idx = idx.reshape(-1, 3)
                face = np.cross(pos[idx[:, 1]] - pos[idx[:, 0]], pos[idx[:, 2]] - pos[idx[:, 0]])
                idx = np.where(((face * nor[idx].mean(1)).sum(1) < 0)[:, None], idx[:, ::-1], idx).reshape(-1)
            uv = accessor(src, blob, at["TEXCOORD_0"]) if "TEXCOORD_0" in at else np.zeros((len(pos), 2), np.float32)
            piece = {"POSITION": pos, "NORMAL": nor, "TEXCOORD_0": uv, "idx": idx}
            if "TANGENT" in at:
                tan = accessor(src, blob, at["TANGENT"]).astype(np.float64)
                tan[:, :3] = tan[:, :3] @ m[:3, :3].T
                tan[:, :3] /= np.maximum(np.linalg.norm(tan[:, :3], axis=1, keepdims=True), 1e-12)
                piece["TANGENT"] = tan
            name = mat["name"]
            shared = out.goes.get(name, "")
            if shared:
                own = out.paint.get(name) or mat["pbrMetallicRoughness"]["baseColorFactor"][:3]
                rgb = np.array(own) / out.shared[shared][2]
                piece["COLOR_0"] = np.tile(np.append(np.clip(rgb, 0, 1), 1.0), (len(pos), 1))
            groups.setdefault(shared or out.same.get(name, name), []).append(piece)
    prims = []
    for name, pieces in groups.items():
        attrs = {}
        for key in ("POSITION", "NORMAL", "TANGENT", "TEXCOORD_0", "COLOR_0"):
            if not all(key in p for p in pieces):
                continue
            arr = np.concatenate([p[key] for p in pieces])
            if key == "COLOR_0":
                attrs[key] = out.add(np.round(arr * 65535).astype(np.uint16), 34962, True)
                continue
            attrs[key] = out.add(arr.astype(np.float32), 34962)
            if key == "POSITION":
                out.g["accessors"][-1].update(min=[float(x) for x in arr.astype(np.float32).min(0)],
                                              max=[float(x) for x in arr.astype(np.float32).max(0)])
        base = np.cumsum([0] + [len(p["POSITION"]) for p in pieces[:-1]])
        idx = np.concatenate([p["idx"] + b for p, b in zip(pieces, base)]).astype(np.uint32)
        count = sum(len(p["POSITION"]) for p in pieces)
        prims.append({"attributes": attrs, "indices": out.add(idx.astype(np.uint16) if count < 65535 else idx, 34963),
                      "material": out.material(name)})
    out.g["meshes"].append({"primitives": prims})
    return len(out.g["meshes"]) - 1


def console(src_path: str) -> None:
    src, blob = read_glb(src_path)
    os.makedirs(CONSOLE_DIR, exist_ok=True)
    write_images(CONSOLE_DIR, src, blob, CONSOLE_IMAGES)
    world = worlds(src)
    at = {n["name"]: i for i, n in enumerate(src["nodes"])}
    missing = (DROPPED | set(MOVING) | {x for v in MOVING.values() for x in v} | {LID[0], *LID[1]}) - set(at)
    if missing:
        raise SystemExit(f"the console export has no {sorted(missing)}: it was made again, look at it")
    taken = DROPPED | set(MOVING) | {x for v in MOVING.values() for x in v} | {LID[0], *LID[1]}

    out = Out(src, CONSOLE_IMAGES, SHARED, GOES, SAME)
    # The root is node 0: Godot takes GODOT_single_root only so. Its parts are then the scene
    # root's own children, as the drive's are.
    kids: list[int] = []
    out.g["nodes"].append({"name": "Nintendo64", "children": kids})
    out.g["scenes"] = [{"nodes": [0]}]
    out.g["extensionsUsed"] = ["GODOT_single_root"]

    def put(node: dict) -> None:
        out.g["nodes"].append(node)
        kids.append(len(out.g["nodes"]) - 1)

    still = [(i, world[i]) for n, i in at.items() if "mesh" in src["nodes"][i] and n not in taken]
    put({"name": "Body", "mesh": joined(out, src, blob, still)})
    for name, with_it in MOVING.items():
        seat = np.eye(4)
        seat[:3, 3] = world[at[name]][:3, 3]
        back = np.linalg.inv(seat)
        mesh = joined(out, src, blob, [(at[n], back @ world[at[n]]) for n in [name] + with_it])
        put({"name": name, "mesh": mesh, "translation": [float(x) for x in seat[:3, 3]]})
    # None of the export's empties: the scene has its own markers, and SystemPower takes the first
    # PsuSeat it finds, which in the export is the bay's plug and not where the supply's back rests.
    out.write(os.path.join(CONSOLE_DIR, "n64_console.glb"))

    lid = Out(src, CONSOLE_IMAGES, SHARED, GOES, SAME)
    back = np.linalg.inv(world[at["ExpansionCoverSeat"]])
    mesh = joined(lid, src, blob, [(at[n], back @ world[at[n]]) for n in [LID[0]] + LID[1]])
    lid.g["nodes"] = [{"name": "Lid", "mesh": mesh}]
    lid.g["scenes"] = [{"nodes": [0]}]
    # One node, so the scene's root IS the mesh: the xenu.n64 mod hides the lid's meshes by
    # looking at its children, and would not find one a level down.
    lid.g["extensionsUsed"] = ["GODOT_single_root"]
    lid.write(os.path.join(CONSOLE_DIR, "n64_lid.glb"))


def drive_file(image: str) -> str:
    """The lower levels name smaller copies of the molded text's normals (molded_clean_normal_256):
    one file, the first level's, serves them all."""
    return DRIVE_IMAGES["molded_clean_normal_512" if image.startswith("molded_clean_normal") else image][0]


def drive(exports: str) -> None:
    os.makedirs(DRIVE_DIR, exist_ok=True)
    for level in ("", "_lod1", "_lod2"):
        src, blob = read_glb(os.path.join(exports, f"n64dd_drive_mobile_clean{level}.glb"))
        if not level:
            write_images(DRIVE_DIR, src, blob, DRIVE_IMAGES)
        # Its pictures are the files beside it; the buffer keeps what is not a picture.
        pics = {im["bufferView"] for im in src["images"]}
        keep = bytearray()
        renum = {}
        views = []
        for i, v in enumerate(src["bufferViews"]):
            if i in pics:
                continue
            keep += b"\0" * (-len(keep) % 4)
            start = v.get("byteOffset", 0)
            renum[i] = len(views)
            views.append({**v, "byteOffset": len(keep)})
            keep += blob[start:start + v["byteLength"]]
        for a in src["accessors"]:
            a["bufferView"] = renum[a["bufferView"]]
        src["bufferViews"] = views
        src["images"] = [{"name": im["name"], "uri": drive_file(im["name"])} for im in src["images"]]
        src["buffers"] = [{"byteLength": len(keep) + (-len(keep) % 4)}]
        write_glb(os.path.join(DRIVE_DIR, f"n64dd_drive{level}.glb"), src, bytes(keep))


# ── the check ────────────────────────────────────────────────────────────────

def flat(path: str, box: tuple, channel: str = "") -> bool:
    img = Image.open(path)
    img = img.getchannel(channel) if channel else img.convert("RGB")
    a = np.asarray(img.crop(pixels(box, img.size))).astype(int)
    # Shrunk by a pixel: the edge row is resampled with what is beside it.
    a = a[2:-2, 2:-2].reshape(-1, a.shape[2] if a.ndim == 3 else 1)
    return bool((a.max(0) - a.min(0)).max() <= 6)


def verify() -> int:
    bad = 0

    def check(ok: bool, what: str) -> None:
        nonlocal bad
        bad += not ok
        print(("ok    " if ok else "WRONG ") + what)

    check(flat(os.path.join(CONSOLE_DIR, "n64_emboss_normal.png"), OVAL_CELL), "no oval in the console's lettering normals")
    check(flat(os.path.join(CONSOLE_DIR, "n64_emboss.png"), OVAL_CELL, "A"), "nor in its alpha")
    check(flat(os.path.join(DRIVE_DIR, "n64dd_rating_label.png"), VCCI_BOX), "no VCCI mark on the drive's label")
    # The control: the same test must see lettering where there is some.
    check(not flat(os.path.join(CONSOLE_DIR, "n64_emboss_normal.png"), (0.505, 0.47, 1.0, 0.62)), "the test does see MULTI OUT")
    for folder, file in ((CONSOLE_DIR, "n64_console.glb"), (CONSOLE_DIR, "n64_lid.glb"), (DRIVE_DIR, "n64dd_drive.glb"),
                         (DRIVE_DIR, "n64dd_drive_lod1.glb"), (DRIVE_DIR, "n64dd_drive_lod2.glb")):
        g, blob = read_glb(os.path.join(folder, file))
        names = [n.get("name", "") for n in g["nodes"]]
        tris = sum(g["accessors"][p["indices"]]["count"] // 3 for m in g["meshes"] for p in m["primitives"])
        surfaces = sum(len(g["meshes"][n["mesh"]]["primitives"]) for n in g["nodes"] if "mesh" in n)
        check(not (set(names) & DROPPED), f"{file}: {tris} triangles in {surfaces} surfaces, nothing dropped left in it")
        if file == "n64_console.glb":
            check(not [n for n in names if n.endswith("Seat")], "  and no marker of the export's own")
        for im in g.get("images", []):
            check(os.path.exists(os.path.join(folder, im["uri"])), f"  its {im['uri']} is beside it")
        for m in g["meshes"]:
            for p in m["primitives"]:
                top = int(accessor(g, blob, p["indices"]).max())
                if top >= g["accessors"][p["attributes"]["POSITION"]]["count"]:
                    check(False, f"{file}: an index past its vertices")
    return bad


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--src", default=os.path.join(os.path.expanduser("~"), "retroxr-models", "nintendo", "n64"))
    ap.add_argument("--verify", action="store_true", help="only check what is there")
    a = ap.parse_args()
    if not a.verify:
        console(os.path.join(a.src, "console", "exports", "n64_mobile_clean.glb"))
        drive(os.path.join(a.src, "64dd", "exports"))
    return 1 if verify() else 0


if __name__ == "__main__":
    sys.exit(main())
