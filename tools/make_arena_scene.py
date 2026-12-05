"""
make_arena_scene.py - writes scenes/arena/arena_sakura.tscn from the layout
table below (positions in metres, Godot axes: X right, Y up, -Z = away from
player 1's start). Edit the table and re-run, or move things in the editor.

    python tools/make_arena_scene.py
"""
import math
import os

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "scenes", "arena", "arena_sakura.tscn")

MODELS = {
    "tree_big": "res://assets/arena/models/sakura_tree_big.glb",
    "tree_a": "res://assets/arena/models/sakura_tree_small_a.glb",
    "tree_b": "res://assets/arena/models/sakura_tree_small_b.glb",
    "pagoda": "res://assets/arena/models/pagoda.glb",
    "torii": "res://assets/arena/models/torii.glb",
    "lantern": "res://assets/arena/models/stone_lantern.glb",
    "banner": "res://assets/arena/models/banner.glb",
    "railing": "res://assets/arena/models/railing_ring.glb",
    "hill": "res://assets/arena/models/rock_hill.glb",
    "cliff": "res://assets/arena/models/cliff_waterfall.glb",
    "rocks": "res://assets/arena/models/rocks.glb",
    "mountains": "res://assets/arena/models/mountains.glb",
    "terrain": "res://assets/arena/models/terrain.glb",
}

# name, model, position, rotation_y_degrees, scale
PLACEMENTS = [
    ("Railing", "railing", (0, 0, 0), 0, 1.0),
    ("SakuraBig", "tree_big", (-12.5, 0, -5.0), 0, 1.0),
    ("SakuraLeftFront", "tree_a", (-17.0, 0, 7.5), 40, 1.1),
    ("SakuraRightFront", "tree_b", (17.5, 0, 8.0), -30, 1.15),
    ("SakuraRightBack", "tree_a", (20.0, 0, -13.0), 120, 1.3),
    ("SakuraLeftBack", "tree_b", (-22.0, 0, -18.0), 200, 1.4),
    ("SakuraBackA", "tree_a", (8.5, 0, -22.0), 70, 1.0),
    ("SakuraBackB", "tree_b", (-8.0, 0, -24.0), 10, 1.1),
    ("RockHill", "hill", (11.0, -0.5, -36.0), 15, 1.0),
    ("Pagoda", "pagoda", (11.0, 5.0, -36.0), 20, 1.0),
    ("Torii", "torii", (0.0, 0, -15.5), 0, 1.0),
    ("Cliff", "cliff", (-3.0, 0, -54.0), 0, 1.0),
    ("Mountains", "mountains", (0, 0, 0), 0, 1.0),
    ("Terrain", "terrain", (0, 0, 0), 0, 1.0),
    ("RocksA", "rocks", (-10.0, 0, 6.5), 30, 1.0),
    ("RocksB", "rocks", (11.0, 0, -9.5), 160, 1.0),
    ("RocksC", "rocks", (-15.5, 0, -11.0), 80, 1.2),
    ("RocksD", "rocks", (13.0, 0, 13.0), 250, 0.9),
]

LANTERNS = [(9.2, a) for a in (35, 145, 215, 325)]          # (radius, angle around the ring)
LANTERNS_EXTRA = [(-2.8, 0, -13.0), (2.8, 0, -13.0)]        # flanking the torii
BANNERS = [  # position, rotation_y (cloth hangs toward +X before rotation)
    ((-9.6, 0, -1.5), 0), ((9.6, 0, -1.5), 180),
    ((-6.8, 0, -10.8), 0), ((6.8, 0, -10.8), 180),
    ((-9.0, 0, 7.5), 0), ((9.0, 0, 7.5), 180),
]


def basis(rot_y_deg, scale=1.0, rot_x_deg=0.0):
    a = math.radians(rot_y_deg)
    c, s = math.cos(a), math.sin(a)
    # Returns the basis COLUMNS (x, y, z axes); rows() converts for the .tscn text.
    x_col = (c * scale, 0.0, -s * scale)
    y_col = (0.0, scale, 0.0)
    z_col = (s * scale, 0.0, c * scale)
    return x_col, y_col, z_col


def rows(x_col, y_col, z_col):
    """Godot's text format lists the basis ROW by row: (x.x, y.x, z.x, x.y, ...)."""
    return [x_col[0], y_col[0], z_col[0], x_col[1], y_col[1], z_col[1], x_col[2], y_col[2], z_col[2]]


def transform(pos, rot_y=0.0, scale=1.0):
    x, y, z = basis(rot_y, scale)
    nums = rows(x, y, z) + list(pos)
    return "Transform3D(" + ", ".join("%.5g" % n for n in nums) + ")"


def look_transform(pos, target):
    """Camera-style transform at pos looking at target (-Z forward)."""
    px, py, pz = pos
    fx, fy, fz = (target[0] - px, target[1] - py, target[2] - pz)
    ln = math.sqrt(fx * fx + fy * fy + fz * fz)
    fx, fy, fz = fx / ln, fy / ln, fz / ln
    zc = (-fx, -fy, -fz)
    # x = up × z
    xc = (1 * zc[2] - 0 * zc[1], 0 * zc[0] - 0 * zc[2], 0 * zc[1] - 1 * zc[0])
    lx = math.sqrt(sum(v * v for v in xc))
    xc = tuple(v / lx for v in xc)
    yc = (zc[1] * xc[2] - zc[2] * xc[1], zc[2] * xc[0] - zc[0] * xc[2], zc[0] * xc[1] - zc[1] * xc[0])
    nums = rows(xc, yc, zc) + list(pos)
    return "Transform3D(" + ", ".join("%.5g" % n for n in nums) + ")"


