"""
env_props.py - the arena's landscape, in the same stylized look as the
sakura trees (used by build_arena_props.py):
  mountains()  three layered ranges around the arena with soft ridged peaks and
               one tall Fuji-like summit; lighter / hazier further away
  terrain()    rolling grassy ground from the edge of the courtyard out to the
               mountains (flattened under the pagoda hill and the waterfall)
  rocks()      smooth weathered boulders with mossy tops and dark bases
  rock_hill()  the pagoda's hill as stacked rocky terraces with a flat top
All vertex-coloured (materials M_Mountain, M_Terrain, M_Rock use the colours).
Blender is Z-up; Godot position (x, z) = Blender (x, -y).
"""
import math

import bmesh
from mathutils import Matrix, Vector, noise

TAU = math.tau

# Places that must stay flat (Godot x, z, radius): pagoda hill, waterfall cliff + pool.
FLAT_ZONES = [(11.0, -36.0, 19.0), (-3.0, -50.0, 23.0)]


def fbm(p, octaves=4, ridged=False):
    total, amp, freq, norm = 0.0, 1.0, 1.0, 0.0
    for _ in range(octaves):
        n = noise.noise(p * freq)
        if ridged:
            n = 1.0 - abs(n) * 1.6
        total += n * amp
        norm += amp
        amp *= 0.5
        freq *= 2.03
    return total / norm


def _paint(bm, col_layer, faces, color_fn):
    for f in faces:
        f.smooth = True
        for lp in f.loops:
            lp[col_layer] = (*color_fn(lp.vert.co), 1.0)


def _grid(b, rows, mat, color_fn):
    """Quads between consecutive rows of verts (each row a closed loop)."""
    bm = b.bm
    vrows = [[bm.verts.new(p) for p in row] for row in rows]
    faces = []
    n = len(rows[0])
    for a, c in zip(vrows, vrows[1:]):
        for k in range(n):
            k2 = (k + 1) % n
            faces.append(bm.faces.new([a[k], a[k2], c[k2], c[k]]))
    idx = b.mat_index(mat)
    for f in faces:
        f.material_index = idx
    _paint(bm, b.col, faces, color_fn)
    return faces


# ---------------------------------------------------------------- mountains

def mountain_ranges(b, mat):
    layers = [  # distance, depth, base height, peak height, haze (0 near .. 1 far)
        (95.0, 26.0, 8.0, 26.0, 0.0),
        (140.0, 34.0, 14.0, 42.0, 0.45),
        (195.0, 45.0, 20.0, 60.0, 0.85),
    ]
    segs = 360
    for li, (dist, depth, base_h, peak_h, haze) in enumerate(layers):
        seed = Vector((li * 17.3, li * 5.1, li * 9.7))
        heights = []
        for k in range(segs):
            a = k / segs * TAU
            p = Vector((math.cos(a), math.sin(a), 0)) * 3.0 + seed
            h = base_h + peak_h * max(0.0, fbm(p, 5, ridged=True) * 0.9 - 0.05)
            # One tall, smooth, Fuji-like cone in the far layer, behind the waterfall.
            if li == 2:
                # Gentle, wide slopes that steepen near the top (like Mount Fuji).
                fuji = math.exp(-((a - 1.62) / 0.22) ** 2)
                h = max(h, 22 + 52 * fuji ** 2.2)
            heights.append(h)
        # Cross-section of the range: many rows so the slopes are smooth, with
        # gullies (noise down the slope) so they don't look like folded paper.
        rows = []
        steps = 14
        for j in range(steps + 1):
            off = -1.0 + 2.0 * j / steps
            hk = max(0.0, math.cos(off * math.pi * 0.5)) ** 1.3
            row = []
            for k in range(segs):
                a = k / segs * TAU
                r = dist + off * depth
                gully = 1.0 + 0.18 * fbm(Vector((math.cos(a) * 9.0, math.sin(a) * 9.0, off * 2.0)) + seed, 3)
                row.append(Vector((math.cos(a) * r, math.sin(a) * r, heights[k] * hk * gully - 3.0)))
            rows.append(row)

        def color(co, haze=haze, top=max(heights)):
            t = max(0.0, min(1.0, (co.z + 3.0) / max(top, 1.0)))
            near = Vector((0.36, 0.27, 0.3)).lerp(Vector((0.62, 0.48, 0.5)), t)      # dusky slopes, light ridges
            far = Vector((0.78, 0.62, 0.62))                                           # sunset haze
            c = near.lerp(far, haze)
            return (c.x, c.y, c.z)

        _grid(b, rows, mat, color)


# ---------------------------------------------------------------- terrain

