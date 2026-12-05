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
        self.sphere_faces = []   # (bmesh face, clump centre, squash) -> ball-shaped normals
        # Lite = distant background trees: fewer sides, simple clumps, no petal fringe.
        self.lite = False

    # ------------------------------------------------------------ wood

    def sweep(self, pts, radii, sides, ridge=None, v_scale=0.6):
        """Smooth tube through pts. ridge(angle, v_metres, i) -> radius factor."""
        bm, uv, col = self.b.bm, self.b.uv, self.b.col
        mat = self.b.mat_index(self.m["bark"])
        if self.lite:
            sides = min(sides, 6)
            if len(pts) > 4:
                pts = pts[::2] + ([pts[-1]] if (len(pts) - 1) % 2 else [])
                radii = radii[::2] + ([radii[-1]] if (len(radii) - 1) % 2 else [])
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

    def curve(self, start, direction, length, segments, bend_up, wobble, droop=0.0):
        """Smooth curved path: starts along `direction`, rises a little, then
        (with droop) arches back down toward the tip, like a heavy sakura limb."""
        pts = [Vector(start)]
        d = Vector(direction).normalized()
        step = length / segments
        for i in range(segments):
            t = i / max(1, segments - 1)
            d = (d + Vector((self.r.uniform(-1, 1), self.r.uniform(-1, 1), self.r.uniform(-0.5, 1))) * wobble
                 + Vector((0, 0, bend_up - droop * t * t))).normalized()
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
        """Long, nearly horizontal limbs that arch and droop at the tips; the
        blossom sits on them as flat, wide shelves (layered crown)."""
        pts = self.curve(start, direction, length, 9 if depth == 0 else 6,
                         bend_up=0.06 if depth == 0 else 0.04, wobble=0.1,
                         droop=0.16 if depth == 0 else 0.12)
        radii = [radius * (1.0 - 0.65 * (i / (len(pts) - 1))) for i in range(len(pts))]

        def ridge(a, v, i):
            return 1.0 + 0.09 * math.sin(a * 4.0 + v * 3.0 / self.s) if depth == 0 else 1.0

        self.sweep(pts, radii, 11 if depth == 0 else 7, ridge=ridge)
        # Blossom shelves along the outer part of the branch.
        n = len(pts)
        for at in ((0.5, 0.75) if depth == 0 else (0.6,)):
            p = pts[int(n * at)]
            self.add_clump(p + Vector((0, 0, 0.35 * self.s)), self.r.uniform(0.95, 1.35) * self.s, 0.55)
        tip = pts[-1]
        self.add_clump(tip + Vector((0, 0, 0.15 * self.s)), self.r.uniform(0.8, 1.15) * self.s, 0.6)
        if depth >= max_depth:
            return
        for k in range(self.r.choice([2, 3, 3]) if depth == 0 else 2):
            at = self.r.uniform(0.3, 0.7)
            idx = int(at * (n - 1))
            d_parent = (pts[idx + 1] - pts[idx]).normalized()
            sideways = d_parent.cross(Vector((0, 0, 1))).normalized() * (1 if k % 2 == 0 else -1)
            nd = (d_parent * 0.55 + sideways * 0.75 + Vector((0, 0, 0.18))).normalized()
            self.limb(pts[idx], nd, length * self.r.uniform(0.45, 0.62), radii[idx] * 0.62, depth + 1, max_depth)

    def add_clump(self, centre, radius, squash):
        self.clumps.append((centre, radius, squash))

    # ------------------------------------------------------------ blossoms

    def clump(self, centre, radius, crown_centre, crown_top, squash=0.8):
        """A soft, fluffy ball of blossom (the stylized-tree technique): many
        overlapping blossom-picture cards inside a flattened sphere, plus a
        small core so you can't see through it. Their lighting normals all
        point out from the clump centre (apply_clump_normals), so the clump
        shades like ONE soft ball, while the card edges give a petal outline."""
        # Core: small, soft, slightly darker (fills the gaps between cards).
        bm, uv, col = self.b.bm, self.b.uv, self.b.col
        mat = self.b.mat_index(self.m["clump"])
        core_r = radius * 0.42
        m = Matrix.Translation(centre) @ Matrix.Diagonal((core_r, core_r, core_r * squash, 1.0))
        res = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0, matrix=m)
        faces = set()
        for v in res["verts"]:
            faces.update(v.link_faces)
        for f in faces:
            f.material_index = mat
            f.smooth = True
            for lp in f.loops:
                lp[col] = (*self.core_shade(), 1.0)
                lp[uv].uv = (0.5, 0.5)
            self.sphere_faces.append((f, centre, squash))
        # Fluffy cards.
        count = int(14 + radius / self.s * 16) if not self.lite else 8
        for _ in range(count):
            while True:   # a random point inside the (flattened) ball, a bit more on top
                d = Vector((self.r.uniform(-1, 1), self.r.uniform(-1, 1), self.r.uniform(-0.8, 1)))
                if d.length <= 1.0:
                    break
            p = centre + Vector((d.x * radius * 0.6, d.y * radius * 0.6, d.z * radius * squash * 0.6))
            size = radius * self.r.uniform(0.95, 1.3)
            n = Vector((self.r.uniform(-1, 1), self.r.uniform(-1, 1), self.r.uniform(-1, 1)))
            n = n.normalized() if n.length > 1e-3 else Vector((0, 0, 1))
            f = self.card(p, size, n, self.shade(p, centre, radius, crown_centre, crown_top), self.r.randrange(4))
            self.sphere_faces.append((f, centre, squash))

    def card(self, center, size, normal, color, quadrant):
        side = normal.cross(Vector((0.31, 0.71, 0.23))).normalized()
        up = normal.cross(side).normalized()
        u0, v0 = (0.0 if quadrant % 2 == 0 else 0.5), (0.0 if quadrant < 2 else 0.5)
        return self.b.quad(center, side * size * 0.5, up * size * 0.5, self.m["blossom"], color=color,
                           uv_rect=(u0, v0, u0 + 0.5, v0 + 0.5))

    def shade(self, p, centre, radius, crown_centre, crown_top, extra=1.0):
        """Soft depth: a little darker deep inside the clump and the crown
        (the lighting itself does top / bottom, via the ball-shaped normals)."""
        inner = max(0.0, min(1.0, (p - centre).length / radius))
        up = max(-1.0, min(1.0, (p.z - centre.z) / max(radius * 0.5, 0.01)))
        crown_out = max(0.0, min(1.0, (p - crown_centre).length / (7.0 * self.s)))
        # Sunlit pale tops, deeper pink undersides and hollows (Ghost of Tsushima look).
        light = (0.8 + 0.1 * inner + 0.12 * up + 0.05 * crown_out) * extra
        light = max(0.58, min(1.0, light))
        # Nearly white tint: the blossom texture brings the pink, so the crown
        # reads pale pink / white with deeper pink in the shadows (like the
        # sakura of Ghost of Tsushima), not hot pink.
        v = self.r.uniform(-0.04, 0.04)
        return (1.0 * light, (0.92 + v) * light, (0.95 + v) * light)

    def core_shade(self):
        """The small inner fill ball: deeper, darker pink = depth inside the clump."""
        return (0.86, 0.66, 0.72)


