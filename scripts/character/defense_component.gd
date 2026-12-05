## defense_component.gd
## Child node of a Fighter that handles everything defensive
## (CLAUDE.md sections 4.4 and 4.5):
##  - Parry:  press → perfect-parry window (weapon parry_window, 0.20 s katana).
##            Window ends with the button released → 0.35 s recovery, can't parry
##            again (anti-spam), and if nothing was parried, a small stamina cost.
##  - Block:  keep holding parry after the window → BLOCKING.
##  - Late parry: pressing up to 0.08 s AFTER being hit turns the hit into a block.
##  - Dodge:  short dash, invincible for the first 0.15 s, then a short recovery.
##  - Counter: after a perfect parry, the next light attack within 1 s is a counter.
## resolve_incoming() decides what an incoming blade does to us; the Fighter
## then applies the outcome. Timing uses the fighter's own local clock.
class_name DefenseComponent
extends Node

enum Outcome { HIT, BLOCKED, PARRIED, DODGED }

## Every parry attempt that met (or missed) an attack, for the Training readout.
signal parry_judged(result: ParryJudge.Result, lead_ms: float)
## A parry window ended without anything to parry.
signal parry_whiffed
signal dodge_started(direction: Vector3)

var _fighter: Fighter
var _parry_held: bool = false
var _press_time: float = -1.0       # local clock time of the last parry press
var _window_had_hit: bool = false
var _parry_cooldown: float = 0.0
var _owns_recovery: bool = false    # true while RECOVERY is a parry/dodge recovery
var _recovery_left: float = 0.0
var _dodge_left: float = 0.0
var _iframes_left: float = 0.0
var _dodge_velocity: Vector3 = Vector3.ZERO
var _dodge_buffer_age: float = INF
var _dodge_buffer_dir: Vector3 = Vector3.ZERO
var _counter_left: float = 0.0
## Last clean hit we took, kept briefly so a late parry can soften it.
var _last_hit: Dictionary = {}


func setup(fighter: Fighter) -> void:
	_fighter = fighter
	_fighter.state_changed.connect(_on_state_changed)


# ------------------------------------------------------------------ queries

func is_invulnerable() -> bool:
	return _fighter.state == CombatTypes.State.DODGING and _iframes_left > 0.0


## Dash velocity this tick. Starts fast and slows to zero by the end, so the
## dash covers exactly dodge_distance and doesn't slide on into recovery.
func get_dodge_velocity() -> Vector3:
	var t: float = _fighter.tuning.dodge_duration
	var progress: float = clampf(1.0 - _dodge_left / t, 0.0, 1.0)
	return _dodge_velocity * dodge_speed_profile(progress)


## Speed multiplier over the dash (progress 0..1). Averages 1.0 over the dash.
## Pure function for tests.
static func dodge_speed_profile(progress: float) -> float:
	return 2.0 * (1.0 - clampf(progress, 0.0, 1.0))


func has_counter() -> bool:
	return _counter_left > 0.0


## Uses up the counter window. Returns true if a counter was available.
func consume_counter() -> bool:
	if _counter_left <= 0.0:
		return false
	_counter_left = 0.0
	return true


## The defender's perfect-parry window (from the weapon; never differs by style).
func parry_window() -> float:
	return _fighter.weapon.parry_window


# ------------------------------------------------------------------ input / tick

## Called every physics tick BEFORE the combat component (defence has priority).
func handle_input(input: FighterInput) -> void:
	_parry_held = input.parry_held or input.parry_pressed
	if input.dodge_pressed:
		_dodge_buffer_age = 0.0
		_dodge_buffer_dir = input.move_dir
	_try_dodge()
	if input.parry_pressed:
		# Local presses happen "now"; a network press happened a little earlier.
		var press_t: float = _fighter.local_time - input.parry_press_age * _fighter.local_time_scale
		_on_parry_pressed(press_t, input.parry_press_age)


