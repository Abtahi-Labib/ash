## test_character.gd
## The Blender-made samurai (assets/characters/samurai.glb + SamuraiModel):
## skeleton, clips, footwork blend maths, animation states, arm IK targets,
## cloth sway chains, dressing, and the phone budgets (triangles, materials).
extends GutTest

const FIGHTER_SCENE: PackedScene = preload("res://scenes/fighters/fighter.tscn")
const CLIPS: Array[String] = ["atk_dash", "atk_heavy", "atk_light", "atk_spin", "atk_thrust", "bow",
	"broken", "death", "dodge", "dodge_b", "dodge_f", "dodge_l", "dodge_r", "guard", "hit", "hit_heavy", "idle",
	"run", "victory", "walk_b", "walk_f", "walk_l", "walk_r"]

var _world: Node3D


func before_each() -> void:
	_world = Node3D.new()
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(50, 1, 50)
	shape.shape = box
	ground.add_child(shape)
	ground.position = Vector3(0, -0.5, 0)
	_world.add_child(ground)
	add_child_autofree(_world)


func after_each() -> void:
	HitStop.tick(100.0)


func _spawn(profile: FighterProfile = null) -> Fighter:
	var f: Fighter = FIGHTER_SCENE.instantiate()
	if profile != null:
		f.apply_profile(profile)
	_world.add_child(f)
	return f


func test_glb_has_skeleton_parts_and_all_clips() -> void:
	var scene: Node = SamuraiModel.SCENE.instantiate()
	add_child_autofree(scene)
	var sk: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	for b: String in ["hips", "spine", "chest", "head", "upper_arm.R", "forearm.L", "hand.R", "thigh.L",
			"shin.R", "foot.L", "sleeve.R", "coat.B", "hair.3"]:
		assert_gt(sk.find_bone(b), -1, "bone " + b)
	var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
	var names: Array[String] = []
	for n: StringName in player.get_animation_list():
		names.append(String(n))
	names.sort()
	assert_eq(names, CLIPS)


func test_blend_position_maths() -> void:
	assert_eq(SamuraiModel.blend_position(Vector3.ZERO), Vector2.ZERO, "standing = idle")
	assert_almost_eq(SamuraiModel.blend_position(Vector3(0, 0, -SamuraiModel.WALK_SPEED)).y, 1.0, 0.001, "walk speed = walk clip")
	assert_almost_eq(SamuraiModel.blend_position(Vector3(0, 0, -SamuraiModel.RUN_SPEED)).y, 2.0, 0.001, "run speed = run clip")
	assert_lt(SamuraiModel.blend_position(Vector3(0, 0, 1.0)).y, 0.0, "backwards")
	assert_gt(SamuraiModel.blend_position(Vector3(2.0, 0, 0)).x, 0.5, "strafing right")
	assert_almost_eq(SamuraiModel.play_speed(Vector3.ZERO, Vector2.ZERO), 1.0, 0.001)
	var fast: float = SamuraiModel.play_speed(Vector3(0, 0, -3.2), SamuraiModel.blend_position(Vector3(0, 0, -3.2)))
	assert_between(fast, 0.7, 1.9, "play speed stays sensible")


func test_loops_are_set() -> void:
	var f: Fighter = _spawn()
	await wait_physics_frames(2)
	var player: AnimationPlayer = f.body.model.find_children("*", "AnimationPlayer", true, false)[0]
	assert_eq(player.get_animation(&"walk_f").loop_mode, Animation.LOOP_LINEAR)
	assert_eq(player.get_animation(&"death").loop_mode, Animation.LOOP_NONE)
	assert_eq(player.get_animation(&"dodge").loop_mode, Animation.LOOP_NONE)


