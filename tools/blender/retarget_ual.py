"""
retarget_ual.py - copies animations from Quaternius' Universal Animation Library
(free "Standard" pack, CC0, downloaded into assets/characters/quaternius) onto
our samurai rig, replacing some of the code-made clips with natural motion.
Called by build_character.py when the pack is present; skipped otherwise.

How it works, per frame and per bone:
  1. read the Quaternius bone's world orientation in that frame
  2. turn it 180 degrees (their characters face -Y, ours face +Y)
  3. give our bone the same world orientation, corrected once at rest so the
     bone DIRECTIONS match (their rest pose is a T-pose, ours an A-pose)
  4. convert to our bone's local rotation; hips also copy the up/down motion
Then anim_clips.ground() plants the feet again (bodies differ a little).
The sword arms are driven by IK in the game, so arm motion mostly matters for
the death clip.
"""
import math
import os

import bpy
from mathutils import Matrix, Quaternion, Vector

UAL_GLB = os.path.join("assets", "characters", "quaternius", "Universal Animation Library[Standard]",
                       "Unreal-Godot", "UAL1_Standard.glb")

# our bone -> their bone
BONE_MAP = {
    "hips": "pelvis", "spine": "spine_01", "chest": "spine_03", "neck": "neck_01", "head": "Head",
    "shoulder.L": "clavicle_l", "upper_arm.L": "upperarm_l", "forearm.L": "lowerarm_l", "hand.L": "hand_l",
    "shoulder.R": "clavicle_r", "upper_arm.R": "upperarm_r", "forearm.R": "lowerarm_r", "hand.R": "hand_r",
    "thigh.L": "thigh_l", "shin.L": "calf_l", "foot.L": "foot_l",
    "thigh.R": "thigh_r", "shin.R": "calf_r", "foot.R": "foot_r",
}

# our clip name -> (their action, ground mode, loop)
CLIP_MAP = {
    "idle": ("Sword_Idle", "feet", True),
    "walk_f": ("Walk_Loop", "feet", True),
    "run": ("Jog_Fwd_Loop", "lift", True),
    "hit": ("Hit_Chest", "feet", False),
    "hit_heavy": ("Hit_Head", "feet", False),
    "death": ("Death01", "all_arms", False),
}

TURN = Matrix.Rotation(math.pi, 3, 'Z')   # their -Y forward -> our +Y forward


def available(root="."):
    return os.path.exists(os.path.join(root, UAL_GLB))


def _rot(m):
    return m.to_3x3().normalized()


def retarget_all(rig, ground_fn, root="."):
    """Replaces the clips in CLIP_MAP with retargeted ones. Returns speeds (m/s)."""
    before = set(bpy.data.objects)
    actions_before = set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(os.path.join(root, UAL_GLB)))
    new_objects = [o for o in bpy.data.objects if o not in before]
    src = [o for o in new_objects if o.type == 'ARMATURE'][0]
    if src.animation_data is None:
        src.animation_data_create()
    speeds = {}
    for our_name, (their_name, ground_mode, loop) in CLIP_MAP.items():
        act = bpy.data.actions.get(their_name)
        if act is None:
            print("UAL: missing action", their_name)
            continue
        speeds[our_name] = _retarget_clip(rig, src, act, our_name, ground_fn, ground_mode, loop)
    # Remove the imported Quaternius rig, mannequin and their actions (not exported).
    for o in new_objects:
        bpy.data.objects.remove(o, do_unlink=True)
    for a in list(bpy.data.actions):
        if a not in actions_before and a.name not in CLIP_MAP:
            bpy.data.actions.remove(a)
    return speeds