def terrain_height(x, z):
    """Ground height at Godot (x, z): flat courtyard, rolling hills further out."""
    r = math.hypot(x, z)
    rise = max(0.0, min(1.0, (r - 30.0) / 30.0))
    rise = rise * rise * (3 - 2 * rise)
    hills = (fbm(Vector((x * 0.025, z * 0.025, 3.1)), 4) * 0.5 + 0.5) * 6.0
    far = max(0.0, (r - 60.0) / 60.0) * 9.0
    h = rise * (hills + far) - 0.15
    for zx, zz, zr in FLAT_ZONES:
        d = math.hypot(x - zx, z - zz)
        k = max(0.0, min(1.0, (d - zr) / 12.0))
        h *= k * k * (3 - 2 * k)
    return h


def terrain(b, mat):
    rings = 34
    segs = 96
    rows = []
    for i in range(rings + 1):
        t = i / rings
        r = 24.0 + (125.0 - 24.0) * (t ** 1.6)
        row = []
        for k in range(segs):
            a = k / segs * TAU
            x, z = math.cos(a) * r, math.sin(a) * r
            row.append(Vector((x, -z, terrain_height(x, z))))
        rows.append(row)

    def color(co):
        x, z = co.x, -co.y
        r = math.hypot(x, z)
        grass = Vector((0.36, 0.38, 0.2)).lerp(Vector((0.5, 0.46, 0.24)), fbm(Vector((x * 0.06, z * 0.06, 7.0)), 3) * 0.5 + 0.5)
        earth = Vector((0.3, 0.22, 0.17))
        near = max(0.0, min(1.0, (r - 26.0) / 8.0))          # earth at the courtyard edge -> grass
        c = earth.lerp(grass, near)
        petals = max(0.0, fbm(Vector((x * 0.12, z * 0.12, 2.0)), 3) - 0.15) * 1.6 * max(0.0, 1.0 - (r - 30.0) / 50.0)
        c = c.lerp(Vector((0.85, 0.6, 0.66)), min(0.6, petals))
        haze = max(0.0, min(1.0, (r - 70.0) / 55.0))
        c = c.lerp(Vector((0.6, 0.47, 0.45)), haze * 0.5)
        return (c.x, c.y, c.z)

    _grid(b, rows, mat, color)


# ---------------------------------------------------------------- rocks

def boulder(b, mat, centre, size, seed, flat=0.7, moss=True):
    """Smooth weathered boulder: layered noise, flat bottom, mossy top."""
    bm = b.bm
    m = Matrix.Translation(Vector(centre)) @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    res = bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0, matrix=m)
    c = Vector(centre)
    off = Vector((seed * 3.1, seed * 1.7, seed * 2.3))
    for v in res["verts"]:
        n = (v.co - c).normalized()
        d = 0.22 * fbm(n * 1.4 + off, 3) + 0.06 * noise.noise(n * 6.0 + off)
        # Slightly chiselled: flatten into broad facets.
        v.co = c + (v.co - c) * (1.0 + d)
        if v.co.z < c.z - size[2] * flat:
            v.co.z = c.z - size[2] * flat + (v.co.z - (c.z - size[2] * flat)) * 0.15
    faces = set()
    for v in res["verts"]:
        faces.update(v.link_faces)
    idx = b.mat_index(mat)

    def color(co):
        up = max(0.0, min(1.0, (co.z - c.z) / size[2] + 0.2))
        stone = Vector((0.52, 0.48, 0.45)) * (0.85 + 0.3 * (fbm(co * 1.5 + off, 2) * 0.5 + 0.5))
        dark = stone * 0.55
        col = dark.lerp(stone, min(1.0, up * 1.4))
        if moss and up > 0.65:
            col = col.lerp(Vector((0.3, 0.36, 0.17)), min(1.0, (up - 0.65) * 2.6))
        return (col.x, col.y, col.z)

    for f in faces:
        f.material_index = idx
    _paint(bm, b.col, faces, color)


def rock_cluster(b, mat, seed, rng):
    """A main boulder with two or three smaller ones leaning on it."""
    boulder(b, mat, (0, 0, 0.55), (1.3, 1.0, 0.85), seed)
    for i in range(rng.randint(2, 3)):
        a = rng.uniform(0, TAU)
        s = rng.uniform(0.35, 0.65)
        boulder(b, mat, (math.cos(a) * 1.3, math.sin(a) * 1.1, s * 0.5), (s * 1.2, s, s * 0.8), seed + i + 1)


def hill(b, mat, rng):
    """Pagoda hill: stacked rocky terraces, flat mossy top at z ~ 5.5."""
    layers = [(0.6, 17.0, 14.0, 2.2), (2.4, 14.0, 11.5, 2.0), (4.2, 11.0, 9.0, 1.7), (5.3, 9.5, 8.0, 0.8)]
    for i, (z, rx, ry, h) in enumerate(layers):
        boulder(b, mat, (0, 0, z), (rx, ry, h), 40 + i, flat=0.9, moss=True)
    for i in range(9):
        a = rng.uniform(0, TAU)
        s = rng.uniform(1.0, 2.2)
        boulder(b, mat, (math.cos(a) * 15.5, math.sin(a) * 12.5, s * 0.5), (s * 1.3, s, s * 0.9), 60 + i)
