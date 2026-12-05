## victory_screen.gd
## End-of-match screen: VICTORY / DEFEAT, the round score, and two buttons:
## Rematch and Back to Menu. Frees the mouse while shown.
class_name VictoryScreen
extends CanvasLayer

signal rematch_pressed
signal menu_pressed

@onready var _title: Label = $Center/Box/Title
@onready var _score: Label = $Center/Box/Score
@onready var _rematch: Button = $Center/Box/Rematch
@onready var _menu: Button = $Center/Box/Menu


func _ready() -> void:
	_rematch.pressed.connect(_on_rematch)
	_menu.pressed.connect(func() -> void: menu_pressed.emit())


## winner_index 0 = this device's player won.
func show_result(winner_index: int, wins: Array[int]) -> void:
	_title.text = "VICTORY" if winner_index == 0 else "DEFEAT"
	_title.modulate = Color.WHITE if winner_index == 0 else Color(0.75, 0.6, 0.6)
	_score.text = "%d  -  %d" % [wins[0], wins[1]]
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_rematch.grab_focus()   # gamepad / keyboard can press it right away


## Extra line under the score (skill points earned). "" hides it.
func set_reward(text: String) -> void:
	var label: Label = get_node_or_null("Center/Box/Reward")
	if label != null:
		label.text = text
		label.visible = text != ""


func hide_screen() -> void:
	visible = false


func _on_rematch() -> void:
	hide_screen()
	if DisplayServer.get_name() != "headless" and not OS.has_feature("mobile") 			and not Settings.touch_controls_enabled():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	rematch_pressed.emit()
