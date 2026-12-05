## combat_component.gd
## Child node of a Fighter that runs its attacks:
##  - reads light/heavy presses (with a short input buffer)
##  - plays the attack timeline: startup → active (hit window) → recovery
##  - chains combos (L-L-L, L-H, L-L-H) through the combo window
##  - sweeps the blade for hits (HitDetector); the victim decides the outcome
##    (hit / block / parry / dodge) in Fighter.receive_attack()
##  - pays stamina per attack; no attacks while exhausted
##  - after a perfect parry, the next light attack is a fast counter (x1.5 damage)
##
## The window functions (open_hit_window, close_hit_window, open_combo_window,
## close_combo_window) are public so that real animations can call them from
## AnimationPlayer method-call tracks later. Until then, the timings in
## AttackData call them (`use_data_timing = true`).
class_name CombatComponent
extends Node

signal attack_started(attack: AttackData)
## The blade became dangerous (hit window opened) — used for swing sounds.
signal swing_active(attack: AttackData)
## Our blade hit someone cleanly.
signal hit_landed(target: Fighter, attack: AttackData, point: Vector3)
## Our blade reached someone; outcome is a DefenseComponent.Outcome.
signal attack_resolved(target: Fighter, attack: AttackData, outcome: int)

enum Buffered { NONE, LIGHT, HEAVY }

## true: timings from AttackData drive the windows. false: an AnimationPlayer
## must call the window functions.
var use_data_timing: bool = true

var _fighter: Fighter
var _hit_detector: HitDetector

var _attack: AttackData = null
var _attack_index: int = -1
var _chain_step: int = 0          # 0 = first attack of a chain
var _t: float = 0.0               # time inside the current attack (seconds)
var _hit_opened: bool = false
var _hit_closed: bool = false
var _combo_open: bool = false
var _combo_opened: bool = false
var _combo_closed: bool = false

var _buffer: Buffered = Buffered.NONE
var _buffer_age: float = 0.0
## The current attack is a counter (after a perfect parry): faster, more damage.
var _is_counter: bool = false
## Network puppet: the attack that just finished (ignore late snapshots of it).
var _puppet_ended_index: int = -1


func setup(fighter: Fighter) -> void:
	_fighter = fighter
	_hit_detector = HitDetector.new()
	_hit_detector.name = "HitDetector"
	add_child(_hit_detector)
	_hit_detector.setup(fighter, fighter.body.blade_base, fighter.body.blade_tip,
		fighter.tuning.blade_hit_radius)
	_hit_detector.blade_hit.connect(_on_blade_hit)


# ------------------------------------------------------------------ queries

func current_attack() -> AttackData:
	return _attack


func is_busy() -> bool:
	return _attack != null


## True during the wind-up (the part the opponent has to read).
func in_startup() -> bool:
	return _attack != null and _t < _attack.startup


## True while the blade can hit (used by the petal sword trail).
func is_hit_window_open() -> bool:
	return _hit_detector != null and _hit_detector.is_open()


func is_combo_window_open() -> bool:
	return _combo_open


## Index of the current attack in the weapon's list (-1 = none). For tests/debug.
func current_attack_index() -> int:
	return _attack_index


func is_counter_attack() -> bool:
	return _attack != null and _is_counter


## Seconds into the current attack (attack time, already speed-scaled). 0 if none.
func attack_time() -> float:
	return _t if _attack != null else 0.0


## Seconds (local time) until the blade becomes dangerous; 0 if already
## active or not attacking. The AI and the demo use this to time parries.
func time_until_active() -> float:
	if _attack == null or _t >= _attack.startup:
		return 0.0
	return (_attack.startup - _t) / _speed_mult()


## World velocity the swing wants (forward lunge). Zero when not attacking.
func get_attack_motion() -> Vector3:
	if _attack == null:
		return Vector3.ZERO
	var lunge_start: float = _attack.startup * 0.5
	var lunge_end: float = _attack.startup + _attack.active
	if _t < lunge_start or _t > lunge_end:
		return Vector3.ZERO
	var lunge: float = _attack.lunge_distance
	var target: Fighter = _fighter.get_aim_target()
	if target != null:
		var dist: float = _fighter.flat_distance_to(target)
		if dist < _fighter.tuning.lunge_min_distance:
			return Vector3.ZERO
		lunge += lunge_magnet_extra(dist, _fighter.weapon.ideal_distance, _fighter.tuning.attack_magnet_max)
	var speed: float = lunge / (lunge_end - lunge_start) * _speed_mult()
	return _fighter.get_forward() * speed


