## ai_brain.gd
## The AI's decisions (CLAUDE.md section 8) — a small state machine that
## should feel like a duelist, not a perfect bot.
##
## Modes:
##   CIRCLE    - strafe around at a comfortable distance, waiting for a moment
##   APPROACH  - walk in to striking distance, then ATTACK or PROBE
##   PROBE     - a single quick poke, then back off
##   ATTACK    - a planned string of attacks (chain length + mixups by difficulty)
##   DEFEND    - hold block for a moment when the opponent is close and dangerous
##   RECOVER   - step back after attacking / being hit / being parried
##   PUNISH    - hit back right after the opponent whiffs or gets parried
##   PRESSURE  - opponent's stamina low or posture high: attack more often
##
## Defence runs on top of every mode:
##  - GUARD: when close and not attacking, it sometimes raises its block in
##    advance (block_chance) — the only way anyone can block a fast attack,
##    because pressing block just before impact is a perfect parry.
##  - REACT: when the (delayed!) view of the opponent shows a NEW attack, it
##    decides once: parry / early-block a slow attack / dodge / mistake / take it
##    — using the difficulty's chances and a parry cooldown.
##  - It doesn't start its own attack while it sees yours coming (no trading).
class_name AIBrain
extends RefCounted

enum Mode { CIRCLE, APPROACH, PROBE, ATTACK, DEFEND, RECOVER, PUNISH, PRESSURE }

const MODE_NAMES: Array[String] = ["CIRCLE", "APPROACH", "PROBE", "ATTACK", "DEFEND", "RECOVER", "PUNISH", "PRESSURE"]
## Blade usually touches the target this long after its hit window opens.
const IMPACT_DELAY: float = 0.05
## Close enough to start swinging: the weapon's ideal distance + this much
## (attack magnetism covers the rest). Katana ≈ 1.85 m, spear ≈ 2.35 m.
const STRIKE_SLACK: float = 0.25
## Time between presses in a chain: lands inside each combo window.
const CHAIN_STEP: float = 0.38

var mode: Mode = Mode.CIRCLE
var c: AIController

var _mode_until: float = 0.0        # when the current mode times out
var _next_decision: float = 0.0     # when CIRCLE picks something new
var _handled_serial: int = 0        # last opponent attack we already decided on
var _parry_ready_at: float = 0.0    # parry cooldown
var _strafe_sign: float = 1.0
var _strafe_flip_at: float = 0.0
var _plan: Array[String] = []       # attack string still to press
var _plan_next_at: float = 0.0
var _was_hurt: bool = false
var _last_punish_serial: int = -1
var _guard_roll_at: float = 0.0     # next time we re-decide whether to guard

## Counters for tests / tuning.
var stats: Dictionary = {"parry_attempts": 0, "blocks": 0, "dodges": 0, "mistakes": 0,
	"attacks_planned": 0, "punishes": 0, "finishers": 0, "defence_decisions": 0}


func _init(controller: AIController) -> void:
	c = controller


func _diff() -> AIDifficulty:
	return c.difficulty


func _roll(chance: float) -> bool:
	return c.rng.randf() < chance


# ================================================================== main loop

func update(me: Fighter, opp: Fighter, now: float) -> void:
	c.move_dir = Vector3.ZERO
	if not me.is_alive() or not opp.is_alive() or me.input_locked:
		c.clear_queue()
		_plan.clear()
		return
	if not me.lock_on.is_locked() and not c.has_queued("lock_on"):
		c.press_at("lock_on", now)

	# Our own trouble: hit, staggered, broken → plans are void, back off after.
	var hurt: bool = me.state in [CombatTypes.State.HIT_STUN, CombatTypes.State.POSTURE_BROKEN,
		CombatTypes.State.FINISHER_VICTIM]
	if hurt:
		c.clear_queue()
		_plan.clear()
		_was_hurt = true
		return
	if _was_hurt:
		_was_hurt = false
		_set_mode(Mode.RECOVER, now, c.rng.randf_range(0.4, 0.9))
	if me.state in [CombatTypes.State.FINISHER_ATTACKER]:
		return

	var seen: Dictionary = c.perceive(now)
	if seen.is_empty():
		return
	var dist: float = me.flat_distance_to(opp)

	if _try_finisher(me, seen, dist, now):
		return
	_react_to_attack(me, seen, dist, now)
	_try_punish(me, seen, dist, now)
	_run_mode(me, opp, seen, dist, now)


