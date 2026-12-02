## cosmetic_part.gd
## One option in the customisation catalog: a hair style, robe, hat/mask,
## clan crest or body type. Until real art exists, `mesh` is empty and the
## placeholder body builds the part from shapes using `id`. Later, assign a
## Mesh (skinned to the shared skeleton) and Material here — no code change.
class_name CosmeticPart
extends Resource

enum Slot { BODY, HAIR, ROBE, HEADWEAR, CREST }

@export var id: StringName = &""
@export var display_name: String = ""
@export var slot: Slot = Slot.HAIR
## Real model part (optional). Empty = placeholder shapes.
@export var mesh: Mesh
@export var material: Material
## Crests: the emblem image (white on transparent).
@export var texture: Texture2D
## Robes: the colour this robe starts with (the player can change it).
@export var default_color: Color = Color.WHITE
