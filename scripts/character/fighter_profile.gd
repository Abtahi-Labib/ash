## fighter_profile.gd
## A fighter's loadout: look, fighting style and weapon. The player's own is
## saved to user://profile.tres (slot "AshProfile") by SaveManager, and in LAN
## games it is sent to the opponent (Milestone 10).
## Parts are referenced by id (see data/cosmetics/cosmetic_catalog.tres).
class_name FighterProfile
extends Resource

@export var display_name: String = "Ronin"
## "body_a" (masculine build) or "body_b" (feminine build). Cosmetic only.
@export var body: StringName = &"body_a"
## Fighting style. If style_follows_body, it is set from the body type
## (Body A → Ronin, Body B → Kage) but it is its own field.
@export var style_id: StringName = &"ronin"
@export var style_follows_body: bool = true
@export var hair: StringName = &"topknot"
@export var robe: StringName = &"robe_black_torn"
@export var robe_color: Color = Color(0.07, 0.07, 0.08)
@export var headwear: StringName = &"none"
@export var crest: StringName = &"crest_sakura"
@export var crest_color: Color = Color(0.95, 0.95, 0.92)
@export var handle_color: Color = Color(0.07, 0.05, 0.05)
@export var sheath_color: Color = Color(0.05, 0.04, 0.04)
@export var weapon: StringName = &"katana"


## Style id that should be used (follows the body unless decoupled).
func resolved_style_id() -> StringName:
	if style_follows_body:
		return &"kage" if body == &"body_b" else &"ronin"
	return style_id


func load_style() -> FightingStyle:
	return load("res://data/styles/%s.tres" % resolved_style_id())


## Player 1's look from the concept art: black torn robe, topknot, white crest.
static func default_p1() -> FighterProfile:
	return FighterProfile.new()


## Player 2's look: red patterned kimono with a straw kasa.
static func default_p2() -> FighterProfile:
	var p := FighterProfile.new()
	p.display_name = "Wanderer"
	p.robe = &"robe_red_patterned"
	p.robe_color = Color(0.62, 0.08, 0.07)
	p.headwear = &"kasa"
	p.hair = &"short_crop"
	p.crest = &"crest_tomoe"
	p.crest_color = Color(0.98, 0.9, 0.7)
	p.sheath_color = Color(0.35, 0.05, 0.04)
	return p


## Plain dictionary (for networking in Milestone 10).
func to_dict() -> Dictionary:
	return {
		"display_name": display_name, "body": body, "style_id": style_id,
		"style_follows_body": style_follows_body, "hair": hair, "robe": robe,
		"robe_color": robe_color, "headwear": headwear, "crest": crest,
		"crest_color": crest_color, "handle_color": handle_color,
		"sheath_color": sheath_color, "weapon": weapon,
	}


## A profile received from the other device. Only known fields with the right
## type are copied, the name is shortened, and unknown part / weapon ids fall
## back to the defaults — the other device can't break our game with bad data.
static func from_network(d: Dictionary) -> FighterProfile:
	var p := FighterProfile.new()
	var reference: Dictionary = p.to_dict()
	for key: String in reference.keys():
		if not d.has(key):
			continue
		var value: Variant = d[key]
		var want: int = typeof(reference[key])
		if want == TYPE_STRING_NAME and value is String:
			value = StringName(value)
		if typeof(value) != want:
			continue
		p.set(key, value)
	p.display_name = p.display_name.strip_edges().left(16)
	if p.display_name == "":
		p.display_name = "Opponent"
	if p.body != &"body_a" and p.body != &"body_b":
		p.body = &"body_a"
	if not p.style_id in [&"ronin", &"kage"]:
		p.style_id = &"ronin"
	# (Checked against the data folder, not WeaponCatalog: naming WeaponCatalog
	# here creates a script reference loop that leaks at exit.)
	if not String(p.weapon).is_valid_identifier() \
			or not ResourceLoader.exists("res://data/weapons/%s.tres" % p.weapon):
		p.weapon = &"katana"
	return p


static func from_dict(d: Dictionary) -> FighterProfile:
	var p := FighterProfile.new()
	for key: String in d.keys():
		if key in p:
			p.set(key, d[key])
	return p
