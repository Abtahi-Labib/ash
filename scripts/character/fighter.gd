## fighter.gd
## A duelist: CharacterBody3D that moves, turns and fights.
## It never reads the keyboard itself. Every physics tick it asks its
## `controller` (player, AI or network) for a FighterInput and acts on it.
##
## Children: LockOn (target), Combat (attacks), Vitals (health), Body (visuals).
## Time: the fighter has its own local time scale (from the HitStop autoload)
## so hit-stop and slow-mo affect only fighters, never UI or network.
class_name Fighter
extends CharacterBody3D

## Every fighter joins this group so lock-on and the AI can find opponents.
const GROUP: StringName = &"fighters"

signal state_changed(old_state: CombatTypes.State, new_state: CombatTypes.State)
## We were hit by `attacker` for `damage` health.
signal took_hit(attacker: Fighter, attack: AttackData, damage: float)
signal died

## Shared combat numbers (speeds, lock-on range, health ...).
@export var tuning: CombatTuning = preload("res://data/combat/combat_tuning.tres")
## Fighting style (Ronin / Kage) — stat multipliers.
@export var style: FightingStyle = preload("res://data/styles/ronin.tres")
## Weapon and its moveset.
@export var weapon: WeaponData = preload("res://data/weapons/katana.tres")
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
## Velocity we want, before the time scale is applied.
var _move_velocity: Vector3 = Vector3.ZERO
## Seconds of hit stun left.
var _stun_left: float = 0.0

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var lock_on: LockOnComponent = $LockOn
@onready var combat: CombatComponent = $Combat
@onready var vitals: StaminaPostureComponent = $Vitals
@onready var body: PlaceholderBody = $Body


func _ready() -> void:
	add_to_group(GROUP)
	# Children are ready before their parent, so the body's blade exists now.
	vitals.setup(tuning)
	combat.setup(self)


func _physics_process(delta: float) -> void:
	local_time_scale = HitStop.get_scale(self)
	var dt: float = delta * local_time_scale

	current_input = controller.gather_input(self) if controller != null else FighterInput.empty()
	if state == CombatTypes.State.DEAD:
		current_input = FighterInput.empty()

	if current_input.lock_on_pressed:
		lock_on.toggle()

	combat.handle_input(current_input)
	combat.tick(dt)
	_update_stun(dt)
	_update_movement(current_input, dt)
	_update_facing(current_input, dt)
	_apply_velocity(dt)


# ------------------------------------------------------------------ being hit

## Called by the attacker's CombatComponent when its blade touches us.
func receive_hit(attacker: Fighter, attack: AttackData, _point: Vector3) -> void:
	if state == CombatTypes.State.DEAD:
		return
	combat.interrupt()
	var push: Vector3 = global_position - attacker.global_position
	push.y = 0.0
	push = push.normalized() if push.length_squared() > 0.0001 else -get_forward()
	_move_velocity = push * attack.knockback

	var damage: float = attack.damage
	if attack.is_heavy():
		damage *= attacker.style.heavy_damage_mult
	var killed: bool = vitals.take_damage(damage)
	if killed:
		set_state(CombatTypes.State.DEAD)
		died.emit()
	else:
		_stun_left = attack.hit_stun
		set_state(CombatTypes.State.HIT_STUN)
	body.play_hit_reaction()
	took_hit.emit(attacker, attack, damage)


## Back to full health and idle (round start / training reset).
func revive() -> void:
	combat.interrupt()
	vitals.reset()
	_stun_left = 0.0
	_move_velocity = Vector3.ZERO
	set_state(CombatTypes.State.IDLE)


func _update_stun(dt: float) -> void:
	if state != CombatTypes.State.HIT_STUN:
		return
	_stun_left -= dt
	if _stun_left <= 0.0:
		set_state(CombatTypes.State.IDLE)


# ------------------------------------------------------------------ movement

func _update_movement(input: FighterInput, dt: float) -> void:
	if combat.is_busy():
		# The swing decides motion (forward lunge); stick input is ignored.
		var lunge: Vector3 = combat.get_attack_motion()
		_move_velocity.x = lunge.x
		_move_velocity.z = lunge.z
		return

	var desired: Vector3 = Vector3.ZERO
	var accel: float = tuning.acceleration
	if CombatTypes.can_move(state):
		desired = input.move_dir * get_current_max_speed(input.move_dir)
	elif state == CombatTypes.State.HIT_STUN or state == CombatTypes.State.DEAD:
		accel = tuning.knockback_deceleration   # slide back from the hit
	var flat := Vector3(_move_velocity.x, 0.0, _move_velocity.z).move_toward(desired, accel * dt)
	_move_velocity.x = flat.x
	_move_velocity.z = flat.z

	if CombatTypes.can_move(state):
		var moving: bool = flat.length() > 0.15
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
	var aim: Fighter = get_aim_target()
	if combat.in_startup():
		# Wind-up: still track the opponent a little (not during the slash).
		if aim != null:
			_turn_toward(_flat_dir_to(aim.global_position), tuning.attack_tracking_turn_speed * dt)
		return
	if not CombatTypes.can_turn(state):
		return
	if lock_on.is_locked():
		_turn_toward(_flat_dir_to(lock_on.target.global_position), tuning.turn_speed * dt)
	elif input.move_dir.length() > 0.1:
		_turn_toward(input.move_dir, tuning.turn_speed * dt)


func _turn_toward(dir: Vector3, max_step: float) -> void:
	rotation.y = rotate_toward(rotation.y, yaw_from_direction(dir), max_step)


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


func is_alive() -> bool:
	return state != CombatTypes.State.DEAD


# ------------------------------------------------------------------ helpers

## Who our attacks aim at: the lock-on target, otherwise the nearest living
## opponent within soft_target_range (soft lock), otherwise null.
func get_aim_target() -> Fighter:
	if lock_on.is_locked() and lock_on.target is Fighter:
		return lock_on.target as Fighter
	var best: Fighter = null
	var best_dist: float = tuning.soft_target_range
	for n: Node in get_tree().get_nodes_in_group(GROUP):
		var f: Fighter = n as Fighter
		if f == null or f == self or not f.is_alive():
			continue
		var d: float = flat_distance_to(f)
		if d <= best_dist:
			best = f
			best_dist = d
	return best


func flat_distance_to(other: Node3D) -> float:
	var d: Vector3 = other.global_position - global_position
	d.y = 0.0
	return d.length()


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
