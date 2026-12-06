"""
outfits.py - two extra outfits and two extra headwear pieces for Ash's
samurai, added to samurai.glb by build_character.py. Original designs, made
after the developer's mood board (wandering samurai in layered armour; a
fur-collared traveller with a long sash). Same skeleton, same 3 materials.

  robe_ronin_armor   "Wanderer's armour": dark inner kimono, sleeveless vest
                     (M_Robe = player colour), lacquered lamellar shoulder
                     guards (sode), forearm guards, a chest plate, armoured
                     skirt panels, shin guards, a rope across the chest and
                     rope wraps at the waist and shins.
  robe_wanderer_fur  "Fur-collar kimono": patterned kimono top (M_Robe), a
                     grey fur mantle, a dark half-cape at the back-left, wide
                     hakama with a pale hem band, a cream obi with a long sash
                     (abstract brush marks) and a gourd on the hip.
  Hat_headband       cloth headband with a steel forehead plate and two
                     tails that sway (hair bones).
  Hat_menpo          lacquered lower-face guard with a throat guard.

Mesh names follow the build_character.py rules (Top_/Hakama_/Obi_<robe>,
Hat_<id>), so Godot shows them by customisation id without new code.
Every piece is weighted with its own rule (armour plates are rigid on their
bone, skirt panels and capes ride the sway bones), then the pieces of one
part are joined.
"""
import math

from mathutils import Vector, noise

# ---------------------------------------------------------------- palette (vertex colours on M_Trim)
# These are sRGB values: Godot shows them a little darker than they read
# here, so dark cloth stays above ~0.1 and anything meant to be seen above ~0.4.
LACQUER = (0.055, 0.052, 0.06)
LACQUER_HI = (0.11, 0.105, 0.115)
LACE = (0.55, 0.2, 0.1)            # rust-red silk lacing
BRASS = (0.68, 0.52, 0.24)
STEEL = (0.56, 0.58, 0.62)
INNER = (0.07, 0.07, 0.08)         # dark inner kimono
SCARF = (0.045, 0.045, 0.05)
ROPE_A = (0.60, 0.48, 0.30)
ROPE_B = (0.44, 0.33, 0.19)
LEATHER = (0.30, 0.19, 0.11)
HAKAMA_ARMOR = (0.09, 0.085, 0.085)
FUR_DARK = (0.44, 0.42, 0.40)
FUR_LIGHT = (0.70, 0.67, 0.62)
CAPE = (0.1, 0.1, 0.11)
NAVY = (0.13, 0.15, 0.24)
HEM_BAND = (0.55, 0.56, 0.60)
CREAM = (0.88, 0.85, 0.78)
INK = (0.08, 0.07, 0.07)
GOURD = (0.70, 0.50, 0.24)
HEADBAND = (0.42, 0.07, 0.05)
MENPO = (0.30, 0.09, 0.06)         # dark red lacquer face guard

# The plain kimono top of build_character.build_robe: (z, rx, ry). Other
# layers are sized from it so nothing pokes through.
KIMONO = [(1.505, 0.075, 0.072), (1.48, 0.13, 0.105), (1.455, 0.18, 0.125), (1.42, 0.195, 0.131),
          (1.37, 0.198, 0.134), (1.32, 0.193, 0.133), (1.24, 0.182, 0.13), (1.10, 0.165, 0.128),
          (0.96, 0.19, 0.15)]

TORSO_BONES = ["hips", "spine", "chest", "neck", "shoulder.R", "shoulder.L"]
TORSO = dict(origin=(0, 0, 0), axis=(0, 0, -1), ref=(0, 1, 0))   # t = -z, angle 0 = front, +x = right


def interp(table, z):
    """(rx, ry) of a (z, rx, ry) table at height z (clamped)."""
    if z >= table[0][0]:
        return table[0][1], table[0][2]
    for (z0, a0, b0), (z1, a1, b1) in zip(table, table[1:]):
        if z0 >= z >= z1:
            f = (z0 - z) / (z0 - z1)
            return a0 + (a1 - a0) * f, b0 + (b1 - b0) * f
    return table[-1][1], table[-1][2]


def zr(z, rx, ry, color=None):
    """A torso ring (t = -z)."""
    return (-z, rx, ry, color)


# ---------------------------------------------------------------- geometry helpers

def _paint(m, faces, mat, vcol, smooth=True):
    mi = m._mi(mat)
    for f in faces:
        f.material_index = mi
        f.smooth = smooth
        for lp in f.loops:
            lp[m.col] = (*vcol[lp.vert], 1.0)


