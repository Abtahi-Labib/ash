## attack_data.gd
## One attack of a weapon's moveset (e.g. "Light 1", "Heavy").
## Timing is startup → active (blade can hit) → recovery, in seconds.
## Until real animations exist, these numbers also drive a procedural swing
## of the placeholder arms (swing_from → swing_to).
## Later, AnimationPlayer method-call tracks can call the same
## open_hit_window()/close_hit_window()/open_combo_window() functions instead.
class_name AttackData
extends Resource

enum Kind { LIGHT, HEAVY }

## Short id for debugging and networking, e.g. "katana_l1".
@export var id: StringName = &""
## Shown in the Training readout.
@export var display_name: String = ""
@export var kind: Kind = Kind.LIGHT

@export_group("Timing (seconds)")
## Wind-up before the blade becomes dangerous. This is what the opponent reads.
@export_range(0.02, 1.5, 0.01, "suffix:s") var startup: float = 0.22
## Time the blade can hit.
@export_range(0.02, 1.0, 0.01, "suffix:s") var active: float = 0.12
## Time after the swing before you can act freely again (you are punishable here).
@export_range(0.02, 1.5, 0.01, "suffix:s") var recovery: float = 0.3
## Combo window opens this many seconds after the attack starts.
@export_range(0.0, 3.0, 0.01, "suffix:s") var combo_window_open: float = 0.34
## Combo window closes this many seconds after the attack starts.
## Pressing the next attack inside the window continues the chain.
@export_range(0.0, 3.0, 0.01, "suffix:s") var combo_window_close: float = 0.64

@export_group("Damage")
## Health damage on a clean hit.
@export_range(0.0, 100.0, 0.5) var damage: float = 10.0
## Posture damage the defender takes when blocking this attack.
@export_range(0.0, 100.0, 0.5) var posture_damage: float = 8.0
## How long the victim is stunned after being hit.
@export_range(0.0, 2.0, 0.01, "suffix:s") var hit_stun: float = 0.35
## Push-back speed given to the victim.
@export_range(0.0, 10.0, 0.1, "suffix:m/s") var knockback: float = 1.5
## Cannot be parried or blocked, only dodged. The blade glows red during the wind-up.
@export var unparryable: bool = false

@export_group("Chain")
## Index (in the weapon's attack list) of the attack that follows when Light
## is pressed in the combo window. -1 = chain ends.
@export var next_on_light: int = -1
## Same, for Heavy. -1 = chain ends.
@export var next_on_heavy: int = -1
## Skill-tree technique needed to use this attack (empty = everyone can).
## See data/skills/skill_tree.tres.
@export var requires_skill: StringName = &""

@export_group("Motion")
## How far the fighter steps forward during the swing.
@export_range(0.0, 2.0, 0.01, "suffix:m") var lunge_distance: float = 0.35
## Thrust: how far (metres) the arms push forward during the active frames
## (spear stabs). 0 = a pure swing.
@export_range(0.0, 1.0, 0.01, "suffix:m") var thrust_distance: float = 0.0
## Placeholder swing: arms rotation (degrees, X = raise, Y = side, Z = tilt)
## at the end of the wind-up.
@export var swing_from: Vector3 = Vector3(30, -75, -20)
## Placeholder swing: arms rotation at the end of the active window.
@export var swing_to: Vector3 = Vector3(-25, 75, 20)


func total_time() -> float:
	return startup + active + recovery


func is_heavy() -> bool:
	return kind == Kind.HEAVY
