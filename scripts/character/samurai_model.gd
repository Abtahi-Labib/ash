## samurai_model.gd
## The real (skinned) samurai made in Blender (tools/blender/build_character.py
## → assets/characters/samurai.glb), used by PlaceholderBody instead of the old
## shape-built look. It:
##  - shows the right parts for a FighterProfile (body A/B, robe, hair, kasa /
##    oni mask) and colours them (robe colour, red kimono pattern, crest)
##  - plays the animation clips through an AnimationTree:
##      footwork / run blend space (play speed matched to the real speed),
##      states: kneeling (posture broken), death, bow, victory,
##      one-shots: hit, dodge
##    advanced manually with the fighter's own time scale (hit-stop, slow-mo)
##  - keeps both hands on the sword with two-bone IK (the sword itself is still
##    swung by the combat code exactly as before)
##  - lets sleeves, coat panels and the ponytail swing (spring bones).
class_name SamuraiModel
extends Node3D

const SCENE: PackedScene = preload("res://assets/characters/samurai.glb")
const LOOPING: Array[StringName] = [&"idle", &"walk_f", &"walk_b", &"walk_l", &"walk_r", &"run",
	&"broken", &"victory"]
## Ground speed of the clips at play speed 1 (printed by the Blender build:
## walk_f / run come from Quaternius' Walk_Loop / Jog_Fwd_Loop, measured on
## their root-motion version; the side steps are code-made).
const WALK_SPEED: float = 0.96
const SIDE_SPEED: float = 1.0
const RUN_SPEED: float = 5.52
const STATES: Array[String] = ["loco", "broken", "death", "bow", "victory"]
## Body clips for attacks; the strike lands at STRIKE_AT of each clip
## (tools/blender/anim_clips.py), so the clip is sped up / slowed down to
## put that moment exactly where the blade becomes dangerous.
const ATTACK_CLIPS: Array[String] = ["atk_light", "atk_heavy", "atk_thrust", "atk_spin", "atk_dash"]
const DODGE_CLIPS: Array[String] = ["dodge_f", "dodge_b", "dodge_l", "dodge_r"]
const STRIKE_AT: float = 0.42
## Robes drawn with the kimono pattern shader, and the colour of their pattern.
const PATTERNED: Dictionary = {
	&"robe_red_patterned": Color(0.9, 0.65, 0.3),
	&"robe_wanderer_fur": Color(0.36, 0.22, 0.07),
}
## Where the crests sit (skeleton space: x right, -z front): [chest, back].
## Outfits with thicker layers (vest, fur mantle, cape) move them.
const CREST_SPOTS: Dictionary = {
	&"default": [Vector3(-0.085, 1.375, -0.142), Vector3(0.0, 1.29, 0.14)],
	&"robe_ronin_armor": [Vector3(-0.1, 1.37, -0.156), Vector3(-0.05, 1.3, 0.166)],
	&"robe_wanderer_fur": [Vector3(-0.085, 1.29, -0.135), Vector3(0.045, 1.235, 0.142)],
}

var skeleton: Skeleton3D
var tree: AnimationTree
var torso_follow: TorsoFollowModifier
var ik: TwoBoneIK3D
var springs: SpringBoneSimulator3D
## Hit flash amount 0..1 (set every frame by the body).
var flash: float = 0.0:
	set(v):
		flash = v
		_apply_flash()

var _meshes: Dictionary = {}           # mesh name -> MeshInstance3D
var _skin_mat: StandardMaterial3D
var _robe_mat: StandardMaterial3D
var _trim_mat: StandardMaterial3D
var _pattern_mat: ShaderMaterial
var _crests: Array[MeshInstance3D] = []
var _chest_rest: Transform3D = Transform3D.IDENTITY
var _state: String = "loco"
var _bow_left: float = 0.0
var _victory: bool = false
var _clip_length: Dictionary = {}     # clip name -> seconds
var _attack_playing: bool = false
var _guard: float = 0.0


## Builds the model. torso / arms_pivot / sword come from the PlaceholderBody.
func setup(torso: Node3D, arms_pivot: Node3D, sword: Node3D, skin_color: Color) -> void:
	var scene: Node3D = SCENE.instantiate()
	scene.name = "Samurai"
	add_child(scene)
	skeleton = scene.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for mi: Node in skeleton.find_children("*", "MeshInstance3D", false, false):
		_meshes[String(mi.name)] = mi
	_make_materials(skin_color)
	_build_tree(scene)
	_build_modifiers(torso, arms_pivot, sword)
	_build_crest()


