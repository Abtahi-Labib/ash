## pause_menu.gd
## Esc / Start during a duel or Training: freezes the game (scene tree paused)
## and offers Resume, Settings and Back to Menu. Runs while paused
## (process_mode = Always). In a LAN game (Milestone 10) it must not pause the
## tree — `can_pause_tree` will be turned off there.
class_name PauseMenu
extends CanvasLayer

## Set false for online/LAN matches (the other player keeps playing).
var can_pause_tree: bool = true
## Don't open while this returns true (e.g. the victory screen is up).
## Empty by default. (Not a lambda here: a lambda in a member's initial value
## creates a reference loop that leaks scripts at exit.)
var blocked: Callable = Callable()

@onready var _box: Control = $Center
@onready var _settings: SettingsMenu = $SettingsMenu


func _ready() -> void:
	visible = false
	$Center/Box/Resume.pressed.connect(resume)
	$Center/Box/Settings.pressed.connect(_open_settings)
	$Center/Box/Menu.pressed.connect(_to_menu)
	_settings.closed.connect(func() -> void:
		_box.visible = true
		$Center/Box/Settings.grab_focus())


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause"):
		return
	if _settings.visible:
		return   # the settings screen handles its own Esc
	if visible:
		resume()
	elif not (blocked.is_valid() and blocked.call()):
		open()
	get_viewport().set_input_as_handled()


## Touch pause button: open unless blocked (victory screen ...).
func open_if_allowed() -> void:
	if not visible and not (blocked.is_valid() and blocked.call()):
		open()


func open() -> void:
	visible = true
	_box.visible = true
	if can_pause_tree:
		get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	$Center/Box/Resume.grab_focus()


func resume() -> void:
	visible = false
	get_tree().paused = false
	if DisplayServer.get_name() != "headless" and not OS.has_feature("mobile") 			and not Settings.touch_controls_enabled():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _open_settings() -> void:
	_box.visible = false
	_settings.open()


func _to_menu() -> void:
	get_tree().paused = false
	visible = false
	Screens.goto(get_tree(), &"goto_menu")