func tick(dt: float) -> void:
	_parry_cooldown = maxf(_parry_cooldown - dt, 0.0)
	_counter_left = maxf(_counter_left - dt, 0.0)
	_dodge_buffer_age += dt
	if not _last_hit.is_empty() and tick_clock() - float(_last_hit["tick_time"]) > _fighter.tuning.late_parry_grace + 0.1:
		_last_hit.clear()

	match _fighter.state:
		CombatTypes.State.PARRY_WINDOW:
			if _fighter.local_time - _press_time > parry_window() + ParryJudge.EPSILON:
				_end_parry_window()
		CombatTypes.State.BLOCKING:
			if not _parry_held:
				_fighter.set_state(CombatTypes.State.IDLE)
		CombatTypes.State.DODGING:
			_dodge_left -= dt
			_iframes_left -= dt
			if _dodge_left <= 0.0:
				_fighter.stop_horizontal_motion()
				_dodge_velocity = Vector3.ZERO
				_enter_recovery(_fighter.tuning.dodge_recovery)
		CombatTypes.State.RECOVERY:
			if _owns_recovery:
				_recovery_left -= dt
				if _recovery_left <= 0.0:
					_owns_recovery = false
					_fighter.set_state(CombatTypes.State.IDLE)
	_try_dodge() # a buffered dodge fires as soon as it is allowed


# ------------------------------------------------------------------ parry

## press_t: when the button was pressed, on our local clock (now, or a little
## earlier for a LAN client's press). age: the same, in real seconds before now.
func _on_parry_pressed(press_t: float, age: float) -> void:
	var state: CombatTypes.State = _fighter.state
	# Pressed just after being hit (or, over the network, pressed before the hit
	# but the message arrived after it): maybe a late / perfect parry.
	if state == CombatTypes.State.HIT_STUN and not _last_hit.is_empty():
		_try_late_parry(press_t, age)
		return
	if _parry_cooldown > 0.0 or not CombatTypes.can_do(state, CombatTypes.Action.PARRY):
		return
	_press_time = press_t
	_window_had_hit = false
	_fighter.set_state(CombatTypes.State.PARRY_WINDOW)


func _end_parry_window() -> void:
	# Anti-spam: no new parry window for parry_recovery seconds after ANY window,
	# even one held into a block (else block → release → press = free windows).
	_parry_cooldown = _fighter.tuning.parry_recovery
	if _parry_held:
		# Held on purpose: this is a block, not a failed parry (no extra cost).
		_fighter.set_state(CombatTypes.State.BLOCKING)
	else:
		if not _window_had_hit:
			_fighter.vitals.spend_stamina(_fighter.tuning.failed_parry_stamina)
			parry_whiffed.emit()
		_enter_recovery(_fighter.tuning.parry_recovery)


func _try_late_parry(press_t: float, age: float) -> void:
	var hit: Dictionary = _last_hit
	_last_hit = {}
	if hit["unparryable"] or not hit["from_front"]:
		return
	# Judged on the real physics-tick clock, not our local clock: our local clock
	# is frozen by the hit-stop right after a hit, which would make every press
	# during the freeze look "on time".
	var j: Dictionary = ParryJudge.judge(tick_clock() - age, float(hit["tick_time"]),
		parry_window(), _fighter.tuning.late_parry_grace)
	var result: ParryJudge.Result = j["result"]
	if result == ParryJudge.Result.MISS or result == ParryJudge.Result.EARLY:
		return
	parry_judged.emit(result, j["lead_ms"])
	_press_time = press_t
	_window_had_hit = true
	if result == ParryJudge.Result.PERFECT:
		# Pressed on the very same physics tick as the hit (the attacker's code just
		# happened to run first), or a LAN press that was made before the hit but
		# arrived after it. Count it as a perfect parry after all.
		_fighter.undo_hit_as_parry(hit)
	else:
		_fighter.undo_hit_as_block(hit)


## Called by the Fighter after a perfect parry: open the counter window.
func on_parry_success() -> void:
	_window_had_hit = true
	_counter_left = _fighter.tuning.counter_window + _fighter.skills.counter_window_bonus


