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
## Placeholder blade length in metres before reach_mult.
@export_range(0.3, 2.0, 0.01, "suffix:m") var blade_length: float = 0.9

@export_group("Moveset")
## Every attack of this weapon. Chains refer to these by index.
@export var attacks: Array[AttackData] = []
## Index of the first light attack (start of the light chain).
@export var light_start: int = 0
## Index of the stand-alone heavy attack.
@export var heavy_start: int = 3

@export_group("Finishers")
## Finishers this weapon can perform on a posture-broken opponent (min 2).
@export var finishers: Array[FinisherData] = []


func get_attack(index: int) -> AttackData:
	if index < 0 or index >= attacks.size():
		return null
	return attacks[index]
