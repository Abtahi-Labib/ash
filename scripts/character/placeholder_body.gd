## placeholder_body.gd
## A fighter's visible body. By default it shows the skinned samurai made in
## Blender (SamuraiModel: skeleton, clothes, animation clips, arm IK, cloth
## sway). With `use_skinned_model = false` it falls back to the original
## shape-built placeholder (capsules, boxes, cones) with a tiny procedural
## "animation" (walk bob, lean, breathing). Either way it is dressed from a
## FighterProfile (body type, hair, robe + colour, hat / mask, clan crest,
## weapon colours).
##
## Parts used by combat (built once, never rebuilt — the combat code keeps
## references to them):
##   ArmsPivot  - rotated by CombatComponent to swing the sword (set_arms_pose)
##   BladeBase / BladeTip markers - used by swept hit detection
## Cosmetic parts live under "Look" nodes and are rebuilt by apply_loadout().
## Feedback: hit flash + recoil, red blade glow for unparryable wind-ups,
## falls over when dead.
class_name PlaceholderBody
extends Node3D

const WEAPON_MAT_DIR: String = "res://assets/weapons/materials/"
const CATALOG_PATH: String = "res://data/cosmetics/cosmetic_catalog.tres"
const ROBE_SHADER: Shader = preload("res://assets/characters/robe_pattern.gdshader")

@export var skin_color: Color = Color(0.86, 0.68, 0.55)
@export var hair_color: Color = Color(0.05, 0.04, 0.04)
## Use the Blender samurai (true) or the old shape placeholder (false).
@export var use_skinned_model: bool = true

## Node the sword arms hang from (chest height).
var arms_pivot: Node3D
## Blade start (near the guard) and blade tip, in world space via global_position.
var blade_base: Marker3D
var blade_tip: Marker3D
## The look currently worn.
var loadout: FighterProfile = FighterProfile.default_p1()

var _fighter: Fighter
var _torso: Node3D          # everything above the hips; leans and bobs
var _look_lower: Node3D     # cosmetic parts below the hips (robe skirt)
var _look_upper: Node3D     # cosmetic parts on the torso (chest, head, hair, hat, crest)
var _robe_mat: StandardMaterial3D     # shared by robe pieces AND sleeves
var _pattern_mat: ShaderMaterial = null   # red patterned robe
var _phase: float = 0.0     # walk cycle
var _breath: float = 0.0
var _lean: Vector2 = Vector2.ZERO
var _materials: Array[StandardMaterial3D] = []   # body materials (for the hit flash)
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
var _weapon: WeaponData = null
## The skinned samurai (null when use_skinned_model is off).
var model: SamuraiModel = null
var _limbs: Node3D   # placeholder arms + fist (hidden when the skinned model is used)
var _stride: float = 0.0   # metres walked since the last footstep sound


## Old preset names (still used by tests and the training scene).
func apply_preset(preset: StringName) -> void:
	loadout = FighterProfile.default_p2() if preset == &"p2_red_kasa" else FighterProfile.default_p1()
	if is_inside_tree() and _torso != null:
		apply_loadout(loadout)


func _ready() -> void:
	_fighter = get_parent() as Fighter
	_build()


func _process(delta: float) -> void:
	if _fighter == null:
		return
	var anim_speed: float = _fighter.style.placeholder_anim_speed
	var dt: float = delta * _fighter.local_time_scale * anim_speed
	_footsteps(dt)
	if model != null:
		_process_model(delta, dt)
		return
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
	_torso.position.y = -drop + absf(sin(_phase)) * 0.045 * move_amount + sin(_breath) * 0.008 \
		- _dodge * 0.22 - _slump * 0.12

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
			if is_instance_valid(m):
				m.emission = Color(1, 1, 1) * _flash * 0.6
		if _pattern_mat != null:
			_pattern_mat.set_shader_parameter("flash", _flash)

	# Fall over backwards when dead, stand back up when revived.
	var dead: bool = _fighter.state == CombatTypes.State.DEAD
	_fall = move_toward(_fall, 1.0 if dead else 0.0, delta * (2.5 if dead else 4.0))
	rotation.x = smoothstep(0.0, 1.0, _fall) * 1.45


