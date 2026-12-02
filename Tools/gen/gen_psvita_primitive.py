"""Writes RetroXR/Scenes/Objects/system_models/psvita_primitive.tscn, the PS Vita
(PCH-1000) stand-in: change a size or a position here and rerun, never the scene.

    python Tools/gen/gen_psvita_primitive.py

Sizes and layout: docs/dev/psvita.md.
"""
import os
import sys

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
    os.path.dirname(__file__), "..", "..", "RetroXR", "Scenes", "Objects", "system_models", "psvita_primitive.tscn")
subs, nodes = [], []


def sub(kind, sid, **props):
    lines = ['[sub_resource type="%s" id="%s"]' % (kind, sid)]
    for k, v in props.items():
        lines.append("%s = %s" % (k, v))
    subs.append("\n".join(lines))
    return sid


def v3(x, y, z):
    return "Vector3(%g, %g, %g)" % (x, y, z)


def col(r, g, b):
    return "Color(%g, %g, %g, 1)" % (r, g, b)


def T(x, y, z, basis="1, 0, 0, 0, 1, 0, 0, 0, 1"):
    return "Transform3D(%s, %g, %g, %g)" % (basis, x, y, z)


def node(name, kind, parent=".", **props):
    head = '[node name="%s" type="%s" parent="%s"]' % (name, kind, parent)
    nodes.append("\n".join([head] + ["%s = %s" % (k, v) for k, v in props.items()]))


MAT = "surface_material_override/0"


def mat(sid, c, rough=0.5):
    return sub("StandardMaterial3D", sid, albedo_color=col(*c), roughness="%g" % rough)


def box(sid, x, y, z):
    return sub("BoxMesh", sid, size=v3(x, y, z))


def cyl(sid, r, h):
    return sub("CylinderMesh", sid, top_radius="%g" % r, bottom_radius="%g" % r, height="%g" % h)


def shape(sid, x, y, z):
    return sub("BoxShape3D", sid, size=v3(x, y, z))


def mesh(name, m, mt, x, y, z, parent="."):
    node(name, "MeshInstance3D", parent, transform=T(x, y, z), mesh='SubResource("%s")' % m,
         **{MAT: 'SubResource("%s")' % mt})


# -- materials -----------------------------------------------------------------
mat("Mat_body", (0.035, 0.035, 0.04), 0.22)
mat("Mat_back", (0.055, 0.055, 0.06), 0.75)
mat("Mat_pad", (0.07, 0.07, 0.075), 0.85)
mat("Mat_key", (0.09, 0.09, 0.1), 0.35)
mat("Mat_stick", (0.06, 0.06, 0.065), 0.6)
mat("Mat_dark", (0.012, 0.012, 0.014), 0.6)
mat("Mat_bezel", (0.02, 0.02, 0.024), 0.1)
mat("Mat_led", (0.05, 0.06, 0.07), 0.4)
mat("Mat_screen", (0.02, 0.02, 0.025), 0.05)

# Sony's 182.0 x 18.6 x 83.5 mm. Face plane at +9.3 mm; the body proper is 15 mm,
# the back's two finger rests the other 3.6.
W, D, L = 0.182, 0.0186, 0.0835
FACE = D / 2
SLAB_T = 0.015
SLAB_Y = FACE - SLAB_T / 2
BACK = SLAB_Y - SLAB_T / 2
R_END = L / 2
X_END = W / 2 - R_END

box("BoxMesh_body", W, D, L)
box("BoxMesh_slab", 2 * X_END, SLAB_T, L)
cyl("Cyl_end", R_END, SLAB_T)
cyl("Cyl_grip", 0.016, 0.0036)
box("BoxMesh_bezel", 0.1200, 0.0004, 0.0690)
sub("QuadMesh", "QuadMesh_screen", size="Vector2(0.1107, 0.0629)")
box("BoxMesh_dpad_h", 0.021, 0.003, 0.0065)
box("BoxMesh_dpad_v", 0.0065, 0.003, 0.021)
cyl("Cyl_face", 0.0042, 0.003)
cyl("Cyl_stick", 0.0062, 0.005)
box("BoxMesh_ps", 0.011, 0.002, 0.006)
box("BoxMesh_pill", 0.008, 0.002, 0.0045)
cyl("Cyl_cam", 0.002, 0.0006)
cyl("Cyl_rearcam", 0.003, 0.0008)
box("BoxMesh_grille", 0.006, 0.0004, 0.004)
box("BoxMesh_shoulder", 0.020, 0.006, 0.004)
box("BoxMesh_power", 0.008, 0.003, 0.003)
box("BoxMesh_vol", 0.007, 0.003, 0.003)
box("BoxMesh_cardslot", 0.024, 0.0032, 0.0012)
box("BoxMesh_accport", 0.010, 0.002, 0.0012)
box("BoxMesh_jack", 0.004, 0.004, 0.0012)
box("BoxMesh_multi", 0.014, 0.003, 0.0012)
box("BoxMesh_mcflap", 0.016, 0.005, 0.0008)
box("BoxMesh_led", 0.003, 0.0006, 0.002)
PAD_W, PAD_H, PAD_Z = 0.110, 0.050, -0.004
box("BoxMesh_rearpad", PAD_W, 0.0006, PAD_H)
shape("Shape_front", 0.1107, 0.004, 0.0629)
shape("Shape_rear", PAD_W, 0.004, PAD_H)
shape("Shape_power", 0.010, 0.008, 0.008)
shape("Shape_vol", 0.009, 0.007, 0.007)

