## test_match.gd
## Milestone 5: finishers (availability, staging, fixed 50 damage, not
## skippable, camera switch) and the best-of-3 match flow.
extends GutTest

const FIGHTER_SCENE: PackedScene = preload("res://scenes/fighters/fighter.tscn")
const CAMERA_SCENE: PackedScene = preload("res://scenes/fighters/fighter_camera.tscn")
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
	HitStop.clear_all()


func _spawn(pos: Vector3, face: Vector3) -> Fighter:
	var f: Fighter = FIGHTER_SCENE.instantiate()
	_world.add_child(f)
	f.global_position = pos
	f.rotation.y = Fighter.yaw_from_direction((face - pos).normalized())
	return f


func _drive(f: Fighter) -> ScriptedController:
	var c := ScriptedController.new()
	_world.add_child(c)
	f.controller = c
	return c


func _director(cam: FighterCamera = null) -> FinisherDirector:
	var d := FinisherDirector.new()
	d.camera = cam
	d.fx_parent = _world
	d.set_seed(7)
	_world.add_child(d)
	return d


func _break_posture(f: Fighter) -> void:
	f.vitals.add_posture(1000.0)


# ------------------------------------------------------------------ data

func test_katana_has_two_valid_finishers() -> void:
	assert_gte(KATANA.finishers.size(), 2)
	for fd: FinisherData in KATANA.finishers:
		assert_lt(fd.windup_time, fd.strike_time, fd.id)
		assert_lt(fd.strike_time, fd.duration, fd.id)
		assert_between(fd.duration, 2.0, 3.0, "2-3 s cinematic: " + fd.id)
		assert_ne(fd.animation_name, &"", "data-driven animation name: " + fd.id)


func test_winner_from_score() -> void:
	assert_eq(GameMode.winner_from_score([0, 0] as Array[int], 2), -1)
	assert_eq(GameMode.winner_from_score([1, 1] as Array[int], 2), -1)
	assert_eq(GameMode.winner_from_score([2, 1] as Array[int], 2), 0)
	assert_eq(GameMode.winner_from_score([0, 2] as Array[int], 2), 1)


# ------------------------------------------------------------------ finisher availability

func test_finisher_needs_broken_opponent_within_3m() -> void:
	var a: Fighter = _spawn(Vector3(0, 0, 2), Vector3.ZERO)
	var v: Fighter = _spawn(Vector3.ZERO, Vector3(0, 0, 2))
	await wait_physics_frames(2)
	assert_null(a.find_finish_target(), "not broken: no finisher")
	_break_posture(v)
	await wait_physics_frames(1)
	assert_eq(v.state, CombatTypes.State.POSTURE_BROKEN)
	assert_eq(a.find_finish_target(), v)
	assert_true(a.can_start_finisher())
	a.global_position = Vector3(0, 0, 4)
	assert_null(a.find_finish_target(), "4 m away: too far")


func test_finisher_window_closes_when_break_ends() -> void:
	var a: Fighter = _spawn(Vector3(0, 0, 2), Vector3.ZERO)
	var v: Fighter = _spawn(Vector3.ZERO, Vector3(0, 0, 2))
	await wait_physics_frames(2)
	_break_posture(v)
	await wait_physics_frames(60 * 3) # posture_broken_time = 2.5 s
	assert_null(a.find_finish_target())


func test_pressing_finisher_starts_the_cinematic() -> void:
	var a: Fighter = _spawn(Vector3(0, 0, 2), Vector3.ZERO)
	var v: Fighter = _spawn(Vector3.ZERO, Vector3(0, 0, 2))
	var c: ScriptedController = _drive(a)
	var d: FinisherDirector = _director()
	d.watch(a)
	d.watch(v)
	await wait_physics_frames(2)
	_break_posture(v)
	c.press("finisher")
	await wait_physics_frames(3)
	assert_true(d.is_active())
	assert_eq(a.state, CombatTypes.State.FINISHER_ATTACKER)
	assert_eq(v.state, CombatTypes.State.FINISHER_VICTIM)


# ------------------------------------------------------------------ the cinematic

