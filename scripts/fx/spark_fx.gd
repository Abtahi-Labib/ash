## spark_fx.gd
## One-shot sword-contact effects, built from cheap parts that work on the
## GL Compatibility renderer and on phones:
##   PARRY - bright gold-white spark burst + expanding ring flash + light flash
##   BLOCK - smaller orange spark burst
##   HIT   - small dark-red burst with a white slash spark
## Effects run in REAL time (not the fighters' slow-mo), so sparks fly fast
## while the duelists hang in slow motion. Each effect frees itself.
class_name SparkFx
extends Node3D

enum Kind { PARRY, BLOCK, HIT }

## Add a short OmniLight3D flash (High quality only; off on Low/mobile).
static var use_light_flash: bool = true

var _ring_pivot: Node3D       # faces the camera; the torus inside lies in its XY plane
var _ring_mat: StandardMaterial3D
var _light: OmniLight3D
var _age: float = 0.0
var _life: float = 0.9


## Spawns an effect at a world position. `parent` must be inside the tree.
static func spawn(parent: Node, world_pos: Vector3, kind: Kind) -> SparkFx:
	var fx := SparkFx.new()
	fx.name = "SparkFx"
	parent.add_child(fx)
	fx.global_position = world_pos
	fx._build(kind)
	return fx


func _build(kind: Kind) -> void:
	match kind:
		Kind.PARRY:
			_add_sparks(70, Color(1.0, 0.92, 0.65), Color(1.0, 0.55, 0.15), 4.0, 11.0, 0.4)
			_add_sparks(20, Color(1, 1, 1), Color(1.0, 0.8, 0.5), 2.0, 5.0, 0.25)
			_add_ring(Color(1.0, 0.9, 0.7))
			if use_light_flash:
				_add_light(Color(1.0, 0.8, 0.5), 5.0)
		Kind.BLOCK:
			_add_sparks(22, Color(1.0, 0.75, 0.4), Color(0.9, 0.35, 0.1), 2.5, 6.0, 0.3)
		Kind.HIT:
			_add_sparks(16, Color(0.75, 0.05, 0.05), Color(0.3, 0.0, 0.0), 1.5, 4.5, 0.35)
			_add_sparks(6, Color(1, 1, 1), Color(1, 0.8, 0.8), 3.0, 6.0, 0.15)


func _process(delta: float) -> void:
	_age += delta
	if _ring_pivot != null:
		var u: float = clampf(_age / 0.22, 0.0, 1.0)
		var s: float = lerpf(0.1, 1.1, 1.0 - (1.0 - u) * (1.0 - u))
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null and not cam.global_position.is_equal_approx(_ring_pivot.global_position):
			_ring_pivot.look_at(cam.global_position, Vector3.UP, true)
		_ring_pivot.scale = Vector3(s, s, s)
		_ring_mat.albedo_color.a = 1.0 - u
	if _light != null:
		_light.light_energy = maxf(_light.light_energy - delta * 40.0, 0.0)
	if _age >= _life:
		queue_free()


func _add_sparks(amount: int, start: Color, end: Color, speed_min: float, speed_max: float,
		lifetime: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = amount
	p.lifetime = lifetime
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed_min
	p.initial_velocity_max = speed_max
	p.gravity = Vector3(0, -12, 0)
	p.damping_min = 2.0
	p.damping_max = 4.0
	p.particle_flag_align_y = true          # stretch along the flight direction
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	var ramp := Gradient.new()
	ramp.set_color(0, start)
	ramp.set_color(1, Color(end.r, end.g, end.b, 0.0))
	p.color_ramp = ramp
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.012, 0.09, 0.012)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mesh.material = mat
	p.mesh = mesh
	add_child(p)
	p.emitting = true
	_life = maxf(_life, lifetime + 0.1)


func _add_ring(color: Color) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.42
	torus.outer_radius = 0.48
	torus.rings = 32
	torus.ring_segments = 4
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ring_mat.albedo_color = color
	_ring_mat.no_depth_test = true
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.material_override = _ring_mat
	# The torus lies flat in XZ; stand it up in XY, then the pivot turns its
	# +Z toward the camera every frame.
	_ring_pivot = Node3D.new()
	add_child(_ring_pivot)
	_ring_pivot.add_child(ring)
	ring.rotation.x = PI / 2.0


func _add_light(color: Color, energy: float) -> void:
	_light = OmniLight3D.new()
	_light.light_color = color
	_light.light_energy = energy
	_light.omni_range = 4.0
	_light.shadow_enabled = false
	add_child(_light)