# -- nodes ---------------------------------------------------------------------
nodes.append('[node name="PSVitaPrimitive" type="Node3D"]\nscript = ExtResource("1_model")')
# The base reads body_size off this box (collision, slot, grips); the pill is drawn beside it.
node("HandheldBody", "MeshInstance3D", visible="false", mesh='SubResource("BoxMesh_body")')
mesh("BodyCenter", "BoxMesh_slab", "Mat_body", 0, SLAB_Y, 0)
mesh("BodyEndL", "Cyl_end", "Mat_body", -X_END, SLAB_Y, 0)
mesh("BodyEndR", "Cyl_end", "Mat_body", X_END, SLAB_Y, 0)
mesh("GripL", "Cyl_grip", "Mat_back", -0.072, BACK - 0.0018, 0.004)
mesh("GripR", "Cyl_grip", "Mat_back", 0.072, BACK - 0.0018, 0.004)
mesh("ScreenBezel", "BoxMesh_bezel", "Mat_bezel", 0, FACE + 0.0002, -0.001)
node("HandheldScreen", "MeshInstance3D", transform=T(0, FACE + 0.0005, -0.001, "1, 0, 0, 0, 0, 1, 0, -1, 0"),
     mesh='SubResource("QuadMesh_screen")', **{MAT: 'SubResource("Mat_screen")'})
# The touch screen: the panel itself, port 0's pointer.
node("FrontTouch", "Area3D", transform=T(0, FACE + 0.0005, -0.001), collision_layer="1048577",
     script='ExtResource("4_pad")', pad_size="Vector2(0.1107, 0.0629)", facing="1.0", port="0", index="0",
     label='"front"')
node("CollisionShape3D", "CollisionShape3D", "FrontTouch", shape='SubResource("Shape_front")')

KEY_Y = FACE + 0.0015
# Left: the cross over the left stick, the PS button below in the corner.
mesh("DpadBar1", "BoxMesh_dpad_h", "Mat_key", -0.0735, KEY_Y, -0.012)
mesh("DpadBar2", "BoxMesh_dpad_v", "Mat_key", -0.0735, KEY_Y, -0.012)
mesh("StickLeft", "Cyl_stick", "Mat_stick", -0.0700, FACE + 0.0025, 0.0125)
mesh("PSButton", "BoxMesh_ps", "Mat_key", -0.0730, FACE + 0.001, 0.026)
# Right: the diamond (A = Circle right, B = Cross bottom, X = Triangle top,
# Y = Square left), the right stick under it, SELECT and START in the corner.
FX, FZ, S = 0.0735, -0.012, 0.0095
mesh("FaceButton1", "Cyl_face", "Mat_key", FX + S, KEY_Y, FZ)
mesh("FaceButton2", "Cyl_face", "Mat_key", FX, KEY_Y, FZ + S)
mesh("FaceButton3", "Cyl_face", "Mat_key", FX, KEY_Y, FZ - S)
mesh("FaceButton4", "Cyl_face", "Mat_key", FX - S, KEY_Y, FZ)
mesh("StickRight", "Cyl_stick", "Mat_stick", 0.0700, FACE + 0.0025, 0.0125)
mesh("SelectButton", "BoxMesh_pill", "Mat_key", 0.0640, FACE + 0.001, 0.026)
mesh("StartButton", "BoxMesh_pill", "Mat_key", 0.0745, FACE + 0.001, 0.024)
mesh("FrontCamera", "Cyl_cam", "Mat_dark", 0.0610, FACE + 0.0003, -0.028)
mesh("SpeakerL", "BoxMesh_grille", "Mat_dark", -0.0870, FACE + 0.0002, 0.0)
mesh("SpeakerR", "BoxMesh_grille", "Mat_dark", 0.0870, FACE + 0.0002, 0.0)
mesh("PowerLED", "BoxMesh_led", "Mat_led", -0.0400, FACE + 0.0003, -0.0365)

