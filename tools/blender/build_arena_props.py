"""
build_arena_props.py - builds the sakura arena's PLACEHOLDER 3D models in
Blender from code, matching the concept art (docs/concept/arena_concept.webp),
and exports each as a .glb into assets/arena/models/.

Run (no Blender window opens):
    D:\\blender.exe --background --factory-startup --python tools/blender/build_arena_props.py -- assets/arena/models

Models: sakura_tree_big, sakura_tree_small_a/b, pagoda, torii, stone_lantern,
banner, railing_ring, rock_hill, cliff_waterfall, rocks, mountains.
Mobile-friendly. Real art can replace any of them later.
Only the trees:  ... build_arena_props.py -- assets/arena/models trees
Only the landscape (mountains, terrain, rocks, hill): ... -- assets/arena/models env
"""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import bkit  # noqa: E402
from bkit import Builder, Vector, material, reset, export_glb, rng, jitter, TAU  # noqa: E402

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "assets/arena/models"
os.makedirs(OUT, exist_ok=True)


def out(name):
    return os.path.abspath(os.path.join(OUT, name + ".glb"))


# ---------------------------------------------------------------- materials
# (preview colours; Godot replaces every "M_" material with its own)
def mats():
    return dict(
        bark=material("M_Bark", (0.09, 0.06, 0.05)),
        blossom=material("M_Blossom", (1.0, 0.72, 0.8)),
        clump=material("M_BlossomClump", (1.0, 0.62, 0.72)),
        stone=material("M_Stone", (0.42, 0.40, 0.38)),
        rock=material("M_Rock", (0.24, 0.21, 0.2)),
        wood=material("M_Wood", (0.24, 0.14, 0.08)),
        wood_dark=material("M_WoodDark", (0.11, 0.07, 0.05)),
        red=material("M_LacquerRed", (0.55, 0.07, 0.05)),
        roof=material("M_Roof", (0.07, 0.065, 0.07)),
        gold=material("M_Gold", (0.62, 0.46, 0.22), metallic=0.8, roughness=0.4),
        black=material("M_Black", (0.04, 0.035, 0.035)),
        glow=material("M_LanternGlow", (1.0, 0.6, 0.25), emission=(1.0, 0.55, 0.2)),
        banner=material("M_Banner", (0.6, 0.06, 0.05)),
        water=material("M_Water", (0.2, 0.25, 0.28), roughness=0.1),
        fall=material("M_Waterfall", (0.9, 0.95, 1.0)),
        mountain=material("M_Mountain", (0.32, 0.25, 0.3)),
    )


# ---------------------------------------------------------------- sakura tree