func test_states_follow_the_fighter() -> void:
	var f: Fighter = _spawn()
	await wait_physics_frames(3)
	var tree: AnimationTree = f.body.model.tree
	assert_eq(tree.get(&"parameters/state/current_state"), "loco")
	f.set_state(CombatTypes.State.FINISHER_VICTIM)   # (a manual POSTURE_BROKEN times out at once)
	await wait_process_frames(3)
	assert_eq(tree.get(&"parameters/state/current_state"), "broken", "finisher victim / posture broken = kneel")
	f.set_state(CombatTypes.State.DEAD)
	await wait_process_frames(3)
	assert_eq(tree.get(&"parameters/state/current_state"), "death")
	f.revive()
	await wait_process_frames(3)
	assert_eq(tree.get(&"parameters/state/current_state"), "loco", "revived: standing again")
	f.body.play_bow(1.0)
	await wait_process_frames(3)
	assert_eq(tree.get(&"parameters/state/current_state"), "bow")


func test_arm_ik_and_sway_are_set_up() -> void:
	var f: Fighter = _spawn()
	await wait_physics_frames(2)
	var m: SamuraiModel = f.body.model
	assert_eq(m.ik.setting_count, 2, "both arms")
	for i: int in 2:
		assert_not_null(m.ik.get_node_or_null(m.ik.get_target_node(i)), "arm %d has its wrist target" % i)
		assert_not_null(m.ik.get_node_or_null(m.ik.get_pole_node(i)), "arm %d has its elbow hint" % i)
	assert_eq(m.springs.setting_count, 6, "sleeves, coat panels, ponytail")
	assert_false(f.body.get_node("Torso/ArmsPivot/Limbs").visible, "old shape arms hidden")


func test_torso_follows_the_bow() -> void:
	# The sword (on the torso) must move with the animated chest.
	var f: Fighter = _spawn()
	await wait_physics_frames(3)
	var rest_tip: Vector3 = f.body.blade_tip.global_position
	f.body.play_bow(1.6)
	await wait_seconds(0.8)
	assert_gt(rest_tip.distance_to(f.body.blade_tip.global_position), 0.05, "bowing moves the sword with the body")


func test_budget_per_look() -> void:
	var f: Fighter = _spawn()
	await wait_physics_frames(2)
	var worst: int = 0
	for robe: StringName in [&"robe_black_torn", &"robe_red_patterned", &"robe_travel", &"robe_ronin_armor",
			&"robe_wanderer_fur"]:
		for hair: StringName in [&"topknot", &"long_tail", &"high_bun"]:
			var p := FighterProfile.default_p1()
			p.body = &"body_b"
			p.robe = robe
			p.hair = hair
			p.headwear = &"menpo" if hair == &"high_bun" else &"kasa"
			f.apply_profile(p)
			var tris: int = 0
			var mats: Dictionary = {}
			for mi: MeshInstance3D in f.body.model.skeleton.find_children("*", "MeshInstance3D", false, false):
				if not mi.visible:
					continue
				for s: int in mi.mesh.get_surface_count():
					tris += mi.mesh.surface_get_array_index_len(s) / 3
					mats[mi.get_surface_override_material(s)] = true
			worst = maxi(worst, tris)
			assert_lte(mats.size(), 3, "≤ 3 materials (%s, %s)" % [robe, hair])
	gut.p("Heaviest look: %d triangles" % worst)
	assert_lte(worst, 20000, "CLAUDE.md: characters ≤ 20k triangles")


func test_placeholder_fallback_still_works() -> void:
	var f: Fighter = FIGHTER_SCENE.instantiate()
	(f.get_node("Body") as PlaceholderBody).use_skinned_model = false
	_world.add_child(f)
	await wait_physics_frames(2)
	assert_null(f.body.model)
	assert_true(f.body.get_node("Torso/ArmsPivot/Limbs").visible)
	assert_gt(f.body.get_node("Torso/LookUpper").get_child_count(), 0, "shape look built")


