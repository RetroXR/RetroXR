"""Decimate chosen meshes of a GLB and change NOTHING else in the file.

    blender -b --factory-startup --python Tools/glb/decimate_glb_mesh.py -- \
        --in RetroXR/imported-assets/bedroom/furniture/ceiling_fan.glb --out <out.glb> \
        --mesh Lightbulb.001=240 --mesh Lightbulb_Cover=300

decimate_glb.py round-trips the whole file through Blender's importer and exporter, which is right for a
Sketchfab shell going from a million triangles to a Quest's budget, and wrong for a model a scene reaches into:
the ceiling fan's parts are all nodes named "defaultMaterial" under a named parent, Godot numbers them
defaultMaterial, defaultMaterial2, ... in file order, and BedroomScene.tscn names "defaultMaterial4"/"5" and the
blade node's path. A re-export is free to reorder, rename or merge any of that.

This touches only the bytes of the meshes it is asked for. Each `--mesh <node>=<triangles>` names the node that
holds the mesh, or its parent (the fan's named nodes are the parents); that mesh's primitives are read (POSITION,
NORMAL, TANGENT, TEXCOORD_0, indices), welded, collapsed in Blender to about that many triangles, given normals
from the angle between faces (35 degrees by default, `--smooth-angle`) and Blender's tangents, and written as new
accessors appended to the buffer. The primitives are pointed at them; every node, material, image, sampler and
every other mesh is left exactly as it was. The old data stays in the buffer unreferenced (a few tens of KB; a
glTF may hold accessors nothing uses), so a diff of the JSON shows only the repointed primitives and the appended
accessors and views.
"""
import json
import math
import struct
import sys

import bmesh
import bpy
import numpy as np

COMP = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTH = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}


def args():
    a = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    src = a[a.index('--in') + 1]
    dst = a[a.index('--out') + 1]
    angle = float(a[a.index('--smooth-angle') + 1]) if '--smooth-angle' in a else 35.0
    targets = {}
    for i, t in enumerate(a):
        if t == '--mesh':
            name, n = a[i + 1].rsplit('=', 1)
            targets[name] = int(n)
    if not targets:
        raise SystemExit('need at least one --mesh <node>=<triangles>')
    return src, dst, targets, angle


def read_glb(path):
    blob = open(path, 'rb').read()
    off, js, bin_ = 12, None, None
    while off < len(blob):
        clen, ctype = struct.unpack_from('<II', blob, off)
        chunk = blob[off + 8:off + 8 + clen]
        if ctype == 0x4E4F534A:
            js = json.loads(chunk)
        elif ctype == 0x004E4942:
            bin_ = bytearray(chunk)
        off += 8 + clen
    return js, bin_


def write_glb(path, js, bin_):
    b = bytes(bin_) + b'\0' * ((4 - len(bin_) % 4) % 4)
    js['buffers'][0]['byteLength'] = len(bin_)
    j = json.dumps(js, separators=(',', ':')).encode()
    j += b' ' * ((4 - len(j) % 4) % 4)
    out = struct.pack('<III', 0x46546C67, 2, 12 + 8 + len(j) + 8 + len(b))
    out += struct.pack('<II', len(j), 0x4E4F534A) + j + struct.pack('<II', len(b), 0x004E4942) + b
    open(path, 'wb').write(out)


def read_accessor(js, bin_, i):
    acc = js['accessors'][i]
    view = js['bufferViews'][acc['bufferView']]
    dt = np.dtype(COMP[acc['componentType']])
    w = WIDTH[acc['type']]
    start = view.get('byteOffset', 0) + acc.get('byteOffset', 0)
    stride = view.get('byteStride', dt.itemsize * w)
    n = acc['count']
    raw = np.frombuffer(bytes(bin_[start:start + stride * (n - 1) + dt.itemsize * w]), np.uint8)
    rows = np.lib.stride_tricks.as_strided(raw, (n, dt.itemsize * w), (stride, 1))
    return np.ascontiguousarray(rows).view(dt).reshape(n, w) if w > 1 else np.ascontiguousarray(rows).view(dt).ravel()


def append(js, bin_, data, ctype, kind, target, minmax=False):
    """A new tightly packed bufferView and accessor at the buffer's end (4-byte aligned)."""
    pad = (4 - len(bin_) % 4) % 4
    bin_ += b'\0' * pad
    raw = np.ascontiguousarray(data, COMP[ctype]).tobytes()
    js['bufferViews'].append({'buffer': 0, 'byteOffset': len(bin_), 'byteLength': len(raw), 'target': target})
    bin_ += raw
    acc = {'bufferView': len(js['bufferViews']) - 1, 'componentType': ctype, 'count': len(data), 'type': kind}
    if minmax:
        acc['min'] = np.asarray(data).min(0).tolist()
        acc['max'] = np.asarray(data).max(0).tolist()
    js['accessors'].append(acc)
    return len(js['accessors']) - 1


