## finisher_director.gd
## Plays finisher cinematics (CLAUDE.md section 4.7). Listens to fighters'
## `finisher_requested` signal. When one starts:
##  1. both fighters are locked (FINISHER_ATTACKER / FINISHER_VICTIM) — the
##     victim cannot skip it
##  2. they slide into a preset position facing each other (0.3 s)
##  3. a dramatic camera takes over (shot from the FinisherData)
##  4. wind-up → the cut: fixed damage (50, fair-play cap), slow-mo, deep blade
##     sound, sparks, petal burst
##  5. after `duration` the gameplay camera returns; a survivor gets up.
## Timing runs in real time so the cinematic length is fixed.
class_name FinisherDirector
extends Node

signal finisher_started(attacker: Fighter, victim: Fighter, data: FinisherData)
signal finisher_struck(attacker: Fighter, victim: Fighter, killed: bool)
signal finisher_finished(attacker: Fighter, victim: Fighter)

const SLIDE_TIME: float = 0.3
const SWING_TIME: float = 0.12

## Gameplay camera to give control back to afterwards.
var camera: FighterCamera = null
## Where to put the cinematic camera and effects.
var fx_parent: Node = null
## LAN client: the host moves the fighters and deals the damage (its snapshots
## carry positions and poses). We only show the camera, sound and effects.
var cosmetic_only: bool = false

var _active: bool = false
var _data: FinisherData
var _attacker: Fighter
var _victim: Fighter
var _t: float = 0.0
var _struck: bool = false
var _cine: Camera3D = null
var _from_pos: Vector3
var _to_pos: Vector3
var _from_yaw: float
var _to_yaw: float
var _victim_from_yaw: float
var _victim_to_yaw: float
var _cam_start: Vector3
var _cam_look: Vector3
var _rng := RandomNumberGenerator.new()


func watch(f: Fighter) -> void:
	f.finisher_requested.connect(_on_finisher_requested.bind(f))


func is_active() -> bool:
	return _active


func set_seed(seed_value: int) -> void:
	_rng.seed = seed_value


func _on_finisher_requested(target: Fighter, attacker: Fighter) -> void:
	if _active or not attacker.can_start_finisher() or target.state != CombatTypes.State.POSTURE_BROKEN:
		return
	var list: Array[FinisherData] = attacker.weapon.finishers
	if list.is_empty():
		push_warning("FinisherDirector: weapon %s has no finishers" % attacker.weapon.weapon_id)
		return
	start(attacker, target, list[_rng.randi_range(0, list.size() - 1)])


## Starts a finisher. Public so tests and the AI can call it directly.
func start(attacker: Fighter, victim: Fighter, data: FinisherData) -> void:
	_active = true
	_data = data
	_attacker = attacker
	_victim = victim
	_t = 0.0
	_struck = false
	for f: Fighter in [attacker, victim]:
		f.combat.interrupt()
		f.stop_horizontal_motion()
	attacker.set_state(CombatTypes.State.FINISHER_ATTACKER)
	victim.set_state(CombatTypes.State.FINISHER_VICTIM)

	# Stage: the victim stays put; the attacker stands `attacker_distance` away
	# on the side it came from, both facing each other.
	var dir: Vector3 = attacker.global_position - victim.global_position
	dir.y = 0.0
	dir = dir.normalized() if dir.length_squared() > 0.0001 else victim.get_forward()
	_from_pos = attacker.global_position
	_to_pos = victim.global_position + dir * data.attacker_distance
	_to_pos.y = attacker.global_position.y
	_from_yaw = attacker.rotation.y
	_to_yaw = Fighter.yaw_from_direction(-dir)
	_victim_from_yaw = victim.rotation.y
	_victim_to_yaw = Fighter.yaw_from_direction(dir)
	attacker.pose_override = Vector3.ZERO
	attacker.pose_override_sharpness = 60.0
	victim.pose_override = Fighter.POSE_BROKEN
	victim.pose_override_sharpness = 10.0

	_setup_camera(victim.global_position, dir, data)
	finisher_started.emit(attacker, victim, data)


