## test_skills.gd
## The "Way of the Blade" skill tree: data, unlock rules, saving, who gets
## what (player / AI / LAN), the three techniques in real fights (dash slash
## from a dodge, Crescent Finale after Light 3, Riposte after a perfect parry),
## the boosts, points for beating the AI, and the Skills screen.
extends GutTest

const FIGHTER_SCENE: PackedScene = preload("res://scenes/fighters/fighter.tscn")
const TEST_PROGRESS: String = "user://test_progress.tres"

var _tree: SkillTree
var _world: Node3D
var _saved_path: String


func before_each() -> void:
	_tree = SkillTree.load_default()
	_saved_path = SaveManager.progress_path
	SaveManager.progress_path = TEST_PROGRESS
	SaveManager.reload()
	_world = Node3D.new()
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	ground.add_child(shape)
	ground.position = Vector3(0, -0.5, 0)
	_world.add_child(ground)
	add_child_autofree(_world)


func after_each() -> void:
	SaveManager.progress_path = _saved_path
	SaveManager.reload()
	if FileAccess.file_exists(TEST_PROGRESS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PROGRESS))
	HitStop.tick(100.0)
	GameState.reset_match()


# ================================================================== data and rules

func test_tree_has_two_branches_of_three_with_valid_requirements() -> void:
	assert_eq(_tree.of_branch(SkillData.Branch.TECHNIQUE).size(), 3)
	assert_eq(_tree.of_branch(SkillData.Branch.DISCIPLINE).size(), 3)
	for s: SkillData in _tree.skills:
		assert_true(s.requires == &"" or _tree.find(s.requires) != null, "%s requirement exists" % s.id)
	assert_eq(_tree.points_for_win(0), 1)
	assert_eq(_tree.points_for_win(2), 3)


func test_unlock_needs_points_and_order() -> void:
	var p := PlayerProgress.new()
	assert_ne(p.unlock_problem(_tree, SkillTree.WIND_STEP), "", "no points yet")
	p.points = 10
	assert_ne(p.unlock_problem(_tree, SkillTree.CRESCENT_FINALE), "", "needs Wind Step first")
	assert_true(p.unlock(_tree, SkillTree.WIND_STEP))
	assert_eq(p.points, 9)
	assert_false(p.unlock(_tree, SkillTree.WIND_STEP), "only once")
	assert_true(p.unlock(_tree, SkillTree.CRESCENT_FINALE))
	assert_eq(p.points, 7)


func test_progress_saves_and_loads() -> void:
	var p: PlayerProgress = SaveManager.get_progress()
	p.add_win(_tree, 1)
	p.unlock(_tree, SkillTree.DEEP_BREATH)
	assert_eq(SaveManager.save_progress(), OK)
	SaveManager.reload()
	var back: PlayerProgress = SaveManager.get_progress()
	assert_eq(back.points, 1, "2 earned - 1 spent")
	assert_eq(back.wins, 1)
	assert_true(back.has(SkillTree.DEEP_BREATH))


func test_skill_sets() -> void:
	var p := PlayerProgress.new()
	p.unlocked = [SkillTree.WIND_STEP, SkillTree.DEEP_BREATH, SkillTree.PATIENT_BLADE] as Array[StringName]
	var mine: SkillSet = SkillSet.from_progress(_tree, p, true)
	assert_true(mine.has(SkillTree.WIND_STEP))
	assert_false(mine.has(SkillTree.RIPOSTE))
	assert_almost_eq(mine.stamina_regen_mult, 1.15, 0.001)
	assert_almost_eq(mine.counter_window_bonus, 0.25, 0.001)
	var no_boosts: SkillSet = SkillSet.from_progress(_tree, p, false)
	assert_almost_eq(no_boosts.stamina_regen_mult, 1.0, 0.001, "boosts off")
	var lan: SkillSet = SkillSet.all_techniques(_tree)
	assert_eq(lan.techniques.size(), 3, "LAN: every technique")
	assert_almost_eq(lan.counter_window_bonus, 0.0, 0.001, "LAN: no boosts")
	assert_eq(SkillSet.for_ai(_tree, 0).techniques.size(), 0, "Easy AI: none")
	assert_eq(SkillSet.for_ai(_tree, 2).techniques.size(), 3, "Hard AI: all")