def sakura_tree(name, seed, scale=1.0, depth_max=4, cards_per_tip=(6, 9), card_size=(1.2, 2.1),
                lean=(0.28, 0.0)):
    """Gnarled trunk, wide umbrella of branches, blossom-card clusters at the tips."""
    reset()
    m = mats()
    b = Builder(name)
    r = rng(seed)
    tips = []

    # Roots spreading over the ground.
    for i in range(6):
        a = i / 6 * TAU + r.uniform(-0.3, 0.3)
        end = Vector((math.cos(a) * 1.9, math.sin(a) * 1.9, -0.15)) * scale
        b.tube(Vector((0, 0, 0.7)) * scale, end, 0.5 * scale, 0.1 * scale, m["bark"], segments=7)

    def grow(p, d, length, radius, depth):
        cur = Vector(p)
        direction = Vector(d).normalized()
        segs = 3
        for s in range(segs):
            # Gnarl a little, and droop more the thinner the branch gets.
            direction = (direction + jitter(r, 0.22) + Vector((0, 0, -0.07 * depth))).normalized()
            nxt = cur + direction * (length / segs)
            r0 = radius * (1.0 - s / segs * 0.35)
            r1 = radius * (1.0 - (s + 1) / segs * 0.35)
            b.tube(cur, nxt, r0, r1, m["bark"], segments=8 if radius > 0.15 * scale else 5)
            if depth >= 2 and r.random() < 0.45:
                tips.append(nxt.copy())
            cur = nxt
        if depth >= depth_max:
            tips.append(cur.copy())
            return
        n = r.choice([2, 3, 3])
        base = r.uniform(0, TAU)
        for k in range(n):
            ang = base + k / n * TAU + r.uniform(-0.45, 0.45)
            horiz = Vector((math.cos(ang), math.sin(ang), 0.0))
            nd = (direction * 0.5 + horiz * 0.85 + Vector((0, 0, 0.35 - 0.12 * depth))).normalized()
            grow(cur, nd, length * r.uniform(0.62, 0.8), radius * 0.6, depth + 1)

    grow((0, 0, 0), (lean[0], lean[1], 1.0), 5.2 * scale, 0.78 * scale, 0)

    # Blossom clouds: crossed cards around every tip, pinker and lighter on top.
    for t in tips:
        for _ in range(r.randint(*cards_per_tip)):
            c = t + jitter(r, 0.9 * scale) + Vector((0, 0, 0.35 * scale))
            size = r.uniform(*card_size) * scale
            n = (jitter(r, 1.0) + Vector((0, 0, 0.7))).normalized()
            side = n.cross(Vector((0.3, 0.7, 0.2))).normalized()
            up = n.cross(side).normalized()
            shade = r.uniform(0.78, 1.0)
            col = (1.0 * shade, r.uniform(0.66, 0.86) * shade, r.uniform(0.76, 0.9) * shade)
            # Each card samples one half of the texture atlas (2 cluster variants).
            u0 = 0.0 if r.random() < 0.5 else 0.5
            b.quad(c, side * size * 0.5, up * size * 0.5, m["blossom"], color=col, uv_rect=(u0, 0, u0 + 0.5, 1))
    b.to_object()
    export_glb(out(name))
    return len(tips)


def sakura_tree_v2(name, seed, scale=1.0, lean=(0.15, 0.0), limbs=7, limb_length=5.5, trunk_height=1.9,
                   trunk_radius=0.75, max_depth=2, lite=False):
    """Stylized tree (tools/blender/sakura_tree.py): twisted trunk, spreading
    limbs, soft rounded blossom clumps with petal fringes."""
    import importlib
    import sakura_tree
    importlib.reload(sakura_tree)
    reset()
    b = Builder(name)
    clumps, sphere = sakura_tree.build(b, mats(), rng(seed), scale=scale, lean=lean, limbs=limbs,
                                       limb_length=limb_length, trunk_height=trunk_height,
                                       trunk_radius=trunk_radius, max_depth=max_depth, lite=lite)
    ob = b.to_object()
    sakura_tree.apply_clump_normals(ob, sphere)
    tris = sum(len(f.vertices) - 2 for f in ob.data.polygons)
    print("TREE %-22s clumps %3d  triangles %6d" % (name, clumps, tris))
    export_glb(out(name))


# ---------------------------------------------------------------- pagoda

