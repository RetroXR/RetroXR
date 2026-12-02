#!/usr/bin/env python3
"""What a running Godot game holds in video memory, resource by resource: the editor's
Debugger > Video RAM list, without the editor.

    python Tools/godot_vram.py --after 90 -- "<godot>" --path RetroXR [scene] [-- args]
    python Tools/godot_vram.py --after 90 --listen-only        # then start the game yourself with
                                                               # --remote-debug tcp://127.0.0.1:6007

It listens where the editor's debugger would (tcp 6007), lets the game connect (a game started
with --remote-debug does), and after --after seconds sends the editor's own request,
"servers:memory". The game answers "servers:memory_usage": every texture and mesh the renderer
holds, as [path, format, type, bytes]. It also prints the RAM side from the last
"performance:profile_frame" the game pushed (Godot's static memory, object/resource/node counts,
the renderer's video total, which includes what the list leaves out: render buffers, atlases). It prints the total, the sums by where each comes from
(the game's folders, each mod) and the largest, and writes the whole list to --csv.

A Quest's debug build reaches it the same way through `adb reverse tcp:6007 tcp:6007`, when it is
started with --remote-debug tcp://127.0.0.1:6007.

Run a desktop game with `--render-thread safe`: with the project's separate render thread, the
game answers with an empty list (texture_debug_usage sees nothing from the main thread).

The wire format is the debugger's own: a 4-byte little-endian length, then one Godot Variant
(binary encoding, core/io/marshalls.cpp) holding [message, thread id, data].
"""

from __future__ import annotations

import argparse
import csv
import socket
import struct
import subprocess
import sys
import time
from collections import defaultdict

# Variant types (core/variant/variant.h, Godot 4.x), as far as this needs them.
NIL, BOOL, INT, FLOAT, STRING = 0, 1, 2, 3, 4
VEC2, VEC2I, RECT2, RECT2I, VEC3, VEC3I, T2D, VEC4, VEC4I, PLANE, QUAT, AABB, BASIS, T3D, PROJ, COLOR = range(5, 21)
STRING_NAME, NODE_PATH, RID, OBJECT, CALLABLE, SIGNAL, DICTIONARY, ARRAY = range(21, 29)
PBYTE, PINT32, PINT64, PFLOAT32, PFLOAT64, PSTRING, PVEC2, PVEC3, PCOLOR, PVEC4 = range(29, 39)
FLAG_64 = 1 << 16
# Floats a fixed-size type is made of (doubled with FLAG_64).
FIXED = {VEC2: 2, VEC2I: 2, RECT2: 4, RECT2I: 4, VEC3: 3, VEC3I: 3, T2D: 6, VEC4: 4, VEC4I: 4, PLANE: 4,
         QUAT: 4, AABB: 6, BASIS: 9, T3D: 12, PROJ: 16, COLOR: 4}


class Unknown(Exception):
    pass


def _pad4(n: int) -> int:
    return (n + 3) & ~3


