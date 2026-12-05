## test_arena.gd
## Milestone 7: the sakura arena loads with all its pieces, every Blender
## preview material is replaced, High/Low quality differ as designed, the
## petal system behaves (budgets, burst, trails, no runaway petals) and the
## railing keeps fighters in the ring.
extends GutTest

const ARENA: PackedScene = preload("res://scenes/arena/arena_sakura.tscn")
const FIGHTER_SCENE: PackedScene = preload("res://scenes/fighters/fighter.tscn")

var _saved_quality: int


func before_each() -> void:
	_saved_quality = Settings.quality


func after_each() -> void:
	Settings.quality = _saved_quality
	HitStop.clear_all()


func _arena(quality: int) -> ArenaSakura:
	Settings.quality = quality
	var a: ArenaSakura = ARENA.instantiate()
	add_child_autofree(a)
	return a


static func _all_meshes(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c: Node in n.get_children():
		_all_meshes(c, out)


func test_arena_has_all_pieces() -> void:
	var a: ArenaSakura = _arena(Settings.Quality.HIGH)
	await wait_frames(2)
	for path: String in ["SpawnP1", "SpawnP2", "Sun", "WorldEnvironment", "PetalWind", "Floor",
			"Props/SakuraBig", "Props/Pagoda", "Props/Torii", "Props/Railing", "Props/Cliff",
			"Lanterns/Lantern0", "Banners/Banner0", "OverviewCamera"]:
		assert_not_null(a.get_node_or_null(path), "missing " + path)


func test_every_preview_material_is_replaced() -> void:
	var a: ArenaSakura = _arena(Settings.Quality.HIGH)
	await wait_frames(2)
	var meshes: Array[MeshInstance3D] = []
	_all_meshes(a, meshes)
	var missing: Array[String] = []
	for mi: MeshInstance3D in meshes:
		if mi.mesh == null:
			continue
		for s: int in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(s)
			if src != null and src.resource_name.begins_with("M_") and mi.get_surface_override_material(s) == null:
				missing.append("%s:%s" % [mi.name, src.resource_name])
	assert_eq(missing, [] as Array[String], "every M_ material has a Godot replacement")


func test_high_quality_setup() -> void:
	var a: ArenaSakura = _arena(Settings.Quality.HIGH)
	await wait_frames(2)
	assert_false(a.low_quality)
	assert_true((a.get_node("Sun") as DirectionalLight3D).shadow_enabled)
	assert_gt(a.find_children("*", "OmniLight3D", true, false).size(), 0, "lantern lights on High")
	assert_eq((a.get_node("PetalWind") as PetalWind).get_petal_count(), int(1500 * Settings.petal_density))
	assert_not_null(a.get_node_or_null("PostFX"))


func test_low_quality_setup() -> void:
	var a: ArenaSakura = _arena(Settings.Quality.LOW)
	await wait_frames(2)
	assert_true(a.low_quality)
	assert_false((a.get_node("Sun") as DirectionalLight3D).shadow_enabled, "no real-time shadows on Low")
	assert_eq(a.find_children("*", "OmniLight3D", true, false).size(), 0, "lanterns emissive only on Low")
	var n: int = (a.get_node("PetalWind") as PetalWind).get_petal_count()
	assert_between(n, 0, 350, "Low petal budget")
	assert_null(a.get_node_or_null("PostFX"), "no post effect on Low")
	assert_false(((a.get_node("WorldEnvironment") as WorldEnvironment).environment).glow_enabled)


func test_petal_budgets_match_design() -> void:
	var high: PetalSettings = load("res://data/petals/petals_high.tres")
	var low: PetalSettings = load("res://data/petals/petals_low.tres")
	assert_lte(high.max_airborne, 1500)
	assert_between(low.max_airborne, 250, 350)
	assert_between(high.fall_speed_min, 0.6, 1.0)
	assert_between(high.fall_speed_max, 0.6, 1.0)
	assert_eq(high.disturb_radius, 2.5)


func test_petals_fall_drift_and_stay_in_bounds() -> void:
	var a: ArenaSakura = _arena(Settings.Quality.LOW)
	var pw: PetalWind = a.get_node("PetalWind")
	await wait_frames(120)
	var ext: Vector3 = pw.settings.area_half_extents
	var bad: int = 0
	for i: int in pw.get_petal_count():
		var p: Vector3 = pw._pos[i]
		if not p.is_finite() or absf(p.x) > ext.x * 1.4 or absf(p.z) > ext.z * 1.4 or p.y < -0.1:
			bad += 1
	assert_eq(bad, 0, "no petal escaped or became NaN")


func test_parry_burst_throws_petals_outward() -> void:
	var a: ArenaSakura = _arena(Settings.Quality.HIGH)
	var pw: PetalWind = a.get_node("PetalWind")
	await wait_frames(2)
	var point := Vector3(0, 1.3, 0)
	get_tree().call_group(PetalWind.GROUP, "burst", point, 1.0)
	var near: int = 0
	var fast: int = 0
	for i: int in pw.get_petal_count():
		if pw._pos[i].distance_to(point) < 0.3:
			near += 1
			if pw._vel[i].length() > 1.5:
				fast += 1
	assert_gte(near, 60, "burst spawned petals at the clash point")
	assert_eq(fast, near, "and they all fly outward")


func test_sword_swing_leaves_petal_trail() -> void:
	var a: ArenaSakura = _arena(Settings.Quality.HIGH)
	var pw: PetalWind = a.get_node("PetalWind")
	var f: Fighter = FIGHTER_SCENE.instantiate()
	a.add_child(f)
	var c := ScriptedController.new()
	a.add_child(c)
	f.controller = c
	await wait_physics_frames(5)
	c.press("heavy")
	var max_near: int = 0
	for k: int in 50:
		await wait_frames(1)
		var tip: Vector3 = f.body.blade_tip.global_position
		var near: int = 0
		for i: int in pw.get_petal_count():
			if pw._pos[i].distance_to(tip) < 0.8:
				near += 1
		max_near = maxi(max_near, near)
	assert_gt(max_near, 3, "petals follow the blade during the swing")


func test_railing_keeps_fighters_in_the_ring() -> void:
	var a: ArenaSakura = _arena(Settings.Quality.LOW)
	var f: Fighter = FIGHTER_SCENE.instantiate()
	a.add_child(f)
	var c := ScriptedController.new()
	a.add_child(c)
	f.controller = c
	await wait_physics_frames(3)
	c.move_dir = Vector3(1, 0, 0)   # walk out to the right for 3 s
	await wait_physics_frames(180)
	assert_lt(f.global_position.x, 7.9, "stopped by the railing")
	assert_gt(f.global_position.x, 6.0, "but walked all the way to it")


func test_blob_shadow_only_on_low() -> void:
	Settings.quality = Settings.Quality.LOW
	var f: Fighter = FIGHTER_SCENE.instantiate()
	add_child_autofree(f)
	assert_true(f.body.get_node("BlobShadow").visible)
	Settings.quality = Settings.Quality.HIGH
	var g: Fighter = FIGHTER_SCENE.instantiate()
	add_child_autofree(g)
	assert_false(g.body.get_node("BlobShadow").visible)


func test_detailed_sakura_trees() -> void:
	# Blender trees (tools/blender/sakura_tree.py): textured bark + swaying blossom shader, within budget.
	var bark: StandardMaterial3D = load("res://assets/arena/materials/M_Bark.tres")
	assert_not_null(bark.albedo_texture, "bark texture")
	assert_true(bark.normal_enabled, "bark bump map")
	var blossom: ShaderMaterial = load("res://assets/arena/materials/M_Blossom.tres")
	assert_eq(blossom.shader.resource_path, "res://assets/arena/shaders/blossom.gdshader")
	assert_not_null(blossom.get_shader_parameter("atlas"))
	for path: String in ["res://assets/arena/models/sakura_tree_big.glb",
			"res://assets/arena/models/sakura_tree_small_a.glb"]:
		var tree: Node = (load(path) as PackedScene).instantiate()
		add_child_autofree(tree)
		var tris: int = 0
		for mi: MeshInstance3D in tree.find_children("*", "MeshInstance3D", true, false):
			for s: int in mi.mesh.get_surface_count():
				tris += mi.mesh.surface_get_array_index_len(s) / 3
		assert_between(tris, 3000, 35000, path.get_file() + " detailed but within budget")


func test_far_tree_line_photos() -> void:
	# Distant trees are cards showing photos of the real trees (bake_tree_impostors.gd).
	assert_true(ResourceLoader.exists("res://assets/arena/textures/far_trees.png"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var spots: Array[Transform3D] = ArenaSakura.far_tree_spots(rng, 48)
	assert_eq(spots.size(), 48)
	for t: Transform3D in spots:
		var flat := Vector2(t.origin.x, t.origin.z).length()
		assert_between(flat, 30.0, 76.0, "outside the courtyard, before the mountains")
		assert_almost_eq(t.origin.y, -0.3, 0.001, "standing on the ground")
		assert_almost_eq(t.basis.x.length(), t.basis.y.length(), 0.001, "square card = undistorted photo")


func test_landscape_terrain_and_grass() -> void:
	var arena: ArenaSakura = (load("res://scenes/arena/arena_sakura.tscn") as PackedScene).instantiate()
	arena.quality_override = 0
	add_child_autofree(arena)
	await wait_physics_frames(2)
	assert_not_null(arena.get_node_or_null("Props/Terrain"), "rolling ground model")
	assert_almost_eq(arena.ground_height(0.0, 0.0), 0.0, 0.01, "the courtyard stays flat")
	assert_gt(arena.ground_height(0.0, 90.0), 1.0, "hills rise toward the mountains")
	var grass: MultiMeshInstance3D = arena.get_node_or_null("Grass")
	assert_not_null(grass, "grass tufts")
	if grass != null:
		assert_eq(grass.multimesh.instance_count, 900, "Low quality: fewer tufts")