func test_chain_gating() -> void:
	var w: WeaponData = WeaponCatalog.load_weapon(&"katana")
	assert_eq(CombatComponent.next_attack_index(w, 2, true, true), -1, "L3 -> H needs Crescent Finale")
	var s := SkillSet.new()
	s.techniques = [SkillTree.CRESCENT_FINALE] as Array[StringName]
	assert_eq(CombatComponent.next_attack_index(w, 2, true, true, s), 7, "with the skill: finale")
	assert_eq(CombatComponent.next_attack_index(w, 0, false, true), 1, "normal chains unchanged")
	assert_eq(CombatComponent.technique_attack(w, null, false, true, false), -1)
	s.techniques = [SkillTree.WIND_STEP, SkillTree.RIPOSTE] as Array[StringName]
	assert_eq(CombatComponent.technique_attack(w, s, false, true, false), w.dash_attack, "light while dodging")
	assert_eq(CombatComponent.technique_attack(w, s, false, false, false), -1, "not dodging: normal light")
	assert_eq(CombatComponent.technique_attack(w, s, true, false, true), w.riposte_attack, "heavy with counter")
	for id: StringName in WeaponCatalog.IDS:
		var wd: WeaponData = WeaponCatalog.load_weapon(id)
		assert_eq(wd.get_attack(wd.dash_attack).requires_skill, SkillTree.WIND_STEP, "%s has a dash slash" % id)
		assert_eq(wd.get_attack(wd.riposte_attack).requires_skill, SkillTree.RIPOSTE, "%s has a riposte" % id)
		assert_eq(wd.get_attack(wd.get_attack(2).next_on_heavy).requires_skill, SkillTree.CRESCENT_FINALE)


# ================================================================== in a fight

func _spawn(pos: Vector3, face: Vector3) -> Fighter:
	var f: Fighter = FIGHTER_SCENE.instantiate()
	f.position = pos
	f.rotation.y = Fighter.yaw_from_direction((face - pos).normalized())
	_world.add_child(f)
	return f


func _drive(f: Fighter) -> ScriptedController:
	var c := ScriptedController.new()
	_world.add_child(c)
	f.controller = c
	return c


func test_wind_step_dash_slash_from_a_dodge() -> void:
	var f: Fighter = _spawn(Vector3.ZERO, Vector3(0, 0, -10))
	var c: ScriptedController = _drive(f)
	await wait_physics_frames(3)
	var s := SkillSet.new()
	s.techniques = [SkillTree.WIND_STEP] as Array[StringName]
	f.skills = s
	c.move_dir = Vector3(0, 0, -1)
	c.press("dodge")
	await wait_physics_frames(3)
	assert_eq(f.state, CombatTypes.State.DODGING)
	c.press("light")
	await wait_physics_frames(2)
	assert_eq(f.combat.current_attack_index(), f.weapon.dash_attack, "light during the dodge = dash slash")


func test_no_dash_slash_without_the_skill() -> void:
	var f: Fighter = _spawn(Vector3.ZERO, Vector3(0, 0, -10))
	var c: ScriptedController = _drive(f)
	await wait_physics_frames(3)
	c.move_dir = Vector3(0, 0, -1)
	c.press("dodge")
	await wait_physics_frames(3)
	c.press("light")
	await wait_physics_frames(2)
	assert_ne(f.combat.current_attack_index(), f.weapon.dash_attack)


func test_crescent_finale_after_light_three() -> void:
	var f: Fighter = _spawn(Vector3.ZERO, Vector3(0, 0, -10))
	var c: ScriptedController = _drive(f)
	await wait_physics_frames(3)
	var s := SkillSet.new()
	s.techniques = [SkillTree.CRESCENT_FINALE] as Array[StringName]
	f.skills = s
	var seen: Array[int] = []
	f.combat.attack_started.connect(func(_a: AttackData) -> void: seen.append(f.combat.current_attack_index()))
	for press: String in ["light", "light", "light", "heavy"]:
		c.press(press)
		var guard: int = 0
		var before: int = seen.size()
		while seen.size() == before and guard < 90:
			await wait_physics_frames(1)
			guard += 1
			if guard % 6 == 0:
				c.press(press)   # keep pressing until the combo window takes it
	assert_eq(seen, [0, 1, 2, 7] as Array[int], "L1 L2 L3 then the finale")


