## test_defense.gd
## Milestone 4: parry judge (pure), stamina & posture math, and physics duels
## for perfect parry, early parry, late parry, block, counter, dodge,
## exhaustion, posture break, anti-spam — plus the PARRY FEEL TEST from
## CLAUDE.md section 13 (parry 0-200 ms before impact must be PERFECT).
extends GutTest

const FIGHTER_SCENE: PackedScene = preload("res://scenes/fighters/fighter.tscn")
const TUNING: CombatTuning = preload("res://data/combat/combat_tuning.tres")
const R := ParryJudge.Result

var _world: Node3D


func before_each() -> void:
	_world = _make_world()
	add_child_autofree(_world)


func after_each() -> void:
	HitStop.tick(100.0)


func _make_world() -> Node3D:
	var w := Node3D.new()
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	ground.add_child(shape)
	ground.position = Vector3(0, -0.5, 0)
	w.add_child(ground)
	return w


func _spawn(world: Node3D, pos: Vector3, face_toward: Vector3) -> Fighter:
	var f: Fighter = FIGHTER_SCENE.instantiate()
	world.add_child(f)
	f.global_position = pos
	var d: Vector3 = face_toward - pos
	f.rotation.y = Fighter.yaw_from_direction(d.normalized())
	return f


func _drive(world: Node3D, f: Fighter) -> ScriptedController:
	var c := ScriptedController.new()
	world.add_child(c)
	f.controller = c
	return c


## [attacker, defender, attacker_input, defender_input], 1.8 m apart, facing.
func _duel(world: Node3D = null, distance: float = 1.8) -> Array:
	var w: Node3D = world if world != null else _world
	var defender: Fighter = _spawn(w, Vector3.ZERO, Vector3(0, 0, distance))
	var attacker: Fighter = _spawn(w, Vector3(0, 0, distance), Vector3.ZERO)
	return [attacker, defender, _drive(w, attacker), _drive(w, defender)]


# ================================================================== pure: ParryJudge

func test_judge_perfect_inside_window() -> void:
	for lead_ms: float in [0.0, 1.0, 50.0, 100.0, 150.0, 199.0, 200.0]:
		var j: Dictionary = ParryJudge.judge(1.0, 1.0 + lead_ms / 1000.0, 0.2, 0.08)
		assert_eq(j["result"], R.PERFECT, "%d ms before impact" % lead_ms)
		assert_almost_eq(j["lead_ms"], lead_ms, 0.01)


func test_judge_early_after_window() -> void:
	var j: Dictionary = ParryJudge.judge(1.0, 1.25, 0.2, 0.08)
	assert_eq(j["result"], R.EARLY)
	assert_almost_eq(j["lead_ms"], 250.0, 0.01)


func test_judge_late_block_within_grace() -> void:
	assert_eq(ParryJudge.judge(1.05, 1.0, 0.2, 0.08)["result"], R.LATE_BLOCK, "50 ms late")
	assert_eq(ParryJudge.judge(1.08, 1.0, 0.2, 0.08)["result"], R.LATE_BLOCK, "80 ms late")
	assert_eq(ParryJudge.judge(1.1, 1.0, 0.2, 0.08)["result"], R.MISS, "100 ms late = too late")


func test_judge_no_press_is_miss() -> void:
	assert_eq(ParryJudge.judge(-1.0, 3.0, 0.2, 0.08)["result"], R.MISS)


func test_judge_float_rounding_at_window_edge() -> void:
	# 12 physics ticks at 60 Hz = 0.2 s but accumulates to slightly more.
	var press: float = 0.0
	var t: float = 0.0
	for i: int in 12:
		t += 1.0 / 60.0
	assert_eq(ParryJudge.judge(press, t, 0.2, 0.08)["result"], R.PERFECT)


func test_judge_latency_allowance_only_forgives_lateness() -> void:
	# Network (Milestone 10): a press 40 ms "after" the hit, with 50 ms allowance.
	assert_eq(ParryJudge.judge(1.04, 1.0, 0.2, 0.08, 0.05)["result"], R.PERFECT)
	assert_eq(ParryJudge.judge(1.04, 1.0, 0.2, 0.08, 0.0)["result"], R.LATE_BLOCK)
	assert_eq(ParryJudge.judge(1.0, 1.3, 0.2, 0.08, 0.05)["result"], R.EARLY, "early is never forgiven")


