## scripted_controller.gd
## A controller whose input is set from code. Used by unit tests, the
## `--demo` mode of the sandbox, and later the Training mode's scripted
## attacker (CLAUDE.md section 13 "parry feel test").
class_name ScriptedController
extends FighterController

## World-space move direction to hold (length 0..1).
var move_dir: Vector3 = Vector3.ZERO
## Hold the parry button (block after the parry window).
var hold_parry: bool = false
## Buttons queued to be "just pressed" on the next tick only.
var _queued: Dictionary = {}


## Queue a one-tick button press: "light", "heavy", "parry", "dodge",
## "lock_on" or "finisher".
func press(button: String) -> void:
	_queued[button] = true


func gather_input(_fighter: Fighter) -> FighterInput:
	var input := FighterInput.new()
	input.move_dir = move_dir.limit_length(1.0)
	input.light_pressed = _queued.has("light")
	input.heavy_pressed = _queued.has("heavy")
	input.parry_pressed = _queued.has("parry")
	input.dodge_pressed = _queued.has("dodge")
	input.lock_on_pressed = _queued.has("lock_on")
	input.finisher_pressed = _queued.has("finisher")
	input.parry_held = hold_parry
	_queued.clear()
	return input