## Extra lunge (metres) so a slightly-too-far swing still connects.
## ideal = the weapon's ideal_distance. Pure function so it can be unit tested.
static func lunge_magnet_extra(distance: float, ideal: float, magnet_max: float) -> float:
	return clampf(distance - ideal, 0.0, magnet_max)


# ------------------------------------------------------------------ per tick

## Called by the fighter each physics tick, before tick().
func handle_input(input: FighterInput) -> void:
	if input.heavy_pressed:
		_buffer = Buffered.HEAVY
		_buffer_age = 0.0
	elif input.light_pressed:
		_buffer = Buffered.LIGHT
		_buffer_age = 0.0
	_try_consume_buffer(input)


## Advances the current attack by dt (the fighter's local, time-scaled delta).
func tick(dt: float) -> void:
	_buffer_age += dt
	if _attack == null:
		return
	_t += dt * _speed_mult()
	_apply_pose()
	if use_data_timing:
		_run_data_timeline()
	_hit_detector.sweep()
	if _attack != null and _t >= _attack.total_time():
		_end_attack()
	_try_consume_buffer(null)


## Stops the current attack immediately (we got hit, staggered, ...).
func interrupt() -> void:
	_buffer = Buffered.NONE
	if _attack == null:
		return
	_attack = null   # cleared first so close_hit_window() doesn't switch to RECOVERY
	close_hit_window()
	close_combo_window()
	_attack_index = -1
	_chain_step = 0
	_buffer = Buffered.NONE
	_fighter.body.set_arms_pose(Vector3.ZERO)
	_fighter.body.set_arms_thrust(0.0)
	_fighter.body.set_telegraph(false)


# ------------------------------------------------------------------ windows (animation call targets)

func open_hit_window() -> void:
	_hit_opened = true
	_fighter.body.set_telegraph(false)
	_hit_detector.open_window()
	if _attack != null:
		swing_active.emit(_attack)


func close_hit_window() -> void:
	if _hit_detector.is_open():
		_hit_detector.close_window()
	_hit_closed = true
	if _attack != null and _fighter.state != CombatTypes.State.DEAD:
		_fighter.set_state(CombatTypes.State.RECOVERY)


func open_combo_window() -> void:
	_combo_open = true
	_combo_opened = true


func close_combo_window() -> void:
	_combo_open = false
	_combo_closed = true


# ------------------------------------------------------------------ network puppet
# On a LAN client the server decides every attack. These functions only SHOW
# the swing the server reports: no hit detection, no stamina, no state changes.

## Show attack `index` at `t` seconds in (server time `age` seconds ago, so it is
## moved forward to "now"). index -1 = not attacking.
func puppet_set(index: int, t: float, counter: bool, age: float) -> void:
	if index < 0:
		if _attack != null:
			_puppet_clear()
		_puppet_ended_index = -1
		return
	var attack: AttackData = _fighter.weapon.get_attack(index)
	if attack == null:
		return
	if index != _attack_index:
		# A stale snapshot of the attack we just finished: ignore.
		if index == _puppet_ended_index and t > 0.1:
			return
		_attack = attack
		_attack_index = index
		_is_counter = counter
		_t = t + age * _speed_mult()
		if _t >= attack.total_time():
			_puppet_clear()
			return
		_hit_opened = _t >= attack.startup
		_fighter.body.set_telegraph(attack.unparryable and not _hit_opened)
		_apply_pose()
		attack_started.emit(attack)
	else:
		_is_counter = counter
		var target: float = t + age * _speed_mult()
		if absf(target - _t) > 0.06:
			_t = target   # drifted: follow the server


## Client prediction: start the swing this device's player just pressed,
## before the server confirms it. Returns false if no attack can start.
func puppet_predict(heavy: bool) -> bool:
	var in_window: bool = _attack != null and _t >= _attack.combo_window_open 		and _t < _attack.combo_window_close
	var next: int = next_attack_index(_fighter.weapon, _attack_index, heavy, in_window, _fighter.skills)
	if next < 0 or (_attack != null and not in_window):
		return false
	_puppet_ended_index = -1
	_attack_index = -1      # force a fresh start
	puppet_set(next, 0.0, false, 0.0)
	return true