func test_describe_texts() -> void:
	assert_string_contains(ParryJudge.describe(R.PERFECT, 85.0, 0.2), "85 ms before")
	assert_string_contains(ParryJudge.describe(R.EARLY, 240.0, 0.2), "by 40 ms")
	assert_string_contains(ParryJudge.describe(R.LATE_BLOCK, -30.0, 0.2), "30 ms after")


func test_parry_window_never_differs_by_style() -> void:
	var ronin: FightingStyle = load("res://data/styles/ronin.tres")
	var kage: FightingStyle = load("res://data/styles/kage.tres")
	for prop: Dictionary in kage.get_property_list():
		assert_false(String(prop["name"]).contains("parry"), "styles must not have a parry stat")
	assert_ne(ronin, null)


# ================================================================== pure: stamina & posture

func _vitals() -> StaminaPostureComponent:
	var v := StaminaPostureComponent.new()
	autofree(v)
	v.setup(TUNING)
	return v


func test_stamina_spend_and_exhaustion() -> void:
	var v := _vitals()
	v.spend_stamina(8.0)
	assert_eq(v.stamina, 92.0)
	v.spend_stamina(500.0)
	assert_eq(v.stamina, 0.0)
	assert_true(v.exhausted)
	assert_false(v.can_use_stamina(), "no attacks/dodges at 0")
	# Regen: 0.6 s delay, then 20/s. Exhausted until 30.
	v.tick(0.6, false)
	assert_eq(v.stamina, 0.0, "nothing during the delay")
	v.tick(1.0, false)
	assert_almost_eq(v.stamina, 20.0, 0.5)
	assert_true(v.exhausted, "still exhausted at 20")
	v.tick(0.6, false)
	assert_false(v.exhausted, "recovered at 30+")


func test_blocking_drains_and_blocks_regen() -> void:
	var v := _vitals()
	v.tick(1.0, true)
	assert_almost_eq(v.stamina, 88.0, 0.01, "12 per second")
	v.tick(0.5, false)
	assert_almost_eq(v.stamina, 88.0, 0.01, "regen waits 0.6 s after blocking")


func test_posture_fills_breaks_and_decays() -> void:
	var v := _vitals()
	watch_signals(v)
	v.add_posture(30.0)
	v.tick(1.9, false)
	assert_eq(v.posture, 30.0, "no decay during the first 2 s")
	v.tick(0.1, false)
	v.tick(1.0, false)
	assert_almost_eq(v.posture, 20.0, 0.5, "10 per second after the delay")
	assert_true(v.add_posture(200.0), "reaching max breaks")
	assert_signal_emitted(v, "posture_broken")
	v.tick(5.0, false)
	assert_eq(v.posture, 100.0, "full bar stays full until the break ends")
	v.reset_posture()
	assert_eq(v.posture, 0.0)


func test_cancel_table_defence_rules() -> void:
	var S := CombatTypes.State
	var A := CombatTypes.Action
	assert_true(CombatTypes.can_do(S.IDLE, A.PARRY))
	assert_true(CombatTypes.can_do(S.BLOCKING, A.DODGE))
	assert_false(CombatTypes.can_do(S.PARRY_WINDOW, A.PARRY), "no re-press during the window")
	assert_false(CombatTypes.can_do(S.DODGING, A.DODGE))
	assert_false(CombatTypes.can_do(S.POSTURE_BROKEN, A.PARRY))
	assert_true(CombatTypes.can_do(S.RECOVERY, A.DODGE))


# ================================================================== parry feel test

