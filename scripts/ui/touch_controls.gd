## touch_controls.gd
## On-screen controls for phones and tablets (CLAUDE.md section 7.3).
##  - LEFT side: a floating stick that appears where the thumb lands.
##  - RIGHT side, in a thumb-friendly arc:
##      PARRY  (biggest, nearest the thumb's rest spot; tap = parry, hold = block)
##      ATTACK (tap = light, hold 0.25 s = heavy)
##      DODGE
##      LOCK   (small lock-on toggle)
##      FINISH (big, only when a finisher is possible)
##  - Pause button at the top centre.
##  - Dragging on free space on the right half turns the camera (not locked on).
## The PlayerController asks this node for its input every tick (fill_input),
## exactly like it reads the keyboard. Size, opacity and button positions come
## from Settings; `edit_mode` turns it into the drag-to-place layout editor.
## Respects the phone's safe area (notch / rounded corners).
class_name TouchControls
extends CanvasLayer

## The pause button was tapped.
signal pause_pressed
## A finger dragged on free screen space (pixels): turn the camera.
signal look_drag(relative: Vector2)
## Layout editor: Done was pressed (positions are saved in Settings).
signal editing_done

const GROUP: StringName = &"touch_controls"
## Hold Attack this long for a heavy attack (seconds).
const HEAVY_HOLD_TIME: float = 0.25
## The stick only starts on the left part of the screen (fraction of width).
const STICK_AREA: float = 0.42
const STICK_RADIUS: float = 95.0
const STICK_DEADZONE: float = 0.12

## Buttons. Positions are offsets from the bottom-right corner of the safe
## area (pause: from the top centre), in pixels of the 1280x720 base screen.
const BUTTONS: Dictionary = {
	"parry": {"pos": Vector2(-175, -170), "radius": 86.0, "label": "PARRY"},
	"attack": {"pos": Vector2(-370, -120), "radius": 68.0, "label": "ATTACK"},
	"dodge": {"pos": Vector2(-135, -375), "radius": 60.0, "label": "DODGE"},
	"lock": {"pos": Vector2(-330, -300), "radius": 40.0, "label": "LOCK"},
	"finish": {"pos": Vector2(-480, -300), "radius": 74.0, "label": "FINISH"},
	"pause": {"pos": Vector2(0, 52), "radius": 32.0, "label": "II"},
}

const FILL := Color(0.08, 0.04, 0.04)
const RIM := Color(1.0, 0.82, 0.55)
const FINISH_FILL := Color(0.55, 0.06, 0.05)

## The fighter these controls drive (for the FINISH / LOCK display).
var fighter: Fighter = null
## Optional: return true to hide the controls (pause menu, victory screen).
var hidden_when: Callable = Callable()
## Layout editor: drag buttons around instead of playing.
var edit_mode: bool = false

var _canvas: Control
## touch index -> what it is doing: "stick", "look" or a button name.
var _touches: Dictionary = {}
var _stick_origin: Vector2 = Vector2.ZERO
var _stick_pos: Vector2 = Vector2.ZERO
var _stick_index: int = -1
var _attack_held: float = -1.0   # seconds Attack has been held, -1 = not held
var _heavy_fired: bool = false
var _parry_held: bool = false
## One-tick presses waiting for the next fill_input(): "light", "heavy", ...
var _queued: Dictionary = {}
var _edit_panel: Control = null
var _was_hidden: bool = false
var _restore_emulation: bool = false


func _ready() -> void:
	layer = 4
	add_to_group(GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = Control.new()
	_canvas.name = "Canvas"
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)
	if edit_mode:
		_build_edit_panel()
	# On a PC (touch controls switched On / layout editor) the mouse acts as a finger.
	if not OS.has_feature("mobile"):
		_restore_emulation = Input.emulate_touch_from_mouse
		Input.emulate_touch_from_mouse = true


func _exit_tree() -> void:
	if not OS.has_feature("mobile"):
		Input.emulate_touch_from_mouse = _restore_emulation


