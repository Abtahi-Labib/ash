## petal_wind.gd
## The signature sakura petal effect (CLAUDE.md section 6).
##  - AIR: a MultiMesh of small petal quads simulated here in GDScript
##    (positions, velocities, spin in packed arrays). They fall slowly and
##    drift on a wind whose direction slowly shifts (FastNoiseLite), with a
##    cheap per-petal swirl so they never fall straight.
##  - DISTURBANCE: fighters push nearby petals away as they move; swinging
##    swords drag petals along and spawn a petal trail; running and dodging
##    kick petals up from the ground; a perfect parry bursts petals outward
##    (call `burst(point, strength)` — the "petal_wind" group does this).
##  - GROUND: thousands of flat petals on the stones in one static MultiMesh.
## Works on Compatibility / mobile: no GPU particles, alpha-scissor material.
## The whole transform buffer is written in one go each update (fast path).
class_name PetalWind
extends Node3D

const GROUP: StringName = &"petal_wind"
const FLOATS_PER: int = 16   # 12 for the transform + 4 for the colour

## Budget used on High / Medium quality.
@export var settings: PetalSettings = preload("res://data/petals/petals_high.tres")
## Budget used on Low quality (Android). Chosen automatically in _ready().
@export var settings_low: PetalSettings = preload("res://data/petals/petals_low.tres")
@export var material: Material = preload("res://assets/arena/materials/Petal.tres")
## Draw the disturbance radius around fighters (debug).
@export var debug_draw: bool = false

var _count: int = 0
var _pos := PackedVector3Array()
var _vel := PackedVector3Array()
var _axis := PackedVector3Array()
var _spin := PackedFloat32Array()
var _spin_speed := PackedFloat32Array()
var _fall := PackedFloat32Array()
var _buffer := PackedFloat32Array()
var _cursor: int = 0
var _time: float = 0.0
var _frame: int = 0
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _air: MultiMeshInstance3D
var _ground: MultiMeshInstance3D
var _debug_mesh: MeshInstance3D
## Per-fighter memory: previous blade tip and position, kick-up accumulators.
var _fighter_mem: Dictionary = {}
## How long the last simulation update took (microseconds), for the debug overlay.
var last_update_usec: int = 0


func _ready() -> void:
	add_to_group(GROUP)
	if Settings.is_low_quality() and settings_low != null:
		settings = settings_low
	_rng.seed = 1234
	_noise.frequency = 0.5
	var density: float = clampf(Settings.petal_density, 0.0, 1.0)
	_build_air(int(settings.max_airborne * density))
	_build_ground(int(settings.ground_count * maxf(density, 0.3)))
	_debug_mesh = MeshInstance3D.new()
	_debug_mesh.mesh = ImmediateMesh.new()
	add_child(_debug_mesh)


## Petals currently simulated (for the debug overlay).
func get_petal_count() -> int:
	return _count


# ------------------------------------------------------------------ building

func _petal_quad() -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(settings.petal_size, settings.petal_size * 0.85)
	q.material = material
	return q


func _petal_color() -> Color:
	var shade: float = _rng.randf_range(0.82, 1.08)
	return Color(1.0 * shade, _rng.randf_range(0.7, 0.86) * shade, _rng.randf_range(0.78, 0.9) * shade, 1.0)


func _build_air(n: int) -> void:
	_count = n
	_pos.resize(n)
	_vel.resize(n)
	_axis.resize(n)
	_spin.resize(n)
	_spin_speed.resize(n)
	_fall.resize(n)
	_buffer.resize(n * FLOATS_PER)
	var ext: Vector3 = settings.area_half_extents
	for i: int in n:
		_pos[i] = Vector3(_rng.randf_range(-ext.x, ext.x), _rng.randf_range(0.1, settings.spawn_height),
			_rng.randf_range(-ext.z, ext.z))
		_vel[i] = settings.base_wind
		_axis[i] = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized()
		_spin[i] = _rng.randf() * TAU
		_spin_speed[i] = _rng.randf_range(1.5, 5.0) * (1.0 if _rng.randf() < 0.5 else -1.0)
		_fall[i] = _rng.randf_range(settings.fall_speed_min, settings.fall_speed_max)
		var c: Color = _petal_color()
		var o: int = i * FLOATS_PER
		_buffer[o + 12] = c.r
		_buffer[o + 13] = c.g
		_buffer[o + 14] = c.b
		_buffer[o + 15] = 1.0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _petal_quad()
	mm.instance_count = n
	_air = MultiMeshInstance3D.new()
	_air.name = "AirPetals"
	_air.multimesh = mm
	_air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Petals are moved every rendered frame (in _process), so physics
	# interpolation must stay off for them (else Godot warns and may stutter).
	_air.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_air)
	if n > 0:
		_write_buffer()


