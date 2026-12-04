## fighter_input.gd
## One physics tick of "virtual input" for a fighter. The human player,
## the AI and (later) the network all produce this same object, so the
## fighter never knows or cares who is controlling it.
class_name FighterInput
extends RefCounted

## Desired move direction in WORLD space, flat (y = 0), length 0..1.
var move_dir: Vector3 = Vector3.ZERO
## Button presses this tick ("just pressed").
var light_pressed: bool = false
var heavy_pressed: bool = false
var parry_pressed: bool = false
var dodge_pressed: bool = false
var lock_on_pressed: bool = false
var finisher_pressed: bool = false
## Held buttons.
var parry_held: bool = false
## Network only: how many real seconds BEFORE this tick the parry button was
## really pressed (the press travelled over the network). 0 for local input.
## The server only trusts this up to the latency allowance (NetTypes).
var parry_press_age: float = 0.0


## A fresh "no input" object (used for dummies and while input is locked).
static func empty() -> FighterInput:
	return FighterInput.new()
