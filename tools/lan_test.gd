## lan_test.gd
## Launcher for the two-instance LAN test (CLAUDE.md section 13). Run with:
##   godot --headless --path . -s tools/lan_test.gd -- host 80
##   godot --headless --path . -s tools/lan_test.gd -- client 60
## (or tools/run_lan_test.sh). The real logic is tools/lan_test_driver.gd; it
## is loaded at runtime because a -s script is compiled before the autoloads
## exist, and the game scripts need them.
extends SceneTree


func _initialize() -> void:
	root.add_child.call_deferred(load("res://tools/lan_test_driver.gd").new())