## Static petals lying on the ground: denser at the ring edge and under the tree.
func _build_ground(n: int) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var q := _petal_quad()
	q.size *= 1.25
	mm.mesh = q
	mm.instance_count = n
	for i: int in n:
		var p: Vector3
		var pick: float = _rng.randf()
		if pick < 0.35:        # around the ring edge / railing
			var a: float = _rng.randf() * TAU
			var r: float = 7.4 + absf(_rng.randfn(0.0, 1.0))
			p = Vector3(cos(a) * r, 0.0, sin(a) * r)
		elif pick < 0.6:       # under the big tree (left, back)
			p = Vector3(-11.0 + _rng.randfn(0.0, 4.0), 0.0, -6.0 + _rng.randfn(0.0, 4.0))
		else:                  # everywhere else on the stones
			var a2: float = _rng.randf() * TAU
			var r2: float = sqrt(_rng.randf()) * 18.0
			p = Vector3(cos(a2) * r2, 0.0, sin(a2) * r2)
		p.y = 0.012 + _rng.randf() * 0.01
		var basis := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, -PI / 2.0 + _rng.randf_range(-0.2, 0.2))
		mm.set_instance_transform(i, Transform3D(basis, p))
		mm.set_instance_color(i, _petal_color().darkened(0.08))
	_ground = MultiMeshInstance3D.new()
	_ground.name = "GroundPetals"
	_ground.multimesh = mm
	_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # never moves
	add_child(_ground)


# ------------------------------------------------------------------ events

## Radial burst of petals from `point` (perfect parry, finisher, posture break).
func burst(point: Vector3, strength: float = 1.0) -> void:
	var n: int = int(settings.burst_count * strength * clampf(float(_count) / maxf(settings.max_airborne, 1.0), 0.25, 1.0))
	for k: int in n:
		var dir := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.3, 0.8), _rng.randf_range(-1, 1)).normalized()
		_spawn(point + dir * 0.1, dir * settings.burst_speed * _rng.randf_range(0.4, 1.0))


## Puts one petal at `p` moving at `v` (re-uses the oldest petal).
func _spawn(p: Vector3, v: Vector3) -> void:
	if _count == 0:
		return
	_cursor = (_cursor + 1) % _count
	_pos[_cursor] = p
	_vel[_cursor] = v


# ------------------------------------------------------------------ simulation

func _process(delta: float) -> void:
	if _count == 0:
		return
	_time += delta
	_frame += 1
	if _frame % settings.update_every != 0:
		return
	var dt: float = minf(delta * settings.update_every, 0.1)
	var t0: int = Time.get_ticks_usec()
	_disturb_events(dt)
	_simulate(dt)
	_write_buffer()
	last_update_usec = Time.get_ticks_usec() - t0
	if debug_draw:
		_draw_debug()


## Trails, kick-ups: per fighter, once per update.
func _disturb_events(dt: float) -> void:
	for node: Node in get_tree().get_nodes_in_group(Fighter.GROUP):
		var f: Fighter = node as Fighter
		if f == null:
			continue
		var id: int = f.get_instance_id()
		var tip: Vector3 = f.body.blade_tip.global_position if f.body.blade_tip != null else f.global_position
		var mem: Dictionary = _fighter_mem.get(id, {"tip": tip, "kick": 0.0, "trail": 0.0})
		var prev_tip: Vector3 = mem["tip"]
		# Sword trail during active frames.
		if f.combat.is_hit_window_open():
			var travel: float = prev_tip.distance_to(tip)
			mem["trail"] = float(mem["trail"]) + travel * settings.trail_per_metre
			var tip_vel: Vector3 = (tip - prev_tip) / maxf(dt, 0.001)
			while float(mem["trail"]) >= 1.0:
				mem["trail"] = float(mem["trail"]) - 1.0
				var along: Vector3 = prev_tip.lerp(tip, _rng.randf())
				_spawn(along, tip_vel * 0.2 + Vector3(_rng.randf_range(-0.4, 0.4), 0.3, _rng.randf_range(-0.4, 0.4)))
		# Kick petals up from the ground when running or dodging.
		var speed: float = f.get_move_velocity().length()
		if speed > 2.0 and f.global_position.y < 0.3:
			var mult: float = settings.dodge_kick_mult if f.state == CombatTypes.State.DODGING else 1.0
			mem["kick"] = float(mem["kick"]) + speed * dt * settings.kick_per_metre * mult
			var fwd: Vector3 = f.get_move_velocity().normalized()
			while float(mem["kick"]) >= 1.0:
				mem["kick"] = float(mem["kick"]) - 1.0
				var foot: Vector3 = f.global_position + Vector3(_rng.randf_range(-0.3, 0.3), 0.05, _rng.randf_range(-0.3, 0.3))
				_spawn(foot, -fwd * _rng.randf_range(0.3, 1.2) + Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(1.2, 2.8), _rng.randf_range(-0.6, 0.6)))
		mem["tip"] = tip
		_fighter_mem[id] = mem


