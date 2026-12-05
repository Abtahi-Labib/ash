## fighter.gd
## A duelist: CharacterBody3D that moves, turns, attacks and defends.
## It never reads the keyboard itself. Every physics tick it asks its
## `controller` (player, AI or network) for a FighterInput and acts on it.
##
## Children: LockOn (target), Combat (attacks), Defense (parry/block/dodge),
## Vitals (health/stamina/posture), Body (visuals).
## Time: the fighter has its own local time scale (from the HitStop autoload)
## and its own clock (`local_time`), so hit-stop and slow-mo affect only
## fighters, never UI or network. Parry timing is measured on this clock.
class_name Fighter
extends CharacterBody3D

## Every fighter joins this group so lock-on and the AI can find opponents.
const GROUP: StringName = &"fighters"

signal state_changed(old_state: CombatTypes.State, new_state: CombatTypes.State)
## We were hit cleanly by `attacker` for `damage` health.
signal took_hit(attacker: Fighter, attack: AttackData, damage: float)
## We blocked an attack (and still took `damage` chip damage).
signal blocked(attacker: Fighter, attack: AttackData, point: Vector3, damage: float)
## We perfectly parried `attacker`. `point` = where the blades met.
signal parried(attacker: Fighter, point: Vector3)
## Our attack was perfectly parried by `defender` (we are staggered).
signal got_parried(defender: Fighter)
## An attack passed through us during dodge invincibility.
signal dodged_attack(attacker: Fighter, attack: AttackData)
signal posture_broken
signal died
## Finisher pressed next to a posture-broken opponent. A FinisherDirector in
## the scene listens and plays the cinematic (the fighter can't do it alone).
signal finisher_requested(target: Fighter)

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
## Seconds of this fighter's own (time-scaled) life. Parry timing uses it.
var local_time: float = 0.0
## Velocity we want, before the time scale is applied.
var _move_velocity: Vector3 = Vector3.ZERO
## Seconds left in HIT_STUN or POSTURE_BROKEN.
var _stun_left: float = 0.0
## Round intro / menus: input is ignored while true.
var input_locked: bool = false
## Forced arm pose in degrees (finisher, bow, victory), or null for normal.
var pose_override: Variant = null
## How fast the arms blend to pose_override.
var pose_override_sharpness: float = 40.0
## LAN client only: the server decides everything about this fighter and the
## puppet copies it from snapshots (see scripts/net/net_puppet.gd). null = we
## are the authority (offline games, and the host in LAN games).
var puppet: NetPuppet = null
## Skill-tree techniques and boosts for this match (set by GameMode; empty =
## none). See scripts/progression/skill_set.gd.
var skills: SkillSet = SkillSet.new():
	set(v):
		skills = v if v != null else SkillSet.new()
		if is_node_ready():
			vitals.regen_mult = skills.stamina_regen_mult
			vitals.posture_decay_mult = skills.posture_decay_mult

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var lock_on: LockOnComponent = $LockOn
@onready var combat: CombatComponent = $Combat
@onready var defense: DefenseComponent = $Defense
@onready var vitals: StaminaPostureComponent = $Vitals
@onready var body: PlaceholderBody = $Body

# Arm poses (degrees) for the placeholder body while defending.
const POSE_PARRY := Vector3(70, 35, -35)
const POSE_BLOCK := Vector3(62, 20, -70)
const POSE_BROKEN := Vector3(-70, 10, 15)


func _ready() -> void:
	add_to_group(GROUP)
	# Children are ready before their parent, so the body's blade exists now.
	vitals.setup(tuning)
	vitals.regen_mult = skills.stamina_regen_mult
	vitals.posture_decay_mult = skills.posture_decay_mult
	vitals.posture_broken.connect(_on_posture_broken)
	combat.setup(self)
	defense.setup(self)
	defense.dodge_started.connect(body.play_dodge)


