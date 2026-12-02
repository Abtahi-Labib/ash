## customize.gd
## The Customize screen (CLAUDE.md section 5): a 3D preview of your fighter on
## a small stage (slow auto-turn, drag to turn) and rows of options:
## body type, fighting style, hair, robe + colour, hat / mask, clan crest +
## colour, weapon, handle and sheath colours.
## "Save & Back" stores the profile in user://profile.tres (slot AshProfile).
class_name CustomizeScreen
extends Control

const FIGHTER_SCENE: PackedScene = preload("res://scenes/fighters/fighter.tscn")
const AUTO_TURN_SPEED: float = 0.35
const STYLE_CHOICES: Array[StringName] = [&"follow", &"ronin", &"kage"]
const STYLE_NAMES: Dictionary = {&"follow": "Follows body", &"ronin": "Ronin", &"kage": "Kage"}
const CREST_COLORS: Array[Color] = [
	Color(0.95, 0.95, 0.92), Color(0.95, 0.75, 0.35), Color(0.08, 0.06, 0.06), Color(0.75, 0.1, 0.08),
]

## The profile being edited (a copy; saved only on "Save & Back").
var profile: FighterProfile
var preview: Fighter

var _catalog: CosmeticCatalog
var _dragging: bool = false
var _drag_idle: float = 0.0
var _value_labels: Dictionary = {}   # row key -> Label showing the current choice

@onready var _rows: VBoxContainer = $Panel/Margin/Box/Scroll/Rows
@onready var _stage: Node3D = $Preview/Viewport/Stage


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_catalog = load(PlaceholderBody.CATALOG_PATH)
	profile = SaveManager.get_player_profile().duplicate()
	preview = FIGHTER_SCENE.instantiate()
	preview.name = "PreviewFighter"
	preview.apply_profile(profile)
	_stage.add_child(preview)
	preview.rotation.y = PI + 0.5   # face the camera, three-quarter view
	_build_rows()
	$Panel/Margin/Box/Buttons/Save.pressed.connect(_on_save)
	$Panel/Margin/Box/Buttons/Cancel.pressed.connect(_on_cancel)
	$Preview.gui_input.connect(_on_preview_input)
	$Panel/Margin/Box/Buttons/Save.grab_focus()


func _process(delta: float) -> void:
	if preview == null:
		return
	_drag_idle += delta
	if not _dragging and _drag_idle > 1.5:
		preview.rotation.y += AUTO_TURN_SPEED * delta


func _on_preview_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		preview.rotation.y += event.relative.x * 0.01
		_drag_idle = 0.0
	elif event is InputEventScreenDrag:
		preview.rotation.y += event.relative.x * 0.01
		_drag_idle = 0.0


# ------------------------------------------------------------------ rows

func _build_rows() -> void:
	var S := CosmeticPart.Slot
	# Fighter name (shown on the HUD).
	var name_row := HBoxContainer.new()
	name_row.name = "Row_name"
	var name_label := Label.new()
	name_label.text = "Name"
	name_label.custom_minimum_size = Vector2(170, 0)
	name_row.add_child(name_label)
	var name_edit := LineEdit.new()
	name_edit.name = "NameEdit"
	name_edit.text = profile.display_name
	name_edit.max_length = 18
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.text_changed.connect(func(t: String) -> void:
		profile.display_name = t.strip_edges() if t.strip_edges() != "" else "Ronin")
	name_row.add_child(name_edit)
	_rows.add_child(name_row)

	# Each selector row gets a "step" function (change the profile by +1 / -1)
	# and a "text" function (what to show). Written as named lambdas for clarity.
	var body_step := func(step: int) -> void:
		profile.body = _catalog.step_id(S.BODY, profile.body, step)
	var body_text := func() -> String:
		return _catalog.find(S.BODY, profile.body).display_name
	_selector_row("body", "Body", body_step, body_text)

	var style_step := func(step: int) -> void:
		var cur: StringName = &"follow" if profile.style_follows_body else profile.style_id
		var nxt: StringName = STYLE_CHOICES[posmod(STYLE_CHOICES.find(cur) + step, STYLE_CHOICES.size())]
		profile.style_follows_body = nxt == &"follow"
		if nxt != &"follow":
			profile.style_id = nxt
	var style_text := func() -> String:
		if profile.style_follows_body:
			return "Follows body (%s)" % String(profile.resolved_style_id()).capitalize()
		return STYLE_NAMES[profile.style_id]
	_selector_row("style", "Fighting style", style_step, style_text)

	_slot_row("hair", "Hair", S.HAIR, "hair")
	var robe_step := func(step: int) -> void:
		profile.robe = _catalog.step_id(S.ROBE, profile.robe, step)
		profile.robe_color = _catalog.find(S.ROBE, profile.robe).default_color
	var robe_text := func() -> String:
		return _catalog.find(S.ROBE, profile.robe).display_name
	_selector_row("robe", "Robe", robe_step, robe_text)
	_color_row("robe_color", "Robe colour", _catalog.robe_color_presets, "robe_color")
	_slot_row("headwear", "Hat / mask", S.HEADWEAR, "headwear")
	_slot_row("crest", "Clan crest", S.CREST, "crest")
	_color_row("crest_color", "Crest colour", CREST_COLORS, "crest_color")

	var weapon_step := func(step: int) -> void:
		var i: int = WeaponCatalog.IDS.find(profile.weapon)
		profile.weapon = WeaponCatalog.IDS[posmod(i + step, WeaponCatalog.IDS.size())]
	var weapon_text := func() -> String:
		return WeaponCatalog.load_weapon(profile.weapon).display_name
	_selector_row("weapon", "Weapon", weapon_step, weapon_text)
	_color_row("handle_color", "Handle colour", _catalog.handle_color_presets, "handle_color")
	_color_row("sheath_color", "Sheath colour", _catalog.sheath_color_presets, "sheath_color")


