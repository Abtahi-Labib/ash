"""
build_weapons.py - builds the weapon models (katana, sword, spear) and their
sheaths in Blender from code, exported as .glb into assets/weapons/models/.

    D:\\blender.exe --background --factory-startup --python tools/blender/build_weapons.py -- assets/weapons/models

Conventions (so Godot can mount them without fiddling):
  * Origin = where the hands grip the weapon.
  * The blade points along Blender +Y  (= Godot -Z, "forward").
  * Blade is thin along X, its width along Z (= Godot +Y, "up"); edge faces -Z.
  * Materials: M_Steel, M_Handle, M_Guard, M_Gold, M_Saya, M_Wood.
    Godot swaps them for assets/weapons/materials/*.tres (customisable colours).
Distances along the blade (from the grip) must match WeaponData.blade_start /
blade_end in data/weapons/*.tres — they are printed at the end.
"""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from bkit import Builder, Vector, material, reset, export_glb  # noqa: E402

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "assets/weapons/models"
os.makedirs(OUT, exist_ok=True)


def out(name):
    return os.path.abspath(os.path.join(OUT, name + ".glb"))


def mats():
    return dict(
        steel=material("M_Steel", (0.78, 0.8, 0.84), roughness=0.25, metallic=0.95),
        handle=material("M_Handle", (0.07, 0.05, 0.05)),
        guard=material("M_Guard", (0.06, 0.055, 0.05), metallic=0.6, roughness=0.5),
        gold=material("M_Gold", (0.65, 0.48, 0.22), metallic=0.8, roughness=0.4),
        saya=material("M_Saya", (0.05, 0.04, 0.04), roughness=0.35),
        wood=material("M_Wood", (0.22, 0.13, 0.07)),
    )


def blade(b, mat, y0, y1, width0, width1, thick, curve=0.0, segments=10, tip_len=0.05):
    """Blade as a chain of tapered segments from y0 to y1 along +Y.
    curve = how far (m) the tip rises along +Z (katana sori)."""
    pts = []
    for i in range(segments + 1):
        t = i / segments
        y = y0 + (y1 - tip_len - y0) * t
        z = curve * t * t
        w = width0 + (width1 - width0) * t
        pts.append((y, z, w))
    for (ya, za, wa), (yb, zb, wb) in zip(pts, pts[1:]):
        mid = Vector((0, (ya + yb) / 2, (za + zb) / 2))
        length = math.hypot(yb - ya, zb - za)
        ang = math.atan2(zb - za, yb - ya)
        b.box(mid, (thick, length + 0.002, (wa + wb) / 2), mat, rot=(ang, 0, 0))
    # Pointed tip (kissaki): a 4-sided cone narrowing to a point.
    yt, zt, wt = pts[-1]
    tip_dir = Vector((0, 1, 0.35 * curve / max(y1 - y0, 0.01) + 0.0)).normalized()
    b.tube(Vector((0, yt, zt)), Vector((0, yt, zt)) + tip_dir * tip_len, wt * 0.5, 0.001, mat, segments=4)


def katana():
    reset()
    m = mats()
    b = Builder("Katana")
    blade(b, m["steel"], 0.17, 0.97, 0.032, 0.027, 0.007, curve=0.035, segments=12, tip_len=0.06)
    b.box((0, 0.16, 0), (0.012, 0.03, 0.036), m["gold"])                      # habaki
    b.tube((0, 0.141, 0), (0, 0.149, 0), 0.042, 0.042, m["guard"], segments=10)  # tsuba (disc across the blade)
    b.box((0, 0.015, 0), (0.026, 0.26, 0.032), m["handle"])                   # tsuka
    for k in range(7):                                                         # ito wrap diamonds
        b.box((0, -0.1 + k * 0.035, 0), (0.028, 0.012, 0.034), m["guard"], rot=(0, math.pi / 4 * (k % 2), 0))
    b.box((0, -0.12, 0), (0.03, 0.02, 0.036), m["gold"])                      # kashira cap
    b.to_object()
    export_glb(out("katana"))


def katana_saya():
    reset()
    m = mats()
    b = Builder("KatanaSaya")
    blade(b, m["saya"], 0.0, 0.86, 0.045, 0.038, 0.022, curve=0.04, segments=10, tip_len=0.02)
    b.box((0, 0.0, 0), (0.026, 0.03, 0.05), m["gold"])                        # koiguchi
    b.box((0, 0.18, 0.0), (0.03, 0.03, 0.052), m["handle"])                   # sageo band
    b.to_object()
    export_glb(out("katana_saya"))


def sword():
    """Heavy straight double-edged sword: broad blade, square guard, long grip."""
    reset()
    m = mats()
    b = Builder("Sword")
    blade(b, m["steel"], 0.17, 0.94, 0.052, 0.04, 0.011, curve=0.0, segments=8, tip_len=0.09)
    b.box((0, 0.155, 0), (0.05, 0.035, 0.15), m["guard"])                     # square guard
    b.box((0, 0.155, 0), (0.054, 0.012, 0.155), m["gold"])
    b.box((0, 0.01, 0), (0.032, 0.27, 0.036), m["handle"])
    b.sphere((0, -0.14, 0), 0.03, m["gold"], subdiv=1)                        # pommel
    b.to_object()
    export_glb(out("sword"))


def sword_sheath():
    reset()
    m = mats()
    b = Builder("SwordSheath")
    blade(b, m["saya"], 0.0, 0.83, 0.07, 0.058, 0.026, curve=0.0, segments=4, tip_len=0.02)
    b.box((0, 0.0, 0), (0.034, 0.04, 0.078), m["gold"])
    b.box((0, 0.8, 0), (0.032, 0.05, 0.064), m["gold"])
    b.to_object()
    export_glb(out("sword_sheath"))


def spear():
    """Yari: long shaft, straight leaf blade. Grip (origin) sits 1.0 m from the butt."""
    reset()
    m = mats()
    b = Builder("Spear")
    b.tube((0, -1.0, 0), (0, 1.06, 0), 0.018, 0.016, m["wood"], segments=8)   # shaft
    b.tube((0, -1.02, 0), (0, -0.94, 0), 0.02, 0.02, m["gold"], segments=8)    # butt cap
    b.tube((0, 0.98, 0), (0, 1.07, 0), 0.022, 0.02, m["gold"], segments=8)    # collar
    for k in range(4):                                                          # grip wraps
        b.tube((0, -0.25 + k * 0.16, 0), (0, -0.19 + k * 0.16, 0), 0.02, 0.02, m["handle"], segments=8)
    # Leaf blade with a diamond cross-section (two crossed flat blades).
    blade(b, m["steel"], 1.06, 1.36, 0.034, 0.02, 0.008, segments=4, tip_len=0.05)
    blade(b, m["steel"], 1.06, 1.36, 0.008, 0.006, 0.02, segments=4, tip_len=0.05)
    b.to_object()
    export_glb(out("spear"))


if __name__ == "__main__":
    katana()
    katana_saya()
    sword()
    sword_sheath()
    spear()
    print("BLADES (grip -> start / end): katana 0.17-0.97, sword 0.17-0.94, spear 1.06-1.36")
    print("ALL_DONE")
