## Settings (autoload)
## Player options: graphics preset, FPS cap, petal density, volumes,
## camera shake and haptics. Saved to user://settings.cfg with ConfigFile.
## apply() pushes them into the engine: bus volumes, FPS cap. Graphics
## quality and petal density take effect when the next arena loads.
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


func _ready() -> void:
	load_settings()


## The quality actually used: AUTO becomes LOW on phones and HIGH on PC
## (an automatic benchmark replaces this guess in Milestone 11).
func resolved_quality() -> Quality:
	if quality != Quality.AUTO:
		return quality
	return Quality.LOW if OS.has_feature("mobile") else Quality.HIGH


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
	cfg.save(save_path)
	apply()
	changed.emit()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(save_path) != OK:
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
	apply()
	changed.emit()


## Pushes the settings into the engine right now.
func apply() -> void:
	_set_bus_volume(&"Master", master_volume)
	_set_bus_volume(&"Music", music_volume)
	_set_bus_volume(&"SFX", sfx_volume)
	_set_bus_volume(&"UI", sfx_volume)
	Engine.max_fps = fps_cap      # 0 = unlimited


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
