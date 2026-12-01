## combat_tuning.gd
## All tunable combat numbers in one Resource (data/combat/combat_tuning.tres).
## Change values in the Inspector, not in code.
## Movement, lock-on, health and attacks. Per-attack damage and timing live
## in each weapon's AttackData (data/weapons/*.tres).
## The perfect-parry window itself lives on the weapon (WeaponData.parry_window).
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

@export_group("Parry")
## After a parry window ends without being held into a block, the fighter is
## stuck in recovery this long and cannot parry again (anti-spam).
@export_range(0.0, 1.5, 0.01, "suffix:s") var parry_recovery: float = 0.35
## Pressing parry up to this long AFTER being hit still turns the hit into a block.
@export_range(0.0, 0.3, 0.005, "suffix:s") var late_parry_grace: float = 0.08
## Stamina lost when a parry window ends and nothing was parried.
@export_range(0.0, 50.0, 0.5) var failed_parry_stamina: float = 10.0
## How long the attacker is staggered after being perfectly parried.
@export_range(0.0, 3.0, 0.05, "suffix:s") var parry_stagger: float = 0.8
## Posture damage the attacker takes when perfectly parried.
@export_range(0.0, 100.0, 1.0) var parry_posture_damage: float = 30.0
## After a perfect parry, the next light attack within this time is a counter.
@export_range(0.0, 3.0, 0.05, "suffix:s") var counter_window: float = 1.0
## Counter attack damage multiplier.
@export_range(1.0, 3.0, 0.05) var counter_damage_mult: float = 1.5
## Counter attacks play this much faster (so they are guaranteed to land).
@export_range(1.0, 3.0, 0.05) var counter_speed_mult: float = 1.6

@export_group("Block")
## Fraction of damage removed by a block (0.6 = you take 40%).
@export_range(0.0, 1.0, 0.05) var block_damage_reduction: float = 0.6
## Stamina drained per second while holding block.
@export_range(0.0, 60.0, 0.5) var block_stamina_per_second: float = 12.0
## Walk speed while blocking (multiplier).
@export_range(0.1, 1.0, 0.05) var block_move_mult: float = 0.5
## Parry and block only work against attacks from the front, within this
## angle either side of where you face.
@export_range(10.0, 180.0, 1.0, "suffix:°") var guard_half_angle_deg: float = 100.0

@export_group("Dodge")
## Length of the dash.
@export_range(0.05, 1.0, 0.01, "suffix:s") var dodge_duration: float = 0.25
## Distance of the dash (before the style multiplier).
@export_range(0.5, 8.0, 0.1, "suffix:m") var dodge_distance: float = 3.0
## Invincible for this long from the start of the dodge.
@export_range(0.0, 1.0, 0.01, "suffix:s") var dodge_invincible_time: float = 0.15
## Recovery after the dash.
@export_range(0.0, 1.0, 0.01, "suffix:s") var dodge_recovery: float = 0.2
## Stamina cost (before the style multiplier).
@export_range(0.0, 60.0, 0.5) var dodge_stamina: float = 15.0
## Slow-motion accent when an unparryable attack is dodged at the last moment.
@export var near_miss_slowmo: bool = true

@export_group("Stamina")
@export_range(1.0, 500.0, 1.0) var max_stamina: float = 100.0
## Stamina regained per second when not acting.
@export_range(0.0, 200.0, 1.0) var stamina_regen_per_second: float = 20.0
## Regen starts this long after the last stamina use.
@export_range(0.0, 5.0, 0.05, "suffix:s") var stamina_regen_delay: float = 0.6
## At 0 stamina you cannot attack or dodge until stamina is back to this.
@export_range(0.0, 100.0, 1.0) var exhausted_recover_at: float = 30.0

@export_group("Posture")
@export_range(1.0, 500.0, 1.0) var max_posture: float = 100.0
## Posture lost per second once decay starts.
@export_range(0.0, 100.0, 0.5) var posture_decay_per_second: float = 10.0
## Posture starts to decay this long after the last posture damage.
@export_range(0.0, 10.0, 0.1, "suffix:s") var posture_decay_delay: float = 2.0
## How long a fighter is helpless after posture breaks (the finisher opening).
@export_range(0.0, 6.0, 0.1, "suffix:s") var posture_broken_time: float = 2.5

@export_group("Parry feel")
## Freeze of both fighters on a perfect parry.
@export_range(0.0, 0.3, 0.005, "suffix:s") var parry_hit_stop: float = 0.06
## Slow-motion speed after a perfect parry (only the two fighters slow down).
@export_range(0.05, 1.0, 0.05) var parry_slowmo_scale: float = 0.35
## Slow-motion duration (real seconds, after the freeze).
@export_range(0.0, 1.5, 0.01, "suffix:s") var parry_slowmo_time: float = 0.25
## Freeze on a block.
@export_range(0.0, 0.3, 0.005, "suffix:s") var block_hit_stop: float = 0.03

@export_group("Finisher")
## Finishers deal this fixed damage (fair-play cap): they only win the round
## if the victim's health reaches 0, so comebacks stay possible.
@export_range(0.0, 100.0, 1.0) var finisher_damage: float = 50.0
## The finisher prompt appears only within this distance of a broken opponent.
@export_range(0.5, 10.0, 0.1, "suffix:m") var finisher_range: float = 3.0
## Slow-mo when a normal hit ends a round (the "clean slash" kill).
@export_range(0.05, 1.0, 0.05) var kill_slowmo_scale: float = 0.25
@export_range(0.0, 3.0, 0.05, "suffix:s") var kill_slowmo_time: float = 0.9

@export_group("Match flow")
## Rounds needed to win the match (2 = best of 3).
@export_range(1, 5) var rounds_to_win: int = 2
## Round start: fighters bow, input locked.
@export_range(0.0, 6.0, 0.1, "suffix:s") var bow_time: float = 2.0
## How long "FIGHT" stays on screen.
@export_range(0.0, 3.0, 0.1, "suffix:s") var fight_text_time: float = 0.9
## Pause after a round is won before the next round starts.
@export_range(0.5, 8.0, 0.1, "suffix:s") var round_end_delay: float = 3.0

@export_group("Camera and haptics")
## Camera shake strength on a perfect parry (metres of image offset).
@export_range(0.0, 0.5, 0.005) var parry_shake_strength: float = 0.06
## Camera shake duration on a perfect parry.
@export_range(0.0, 1.0, 0.01, "suffix:s") var parry_shake_time: float = 0.15
## FOV punch on a perfect parry (negative = quick zoom in).
@export_range(-20.0, 20.0, 0.5, "suffix:°") var parry_fov_punch: float = -4.0
## FOV punch duration (in and back out).
@export_range(0.0, 1.0, 0.01, "suffix:s") var parry_fov_punch_time: float = 0.3
## Camera shake when you get hit.
@export_range(0.0, 0.5, 0.005) var hit_shake_strength: float = 0.035
## Camera shake on a block.
@export_range(0.0, 0.5, 0.005) var block_shake_strength: float = 0.02
## Camera shake when anyone's posture breaks.
@export_range(0.0, 0.5, 0.005) var posture_break_shake_strength: float = 0.08
## Phone vibration / gamepad rumble length on a perfect parry ("short pulse").
@export_range(0, 500, 5, "suffix:ms") var parry_haptic_ms: int = 45
## Vibration when you are hit ("medium").
@export_range(0, 500, 5, "suffix:ms") var hit_haptic_ms: int = 110