func _physics_process(delta: float) -> void:
	local_time_scale = HitStop.get_scale(self)
	var dt: float = delta * local_time_scale
	local_time += dt

	current_input = controller.gather_input(self) if controller != null else FighterInput.empty()
	if puppet != null:
		# LAN client: show what the server says (plus prediction for our own fighter).
		if input_locked or state in [CombatTypes.State.DEAD, CombatTypes.State.FINISHER_ATTACKER,
				CombatTypes.State.FINISHER_VICTIM]:
			current_input = FighterInput.empty()
		puppet.physics_tick(delta, dt, current_input)
		return
	if input_locked or state in [CombatTypes.State.DEAD, CombatTypes.State.FINISHER_ATTACKER,
			CombatTypes.State.FINISHER_VICTIM]:
		current_input = FighterInput.empty()

	if current_input.finisher_pressed and can_start_finisher():
		var target: Fighter = find_finish_target()
		if target != null:
			finisher_requested.emit(target)

	if current_input.lock_on_pressed:
		lock_on.toggle()

	vitals.tick(dt, state == CombatTypes.State.BLOCKING)
	defense.handle_input(current_input)   # defence first: it has priority
	combat.handle_input(current_input)
	defense.tick(dt)
	combat.tick(dt)
	_update_stun(dt)
	_update_movement(current_input, dt)
	_update_facing(current_input, dt)
	_update_pose(dt)
	_apply_velocity(dt)


# ------------------------------------------------------------------ incoming attacks

## Called by the attacker's CombatComponent when its blade touches us.
## Decides (via Defense) whether it is a hit, block, perfect parry or dodge,
## applies it, and returns the outcome.
func receive_attack(attacker: Fighter, attack: AttackData, point: Vector3,
		damage_mult: float = 1.0) -> DefenseComponent.Outcome:
	if state == CombatTypes.State.DEAD:
		return DefenseComponent.Outcome.DODGED
	var outcome: DefenseComponent.Outcome = defense.resolve_incoming(attacker, attack)
	var damage: float = attack.damage * damage_mult
	if attack.is_heavy():
		damage *= attacker.style.heavy_damage_mult
	damage *= close_range_mult(attacker.weapon, attacker.flat_distance_to(self))
	var both: Array[Node] = [self, attacker]

	match outcome:
		DefenseComponent.Outcome.DODGED:
			if attack.unparryable and tuning.near_miss_slowmo:
				HitStop.apply(both, tuning.parry_slowmo_scale, tuning.parry_slowmo_time)
			dodged_attack.emit(attacker, attack)
		DefenseComponent.Outcome.PARRIED:
			_apply_parry(attacker, point)
		DefenseComponent.Outcome.BLOCKED:
			HitStop.apply(both, 0.0, tuning.block_hit_stop)
			_apply_block(attacker, attack, point, damage)
		DefenseComponent.Outcome.HIT:
			var stop: float = tuning.hit_stop_heavy if attack.is_heavy() else tuning.hit_stop_light
			if stop > 0.0:
				HitStop.apply(both, 0.0, stop) # freeze first, so listeners see it
			receive_hit(attacker, attack, damage)
	return outcome


## A clean hit: damage, hit stun, knockback.
func receive_hit(attacker: Fighter, attack: AttackData, damage: float) -> void:
	if state == CombatTypes.State.DEAD:
		return
	combat.interrupt()
	_push_away_from(attacker, attack.knockback)
	defense.record_hit_damage(damage)
	var killed: bool = vitals.take_damage(damage)
	if killed:
		# Round-ending clean slash: slow motion on both fighters.
		var both: Array[Node] = [self, attacker]
		HitStop.apply(both, tuning.kill_slowmo_scale, tuning.kill_slowmo_time)
		set_state(CombatTypes.State.DEAD)
		died.emit()
	elif state != CombatTypes.State.POSTURE_BROKEN:
		_stun_left = attack.hit_stun
		set_state(CombatTypes.State.HIT_STUN)
	body.play_hit_reaction(1.0, attack.is_heavy())
	took_hit.emit(attacker, attack, damage)


# ------------------------------------------------------------------ finisher

## True if we may start a finisher right now (not busy, not locked).
func can_start_finisher() -> bool:
	if input_locked or not is_alive():
		return false
	return state in [CombatTypes.State.IDLE, CombatTypes.State.MOVING, CombatTypes.State.BLOCKING]


## The nearest living, posture-broken opponent within finisher_range, or null.
func find_finish_target() -> Fighter:
	var best: Fighter = null
	var best_dist: float = tuning.finisher_range
	for n: Node in get_tree().get_nodes_in_group(GROUP):
		var f: Fighter = n as Fighter
		if f == null or f == self or f.state != CombatTypes.State.POSTURE_BROKEN:
			continue
		var d: float = flat_distance_to(f)
		if d <= best_dist:
			best = f
			best_dist = d
	return best


