## combat_types.gd
## Shared combat enums and rules used by every fighter (player, AI, network).
## Each fighter has exactly ONE authoritative `state` from the State enum.
## The CANCEL TABLE below says which actions may interrupt which states.
class_name CombatTypes
extends RefCounted

## Every state a fighter can be in (CLAUDE.md section 4.2).
enum State {
	IDLE,
	MOVING,
	LIGHT_ATTACK,
	HEAVY_ATTACK,
	COMBO,
	RECOVERY,
	PARRY_WINDOW,
	BLOCKING,
	DODGING,
	HIT_STUN,
	POSTURE_BROKEN,
	FINISHER_ATTACKER,
	FINISHER_VICTIM,
	DEAD,
}

## Things a fighter can try to do.
enum Action { MOVE, LIGHT, HEAVY, PARRY, DODGE }

## Cancel table: state → actions allowed to start from it.
## Combo follow-ups (light/heavy during the combo window) are handled by the
## CombatComponent and are NOT listed here: RECOVERY only allows them inside
## the window. Example rules from the design:
##  - a light attack's recovery can be dodge-cancelled (RECOVERY → DODGE)
##  - a heavy attack's wind-up cannot be cancelled (HEAVY_ATTACK → nothing)
const CANCEL_TABLE: Dictionary = {
	State.IDLE: [Action.MOVE, Action.LIGHT, Action.HEAVY, Action.PARRY, Action.DODGE],
	State.MOVING: [Action.MOVE, Action.LIGHT, Action.HEAVY, Action.PARRY, Action.DODGE],
	State.LIGHT_ATTACK: [],
	State.HEAVY_ATTACK: [],
	State.COMBO: [],
	State.RECOVERY: [Action.DODGE],
	State.PARRY_WINDOW: [],
	State.BLOCKING: [Action.MOVE, Action.PARRY, Action.DODGE],
	State.DODGING: [],
	State.HIT_STUN: [],
	State.POSTURE_BROKEN: [],
	State.FINISHER_ATTACKER: [],
	State.FINISHER_VICTIM: [],
	State.DEAD: [],
}


## True if `action` may start while in `state`.
static func can_do(state: State, action: Action) -> bool:
	return action in (CANCEL_TABLE.get(state, []) as Array)


## True if a fighter in this state may walk / strafe from stick input.
static func can_move(state: State) -> bool:
	return can_do(state, Action.MOVE)


## True if a fighter in this state may turn freely (rotate to face input / target).
static func can_turn(state: State) -> bool:
	return can_move(state)


## True while swinging (wind-up + active), not recovery.
static func is_attacking(state: State) -> bool:
	return state == State.LIGHT_ATTACK or state == State.HEAVY_ATTACK or state == State.COMBO