func _setup_camera(victim_pos: Vector3, dir: Vector3, data: FinisherData) -> void:
	var mid: Vector3 = victim_pos + dir * data.attacker_distance * 0.5
	# Frame: -Z points from the attacker toward the victim, +Z behind the attacker.
	var frame := Basis.looking_at(-dir, Vector3.UP)
	_cam_start = mid + frame * data.camera_offset
	_cam_look = mid + Vector3.UP * data.camera_look_height
	_cine = Camera3D.new()
	_cine.name = "FinisherCamera"
	_cine.fov = data.camera_fov
	_fx_parent().add_child(_cine)
	_cine.global_position = _cam_start
	_cine.look_at(_cam_look, Vector3.UP)
	_cine.make_current()


func _process(delta: float) -> void:
	if not _active:
		return
	_t += delta
	if not is_instance_valid(_attacker) or not is_instance_valid(_victim):
		_finish()
		return

	var d: FinisherData = _data
	if not cosmetic_only:
		_stage_fighters(d)

	# 3. Slow camera push-in for drama.
	if _cine != null:
		var push: float = clampf(_t / d.duration, 0.0, 1.0) * 0.12
		_cine.global_position = _cam_start.lerp(_cam_look, push)
		_cine.look_at(_cam_look, Vector3.UP)

	if not _struck and _t >= d.strike_time:
		_strike()
	if _t >= d.duration:
		_finish()


## Steps 1 and 2: slide into position, then the attacker's arms (wind-up,
## hold, fast cut).
func _stage_fighters(d: FinisherData) -> void:
	var u: float = smoothstep(0.0, 1.0, clampf(_t / SLIDE_TIME, 0.0, 1.0))
	_attacker.global_position = _from_pos.lerp(_to_pos, u)
	_attacker.rotation.y = lerp_angle(_from_yaw, _to_yaw, u)
	_victim.rotation.y = lerp_angle(_victim_from_yaw, _victim_to_yaw, u)
	if _t < d.windup_time:
		_attacker.pose_override = Vector3.ZERO.lerp(d.windup_pose, smoothstep(0.0, 1.0, _t / d.windup_time))
	elif _t < d.strike_time - SWING_TIME:
		_attacker.pose_override = d.windup_pose
	elif _t < d.strike_time:
		var s: float = (_t - (d.strike_time - SWING_TIME)) / SWING_TIME
		_attacker.pose_override = d.windup_pose.lerp(d.strike_pose, s)
	else:
		_attacker.pose_override = d.strike_pose


func _strike() -> void:
	_struck = true
	var t: CombatTuning = _attacker.tuning
	# (LAN client: the damage happens on the host and arrives in snapshots.)
	var killed: bool = false if cosmetic_only else _victim.receive_finisher(_attacker, t.finisher_damage)
	var both: Array[Node] = [_attacker, _victim]
	HitStop.apply(both, _data.slowmo_scale, _data.slowmo_time)
	var chest: Vector3 = _victim.global_position + Vector3.UP * 1.25
	AudioDirector.play(AudioCue.Sfx.FINISHER, chest)
	SparkFx.spawn(_fx_parent(), chest, SparkFx.Kind.HIT)
	get_tree().call_group(&"petal_wind", &"burst", chest, 1.2)
	finisher_struck.emit(_attacker, _victim, killed)


## Where cameras / effects go: fx_parent, else the current scene, else our parent.
func _fx_parent() -> Node:
	if fx_parent != null:
		return fx_parent
	if get_tree().current_scene != null:
		return get_tree().current_scene
	return get_parent()


func _finish() -> void:
	_active = false
	if _cine != null:
		_cine.queue_free()
		_cine = null
	if camera != null and is_instance_valid(camera):
		camera.camera.make_current()
	var attacker: Fighter = _attacker
	var victim: Fighter = _victim
	if cosmetic_only:
		finisher_finished.emit(attacker, victim)   # the host's snapshots restore states
		return
	for f: Fighter in [attacker, victim]:
		if is_instance_valid(f):
			f.stop_horizontal_motion()   # no drift left over from the staging slide
	if is_instance_valid(attacker):
		attacker.pose_override = null
		attacker.pose_override_sharpness = 40.0
		if attacker.is_alive():
			attacker.set_state(CombatTypes.State.IDLE)
	if is_instance_valid(victim):
		victim.pose_override = null
		victim.pose_override_sharpness = 40.0
		if victim.is_alive():
			# Survived (health was above 50): get up with an empty posture bar.
			victim.vitals.reset_posture()
			victim.set_state(CombatTypes.State.IDLE)
	finisher_finished.emit(attacker, victim)
