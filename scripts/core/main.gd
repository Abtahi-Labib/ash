## main.gd
## Entry point of the game (res://scenes/main.tscn). Owns the currently
## loaded "screen" (arena, menu, ...) and swaps it with change_screen().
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


const GROUP: StringName = &"main"


func _enter_tree() -> void:
	add_to_group(GROUP)


func goto_menu() -> void:
	change_screen(load(MENU_SCENE))


func goto_duel() -> void:
	change_screen(load(DUEL_SCENE))


func goto_training() -> void:
	change_screen(load(TRAINING_SCENE))


func goto_customize() -> void:
	change_screen(load(CUSTOMIZE_SCENE))


func _ready() -> void:
	change_screen(start_screen)
	print("Ash: main scene ready (", Engine.get_version_info()["string"], ", renderer: ",
		ProjectSettings.get_setting("rendering/renderer/rendering_method"), ")")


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
