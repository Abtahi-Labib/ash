## duel_sandbox.gd
## Test / training scene: the flat arena, player 1 (you) and a training dummy
## as player 2. Both have infinite health. Press T to change what the dummy
## does (stand / attack slowly / attack randomly).
## Shows the Training parry readout: after every parry attempt, how many
## milliseconds before (or after) the impact you pressed.
## The real Training mode (with menu) grows out of this in Milestone 9.
extends Node3D

const ARENA_SCENE: PackedScene = preload("res://scenes/arena/arena_sakura.tscn")
const FIGHTER_SCENE: PackedScene = preload("res://scenes/fighters/fighter.tscn")
const CAMERA_SCENE: PackedScene = preload("res://scenes/fighters/fighter_camera.tscn")

const READOUT_COLORS: Dictionary = {
	ParryJudge.Result.PERFECT: Color(1.0, 0.85, 0.35),
	ParryJudge.Result.EARLY: Color(1.0, 0.55, 0.3),
	ParryJudge.Result.LATE_BLOCK: Color(0.75, 0.8, 1.0),
	ParryJudge.Result.MISS: Color(0.7, 0.7, 0.7),
}

var player: Fighter
var dummy: Fighter
var camera: FighterCamera
var dummy_controller: TrainingDummyController
var feedback: CombatFeedback
var finisher_director: FinisherDirector

var _last_event: String = ""
var _readout_time: float = 0.0

# --- hands-free demo (used to record test footage): `-- --demo`
var _demo: ScriptedController = null
var _demo_time: float = 0.0
var _demo_reacted_to: int = 0      # dummy attack number we already answered
var _demo_attack_count: int = 0
var _demo_counter_at: float = -1.0
var _demo_release_block_at: float = -1.0
## What the demo player does against the dummy's 1st, 2nd, 3rd ... attack.
const DEMO_PLAN: Array[String] = ["parry", "block", "parry", "dodge", "parry", "nothing"]

@onready var _debug_label: Label = $UI/Debug
@onready var _status_label: Label = $UI/Status
@onready var _readout: Label = $UI/Readout


func _ready() -> void:
	AudioDirector.play_music(AudioCue.Sfx.MUSIC_DUEL)
	AudioDirector.set_ambience(true)
	var arena: Node3D = ARENA_SCENE.instantiate()
	add_child(arena)

	player = _spawn_fighter(0, &"p1_black_robe", arena.get_node("SpawnP1") as Node3D)
	if arena.has_method(&"set_banner_crest"):
		arena.set_banner_crest(SaveManager.get_player_profile())
	player.apply_profile(SaveManager.get_player_profile())
	dummy = _spawn_fighter(1, &"p2_red_kasa", arena.get_node("SpawnP2") as Node3D)

	camera = CAMERA_SCENE.instantiate()
	add_child(camera)
	camera.snap_behind(player)

	dummy_controller = TrainingDummyController.new()
	dummy_controller.name = "DummyController"
	dummy_controller.target = player
	add_child(dummy_controller)
	dummy.controller = dummy_controller

	if "--demo" in OS.get_cmdline_user_args():
		_demo = ScriptedController.new()
		add_child(_demo)
		player.controller = _demo
		dummy_controller.set_mode(TrainingDummyController.Mode.ATTACK_SLOW)
		dummy.combat.attack_started.connect(func(_a: AttackData) -> void: _demo_attack_count += 1)
	else:
		var pc := PlayerController.new()
		pc.name = "PlayerController"
		pc.camera = camera
		add_child(pc)
		player.controller = pc

	add_child(DebugOverlay.new())
	var pause: PauseMenu = preload("res://scenes/ui/pause_menu.tscn").instantiate()
	add_child(pause)
	if TouchControls.attach(self, player, camera, pause) != null:
		_add_training_touch_buttons()
		$UI/Help.visible = false   # keyboard help means nothing on a phone
	feedback = CombatFeedback.new()
	feedback.name = "CombatFeedback"
	feedback.camera = camera
	feedback.local_player = player
	feedback.fx_parent = self
	add_child(feedback)

	finisher_director = FinisherDirector.new()
	finisher_director.name = "FinisherDirector"
	finisher_director.camera = camera
	finisher_director.fx_parent = self
	add_child(finisher_director)

	for f: Fighter in [player, dummy]:
		f.vitals.infinite_health = true
		f.took_hit.connect(_on_took_hit.bind(f))
		feedback.watch(f)
		finisher_director.watch(f)
	# Your learned skills (techniques + boosts) work in Training too.
	player.skills = SkillSet.from_progress(SkillTree.load_default(), SaveManager.get_progress(), true)
	player.defense.parry_judged.connect(_on_parry_judged)
	player.defense.parry_whiffed.connect(_on_parry_whiffed)
	player.parried.connect(func(_a: Fighter, _p: Vector3) -> void: _last_event = "PARRY! Counter now (light attack)")
	player.posture_broken.connect(func() -> void: _last_event = "YOUR POSTURE BROKE")
	dummy.posture_broken.connect(func() -> void: _last_event = "Dummy posture broken! Press F to FINISH")
	_readout.text = ""