def shell(m, rings, th0, th1, cols, mat, origin=(0, 0, 0), axis=(0, 0, -1), ref=(0, 1, 0),
          color=(1, 1, 1), thick=0.0, color_fn=None, shape=None, closed=False, wrap=False):
    """A curved sheet (part of an elliptic tube) around an axis.
    rings = [(t, rx, ry, colour-or-None)] along the axis; angle 0 = `ref`.
    thick > 0 gives it a real thickness (inner surface + edges).
    wrap=True (with closed=True) also joins the last ring to the first: a
    closed ring-shaped body (like a rolled fur collar), always lit outside.
    color_fn(u, i, p, ring_colour) -> rgb; shape(i, th, p) -> p."""
    origin, axis = Vector(origin), Vector(axis).normalized()
    ref = Vector(ref)
    ref = (ref - axis * ref.dot(axis)).normalized()
    side = axis.cross(ref)
    ncol = cols if closed else cols + 1
    vcol = {}
    layers = []
    for inner in ((False, True) if thick > 0 else (False,)):
        rows = []
        for i, ring in enumerate(rings):
            t, rx, ry = ring[:3]
            rc = ring[3] if len(ring) > 3 and ring[3] is not None else color
            row = []
            for k in range(ncol):
                th = th0 + (th1 - th0) * k / cols
                d = thick if inner else 0.0
                p = origin + axis * t + side * (math.sin(th) * (rx - d)) + ref * (math.cos(th) * (ry - d))
                if shape is not None:
                    p = shape(i, th, p)
                v = m.bm.verts.new(p)
                vcol[v] = color_fn(k / cols, i, p, rc) if color_fn else rc
                row.append(v)
            rows.append(row)
        layers.append(rows)
    faces = []
    nk = ncol if closed else cols

    def quad(a, b, c, d):
        faces.append(m.bm.faces.new([a, b, c, d]))

    out = layers[0]
    for a, b in zip(out, out[1:] + ([out[0]] if wrap else [])):
        for k in range(nk):
            k2 = (k + 1) % ncol
            quad(a[k], a[k2], b[k2], b[k])
    if thick > 0:
        inn = layers[1]
        for a, b in zip(inn, inn[1:]):
            for k in range(nk):
                k2 = (k + 1) % ncol
                quad(b[k], b[k2], a[k2], a[k])
        for r in (0, len(rings) - 1):          # top and bottom edges
            for k in range(nk):
                k2 = (k + 1) % ncol
                quad(out[r][k2], out[r][k], inn[r][k], inn[r][k2])
        if not closed:                          # the two side edges
            for k in (0, cols):
                for i in range(len(rings) - 1):
                    quad(out[i][k], out[i + 1][k], inn[i + 1][k], inn[i][k])
        for la, lb in zip(out, inn):            # inner surface takes the outer colour
            for va, vb in zip(la, lb):
                vcol[vb] = vcol[va]
    _paint(m, faces, mat, vcol)
    return faces


def lamellar(t0, t1, bands, prof, step, base=LACQUER, lace=LACE, edge=None):
    """Rings for overlapping armour rows (each row sticks out at its bottom).
    prof(f) -> (rx, ry) for f in 0..1 down the piece."""
    rings = []
    for b in range(bands):
        fa, fb = b / bands, (b + 1) / bands
        ta, tb = t0 + (t1 - t0) * fa, t0 + (t1 - t0) * fb
        rx, ry = prof(fa)
        rx2, ry2 = prof(fb)
        rings.append((ta, rx, ry, lace))
        rings.append((ta + (tb - ta) * 0.22, rx + step * 0.25, ry + step * 0.25, base))
        last = edge if (edge is not None and b == bands - 1) else LACQUER_HI
        rings.append((tb - (tb - ta) * 0.04, rx2 + step, ry2 + step, last))
    return rings