# ------------------------------------------------------------------ look

## Shows / colours the parts for a profile.
func dress(p: FighterProfile, crest_texture: Texture2D, robe_shader: Shader) -> void:
	var want: Array[String] = [
		"Body_B" if p.body == &"body_b" else "Body_A",
		"Top_" + String(p.robe), "Hakama_" + String(p.robe), "Obi_" + String(p.robe),
		"Hair_" + String(p.hair),
	]
	if p.headwear != &"none":
		want.append("Hat_" + String(p.headwear))   # Hat_kasa, Hat_mask, Hat_headband, Hat_menpo
	for n: String in _meshes.keys():
		(_meshes[n] as MeshInstance3D).visible = n in want
	var robe: Material = _robe_mat
	_robe_mat.albedo_color = p.robe_color
	_pattern_mat = null
	if PATTERNED.has(p.robe):
		_pattern_mat = ShaderMaterial.new()
		_pattern_mat.shader = robe_shader
		_pattern_mat.set_shader_parameter("base_color", p.robe_color)
		_pattern_mat.set_shader_parameter("pattern_color", PATTERNED[p.robe])
		robe = _pattern_mat
	for mi: MeshInstance3D in _meshes.values():
		for s: int in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(s)
			var mat_name: String = src.resource_name if src != null else ""
			match mat_name:
				"M_Skin": mi.set_surface_override_material(s, _skin_mat)
				"M_Robe": mi.set_surface_override_material(s, robe)
				_: mi.set_surface_override_material(s, _trim_mat)
	var spots: Array = CREST_SPOTS.get(p.robe, CREST_SPOTS[&"default"])
	for i: int in _crests.size():
		var c: MeshInstance3D = _crests[i]
		var turn: Basis = Basis(Vector3.UP, PI) if i == 0 else Basis.IDENTITY   # QuadMesh faces +Z
		c.transform = _chest_rest.affine_inverse() * Transform3D(turn, spots[i])
		c.visible = crest_texture != null
		if crest_texture != null:
			var m := c.material_override as StandardMaterial3D
			m.albedo_texture = crest_texture
			m.albedo_color = p.crest_color


## Names of the parts currently shown (for tests and the customise screen).
func visible_parts() -> Array[String]:
	var out: Array[String] = []
	for n: String in _meshes.keys():
		if (_meshes[n] as MeshInstance3D).visible:
			out.append(n)
	out.sort()
	return out


func _make_materials(skin_color: Color) -> void:
	_skin_mat = StandardMaterial3D.new()
	_skin_mat.albedo_color = skin_color
	_skin_mat.roughness = 0.7
	_skin_mat.rim_enabled = true
	_skin_mat.rim = 0.3
	_robe_mat = StandardMaterial3D.new()
	_robe_mat.vertex_color_use_as_albedo = true
	_robe_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_robe_mat.roughness = 0.9
	_robe_mat.rim_enabled = true
	_robe_mat.rim = 0.25
	_trim_mat = StandardMaterial3D.new()
	_trim_mat.vertex_color_use_as_albedo = true
	_trim_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trim_mat.roughness = 0.75
	for m: StandardMaterial3D in [_skin_mat, _robe_mat, _trim_mat]:
		m.emission_enabled = true
		m.emission = Color.BLACK


func _apply_flash() -> void:
	var c: Color = Color(1, 1, 1) * flash * 0.6
	for m: StandardMaterial3D in [_skin_mat, _robe_mat, _trim_mat]:
		if m != null:
			m.emission = c
	if _pattern_mat != null:
		_pattern_mat.set_shader_parameter("flash", flash)


