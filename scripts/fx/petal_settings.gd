## petal_settings.gd
## Tuning for the sakura petal system (CLAUDE.md section 6).
## data/petals/petals_high.tres (PC) and petals_low.tres (Android / Low).
class_name PetalSettings
extends Resource

@export_group("Budget")
## Petals flying in the air at once (High ~1500, Low 250-350).
@export_range(0, 4000) var max_airborne: int = 1500
## Flat petals lying on the stones (one draw call, never updated).
@export_range(0, 20000) var ground_count: int = 4000
## Update every Nth frame (1 = every frame). Low uses 2.
@export_range(1, 4) var update_every: int = 1

@export_group("Falling")
## Box around the ring where petals fall (half size, metres).
@export var area_half_extents: Vector3 = Vector3(16.0, 7.0, 14.0)
## Height where new petals appear above the ground.
@export_range(1.0, 20.0, 0.1, "suffix:m") var spawn_height: float = 9.0
@export_range(0.1, 3.0, 0.05, "suffix:m/s") var fall_speed_min: float = 0.6
@export_range(0.1, 3.0, 0.05, "suffix:m/s") var fall_speed_max: float = 1.0
## Petal size (metres).
@export_range(0.01, 0.2, 0.005) var petal_size: float = 0.05

@export_group("Wind")
## Average wind (world direction, m/s). Its direction slowly shifts over time.
@export var base_wind: Vector3 = Vector3(0.9, 0.0, 0.35)
## How far the wind direction drifts (radians) — driven by FastNoiseLite.
@export_range(0.0, 3.14, 0.01) var wind_direction_wander: float = 0.9
## Swirly sideways motion so petals never fall straight.
@export_range(0.0, 3.0, 0.05) var turbulence: float = 0.7
## How quickly petals follow the wind (higher = lighter petals).
@export_range(0.1, 10.0, 0.1) var drag: float = 1.6

@export_group("Disturbance by fighters")
## Petals closer than this to a moving fighter or a swinging sword are pushed.
@export_range(0.5, 6.0, 0.1, "suffix:m") var disturb_radius: float = 2.5
## Push strength from fighters' bodies.
@export_range(0.0, 20.0, 0.1) var body_push: float = 4.0
## Swirl strength from sword swings.
@export_range(0.0, 40.0, 0.5) var sword_swirl: float = 9.0
## Petals spawned per metre of sword-tip travel during active frames.
@export_range(0.0, 30.0, 0.5) var trail_per_metre: float = 6.0
## Petals kicked up from the ground per metre a fighter runs / dodges.
@export_range(0.0, 30.0, 0.5) var kick_per_metre: float = 2.0
## Extra kick-up multiplier while dodging (the dodge trail).
@export_range(1.0, 10.0, 0.5) var dodge_kick_mult: float = 4.0

@export_group("Parry burst")
## Petals thrown out radially by a perfect parry.
@export_range(0, 400) var burst_count: int = 90
@export_range(0.0, 20.0, 0.5, "suffix:m/s") var burst_speed: float = 6.0