def main():
    lines = ['[gd_scene format=3]', '']
    ids = {}
    for i, (key, path) in enumerate(MODELS.items()):
        ids[key] = "%d_%s" % (i + 1, key)
        lines.append('[ext_resource type="PackedScene" path="%s" id="%s"]' % (path, ids[key]))
    lines += [
        '[ext_resource type="Script" path="res://scripts/arena/arena_sakura.gd" id="s_arena"]',
        '[ext_resource type="Material" path="res://assets/arena/materials/Floor.tres" id="m_floor"]',
        '[ext_resource type="Script" path="res://scripts/fx/petal_wind.gd" id="s_petals"]',
        '',
        '[sub_resource type="ProceduralSkyMaterial" id="SkyMat"]',
        'sky_top_color = Color(0.3, 0.24, 0.36, 1)',
        'sky_horizon_color = Color(1, 0.6, 0.42, 1)',
        'sky_curve = 0.12',
        'ground_bottom_color = Color(0.09, 0.06, 0.06, 1)',
        'ground_horizon_color = Color(0.6, 0.36, 0.32, 1)',
        'sun_angle_max = 25.0',
        'sun_curve = 0.06',
        '',
        '[sub_resource type="Sky" id="Sky"]',
        'sky_material = SubResource("SkyMat")',
        '',
        '[sub_resource type="Environment" id="Env"]',
        'background_mode = 2',
        'sky = SubResource("Sky")',
        'ambient_light_source = 3',
        'ambient_light_color = Color(0.75, 0.5, 0.55, 1)',
        'ambient_light_sky_contribution = 0.45',
        'ambient_light_energy = 0.42',
        'tonemap_mode = 2',
        'tonemap_exposure = 0.95',
        'glow_enabled = true',
        'glow_intensity = 0.7',
        'glow_bloom = 0.12',
        'glow_hdr_threshold = 0.9',
        'fog_enabled = true',
        'fog_light_color = Color(0.9, 0.58, 0.52, 1)',
        'fog_light_energy = 0.8',
        'fog_sun_scatter = 0.35',
        'fog_density = 0.0032',
        'fog_sky_affect = 0.2',
        'adjustment_enabled = true',
        'adjustment_contrast = 1.06',
        'adjustment_saturation = 1.12',
        '',
        '[sub_resource type="PlaneMesh" id="FloorMesh"]',
        'material = ExtResource("m_floor")',
        'size = Vector2(160, 160)',
        '',
        '[sub_resource type="BoxShape3D" id="FloorShape"]',
        'size = Vector3(160, 1, 160)',
        '',
        '[node name="ArenaSakura" type="Node3D"]',
        'script = ExtResource("s_arena")',
        '',
        '[node name="WorldEnvironment" type="WorldEnvironment" parent="."]',
        'environment = SubResource("Env")',
        '',
        # Sun: low, behind the big tree on the left (light travels toward +X, +Z, down).
        '[node name="Sun" type="DirectionalLight3D" parent="."]',
        'transform = ' + look_transform((-30.0, 9.0, -45.0), (0.0, 0.0, 0.0)),
        'light_color = Color(1, 0.66, 0.4, 1)',
        'light_energy = 1.8',
        'shadow_enabled = true',
        'directional_shadow_mode = 1',
        'directional_shadow_max_distance = 45.0',
        '',
        '[node name="Floor" type="StaticBody3D" parent="."]',
        '',
        '[node name="Mesh" type="MeshInstance3D" parent="Floor"]',
        'mesh = SubResource("FloorMesh")',
        '',
        '[node name="Collision" type="CollisionShape3D" parent="Floor"]',
        'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, -0.5, 0)',
        'shape = SubResource("FloorShape")',
        '',
        '[node name="Props" type="Node3D" parent="."]',
        '',
    ]
    for name, model, pos, rot, scale in PLACEMENTS:
        lines += ['[node name="%s" parent="Props" instance=ExtResource("%s")]' % (name, ids[model]),
                  'transform = ' + transform(pos, rot, scale), '']
    lines += ['[node name="Lanterns" type="Node3D" parent="."]', '']
    k = 0
    for radius, ang in LANTERNS:
        a = math.radians(ang)
        pos = (math.cos(a) * radius, 0.0, math.sin(a) * radius)
        lines += ['[node name="Lantern%d" parent="Lanterns" instance=ExtResource("%s")]' % (k, ids["lantern"]),
                  'transform = ' + transform(pos, -ang), '']
        k += 1
    for pos in LANTERNS_EXTRA:
        lines += ['[node name="Lantern%d" parent="Lanterns" instance=ExtResource("%s")]' % (k, ids["lantern"]),
                  'transform = ' + transform(pos, 0), '']
        k += 1
    lines += ['[node name="Banners" type="Node3D" parent="."]', '']
    for i, (pos, rot) in enumerate(BANNERS):
        lines += ['[node name="Banner%d" parent="Banners" instance=ExtResource("%s")]' % (i, ids["banner"]),
                  'transform = ' + transform(pos, rot), '']
    lines += [
        '[node name="PetalWind" type="Node3D" parent="."]',
        'script = ExtResource("s_petals")',
        '',
        '[node name="SpawnP1" type="Marker3D" parent="."]',
        'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 3)',
        '',
        '[node name="SpawnP2" type="Marker3D" parent="."]',
        'transform = Transform3D(-1, 0, 0, 0, 1, 0, 0, 0, -1, 0, 0, -3)',
        '',
        # Wide establishing shot like concept image 4 (used by menus / intros).
        '[node name="OverviewCamera" type="Camera3D" parent="."]',
        'transform = ' + look_transform((10.0, 7.5, 15.0), (-1.0, 1.0, -4.0)),
        'fov = 55.0',
        '',
    ]
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))
    print("wrote", OUT)


if __name__ == "__main__":
    main()
