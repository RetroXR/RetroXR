#!/usr/bin/env python3
"""Make the RTX build's boot splash: the headset mark in a corner, not the middle.

    python Tools/art/gen_corner_splash.py --root ~/RetroXR-rtx-release [--corner br|bl|tr|tl]

FOR THE EXPERIMENTAL WINDOWS RTX BUILD ONLY (docs/dev/nvidia-rtx.md, "Making a release
build"). The shipped builds keep RetroXR/Textures/vr_splash.png centred on every platform:
never write this into the main checkout.

Reads <root>/RetroXR/Textures/vr_splash.png (a white mark on a transparent 1024 x 512) and
writes <root>/RetroXR/Textures/boot_splash_rtx.png: a transparent 1920 x 1080 with the mark,
cropped to its own pixels, MARK_H tall and MARGIN in from the chosen corner.

Godot's boot splash has no position, only a stretch mode, so the corner is drawn into the
picture. In the RTX worktree's project.godot (Windows-only overrides, which the engine and
the exporter both resolve: main.cpp reads them through GLOBAL_GET, the exporter through the
preset's features):

    boot_splash/image.windows="res://Textures/boot_splash_rtx.png"
    boot_splash/stretch_mode.windows=1    # Keep: scaled to the window, never distorted

The canvas is 16:9 because the desktop window opens at 1280 x 720 (window_*_override), so
Keep fills it edge to edge and the mark lands in the corner. Check an override with
ProjectSettings.get_setting_with_override(): plain get_setting() ignores feature overrides.
"""
import argparse
from pathlib import Path

from PIL import Image

CANVAS = (1920, 1080)
MARK_H = 96      # px of 1080: 64 px in the 1280 x 720 window it opens at
MARGIN = 56      # px of 1080 from both edges of the corner


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", type=Path, default=Path.home() / "RetroXR-rtx-release",
                    help="the RTX export checkout (default ~/RetroXR-rtx-release)")
    ap.add_argument("--corner", choices=["br", "bl", "tr", "tl"], default="br")
    args = ap.parse_args()

    main_checkout = Path(__file__).resolve().parents[2]
    if args.root.resolve() == main_checkout:
        raise SystemExit("[corner-splash] refusing the main checkout: this splash is the RTX build's only")
    src_path = args.root / "RetroXR/Textures/vr_splash.png"
    dst_path = args.root / "RetroXR/Textures/boot_splash_rtx.png"

    src = Image.open(src_path).convert("RGBA")
    box = src.getchannel("A").getbbox()
    if box is None:
        raise SystemExit(f"[corner-splash] {src_path} has no visible pixels")
    mark = src.crop(box)
    w = round(mark.width * MARK_H / mark.height)
    mark = mark.resize((w, MARK_H), Image.LANCZOS)

    x = MARGIN if args.corner[1] == "l" else CANVAS[0] - MARGIN - w
    y = MARGIN if args.corner[0] == "t" else CANVAS[1] - MARGIN - MARK_H
    out = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    out.alpha_composite(mark, (x, y))
    out.save(dst_path, optimize=True)
    print(f"[corner-splash] {dst_path}: mark {w}x{MARK_H} at {x},{y} ({args.corner}) on {CANVAS[0]}x{CANVAS[1]}")


if __name__ == "__main__":
    main()
