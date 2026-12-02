## placeholder_body.gd
## Temporary samurai body made of simple shapes (capsules, boxes, cones),
## built in code so it needs no art files. Replaced by real skinned meshes
## later (docs/ASSETS_NEEDED.md). Also plays a tiny procedural "animation":
## walk bob, lean into movement, idle breathing.
##
## Parts used by combat:
##   ArmsPivot  - rotated by CombatComponent to swing the sword (set_arms_pose)
##   BladeBase / BladeTip markers - used by swept hit detection
## Feedback: hit flash + recoil, red blade glow for unparryable wind-ups,
## falls over when dead.
class_name PlaceholderBody
extends Node3D

enum Headwear { TOPKNOT, KASA, NONE }

const WEAPON_MAT_DIR: String = "res://assets/weapons/materials/"

@export var robe_color: Color = Color(0.08, 0.08, 0.09)
@export var trim_color: Color = Color(0.22, 0.2, 0.2)
@export var skin_color: Color = Color(0.86, 0.68, 0.55)
@export var hair_color: Color = Color(0.05, 0.04, 0.04)
@export var crest_color: Color = Color(0.95, 0.95, 0.92)
@export var headwear: Headwear = Headwear.TOPKNOT

## Node the sword arms hang from (chest height). Animated in Milestone 3.
var arms_pivot: Node3D
## Blade start (near the guard) and blade tip, in world space via global_position.
var blade_base: Marker3D
var blade_tip: Marker3D

var _fighter: Fighter
var _torso: Node3D        # everything above the hips; leans and bobs
var _phase: float = 0.0   # walk cycle
var _breath: float = 0.0
var _lean: Vector2 = Vector2.ZERO
var _materials: Array[StandardMaterial3D] = []   # every body material (for the hit flash)
var _blade_mat: StandardMaterial3D
var _flash: float = 0.0     # 1 = full white flash, decays to 0
var _recoil: float = 0.0    # 1 = full lean-back from a hit, decays to 0
var _fall: float = 0.0      # 0 = standing, 1 = lying on the ground
var _dodge: float = 0.0     # 1 = start of a dodge, decays to 0
var _dodge_dir_local: Vector3 = Vector3.ZERO
var _slump: float = 0.0     # posture broken: hunched over
var _arms_deg: Vector3 = Vector3.ZERO   # current arm pose when blended
var _sword: Node3D                       # holds the weapon model + blade markers
var _sheath_holder: Node3D
var _arms_rest: Vector3 = Vector3.ZERO
var _bow_left: float = 0.0  # seconds of bowing left
var _bow_total: float = 0.0


## Preset looks for the two default players (CLAUDE.md section 2).
func apply_preset(preset: StringName) -> void:
	match preset:
		&"p1_black_robe":
			robe_color = Color(0.07, 0.07, 0.08)
			trim_color = Color(0.2, 0.19, 0.19)
			crest_color = Color(0.95, 0.95, 0.92)
			headwear = Headwear.TOPKNOT
		&"p2_red_kasa":
			robe_color = Color(0.62, 0.08, 0.07)
			trim_color = Color(0.9, 0.75, 0.45)
			crest_color = Color(0.98, 0.9, 0.7)
			headwear = Headwear.KASA


func _ready() -> void:
	_fighter = get_parent() as Fighter
	_build()


