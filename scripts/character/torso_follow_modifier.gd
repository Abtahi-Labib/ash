## torso_follow_modifier.gd
## Skeleton modifier for the skinned samurai (runs right after the animation,
## before the arm IK). Two jobs:
##  1. The body's "Torso" node (which carries ArmsPivot → sword → blade hit
##     markers) follows the ANIMATED chest bone, so the sword moves with the
##     body when it bows, kneels, leans into a run or falls.
##  2. Adds procedural motion on top of the clips: the chest twists into sword
##     swings (`twist` x the arms' yaw) and the spine leans by `extra_lean`
##     (radians, x = forward/back, z = sideways) — lean into movement, recoil.
## The sword's own swing is never changed here, so combat timing and reach
## stay exactly the same as with the placeholder body.
class_name TorsoFollowModifier
extends SkeletonModifier3D

## The node that should follow the chest (PlaceholderBody's Torso).
var torso: Node3D = null
## The node rotated by the combat code; its yaw twists the chest.
var arms_pivot: Node3D = null
## How much of the sword's yaw the shoulders follow (0..1).
var twist: float = 0.45
## Extra spine lean in radians (x: + = backwards, z: + = tilt right).
var extra_lean: Vector3 = Vector3.ZERO

var _chest: int = -1
var _spine: int = -1


func _ready() -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk != null:
		_chest = sk.find_bone("chest")
		_spine = sk.find_bone("spine")


func _process_modification_with_delta(_delta: float) -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null or _chest < 0 or torso == null:
		return
	# 1. Lean the spine (additive), then measure where the chest ended up.
	if extra_lean != Vector3.ZERO and _spine >= 0:
		var lean := Quaternion.from_euler(Vector3(extra_lean.x, 0.0, extra_lean.z))
		sk.set_bone_pose_rotation(_spine, sk.get_bone_pose_rotation(_spine) * lean)
	var moved: Transform3D = sk.get_bone_global_pose(_chest) * sk.get_bone_global_rest(_chest).affine_inverse()
	# Skeleton space → the torso's parent space (they normally coincide).
	var to_parent: Transform3D = (torso.get_parent() as Node3D).global_transform.affine_inverse() \
		* sk.global_transform
	torso.transform = to_parent * moved * to_parent.affine_inverse()
	# 2. Shoulders turn with the swing (after measuring, so the sword isn't turned twice).
	if arms_pivot != null and twist != 0.0:
		var yaw := Quaternion(Vector3.UP, arms_pivot.rotation.y * twist)
		sk.set_bone_pose_rotation(_chest, sk.get_bone_pose_rotation(_chest) * yaw)