def rope(m, pts, r, mat, closed=False, segs=8, c1=ROPE_A, c2=ROPE_B):
    """Twisted rope (diagonal stripes) along a list of points."""
    pts = [Vector(p) for p in pts]
    n = len(pts)
    tans = []
    for i in range(n):
        a = pts[(i - 1) % n] if (closed or i > 0) else pts[i]
        b = pts[(i + 1) % n] if (closed or i < n - 1) else pts[i]
        tans.append((b - a).normalized())
    up = Vector((0, 0, 1)) if abs(tans[0].z) < 0.9 else Vector((1, 0, 0))
    nrm = (up - tans[0] * up.dot(tans[0])).normalized()
    vcol = {}
    rows = []
    for i, (p, t) in enumerate(zip(pts, tans)):
        nrm = (nrm - t * nrm.dot(t)).normalized()
        bn = t.cross(nrm)
        row = []
        for k in range(segs):
            a = k / segs * math.tau
            v = m.bm.verts.new(p + (nrm * math.cos(a) + bn * math.sin(a)) * r)
            vcol[v] = c1 if (k + i) % 4 < 2 else c2
            row.append(v)
        rows.append(row)
    faces = []
    pairs = list(zip(rows, rows[1:])) + ([(rows[-1], rows[0])] if closed else [])
    for a, b in pairs:
        for k in range(segs):
            k2 = (k + 1) % segs
            faces.append(m.bm.faces.new([a[k], a[k2], b[k2], b[k]]))
    if not closed:
        faces.append(m.bm.faces.new(list(reversed(rows[0]))))
        faces.append(m.bm.faces.new(rows[-1]))
    _paint(m, faces, mat, vcol)


def wrap_out(pts, prof, margin):
    """Pushes points out so they lie just outside the elliptic body profile
    prof(z) -> (rx, ry) (keeps ropes on top of the clothes)."""
    out = []
    for p in pts:
        p = Vector(p)
        rx, ry = prof(p.z)
        e = math.sqrt((p.x / (rx + margin)) ** 2 + (p.y / (ry + margin)) ** 2)
        if 1e-6 < e < 1.0:
            p.x /= e
            p.y /= e
        out.append(p)
    return out


def ribbon(m, pts, widths, mat, color_fn, thick=0.004, side=Vector((1, 0, 0))):
    """A flat cloth strip through pts (width along `side`), with thickness."""
    pts = [Vector(p) for p in pts]
    vcol = {}
    rows = []
    for i, p in enumerate(pts):
        a = pts[max(i - 1, 0)]
        b = pts[min(i + 1, len(pts) - 1)]
        t = (b - a).normalized()
        s = (side - t * side.dot(t)).normalized()
        nrm = t.cross(s)
        w = widths[i] if isinstance(widths, (list, tuple)) else widths
        row = []
        for sx, sn in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            q = p + s * (w * 0.5 * sx) + nrm * (thick * 0.5 * sn)
            v = m.bm.verts.new(q)
            vcol[v] = color_fn(i / (len(pts) - 1), (sx + 1) * 0.5, q)
            row.append(v)
        rows.append(row)
    faces = []
    for a, b in zip(rows, rows[1:]):
        for k in range(4):
            k2 = (k + 1) % 4
            faces.append(m.bm.faces.new([a[k], a[k2], b[k2], b[k]]))
    faces.append(m.bm.faces.new(list(reversed(rows[0]))))
    faces.append(m.bm.faces.new(rows[-1]))
    _paint(m, faces, mat, vcol)


def arm_frame(a, b):
    """Axis down a limb from a to b, and the 'outward-up' side of it."""
    a, b = Vector(a), Vector(b)
    axis = (b - a).normalized()
    up = Vector((0, 0, 1))
    out = (up - axis * up.dot(axis)).normalized()
    return a, axis, out


# ---------------------------------------------------------------- weights

def rigid(bc, bones):
    return lambda p: bc.distance_weights(p, bones)


LEG_SHARE = 0.45   # how much of a hanging panel's hem follows the thigh behind it


def torso_then_sway(bc, sway_fn=None, leg_share=LEG_SHARE):
    """Torso bones above the hips; below z 0.98 more and more on the sway
    bones (the same rule as the long coats) AND on the thighs, so skirt
    panels, capes and sashes move with the legs instead of letting the legs
    poke through them when running or lunging."""
    def fn(p):
        w = bc.distance_weights(p, TORSO_BONES)
        if p.z >= 0.98:
            return w
        fall = min(1.0, (0.98 - p.z) / 0.3)
        if sway_fn is not None:
            bone = sway_fn(p)
        else:
            ang = math.atan2(p.x, p.y)
            bone = "coat.B" if abs(ang) > math.pi * 0.55 else ("coat.F.R" if p.x > 0 else "coat.F.L")
        right = min(1.0, max(0.0, (p.x + 0.07) / 0.14))   # 0 = left leg, 1 = right leg, blended in the middle
        right = right * right * (3.0 - 2.0 * right)
        legs = fall * leg_share
        rest = fall - legs
        out = {k: v * (1.0 - fall) for k, v in w.items()}
        out["hips"] = out.get("hips", 0.0) + rest * 0.35
        out[bone] = out.get(bone, 0.0) + rest * 0.65
        out["thigh.R"] = out.get("thigh.R", 0.0) + legs * right
        out["thigh.L"] = out.get("thigh.L", 0.0) + legs * (1.0 - right)
        return out
    return fn