## Advance the shown swing by dt (local, time-scaled). Plays the swing sound
## when the blade becomes active.
func puppet_tick(dt: float) -> void:
	if _attack == null:
		return
	_t += dt * _speed_mult()
	if not _hit_opened and _t >= _attack.startup:
		_hit_opened = true
		_fighter.body.set_telegraph(false)
		swing_active.emit(_attack)
	if _t >= _attack.total_time():
		_puppet_ended_index = _attack_index
		_puppet_clear()
		return
	_apply_pose()


func _puppet_clear() -> void:
	_attack = null
	_attack_index = -1
	_is_counter = false
	_fighter.body.set_arms_pose(Vector3.ZERO)
	_fighter.body.set_arms_thrust(0.0)
	_fighter.body.set_telegraph(false)


# ------------------------------------------------------------------ chain logic

## Which attack index follows. Pure function so it can be unit tested.
##  current_index: attack now playing (-1 = none)
##  heavy: the press was Heavy (else Light)
##  in_window: the combo window is open
## Returns -1 if no attack may start now.
## skills: the fighter's skill-tree techniques; a chain step that needs a
## technique the fighter doesn't have ends the chain (null = no techniques).
static func next_attack_index(weapon: WeaponData, current_index: int, heavy: bool,
		in_window: bool, skills: SkillSet = null) -> int:
	if current_index < 0:
		return weapon.heavy_start if heavy else weapon.light_start
	if not in_window:
		return -1
	var current: AttackData = weapon.get_attack(current_index)
	if current == null:
		return -1
	var next: int = current.next_on_heavy if heavy else current.next_on_light
	var next_attack: AttackData = weapon.get_attack(next)
	if next_attack != null and next_attack.requires_skill != &"" 			and (skills == null or not skills.allows(next_attack.requires_skill)):
		return -1
	return next


## Skill-tree technique that starts outside a normal chain, or -1:
##  Wind Step: Light pressed while dodging → dash slash
##  Riposte:   Heavy pressed in the counter window after a perfect parry
## Pure function so it can be unit tested.
static func technique_attack(weapon: WeaponData, skills: SkillSet, heavy: bool, dodging: bool,
		has_counter: bool) -> int:
	if skills == null:
		return -1
	if not heavy and dodging and skills.has(SkillTree.WIND_STEP) and weapon.get_attack(weapon.dash_attack) != null:
		return weapon.dash_attack
	if heavy and has_counter and skills.has(SkillTree.RIPOSTE) and weapon.get_attack(weapon.riposte_attack) != null:
		return weapon.riposte_attack
	return -1


func _try_consume_buffer(input: FighterInput) -> void:
	if _buffer == Buffered.NONE:
		return
	if _buffer_age > _fighter.tuning.input_buffer_time:
		_buffer = Buffered.NONE
		return
	var heavy: bool = _buffer == Buffered.HEAVY
	var action: CombatTypes.Action = CombatTypes.Action.HEAVY if heavy else CombatTypes.Action.LIGHT
	var next: int = -1
	if not _fighter.vitals.can_use_stamina():
		return # exhausted: keep the press buffered in case stamina comes back
	if _attack == null:
		var dodging: bool = _fighter.state == CombatTypes.State.DODGING
		var technique: int = technique_attack(_fighter.weapon, _fighter.skills, heavy, dodging,
			_fighter.defense.has_counter())
		if technique >= 0 and (dodging or CombatTypes.can_do(_fighter.state, action)):
			next = technique
			_chain_step = 0
			if technique == _fighter.weapon.riposte_attack:
				_fighter.defense.consume_counter()
		elif CombatTypes.can_do(_fighter.state, action):
			next = next_attack_index(_fighter.weapon, -1, heavy, false)
			_chain_step = 0
	elif _combo_open:
		next = next_attack_index(_fighter.weapon, _attack_index, heavy, true, _fighter.skills)
		if next >= 0:
			_chain_step += 1
	if next >= 0:
		_buffer = Buffered.NONE
		_start_attack(next, input)