def pagoda():
    reset()
    m = mats()
    b = Builder("Pagoda")
    b.box((0, 0, 0.6), (9.5, 9.5, 1.2), m["stone"])
    b.box((0, -5.6, 0.3), (3.2, 2.0, 0.6), m["stone"])        # front step
    z = 1.2
    widths = [6.6, 5.8, 5.1, 4.5, 4.0]
    heights = [3.3, 2.5, 2.3, 2.1, 2.0]
    for w, h in zip(widths, heights):
        b.box((0, 0, z + h / 2), (w, w, h), m["wood_dark"])
        for sx in (-1, 1):
            for sy in (-1, 1):
                b.box((sx * (w / 2 - 0.12), sy * (w / 2 - 0.12), z + h / 2), (0.32, 0.32, h), m["red"])
        b.box((0, 0, z + h - 0.18), (w + 0.12, w + 0.12, 0.34), m["red"])          # beam
        b.box((0, 0, z + 0.25), (w + 0.5, w + 0.5, 0.12), m["wood_dark"])          # balcony
        for k in range(4):                                                          # glowing windows
            a = k * math.pi / 2
            b.box((math.cos(a) * (w / 2 + 0.01), math.sin(a) * (w / 2 + 0.01), z + h * 0.55),
                  (0.9, 0.9, h * 0.32), m["glow"], rot=(0, 0, a))
        z += h
        # Curved, flared roof from two stacked frustums + upturned corners.
        half_diag = w * 0.5 * math.sqrt(2.0)
        rw = half_diag + 1.9
        b.cone((0, 0, z + 0.14), rw, rw * 0.86, 0.28, m["roof"], segments=4, rot_z=math.pi / 4)
        b.cone((0, 0, z + 0.58), rw * 0.86, half_diag * 0.75, 0.6, m["roof"], segments=4, rot_z=math.pi / 4)
        for k in range(4):
            a = math.pi / 4 + k * math.pi / 2
            base = Vector((math.cos(a), math.sin(a), 0.0)) * (rw * 0.92) + Vector((0, 0, z + 0.12))
            tip = base + Vector((math.cos(a) * 0.7, math.sin(a) * 0.7, 0.6))
            b.tube(base, tip, 0.14, 0.03, m["roof"], segments=5)
        z += 0.88
    # Sorin spire with rings.
    b.tube((0, 0, z), (0, 0, z + 5.0), 0.13, 0.07, m["gold"], segments=10)
    for k in range(8):
        b.cone((0, 0, z + 0.9 + k * 0.45), 0.38, 0.38, 0.07, m["gold"], segments=12)
    b.sphere((0, 0, z + 5.25), 0.22, m["gold"], subdiv=1)
    b.to_object()
    export_glb(out("pagoda"))


# ---------------------------------------------------------------- torii

def torii():
    reset()
    m = mats()
    b = Builder("Torii")
    for sx in (-1, 1):
        b.tube((sx * 2.45, 0, 0), (sx * 2.3, 0, 5.7), 0.33, 0.27, m["red"], segments=14)
        b.cone((sx * 2.45, 0, 0.22), 0.42, 0.38, 0.44, m["black"], segments=14)
    b.box((0, 0, 4.45), (6.7, 0.32, 0.46), m["red"])            # nuki
    b.box((0, 0, 5.0), (0.36, 0.26, 0.8), m["red"])             # gakuzuka
    b.box((0, 0, 5.62), (7.0, 0.46, 0.46), m["red"])            # shimaki
    # Kasagi: the black top beam curving up at both ends.
    for i in range(-5, 6):
        x = i * 0.82
        z = 6.05 + (abs(x) / 4.4) ** 2 * 0.5
        slope = 2.0 * 0.5 * x / (4.4 * 4.4)
        b.box((x, 0, z), (0.9, 0.62, 0.34), m["black"], rot=(0, -math.atan(slope), 0))
    b.to_object()
    export_glb(out("torii"))


# ---------------------------------------------------------------- stone lantern (toro)

def stone_lantern():
    reset()
    m = mats()
    b = Builder("StoneLantern")
    b.cone((0, 0, 0.15), 0.48, 0.44, 0.3, m["stone"], segments=6)
    b.tube((0, 0, 0.3), (0, 0, 1.0), 0.14, 0.12, m["stone"], segments=8)
    b.cone((0, 0, 1.08), 0.26, 0.44, 0.16, m["stone"], segments=6)
    b.box((0, 0, 1.42), (0.5, 0.5, 0.5), m["stone"])
    b.box((0, 0, 1.42), (0.53, 0.32, 0.3), m["glow"])
    b.box((0, 0, 1.42), (0.32, 0.53, 0.3), m["glow"])
    b.cone((0, 0, 1.8), 0.66, 0.12, 0.34, m["stone"], segments=6)
    b.sphere((0, 0, 2.03), 0.12, m["stone"], subdiv=1)
    b.to_object()
    export_glb(out("stone_lantern"))


# ---------------------------------------------------------------- banner