def build(builder, mats, rng, scale=1.0, lean=(0.15, 0.0), trunk_height=1.9, trunk_radius=0.75, limbs=7,
          limb_length=5.5, max_depth=2, lite=False):
    """Ghost-of-Tsushima-like sakura: short thick gnarled trunk that splits low
    into long, nearly horizontal limbs; a wide, layered crown of blossom
    shelves, much wider than tall, drooping at the edges."""
    t = Tree(builder, mats, rng, scale)
    t.lite = lite
    if not lite:
        t.roots()
    top, top_r, top_dir = t.trunk(trunk_height, trunk_radius, lean)
    base = t.r.uniform(0, TAU)
    for k in range(limbs):
        ang = base + k / limbs * TAU + t.r.uniform(-0.3, 0.3)
        horiz = Vector((math.cos(ang), math.sin(ang), 0.0))
        # Alternate steeper and flatter limbs: two layers of crown.
        rise = 0.55 if k % 2 == 0 else 0.3
        d = (horiz + Vector((0, 0, rise))).normalized()
        start = top - top_dir * t.r.uniform(0.0, 0.7) * scale
        t.limb(start, d, limb_length * scale * t.r.uniform(0.85, 1.15), top_r * 0.6, 0, max_depth)
    # A low crowning shelf over the trunk so the middle isn't hollow.
    t.add_clump(top + Vector((0, 0, 1.3 * scale)), 1.3 * scale, 0.55)
    centre = sum((c for c, _r, _q in t.clumps), Vector()) / len(t.clumps)
    crown_top = max(c.z + r for c, r, _q in t.clumps)
    for c, r, q in t.clumps:
        t.clump(c, r, centre, crown_top, q)
    builder.bm.faces.index_update()
    sphere = {f.index: (c.copy(), sq) for f, c, sq in t.sphere_faces}
    return len(t.clumps), sphere


def apply_clump_normals(ob, sphere):
    """Blossom faces get normals pointing out of their clump's centre (soft,
    ball-like shading); everything else keeps its normal."""
    me = ob.data
    corner = me.corner_normals
    normals = []
    for poly in me.polygons:
        info = sphere.get(poly.index)
        for li in poly.loop_indices:
            if info is None:
                normals.append(corner[li].vector.copy())
                continue
            c, squash = info
            d = me.vertices[me.loops[li].vertex_index].co - c
            d.z /= squash
            normals.append(d.normalized() if d.length > 1e-5 else Vector((0, 0, 1)))
    me.normals_split_custom_set(normals)
