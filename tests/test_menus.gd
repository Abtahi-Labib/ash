## test_menus.gd
## Milestone 9: settings save/load/apply, profile save/load (AshProfile),
## the cosmetic catalog, dressing a fighter from a profile, and the menu
## screens (main menu, customise, settings, pause) working end to end.
extends GutTest

const FIGHTER_SCENE: PackedScene = preload("res://scenes/fighters/fighter.tscn")
const TEST_SETTINGS: String = "user://test_settings.cfg"
const TEST_PROFILE: String = "user://test_profile.tres"

var _saved: Dictionary = {}


func before_each() -> void:
	_saved = {
		"path": Settings.save_path, "master": Settings.master_volume, "music": Settings.music_volume,
		"sfx": Settings.sfx_volume, "fps": Settings.fps_cap, "quality": Settings.quality,
		"profile_path": SaveManager.profile_path,
	}
	Settings.save_path = TEST_SETTINGS
	SaveManager.profile_path = TEST_PROFILE
	SaveManager.reload()


func after_each() -> void:
	Settings.save_path = _saved["path"]
	Settings.master_volume = _saved["master"]
	Settings.music_volume = _saved["music"]
	Settings.sfx_volume = _saved["sfx"]
	Settings.fps_cap = _saved["fps"]
	Settings.quality = _saved["quality"]
	Settings.apply()
	SaveManager.profile_path = _saved["profile_path"]
	SaveManager.reload()
	for p: String in [TEST_SETTINGS, TEST_PROFILE]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	get_tree().paused = false


# ------------------------------------------------------------------ settings

func test_settings_save_load_roundtrip() -> void:
	Settings.master_volume = 0.4
	Settings.fps_cap = 30
	Settings.quality = Settings.Quality.LOW
	Settings.invert_y = true
	Settings.save_settings()
	Settings.master_volume = 1.0
	Settings.fps_cap = 60
	Settings.quality = Settings.Quality.HIGH
	Settings.invert_y = false
	Settings.load_settings()
	assert_almost_eq(Settings.master_volume, 0.4, 0.001)
	assert_eq(Settings.fps_cap, 30)
	assert_eq(Settings.quality, Settings.Quality.LOW)
	assert_true(Settings.invert_y)
	Settings.invert_y = false


func test_settings_apply_bus_volumes_and_fps() -> void:
	Settings.master_volume = 0.5
	Settings.music_volume = 0.0
	Settings.fps_cap = 90
	Settings.apply()
	assert_almost_eq(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Master")), linear_to_db(0.5), 0.01)
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "0 volume = muted")
	assert_eq(Engine.max_fps, 90)


# ------------------------------------------------------------------ profile + catalog

func test_profile_save_load_roundtrip() -> void:
	var p := FighterProfile.default_p1()
	p.display_name = "Kenji"
	p.body = &"body_b"
	p.hair = &"long_tail"
	p.robe = &"robe_travel"
	p.robe_color = Color(0.1, 0.2, 0.3)
	p.headwear = &"mask"
	p.crest = &"crest_kikyo"
	p.weapon = &"spear"
	p.handle_color = Color(0.5, 0.08, 0.06)
	assert_eq(SaveManager.save_player_profile(p), OK)
	SaveManager.reload()
	var q: FighterProfile = SaveManager.get_player_profile()
	assert_ne(q, p, "loaded fresh from disk")
	assert_eq(q.display_name, "Kenji")
	assert_eq(q.body, &"body_b")
	assert_eq(q.hair, &"long_tail")
	assert_eq(q.headwear, &"mask")
	assert_eq(q.crest, &"crest_kikyo")
	assert_eq(q.weapon, &"spear")
	assert_true(q.robe_color.is_equal_approx(Color(0.1, 0.2, 0.3)))
	assert_eq(q.resolved_style_id(), &"kage", "Body B → Kage by default")


func test_no_saved_profile_gives_default_look() -> void:
	var p: FighterProfile = SaveManager.get_player_profile()
	assert_eq(p.robe, &"robe_black_torn", "P1 default: black torn robe")
	assert_eq(p.hair, &"topknot")


func test_style_can_be_decoupled_from_body() -> void:
	var p := FighterProfile.new()
	p.body = &"body_b"
	assert_eq(p.resolved_style_id(), &"kage")
	p.style_follows_body = false
	p.style_id = &"ronin"
	assert_eq(p.resolved_style_id(), &"ronin")


func test_profile_dictionary_roundtrip_for_lan() -> void:
	var p := FighterProfile.default_p2()
	var q := FighterProfile.from_dict(p.to_dict())
	assert_eq(q.robe, p.robe)
	assert_eq(q.crest, p.crest)
	assert_true(q.robe_color.is_equal_approx(p.robe_color))


func test_catalog_has_the_required_options() -> void:
	var c: CosmeticCatalog = load(PlaceholderBody.CATALOG_PATH)
	var S := CosmeticPart.Slot
	assert_eq(c.of_slot(S.BODY).size(), 2, "Body A and Body B")
	assert_gte(c.of_slot(S.HAIR).size(), 4, "4+ hair styles")
	assert_gte(c.of_slot(S.ROBE).size(), 3, "3+ robes")
	var hats: Array[StringName] = []
	for h: CosmeticPart in c.of_slot(S.HEADWEAR):
		hats.append(h.id)
	assert_true(&"kasa" in hats and &"mask" in hats and &"none" in hats)
	assert_gte(c.of_slot(S.CREST).size(), 4, "4+ crests")
	for crest: CosmeticPart in c.of_slot(S.CREST):
		assert_not_null(crest.texture, "crest image: " + crest.id)
	assert_gte(c.robe_color_presets.size(), 4)
	assert_gte(c.handle_color_presets.size(), 4)
	assert_gte(c.sheath_color_presets.size(), 4)
	assert_eq(c.step_id(S.HAIR, &"topknot", -1), c.of_slot(S.HAIR)[-1].id, "wraps around")


