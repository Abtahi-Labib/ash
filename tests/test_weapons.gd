## test_weapons.gd
## Milestone 8: katana / sword / spear data matches the design table, the
## models mount with correct hit markers, reach and the spear's close-range
## weakness work in real physics, each weapon's parry window is used, and
## weapons can be swapped at runtime.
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


func _w(id: StringName) -> WeaponData:
	return WeaponCatalog.load_weapon(id)


func _spawn(pos: Vector3, face: Vector3, weapon_id: StringName = &"katana") -> Fighter:
	var f: Fighter = FIGHTER_SCENE.instantiate()
	f.weapon = _w(weapon_id)
	# Place BEFORE adding: two fighters added at the origin get pushed apart.
	f.position = pos
	f.rotation.y = Fighter.yaw_from_direction((face - pos).normalized())
	_world.add_child(f)
	return f


func _drive(f: Fighter) -> ScriptedController:
	var c := ScriptedController.new()
	_world.add_child(c)
	f.controller = c
	return c


# ------------------------------------------------------------------ data

func test_design_table() -> void:
	# CLAUDE.md 4.8: light speed, heavy damage, reach, parry window.
	var expect: Dictionary = {
		&"katana": [1.0, 25.0, 1.0, 0.20],
		&"sword": [0.85, 30.0, 0.95, 0.18],
		&"spear": [0.9, 22.0, 1.35, 0.22],
	}
	for id: StringName in expect:
		var w: WeaponData = _w(id)
		var e: Array = expect[id]
		assert_eq(w.light_speed_mult, e[0], "%s light speed" % id)
		assert_eq(w.get_attack(w.heavy_start).damage, e[1], "%s heavy damage" % id)
		assert_eq(w.reach_mult, e[2], "%s reach" % id)
		assert_eq(w.parry_window, e[3], "%s parry window" % id)
	assert_eq(_w(&"spear").close_range_distance, 1.2, "spear weak inside 1.2 m")
	assert_lt(_w(&"spear").close_range_damage_mult, 1.0)


func test_every_weapon_has_full_moveset_and_two_finishers() -> void:
	for id: StringName in WeaponCatalog.IDS:
		var w: WeaponData = _w(id)
		var base: Array = w.attacks.filter(func(a: AttackData) -> bool: return a.requires_skill == &"")
		assert_eq(base.size(), 6, "%s: L1 L2 L3 H L-H L-L-H" % id)
		assert_eq(w.attacks.size() - base.size(), 3, "%s: 3 skill-tree techniques" % id)
		assert_gte(w.finishers.size(), 2, "%s finishers" % id)
		assert_not_null(w.model, "%s model" % id)
		var unparryable: int = 0
		for a: AttackData in w.attacks:
			if a.unparryable:
				unparryable += 1
			if a.next_on_light >= 0 or a.next_on_heavy >= 0:
				assert_gt(a.combo_window_close, a.combo_window_open, a.id)
		assert_eq(unparryable, 1, "%s has one unparryable mix-up" % id)
		assert_eq(CombatComponent.next_attack_index(w, 0, false, true), 1, id)
		assert_eq(CombatComponent.next_attack_index(w, 1, true, true), 5, id)


func test_reach_follows_blade_markers() -> void:
	var k: Fighter = _spawn(Vector3(-3, 0, 0), Vector3(-3, 0, -5), &"katana")
	var s: Fighter = _spawn(Vector3(0, 0, 0), Vector3(0, 0, -5), &"sword")
	var p: Fighter = _spawn(Vector3(3, 0, 0), Vector3(3, 0, -5), &"spear")
	await wait_physics_frames(2)
	var reach := func(f: Fighter) -> float:
		return f.body.blade_tip.global_position.distance_to(f.body.arms_pivot.global_position)
	var rk: float = reach.call(k)
	assert_almost_eq(reach.call(s) / rk, 0.97, 0.05, "sword a bit shorter")
	assert_between(reach.call(p) / rk, 1.3, 1.5, "spear ~1.35x+")


# ------------------------------------------------------------------ physics

func test_spear_hits_from_3m_where_katana_misses() -> void:
	var results: Dictionary = {}
	for id: StringName in [&"katana", &"spear"]:
		var target: Fighter = _spawn(Vector3.ZERO, Vector3(0, 0, 3.0))
		var attacker: Fighter = _spawn(Vector3(0, 0, 3.0), Vector3.ZERO, id)
		var c: ScriptedController = _drive(attacker)
		await wait_physics_frames(2)
		c.press("light")
		await wait_physics_frames(50)
		results[id] = target.vitals.health
		target.queue_free()
		attacker.queue_free()
		await wait_physics_frames(2)
	assert_eq(results[&"katana"], 100.0, "katana can't reach 3 m")
	assert_lt(results[&"spear"], 100.0, "spear reaches 3 m")


func test_spear_is_weak_up_close() -> void:
	assert_eq(Fighter.close_range_mult(_w(&"spear"), 1.0), 0.6)
	assert_eq(Fighter.close_range_mult(_w(&"spear"), 1.5), 1.0)
	assert_eq(Fighter.close_range_mult(_w(&"katana"), 0.5), 1.0, "katana has no penalty")
	var target: Fighter = _spawn(Vector3.ZERO, Vector3(0, 0, 1.0))
	var attacker: Fighter = _spawn(Vector3(0, 0, 1.0), Vector3.ZERO, &"spear")
	var c: ScriptedController = _drive(attacker)
	await wait_physics_frames(2)
	c.press("light")
	await wait_physics_frames(50)
	assert_almost_eq(target.vitals.health, 94.0, 0.01, "10 x 0.6 inside 1.2 m")