## Adds touch controls for `f` to `parent` if Settings says they are on.
## Connects the pause button and camera drag. Returns null when off.
static func attach(parent: Node, f: Fighter, cam: FighterCamera, pause: PauseMenu) -> TouchControls:
	if not Settings.touch_controls_enabled():
		return null
	var t := TouchControls.new()
	t.name = "TouchControls"
	t.fighter = f
	if pause != null:
		t.pause_pressed.connect(pause.open_if_allowed)
		t.hidden_when = func() -> bool: return pause.visible
	if cam != null:
		t.look_drag.connect(cam.add_touch_look)
	parent.add_child(t)
	return t


# ------------------------------------------------------------------ input for the fighter

## Merges this tick's touch input into `input` (called by PlayerController).
func fill_input(input: FighterInput, camera_yaw: float) -> void:
	if edit_mode or not visible:
		_queued.clear()
		return
	var stick: Vector2 = stick_vector()
	if stick != Vector2.ZERO and input.move_dir == Vector3.ZERO:
		input.move_dir = PlayerController.camera_relative_move(stick, camera_yaw)
	input.light_pressed = input.light_pressed or _queued.has("light")
	input.heavy_pressed = input.heavy_pressed or _queued.has("heavy")
	if input.heavy_pressed:
		input.light_pressed = false
	input.parry_pressed = input.parry_pressed or _queued.has("parry")
	input.dodge_pressed = input.dodge_pressed or _queued.has("dodge")
	input.lock_on_pressed = input.lock_on_pressed or _queued.has("lock")
	input.finisher_pressed = input.finisher_pressed or _queued.has("finish")
	input.parry_held = input.parry_held or _parry_held
	_queued.clear()


## Current stick direction (x = right, y = back, length 0..1).
func stick_vector() -> Vector2:
	if _stick_index < 0:
		return Vector2.ZERO
	return stick_from(_stick_origin, _stick_pos, STICK_RADIUS * Settings.touch_scale, STICK_DEADZONE)


## Pure helper: stick output for a thumb at `pos` that started at `origin`.
static func stick_from(origin: Vector2, pos: Vector2, radius: float, deadzone: float) -> Vector2:
	var v: Vector2 = (pos - origin) / maxf(radius, 1.0)
	var length: float = v.length()
	if length < deadzone:
		return Vector2.ZERO
	# Rescale so the output starts at 0 right outside the dead zone.
	return v.normalized() * clampf((length - deadzone) / (1.0 - deadzone), 0.0, 1.0)


## Pure helper: what an Attack touch means. held = seconds held so far.
## Returns "heavy" once the hold time is reached (while still held),
## "light" on a quick release, "" otherwise.
static func classify_attack(held: float, released: bool, heavy_already_fired: bool) -> String:
	if heavy_already_fired:
		return ""
	if held >= HEAVY_HOLD_TIME:
		return "heavy"
	return "light" if released else ""


# ------------------------------------------------------------------ layout

## Centre of a button on screen, in viewport pixels.
func button_center(id: String) -> Vector2:
	var area: Rect2 = safe_rect()
	var base: Vector2 = BUTTONS[id]["pos"]
	var offset: Vector2 = Settings.touch_offsets.get(id, Vector2.ZERO)
	var anchor: Vector2 = Vector2(area.get_center().x, area.position.y) if id == "pause" \
		else area.end
	return anchor + (base + offset) * _layout_scale()


func button_radius(id: String) -> float:
	return float(BUTTONS[id]["radius"]) * Settings.touch_scale * _layout_scale()


## Grow the cluster a little on big phone screens, never below base size.
func _layout_scale() -> float:
	var vp: Vector2 = _viewport_size()
	return clampf(minf(vp.x / 1280.0, vp.y / 720.0), 1.0, 1.4)


