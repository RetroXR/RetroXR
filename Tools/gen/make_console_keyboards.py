#!/usr/bin/env python3
"""Write ConsoleKeyboardLayouts: every key's place, size, height and code, read off RetroXR-models' keyboards.

    python Tools/gen/make_console_keyboards.py ../RetroXR-models

Reads each model's keymap.json (key -> USB HID usage) and its mobile GLB (where the cap is). Prints the keys no
libretro code exists for; they are written with code 0: they move and send nothing.
"""
import json
import math
import struct
import sys
from pathlib import Path

OUT = Path(__file__).resolve().parents[2] / 'RetroXR/Scripts/Objects/peripherals/console_keyboard_layouts.gd'
KINDS = {'dc_jp': 'sega/dreamcast/keyboard/exports', 'dc_clear': 'sega/dreamcast/keyboard/exports/clear',
         'dc_us': 'sega/dreamcast/keyboard/exports/us', 'dc_uk': 'sega/dreamcast/keyboard/exports/uk',
         'dc_de': 'sega/dreamcast/keyboard/exports/de', 'ps2_jp': 'sony/ps2/keyboard/exports',
         'ps2_en': 'sony/ps2/keyboard/exports/en'}
TOP = 14.0          # RetroKeyboard.KEY_TOP_Y, mm

# USB HID usage -> RETROK_*
CODE = {41: 27, 42: 8, 43: 9, 40: 13, 44: 32, 72: 19, 45: 45, 46: 61, 47: 91, 48: 93, 49: 92, 50: 92, 51: 59, 52: 39,
        53: 96, 54: 44, 55: 46, 56: 47, 57: 301, 70: 316, 71: 302, 73: 277, 74: 278, 75: 280, 76: 127, 77: 279, 78: 281,
        79: 275, 80: 276, 81: 274, 82: 273, 83: 300, 84: 267, 85: 268, 86: 269, 87: 270, 88: 271, 98: 256, 99: 266,
        100: 323, 101: 319, 224: 306, 225: 304, 226: 308, 227: 311, 228: 305, 229: 303, 230: 307, 231: 312}
CODE.update({4 + i: 97 + i for i in range(26)})
CODE.update({30 + i: 49 + i for i in range(9)})
CODE.update({89 + i: 257 + i for i in range(9)})
CODE[39] = 48
CODE.update({58 + i: 282 + i for i in range(12)})

LEGEND = {'GRAVE': '`', 'MINUS': '-', 'EQUALS': '=', 'BACKSLASH': '\\', 'BACKSPACE': 'BKSP', 'LBRACKET': '[', 'RBRACKET': ']',
          'SEMICOLON': ';', 'QUOTE': "'", 'COMMA': ',', 'PERIOD': '.', 'SLASH': '/', 'CARET': '^', 'YEN': '¥', 'AT': '@',
          'COLON': ':', 'HASH': '#', 'SZ': 'ß', 'ACUTE': '´', 'UE': 'Ü', 'OE': 'Ö', 'AE': 'Ä', 'PLUS': '+', 'LESS': '<',
          'PRTSC': 'PRT', 'SCROLL': 'SCR', 'PAUSE': 'PAU', 'INSERT': 'INS', 'HOME': 'HOM', 'PAGEUP': 'PUP', 'DELETE': 'DEL',
          'END': 'END', 'PAGEDOWN': 'PDN', 'NUMLOCK': 'NUM', 'LSHIFT': 'SHIFT', 'RSHIFT': 'SHIFT', 'LCTRL': 'CTRL',
          'RCTRL': 'CTRL', 'LALT': 'ALT', 'RALT': 'ALT', 'UP': '↑', 'DOWN': '↓', 'LEFT': '←', 'RIGHT': '→', 'SPACE': '',
          'KPDIVIDE': '/', 'KPMULTIPLY': '*', 'KPMINUS': '-', 'KPPLUS': '+', 'KPENTER': 'ENT', 'KPDECIMAL': '.',
          'HANKAKU': 'H/Z', 'MUHENKAN': 'NC', 'HENKAN': 'CV', 'KANA': 'KANA', 'RO': 'RO'}


def legend(key_id):
    if key_id.startswith('KP') and key_id[2:].isdigit():
        return key_id[2:]
    return LEGEND.get(key_id, key_id)


