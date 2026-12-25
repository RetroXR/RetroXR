"""Writes the two Nokia N-Gage stand-ins, RetroXR/Scenes/Objects/system_models/ngage_primitive.tscn (the N-Gage,
NEM-4, 2003) and ngage_qd_primitive.tscn (the N-Gage QD, 2004): change a size or a position here and rerun, never
the scenes.

    python Tools/gen/gen_ngage_primitives.py

Sizes and layout: docs/dev/ngage.md. The body itself is built by the model's script (PocketedSlab), which cuts the
battery's pocket into it.
"""
import os

OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "RetroXR", "Scenes", "Objects",
                       "system_models")
MAT = "surface_material_override/0"
FLAT = "1, 0, 0, 0, 1, 0, 0, 0, 1"
mm = 0.001


class Scene:
    def __init__(self):
        self.subs, self.nodes, self.meshes = [], [], {}

    def sub(self, kind, sid, **props):
        self.subs.append("\n".join(['[sub_resource type="%s" id="%s"]' % (kind, sid)]
                                   + ["%s = %s" % kv for kv in props.items()]))
        return sid

    def node(self, name, kind, parent=".", **props):
        self.nodes.append("\n".join(['[node name="%s" type="%s" parent="%s"]' % (name, kind, parent)]
                                    + ["%s = %s" % kv for kv in props.items()]))

    def mat(self, sid, c, rough=0.5, metallic=0.0):
        self.sub("StandardMaterial3D", sid, albedo_color="Color(%g, %g, %g, 1)" % c, roughness="%g" % rough,
                 metallic="%g" % metallic)

    def box(self, *size):
        """A box mesh, one for each size used."""
        if size not in self.meshes:
            self.meshes[size] = self.sub("BoxMesh", "Box_%d" % len(self.meshes), size=v3(*size))
        return self.meshes[size]

    def cyl(self, r, h):
        if (r, h) not in self.meshes:
            self.meshes[(r, h)] = self.sub("CylinderMesh", "Cyl_%d" % len(self.meshes), top_radius="%g" % (r * mm),
                                           bottom_radius="%g" % (r * mm), height="%g" % (h * mm),
                                           radial_segments="24", rings="1")
        return self.meshes[(r, h)]

    def mesh(self, name, mesh_id, mat_id, x, y, z, parent="."):
        self.node(name, "MeshInstance3D", parent, transform=T(x, y, z), mesh='SubResource("%s")' % mesh_id,
                  **{MAT: 'SubResource("%s")' % mat_id})


def v3(x, y, z):
    return "Vector3(%g, %g, %g)" % (x * mm, y * mm, z * mm)


def T(x, y, z, basis=FLAT):
    return "Transform3D(%s, %g, %g, %g)" % (basis, x * mm, y * mm, z * mm)