## Controller that counts its own physics ticks and presses buttons on exact
## ticks. (GUT's await granularity is too coarse for millisecond timing.)
class Timed extends FighterController:
	var tick: int = -1
	var presses: Dictionary = {}     # tick -> "light" / "heavy" / "parry" / "dodge"
	var hold_parry_from: int = -1    # hold parry from this tick on (-1 = never)

	func gather_input(_f: Fighter) -> FighterInput:
		tick += 1
		var i := FighterInput.new()
		var b: String = presses.get(tick, "")
		i.light_pressed = b == "light"
		i.heavy_pressed = b == "heavy"
		i.parry_pressed = b == "parry"
		i.dodge_pressed = b == "dodge"
		i.parry_held = hold_parry_from >= 0 and tick >= hold_parry_from
		return i


const ATTACK_TICK: int = 5


## One trial in a fresh world: the attacker presses light on ATTACK_TICK; the
## defender presses parry on `parry_tick` (-1 = never). Ticks are exact.
func _parry_trial(parry_tick: int, hold: bool = false) -> Dictionary:
	var w: Node3D = _make_world()
	add_child(w)
	var defender: Fighter = _spawn(w, Vector3.ZERO, Vector3(0, 0, 1.8))
	var attacker: Fighter = _spawn(w, Vector3(0, 0, 1.8), Vector3.ZERO)
	var ac := Timed.new()
	var dc := Timed.new()
	w.add_child(ac)
	w.add_child(dc)
	attacker.controller = ac
	defender.controller = dc
	ac.presses[ATTACK_TICK] = "light"
	if parry_tick >= 0:
		dc.presses[parry_tick] = "parry"
		if hold:
			dc.hold_parry_from = parry_tick
	var info: Dictionary = {"judged": [], "outcome": [], "impact_tick": -1}
	defender.defense.parry_judged.connect(func(r: ParryJudge.Result, l: float) -> void:
		info["judged"].append([r, l]))
	attacker.combat.attack_resolved.connect(func(_t: Fighter, _a: AttackData, o: int) -> void:
		info["outcome"].append(o)
		if info["impact_tick"] < 0:
			info["impact_tick"] = dc.tick)
	while dc.tick < 90:
		await wait_physics_frames(1)
	info["health"] = defender.vitals.health
	info["attacker_state"] = attacker.state
	info["attacker_posture"] = attacker.vitals.posture
	w.queue_free()
	HitStop.tick(100.0)
	await wait_physics_frames(2)
	return info


func test_parry_feel_0_to_200_ms_before_impact_is_perfect() -> void:
	var base: Dictionary = await _parry_trial(-1)
	var impact: int = base["impact_tick"]
	assert_gt(impact, ATTACK_TICK, "baseline: the light attack connects")
	assert_eq(base["health"], 90.0, "baseline: no parry = hit for 10")
	gut.p("Parry feel test: light attack pressed on tick %d, blade reaches the defender on tick %d (%d ms later)" % [
		ATTACK_TICK, impact, roundi((impact - ATTACK_TICK) * 1000.0 / 60.0)])
	for k: int in range(0, 13):  # 0..12 ticks = 0..200 ms before impact
		var r: Dictionary = await _parry_trial(impact - k)
		var judged: Array = r["judged"]
		var line: String = "  parry pressed %3d ms before impact -> " % roundi(k * 1000.0 / 60.0)
		if judged.is_empty():
			line += "no judgement (outcome %s)" % str(r["outcome"])
		else:
			line += "%s (judge measured %.1f ms)" % [ParryJudge.RESULT_NAMES[judged[0][0]], judged[0][1]]
		gut.p(line)
		assert_false(judged.is_empty(), "k=%d judged" % k)
		if not judged.is_empty():
			assert_eq(judged[0][0], R.PERFECT, "%d ticks before impact must be PERFECT" % k)
			assert_between(float(judged[0][1]), 0.0, 200.0 + ParryJudge.EPSILON * 1000.0)
		assert_eq(r["health"], 100.0, "k=%d: perfect parry = no damage" % k)
	# Just outside the window: early.
	var too_early: Dictionary = await _parry_trial(impact - 14)
	gut.p("  parry pressed %3d ms before impact -> %s" % [roundi(14 * 1000.0 / 60.0),
		"no judgement" if too_early["judged"].is_empty() else ParryJudge.RESULT_NAMES[too_early["judged"][0][0]]])
	assert_eq(too_early["health"], 90.0, "233 ms early: hit")


