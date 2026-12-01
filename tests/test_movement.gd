## test_movement.gd
## Milestone 2: movement math, lock-on target picking, camera framing math,
## and real physics checks with fighters driven by a ScriptedController.
extends GutTest

const FIGHTER_SCENE: PackedScene = preload("res://scenes/fighters/fighter.tscn")

var _world: Node3D


func before_each() -> void:
	_world = Node3D.new()
	add_child_autofree(_world)
	# Flat ground on physics layer 1 ("world").
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	ground.add_child(shape)
	ground.position = Vector3(0, -0.5, 0)
	_world.add_child(ground)


func _spawn(pos: Vector3, style_path: String = "res://data/styles/ronin.tres") -> Fighter:
	var f: Fighter = FIGHTER_SCENE.instantiate()
	f.style = load(style_path)
	_world.add_child(f)
	f.global_position = pos
	return f


func _drive(f: Fighter) -> ScriptedController:
	var c := ScriptedController.new()
	_world.add_child(c)
	f.controller = c
	return c


# ------------------------------------------------------------------ pure math

func test_camera_relative_move_forward_at_yaw_zero_is_minus_z() -> void:
	var d: Vector3 = PlayerController.camera_relative_move(Vector2(0, -1), 0.0)
	assert_almost_eq(d.x, 0.0, 0.001)
	assert_almost_eq(d.z, -1.0, 0.001)


func test_camera_relative_move_right_at_yaw_zero_is_plus_x() -> void:
	var d: Vector3 = PlayerController.camera_relative_move(Vector2(1, 0), 0.0)
	assert_almost_eq(d.x, 1.0, 0.001)
	assert_almost_eq(d.z, 0.0, 0.001)


func test_camera_relative_move_follows_camera_yaw() -> void:
	# Camera turned 90° left: "forward" now points to world -X.
	var d: Vector3 = PlayerController.camera_relative_move(Vector2(0, -1), PI / 2.0)
	assert_almost_eq(d.x, -1.0, 0.001)
	assert_almost_eq(d.z, 0.0, 0.001)


func test_camera_relative_move_is_flat_and_never_longer_than_one() -> void:
	var d: Vector3 = PlayerController.camera_relative_move(Vector2(1, -1), 0.7)
	assert_eq(d.y, 0.0)
	assert_almost_eq(d.length(), 1.0, 0.001)


func test_yaw_from_direction_roundtrip() -> void:
	for deg: float in [0.0, 45.0, 90.0, 170.0, -120.0]:
		var yaw: float = deg_to_rad(deg)
		var dir: Vector3 = -Basis(Vector3.UP, yaw).z
		assert_almost_eq(angle_difference(Fighter.yaw_from_direction(dir), yaw), 0.0, 0.001)


func test_pick_target_chooses_nearest_in_range() -> void:
	var near := Node3D.new()
	var far := Node3D.new()
	var out_of_range := Node3D.new()
	for n: Node3D in [near, far, out_of_range]:
		_world.add_child(n)
	near.global_position = Vector3(0, 0, -4)
	far.global_position = Vector3(8, 0, 0)
	out_of_range.global_position = Vector3(0, 0, 50)
	var list: Array[Node3D] = [far, out_of_range, near]
	assert_eq(LockOnComponent.pick_target(Vector3.ZERO, list, 20.0), near)
	var only_far: Array[Node3D] = [out_of_range]
	assert_null(LockOnComponent.pick_target(Vector3.ZERO, only_far, 20.0))


func test_lock_arm_adjust_pulls_out_far_and_in_close() -> void:
	var t: CameraTuning = load("res://data/combat/camera_tuning.tres")
	assert_eq(FighterCamera.lock_arm_adjust(t.near_distance, t), 0.0)
	assert_gt(FighterCamera.lock_arm_adjust(8.0, t), 0.0, "far apart -> pull out")
	assert_lt(FighterCamera.lock_arm_adjust(0.5, t), 0.0, "very close -> pull in")
	assert_eq(FighterCamera.lock_arm_adjust(1000.0, t), t.max_pull_out, "clamped")


func test_style_data_matches_design_table() -> void:
	var ronin: FightingStyle = load("res://data/styles/ronin.tres")
	var kage: FightingStyle = load("res://data/styles/kage.tres")
	assert_eq(ronin.move_speed_mult, 1.0)
	assert_eq(kage.move_speed_mult, 1.08)
	assert_eq(kage.light_attack_speed_mult, 1.15)
	assert_eq(ronin.heavy_damage_mult, 1.1)
	assert_eq(kage.heavy_damage_mult, 0.9)
	assert_eq(kage.dodge_distance_mult, 1.2)
	assert_eq(kage.dodge_stamina_mult, 1.1)
	assert_eq(ronin.posture_damage_mult, 1.1)
	assert_eq(kage.posture_damage_mult, 0.95)


# ------------------------------------------------------------------ physics