## A footstep sound every stride while moving on the ground (longer strides
## when running).
func _footsteps(dt: float) -> void:
	var v: Vector3 = _fighter.get_move_velocity()
	var speed: float = Vector2(v.x, v.z).length()
	if speed < 0.4 or not _fighter.is_on_floor() or _fighter.state == CombatTypes.State.DEAD:
		_stride = 0.0
		return
	_stride += speed * dt
	if _stride >= step_length(speed):
		_stride = 0.0
		AudioDirector.play(AudioCue.Sfx.FOOTSTEP_STONE, _fighter.global_position)


## Metres between footsteps at a ground speed (pure, unit tested).
static func step_length(speed: float) -> float:
	return clampf(0.55 + speed * 0.12, 0.6, 1.3)


## Skinned samurai: the clips do the walking, bowing, kneeling and falling;
## here only the small extras (lean into movement, recoil, dodge lean, flash).
func _process_model(delta: float, dt: float) -> void:
	var local_vel: Vector3 = _fighter.global_transform.basis.inverse() * _fighter.get_move_velocity()
	var target_lean := Vector2(local_vel.z * 0.03, -local_vel.x * 0.03)
	_lean = _lean.lerp(target_lean, clampf(dt * 10.0, 0.0, 1.0))
	_recoil = move_toward(_recoil, 0.0, dt * 4.0)
	_dodge = move_toward(_dodge, 0.0, dt * 3.0)
	var dodge_lean := Vector2(_dodge_dir_local.z, -_dodge_dir_local.x) * _dodge * 0.3
	model.torso_follow.extra_lean = Vector3(_lean.x + dodge_lean.x + _recoil * 0.25, 0.0, _lean.y + dodge_lean.y)
	model.tick(dt, local_vel, _fighter.state, _fighter.combat.is_busy())
	if _flash > 0.0:
		_flash = move_toward(_flash, 0.0, delta * 6.0)
		model.flash = _flash


# ------------------------------------------------------------------ combat-facing API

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


## Pushes the arms forward (metres) for thrusting attacks; 0 = normal.
func set_arms_thrust(amount: float) -> void:
	arms_pivot.position = _arms_rest + Vector3(0, 0, -amount)


## Bow toward the opponent for `duration` seconds (round start).
func play_bow(duration: float) -> void:
	_bow_total = maxf(duration, 0.01)
	_bow_left = _bow_total
	if model != null:
		model.play_bow(duration)


## The whole body moves with each attack (skinned model only).
func _on_attack_started(attack: AttackData) -> void:
	if model != null:
		model.play_attack(attack, _fighter.combat.time_until_active())


## Winner's pose at the end of a match (skinned model only).
func play_victory() -> void:
	if model != null:
		model.play_victory(true)


## New round: stand up, no leftover bow / victory / fall.
func reset_pose() -> void:
	_fall = 0.0
	_bow_left = 0.0
	rotation.x = 0.0
	if model != null:
		model.reset_pose()


## Duck and lean into a dodge. world_dir = dash direction.
func play_dodge(world_dir: Vector3) -> void:
	_dodge = 1.0
	_dodge_dir_local = _fighter.global_transform.basis.inverse() * world_dir
	if model != null:
		model.play_dodge(_dodge_dir_local)


## Red glowing blade = unparryable attack coming (dodge it!).
func set_telegraph(on: bool) -> void:
	if _blade_mat == null:
		return
	_blade_mat.emission = Color(1.0, 0.08, 0.05) * 2.5 if on else Color.BLACK


## Brief white flash and lean back when hit. strength 0..1 (block = small).
func play_hit_reaction(strength: float = 1.0, heavy: bool = false) -> void:
	_flash = maxf(_flash, strength)
	_recoil = maxf(_recoil, strength)
	if model != null and strength >= 0.6:
		model.play_hit(heavy)


# ------------------------------------------------------------------ building (once)