# ================================================================== finisher

func _try_finisher(me: Fighter, seen: Dictionary, dist: float, now: float) -> bool:
	if seen["state"] != CombatTypes.State.POSTURE_BROKEN:
		return false
	if dist > me.tuning.finisher_range - 0.3:
		c.move_dir = _dir_to(me, seen["position"])   # close the gap
		return true
	if not c.has_queued("finisher") and me.can_start_finisher():
		if _roll(_diff().finisher_chance):
			c.press_at("finisher", now)
			stats["finishers"] += 1
		else:
			_set_mode(Mode.ATTACK, now, 1.0)   # hits it instead of finishing
			_plan_string(now, 2, false)
	return true


# ================================================================== defence

## Decide once per opponent attack, from the DELAYED view of it.
func _react_to_attack(me: Fighter, seen: Dictionary, dist: float, now: float) -> void:
	var attack: AttackData = seen["attack"]
	if attack == null or not bool(seen["in_startup"]) or int(seen["serial"]) == _handled_serial:
		return
	_handled_serial = int(seen["serial"])
	if dist > 3.6:
		return  # out of reach, ignore
	stats["defence_decisions"] += 1
	var impact: float = float(seen["t"]) + float(seen["until_active"]) + IMPACT_DELAY
	var time_left: float = impact - now
	if time_left < 0.02:
		return  # saw it too late: it's going to land
	if me.combat.is_busy() and not CombatTypes.can_do(me.state, CombatTypes.Action.DODGE):
		return  # committed to our own swing

	var d: AIDifficulty = _diff()
	var dodge_it: bool = attack.unparryable or attack.is_heavy()
	if dodge_it and _roll(d.dodge_vs_heavy_chance):
		var side: Vector3 = _side_dir(me) * (1.0 if _roll(0.5) else -1.0)
		c.press_at("dodge", maxf(now, impact - 0.12))
		_queue_move_for_dodge(side)
		stats["dodges"] += 1
		_plan.clear()
		return
	if attack.unparryable:
		return  # can't parry or block it; failed the dodge roll

	if now >= _parry_ready_at and _roll(d.perfect_parry_chance):
		# A good read: press inside the 0.2 s window before impact.
		c.press_at("parry", maxf(now, impact - c.rng.randf_range(0.03, 0.13)))
		_parry_ready_at = now + d.parry_cooldown
		stats["parry_attempts"] += 1
		_plan.clear()
		return
	if c.hold_parry_until > now:
		c.hold_parry_until = maxf(c.hold_parry_until, impact + 0.25)  # already guarding: keep it up
		return
	if time_left > 0.3 and _roll(d.block_chance):
		# Slow attack seen early: raise the block before the parry window could
		# catch it (a press inside the last 0.2 s would be a perfect parry).
		c.press_at("parry", maxf(now, impact - 0.45))
		c.hold_parry_until = impact + 0.25
		stats["blocks"] += 1
		_plan.clear()
		return
	if now >= _parry_ready_at and _roll(d.mistake_chance):
		# Human mistake: parry far too early → EARLY, gets hit.
		c.press_at("parry", maxf(now, impact - 0.38))
		_parry_ready_at = now + d.parry_cooldown
		stats["mistakes"] += 1
		_plan.clear()


var _dodge_move: Vector3 = Vector3.ZERO
var _dodge_move_until: float = 0.0


func _queue_move_for_dodge(dir: Vector3) -> void:
	_dodge_move = dir
	_dodge_move_until = INF   # cleared once the dodge has happened


# ================================================================== punish

