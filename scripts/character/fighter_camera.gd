## fighter_camera.gd
## Third-person, over-the-shoulder duel camera (CLAUDE.md section 7.1).
## - Free look: mouse / right stick turn it around the fighter.
## - Locked on: swings behind the fighter so the opponent sits center-right,
##   and pulls out when fighters are far apart, in when close.
## It is top-level (not moved by its parent) and updates every rendered frame,
## reading the fighter's *interpolated* position so movement looks smooth.
##
## Scene layout: FighterCamera (yaw) → Pitch → SpringArm3D → Camera3D
class_name FighterCamera
extends Node3D

@export var tuning: CameraTuning = preload("res://data/combat/camera_tuning.tres")

## The fighter to follow. Set by the spawner before or after adding to the tree.
var fighter: Fighter = null

var _yaw: float = 0.0
var _pitch: float = 0.0
var _snap_next_frame: bool = true
var _intro_left: float = 0.0
var _intro_total: float = 0.0
## Round intro: how much further out the camera starts before pulling in.
const INTRO_EXTRA_ARM: float = 3.5
const INTRO_EXTRA_HEIGHT: float = 0.8

@onready var _pitch_node: Node3D = $Pitch
@onready var _arm: SpringArm3D = $Pitch/SpringArm3D
@onready var camera: Camera3D = $Pitch/SpringArm3D/Camera3D
## Shake and FOV punch (parry feel).
var effects: CameraEffects


func _ready() -> void:
	top_level = true
	# We move it ourselves every frame, so engine interpolation must stay off.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_pitch = deg_to_rad(tuning.default_pitch_deg)
	camera.fov = tuning.fov
	camera.make_current()
	effects = CameraEffects.new()
	effects.name = "Effects"
	effects.camera = camera
	effects.base_fov = tuning.fov
	add_child(effects)


## Start behind the fighter, looking where it looks.
func snap_behind(f: Fighter) -> void:
	fighter = f
	_yaw = f.rotation.y
	_pitch = deg_to_rad(tuning.default_pitch_deg)
	_snap_next_frame = true


## Round start: begin far out and high, then pull in over `duration` seconds.
func play_intro(duration: float) -> void:
	_intro_total = maxf(duration, 0.01)
	_intro_left = _intro_total


## Camera yaw in radians (used by PlayerController for camera-relative movement).
func get_yaw() -> float:
	return _yaw


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if _is_locked():
			return
		var motion := event as InputEventMouseMotion
		var invert: float = -1.0 if Settings.invert_y else 1.0
		_yaw -= motion.relative.x * Settings.mouse_sensitivity
		_pitch -= motion.relative.y * Settings.mouse_sensitivity * invert
		_clamp_pitch()


## Touch: a finger dragged `relative` pixels on free screen space.
func add_touch_look(relative: Vector2) -> void:
	if _is_locked():
		return
	var invert: float = -1.0 if Settings.invert_y else 1.0
	_yaw -= relative.x * Settings.touch_look_sensitivity
	_pitch -= relative.y * Settings.touch_look_sensitivity * invert
	_clamp_pitch()


func _process(delta: float) -> void:
	if fighter == null or not is_instance_valid(fighter):
		return
	var fighter_pos: Vector3 = fighter.get_global_transform_interpolated().origin
	var pivot: Vector3 = fighter_pos + Vector3.UP * tuning.pivot_height

	if _snap_next_frame:
		global_position = pivot
		_snap_next_frame = false
	else:
		global_position = global_position.lerp(pivot, _smooth(tuning.follow_sharpness, delta))

	var arm_length: float = tuning.arm_length
	var intro_k: float = 0.0
	if _intro_left > 0.0:
		_intro_left = maxf(_intro_left - delta, 0.0)
		intro_k = smoothstep(0.0, 1.0, _intro_left / _intro_total)
		arm_length += INTRO_EXTRA_ARM * intro_k
		global_position.y += INTRO_EXTRA_HEIGHT * intro_k
	if _is_locked():
		var target_pos: Vector3 = fighter.lock_on.target.get_global_transform_interpolated().origin
		var to_target: Vector3 = target_pos - fighter_pos
		to_target.y = 0.0
		if to_target.length_squared() > 0.01:
			var wanted_yaw: float = Fighter.yaw_from_direction(to_target.normalized()) \
				+ deg_to_rad(tuning.lock_yaw_offset_deg)
			var t: float = _smooth(tuning.lock_turn_sharpness, delta)
			_yaw = lerp_angle(_yaw, wanted_yaw, t)
			_pitch = lerp_angle(_pitch, deg_to_rad(tuning.lock_pitch_deg), t)
		arm_length += lock_arm_adjust(to_target.length(), tuning)
	else:
		_apply_stick_look(delta)

	rotation = Vector3(0.0, _yaw, 0.0)
	_pitch_node.rotation = Vector3(_pitch, 0.0, 0.0)
	_arm.position = Vector3(tuning.shoulder_offset, 0.0, 0.0)
	if intro_k > 0.0:
		_arm.spring_length = arm_length   # the intro itself is already smooth
	else:
		_arm.spring_length = lerpf(_arm.spring_length, arm_length, _smooth(4.0, delta))


## How much to lengthen (+) or shorten (-) the arm for a given distance
## between the fighters. Pure function so it can be unit tested.
static func lock_arm_adjust(distance: float, t: CameraTuning) -> float:
	var extra: float = (distance - t.near_distance) * t.pull_out_per_metre
	return clampf(extra, -t.max_pull_in, t.max_pull_out)


func _apply_stick_look(delta: float) -> void:
	var look: Vector2 = Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if look == Vector2.ZERO:
		return
	var invert: float = -1.0 if Settings.invert_y else 1.0
	_yaw -= look.x * Settings.stick_look_speed * delta
	_pitch -= look.y * Settings.stick_look_speed * 0.6 * delta * invert
	_clamp_pitch()


func _clamp_pitch() -> void:
	_pitch = clampf(_pitch, deg_to_rad(tuning.min_pitch_deg), deg_to_rad(tuning.max_pitch_deg))


func _is_locked() -> bool:
	return fighter != null and fighter.lock_on.is_locked()


## Frame-rate independent smoothing factor for lerp.
static func _smooth(sharpness: float, delta: float) -> float:
	return 1.0 - exp(-sharpness * delta)
