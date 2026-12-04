## debug_overlay.gd
## Press F3 (debug_overlay action) to show performance numbers:
## FPS, draw calls, triangles on screen, petal count + petal update time,
## quality level and network ping (once LAN exists). Hidden by default.
## On phones: tap with three fingers at once.
class_name DebugOverlay
extends CanvasLayer

var _label: Label
## Fingers currently on the screen (for the three-finger tap).
var _fingers: Dictionary = {}


func _ready() -> void:
	layer = 50
	visible = false
	_label = Label.new()
	_label.position = Vector2(16, 150)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	_label.add_theme_font_size_override("font_size", 16)
	add_child(_label)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			_fingers[t.index] = true
			if _fingers.size() == 3:
				toggle()
		else:
			_fingers.erase(t.index)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_overlay"):
		toggle()


func toggle() -> void:
	visible = not visible
	var petals: PetalWind = get_tree().get_first_node_in_group(PetalWind.GROUP) as PetalWind
	if petals != null:
		petals.debug_draw = visible


func _process(_delta: float) -> void:
	if not visible:
		return
	var petals: PetalWind = get_tree().get_first_node_in_group(PetalWind.GROUP) as PetalWind
	var petal_text: String = "-"
	if petals != null:
		petal_text = "%d  (%.2f ms)" % [petals.get_petal_count(), petals.last_update_usec / 1000.0]
	var ping: String = "%d ms" % SessionManager.ping_ms() if SessionManager.has_opponent() else "-"
	_label.text = "FPS %d\nDraw calls %d\nTriangles %d\nPetals %s\nQuality %s\nPing %s" % [
		Engine.get_frames_per_second(),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		petal_text,
		Settings.Quality.keys()[Settings.resolved_quality()], ping]