def finish(bc, rig, name, pieces):
    """Weights each piece with its own rule, joins them into one skinned object."""
    obs = []
    for mesh, fn in pieces:
        ob = mesh.to_object() if hasattr(mesh, "bm") else mesh
        bc.assign(ob, fn)
        obs.append(ob)
    ob = bc.join(obs[0], obs[1:]) if len(obs) > 1 else obs[0]
    ob.name = name
    ob.data.name = name
    ob.parent = rig
    mod = ob.modifiers.new("Armature", 'ARMATURE')
    mod.object = rig
    return ob


# ---------------------------------------------------------------- outfit 1: wanderer's armour

ARMOR_RID = "robe_ronin_armor"
# Outer silhouette of the armour top, for wrapping the chest rope.
ARMOR_OUTER = [(1.56, 0.06, 0.06), (1.52, 0.085, 0.085), (1.485, 0.15, 0.125), (1.45, 0.215, 0.155),
               (1.41, 0.226, 0.165), (1.35, 0.226, 0.17), (1.28, 0.22, 0.168), (1.18, 0.208, 0.165),
               (1.10, 0.195, 0.158), (1.03, 0.205, 0.165), (0.95, 0.26, 0.20), (0.85, 0.29, 0.225)]
OBI_A = [(1.135, 0.20, 0.158), (0.985, 0.212, 0.17)]


def vest_rings():
    rings = [zr(1.478, 0.135, 0.112)]
    for z in (1.45, 1.415, 1.35, 1.28, 1.18, 1.10):
        rx, ry = interp(KIMONO, z)
        rings.append(zr(z, rx + 0.026, ry + 0.024))
    rings += [zr(1.035, 0.194, 0.156), zr(0.99, 0.2, 0.16), zr(0.92, 0.27, 0.205),
              zr(0.78, 0.30, 0.235), zr(0.70, 0.31, 0.243, 0.55), zr(0.64, 0.316, 0.25, 0.5)]
    return rings


