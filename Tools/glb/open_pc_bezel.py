"""The PC tower's front with its drive bays OPEN: python Tools/glb/open_pc_bezel.py

tower_mobile.glb's `Bezel` is a solid plate just behind the drives' faces, which is right for the classic tower (its drives are plates on
it) and wrong for the PC built from parts: a real drive's slot, tray and jack are recesses, and the plate stood in them. This cuts the bays
out of it, each with its four inner walls, into tower_bezel_open.glb beside it. RetroSystemModelPCModular wears that; the tower is untouched.
The openings are PcCaseLayout's bays (BAYS, EXTRA_BAY_Y) with 0.1-0.2 mm round a drive: change them together.
"""
import json, struct
from pathlib import Path
import numpy as np

DIR = Path(__file__).resolve().parents[2] / 'RetroXR/imported-assets/consoles/pc_tower'
# x half width, y low, y high (mm). The CD-ROM and the 5.25 inch bay under it are one opening.
OPENINGS = [(73.2, 301.3, 384.2), (73.2, 257.3, 298.7), (51.2, 229.1, 254.9)]
FRONT, BACK = 229.5, 216.0
TYPE = {5126: '<f4', 5123: '<u2', 5125: '<u4'}
WIDE = dict(SCALAR=1, VEC2=2, VEC3=3, VEC4=4)


def main():
    d = (DIR / 'tower_mobile.glb').read_bytes(); n = struct.unpack('<I', d[12:16])[0]; j = json.loads(d[20:20 + n]); b = d[28 + n:]

    def array(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; dt = np.dtype(TYPE[a['componentType']]); k = WIDE[a['type']]
        assert v.get('byteStride', dt.itemsize * k) == dt.itemsize * k
        return np.frombuffer(b, dt, a['count'] * k, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, k)

    node, = [N for N in j['nodes'] if N['name'] == 'Bezel']; at = np.array(node.get('translation', [0, 0, 0])) * 1000
    blob, views, accs, prims, mats = bytearray(), [], [], [], []

    def put(a, kind, comp, target):
        views.append(dict(buffer=0, byteOffset=len(blob), byteLength=a.nbytes, target=target)); blob.extend(a.tobytes()); blob.extend(b'\0' * (-len(blob) % 4))
        accs.append(dict(bufferView=len(views) - 1, componentType=comp, count=len(a), type=kind, **(dict(min=a.min(0).tolist(), max=a.max(0).tolist()) if kind == 'VEC3' else {}))); return len(accs) - 1

    def outside(poly, w, lo, hi):
        """What is left of a convex polygon (n, 6: position, normal) with the box |x| < w, lo < y < hi taken out: a list of polygons."""
        left = []
        for axis, sign, edge in ((0, 1, w), (0, -1, w), (1, 1, hi), (1, -1, -lo)):
            if len(poly) < 3: break
            s = poly[:, axis] * sign - edge; out, inn = [], []
            for i in range(len(poly)):
                k = (i + 1) % len(poly)
                (out if s[i] > 0 else inn).append(poly[i])
                if (s[i] > 0) != (s[k] > 0):
                    p = poly[i] + (poly[k] - poly[i]) * (s[i] / (s[i] - s[k])); out.append(p); inn.append(p)
            if len(out) >= 3: left.append(np.array(out))
            poly = np.array(inn)
        return left

    for P in j['meshes'][node['mesh']]['primitives']:
        V = np.hstack([array(P['attributes']['POSITION']) * 1000. + at, array(P['attributes']['NORMAL'])]); polys = [V[t] for t in array(P['indices']).reshape(-1, 3)]; was = len(polys)
        for box in OPENINGS: polys = [q for p in polys for q in outside(p, *box)]
        if j['materials'][P['material']]['name'] == 'PC_Bezel':        # the walls of each opening, facing into it
            for w, lo, hi in OPENINGS:
                for a, c, m in (((-w, lo), (-w, hi), (1, 0, 0)), ((w, hi), (w, lo), (-1, 0, 0)), ((w, lo), (-w, lo), (0, 1, 0)), ((-w, hi), (w, hi), (0, -1, 0))):
                    q = np.array([[*a, FRONT, *m], [*a, BACK, *m], [*c, BACK, *m], [*c, FRONT, *m]], float)
                    polys.append(q if np.dot(np.cross(q[1, :3] - q[0, :3], q[2, :3] - q[0, :3]), m) > 0 else q[::-1])
        T = np.array([[p[0], p[i], p[i + 1]] for p in polys for i in range(1, len(p) - 1)])
        T = T[np.linalg.norm(np.cross(T[:, 1, :3] - T[:, 0, :3], T[:, 2, :3] - T[:, 0, :3]), axis=1) > 1e-4].reshape(-1, 6)
        U, idx = np.unique(T.round(5), axis=0, return_inverse=True); N = U[:, 3:] / np.linalg.norm(U[:, 3:], axis=1, keepdims=True)
        prims.append(dict(attributes=dict(POSITION=put(((U[:, :3] - at) / 1000).astype('<f4'), 'VEC3', 5126, 34962), NORMAL=put(N.astype('<f4'), 'VEC3', 5126, 34962)), indices=put(idx.reshape(-1, 1).astype('<u2'), 'SCALAR', 5123, 34963), material=len(mats)))
        mats.append(j['materials'][P['material']]); print(f"[bezel] {mats[-1]['name']}: {was} -> {len(T) // 3} triangles")
    s = json.dumps(dict(asset=dict(version='2.0', generator='Tools/glb/open_pc_bezel.py'), scene=0, scenes=[dict(nodes=[0])], nodes=[dict({k: node[k] for k in ('name', 'translation') if k in node}, mesh=0)], meshes=[dict(name='BezelOpen', primitives=prims)],
                        materials=mats, accessors=accs, bufferViews=views, buffers=[dict(byteLength=len(blob))]), separators=(',', ':')).encode(); s += b' ' * (-len(s) % 4)
    (DIR / 'tower_bezel_open.glb').write_bytes(struct.pack('<4sII', b'glTF', 2, 28 + len(s) + len(blob)) + struct.pack('<I4s', len(s), b'JSON') + s + struct.pack('<I4s', len(blob), b'BIN\0') + blob)


main()
