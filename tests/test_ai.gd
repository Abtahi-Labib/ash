## test_ai.gd
## Milestone 6: AI difficulty data, the "eyes" (delayed perception, never
## reading inputs), and short behaviour checks in real physics.
## Long statistical checks are done with tools/ai_sim.gd and
## tools/ai_defence_probe.gd (results in docs/TEST_REPORT.md).
extends GutTest

const FIGHTER_SCENE: PackedScene = preload("res://scenes/fighters/fighter.tscn")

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
	HitStop.clear_all()


func _spawn(pos: Vector3, face: Vector3) -> Fighter:
	var f: Fighter = FIGHTER_SCENE.instantiate()
	_world.add_child(f)
	f.global_position = pos
	f.rotation.y = Fighter.yaw_from_direction((face - pos).normalized())
	return f


func _ai(me: Fighter, opponent: Fighter, level: int, seed_value: int = 1) -> AIController:
	var ai := AIController.new()
	_world.add_child(ai)
	ai.setup(opponent, GameMode.load_difficulty(level), seed_value)
	me.controller = ai
	return ai


# ------------------------------------------------------------------ data

func test_difficulty_files_match_design_table() -> void:
	var e: AIDifficulty = GameMode.load_difficulty(0)
	var n: AIDifficulty = GameMode.load_difficulty(1)
	var h: AIDifficulty = GameMode.load_difficulty(2)
	assert_eq([e.reaction_time, n.reaction_time, h.reaction_time], [0.45, 0.30, 0.18])
	assert_eq([e.perfect_parry_chance, n.perfect_parry_chance, h.perfect_parry_chance], [0.05, 0.20, 0.40])
	assert_eq([e.dodge_vs_heavy_chance, n.dodge_vs_heavy_chance, h.dodge_vs_heavy_chance], [0.20, 0.45, 0.70])
	assert_lt(e.aggression, n.aggression)
	assert_lt(n.aggression, h.aggression)
	assert_eq([e.chain_min, e.chain_max], [1, 2])
	assert_eq([n.chain_min, n.chain_max], [2, 3])
	assert_eq([h.chain_min, h.chain_max], [2, 4])
	assert_true(h.mixups)
	assert_lt(e.punish_chance, n.punish_chance)
	assert_lt(n.punish_chance, h.punish_chance)
	assert_lte(h.perfect_parry_chance, 0.4, "never parries everything")
	assert_gt(h.parry_cooldown, 0.0, "cooldown after each parry")


func test_ai_never_reads_player_input() -> void:
	# The AI must react to combat STATE, not to buttons.
	var reads_input := RegEx.create_from_string("(?<![A-Za-z_])Input\\.")
	for path: String in ["res://scripts/ai/ai_controller.gd", "res://scripts/ai/ai_brain.gd"]:
		var src: String = FileAccess.get_file_as_string(path)
		assert_null(reads_input.search(src), path + " must not read Input")
		assert_false(src.contains("current_input"), path + " must not read the opponent's FighterInput")


# ------------------------------------------------------------------ eyes

func test_perception_is_delayed_by_reaction_time() -> void:
	var player: Fighter = _spawn(Vector3(0, 0, 2), Vector3.ZERO)
	var me: Fighter = _spawn(Vector3.ZERO, Vector3(0, 0, 2))
	var ai: AIController = _ai(me, player, 1)
	await wait_physics_frames(40)
	var now: float = me.local_time
	var seen: Dictionary = ai.perceive(now)
	assert_false(seen.is_empty())
	assert_lte(float(seen["t"]), now - ai.difficulty.reaction_time + 0.001, "only sees the past")
	assert_gt(float(seen["t"]), now - ai.difficulty.reaction_time - 0.05, "but the most recent allowed")


func test_ai_does_not_see_an_attack_before_its_reaction_time() -> void:
	var player: Fighter = _spawn(Vector3(0, 0, 1.8), Vector3.ZERO)
	var me: Fighter = _spawn(Vector3.ZERO, Vector3(0, 0, 1.8))
	var ai: AIController = _ai(me, player, 0) # Easy: 0.45 s
	var pc := ScriptedController.new()
	_world.add_child(pc)
	player.controller = pc
	await wait_physics_frames(40)
	pc.press("light")
	await wait_physics_frames(3)
	assert_true(player.combat.is_busy(), "the player is attacking right now")
	var seen: Dictionary = ai.perceive(me.local_time)
	assert_null(seen["attack"], "...but Easy can't know it yet")


# ------------------------------------------------------------------ behaviour

