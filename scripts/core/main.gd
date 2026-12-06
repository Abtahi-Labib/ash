## main.gd
## Entry point of the game (res://scenes/main.tscn). Owns the currently
## loaded "screen" (arena, menu, ...) and swaps it with change_screen().
## goto_*() switch behind a loading screen (LoadingScreen: start-screen art,
## spinner, a tip) while the next scene loads.
## Starts on the main menu.
## Other scripts switch screens with Screens.goto(get_tree(), &"goto_menu") —
## through the "main" group, so no script has to name this class (naming it
## from the menus created a circle of script references that leaked at exit).
class_name Main
extends Node

const MENU_SCENE: String = "res://scenes/menu/main_menu.tscn"
const DUEL_SCENE: String = "res://scenes/duel.tscn"
const TRAINING_SCENE: String = "res://scenes/test/duel_sandbox.tscn"
const CUSTOMIZE_SCENE: String = "res://scenes/menu/customize.tscn"

## The first screen loaded when the game starts.
@export var start_screen: PackedScene = preload("res://scenes/menu/main_menu.tscn")

var _current_screen: Node = null
var _loading: LoadingScreen = null


const GROUP: StringName = &"main"


func _enter_tree() -> void:
	add_to_group(GROUP)


func goto_menu() -> void:
	_switch(MENU_SCENE)


func goto_duel() -> void:
	_switch(DUEL_SCENE)


func goto_training() -> void:
	_switch(TRAINING_SCENE)


func goto_customize() -> void:
	_switch(CUSTOMIZE_SCENE)


## Shows the loading screen, loads the scene behind it, then swaps.
func _switch(path: String) -> void:
	if _loading.is_busy():
		return   # already switching (e.g. a double click)
	_loading.load_scene(path, change_screen)


## The loading screen (true while it is showing).
func is_loading() -> bool:
	return _loading != null and _loading.is_busy()


func _ready() -> void:
	_loading = LoadingScreen.new()
	_loading.name = "LoadingScreen"
	add_child(_loading)
	change_screen(start_screen)
	print("Ash: main scene ready (", Engine.get_version_info()["string"], ", renderer: ",
		ProjectSettings.get_setting("rendering/renderer/rendering_method"), ")")


## Android back button / gesture: behaves like Esc (pause, close a screen).
## (project setting application/config/quit_on_go_back is off, so it never
## just quits in the middle of a duel.)
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		for pressed: bool in [true, false]:
			var esc := InputEventKey.new()
			esc.keycode = KEY_ESCAPE
			esc.physical_keycode = KEY_ESCAPE
			esc.pressed = pressed
			Input.parse_input_event(esc)


## Frees the current screen and instantiates a new one under this node.
func change_screen(scene: PackedScene) -> void:
	if _current_screen != null:
		_current_screen.queue_free()
		_current_screen = null
	HitStop.clear_all()  # no slow-mo carried over into the next screen
	if scene == null:
		push_error("Main.change_screen(): scene is null")
		return
	_current_screen = scene.instantiate()
	add_child(_current_screen)
