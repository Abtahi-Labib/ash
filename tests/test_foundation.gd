## test_foundation.gd
## Milestone 1 checks: the project is wired up correctly (input actions,
## autoloads, audio buses, main scene) and the small pure helpers in the
## autoload stubs behave.
extends GutTest

const REQUIRED_ACTIONS: Array[String] = [
	"move_forward", "move_back", "move_left", "move_right",
	"look_left", "look_right", "look_up", "look_down",
	"attack_light", "attack_heavy", "parry", "dodge",
	"lock_on", "finisher", "pause", "debug_overlay", "training_cycle_dummy", "training_cycle_weapon",
]


func test_all_input_actions_exist() -> void:
	for action: String in REQUIRED_ACTIONS:
		assert_true(InputMap.has_action(action), "missing input action: " + action)


func test_every_action_has_at_least_one_event() -> void:
	for action: String in REQUIRED_ACTIONS:
		if InputMap.has_action(action):
			assert_gt(InputMap.action_get_events(action).size(), 0, action + " has no events")


func test_autoloads_are_present() -> void:
	var root: Window = get_tree().root
	for autoload_name: String in ["GameState", "Settings", "SaveManager",
			"AudioDirector", "SessionManager", "HitStop"]:
		assert_not_null(root.get_node_or_null(autoload_name), "missing autoload: " + autoload_name)


func test_audio_buses_exist() -> void:
	for bus_name: String in ["Master", "Music", "SFX", "UI"]:
		assert_ne(AudioServer.get_bus_index(bus_name), -1, "missing audio bus: " + bus_name)


func test_renderer_is_gl_compatibility() -> void:
	assert_eq(ProjectSettings.get_setting("rendering/renderer/rendering_method"), "gl_compatibility")
	assert_eq(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile"), "gl_compatibility")


func test_main_scene_loads_and_instantiates() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	assert_eq(path, "res://scenes/main.tscn")
	var packed: PackedScene = load(path)
	assert_not_null(packed, "main scene failed to load")
	var main: Node = packed.instantiate()
	add_child_autofree(main)
	# One screen (the main menu) + the hidden loading screen.
	assert_eq(main.get_child_count(), 2, "main should have loaded one screen and its loading screen")
	assert_not_null(main.get_node_or_null("LoadingScreen"))
	assert_false((main.get_node("LoadingScreen") as CanvasLayer).visible, "no loading screen at start")


func test_private_ipv4_detection() -> void:
	var sm: GDScript = load("res://autoload/session_manager.gd")
	assert_true(sm.is_private_ipv4("192.168.0.12"))
	assert_true(sm.is_private_ipv4("10.0.0.5"))
	assert_true(sm.is_private_ipv4("172.16.4.1"))
	assert_true(sm.is_private_ipv4("172.31.255.1"))
	assert_false(sm.is_private_ipv4("172.32.0.1"))
	assert_false(sm.is_private_ipv4("8.8.8.8"))
	assert_false(sm.is_private_ipv4("127.0.0.1"))
	assert_false(sm.is_private_ipv4("fe80::1"))
	assert_false(sm.is_private_ipv4("abc.def.1.2"))


func test_hit_stop_scales_and_expires() -> void:
	var hit_stop: Node = get_tree().root.get_node("HitStop")
	var fighter := Node.new()
	add_child_autofree(fighter)
	assert_eq(hit_stop.get_scale(fighter), 1.0, "no effect -> normal speed")
	var targets: Array[Node] = [fighter]
	hit_stop.apply(targets, 0.35, 0.25)
	hit_stop.apply(targets, 0.0, 0.06)
	assert_eq(hit_stop.get_scale(fighter), 0.0, "slowest active effect wins")
	hit_stop.tick(0.1) # hit-stop (0.06 s) is over, slow-mo (0.25 s) is not
	assert_almost_eq(hit_stop.get_scale(fighter), 0.35, 0.0001)
	hit_stop.tick(0.2)
	assert_eq(hit_stop.get_scale(fighter), 1.0, "all effects expired")


func test_hit_stop_never_touches_engine_time_scale() -> void:
	var hit_stop: Node = get_tree().root.get_node("HitStop")
	var fighter := Node.new()
	add_child_autofree(fighter)
	var targets: Array[Node] = [fighter]
	hit_stop.apply(targets, 0.0, 0.05)
	assert_eq(Engine.time_scale, 1.0)
	hit_stop.tick(1.0)
