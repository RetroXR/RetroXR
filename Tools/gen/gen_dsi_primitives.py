"""Writes the Nintendo DSi and DSi XL stand-ins, RetroXR/Scenes/Objects/system_models/dsi_primitive.tscn and
dsi_xl_primitive.tscn: change a size or a position here and rerun, never the scenes.

    python Tools/gen/gen_dsi_primitives.py

Every figure is a node's of RetroXR-models nintendo/ds/console-dsi and console-dsi-xl, in their frame (millimeters, the
console shut on its back, +X the player's right, +Y to the hinge, +Z up from the table), and turned here into the
game's: the middle of the lower half on the origin, the panel up (+Y), the hinge away (-Z).
"""
import os

OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "RetroXR", "Scenes", "Objects",
                       "system_models")
MAT = "surface_material_override/0"
FLAT = "1, 0, 0, 0, 1, 0, 0, 0, 1"
UP_QUAD = "1, 0, 0, 0, 0, 1, 0, -1, 0"
mm = 0.001

# size: width, length, panel's height, shut thickness. Points are (x, y) on the panel unless said.
DSI = {
    "file": "dsi_primitive.tscn", "size": (136.6, 74.9, 11.3, 18.96), "shell": (0.90, 0.90, 0.89),
    "name": "NINTENDO DSi", "ink": "Color(0.35, 0.35, 0.36, 1)", "key": (0.78, 0.78, 0.78),
    "screen": (66.04, 49.53), "top_y": -5.3, "bottom_y": -5.8,
    "pad": (-51.5, 2.0, 17.8), "button_r": 3.5,
    "a": (59.5, 4.65), "b": (52.0, -2.85), "x": (52.0, 12.15), "y": (44.5, 4.65),
    "start": (42.5, -20.6), "select": (42.5, -28.0), "pill_r": 1.9, "power": (-43.3, -28.0, 2.1),
    "shoulder": (50.35, 31.8, 2.0, 7.25), "lamp": (-55.9, 31.7),
    "card_z": 3.7, "dc": (-31.7, 4.25), "stylus": (-8.4, 3.6, 92.0), "sd": (-2.8, 23.7, 0.5, 6.3),
    "volume": (7.52, 22.08, 5.68), "camera": (50.0, -19.9),
}
XL = {
    "file": "dsi_xl_primitive.tscn", "size": (161.0, 91.4, 12.3, 21.2), "shell": (0.28, 0.21, 0.17),
    "name": "NINTENDO DSi XL", "ink": "Color(0.75, 0.68, 0.6, 1)", "key": (0.42, 0.34, 0.29),
    "screen": (85.34, 64.01), "top_y": -4.2, "bottom_y": -5.2,
    "pad": (-62.4, 7.7, 17.6), "button_r": 3.5,
    "a": (70.3, 8.5), "b": (62.75, 0.95), "x": (62.75, 16.05), "y": (55.2, 8.5),
    "start": (52.4, -24.1), "select": (52.4, -32.3), "pill_r": 2.0, "power": (-53.4, -31.2, 2.6),
    "shoulder": (60.05, 40.1, 1.77, 8.15), "lamp": (-68.0, 40.2),
    "card_z": 4.0, "dc": (-37.6, 4.55), "stylus": (-4.4, 3.6, 96.0), "sd": (3.1, 29.1, 0.5, 5.85),
    "volume": (13.0, 30.3, 6.15), "camera": (59.3, -28.0),
}


class Scene:
    def __init__(self):
        self.subs, self.nodes, self.meshes = [], [], {}

    def sub(self, kind, sid, **props):
        self.subs.append("\n".join(['[sub_resource type="%s" id="%s"]' % (kind, sid)] + ["%s = %s" % kv for kv in props.items()]))
        return sid

    def node(self, name, kind, parent=".", **props):
        self.nodes.append("\n".join(['[node name="%s" type="%s" parent="%s"%s]' % (name, kind, parent, props.pop("_head", ""))]
                                    + ["%s = %s" % kv for kv in props.items()]))

    def mat(self, sid, c, rough=0.5):
        self.sub("StandardMaterial3D", sid, albedo_color="Color(%g, %g, %g, 1)" % c, roughness="%g" % rough)

    def box(self, *size):
        if size not in self.meshes:
            self.meshes[size] = self.sub("BoxMesh", "Box_%d" % len(self.meshes), size=v3(*size))
        return self.meshes[size]

    def cyl(self, r, h):
        if (r, h) not in self.meshes:
            self.meshes[(r, h)] = self.sub("CylinderMesh", "Cyl_%d" % len(self.meshes), top_radius="%g" % (r * mm),
                                           bottom_radius="%g" % (r * mm), height="%g" % (h * mm), radial_segments="20", rings="1")
        return self.meshes[(r, h)]

    def mesh(self, name, mesh_id, mat_id, x, y, z, parent=".", basis=FLAT):
        self.node(name, "MeshInstance3D", parent, transform=T(x, y, z, basis), mesh='SubResource("%s")' % mesh_id,
                  **{MAT: 'SubResource("%s")' % mat_id})


