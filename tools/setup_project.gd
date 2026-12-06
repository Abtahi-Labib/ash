## setup_project.gd
## One-shot tool that writes the Input Map, autoloads, audio bus layout and
## a few platform settings into project.godot. Safe to run again: it only
## overwrites the entries it owns.
##
## Run from the project folder:
##   godot --headless --path . -s tools/setup_project.gd
extends SceneTree


func _init() -> void:
	_setup_input_map()
	_setup_autoloads()
	_setup_platform()
	_setup_audio_buses()
	var err: Error = ProjectSettings.save()
	print("setup_project: ProjectSettings.save() -> ", error_string(err))
	quit(0 if err == OK else 1)


# ---------------------------------------------------------------- input map

func _key(physical: Key, shift: bool = false) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = physical
	e.shift_pressed = shift
	return e


func _mouse(button: MouseButton, shift: bool = false) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.shift_pressed = shift
	return e


func _joy_button(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	return e


func _joy_axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	return e


func _action(name: String, events: Array, deadzone: float = 0.2) -> void:
	for e: InputEvent in events:
		e.device = -1 # -1 = any device (any keyboard, any gamepad), like the editor does.
	ProjectSettings.set_setting("input/" + name, {"deadzone": deadzone, "events": events})


func _setup_input_map() -> void:
	# Movement: WASD + left stick (CLAUDE.md 7.2)
	_action("move_forward", [_key(KEY_W), _joy_axis(JOY_AXIS_LEFT_Y, -1.0)])
	_action("move_back", [_key(KEY_S), _joy_axis(JOY_AXIS_LEFT_Y, 1.0)])
	_action("move_left", [_key(KEY_A), _joy_axis(JOY_AXIS_LEFT_X, -1.0)])
	_action("move_right", [_key(KEY_D), _joy_axis(JOY_AXIS_LEFT_X, 1.0)])
	# Camera look on the right stick (mouse look is read as mouse motion).
	_action("look_left", [_joy_axis(JOY_AXIS_RIGHT_X, -1.0)])
	_action("look_right", [_joy_axis(JOY_AXIS_RIGHT_X, 1.0)])
	_action("look_up", [_joy_axis(JOY_AXIS_RIGHT_Y, -1.0)])
	_action("look_down", [_joy_axis(JOY_AXIS_RIGHT_Y, 1.0)])
	# Combat. Note: Shift+LMB also matches attack_light, so the player
	# controller must check attack_heavy first.
	_action("attack_light", [_mouse(MOUSE_BUTTON_LEFT), _joy_button(JOY_BUTTON_X)])
	_action("attack_heavy", [_key(KEY_E), _mouse(MOUSE_BUTTON_LEFT, true), _joy_button(JOY_BUTTON_Y)])
	_action("parry", [_mouse(MOUSE_BUTTON_RIGHT), _joy_button(JOY_BUTTON_LEFT_SHOULDER)])
	_action("dodge", [_key(KEY_SPACE), _joy_button(JOY_BUTTON_B)])
	_action("lock_on", [_key(KEY_Q), _joy_button(JOY_BUTTON_RIGHT_STICK)])
	_action("finisher", [_key(KEY_F), _joy_button(JOY_BUTTON_RIGHT_SHOULDER)])
	_action("pause", [_key(KEY_ESCAPE), _joy_button(JOY_BUTTON_START)])
	_action("debug_overlay", [_key(KEY_F3)])
	# Training mode: change what the dummy does.
	_action("training_cycle_dummy", [_key(KEY_T), _joy_button(JOY_BUTTON_BACK)])
	_action("training_cycle_weapon", [_key(KEY_G)])


# ---------------------------------------------------------------- autoloads

func _setup_autoloads() -> void:
	# The "*" prefix means "enabled as a singleton node".
	var autoloads: Array[Array] = [
		["GameState", "res://autoload/game_state.gd"],
		["Settings", "res://autoload/settings.gd"],
		["SaveManager", "res://autoload/save_manager.gd"],
		["AudioDirector", "res://autoload/audio_director.gd"],
		["SessionManager", "res://autoload/session_manager.gd"],
		["HitStop", "res://autoload/hit_stop.gd"],
	]
	for entry: Array in autoloads:
		ProjectSettings.set_setting("autoload/" + entry[0], "*" + entry[1])


# ---------------------------------------------------------------- platform

func _setup_platform() -> void:
	ProjectSettings.set_setting("application/run/main_scene", "res://scenes/main.tscn")
	# Logo and start screen (made by tools/make_branding.gd).
	ProjectSettings.set_setting("application/config/icon", "res://icon.png")
	ProjectSettings.set_setting("application/boot_splash/image", "res://assets/ui/branding/splash.png")
	ProjectSettings.set_setting("application/boot_splash/bg_color", Color(0.93, 0.87, 0.78))
	ProjectSettings.set_setting("application/boot_splash/minimum_display_time", 1200)
	# Landscape only on phones. 4 = DisplayServer.SCREEN_SENSOR_LANDSCAPE
	# (either landscape side, never portrait).
	ProjectSettings.set_setting("display/window/handheld/orientation",
		DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	# Smooth rendering of physics-driven fighters at any frame rate
	# (cameras read get_global_transform_interpolated()).
	ProjectSettings.set_setting("physics/common/physics_interpolation", true)
	# Physics layer names (shown in the Inspector instead of plain numbers).
	ProjectSettings.set_setting("layer_names/3d_physics/layer_1", "world")
	ProjectSettings.set_setting("layer_names/3d_physics/layer_2", "fighters")
	ProjectSettings.set_setting("layer_names/3d_physics/layer_3", "arena_bounds")
	# ETC2/ASTC texture compression for Android (CLAUDE.md section 11).
	ProjectSettings.set_setting("rendering/textures/vram_compression/import_etc2_astc", true)
	# Enable the GUT editor plugin (test runner panel in the editor).
	ProjectSettings.set_setting("editor_plugins/enabled",
		PackedStringArray(["res://addons/gut/plugin.cfg"]))


# ---------------------------------------------------------------- audio

func _setup_audio_buses() -> void:
	var path: String = "res://default_bus_layout.tres"
	# Bus 0 is always Master. Add Music, SFX and UI, all sending to Master.
	for bus_name: String in ["Music", "SFX", "UI"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx: int = AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
	var layout: AudioBusLayout = AudioServer.generate_bus_layout()
	var err: Error = ResourceSaver.save(layout, path)
	print("setup_project: saved ", path, " -> ", error_string(err))
	ProjectSettings.set_setting("audio/buses/default_bus_layout", path)
