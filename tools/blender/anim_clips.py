"""
anim_clips.py - the samurai's animation clips, keyed by code on the rig made
in build_character.py. Each clip is a function of the phase p (0..1) that
returns bone rotations given around ARMATURE axes (easy to think about):

    X = right   -> +angle on X: legs swing forward, spine leans BACK
    Y = forward -> +angle on Y: top of a bone tilts to the right (+X)
    Z = up      -> +angle on Z: turn left (counter-clockwise from above)

After posing each keyframe the hips are moved up / down so the feet (or, for
kneeling and lying, the lowest point of the body) touch the ground: no
floating, no sinking. Arms are NOT keyed (Godot's arm IK holds the sword),
except in `death` where the arms go limp and the sword is dropped.

Clip                 loop  seconds  notes
idle                 yes   2.0      fighting stance, breathing
walk_f / walk_b      yes   0.8      locked-on footwork (forward / back)
walk_l / walk_r      yes   0.8      side steps
run                  yes   0.62     free running
dodge                no    0.45     low crouch dash
hit                  no    0.4      knocked back
broken               yes   2.0      down on one knee (posture broken / finisher victim)
death                no    1.6      knees give way, falls forward
bow                  no    1.6      bow at the start of a round
victory              yes   2.0      standing tall
atk_light/heavy/thrust/spin/dash  no  body of an attack (strike at p = 0.42)
guard                yes   2.0      low guard while blocking / parrying
dodge_f/b/l/r        no    0.45     dash in each direction
hit_heavy            no    0.6      big stagger from heavy hits
Speeds (metres per second at speed 1.0) are printed so Godot can match the
play speed to how fast the fighter really moves.
"""
import math

import bpy
from mathutils import Matrix, Quaternion, Vector

X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
FPS = 30
LEG_BONES = ["thigh.R", "shin.R", "foot.R", "thigh.L", "shin.L", "foot.L"]
BODY_BONES = ["hips", "spine", "chest", "neck", "head"] + LEG_BONES
ARM_BONES = [f"{b}.{s}" for s in ("R", "L") for b in ("shoulder", "upper_arm", "forearm", "hand")]

# ---------------------------------------------------------------- posing


def _local_quat(pb, rots):
    """Rotations [(axis, degrees)] around armature axes -> pose quaternion."""
    rest = pb.bone.matrix_local.to_3x3()
    q = Quaternion()
    for axis, deg in rots:
        q = Quaternion(axis, math.radians(deg)) @ q
    m = rest.inverted() @ q.to_matrix() @ rest
    return m.to_quaternion()


def apply_pose(rig, pose):
    for pb in rig.pose.bones:
        pb.rotation_mode = 'QUATERNION'
        pb.rotation_quaternion = _local_quat(pb, pose.get(pb.name, []))
        pb.location = (0, 0, 0)
    hips = rig.pose.bones["hips"]
    off = pose.get("_hips_offset", Vector((0, 0, 0)))
    hips.location = hips.bone.matrix_local.to_3x3().inverted() @ Vector(off)
    bpy.context.view_layer.update()


def ground(rig, mode):
    """Move the hips so the body touches the floor (z = 0)."""
    pbs = rig.pose.bones
    if mode in ("feet", "lift"):
        dz = min(min(pbs[f"foot.{s}"].head.z - 0.09, pbs[f"foot.{s}"].tail.z - 0.02) for s in ("R", "L"))
        if mode == "lift":
            dz = min(dz, 0.0)   # only lift feet out of the floor; running has moments in the air
    else:   # lowest point of any leg / body bone, with a body radius
        pts = []
        for n in BODY_BONES + (ARM_BONES if mode == "all_arms" else []):
            pb = pbs[n]
            r = 0.05 if n.startswith(("foot", "shin", "hand", "forearm")) else 0.09
            pts += [pb.head.z - r, pb.tail.z - r]
        dz = min(pts)
    hips = pbs["hips"]
    world = hips.bone.matrix_local.to_3x3() @ Vector(hips.location)
    world.z -= dz
    hips.location = hips.bone.matrix_local.to_3x3().inverted() @ world
    bpy.context.view_layer.update()


