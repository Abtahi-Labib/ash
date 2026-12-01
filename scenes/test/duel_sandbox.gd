## duel_sandbox.gd
## Test / training scene: the flat arena, player 1 (you) and a training dummy
## as player 2. Both have infinite health. Press T to change what the dummy
## does (stand / attack slowly / attack randomly).
## The real Training mode (with menu and parry readout) grows out of this in
## Milestones 4 and 9.
extends Node3D

const ARENA_SCENE: PackedScene = preload("res://scenes/arena/arena_test_flat.tscn")
const FIGHTER_SCENE: PackedScene = preload("res://scenes/fighters/fighter.tscn")
const CAMERA_SCENE: PackedScene = preload("res://scenes/fighters/fighter_camera.tscn")

var player: Fighter
var dummy: Fighter
var camera: FighterCamera
var dummy_controller: TrainingDummyController

var _last_event: String = ""
var _demo: ScriptedController = null
var _demo_time: float = 0.0
## Hands-free demo script: [time in seconds, action]. Used to record footage.
var _demo_steps: Array = [
	[0.3, "lock_on"],
	[1.0, "light"], [1.32, "light"], [1.62, "light"],
	[2.9, "light"], [3.22, "light"], [3.52, "heavy"],
	[5.0, "heavy"],
]

@onready var _debug_label: Label = $UI/Debug
@onready var _status_label: Label = $UI/Status


func _ready() -> void:
	var arena: Node3D = ARENA_SCENE.instantiate()
	add_child(arena)

	player = _spawn_fighter(0, &"p1_black_robe", arena.get_node("SpawnP1") as Node3D)
	dummy = _spawn_fighter(1, &"p2_red_kasa", arena.get_node("SpawnP2") as Node3D)

	camera = CAMERA_SCENE.instantiate()
	add_child(camera)
	camera.snap_behind(player)

	if "--demo" in OS.get_cmdline_user_args():
		_demo = ScriptedController.new()
		add_child(_demo)
		player.controller = _demo
	else:
		var pc := PlayerController.new()
		pc.name = "PlayerController"
		pc.camera = camera
		add_child(pc)
		player.controller = pc

	dummy_controller = TrainingDummyController.new()
	dummy_controller.name = "DummyController"
	dummy_controller.target = player
	add_child(dummy_controller)
	dummy.controller = dummy_controller

	for f: Fighter in [player, dummy]:
		f.vitals.infinite_health = true
		f.took_hit.connect(_on_took_hit.bind(f))


func _spawn_fighter(index: int, look: StringName, spawn: Node3D) -> Fighter:
	var f: Fighter = FIGHTER_SCENE.instantiate()
	f.name = "P%d" % (index + 1)
	f.player_index = index
	(f.get_node("Body") as PlaceholderBody).apply_preset(look)
	add_child(f)
	f.global_transform = spawn.global_transform
	f.reset_physics_interpolation()
	return f


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("training_cycle_dummy"):
		dummy_controller.cycle_mode()
		_last_event = "Dummy: " + TrainingDummyController.MODE_NAMES[dummy_controller.mode]


func _on_took_hit(attacker: Fighter, attack: AttackData, damage: float, victim: Fighter) -> void:
	_last_event = "%s hit %s with %s for %d" % [attacker.name, victim.name, attack.display_name, damage]


func _physics_process(delta: float) -> void:
	if _demo == null:
		return
	_demo_time += delta
	# Walk toward the dummy for the first 0.9 s, then follow the step list.
	var stick := Vector2(0, -1) if _demo_time < 0.9 else Vector2.ZERO
	_demo.move_dir = PlayerController.camera_relative_move(stick,
		PlayerController.movement_yaw(player, camera))
	while not _demo_steps.is_empty() and _demo_time >= float(_demo_steps[0][0]):
		_demo.press(String(_demo_steps.pop_front()[1]))


func _process(_delta: float) -> void:
	var attack: AttackData = player.combat.current_attack()
	_debug_label.text = "State: %s   Attack: %s   Lock-on: %s   FPS: %d" % [
		CombatTypes.State.keys()[player.state],
		attack.display_name if attack != null else "-",
		player.lock_on.target.name if player.lock_on.is_locked() else "-",
		Engine.get_frames_per_second()]
	_status_label.text = "You: %d HP     Dummy: %d HP  (%s)\n%s" % [
		player.vitals.health, dummy.vitals.health,
		TrainingDummyController.MODE_NAMES[dummy_controller.mode], _last_event]
