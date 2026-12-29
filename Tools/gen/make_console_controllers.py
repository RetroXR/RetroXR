#!/usr/bin/env python3
"""Write the stand-ins of the console makers' own controllers (ConsoleController), read off RetroXR-models' models.

    python Tools/gen/make_console_controllers.py ../RetroXR-models [kind ...]

Each is a GLB with the model's own nodes (names, pivots, markers) and plain blocks for its shapes: every part of a
material is cut into cells and each cell becomes its convex hull, in the material's color. No texture, no print, no
mark. So a mod's model and the stand-in answer to the same names. Needs numpy and scipy.
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np
from scipy.spatial import ConvexHull, QhullError

OUT = Path(__file__).resolve().parents[2] / 'RetroXR/imported-assets/peripherals/console_controllers'
# kind -> (exports folder in RetroXR-models, cell in mm)
KINDS = {
    'dc_arcade_stick': ('sega/dreamcast/arcade-stick/exports', 38),
    'dc_twin_stick': ('sega/dreamcast/twin-stick/exports', 38),
    'dc_fishing': ('sega/dreamcast/fishing-controller/exports', 24),
    'dc_race': ('sega/dreamcast/race-controller/exports', 40),
    'saturn_mission_us': ('sega/saturn/mission-stick/exports/us', 34),
    'saturn_mission_jp': ('sega/saturn/mission-stick/exports/jp', 34),
    'pce_avenue6': ('nec/pc-engine/avenue-pad-6/exports', 24),
    'pce_arcade6': ('nec/pc-engine/arcade-pad-6/exports', 24),
    'jaguar_pro': ('atari/jaguar/procontroller/exports', 24),
    'sms_sports_us': ('sega/master-system/sports-pad/exports/us', 30),
    'sms_sports_jp': ('sega/master-system/sports-pad/exports/jp', 30),
    'sms_paddle': ('sega/master-system/paddle/exports', 24),
    'a2600_driving': ('atari/2600/driving/exports/driving', 24),
    'a2600_trakball': ('atari/2600/trak-ball/exports', 32),
    'a2600_keypad': ('atari/2600/keyboard-controller/exports/cx50', 24),
    'a2600_kids': ('atari/2600/keyboard-controller/exports/cx23', 24),
    'dc_maraca': ('sega/dreamcast/maracas/exports', 30),
    'dc_maraca_sensor': ('sega/dreamcast/maracas/exports/sensor', 30),
    'dc_maraca_bar': ('sega/dreamcast/maracas/exports/bar', 60),
    'jaguar_teamtap': ('atari/jaguar/team-tap/exports', 24),
    'pce_multitap': ('nec/pc-engine/multitap/exports', 24),
    'saturn_6player_us': ('sega/saturn/multitap/exports/us', 24),
    'saturn_6player_jp': ('sega/saturn/multitap/exports/hss0103', 24),
    'genesis_tap_mk1654': ('sega/genesis/team-player/exports/mk1654', 24),
    'genesis_tap_mk1647': ('sega/genesis/team-player/exports/mk1647', 24),
    'genesis_tap_jp': ('sega/genesis/team-player/exports/jp', 24),
    'genesis_tap_eu': ('sega/genesis/team-player/exports/eu', 24),
    'saturn_racer_us': ('sega/saturn/arcade-racer/exports/us', 38),
    'saturn_racer_hss0115': ('sega/saturn/arcade-racer/exports/hss0115', 38),
    'saturn_racer_hss0141': ('sega/saturn/arcade-racer/exports/hss0141', 38),
    'coleco_super_action': ('coleco/colecovision/super-action-controller/exports/us', 26),
    'coleco_wheel': ('coleco/colecovision/expansion-2/exports/us', 38),
    'coleco_roller': ('coleco/colecovision/roller-controller/exports/us', 38),
    'genesis_activator': ('sega/genesis/activator/exports/ring', 90),
}
SKIP = ('print', 'label', 'mark', 'decal', 'cavity', 'logo', 'word', 'legend', 'text', 'screw', 'pin', 'contact')
# A hull keeps the points furthest along these: a box's faces, edges and corners, and a ring round each axis.
WAYS = [(x, y, z) for x in (-1, 0, 1) for y in (-1, 0, 1) for z in (-1, 0, 1) if (x, y, z) != (0, 0, 0)]
WAYS += [w for i in range(12) for c, s in [(np.cos(np.pi * (i + 0.5) / 6), np.sin(np.pi * (i + 0.5) / 6))]
         for w in ((c, 0, s), (c, s, 0), (0, c, s))]
WAYS = np.array(WAYS, float)
SMALL = 5.0         # a loose part of a body under this across is left out, mm
BODY = ('Body', 'Base')


def load(path):
    raw = path.read_bytes()
    n = struct.unpack('<I', raw[12:16])[0]
    return json.loads(raw[20:20 + n]), raw[28 + n:]


def accessor(g, data, index):
    a = g['accessors'][index]
    v = g['bufferViews'][a['bufferView']]
    kind = {5121: 'u1', 5123: '<u2', 5125: '<u4', 5126: '<f4'}[a['componentType']]
    wide = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
    at = v.get('byteOffset', 0) + a.get('byteOffset', 0)
    assert v.get('byteStride', 0) in (0, wide * np.dtype(kind).itemsize)
    return np.frombuffer(data, kind, a['count'] * wide, at).reshape(-1, wide)


def pieces(points, faces):
    """The connected parts of a triangle soup, welded by position."""
    _, weld = np.unique(np.round(points * 1e5).astype(int), axis=0, return_inverse=True)
    f = weld.reshape(-1)[faces]
    root = np.arange(f.max() + 1)

    def find(i):
        while root[i] != i:
            root[i] = root[root[i]]
            i = root[i]
        return i
    for a, b, c in f:
        root[find(a)] = find(b)
        root[find(b)] = find(c)
    tag = np.array([find(a) for a in f[:, 0]])
    return [faces[tag == t] for t in np.unique(tag)]


def clip(poly, axis, at, keep):
    out = []
    for i, p in enumerate(poly):
        q = poly[(i + 1) % len(poly)]
        a, b = (p[axis] - at) * keep, (q[axis] - at) * keep
        if a >= 0:
            out.append(p)
        if a * b < 0:
            out.append(p + (q - p) * (a / (a - b)))
    return out


def hull(points, walls):
    """A convex hull as a triangle soup, without the faces that lie on a cut."""
    p = np.unique(np.round(points, 5), axis=0)
    if len(p) < 4:
        return []
    p = p[np.unique(np.argmax(p @ WAYS.T, 0))]
    if len(p) < 4:
        return []
    try:
        h = ConvexHull(p, qhull_options='QJ Pp')
    except QhullError:
        return []
    out = []
    for s, e in zip(h.simplices, h.equations):
        t = p[s]
        if any(np.all(np.abs(t[:, a] - w) < 2e-5) for a, w in walls):
            continue
        if np.dot(np.cross(t[1] - t[0], t[2] - t[0]), e[:3]) < 0:
            t = t[::-1]
        out.append(t)
    return out


def keycap(points):
    """A key as a block with its top drawn in."""
    lo, hi = points.min(0), points.max(0)
    mid, half = (lo + hi) / 2, (hi - lo) / 2
    return hull(np.array([mid + half * (x * w, y, z * w) for y, w in ((-1, 1), (1, 0.8)) for x in (-1, 1) for z in (-1, 1)]), [])


def blocks(points, faces, cell, small):
    tri = points[faces]
    lo, hi = tri.min((0, 1)), tri.max((0, 1))
    if (hi - lo).max() * 1000 < small:
        return []
    n = np.maximum(1, np.round((hi - lo) * 1000 / cell).astype(int))
    walls = [(a, lo[a] + (hi[a] - lo[a]) * i / n[a]) for a in range(3) for i in range(1, n[a])]
    cells = {}
    for t in tri:
        parts = {(): [v for v in t]}
        for a in range(3):
            step = (hi[a] - lo[a]) / n[a] if n[a] > 1 else 1.0
            split = {}
            for key, poly in parts.items():
                span = [p[a] for p in poly]
                first = 0 if n[a] == 1 else int(np.clip((min(span) - lo[a]) / step, 0, n[a] - 1))
                last = 0 if n[a] == 1 else int(np.clip((max(span) - lo[a]) / step, 0, n[a] - 1))
                for i in range(first, last + 1):
                    q = poly
                    if i > first:
                        q = clip(q, a, lo[a] + step * i, 1)
                    if i < last and q:
                        q = clip(q, a, lo[a] + step * (i + 1), -1)
                    if len(q) > 2:
                        split[key + (i,)] = q
            parts = split
        for key, poly in parts.items():
            cells.setdefault(key, []).extend(poly)
    out = []
    for pts in cells.values():
        out += hull(np.array(pts), walls)
    return out


def write(path, g, meshes):
    blob, views, accs, out = b'', [], [], []

    def put(arr, target, kind, bounds=False):
        nonlocal blob
        views.append({'buffer': 0, 'byteOffset': len(blob), 'byteLength': arr.nbytes, 'target': target})
        a = {'bufferView': len(views) - 1, 'componentType': 5126, 'count': len(arr), 'type': kind}
        if bounds:
            a['min'], a['max'] = arr.min(0).tolist(), arr.max(0).tolist()
        accs.append(a)
        blob += arr.tobytes()
        return len(accs) - 1

    for name, tris, colors in meshes:
        pos = np.array(tris, '<f4').reshape(-1, 3)
        t = pos.reshape(-1, 3, 3)
        nor = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
        nor /= np.maximum(np.linalg.norm(nor, axis=1, keepdims=True), 1e-20)
        out.append({'name': name, 'primitives': [{'material': 0, 'attributes': {
            'POSITION': put(pos, 34962, 'VEC3', True), 'NORMAL': put(np.repeat(nor, 3, 0).astype('<f4'), 34962, 'VEC3'),
            'COLOR_0': put(np.repeat(np.array(colors, '<f4'), 3, 0).astype('<f4'), 34962, 'VEC4')}}]})
    doc = {'asset': {'version': '2.0', 'generator': 'make_console_controllers.py'}, 'scene': 0, 'scenes': g['scenes'][:1],
           'nodes': g['nodes'], 'meshes': out, 'accessors': accs, 'bufferViews': views, 'buffers': [{'byteLength': len(blob)}],
           'materials': [{'name': 'Plastic', 'pbrMetallicRoughness': {'metallicFactor': 0, 'roughnessFactor': 0.5}}]}
    text = json.dumps(doc, separators=(',', ':')).encode()
    text += b' ' * (-len(text) % 4)
    path.write_bytes(b'glTF' + struct.pack('<II', 2, 28 + len(text) + len(blob)) + struct.pack('<I', len(text)) + b'JSON'
                     + text + struct.pack('<I', len(blob)) + b'BIN\0' + blob)


def main():
    models = Path(sys.argv[1]).resolve()
    OUT.mkdir(parents=True, exist_ok=True)
    for kind in sys.argv[2:] or KINDS:
        where, cell = KINDS[kind]
        src = next(iter(sorted((models / where).glob('*_mobile_clean_lod2.glb'))))
        g, data = load(src)
        meshes = []
        for node in g['nodes']:
            node.pop('extras', None)
            if 'mesh' not in node:
                continue
            tris, colors = [], []
            small = SMALL if node['name'] in BODY else 0.5
            for prim in g['meshes'][node['mesh']]['primitives']:
                mat = g['materials'][prim['material']]
                if any(s in mat['name'].lower() for s in SKIP) or mat.get('alphaMode', 'OPAQUE') == 'BLEND':
                    continue
                pts = accessor(g, data, prim['attributes']['POSITION']).astype(float)
                idx = accessor(g, data, prim['indices']).astype(int).reshape(-1, 3)
                color = mat.get('pbrMetallicRoughness', {}).get('baseColorFactor', [1, 1, 1, 1])[:3] + [1.0]
                for part in pieces(pts, idx) if not node['name'].startswith('Key') else [None]:
                    made = blocks(pts, part, cell, small) if part is not None else keycap(pts[idx.reshape(-1)])
                    tris += made
                    colors += [color] * len(made)
            if not tris:
                node.pop('mesh')
                continue
            node['mesh'] = len(meshes)
            meshes.append((node['name'], tris, colors))
        write(OUT / (kind + '.glb'), g, meshes)
        print('%-18s %5d triangles in %2d parts, %4d KB' % (kind, sum(len(m[1]) for m in meshes), len(meshes),
                                                          (OUT / (kind + '.glb')).stat().st_size // 1024))


if __name__ == '__main__':
    main()