def build_armor(bc, mats, rig):
    T, R = mats["trim"], mats["robe"]
    parts = []
    # --- Top: inner kimono, scarf, vest, chest plate, sode, kote, chest rope
    inner = bc.Mesh("a_inner")
    inner.loft([(z, rx, ry, 0, 0.0) for z, rx, ry in KIMONO], T, INNER, segments=28)
    for s in (1, -1):
        inner.tube_along((0.165 * s, 0, 1.435), (0.555 * s, 0, 0.962),
                         [(0.0, 0.074, 0.07, 0.0), (0.5, 0.06, 0.057, 0.0), (1.0, 0.049, 0.046, 0.0)],
                         T, INNER, segments=12)
    scarf = bc.Mesh("a_scarf")

    def scarf_folds(i, th, p):
        if 0 < i < 3:
            d = Vector((p.x, p.y, 0)).normalized()
            p += d * 0.006 * math.sin(th * 7.0 + i)
        return p

    scarf.loft([(1.56, 0.064, 0.066, 0, 0.004), (1.53, 0.083, 0.085, 0, 0.006), (1.50, 0.118, 0.11, 0, 0.004),
                (1.475, 0.16, 0.13, 0, 0.0), (1.458, 0.19, 0.142, 0, -0.004)],
               T, SCARF, segments=24, shape=scarf_folds)
    vest = bc.Mesh("a_vest")
    rings = [(t, rx, ry, (c, c, c) if c is not None else None) for t, rx, ry, c in vest_rings()]
    for th0, th1, cols in ((0.33, 1.62, 7), (1.62, 4.66, 16), (4.66, 5.95, 7)):
        shell(vest, rings, th0, th1, cols, R, **TORSO, thick=0.008,
              color_fn=lambda u, i, p, rc, th0=th0: _vest_trim(u, rc, th0))
    plate = bc.Mesh("a_chest")

    def chest_prof(f):
        rx, ry = interp(KIMONO, 1.40 - f * 0.33)
        return rx + 0.004, ry + 0.004

    shell(plate, lamellar(-1.40, -1.07, 5, chest_prof, 0.009), -0.62, 0.62, 12, T, **TORSO, thick=0.006)
    pieces = [(inner, bc.distance_weights), (scarf, rigid(bc, ["neck", "chest", "head"])),
              (vest, torso_then_sway(bc)), (plate, rigid(bc, ["chest", "spine"]))]
    for s, side in ((1, "R"), (-1, "L")):
        o, axis, out = arm_frame((0.17 * s, 0, 1.445), (0.38 * s, 0, 1.18))
        sode = bc.Mesh("a_sode" + side)
        prof = lambda f: (0.088 + f * 0.022, 0.088 + f * 0.022)
        rings = [(-0.035, 0.05, 0.05, LACQUER_HI)] + lamellar(0.0, 0.24, 4, prof, 0.011, edge=BRASS)
        shell(sode, rings, -1.95, 1.95, 14, T, origin=o, axis=axis, ref=out, thick=0.006)
        pieces.append((sode, rigid(bc, ["upper_arm." + side, "shoulder." + side])))
        o, axis, out = arm_frame((0.38 * s, 0, 1.18), (0.56 * s, 0, 0.95))
        kote = bc.Mesh("a_kote" + side)
        splint = lambda u, i, p, rc: STEEL if int(u * 7.0) % 2 == 0 else LACQUER
        shell(kote, [(0.03, 0.064, 0.062, None), (0.15, 0.06, 0.058, None), (0.27, 0.054, 0.052, None)],
              -1.7, 1.7, 14, T, origin=o, axis=axis, ref=out, thick=0.005, color_fn=splint)
        kote.tube_along((0.555 * s, 0, 0.958), (0.6 * s, 0, 0.893),
                        [(0.0, 0.041, 0.035, 0.0), (1.0, 0.045, 0.031, 0.0)], T, LEATHER, segments=10)
        pieces.append((kote, rigid(bc, ["forearm." + side, "hand." + side])))
    # Rope across the chest: right shoulder -> left hip, wrapped onto the clothes.
    band = bc.Mesh("a_band")
    c, d = Vector((-0.015, 0, 1.225)), Vector((0.5, 0, 0.866))
    loop = [c + d * (0.30 * math.cos(a)) + Vector((0, 0.17 * math.sin(a), 0))
            for a in (i / 40 * math.tau for i in range(40))]
    rope(band, wrap_out(loop, lambda z: interp(ARMOR_OUTER, z), 0.018), 0.016, T, closed=True)
    pieces.append((band, rigid(bc, TORSO_BONES)))
    parts.append(finish(bc, rig, "Top_" + ARMOR_RID, pieces))

    # --- Hakama: baggy trousers, armoured skirt panels, shin guards
    hak = bc.Mesh("a_hakama")
    for s in (1, -1):
        hak.loft([(1.06, 0.15, 0.15, 0.04 * s, 0.0), (0.92, 0.165, 0.168, 0.06 * s, 0.0),
                  (0.62, 0.155, 0.165, 0.11 * s, 0.0), (0.44, 0.112, 0.118, 0.115 * s, 0.005),
                  (0.37, 0.072, 0.077, 0.113 * s, 0.005)], T, HAKAMA_ARMOR, segments=20)
    skirt = bc.Mesh("a_kusazuri")

    def skirt_prof(f):
        return 0.205 + f * 0.04, 0.162 + f * 0.03

    for th0, th1 in ((0.03, 0.62), (-0.62, -0.03), (0.72, 1.62), (-1.62, -0.72)):
        shell(skirt, lamellar(-0.975, -0.72, 4, skirt_prof, 0.01, edge=BRASS), th0, th1, 6, T, **TORSO, thick=0.006)
    pieces = [(hak, bc.distance_weights), (skirt, torso_then_sway(bc))]
    for s, side in ((1, "R"), (-1, "L")):
        sune = bc.Mesh("a_sune" + side)
        # Dark cloth leg wraps under the guard, down to the ankle.
        sune.loft([(0.385, 0.066, 0.07, 0.11 * s, 0.005), (0.25, 0.057, 0.062, 0.11 * s, 0.005),
                   (0.12, 0.047, 0.05, 0.11 * s, 0.002), (0.055, 0.05, 0.056, 0.11 * s, 0.01)],
                  T, HAKAMA_ARMOR, segments=14)
        splint = lambda u, i, p, rc: STEEL if int(u * 5.0) % 2 == 1 else LACQUER
        shell(sune, [(0.0, 0.07, 0.078, None), (0.14, 0.064, 0.072, None), (0.27, 0.056, 0.064, None)],
              -1.45, 1.45, 10, T, origin=(0.11 * s, 0.005, 0.40), axis=(0, 0, -1), ref=(0, 1, 0),
              thick=0.005, color_fn=splint)
        for z, r in ((0.415, 0.079), (0.255, 0.074), (0.145, 0.068)):
            rope(sune, [(0.11 * s + math.sin(a) * r, 0.005 + math.cos(a) * (r + 0.006), z + 0.006 * math.cos(a))
                        for a in (i / 14 * math.tau for i in range(14))], 0.009, T, closed=True, segs=6)
        pieces.append((sune, rigid(bc, ["shin." + side])))
    parts.append(finish(bc, rig, "Hakama_" + ARMOR_RID, pieces))

    # --- Obi: leather belt, two rope loops, knot with hanging ends, pouch
    obi = bc.Mesh("a_obi")
    obi.loft([(z, rx, ry, 0, 0.0) for z, rx, ry in OBI_A], T, LEATHER, segments=28)
    obi_prof = lambda z: interp(OBI_A, z)
    for z in (1.095, 1.035):
        loop = [Vector((math.sin(a) * 0.2, math.cos(a) * 0.16, z + 0.008 * math.sin(a * 2 + z * 30)))
                for a in (i / 30 * math.tau for i in range(30))]
        rope(obi, wrap_out(loop, obi_prof, 0.016), 0.015, T, closed=True)
    obi.sphere((0.045, 0.19, 1.065), 0.028, T, ROPE_B, scale=(1.2, 0.8, 1.0), segs=10, rings=6)
    for end in (((0.04, 0.2, 1.05), (0.05, 0.215, 0.96), (0.055, 0.225, 0.88)),
                ((0.06, 0.198, 1.05), (0.085, 0.21, 0.97), (0.10, 0.22, 0.90))):
        rope(obi, end, 0.011, T, segs=6)
    obi.box((0.13, -0.17, 0.99), (0.08, 0.05, 0.09), T, LEATHER, rot=(0, 0, -0.5))
    parts.append(finish(bc, rig, "Obi_" + ARMOR_RID, [(obi, torso_then_sway(bc, lambda p: "coat.F.R"))]))
    return parts