func _process(delta: float) -> void:
	if _fighter == null:
		return
	var anim_speed: float = _fighter.style.placeholder_anim_speed
	var dt: float = delta * _fighter.local_time_scale * anim_speed
	var vel: Vector3 = _fighter.get_move_velocity()
	var speed: float = vel.length()
	var move_amount: float = clampf(speed / 4.0, 0.0, 1.0)

	_phase += speed * 2.4 * dt
	_breath += dt * 1.6
	var drop: float = _fighter.style.placeholder_stance_drop
	_dodge = move_toward(_dodge, 0.0, dt * 3.0)
	var broken: bool = _fighter.state == CombatTypes.State.POSTURE_BROKEN \
		or _fighter.state == CombatTypes.State.FINISHER_VICTIM
	_slump = move_toward(_slump, 1.0 if broken else 0.0, dt * 4.0)
	_torso.position.y = -drop + absf(sin(_phase)) * 0.045 * move_amount + sin(_breath) * 0.008 		- _dodge * 0.22 - _slump * 0.12

	# Lean into the movement, measured in the fighter's own space.
	var local_vel: Vector3 = _fighter.global_transform.basis.inverse() * vel
	var target_lean := Vector2(local_vel.z * 0.035, -local_vel.x * 0.035)
	_lean = _lean.lerp(target_lean, clampf(dt * 10.0, 0.0, 1.0))
	_recoil = move_toward(_recoil, 0.0, dt * 4.0)
	# Dodge: duck and lean hard into the dash direction.
	var dodge_lean := Vector2(_dodge_dir_local.z, -_dodge_dir_local.x) * _dodge * 0.45
	# Bow (round start): lean forward and back up, in real time.
	var bow: float = 0.0
	if _bow_left > 0.0:
		_bow_left = maxf(_bow_left - delta, 0.0)
		var u: float = 1.0 - _bow_left / _bow_total
		bow = sin(clampf(u * 1.25, 0.0, 1.0) * PI) * 0.75
	_torso.rotation = Vector3(_lean.x + dodge_lean.x + _recoil * 0.35 - _slump * 0.45 - bow, 0.0,
		_lean.y + dodge_lean.y)

	# Hit flash (real time, so it is visible even during hit-stop).
	if _flash > 0.0:
		_flash = move_toward(_flash, 0.0, delta * 6.0)
		for m: StandardMaterial3D in _materials:
			m.emission = Color(1, 1, 1) * _flash * 0.6

	# Fall over backwards when dead, stand back up when revived.
	var dead: bool = _fighter.state == CombatTypes.State.DEAD
	_fall = move_toward(_fall, 1.0 if dead else 0.0, delta * (2.5 if dead else 4.0))
	rotation.x = smoothstep(0.0, 1.0, _fall) * 1.45


## Rotate the sword arms (radians). Called every physics tick by CombatComponent.
func set_arms_pose(euler: Vector3) -> void:
	arms_pivot.rotation = euler
	_arms_deg = Vector3(rad_to_deg(euler.x), rad_to_deg(euler.y), rad_to_deg(euler.z))


## Smoothly move the arms toward a pose (degrees). Used for parry / block /
## posture-broken stances and returning to rest. Called every physics tick.
func blend_arms_pose(target_deg: Vector3, sharpness: float, dt: float) -> void:
	_arms_deg = _arms_deg.lerp(target_deg, 1.0 - exp(-sharpness * dt))
	arms_pivot.rotation = Vector3(deg_to_rad(_arms_deg.x), deg_to_rad(_arms_deg.y),
		deg_to_rad(_arms_deg.z))


## Bow toward the opponent for `duration` seconds (round start).
func play_bow(duration: float) -> void:
	_bow_total = maxf(duration, 0.01)
	_bow_left = _bow_total


## Duck and lean into a dodge. world_dir = dash direction.
func play_dodge(world_dir: Vector3) -> void:
	_dodge = 1.0
	_dodge_dir_local = _fighter.global_transform.basis.inverse() * world_dir


## Red glowing blade = unparryable attack coming (dodge it!).
func set_telegraph(on: bool) -> void:
	if _blade_mat == null:
		return
	_blade_mat.emission = Color(1.0, 0.08, 0.05) * 2.5 if on else Color.BLACK


## Brief white flash and lean back when hit. strength 0..1 (block = small).
func play_hit_reaction(strength: float = 1.0) -> void:
	_flash = maxf(_flash, strength)
	_recoil = maxf(_recoil, strength)


# ------------------------------------------------------------------ building

