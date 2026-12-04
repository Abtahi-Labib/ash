## test_mobile.gd
## Milestone 11: touch controls (floating stick, tap = light / hold = heavy,
## parry tap + hold to block, dodge, lock, finish only when possible, pause,
## camera drag, drag-to-place layout editor), their link to the
## PlayerController, the Low / battery-saver / render-scale settings, the
## Auto-quality benchmark rule, and the export presets.
extends GutTest

const TEST_SETTINGS: String = "user://test_settings_mobile.cfg"
const SETTING_KEYS: Array[String] = ["save_path", "quality", "fps_cap", "battery_saver",
	"render_scale", "auto_quality", "touch_mode", "touch_scale", "touch_opacity",
	"touch_offsets", "touch_look_sensitivity"]

var _saved: Dictionary = {}


func before_each() -> void:
	_saved.clear()
	for k: String in SETTING_KEYS:
		_saved[k] = Settings.get(k)
	Settings.save_path = TEST_SETTINGS
	Settings.touch_scale = 1.0
	Settings.touch_offsets = {}


func after_each() -> void:
	for k: String in SETTING_KEYS:
		Settings.set(k, _saved[k])
	Settings.apply()
	if FileAccess.file_exists(TEST_SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	get_tree().paused = false


# ================================================================== pure helpers

func test_stick_dead_zone_and_full_tilt() -> void:
	var o := Vector2(200, 500)
	assert_eq(TouchControls.stick_from(o, o + Vector2(5, 0), 100.0, 0.12), Vector2.ZERO, "inside dead zone")
	var full: Vector2 = TouchControls.stick_from(o, o + Vector2(0, -300), 100.0, 0.12)
	assert_almost_eq(full.length(), 1.0, 0.001, "clamped to 1")
	assert_lt(full.y, 0.0, "thumb up = forward (y negative, like Input.get_vector)")
	var half: Vector2 = TouchControls.stick_from(o, o + Vector2(56, 0), 100.0, 0.12)
	assert_almost_eq(half.x, 0.5, 0.01, "rescaled after the dead zone")


func test_attack_tap_and_hold_rule() -> void:
	assert_eq(TouchControls.classify_attack(0.08, true, false), "light", "quick tap = light")
	assert_eq(TouchControls.classify_attack(0.1, false, false), "", "still held, not long enough")
	assert_eq(TouchControls.classify_attack(0.25, false, false), "heavy", "held 0.25 s = heavy")
	assert_eq(TouchControls.classify_attack(0.6, true, true), "", "heavy already fired: release does nothing")


func test_benchmark_rule() -> void:
	var Q := Settings.Quality
	assert_eq(QualityBenchmark.pick(60.0, false, 1.0)["quality"], Q.HIGH)
	assert_eq(QualityBenchmark.pick(40.0, false, 1.0)["quality"], Q.MEDIUM)
	var weak: Dictionary = QualityBenchmark.pick(20.0, false, 1.0)
	assert_eq(weak["quality"], Q.LOW)
	assert_lt(weak["render_scale"], 1.0, "weak PC also lowers 3D resolution")
	assert_eq(QualityBenchmark.pick(60.0, true, 0.75)["quality"], Q.LOW, "phones always Low")
	assert_almost_eq(QualityBenchmark.pick(60.0, true, 0.75)["render_scale"], 0.75, 0.001)
	assert_almost_eq(QualityBenchmark.pick(20.0, true, 0.75)["render_scale"], 0.6, 0.001, "slow phone: 60%")


# ================================================================== settings

func test_battery_saver_forces_low_and_30_fps() -> void:
	Settings.quality = Settings.Quality.HIGH
	Settings.fps_cap = 60
	Settings.battery_saver = true
	assert_eq(Settings.resolved_quality(), Settings.Quality.LOW)
	assert_eq(Settings.effective_fps_cap(), 30)
	Settings.fps_cap = 0
	assert_eq(Settings.effective_fps_cap(), 30, "unlimited becomes 30 too")
	Settings.battery_saver = false
	assert_eq(Settings.resolved_quality(), Settings.Quality.HIGH)
	assert_eq(Settings.effective_fps_cap(), 0)


func test_auto_quality_uses_benchmark_result() -> void:
	Settings.battery_saver = false
	Settings.quality = Settings.Quality.AUTO
	Settings.auto_quality = -1
	assert_true(Settings.needs_benchmark())
	Settings.auto_quality = Settings.Quality.MEDIUM
	assert_false(Settings.needs_benchmark())
	assert_eq(Settings.resolved_quality(), Settings.Quality.MEDIUM)
	Settings.quality = Settings.Quality.LOW
	assert_eq(Settings.resolved_quality(), Settings.Quality.LOW, "manual choice wins")


func test_render_scale_applies_to_viewport() -> void:
	Settings.battery_saver = false
	Settings.quality = Settings.Quality.HIGH
	Settings.render_scale = 0.7
	Settings.apply()
	assert_almost_eq(get_tree().root.scaling_3d_scale, 0.7, 0.001)
	Settings.quality = Settings.Quality.MEDIUM
	Settings.render_scale = 1.0
	assert_almost_eq(Settings.effective_render_scale(), 0.85, 0.001, "Medium renders 3D at 85%")
	Settings.render_scale = 0.2
	Settings.quality = Settings.Quality.HIGH
	assert_almost_eq(Settings.effective_render_scale(), 0.5, 0.001, "never below 50%")


func test_touch_mode() -> void:
	Settings.touch_mode = Settings.TouchMode.ON
	assert_true(Settings.touch_controls_enabled())
	Settings.touch_mode = Settings.TouchMode.OFF
	assert_false(Settings.touch_controls_enabled())
	Settings.touch_mode = Settings.TouchMode.AUTO
	assert_eq(Settings.touch_controls_enabled(), OS.has_feature("mobile"), "Auto = phones only")


func test_new_settings_save_and_load() -> void:
	Settings.battery_saver = true
	Settings.render_scale = 0.65
	Settings.touch_mode = Settings.TouchMode.ON
	Settings.touch_scale = 1.3
	Settings.touch_opacity = 0.4
	Settings.touch_offsets = {"parry": Vector2(-20, 15)}
	Settings.auto_quality = Settings.Quality.MEDIUM
	Settings.save_settings()
	Settings.battery_saver = false
	Settings.render_scale = 1.0
	Settings.touch_mode = Settings.TouchMode.OFF
	Settings.touch_scale = 1.0
	Settings.touch_offsets = {}
	Settings.auto_quality = -1
	Settings.load_settings()
	assert_true(Settings.battery_saver)
	assert_almost_eq(Settings.render_scale, 0.65, 0.001)
	assert_eq(Settings.touch_mode, Settings.TouchMode.ON)
	assert_almost_eq(Settings.touch_scale, 1.3, 0.001)
	assert_almost_eq(Settings.touch_opacity, 0.4, 0.001)
	assert_eq(Settings.touch_offsets.get("parry"), Vector2(-20, 15))
	assert_eq(Settings.auto_quality, Settings.Quality.MEDIUM)


# ================================================================== touch controls

func _make_touch() -> TouchControls:
	var t := TouchControls.new()
	add_child_autofree(t)
	return t


func _touch(t: TouchControls, index: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = pos
	e.pressed = pressed
	t._input(e)


func _drag(t: TouchControls, index: int, pos: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = pos
	e.relative = rel
	t._input(e)


func _read(t: TouchControls) -> FighterInput:
	var i := FighterInput.new()
	t.fill_input(i, 0.0)
	return i


func test_buttons_are_on_screen_and_parry_is_biggest() -> void:
	var t: TouchControls = _make_touch()
	var vp: Rect2 = get_viewport().get_visible_rect()
	for id: String in ["parry", "attack", "dodge", "lock", "pause"]:
		var c: Vector2 = t.button_center(id)
		var r: float = t.button_radius(id)
		assert_true(vp.grow(1.0).encloses(Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0)), "%s fully on screen" % id)
	for id: String in ["attack", "dodge", "lock", "finish"]:
		assert_gt(t.button_radius("parry"), t.button_radius(id), "parry bigger than " + id)
	# Buttons don't overlap each other.
	var ids: Array = TouchControls.BUTTONS.keys()
	for a: int in ids.size():
		for b: int in range(a + 1, ids.size()):
			var d: float = t.button_center(ids[a]).distance_to(t.button_center(ids[b]))
			assert_gt(d, t.button_radius(ids[a]) + t.button_radius(ids[b]), "%s / %s apart" % [ids[a], ids[b]])


func test_attack_tap_gives_light() -> void:
	var t: TouchControls = _make_touch()
	var c: Vector2 = t.button_center("attack")
	_touch(t, 0, c, true)
	assert_false(_read(t).light_pressed, "nothing until released (could become heavy)")
	_touch(t, 0, c, false)
	var i: FighterInput = _read(t)
	assert_true(i.light_pressed)
	assert_false(i.heavy_pressed)
	assert_false(_read(t).light_pressed, "a press is used once")


func test_attack_hold_gives_heavy_while_held() -> void:
	var t: TouchControls = _make_touch()
	var c: Vector2 = t.button_center("attack")
	_touch(t, 0, c, true)
	await wait_seconds(0.32)
	var i: FighterInput = _read(t)
	assert_true(i.heavy_pressed, "heavy fires after 0.25 s, finger still down")
	assert_false(i.light_pressed)
	_touch(t, 0, c, false)
	assert_false(_read(t).light_pressed, "no extra light on release")


func test_parry_tap_and_hold_block() -> void:
	var t: TouchControls = _make_touch()
	var c: Vector2 = t.button_center("parry")
	_touch(t, 3, c, true)
	var i: FighterInput = _read(t)
	assert_true(i.parry_pressed)
	assert_true(i.parry_held)
	var held: FighterInput = _read(t)
	assert_false(held.parry_pressed, "pressed once")
	assert_true(held.parry_held, "still holding = block")
	_touch(t, 3, c, false)
	assert_false(_read(t).parry_held)


func test_dodge_and_lock_buttons() -> void:
	var t: TouchControls = _make_touch()
	_touch(t, 0, t.button_center("dodge"), true)
	_touch(t, 1, t.button_center("lock"), true)
	var i: FighterInput = _read(t)
	assert_true(i.dodge_pressed)
	assert_true(i.lock_on_pressed)


func test_floating_stick_moves_fighter_input() -> void:
	var t: TouchControls = _make_touch()
	var start := Vector2(200, 450)
	_touch(t, 0, start, true)
	assert_eq(t.stick_vector(), Vector2.ZERO, "no movement until the thumb moves")
	_drag(t, 0, start + Vector2(0, -150), Vector2(0, -150))
	var i: FighterInput = _read(t)
	assert_almost_eq(i.move_dir.length(), 1.0, 0.01)
	assert_lt(i.move_dir.z, 0.0, "thumb up = forward (-Z with camera yaw 0)")
	_touch(t, 0, start, false)
	assert_eq(_read(t).move_dir, Vector3.ZERO, "released = stop")


func test_stick_and_buttons_at_the_same_time() -> void:
	var t: TouchControls = _make_touch()
	_touch(t, 0, Vector2(200, 450), true)
	_drag(t, 0, Vector2(300, 450), Vector2(100, 0))
	_touch(t, 1, t.button_center("parry"), true)
	var i: FighterInput = _read(t)
	assert_gt(i.move_dir.x, 0.5, "still moving right")
	assert_true(i.parry_pressed, "and parrying")


func test_right_side_drag_turns_camera() -> void:
	var t: TouchControls = _make_touch()
	watch_signals(t)
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var p := Vector2(vp.x * 0.6, vp.y * 0.3)   # free space on the right
	_touch(t, 5, p, true)
	_drag(t, 5, p + Vector2(40, 0), Vector2(40, 0))
	assert_signal_emitted_with_parameters(t, "look_drag", [Vector2(40, 0)])
	assert_eq(_read(t).move_dir, Vector3.ZERO, "camera drag is not movement")


func test_finish_button_only_when_possible() -> void:
	var t: TouchControls = _make_touch()
	assert_eq(t.button_at(t.button_center("finish")), "", "hidden with no finisher available")
	t.edit_mode = true
	assert_eq(t.button_at(t.button_center("finish")), "finish", "visible in the layout editor")


func test_pause_button() -> void:
	var t: TouchControls = _make_touch()
	watch_signals(t)
	_touch(t, 0, t.button_center("pause"), true)
	assert_signal_emitted(t, "pause_pressed")


func test_hidden_controls_release_everything() -> void:
	var t: TouchControls = _make_touch()
	var hide: Array[bool] = [false]
	t.hidden_when = func() -> bool: return hide[0]
	_touch(t, 0, t.button_center("parry"), true)
	hide[0] = true
	await wait_process_frames(2)
	assert_false(_read(t).parry_held, "pause menu opened: block released")


func test_layout_editor_moves_buttons_and_saves() -> void:
	var t := TouchControls.new()
	t.edit_mode = true
	add_child_autofree(t)
	var before: Vector2 = t.button_center("dodge")
	_touch(t, 0, before, true)
	_drag(t, 0, before + Vector2(-60, 30), Vector2(-60, 30))
	_touch(t, 0, before + Vector2(-60, 30), false)
	var after: Vector2 = t.button_center("dodge")
	assert_almost_eq(after.x, before.x - 60.0, 1.0)
	assert_almost_eq(after.y, before.y + 30.0, 1.0)
	assert_eq(_read(t).dodge_pressed, false, "editing never presses buttons")
	assert_true(Settings.touch_offsets.has("dodge"))


func test_player_controller_reads_touch() -> void:
	var t: TouchControls = _make_touch()
	var pc := PlayerController.new()
	add_child_autofree(pc)
	_touch(t, 0, t.button_center("dodge"), true)
	var i: FighterInput = pc.gather_input(null)
	assert_true(i.dodge_pressed, "touch press reaches the fighter's input")


func test_attach_respects_setting() -> void:
	Settings.touch_mode = Settings.TouchMode.OFF
	var holder := Node.new()
	add_child_autofree(holder)
	assert_null(TouchControls.attach(holder, null, null, null))
	Settings.touch_mode = Settings.TouchMode.ON
	var t: TouchControls = TouchControls.attach(holder, null, null, null)
	assert_not_null(t)
	assert_eq(t.get_parent(), holder)


# ================================================================== export

func test_export_presets_exist_with_lan_permissions() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK)
	var names: Array[String] = []
	var android: String = ""
	for section: String in cfg.get_sections():
		if section.ends_with(".options"):
			continue
		var n: String = cfg.get_value(section, "name", "")
		names.append(n)
		if n == "Android":
			android = section
	assert_has(names, "Windows Desktop")
	assert_has(names, "Android")
	var opts: String = android + ".options"
	for perm: String in ["internet", "access_network_state", "access_wifi_state", "change_wifi_multicast_state"]:
		assert_true(cfg.get_value(opts, "permissions/" + perm, false), perm)
	assert_true(cfg.get_value(opts, "architectures/arm64-v8a", false), "arm64-v8a")
	assert_true(ProjectSettings.get_setting("rendering/textures/vram_compression/import_etc2_astc"), "ETC2/ASTC import on")
	assert_false(ProjectSettings.get_setting("application/config/quit_on_go_back"), "back button doesn't quit mid-duel")