def banner():
    """Pole + crossbar + a subdivided cloth sheet (Godot sways it in a shader).
    The cloth hangs along +X from the top; its UV.y = 0 at the top edge."""
    reset()
    m = mats()
    b = Builder("Banner")
    b.tube((0, 0, 0), (0, 0, 7.4), 0.075, 0.06, m["wood_dark"], segments=8)
    b.cone((0, 0, 7.52), 0.11, 0.0, 0.26, m["gold"], segments=8)
    b.tube((-0.05, 0, 7.05), (1.35, 0, 7.05), 0.04, 0.04, m["wood_dark"], segments=6)
    sheet = Builder("BannerCloth")
    sheet.grid((0.08, 0, 7.0), (1.2, 0, 0), (0, 0, -4.4), 4, 16, m["banner"])
    b.to_object()
    sheet.to_object()
    export_glb(out("banner"))


# ---------------------------------------------------------------- railing + ring curb

def railing_ring(radius=7.9, gap_center_deg=90.0, gap_deg=22.0):
    """Low wooden railing around the dueling ring, open at the back (toward the
    torii; Blender +Y = Godot -Z). Plus the stone curb at the ring's edge."""
    reset()
    m = mats()
    b = Builder("RailingRing")
    step = 10.0
    angles = []
    a = 0.0
    while a < 360.0 - 1e-3:
        if abs(((a - gap_center_deg + 180) % 360) - 180) > gap_deg / 2:
            angles.append(a)
        a += step
    pts = [Vector((math.cos(math.radians(d)) * radius, math.sin(math.radians(d)) * radius, 0)) for d in angles]
    for d, p in zip(angles, pts):
        b.box((p.x, p.y, 0.52), (0.17, 0.17, 1.04), m["wood"], rot=(0, 0, math.radians(d)))
        b.cone((p.x, p.y, 1.1), 0.13, 0.04, 0.14, m["wood_dark"], segments=4, rot_z=math.radians(d) + math.pi / 4)
    for i in range(len(angles)):
        a0, a1 = angles[i], angles[(i + 1) % len(angles)]
        if (a1 - a0) % 360 > step + 0.1:
            continue  # the gap
        p0, p1 = pts[i], pts[(i + 1) % len(pts)]
        mid = (p0 + p1) * 0.5
        chord = (p1 - p0).length
        ang = math.atan2(p1.y - p0.y, p1.x - p0.x)
        b.box((mid.x, mid.y, 0.95), (chord + 0.05, 0.12, 0.11), m["wood"], rot=(0, 0, ang))
        b.box((mid.x, mid.y, 0.5), (chord, 0.07, 0.07), m["wood_dark"], rot=(0, 0, ang))
    # Stone curb blocks at the edge of the ring.
    n = 72
    for i in range(n):
        ang = i / n * TAU
        rr = 7.15
        p = Vector((math.cos(ang) * rr, math.sin(ang) * rr, 0.06))
        b.box(p, (0.62, 0.42, 0.16), m["stone"], rot=(0, 0, ang + math.pi / 2), color=(0.9 + 0.1 * math.sin(i * 7.1),) * 3)
    b.to_object()
    export_glb(out("railing_ring"))


# ---------------------------------------------------------------- terrain pieces

def rock_hill():
    """Rocky hill with a flat top for the pagoda (top at z ~ 5.5)."""
    reset()
    m = mats()
    b = Builder("RockHill")
    b.sphere((0, 0, -1.0), 1.0, m["rock"], subdiv=4, scale=(17, 14, 8), displace=1.8, seed=3)
    for v in b.bm.verts:
        if v.co.z > 5.5:
            v.co.z = 5.5 + (v.co.z - 5.5) * 0.08
    # A few boulders at the foot of the hill.
    r = rng(5)
    for i in range(7):
        a = r.uniform(0, TAU)
        p = Vector((math.cos(a) * 15.5, math.sin(a) * 12.5, 0.4))
        b.sphere(p, r.uniform(1.0, 2.0), m["rock"], subdiv=2, displace=0.5, seed=i + 10)
    b.to_object()
    export_glb(out("rock_hill"))