def key_clip(rig, name, seconds, pose_fn, ground_mode="feet", loop=True, arms=False, step=2):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    if rig.animation_data is None:
        rig.animation_data_create()
    rig.animation_data.action = act
    frames = max(2, round(seconds * FPS))
    marks = list(range(0, frames, step)) + [frames]
    bones = BODY_BONES + (ARM_BONES if arms else [])
    for f in marks:
        p = 0.0 if (loop and f == frames) else f / frames   # loops end exactly where they start
        apply_pose(rig, pose_fn(p))
        ground(rig, ground_mode)
        for n in bones:
            rig.pose.bones[n].keyframe_insert("rotation_quaternion", frame=f)
        rig.pose.bones["hips"].keyframe_insert("location", frame=f)
    act.use_frame_range = True
    act.frame_start = 0
    act.frame_end = frames
    print("CLIP %-8s %5.2f s  %3d frames  loop=%s" % (name, seconds, frames, loop))
    return act


# ---------------------------------------------------------------- helpers

def legs_stance():
    """The samurai fighting stance: right foot forward, knees bent, low hips."""
    return {
        "thigh.R": [(X, 20), (Y, -4)], "shin.R": [(X, -30)], "foot.R": [(X, 10)],
        "thigh.L": [(X, -10), (Y, 4)], "shin.L": [(X, -24)], "foot.L": [(X, 26)],
        "hips": [(Z, -8)], "spine": [(Z, 4)], "chest": [(Z, 4)],
    }


def merge(*poses):
    out = {}
    for pose in poses:
        for k, v in pose.items():
            if k == "_hips_offset":
                out[k] = out.get(k, Vector((0, 0, 0))) + v
            else:
                out[k] = out.get(k, []) + list(v)
    return out


