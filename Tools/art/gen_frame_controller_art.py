"""Draw the Steam Frame controllers' line art for the Controls remap diagram.

Drawn, not traced: a round head on a straight handle, with each control where the
real one has it (D-pad and View on the left, ABXY and Menu on the right, the stick
inboard) and no logo. The bumper and trigger are on the far side of the real head;
here they stand above it, as gen_gamepad_art.py's do, so each has something to point at.

Emits into RetroXR/Textures/Controllers/ steam_frame_left.svg and steam_frame_right.svg,
white on alpha (the Control tints them), and prints the ANCHORS for
controller_diagram.gd's FRAME layout, normalized to the viewBox.

Usage:
    python Tools/art/gen_frame_controller_art.py [out_dir]
"""
import sys
from pathlib import Path

from gen_gamepad_art import BODY_FILL, STROKE, _capsule, _circle, _dpad, _stroke

W, H = 520, 900
HEAD = (260, 320)
HEAD_R = 205
TRIGGER = (260, 32)
BUMPER = (260, 82)
MENU = (268, 190)
PAD = (172, 290)        # D-pad / ABXY centre
PAD_ARM = 66
FACE_SPREAD = 54
FACE_R = 27
STICK = (345, 372)
STEAM = (205, 440)
GRIP = (338, 568)

# The handle, from the head's underside down to the strap.
BODY = ("M 82 423 C 102 470 104 560 108 660 C 112 780 150 862 210 862 "
        "C 268 862 296 780 300 660 L 302 600 L 340 596 C 334 566 334 540 340 508 "
        "A 205 205 0 1 0 82 423 Z")
# Offsets on the RIGHT controller, as printed: Y top, B right, A bottom, X left.
FACE = {"Y": (0, -1), "B": (1, 0), "A": (0, 1), "X": (-1, 0)}


def _x(x, right):
    return W - x if right else x


def build(right: bool) -> str:
    out = ['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" width="%d" height="%d">' % (W, H, W, H)]
    flip = ' transform="translate(%d 0) scale(-1 1)"' % W if right else ""
    out.append(_capsule(_x(TRIGGER[0], right), TRIGGER[1], 62, 19))
    out.append(_capsule(_x(BUMPER[0], right), BUMPER[1], 84, 16))
    out.append('<path d="%s"%s fill="#ffffff" fill-opacity="%.2f" stroke="#ffffff" '
               'stroke-width="%.1f" stroke-linejoin="round"/>' % (BODY, flip, BODY_FILL, STROKE))
    out.append('<path d="M 302 600 C 284 570 296 540 306 518"%s %s/>' % (flip, _stroke()))
    out.append(_capsule(_x(MENU[0], right), MENU[1], 26, 10))
    for r in (54, 38):
        out.append(_circle(_x(STICK[0], right), STICK[1], r))
    out.append(_circle(_x(STEAM[0], right), STEAM[1], 23))
    cx, cy = _x(PAD[0], right), PAD[1]
    if right:
        # Unlettered: the diagram's dot sits on each, and its row names it.
        for dx, dy in FACE.values():
            out.append(_circle(cx + dx * FACE_SPREAD, cy + dy * FACE_SPREAD, FACE_R))
    else:
        out.append(_dpad(cx, cy, PAD_ARM, 22))
    out.append("</svg>")
    return "\n".join(out) + "\n"


def anchors(right: bool) -> dict:
    a = {"trigger": TRIGGER, "shoulder": BUMPER, "menu_button": MENU,
         "primary_click": STICK, "grip": GRIP}
    a = {k: (_x(x, right), y) for k, (x, y) in a.items()}
    cx, cy = _x(PAD[0], right), PAD[1]
    if right:
        for key, letter in (("y_button", "Y"), ("b_button", "B"), ("x_button", "X"), ("ax_button", "A")):
            dx, dy = FACE[letter]
            a[key] = (cx + dx * FACE_SPREAD, cy + dy * FACE_SPREAD)
    else:
        tip = PAD_ARM - 14
        for key, dx, dy in (("dpad_up", 0, -1), ("dpad_left", -1, 0), ("dpad_right", 1, 0), ("dpad_down", 0, 1)):
            a[key] = (cx + dx * tip, cy + dy * tip)
    return a


def main() -> None:
    out_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else \
        Path(__file__).resolve().parents[2] / "RetroXR" / "Textures" / "Controllers"
    for hand in ("left", "right"):
        path = out_dir / ("steam_frame_%s.svg" % hand)
        path.write_text(build(hand == "right"), encoding="utf-8", newline="\n")
        print('"%s": {' % hand)
        for k, (x, y) in anchors(hand == "right").items():
            print('\t"%s": Vector2(%.4f, %.4f),' % (k, x / W, y / H))
        print("},")


if __name__ == "__main__":
    main()
