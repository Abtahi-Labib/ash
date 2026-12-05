## bake_tree_impostors.gd
## Takes "photos" of the stylized sakura trees (assets/arena/models/
## sakura_tree_*.glb) on a transparent background and packs them into
## assets/arena/textures/far_trees.png: 3 columns x 2 rows of 512 px
## (3 trees, each from 2 sides). The distant tree line of the arena shows
## these pictures on flat cards — far away they look like the real 3D trees
## but cost almost nothing (arena_sakura.gd, far_trees.gdshader).
## Needs a real renderer (not --headless):
##   godot --path . -s tools/bake_tree_impostors.gd
extends SceneTree

const MODELS: Array[String] = ["res://assets/arena/models/sakura_tree_small_a.glb",
	"res://assets/arena/models/sakura_tree_small_b.glb", "res://assets/arena/models/sakura_tree_big.glb"]
const CELL: int = 512
const OUT: String = "res://assets/arena/textures/far_trees.png"
const MAT_DIR: String = "res://assets/arena/materials/"

var _vp: SubViewport
var _cam: Camera3D
var _holder: Node3D
var _shots: Array = []   # [model index, yaw]
var _step: int = 0
var _wait: int = 0
var _atlas: Image


func _initialize() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(CELL, CELL)
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.86, 0.88)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.88, 0.8)
	sun.light_energy = 1.1
	sun.rotation_degrees = Vector3(-35, 30, 0)
	_vp.add_child(sun)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_vp.add_child(_cam)
	_holder = Node3D.new()
	_vp.add_child(_holder)
	_atlas = Image.create(CELL * 3, CELL * 2, false, Image.FORMAT_RGBA8)
	for m: int in MODELS.size():
		for yaw: float in [0.0, 2.2]:
			_shots.append([m, yaw])


func _process(_d: float) -> bool:
	if _step >= _shots.size():
		_atlas.save_png(OUT)
		print("BAKED ", OUT, " ", _atlas.get_size())
		return true
	if _wait == 0:
		_place(_shots[_step][0], _shots[_step][1])
	_wait += 1
	if _wait < 8:   # let the renderer catch up (shaders, materials)
		return false
	var img: Image = _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var cell := Vector2i(_shots[_step][0], 0 if _shots[_step][1] == 0.0 else 1)
	_atlas.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), cell * CELL)
	_step += 1
	_wait = 0
	return false


func _place(model: int, yaw: float) -> void:
	for c: Node in _holder.get_children():
		c.queue_free()
	var tree: Node3D = (load(MODELS[model]) as PackedScene).instantiate()
	tree.rotation.y = yaw
	_holder.add_child(tree)
	_swap_materials(tree)
	var box := AABB()
	var first: bool = true
	for mi: MeshInstance3D in tree.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var size: float = maxf(box.size.y, maxf(box.size.x, box.size.z)) * 1.04
	_cam.size = size
	var centre: Vector3 = box.get_center()
	# The tree stands on the bottom edge of the picture (base at y = 0).
	_cam.position = Vector3(centre.x, size * 0.5 - 0.02 * size, centre.z + 40.0)
	_cam.look_at(Vector3(centre.x, size * 0.5 - 0.02 * size, centre.z), Vector3.UP)


func _swap_materials(node: Node) -> void:
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for s: int in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(s)
			if src == null:
				continue
			var path: String = MAT_DIR + src.resource_name + ".tres"
			if ResourceLoader.exists(path):
				mi.set_surface_override_material(s, load(path))
