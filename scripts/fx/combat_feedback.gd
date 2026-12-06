## combat_feedback.gd
## Turns combat events into feel: sparks, sounds, camera shake / FOV punch,
## petal bursts and vibration. Gameplay (damage, hit-stop, slow-mo) is NOT done
## here — the fighters already did that. This node only presents it, so a
## dedicated server could skip it entirely.
##
## Perfect parry package (CLAUDE.md 4.4): hit-stop + slow-mo (done by Fighter),
## spark burst + ring flash, layered clang, camera shake + FOV punch,
## petal burst (calls the "petal_wind" group, built in Milestone 7),
## phone vibration / gamepad rumble.
class_name CombatFeedback
extends Node

## The camera to shake (the local player's camera).
var camera: FighterCamera = null
## The fighter controlled on this device: haptics only fire for them.
var local_player: Fighter = null
## Where to put spark nodes (the scene root of the duel).
var fx_parent: Node = null


## Start presenting a fighter's events.
func watch(f: Fighter) -> void:
	f.parried.connect(_on_parried.bind(f))
	f.blocked.connect(_on_blocked.bind(f))
	f.took_hit.connect(_on_took_hit.bind(f))
	f.posture_broken.connect(_on_posture_broken.bind(f))
	f.dodged_attack.connect(_on_dodged_attack.bind(f))
	f.defense.dodge_started.connect(_on_dodge_started.bind(f))
	f.combat.swing_active.connect(_on_swing_active.bind(f))


func _parent() -> Node:
	if fx_parent != null:
		return fx_parent
	if get_tree().current_scene != null:
		return get_tree().current_scene
	return get_parent()


func _tuning(f: Fighter) -> CombatTuning:
	return f.tuning


# ------------------------------------------------------------------ events

func _on_parried(attacker: Fighter, point: Vector3, defender: Fighter) -> void:
	var t: CombatTuning = _tuning(defender)
	var clash: Vector3 = _clash_point(defender, attacker, point)
	SparkFx.spawn(_parent(), clash, SparkFx.Kind.PARRY)
	AudioDirector.play(AudioCue.Sfx.PARRY_PERFECT, clash)
	AudioDirector.play(AudioCue.Sfx.PETAL_RUSTLE, clash)   # the petal burst
	if camera != null and _involves_local(defender, attacker):
		camera.effects.shake(t.parry_shake_strength, t.parry_shake_time)
		camera.effects.fov_punch(t.parry_fov_punch, t.parry_fov_punch_time)
	# Petals burst outward from the clash (petal system arrives in Milestone 7).
	get_tree().call_group(&"petal_wind", &"burst", clash, 1.0)
	if defender == local_player:
		_vibrate(t.parry_haptic_ms, 0.6, 1.0)
	elif attacker == local_player:
		_vibrate(t.parry_haptic_ms, 0.3, 0.5)


func _on_blocked(attacker: Fighter, _attack: AttackData, point: Vector3, _damage: float,
		defender: Fighter) -> void:
	var clash: Vector3 = _clash_point(defender, attacker, point)
	SparkFx.spawn(_parent(), clash, SparkFx.Kind.BLOCK)
	AudioDirector.play(AudioCue.Sfx.BLOCK, clash)
	if camera != null and _involves_local(defender, attacker):
		camera.effects.shake(_tuning(defender).block_shake_strength, 0.1)


func _on_took_hit(attacker: Fighter, attack: AttackData, _damage: float, victim: Fighter) -> void:
	if attack == null:
		return # finisher: the FinisherDirector presents it
	var where: Vector3 = victim.global_position + Vector3.UP * 1.2 \
		+ (attacker.global_position - victim.global_position).normalized() * 0.25
	SparkFx.spawn(_parent(), where, SparkFx.Kind.HIT)
	AudioDirector.play(AudioCue.Sfx.HIT_FLESH, where)
	if camera != null and victim == local_player:
		camera.effects.shake(_tuning(victim).hit_shake_strength, 0.15)
	if victim == local_player:
		_vibrate(_tuning(victim).hit_haptic_ms, 0.8, 0.6)


func _on_posture_broken(f: Fighter) -> void:
	AudioDirector.play(AudioCue.Sfx.POSTURE_BREAK, f.global_position + Vector3.UP)
	if camera != null:
		camera.effects.shake(_tuning(f).posture_break_shake_strength, 0.3)
	get_tree().call_group(&"petal_wind", &"burst", f.global_position + Vector3.UP, 0.6)


func _on_dodged_attack(_attacker: Fighter, _attack: AttackData, _f: Fighter) -> void:
	pass # the near-miss slow-mo is gameplay (Fighter); nothing extra to show yet


func _on_dodge_started(_dir: Vector3, f: Fighter) -> void:
	AudioDirector.play(AudioCue.Sfx.DODGE, f.global_position + Vector3.UP)
	AudioDirector.play(AudioCue.Sfx.PETAL_RUSTLE, f.global_position)   # petals kicked up


func _on_swing_active(attack: AttackData, f: Fighter) -> void:
	var pos: Vector3 = f.global_position + Vector3.UP * 1.3
	# Each weapon may bring its own swing sounds; otherwise the catalog default.
	var own: AudioStream = f.weapon.swing_heavy_sound if attack.is_heavy() else f.weapon.swing_light_sound
	if own != null:
		AudioDirector.play_stream(own, pos, -5.0 if attack.is_heavy() else -8.0)
		return
	var cat: AudioCue.Sfx = AudioCue.Sfx.SWING_HEAVY if attack.is_heavy() else AudioCue.Sfx.SWING_LIGHT
	AudioDirector.play(cat, pos)


# ------------------------------------------------------------------ helpers

## Spark position: where the two blades meet — out in front of the defender,
## toward the attacker, at sword height (not on the defender's body).
func _clash_point(defender: Fighter, attacker: Fighter, point: Vector3) -> Vector3:
	var toward: Vector3 = attacker.global_position - defender.global_position
	toward.y = 0.0
	var reach: float = minf(0.6, toward.length() * 0.45)
	var height: float = clampf(point.y - defender.global_position.y, 1.1, 1.6)
	return defender.global_position + toward.normalized() * reach + Vector3.UP * height


func _involves_local(a: Fighter, b: Fighter) -> bool:
	return local_player == null or a == local_player or b == local_player


## Phone vibration / gamepad rumble. weak/strong = 0..1 motor strengths.
func _vibrate(ms: int, weak: float, strong: float) -> void:
	if not Settings.haptics or ms <= 0:
		return
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)
	for pad: int in Input.get_connected_joypads():
		Input.start_joy_vibration(pad, weak, strong, ms / 1000.0)
