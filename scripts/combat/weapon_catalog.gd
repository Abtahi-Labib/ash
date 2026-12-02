## weapon_catalog.gd
## The list of weapons a fighter can use (CLAUDE.md section 4.8) and how to
## load them by id. Data lives in data/weapons/<id>.tres.
class_name WeaponCatalog
extends RefCounted

const IDS: Array[StringName] = [&"katana", &"sword", &"spear"]


static func load_weapon(id: StringName) -> WeaponData:
	if not id in IDS:
		id = &"katana"
	return load("res://data/weapons/%s.tres" % id)


## The id after `id` in the list (wraps around) — for "next weapon" buttons.
static func next_id(id: StringName) -> StringName:
	var i: int = IDS.find(id)
	return IDS[(i + 1) % IDS.size()]


static func random_id(rng: RandomNumberGenerator) -> StringName:
	return IDS[rng.randi_range(0, IDS.size() - 1)]