func _start_attack(index: int, input: FighterInput) -> void:
	var attack: AttackData = _fighter.weapon.get_attack(index)
	if attack == null:
		push_error("CombatComponent: weapon has no attack at index %d" % index)
		return
	if _hit_detector.is_open():
		_hit_detector.close_window()
	_attack = attack
	_attack_index = index
	_t = 0.0
	_hit_opened = false
	_hit_closed = false
	_combo_open = false
	_combo_opened = false
	_combo_closed = false
	_is_counter = _chain_step == 0 and not attack.is_heavy() and _fighter.defense.consume_counter()
	var cost: float = _fighter.weapon.heavy_stamina_cost if attack.is_heavy() else _fighter.weapon.light_stamina_cost
	_fighter.vitals.spend_stamina(cost)

	var state: CombatTypes.State = CombatTypes.State.COMBO
	if _chain_step == 0:
		state = CombatTypes.State.HEAVY_ATTACK if attack.is_heavy() else CombatTypes.State.LIGHT_ATTACK
	_fighter.set_state(state)

	# Without an opponent to aim at, attack toward the stick direction.
	if _fighter.get_aim_target() == null and input != null and input.move_dir.length() > 0.3:
		_fighter.rotation.y = Fighter.yaw_from_direction(input.move_dir)
	_fighter.body.set_telegraph(attack.unparryable)
	attack_started.emit(attack)


func _run_data_timeline() -> void:
	var a: AttackData = _attack
	if not _hit_opened and _t >= a.startup:
		open_hit_window()
	if _hit_opened and not _hit_closed and _t >= a.startup + a.active:
		close_hit_window()
	var has_window: bool = a.combo_window_close > a.combo_window_open
	if has_window and not _combo_opened and _t >= a.combo_window_open:
		open_combo_window()
	if _combo_open and not _combo_closed and _t >= a.combo_window_close:
		close_combo_window()


func _end_attack() -> void:
	close_combo_window()
	_attack = null
	_attack_index = -1
	_chain_step = 0      # missing the window resets the chain
	_fighter.body.set_arms_pose(Vector3.ZERO)
	_fighter.body.set_arms_thrust(0.0)
	if _fighter.state == CombatTypes.State.RECOVERY or CombatTypes.is_attacking(_fighter.state):
		_fighter.set_state(CombatTypes.State.IDLE)


## Light attacks are sped up by the weapon and the style; heavies are not.
## Counter attacks are faster still.
func _speed_mult() -> float:
	if _attack == null or _attack.is_heavy():
		return 1.0
	var mult: float = _fighter.weapon.light_speed_mult * _fighter.style.light_attack_speed_mult
	if _is_counter:
		mult *= _fighter.tuning.counter_speed_mult
	return mult


## Placeholder procedural swing: rest → swing_from (wind-up) → swing_to (slash) → rest.
func _apply_pose() -> void:
	var a: AttackData = _attack
	var pose_deg: Vector3
	if _t < a.startup:
		pose_deg = Vector3.ZERO.lerp(a.swing_from, _ease_out(_t / a.startup))
	elif _t < a.startup + a.active:
		pose_deg = a.swing_from.lerp(a.swing_to, smoothstep(0.0, 1.0, (_t - a.startup) / a.active))
	else:
		var u: float = clampf((_t - a.startup - a.active) / a.recovery, 0.0, 1.0)
		pose_deg = a.swing_to.lerp(Vector3.ZERO, smoothstep(0.0, 1.0, u))
	_fighter.body.set_arms_pose(Vector3(deg_to_rad(pose_deg.x), deg_to_rad(pose_deg.y),
		deg_to_rad(pose_deg.z)))
	_fighter.body.set_arms_thrust(a.thrust_distance * thrust_curve(_t, a))


## 0 → 1 → 0 over an attack: arms shoot forward during the active window
## and pull back during recovery. Pure function for tests.
static func thrust_curve(t: float, a: AttackData) -> float:
	if t < a.startup:
		return 0.0
	if t < a.startup + a.active:
		return smoothstep(0.0, 1.0, (t - a.startup) / a.active)
	return 1.0 - smoothstep(0.0, 1.0, (t - a.startup - a.active) / maxf(a.recovery * 0.6, 0.01))


static func _ease_out(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return 1.0 - (1.0 - u) * (1.0 - u)


func _on_blade_hit(target: Fighter, point: Vector3) -> void:
	if _attack == null or target.state == CombatTypes.State.DEAD:
		return
	var attack: AttackData = _attack
	var mult: float = _fighter.tuning.counter_damage_mult if _is_counter else 1.0
	# The victim decides: hit, block, perfect parry (we get staggered) or dodge.
	var outcome: DefenseComponent.Outcome = target.receive_attack(_fighter, attack, point, mult)
	if outcome == DefenseComponent.Outcome.HIT:
		hit_landed.emit(target, attack, point)
	attack_resolved.emit(target, attack, outcome)
