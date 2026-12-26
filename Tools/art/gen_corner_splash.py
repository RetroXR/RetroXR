#!/usr/bin/env python3
"""Make the RTX build's boot splash: the headset mark in a corner, NVIDIA's credit in the other.

    python Tools/art/gen_corner_splash.py --root ~/RetroXR-rtx-release [--corner br|bl|tr|tl]

FOR THE EXPERIMENTAL WINDOWS RTX BUILD ONLY (docs/dev/nvidia-rtx.md, "Making a release
build"). The shipped builds keep RetroXR/Textures/vr_splash.png centred on every platform:
never write this into the main checkout.

Reads <root>/RetroXR/Textures/vr_splash.png (a white mark on a transparent 1024 x 512) and
writes <root>/RetroXR/Textures/boot_splash_rtx.png: a transparent 1920 x 1080 with the mark,
cropped to its own pixels, MARK_H tall and MARGIN in from the chosen corner.

The credit is words, on the other side of the same edge and well clear of the mark: the RTX
SDKs License (7.1 b) wants the use of DLSS attributed with an NVIDIA mark on the splash, and
its guidelines (7.3 b) forbid combining one with anything else.

Godot's boot splash has no position, only a stretch mode, so the corner is drawn into the
picture. Tools/package_rtx.py prepare runs this and points project.godot at the result with
stretch_mode 1 (Keep: scaled to the window, never distorted). The canvas is 16:9 because the
desktop window opens at 1280 x 720 (window_*_override), so Keep fills it edge to edge.
"""
import argparse
import os
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

CANVAS = (1920, 1080)
MARK_H = 96      # px of 1080: 64 px in the 1280 x 720 window it opens at
MARGIN = 56      # px of 1080 from both edges of the corner
CREDIT = "NVIDIA RTX\u2122   |   This build uses NVIDIA DLSS"
CREDIT_PX = 34   # px of 1080: 23 px in that window


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", type=Path, default=Path.home() / "RetroXR-rtx-release",
                    help="the RTX export checkout (default ~/RetroXR-rtx-release)")
    ap.add_argument("--corner", choices=["br", "bl", "tr", "tl"], default="br")
    args = ap.parse_args()

    main_checkout = Path(__file__).resolve().parents[2]
    # A CI runner's checkout is thrown away, so there the export checkout may be this one.
    if args.root.resolve() == main_checkout and os.environ.get("GITHUB_ACTIONS") != "true":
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
    font = ImageFont.truetype(str(main_checkout / "RetroXR/fonts/OpenSans-Variable.ttf"), CREDIT_PX)
    draw = ImageDraw.Draw(out)
    cy = y + MARK_H // 2
    if args.corner[1] == "r":
        draw.text((MARGIN, cy), CREDIT, font=font, fill=(255, 255, 255, 255), anchor="lm")
    else:
        draw.text((CANVAS[0] - MARGIN, cy), CREDIT, font=font, fill=(255, 255, 255, 255), anchor="rm")
    out.save(dst_path, optimize=True)
    print(f"[corner-splash] {dst_path}: mark {w}x{MARK_H} at {x},{y} ({args.corner}) on {CANVAS[0]}x{CANVAS[1]}")


if __name__ == "__main__":
    main()