## Finisher damage (fixed, unblockable). Returns true if it killed us.
func receive_finisher(attacker: Fighter, damage: float) -> bool:
	var killed: bool = vitals.take_damage(damage)
	body.play_hit_reaction(1.0)
	if killed:
		set_state(CombatTypes.State.DEAD)
		died.emit()
	took_hit.emit(attacker, null, damage)
	return killed


func _apply_block(attacker: Fighter, attack: AttackData, point: Vector3, full_damage: float) -> void:
	var chip: float = full_damage * (1.0 - tuning.block_damage_reduction)
	_push_away_from(attacker, attack.knockback * 0.5)
	var killed: bool = vitals.take_damage(chip)
	if killed:
		set_state(CombatTypes.State.DEAD)
		died.emit()
	else:
		vitals.add_posture(attack.posture_damage * attacker.style.posture_damage_mult)
	body.play_hit_reaction(0.35)
	blocked.emit(attacker, attack, point, chip)


func _apply_parry(attacker: Fighter, point: Vector3) -> void:
	var both: Array[Node] = [self, attacker]
	HitStop.apply(both, 0.0, tuning.parry_hit_stop)
	HitStop.apply(both, tuning.parry_slowmo_scale, tuning.parry_hit_stop + tuning.parry_slowmo_time)
	defense.on_parry_success()
	set_state(CombatTypes.State.IDLE)  # window used up; free to counter at once
	attacker.receive_parried(self)
	parried.emit(attacker, point)


## Our attack was perfectly parried: stagger and posture damage.
func receive_parried(defender: Fighter) -> void:
	combat.interrupt()
	_stun_left = tuning.parry_stagger
	set_state(CombatTypes.State.HIT_STUN)
	body.play_hit_reaction(0.6)
	got_parried.emit(defender)
	vitals.add_posture(tuning.parry_posture_damage * defender.style.posture_damage_mult)


## Late parry, same physics tick as the hit: undo the hit and parry instead.
func undo_hit_as_parry(hit: Dictionary) -> void:
	vitals.heal(float(hit["damage"]))
	_stun_left = 0.0
	var attacker: Fighter = hit["attacker"]
	_apply_parry(attacker, global_position + Vector3.UP * 1.3)


## Late parry within the grace time: the hit becomes a block after all.
func undo_hit_as_block(hit: Dictionary) -> void:
	var dealt: float = float(hit["damage"])
	vitals.heal(dealt * tuning.block_damage_reduction)
	var attacker: Fighter = hit["attacker"]
	var attack: AttackData = hit["attack"]
	vitals.add_posture(attack.posture_damage * attacker.style.posture_damage_mult)
	_stun_left = 0.0
	if state == CombatTypes.State.HIT_STUN:
		set_state(CombatTypes.State.BLOCKING)
	blocked.emit(attacker, attack, global_position + Vector3.UP * 1.3, dealt * (1.0 - tuning.block_damage_reduction))


func _on_posture_broken() -> void:
	if state == CombatTypes.State.DEAD:
		return
	combat.interrupt()
	_stun_left = tuning.posture_broken_time
	set_state(CombatTypes.State.POSTURE_BROKEN)
	posture_broken.emit()


## Spear-style weakness up close: damage multiplier for a hit from `distance`.
## Pure function so it can be unit tested.
static func close_range_mult(w: WeaponData, distance: float) -> float:
	if w.close_range_distance > 0.0 and distance < w.close_range_distance:
		return w.close_range_damage_mult
	return 1.0


## Dress this fighter from a profile (style, weapon, look).
func apply_profile(p: FighterProfile) -> void:
	CustomizationComponent.apply(self, p)


## Swap weapons (training / loadout). Not during an attack.
func set_weapon(w: WeaponData) -> void:
	combat.interrupt()
	weapon = w
	body.set_weapon(w)


## Back to full health and idle (round start / training reset).
func revive() -> void:
	combat.interrupt()
	body.reset_pose()
	vitals.reset()
	_stun_left = 0.0
	_move_velocity = Vector3.ZERO
	set_state(CombatTypes.State.IDLE)


## Kill sideways speed (end of a dodge dash).
func stop_horizontal_motion() -> void:
	_move_velocity.x = 0.0
	_move_velocity.z = 0.0


func _push_away_from(attacker: Fighter, speed: float) -> void:
	var push: Vector3 = global_position - attacker.global_position
	push.y = 0.0
	push = push.normalized() if push.length_squared() > 0.0001 else -get_forward()
	_move_velocity.x = push.x * speed
	_move_velocity.z = push.z * speed


