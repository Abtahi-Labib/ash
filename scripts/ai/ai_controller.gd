## ai_controller.gd
## Drives a Fighter for the AI (CLAUDE.md section 8). It is the AI's "hands
## and eyes":
##  - EYES: every tick it records a snapshot of the opponent's visible combat
##    state (state, which attack, how long until the blade is dangerous, health,
##    stamina, posture). The brain may only look at snapshots that are at least
##    `reaction_time` old — it never reads the opponent's buttons.
##  - HANDS: the brain schedules button presses for exact times and sets a move
##    direction; this turns them into the same FighterInput a player makes.
## The decisions themselves live in AIBrain.
class_name AIController
extends FighterController

const SNAPSHOT_KEEP: float = 2.0

var difficulty: AIDifficulty
var target: Fighter
var brain: AIBrain

## World direction the brain wants to walk (length 0..1).
var move_dir: Vector3 = Vector3.ZERO
## Hold the parry button until this local time (blocking).
var hold_parry_until: float = -1.0

var _snapshots: Array[Dictionary] = []
var _queue: Array[Dictionary] = []     # {"at": float, "button": String}
var _opp_attack_serial: int = 0
var rng := RandomNumberGenerator.new()


## Call before use. seed_value < 0 = random seed.
func setup(opponent: Fighter, diff: AIDifficulty, seed_value: int = -1) -> void:
	target = opponent
	difficulty = diff
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	brain = AIBrain.new(self)
	opponent.combat.attack_started.connect(func(_a: AttackData) -> void: _opp_attack_serial += 1)


func gather_input(me: Fighter) -> FighterInput:
	var input := FighterInput.new()
	if target == null or not is_instance_valid(target) or difficulty == null:
		return input
	var now: float = me.local_time
	_record(now)
	brain.update(me, target, now)

	input.move_dir = move_dir.limit_length(1.0)
	for i: int in range(_queue.size() - 1, -1, -1):
		var item: Dictionary = _queue[i]
		if float(item["at"]) <= now:
			match String(item["button"]):
				"light": input.light_pressed = true
				"heavy": input.heavy_pressed = true
				"parry": input.parry_pressed = true
				"dodge": input.dodge_pressed = true
				"lock_on": input.lock_on_pressed = true
				"finisher": input.finisher_pressed = true
			_queue.remove_at(i)
	input.parry_held = now < hold_parry_until
	return input


# ------------------------------------------------------------------ hands

## Press `button` at local time `at` (now or later).
func press_at(button: String, at: float) -> void:
	_queue.append({"at": at, "button": button})


func has_queued(button: String = "") -> bool:
	if button == "":
		return not _queue.is_empty()
	for item: Dictionary in _queue:
		if item["button"] == button:
			return true
	return false


## Forget planned presses (we got hit, the plan is void).
func clear_queue() -> void:
	_queue.clear()


# ------------------------------------------------------------------ eyes

func _record(now: float) -> void:
	var c: CombatComponent = target.combat
	var attack: AttackData = c.current_attack()
	_snapshots.append({
		"t": now,
		"state": target.state,
		"attack": attack,
		"serial": _opp_attack_serial,
		"until_active": c.time_until_active(),
		"in_startup": c.in_startup(),
		"position": target.global_position,
		"health": target.vitals.health,
		"stamina": target.vitals.stamina,
		"posture": target.vitals.posture,
		"max_posture": target.vitals.max_posture,
	})
	while not _snapshots.is_empty() and now - float(_snapshots[0]["t"]) > SNAPSHOT_KEEP:
		_snapshots.pop_front()


## What the AI is allowed to know right now: the newest snapshot that is at
## least `reaction_time` old. Empty until enough time has passed.
func perceive(now: float) -> Dictionary:
	var limit: float = now - difficulty.reaction_time
	for i: int in range(_snapshots.size() - 1, -1, -1):
		if float(_snapshots[i]["t"]) <= limit + 0.0001:
			return _snapshots[i]
	return {}