func _try_punish(me: Fighter, seen: Dictionary, dist: float, now: float) -> void:
	if not CombatTypes.can_do(me.state, CombatTypes.Action.LIGHT) or me.combat.is_busy():
		return
	# After our own perfect parry: the counter window is open.
	var counter: bool = me.defense.has_counter()
	# Opponent whiffed: they are in recovery and close.
	var whiff: bool = seen["state"] == CombatTypes.State.RECOVERY and dist < 2.4
	if not counter and not whiff:
		return
	var serial: int = int(seen["serial"])
	if serial == _last_punish_serial:
		return
	_last_punish_serial = serial
	if _roll(_diff().punish_chance):
		_set_mode(Mode.PUNISH, now, 0.8)
		_plan.clear()
		_plan_string(now, 2 if counter else c.rng.randi_range(1, 2), false)
		stats["punishes"] += 1


# ================================================================== modes

func _run_mode(me: Fighter, opp: Fighter, seen: Dictionary, dist: float, now: float) -> void:
	# A dodge needs a direction held while it fires.
	if _dodge_move_until > 0.0:
		if c.has_queued("dodge"):
			c.move_dir = _dodge_move
			return
		_dodge_move_until = 0.0

	# Don't start swinging into an attack we can see coming (reads, not trades).
	var opp_attacking: bool = seen["attack"] != null and bool(seen["in_startup"]) and dist < 3.2
	if opp_attacking and not me.combat.is_busy() and mode != Mode.PUNISH:
		_plan_next_at = maxf(_plan_next_at, now + 0.1)

	_update_guard(me, dist, now)

	# Feed the planned attack string to the hands, step by step.
	if not _plan.is_empty() and now >= _plan_next_at and now >= c.hold_parry_until:
		if dist <= _strike_range(me) + 0.3 or me.combat.is_busy():
			c.press_at(_plan.pop_front(), now)
			_plan_next_at = now + CHAIN_STEP
		else:
			c.move_dir = _dir_to(me, opp.global_position)   # step in first
		return
	if not _plan.is_empty():
		return

	var pressure: bool = float(seen["stamina"]) < 30.0 \
		or float(seen["posture"]) > float(seen["max_posture"]) * 0.6
	match mode:
		Mode.ATTACK, Mode.PROBE, Mode.PUNISH:
			if not me.combat.is_busy() and now > _mode_until:
				_set_mode(Mode.RECOVER, now, c.rng.randf_range(0.3, 0.7))
		Mode.RECOVER:
			c.move_dir = -_dir_to(me, opp.global_position) * 0.8
			if now > _mode_until:
				_set_mode(Mode.CIRCLE, now, 0.0)
		Mode.DEFEND:
			c.hold_parry_until = maxf(c.hold_parry_until, now + 0.05)
			_circle(me, opp, dist, now, 0.4)
			if now > _mode_until:
				c.hold_parry_until = now
				_set_mode(Mode.CIRCLE, now, 0.0)
		Mode.APPROACH:
			c.move_dir = _dir_to(me, opp.global_position)
			if dist <= _strike_range(me):
				_start_attack(now, pressure)
			elif now > _mode_until:
				_set_mode(Mode.CIRCLE, now, 0.0)
		Mode.CIRCLE, Mode.PRESSURE:
			_circle(me, opp, dist, now, 1.0)
			if pressure and mode != Mode.PRESSURE:
				_set_mode(Mode.PRESSURE, now, 0.0)
			elif not pressure and mode == Mode.PRESSURE:
				_set_mode(Mode.CIRCLE, now, 0.0)
			if now >= _next_decision:
				_decide(me, dist, now, pressure)


func _decide(me: Fighter, dist: float, now: float, pressure: bool) -> void:
	var d: AIDifficulty = _diff()
	var aggression: float = clampf(d.aggression + (0.3 if pressure else 0.0), 0.0, 1.0)
	_next_decision = now + c.rng.randf_range(d.think_min, d.think_max) * (1.0 - aggression * 0.5)
	if me.vitals.stamina < 25.0:
		return  # catch our breath
	var r: float = c.rng.randf()
	if r < aggression:
		_set_mode(Mode.APPROACH, now, 2.5)
	elif r < aggression + 0.2:
		_set_mode(Mode.APPROACH, now, 2.5)
		_probe_next = true
	elif dist < 3.0 and r < aggression + 0.35:
		_set_mode(Mode.DEFEND, now, c.rng.randf_range(0.5, 1.0))
	else:
		_strafe_sign = -_strafe_sign


