## training_dummy_controller.gd
## Drives the Training-mode dummy (CLAUDE.md section 1, mode 2):
##   STAND          - does nothing (practice your attacks)
##   ATTACK_SLOW    - steps into range and does one light attack every
##                    `slow_interval` seconds (the "parry feel test" attacker)
##   ATTACK_RANDOM  - random lights, heavies and combos at random intervals
## It produces the same FighterInput a player would, nothing more.
class_name TrainingDummyController
extends FighterController

enum Mode { STAND, ATTACK_SLOW, ATTACK_RANDOM }

const MODE_NAMES: Array[String] = ["Stand still", "Attack slowly", "Attack randomly"]

var mode: Mode = Mode.STAND
## The fighter the dummy faces and attacks.
var target: Fighter = null
## Seconds between attacks in ATTACK_SLOW.
var slow_interval: float = 1.5
## The dummy tries to stay this far from its target before attacking.
var preferred_distance: float = 1.8

var _timer: float = 0.0
## Presses waiting to be sent: [{"button": String, "at": float}]
var _queue: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


## Fixed seed: random mode becomes repeatable (useful for tests).
func set_seed(seed_value: int) -> void:
	_rng.seed = seed_value


func set_mode(new_mode: Mode) -> void:
	mode = new_mode
	_timer = 0.0
	_queue.clear()


func cycle_mode() -> Mode:
	set_mode(((mode + 1) % Mode.size()) as Mode)
	return mode


func gather_input(fighter: Fighter) -> FighterInput:
	var input := FighterInput.new()
	if target == null or not is_instance_valid(target):
		return input
	var dt: float = fighter.get_physics_process_delta_time() * fighter.local_time_scale
	_timer += dt

	# Always keep facing the target.
	if not fighter.lock_on.is_locked():
		input.lock_on_pressed = true

	if mode == Mode.STAND:
		return input

	# Spacing: walk in when too far, step back when too close.
	var dist: float = fighter.flat_distance_to(target)
	var to_target: Vector3 = target.global_position - fighter.global_position
	to_target.y = 0.0
	to_target = to_target.normalized()
	if dist > preferred_distance + 0.3:
		input.move_dir = to_target
	elif dist < preferred_distance - 0.5:
		input.move_dir = -to_target * 0.6

	match mode:
		Mode.ATTACK_SLOW:
			if _timer >= slow_interval and dist <= preferred_distance + 0.5:
				_timer = 0.0
				input.light_pressed = true
		Mode.ATTACK_RANDOM:
			_run_random(input, dist)
	return input


func _run_random(input: FighterInput, dist: float) -> void:
	if _queue.is_empty():
		if _timer >= 0.0 and dist <= preferred_distance + 0.5:
			_pick_random_string()
		return
	var next: Dictionary = _queue[0]
	if _timer >= next["at"]:
		_queue.pop_front()
		if next["button"] == "light":
			input.light_pressed = true
		else:
			input.heavy_pressed = true
		if _queue.is_empty():
			_timer = -_rng.randf_range(0.7, 2.0)   # pause before the next string


func _pick_random_string() -> void:
	_timer = 0.0
	var strings: Array = [
		["light"],
		["light", "light"],
		["light", "light", "light"],
		["heavy"],
		["light", "heavy"],
		["light", "light", "heavy"],
	]
	var chosen: Array = strings[_rng.randi_range(0, strings.size() - 1)]
	var at: float = 0.0
	for button: String in chosen:
		_queue.append({"button": button, "at": at})
		at += 0.38   # pressed during the previous attack's combo window
