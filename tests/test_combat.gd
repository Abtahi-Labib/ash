## test_combat.gd
## Milestone 3: attack data, cancel table, combo chaining, swept hit
## detection, damage, hit stun, death, training dummy.
extends GutTest

const FIGHTER_SCENE: PackedScene = preload("res://scenes/fighters/fighter.tscn")
const KATANA: WeaponData = preload("res://data/weapons/katana.tres")

var _world: Node3D


func before_each() -> void:
	_world = Node3D.new()
	add_child_autofree(_world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	ground.add_child(shape)
	ground.position = Vector3(0, -0.5, 0)
	_world.add_child(ground)


func after_each() -> void:
	HitStop.tick(100.0) # clear any hit-stop left over


func _spawn(pos: Vector3) -> Fighter:
	var f: Fighter = FIGHTER_SCENE.instantiate()
	_world.add_child(f)
	f.global_position = pos
	return f


func _drive(f: Fighter) -> ScriptedController:
	var c := ScriptedController.new()
	_world.add_child(c)
	f.controller = c
	return c


## Attacker at z = distance facing -Z (toward the target at the origin).
func _duel(distance: float = 1.8) -> Array[Fighter]:
	var target: Fighter = _spawn(Vector3.ZERO)
	var attacker: Fighter = _spawn(Vector3(0, 0, distance))
	return [attacker, target]


func _record_attacks(f: Fighter) -> Array[StringName]:
	var ids: Array[StringName] = []
	f.combat.attack_started.connect(func(a: AttackData) -> void: ids.append(a.id))
	return ids


# ------------------------------------------------------------------ pure logic

func test_katana_data_matches_design() -> void:
	# 6 normal attacks + 3 skill-tree techniques (dash slash, finale, riposte).
	assert_eq(KATANA.attacks.size(), 9)
	assert_eq(KATANA.parry_window, 0.2)
	for a: AttackData in KATANA.attacks:
		if a.requires_skill != &"":
			continue   # techniques have their own numbers (data/weapons/katana.tres)
		if a.is_heavy():
			assert_eq(a.damage, 25.0, a.id)
		else:
			assert_eq(a.damage, 10.0, a.id)
	assert_true(KATANA.get_attack(KATANA.heavy_start).is_heavy())
	assert_false(KATANA.get_attack(KATANA.light_start).is_heavy())


func test_combo_windows_are_inside_each_attack() -> void:
	for a: AttackData in KATANA.attacks:
		if a.next_on_light >= 0 or a.next_on_heavy >= 0:
			assert_gt(a.combo_window_close, a.combo_window_open, a.id)
			assert_lte(a.combo_window_close, a.total_time() + 0.001, a.id)


func test_cancel_table_rules() -> void:
	var S := CombatTypes.State
	var A := CombatTypes.Action
	assert_true(CombatTypes.can_do(S.IDLE, A.LIGHT))
	assert_true(CombatTypes.can_do(S.MOVING, A.HEAVY))
	assert_true(CombatTypes.can_do(S.RECOVERY, A.DODGE), "light recovery can be dodge-cancelled")
	assert_false(CombatTypes.can_do(S.RECOVERY, A.LIGHT), "attacks from recovery only via combo window")
	assert_false(CombatTypes.can_do(S.HEAVY_ATTACK, A.DODGE), "heavy wind-up can't be cancelled")
	assert_false(CombatTypes.can_do(S.HIT_STUN, A.LIGHT))
	assert_false(CombatTypes.can_do(S.DEAD, A.MOVE))


func test_next_attack_index_chains() -> void:
	var w: WeaponData = KATANA
	assert_eq(CombatComponent.next_attack_index(w, -1, false, false), w.light_start, "fresh light")
	assert_eq(CombatComponent.next_attack_index(w, -1, true, false), w.heavy_start, "fresh heavy")
	assert_eq(CombatComponent.next_attack_index(w, 0, false, true), 1, "L -> L2")
	assert_eq(CombatComponent.next_attack_index(w, 1, false, true), 2, "L-L -> L3")
	assert_eq(CombatComponent.next_attack_index(w, 0, true, true), 4, "L -> rising heavy (L-H)")
	assert_eq(CombatComponent.next_attack_index(w, 1, true, true), 5, "L-L -> whirlwind (L-L-H)")
	assert_eq(CombatComponent.next_attack_index(w, 2, false, true), -1, "L3 ends the chain")
	assert_eq(CombatComponent.next_attack_index(w, 0, false, false), -1, "outside window: nothing")


func test_apply_damage_never_below_zero() -> void:
	assert_eq(StaminaPostureComponent.apply_damage(100.0, 10.0), 90.0)
	assert_eq(StaminaPostureComponent.apply_damage(5.0, 25.0), 0.0)
	assert_eq(StaminaPostureComponent.apply_damage(50.0, -10.0), 50.0, "negative damage ignored")


# ------------------------------------------------------------------ physics duels

func test_light_attack_hits_once_for_10() -> void:
	var pair: Array[Fighter] = _duel()
	var c: ScriptedController = _drive(pair[0])
	await wait_physics_frames(2)
	c.press("light")
	await wait_physics_frames(60) # whole attack, ~0.62 s
	assert_eq(pair[1].vitals.health, 90.0, "one swing = one hit, even though the blade overlaps for several ticks")


func test_light_attack_out_of_range_misses() -> void:
	var pair: Array[Fighter] = _duel(6.0)
	var c: ScriptedController = _drive(pair[0])
	await wait_physics_frames(2)
	c.press("light")
	await wait_physics_frames(60)
	assert_eq(pair[1].vitals.health, 100.0)


func test_heavy_attack_damage_includes_style_multiplier() -> void:
	var pair: Array[Fighter] = _duel()
	var c: ScriptedController = _drive(pair[0])
	await wait_physics_frames(2)
	c.press("heavy")
	await wait_physics_frames(90)
	var expected: float = 100.0 - 25.0 * pair[0].style.heavy_damage_mult
	assert_almost_eq(pair[1].vitals.health, expected, 0.01)


func test_hit_puts_target_in_hit_stun_then_idle() -> void:
	var pair: Array[Fighter] = _duel()
	var c: ScriptedController = _drive(pair[0])
	var states: Array[CombatTypes.State] = []
	pair[1].state_changed.connect(func(_o: CombatTypes.State, n: CombatTypes.State) -> void: states.append(n))
	await wait_physics_frames(2)
	c.press("light")
	await wait_physics_frames(80)
	assert_has(states, CombatTypes.State.HIT_STUN)
	assert_eq(pair[1].state, CombatTypes.State.IDLE, "stun wears off")


func test_mashing_light_gives_three_hit_chain() -> void:
	var pair: Array[Fighter] = _duel()
	var c: ScriptedController = _drive(pair[0])
	var ids: Array[StringName] = _record_attacks(pair[0])
	await wait_physics_frames(2)
	for i: int in 9: # press light every 12 ticks (~5 presses per second)
		c.press("light")
		await wait_physics_frames(12)
	await wait_physics_frames(40)
	assert_gte(ids.size(), 3)
	assert_eq(ids.slice(0, 3), [&"katana_l1", &"katana_l2", &"katana_l3"] as Array[StringName])
	assert_lte(pair[1].vitals.health, 70.0, "three light hits landed")


func test_light_then_heavy_in_window_gives_rising_cut() -> void:
	var pair: Array[Fighter] = _duel()
	var c: ScriptedController = _drive(pair[0])
	var ids: Array[StringName] = _record_attacks(pair[0])
	await wait_physics_frames(2)
	c.press("light")
	await wait_physics_frames(26) # ~0.43 s: inside L1's combo window (0.40-0.70)
	c.press("heavy")
	await wait_physics_frames(90)
	assert_eq(ids, [&"katana_l1", &"katana_lh"] as Array[StringName])


func test_light_light_heavy_gives_whirlwind() -> void:
	var pair: Array[Fighter] = _duel()
	var c: ScriptedController = _drive(pair[0])
	var ids: Array[StringName] = _record_attacks(pair[0])
	await wait_physics_frames(2)
	c.press("light")
	await wait_physics_frames(26)
	c.press("light")
	await wait_physics_frames(24) # L2's window opens 0.36 s after it starts
	c.press("heavy")
	await wait_physics_frames(90)
	assert_eq(ids, [&"katana_l1", &"katana_l2", &"katana_llh"] as Array[StringName])


func test_missing_the_combo_window_resets_the_chain() -> void:
	var pair: Array[Fighter] = _duel(6.0) # out of range: only the chain matters
	var c: ScriptedController = _drive(pair[0])
	var ids: Array[StringName] = _record_attacks(pair[0])
	await wait_physics_frames(2)
	c.press("light")
	await wait_physics_frames(60) # attack fully over (0.62 s) -> window missed
	c.press("light")
	await wait_physics_frames(5)
	assert_eq(ids, [&"katana_l1", &"katana_l1"] as Array[StringName])


func test_early_press_is_buffered() -> void:
	var pair: Array[Fighter] = _duel(6.0)
	var c: ScriptedController = _drive(pair[0])
	var ids: Array[StringName] = _record_attacks(pair[0])
	await wait_physics_frames(2)
	c.press("light")
	await wait_physics_frames(17) # ~0.28 s: too early for the window (opens at 0.40)...
	c.press("light")              # ...but within 0.15 s of it, so it is remembered
	await wait_physics_frames(30)
	assert_eq(ids, [&"katana_l1", &"katana_l2"] as Array[StringName])


func test_hit_interrupts_the_victims_attack() -> void:
	var pair: Array[Fighter] = _duel()
	var attacker_input: ScriptedController = _drive(pair[0])
	var victim_input: ScriptedController = _drive(pair[1])
	await wait_physics_frames(2)
	victim_input.press("heavy")      # slow wind-up (0.5 s)...
	attacker_input.press("light")    # ...beaten by a faster light (0.30 s)
	await wait_physics_frames(25)
	assert_eq(pair[1].state, CombatTypes.State.HIT_STUN)
	assert_false(pair[1].combat.is_busy(), "victim's heavy was cancelled")
	assert_eq(pair[0].vitals.health, 100.0, "the interrupted heavy never landed")


func test_hit_stop_freezes_both_fighters_on_hit() -> void:
	var pair: Array[Fighter] = _duel()
	var c: ScriptedController = _drive(pair[0])
	var scales: Array[float] = []
	pair[1].took_hit.connect(func(_a: Fighter, _k: AttackData, _d: float) -> void:
		scales.append(HitStop.get_scale(pair[0]))
		scales.append(HitStop.get_scale(pair[1])))
	await wait_physics_frames(2)
	c.press("light")
	await wait_physics_frames(30)
	assert_eq(scales, [0.0, 0.0] as Array[float])


func test_lethal_hit_kills_and_dead_fighter_ignores_input() -> void:
	var pair: Array[Fighter] = _duel()
	var c: ScriptedController = _drive(pair[0])
	var victim_input: ScriptedController = _drive(pair[1])
	watch_signals(pair[1])
	pair[1].vitals.health = 10.0
	await wait_physics_frames(2)
	c.press("light")
	await wait_physics_frames(30)
	assert_eq(pair[1].state, CombatTypes.State.DEAD)
	assert_signal_emitted(pair[1], "died")
	var pos: Vector3 = pair[1].global_position
	victim_input.move_dir = Vector3(1, 0, 0)
	victim_input.press("light")
	await wait_physics_frames(30)
	assert_eq(pair[1].state, CombatTypes.State.DEAD)
	assert_almost_eq(pair[1].global_position.x, pos.x, 0.05, "dead fighters don't walk")


func test_infinite_health_refills_instead_of_dying() -> void:
	var pair: Array[Fighter] = _duel()
	var c: ScriptedController = _drive(pair[0])
	pair[1].vitals.infinite_health = true
	pair[1].vitals.health = 5.0
	await wait_physics_frames(2)
	c.press("light")
	await wait_physics_frames(60)
	assert_eq(pair[1].vitals.health, 100.0)
	assert_ne(pair[1].state, CombatTypes.State.DEAD)


func test_revive_restores_health_and_idle() -> void:
	var f: Fighter = _spawn(Vector3.ZERO)
	await wait_physics_frames(2)
	f.vitals.health = 0.0
	f.set_state(CombatTypes.State.DEAD)
	f.revive()
	assert_eq(f.vitals.health, 100.0)
	assert_eq(f.state, CombatTypes.State.IDLE)


func test_training_dummy_slow_mode_attacks_regularly() -> void:
	var player: Fighter = _spawn(Vector3(0, 0, 4))
	var dummy: Fighter = _spawn(Vector3.ZERO)
	var dc := TrainingDummyController.new()
	_world.add_child(dc)
	dc.target = player
	dc.set_mode(TrainingDummyController.Mode.ATTACK_SLOW)
	dummy.controller = dc
	var attacks: Array[StringName] = _record_attacks(dummy)
	await wait_physics_frames(60 * 5) # 5 seconds
	assert_eq(dummy.lock_on.target, player, "dummy locks on to the player")
	assert_between(attacks.size(), 2, 4, "about one attack every 1.5 s")
	assert_lt(player.vitals.health, 100.0, "dummy walked into range and hit")


func test_training_dummy_random_mode_uses_heavies_and_chains() -> void:
	var player: Fighter = _spawn(Vector3(0, 0, 1.8))
	var dummy: Fighter = _spawn(Vector3.ZERO)
	player.vitals.infinite_health = true
	var dc := TrainingDummyController.new()
	_world.add_child(dc)
	dc.target = player
	dc.set_seed(1234)
	dc.set_mode(TrainingDummyController.Mode.ATTACK_RANDOM)
	dummy.controller = dc
	var attacks: Array[StringName] = _record_attacks(dummy)
	await wait_physics_frames(60 * 15)
	assert_gt(attacks.size(), 5)
	var has_heavy: bool = false
	var has_chain: bool = false
	for id: StringName in attacks:
		var a: AttackData = null
		for x: AttackData in KATANA.attacks:
			if x.id == id:
				a = x
		if a.is_heavy():
			has_heavy = true
		if id == &"katana_l2" or id == &"katana_lh":
			has_chain = true
	assert_true(has_heavy, "random mode throws heavies")
	assert_true(has_chain, "random mode does combos")


func test_lunge_magnet_only_helps_slightly_far_swings() -> void:
	var t: CombatTuning = load("res://data/combat/combat_tuning.tres")
	var ideal: float = KATANA.ideal_distance
	assert_eq(CombatComponent.lunge_magnet_extra(ideal - 0.5, ideal, t.attack_magnet_max), 0.0, "close: no extra")
	assert_almost_eq(CombatComponent.lunge_magnet_extra(ideal + 0.3, ideal, t.attack_magnet_max), 0.3, 0.001)
	assert_eq(CombatComponent.lunge_magnet_extra(50.0, ideal, t.attack_magnet_max), t.attack_magnet_max, "never more than the max")


func test_attacks_connect_at_normal_duel_spacing() -> void:
	# Light and heavy should both land from 2.3 m (a typical gap) thanks to magnetism.
	for button: String in ["light", "heavy"]:
		var pair: Array[Fighter] = _duel(2.3)
		var c: ScriptedController = _drive(pair[0])
		await wait_physics_frames(2)
		c.press(button)
		await wait_physics_frames(90)
		assert_lt(pair[1].vitals.health, 100.0, button + " connects from 2.3 m")
		pair[0].queue_free()
		pair[1].queue_free()
		await wait_physics_frames(2)
