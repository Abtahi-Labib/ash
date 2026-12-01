## fighting_style.gd
## A fighting style as data (CLAUDE.md section 4.9): "Ronin" (grounded, heavy)
## and "Kage" (light, agile). Styles never change the parry window or max health.
## Milestone 2: stat multipliers. Animation lists are added once real
## animations exist (see docs/ASSETS_NEEDED.md).
class_name FightingStyle
extends Resource

## Short id used in save files and network sync, e.g. "ronin".
@export var style_id: StringName = &"ronin"
## Name shown in menus.
@export var display_name: String = "Ronin"

@export_group("Stat multipliers")
## Multiplies walk / strafe speed.
@export_range(0.5, 1.5, 0.01) var move_speed_mult: float = 1.0
## Multiplies light-attack animation speed (higher = faster attacks).
@export_range(0.5, 1.5, 0.01) var light_attack_speed_mult: float = 1.0
## Multiplies heavy-attack damage.
@export_range(0.5, 1.5, 0.01) var heavy_damage_mult: float = 1.0
## Multiplies dodge distance.
@export_range(0.5, 1.5, 0.01) var dodge_distance_mult: float = 1.0
## Multiplies the stamina cost of a dodge.
@export_range(0.5, 1.5, 0.01) var dodge_stamina_mult: float = 1.0
## Multiplies posture damage dealt to the opponent.
@export_range(0.5, 1.5, 0.01) var posture_damage_mult: float = 1.0

@export_group("Placeholder animation feel")
## Until real Kage animations exist, procedural motion is played at this speed.
@export_range(0.5, 2.0, 0.01) var placeholder_anim_speed: float = 1.0
## How low the placeholder body crouches into its stance (metres).
@export_range(0.0, 0.3, 0.01) var placeholder_stance_drop: float = 0.06
