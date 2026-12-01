## stamina_posture_component.gd
## A fighter's "vitals": health now, stamina and posture in Milestone 4.
## Pure number-keeping with signals; it never changes the combat state itself.
class_name StaminaPostureComponent
extends Node

signal health_changed(current: float, maximum: float)
signal died

var max_health: float = 100.0
var health: float = 100.0
## Training mode: health never reaches 0, it refills instead.
var infinite_health: bool = false


func setup(tuning: CombatTuning) -> void:
	max_health = tuning.max_health
	reset()


## Full health (start of a round).
func reset() -> void:
	health = max_health
	health_changed.emit(health, max_health)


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


func is_dead() -> bool:
	return health <= 0.0


## New health after damage, never below 0. Pure function for unit tests.
static func apply_damage(current: float, amount: float) -> float:
	return maxf(current - maxf(amount, 0.0), 0.0)
