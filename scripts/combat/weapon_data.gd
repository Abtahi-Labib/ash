## weapon_data.gd
## A weapon (katana / sword / spear) as data (CLAUDE.md section 4.8).
## Holds its moveset as a list of AttackData. The chains between attacks are
## set inside each AttackData (next_on_light / next_on_heavy).
class_name WeaponData
extends Resource

## Short id for saves and networking, e.g. "katana".
@export var weapon_id: StringName = &"katana"
@export var display_name: String = "Katana"

@export_group("Stats")
## Multiplies the speed of light attacks (higher = faster).
@export_range(0.5, 1.5, 0.01) var light_speed_mult: float = 1.0
## Multiplies blade length (reach).
@export_range(0.5, 2.0, 0.01) var reach_mult: float = 1.0
## Perfect-parry window when defending with this weapon. Same for every style.
@export_range(0.05, 0.5, 0.01, "suffix:s") var parry_window: float = 0.2
## Stamina cost of each light attack with this weapon.
@export_range(0.0, 50.0, 0.5) var light_stamina_cost: float = 8.0
## Stamina cost of each heavy attack with this weapon.
@export_range(0.0, 80.0, 0.5) var heavy_stamina_cost: float = 18.0
## Placeholder blade length in metres (only used if `model` is empty).
@export_range(0.3, 2.0, 0.01, "suffix:m") var blade_length: float = 0.9

@export_group("Reach and spacing")
## Where the cutting part starts / ends, measured from the hands along the
## weapon. Hit detection sweeps between these two points.
@export_range(0.0, 3.0, 0.01, "suffix:m") var blade_start: float = 0.17
@export_range(0.1, 3.0, 0.01, "suffix:m") var blade_end: float = 0.97
## Distance this weapon likes to fight at. Attack magnetism and the AI use it.
@export_range(0.8, 4.0, 0.05, "suffix:m") var ideal_distance: float = 1.6
## Weak up close: if the target is closer than this, damage is multiplied by
## close_range_damage_mult (spear: 1.2 m, x0.6). 0 = no penalty.
@export_range(0.0, 3.0, 0.05, "suffix:m") var close_range_distance: float = 0.0
@export_range(0.1, 1.0, 0.05) var close_range_damage_mult: float = 1.0

@export_group("Looks and sound")
## The weapon model (.glb from tools/blender/build_weapons.py): origin at the
## grip, blade pointing forward (-Z).
@export var model: PackedScene
## Sheath worn at the hip (empty = none, e.g. the spear).
@export var sheath_model: PackedScene
## How much the tip is raised in the guard stance (degrees).
@export_range(-45.0, 80.0, 1.0, "suffix:°") var guard_pitch_deg: float = 28.0
## Swing sounds for this weapon (empty = the default from the audio catalog).
@export var swing_light_sound: AudioStream
@export var swing_heavy_sound: AudioStream

@export_group("Moveset")
## Every attack of this weapon. Chains refer to these by index.
@export var attacks: Array[AttackData] = []
## Index of the first light attack (start of the light chain).
@export var light_start: int = 0
## Index of the stand-alone heavy attack.
@export var heavy_start: int = 3
## Skill-tree techniques (index in `attacks`, -1 = this weapon has none):
## Light pressed during a dodge (Wind Step).
@export var dash_attack: int = -1
## Heavy pressed in the counter window after a perfect parry (Riposte).
@export var riposte_attack: int = -1

@export_group("Finishers")
## Finishers this weapon can perform on a posture-broken opponent (min 2).
@export var finishers: Array[FinisherData] = []


func get_attack(index: int) -> AttackData:
	if index < 0 or index >= attacks.size():
		return null
	return attacks[index]