func test_sword_heavy_hits_hardest() -> void:
	var target: Fighter = _spawn(Vector3.ZERO, Vector3(0, 0, 1.7))
	var attacker: Fighter = _spawn(Vector3(0, 0, 1.7), Vector3.ZERO, &"sword")
	var c: ScriptedController = _drive(attacker)
	await wait_physics_frames(2)
	c.press("heavy")
	await wait_physics_frames(80)
	assert_almost_eq(target.vitals.health, 100.0 - 30.0 * 1.1, 0.01, "30 x Ronin 1.1")


func test_sword_lights_are_slower_than_katana() -> void:
	var k: Fighter = _spawn(Vector3(-4, 0, 0), Vector3(-4, 0, -5), &"katana")
	var s: Fighter = _spawn(Vector3(4, 0, 0), Vector3(4, 0, -5), &"sword")
	var ck: ScriptedController = _drive(k)
	var cs: ScriptedController = _drive(s)
	await wait_physics_frames(2)
	ck.press("light")
	cs.press("light")
	await wait_physics_frames(2)
	assert_gt(s.combat.time_until_active(), k.combat.time_until_active() + 0.05)


func test_parry_window_comes_from_defenders_weapon() -> void:
	var spear_def: Fighter = _spawn(Vector3(-4, 0, 0), Vector3(-4, 0, -5), &"spear")
	var sword_def: Fighter = _spawn(Vector3(4, 0, 0), Vector3(4, 0, -5), &"sword")
	await wait_physics_frames(1)
	assert_eq(spear_def.defense.parry_window(), 0.22)
	assert_eq(sword_def.defense.parry_window(), 0.18)
	# 210 ms before impact: perfect with a spear, too early with a sword.
	var j_spear: Dictionary = ParryJudge.judge(0.0, 0.21, spear_def.defense.parry_window(), 0.08)
	var j_sword: Dictionary = ParryJudge.judge(0.0, 0.21, sword_def.defense.parry_window(), 0.08)
	assert_eq(j_spear["result"], ParryJudge.Result.PERFECT)
	assert_eq(j_sword["result"], ParryJudge.Result.EARLY)


func test_spear_thrust_pushes_the_arms_forward() -> void:
	var f: Fighter = _spawn(Vector3.ZERO, Vector3(0, 0, -5), &"spear")
	var c: ScriptedController = _drive(f)
	await wait_physics_frames(2)
	var rest: Vector3 = f.body.arms_pivot.position
	c.press("light")
	var max_push: float = 0.0
	for i: int in 30:
		await wait_physics_frames(1)
		max_push = maxf(max_push, rest.z - f.body.arms_pivot.position.z)
	assert_gt(max_push, 0.25, "arms thrust forward")
	await wait_physics_frames(40)
	assert_almost_eq(f.body.arms_pivot.position.z, rest.z, 0.01, "and come back")


func test_thrust_curve_shape() -> void:
	var a: AttackData = _w(&"spear").get_attack(0)
	assert_eq(CombatComponent.thrust_curve(0.0, a), 0.0, "no thrust during wind-up")
	assert_almost_eq(CombatComponent.thrust_curve(a.startup + a.active, a), 1.0, 0.001, "full at end of active")
	assert_almost_eq(CombatComponent.thrust_curve(a.total_time(), a), 0.0, 0.001, "back at the end")


func test_weapon_swap_at_runtime() -> void:
	var f: Fighter = _spawn(Vector3.ZERO, Vector3(0, 0, -5), &"katana")
	await wait_physics_frames(2)
	assert_not_null(f.body.get_node("Torso/SheathHolder/Sheath"), "katana has a saya")
	f.set_weapon(_w(&"spear"))
	await wait_frames(2)
	assert_eq(f.weapon.weapon_id, &"spear")
	assert_almost_eq(f.body.blade_tip.position.z, -1.36, 0.001)
	assert_null(f.body.get_node_or_null("Torso/SheathHolder/Sheath"), "spear has no sheath")
	var models: Array = f.body.get_node("Torso/ArmsPivot/Sword").get_children().filter(
		func(c: Node) -> bool: return not c is Marker3D)
	assert_eq(models.size(), 1, "exactly one weapon model after the swap")
	assert_not_null(f.body.get_node_or_null("Torso/ArmsPivot/Sword/WristR"), "the hands' IK target survives the swap")


func test_every_finisher_for_every_weapon_runs() -> void:
	for id: StringName in WeaponCatalog.IDS:
		for fd: FinisherData in _w(id).finishers:
			assert_lt(fd.strike_time, fd.duration, "%s %s" % [id, fd.id])
			assert_between(fd.duration, 2.0, 3.0)
	var a: Fighter = _spawn(Vector3(0, 0, 2), Vector3.ZERO, &"spear")
	var v: Fighter = _spawn(Vector3.ZERO, Vector3(0, 0, 2))
	var d := FinisherDirector.new()
	d.fx_parent = _world
	_world.add_child(d)
	await wait_physics_frames(2)
	v.vitals.add_posture(1000.0)
	d.start(a, v, a.weapon.finishers[0])
	await wait_physics_frames(int(a.weapon.finishers[0].duration * 60.0) + 20)
	assert_eq(v.vitals.health, 50.0, "spear finisher: fixed 50")


func test_catalog_cycles() -> void:
	assert_eq(WeaponCatalog.next_id(&"katana"), &"sword")
	assert_eq(WeaponCatalog.next_id(&"spear"), &"katana")
	assert_eq(WeaponCatalog.load_weapon(&"nonsense").weapon_id, &"katana", "unknown id falls back")