def ease(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    """Blend two poses (same bones / axes order not required)."""
    out = {}
    for k in set(a) | set(b):
        if k == "_hips_offset":
            out[k] = a.get(k, Vector()).lerp(b.get(k, Vector()), t)
            continue
        acc = {}
        for axis, deg in a.get(k, []):
            acc[tuple(axis)] = acc.get(tuple(axis), 0.0) + deg * (1 - t)
        for axis, deg in b.get(k, []):
            acc[tuple(axis)] = acc.get(tuple(axis), 0.0) + deg * t
        out[k] = [(Vector(ax), d) for ax, d in acc.items()]
    return out


def gait(p, amp, knee, lean, sway, yaw, direction=1.0):
    """Forward / backward walking or running cycle (direction -1 = backwards)."""
    ph = p * math.tau * direction
    pose = {"spine": [(X, -lean)], "chest": [(X, -lean * 0.4)], "neck": [(X, lean * 1.2)]}
    for s, off in (("R", 0.0), ("L", math.pi)):
        a = ph + off
        th = amp * math.sin(a)
        swing = max(0.0, math.cos(a) * direction) ** 1.4      # leg travelling forward -> knee up
        kn = -(knee * 0.18 + knee * swing)
        ft = -(th + kn) * 0.85 + 10 * math.sin(a) * direction
        pose[f"thigh.{s}"] = [(X, th)]
        pose[f"shin.{s}"] = [(X, kn)]
        pose[f"foot.{s}"] = [(X, ft)]
    pose["hips"] = [(Z, yaw * math.sin(ph)), (Y, sway * math.sin(ph))]
    pose["chest"] += [(Z, -yaw * 1.3 * math.sin(ph))]
    pose["_hips_offset"] = Vector((0, 0, -0.015 * abs(math.cos(ph))))
    return pose


def side_step(p, side):
    """Sideways footwork. side = +1 moves right, -1 moves left."""
    ph = p * math.tau
    pose = merge(legs_stance(), {})
    for s, off in (("R", 0.0), ("L", math.pi)):
        a = ph + off
        swing = max(0.0, math.cos(a))
        out = -side * 13 * math.sin(a)       # rotation about Y: negative moves the foot to +X
        pose[f"thigh.{s}"] = pose.get(f"thigh.{s}", []) + [(Y, out), (X, 14 * swing)]
        pose[f"shin.{s}"] = pose.get(f"shin.{s}", []) + [(X, -26 * swing)]
        pose[f"foot.{s}"] = pose.get(f"foot.{s}", []) + [(X, 10 * swing)]
    pose["hips"] = pose.get("hips", []) + [(Y, side * 4 * math.sin(ph * 2))]
    pose["chest"] = pose.get("chest", []) + [(Y, -side * 3)]
    return pose


def breathe(p, amount=1.5):
    b = math.sin(p * math.tau)
    return {"chest": [(X, amount * b)], "neck": [(X, -amount * 0.6 * b)]}


# ---------------------------------------------------------------- clips

def idle(p):
    return merge(legs_stance(), breathe(p), {"_hips_offset": Vector((0, 0, -0.005 * math.sin(p * math.tau)))})


def walk_f(p):
    return merge(gait(p, 26, 40, 5, 3, 7), {"hips": [(Z, -6)], "chest": [(Z, 6)]})


def walk_b(p):
    return merge(gait(p, 20, 32, -2, 3, 5, direction=-1.0), {"hips": [(Z, -6)], "chest": [(Z, 6)]})


def walk_r(p):
    return side_step(p, 1.0)


def walk_l(p):
    return side_step(p, -1.0)


def run(p):
    return gait(p, 40, 75, 14, 4, 10)


def dodge(p):
    crouch = merge({
        "thigh.R": [(X, 50), (Y, -8)], "shin.R": [(X, -85)], "foot.R": [(X, 30)],
        "thigh.L": [(X, 25), (Y, 10)], "shin.L": [(X, -95)], "foot.L": [(X, 60)],
        "spine": [(X, -22)], "chest": [(X, -10)], "neck": [(X, 20)], "hips": [(Z, -10)],
    })
    t = ease(p / 0.25) if p < 0.25 else (1.0 if p < 0.55 else 1.0 - ease((p - 0.55) / 0.45))
    return mix(legs_stance(), crouch, t)


def hit(p):
    t = ease(p / 0.2) if p < 0.2 else 1.0 - ease((p - 0.2) / 0.8)
    knocked = merge(legs_stance(), {
        "spine": [(X, 16)], "chest": [(X, 10), (Z, 8)], "neck": [(X, -18)], "head": [(Y, 8)],
        "shin.R": [(X, -15)], "shin.L": [(X, -15)], "thigh.R": [(X, 6)], "thigh.L": [(X, 6)],
    })
    return mix(legs_stance(), knocked, t)


def kneel_pose(p=0.0):
    heave = math.sin(p * math.tau)
    return {
        "thigh.L": [(X, 84), (Y, 6)], "shin.L": [(X, -92)], "foot.L": [(X, 8)],
        "thigh.R": [(X, 4), (Y, -6)], "shin.R": [(X, -96)], "foot.R": [(X, -30)],
        "hips": [(Z, -6)], "spine": [(X, -22 - 2 * heave)], "chest": [(X, -12 - 3 * heave)],
        "neck": [(X, -14)], "head": [(X, -10), (Y, 4)],
    }


def broken(p):
    return kneel_pose(p)


def death(p):
    stance = legs_stance()
    buckle = merge({"thigh.R": [(X, 30)], "shin.R": [(X, -60)], "thigh.L": [(X, 20)], "shin.L": [(X, -60)],
                    "spine": [(X, -20)], "chest": [(X, -10)], "neck": [(X, -10)]})
    knees = {"thigh.R": [(X, 6)], "shin.R": [(X, -100)], "foot.R": [(X, -20)],
             "thigh.L": [(X, 6)], "shin.L": [(X, -100)], "foot.L": [(X, -20)],
             "spine": [(X, -30)], "chest": [(X, -15)], "neck": [(X, -20)], "head": [(X, -10)]}
    lying = {"hips": [(X, -84), (Z, 12)], "thigh.R": [(X, -4), (Y, -6)], "shin.R": [(X, -8)], "foot.R": [(X, -40)],
             "thigh.L": [(X, -10), (Y, 8)], "shin.L": [(X, -20)], "foot.L": [(X, -40)],
             "spine": [(X, 4)], "chest": [(X, 2)], "neck": [(X, 12), (Z, 30)], "head": [(Z, 20)]}
    limp = {}
    for s, sg in (("R", 1), ("L", -1)):
        limp[f"upper_arm.{s}"] = [(Y, sg * 35)]
        limp[f"forearm.{s}"] = [(X, -20)]
    if p < 0.18:
        pose = mix(stance, buckle, ease(p / 0.18))
    elif p < 0.42:
        pose = mix(buckle, knees, ease((p - 0.18) / 0.24))
    elif p < 0.72:
        pose = mix(knees, lying, ease((p - 0.42) / 0.30) ** 1.6)
    else:
        pose = lying
    return merge(pose, {k: [(ax, d * ease(p / 0.4)) for ax, d in v] for k, v in limp.items()})


def bow(p):
    t = ease(p / 0.35) if p < 0.35 else (1.0 if p < 0.65 else 1.0 - ease((p - 0.65) / 0.35))
    standing = {"thigh.R": [(X, 2)], "shin.R": [(X, -4)], "thigh.L": [(X, 2)], "shin.L": [(X, -4)]}
    bowed = merge(standing, {"thigh.R": [(X, 10)], "thigh.L": [(X, 10)],
                             "spine": [(X, -22)], "chest": [(X, -14)], "neck": [(X, -14)], "head": [(X, -6)]})
    return mix(standing, bowed, t)


def victory(p):
    return merge({"thigh.R": [(Y, -6), (X, 2)], "shin.R": [(X, -4)], "thigh.L": [(Y, 6), (X, 2)], "shin.L": [(X, -4)],
                  "chest": [(X, 6)], "neck": [(X, -4)], "head": [(X, 8)]}, breathe(p, 2.5))


# ---------------------------------------------------------------- combat body motion
# The sword itself is swung by the game (attack data + arm IK); these clips
# move the LEGS, HIPS and SPINE so every attack, guard and dodge uses the whole
# body. The game plays them in step with the attack: the strike happens at
# p = STRIKE_AT of each attack clip.

STRIKE_AT = 0.42


def _phase_mix(p, rest, coil, hit):
    """rest -> coil (wind-up) -> hit (strike, held) -> back to rest."""
    if p < 0.35:
        return mix(rest, coil, ease(p / 0.35))
    if p < 0.5:
        return mix(coil, hit, ease((p - 0.35) / 0.15))
    if p < 0.7:
        return hit
    return mix(hit, rest, ease((p - 0.7) / 0.3))


def attack_body(p, step, depth, lean, twist, counter=0.6):
    rest = legs_stance()
    coil = merge(legs_stance(), {"hips": [(Z, twist)], "chest": [(Z, -twist * counter)], "spine": [(X, 3)],
                                 "thigh.L": [(X, -4)], "shin.L": [(X, -10)], "foot.L": [(X, 8)]})
    hit = merge(legs_stance(), {
        "thigh.R": [(X, step)], "shin.R": [(X, -step * 1.1)], "foot.R": [(X, step * 0.3)],
        "thigh.L": [(X, -step * 0.6)], "shin.L": [(X, -depth)], "foot.L": [(X, depth * 0.8 + step * 0.3)],
        "hips": [(Z, -twist)], "chest": [(Z, twist * counter)], "spine": [(X, -lean)], "neck": [(X, lean * 0.6)]})
    return _phase_mix(p, rest, coil, hit)


def atk_light(p):
    return attack_body(p, 12, 10, 5, 12)


def atk_heavy(p):
    return attack_body(p, 22, 24, 9, 18)


def atk_thrust(p):
    return attack_body(p, 30, 16, 10, 4)


def atk_spin(p):
    return attack_body(p, 10, 18, 4, 40, counter=0.8)


def atk_dash(p):
    return attack_body(p, 40, 32, 13, 8)


def guard(p):
    return merge(legs_stance(), {"thigh.R": [(X, 6)], "shin.R": [(X, -14)], "thigh.L": [(X, 4)], "shin.L": [(X, -16)],
                                 "spine": [(X, 3)], "hips": [(Z, -6)]}, breathe(p, 1.0))


def _hold(p, a=0.25, b=0.55):
    return ease(p / a) if p < a else (1.0 if p < b else 1.0 - ease((p - b) / (1.0 - b)))


def dodge_dir(p, d):
    """Low dash in a direction: d = (side, forward), e.g. (0, -1) = back."""
    side, fwd = d
    pose = {
        "thigh.R": [(X, 30 + 15 * fwd), (Y, -18 * side)], "shin.R": [(X, -70)], "foot.R": [(X, 30)],
        "thigh.L": [(X, 10 - 25 * max(0, -fwd)), (Y, -18 * side)], "shin.L": [(X, -75)], "foot.L": [(X, 45)],
        "hips": [(Y, 8 * side), (Z, -6)], "spine": [(X, -14 * max(fwd, 0) + 8 * max(-fwd, 0)), (Y, -10 * side)],
        "neck": [(X, 10)],
    }
    return mix(legs_stance(), merge(legs_stance(), pose), _hold(p))


def dodge_f(p):
    return dodge_dir(p, (0, 1))


def dodge_b(p):
    return dodge_dir(p, (0, -1))


def dodge_l(p):
    return dodge_dir(p, (-1, 0))


def dodge_r(p):
    return dodge_dir(p, (1, 0))


def hit_heavy(p):
    t = ease(p / 0.18) if p < 0.18 else 1.0 - ease((p - 0.18) / 0.82)
    knocked = merge(legs_stance(), {
        "spine": [(X, 26)], "chest": [(X, 14), (Z, -12)], "neck": [(X, -24)], "head": [(Y, -10)],
        "thigh.L": [(X, -22)], "shin.L": [(X, -30)], "foot.L": [(X, 30)],
        "thigh.R": [(X, 10)], "shin.R": [(X, -25)]})
    return mix(legs_stance(), knocked, t)


CLIPS = [
    # name, seconds, fn, ground, loop, arms
    ("idle", 2.0, idle, "feet", True, False),
    ("walk_f", 0.8, walk_f, "feet", True, False),
    ("walk_b", 0.8, walk_b, "feet", True, False),
    ("walk_l", 0.8, walk_l, "feet", True, False),
    ("walk_r", 0.8, walk_r, "feet", True, False),
    ("run", 0.62, run, "feet", True, False),
    ("dodge", 0.45, dodge, "feet", False, False),
    ("hit", 0.4, hit, "feet", False, False),
    ("broken", 2.0, broken, "all", True, False),
    ("death", 1.6, death, "all_arms", False, True),
    ("bow", 1.6, bow, "feet", False, False),
    ("victory", 2.0, victory, "feet", True, False),
    ("atk_light", 0.7, atk_light, "feet", False, False),
    ("atk_heavy", 1.1, atk_heavy, "feet", False, False),
    ("atk_thrust", 0.8, atk_thrust, "feet", False, False),
    ("atk_spin", 1.0, atk_spin, "feet", False, False),
    ("atk_dash", 0.6, atk_dash, "feet", False, False),
    ("guard", 2.0, guard, "feet", True, False),
    ("dodge_f", 0.45, dodge_f, "feet", False, False),
    ("dodge_b", 0.45, dodge_b, "feet", False, False),
    ("dodge_l", 0.45, dodge_l, "feet", False, False),
    ("dodge_r", 0.45, dodge_r, "feet", False, False),
    ("hit_heavy", 0.6, hit_heavy, "feet", False, False),
]


def stride_speed(seconds, amp_deg, leg=0.86):
    """Rough ground speed of a gait at speed 1.0: 2 steps per cycle."""
    step = 2.0 * leg * math.sin(math.radians(amp_deg))
    return 2.0 * step / seconds


def build_all(rig):
    acts = [key_clip(rig, name, sec, fn, gm, loop, arms) for name, sec, fn, gm, loop, arms in CLIPS]
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        pb.rotation_quaternion = Quaternion()
        pb.location = (0, 0, 0)
    print("SPEED walk_f %.2f m/s  walk_b %.2f  run %.2f" % (
        stride_speed(0.8, 26), stride_speed(0.8, 20), stride_speed(0.62, 40)))
    return acts