func test_finisher_deals_fixed_50_and_victim_gets_up() -> void:
	var a: Fighter = _spawn(Vector3(0.5, 0, 2.6), Vector3.ZERO)
	var v: Fighter = _spawn(Vector3.ZERO, Vector3(0, 0, 2))
	var vc: ScriptedController = _drive(v)
	var d: FinisherDirector = _director()
	await wait_physics_frames(2)
	_break_posture(v)
	var data: FinisherData = KATANA.finishers[0]
	d.start(a, v, data)
	await wait_physics_frames(30)
	assert_almost_eq(a.flat_distance_to(v), data.attacker_distance, 0.05, "staged at preset distance")
	assert_gt(a.get_forward().dot((v.global_position - a.global_position).normalized()), 0.98, "faces victim")
	# The victim tries to escape: impossible (not skippable).
	vc.move_dir = Vector3(1, 0, 0)
	vc.press("dodge")
	await wait_physics_frames(5)
	vc.press("parry")
	vc.move_dir = Vector3.ZERO
	await wait_physics_frames(int(data.strike_time * 60.0))
	assert_eq(v.vitals.health, 50.0, "fixed 50 damage")
	assert_eq(v.state, CombatTypes.State.FINISHER_VICTIM, "still locked in the cinematic")
	await wait_physics_frames(int(data.duration * 60.0))
	assert_false(d.is_active())
	assert_eq(v.state, CombatTypes.State.IDLE, "survivor gets up")
	assert_eq(v.vitals.posture, 0.0)
	assert_eq(a.state, CombatTypes.State.IDLE)


func test_finisher_kills_low_health_victim() -> void:
	var a: Fighter = _spawn(Vector3(0, 0, 2), Vector3.ZERO)
	var v: Fighter = _spawn(Vector3.ZERO, Vector3(0, 0, 2))
	var d: FinisherDirector = _director()
	watch_signals(v)
	await wait_physics_frames(2)
	v.vitals.health = 40.0
	_break_posture(v)
	d.start(a, v, KATANA.finishers[1])
	await wait_physics_frames(int(KATANA.finishers[1].duration * 60.0) + 30)
	assert_eq(v.state, CombatTypes.State.DEAD)
	assert_signal_emitted(v, "died")


func test_finisher_switches_camera_and_back() -> void:
	var a: Fighter = _spawn(Vector3(0, 0, 2), Vector3.ZERO)
	var v: Fighter = _spawn(Vector3.ZERO, Vector3(0, 0, 2))
	var cam: FighterCamera = CAMERA_SCENE.instantiate()
	_world.add_child(cam)
	cam.snap_behind(a)
	var d: FinisherDirector = _director(cam)
	await wait_physics_frames(2)
	assert_eq(get_viewport().get_camera_3d(), cam.camera)
	_break_posture(v)
	d.start(a, v, KATANA.finishers[0])
	await wait_physics_frames(5)
	assert_eq(get_viewport().get_camera_3d().name, &"FinisherCamera", "dramatic camera")
	await wait_physics_frames(int(KATANA.finishers[0].duration * 60.0) + 20)
	assert_eq(get_viewport().get_camera_3d(), cam.camera, "gameplay camera back")


func test_finisher_is_ignored_when_already_running() -> void:
	var a: Fighter = _spawn(Vector3(0, 0, 2), Vector3.ZERO)
	var v: Fighter = _spawn(Vector3.ZERO, Vector3(0, 0, 2))
	var d: FinisherDirector = _director()
	watch_signals(d)
	await wait_physics_frames(2)
	_break_posture(v)
	d.start(a, v, KATANA.finishers[0])
	a.finisher_requested.emit(v)  # a second request mid-cinematic
	await wait_physics_frames(2)
	assert_signal_emit_count(d, "finisher_started", 1)


# ------------------------------------------------------------------ match flow

func _quick_tuning() -> CombatTuning:
	var t: CombatTuning = (load("res://data/combat/combat_tuning.tres") as CombatTuning).duplicate()
	t.bow_time = 0.2
	t.round_end_delay = 0.3
	return t


func _make_match() -> GameMode:
	var gm := GameMode.new()
	gm.build_ui = false
	gm.tuning = _quick_tuning()
	gm.p1_controller_override = ScriptedController.new()
	gm.p2_controller_override = ScriptedController.new()
	add_child_autofree(gm)
	return gm


func _kill(gm: GameMode, index: int) -> void:
	gm.fighters[index].receive_finisher(gm.fighters[1 - index], 1000.0)


func test_round_starts_locked_with_bow_then_fight() -> void:
	var gm: GameMode = _make_match()
	await wait_physics_frames(2)
	assert_eq(gm.phase, GameMode.Phase.INTRO)
	assert_eq(gm.round_number, 1)
	assert_true(gm.fighters[0].input_locked)
	var start: Vector3 = gm.fighters[0].global_position
	(gm.fighters[0].controller as ScriptedController).move_dir = Vector3(1, 0, 0)
	await wait_physics_frames(6)
	assert_almost_eq(gm.fighters[0].global_position.x, start.x, 0.01, "no moving during the bow")
	await wait_physics_frames(20)
	assert_eq(gm.phase, GameMode.Phase.FIGHTING)
	assert_false(gm.fighters[0].input_locked)
	assert_true(gm.fighters[0].lock_on.is_locked(), "duel starts locked on")