func test_riposte_after_counter_window_opens() -> void:
	var f: Fighter = _spawn(Vector3.ZERO, Vector3(0, 0, -10))
	var c: ScriptedController = _drive(f)
	await wait_physics_frames(3)
	var s := SkillSet.new()
	s.techniques = [SkillTree.RIPOSTE] as Array[StringName]
	f.skills = s
	f.defense.on_parry_success()     # as if a perfect parry just happened
	assert_true(f.defense.has_counter())
	c.press("heavy")
	await wait_physics_frames(2)
	assert_eq(f.combat.current_attack_index(), f.weapon.riposte_attack, "heavy in the counter window = riposte")
	assert_false(f.defense.has_counter(), "the counter is used up")


func test_boosts_change_the_numbers() -> void:
	var f: Fighter = _spawn(Vector3.ZERO, Vector3(0, 0, -10))
	await wait_physics_frames(2)
	var s := SkillSet.new()
	s.stamina_regen_mult = 1.15
	s.posture_decay_mult = 1.25
	s.counter_window_bonus = 0.25
	f.skills = s
	assert_almost_eq(f.vitals.regen_mult, 1.15, 0.001)
	assert_almost_eq(f.vitals.posture_decay_mult, 1.25, 0.001)
	f.defense.on_parry_success()
	await wait_seconds(f.tuning.counter_window + 0.1)
	assert_true(f.defense.has_counter(), "Patient Blade: the counter window lasts longer")


# ================================================================== match rules

func test_winning_against_the_ai_gives_points() -> void:
	GameState.set_mode(GameState.Mode.OFFLINE_AI)
	GameState.ai_difficulty = 2
	var gm := GameMode.new()
	gm.build_ui = false
	add_child_autofree(gm)
	await wait_physics_frames(2)
	GameState.round_wins = [2, 0] as Array[int]
	gm._end_match(0)
	assert_eq(SaveManager.get_progress().points, 3, "Hard win = 3 points")
	gm._end_match(1)
	assert_eq(SaveManager.get_progress().points, 3, "losing gives nothing")
	GameState.set_mode(GameState.Mode.NONE)


func test_lan_gives_everyone_all_techniques_and_no_boosts() -> void:
	var p: PlayerProgress = SaveManager.get_progress()
	p.unlocked = [SkillTree.DEEP_BREATH] as Array[StringName]
	var gm := GameMode.new()
	gm.build_ui = false
	gm.set_net_role(GameMode.NetRole.HOST)
	add_child_autofree(gm)
	await wait_physics_frames(2)
	for f: Fighter in gm.fighters:
		assert_eq(f.skills.techniques.size(), 3)
		assert_almost_eq(f.skills.stamina_regen_mult, 1.0, 0.001, "no boosts in LAN")


func test_ai_gets_techniques_by_difficulty() -> void:
	GameState.ai_difficulty = 0
	var gm := GameMode.new()
	gm.build_ui = false
	add_child_autofree(gm)
	await wait_physics_frames(2)
	assert_eq(gm.fighters[1].skills.techniques.size(), 0, "Easy AI: no techniques")
	GameState.ai_difficulty = 1


# ================================================================== screen

func test_skills_screen_learns_a_skill() -> void:
	var menu: SkillsMenu = preload("res://scenes/ui/skills_menu.tscn").instantiate()
	add_child_autofree(menu)
	SaveManager.get_progress().points = 1
	menu.open()
	menu._select(SkillTree.WIND_STEP)
	assert_false(menu._learn.disabled, "1 point is enough for Wind Step")
	menu._on_learn()
	assert_true(SaveManager.get_progress().has(SkillTree.WIND_STEP))
	assert_eq(SaveManager.get_progress().points, 0)
	menu._select(SkillTree.CRESCENT_FINALE)
	assert_true(menu._learn.disabled, "not enough points for the next one")
	SaveManager.reload()
	assert_true(SaveManager.get_progress().has(SkillTree.WIND_STEP), "saved to disk")