def v3(x, y, z):
    return "Vector3(%g, %g, %g)" % (round(x * mm, 7), round(y * mm, 7), round(z * mm, 7))


def T(x, y, z, basis=FLAT):
    return "Transform3D(%s, %g, %g, %g)" % (basis, round(x * mm, 7), round(y * mm, 7), round(z * mm, 7))


def write(p):
    s = Scene()
    w, l, h, thick = p["size"]
    top, back, lid = h / 2, -l / 2, thick - h
    up = lambda z: z - h / 2                    # noqa: E731  a height over the table, in the body's frame
    s.mat("Mat_shell", p["shell"], 0.5)
    s.mat("Mat_bezel", (0.05, 0.05, 0.055), 0.35)
    s.mat("Mat_key", p["key"], 0.5)
    s.mat("Mat_dark", (0.03, 0.03, 0.04), 0.6)
    s.mat("Mat_lens", (0.02, 0.02, 0.03), 0.1)
    s.mat("Mat_screen", (0.05, 0.05, 0.06), 0.3)
    sw, sh = p["screen"]
    s.sub("QuadMesh", "Quad_screen", size="Vector2(%g, %g)" % (sw * mm, sh * mm))
    s.sub("QuadMesh", "Quad_proxy", size="Vector2(0.01, 0.01)")
    s.sub("BoxShape3D", "Shape_hinge", size=v3(sw, sh / 2, 20))
    s.sub("BoxShape3D", "Shape_touch", size=v3(sw, 12, sh))
    s.nodes.append('[node name="Primitive" type="Node3D"]\nscript = ExtResource("1_model")')
    s.mesh("HandheldBody", s.box(w, h, l), "Mat_shell", 0, 0, 0)

    # The lid on the hinge at the back's top edge, drawn 135 degrees open. It opens to 155 (LidHinge's least turn).
    c = 0.70710678
    s.node("LidPivot", "Node3D", transform=T(0, top, back, "1, 0, 0, 0, %g, -%g, 0, %g, %g" % (c, c, c, c)))
    s.mesh("Lid", s.box(w, lid, l), "Mat_shell", 0, -lid / 2, back, "LidPivot")
    tz = -(l / 2 - p["top_y"])
    s.mesh("TopBezel", s.box(sw + 8, 0.8, sh + 8), "Mat_bezel", 0, 0.1, tz, "LidPivot")
    s.mesh("InnerCamera", s.cyl(1.9, 0.6), "Mat_lens", 0, 0.1, -6.0, "LidPivot")
    s.mesh("OuterCamera", s.cyl(4.0, 0.6), "Mat_lens", p["camera"][0], -lid, -(l / 2 - p["camera"][1]), "LidPivot")
    s.node("TopScreen", "MeshInstance3D", "LidPivot", transform=T(0, 0.8, tz, UP_QUAD), mesh='SubResource("Quad_screen")',
           **{MAT: 'SubResource("Mat_screen")'})
    s.node("LidHinge", "Area3D", "LidPivot", _head=' node_paths=PackedStringArray("target")', transform=T(0, 0.8, tz - sh / 4, UP_QUAD),
           collision_layer="1048577", script='ExtResource("2_hinge")', target='NodePath("..")', min_deg="25.0", engage_radius="0.035")
    s.node("CollisionShape3D", "CollisionShape3D", "LidPivot/LidHinge", shape='SubResource("Shape_hinge")')
    s.node("HingeHint", "Label3D", "LidPivot/LidHinge", transform=T(0, sh / 4 + 16, 4), visible="false", pixel_size="0.00029166666",
           billboard="1", no_depth_test="true", render_priority="2", outline_modulate="Color(0, 0, 0, 0.7)",
           font='ExtResource("4_font")', font_size="96", outline_size="18")

    s.mesh("BottomBezel", s.box(sw + 8, 0.8, sh + 8), "Mat_bezel", 0, top + 0.1, -p["bottom_y"])
    s.node("BottomScreen", "MeshInstance3D", transform=T(0, top + 0.8, -p["bottom_y"], UP_QUAD), mesh='SubResource("Quad_screen")',
           **{MAT: 'SubResource("Mat_screen")'})
    s.node("ProxyScreen", "MeshInstance3D", transform=T(0, top + 0.8, -p["bottom_y"]), visible="false", mesh='SubResource("Quad_proxy")')
    s.node("TouchScreen", "Area3D", transform=T(0, top + 0.8, -p["bottom_y"]), collision_layer="1048577")
    s.node("CollisionShape3D", "CollisionShape3D", "TouchScreen", shape='SubResource("Shape_touch")')

    x, y, across = p["pad"]
    s.mesh("DpadBar1", s.box(across, 2.0, across * 0.33), "Mat_key", x, top + 0.6, -y)
    s.mesh("DpadBar2", s.box(across * 0.33, 1.96, across), "Mat_key", x, top + 0.6, -y)
    for i, key in enumerate(("a", "b", "x", "y")):
        s.mesh("FaceButton%d" % (i + 1), s.cyl(p["button_r"], 2.0), "Mat_key", p[key][0], top + 0.3, -p[key][1])
    for name, key in (("SelectButton", "select"), ("StartButton", "start")):
        s.mesh(name, s.cyl(p["pill_r"], 1.4), "Mat_key", p[key][0], top + 0.1, -p[key][1])
    x, y, r = p["power"]
    s.mesh("PowerButton", s.cyl(r, 1.2), "Mat_key", x, top + 0.1, -y)

    # L and R: the back corners, standing 0.6 out of the back and the sides.
    x0, y0, z0, z1 = p["shoulder"]
    sx, sz = w / 2 + 0.6 - x0, l / 2 + 0.6 - y0
    for name, side in (("ShoulderL", -1), ("ShoulderR", 1)):
        s.mesh(name, s.box(sx, z1 - z0, sz), "Mat_key", side * (x0 + sx / 2), up((z0 + z1) / 2), -(y0 + sz / 2))

    # The Game Card's slot in the back, label up; the seat stands a grip of it out, as the DS stand-in's does.
    s.mesh("CardSlotMouth", s.box(38, 5, 4), "Mat_dark", 0, up(p["card_z"]), back + 1.95)
    s.node("CartSeat", "Marker3D", transform=T(0, up(p["card_z"]), back + 7.7, "1, 0, 0, 0, 0, 1, 0, -1, 0"), gizmo_extents="0.03")

    # The right side: the SD card's cover, and the stylus lying along X, its head out of the side.
    y0, y1, z0, z1 = p["sd"]
    s.mesh("SDCover", s.box(2, z1 - z0, y1 - y0), "Mat_key", w / 2 - 0.7, up((z0 + z1) / 2), -(y0 + y1) / 2)
    y, z, length = p["stylus"]
    s.sub("CylinderMesh", "Cyl_stylus", top_radius="0.0011", bottom_radius="0.0024", height="%g" % (length * mm),
          radial_segments="12", rings="1")
    s.mesh("Stylus", "Cyl_stylus", "Mat_key", w / 2 + 1.5 - length / 2, up(z), -y, basis="0, -1, 0, 1, 0, 0, 0, 0, 1")
    s.node("StylusBay", "Node3D", transform=T(w / 2, up(z), -y))

    # The left side: volume, the key nearer the hinge louder.
    y0, y1, z = p["volume"]
    half = (y1 - y0) / 2
    s.sub("BoxShape3D", "Shape_volume", size=v3(5, 6, half - 0.4))
    for name, y in (("VolumeDown", y0 + half / 2), ("VolumeUp", y1 - half / 2)):
        s.node(name, "Area3D", transform=T(-w / 2 - 0.1, up(z), -y), collision_layer="1048577", script='ExtResource("3_button")',
               depress_axis="Vector3(1, 0, 0)", trigger_radius="0.008", depress_depth="0.0006")
        s.node("CollisionShape3D", "CollisionShape3D", name, shape='SubResource("Shape_volume")')
        s.node("ButtonMesh", "MeshInstance3D", name, mesh='SubResource("%s")' % s.box(1.8, 3.0, half - 0.8),
               **{MAT: 'SubResource("Mat_key")'})

    # Its name, on the front edge left of the jack.
    s.node("NamePlate", "Label3D", transform=T(0, 0, l / 2 + 0.3), pixel_size="0.00005", text='"%s"' % p["name"],
           font_size="64", outline_size="0", modulate=p["ink"])
    s.node("Power Light", "Marker3D", transform=T(p["lamp"][0], top + 0.3, -p["lamp"][1]), gizmo_extents="0.01")
    s.nodes.append('[node name="DcInPort" parent="." instance=ExtResource("5_dcport")]\ntransform = '
                   + T(p["dc"][0], up(p["dc"][1]), back, "-1, 0, 0, 0, 1, 0, 0, 0, -1"))

    head = """[gd_scene format=3]

; Written by Tools/gen/gen_dsi_primitives.py: change that, then run it.

[ext_resource type="Script" path="res://Scripts/Objects/system_models/dsi_model.gd" id="1_model"]
[ext_resource type="Script" path="res://Scripts/Objects/widgets/vr_hinge.gd" id="2_hinge"]
[ext_resource type="Script" path="res://Scripts/Objects/widgets/vr_button.gd" id="3_button"]
[ext_resource type="FontFile" path="res://fonts/SymbolsNerdFont-Regular.ttf" id="4_font"]
[ext_resource type="PackedScene" path="res://Scenes/Objects/cables/dsi_dc_port.tscn" id="5_dcport"]"""
    with open(os.path.join(OUT_DIR, p["file"]), "w", newline="\n") as f:
        f.write("\n\n".join([head] + s.subs + s.nodes) + "\n")
    print("wrote", p["file"])


for one in (DSI, XL):
    write(one)
