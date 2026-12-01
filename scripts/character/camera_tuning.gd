## camera_tuning.gd
## Numbers for the third-person duel camera (data/combat/camera_tuning.tres).
## CLAUDE.md section 7.1: SpringArm ~3.2 m, offset right, low pitch -8° to -12°.
class_name CameraTuning
extends Resource

@export_group("Framing")
## Distance from the shoulder pivot to the camera.
@export_range(1.0, 8.0, 0.05, "suffix:m") var arm_length: float = 3.2
## Height of the pivot point above the fighter's feet.
@export_range(0.5, 2.5, 0.05, "suffix:m") var pivot_height: float = 1.45
## Shift to the right so the camera looks over the right shoulder.
@export_range(-1.5, 1.5, 0.05, "suffix:m") var shoulder_offset: float = 0.75
## Default pitch (negative = looking slightly down). Low angle keeps the
## opponent and the background pagoda in view.
@export_range(-40.0, 10.0, 0.5, "suffix:°") var default_pitch_deg: float = -10.0
## Field of view.
@export_range(40.0, 100.0, 0.5, "suffix:°") var fov: float = 62.0

@export_group("Free look")
## Lowest pitch the player can look (most downward).
@export_range(-80.0, 0.0, 1.0, "suffix:°") var min_pitch_deg: float = -45.0
## Highest pitch the player can look (most upward).
@export_range(-20.0, 60.0, 1.0, "suffix:°") var max_pitch_deg: float = 15.0
## How quickly the camera follows the fighter's position (higher = tighter).
@export_range(1.0, 60.0, 0.5) var follow_sharpness: float = 18.0

@export_group("Lock-on")
## Pitch while locked on.
@export_range(-30.0, 10.0, 0.5, "suffix:°") var lock_pitch_deg: float = -9.0
## Swings the camera to the back-right of the fighter so the opponent sits
## center-right on screen instead of hidden behind the player.
@export_range(-30.0, 30.0, 0.5, "suffix:°") var lock_yaw_offset_deg: float = 20.0
## How quickly the camera swings to face the opponent.
@export_range(1.0, 30.0, 0.5) var lock_turn_sharpness: float = 20.0
## Fighters closer than this use the base arm length.
@export_range(0.0, 10.0, 0.1, "suffix:m") var near_distance: float = 3.0
## Extra arm length per metre of distance beyond near_distance.
@export_range(0.0, 1.0, 0.01) var pull_out_per_metre: float = 0.12
## Most the arm may grow when fighters are far apart.
@export_range(0.0, 5.0, 0.05, "suffix:m") var max_pull_out: float = 1.4
## How much the arm shrinks when fighters are very close.
@export_range(0.0, 2.0, 0.05, "suffix:m") var max_pull_in: float = 0.4
