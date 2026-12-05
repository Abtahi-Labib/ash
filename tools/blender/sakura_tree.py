"""
sakura_tree.py - detailed cherry-blossom trees for the arena (used by
build_arena_props.py). Compared with the first version:
  * branches are smooth swept tubes along curved, gnarled paths (no straight
    cylinder pieces), with UVs for a tiling bark texture
  * a flared, lobed trunk base with roots curving into the ground
  * five levels of branching down to thin twigs
  * the canopy is many small blossom-card clusters along the outer branches,
    shaded darker inside / underneath (fake ambient occlusion) and lighter
    and pinker on top; optional weeping strands hanging from the outer branches
Cards use a 2x2 texture atlas (assets/arena/textures/blossom_atlas.png).
"""
import math

import bmesh
from mathutils import Vector, noise

TAU = math.tau


class Tree:
    def __init__(self, builder, mats, rng, scale):
        self.b = builder
        self.m = mats
        self.r = rng
        self.s = scale
        self.branches = []      # (points, radii, depth) for placing blossoms

    # ------------------------------------------------------------ geometry

    def sweep(self, pts, radii, sides, bark_bumps=0.0, flare=None, v_scale=0.6):
        """Smooth tube through pts with per-point radius. UV: u around, v along."""
        bm, uv, col = self.b.bm, self.b.uv, self.b.col
        mat = self.b.mat_index(self.m["bark"])
        rings = []
        prev_side = None
        v_len = 0.0
        vs = []
        for i, p in enumerate(pts):
            if i == 0:
                t = (pts[1] - pts[0]).normalized()
            elif i == len(pts) - 1:
                t = (pts[-1] - pts[-2]).normalized()
            else:
                t = (pts[i + 1] - pts[i - 1]).normalized()
            # Parallel-transport-ish frame (stable, no twisting flips).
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
                rad = radii[i]
                if flare is not None:
                    rad *= flare(i, a)
                if bark_bumps > 0.0:
                    rad *= 1.0 + bark_bumps * noise.noise(Vector((math.cos(a) * 2.0, math.sin(a) * 2.0, v_len * 3.0)))
                ring.append(bm.verts.new(p + (side * math.cos(a) + up * math.sin(a)) * rad))
            rings.append(ring)
        for i in range(len(rings) - 1):
            for k in range(sides):
                k2 = (k + 1) % sides
                f = bm.faces.new([rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]])
                f.material_index = mat
                f.smooth = True
                uvs = [(k / sides, vs[i] * v_scale), ((k + 1) / sides, vs[i] * v_scale),
                       ((k + 1) / sides, vs[i + 1] * v_scale), (k / sides, vs[i + 1] * v_scale)]
                for lp, u in zip(f.loops, uvs):
                    lp[uv].uv = (u[0] * max(1, round(radii[i] * 6)), u[1])
                    # Darker in crevices near the base, lighter toward the twigs.
                    shade = 0.75 + 0.25 * min(1.0, lp.vert.co.z / (6.0 * self.s))
                    lp[col] = (shade, shade, shade, 1.0)
        return rings

    def path(self, start, direction, length, segments, gnarl, droop, curl):
        """Curved path: the direction wanders a little each step and droops."""
        pts = [Vector(start)]
        d = Vector(direction).normalized()
        step = length / segments
        for i in range(segments):
            d = (d + Vector((self.r.uniform(-1, 1), self.r.uniform(-1, 1), self.r.uniform(-1, 1))) * gnarl
                 + Vector((0, 0, -droop)) + d.cross(Vector((0, 0, 1))) * curl).normalized()
            pts.append(pts[-1] + d * step)
        return pts

    # ------------------------------------------------------------ the tree

    def grow(self, start, direction, length, radius, depth, depth_max):
        segs = 9 if depth == 0 else (7 if depth < 3 else 5)
        pts = self.path(start, direction, length, segs,
                        gnarl=0.16 if depth == 0 else 0.24,
                        droop=0.0 if depth == 0 else 0.035 * depth,
                        curl=self.r.uniform(-0.08, 0.08))
        tip_r = radius * (0.55 if depth < depth_max else 0.25)
        radii = [radius + (tip_r - radius) * (i / (len(pts) - 1)) ** 0.8 for i in range(len(pts))]
        sides = 14 if depth == 0 else (10 if depth == 1 else (7 if depth < 3 else 5))
        flare = None
        if depth == 0:
            # Lobed, flared trunk base (the trunk of an old cherry tree).
            def flare(i, a):
                low = max(0.0, 1.0 - i / 3.0)
                return 1.0 + low * (0.55 + 0.25 * math.sin(a * 5.0 + 0.7))
        self.sweep(pts, radii, sides, bark_bumps=0.12 if depth <= 1 else 0.0, flare=flare)
        self.branches.append((pts, radii, depth))
        if depth >= depth_max:
            return
        # Children start along the upper part of this branch.
        n = 3 if depth == 0 else self.r.choice([2, 2, 3])
        base = self.r.uniform(0, TAU)
        for k in range(n):
            at = self.r.uniform(0.55, 0.95) if depth > 0 else self.r.uniform(0.6, 0.85)
            idx = min(len(pts) - 2, int(at * (len(pts) - 1)))
            p = pts[idx]
            d_parent = (pts[idx + 1] - pts[idx]).normalized()
            ang = base + k / n * TAU + self.r.uniform(-0.5, 0.5)
            horiz = Vector((math.cos(ang), math.sin(ang), 0.0))
            up_bias = 0.55 - 0.13 * depth
            nd = (d_parent * 0.45 + horiz * 0.9 + Vector((0, 0, up_bias))).normalized()
            child_len = length * self.r.uniform(0.6, 0.78)
            child_r = radii[idx] * self.r.uniform(0.55, 0.7)
            self.grow(p, nd, child_len, child_r, depth + 1, depth_max)
        # The branch itself continues a little past its children (tapered tip).

    def roots(self):
        for i in range(7):
            a = i / 7 * TAU + self.r.uniform(-0.25, 0.25)
            start = Vector((math.cos(a) * 0.35, math.sin(a) * 0.35, 0.9)) * self.s
            end = Vector((math.cos(a) * 2.3, math.sin(a) * 2.3, -0.25)) * self.s
            mid = start.lerp(end, 0.45) + Vector((0, 0, 0.25 * self.s))
            pts = [start.lerp(mid, t / 3) for t in range(3)] + [mid.lerp(end, t / 3) for t in range(1, 4)]
            radii = [(0.42 - 0.34 * (j / (len(pts) - 1))) * self.s for j in range(len(pts))]
            self.sweep(pts, radii, 8, bark_bumps=0.1)

    # ------------------------------------------------------------ blossoms

    def card(self, center, size, normal, color, quadrant):
        side = normal.cross(Vector((0.31, 0.71, 0.23))).normalized()
        up = normal.cross(side).normalized()
        u0, v0 = (0.0 if quadrant % 2 == 0 else 0.5), (0.0 if quadrant < 2 else 0.5)
        self.b.quad(center, side * size * 0.5, up * size * 0.5, self.m["blossom"], color=color,
                    uv_rect=(u0, v0, u0 + 0.5, v0 + 0.5))

    def blossoms(self, density, weeping):
        """Clusters along every branch of depth >= 2 plus all tips."""
        all_pts = [p for pts, _r, _d in self.branches for p in pts]
        centre = sum(all_pts, Vector()) / len(all_pts)
        top = max(p.z for p in all_pts)
        count = 0
        for pts, radii, depth in self.branches:
            if depth < 2:
                continue
            for i, p in enumerate(pts):
                if i == 0 or self.r.random() > density * (0.45 + 0.12 * depth):
                    continue
                count += self.cluster(p, centre, top, small=depth >= 4)
            if weeping and depth >= 3 and self.r.random() < 0.55:
                count += self.strand(pts[-1], centre, top)
        return count

    def cluster(self, p, centre, top, small):
        n = self.r.randint(2, 4)
        out = (p - centre)
        out.z *= 0.5
        out = out.normalized() if out.length > 1e-4 else Vector((0, 0, 1))
        for _ in range(n):
            c = p + out * self.r.uniform(0.05, 0.35) * self.s + Vector((
                self.r.uniform(-1, 1), self.r.uniform(-1, 1), self.r.uniform(-0.5, 1))) * 0.35 * self.s
            size = self.r.uniform(0.55, 1.0) * (0.75 if small else 1.0) * self.s
            normal = (out * 0.6 + Vector((self.r.uniform(-1, 1), self.r.uniform(-1, 1), self.r.uniform(-0.3, 1)))).normalized()
            self.card(c, size, normal, self.shade(c, centre, top), self.r.randrange(4))
        return n

    def strand(self, start, centre, top):
        """Weeping strand: a few cards hanging down from a branch end."""
        n = self.r.randint(3, 6)
        p = start.copy()
        for i in range(n):
            p = p + Vector((self.r.uniform(-0.08, 0.08), self.r.uniform(-0.08, 0.08), -0.45)) * self.s
            out = (p - centre)
            out.z = 0
            normal = (out.normalized() if out.length > 1e-4 else Vector((1, 0, 0)))
            self.card(p, self.r.uniform(0.45, 0.7) * self.s, normal, self.shade(p, centre, top), self.r.choice([1, 3]))
        return n

    def shade(self, c, centre, top):
        """Lighter / pinker on top and outside, darker inside and underneath."""
        height = max(0.0, min(1.0, (c.z - centre.z + 2.0 * self.s) / (top - centre.z + 2.0 * self.s)))
        outside = max(0.0, min(1.0, (c - centre).length / (5.0 * self.s)))
        light = 0.55 + 0.3 * height + 0.15 * outside
        pink = self.r.uniform(0.62, 0.84)
        return (1.0 * light, pink * light, (pink + 0.08) * light)


def build(builder, mats, rng, scale=1.0, depth_max=5, lean=(0.28, 0.0), trunk_len=5.4, trunk_radius=0.75,
          density=1.0, weeping=False):
    t = Tree(builder, mats, rng, scale)
    t.roots()
    t.grow(Vector((0, 0, 0)), Vector((lean[0], lean[1], 1.0)), trunk_len * scale, trunk_radius * scale, 0, depth_max)
    cards = t.blossoms(density, weeping)
    return cards