## Clan crests: a small one on the left chest and a big one on the back (the
## camera mostly sees the back), moving with the chest bone.
func _build_crest() -> void:
	var att := BoneAttachment3D.new()
	att.name = "ChestAttachment"
	att.bone_name = "chest"
	skeleton.add_child(att)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_chest_rest = skeleton.get_bone_global_rest(skeleton.find_bone("chest"))
	var spots: Array = CREST_SPOTS[&"default"]
	# name, size, wanted rest placement in skeleton space (QuadMesh faces +Z);
	# dress() moves them to fit the outfit.
	for spec: Array in [["Crest", 0.085, Transform3D(Basis(Vector3.UP, PI), spots[0])],
			["CrestBack", 0.19, Transform3D(Basis.IDENTITY, spots[1])]]:
		var mi := MeshInstance3D.new()
		mi.name = spec[0]
		var quad := QuadMesh.new()
		quad.size = Vector2(spec[1], spec[1])
		mi.mesh = quad
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		att.add_child(mi)
		mi.transform = _chest_rest.affine_inverse() * (spec[2] as Transform3D)
		_crests.append(mi)


# ------------------------------------------------------------------ animation

func _build_tree(scene: Node3D) -> void:
	var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
	for n: StringName in player.get_animation_list():
		player.get_animation(n).loop_mode = Animation.LOOP_LINEAR if n in LOOPING else Animation.LOOP_NONE
		_clip_length[n] = player.get_animation(n).length
	var bt := AnimationNodeBlendTree.new()
	# Footwork / run.
	var bs := AnimationNodeBlendSpace2D.new()
	bs.min_space = Vector2(-1.2, -1.2)
	bs.max_space = Vector2(1.2, 2.2)
	for pt: Array in [[&"idle", Vector2.ZERO], [&"walk_f", Vector2(0, 1)], [&"walk_b", Vector2(0, -1)],
			[&"walk_r", Vector2(1, 0)], [&"walk_l", Vector2(-1, 0)], [&"run", Vector2(0, 2)]]:
		bs.add_blend_point(_anim(pt[0]), pt[1], -1, pt[0])
	bt.add_node(&"loco", bs)
	bt.add_node(&"loco_speed", AnimationNodeTimeScale.new())
	bt.connect_node(&"loco_speed", 0, &"loco")
	# Low guard stance while blocking / parrying (blended in).
	bt.add_node(&"guard", _anim(&"guard"))
	bt.add_node(&"guard_blend", AnimationNodeBlend2.new())
	bt.connect_node(&"guard_blend", 0, &"loco_speed")
	bt.connect_node(&"guard_blend", 1, &"guard")
	# Whole-body states.
	var tr := AnimationNodeTransition.new()
	tr.xfade_time = 0.18
	for st: String in STATES:
		tr.add_input(st)
	for i: int in STATES.size():
		tr.set_input_reset(i, true)
	bt.add_node(&"state", tr)
	bt.connect_node(&"state", 0, &"guard_blend")
	for i: int in range(1, STATES.size()):
		bt.add_node(StringName(STATES[i]), _anim(StringName(STATES[i])))
		bt.connect_node(&"state", i, StringName(STATES[i]))
	# One-shots on top: attack body, hit reaction, dodge. Each picks its clip
	# with a small Transition ("kind") right before it fires.
	_add_shot(bt, "attack", ATTACK_CLIPS, 0.08, 0.2, true)
	_add_shot(bt, "hit", ["hit", "hit_heavy"], 0.05, 0.15, false)
	_add_shot(bt, "dodge", DODGE_CLIPS, 0.05, 0.15, false)
	bt.connect_node(&"attack_shot", 0, &"state")
	bt.connect_node(&"hit_shot", 0, &"attack_shot")
	bt.connect_node(&"dodge_shot", 0, &"hit_shot")
	bt.connect_node(&"output", 0, &"dodge_shot")
	tree = AnimationTree.new()
	tree.name = "AnimationTree"
	tree.tree_root = bt
	scene.add_child(tree)
	tree.anim_player = tree.get_path_to(player)
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	tree.active = true
	tree.set(&"parameters/state/transition_request", "loco")


## shot_name_shot (OneShot) ← shot_name_speed (TimeScale, optional) ← shot_name_kind (Transition of clips).
func _add_shot(bt: AnimationNodeBlendTree, shot_name: String, clips: Array, fade_in: float, fade_out: float,
		with_speed: bool) -> void:
	var kind := AnimationNodeTransition.new()
	kind.xfade_time = 0.0
	for c: String in clips:
		kind.add_input(c)
		bt.add_node(StringName(shot_name + "_" + c), _anim(StringName(c)))
	bt.add_node(StringName(shot_name + "_kind"), kind)
	for i: int in clips.size():
		bt.connect_node(StringName(shot_name + "_kind"), i, StringName(shot_name + "_" + clips[i]))
	var src: StringName = StringName(shot_name + "_kind")
	if with_speed:
		bt.add_node(StringName(shot_name + "_speed"), AnimationNodeTimeScale.new())
		bt.connect_node(StringName(shot_name + "_speed"), 0, src)
		src = StringName(shot_name + "_speed")
	var one := AnimationNodeOneShot.new()
	one.fadein_time = fade_in
	one.fadeout_time = fade_out
	bt.add_node(StringName(shot_name + "_shot"), one)
	bt.connect_node(StringName(shot_name + "_shot"), 1, src)


