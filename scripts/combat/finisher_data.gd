## finisher_data.gd
## One finisher (CLAUDE.md section 4.7), as data: which animation to play
## (later), where the two fighters stand, the camera shot, and the timing.
## Until real animations exist, the attacker's arms move from `windup_pose`
## to `strike_pose` (degrees, same as AttackData swing poses).
class_name FinisherData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
## Name of the paired animation to play once real animations exist.
@export var animation_name: StringName = &""

@export_group("Timing (seconds)")
## Whole cinematic length (2-3 s). The victim cannot skip it.
@export_range(1.0, 5.0, 0.05, "suffix:s") var duration: float = 2.4
## When the attacker reaches the wind-up pose.
@export_range(0.1, 4.0, 0.05, "suffix:s") var windup_time: float = 0.8
## The moment of the cut: damage, sound, slow-mo, petals.
@export_range(0.2, 4.5, 0.05, "suffix:s") var strike_time: float = 1.3

@export_group("Staging")
## Distance between the fighters during the finisher.
@export_range(0.8, 3.0, 0.05, "suffix:m") var attacker_distance: float = 1.5
## Attacker arm pose (degrees) at the end of the wind-up.
@export var windup_pose: Vector3 = Vector3(-35, 70, 0)
## Attacker arm pose (degrees) after the cut.
@export var strike_pose: Vector3 = Vector3(-15, -110, 0)

@export_group("Camera shot")
## Camera position relative to the point between the fighters:
## x = to the side, y = up, z = behind the attacker (+) / behind the victim (-).
@export var camera_offset: Vector3 = Vector3(4.4, 0.9, 0.6)
## Height the camera looks at (above the ground, between the fighters).
@export_range(0.0, 3.0, 0.05, "suffix:m") var camera_look_height: float = 1.2
@export_range(20.0, 90.0, 0.5, "suffix:°") var camera_fov: float = 50.0

@export_group("Slow motion")
## Fighters' speed right after the cut.
@export_range(0.05, 1.0, 0.05) var slowmo_scale: float = 0.25
@export_range(0.0, 3.0, 0.05, "suffix:s") var slowmo_time: float = 0.7
