## customization_component.gd
## Applies a FighterProfile to a Fighter: fighting style, weapon, and the
## body's look (body type, hair, robe + colour, hat / mask, crest, weapon
## colours). Also makes varied random opponents for the AI.
class_name CustomizationComponent
extends RefCounted


## Works before or after the fighter is added to the scene.
static func apply(f: Fighter, p: FighterProfile) -> void:
	f.style = p.load_style()
	var w: WeaponData = WeaponCatalog.load_weapon(p.weapon)
	var body: PlaceholderBody = f.get_node("Body") as PlaceholderBody
	body.loadout = p
	if f.is_inside_tree() and f.body != null:
		f.set_weapon(w)
		body.apply_loadout(p)
	else:
		f.weapon = w   # the body builds itself from `loadout` and `weapon` in _ready()


## A random but tasteful opponent look (red kimono family by default).
static func random_opponent(rng: RandomNumberGenerator) -> FighterProfile:
	var catalog: CosmeticCatalog = load(PlaceholderBody.CATALOG_PATH)
	var p := FighterProfile.default_p2()
	p.display_name = ["Wanderer", "Ronin of the West", "Crimson Blade", "Silent Kasa"][rng.randi_range(0, 3)]
	p.body = &"body_a" if rng.randf() < 0.6 else &"body_b"
	p.hair = _pick(catalog, CosmeticPart.Slot.HAIR, rng)
	p.crest = _pick(catalog, CosmeticPart.Slot.CREST, rng)
	var robes: Array[StringName] = [&"robe_red_patterned", &"robe_red_patterned", &"robe_travel",
		&"robe_ronin_armor", &"robe_wanderer_fur"]
	p.robe = robes[rng.randi_range(0, robes.size() - 1)]
	p.robe_color = catalog.find(CosmeticPart.Slot.ROBE, p.robe).default_color
	var hats: Array[StringName] = [&"kasa", &"kasa", &"mask", &"none", &"headband", &"menpo"]
	p.headwear = hats[rng.randi_range(0, hats.size() - 1)]
	p.weapon = WeaponCatalog.random_id(rng)
	return p


static func _pick(catalog: CosmeticCatalog, slot: CosmeticPart.Slot, rng: RandomNumberGenerator) -> StringName:
	var list: Array[CosmeticPart] = catalog.of_slot(slot)
	return list[rng.randi_range(0, list.size() - 1)].id