def decode(buf: bytes, pos: int = 0):
    """One Variant at pos: (value, next pos)."""
    header = struct.unpack_from("<I", buf, pos)[0]
    pos += 4
    kind = header & 0xFF
    wide = bool(header & FLAG_64)
    if kind == NIL:
        return None, pos
    if kind == BOOL:
        return bool(struct.unpack_from("<I", buf, pos)[0]), pos + 4
    if kind == INT:
        return (struct.unpack_from("<q", buf, pos)[0], pos + 8) if wide else (struct.unpack_from("<i", buf, pos)[0], pos + 4)
    if kind == FLOAT:
        return (struct.unpack_from("<d", buf, pos)[0], pos + 8) if wide else (struct.unpack_from("<f", buf, pos)[0], pos + 4)
    if kind in (STRING, STRING_NAME, NODE_PATH) and not (kind == NODE_PATH):
        n = struct.unpack_from("<I", buf, pos)[0]
        pos += 4
        return buf[pos:pos + n].decode("utf-8", "replace"), pos + _pad4(n)
    if kind in FIXED:
        size = FIXED[kind] * (8 if wide and kind not in (VEC2I, RECT2I, VEC3I, VEC4I) else 4)
        return None, pos + size
    if kind == RID:
        return None, pos + 8
    if kind == ARRAY:
        # Typed arrays carry their element type in the header (bits 16+ besides FLAG_64): not used here.
        if header & (0b11 << 16):
            raise Unknown("typed array")
        n = struct.unpack_from("<I", buf, pos)[0] & 0x7FFFFFFF
        pos += 4
        out = []
        for _ in range(n):
            v, pos = decode(buf, pos)
            out.append(v)
        return out, pos
    if kind == DICTIONARY:
        if header & (0b1111 << 16):
            raise Unknown("typed dictionary")
        n = struct.unpack_from("<I", buf, pos)[0] & 0x7FFFFFFF
        pos += 4
        out = {}
        for _ in range(n):
            k, pos = decode(buf, pos)
            v, pos = decode(buf, pos)
            out[k if isinstance(k, (str, int, float, bool, type(None))) else repr(k)] = v
        return out, pos
    if kind == PBYTE:
        n = struct.unpack_from("<I", buf, pos)[0]
        return None, pos + 4 + _pad4(n)
    if kind in (PINT32, PFLOAT32):
        n = struct.unpack_from("<I", buf, pos)[0]
        fmt = "<%d%s" % (n, "i" if kind == PINT32 else "f")
        return list(struct.unpack_from(fmt, buf, pos + 4)), pos + 4 + 4 * n
    if kind in (PINT64, PFLOAT64):
        n = struct.unpack_from("<I", buf, pos)[0]
        return None, pos + 4 + 8 * n
    if kind == PSTRING:
        n = struct.unpack_from("<I", buf, pos)[0]
        pos += 4
        out = []
        for _ in range(n):
            m = struct.unpack_from("<I", buf, pos)[0]
            pos += 4
            out.append(buf[pos:pos + m].decode("utf-8", "replace"))
            pos += _pad4(m)
        return out, pos
    if kind in (PVEC2, PVEC3, PCOLOR, PVEC4):
        n = struct.unpack_from("<I", buf, pos)[0]
        per = {PVEC2: 2, PVEC3: 3, PCOLOR: 4, PVEC4: 4}[kind]
        return None, pos + 4 + n * per * (8 if wide and kind != PCOLOR else 4)
    raise Unknown("type %d" % kind)


def encode_string(s: str) -> bytes:
    data = s.encode("utf-8")
    return struct.pack("<II", STRING, len(data)) + data + b"\0" * (_pad4(len(data)) - len(data))


def encode_message(name: str, thread_id: int, data: list) -> bytes:
    body = struct.pack("<II", ARRAY, 3) + encode_string(name) + struct.pack("<Iq", INT | FLAG_64, thread_id)
    body += struct.pack("<II", ARRAY, 0)
    assert not data
    return struct.pack("<I", len(body)) + body


def source_of(path: str) -> str:
    if path.startswith("res://mods/"):
        return "mods/" + path[len("res://mods/"):].split("/")[0]
    if path.startswith("res://"):
        rest = path[len("res://"):]
        return rest.split("/")[0] if "/" in rest else rest
    if path.startswith("user://"):
        return "user://" + path[len("user://"):].split("/")[0]
    return "(no file: made at run time)" if not path else path.split("/")[0]


# Performance.Monitor indices (main/performance.h, 4.7) the game sends once a second as
# "performance:profile_frame" to any connected debugger: no request needed.
MONITORS = [(4, "static memory (Godot's allocator: engine + scripts + resources' CPU side)"),
            (5, "static memory, peak"), (7, "objects"), (8, "resources"), (9, "nodes"),
            (10, "orphan nodes"), (14, "video memory (renderer total)"), (15, "  of it textures"),
            (16, "  of it buffers")]


