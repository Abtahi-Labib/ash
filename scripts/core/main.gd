## main.gd
## Entry point of the game (res://scenes/main.tscn). Owns the currently
## loaded "screen" (arena, menu, ...) and swaps it with change_screen().
## Milestone 1: loads the flat test arena. From Milestone 9 it starts on
## the main menu instead.
class_name Main
extends Node

## The first screen loaded when the game starts.
@export var start_screen: PackedScene = preload("res://scenes/arena/arena_test_flat.tscn")

var _current_screen: Node = null


func _ready() -> void:
	change_screen(start_screen)
	print("Ash: main scene ready (", Engine.get_version_info()["string"], ", renderer: ",
		ProjectSettings.get_setting("rendering/renderer/rendering_method"), ")")


## Frees the current screen and instantiates a new one under this node.
func change_screen(scene: PackedScene) -> void:
	if _current_screen != null:
		_current_screen.queue_free()
		_current_screen = null
	if scene == null:
		push_error("Main.change_screen(): scene is null")
		return
	_current_screen = scene.instantiate()
	add_child(_current_screen)
