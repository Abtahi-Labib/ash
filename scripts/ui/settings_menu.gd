## settings_menu.gd
## The Settings screen (CLAUDE.md section 7.4): graphics preset, FPS cap,
## petal density, master / music / SFX volume, camera shake, haptics, mouse
## sensitivity, invert Y, touch layout (Milestone 11). Changes apply at once;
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
	var touch := Button.new()
	touch.text = "Edit touch layout"
	touch.disabled = true
	touch.tooltip_text = "Comes with the Android touch controls (Milestone 11)."
	_add_row("Touch controls", touch)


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
