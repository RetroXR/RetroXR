"""Bring the PNGs Godot extracted from a GLB up to date with the GLB.

    python Tools/glb/sync_glb_textures.py RetroXR/imported-assets/<folder>/<model>.glb ... [--check]

Godot extracts a GLB's textures beside it once, and never again while the files are there: a GLB copied over its
older self goes on wearing the old pictures (a palette whose swatches moved painted the boomboxes in each other's
colors, 2026-12-23). This writes the GLB's own bytes over them, the .import files kept. Run it after copying a GLB in
and before the editor's import. --check writes nothing and exits 1 if any is out of date.
"""
import json
import struct
import sys
from pathlib import Path


def images(glb):
    data = glb.read_bytes()
    length = struct.unpack('<I', data[12:16])[0]
    doc, blob = json.loads(data[20:20 + length]), data[28 + length:]
    for image in doc.get('images', []):
        if 'bufferView' in image:
            view = doc['bufferViews'][image['bufferView']]
            at = view.get('byteOffset', 0)
            yield image.get('name', ''), blob[at:at + view['byteLength']]


def main():
    check, stale = '--check' in sys.argv, 0
    for arg in (a for a in sys.argv[1:] if a != '--check'):
        glb = Path(arg)
        for name, data in images(glb):
            for ext in ('.png', '.jpg', '.webp'):
                out = glb.with_name('%s_%s%s' % (glb.stem, name, ext))
                if out.exists() and out.read_bytes() != data:
                    stale += 1
                    print('[textures] %s %s' % ('OUT OF DATE' if check else 'updated', out.name))
                    if not check:
                        out.write_bytes(data)
    print('[textures] %d %s' % (stale, 'out of date' if check else 'updated'))
    sys.exit(1 if check and stale else 0)


if __name__ == '__main__':
    main()