func test_best_of_three_flow() -> void:
	var gm: GameMode = _make_match()
	watch_signals(gm)
	await wait_physics_frames(25)
	assert_eq(gm.phase, GameMode.Phase.FIGHTING)
	_kill(gm, 1)
	assert_eq(gm.phase, GameMode.Phase.ROUND_END)
	assert_eq(GameState.round_wins, [1, 0] as Array[int])
	assert_signal_emitted_with_parameters(gm, "round_ended", [0])
	await wait_physics_frames(40) # round_end_delay 0.3 s → round 2
	assert_eq(gm.round_number, 2)
	assert_signal_emit_count(gm, "round_started", 1, "round 2 started (round 1 fired before watching)")
	assert_true(gm.fighters[1].is_alive(), "revived for round 2")
	assert_eq(gm.fighters[1].vitals.health, 100.0)
	await wait_physics_frames(25)
	_kill(gm, 0) # P2 takes round 2
	await wait_physics_frames(40)
	assert_eq(gm.round_number, 3)
	await wait_physics_frames(25)
	_kill(gm, 1) # P1 takes round 3 → 2-1
	await wait_physics_frames(40)
	assert_eq(gm.phase, GameMode.Phase.MATCH_END)
	assert_signal_emitted_with_parameters(gm, "match_ended", [0])
	assert_eq(GameState.round_wins, [2, 1] as Array[int])


func test_fighters_return_to_spawns_each_round() -> void:
	var gm: GameMode = _make_match()
	await wait_physics_frames(25)
	gm.fighters[0].global_position = Vector3(5, 0, 5)
	_kill(gm, 1)
	await wait_physics_frames(40)
	assert_almost_eq(gm.fighters[0].global_position.distance_to(gm._spawns[0].global_position), 0.0, 0.05)


func test_draw_scores_nobody() -> void:
	var gm: GameMode = _make_match()
	watch_signals(gm)
	await wait_physics_frames(25)
	gm.fighters[0].vitals.health = 0.0
	gm.fighters[0].set_state(CombatTypes.State.DEAD)
	_kill(gm, 1)
	assert_signal_emitted_with_parameters(gm, "round_ended", [-1])
	assert_eq(GameState.round_wins, [0, 0] as Array[int])


func test_rematch_resets_score() -> void:
	var gm: GameMode = _make_match()
	await wait_physics_frames(25)
	_kill(gm, 1)
	await wait_physics_frames(40)
	await wait_physics_frames(25)
	_kill(gm, 1)
	await wait_physics_frames(40)
	assert_eq(gm.phase, GameMode.Phase.MATCH_END)
	gm.rematch()
	assert_eq(GameState.round_wins, [0, 0] as Array[int])
	assert_eq(gm.round_number, 1)
	assert_eq(gm.phase, GameMode.Phase.INTRO)


func test_lethal_hit_triggers_kill_slowmo() -> void:
	var a: Fighter = _spawn(Vector3(0, 0, 1.8), Vector3.ZERO)
	var v: Fighter = _spawn(Vector3.ZERO, Vector3(0, 0, 1.8))
	var c: ScriptedController = _drive(a)
	var scales: Array[float] = []
	v.died.connect(func() -> void: scales.append(HitStop.get_scale(v)))
	await wait_physics_frames(2)
	v.vitals.health = 5.0
	c.press("light")
	await wait_physics_frames(30)
	assert_eq(scales.size(), 1)
	assert_lt(scales[0], 0.5, "slow motion on the round-ending hit")


func test_full_duel_scene_with_ui_runs() -> void:
	var gm := GameMode.new()
	gm.tuning = _quick_tuning()
	gm.p1_controller_override = ScriptedController.new()
	add_child_autofree(gm)
	await wait_physics_frames(30)
	assert_not_null(gm.hud)
	assert_not_null(gm.victory_screen)
	assert_false(gm.victory_screen.visible)
	_kill(gm, 1)
	await wait_physics_frames(40)
	await wait_physics_frames(25)
	_kill(gm, 1)
	await wait_physics_frames(40)
	assert_true(gm.victory_screen.visible, "victory screen at match end")
