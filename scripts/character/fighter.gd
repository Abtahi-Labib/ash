## fighter.gd
## A duelist: CharacterBody3D that moves, turns and (later) fights.
## It never reads the keyboard itself. Every physics tick it asks its
## `controller` (player, AI or network) for a FighterInput and acts on it.
##
## Time: the fighter has its own local time scale (from the HitStop autoload)
## so parry hit-stop and slow-mo affect only fighters, never UI or network.
## Milestone 2: movement, facing, lock-on strafing.
class_name Fighter
extends CharacterBody3D

## Every fighter joins this group so lock-on and the AI can find opponents.
const GROUP: StringName = &"fighters"

signal state_changed(old_state: CombatTypes.State, new_state: CombatTypes.State)

## Shared combat numbers (speeds, lock-on range ...).
@export var tuning: CombatTuning = preload("res://data/combat/combat_tuning.tres")
## Fighting style (Ronin / Kage) — stat multipliers.
@export var style: FightingStyle = preload("res://data/styles/ronin.tres")
## 0 = player 1, 1 = player 2. Used for HUD side and spawn.
@export_range(0, 1) var player_index: int = 0

## Who drives this fighter. null = stands still (training dummy).
var controller: FighterController = null
## The ONE authoritative combat state.
var state: CombatTypes.State = CombatTypes.State.IDLE
## The input used this tick (read by the body animation and debugging).
var current_input: FighterInput = FighterInput.empty()
## This fighter's time multiplier this tick (1 = normal, 0 = frozen).
var local_time_scale: float = 1.0
## Horizontal velocity we want, before the time scale is applied.
var _move_velocity: Vector3 = Vector3.ZERO

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var lock_on: LockOnComponent = $LockOn


func _ready() -> void:
	add_to_group(GROUP)


func _physics_process(delta: float) -> void:
	local_time_scale = HitStop.get_scale(self)
	var dt: float = delta * local_time_scale

	current_input = controller.gather_input(self) if controller != null else FighterInput.empty()

	if current_input.lock_on_pressed:
		lock_on.toggle()

	_update_movement(current_input, dt)
	_update_facing(current_input, dt)
	_apply_velocity(dt)


# ------------------------------------------------------------------ movement

func _update_movement(input: FighterInput, dt: float) -> void:
	var desired: Vector3 = Vector3.ZERO
	if CombatTypes.can_move(state):
		desired = input.move_dir * get_current_max_speed(input.move_dir)
	_move_velocity = _move_velocity.move_toward(desired, tuning.acceleration * dt)

	if CombatTypes.can_move(state):
		var moving: bool = _move_velocity.length() > 0.15
		set_state(CombatTypes.State.MOVING if moving else CombatTypes.State.IDLE)


## Max speed for a given move direction: strafe speed when locked on,
## slower when walking backwards away from the target.
func get_current_max_speed(move_dir: Vector3) -> float:
	var speed: float = tuning.move_speed
	if lock_on.is_locked():
		speed = tuning.lock_on_strafe_speed
		var to_target: Vector3 = _flat_dir_to(lock_on.target.global_position)
		if move_dir.dot(to_target) < -0.3:
			speed *= tuning.lock_on_backpedal_multiplier
	return speed * style.move_speed_mult


func _update_facing(input: FighterInput, dt: float) -> void:
	if not CombatTypes.can_turn(state):
		return
	var face_dir: Vector3 = Vector3.ZERO
	if lock_on.is_locked():
		face_dir = _flat_dir_to(lock_on.target.global_position)
	elif input.move_dir.length() > 0.1:
		face_dir = input.move_dir
	if face_dir != Vector3.ZERO:
		rotation.y = rotate_toward(rotation.y, yaw_from_direction(face_dir), tuning.turn_speed * dt)


func _apply_velocity(dt: float) -> void:
	if not is_on_floor():
		_move_velocity.y -= _gravity * dt
	else:
		_move_velocity.y = 0.0
	# move_and_slide() always uses the real physics delta, so scale the
	# velocity by our local time instead, then undo it afterwards.
	velocity = _move_velocity * local_time_scale
	move_and_slide()
	if local_time_scale > 0.001:
		_move_velocity = velocity / local_time_scale


# ------------------------------------------------------------------ state

func set_state(new_state: CombatTypes.State) -> void:
	if new_state == state:
		return
	var old: CombatTypes.State = state
	state = new_state
	state_changed.emit(old, new_state)


# ------------------------------------------------------------------ helpers

## Facing direction (flat). Godot's forward is -Z.
func get_forward() -> Vector3:
	return -global_transform.basis.z


## Horizontal velocity this tick (without the time scale), used by the body
## animation and later the petal system.
func get_move_velocity() -> Vector3:
	return Vector3(_move_velocity.x, 0.0, _move_velocity.z)


func _flat_dir_to(point: Vector3) -> Vector3:
	var d: Vector3 = point - global_position
	d.y = 0.0
	return d.normalized() if d.length_squared() > 0.0001 else get_forward()


## Yaw angle (radians around Y) that makes -Z point along `dir`.
static func yaw_from_direction(dir: Vector3) -> float:
	return atan2(-dir.x, -dir.z)