def _retarget_clip(rig, src, src_act, our_name, ground_fn, ground_mode, loop):
    src.animation_data.action = src_act
    start, end = int(src_act.frame_range[0]), int(src_act.frame_range[1])
    sw = src.matrix_world
    # Rest-alignment per bone: rotate our rest so its direction matches theirs.
    align = {}
    for ours, theirs in BONE_MAP.items():
        tb = rig.data.bones[ours]
        sb = src.data.bones[theirs]
        s_rest = TURN @ _rot(sw @ sb.matrix_local)
        t_rest = _rot(tb.matrix_local)
        s_dir = (s_rest @ Vector((0, 1, 0))).normalized()
        t_dir = (t_rest @ Vector((0, 1, 0))).normalized()
        q = t_dir.rotation_difference(s_dir).to_matrix()
        # offset so that: target_world = source_world @ offset   (at rest -> aligned target rest)
        align[ours] = s_rest.inverted() @ (q @ t_rest)
    pelvis_rest = (sw @ src.data.bones["pelvis"].matrix_local).to_translation()
    scale = rig.data.bones["hips"].head_local.z / max(pelvis_rest.z, 0.01)

    old = bpy.data.actions.get(our_name)
    if old is not None:
        bpy.data.actions.remove(old)
    act = bpy.data.actions.new(our_name)
    act.use_fake_user = True
    rig.animation_data.action = act
    frames = list(range(start, end + 1))
    foot_track = []
    for i, f in enumerate(frames):
        if loop and f == end:
            src_f = start          # loops end exactly where they start
        else:
            src_f = f
        bpy.context.scene.frame_set(src_f)
        world = {}
        for ours, theirs in BONE_MAP.items():
            pb = src.pose.bones[theirs]
            world[ours] = TURN @ _rot(sw @ pb.matrix) @ align[ours]
        _apply_world_rotations(rig, world)
        # Hips: copy the up/down (and a little sideways) motion of their pelvis.
        p = TURN @ ((sw @ src.pose.bones["pelvis"].matrix).to_translation() - pelvis_rest)
        hips = rig.pose.bones["hips"]
        delta = Vector((p.x * scale * 0.5, p.y * scale * 0.5, p.z * scale))
        hips.location = hips.bone.matrix_local.to_3x3().inverted() @ delta
        bpy.context.view_layer.update()
        ground_fn(rig, ground_mode)
        out_f = f - start
        for n in [b.name for b in rig.pose.bones]:
            rig.pose.bones[n].keyframe_insert("rotation_quaternion", frame=out_f)
        hips.keyframe_insert("location", frame=out_f)
        # For the walking speed: where the lower foot is, in their space.
        feet = [(sw @ src.pose.bones[n].matrix).to_translation() for n in ("foot_l", "foot_r")]
        foot_track.append(min(feet, key=lambda v: v.z))
    act.use_frame_range = True
    act.frame_start = 0
    act.frame_end = end - start
    src.animation_data.action = None
    speed = _stance_speed(foot_track, scale)
    print("UAL clip %-9s <- %-14s %3d frames  ~%.2f m/s" % (our_name, src_act.name, end - start, speed))
    return speed


def _apply_world_rotations(rig, world):
    """Armature-space rotations -> local pose rotations (parents first)."""
    posed = {}
    for pb in rig.pose.bones:   # pose.bones are in hierarchy order (parents first)
        b = pb.bone
        rest = _rot(b.matrix_local)
        parent = b.parent
        if parent is not None:
            p_rest = _rot(parent.matrix_local)
            p_pose = posed[parent.name]
        if pb.name in world:
            m = world[pb.name]
        elif parent is not None:
            m = p_pose @ p_rest.inverted() @ rest   # unmapped (sway bones): follow the parent
        else:
            m = rest
        posed[pb.name] = m
        if parent is None:
            local = rest.inverted() @ m
        else:
            local = rest.inverted() @ p_rest @ p_pose.inverted() @ m
        pb.rotation_mode = 'QUATERNION'
        pb.rotation_quaternion = local.to_quaternion()
        pb.location = (0, 0, 0)


def _stance_speed(track, scale, fps=30.0):
    """In-place walk: the planted foot slides backwards at the walking speed."""
    if len(track) < 4:
        return 0.0
    v = []
    floor = min(p.z for p in track) + 0.03
    for a, b in zip(track, track[1:]):
        if a.z < floor and b.z < floor:      # foot on the ground
            v.append(abs(b.y - a.y) * fps)
    if not v:
        return 0.0
    v.sort()
    return v[len(v) // 2] * scale