func test_attack_and_dodge_clip_choice() -> void:
	var k: WeaponData = WeaponCatalog.load_weapon(&"katana")
	assert_eq(SamuraiModel.attack_clip(k.get_attack(0)), "atk_light")
	assert_eq(SamuraiModel.attack_clip(k.get_attack(k.heavy_start)), "atk_heavy")
	assert_eq(SamuraiModel.attack_clip(k.get_attack(5)), "atk_spin", "Whirlwind spins")
	assert_eq(SamuraiModel.attack_clip(k.get_attack(k.dash_attack)), "atk_dash")
	var sp: WeaponData = WeaponCatalog.load_weapon(&"spear")
	assert_eq(SamuraiModel.attack_clip(sp.get_attack(0)), "atk_thrust", "spear thrusts lunge")
	assert_eq(SamuraiModel.dodge_clip(Vector3(0, 0, 1)), "dodge_b")
	assert_eq(SamuraiModel.dodge_clip(Vector3(0, 0, -1)), "dodge_f")
	assert_eq(SamuraiModel.dodge_clip(Vector3(1, 0, 0.2)), "dodge_r")
	assert_eq(SamuraiModel.dodge_clip(Vector3(-1, 0, 0)), "dodge_l")


func test_attack_and_guard_move_the_body() -> void:
	var f: Fighter = _spawn()
	var c := ScriptedController.new()
	_world.add_child(c)
	f.controller = c
	await wait_physics_frames(3)
	var tree: AnimationTree = f.body.model.tree
	c.press("light")
	await wait_physics_frames(3)
	assert_true(tree.get(&"parameters/attack_shot/active"), "attack body clip plays")
	assert_eq(tree.get(&"parameters/attack_kind/current_state"), "atk_light")
	var speed: float = tree.get(&"parameters/attack_speed/scale")
	assert_between(speed, 0.4, 3.0, "synced to the attack's wind-up")
	await wait_seconds(1.2)
	c.hold_parry = true
	c.press("parry")
	await wait_seconds(0.6)
	assert_gt(float(tree.get(&"parameters/guard_blend/blend_amount")), 0.5, "guard stance while blocking")



func test_new_outfits_and_headwear() -> void:
	# The armoured / fur-collar outfits and the headband / face guard
	# (tools/blender/outfits.py): every catalog id has its meshes in the .glb,
	# and dressing shows exactly them, with the crests moved onto the outfit.
	var catalog: CosmeticCatalog = load(PlaceholderBody.CATALOG_PATH)
	var f: Fighter = _spawn()
	await wait_physics_frames(2)
	var model: SamuraiModel = f.body.model
	var names: Array[String] = []
	for mi: Node in model.skeleton.find_children("*", "MeshInstance3D", false, false):
		names.append(String(mi.name))
	for robe: CosmeticPart in catalog.of_slot(CosmeticPart.Slot.ROBE):
		for prefix: String in ["Top_", "Hakama_", "Obi_"]:
			assert_has(names, prefix + String(robe.id))
	for hat: CosmeticPart in catalog.of_slot(CosmeticPart.Slot.HEADWEAR):
		if hat.id != &"none":
			assert_has(names, "Hat_" + String(hat.id))
	var p := FighterProfile.default_p1()
	p.robe = &"robe_ronin_armor"
	p.headwear = &"headband"
	f.apply_profile(p)
	assert_eq(model.visible_parts(), ["Body_A", "Hair_topknot", "Hakama_robe_ronin_armor", "Hat_headband",
		"Obi_robe_ronin_armor", "Top_robe_ronin_armor"] as Array[String])
	var back: MeshInstance3D = model.skeleton.get_node("ChestAttachment/CrestBack")
	var spot: Vector3 = SamuraiModel.CREST_SPOTS[&"robe_ronin_armor"][1]
	var rest: Transform3D = model.skeleton.get_bone_global_rest(model.skeleton.find_bone("chest"))
	assert_almost_eq((rest * back.transform).origin.distance_to(spot), 0.0, 0.001, "back crest sits on the vest")
	p.robe = &"robe_wanderer_fur"
	p.headwear = &"menpo"
	f.apply_profile(p)
	assert_has(model.visible_parts(), "Hat_menpo")
	assert_has(model.visible_parts(), "Top_robe_wanderer_fur")
	assert_true(model._pattern_mat != null, "the fur-collar kimono uses the pattern shader")