func test_ai_locks_on_approaches_and_attacks() -> void:
	var player: Fighter = _spawn(Vector3(0, 0, 6), Vector3.ZERO)
	var me: Fighter = _spawn(Vector3.ZERO, Vector3(0, 0, 6))
	player.vitals.infinite_health = true
	var ai: AIController = _ai(me, player, 2, 3) # Hard = aggressive
	var swings: Array[int] = [0]
	me.combat.attack_started.connect(func(_a: AttackData) -> void: swings[0] += 1)
	await wait_physics_frames(60 * 6)
	assert_eq(me.lock_on.target, player)
	assert_gt(swings[0], 0, "attacked within ~6-12 s")
	assert_gt(ai.brain.stats["attacks_planned"], 0)


func test_hard_ai_parries_some_but_not_all() -> void:
	var player: Fighter = _spawn(Vector3(0, 0, 1.8), Vector3.ZERO)
	var me: Fighter = _spawn(Vector3.ZERO, Vector3(0, 0, 1.8))
	me.vitals.infinite_health = true
	var ai: AIController = _ai(me, player, 2, 11)
	var pc := ScriptedController.new()
	_world.add_child(pc)
	player.controller = pc
	var outcomes: Array[int] = [0, 0, 0, 0]
	player.combat.attack_resolved.connect(func(_t: Fighter, _a: AttackData, o: int) -> void: outcomes[o] += 1)
	await wait_physics_frames(20)
	for i: int in 14: # a light every ~0.8 s
		player.vitals.stamina = 100.0
		var to_ai: Vector3 = me.global_position - player.global_position
		to_ai.y = 0.0
		pc.move_dir = to_ai.normalized() if to_ai.length() > 1.8 else Vector3.ZERO
		pc.press("light")
		await wait_physics_frames(25)
	var reached: int = outcomes[0] + outcomes[1] + outcomes[2] + outcomes[3]
	gut.p("Hard AI vs lights: hit %d, blocked %d, parried %d, dodged %d (reached %d)" % [
		outcomes[0], outcomes[1], outcomes[2], outcomes[3], reached])
	assert_gt(ai.brain.stats["defence_decisions"], 0, "Hard sees the attacks in time")
	assert_lt(outcomes[2], reached, "never parries everything")


func test_easy_ai_cannot_react_to_lights() -> void:
	# A light lands ~0.35 s after it starts; Easy sees things 0.45 s late.
	var player: Fighter = _spawn(Vector3(0, 0, 1.8), Vector3.ZERO)
	var me: Fighter = _spawn(Vector3.ZERO, Vector3(0, 0, 1.8))
	me.vitals.infinite_health = true
	var ai: AIController = _ai(me, player, 0, 5)
	var pc := ScriptedController.new()
	_world.add_child(pc)
	player.controller = pc
	await wait_physics_frames(20)
	for i: int in 8:
		player.vitals.stamina = 100.0
		pc.press("light")
		await wait_physics_frames(30)
	assert_eq(ai.brain.stats["parry_attempts"], 0, "no reaction parries against lights on Easy")


func test_ai_uses_finisher_on_broken_player() -> void:
	var gm := GameMode.new()
	gm.build_ui = false
	var t: CombatTuning = (load("res://data/combat/combat_tuning.tres") as CombatTuning).duplicate()
	t.bow_time = 0.2
	gm.tuning = t
	gm.p1_controller_override = ScriptedController.new()
	GameState.ai_difficulty = 2  # Hard: finisher_chance 1.0
	add_child_autofree(gm)
	await wait_physics_frames(30)
	assert_eq(gm.phase, GameMode.Phase.FIGHTING)
	var player: Fighter = gm.fighters[0]
	var ai_f: Fighter = gm.fighters[1]
	player.global_position = ai_f.global_position + Vector3(0, 0, 2.0)
	player.vitals.add_posture(1000.0)
	await wait_physics_frames(120) # it may finish its current swing first
	assert_true(gm.finisher_director.is_active() or player.vitals.health <= 50.0,
		"Hard AI finishes a posture-broken player")
	GameState.ai_difficulty = 1


func test_ai_stops_planning_when_hit() -> void:
	var player: Fighter = _spawn(Vector3(0, 0, 1.8), Vector3.ZERO)
	var me: Fighter = _spawn(Vector3.ZERO, Vector3(0, 0, 1.8))
	var ai: AIController = _ai(me, player, 1)
	await wait_physics_frames(30)
	ai.press_at("light", me.local_time + 1.0)
	me.receive_finisher(player, 10.0) # just to get hurt state below
	me.set_state(CombatTypes.State.HIT_STUN)
	await wait_physics_frames(3)
	assert_false(ai.has_queued("light"), "plans are dropped when hurt")