var _probe_next: bool = false


func _start_attack(now: float, pressure: bool) -> void:
	var d: AIDifficulty = _diff()
	if _probe_next:
		_probe_next = false
		_set_mode(Mode.PROBE, now, 0.4)
		_plan_string(now, 1, false)
		return
	_set_mode(Mode.ATTACK, now, 0.6)
	if _roll(d.heavy_chance * (1.3 if pressure else 1.0)):
		_plan = ["heavy"]
		_plan_next_at = now
		stats["attacks_planned"] += 1
		return
	_plan_string(now, c.rng.randi_range(d.chain_min, d.chain_max), d.mixups)


## Plans a string of `length` attacks; with mixups the last may be a heavy
## (giving the L-H rising cut or the unparryable L-L-H whirlwind).
func _plan_string(now: float, length: int, mixups: bool) -> void:
	_plan.clear()
	for i: int in length:
		_plan.append("light")
	if mixups and length >= 2 and length <= 3 and _roll(0.45):
		_plan[length - 1] = "heavy"
	_plan_next_at = now
	stats["attacks_planned"] += 1


## Guard stance: close to the opponent and not attacking → sometimes hold block
## for a moment. Re-decided every 0.4-0.8 s. Never when low on stamina.
func _update_guard(me: Fighter, dist: float, now: float) -> void:
	if now < _guard_roll_at:
		return
	_guard_roll_at = now + c.rng.randf_range(0.4, 0.8)
	if dist > 2.8 or not _plan.is_empty() or me.combat.is_busy() or me.vitals.stamina < 30.0:
		return
	if mode in [Mode.ATTACK, Mode.PUNISH, Mode.APPROACH]:
		return
	if _roll(_diff().block_chance):
		if c.hold_parry_until <= now:
			c.press_at("parry", now)
		c.hold_parry_until = now + c.rng.randf_range(0.5, 1.0)
		stats["guards"] = int(stats.get("guards", 0)) + 1


func _circle(me: Fighter, opp: Fighter, dist: float, now: float, weight: float) -> void:
	if now >= _strafe_flip_at:
		_strafe_flip_at = now + c.rng.randf_range(1.2, 3.0)
		if _roll(0.5):
			_strafe_sign = -_strafe_sign
	var to_opp: Vector3 = _dir_to(me, opp.global_position)
	var tangent: Vector3 = Vector3(-to_opp.z, 0.0, to_opp.x) * _strafe_sign
	# Long weapons (spear) circle further out, short ones closer in.
	var gap: float = dist - (_diff().preferred_distance + me.weapon.ideal_distance - 1.6)
	# Walk in when far; only drift back gently when clearly too close (no kiting).
	var radial: float = clampf(gap * 1.2, -1.0, 1.0) if gap > 0.0 else clampf((gap + 0.8) * 0.5, -0.4, 0.0)
	c.move_dir = (tangent * 0.75 + to_opp * radial).limit_length(1.0) * weight


func _set_mode(m: Mode, now: float, duration: float) -> void:
	mode = m
	_mode_until = now + duration


# ================================================================== helpers

static func _strike_range(me: Fighter) -> float:
	return me.weapon.ideal_distance + STRIKE_SLACK


static func _dir_to(me: Fighter, point: Vector3) -> Vector3:
	var d: Vector3 = point - me.global_position
	d.y = 0.0
	return d.normalized() if d.length_squared() > 0.0001 else me.get_forward()


static func _side_dir(me: Fighter) -> Vector3:
	var f: Vector3 = me.get_forward()
	return Vector3(-f.z, 0.0, f.x)