func _simulate(dt: float) -> void:
	# Wind direction slowly wanders (FastNoiseLite), with soft gusts.
	var wander: float = _noise.get_noise_1d(_time * 0.04) * settings.wind_direction_wander
	var gust: float = 1.0 + _noise.get_noise_1d(_time * 0.21 + 100.0) * 0.5
	var wind: Vector3 = settings.base_wind.rotated(Vector3.UP, wander) * gust
	var turb: float = settings.turbulence
	var k_drag: float = minf(settings.drag * dt, 1.0)
	var ext: Vector3 = settings.area_half_extents
	var radius: float = settings.disturb_radius
	var r2: float = radius * radius

	# Gather fighters once (body centre, velocity, sword tip + its velocity).
	var bodies: Array = []
	for node: Node in get_tree().get_nodes_in_group(Fighter.GROUP):
		var f: Fighter = node as Fighter
		if f == null:
			continue
		var mem: Dictionary = _fighter_mem.get(f.get_instance_id(), {})
		var tip: Vector3 = f.body.blade_tip.global_position if f.body.blade_tip != null else f.global_position
		var prev: Vector3 = mem.get("tip", tip)
		bodies.append([f.global_position + Vector3.UP * 0.9, f.get_move_velocity(), tip,
			(tip - prev) / maxf(dt, 0.001), f.combat.is_hit_window_open()])

	for i: int in _count:
		var p: Vector3 = _pos[i]
		var v: Vector3 = _vel[i]
		var target := Vector3(
			wind.x + sin(p.z * 0.8 + _time * 1.3 + i * 0.37) * turb,
			-_fall[i] + sin(_time * 2.1 + i * 0.91) * turb * 0.25,
			wind.z + cos(p.x * 0.7 + _time * 1.1 + i * 0.21) * turb)
		v += (target - v) * k_drag
		for b: Array in bodies:
			var d: Vector3 = p - b[0]
			var dist2: float = d.length_squared()
			if dist2 < r2:
				var fall_off: float = 1.0 - sqrt(dist2) / radius
				var body_vel: Vector3 = b[1]
				var spd: float = body_vel.length()
				if spd > 0.6:
					v += (d.normalized() * settings.body_push * minf(spd / 4.0, 1.5) + body_vel * 0.6) * fall_off * dt
				if b[4]:
					var dt_tip: Vector3 = p - b[2]
					if dt_tip.length_squared() < r2 * 0.36:
						var tip_vel: Vector3 = b[3]
						v += tip_vel.limit_length(settings.sword_swirl) * fall_off * dt * 3.0
		p += v * dt
		if p.y < 0.03:
			# Landed: respawn high up, upwind, so the air never empties.
			p = Vector3(_rng.randf_range(-ext.x, ext.x), settings.spawn_height * _rng.randf_range(0.6, 1.0),
				_rng.randf_range(-ext.z, ext.z))
			v = wind
		elif absf(p.x) > ext.x * 1.3 or absf(p.z) > ext.z * 1.3 or p.y > ext.y * 2.0:
			p = Vector3(-signf(p.x) * ext.x * _rng.randf_range(0.6, 1.0), settings.spawn_height * _rng.randf_range(0.3, 1.0),
				_rng.randf_range(-ext.z, ext.z))
		_pos[i] = p
		_vel[i] = v
		_spin[i] += _spin_speed[i] * dt


## Writes every petal's transform into the MultiMesh buffer (one upload).
func _write_buffer() -> void:
	for i: int in _count:
		var b := Basis(_axis[i], _spin[i])
		var p: Vector3 = _pos[i]
		var o: int = i * FLOATS_PER
		_buffer[o] = b.x.x
		_buffer[o + 1] = b.y.x
		_buffer[o + 2] = b.z.x
		_buffer[o + 3] = p.x
		_buffer[o + 4] = b.x.y
		_buffer[o + 5] = b.y.y
		_buffer[o + 6] = b.z.y
		_buffer[o + 7] = p.y
		_buffer[o + 8] = b.x.z
		_buffer[o + 9] = b.y.z
		_buffer[o + 10] = b.z.z
		_buffer[o + 11] = p.z
	_air.multimesh.buffer = _buffer


func _draw_debug() -> void:
	var im: ImmediateMesh = _debug_mesh.mesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	for node: Node in get_tree().get_nodes_in_group(Fighter.GROUP):
		var c: Vector3 = (node as Node3D).global_position + Vector3.UP * 0.9
		for k: int in 32:
			var a0: float = k / 32.0 * TAU
			var a1: float = (k + 1) / 32.0 * TAU
			im.surface_add_vertex(c + Vector3(cos(a0), 0, sin(a0)) * settings.disturb_radius)
			im.surface_add_vertex(c + Vector3(cos(a1), 0, sin(a1)) * settings.disturb_radius)
	im.surface_end()