func _update_stun(dt: float) -> void:
	if state != CombatTypes.State.HIT_STUN and state != CombatTypes.State.POSTURE_BROKEN:
		return
	_stun_left -= dt
	if _stun_left <= 0.0:
		if state == CombatTypes.State.POSTURE_BROKEN:
			vitals.reset_posture()
		set_state(CombatTypes.State.IDLE)


# ------------------------------------------------------------------ network (client side)

## LAN client prediction: move and turn from local input right away (only in
## states where moving is allowed). The server's position corrects us later.
func predict_free_motion(input: FighterInput, dt: float) -> void:
	var desired: Vector3 = input.move_dir * get_current_max_speed(input.move_dir)
	if state == CombatTypes.State.BLOCKING:
		desired *= tuning.block_move_mult
	var flat := Vector3(_move_velocity.x, 0.0, _move_velocity.z).move_toward(desired, tuning.acceleration * dt)
	_move_velocity.x = flat.x
	_move_velocity.z = flat.z
	_update_facing(input, dt)
	_apply_velocity(dt)


## LAN client prediction: move with a fixed flat velocity (predicted dodge dash).
func predict_velocity_motion(flat_velocity: Vector3, dt: float) -> void:
	_move_velocity.x = flat_velocity.x
	_move_velocity.z = flat_velocity.z
	_apply_velocity(dt)


## LAN client: velocity reported by the server (drives the walk animation).
func set_move_velocity(v: Vector3) -> void:
	_move_velocity = v


## LAN client: arm pose for parry / block / broken / forced poses.
func tick_pose(dt: float) -> void:
	_update_pose(dt)


# ------------------------------------------------------------------ movement

func _update_movement(input: FighterInput, dt: float) -> void:
	if combat.is_busy():
		# The swing decides motion (forward lunge); stick input is ignored.
		var lunge: Vector3 = combat.get_attack_motion()
		_move_velocity.x = lunge.x
		_move_velocity.z = lunge.z
		return
	if state == CombatTypes.State.DODGING:
		var dash: Vector3 = defense.get_dodge_velocity()
		_move_velocity.x = dash.x
		_move_velocity.z = dash.z
		return

	var desired: Vector3 = Vector3.ZERO
	var accel: float = tuning.acceleration
	if CombatTypes.can_move(state):
		desired = input.move_dir * get_current_max_speed(input.move_dir)
		if state == CombatTypes.State.BLOCKING:
			desired *= tuning.block_move_mult
	elif state in [CombatTypes.State.HIT_STUN, CombatTypes.State.DEAD, CombatTypes.State.POSTURE_BROKEN]:
		accel = tuning.knockback_deceleration   # slide back from the hit
	var flat := Vector3(_move_velocity.x, 0.0, _move_velocity.z).move_toward(desired, accel * dt)
	_move_velocity.x = flat.x
	_move_velocity.z = flat.z

	if state == CombatTypes.State.IDLE or state == CombatTypes.State.MOVING:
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
	var defending: bool = state == CombatTypes.State.PARRY_WINDOW
	if not CombatTypes.can_turn(state) and not defending:
		return
	if lock_on.is_locked():
		_turn_toward(_flat_dir_to(lock_on.target.global_position), tuning.turn_speed * dt)
	elif input.move_dir.length() > 0.1 and not defending and state != CombatTypes.State.BLOCKING:
		_turn_toward(input.move_dir, tuning.turn_speed * dt)


func _turn_toward(dir: Vector3, max_step: float) -> void:
	rotation.y = rotate_toward(rotation.y, yaw_from_direction(dir), max_step)


## Arm pose when not attacking (the swing sets its own pose).
func _update_pose(dt: float) -> void:
	if pose_override is Vector3:
		body.blend_arms_pose(pose_override, pose_override_sharpness, dt)
		return
	if combat.is_busy():
		return
	var target_deg: Vector3 = Vector3.ZERO
	var sharpness: float = 14.0
	match state:
		CombatTypes.State.PARRY_WINDOW:
			target_deg = POSE_PARRY
			sharpness = 45.0
		CombatTypes.State.BLOCKING:
			target_deg = POSE_BLOCK
			sharpness = 25.0
		CombatTypes.State.POSTURE_BROKEN:
			target_deg = POSE_BROKEN
			sharpness = 8.0
	body.blend_arms_pose(target_deg, sharpness, dt)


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