# Both phones in mm, lying flat, screen up (+Y), top edge away (-Z). `keys`: name -> (x, z, width, length).
CAP = 1.4                       # how far a cap stands out of the face
ORIGINAL = {
    "file": "ngage_primitive.tscn", "root": "NGagePrimitive", "qd": "false",
    "body": (133.7, 19.0, 69.7), "shell": (0.60, 0.62, 0.64), "panel": (0.13, 0.14, 0.16),
    "bezel": (0.4, -5.6, 41.0, 50.0), "screen": (0.4, -6.6, 34.96, 41.33),
    "pad": (-43.5, -12.7, 9.0),
    "keys": {
        "Key1": (33.7, -18.5, 8.4, 6.6), "Key2": (43.4, -19.9, 8.4, 6.6), "Key3": (52.9, -21.1, 8.4, 6.6),
        "Key4": (34.7, -9.5, 8.4, 6.6), "Key5": (45.2, -10.1, 8.4, 6.6), "Key6": (55.3, -10.5, 8.4, 6.6),
        "Key7": (34.7, -0.2, 8.4, 6.6), "Key8": (45.4, 0.5, 8.4, 6.6), "Key9": (55.8, 1.0, 8.4, 6.6),
        "KeyStar": (34.1, 9.3, 8.4, 6.6), "Key0": (43.7, 10.7, 8.4, 6.6), "KeyHash": (52.9, 11.8, 8.4, 6.6),
        "KeySend": (-35.2, -26.7, 13.0, 5.5), "KeyEnd": (35.3, -26.6, 13.0, 5.5),
        "KeySoftLeft": (-30.6, 20.1, 7.2, 5.0), "KeySoftRight": (30.6, 20.2, 7.2, 5.0),
        "KeyClear": (-39.5, 20.8, 7.2, 5.0), "KeyEdit": (39.4, 20.8, 7.2, 5.0),
        "KeyMenu": (-34.5, 5.1, 7.6, 5.4), "KeyRadio": (-44.7, 6.4, 7.6, 5.4), "KeyMusic": (-54.9, 7.5, 7.6, 5.4),
    },
    # On the left end, its +Z out of it (-X).
    "charger": (-66.85, 0.0, -6.0, "0, 0, -1, 0, 1, 0, 1, 0, 0"),
    "power_z": -5.0,
}
QD = {
    "file": "ngage_qd_primitive.tscn", "root": "NGageQDPrimitive", "qd": "true",
    "body": (117.6, 21.0, 68.0), "shell": (0.33, 0.35, 0.38), "panel": (0.10, 0.10, 0.12),
    "bezel": (-0.3, -0.6, 41.0, 50.0), "screen": (-0.3, -1.6, 34.7, 41.0),
    "pad": (-35.05, -8.4, 8.6),
    "keys": {
        "Key1": (27.5, -13.0, 6.8, 6.0), "Key2": (35.7, -13.0, 6.8, 6.0), "Key3": (43.9, -13.0, 6.8, 6.0),
        "Key4": (27.5, -4.7, 6.8, 6.0), "Key5": (35.7, -4.7, 6.8, 6.0), "Key6": (43.9, -4.7, 6.8, 6.0),
        "Key7": (27.5, 3.6, 6.8, 6.0), "Key8": (35.7, 3.6, 6.8, 6.0), "Key9": (43.9, 3.6, 6.8, 6.0),
        "KeyStar": (27.5, 11.9, 6.8, 6.0), "Key0": (35.7, 11.9, 6.8, 6.0), "KeyHash": (43.9, 11.9, 6.8, 6.0),
        "KeyClear": (36.5, -21.5, 7.0, 4.5), "KeyEdit": (27.8, -21.2, 6.4, 4.5),
        "KeySoftRight": (27.8, 21.2, 7.0, 4.5), "KeyEnd": (37.2, 21.2, 9.0, 4.5),
        "KeySoftLeft": (-27.8, 21.2, 7.0, 4.5), "KeySend": (-37.2, 21.2, 9.0, 4.5),
        "KeyMenu": (-34.0, 12.2, 7.6, 5.4),
    },
    "round_keys": {"KeyOK": (-26.0, 2.9, 2.9)},
    # On the top edge, its +Z out of it (-Z).
    "charger": (12.0, 0.0, -34.0, "-1, 0, 0, 0, 1, 0, 0, 0, -1"),
    "power_z": -4.0,
    # The card goes in here, through the bottom edge.
    "card_mouth": (10.5, 1.2),
}


