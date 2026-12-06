"""
build_character.py - builds Ash's samurai characters in Blender from code:
one shared humanoid skeleton, two bodies (A = masculine, B = feminine), three
robes (kimono top + hakama + obi), five hairstyles, a straw kasa and an oni
mask, all skinned to that skeleton, plus the animation clips (see
anim_clips.py). Exported as ONE file: assets/characters/samurai.glb.

    D:\\blender.exe --background --factory-startup --python tools/blender/build_character.py -- assets/characters [preview_dir]

Conventions
  * Blender: Z up, the character faces +Y (= Godot -Z, "forward"), right = +X.
  * Feet on the ground at Z = 0; head top about 1.80 m.
  * Joint positions are the same for both bodies, so every clip, the arm IK
    and the hit boxes work for every look.
  * 3 materials per character, all recoloured in Godot:
      M_Skin  - skin
      M_Robe  - robe colour x vertex colour (hakama are darker by vertex colour)
      M_Trim  - vertex colours only: hair, eyes, obi, collar, sandals, kasa, mask
  * Extra "sway" bones for Godot's SpringBoneSimulator3D: sleeve.L/R,
    coat.B / coat.F.L / coat.F.R, hair.1-3.
  * Mesh names (Godot shows / hides them by customisation id):
      Body_A, Body_B, Top_<robe>, Hakama_<robe>, Obi_<robe>,
      Hair_<id>, Hat_kasa, Hat_mask
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector, noise
from mathutils.kdtree import KDTree

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from bkit import material, reset  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT_DIR = ARGS[0] if ARGS else "assets/characters"
PREVIEW_DIR = ARGS[1] if len(ARGS) > 1 else ""

# ---------------------------------------------------------------- skeleton
# name: (head, tail, parent, deform-by-distance)
BONES = {
    "hips": ((0, 0, 0.95), (0, 0, 1.06), None, True),
    "spine": ((0, 0, 1.06), (0, 0, 1.22), "hips", True),
    "chest": ((0, 0, 1.22), (0, 0, 1.44), "spine", True),
    "neck": ((0, 0, 1.44), (0, 0.005, 1.55), "chest", True),
    "head": ((0, 0.005, 1.55), (0, 0.005, 1.80), "neck", True),
}
for side, s in (("R", 1), ("L", -1)):
    BONES.update({
        f"shoulder.{side}": ((0.03 * s, 0, 1.42), (0.165 * s, 0, 1.425), "chest", True),
        f"upper_arm.{side}": ((0.165 * s, 0, 1.425), (0.38 * s, 0, 1.18), f"shoulder.{side}", True),
        f"forearm.{side}": ((0.38 * s, 0, 1.18), (0.56 * s, 0, 0.95), f"upper_arm.{side}", True),
        f"hand.{side}": ((0.56 * s, 0, 0.95), (0.615 * s, 0, 0.875), f"forearm.{side}", True),
        f"thigh.{side}": ((0.10 * s, 0, 0.95), (0.11 * s, 0.005, 0.51), "hips", True),
        f"shin.{side}": ((0.11 * s, 0.005, 0.51), (0.11 * s, 0, 0.09), f"thigh.{side}", True),
        f"foot.{side}": ((0.11 * s, 0, 0.09), (0.11 * s, 0.14, 0.02), f"shin.{side}", True),
        # sway helpers
        f"sleeve.{side}": ((0.46 * s, 0, 1.03), (0.42 * s, 0, 0.84), f"forearm.{side}", False),
        f"coat.F.{side}": ((0.10 * s, 0.10, 0.96), (0.13 * s, 0.15, 0.60), "hips", False),
    })
BONES.update({
    "coat.B": ((0, -0.11, 0.96), (0, -0.17, 0.60), "hips", False),
    "hair.1": ((0, -0.10, 1.69), (0, -0.14, 1.57), "head", False),
    "hair.2": ((0, -0.14, 1.57), (0, -0.155, 1.45), "hair.1", False),
    "hair.3": ((0, -0.155, 1.45), (0, -0.16, 1.33), "hair.2", False),
})
MAIN_BONES = [n for n, b in BONES.items() if b[3]]

# ---------------------------------------------------------------- materials

def make_materials():
    return dict(
        skin=material("M_Skin", (0.86, 0.68, 0.55), roughness=0.7),
        robe=material("M_Robe", (0.12, 0.12, 0.14), roughness=0.9),
        trim=material("M_Trim", (1, 1, 1), roughness=0.8),
    )


# ---------------------------------------------------------------- mesh helpers

class Mesh:
    """bmesh collector with per-face material and per-loop vertex colour."""

    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.col = self.bm.loops.layers.color.new("Col")
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.mats = []

    def _mi(self, mat):
        if mat not in self.mats:
            self.mats.append(mat)
        return self.mats.index(mat)

    def paint(self, faces, mat, color, smooth=True):
        mi = self._mi(mat)
        for f in faces:
            f.material_index = mi
            f.smooth = smooth
            for lp in f.loops:
                lp[self.col] = (*color, 1.0)

    def loft(self, rings, mat, color=(1, 1, 1), segments=24, cap_top=False, cap_bottom=False,
             shape=None, color_fn=None):
        """Closed tube through rings [(z, rx, ry, cx, cy)], top to bottom.
        shape(i_ring, theta, point) -> point lets callers bend / jag it.
        color_fn(point) -> rgb per vertex (else `color`)."""
        rows = []
        for i, (z, rx, ry, cx, cy) in enumerate(rings):
            row = []
            for k in range(segments):
                th = k / segments * math.tau
                p = Vector((cx + math.sin(th) * rx, cy + math.cos(th) * ry, z))
                if shape is not None:
                    p = shape(i, th, p)
                row.append(self.bm.verts.new(p))
            rows.append(row)
        faces = []
        for a, b in zip(rows, rows[1:]):
            for k in range(segments):
                k2 = (k + 1) % segments
                faces.append(self.bm.faces.new([a[k], a[k2], b[k2], b[k]]))
        if cap_top:
            faces.append(self.bm.faces.new(list(reversed(rows[0]))))
        if cap_bottom:
            faces.append(self.bm.faces.new(rows[-1]))
        self.paint(faces, mat, color)
        if color_fn is not None:
            for f in faces:
                for lp in f.loops:
                    lp[self.col] = (*color_fn(lp.vert.co), 1.0)
        for i, row in enumerate(rows):   # simple cylindrical UVs
            pass
        return rows

    def tube_along(self, p0, p1, sections, mat, color=(1, 1, 1), segments=12, side=Vector((0, 1, 0))):
        """Tube from p0 to p1; sections = [(t, w, h, down_offset)] in a frame
        where w is along `side` and h along 'down' (perpendicular, pointing to -Z)."""
        p0, p1 = Vector(p0), Vector(p1)
        axis = (p1 - p0).normalized()
        down = axis.cross(side)
        if down.z > 0:
            down = -down
        down.normalize()
        sd = down.cross(axis).normalized()
        rows = []
        for t, w, h, off in sections:
            c = p0.lerp(p1, t) + down * off
            row = [self.bm.verts.new(c + sd * (math.cos(k / segments * math.tau) * w)
                                     + down * (math.sin(k / segments * math.tau) * h))
                   for k in range(segments)]
            rows.append(row)
        faces = []
        for a, b in zip(rows, rows[1:]):
            for k in range(segments):
                k2 = (k + 1) % segments
                faces.append(self.bm.faces.new([a[k], a[k2], b[k2], b[k]]))
        self.paint(faces, mat, color)
        return rows

    def sphere(self, center, radius, mat, color=(1, 1, 1), scale=(1, 1, 1), segs=16, rings=10,
               keep=None, displace=0.0, seed=0):
        m = Matrix.Translation(Vector(center)) @ Matrix.Diagonal((*scale, 1.0))
        res = bmesh.ops.create_uvsphere(self.bm, u_segments=segs, v_segments=rings, radius=radius, matrix=m)
        verts = res["verts"]
        if displace > 0:
            for v in verts:
                n = (v.co - Vector(center)).normalized()
                v.co += n * noise.noise(v.co * 18.0 + Vector((seed, seed * 2, 0))) * displace
        if keep is not None:
            bmesh.ops.delete(self.bm, geom=[v for v in verts if not keep(v.co)], context='VERTS')
            verts = [v for v in verts if v.is_valid]
        faces = set()
        for v in verts:
            faces.update(v.link_faces)
        self.paint(faces, mat, color)

    def cone(self, p0, p1, r0, r1, mat, color=(1, 1, 1), segments=10):
        p0, p1 = Vector(p0), Vector(p1)
        d = p1 - p0
        rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
        m = Matrix.Translation((p0 + p1) * 0.5) @ rot
        res = bmesh.ops.create_cone(self.bm, cap_ends=True, cap_tris=False, segments=segments,
                                    radius1=r0, radius2=r1, depth=d.length, matrix=m)
        faces = set()
        for v in res["verts"]:
            faces.update(v.link_faces)
        self.paint(faces, mat, color)

    def box(self, center, size, mat, color=(1, 1, 1), rot=(0, 0, 0)):
        m = (Matrix.Translation(Vector(center)) @ Matrix.Rotation(rot[2], 4, 'Z')
             @ Matrix.Rotation(rot[1], 4, 'Y') @ Matrix.Rotation(rot[0], 4, 'X')
             @ Matrix.Diagonal((*size, 1.0)))
        res = bmesh.ops.create_cube(self.bm, size=1.0, matrix=m)
        faces = set()
        for v in res["verts"]:
            faces.update(v.link_faces)
        self.paint(faces, mat, color, smooth=False)

    def to_object(self):
        me = bpy.data.meshes.new(self.name)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        self.bm.normal_update()
        self.bm.to_mesh(me)
        self.bm.free()
        for m in self.mats:
            me.materials.append(m)
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        if me.color_attributes:
            me.color_attributes.active_color = me.color_attributes[0]
            me.color_attributes.render_color_index = 0
        return ob


def apply_modifiers(ob):
    bpy.ops.object.select_all(action='DESELECT')
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    for mod in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)


def join(target, others):
    bpy.ops.object.select_all(action='DESELECT')
    for o in others:
        o.select_set(True)
    target.select_set(True)
    bpy.context.view_layer.objects.active = target
    bpy.ops.object.join()
    return target


# ---------------------------------------------------------------- body

SKIN = (1, 1, 1)
DARK = (0.04, 0.035, 0.035)


def build_body(name, mats, feminine):
    """Skin-modifier body (smooth quad mesh) + head, face, hands, sandals."""
    t = 0.88 if feminine else 1.0          # torso width factor
    a = 0.9 if feminine else 1.0           # limb thickness factor
    pts = {   # name: (position, (rx, ry))
        "pelvis": ((0, 0, 0.95), (0.15 * (1.03 if feminine else 1.0), 0.11)),
        "waist": ((0, 0, 1.07), (0.125 * (0.86 if feminine else 1.0), 0.095)),
        "ribs": ((0, 0, 1.22), (0.15 * t, 0.105)),
        "chest": ((0, 0, 1.35), (0.172 * t, 0.115 * (1.04 if feminine else 1.0))),
        "neck0": ((0, 0, 1.46), (0.062 * (0.9 if feminine else 1.0), 0.06)),
        "neck1": ((0, 0.005, 1.56), (0.05 * (0.9 if feminine else 1.0), 0.05)),
    }
    edges = [("pelvis", "waist"), ("waist", "ribs"), ("ribs", "chest"), ("chest", "neck0"), ("neck0", "neck1")]
    sh = 0.155 if feminine else 0.165
    for side, s in (("R", 1), ("L", -1)):
        pts.update({
            f"sh.{side}": ((sh * s, 0, 1.41), (0.062 * a, 0.062 * a)),
            f"el.{side}": ((0.38 * s, 0, 1.18), (0.044 * a, 0.044 * a)),
            f"wr.{side}": ((0.56 * s, 0, 0.95), (0.034 * a, 0.03 * a)),
            f"hd.{side}": ((0.607 * s, 0, 0.885), (0.045 * a, 0.03 * a)),
            f"hp.{side}": ((0.10 * s, 0, 0.92), (0.088 * (0.95 if feminine else 1.0), 0.088)),
            f"kn.{side}": ((0.11 * s, 0.005, 0.51), (0.058 * a, 0.062 * a)),
            f"an.{side}": ((0.11 * s, 0, 0.09), (0.043 * a, 0.043 * a)),
            f"to.{side}": ((0.11 * s, 0.13, 0.035), (0.042 * a, 0.028)),
        })
        edges += [("chest", f"sh.{side}"), (f"sh.{side}", f"el.{side}"), (f"el.{side}", f"wr.{side}"),
                  (f"wr.{side}", f"hd.{side}"), ("pelvis", f"hp.{side}"), (f"hp.{side}", f"kn.{side}"),
                  (f"kn.{side}", f"an.{side}"), (f"an.{side}", f"to.{side}")]
    names = list(pts.keys())
    me = bpy.data.meshes.new(name + "_skin")
    me.from_pydata([pts[n][0] for n in names], [(names.index(x), names.index(y)) for x, y in edges], [])
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    skin = ob.modifiers.new("Skin", 'SKIN')
    skin.use_smooth_shade = True
    sub = ob.modifiers.new("Sub", 'SUBSURF')
    sub.levels = 1
    sub.render_levels = 1
    for i, n in enumerate(names):
        sv = me.skin_vertices[0].data[i]
        sv.radius = pts[n][1]
        sv.use_root = n == "pelvis"
    apply_modifiers(ob)
    ob.data.materials.append(mats["skin"])

    # Head, face, hands' detail and sandals: built separately, joined in.
    m = Mesh(name + "_head")
    hc = Vector((0, 0.012, 1.665))
    m.sphere(hc, 0.104, mats["skin"], SKIN, scale=((0.9 if feminine else 0.93), 1.0, 1.1), segs=20, rings=14)
    m.cone((0, 0.098, 1.665), (0, 0.128, 1.645), 0.016, 0.004, mats["skin"], SKIN, segments=6)   # nose
    for s in (1, -1):
        m.sphere((0.036 * s, 0.110, 1.682), 0.0125, mats["trim"], DARK, scale=(1.3, 0.5, 0.75), segs=8, rings=6)
        brow_y = 0.108
        m.box((0.04 * s, brow_y, 1.705 + (0.004 if feminine else 0.0)), (0.034, 0.008, 0.008 if feminine else 0.012),
              mats["trim"], DARK, rot=(0, (0.12 if feminine else 0.22) * s, 0))
        m.sphere((0.094 * s * (0.96 if feminine else 1.0), 0.0, 1.66), 0.022, mats["skin"], SKIN, scale=(0.4, 0.8, 1.2), segs=8, rings=6)  # ears
        # Zori sandals with a dark strap.
        m.box((0.11 * s, 0.055, 0.008), (0.1, 0.25, 0.016), mats["trim"], (0.32, 0.22, 0.12))
    if feminine:
        m.box((0, 0.098, 1.628), (0.03, 0.006, 0.006), mats["trim"], (0.45, 0.12, 0.12))   # lips
    head = m.to_object()
    join(ob, [head])
    return ob


# ---------------------------------------------------------------- clothes

def build_robe(robe_id, mats, top_hem, torn, sleeve_depth, obi_color, hakama_dark, collar_color,
               gaiters=False):
    """Kimono top (with wide sleeves), hakama trousers and obi belt."""
    rng_seed = hash(robe_id) % 1000
    top = Mesh("Top_" + robe_id)
    rings = [
        (1.505, 0.075, 0.072, 0, 0.0),
        (1.48, 0.13, 0.105, 0, -0.003),
        (1.455, 0.18, 0.125, 0, -0.005),
        (1.42, 0.195, 0.131, 0, 0.0),
        (1.37, 0.198, 0.134, 0, 0.0),
        (1.32, 0.193, 0.133, 0, 0.0),
        (1.24, 0.182, 0.13, 0, 0.0),
        (1.10, 0.165, 0.128, 0, 0.0),
        (0.96, 0.21, 0.165, 0, 0.0),
    ]
    if top_hem < 0.9:
        # Long coat worn OVER the hakama: wider than the trousers all the way down.
        rings += [(0.80, 0.285, 0.225, 0, 0.0), (top_hem, 0.315, 0.255, 0, 0.01)]
    else:
        rings[-1] = (top_hem, 0.19, 0.15, 0, 0.0)
    last = len(rings) - 1

    def jag(i, th, p):
        if i == last and torn:
            n = noise.noise(Vector((math.sin(th) * 3.0, math.cos(th) * 3.0, rng_seed)))
            p.z += abs(n) * 0.09 + (0.05 if (int(th * 7) % 3 == 0) else 0.0)
        return p

    def top_color(p):
        # The collar ring around the neck is the inner-kimono colour.
        return collar_color if p.z > 1.47 else (1, 1, 1)

    top.loft(rings, mats["robe"], (1, 1, 1), segments=28, shape=jag, color_fn=top_color)
    # The front overlap line of the kimono (a slightly raised strip, collar colour at the top).
    for s, side in ((1, "R"), (-1, "L")):
        top.tube_along(
            (0.165 * s, 0, 1.435), (0.53 * s, 0, 1.0),
            [(0.0, 0.075, 0.07, 0.0), (0.45, 0.085, 0.08 + sleeve_depth * 0.35, sleeve_depth * 0.3),
             (1.0, 0.095, 0.09 + sleeve_depth * 0.5, sleeve_depth * 0.5)],
            mats["robe"], (1, 1, 1), segments=14)
    # Crossed collar bands down the chest (left over right, as a kimono is worn).
    for x0, x1, depth in ((0.075, -0.05, 0.004), (-0.075, 0.05, 0.0)):
        z0, z1 = 1.47, 1.13
        mid = Vector(((x0 + x1) / 2, 0.136 + depth, (z0 + z1) / 2))
        length = math.hypot(x1 - x0, z1 - z0)
        top.box(mid, (0.038, 0.006, length), mats["trim"], collar_color, rot=(0, math.atan2(x1 - x0, z0 - z1), 0))
    top_ob = top.to_object()

    hak = Mesh("Hakama_" + robe_id)
    for s in (1, -1):
        leg_rings = [
            (1.06, 0.15, 0.15, 0.04 * s, 0.0),
            (0.92, 0.16, 0.168, 0.06 * s, 0.0),
            (0.60, 0.15, 0.16, 0.11 * s, 0.0),
            (0.26, 0.165, 0.17, 0.13 * s, 0.0),
            (0.10, 0.175, 0.175, 0.135 * s, 0.01),
        ]
        if gaiters:   # travel clothes: trousers wrapped tight below the knee
            leg_rings[3] = (0.40, 0.075, 0.08, 0.115 * s, 0.005)
            leg_rings[4] = (0.10, 0.052, 0.056, 0.11 * s, 0.0)

        def pleats(i, th, p, s=s):
            if i >= 2 and not gaiters:
                c = Vector((0.11 * s if i == 2 else 0.13 * s, p.y * 0, p.z))
                d = (p - Vector((c.x, 0, p.z)))
                p += d * 0.05 * math.sin(th * 10.0)
            return p

        hak.loft(leg_rings, mats["robe"], (hakama_dark,) * 3, segments=24, shape=pleats)
        if gaiters:
            hak.loft([(0.40, 0.078, 0.083, 0.115 * s, 0.005), (0.11, 0.056, 0.06, 0.11 * s, 0.0)],
                     mats["trim"], (0.78, 0.72, 0.6), segments=12)
    hak_ob = hak.to_object()

    obi = Mesh("Obi_" + robe_id)
    obi.loft([(1.125, 0.172, 0.138, 0, 0.0), (0.99, 0.178, 0.145, 0, 0.0)], mats["trim"], obi_color,
             segments=28, cap_top=False)
    obi.box((0, -0.15, 1.06), (0.16, 0.05, 0.08), mats["trim"], obi_color)        # knot at the back
    obi_ob = obi.to_object()
    return [top_ob, hak_ob, obi_ob]


# ---------------------------------------------------------------- hair & hats

HAIR = (0.035, 0.03, 0.03)
HC = Vector((0, 0.012, 1.665))   # head centre


def hairline(p, front=1.712, side=1.645, back=1.575):
    y = p.y - HC.y
    return side + (front - side) * max(0.0, y / 0.1) - (side - back) * max(0.0, -y / 0.1)


def build_hair(hair_id, mats):
    m = Mesh("Hair_" + hair_id)
    if hair_id == "shaved":
        # Only a faint dark stubble ring around the back of the head.
        m.sphere(HC, 0.107, mats["trim"], (0.18, 0.14, 0.12), scale=(0.94, 1.02, 1.11), segs=20, rings=14,
                 keep=lambda c: hairline(c, 1.69, 1.63, 1.585) < c.z < hairline(c, 1.69, 1.63, 1.585) + 0.05)
        return m.to_object()
    big = 0.115 if hair_id == "short_crop" else 0.111
    m.sphere(HC, big, mats["trim"], HAIR, scale=(0.95, 1.03, 1.12), segs=20, rings=14,
             keep=lambda c: c.z > hairline(c), displace=0.006 if hair_id == "short_crop" else 0.002, seed=3)
    if hair_id == "topknot":
        # Chonmage: a small folded knot on top of the head.
        m.sphere((0, -0.01, 1.79), 0.028, mats["trim"], HAIR, scale=(0.8, 1.0, 0.8), segs=10, rings=6)
        m.cone((0, -0.02, 1.795), (0, 0.075, 1.805), 0.018, 0.012, mats["trim"], HAIR, segments=8)
        m.box((0, -0.005, 1.792), (0.04, 0.012, 0.012), mats["trim"], (0.85, 0.85, 0.8))   # paper tie
    elif hair_id == "long_tail":
        m.sphere((0, -0.095, 1.69), 0.03, mats["trim"], HAIR, segs=10, rings=6)
        m.tube_along((0, -0.10, 1.69), (0, -0.16, 1.31),
                     [(0.0, 0.032, 0.032, 0), (0.3, 0.042, 0.03, 0), (0.75, 0.03, 0.022, 0), (1.0, 0.008, 0.008, 0)],
                     mats["trim"], HAIR, segments=10, side=Vector((1, 0, 0)))
        m.box((0, -0.10, 1.685), (0.05, 0.016, 0.03), mats["trim"], (0.6, 0.1, 0.08))       # red tie
    elif hair_id == "high_bun":
        m.sphere((0, -0.05, 1.80), 0.052, mats["trim"], HAIR, scale=(1.0, 0.9, 0.8), segs=12, rings=8)
        for s in (1, -1):   # kanzashi hair sticks
            m.cone((-0.09 * s, -0.06, 1.77), (0.09 * s, -0.04, 1.85), 0.004, 0.003, mats["trim"],
                   (0.75, 0.6, 0.3), segments=5)
        m.sphere((0.07, -0.035, 1.84), 0.012, mats["trim"], (0.8, 0.2, 0.25), segs=8, rings=5)
    return m.to_object()


def build_kasa(mats):
    m = Mesh("Hat_kasa")
    straw = (0.78, 0.65, 0.42)
    rings = [(1.935, 0.012, 0.012, 0, 0.0), (1.90, 0.10, 0.10, 0, 0.0), (1.84, 0.22, 0.22, 0, 0.0),
             (1.775, 0.33, 0.33, 0, 0.0), (1.765, 0.335, 0.335, 0, 0.0)]

    def weave(i, th, p):
        p.z += 0.004 * math.sin(th * 24.0) * (i / 4.0)
        return p

    m.loft(rings, mats["trim"], straw, segments=32, cap_top=True, shape=weave,
           color_fn=lambda c: straw if int((math.atan2(c.x, c.y) + 4) * 9) % 2 else (0.7, 0.57, 0.36))
    m.loft([(1.79, 0.105, 0.105, 0, 0.012), (1.76, 0.105, 0.105, 0, 0.012)], mats["trim"], (0.25, 0.18, 0.1), segments=16)
    return m.to_object()


def build_mask(mats):
    m = Mesh("Hat_mask")
    red = (0.62, 0.07, 0.05)
    m.sphere(HC + Vector((0, 0.016, 0)), 0.113, mats["trim"], red, scale=(0.97, 1.0, 1.1), segs=20, rings=14,
             keep=lambda c: c.y > HC.y + 0.035 and 1.585 < c.z < 1.735)
    for s in (1, -1):
        m.cone((0.045 * s, 0.085, 1.725), (0.075 * s, 0.07, 1.815), 0.016, 0.003, mats["trim"], (0.92, 0.88, 0.75), segments=8)
        m.box((0.04 * s, 0.123, 1.70), (0.05, 0.016, 0.02), mats["trim"], (0.08, 0.02, 0.02), rot=(0, 0.35 * s, 0))
        m.cone((0.025 * s, 0.112, 1.605), (0.03 * s, 0.112, 1.578), 0.007, 0.001, mats["trim"], (0.95, 0.92, 0.85), segments=5)  # fangs
    m.cone((0, 0.11, 1.665), (0, 0.15, 1.645), 0.022, 0.006, mats["trim"], red, segments=6)
    return m.to_object()


# ---------------------------------------------------------------- armature & weights

def build_armature():
    arm_data = bpy.data.armatures.new("SamuraiRig")
    rig = bpy.data.objects.new("SamuraiRig", arm_data)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode='EDIT')
    for name, (h, t, parent, _d) in BONES.items():
        eb = arm_data.edit_bones.new(name)
        eb.head = h
        eb.tail = t
        eb.roll = 0.0
    for name, (h, t, parent, _d) in BONES.items():
        if parent:
            eb = arm_data.edit_bones[name]
            eb.parent = arm_data.edit_bones[parent]
            eb.use_connect = (Vector(arm_data.edit_bones[parent].tail) - Vector(h)).length < 1e-4
    bpy.ops.object.mode_set(mode='OBJECT')
    return rig


def seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
    return (a + ab * t - p).length, t


def distance_weights(p, bones=None, power=7.0, keep=3):
    """Smooth skin weights from the distance to each bone segment."""
    bones = bones or MAIN_BONES
    ws = []
    for n in bones:
        h, t = Vector(BONES[n][0]), Vector(BONES[n][1])
        d, _ = seg_dist(p, h, t)
        ws.append((n, 1.0 / (max(d, 0.004) ** power)))
    ws.sort(key=lambda x: -x[1])
    ws = ws[:keep]
    total = sum(w for _, w in ws)
    return {n: w / total for n, w in ws}


def assign(ob, weight_fn):
    for n in BONES:
        if n not in ob.vertex_groups:
            ob.vertex_groups.new(name=n)
    for v in ob.data.vertices:
        for n, w in weight_fn(Vector(v.co)).items():
            if w > 0.001:
                ob.vertex_groups[n].add([v.index], w, 'REPLACE')


def body_weights(p):
    if p.z > 1.53 and abs(p.x) < 0.14:
        return {"head": 1.0} if p.z > 1.58 else {"head": 0.5, "neck": 0.5}
    return distance_weights(p)


def cloth_weights(p, kind):
    w = distance_weights(p)
    if kind == "top" and p.z < 0.98:
        # Long coat below the hips: follow the hips and sway bones, a little the thighs.
        fall = min(1.0, (0.98 - p.z) / 0.3)
        ang = math.atan2(p.x, p.y)                         # 0 = front, ±pi = back
        sway = {}
        if abs(ang) > math.pi * 0.55:
            sway["coat.B"] = 1.0
        else:
            sway["coat.F.R" if p.x > 0 else "coat.F.L"] = 1.0
        out = {k: v * (1.0 - fall) for k, v in w.items()}
        out["hips"] = out.get("hips", 0.0) + fall * 0.35
        for k, v in sway.items():
            out[k] = out.get(k, 0.0) + fall * 0.65 * v
        return out
    if kind == "top" and abs(p.x) > 0.25 and p.z < 1.25:
        # Hanging sleeve pouch: partly on the sleeve sway bone.
        s = "R" if p.x > 0 else "L"
        lo = Vector(BONES[f"forearm.{s}"][0]).lerp(Vector(BONES[f"forearm.{s}"][1]), 0.5)
        hang = max(0.0, min(1.0, ((lo - p).length - 0.06) / 0.12))
        out = {k: v * (1.0 - hang * 0.7) for k, v in w.items()}
        out[f"sleeve.{s}"] = out.get(f"sleeve.{s}", 0.0) + hang * 0.7
        return out
    return w


def hair_weights(p):
    if p.y < -0.08 and p.z < 1.68:
        # ponytail: down the hair bones
        if p.z > 1.57:
            return {"hair.1": 1.0}
        if p.z > 1.45:
            return {"hair.2": 1.0}
        return {"hair.3": 1.0}
    return {"head": 1.0}


def skin_to(rig, ob, weight_fn):
    assign(ob, weight_fn)
    ob.parent = rig
    mod = ob.modifiers.new("Armature", 'ARMATURE')
    mod.object = rig


# ---------------------------------------------------------------- build all

def build():
    reset()
    bpy.context.scene.render.fps = 30
    mats = make_materials()
    rig = build_armature()
    parts = []
    for name, fem in (("Body_A", False), ("Body_B", True)):
        ob = build_body(name, mats, fem)
        skin_to(rig, ob, body_weights)
        parts.append(ob)
    robes = [
        ("robe_black_torn", dict(top_hem=0.60, torn=True, sleeve_depth=0.14, obi_color=(0.32, 0.05, 0.04),
                                 hakama_dark=0.55, collar_color=(0.85, 0.83, 0.78))),
        ("robe_red_patterned", dict(top_hem=0.56, torn=False, sleeve_depth=0.18, obi_color=(0.75, 0.55, 0.2),
                                    hakama_dark=0.45, collar_color=(0.95, 0.9, 0.82))),
        ("robe_travel", dict(top_hem=0.92, torn=False, sleeve_depth=0.04, obi_color=(0.45, 0.33, 0.2),
                             hakama_dark=0.7, collar_color=(0.6, 0.55, 0.45), gaiters=True)),
    ]
    for rid, kw in robes:
        top, hak, obi = build_robe(rid, mats, **kw)
        skin_to(rig, top, lambda p: cloth_weights(p, "top"))
        skin_to(rig, hak, lambda p: cloth_weights(p, "hakama"))
        skin_to(rig, obi, lambda p: cloth_weights(p, "obi"))
        parts += [top, hak, obi]
    for hid in ("topknot", "long_tail", "short_crop", "high_bun", "shaved"):
        ob = build_hair(hid, mats)
        skin_to(rig, ob, hair_weights)
        parts.append(ob)
    for ob in (build_kasa(mats), build_mask(mats)):
        skin_to(rig, ob, lambda p: {"head": 1.0})
        parts.append(ob)
    # The armoured and fur-collar outfits + headband and face guard (outfits.py).
    import importlib
    import outfits
    importlib.reload(outfits)
    parts += outfits.build_all(sys.modules[__name__], mats, rig)
    return rig, parts


def triangle_report(parts):
    for ob in parts:
        tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        print("TRIS %-24s %6d" % (ob.name, tris))


def preview(rig, parts, path, show, angle=0.6):
    """Workbench render of one combination of parts (for checking shapes)."""
    scene = bpy.context.scene
    if rig.animation_data is None or rig.animation_data.action is None:
        for pb in rig.pose.bones:   # back to the rest pose (an earlier clip may have left a pose)
            pb.location = (0, 0, 0)
            pb.rotation_quaternion = (1, 0, 0, 0)
            pb.rotation_euler = (0, 0, 0)
            pb.scale = (1, 1, 1)
    scene.render.engine = 'BLENDER_WORKBENCH'
    scene.display.shading.light = 'STUDIO'
    scene.display.shading.color_type = 'VERTEX'
    scene.render.resolution_x = 640
    scene.render.resolution_y = 900
    for ob in parts:
        ob.hide_render = ob.name not in show
    cam = bpy.data.objects.get("PreviewCam")
    if cam is None:
        cam = bpy.data.objects.new("PreviewCam", bpy.data.cameras.new("PreviewCam"))
        scene.collection.objects.link(cam)
        scene.camera = cam
    dist = 3.2
    cam.location = (math.sin(angle) * dist, math.cos(angle) * dist, 1.15)
    cam.data.lens = 50
    direction = Vector((0, 0, 1.0)) - cam.location
    cam.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("PREVIEW", path)


def export(rig, parts, path):
    """One .glb: skeleton, every part (Godot shows / hides them) and all clips."""
    cam = bpy.data.objects.get("PreviewCam")
    if cam is not None:
        bpy.data.objects.remove(cam)
    for ob in parts:
        ob.hide_render = False
        ob.hide_set(False)
    rig.animation_data.action = None
    wanted = dict(filepath=path, export_format='GLB', export_apply=False, export_yup=True,
                  export_skins=True, export_animations=True, export_animation_mode='ACTIONS',
                  export_vertex_color='NAME', export_vertex_color_name='Col', export_all_vertex_colors=False,
                  export_force_sampling=True, export_morph=False,
                  export_def_bones=False, export_optimize_animation_size=True)
    known = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    skipped = [k for k in wanted if k not in known]
    bpy.ops.export_scene.gltf(**{k: v for k, v in wanted.items() if k in known})
    print("EXPORTED", path, "(unknown options skipped: %s)" % skipped)


def preview_pose(rig, parts, path, show, clip, frame, angle=0.6):
    act = bpy.data.actions.get(clip)
    rig.animation_data.action = act
    bpy.context.scene.frame_set(frame)
    preview(rig, parts, path, show, angle)
    rig.animation_data.action = None


if __name__ == "__main__":
    import importlib
    import anim_clips
    importlib.reload(anim_clips)
    rig, parts = build()
    triangle_report(parts)
    anim_clips.build_all(rig)
    # Natural motion from Quaternius' free animation pack, if it was downloaded
    # (MANUAL_STEPS E9b). Replaces idle, walk_f, run, hit, hit_heavy, death.
    import retarget_ual
    importlib.reload(retarget_ual)
    if retarget_ual.available():
        UAL_SPEEDS = retarget_ual.retarget_all(rig, anim_clips.ground)
        print("UAL SPEEDS", {k: round(v, 2) for k, v in UAL_SPEEDS.items()})
    else:
        print("UAL pack not found - keeping the code-made clips")
    if PREVIEW_DIR:
        os.makedirs(PREVIEW_DIR, exist_ok=True)
        look = {"Body_A", "Top_robe_black_torn", "Hakama_robe_black_torn", "Obi_robe_black_torn", "Hair_topknot"}
        for clip, frame, ang in (("idle", 10, 0.9), ("run", 3, 1.57), ("run", 10, 1.57), ("run", 17, 1.57),
                                 ("hit", 4, 1.4), ("hit_heavy", 5, 1.4), ("death", 20, 1.2), ("death", 57, 1.0)):
            preview_pose(rig, parts, os.path.join(PREVIEW_DIR, "pose_%s_%d.png" % (clip, frame)), look, clip, frame, ang)
    if PREVIEW_DIR:
        os.makedirs(PREVIEW_DIR, exist_ok=True)
        preview(rig, parts, os.path.join(PREVIEW_DIR, "a_black.png"),
                {"Body_A", "Top_robe_black_torn", "Hakama_robe_black_torn", "Obi_robe_black_torn", "Hair_topknot"})
        preview(rig, parts, os.path.join(PREVIEW_DIR, "b_red.png"),
                {"Body_B", "Top_robe_red_patterned", "Hakama_robe_red_patterned", "Obi_robe_red_patterned",
                 "Hair_long_tail", "Hat_kasa"}, angle=-0.9)
        preview(rig, parts, os.path.join(PREVIEW_DIR, "a_travel.png"),
                {"Body_A", "Top_robe_travel", "Hakama_robe_travel", "Obi_robe_travel", "Hair_short_crop", "Hat_mask"},
                angle=0.25)
        preview(rig, parts, os.path.join(PREVIEW_DIR, "b_bare.png"), {"Body_B", "Hair_high_bun"}, angle=0.4)
        armor = {"Body_A", "Top_robe_ronin_armor", "Hakama_robe_ronin_armor", "Obi_robe_ronin_armor",
                 "Hair_topknot", "Hat_headband"}
        fur = {"Body_B", "Top_robe_wanderer_fur", "Hakama_robe_wanderer_fur", "Obi_robe_wanderer_fur",
               "Hair_long_tail", "Hat_menpo"}
        for tag, look in (("armor", armor), ("fur", fur)):
            for k, ang in enumerate((0.5, 2.0, 3.6)):
                preview(rig, parts, os.path.join(PREVIEW_DIR, "%s_%d.png" % (tag, k)), look, angle=ang)
    os.makedirs(OUT_DIR, exist_ok=True)
    export(rig, parts, os.path.abspath(os.path.join(OUT_DIR, "samurai.glb")))
    # A normal Blender file too, for opening and tweaking by hand (not used by the game).
    blend = os.path.abspath(os.path.join(OUT_DIR, "source", "samurai.blend"))
    os.makedirs(os.path.dirname(blend), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=blend)
    print("SAVED", blend)
