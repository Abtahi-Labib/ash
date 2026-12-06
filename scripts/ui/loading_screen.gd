## loading_screen.gd
## The "Loading…" screen shown while Main switches screens (menu → duel,
## Training, Customize and back). It shows the Ash start-screen art, a turning
## ink-brush ring and a random tip; once that is on screen it loads the next
## scene, hands it to `on_loaded`, and fades out after the new screen has drawn
## a couple of frames. (A background-thread load was tried: in Godot 4.7 it
## left 3 objects leaked at exit, so it is a normal load behind this screen.)
## Runs even while the game is paused (e.g. "Back to menu" from the pause menu).
class_name LoadingScreen
extends CanvasLayer

const SPLASH: String = "res://assets/ui/branding/splash.png"
## Shown at least this long, so it never just flickers.
const MIN_TIME: float = 0.45
const FADE_TIME: float = 0.25
const TIPS: Array[String] = [
	"A perfect parry staggers the attacker and opens a counter window.",
	"Red flash = unparryable. Dodge it instead.",
	"Holding parry blocks, but every blocked hit fills your posture bar.",
	"Break their posture, then press Finish within 3 metres.",
	"Training shows your parry timing in milliseconds. Aim for PERFECT.",
	"Parrying too early leaves you open. Wait for the swing.",
	"Kage is quicker, Ronin hits harder. The parry window is the same for both.",
	"Out of stamina? Back off and let it refill before you attack.",
	"Beat the AI to earn skill points for the Way of the Blade.",
]

var _root: Control
var _tip: Label
var _spinner: Control
var _path: String = ""
var _on_loaded: Callable
var _elapsed: float = 0.0
var _after_frames: int = -1   # counts frames after the new screen was added
var _before_frames: int = 0   # frames shown before loading (so the screen is drawn first)
var _fade: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP   # nothing behind can be clicked while loading
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color("#b2967a")   # = the start-screen art's bottom edge, so the tip strip blends in
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	if ResourceLoader.exists(SPLASH):
		# The art fills everything above a 84 px strip that holds the tip and "Loading…".
		var art := TextureRect.new()
		art.texture = load(SPLASH)
		art.set_anchors_preset(Control.PRESET_FULL_RECT)
		art.offset_bottom = -84
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_root.add_child(art)
	_spinner = Control.new()
	_spinner.custom_minimum_size = Vector2(44, 44)
	_spinner.anchor_left = 1.0
	_spinner.anchor_right = 1.0
	_spinner.anchor_top = 1.0
	_spinner.anchor_bottom = 1.0
	_spinner.offset_left = -84
	_spinner.offset_right = -40
	_spinner.offset_top = -64
	_spinner.offset_bottom = -20
	_spinner.draw.connect(_draw_spinner)
	_root.add_child(_spinner)
	var loading := Label.new()
	loading.text = "Loading…"
	loading.add_theme_font_size_override("font_size", 22)
	loading.add_theme_color_override("font_color", Color("#3a1c14"))
	loading.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	loading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	loading.anchor_left = 1.0
	loading.anchor_right = 1.0
	loading.anchor_top = 1.0
	loading.anchor_bottom = 1.0
	loading.offset_left = -300
	loading.offset_right = -96
	loading.offset_top = -64
	loading.offset_bottom = -20
	_root.add_child(loading)
	_tip = Label.new()
	_tip.add_theme_font_size_override("font_size", 19)
	_tip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tip.add_theme_color_override("font_color", Color("#5a3428"))
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_tip.offset_top = -80
	_tip.offset_bottom = -8
	_tip.offset_left = 200
	_tip.offset_right = -330   # leaves room for "Loading…" and the spinner
	_root.add_child(_tip)
	visible = false


## Shows the screen, then (a couple of frames later) loads `path`.
## `on_loaded(scene: PackedScene)` is called once it is ready.
func load_scene(path: String, on_loaded: Callable) -> void:
	_path = path
	_on_loaded = on_loaded
	_elapsed = 0.0
	_after_frames = -1
	_before_frames = 0
	_fade = 0.0
	_root.modulate.a = 1.0
	_tip.text = "Tip: " + TIPS[_rng.randi_range(0, TIPS.size() - 1)]
	visible = true


func is_busy() -> bool:
	return visible


func _process(delta: float) -> void:
	if not visible:
		return
	_elapsed += delta
	_spinner.queue_redraw()
	if _path != "":
		_before_frames += 1
		if _before_frames < 3:
			return   # make sure the loading screen is on screen before the (blocking) load
		var scene: PackedScene = load(_path) as PackedScene
		if scene == null:
			push_error("LoadingScreen: can't load " + _path)
		_path = ""
		_on_loaded.call(scene)
		_after_frames = 0
		return
	if _after_frames >= 0:
		_after_frames += 1
		if _after_frames < 3 or _elapsed < MIN_TIME:
			return   # let the new screen draw (first shader compiles) behind us
		_fade += delta / FADE_TIME
		_root.modulate.a = clampf(1.0 - _fade, 0.0, 1.0)
		if _fade >= 1.0:
			visible = false
			_after_frames = -1


## A turning ink-brush ring (thick head, thin tail).
func _draw_spinner() -> void:
	var c := Vector2(22, 22)
	var start: float = _elapsed * 5.0
	var n: int = 24
	for i: int in n:
		var t: float = float(i) / n
		var a0: float = start + t * TAU * 0.78
		var a1: float = start + (t + 1.0 / n) * TAU * 0.78
		_spinner.draw_arc(c, 17.0, a0, a1, 4, Color(0.05, 0.03, 0.03, 1.0 - t * 0.85), 6.0 * (1.0 - t * 0.7), true)