static func _anim(n: StringName) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = n
	return a


## Every frame. dt = the fighter's time-scaled delta. `local_vel` = velocity
## in the fighter's own space (x right, -z forward). state = CombatTypes.State.
## attacking = the combat code is in an attack (ends the attack clip early
## when the attack is interrupted).
func tick(dt: float, local_vel: Vector3, state: int, attacking: bool = false) -> void:
	var guarding: bool = state == CombatTypes.State.BLOCKING or state == CombatTypes.State.PARRY_WINDOW
	_guard = move_toward(_guard, 1.0 if guarding else 0.0, dt * 6.0)
	tree.set(&"parameters/guard_blend/blend_amount", _guard)
	if _attack_playing and not attacking:
		_attack_playing = false
		tree.set(&"parameters/attack_shot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	var wanted: String = "loco"
	if state == CombatTypes.State.DEAD:
		wanted = "death"
	elif state == CombatTypes.State.POSTURE_BROKEN or state == CombatTypes.State.FINISHER_VICTIM:
		wanted = "broken"
	elif _victory:
		wanted = "victory"
	elif _bow_left > 0.0:
		wanted = "bow"
	if _bow_left > 0.0:
		_bow_left -= dt
	if wanted != _state:
		_state = wanted
		tree.set(&"parameters/state/transition_request", wanted)
	var bp: Vector2 = blend_position(local_vel)
	tree.set(&"parameters/loco/blend_position", bp)
	tree.set(&"parameters/loco_speed/scale", play_speed(local_vel, bp))
	tree.advance(dt)


## Where in the footwork blend space a velocity lands (pure, unit tested).
static func blend_position(local_vel: Vector3) -> Vector2:
	var fwd: float = -local_vel.z
	var y: float = fwd / WALK_SPEED if fwd <= WALK_SPEED else 1.0 + (fwd - WALK_SPEED) / (RUN_SPEED - WALK_SPEED)
	if fwd < 0.0:
		y = fwd / WALK_SPEED
	return Vector2(clampf(local_vel.x / SIDE_SPEED * 0.6, -1.0, 1.0), clampf(y, -1.0, 2.0))


## How fast to play the footwork so the feet roughly match the ground speed.
static func play_speed(local_vel: Vector3, bp: Vector2) -> float:
	var speed: float = Vector2(local_vel.x, local_vel.z).length()
	if speed < 0.3:
		return 1.0
	var clip_speed: float = absf(bp.x) * SIDE_SPEED + (absf(bp.y) * WALK_SPEED if absf(bp.y) <= 1.0 \
		else WALK_SPEED + (absf(bp.y) - 1.0) * (RUN_SPEED - WALK_SPEED))
	return clampf(speed / maxf(clip_speed, 0.5), 0.7, 1.9)


func play_bow(duration: float) -> void:
	_bow_left = duration
	_victory = false


func play_victory(on: bool) -> void:
	_victory = on


func play_hit(heavy: bool = false) -> void:
	tree.set(&"parameters/hit_kind/transition_request", "hit_heavy" if heavy else "hit")
	tree.set(&"parameters/hit_shot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## local_dir: dash direction in the fighter's own space (x right, -z forward).
func play_dodge(local_dir: Vector3 = Vector3.BACK) -> void:
	tree.set(&"parameters/dodge_kind/transition_request", dodge_clip(local_dir))
	tree.set(&"parameters/dodge_shot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## The body motion of an attack. time_to_strike = seconds until the blade
## becomes dangerous (already including speed bonuses).
func play_attack(attack: AttackData, time_to_strike: float) -> void:
	var clip: String = attack_clip(attack)
	var speed: float = clampf(_clip_length.get(StringName(clip), 0.7) * STRIKE_AT / maxf(time_to_strike, 0.04), 0.4, 3.0)
	tree.set(&"parameters/attack_kind/transition_request", clip)
	tree.set(&"parameters/attack_speed/scale", speed)
	tree.set(&"parameters/attack_shot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	_attack_playing = true


## Which body clip fits an attack (pure, unit tested).
static func attack_clip(attack: AttackData) -> String:
	var id: String = String(attack.id)
	if id.ends_with("_dash"):
		return "atk_dash"
	if attack.thrust_distance > 0.0:
		return "atk_thrust"
	if absf(attack.swing_to.y - attack.swing_from.y) > 200.0:
		return "atk_spin"
	return "atk_heavy" if attack.is_heavy() else "atk_light"


## Which dodge clip fits a dash direction (pure, unit tested).
static func dodge_clip(local_dir: Vector3) -> String:
	if absf(local_dir.x) > absf(local_dir.z):
		return "dodge_r" if local_dir.x > 0.0 else "dodge_l"
	return "dodge_f" if local_dir.z < 0.0 else "dodge_b"


## Round restart: back to standing, no one-shots.
func reset_pose() -> void:
	_victory = false
	_bow_left = 0.0
	_state = "loco"
	tree.set(&"parameters/state/transition_request", "loco")


# ------------------------------------------------------------------ IK and sway

func _build_modifiers(torso: Node3D, arms_pivot: Node3D, sword: Node3D) -> void:
	torso_follow = TorsoFollowModifier.new()
	torso_follow.name = "TorsoFollow"
	torso_follow.torso = torso
	torso_follow.arms_pivot = arms_pivot
	skeleton.add_child(torso_follow)

	# Where the wrists go on the handle (sword space: blade along -Z,
	# handle from about +0.11 (pommel) to -0.14 (guard)).
	var grip_r := _marker(sword, "WristR", Vector3(0.012, -0.03, -0.035))
	var grip_l := _marker(sword, "WristL", Vector3(-0.012, -0.035, 0.085))
	# Elbow hints, turning with the swing.
	var pole_r := _marker(arms_pivot, "ElbowHintR", Vector3(0.55, -0.45, 0.15))
	var pole_l := _marker(arms_pivot, "ElbowHintL", Vector3(-0.55, -0.45, 0.15))
	ik = TwoBoneIK3D.new()
	ik.name = "ArmIK"
	skeleton.add_child(ik)
	ik.setting_count = 2
	for i: int in 2:
		var s: String = "R" if i == 0 else "L"
		ik.set_root_bone_name(i, "upper_arm." + s)
		ik.set_middle_bone_name(i, "forearm." + s)
		ik.set_end_bone_name(i, "hand." + s)
		ik.set_target_node(i, ik.get_path_to(grip_r if i == 0 else grip_l))
		ik.set_pole_node(i, ik.get_path_to(pole_r if i == 0 else pole_l))

	springs = SpringBoneSimulator3D.new()
	springs.name = "ClothSway"
	skeleton.add_child(springs)
	var chains: Array = [
		# root, end, stiffness, drag, gravity
		["sleeve.R", "sleeve.R", 1.2, 0.5, 0.6],
		["sleeve.L", "sleeve.L", 1.2, 0.5, 0.6],
		["coat.B", "coat.B", 2.2, 0.55, 0.5],
		["coat.F.R", "coat.F.R", 2.2, 0.55, 0.5],
		["coat.F.L", "coat.F.L", 2.2, 0.55, 0.5],
		["hair.1", "hair.3", 1.0, 0.4, 0.8],
	]
	springs.setting_count = chains.size()
	for i: int in chains.size():
		var c: Array = chains[i]
		springs.set_root_bone_name(i, c[0])
		springs.set_end_bone_name(i, c[1])
		springs.set_extend_end_bone(i, true)
		springs.set_end_bone_direction(i, SkeletonModifier3D.BONE_DIRECTION_PLUS_Y)
		springs.set_end_bone_length(i, 0.12)
		springs.set_stiffness(i, c[2])
		springs.set_drag(i, c[3])
		springs.set_gravity(i, c[4])
		springs.set_radius(i, 0.03)


static func _marker(parent: Node3D, n: String, pos: Vector3) -> Marker3D:
	var m := Marker3D.new()
	m.name = n
	m.position = pos
	parent.add_child(m)
	return m