func test_parry_too_early_gets_hit_and_reads_early() -> void:
	var base: Dictionary = await _parry_trial(-1)
	var r: Dictionary = await _parry_trial(base["impact_tick"] - 16) # ~267 ms early
	assert_eq(r["health"], 90.0, "early parry: hit normally during recovery")
	assert_false(r["judged"].is_empty(), "readout reports it")
	if not r["judged"].is_empty():
		assert_eq(r["judged"][0][0], R.EARLY)


func test_late_parry_turns_hit_into_block() -> void:
	var base: Dictionary = await _parry_trial(-1)
	var r: Dictionary = await _parry_trial(base["impact_tick"] + 3) # 50 ms late
	assert_false(r["judged"].is_empty())
	if not r["judged"].is_empty():
		assert_eq(r["judged"][0][0], R.LATE_BLOCK)
	assert_almost_eq(r["health"], 96.0, 0.01, "block = 40% of 10 damage")


func test_very_late_parry_does_nothing() -> void:
	var base: Dictionary = await _parry_trial(-1)
	var r: Dictionary = await _parry_trial(base["impact_tick"] + 12) # 200 ms late
	assert_eq(r["health"], 90.0)


func test_perfect_parry_staggers_attacker_and_damages_posture() -> void:
	var base: Dictionary = await _parry_trial(-1)
	var r: Dictionary = await _parry_trial(base["impact_tick"] - 5)
	assert_eq(r["outcome"], [DefenseComponent.Outcome.PARRIED])
	assert_almost_eq(r["attacker_posture"], 30.0 * 1.1, 0.5, "30 posture x Ronin 1.1")


func test_holding_block_through_impact_blocks() -> void:
	var base: Dictionary = await _parry_trial(-1)
	var r: Dictionary = await _parry_trial(base["impact_tick"] - 20, true) # held 333 ms before
	assert_eq(r["outcome"], [DefenseComponent.Outcome.BLOCKED])
	assert_almost_eq(r["health"], 96.0, 0.01)


# ================================================================== physics duels

func test_parry_stagger_and_counter_damage() -> void:
	var d: Array = _duel()
	var attacker: Fighter = d[0]
	var defender: Fighter = d[1]
	await wait_physics_frames(2)
	d[2].press("light")
	await wait_physics_frames(13)  # ~0.22 s into a 0.30 s wind-up
	d[3].press("parry")
	await wait_physics_frames(10)
	assert_eq(attacker.state, CombatTypes.State.HIT_STUN, "attacker staggered")
	assert_true(defender.defense.has_counter(), "counter window open")
	d[3].press("light")
	await wait_physics_frames(30)
	assert_almost_eq(attacker.vitals.health, 85.0, 0.01, "counter = 10 x 1.5")
	assert_eq(defender.vitals.health, 100.0)


func test_counter_window_expires() -> void:
	var d: Array = _duel()
	await wait_physics_frames(2)
	d[2].press("light")
	await wait_physics_frames(13)
	d[3].press("parry")
	await wait_physics_frames(10)
	assert_true(d[1].defense.has_counter())
	await wait_physics_frames(90) # > 1 s (some of it slow-mo)
	assert_false(d[1].defense.has_counter())


func test_block_reduces_damage_and_adds_posture() -> void:
	var d: Array = _duel()
	var defender: Fighter = d[1]
	await wait_physics_frames(2)
	d[3].press("parry")
	d[3].hold_parry = true
	await wait_physics_frames(16)  # window over, still holding -> BLOCKING
	assert_eq(defender.state, CombatTypes.State.BLOCKING)
	d[2].press("light")
	await wait_physics_frames(30)
	assert_almost_eq(defender.vitals.health, 96.0, 0.01, "60% reduction")
	assert_almost_eq(defender.vitals.posture, 8.0 * 1.1, 0.01, "light block posture x attacker Ronin 1.1")
	assert_lt(defender.vitals.stamina, 100.0, "blocking drains stamina")


