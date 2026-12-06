## arena_sakura.gd
## The cherry-blossom dueling courtyard at sunset (CLAUDE.md section 2,
## concept art: docs/concept/arena_concept.webp).
## The scene (scenes/arena/arena_sakura.tscn) holds the layout: models from
## Blender (assets/arena/models/*.glb), sky, sun and spawn points. This script:
##  - swaps the models' preview materials ("M_*") for the real Godot ones
##  - adds lights / halos to the stone lanterns, mist cards, light shafts,
##    dust motes, a distant line of sakura trees, grass on the hills and the
##    railing collision
##  - applies the High or Low quality setup (CLAUDE.md section 11)
## Must keep: SpawnP1 / SpawnP2 markers (GameMode uses them).
class_name ArenaSakura
extends Node3D

const MAT_DIR: String = "res://assets/arena/materials/"
const POST_SHADER: Shader = preload("res://assets/arena/shaders/post_grain_vignette.gdshader")

## -1 = use Settings (Auto/Low/Medium/High). 0 = force Low, 2 = force High.
@export_range(-1, 2) var quality_override: int = -1
## Railing radius (collision ring) and the opening at the back.
@export var railing_radius: float = 7.9
@export var railing_gap_degrees: float = 22.0

var low_quality: bool = false
var _mist: Array[MeshInstance3D] = []
var _time: float = 0.0
var _material_cache: Dictionary = {}


func _ready() -> void:
	low_quality = _resolve_low()
	# (The PetalWind child picks its own High / Low budget from Settings.)

	_apply_materials(self)
	_setup_banners()
	_setup_lanterns()
	_build_far_tree_line()
	_build_grass()
	_build_mist()
	_build_railing_collision()
	if not low_quality:
		_build_light_shafts()
		_build_dust()
		_build_post_fx()
	_apply_quality()


func _resolve_low() -> bool:
	if quality_override >= 0:
		return quality_override == 0
	return Settings.is_low_quality()


# ------------------------------------------------------------------ materials

func _material(mat_name: String) -> Material:
	if _material_cache.has(mat_name):
		return _material_cache[mat_name]
	var path: String = MAT_DIR + mat_name + ".tres"
	var m: Material = load(path) if ResourceLoader.exists(path) else null
	_material_cache[mat_name] = m
	return m


## Swap every "M_*" Blender preview material for the real one (by name).
func _apply_materials(node: Node) -> void:
	MaterialSwap.apply(node, MAT_DIR, {}, low_quality)


func _setup_banners() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for banner: Node in $Banners.get_children():
		for mi: MeshInstance3D in _meshes_in(banner):
			for s: int in mi.mesh.get_surface_count():
				var m: Material = mi.get_surface_override_material(s)
				if m is ShaderMaterial:
					var copy: ShaderMaterial = (m as ShaderMaterial).duplicate()
					copy.set_shader_parameter("phase", rng.randf() * TAU)
					mi.set_surface_override_material(s, copy)


func _setup_lanterns() -> void:
	var halo_mat: Material = _material("LanternHalo")
	for lantern: Node in $Lanterns.get_children():
		var l3d := lantern as Node3D
		var halo := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(1.6, 1.6)
		quad.material = halo_mat
		halo.mesh = quad
		halo.position = Vector3(0, 1.42, 0)
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		l3d.add_child(halo)
		if not low_quality:
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.6, 0.3)
			light.light_energy = 1.6
			light.omni_range = 4.5
			light.shadow_enabled = false
			light.position = Vector3(0, 1.45, 0)
			l3d.add_child(light)


## The clan banners show this profile's crest (the player's clan).
func set_banner_crest(p: FighterProfile) -> void:
	var catalog: CosmeticCatalog = load(PlaceholderBody.CATALOG_PATH)
	var part: CosmeticPart = catalog.find(CosmeticPart.Slot.CREST, p.crest)
	if part == null or part.texture == null:
		return
	for banner: Node in $Banners.get_children():
		for mi: MeshInstance3D in _meshes_in(banner):
			for s: int in mi.mesh.get_surface_count():
				var m: Material = mi.get_surface_override_material(s)
				if m is ShaderMaterial:
					(m as ShaderMaterial).set_shader_parameter("crest_texture", part.texture)


