## stamina_posture_component.gd
## A fighter's "vitals" (CLAUDE.md section 4.6): health, stamina and posture.
## Pure number-keeping with signals; it never changes the combat state itself
## (the Fighter listens to `posture_broken` and acts on it).
##  - Health:  0..100, round lost at 0.
##  - Stamina: spent by attacks, dodges, blocking, failed parries. Regenerates
##             after a short delay. At 0 you are "exhausted": no attacks or
##             dodges until it is back to 30.
##  - Posture: fills up from blocking and being parried. Decays after 2 s of
##             no pressure. At max → posture broken (finisher opening).
class_name StaminaPostureComponent
extends Node

signal health_changed(current: float, maximum: float)
signal stamina_changed(current: float, maximum: float)
signal posture_changed(current: float, maximum: float)
signal died
signal posture_broken

var tuning: CombatTuning

var max_health: float = 100.0
var health: float = 100.0
## Training mode: health never reaches 0, it refills instead.
var infinite_health: bool = false

var max_stamina: float = 100.0
var stamina: float = 100.0
var exhausted: bool = false
var _regen_wait: float = 0.0

## Skill-tree boosts (1 = normal): stamina regeneration and posture decay speed.
var regen_mult: float = 1.0
var posture_decay_mult: float = 1.0

var max_posture: float = 100.0
var posture: float = 0.0
var _posture_wait: float = 0.0


func setup(t: CombatTuning) -> void:
	tuning = t
	max_health = t.max_health
	max_stamina = t.max_stamina
	max_posture = t.max_posture
	reset()


## Full health and stamina, empty posture (start of a round).
func reset() -> void:
	health = max_health
	stamina = max_stamina
	exhausted = false
	_regen_wait = 0.0
	posture = 0.0
	_posture_wait = 0.0
	health_changed.emit(health, max_health)
	stamina_changed.emit(stamina, max_stamina)
	posture_changed.emit(posture, max_posture)


## Called every physics tick with the fighter's local delta.
## blocking: true while the block is held (drains instead of regenerating).
func tick(dt: float, blocking: bool) -> void:
	_tick_stamina(dt, blocking)
	_tick_posture(dt)


# ------------------------------------------------------------------ health

## Applies damage. Returns true if this damage killed the fighter.
func take_damage(amount: float) -> bool:
	if health <= 0.0:
		return false
	health = apply_damage(health, amount)
	if health <= 0.0 and infinite_health:
		health = max_health # Training dummy: refill instead of dying.
	health_changed.emit(health, max_health)
	if health <= 0.0:
		died.emit()
		return true
	return false


func heal(amount: float) -> void:
	if health <= 0.0:
		return
	health = minf(health + amount, max_health)
	health_changed.emit(health, max_health)


func is_dead() -> bool:
	return health <= 0.0


## New health after damage, never below 0. Pure function for unit tests.
static func apply_damage(current: float, amount: float) -> float:
	return maxf(current - maxf(amount, 0.0), 0.0)


# ------------------------------------------------------------------ stamina

## True if stamina allows attacking / dodging right now.
func can_use_stamina() -> bool:
	return not exhausted


## Spends stamina (never below 0). Reaching 0 makes the fighter exhausted.
func spend_stamina(amount: float) -> void:
	if amount <= 0.0:
		return
	stamina = maxf(stamina - amount, 0.0)
	_regen_wait = tuning.stamina_regen_delay
	if stamina <= 0.0:
		exhausted = true
	stamina_changed.emit(stamina, max_stamina)


func _tick_stamina(dt: float, blocking: bool) -> void:
	var before: float = stamina
	if blocking:
		stamina = maxf(stamina - tuning.block_stamina_per_second * dt, 0.0)
		_regen_wait = tuning.stamina_regen_delay
		if stamina <= 0.0:
			exhausted = true
	else:
		var regen_time: float = _consume_wait(dt, "_regen_wait")
		stamina = minf(stamina + tuning.stamina_regen_per_second * regen_mult * regen_time, max_stamina)
	if exhausted and stamina >= tuning.exhausted_recover_at:
		exhausted = false
	if stamina != before:
		stamina_changed.emit(stamina, max_stamina)


# ------------------------------------------------------------------ posture

## Adds posture damage. Returns true if this broke the posture.
func add_posture(amount: float) -> bool:
	if amount <= 0.0 or posture >= max_posture:
		return false
	posture = minf(posture + amount, max_posture)
	_posture_wait = tuning.posture_decay_delay
	posture_changed.emit(posture, max_posture)
	if posture >= max_posture:
		posture_broken.emit()
		return true
	return false


## Empties the posture bar (after a posture break ends).
func reset_posture() -> void:
	posture = 0.0
	_posture_wait = 0.0
	posture_changed.emit(posture, max_posture)


func _tick_posture(dt: float) -> void:
	if posture <= 0.0 or posture >= max_posture:
		return # a full bar stays full until the break is over
	var decay_time: float = _consume_wait(dt, "_posture_wait")
	if decay_time <= 0.0:
		return
	posture = maxf(posture - tuning.posture_decay_per_second * posture_decay_mult * decay_time, 0.0)
	posture_changed.emit(posture, max_posture)


## Counts a delay timer down by dt and returns the part of dt left AFTER the
## delay ran out (so no time is lost on the tick the delay ends).
func _consume_wait(dt: float, timer_name: String) -> float:
	var wait: float = get(timer_name)
	if wait <= 0.0:
		return dt
	wait -= dt
	set(timer_name, maxf(wait, 0.0))
	return maxf(-wait, 0.0)