func test_blocked_heavy_costs_more_posture() -> void:
	var d: Array = _duel()
	var defender: Fighter = d[1]
	await wait_physics_frames(2)
	d[3].press("parry")
	d[3].hold_parry = true
	await wait_physics_frames(16)
	d[2].press("heavy")
	await wait_physics_frames(50)
	assert_almost_eq(defender.vitals.posture, 20.0 * 1.1, 0.01)


func test_holding_block_is_not_a_failed_parry() -> void:
	var d: Array = _duel()
	var defender: Fighter = d[1]
	watch_signals(defender.defense)
	await wait_physics_frames(2)
	d[3].press("parry")
	d[3].hold_parry = true
	await wait_physics_frames(20)
	assert_signal_not_emitted(defender.defense, "parry_whiffed")
	assert_eq(defender.state, CombatTypes.State.BLOCKING)


func test_whiffed_parry_costs_stamina_and_locks_out() -> void:
	var d: Array = _duel(null, 6.0)
	var defender: Fighter = d[1]
	watch_signals(defender.defense)
	await wait_physics_frames(2)
	d[3].press("parry")
	await wait_physics_frames(14) # window (0.2 s) over
	assert_signal_emitted(defender.defense, "parry_whiffed")
	assert_almost_eq(defender.vitals.stamina, 90.0, 0.5, "failed parry -10")
	assert_eq(defender.state, CombatTypes.State.RECOVERY)
	d[3].press("parry")
	await wait_physics_frames(2)
	assert_ne(defender.state, CombatTypes.State.PARRY_WINDOW, "anti-spam: no new window in recovery")
	await wait_physics_frames(25)
	assert_eq(defender.state, CombatTypes.State.IDLE, "recovery over after 0.35 s")


func test_parry_spam_does_not_extend_window() -> void:
	# Mash parry on EVERY physics tick for 0.5 s: window 0.2 s + recovery
	# 0.35 s = 0.55 s per cycle, so only ONE window may open.
	var defender: Fighter = _spawn(_world, Vector3.ZERO, Vector3(0, 0, -5))
	var c := Timed.new()
	_world.add_child(c)
	for t: int in range(2, 32):
		c.presses[t] = "parry"
	defender.controller = c
	var windows: Array[int] = [0]
	defender.state_changed.connect(func(_o: CombatTypes.State, n: CombatTypes.State) -> void:
		if n == CombatTypes.State.PARRY_WINDOW:
			windows[0] += 1)
	while c.tick < 34:
		await wait_physics_frames(1)
	assert_eq(windows[0], 1, "mashing opens exactly one window per 0.55 s")


func test_unparryable_attack_ignores_parry_and_block() -> void:
	var d: Array = _duel()
	var attacker: Fighter = d[0]
	var defender: Fighter = d[1]
	defender.vitals.infinite_health = true
	await wait_physics_frames(2)
	# L-L-H whirlwind is the katana's unparryable attack.
	d[2].press("light")
	await wait_physics_frames(26)
	d[2].press("light")
	await wait_physics_frames(24)
	d[2].press("heavy")
	await wait_physics_frames(2)
	assert_true(attacker.combat.current_attack().unparryable, "whirlwind started")
	defender.revive()
	d[3].press("parry")
	d[3].hold_parry = true
	await wait_physics_frames(45)
	assert_lt(defender.vitals.health, 100.0, "parry/block did not stop it")


func test_dodge_moves_costs_stamina_and_goes_backward_without_input() -> void:
	var f: Fighter = _spawn(_world, Vector3.ZERO, Vector3(0, 0, -5))  # faces -Z
	var c: ScriptedController = _drive(_world, f)
	await wait_physics_frames(2)
	c.press("dodge")
	await wait_physics_frames(1)
	assert_eq(f.state, CombatTypes.State.DODGING)
	await wait_physics_frames(30)
	assert_between(f.global_position.z, 2.6, 3.2, "dodged backward (+Z) about 3 m, no slide")
	assert_almost_eq(f.vitals.stamina, 85.0, 1.5, "-15 (some regen may start)")
	assert_eq(f.state, CombatTypes.State.IDLE, "recovery over")