def write(p):
    s = Scene()
    w, d, l = p["body"]
    face = d / 2
    s.mat("Mat_shell", p["shell"], 0.45, 0.2)
    s.mat("Mat_panel", p["panel"], 0.35)
    s.mat("Mat_key", (0.52, 0.54, 0.56), 0.45)
    s.mat("Mat_pad", (0.22, 0.23, 0.25), 0.5)
    s.mat("Mat_dark", (0.012, 0.012, 0.014), 0.7)
    s.mat("Mat_screen", (0.03, 0.035, 0.03), 0.08)

    s.nodes.append('[node name="%s" type="Node3D"]\nscript = ExtResource("1_model")\nqd = %s' % (p["root"], p["qd"]))
    # The base reads body_size off this box (collision, slot, grips); the script draws the rounded body in its place.
    s.node("HandheldBody", "MeshInstance3D", visible="false", mesh='SubResource("%s")' % s.box(w, d, l),
           **{MAT: 'SubResource("Mat_shell")'})
    x, z, bw, bl = p["bezel"]
    s.mesh("ScreenBezel", s.box(bw, 0.4, bl), "Mat_panel", x, face + 0.2, z)
    x, z, sw, sl = p["screen"]
    s.sub("QuadMesh", "Quad_screen", size="Vector2(%g, %g)" % (sw * mm, sl * mm))
    s.node("HandheldScreen", "MeshInstance3D", transform=T(x, face + 0.6, z, "1, 0, 0, 0, 0, 1, 0, -1, 0"),
           mesh='SubResource("Quad_screen")', **{MAT: 'SubResource("Mat_screen")'})
    # The earpiece's slot, over the screen.
    s.mesh("Earpiece", s.box(10.0, 0.4, 1.4), "Mat_dark", x, face + 0.4, z - sl / 2 - 1.9)

    # The pad: a disc with the cross that rocks on it.
    x, z, r = p["pad"]
    s.mesh("PadDisc", s.cyl(r, 0.8), "Mat_panel", x, face + 0.4, z)
    s.mesh("DpadBar1", s.box(r * 1.8, 2.0, r * 0.62), "Mat_pad", x, face + 1.4, z)
    s.mesh("DpadBar2", s.box(r * 0.62, 1.96, r * 1.8), "Mat_pad", x, face + 1.4, z)

    for name, (x, z, kw, kl) in p["keys"].items():
        s.mesh(name, s.box(kw, CAP, kl), "Mat_key", x, face + CAP / 2, z)
    for name, (x, z, r) in p.get("round_keys", {}).items():
        s.mesh(name, s.cyl(r, CAP), "Mat_key", x, face + CAP / 2, z)

    # Power: a sprung key in the right end, pressed inward.
    s.sub("BoxShape3D", "Shape_power", size=v3(8, 8, 10))
    s.node("PowerSwitch", "Area3D", transform=T(w / 2 + 0.4, 1.0, p["power_z"]), collision_layer="1048577",
           script='ExtResource("2_slider")', axis_local="Vector3(-1, 0, 0)", travel="0.001", engage_radius="0.02")
    s.mesh("KnobMesh", s.box(2.4, 4.0, 8.0), "Mat_pad", 0, 0, 0, "PowerSwitch")
    s.node("CollisionShape3D", "CollisionShape3D", "PowerSwitch", shape='SubResource("Shape_power")')

    if "card_mouth" in p:
        x, y = p["card_mouth"]
        s.mesh("CardMouth", s.box(26.0, 3.0, 0.8), "Mat_dark", x, y, l / 2 - 0.2)

    x, y, z, basis = p["charger"]
    s.nodes.append('[node name="DcInPort" parent="." instance=ExtResource("3_dcport")]\ntransform = '
                   + T(x, y, z, basis))

    head = "\n".join([
        "[gd_scene format=3]",
        "",
        '[ext_resource type="Script" path="res://Scripts/Objects/system_models/ngage_model.gd" id="1_model"]',
        '[ext_resource type="Script" path="res://Scripts/Objects/widgets/vr_spring_return_slider.gd" id="2_slider"]',
        '[ext_resource type="PackedScene" path="res://Scenes/Objects/cables/dmg_dc_port.tscn" id="3_dcport"]',
        ""])
    out = os.path.normpath(os.path.join(OUT_DIR, p["file"]))
    with open(out, "w", encoding="utf-8", newline="\n") as f:
        f.write(head + "\n" + "\n\n".join(s.subs) + "\n\n" + "\n\n".join(s.nodes) + "\n")
    print("wrote", out, len(s.subs), "subresources", len(s.nodes), "nodes")


for phone in (ORIGINAL, QD):
    write(phone)
