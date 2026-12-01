## camera_effects.gd
## Screen shake and FOV punch for a Camera3D (CLAUDE.md 4.4 parry feel).
## Child of FighterCamera. Works in REAL time so it stays snappy during
## fighter slow-mo. Respects Settings.camera_shake (both effects off when false).
##  - shake: small random offset of the camera image (h_offset / v_offset)
##  - fov_punch: FOV briefly narrows (e.g. -4°) then eases back
class_name CameraEffects
extends Node

var camera: Camera3D
var base_fov: float = 62.0

var _shake_strength: float = 0.0
var _shake_time: float = 0.0
var _shake_left: float = 0.0
var _punch_deg: float = 0.0
var _punch_time: float = 0.0
var _punch_age: float = INF
var _noise := FastNoiseLite.new()
var _noise_t: float = 0.0


func _ready() -> void:
	_noise.frequency = 3.0


## strength in metres of image offset (0.05 is already noticeable).
func shake(strength: float, duration: float) -> void:
	if not Settings.camera_shake or duration <= 0.0:
		return
	# Stronger shakes replace weaker ones; never stack into chaos.
	if strength >= _shake_strength * (_shake_left / maxf(_shake_time, 0.001)):
		_shake_strength = strength
		_shake_time = duration
		_shake_left = duration


## degrees: negative = zoom in (narrower FOV). duration = total time.
func fov_punch(degrees: float, duration: float) -> void:
	if not Settings.camera_shake or duration <= 0.0:
		return
	_punch_deg = degrees
	_punch_time = duration
	_punch_age = 0.0


func _process(delta: float) -> void:
	if camera == null:
		return
	_noise_t += delta * 60.0
	var offset := Vector2.ZERO
	if _shake_left > 0.0:
		_shake_left = maxf(_shake_left - delta, 0.0)
		var k: float = _shake_strength * (_shake_left / _shake_time)
		offset = Vector2(_noise.get_noise_2d(_noise_t, 0.0), _noise.get_noise_2d(0.0, _noise_t)) * k * 2.0
	camera.h_offset = offset.x
	camera.v_offset = offset.y

	var fov_add: float = 0.0
	if _punch_age < _punch_time:
		_punch_age += delta
		fov_add = _punch_deg * punch_curve(_punch_age / _punch_time)
	camera.fov = base_fov + fov_add


## 0 → 1 fast (first 15%), then eases back to 0. Pure function for tests.
static func punch_curve(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	if u < 0.15:
		return u / 0.15
	var v: float = (u - 0.15) / 0.85
	return 1.0 - v * v * (3.0 - 2.0 * v)