# ------------------------------------------------------------------ atmosphere

## A ring of sakura trees far away, so the horizon is pink, not bare. They are
## flat cards showing PHOTOS of the real stylized trees (far_trees.png, made by
## tools/bake_tree_impostors.gd), turning to face the camera — far away they
## look like the 3D trees but cost almost nothing (one draw call).
## Trees stand in loose groups with gaps, at different sizes.
const FAR_TREE_SHADER: Shader = preload("res://assets/arena/shaders/far_trees.gdshader")
const FAR_TREE_ATLAS: String = "res://assets/arena/textures/far_trees.png"


func _build_far_tree_line() -> void:
	if not ResourceLoader.exists(FAR_TREE_ATLAS):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var spots: Array[Transform3D] = far_tree_spots(rng, 24 if low_quality else 48)
	_put_on_ground(spots)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	var mat := ShaderMaterial.new()
	mat.shader = FAR_TREE_SHADER
	mat.set_shader_parameter("atlas", load(FAR_TREE_ATLAS))
	quad.material = mat
	mm.mesh = quad
	mm.instance_count = spots.size()
	for i: int in spots.size():
		mm.set_instance_transform(i, spots[i])
		mm.set_instance_custom_data(i, Color(rng.randi_range(0, 5), 0, 0, 0))
		var shade: float = rng.randf_range(0.82, 1.0)
		mm.set_instance_color(i, Color(shade, shade, shade))
	var inst := MultiMeshInstance3D.new()
	inst.name = "FarTreeLine"
	inst.multimesh = mm
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # static (moves only in its shader)
	# The cards move in the shader; give them a generous box so they never pop out.
	inst.custom_aabb = AABB(Vector3(-90, -5, -90), Vector3(180, 40, 180))
	add_child(inst)


## Moves each spot onto the rolling ground (terrain.glb).
func _put_on_ground(spots: Array[Transform3D]) -> void:
	for i: int in spots.size():
		spots[i].origin.y = ground_height(spots[i].origin.x, spots[i].origin.z) - 0.4


## Height of the rolling ground at (x, z) (0 inside the courtyard). Uses a 2 m
## grid made once from the terrain model's vertices.
func ground_height(x: float, z: float) -> float:
	if _ground_grid.is_empty():
		_build_ground_grid()
	var key := Vector2i(floori(x / GROUND_CELL), floori(z / GROUND_CELL))
	for ring: int in 3:   # look a little further if this cell has no vertex
		for dx: int in range(-ring, ring + 1):
			for dz: int in range(-ring, ring + 1):
				var k: Vector2i = key + Vector2i(dx, dz)
				if _ground_grid.has(k):
					return _ground_grid[k]
	return 0.0


const GROUND_CELL: float = 2.0
var _ground_grid: Dictionary = {}


func _build_ground_grid() -> void:
	_ground_grid[Vector2i(0, 0)] = 0.0
	var terrain: Node = get_node_or_null("Props/Terrain")
	if terrain == null:
		return
	var sums: Dictionary = {}
	for mi: MeshInstance3D in terrain.find_children("*", "MeshInstance3D", true, false):
		var arrays: Array = mi.mesh.surface_get_arrays(0)
		for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			var w: Vector3 = mi.global_transform * v
			var k := Vector2i(floori(w.x / GROUND_CELL), floori(w.z / GROUND_CELL))
			var acc: Vector2 = sums.get(k, Vector2.ZERO)
			sums[k] = acc + Vector2(w.y, 1.0)
	for k: Vector2i in sums.keys():
		var acc: Vector2 = sums[k]
		_ground_grid[k] = acc.x / acc.y