def mesh_of(js, name):
    for i, n in enumerate(js['nodes']):
        if n.get('name') != name:
            continue
        if 'mesh' in n:
            return n['mesh']
        for c in n.get('children', []):
            if 'mesh' in js['nodes'][c]:
                return js['nodes'][c]['mesh']
    raise SystemExit(f'[decmesh] no node "{name}" holding a mesh')


def decimate(pos, uv, tris, target, angle):
    """(positions, normals, tangents, uvs, triangles) of the collapsed mesh, split per corner."""
    me = bpy.data.meshes.new('d')
    me.from_pydata(pos.tolist(), [], tris.tolist())
    me.uv_layers.new(name='UV')
    uvl = me.uv_layers[0].data
    corner_v = np.empty(len(me.loops), np.int64)
    me.loops.foreach_get('vertex_index', corner_v)
    if uv is not None:
        # glTF counts v down from the top, Blender up from the bottom: flipped in and back out, or the tangents'
        # handedness comes out reversed
        flip = uv[corner_v].astype(np.float32)
        flip[:, 1] = 1.0 - flip[:, 1]
        uvl.foreach_set('uv', flip.ravel())
    ob = bpy.data.objects.new('d', me)
    bpy.context.scene.collection.objects.link(ob)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bm.to_mesh(me)
    bm.free()
    mod = ob.modifiers.new('dec', 'DECIMATE')
    mod.decimate_type = 'COLLAPSE'
    mod.use_collapse_triangulate = True
    me.calc_loop_triangles()
    mod.ratio = min(1.0, target / max(1, len(me.loop_triangles)))
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier=mod.name)
    me = ob.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.set_sharp_from_angle(angle=math.radians(angle))
    me.calc_tangents(uvmap='UV')
    out_v, out_n, out_t, out_uv, tri_out, seen = [], [], [], [], [], {}
    for p in me.polygons:
        ids = []
        for li in p.loop_indices:
            lp = me.loops[li]
            co = me.vertices[lp.vertex_index].co
            n = me.corner_normals[li].vector
            u = me.uv_layers[0].data[li].uv
            t = lp.tangent
            key = (lp.vertex_index, round(n.x, 4), round(n.y, 4), round(n.z, 4), round(u.x, 5), round(u.y, 5))
            if key not in seen:
                seen[key] = len(out_v)
                out_v.append(co[:])
                out_n.append(n[:])
                out_t.append((t.x, t.y, t.z, lp.bitangent_sign))
                out_uv.append((u.x, 1.0 - u.y))
            ids.append(seen[key])
        tri_out.append(ids)
    me.free_tangents()
    bpy.data.objects.remove(ob)
    return (np.array(out_v, np.float32), np.array(out_n, np.float32), np.array(out_t, np.float32),
            np.array(out_uv, np.float32), np.array(tri_out, np.uint32))


def main():
    src, dst, targets, angle = args()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    js, bin_ = read_glb(src)
    before = after = 0
    for name, target in targets.items():
        for prim in js['meshes'][mesh_of(js, name)]['primitives']:
            if prim.get('mode', 4) != 4:
                print(f'[decmesh] {name}: skipping a non-triangle primitive')
                continue
            at = prim['attributes']
            pos = read_accessor(js, bin_, at['POSITION']).astype(np.float64)
            uv = read_accessor(js, bin_, at['TEXCOORD_0']).astype(np.float64) if 'TEXCOORD_0' in at else None
            tris = read_accessor(js, bin_, prim['indices']).astype(np.int64).reshape(-1, 3)
            v, n, t, u, f = decimate(pos, uv, tris, target, angle)
            new = {'POSITION': append(js, bin_, v, 5126, 'VEC3', 34962, minmax=True),
                   'NORMAL': append(js, bin_, n, 5126, 'VEC3', 34962)}
            if 'TANGENT' in at:
                new['TANGENT'] = append(js, bin_, t, 5126, 'VEC4', 34962)
            if uv is not None:
                new['TEXCOORD_0'] = append(js, bin_, u, 5126, 'VEC2', 34962)
            for k in at:
                if k not in new:
                    print(f'[decmesh] {name}: dropping attribute {k} (not rebuilt)')
            prim['attributes'] = new
            prim['indices'] = append(js, bin_, f.ravel(), 5125, 'SCALAR', 34963)
            before += len(tris)
            after += len(f)
            print(f'[decmesh] {name}: {len(tris)} -> {len(f)} triangles ({len(v)} vertices)')
    write_glb(dst, js, bin_)
    print(f'[decmesh] {before} -> {after} triangles; wrote {dst}')


main()