# ------------------------------------------------------------------ dressing a fighter

func _count_meshes(n: Node) -> int:
	var k: int = 1 if n is MeshInstance3D else 0
	for c: Node in n.get_children():
		k += _count_meshes(c)
	return k


func test_profile_dresses_the_fighter() -> void:
	var f: Fighter = FIGHTER_SCENE.instantiate()
	var p := FighterProfile.default_p1()
	p.body = &"body_b"
	p.weapon = &"sword"
	f.apply_profile(p)
	add_child_autofree(f)
	await wait_frames(2)
	assert_eq(f.style.style_id, &"kage", "Body B fights as Kage")
	assert_eq(f.weapon.weapon_id, &"sword")
	var model: SamuraiModel = f.body.model
	assert_not_null(model, "the Blender samurai is used")
	assert_eq(model.visible_parts(), ["Body_B", "Hair_topknot", "Hakama_robe_black_torn",
		"Obi_robe_black_torn", "Top_robe_black_torn"] as Array[String], "body B in the black torn robe")
	# Change the look while in the scene (customise screen / LAN sync).
	var q := p.duplicate()
	q.headwear = &"mask"
	q.hair = &"long_tail"
	q.robe = &"robe_red_patterned"
	q.weapon = &"spear"
	f.apply_profile(q)
	await wait_frames(2)
	assert_eq(model.visible_parts(), ["Body_B", "Hair_long_tail", "Hakama_robe_red_patterned", "Hat_mask",
		"Obi_robe_red_patterned", "Top_robe_red_patterned"] as Array[String], "mask, long tail, red robe")
	assert_eq(f.weapon.weapon_id, &"spear")
	assert_almost_eq(f.body.blade_tip.position.z, -1.36, 0.001, "markers follow the new weapon")


func test_weapon_colours_follow_profile() -> void:
	var f: Fighter = FIGHTER_SCENE.instantiate()
	var p := FighterProfile.default_p1()
	p.handle_color = Color(0.5, 0.08, 0.06)
	f.apply_profile(p)
	add_child_autofree(f)
	await wait_frames(2)
	var found: bool = false
	for mi: Node in f.body.get_node("Torso/ArmsPivot/Sword/Model").find_children("*", "MeshInstance3D", true, false):
		for s: int in (mi as MeshInstance3D).mesh.get_surface_count():
			var m := (mi as MeshInstance3D).get_surface_override_material(s) as StandardMaterial3D
			if m != null and m.albedo_color.is_equal_approx(Color(0.5, 0.08, 0.06)):
				found = true
	assert_true(found, "handle uses the chosen colour")


func test_random_opponent_is_valid() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var c: CosmeticCatalog = load(PlaceholderBody.CATALOG_PATH)
	for i: int in 10:
		var p: FighterProfile = CustomizationComponent.random_opponent(rng)
		assert_eq(c.find(CosmeticPart.Slot.HAIR, p.hair).id, p.hair)
		assert_true(p.weapon in WeaponCatalog.IDS)


# ------------------------------------------------------------------ screens

func test_main_menu_navigation() -> void:
	var menu: Node = load("res://scenes/menu/main_menu.tscn").instantiate()
	add_child_autofree(menu)
	await wait_frames(3)
	assert_true(menu.get_node("UI/Left/Main").visible)
	(menu.get_node("UI/Left/Main/Play") as Button).pressed.emit()
	assert_true(menu.get_node("UI/Left/PlayBox").visible, "Play shows the difficulty choice")
	assert_false(menu.get_node("UI/Left/Main").visible)
	(menu.get_node("UI/Left/PlayBox/Back") as Button).pressed.emit()
	assert_true(menu.get_node("UI/Left/Main").visible)
	(menu.get_node("UI/Left/Main/Settings") as Button).pressed.emit()
	assert_true(menu.get_node("SettingsMenu").visible, "settings opens over the menu")
	(menu.get_node("SettingsMenu") as SettingsMenu).close()
	assert_false(menu.get_node("SettingsMenu").visible)


func test_customize_changes_and_saves_profile() -> void:
	var screen: CustomizeScreen = load("res://scenes/menu/customize.tscn").instantiate()
	add_child_autofree(screen)
	await wait_frames(3)
	var before: StringName = screen.profile.hair
	var hair_next: Button = screen.get_node("Panel/Margin/Box/Scroll/Rows/Row_hair/Next")
	hair_next.pressed.emit()
	assert_ne(screen.profile.hair, before, "the > button changes the hair")
	(screen.get_node("Panel/Margin/Box/Scroll/Rows/Row_weapon/Next") as Button).pressed.emit()
	await wait_frames(2)
	assert_eq(screen.preview.weapon.weapon_id, screen.profile.weapon, "preview follows")
	screen._on_save()   # (Main isn't running, so it just saves)
	SaveManager.reload()
	assert_eq(SaveManager.get_player_profile().hair, screen.profile.hair, "saved to AshProfile")


func test_pause_menu_pauses_and_resumes() -> void:
	var pm: PauseMenu = load("res://scenes/ui/pause_menu.tscn").instantiate()
	add_child_autofree(pm)
	await wait_frames(1)
	pm.open()
	assert_true(get_tree().paused)
	assert_true(pm.visible)
	pm.resume()
	assert_false(get_tree().paused)
	assert_false(pm.visible)
	pm.blocked = func() -> bool: return true
	var ev := InputEventAction.new()
	ev.action = &"pause"
	ev.pressed = true
	pm._unhandled_input(ev)
	assert_false(pm.visible, "blocked (e.g. victory screen showing)")
