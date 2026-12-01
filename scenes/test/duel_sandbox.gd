## duel_sandbox.gd
## Test scene for Milestone 2: the flat arena, player 1 (you) and a
## standing dummy as player 2, so movement, camera and lock-on can be tried.
## Later milestones replace this with the real GameMode (rounds, AI, ...).
extends Node3D

const ARENA_SCENE: PackedScene = preload("res://scenes/arena/arena_test_flat.tscn")
const FIGHTER_SCENE: PackedScene = preload("res://scenes/fighters/fighter.tscn")
const CAMERA_SCENE: PackedScene = preload("res://scenes/fighters/fighter_camera.tscn")

var player: Fighter
var dummy: Fighter
var camera: FighterCamera

@onready var _debug_label: Label = $UI/Debug


func _ready() -> void:
	var arena: Node3D = ARENA_SCENE.instantiate()
	add_child(arena)

	player = _spawn_fighter(0, &"p1_black_robe", arena.get_node("SpawnP1") as Node3D)
	dummy = _spawn_fighter(1, &"p2_red_kasa", arena.get_node("SpawnP2") as Node3D)

	camera = CAMERA_SCENE.instantiate()
	add_child(camera)
	camera.snap_behind(player)

	if "--demo" in OS.get_cmdline_user_args():
		# Hands-free demo (used to record test footage): walk, lock on, strafe.
		_demo = ScriptedController.new()
		add_child(_demo)
		player.controller = _demo
	else:
		var pc := PlayerController.new()
		pc.name = "PlayerController"
		pc.camera = camera
		add_child(pc)
		player.controller = pc
	# The dummy has no controller: it just stands there.


var _demo: ScriptedController = null
var _demo_time: float = 0.0


func _physics_process(delta: float) -> void:
	if _demo == null:
		return
	_demo_time += delta
	# 0-0.5 s: walk forward (toward the dummy) without lock-on.
	# 0.5 s:   lock on.  0.5-4 s: strafe right around the dummy.
	var t: float = _demo_time
	var stick := Vector2.ZERO
	if t < 0.5:
		stick = Vector2(0, -1)
	elif t < 0.5 + delta:
		_demo.press("lock_on")
	else:
		stick = Vector2(1, 0)
	_demo.move_dir = PlayerController.camera_relative_move(stick,
		PlayerController.movement_yaw(player, camera))


func _spawn_fighter(index: int, look: StringName, spawn: Node3D) -> Fighter:
	var f: Fighter = FIGHTER_SCENE.instantiate()
	f.name = "P%d" % (index + 1)
	f.player_index = index
	(f.get_node("Body") as PlaceholderBody).apply_preset(look)
	add_child(f)
	f.global_transform = spawn.global_transform
	f.reset_physics_interpolation()
	return f


func _process(_delta: float) -> void:
	var target_name: String = "-"
	if player.lock_on.is_locked():
		target_name = player.lock_on.target.name
	_debug_label.text = "State: %s   Lock-on: %s   Speed: %.1f m/s   FPS: %d" % [
		CombatTypes.State.keys()[player.state], target_name,
		player.get_move_velocity().length(), Engine.get_frames_per_second()]