## Swaying grass tufts on the rolling ground (one MultiMesh). Starts where the
## courtyard stones end; fewer on Low quality.
func _build_grass() -> void:
	var tex_path: String = "res://assets/arena/textures/grass.png"
	if not ResourceLoader.exists(tex_path) or get_node_or_null("Props/Terrain") == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var count: int = 900 if low_quality else 2600
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	quad.center_offset = Vector3(0, 0.5, 0)   # stand on the ground
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/arena/shaders/grass.gdshader")
	mat.set_shader_parameter("blades", load(tex_path))
	quad.material = mat
	mm.mesh = quad
	mm.instance_count = count
	for i: int in count:
		var a: float = rng.randf() * TAU
		var r: float = lerpf(26.0, 62.0, pow(rng.randf(), 1.6))
		var x: float = cos(a) * r
		var z: float = sin(a) * r
		var size: float = rng.randf_range(0.7, 1.3) * (1.0 + (r - 26.0) / 40.0)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size * 1.3, size * 0.75, size))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(x, ground_height(x, z) - 0.05, z)))
		var shade: float = rng.randf_range(0.8, 1.1)
		mm.set_instance_color(i, Color(shade, shade, shade * 0.95))
	var inst := MultiMeshInstance3D.new()
	inst.name = "Grass"
	inst.multimesh = mm
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # static (moves only in its shader)
	inst.custom_aabb = AABB(Vector3(-70, -2, -70), Vector3(140, 20, 140))
	add_child(inst)


## Where the far trees stand: groups of 2-4 trees around the courtyard,
## 32-74 m away, about 6-10 m tall (pure, unit tested). The position is the
## foot of the tree (the shader stands the card on it).
static func far_tree_spots(rng: RandomNumberGenerator, count: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	while out.size() < count:
		var a: float = rng.randf() * TAU
		var dist: float = rng.randf_range(38.0, 68.0)
		for k: int in rng.randi_range(2, 4):
			if out.size() >= count:
				break
			var aa: float = a + rng.randf_range(-0.09, 0.09)
			var d: float = dist + rng.randf_range(-6.0, 6.0)
			var h: float = rng.randf_range(6.0, 10.0) * (0.85 + d / 200.0)   # the photos are square
			# The shader stands the card on its bottom edge at this point.
			var pos := Vector3(cos(aa) * d, -0.3, sin(aa) * d)
			out.append(Transform3D(Basis().scaled(Vector3(h, h, 1.0)), pos))
	return out


## Low ground-mist cards drifting around the courtyard (billboards).
func _build_mist() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var count: int = 10 if low_quality else 26
	var mat: Material = _material("Mist")
	for i: int in count:
		var a: float = rng.randf() * TAU
		var dist: float = rng.randf_range(7.5, 26.0)
		var mi := MeshInstance3D.new()
		var quad := QuadMesh.new()
		var w: float = rng.randf_range(7.0, 13.0)
		quad.size = Vector2(w, w * 0.35)
		quad.material = mat
		mi.mesh = quad
		mi.position = Vector3(cos(a) * dist, rng.randf_range(0.4, 1.3), sin(a) * dist)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("base", mi.position)
		mi.set_meta("phase", rng.randf() * TAU)
		add_child(mi)
		_mist.append(mi)


## Sun shafts falling through the big tree toward the ring: each shaft is two
## crossed soft additive cards along the sun's ray (looks fine from any angle).
func _build_light_shafts() -> void:
	var sun: DirectionalLight3D = $Sun
	var ray: Vector3 = -sun.global_transform.basis.z   # direction the light travels
	var mat: Material = _material("LightShaft")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i: int in 7:
		var mi := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(1, 1)
		quad.material = mat
		mi.mesh = quad
		# Each shaft's local Y axis points back toward the sun.
		var ground_hit := Vector3(rng.randf_range(-15.0, -8.0), 0.0, rng.randf_range(-12.0, -4.0))
		var length: float = rng.randf_range(14.0, 22.0)
		var center: Vector3 = ground_hit - ray * length * 0.5
		var y_axis: Vector3 = -ray
		var x_axis: Vector3 = y_axis.cross(Vector3.FORWARD).normalized()
		var z_axis: Vector3 = x_axis.cross(y_axis).normalized()
		var width: float = rng.randf_range(1.2, 3.2)
		mi.transform = Transform3D(Basis(x_axis * width, y_axis * length, z_axis), center)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = "LightShaft%d" % i
		add_child(mi)
		var cross_card: MeshInstance3D = mi.duplicate()
		cross_card.transform = Transform3D(Basis(z_axis * width, y_axis * length, -x_axis), center)
		cross_card.name = "LightShaft%dB" % i
		add_child(cross_card)


## Floating dust motes in the sunlight near the ring.
func _build_dust() -> void:
	var p := CPUParticles3D.new()
	p.name = "DustMotes"
	p.amount = 70
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(12, 3, 10)
	p.position = Vector3(-3, 3.0, -2)
	p.direction = Vector3(1, 0.2, 0.3)
	p.spread = 60.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.25
	p.scale_amount_min = 0.03
	p.scale_amount_max = 0.08
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 0.8, 0.55, 0.0))
	ramp.add_point(0.3, Color(1, 0.8, 0.55, 0.8))
	ramp.set_color(1, Color(1, 0.8, 0.55, 0.0))
	p.color_ramp = ramp
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	quad.material = _material("Dust")
	p.mesh = quad
	add_child(p)