func test_kage_dodges_further() -> void:
	var r: Fighter = _spawn(_world, Vector3(-4, 0, 0), Vector3(-4, 0, -5))
	var k: Fighter = _spawn(_world, Vector3(4, 0, 0), Vector3(4, 0, -5))
	k.style = load("res://data/styles/kage.tres")
	var cr: ScriptedController = _drive(_world, r)
	var ck: ScriptedController = _drive(_world, k)
	await wait_physics_frames(2)
	cr.press("dodge")
	ck.press("dodge")
	await wait_physics_frames(30)
	assert_gt(k.global_position.z, r.global_position.z + 0.3)


func test_dodge_invincibility_avoids_the_swing() -> void:
	var d: Array = _duel()
	var defender: Fighter = d[1]
	watch_signals(defender)
	await wait_physics_frames(2)
	d[2].press("light")
	await wait_physics_frames(16) # dodge just before the blade arrives
	d[3].move_dir = Vector3(1, 0, 0)
	d[3].press("dodge")
	await wait_physics_frames(40)
	assert_eq(defender.vitals.health, 100.0, "no damage")


func test_dodge_cancels_light_recovery_but_not_heavy_windup() -> void:
	var d: Array = _duel(null, 6.0)
	var f: Fighter = d[0]
	await wait_physics_frames(2)
	d[2].press("light")
	await wait_physics_frames(30) # in recovery (starts 0.40 s after the press)
	assert_eq(f.state, CombatTypes.State.RECOVERY)
	d[2].press("dodge")
	await wait_physics_frames(2)
	assert_eq(f.state, CombatTypes.State.DODGING, "light recovery dodge-cancelled")
	await wait_physics_frames(40)
	d[2].press("heavy")
	await wait_physics_frames(5)
	assert_eq(f.state, CombatTypes.State.HEAVY_ATTACK)
	d[2].press("dodge")
	await wait_physics_frames(2)
	assert_eq(f.state, CombatTypes.State.HEAVY_ATTACK, "heavy wind-up can't be cancelled")


func test_exhausted_fighter_cannot_attack_or_dodge() -> void:
	var d: Array = _duel(null, 6.0)
	var f: Fighter = d[0]
	await wait_physics_frames(2)
	f.vitals.spend_stamina(1000.0)
	d[2].press("light")
	await wait_physics_frames(3)
	assert_false(f.combat.is_busy(), "no attack at 0 stamina")
	d[2].press("dodge")
	await wait_physics_frames(3)
	assert_ne(f.state, CombatTypes.State.DODGING, "no dodge at 0 stamina")
	await wait_physics_frames(60 * 3) # regen 0.6 s + 30/20 s
	assert_false(f.vitals.exhausted)
	d[2].press("light")
	await wait_physics_frames(3)
	assert_true(f.combat.is_busy(), "can attack again after 30 stamina")


func test_attacks_cost_stamina() -> void:
	var d: Array = _duel(null, 6.0)
	await wait_physics_frames(2)
	d[2].press("light")
	await wait_physics_frames(2)
	assert_almost_eq(d[0].vitals.stamina, 92.0, 0.01)
	await wait_physics_frames(40)
	var before: float = d[0].vitals.stamina
	d[2].press("heavy")
	await wait_physics_frames(2)
	assert_almost_eq(before - d[0].vitals.stamina, 18.0, 1.0, "heavy costs 18")


func test_posture_break_locks_fighter_then_recovers() -> void:
	var d: Array = _duel()
	var defender: Fighter = d[1]
	watch_signals(defender)
	await wait_physics_frames(2)
	defender.vitals.add_posture(95.0)
	d[3].press("parry")
	d[3].hold_parry = true
	await wait_physics_frames(16)
	d[2].press("light") # blocked light: +8.8 posture -> 100
	await wait_physics_frames(20)
	assert_signal_emitted(defender, "posture_broken")
	assert_eq(defender.state, CombatTypes.State.POSTURE_BROKEN)
	d[3].press("light")
	d[3].press("dodge")
	await wait_physics_frames(5)
	assert_eq(defender.state, CombatTypes.State.POSTURE_BROKEN, "can't act while broken")
	await wait_physics_frames(60 * 3)
	assert_ne(defender.state, CombatTypes.State.POSTURE_BROKEN)
	assert_eq(defender.vitals.posture, 0.0, "bar empties when the break ends")


