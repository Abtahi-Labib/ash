## combat_tuning.gd
## All tunable combat numbers in one Resource (data/combat/combat_tuning.tres).
## Change values in the Inspector, not in code.
## Movement, lock-on, health and attacks. Per-attack damage and timing live
## in each weapon's AttackData (data/weapons/*.tres).
## Stamina, parry, posture and slow-mo fields are added in Milestone 4.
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

@export_group("Health")
## Starting / maximum health of every fighter (never differs by style).
@export_range(1.0, 1000.0, 1.0) var max_health: float = 100.0

@export_group("Attacks")
## A light/heavy press made slightly too early (during a swing) is remembered
## for this long and performed as soon as it is allowed. Forgiving on purpose.
@export_range(0.0, 0.5, 0.01, "suffix:s") var input_buffer_time: float = 0.15
## How fast an attacker can still turn toward the opponent during wind-up.
@export_range(0.0, 30.0, 0.5, "suffix:rad/s") var attack_tracking_turn_speed: float = 7.0
## Without lock-on, attacks auto-aim at an opponent closer than this.
@export_range(0.0, 10.0, 0.1, "suffix:m") var soft_target_range: float = 3.5
## Attack magnetism: if the opponent is further than this when you swing,
## the lunge stretches to close the gap (up to attack_magnet_max extra).
@export_range(0.5, 4.0, 0.05, "suffix:m") var attack_ideal_distance: float = 1.6
## Most extra lunge distance magnetism may add. 0 = no magnetism.
@export_range(0.0, 2.0, 0.05, "suffix:m") var attack_magnet_max: float = 0.6
## Lunge stops when this close to the opponent (no pushing through them).
@export_range(0.0, 3.0, 0.05, "suffix:m") var lunge_min_distance: float = 1.2
## Radius of the swept sphere along the blade. Bigger = more forgiving hits.
@export_range(0.01, 0.5, 0.01, "suffix:m") var blade_hit_radius: float = 0.09

## How quickly a knocked-back fighter slides to a stop.
@export_range(0.5, 60.0, 0.5, "suffix:m/s²") var knockback_deceleration: float = 8.0

@export_group("Hit feel")
## Tiny freeze of both fighters when a light hit lands (impact feel).
@export_range(0.0, 0.3, 0.005, "suffix:s") var hit_stop_light: float = 0.04
## Freeze when a heavy hit lands.
@export_range(0.0, 0.3, 0.005, "suffix:s") var hit_stop_heavy: float = 0.07
