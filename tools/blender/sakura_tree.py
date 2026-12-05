"""
sakura_tree.py - stylized cherry-blossom trees for the arena (used by
build_arena_props.py), in the style the developer picked (reference: a
stylized sakura with a twisted trunk and soft rounded blossom clumps):
  * a short, twisted trunk with spiral bark ridges and a flared, rooted base
  * wide spreading limbs that curve up at the ends, then smaller branches
  * the crown is made of separate ROUNDED BLOSSOM CLUMPS (lumpy, flattened
    spheres) at the branch ends, with gaps between them so the dark branches
    show through; each clump gets a fringe of small blossom cards so its edge
    looks like petals, not a smooth ball
  * clumps are shaded by vertex colour: lighter / pinker on top and outside,
    darker underneath and toward the middle of the crown
Materials: M_Bark (swept tubes, bark UVs), M_BlossomClump (clump cores),
M_Blossom (fringe cards, 2x2 atlas).
"""
import math

from mathutils import Matrix, Vector, noise

import bmesh

TAU = math.tau


class Tree:
    def __init__(self, builder, mats, rng, scale):
        self.b = builder
        self.m = mats
        self.r = rng
        self.s = scale
        self.clumps = []      # (centre, radius)

    # ------------------------------------------------------------ wood

    def sweep(self, pts, radii, sides, ridge=None, v_scale=0.6):
        """Smooth tube through pts. ridge(angle, v_metres, i) -> radius factor."""
        bm, uv, col = self.b.bm, self.b.uv, self.b.col
        mat = self.b.mat_index(self.m["bark"])
        rings, vs = [], []
        prev_side = None
        v_len = 0.0
        for i, p in enumerate(pts):
            if i == 0:
                t = (pts[1] - pts[0]).normalized()
            elif i == len(pts) - 1:
                t = (pts[-1] - pts[-2]).normalized()
            else:
                t = (pts[i + 1] - pts[i - 1]).normalized()
            if prev_side is None:
                ref = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
                side = t.cross(ref).normalized()
            else:
                side = (prev_side - t * prev_side.dot(t)).normalized()
            prev_side = side
            up = t.cross(side).normalized()
            if i > 0:
                v_len += (pts[i] - pts[i - 1]).length
            vs.append(v_len)
            ring = []
            for k in range(sides):
                a = k / sides * TAU
                rad = radii[i] * (ridge(a, v_len, i) if ridge else 1.0)
                ring.append(bm.verts.new(p + (side * math.cos(a) + up * math.sin(a)) * rad))
            rings.append(ring)
        tiles = max(1, round(radii[0] * 5))
        for i in range(len(rings) - 1):
            for k in range(sides):
                k2 = (k + 1) % sides
                f = bm.faces.new([rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]])
                f.material_index = mat
                f.smooth = True
                uvs = [(k / sides, vs[i]), ((k + 1) / sides, vs[i]), ((k + 1) / sides, vs[i + 1]), (k / sides, vs[i + 1])]
                for lp, (u, v) in zip(f.loops, uvs):
                    lp[uv].uv = (u * tiles, v * v_scale)
                    shade = 0.7 + 0.3 * min(1.0, lp.vert.co.z / (4.0 * self.s))   # darker near the ground
                    lp[col] = (shade, shade, shade, 1.0)

    def curve(self, start, direction, length, segments, bend_up, wobble):
        """Smooth curved path: starts along `direction`, bends upward toward the end."""
        pts = [Vector(start)]
        d = Vector(direction).normalized()
        step = length / segments
        for i in range(segments):
            d = (d + Vector((self.r.uniform(-1, 1), self.r.uniform(-1, 1), self.r.uniform(-0.5, 1))) * wobble
                 + Vector((0, 0, bend_up))).normalized()
            pts.append(pts[-1] + d * step)
        return pts

    def trunk(self, height, radius, lean):
        """Short twisted trunk with spiral ridges and a lobed, flared base."""
        s = self.s
        pts = []
        n = 12
        for i in range(n + 1):
            t = i / n
            # Gentle S-curve + lean.
            x = (math.sin(t * math.pi * 1.4) * 0.45 + lean[0] * t * 1.6) * s
            y = (math.sin(t * math.pi * 1.1 + 1.0) * 0.3 + lean[1] * t * 1.6) * s
            pts.append(Vector((x, y, t * height * s)))
        radii = [radius * s * (1.0 - 0.3 * (i / n)) for i in range(n + 1)]

        def ridge(a, v, i):
            low = max(0.0, 1.0 - i / 3.5)
            twist = 1.0 + 0.16 * math.sin(a * 5.0 + v * 3.2 / s)            # spiral ridges
            flare = 1.0 + low * (0.6 + 0.3 * math.sin(a * 4.0 + 0.6))      # rooted base
            return twist * flare

        self.sweep(pts, radii, 16, ridge=ridge)
        return pts[-1], radii[-1], (pts[-1] - pts[-2]).normalized()

    def roots(self):
        for i in range(6):
            a = i / 6 * TAU + self.r.uniform(-0.25, 0.25)
            start = Vector((math.cos(a) * 0.3, math.sin(a) * 0.3, 0.45)) * self.s
            end = Vector((math.cos(a) * 1.05, math.sin(a) * 1.05, -0.15)) * self.s
            mid = start.lerp(end, 0.45) + Vector((0, 0, 0.05 * self.s))
            pts = [start.lerp(mid, t / 3) for t in range(3)] + [mid.lerp(end, t / 3) for t in range(1, 4)]
            radii = [(0.3 - 0.24 * (j / (len(pts) - 1))) * self.s for j in range(len(pts))]
            self.sweep(pts, radii, 8)

    def limb(self, start, direction, length, radius, depth, max_depth):
        pts = self.curve(start, direction, length, 7 if depth == 0 else 5,
                         bend_up=0.07 if depth == 0 else 0.05, wobble=0.12)
        radii = [radius * (1.0 - 0.6 * (i / (len(pts) - 1))) for i in range(len(pts))]

        def ridge(a, v, i):
            return 1.0 + 0.08 * math.sin(a * 4.0 + v * 3.0 / self.s) if depth == 0 else 1.0

        self.sweep(pts, radii, 10 if depth == 0 else 7, ridge=ridge)
        end = pts[-1]
        if depth >= max_depth:
            self.clumps.append((end + Vector((0, 0, 0.2 * self.s)), self.r.uniform(0.6, 0.85) * self.s))
            return
        # A clump at the end of every limb, and smaller branches off its side.
        self.clumps.append((end + Vector((0, 0, 0.25 * self.s)), self.r.uniform(0.85, 1.1) * self.s))
        for k in range(self.r.choice([2, 2, 3])):
            at = self.r.uniform(0.4, 0.75)
            idx = int(at * (len(pts) - 1))
            d_parent = (pts[idx + 1] - pts[idx]).normalized()
            sideways = d_parent.cross(Vector((0, 0, 1))).normalized() * (1 if k % 2 == 0 else -1)
            nd = (d_parent * 0.5 + sideways * 0.8 + Vector((0, 0, 0.45))).normalized()
            self.limb(pts[idx], nd, length * self.r.uniform(0.45, 0.6), radii[idx] * 0.6, depth + 1, max_depth)

    # ------------------------------------------------------------ blossoms

    def clump(self, centre, radius, crown_centre, crown_top):
        """A lumpy, flattened ball of blossom with a fringe of petal cards."""
        bm, uv, col = self.b.bm, self.b.uv, self.b.col
        mat = self.b.mat_index(self.m["clump"])
        m = Matrix.Translation(centre) @ Matrix.Diagonal((radius, radius, radius * 0.78, 1.0))
        res = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0, matrix=m)
        seed = Vector((self.r.uniform(0, 50), self.r.uniform(0, 50), self.r.uniform(0, 50)))
        verts = res["verts"]
        for v in verts:
            n = (v.co - centre).normalized()
            # Cauliflower-like lumps: big soft bumps + small ones.
            bump = 0.16 * noise.noise(n * 2.2 + seed) + 0.07 * noise.noise(n * 5.5 + seed)
            v.co += n * bump * radius
        faces = set()
        for v in verts:
            faces.update(v.link_faces)
        for f in faces:
            f.material_index = mat
            f.smooth = True
            for lp in f.loops:
                lp[col] = (*self.shade(lp.vert.co, centre, radius, crown_centre, crown_top), 1.0)
                lp[uv].uv = (0.5, 0.5)
        # Petal fringe: small cards on the upper / outer surface.
        out = centre - crown_centre
        out.z *= 0.4
        out = out.normalized() if out.length > 1e-4 else Vector((0, 0, 1))
        for _ in range(int(14 + radius / self.s * 10)):
            d = Vector((self.r.uniform(-1, 1), self.r.uniform(-1, 1), self.r.uniform(-0.3, 1))).normalized()
            if d.dot(out) < -0.4:
                continue
            p = centre + Vector((d.x * radius, d.y * radius, d.z * radius * 0.78)) * self.r.uniform(0.9, 1.08)
            size = self.r.uniform(0.32, 0.55) * self.s
            self.card(p, size, (d + out * 0.3).normalized(), self.shade(p, centre, radius, crown_centre, crown_top),
                      self.r.randrange(4))

    def card(self, center, size, normal, color, quadrant):
        side = normal.cross(Vector((0.31, 0.71, 0.23))).normalized()
        up = normal.cross(side).normalized()
        u0, v0 = (0.0 if quadrant % 2 == 0 else 0.5), (0.0 if quadrant < 2 else 0.5)
        self.b.quad(center, side * size * 0.5, up * size * 0.5, self.m["blossom"], color=color,
                    uv_rect=(u0, v0, u0 + 0.5, v0 + 0.5))

    def shade(self, p, centre, radius, crown_centre, crown_top):
        """Lighter / pinker on top and outside; darker underneath and inside."""
        local_up = max(-1.0, min(1.0, (p.z - centre.z) / (radius * 0.8)))
        crown_out = max(0.0, min(1.0, (p - crown_centre).length / (5.5 * self.s)))
        light = 0.8 + 0.17 * local_up + 0.08 * crown_out
        light = max(0.6, min(1.0, light))
        # Light, slightly cool pink: the warm sunset light pushes it toward red.
        return (1.0 * light, 0.74 * light, 0.84 * light)


