## combat_types.gd
## Shared combat enums and rules used by every fighter (player, AI, network).
## Each fighter has exactly ONE authoritative `state` from the State enum.
## Milestone 2: states + movement rules. The cancel table is added in Milestone 3.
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


## True if a fighter in this state may walk / strafe from stick input.
static func can_move(state: State) -> bool:
	return state == State.IDLE or state == State.MOVING or state == State.BLOCKING


## True if a fighter in this state may turn freely (rotate to face input / target).
static func can_turn(state: State) -> bool:
	return can_move(state)
