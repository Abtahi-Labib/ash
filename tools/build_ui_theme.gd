## build_ui_theme.gd
## Creates the shared UI Theme (assets/ui/ash_theme.tres): dark lacquer panels,
## thin gold borders, warm text, red accents — matching the sunset arena.
## The project uses it for every Control (Project Settings → GUI → Theme).
## Edit it in the Inspector afterwards (double-click the .tres).
##   godot --headless --path . -s tools/build_ui_theme.gd
extends SceneTree

const OUT: String = "res://assets/ui/ash_theme.tres"

const INK := Color(0.07, 0.045, 0.04, 0.88)
const INK_HOVER := Color(0.2, 0.08, 0.06, 0.95)
const INK_PRESSED := Color(0.45, 0.08, 0.06, 1.0)
const GOLD := Color(0.85, 0.66, 0.36)
const GOLD_DIM := Color(0.55, 0.42, 0.25)
const TEXT := Color(0.98, 0.92, 0.84)
const TEXT_DIM := Color(0.75, 0.66, 0.6)
const RED := Color(0.72, 0.12, 0.09)


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/ui/"))
	var t := Theme.new()
	t.default_font_size = 20

	# Buttons: dark panel, gold underline, red when pressed / focused.
	t.set_stylebox("normal", "Button", _box(INK, GOLD_DIM, 1))
	t.set_stylebox("hover", "Button", _box(INK_HOVER, GOLD, 1))
	t.set_stylebox("pressed", "Button", _box(INK_PRESSED, GOLD, 2))
	t.set_stylebox("focus", "Button", _box(Color(0, 0, 0, 0), GOLD, 2))
	t.set_stylebox("disabled", "Button", _box(Color(0.06, 0.05, 0.05, 0.6), Color(0.3, 0.27, 0.25), 1))
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color(1, 0.97, 0.9))
	t.set_color("font_pressed_color", "Button", Color(1, 1, 1))
	t.set_color("font_focus_color", "Button", Color(1, 0.95, 0.85))
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.46, 0.43))
	t.set_font_size("font_size", "Button", 22)

	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", Color(0.05, 0.02, 0.02))
	t.set_constant("outline_size", "Label", 4)

	t.set_stylebox("panel", "PanelContainer", _box(Color(0.06, 0.035, 0.03, 0.82), GOLD_DIM, 1, 10))
	t.set_stylebox("panel", "Panel", _box(Color(0.06, 0.035, 0.03, 0.82), GOLD_DIM, 1, 10))

	# Sliders: thin gold track, red grabber area.
	var track := _box(Color(0.15, 0.1, 0.08), GOLD_DIM, 1)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", track)
	var filled := _box(RED, RED, 0)
	filled.content_margin_top = 3
	filled.content_margin_bottom = 3
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)

	t.set_stylebox("normal", "OptionButton", _box(INK, GOLD_DIM, 1))
	t.set_stylebox("hover", "OptionButton", _box(INK_HOVER, GOLD, 1))
	t.set_stylebox("pressed", "OptionButton", _box(INK_PRESSED, GOLD, 1))
	t.set_stylebox("focus", "OptionButton", _box(Color(0, 0, 0, 0), GOLD, 2))
	t.set_color("font_color", "OptionButton", TEXT)
	t.set_stylebox("panel", "PopupMenu", _box(Color(0.08, 0.05, 0.04, 0.97), GOLD_DIM, 1))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", Color(1, 1, 1))
	t.set_stylebox("hover", "PopupMenu", _box(INK_PRESSED, INK_PRESSED, 0))

	# Switches: no button panel behind them (just the label + the switch).
	for state: String in ["normal", "pressed", "hover", "hover_pressed", "disabled"]:
		t.set_stylebox(state, "CheckButton", StyleBoxEmpty.new())
	t.set_color("font_color", "CheckButton", TEXT)
	t.set_color("font_hover_color", "CheckButton", Color(1, 1, 1))
	t.set_color("font_pressed_color", "CheckButton", TEXT)
	t.set_stylebox("focus", "CheckButton", _box(Color(0, 0, 0, 0), GOLD, 1))

	t.set_stylebox("normal", "ColorPickerButton", _box(INK, GOLD_DIM, 1))
	t.set_stylebox("hover", "ColorPickerButton", _box(INK_HOVER, GOLD, 1))
	t.set_stylebox("pressed", "ColorPickerButton", _box(INK_PRESSED, GOLD, 1))

	var err: Error = ResourceSaver.save(t, OUT)
	print("build_ui_theme: ", OUT, " -> ", error_string(err))
	ProjectSettings.set_setting("gui/theme/custom", OUT)
	ProjectSettings.save()
	quit(0 if err == OK else 1)


static func _box(bg: Color, border: Color, width: int, radius: int = 4) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = border
	b.set_border_width_all(width)
	b.set_corner_radius_all(radius)
	b.content_margin_left = 16
	b.content_margin_right = 16
	b.content_margin_top = 8
	b.content_margin_bottom = 8
	return b
