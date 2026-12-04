## net_remote_controller.gd
## LAN HOST only: drives the opponent's fighter from the messages the other
## device sends (stick + parry held every tick, button presses with a time).
## To the fighter it looks exactly like a player or AI controller.
##
## Parry fairness (CLAUDE.md section 9): a press carries the moment it was
## pressed on the HOST's clock. That claim is only trusted as far back as the
## latency allowance (ping/2, max 60 ms) — see NetTypes.clamp_press_time.
## The fighter then judges the parry as if it was pressed at that moment.
class_name NetRemoteController
extends FighterController

## Stop queueing presses past this many in one tick (a flood is ignored).
const MAX_QUEUED: int = 8

## Latest stick direction from the other device (world space, flat).
var move_dir: Vector3 = Vector3.ZERO
var parry_held: bool = false
## Presses waiting for the next physics tick: {"button": String, "at": float}
## where "at" = host clock time it was really pressed (already clamped).
var _presses: Array[Dictionary] = []


## The other device's stick (x, z) and parry button, sent every tick.
func on_input(move: Vector2, held: bool) -> void:
	if not (is_finite(move.x) and is_finite(move.y)):
		return
	move_dir = Vector3(move.x, 0.0, move.y).limit_length(1.0)
	parry_held = held


## A button press. claimed_at = when the client says it pressed (host clock),
## now = host clock on arrival, allowance = how far back we believe it.
func on_press(button: String, claimed_at: float, now: float, allowance: float) -> void:
	if not button in NetTypes.PRESS_BUTTONS or _presses.size() >= MAX_QUEUED:
		return
	_presses.append({"button": button, "at": NetTypes.clamp_press_time(claimed_at, now, allowance)})
	if button == "parry":
		parry_held = true   # the held state may arrive a tick later (unreliable channel)


## Builds this tick's input. `now` is the host clock (tests pass their own).
func build_input(now: float) -> FighterInput:
	var input := FighterInput.new()
	input.move_dir = move_dir
	input.parry_held = parry_held
	for p: Dictionary in _presses:
		match String(p["button"]):
			"light": input.light_pressed = true
			"heavy": input.heavy_pressed = true
			"dodge": input.dodge_pressed = true
			"lock_on": input.lock_on_pressed = true
			"finisher": input.finisher_pressed = true
			"parry":
				input.parry_pressed = true
				input.parry_press_age = maxf(now - float(p["at"]), 0.0)
	_presses.clear()
	return input


func gather_input(_fighter: Fighter) -> FighterInput:
	return build_input(SessionManager.net_time())