func _build() -> void:
	var robe := _mat(robe_color)
	var trim := _mat(trim_color)
	var skin := _mat(skin_color)
	var hair := _mat(hair_color)

	# Legs / lower robe (hakama) stay on the ground; the torso moves.
	var skirt := CylinderMesh.new()
	skirt.top_radius = 0.2
	skirt.bottom_radius = 0.33
	skirt.height = 0.9
	_add_mesh(self, skirt, robe, Vector3(0, 0.45, 0))

	_torso = Node3D.new()
	_torso.name = "Torso"
	add_child(_torso)

	var chest := CapsuleMesh.new()
	chest.radius = 0.2
	chest.height = 0.72
	_add_mesh(_torso, chest, robe, Vector3(0, 1.17, 0))

	var belt := CylinderMesh.new()
	belt.top_radius = 0.215
	belt.bottom_radius = 0.215
	belt.height = 0.07
	_add_mesh(_torso, belt, trim, Vector3(0, 0.94, 0))

	var shoulders := BoxMesh.new()
	shoulders.size = Vector3(0.6, 0.14, 0.26)
	_add_mesh(_torso, shoulders, trim, Vector3(0, 1.43, 0))

	# Clan crest on the chest: a diamond facing forward (-Z).
	var crest := BoxMesh.new()
	crest.size = Vector3(0.13, 0.13, 0.01)
	var crest_node := _add_mesh(_torso, crest, _mat(crest_color, true), Vector3(0, 1.24, -0.205))
	crest_node.rotation.z = PI / 4.0

	var head := SphereMesh.new()
	head.radius = 0.12
	head.height = 0.25
	_add_mesh(_torso, head, skin, Vector3(0, 1.66, 0))

	match headwear:
		Headwear.TOPKNOT:
			var cap := SphereMesh.new()
			cap.radius = 0.127
			cap.height = 0.17
			_add_mesh(_torso, cap, hair, Vector3(0, 1.71, 0.01))
			var knot := CapsuleMesh.new()
			knot.radius = 0.035
			knot.height = 0.16
			var k := _add_mesh(_torso, knot, hair, Vector3(0, 1.8, 0.04))
			k.rotation.x = deg_to_rad(70.0)
		Headwear.KASA:
			var kasa := CylinderMesh.new()
			kasa.top_radius = 0.02
			kasa.bottom_radius = 0.42
			kasa.height = 0.17
			kasa.radial_segments = 20
			_add_mesh(_torso, kasa, _mat(Color(0.78, 0.66, 0.42)), Vector3(0, 1.8, 0))

	# Sheath on the left hip (its model comes from the weapon).
	_sheath_holder = Node3D.new()
	_sheath_holder.name = "SheathHolder"
	_sheath_holder.position = Vector3(-0.24, 0.94, -0.05)
	# Point backward and a little down from the hip.
	_sheath_holder.rotation = Vector3(deg_to_rad(-20.0), deg_to_rad(188.0), 0)
	_torso.add_child(_sheath_holder)

	_build_arms_and_sword(skin, robe)
	_build_blob_shadow()


