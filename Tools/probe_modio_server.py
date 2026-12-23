"""A stand-in for mod.io, for RetroXR/DevTools/perf/stutter_probe.

Serves a folder of mod packs as the catalogue ModioClient reads, and the packs
themselves, so a probe can download and install real packs with nothing sent to
mod.io and nothing counted there as a download.

    python Tools/probe_modio_server.py --dir <folder of zips> [--port 8765] [--rate 12]

A headset reaches it over the cable: `adb reverse tcp:8765 tcp:8765`, and the
probe's address stays http://127.0.0.1:8765. `--rate` is MB/s, so a download
takes as long as one over wifi does (0: as fast as it goes).
"""
import argparse
import hashlib
import io
import json
import os
import re
import time
import zipfile
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

PACKS = {}  # mod.io id -> {"path", "row"}
RATE = 0.0


def manifest_of(path):
    """The pack's own mod.json: the one its file name names, else the first."""
    stem = os.path.splitext(os.path.basename(path))[0]
    with zipfile.ZipFile(path) as z:
        names = [n for n in z.namelist() if re.fullmatch(r"mods/[^/]+/mod\.json", n)]
        names.sort(key=lambda n: n != f"mods/{stem}/mod.json")
        if not names:
            return None, None
        folder = names[0].rsplit("/", 1)[0]
        logo = f"{folder}/thumbnail.png"
        return json.loads(z.read(names[0]).decode("utf-8-sig")), z.read(logo) if logo in z.namelist() else None


def small(png, size):
    """mod.io serves a tile a thumbnail, not the author's full picture."""
    try:
        from PIL import Image
    except ImportError:
        return png
    img = Image.open(io.BytesIO(png)).convert("RGB")
    img.thumbnail(size)
    out = io.BytesIO()
    img.save(out, "PNG")
    return out.getvalue()


def load(folder, base):
    for i, name in enumerate(sorted(n for n in os.listdir(folder) if n.endswith(".zip"))):
        path = os.path.join(folder, name)
        manifest, logo = manifest_of(path)
        if manifest is None:
            print(f"[modio] {name}: no mod.json, left out")
            continue
        mod_id = 900001 + i
        with open(path, "rb") as f:
            md5 = hashlib.md5(f.read()).hexdigest()
        PACKS[mod_id] = {
            "path": path,
            "logo": small(logo, (320, 180)) if logo else None,
            "row": {
                "id": mod_id,
                "name": manifest.get("name", name),
                "summary": manifest.get("description", ""),
                "submitted_by": {"username": manifest.get("author", "")},
                "profile_url": "",
                "logo": {"thumb_320x180": f"{base}/logo/{mod_id}.png", "thumb_640x360": f"{base}/logo/{mod_id}.png"},
                "stats": {"downloads_total": 100 - i},
                "date_updated": 1766000000 + i,
                "tags": [],
                "dependencies": False,
                "modfile": {
                    "id": 700001 + i,
                    "filename": name,
                    "filesize": os.path.getsize(path),
                    "filehash": {"md5": md5},
                    "version": manifest.get("version", ""),
                    "virus_status": 1,
                    "virus_positive": 0,
                    "download": {"binary_url": f"{base}/file/{mod_id}.zip"},
                },
            },
        }
    print(f"[modio] {len(PACKS)} packs from {folder}", flush=True)


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, fmt, *args):
        print("[modio] " + fmt % args, flush=True)

    def reply(self, body, kind="application/json", code=200, extra=None):
        self.send_response(code)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(body)))
        for key, value in (extra or {}).items():
            self.send_header(key, value)
        self.end_headers()
        try:
            for at in range(0, len(body), 262144):
                self.wfile.write(body[at:at + 262144])
                if RATE > 0 and kind == "application/zip":
                    time.sleep(262144 / (RATE * 1048576))
        except (BrokenPipeError, ConnectionResetError):
            print("[modio] the reader went away", flush=True)

    def send_rows(self, rows):
        self.reply(json.dumps({"data": rows, "result_total": len(rows)}).encode())

    def do_GET(self):
        url = urlparse(self.path)
        query = parse_qs(url.query)
        found = re.search(r"/(file|logo|mods)/(\d+)", url.path)
        if url.path.endswith("/authenticate/terms"):
            self.reply(json.dumps({"plaintext": "probe"}).encode())
        elif found and int(found[2]) not in PACKS:
            self.reply(b"{}", code=404)
        elif found and url.path.endswith("/dependencies"):
            self.send_rows([])
        elif found and found[1] == "file":
            with open(PACKS[int(found[2])]["path"], "rb") as f:
                body = f.read()
            ranged = re.match(r"bytes=(\d+)-", self.headers.get("Range", ""))
            if ranged and 0 < int(ranged[1]) < len(body):
                start = int(ranged[1])
                self.reply(body[start:], "application/zip", 206,
                           {"Content-Range": f"bytes {start}-{len(body) - 1}/{len(body)}"})
            else:
                self.reply(body, "application/zip")
        elif found and found[1] == "logo":
            logo = PACKS[int(found[2])]["logo"]
            self.reply(logo or b"", "image/png", 200 if logo else 404)
        elif found:
            self.reply(json.dumps(PACKS[int(found[2])]["row"]).encode())
        elif url.path.endswith("/mods"):
            rows = [p["row"] for p in PACKS.values()]
            if "id-in" in query:
                wanted = set(query["id-in"][0].split(","))
                rows = [r for r in rows if str(r["id"]) in wanted]
            self.send_rows(rows)
        else:
            self.send_rows([])


def main():
    global RATE
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dir", required=True)
    parser.add_argument("--port", type=int, default=8765)
    parser.add_argument("--rate", type=float, default=12.0)
    args = parser.parse_args()
    RATE = args.rate
    load(args.dir, f"http://127.0.0.1:{args.port}")
    # Loopback only: a headset comes in through adb reverse, and nothing else should.
    ThreadingHTTPServer(("127.0.0.1", args.port), Handler).serve_forever()


if __name__ == "__main__":
    main()