def build(builder, mats, rng, scale=1.0, lean=(0.15, 0.0), trunk_height=2.4, trunk_radius=0.5, limbs=5,
          limb_length=4.2, max_depth=2):
    t = Tree(builder, mats, rng, scale)
    t.roots()
    top, top_r, top_dir = t.trunk(trunk_height, trunk_radius, lean)
    base = t.r.uniform(0, TAU)
    for k in range(limbs):
        ang = base + k / limbs * TAU + t.r.uniform(-0.35, 0.35)
        horiz = Vector((math.cos(ang), math.sin(ang), 0.0))
        d = (horiz * 0.85 + Vector((0, 0, 0.55)) + top_dir * 0.2).normalized()
        start = top - top_dir * t.r.uniform(0.0, 0.5) * scale
        t.limb(start, d, limb_length * scale * t.r.uniform(0.8, 1.15), top_r * 0.62, 0, max_depth)
    # One crowning clump on top so the crown reads as a dome.
    t.clumps.append((top + Vector((0, 0, 1.6 * scale)), 1.05 * scale))
    centre = sum((c for c, _ in t.clumps), Vector()) / len(t.clumps)
    crown_top = max(c.z + r for c, r in t.clumps)
    for c, r in t.clumps:
        t.clump(c, r, centre, crown_top)
    return len(t.clumps)