## Low quality has no real-time shadows: a soft dark disc under the feet instead.
func _build_blob_shadow() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "BlobShadow"
	var quad := QuadMesh.new()
	quad.size = Vector2(1.2, 1.2)
	quad.orientation = PlaneMesh.FACE_Y
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = load("res://assets/arena/textures/glow.png")
	m.albedo_color = Color(0.05, 0.02, 0.03, 0.55)
	quad.material = m
	mi.mesh = quad
	mi.position = Vector3(0, 0.03, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = Settings.is_low_quality()
	add_child(mi)


func _build_arms_and_sword(skin: StandardMaterial3D, sleeve: StandardMaterial3D) -> void:
	arms_pivot = Node3D.new()
	arms_pivot.name = "ArmsPivot"
	arms_pivot.position = Vector3(0, 1.4, 0)
	_torso.add_child(arms_pivot)

	# Positions below are relative to the pivot (chest).
	var hands := Vector3(0.07, -0.34, -0.5)     # both hands on the hilt, guard stance
	_limb(arms_pivot, Vector3(0.27, 0.02, 0), hands, 0.065, sleeve)
	_limb(arms_pivot, Vector3(-0.27, 0.02, 0), hands + Vector3(-0.02, 0.0, 0.08), 0.065, sleeve)
	var fist := SphereMesh.new()
	fist.radius = 0.055
	fist.height = 0.11
	_add_mesh(arms_pivot, fist, skin, hands)

	# Weapon: grip at the hands, blade pointing forward (-Z). The model and the
	# hit markers come from the fighter's WeaponData (see set_weapon()).
	_sword = Node3D.new()
	_sword.name = "Sword"
	_sword.position = hands
	arms_pivot.add_child(_sword)
	blade_base = Marker3D.new()
	blade_base.name = "BladeBase"
	_sword.add_child(blade_base)
	blade_tip = Marker3D.new()
	blade_tip.name = "BladeTip"
	_sword.add_child(blade_tip)
	_arms_rest = arms_pivot.position
	set_weapon(_fighter.weapon if _fighter != null else null)


## Shows `weapon`'s model in the hands (and its sheath at the hip) and moves the
## blade markers used by hit detection. Safe to call at any time.
func set_weapon(weapon: WeaponData) -> void:
	# Take old parts out of the scene NOW (not just at the end of the frame):
	# their materials are about to be released.
	for c: Node in _sword.get_children():
		if c != blade_base and c != blade_tip:
			MaterialSwap.clear(c)
			_sword.remove_child(c)
			c.queue_free()
	for c: Node in _sheath_holder.get_children():
		MaterialSwap.clear(c)
		_sheath_holder.remove_child(c)
		c.queue_free()
	var start: float = 0.1
	var end: float = 0.97
	var pitch: float = 28.0
	# Per-fighter copy of the steel, so the red "unparryable" glow is ours alone.
	_blade_mat = (load(WEAPON_MAT_DIR + "M_Steel.tres") as StandardMaterial3D).duplicate()
	_blade_mat.emission_enabled = true
	_blade_mat.emission = Color.BLACK
	if weapon != null:
		start = weapon.blade_start
		end = weapon.blade_end
		pitch = weapon.guard_pitch_deg
	if weapon != null and weapon.model != null:
		var model: Node3D = weapon.model.instantiate()
		model.name = "Model"
		_sword.add_child(model)
		MaterialSwap.apply(model, WEAPON_MAT_DIR, {"M_Steel": _blade_mat})
		if weapon.sheath_model != null:
			var sheath: Node3D = weapon.sheath_model.instantiate()
			sheath.name = "Sheath"
			_sheath_holder.add_child(sheath)
			MaterialSwap.apply(sheath, WEAPON_MAT_DIR)
	else:
		# No model: a simple box blade (placeholder of the placeholder).
		var blade := BoxMesh.new()
		blade.size = Vector3(0.012, 0.035, end - start)
		_add_mesh(_sword, blade, _blade_mat, Vector3(0, 0, -(start + end) * 0.5))
	_sword.rotation.x = deg_to_rad(pitch)   # tip raised in the guard stance
	blade_base.position = Vector3(0, 0, -start)
	blade_tip.position = Vector3(0, 0, -end)


## Pushes the arms forward (metres) for thrusting attacks; 0 = normal.
func set_arms_thrust(amount: float) -> void:
	arms_pivot.position = _arms_rest + Vector3(0, 0, -amount)


## A capsule stretched between two points (used for arms).
func _limb(parent: Node3D, from: Vector3, to: Vector3, radius: float, mat: Material) -> void:
	var length: float = from.distance_to(to)
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = length + radius * 2.0
	var node := _add_mesh(parent, mesh, mat, (from + to) * 0.5)
	# Point the capsule's Y axis from `from` to `to`.
	var y: Vector3 = (to - from).normalized()
	var x: Vector3 = y.cross(Vector3.FORWARD).normalized()
	if x.length_squared() < 0.001:
		x = Vector3.RIGHT
	var z: Vector3 = x.cross(y).normalized()
	node.basis = Basis(x, y, z)


func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _mat(color: Color, unshaded: bool = false, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85 if metallic == 0.0 else 0.3
	m.metallic = metallic
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	else:
		m.emission_enabled = true     # used for the hit flash / telegraph glow
		m.emission = Color.BLACK
		_materials.append(m)
	return m
