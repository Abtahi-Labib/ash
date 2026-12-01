## main.gd
## Entry point of the game (res://scenes/main.tscn). Owns the currently
## loaded "screen" (arena, menu, ...) and swaps it with change_screen().
## Starts on the main menu (a simple launcher until the real menu in Milestone 9).
## Other scripts switch screens through Main.instance (goto_menu, goto_duel, ...).
class_name Main
extends Node

const MENU_SCENE: String = "res://scenes/menu/main_menu.tscn"
const DUEL_SCENE: String = "res://scenes/duel.tscn"
const TRAINING_SCENE: String = "res://scenes/test/duel_sandbox.tscn"

## The running Main node (there is only one).
static var instance: Main = null

## The first screen loaded when the game starts.
@export var start_screen: PackedScene = preload("res://scenes/menu/main_menu.tscn")

var _current_screen: Node = null


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


func goto_menu() -> void:
	change_screen(load(MENU_SCENE))


func goto_duel() -> void:
	change_screen(load(DUEL_SCENE))


func goto_training() -> void:
	change_screen(load(TRAINING_SCENE))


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