## A selector row for a catalog slot stored in profile.<field>.
func _slot_row(key: String, title: String, slot: CosmeticPart.Slot, field: String) -> void:
	var step_fn := func(step: int) -> void:
		profile.set(field, _catalog.step_id(slot, profile.get(field), step))
	var text_fn := func() -> String:
		return _catalog.find(slot, profile.get(field)).display_name
	_selector_row(key, title, step_fn, text_fn)


## "Label   <  Value  >" row. step_fn(+1/-1) changes the profile; text_fn shows it.
func _selector_row(key: String, title: String, step_fn: Callable, text_fn: Callable) -> void:
	var row := HBoxContainer.new()
	row.name = "Row_" + key
	var label := Label.new()
	label.text = title
	label.custom_minimum_size = Vector2(170, 0)
	row.add_child(label)
	var prev := Button.new()
	prev.text = "<"
	prev.name = "Prev"
	prev.custom_minimum_size = Vector2(44, 40)
	row.add_child(prev)
	var value := Label.new()
	value.custom_minimum_size = Vector2(250, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(value)
	var nxt := Button.new()
	nxt.text = ">"
	nxt.name = "Next"
	nxt.custom_minimum_size = Vector2(44, 40)
	row.add_child(nxt)
	_rows.add_child(row)
	_value_labels[key] = [value, text_fn]
	prev.pressed.connect(func() -> void: _change(step_fn, -1))
	nxt.pressed.connect(func() -> void: _change(step_fn, 1))
	value.text = text_fn.call()


## "Label  [swatch][swatch]...[picker]" row for the colour in profile.<field>.
func _color_row(key: String, title: String, presets: Array, field: String) -> void:
	var row := HBoxContainer.new()
	row.name = "Row_" + key
	var label := Label.new()
	label.text = title
	label.custom_minimum_size = Vector2(170, 0)
	row.add_child(label)
	var picker := ColorPickerButton.new()
	for c: Color in presets:
		var sw := Button.new()
		sw.custom_minimum_size = Vector2(34, 34)
		var box := StyleBoxFlat.new()
		box.bg_color = c
		box.set_border_width_all(1)
		box.border_color = Color(0.85, 0.66, 0.36)
		box.set_corner_radius_all(4)
		for state: String in ["normal", "hover", "pressed", "focus"]:
			sw.add_theme_stylebox_override(state, box)
		sw.pressed.connect(func() -> void:
			profile.set(field, c)
			picker.color = c
			_refresh())
		row.add_child(sw)
	picker.custom_minimum_size = Vector2(44, 34)
	picker.color = profile.get(field)
	picker.tooltip_text = "Any colour"
	picker.color_changed.connect(func(c: Color) -> void:
		profile.set(field, c)
		_refresh())
	row.add_child(picker)
	_rows.add_child(row)


func _change(step_fn: Callable, step: int) -> void:
	step_fn.call(step)
	_refresh()


## Re-dress the preview and update the row texts.
func _refresh() -> void:
	preview.apply_profile(profile)
	for key: String in _value_labels.keys():
		var pair: Array = _value_labels[key]
		(pair[0] as Label).text = (pair[1] as Callable).call()


# ------------------------------------------------------------------ buttons

func _on_save() -> void:
	SaveManager.save_player_profile(profile)
	_leave()


func _on_cancel() -> void:
	_leave()


func _leave() -> void:
	Screens.goto(get_tree(), &"goto_menu")
