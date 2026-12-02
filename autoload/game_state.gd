## GameState (autoload)
## Holds match-wide information that must survive scene changes:
## which mode is being played, chosen AI difficulty, and the round score.
## Milestone 1: stub only. Filled in by Milestones 5, 6 and 10.
extends Node

## The game modes from CLAUDE.md section 1.
enum Mode { NONE, OFFLINE_AI, TRAINING, LAN_HOST, LAN_CLIENT }

## Emitted whenever the mode changes (menus can listen to it).
signal mode_changed(new_mode: Mode)

var mode: Mode = Mode.NONE
## 0 = Easy, 1 = Normal, 2 = Hard (matches data/ai/ai_difficulty_*.tres later).
var ai_difficulty: int = 1
## Weapon id of this device's player ("katana", "sword", "spear").
var p1_weapon: StringName = &"katana"
## Weapon id of the AI opponent; empty = pick a random one each match.
var ai_weapon: StringName = &""
## Rounds won by player 1 and player 2 in the current match (best of 3).
var round_wins: Array[int] = [0, 0]


func set_mode(new_mode: Mode) -> void:
	mode = new_mode
	mode_changed.emit(new_mode)


## Clears the score at the start of a new match.
func reset_match() -> void:
	round_wins = [0, 0]