func _build_post_fx() -> void:
	var layer := CanvasLayer.new()
	layer.name = "PostFX"
	layer.layer = -1   # below the HUD
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = POST_SHADER
	rect.material = mat
	layer.add_child(rect)
	add_child(layer)


## Invisible wall along the railing (physics layer 3 "arena_bounds"): fighters
## collide with it, the camera arm does not. Open at the back like the railing.
func _build_railing_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "RailingCollision"
	body.collision_layer = 4      # layer 3
	body.collision_mask = 0
	add_child(body)
	var segments: int = 40
	for i: int in segments:
		var a: float = (i + 0.5) / segments * TAU
		# Gap at the back (-Z = angle 270° in Godot's x/z plane).
		var deg: float = rad_to_deg(a)
		if absf(angle_difference(deg_to_rad(deg), deg_to_rad(270.0))) < deg_to_rad(railing_gap_degrees * 0.5):
			continue
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(TAU * railing_radius / segments + 0.1, 1.2, 0.3)
		shape.shape = box
		shape.position = Vector3(cos(a) * railing_radius, 0.6, sin(a) * railing_radius)
		shape.rotation.y = -a + PI / 2.0
		body.add_child(shape)


# ------------------------------------------------------------------ quality

func _apply_quality() -> void:
	var sun: DirectionalLight3D = $Sun
	var env: Environment = ($WorldEnvironment as WorldEnvironment).environment
	if low_quality:
		sun.shadow_enabled = false            # characters use blob shadows instead
		env.glow_enabled = false
		env.fog_density = 0.0045
		for s: String in ["SakuraLeftBack", "SakuraBackA"]:
			var n: Node3D = get_node_or_null("Props/" + s)
			if n != null:
				n.visible = false             # fewer background trees
	else:
		sun.shadow_enabled = true
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		env.glow_enabled = true


func _process(delta: float) -> void:
	_time += delta
	for mi: MeshInstance3D in _mist:
		var base: Vector3 = mi.get_meta("base")
		var ph: float = mi.get_meta("phase")
		mi.position = base + Vector3(sin(_time * 0.07 + ph) * 1.5, sin(_time * 0.11 + ph) * 0.15, cos(_time * 0.05 + ph) * 1.2)


static func _meshes_in(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for c: Node in node.get_children():
		out.append_array(_meshes_in(c))
	return out
