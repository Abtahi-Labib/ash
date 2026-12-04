## settings_menu.gd
## The Settings screen (CLAUDE.md section 7.4): graphics preset, FPS cap,
## petal density, master / music / SFX volume, camera shake, haptics, mouse
## sensitivity, invert Y, battery saver, 3D resolution and touch controls
## (mode, size, opacity, camera speed, drag-to-place layout). Changes apply at once;
## they are saved when the screen closes. Works over the main menu and over a
## paused match (process_mode = Always).
class_name SettingsMenu
extends CanvasLayer

signal closed

@onready var _rows: GridContainer = $Center/Panel/Margin/Box/Scroll/Rows
@onready var _back: Button = $Center/Panel/Margin/Box/Back


func _ready() -> void:
	_back.pressed.connect(close)
	_build_rows()
	visible = false


## Shows the screen (and frees the mouse).
func open() -> void:
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_back.grab_focus()


func close() -> void:
	Settings.save_settings()
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()


func _build_rows() -> void:
	# Graphics quality preset.
	var q := OptionButton.new()
	for i: int in Settings.QUALITY_NAMES.size():
		q.add_item(Settings.QUALITY_NAMES[i], i)
	q.select(Settings.quality)
	q.item_selected.connect(func(i: int) -> void:
		Settings.quality = i as Settings.Quality
		if Settings.quality == Settings.Quality.AUTO:
			Settings.auto_quality = -1   # measure again on the next menu visit
		Settings.apply())
	_add_row("Graphics quality", q)

	var fps := OptionButton.new()
	for f: int in Settings.FPS_CHOICES:
		fps.add_item("Unlimited" if f == 0 else "%d FPS" % f)
	fps.select(maxi(Settings.FPS_CHOICES.find(Settings.fps_cap), 0))
	fps.item_selected.connect(func(i: int) -> void:
		Settings.fps_cap = Settings.FPS_CHOICES[i]
		Settings.apply())
	_add_row("Frame rate cap", fps)

	_add_slider("Petal density", 0.1, 1.0, Settings.petal_density,
		func(v: float) -> void: Settings.petal_density = v)
	_add_slider("Master volume", 0.0, 1.0, Settings.master_volume,
		func(v: float) -> void:
			Settings.master_volume = v
			Settings.apply())
	_add_slider("Music volume", 0.0, 1.0, Settings.music_volume,
		func(v: float) -> void:
			Settings.music_volume = v
			Settings.apply())
	_add_slider("Effects volume", 0.0, 1.0, Settings.sfx_volume,
		func(v: float) -> void:
			Settings.sfx_volume = v
			Settings.apply())
	_add_check("Camera shake", Settings.camera_shake,
		func(on: bool) -> void: Settings.camera_shake = on)
	_add_check("Vibration (phone / gamepad)", Settings.haptics,
		func(on: bool) -> void: Settings.haptics = on)
	_add_slider("Mouse sensitivity", 0.0008, 0.006, Settings.mouse_sensitivity,
		func(v: float) -> void: Settings.mouse_sensitivity = v)
	_add_check("Invert camera up/down", Settings.invert_y,
		func(on: bool) -> void: Settings.invert_y = on)
	_add_check("Battery saver (Low quality, 30 FPS)", Settings.battery_saver,
		func(on: bool) -> void:
			Settings.battery_saver = on
			Settings.apply())
	_add_slider("3D resolution", 0.5, 1.0, Settings.render_scale,
		func(v: float) -> void:
			Settings.render_scale = v
			Settings.apply())

	# Touch controls (phones; can be switched on for a touchscreen PC).
	var tm := OptionButton.new()
	for i: int in Settings.TOUCH_MODE_NAMES.size():
		tm.add_item(Settings.TOUCH_MODE_NAMES[i], i)
	tm.select(Settings.touch_mode)
	tm.item_selected.connect(func(i: int) -> void: Settings.touch_mode = i as Settings.TouchMode)
	_add_row("Touch controls", tm)
	_add_slider("Touch button size", 0.7, 1.4, Settings.touch_scale,
		func(v: float) -> void: Settings.touch_scale = v)
	_add_slider("Touch button opacity", 0.2, 1.0, Settings.touch_opacity,
		func(v: float) -> void: Settings.touch_opacity = v)
	_add_slider("Touch camera speed", 0.002, 0.014, Settings.touch_look_sensitivity,
		func(v: float) -> void: Settings.touch_look_sensitivity = v)
	var edit := Button.new()
	edit.text = "Edit touch layout"
	edit.pressed.connect(_open_touch_editor)
	_add_row("Button positions", edit)


## Drag-to-place editor for the touch buttons (over this screen).
func _open_touch_editor() -> void:
	var editor := TouchControls.new()
	editor.name = "TouchLayoutEditor"
	editor.edit_mode = true
	add_child(editor)
	editor.layer = layer + 1
	$Center.visible = false
	editor.editing_done.connect(func() -> void:
		editor.queue_free()
		$Center.visible = true
		_back.grab_focus())


func _add_row(label_text: String, control: Control) -> void:
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(300, 0)
	_rows.add_child(label)
	control.custom_minimum_size = Vector2(320, 40)
	control.name = label_text.replace(" ", "").replace("/", "").replace("(", "").replace(")", "")
	_rows.add_child(control)


func _add_slider(label_text: String, lo: float, hi: float, value: float, on_change: Callable) -> void:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = (hi - lo) / 100.0
	s.value = value
	s.value_changed.connect(on_change)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_add_row(label_text, s)


func _add_check(label_text: String, value: bool, on_change: Callable) -> void:
	var c := CheckButton.new()
	c.button_pressed = value
	c.toggled.connect(on_change)
	_add_row(label_text, c)