## The part of the screen that's safe to use (no notch / rounded corners),
## in viewport pixels.
func safe_rect() -> Rect2:
	var vp: Vector2 = _viewport_size()
	var full := Rect2(Vector2.ZERO, vp)
	if not OS.has_feature("mobile"):
		return full.grow(-16.0)
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var win: Vector2i = DisplayServer.window_get_size()
	if safe.size.x <= 0 or win.x <= 0:
		return full.grow(-16.0)
	var k: Vector2 = vp / Vector2(win)
	var r := Rect2(Vector2(safe.position) * k, Vector2(safe.size) * k)
	return r.intersection(full).grow(-12.0)


func _viewport_size() -> Vector2:
	return get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)


## Which visible button is at `pos`, or "".
func button_at(pos: Vector2) -> String:
	var best: String = ""
	var best_d: float = INF
	for id: String in BUTTONS.keys():
		if not _button_visible(id):
			continue
		var d: float = pos.distance_to(button_center(id))
		# A little extra radius: thumbs are not precise.
		if d <= button_radius(id) * 1.15 and d < best_d:
			best = id
			best_d = d
	return best


func _button_visible(id: String) -> bool:
	if edit_mode:
		return true
	if id == "finish":
		return _finish_available()
	return true


func _finish_available() -> bool:
	return fighter != null and is_instance_valid(fighter) and fighter.can_start_finisher() \
		and fighter.find_finish_target() != null


# ------------------------------------------------------------------ touch events

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if _touch_down(t.index, t.position):
				get_viewport().set_input_as_handled()
		else:
			_touch_up(t.index)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		_touch_move(d.index, d.position, d.relative)


## Returns true if the touch was used by the controls.
func _touch_down(index: int, pos: Vector2) -> bool:
	var id: String = button_at(pos)
	if edit_mode:
		if id != "":
			_touches[index] = id
		return id != ""
	if id != "":
		_touches[index] = id
		_press_button(id)
	elif pos.x < _viewport_size().x * STICK_AREA:
		if _stick_index >= 0:
			return false
		_touches[index] = "stick"
		_stick_index = index
		_stick_origin = pos
		_stick_pos = pos
	else:
		_touches[index] = "look"
	_canvas.queue_redraw()
	return true


func _touch_move(index: int, pos: Vector2, relative: Vector2) -> void:
	if not _touches.has(index):
		return
	var what: String = _touches[index]
	if edit_mode:
		if BUTTONS.has(what):
			var offsets: Dictionary = Settings.touch_offsets.duplicate()
			offsets[what] = offsets.get(what, Vector2.ZERO) + relative / _layout_scale()
			Settings.touch_offsets = offsets
			_canvas.queue_redraw()
		return
	if what == "stick":
		_stick_pos = pos
		_canvas.queue_redraw()
	elif what == "look":
		look_drag.emit(relative)


func _touch_up(index: int) -> void:
	if not _touches.has(index):
		return
	var what: String = _touches[index]
	_touches.erase(index)
	if edit_mode:
		return
	match what:
		"stick":
			_stick_index = -1
		"attack":
			var result: String = classify_attack(maxf(_attack_held, 0.0), true, _heavy_fired)
			if result != "":
				_queued[result] = true
			_attack_held = -1.0
		"parry":
			_parry_held = false
	_canvas.queue_redraw()


func _press_button(id: String) -> void:
	match id:
		"attack":
			_attack_held = 0.0
			_heavy_fired = false
		"parry":
			_queued["parry"] = true
			_parry_held = true
		"pause":
			release_all()
			pause_pressed.emit()
		_:
			_queued[id] = true   # dodge, lock, finish


## Drops every touch (when hidden, paused or the screen changes).
func release_all() -> void:
	_touches.clear()
	_stick_index = -1
	_attack_held = -1.0
	_parry_held = false
	_queued.clear()
	if _canvas != null:
		_canvas.queue_redraw()


