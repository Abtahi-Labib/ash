## fighter_controller.gd
## Base class for anything that drives a Fighter: the local player,
## the AI (Milestone 6) or a remote network player (Milestone 10).
## The fighter calls gather_input() once per physics tick.
class_name FighterController
extends Node


## Returns this tick's input for the given fighter. Base class: no input.
func gather_input(_fighter: Fighter) -> FighterInput:
	return FighterInput.empty()