func _build() -> void:
	_robe_mat = _mat(loadout.robe_color)
	var skin := _mat(skin_color)

	_look_lower = Node3D.new()
	_look_lower.name = "LookLower"
	add_child(_look_lower)
	_torso = Node3D.new()
	_torso.name = "Torso"
	add_child(_torso)
	_look_upper = Node3D.new()
	_look_upper.name = "LookUpper"
	_torso.add_child(_look_upper)

	# Sheath on the left hip (its model comes from the weapon).
	_sheath_holder = Node3D.new()
	_sheath_holder.name = "SheathHolder"
	_sheath_holder.position = Vector3(-0.24, 0.94, -0.05)
	_sheath_holder.rotation = Vector3(deg_to_rad(-20.0), deg_to_rad(188.0), 0)
	_torso.add_child(_sheath_holder)

	_build_arms_and_sword(skin, _robe_mat)
	if use_skinned_model:
		_limbs.visible = false
		model = SamuraiModel.new()
		model.name = "Model"
		add_child(model)
		model.setup(_torso, arms_pivot, _sword, skin_color)
		if _fighter != null:
			(_fighter.get_node("Combat") as CombatComponent).attack_started.connect(_on_attack_started)
	_build_blob_shadow()
	apply_loadout(loadout)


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
	_limbs = Node3D.new()
	_limbs.name = "Limbs"
	arms_pivot.add_child(_limbs)
	_limb(_limbs, Vector3(0.27, 0.02, 0), hands, 0.065, sleeve)
	_limb(_limbs, Vector3(-0.27, 0.02, 0), hands + Vector3(-0.02, 0.0, 0.08), 0.065, sleeve)
	var fist := SphereMesh.new()
	fist.radius = 0.055
	fist.height = 0.11
	_add_mesh(_limbs, fist, skin, hands)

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


# ------------------------------------------------------------------ the look (rebuildable)

## Dresses the body from a profile. Safe to call any time (customise screen,
## LAN loadout sync). Arms, sword and hit markers are kept.
func apply_loadout(p: FighterProfile) -> void:
	loadout = p
	for holder: Node3D in [_look_lower, _look_upper]:
		for c: Node in holder.get_children():
			MaterialSwap.clear(c)
			holder.remove_child(c)
			c.queue_free()
	_materials = _materials.filter(func(m: StandardMaterial3D) -> bool: return m == _robe_mat)
	_robe_mat.albedo_color = p.robe_color
	_pattern_mat = null
	if model != null:
		var crest_part: CosmeticPart = _catalog().find(CosmeticPart.Slot.CREST, p.crest)
		model.dress(p, crest_part.texture if crest_part != null else null, ROBE_SHADER)
		if _weapon != null:
			set_weapon(_weapon)
		return

	var b: bool = p.body == &"body_b"     # feminine build: narrower, slightly smaller
	var skin := _mat(skin_color)
	var hair := _mat(hair_color)
	var robe_mat: Material = _robe_mat
	var trim_color: Color = p.robe_color.lightened(0.18)
	match p.robe:
		&"robe_red_patterned":
			_pattern_mat = ShaderMaterial.new()
			_pattern_mat.shader = ROBE_SHADER
			_pattern_mat.set_shader_parameter("base_color", p.robe_color)
			robe_mat = _pattern_mat
			trim_color = Color(0.9, 0.72, 0.4)
		&"robe_travel":
			trim_color = Color(0.85, 0.82, 0.74)
	var trim := _mat(trim_color)

	# Lower robe (hakama / skirt).
	var skirt := CylinderMesh.new()
	skirt.top_radius = 0.18 if b else 0.2
	skirt.bottom_radius = 0.29 if b else 0.33
	skirt.height = 0.9
	_add_mesh(_look_lower, skirt, robe_mat, Vector3(0, 0.45, 0))
	if p.robe == &"robe_black_torn":
		_torn_hem(skirt.bottom_radius)

	# Chest, belt, shoulders.
	var chest := CapsuleMesh.new()
	chest.radius = 0.18 if b else 0.2
	chest.height = 0.7 if b else 0.72
	_add_mesh(_look_upper, chest, robe_mat, Vector3(0, 1.17, 0))
	var belt := CylinderMesh.new()
	belt.top_radius = (0.19 if b else 0.215)
	belt.bottom_radius = belt.top_radius
	belt.height = 0.07 if not b else 0.1
	_add_mesh(_look_upper, belt, trim, Vector3(0, 0.94, 0))
	var shoulders := BoxMesh.new()
	shoulders.size = Vector3(0.5 if b else 0.6, 0.12 if b else 0.14, 0.24 if b else 0.26)
	_add_mesh(_look_upper, shoulders, trim if p.robe != &"robe_black_torn" else _robe_mat, Vector3(0, 1.43, 0))

	# Clan crest on the chest, facing forward (-Z).
	var crest_part: CosmeticPart = _catalog().find(CosmeticPart.Slot.CREST, p.crest)
	if crest_part != null and crest_part.texture != null:
		var crest_mat := StandardMaterial3D.new()
		crest_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		crest_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		crest_mat.albedo_texture = crest_part.texture
		crest_mat.albedo_color = p.crest_color
		var quad := QuadMesh.new()
		quad.size = Vector2(0.17, 0.17)
		var cq := _add_mesh(_look_upper, quad, crest_mat, Vector3(0, 1.25, -(chest.radius + 0.008)))
		cq.rotation.y = PI     # QuadMesh faces +Z; turn it to face forward

	# Head and hair.
	var head_r: float = 0.115 if b else 0.12
	var head := SphereMesh.new()
	head.radius = head_r
	head.height = head_r * 2.08
	_add_mesh(_look_upper, head, skin, Vector3(0, 1.66, 0))
	_build_hair(p.hair, hair, head_r, b)
	_build_headwear(p.headwear)

	# Weapon colours follow the profile.
	if _weapon != null:
		set_weapon(_weapon)