def _vest_trim(u, rc, th0):
    """Vest colour (white = full player colour): darker hem band and a dark
    edging down the front opening."""
    v = rc[0] if isinstance(rc, tuple) else 1.0
    if th0 < 1.0 and u < 0.08:        # right front edge
        v *= 0.45
    if th0 > 4.0 and u > 0.92:        # left front edge
        v *= 0.45
    return (v, v, v)


# ---------------------------------------------------------------- outfit 2: fur-collar kimono

FUR_RID = "robe_wanderer_fur"
OBI_F = [(1.13, 0.188, 0.152), (0.975, 0.198, 0.16)]


def build_fur(bc, mats, rig):
    T = mats["trim"]
    parts = []
    top, hak0, obi0 = bc.build_robe(FUR_RID, mats, top_hem=0.96, torn=False, sleeve_depth=0.10,
                                    obi_color=CREAM, hakama_dark=0.5, collar_color=(0.93, 0.9, 0.84))
    import bpy
    for ob in (hak0, obi0):
        bpy.data.objects.remove(ob)
    fur = bc.Mesh("f_fur")

    def fluff(i, th, p):
        n = noise.noise(Vector((math.sin(th) * 4.0, math.cos(th) * 4.0, i * 0.7)))
        d = Vector((p.x, p.y, 0))
        if d.length > 1e-6 and 0 < i < 6:
            p += d.normalized() * (0.012 * n + 0.006)
        if i in (4, 5):   # ragged hanging edge
            p.z -= abs(noise.noise(Vector((math.sin(th) * 6.0, math.cos(th) * 6.0, 2.0)))) * 0.05
        return p

    def fur_col(p):
        n = noise.noise(p * 40.0) * 0.5 + 0.5
        return tuple(a + (b - a) * n for a, b in zip(FUR_DARK, FUR_LIGHT))

    shell(fur, [zr(1.545, 0.08, 0.08), zr(1.515, 0.13, 0.125), zr(1.48, 0.205, 0.16), zr(1.435, 0.258, 0.19),
                zr(1.39, 0.272, 0.2), zr(1.37, 0.25, 0.186), zr(1.42, 0.214, 0.152), zr(1.47, 0.152, 0.12),
                zr(1.505, 0.10, 0.09)],
          0.0, math.tau, 36, T, origin=(0, -0.004, 0), axis=(0, 0, -1), ref=(0, 1, 0), shape=fluff,
          color_fn=lambda u, i, p, rc: fur_col(p), closed=True, wrap=True)
    cape = bc.Mesh("f_cape")

    def cape_jag(i, th, p):
        if i == 6:
            p.z += abs(noise.noise(Vector((th * 3.0, 1.0, 5.0)))) * 0.12
        return p

    shell(cape, [zr(1.43, 0.212, 0.158), zr(1.30, 0.222, 0.165), zr(1.12, 0.215, 0.168), zr(0.96, 0.245, 0.2),
                 zr(0.70, 0.30, 0.25), zr(0.45, 0.33, 0.28), zr(0.24, 0.345, 0.295)],
          3.52, 4.55, 9, T, **TORSO, color=CAPE, thick=0.006, shape=cape_jag)
    parts.append(finish(bc, rig, "Top_" + FUR_RID,
                        [(top, lambda p: bc.cloth_weights(p, "top")), (fur, rigid(bc, TORSO_BONES)),
                         (cape, torso_then_sway(bc, lambda p: "coat.B"))]))

    # --- Hakama: wide, pleated, pale patterned band at the hem
    hak = bc.Mesh("f_hakama")
    for s in (1, -1):
        def pleats(i, th, p, s=s):
            if i >= 2:
                c = Vector((p.x - 0.13 * s, p.y, 0))
                p += c * 0.07 * math.sin(th * 12.0)
            return p

        def band(p):
            if 0.095 < p.z < 0.205:
                ang = math.atan2(p.x - 0.13 * s, p.y)
                return HEM_BAND if (int((ang + 4.0) * 3.0) % 2 == 0 or p.z < 0.12 or p.z > 0.185) else NAVY
            return NAVY

        hak.loft([(1.06, 0.155, 0.155, 0.04 * s, 0.0), (0.92, 0.18, 0.182, 0.065 * s, 0.0),
                  (0.60, 0.198, 0.198, 0.12 * s, 0.0), (0.30, 0.215, 0.21, 0.135 * s, 0.0),
                  (0.205, 0.22, 0.214, 0.138 * s, 0.0), (0.19, 0.221, 0.215, 0.139 * s, 0.0),
                  (0.11, 0.224, 0.218, 0.14 * s, 0.0), (0.095, 0.225, 0.219, 0.14 * s, 0.0),
                  (0.06, 0.226, 0.22, 0.141 * s, 0.01)],
                 T, NAVY, segments=28, shape=pleats, color_fn=band)
    parts.append(finish(bc, rig, "Hakama_" + FUR_RID, [(hak, bc.distance_weights)]))

    # --- Obi: cream sash, cord, long hanging sash end with brush marks, gourd
    obi = bc.Mesh("f_obi")
    obi.loft([(z, rx, ry, 0, 0.0) for z, rx, ry in OBI_F], T, CREAM, segments=28)
    rope(obi, [Vector((math.sin(a) * 0.205, math.cos(a) * 0.168, 1.0)) for a in (i / 28 * math.tau for i in range(28))],
         0.007, T, closed=True, segs=6, c1=INK, c2=(0.2, 0.08, 0.06))

    def brush(f, w, q):
        n = noise.noise(Vector((f * 9.0, w * 2.0, 3.3)))
        return INK if (0.15 < f < 0.95 and n > 0.18) else CREAM

    sash = [(0.075, 0.172, 1.03), (0.085, 0.205, 0.92), (0.095, 0.226, 0.78), (0.105, 0.232, 0.64),
            (0.11, 0.232, 0.52)]
    fine = []   # many small steps, so the brush marks (vertex colours) show
    for a, b in zip(sash, sash[1:]):
        fine += [Vector(a).lerp(Vector(b), k / 5) for k in range(5)]
    ribbon(obi, fine + [Vector(sash[-1])], 0.075, T, brush, thick=0.005)
    obi.box((0.06, 0.176, 1.06), (0.09, 0.03, 0.07), T, CREAM, rot=(0, 0.3, 0))   # knot
    gx, gy = -0.255, 0.035
    obi.sphere((gx, gy, 0.86), 0.05, T, GOURD, segs=12, rings=8)
    obi.sphere((gx, gy, 0.935), 0.034, T, GOURD, segs=10, rings=6)
    obi.cone((gx, gy, 0.965), (gx, gy, 0.99), 0.014, 0.011, T, LEATHER, segments=6)
    obi.loft([(0.905, 0.024, 0.024, gx, gy), (0.893, 0.026, 0.026, gx, gy)], T, (0.45, 0.1, 0.07), segments=10)
    rope(obi, [(gx, gy, 0.99), (gx + 0.02, gy + 0.01, 1.02), (-0.2, 0.05, 1.04)], 0.006, T, segs=5,
         c1=(0.45, 0.1, 0.07), c2=(0.3, 0.06, 0.05))
    parts.append(finish(bc, rig, "Obi_" + FUR_RID, [(obi, torso_then_sway(bc, lambda p: "coat.F.R"))]))
    return parts