def read(folder):
    glb = next(p for p in sorted(folder.glob('*_mobile_branded.glb')))
    raw = glb.read_bytes()
    g = json.loads(raw[20:20 + struct.unpack('<I', raw[12:16])[0]])
    nodes = g['nodes']
    parent = {c: i for i, n in enumerate(nodes) for c in n.get('children', [])}

    def at(i):
        o = [0.0, 0.0, 0.0]
        while i is not None:
            assert 'rotation' not in nodes[i] and 'scale' not in nodes[i], nodes[i]['name']
            o = [a + b for a, b in zip(o, nodes[i].get('translation', [0, 0, 0]))]
            i = parent.get(i)
        return o

    boxes = {}
    for i, n in enumerate(nodes):
        if 'mesh' in n:
            acc = [g['accessors'][p['attributes']['POSITION']] for p in g['meshes'][n['mesh']]['primitives']]
            o = at(i)
            boxes[n['name']] = [[1000 * (o[k] + min(a['min'][k] for a in acc)) for k in range(3)],
                                [1000 * (o[k] + max(a['max'][k] for a in acc)) for k in range(3)]]
    exit_at = [1000 * v for v in at(next(i for i, n in enumerate(nodes) if n['name'] == 'CordExit'))]
    return boxes, exit_at, json.loads((folder / 'keymap.json').read_text(encoding='utf-8'))


def gd(v):
    return json.dumps(v, ensure_ascii=False)


def main():
    models = Path(sys.argv[1]).resolve()
    out = ['## Every key of the console makers\' keyboards (ConsoleKeyboard), read off RetroXR-models\' own.',
           '## Written by Tools/gen/make_console_keyboards.py: edit that, not this.',
           '##',
           '## body: the case, [x0, x1, z0, z1, its height]; deck: the plane the caps\' tops lie on, its height at z = 0 and its slope;',
           '## exit: where the cord leaves; enter: which row of an L-shaped ENTER is short (-1 the back one, 1 the front, 0',
           '## neither) and by how much, at its left. keys: [model node, legend, RETROK code (0: none), x, z, width, depth, top], in the',
           '## tilted deck\'s own frame, the top measured from RetroKeyboard.KEY_TOP_Y. All mm.',
           'class_name ConsoleKeyboardLayouts', 'extends RefCounted', '', 'const KINDS := {']
    for kind, where in KINDS.items():
        boxes, exit_at, keymap = read(models / where)
        body = boxes['Body']
        pts = [((lo[2] + hi[2]) / 2, hi[1]) for lo, hi in (boxes[k] for k in keymap)]
        n = len(pts)
        mz, my = sum(p[0] for p in pts) / n, sum(p[1] for p in pts) / n
        slope = sum((p[0] - mz) * (p[1] - my) for p in pts) / sum((p[0] - mz) ** 2 for p in pts)
        level = my - slope * mz
        t = math.atan(-slope)
        s, c = math.sin(t), math.cos(t)
        org = (level - TOP * c, -TOP * s)
        keys, silent = [], []
        for name, row in keymap.items():
            lo, hi = boxes[name]
            x, y, z = (lo[0] + hi[0]) / 2, hi[1] - org[0], (lo[2] + hi[2]) / 2 - org[1]
            code = CODE.get(row['hid'], 0)
            if not code:
                silent.append(name)
            keys.append([name, legend(row['id']), code, round(x, 2), round(-y * s + z * c, 2), round(hi[0] - lo[0], 2),
                         round((hi[2] - lo[2]) / c, 2), round(y * c + z * s - TOP, 2)])
        # An L-shaped ENTER's box covers a neighbor's edge: last, so the neighbor is found first.
        keys.sort(key=lambda k: k[0] == 'Key_Enter')
        e = keys[-1]
        cut = [0, 0.0]          # -1: the L's back row is the short one, 1: its front row
        for k in keys[:-1]:
            over = k[3] + k[5] / 2 - (e[3] - e[5] / 2)
            if 1.0 < over < e[5] and k[3] < e[3] and abs(k[4] - e[4]) < e[6] / 2:
                cut = [-1 if k[4] < e[4] else 1, round(over + 1.0, 2)]
        print(kind, n, 'keys, no code:', ', '.join(silent) or 'none')
        out.append('\t%s: {"body": %s, "deck": %s, "exit": %s, "enter": %s, "keys": [' % (
            gd(kind), gd([round(v, 1) for v in (body[0][0], body[1][0], body[0][2], body[1][2], body[1][1])]),
            gd([round(level, 2), round(slope, 4)]), gd([round(v, 1) for v in exit_at]), gd(cut)))
        out += ['\t\t%s,' % gd(k) for k in keys]
        out.append('\t]},')
    out += ['}', '']
    OUT.write_text('\n'.join(out), encoding='utf-8', newline='\n')


main()