func _build_hair(id: StringName, hair: StandardMaterial3D, head_r: float, b: bool) -> void:
	if id == &"shaved":
		return
	var cap := SphereMesh.new()
	cap.radius = head_r + 0.007
	cap.height = 0.17 if id != &"short_crop" else 0.15
	_add_mesh(_look_upper, cap, hair, Vector3(0, 1.71, 0.01))
	match id:
		&"topknot":
			var knot := CapsuleMesh.new()
			knot.radius = 0.035
			knot.height = 0.16
			var k := _add_mesh(_look_upper, knot, hair, Vector3(0, 1.8, 0.04))
			k.rotation.x = deg_to_rad(70.0)
		&"long_tail":
			var tail := CapsuleMesh.new()
			tail.radius = 0.045
			tail.height = 0.62 if b else 0.5
			var t := _add_mesh(_look_upper, tail, hair, Vector3(0, 1.5, 0.15))
			t.rotation.x = deg_to_rad(-12.0)
		&"high_bun":
			var bun := SphereMesh.new()
			bun.radius = 0.06
			bun.height = 0.12
			_add_mesh(_look_upper, bun, hair, Vector3(0, 1.83, 0.02))


func _build_headwear(id: StringName) -> void:
	match id:
		&"kasa":
			var kasa := CylinderMesh.new()
			kasa.top_radius = 0.02
			kasa.bottom_radius = 0.42
			kasa.height = 0.17
			kasa.radial_segments = 20
			_add_mesh(_look_upper, kasa, _mat(Color(0.78, 0.66, 0.42)), Vector3(0, 1.82, 0))
		&"mask":
			# Oni mask: red face plate, dark eye slits, two small horns.
			var plate := BoxMesh.new()
			plate.size = Vector3(0.2, 0.2, 0.05)
			_add_mesh(_look_upper, plate, _mat(Color(0.6, 0.06, 0.05)), Vector3(0, 1.65, -0.11))
			var eye := BoxMesh.new()
			eye.size = Vector3(0.05, 0.02, 0.01)
			var black := _mat(Color(0.02, 0.01, 0.01))
			_add_mesh(_look_upper, eye, black, Vector3(-0.045, 1.69, -0.14))
			_add_mesh(_look_upper, eye, black, Vector3(0.045, 1.69, -0.14))
			var fang := BoxMesh.new()
			fang.size = Vector3(0.12, 0.015, 0.01)
			_add_mesh(_look_upper, fang, _mat(Color(0.95, 0.9, 0.8)), Vector3(0, 1.6, -0.14))
			for sx: float in [-1.0, 1.0]:
				var horn := CylinderMesh.new()
				horn.top_radius = 0.0
				horn.bottom_radius = 0.025
				horn.height = 0.09
				var h := _add_mesh(_look_upper, horn, _mat(Color(0.85, 0.78, 0.6)), Vector3(sx * 0.07, 1.79, -0.06))
				h.rotation.z = -sx * 0.35


