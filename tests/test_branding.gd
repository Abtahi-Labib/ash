## test_branding.gd
## The Ash logo / icons / start screen (tools/make_branding.gd) are set up for
## PC and Android, and the loading screen loads the next screen in the
## background, hands it over and then hides.
extends GutTest


func test_icon_and_start_screen_settings() -> void:
	assert_eq(ProjectSettings.get_setting("application/config/icon"), "res://icon.png")
	var icon: Texture2D = load("res://icon.png")
	assert_eq(icon.get_size(), Vector2(1024, 1024))
	var splash: String = ProjectSettings.get_setting("application/boot_splash/image")
	assert_true(ResourceLoader.exists(splash), "boot splash image exists")
	assert_eq((load(splash) as Texture2D).get_size(), Vector2(1920, 1080))


func test_export_presets_use_the_logo() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK)
	assert_eq(cfg.get_value("preset.0.options", "application/icon", ""), "res://icon.png", "Windows .exe icon")
	for key: String in ["launcher_icons/main_192x192", "launcher_icons/adaptive_foreground_432x432",
			"launcher_icons/adaptive_background_432x432", "launcher_icons/adaptive_monochrome_432x432"]:
		var path: String = cfg.get_value("preset.1.options", key, "")
		assert_true(path != "" and ResourceLoader.exists(path), "Android " + key)


func test_loading_screen_loads_then_hides() -> void:
	var ls := LoadingScreen.new()
	add_child_autofree(ls)
	var got: Array = []
	ls.load_scene("res://scenes/menu/customize.tscn", func(s: PackedScene) -> void: got.append(s))
	assert_true(ls.is_busy(), "shown while loading")
	assert_true(ls.visible)
	for i: int in 200:
		if not got.is_empty():
			break
		await wait_frames(1)
	assert_eq(got.size(), 1, "the loaded scene was handed over once")
	if not got.is_empty():
		assert_true(got[0] is PackedScene)
	await wait_seconds(LoadingScreen.MIN_TIME + LoadingScreen.FADE_TIME + 0.3)
	assert_false(ls.is_busy(), "fades away after the new screen is up")
