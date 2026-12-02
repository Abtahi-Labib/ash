## screens.gd
## Switches screens (menu, duel, training, customize) by asking the Main node
## through the "main" group. Screens call Screens.goto(get_tree(), &"goto_menu")
## instead of naming the Main class, which avoids a circle of script
## references (Main preloads the menu, the menu would name Main).
class_name Screens
extends RefCounted


## method: &"goto_menu", &"goto_duel", &"goto_training" or &"goto_customize".
static func goto(tree: SceneTree, method: StringName) -> void:
	tree.call_group(&"main", method)