func test_block_from_behind_does_not_work() -> void:
	var defender: Fighter = _spawn(_world, Vector3.ZERO, Vector3(0, 0, -5)) # faces away
	var attacker: Fighter = _spawn(_world, Vector3(0, 0, 1.8), Vector3.ZERO)
	var ai: ScriptedController = _drive(_world, attacker)
	var di: ScriptedController = _drive(_world, defender)
	await wait_physics_frames(2)
	di.press("parry")
	di.hold_parry = true
	await wait_physics_frames(16)
	ai.press("light")
	await wait_physics_frames(30)
	assert_eq(defender.vitals.health, 90.0, "hit from behind ignores the block")


func test_parry_slows_both_fighters() -> void:
	var d: Array = _duel()
	var scales: Array[float] = []
	d[1].parried.connect(func(_a: Fighter, _p: Vector3) -> void:
		scales.append(HitStop.get_scale(d[0]))
		scales.append(HitStop.get_scale(d[1])))
	await wait_physics_frames(2)
	d[2].press("light")
	await wait_physics_frames(13)
	d[3].press("parry")
	await wait_physics_frames(6)
	assert_eq(scales, [0.0, 0.0] as Array[float], "hit-stop freeze on parry")
	await wait_physics_frames(6) # after the 0.06 s freeze: slow-mo
	assert_almost_eq(HitStop.get_scale(d[0]), TUNING.parry_slowmo_scale, 0.001)
	assert_eq(Engine.time_scale, 1.0, "global time untouched")


# ================================================================== feedback / audio

func test_audio_catalog_has_parry_variations() -> void:
	var cat: AudioCatalog = load("res://data/audio/audio_catalog.tres")
	var cue: AudioCue = cat.find(AudioCue.Sfx.PARRY_PERFECT)
	assert_not_null(cue)
	assert_true(cue.stream is AudioStreamRandomizer)
	assert_eq((cue.stream as AudioStreamRandomizer).streams_count, 3, "3 clang variations")
	for c: AudioCue.Sfx in [AudioCue.Sfx.BLOCK, AudioCue.Sfx.HIT_FLESH, AudioCue.Sfx.SWING_LIGHT,
			AudioCue.Sfx.SWING_HEAVY, AudioCue.Sfx.DODGE]:
		assert_not_null(cat.find(c), AudioCue.Sfx.keys()[c])


func test_dodge_speed_profile_averages_one() -> void:
	var total: float = 0.0
	for i: int in 100:
		total += DefenseComponent.dodge_speed_profile((i + 0.5) / 100.0)
	assert_almost_eq(total / 100.0, 1.0, 0.01, "covers exactly dodge_distance")
	assert_almost_eq(DefenseComponent.dodge_speed_profile(1.0), 0.0, 0.001, "ends at rest")


func test_fov_punch_curve_goes_in_and_back() -> void:
	assert_eq(CameraEffects.punch_curve(0.0), 0.0)
	assert_almost_eq(CameraEffects.punch_curve(0.15), 1.0, 0.001)
	assert_almost_eq(CameraEffects.punch_curve(1.0), 0.0, 0.001)


func test_feedback_spawns_sparks_on_parry() -> void:
	var d: Array = _duel()
	var fb := CombatFeedback.new()
	fb.fx_parent = _world
	_world.add_child(fb)
	fb.watch(d[0])
	fb.watch(d[1])
	await wait_physics_frames(2)
	d[2].press("light")
	await wait_physics_frames(13)
	d[3].press("parry")
	await wait_physics_frames(8)
	var sparks: int = 0
	for n: Node in _world.get_children():
		if n is SparkFx:
			sparks += 1
	assert_gt(sparks, 0, "spark effect spawned at the clash")
