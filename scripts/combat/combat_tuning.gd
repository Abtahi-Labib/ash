## combat_tuning.gd
## All tunable combat numbers in one Resource (data/combat/combat_tuning.tres).
## Change values in the Inspector, not in code.
## Milestone 2: movement and lock-on. Damage, stamina, parry, posture,
## hit-stop and slow-mo fields are added in Milestones 3 and 4.
class_name CombatTuning
extends Resource

@export_group("Movement")
## Base walking/running speed in metres per second (before style multiplier).
@export_range(0.5, 12.0, 0.1, "suffix:m/s") var move_speed: float = 4.2
## Speed while locked on and strafing around the opponent (before style multiplier).
@export_range(0.5, 12.0, 0.1, "suffix:m/s") var lock_on_strafe_speed: float = 3.2
## Extra slow-down when walking backwards while locked on (1 = no slow-down).
@export_range(0.3, 1.0, 0.05) var lock_on_backpedal_multiplier: float = 0.8
## How fast speed changes. Higher = snappier start and stop.
@export_range(1.0, 100.0, 0.5, "suffix:m/s²") var acceleration: float = 28.0
## How fast the fighter turns to face its move direction or its target.
@export_range(1.0, 40.0, 0.5, "suffix:rad/s") var turn_speed: float = 14.0

@export_group("Lock-on")
## Lock-on only picks targets closer than this.
@export_range(2.0, 60.0, 0.5, "suffix:m") var lock_on_range: float = 20.0
## Lock-on breaks if the target moves further than this.
@export_range(2.0, 80.0, 0.5, "suffix:m") var lock_on_break_range: float = 26.0
