## main_menu.gd
## Temporary launcher menu: Duel vs AI (Easy / Normal / Hard), Training, Quit.
## The real main menu (arena background, difficulty, LAN, customize, settings)
## replaces this in Milestone 9.
class_name MainMenu
extends Control


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	$Center/Box/DuelEasy.pressed.connect(_on_duel.bind(0))
	$Center/Box/Duel.pressed.connect(_on_duel.bind(1))
	$Center/Box/DuelHard.pressed.connect(_on_duel.bind(2))
	$Center/Box/Training.pressed.connect(_on_training)
	$Center/Box/Weapon.pressed.connect(_on_weapon)
	_update_weapon_label()
	$Center/Box/Quit.pressed.connect(func() -> void: get_tree().quit())
	$Center/Box/Duel.grab_focus()   # gamepad / keyboard ready


func _on_duel(level: int) -> void:
	GameState.ai_difficulty = level
	GameState.set_mode(GameState.Mode.OFFLINE_AI)
	if Main.instance != null:
		Main.instance.goto_duel()


func _on_weapon() -> void:
	GameState.p1_weapon = WeaponCatalog.next_id(GameState.p1_weapon)
	_update_weapon_label()


func _update_weapon_label() -> void:
	$Center/Box/Weapon.text = "Weapon: %s" % WeaponCatalog.load_weapon(GameState.p1_weapon).display_name


func _on_training() -> void:
	GameState.set_mode(GameState.Mode.TRAINING)
	if Main.instance != null:
		Main.instance.goto_training()