func _process(delta: float) -> void:
	var hidden_now: bool = hidden_when.is_valid() and bool(hidden_when.call())
	if hidden_now != _was_hidden:
		_was_hidden = hidden_now
		if hidden_now:
			release_all()
	_canvas.visible = not hidden_now
	if hidden_now:
		return
	# Attack held long enough → heavy attack, right away (no need to let go).
	if _attack_held >= 0.0 and not _heavy_fired:
		_attack_held += delta
		if classify_attack(_attack_held, false, false) == "heavy":
			_queued["heavy"] = true
			_heavy_fired = true
	_canvas.queue_redraw()   # FINISH / LOCK state can change any frame



# ------------------------------------------------------------------ drawing

func _on_draw() -> void:
	var alpha: float = clampf(Settings.touch_opacity, 0.15, 1.0)
	var font: Font = _canvas.get_theme_default_font()
	if edit_mode:
		_canvas.draw_rect(Rect2(Vector2.ZERO, _viewport_size()), Color(0, 0, 0, 0.45))
		var area: Rect2 = safe_rect()
		_canvas.draw_rect(area, Color(RIM, 0.3), false, 2.0)
		# Where the stick can appear.
		var stick_area := Rect2(area.position, Vector2(_viewport_size().x * STICK_AREA - area.position.x, area.size.y))
		_canvas.draw_rect(stick_area, Color(1, 1, 1, 0.06))
		_canvas.draw_string(font, stick_area.get_center() - Vector2(150, 0),
			"Stick appears where your thumb lands", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.7))
	# Floating stick.
	if _stick_index >= 0:
		var r: float = STICK_RADIUS * Settings.touch_scale
		_canvas.draw_circle(_stick_origin, r, Color(FILL, 0.35 * alpha))
		_canvas.draw_arc(_stick_origin, r, 0.0, TAU, 48, Color(RIM, 0.6 * alpha), 2.0, true)
		var knob: Vector2 = _stick_origin + (_stick_pos - _stick_origin).limit_length(r)
		_canvas.draw_circle(knob, r * 0.42, Color(RIM, 0.55 * alpha))
	for id: String in BUTTONS.keys():
		if not _button_visible(id):
			continue
		var c: Vector2 = button_center(id)
		var r: float = button_radius(id)
		var held: bool = _touches.values().has(id)
		var fill: Color = FINISH_FILL if id == "finish" else FILL
		var a: float = alpha * (1.0 if held else 0.75)
		if id == "lock" and fighter != null and is_instance_valid(fighter) and fighter.lock_on.is_locked():
			fill = Color(0.45, 0.32, 0.12)
		if id == "attack" and _heavy_fired and held:
			fill = Color(0.6, 0.15, 0.05)   # heavy charged
		_canvas.draw_circle(c, r * (0.94 if held else 1.0), Color(fill, a))
		_canvas.draw_arc(c, r, 0.0, TAU, 48, Color(RIM, minf(a + 0.2, 1.0)), 3.0 if held else 2.0, true)
		var label: String = BUTTONS[id]["label"]
		var font_size: int = clampi(int(r * 0.32), 13, 26)
		var w: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		_canvas.draw_string(font, c + Vector2(-w * 0.5, font_size * 0.35), label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(1, 0.95, 0.88, minf(a + 0.25, 1.0)))


# ------------------------------------------------------------------ layout editor

func _build_edit_panel() -> void:
	var box := HBoxContainer.new()
	box.name = "EditPanel"
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.offset_left = -330.0
	box.offset_right = 330.0
	box.offset_top = 110.0
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	var hint := Label.new()
	hint.text = "Drag the buttons where your thumbs like them."
	box.add_child(hint)
	var reset := Button.new()
	reset.text = "Reset"
	reset.custom_minimum_size = Vector2(120, 50)
	reset.pressed.connect(func() -> void:
		Settings.touch_offsets = {}
		_canvas.queue_redraw())
	box.add_child(reset)
	var done := Button.new()
	done.text = "Done"
	done.custom_minimum_size = Vector2(120, 50)
	done.pressed.connect(func() -> void:
		Settings.save_settings()
		editing_done.emit())
	box.add_child(done)
	add_child(box)
	_edit_panel = box