def print_monitors(perf) -> None:
    if not perf:
        print("[vram] no performance frame arrived")
        return
    for i, label in MONITORS:
        if i >= len(perf) or perf[i] is None:
            continue
        v = perf[i]
        if label.startswith(("objects", "resources", "nodes", "orphan")):
            print("[vram] %-74s %10d" % (label, int(v)))
        else:
            print("[vram] %-74s %8.1f MB" % (label, float(v) / 1048576))


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--after", type=float, default=60.0, help="seconds after the game connects")
    ap.add_argument("--port", type=int, default=6007)
    ap.add_argument("--top", type=int, default=40)
    ap.add_argument("--csv", default="")
    ap.add_argument("--listen-only", action="store_true")
    ap.add_argument("--keep", action="store_true", help="leave the game running afterwards")
    ap.add_argument("game", nargs="*", help="the command to start the game (after --)")
    args = ap.parse_args()

    server = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    server.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    server.bind(("127.0.0.1", args.port))
    server.listen(1)
    proc = None
    if args.game and not args.listen_only:
        cmd = list(args.game)
        cut = cmd.index("--") if "--" in cmd else len(cmd)
        cmd[cut:cut] = ["--remote-debug", "tcp://127.0.0.1:%d" % args.port]
        proc = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    print("[vram] waiting for the game on tcp %d" % args.port, flush=True)
    server.settimeout(180)
    conn, _ = server.accept()
    conn.settimeout(0.2)
    print("[vram] connected; asking in %.0f s" % args.after, flush=True)
    buf = b""
    asked_at = time.time() + args.after
    asked = False
    thread_id = 1
    result = None
    perf = None
    deadline = asked_at + 120
    skipped = defaultdict(int)
    while time.time() < deadline and result is None:
        try:
            chunk = conn.recv(1 << 20)
            if not chunk:
                print("[vram] the game closed the connection")
                break
            buf += chunk
        except socket.timeout:
            pass
        while len(buf) >= 4:
            size = struct.unpack_from("<I", buf, 0)[0]
            if len(buf) < 4 + size:
                break
            packet, buf = buf[4:4 + size], buf[4 + size:]
            try:
                msg, _ = decode(packet)
            except (Unknown, struct.error) as e:
                skipped[str(e)] += 1
                continue
            if not isinstance(msg, list) or len(msg) < 3:
                continue
            name, tid = msg[0], msg[1]
            if isinstance(tid, int) and tid > 0 and not asked:
                thread_id = tid
            if name == "servers:memory_usage":
                result = msg[2]
            elif name == "performance:profile_frame" and isinstance(msg[2], list):
                perf = msg[2]
        if not asked and time.time() >= asked_at:
            conn.sendall(encode_message("servers:memory", thread_id, []))
            asked = True
            print("[vram] asked", flush=True)
    conn.close()
    server.close()
    if proc is not None and not args.keep:
        proc.kill()
    if result is None:
        print("[vram] no answer (packets the decoder skipped: %s)" % dict(skipped))
        return 1
    print_monitors(perf)
    n = int(result[0])
    rows = []
    for i in range(1, 1 + n, 4):
        path, fmt, kind, vram = result[i:i + 4]
        rows.append((int(vram or 0), str(path), str(fmt), str(kind)))
    rows.sort(reverse=True)
    total = sum(r[0] for r in rows)
    by = defaultdict(lambda: [0, 0])
    for vram, path, _, _ in rows:
        by[source_of(path)][0] += vram
        by[source_of(path)][1] += 1
    print("[vram] %d resources, %.1f MB" % (len(rows), total / 1048576))
    for src, (b, c) in sorted(by.items(), key=lambda x: -x[1][0])[:30]:
        print("[vram]   %-44s %8.1f MB  (%d)" % (src, b / 1048576, c))
    print("[vram] largest:")
    for vram, path, fmt, kind in rows[:args.top]:
        print("[vram]   %7.2f MB  %-10s %-22s %s" % (vram / 1048576, kind[:10], fmt[:22], path[:110]))
    if args.csv:
        with open(args.csv, "w", newline="", encoding="utf-8") as f:
            w = csv.writer(f)
            w.writerow(["bytes", "path", "format", "type"])
            w.writerows(rows)
        print("[vram] the whole list: %s" % args.csv)
    return 0


if __name__ == "__main__":
    sys.exit(main())