# Top edge, left to right: L, POWER, the game card slot, the accessory port, VOL -/+, R.
TOP = -L / 2
# L and R sit on the round ends, turned to the curve: their outward face on the
# end's circle at 20.7 degrees from straight up the device (x = +/-64 mm).
import math
for name, side in (("ShoulderL", -1.0), ("ShoulderR", 1.0)):
    a = math.radians(20.7)
    r = R_END + 0.0015
    x = side * (X_END + r * math.sin(a))
    z = -r * math.cos(a)
    yaw = -side * a           # R_y(+a) turns local -Z to (-sin a, 0, -cos a): the left end's outward normal
    c, s_ = math.cos(yaw), math.sin(yaw)
    node(name, "MeshInstance3D", transform=T(x, 0.004, z, "%g, 0, %g, 0, 1, 0, %g, 0, %g" % (c, s_, -s_, c)),
         mesh='SubResource("BoxMesh_shoulder")', **{MAT: 'SubResource("Mat_key")'})
node("PowerSwitch", "Area3D", transform=T(-0.044, 0.004, TOP - 0.0007), collision_layer="1048577",
     script='ExtResource("2_slider")', axis_local=v3(0, 0, 1), travel="0.0015", engage_radius="0.02")
node("KnobMesh", "MeshInstance3D", "PowerSwitch", mesh='SubResource("BoxMesh_power")',
     **{MAT: 'SubResource("Mat_key")'})
node("CollisionShape3D", "CollisionShape3D", "PowerSwitch", shape='SubResource("Shape_power")')
mesh("CardSlot", "BoxMesh_cardslot", "Mat_dark", -0.026, 0.0, TOP + 0.0004)
mesh("AccessoryPort", "BoxMesh_accport", "Mat_dark", 0.010, 0.002, TOP + 0.0004)
for name, x in (("VolumeDown", 0.0360), ("VolumeUp", 0.0450)):
    node(name, "Area3D", transform=T(x, 0.004, TOP - 0.0007), collision_layer="1048577",
         script='ExtResource("3_button")', depress_axis=v3(0, 0, 1), trigger_radius="0.008",
         depress_depth="0.001")
    node("CollisionShape3D", "CollisionShape3D", name, shape='SubResource("Shape_vol")')
    node("ButtonMesh", "MeshInstance3D", name, mesh='SubResource("BoxMesh_vol")',
         **{MAT: 'SubResource("Mat_key")'})

# Bottom edge: the headset jack, the multi-use connector, the memory card's flap.
BOT = L / 2
mesh("HeadsetJack", "BoxMesh_jack", "Mat_dark", -0.012, 0.0, BOT - 0.0004)
mesh("MultiConnector", "BoxMesh_multi", "Mat_dark", 0.008, 0.0, BOT - 0.0004)
mesh("MemoryCardFlap", "BoxMesh_mcflap", "Mat_back", 0.034, 0.0, BOT + 0.0002)

# The back: the rear touchpad between the finger rests (port 1's pointer), the
# rear camera above it.
mesh("RearPad", "BoxMesh_rearpad", "Mat_pad", 0, BACK - 0.0003, PAD_Z)
node("RearTouch", "Area3D", transform=T(0, BACK - 0.0006, PAD_Z), collision_layer="1048577",
     script='ExtResource("4_pad")', pad_size="Vector2(%g, %g)" % (PAD_W, PAD_H), facing="-1.0", port="1",
     index="2", label='"rear"')
node("CollisionShape3D", "CollisionShape3D", "RearTouch", shape='SubResource("Shape_rear")')
mesh("RearCamera", "Cyl_rearcam", "Mat_dark", 0, BACK - 0.0004, -0.034)

HEAD = "\n".join([
    "[gd_scene format=3]",
    "",
    '[ext_resource type="Script" path="res://Scripts/Objects/system_models/psvita_model.gd" id="1_model"]',
    '[ext_resource type="Script" path="res://Scripts/Objects/widgets/vr_spring_return_slider.gd" id="2_slider"]',
    '[ext_resource type="Script" path="res://Scripts/Objects/widgets/vr_button.gd" id="3_button"]',
    '[ext_resource type="Script" path="res://Scripts/Objects/system_models/handheld_touch_pad.gd" id="4_pad"]',
    "",
])
with open(OUT, "w", encoding="utf-8", newline="\n") as f:
    f.write(HEAD + "\n" + "\n\n".join(subs) + "\n\n" + "\n\n".join(nodes) + "\n")
print("wrote", OUT, len(subs), "subresources", len(nodes), "nodes")