# ------------------------------------------------------------------ dodge

func _try_dodge() -> void:
	if _dodge_buffer_age > _fighter.tuning.input_buffer_time:
		return
	var state: CombatTypes.State = _fighter.state
	if not CombatTypes.can_do(state, CombatTypes.Action.DODGE):
		return
	if not _fighter.vitals.can_use_stamina():
		return
	_dodge_buffer_age = INF
	if _fighter.combat.is_busy():
		_fighter.combat.interrupt() # dodge-cancel of an attack's recovery
	var dir: Vector3 = _dodge_buffer_dir
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.2 else -_fighter.get_forward()
	var t: CombatTuning = _fighter.tuning
	_fighter.vitals.spend_stamina(t.dodge_stamina * _fighter.style.dodge_stamina_mult)
	_dodge_left = t.dodge_duration
	_iframes_left = t.dodge_invincible_time
	var distance: float = t.dodge_distance * _fighter.style.dodge_distance_mult
	_dodge_velocity = dir * (distance / t.dodge_duration)
	_fighter.set_state(CombatTypes.State.DODGING)
	dodge_started.emit(dir)


func _enter_recovery(duration: float) -> void:
	_fighter.set_state(CombatTypes.State.RECOVERY)
	_owns_recovery = true   # set after set_state: _on_state_changed clears it
	_recovery_left = duration


# ------------------------------------------------------------------ incoming attacks

## Decides what an incoming blade does to us. Does not apply damage itself.
func resolve_incoming(attacker: Fighter, attack: AttackData) -> Outcome:
	if is_invulnerable():
		return Outcome.DODGED
	var front: bool = is_in_front(attacker)
	var now: float = _fighter.local_time
	if not attack.unparryable and front:
		if _fighter.state == CombatTypes.State.PARRY_WINDOW:
			var j: Dictionary = ParryJudge.judge(_press_time, now, parry_window(),
				_fighter.tuning.late_parry_grace)
			parry_judged.emit(j["result"], j["lead_ms"])
			_window_had_hit = true
			return Outcome.PARRIED
		if _fighter.state == CombatTypes.State.BLOCKING:
			return Outcome.BLOCKED
	# We will be hit. If parry was pressed recently, tell the player it was early.
	if _press_time >= 0.0 and now - _press_time < 1.0 and not attack.unparryable:
		var early: Dictionary = ParryJudge.judge(_press_time, now, parry_window(),
			_fighter.tuning.late_parry_grace)
		if early["result"] == ParryJudge.Result.EARLY:
			parry_judged.emit(early["result"], early["lead_ms"])
	_last_hit = {
		"time": now, "tick_time": tick_clock(), "attacker": attacker, "attack": attack,
		"unparryable": attack.unparryable, "from_front": front, "damage": 0.0,
	}
	return Outcome.HIT


## Real (unscaled) game time in seconds, counted in physics ticks. Used for
## late parries, which must not be fooled by hit-stop freezing local time.
static func tick_clock() -> float:
	return Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)


## The Fighter fills in how much damage the hit did (needed to refund a late parry).
func record_hit_damage(damage: float) -> void:
	if not _last_hit.is_empty():
		_last_hit["damage"] = damage


## True if `other` is within the guard angle in front of us.
func is_in_front(other: Node3D) -> bool:
	var to_other: Vector3 = other.global_position - _fighter.global_position
	to_other.y = 0.0
	if to_other.length_squared() < 0.0001:
		return true
	var cos_limit: float = cos(deg_to_rad(_fighter.tuning.guard_half_angle_deg))
	return _fighter.get_forward().dot(to_other.normalized()) >= cos_limit


func _on_state_changed(_old: CombatTypes.State, new_state: CombatTypes.State) -> void:
	if new_state != CombatTypes.State.RECOVERY:
		_owns_recovery = false
	if new_state != CombatTypes.State.DODGING:
		_iframes_left = 0.0
		_dodge_velocity = Vector3.ZERO
