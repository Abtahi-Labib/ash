## Settings (autoload)
## Player options: graphics preset, FPS cap, petal density, volumes,
## camera shake, haptics, touch controls (size, opacity, button positions),
## battery saver and render scale. Saved to user://settings.cfg (ConfigFile).
## apply() pushes them into the engine: bus volumes, FPS cap, 3D render
## scale. Graphics quality and petal density take effect when the next arena
## loads. "Auto" quality = the result of a short benchmark on first launch
## (QualityBenchmark, run by the main menu).
extends Node

enum Quality { LOW, MEDIUM, HIGH, AUTO }

## Where settings are saved. Tests point this somewhere else.
var save_path: String = "user://settings.cfg"

signal changed

var quality: Quality = Quality.AUTO
var fps_cap: int = 60
## 0.0 .. 1.0, multiplies the petal budget of the active quality preset.
var petal_density: float = 1.0
var master_volume: float = 1.0
var music_volume: float = 0.8
var sfx_volume: float = 1.0
var camera_shake: bool = true
var haptics: bool = true
## Mouse look: radians of camera turn per pixel of mouse movement.
var mouse_sensitivity: float = 0.0025
## Gamepad right stick look speed (radians per second at full tilt).
var stick_look_speed: float = 2.8
## Flip up/down for camera look.
var invert_y: bool = false

## Touch controls: AUTO = on phones / tablets only.
enum TouchMode { AUTO, ON, OFF }
var touch_mode: TouchMode = TouchMode.AUTO
## Size multiplier of the touch buttons and stick.
var touch_scale: float = 1.0
## 0..1 opacity of the touch buttons.
var touch_opacity: float = 0.6
## Button positions moved in the layout editor: button name -> offset (px).
var touch_offsets: Dictionary = {}
## Touch camera drag: radians of turn per pixel of finger movement.
var touch_look_sensitivity: float = 0.006
## Battery saver: forces Low quality and a 30 FPS cap.
var battery_saver: bool = false
## 3D resolution scale (0.5 .. 1.0). 1 = full resolution. The UI stays sharp.
var render_scale: float = 1.0
## What the AUTO quality benchmark picked (-1 = not measured yet).
var auto_quality: int = -1


func _ready() -> void:
	load_settings()


## The quality actually used. Battery saver → LOW. AUTO → what the
## benchmark measured, or (before it ran) LOW on phones and HIGH on PC.
func resolved_quality() -> Quality:
	if battery_saver:
		return Quality.LOW
	if quality != Quality.AUTO:
		return quality
	if auto_quality >= 0 and auto_quality <= Quality.HIGH:
		return auto_quality as Quality
	return Quality.LOW if OS.has_feature("mobile") else Quality.HIGH


## True if the AUTO benchmark should run (AUTO chosen, never measured).
func needs_benchmark() -> bool:
	return quality == Quality.AUTO and auto_quality < 0 and not battery_saver


## FPS cap actually used (battery saver caps at 30).
func effective_fps_cap() -> int:
	if battery_saver:
		return 30 if fps_cap == 0 else mini(fps_cap, 30)
	return fps_cap


## 3D render scale actually used: the slider, a little lower on Medium.
func effective_render_scale() -> float:
	var s: float = clampf(render_scale, 0.5, 1.0)
	if resolved_quality() == Quality.MEDIUM:
		s = minf(s, 0.85)
	return s


## Are the on-screen touch controls shown?
func touch_controls_enabled() -> bool:
	match touch_mode:
		TouchMode.ON:
			return true
		TouchMode.OFF:
			return false
	return OS.has_feature("mobile")


func is_low_quality() -> bool:
	return resolved_quality() == Quality.LOW


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "quality", quality)
	cfg.set_value("graphics", "fps_cap", fps_cap)
	cfg.set_value("graphics", "petal_density", petal_density)
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("feel", "camera_shake", camera_shake)
	cfg.set_value("feel", "haptics", haptics)
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("controls", "stick_look_speed", stick_look_speed)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("touch", "mode", touch_mode)
	cfg.set_value("touch", "scale", touch_scale)
	cfg.set_value("touch", "opacity", touch_opacity)
	cfg.set_value("touch", "offsets", touch_offsets)
	cfg.set_value("touch", "look_sensitivity", touch_look_sensitivity)
	cfg.set_value("graphics", "battery_saver", battery_saver)
	cfg.set_value("graphics", "render_scale", render_scale)
	cfg.set_value("graphics", "auto_quality", auto_quality)
	cfg.save(save_path)
	apply()
	changed.emit()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(save_path) != OK:
		if OS.has_feature("mobile"):
			# Phones: 30 FPS target and 3D at 75% of the (very high) screen
			# resolution — both can be raised in Settings.
			fps_cap = 30
			render_scale = 0.75
		apply()
		return # First launch: keep the defaults above.
	quality = cfg.get_value("graphics", "quality", quality) as Quality
	fps_cap = cfg.get_value("graphics", "fps_cap", fps_cap)
	petal_density = cfg.get_value("graphics", "petal_density", petal_density)
	master_volume = cfg.get_value("audio", "master", master_volume)
	music_volume = cfg.get_value("audio", "music", music_volume)
	sfx_volume = cfg.get_value("audio", "sfx", sfx_volume)
	camera_shake = cfg.get_value("feel", "camera_shake", camera_shake)
	haptics = cfg.get_value("feel", "haptics", haptics)
	mouse_sensitivity = cfg.get_value("controls", "mouse_sensitivity", mouse_sensitivity)
	stick_look_speed = cfg.get_value("controls", "stick_look_speed", stick_look_speed)
	invert_y = cfg.get_value("controls", "invert_y", invert_y)
	touch_mode = cfg.get_value("touch", "mode", touch_mode) as TouchMode
	touch_scale = cfg.get_value("touch", "scale", touch_scale)
	touch_opacity = cfg.get_value("touch", "opacity", touch_opacity)
	var offsets: Variant = cfg.get_value("touch", "offsets", {})
	touch_offsets = offsets if offsets is Dictionary else {}
	touch_look_sensitivity = cfg.get_value("touch", "look_sensitivity", touch_look_sensitivity)
	battery_saver = cfg.get_value("graphics", "battery_saver", battery_saver)
	render_scale = cfg.get_value("graphics", "render_scale", render_scale)
	auto_quality = cfg.get_value("graphics", "auto_quality", auto_quality)
	apply()
	changed.emit()


## Pushes the settings into the engine right now.
func apply() -> void:
	_set_bus_volume(&"Master", master_volume)
	_set_bus_volume(&"Music", music_volume)
	_set_bus_volume(&"SFX", sfx_volume)
	_set_bus_volume(&"UI", sfx_volume)
	Engine.max_fps = effective_fps_cap()      # 0 = unlimited
	var tree: SceneTree = get_tree()
	if tree != null and tree.root != null:
		tree.root.scaling_3d_scale = effective_render_scale()


## Linear 0..1 volume → decibels on a bus (0 = muted).
func _set_bus_volume(bus: StringName, linear: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.001)))


## Human-readable names for the settings screen.
const QUALITY_NAMES: Array[String] = ["Low", "Medium", "High", "Auto"]
const FPS_CHOICES: Array[int] = [30, 60, 90, 0]
const TOUCH_MODE_NAMES: Array[String] = ["Auto (phones)", "On", "Off"]