def cliff_waterfall():
    """Far cliff with a waterfall sheet and a small pool, facing the camera (-Y)."""
    reset()
    m = mats()
    b = Builder("Cliff")
    b.sphere((0, 0, 5.0), 1.0, m["rock"], subdiv=4, scale=(22, 7, 12), displace=2.4, seed=7)
    b.sphere((-14, -2, 2.0), 1.0, m["rock"], subdiv=3, scale=(9, 6, 7), displace=1.5, seed=8)
    b.sphere((13, -1, 2.5), 1.0, m["rock"], subdiv=3, scale=(10, 6, 8), displace=1.5, seed=9)
    b.cone((0, -9.0, 0.05), 4.6, 4.4, 0.12, m["water"], segments=20)
    fall = Builder("Waterfall")
    fall.quad((0, -7.3, 7.2), (1.5, 0, 0), (0, 0.6, 7.0), m["fall"])
    b.to_object()
    fall.to_object()
    export_glb(out("cliff_waterfall"))


def rocks():
    reset()
    m = mats()
    for i, (x, s) in enumerate([(-3, 0.8), (0, 0.5), (3, 1.1)]):
        b = Builder("Rock_%d" % i)
        b.sphere((x, 0, s * 0.3), s, m["rock"], subdiv=2, scale=(1.2, 1.0, 0.7), displace=s * 0.35, seed=20 + i)
        b.to_object()
    export_glb(out("rocks"))


def mountains():
    """Distant hazy mountains all around (very low poly)."""
    reset()
    m = mats()
    b = Builder("Mountains")
    r = rng(42)
    n = 16
    for i in range(n):
        a = i / n * TAU + r.uniform(-0.1, 0.1)
        dist = r.uniform(120, 160)
        p = Vector((math.cos(a) * dist, math.sin(a) * dist, -2))
        b.cone((p.x, p.y, r.uniform(10, 18)), r.uniform(30, 48), r.uniform(1, 6), r.uniform(26, 44),
               m["mountain"], segments=7, rot_z=r.uniform(0, TAU))
    b.to_object()
    export_glb(out("mountains"))


# ---------------------------------------------------------------- landscape v2
# (tools/blender/env_props.py: layered mountain ranges, rolling terrain,
# weathered boulders, terraced pagoda hill — the stylized look of the trees)

def _env():
    import importlib
    import env_props
    importlib.reload(env_props)
    return env_props


def mountains_v2():
    reset()
    b = Builder("Mountains")
    _env().mountain_ranges(b, mats()["mountain"])
    b.to_object()
    export_glb(out("mountains"))


def terrain_v2():
    reset()
    m = mats()
    m["terrain"] = material("M_Terrain", (0.4, 0.4, 0.25))
    b = Builder("Terrain")
    _env().terrain(b, m["terrain"])
    b.to_object()
    export_glb(out("terrain"))


def rocks_v2():
    reset()
    m = mats()
    env = _env()
    for i in range(3):
        b = Builder("Rocks_%d" % i)
        env.rock_cluster(b, m["rock"], 20 + i * 5, rng(20 + i))
        ob = b.to_object()
        ob.location.x = (i - 1) * 3.0
    export_glb(out("rocks"))


def rock_hill_v2():
    reset()
    m = mats()
    b = Builder("RockHill")
    _env().hill(b, m["rock"], rng(5))
    b.to_object()
    export_glb(out("rock_hill"))


# ---------------------------------------------------------------- main

if __name__ == "__main__":
    # (The first, chunkier tree is still in sakura_tree() above for reference.)
    sakura_tree_v2("sakura_tree_big", seed=7, scale=1.3, limbs=8, lean=(0.25, 0.05))
    sakura_tree_v2("sakura_tree_small_a", seed=13, scale=0.85, limbs=6, lean=(0.1, 0.15))
    sakura_tree_v2("sakura_tree_small_b", seed=21, scale=0.95, limbs=7, lean=(-0.15, 0.05))
    # (The distant tree line uses pictures of these trees: tools/bake_tree_impostors.gd.)
    if "trees" in sys.argv:
        print("ALL_DONE")
        sys.exit(0)
    if "env" in sys.argv:   # only the landscape: mountains, terrain, rocks, hill
        mountains_v2()
        terrain_v2()
        rocks_v2()
        rock_hill_v2()
        print("ALL_DONE")
        sys.exit(0)
    pagoda()
    torii()
    stone_lantern()
    banner()
    railing_ring()
    rock_hill()
    cliff_waterfall()
    rocks()
    mountains()
    print("ALL_DONE")
