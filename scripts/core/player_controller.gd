## player_controller.gd
## Turns keyboard / mouse / gamepad input (Project Settings → Input Map)
## into a FighterInput for the local player. Movement is relative to the
## camera, so "forward" always means "into the screen".
## Also captures the mouse while playing (the pause menu frees it; clicking
## the game window captures it again). On phones the on-screen TouchControls
## add their stick and buttons to the same input.
class_name PlayerController
extends FighterController

## The camera whose facing defines "forward". Set by whoever spawns the player.
var camera: FighterCamera = null


func _ready() -> void:
	_capture_mouse()


func gather_input(fighter: Fighter) -> FighterInput:
	var input := FighterInput.new()
	# Gameplay input is ignored while the mouse is free (e.g. after Esc on PC).
	if not _is_playing():
		return input
	var stick: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	input.move_dir = camera_relative_move(stick, movement_yaw(fighter, camera))
	# Heavy first: Shift+LMB also matches attack_light (see tools/setup_project.gd).
	input.heavy_pressed = Input.is_action_just_pressed("attack_heavy")
	input.light_pressed = Input.is_action_just_pressed("attack_light") and not input.heavy_pressed
	input.parry_pressed = Input.is_action_just_pressed("parry")
	input.parry_held = Input.is_action_pressed("parry")
	input.dodge_pressed = Input.is_action_just_pressed("dodge")
	input.lock_on_pressed = Input.is_action_just_pressed("lock_on")
	input.finisher_pressed = Input.is_action_just_pressed("finisher")
	var touch: TouchControls = get_tree().get_first_node_in_group(TouchControls.GROUP) as TouchControls
	if touch != null:
		touch.fill_input(input, movement_yaw(fighter, camera))
	return input


## Which yaw "forward" means for movement. Locked on: straight at the
## opponent, so left/right strafe in a clean circle around them (the camera
## sits off to the side and would make strafing spiral inward). Otherwise:
## the camera's yaw.
static func movement_yaw(fighter: Fighter, cam: FighterCamera) -> float:
	if fighter != null and fighter.lock_on.is_locked():
		var to_target: Vector3 = fighter.lock_on.target.global_position - fighter.global_position
		to_target.y = 0.0
		if to_target.length_squared() > 0.0001:
			return Fighter.yaw_from_direction(to_target.normalized())
	return cam.get_yaw() if cam != null else 0.0


## Converts a stick vector (x = right, y = back, like Input.get_vector) into a
## flat world direction, using the camera's yaw (radians around Y).
## Pure function so it can be unit tested.
static func camera_relative_move(stick: Vector2, camera_yaw: float) -> Vector3:
	var basis := Basis(Vector3.UP, camera_yaw)
	var forward: Vector3 = -basis.z   # where the camera looks, flattened
	var right: Vector3 = basis.x
	var dir: Vector3 = right * stick.x + forward * -stick.y
	dir.y = 0.0
	return dir.limit_length(1.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not _is_playing():
		_capture_mouse()
		get_viewport().set_input_as_handled() # don't attack with the "click to play" click


func _is_playing() -> bool:
	# On phones / headless runs there is no mouse to capture: always playing.
	if not _uses_mouse_capture():
		return true
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _capture_mouse() -> void:
	if _uses_mouse_capture():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _uses_mouse_capture() -> bool:
	return DisplayServer.get_name() != "headless" and not OS.has_feature("mobile") 		and not Settings.touch_controls_enabled()
