## build_cosmetic_catalog.gd
## Writes data/cosmetics/cosmetic_catalog.tres: body types, hair styles, robes,
## hats / masks, clan crests and colour presets. Won't overwrite unless
## -- --force (your Inspector edits are safe).
##   godot --headless --path . -s tools/build_cosmetic_catalog.gd
extends SceneTree

const OUT: String = "res://data/cosmetics/cosmetic_catalog.tres"
const TEX: String = "res://assets/arena/textures/"


func _init() -> void:
	if ResourceLoader.exists(OUT) and not "--force" in OS.get_cmdline_user_args():
		print("build_cosmetic_catalog: exists, use -- --force to overwrite")
		quit(0)
		return
	var c := CosmeticCatalog.new()
	var S := CosmeticPart.Slot
	_part(c, &"body_a", "Body A (Ronin)", S.BODY)
	_part(c, &"body_b", "Body B (Kage)", S.BODY)
	_part(c, &"topknot", "Topknot", S.HAIR)
	_part(c, &"long_tail", "Long tail", S.HAIR)
	_part(c, &"short_crop", "Short crop", S.HAIR)
	_part(c, &"high_bun", "High bun", S.HAIR)
	_part(c, &"shaved", "Shaved", S.HAIR)
	_part(c, &"robe_black_torn", "Black torn robe", S.ROBE, Color(0.07, 0.07, 0.08))
	_part(c, &"robe_red_patterned", "Red patterned kimono", S.ROBE, Color(0.62, 0.08, 0.07))
	_part(c, &"robe_travel", "Traveller's robe", S.ROBE, Color(0.32, 0.36, 0.42))
	_part(c, &"robe_ronin_armor", "Wanderer's armour", S.ROBE, Color(0.17, 0.25, 0.27))
	_part(c, &"robe_wanderer_fur", "Fur-collar kimono", S.ROBE, Color(0.7, 0.48, 0.12))
	_part(c, &"none", "None", S.HEADWEAR)
	_part(c, &"kasa", "Kasa (straw hat)", S.HEADWEAR)
	_part(c, &"mask", "Oni mask", S.HEADWEAR)
	_part(c, &"headband", "Headband (hachigane)", S.HEADWEAR)
	_part(c, &"menpo", "Face guard (menpo)", S.HEADWEAR)
	_part(c, &"crest_sakura", "Sakura", S.CREST, Color.WHITE, TEX + "crest.png")
	_part(c, &"crest_tomoe", "Mitsu-tomoe", S.CREST, Color.WHITE, TEX + "crest_tomoe.png")
	_part(c, &"crest_bishi", "Takeda-bishi", S.CREST, Color.WHITE, TEX + "crest_bishi.png")
	_part(c, &"crest_kikyo", "Kikyo", S.CREST, Color.WHITE, TEX + "crest_kikyo.png")
	c.robe_color_presets = [
		Color(0.07, 0.07, 0.08), Color(0.62, 0.08, 0.07), Color(0.32, 0.36, 0.42),
		Color(0.12, 0.16, 0.3), Color(0.85, 0.82, 0.75), Color(0.22, 0.28, 0.16),
		Color(0.4, 0.2, 0.35), Color(0.55, 0.38, 0.2), Color(0.17, 0.25, 0.27), Color(0.7, 0.48, 0.12),
	]
	c.handle_color_presets = [
		Color(0.07, 0.05, 0.05), Color(0.5, 0.08, 0.06), Color(0.12, 0.18, 0.35),
		Color(0.85, 0.82, 0.75), Color(0.6, 0.45, 0.2), Color(0.2, 0.28, 0.18),
	]
	c.sheath_color_presets = [
		Color(0.05, 0.04, 0.04), Color(0.35, 0.05, 0.04), Color(0.1, 0.14, 0.28),
		Color(0.85, 0.82, 0.75), Color(0.45, 0.3, 0.12), Color(0.18, 0.24, 0.15),
	]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://data/cosmetics/"))
	var err: Error = ResourceSaver.save(c, OUT)
	print("build_cosmetic_catalog: ", OUT, " -> ", error_string(err), " (", c.parts.size(), " parts)")
	quit(0 if err == OK else 1)


func _part(c: CosmeticCatalog, id: StringName, name: String, slot: CosmeticPart.Slot,
		color: Color = Color.WHITE, texture_path: String = "") -> void:
	var p := CosmeticPart.new()
	p.id = id
	p.display_name = name
	p.slot = slot
	p.default_color = color
	if texture_path != "":
		p.texture = load(texture_path)
	c.parts.append(p)