# ---------------------------------------------------------------- headwear

def build_headband(bc, mats, rig):
    T = mats["trim"]
    hc = bc.HC
    m = bc.Mesh("Hat_headband")

    def tilt(i, th, p):
        p.z += 0.012 * math.cos(th)    # higher on the forehead, lower at the back
        return p

    shell(m, [(-1.728, 0.108, 0.116, None), (-1.692, 0.111, 0.119, None)], 0, math.tau, 24, T,
          origin=(0, hc.y, 0), axis=(0, 0, -1), ref=(0, 1, 0), color=HEADBAND, thick=0.006, shape=tilt, closed=True)
    shell(m, [(-1.735, 0.113, 0.122, None), (-1.70, 0.116, 0.125, None)], -0.62, 0.62, 8, T,
          origin=(0, hc.y, 0), axis=(0, 0, -1), ref=(0, 1, 0), color=STEEL, thick=0.004, shape=tilt)
    m.box((0, hc.y + 0.124, 1.726), (0.03, 0.006, 0.012), T, (0.16, 0.16, 0.18))   # engraved mark
    m.sphere((0, -0.112, 1.69), 0.02, T, HEADBAND, scale=(1.3, 0.8, 1.0), segs=10, rings=6)   # knot
    tail = lambda f, w, q: HEADBAND
    for s in (1, -1):
        ribbon(m, [(0.01 * s, -0.118, 1.69), (0.03 * s, -0.135, 1.62), (0.045 * s, -0.15, 1.54),
                   (0.055 * s, -0.16, 1.46)], [0.032, 0.03, 0.027, 0.022], T, tail, thick=0.004)
    def weights(p):
        if p.y < -0.12 and p.z < 1.675:   # the tails swing on the ponytail bones
            return {"hair.1": 1.0} if p.z > 1.57 else ({"hair.2": 1.0} if p.z > 1.45 else {"hair.3": 1.0})
        return {"head": 1.0}

    return finish(bc, rig, "Hat_headband", [(m, weights)])