## Ragged strips hanging below the hem of the black torn robe.
func _torn_hem(radius: float) -> void:
	var dark: StandardMaterial3D = _mat(loadout.robe_color.darkened(0.25))
	var n: int = 14
	for i: int in n:
		var a: float = i / float(n) * TAU + sin(i * 7.3) * 0.15
		var strip := BoxMesh.new()
		var len: float = 0.12 + absf(sin(i * 3.7)) * 0.16
		strip.size = Vector3(0.09, len, 0.012)
		var m := _add_mesh(_look_lower, strip, dark, Vector3(cos(a) * radius * 0.96, 0.02 + len * 0.1, sin(a) * radius * 0.96))
		m.rotation = Vector3(0.0, -a + PI / 2.0, sin(i * 1.9) * 0.25)


# ------------------------------------------------------------------ weapon

## Shows `weapon`'s model in the hands (and its sheath at the hip) and moves the
## blade markers used by hit detection. Handle / sheath colours come from the
## loadout. Safe to call at any time.
func set_weapon(weapon: WeaponData) -> void:
	_weapon = weapon
	# Take old parts out of the scene NOW (not just at the end of the frame):
	# their materials are about to be released.
	for c: Node in _sword.get_children():
		if not c is Marker3D:   # keep the blade markers and the IK wrist targets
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
	# Per-fighter copies: the red "unparryable" glow and the custom colours are ours alone.
	_blade_mat = (load(WEAPON_MAT_DIR + "M_Steel.tres") as StandardMaterial3D).duplicate()
	_blade_mat.emission_enabled = true
	_blade_mat.emission = Color.BLACK
	var handle: StandardMaterial3D = (load(WEAPON_MAT_DIR + "M_Handle.tres") as StandardMaterial3D).duplicate()
	handle.albedo_color = loadout.handle_color
	var saya: StandardMaterial3D = (load(WEAPON_MAT_DIR + "M_Saya.tres") as StandardMaterial3D).duplicate()
	saya.albedo_color = loadout.sheath_color
	var overrides: Dictionary = {"M_Steel": _blade_mat, "M_Handle": handle, "M_Saya": saya}
	if weapon != null:
		start = weapon.blade_start
		end = weapon.blade_end
		pitch = weapon.guard_pitch_deg
	if weapon != null and weapon.model != null:
		var model: Node3D = weapon.model.instantiate()
		model.name = "Model"
		_sword.add_child(model)
		MaterialSwap.apply(model, WEAPON_MAT_DIR, overrides)
		if weapon.sheath_model != null:
			var sheath: Node3D = weapon.sheath_model.instantiate()
			sheath.name = "Sheath"
			_sheath_holder.add_child(sheath)
			MaterialSwap.apply(sheath, WEAPON_MAT_DIR, overrides)
	else:
		# No model: a simple box blade (placeholder of the placeholder).
		var blade := BoxMesh.new()
		blade.size = Vector3(0.012, 0.035, end - start)
		var mi := MeshInstance3D.new()
		mi.mesh = blade
		mi.material_override = _blade_mat
		mi.position = Vector3(0, 0, -(start + end) * 0.5)
		_sword.add_child(mi)
	_sword.rotation.x = deg_to_rad(pitch)   # tip raised in the guard stance
	blade_base.position = Vector3(0, 0, -start)
	blade_tip.position = Vector3(0, 0, -end)


# ------------------------------------------------------------------ helpers

static var _catalog_cache: CosmeticCatalog = null


static func _catalog() -> CosmeticCatalog:
	if _catalog_cache == null:
		_catalog_cache = load(CATALOG_PATH)
	return _catalog_cache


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
		m.emission_enabled = true     # used for the hit flash
		m.emission = Color.BLACK
		_materials.append(m)
	return m