func test_fighter_walks_forward_at_about_move_speed() -> void:
	var f: Fighter = _spawn(Vector3.ZERO)
	var c: ScriptedController = _drive(f)
	await wait_physics_frames(2)
	c.move_dir = Vector3(0, 0, -1)
	await wait_physics_frames(60) # 1 second
	var travelled: float = -f.global_position.z
	var speed: float = f.tuning.move_speed
	assert_between(travelled, speed * 0.8, speed * 1.02, "walked about move_speed metres in 1 s")
	assert_eq(f.state, CombatTypes.State.MOVING)


func test_fighter_stops_and_returns_to_idle() -> void:
	var f: Fighter = _spawn(Vector3.ZERO)
	var c: ScriptedController = _drive(f)
	c.move_dir = Vector3(1, 0, 0)
	await wait_physics_frames(20)
	c.move_dir = Vector3.ZERO
	await wait_physics_frames(20)
	assert_almost_eq(f.get_move_velocity().length(), 0.0, 0.01)
	assert_eq(f.state, CombatTypes.State.IDLE)


func test_fighter_turns_to_face_move_direction() -> void:
	var f: Fighter = _spawn(Vector3.ZERO)
	var c: ScriptedController = _drive(f)
	c.move_dir = Vector3(1, 0, 0) # world +X
	await wait_physics_frames(30)
	assert_gt(f.get_forward().dot(Vector3(1, 0, 0)), 0.98)


func test_kage_moves_faster_than_ronin() -> void:
	var ronin: Fighter = _spawn(Vector3(-5, 0, 0), "res://data/styles/ronin.tres")
	var kage: Fighter = _spawn(Vector3(5, 0, 0), "res://data/styles/kage.tres")
	var c1: ScriptedController = _drive(ronin)
	var c2: ScriptedController = _drive(kage)
	c1.move_dir = Vector3(0, 0, -1)
	c2.move_dir = Vector3(0, 0, -1)
	await wait_physics_frames(60)
	assert_gt(-kage.global_position.z, -ronin.global_position.z)


func test_lock_on_toggle_picks_opponent_and_faces_it() -> void:
	var a: Fighter = _spawn(Vector3.ZERO)
	var b: Fighter = _spawn(Vector3(5, 0, 0)) # to the right of a
	var c: ScriptedController = _drive(a)
	await wait_physics_frames(2)
	c.press("lock_on")
	await wait_physics_frames(30)
	assert_eq(a.lock_on.target, b)
	assert_gt(a.get_forward().dot(Vector3(1, 0, 0)), 0.98, "locked fighter faces its target")
	c.press("lock_on")
	await wait_physics_frames(2)
	assert_null(a.lock_on.target, "pressing again releases the lock")


func test_lock_on_strafe_circles_around_target() -> void:
	var a: Fighter = _spawn(Vector3(0, 0, 3))
	var b: Fighter = _spawn(Vector3.ZERO)
	var c: ScriptedController = _drive(a)
	await wait_physics_frames(2)
	c.press("lock_on")
	await wait_physics_frames(2)
	var start_dist: float = a.global_position.distance_to(b.global_position)
	for i: int in 90: # 1.5 s of strafing right, re-aimed every tick like the player
		c.move_dir = PlayerController.camera_relative_move(Vector2(1, 0),
			PlayerController.movement_yaw(a, null))
		await wait_physics_frames(1)
	var end_dist: float = a.global_position.distance_to(b.global_position)
	assert_almost_eq(end_dist, start_dist, 0.6, "strafing keeps roughly the same distance")
	assert_gt(a.global_position.distance_to(Vector3(0, 0, 3)), 2.0, "and actually moved around")


func test_lock_on_breaks_when_target_is_too_far() -> void:
	var a: Fighter = _spawn(Vector3.ZERO)
	var b: Fighter = _spawn(Vector3(0, 0, -5))
	var c: ScriptedController = _drive(a)
	await wait_physics_frames(2)
	c.press("lock_on")
	await wait_physics_frames(2)
	assert_eq(a.lock_on.target, b)
	b.global_position = Vector3(0, 0, -60)
	await wait_physics_frames(2)
	assert_null(a.lock_on.target)


func test_lock_on_ignores_targets_out_of_range() -> void:
	var a: Fighter = _spawn(Vector3.ZERO)
	_spawn(Vector3(0, 0, -40))
	var c: ScriptedController = _drive(a)
	await wait_physics_frames(2)
	c.press("lock_on")
	await wait_physics_frames(2)
	assert_null(a.lock_on.target)


func test_hit_stop_freezes_only_that_fighter() -> void:
	var frozen: Fighter = _spawn(Vector3(-3, 0, 0))
	var free: Fighter = _spawn(Vector3(3, 0, 0))
	var c1: ScriptedController = _drive(frozen)
	var c2: ScriptedController = _drive(free)
	await wait_physics_frames(2)
	var targets: Array[Node] = [frozen]
	HitStop.apply(targets, 0.0, 10.0)
	c1.move_dir = Vector3(0, 0, -1)
	c2.move_dir = Vector3(0, 0, -1)
	await wait_physics_frames(30)
	assert_almost_eq(frozen.global_position.z, 0.0, 0.01, "frozen fighter did not move")
	assert_lt(free.global_position.z, -1.0, "other fighter moved normally")
	HitStop.tick(100.0) # clear the effect for other tests