def build_menpo(bc, mats, rig):
    T = mats["trim"]
    hc = bc.HC
    m = bc.Mesh("Hat_menpo")

    def nose(i, th, p):
        if 0 < i < 4:
            p.y += 0.016 * max(0.0, math.cos(th * 3.0)) * (1.0 if i < 3 else 0.4) * (1.0 if abs(th) < 0.5 else 0.0)
        return p

    def slit(u, i, p, rc):
        return (0.01, 0.01, 0.01) if i == 3 and abs(u - 0.5) < 0.15 else rc

    shell(m, [(-1.648, 0.088, 0.118, None), (-1.626, 0.093, 0.122, None), (-1.605, 0.093, 0.121, None),
              (-1.596, 0.092, 0.119, None), (-1.58, 0.085, 0.113, None), (-1.556, 0.066, 0.098, LACQUER_HI)],
          -1.5, 1.5, 16, T, origin=(0, hc.y - 0.004, 0), axis=(0, 0, -1), ref=(0, 1, 0), color=MENPO,
          thick=0.005, shape=nose, color_fn=slit)
    shell(m, lamellar(-1.56, -1.45, 2, lambda f: (0.07 + f * 0.05, 0.085 + f * 0.04), 0.008),
          -1.6, 1.6, 12, T, origin=(0, 0.004, 0), axis=(0, 0, -1), ref=(0, 1, 0), thick=0.005)
    weights = lambda p: {"head": 1.0} if p.z > 1.565 else bc.distance_weights(p, ["head", "neck", "chest"])
    return finish(bc, rig, "Hat_menpo", [(m, weights)])


# ---------------------------------------------------------------- all

def build_all(bc, mats, rig):
    parts = build_armor(bc, mats, rig) + build_fur(bc, mats, rig)
    parts += [build_headband(bc, mats, rig), build_menpo(bc, mats, rig)]
    return parts
