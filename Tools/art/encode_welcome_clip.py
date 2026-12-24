#!/usr/bin/env python3
"""Encode one of the welcome page's clips from a probe's frames.

    python Tools/art/encode_welcome_clip.py <frames dir>
        [--name menu_clip|hookup_clip|upload_clip] [--width 880] [--mp4 preview.mp4]
    python Tools/art/encode_welcome_clip.py --name menu_clip     (the Quest's copy alone)

Reads <frames dir>/f_00000.png (or .jpg) ... at 30 fps and writes
RetroXR/Textures/welcome/<name>.ogv: Ogg Theora, no sound, which Godot plays with
its own VideoStreamPlayer on every platform, the Quest's patched engine included
(both carry the theora module). --width scales it (height follows, even); the
default keeps the frames' size. --mp4 also writes an H.264 copy, to look at
outside Godot.

A Quest plays a copy of its own, <name>_quest.ogv, at QUEST_SIZE: Godot decodes a clip
and converts it to RGB on the main thread, so every pixel past what the headset can show
is frame time spent on nothing (docs/dev/welcome.md). It is written with the full one,
so a new recording never leaves it behind; with no frames it is remade from the clip
that ships. upload_clip is a Quest's only, so it has one file, at that size.

    menu_clip    Tools/room/welcome_clip_probe   the menu being used, 880 x 720
    hookup_clip  Tools/room/nes_hookup_probe      an NES hooked up, 960 x 540
    upload_clip  Tools/art/film_web_upload.py     a ROM put on a Quest from its browser, 768 x 432

Uses the ffmpeg imageio-ffmpeg bundles (Tools/requirements.txt), which has
libtheora; a system ffmpeg may not.
"""

import argparse
import os
import subprocess
import sys

import imageio_ffmpeg

FPS = 30
# Theora's quality, 0-10. The menu is flat colour and text, the room is not: 7
# keeps the menu's text edges clean, 6 keeps the room clip a few MB. The upload
# clip is a web page, so text as the menu is.
QUALITY = {"menu_clip": 7, "hookup_clip": 6, "upload_clip": 7}
# The clip's size on a Quest: a little over what its screen shows of it at the page's
# distance (25 px a degree: the menu clip is 0.44 m wide at 1.1 m, so ~565 px).
QUEST_SIZE = {"menu_clip": (640, 524), "hookup_clip": (768, 432), "upload_clip": (768, 432)}
QUEST_ONLY = ("upload_clip",)
OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "..", "RetroXR", "Textures", "welcome")


def encode(source: list, scale: str, name: str, out: str) -> None:
    filters = ["-vf", scale] if scale else []
    subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(), "-y", "-loglevel", "error", *source, *filters,
                    "-c:v", "libtheora", "-q:v", str(QUALITY.get(name, 7)), "-pix_fmt", "yuv420p",
                    "-an", out], check=True)
    print(f"  {out}  {os.path.getsize(out) // 1024} KiB")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("frames", nargs="?", default="")
    ap.add_argument("--name", default="menu_clip", choices=sorted(QUEST_SIZE))
    ap.add_argument("--width", type=int, default=0)
    ap.add_argument("--mp4", default="")
    args = ap.parse_args()
    os.makedirs(OUT_DIR, exist_ok=True)
    out = os.path.normpath(os.path.join(OUT_DIR, args.name + ".ogv"))
    quest = "scale=%d:%d:flags=lanczos,setsar=1" % QUEST_SIZE[args.name]
    if not args.frames:
        if args.name in QUEST_ONLY:
            print(f"{args.name} is one file, already at the Quest's size: give its frames", file=sys.stderr)
            return 1
        encode(["-i", out], quest, args.name, out.replace(".ogv", "_quest.ogv"))
        return 0
    pattern = ""
    for ext in ("png", "jpg"):
        candidate = os.path.join(args.frames, "f_%05d." + ext)
        if os.path.exists(candidate % 0):
            pattern = candidate
    if not pattern:
        print(f"no frames f_00000.png/.jpg in {args.frames}", file=sys.stderr)
        return 1
    source = ["-framerate", str(FPS), "-i", pattern]
    scale = f"scale={args.width}:-2" if args.width > 0 else ""
    if args.name in QUEST_ONLY:
        encode(source, quest, args.name, out)
    else:
        encode(source, scale, args.name, out)
        encode(source, quest, args.name, out.replace(".ogv", "_quest.ogv"))
    if args.mp4:
        filters = ["-vf", scale] if scale else []
        subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(), "-y", "-loglevel", "error", *source, *filters,
                        "-c:v", "libx264", "-crf", "24", "-pix_fmt", "yuv420p", "-an", args.mp4],
                       check=True)
        print(f"  {args.mp4}  {os.path.getsize(args.mp4) // 1024} KiB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
