## cosmetic_catalog.gd
## Everything the customise screen can offer (CLAUDE.md section 5):
## body types, hair (4+), robes (3+), hat / mask / none, clan crests (4+),
## plus colour presets for robes, weapon handles and sheaths.
## data/cosmetics/cosmetic_catalog.tres — built by tools/build_cosmetic_catalog.gd.
class_name CosmeticCatalog
extends Resource

@export var parts: Array[CosmeticPart] = []
@export var robe_color_presets: Array[Color] = []
@export var handle_color_presets: Array[Color] = []
@export var sheath_color_presets: Array[Color] = []


## All parts of one slot, in catalog order.
func of_slot(slot: CosmeticPart.Slot) -> Array[CosmeticPart]:
	var out: Array[CosmeticPart] = []
	for p: CosmeticPart in parts:
		if p.slot == slot:
			out.append(p)
	return out


## The part with this id in this slot, or the slot's first part.
func find(slot: CosmeticPart.Slot, id: StringName) -> CosmeticPart:
	var list: Array[CosmeticPart] = of_slot(slot)
	for p: CosmeticPart in list:
		if p.id == id:
			return p
	return list[0] if not list.is_empty() else null


## The id after `id` in that slot (wraps) — for "<" ">" buttons. step = +1 / -1.
func step_id(slot: CosmeticPart.Slot, id: StringName, step: int) -> StringName:
	var list: Array[CosmeticPart] = of_slot(slot)
	if list.is_empty():
		return id
	var i: int = 0
	for k: int in list.size():
		if list[k].id == id:
			i = k
	return list[posmod(i + step, list.size())].id