func _spawn_fighter(index: int, look: StringName, spawn: Node3D, weapon_id: StringName = &"katana") -> Fighter:
	var f: Fighter = FIGHTER_SCENE.instantiate()
	f.weapon = WeaponCatalog.load_weapon(weapon_id)
	f.name = "P%d" % (index + 1)
	f.player_index = index
	(f.get_node("Body") as PlaceholderBody).apply_preset(look)
	# Place before adding: two bodies added at the same spot get pushed apart.
	f.transform = spawn.global_transform
	add_child(f)
	f.reset_physics_interpolation()
	return f


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("training_cycle_dummy"):
		_cycle_dummy()
	elif event.is_action_pressed("training_cycle_weapon"):
		_cycle_weapon()


func _cycle_dummy() -> void:
	dummy_controller.cycle_mode()
	_last_event = "Dummy: " + TrainingDummyController.MODE_NAMES[dummy_controller.mode]


## Training only: try weapons without changing your saved profile.
func _cycle_weapon() -> void:
	player.set_weapon(WeaponCatalog.load_weapon(WeaponCatalog.next_id(player.weapon.weapon_id)))
	_last_event = "Your weapon: " + player.weapon.display_name


## Phones have no T / G keys: two small buttons at the top right instead.
func _add_training_touch_buttons() -> void:
	var box := HBoxContainer.new()
	box.name = "TrainingButtons"
	box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.offset_left = -340.0
	box.offset_right = -20.0
	box.offset_top = 16.0
	box.add_theme_constant_override("separation", 10)
	for pair: Array in [["Dummy mode", _cycle_dummy], ["Weapon", _cycle_weapon]]:
		var b := Button.new()
		b.text = pair[0]
		b.custom_minimum_size = Vector2(150, 56)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(pair[1])
		box.add_child(b)
	$UI.add_child(box)


func _on_took_hit(attacker: Fighter, attack: AttackData, damage: float, victim: Fighter) -> void:
	var what: String = attack.display_name if attack != null else "a FINISHER"
	_last_event = "%s hit %s with %s for %d" % [attacker.name, victim.name, what, damage]


func _on_parry_judged(result: ParryJudge.Result, lead_ms: float) -> void:
	_show_readout(ParryJudge.describe(result, lead_ms, player.defense.parry_window()),
		READOUT_COLORS[result])
	print("[parry] %s  lead=%.1f ms" % [ParryJudge.RESULT_NAMES[result], lead_ms])


func _on_parry_whiffed() -> void:
	_show_readout("MISSED   nothing to parry (-10 stamina)", READOUT_COLORS[ParryJudge.Result.MISS])


func _show_readout(text: String, color: Color) -> void:
	_readout.text = text
	_readout.modulate = color
	_readout_time = 1.6


func _physics_process(delta: float) -> void:
	if _demo == null:
		return
	_demo_time += delta
	var stick := Vector2(0, -1) if _demo_time < 0.6 else Vector2.ZERO
	_demo.move_dir = PlayerController.camera_relative_move(stick,
		PlayerController.movement_yaw(player, camera))
	if _demo_time > 0.3 and not player.lock_on.is_locked():
		_demo.press("lock_on")
	# React to each dummy attack shortly before its blade becomes dangerous.
	# A block must start EARLY (before the parry window could catch the hit),
	# otherwise holding parry gives a perfect parry instead.
	var n: int = _demo_attack_count
	var until: float = dummy.combat.time_until_active()
	var plan: String = DEMO_PLAN[(n - 1) % DEMO_PLAN.size()] if n > 0 else ""
	var react_at: float = 0.3 if plan == "block" else 0.07
	if n > _demo_reacted_to and dummy.combat.is_busy() and until > 0.0 and until <= react_at:
		_demo_reacted_to = n
		print("[demo] dummy attack %d -> %s" % [n, plan])
		match plan:
			"parry":
				_demo.press("parry")
				_demo_counter_at = _demo_time + 0.2
			"block":
				_demo.press("parry")
				_demo.hold_parry = true
				_demo_release_block_at = _demo_time + 0.9
			"dodge":
				_demo.move_dir = PlayerController.camera_relative_move(Vector2(0, 1),
					PlayerController.movement_yaw(player, camera))
				_demo.press("dodge")
	if _demo_counter_at > 0.0 and _demo_time >= _demo_counter_at:
		_demo_counter_at = -1.0
		_demo.press("light")
	if _demo_release_block_at > 0.0 and _demo_time >= _demo_release_block_at:
		_demo_release_block_at = -1.0
		_demo.hold_parry = false


func _process(delta: float) -> void:
	var attack: AttackData = player.combat.current_attack()
	var attack_name: String = "-"
	if attack != null:
		attack_name = attack.display_name + (" (COUNTER)" if player.combat.is_counter_attack() else "")
	_debug_label.text = "State: %s   Attack: %s   Lock-on: %s   FPS: %d" % [
		CombatTypes.State.keys()[player.state], attack_name,
		player.lock_on.target.name if player.lock_on.is_locked() else "-",
		Engine.get_frames_per_second()]
	_status_label.text = "You:   HP %3d   Stamina %3d%s   Posture %3d\nDummy: HP %3d   Stamina %3d   Posture %3d   (%s)\n%s" % [
		player.vitals.health, player.vitals.stamina, " (EXHAUSTED)" if player.vitals.exhausted else "",
		player.vitals.posture,
		dummy.vitals.health, dummy.vitals.stamina, dummy.vitals.posture,
		TrainingDummyController.MODE_NAMES[dummy_controller.mode], _last_event]
	if _readout_time > 0.0:
		_readout_time -= delta
		_readout.modulate.a = clampf(_readout_time / 0.4, 0.0, 1.0)
