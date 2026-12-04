## quality_benchmark.gd
## "Auto" graphics quality (CLAUDE.md section 11): on first launch the main
## menu (the live sakura arena, at the guessed quality) runs for a few seconds
## while this node measures the frame rate. The result is saved in Settings
## (auto_quality) and used from the next match on. The player can always pick
## Low / Medium / High by hand instead, or measure again (Settings → Auto).
class_name QualityBenchmark
extends Node

signal finished(quality: int, average_fps: float)

## Ignore the first second (loading, shader compiling).
const WARMUP: float = 1.0
## Then measure this long.
const MEASURE: float = 3.0

var _t: float = 0.0
var _frames: int = 0
var _time: float = 0.0


func _ready() -> void:
	name = "QualityBenchmark"
	Engine.max_fps = 0   # measure what the device can really do (vsync still applies)


func _process(delta: float) -> void:
	_t += delta
	if _t < WARMUP:
		return
	_frames += 1
	_time += delta
	if _t >= WARMUP + MEASURE:
		_finish()


func _finish() -> void:
	var avg: float = _frames / maxf(_time, 0.001)
	var result: Dictionary = pick(avg, OS.has_feature("mobile"), Settings.render_scale)
	Settings.auto_quality = result["quality"]
	Settings.render_scale = result["render_scale"]
	Settings.save_settings()   # also restores the FPS cap
	print("Ash: quality benchmark %.1f FPS -> %s, 3D resolution %d%%" % [avg,
		Settings.QUALITY_NAMES[result["quality"]], roundi(result["render_scale"] * 100.0)])
	finished.emit(result["quality"], avg)
	queue_free()


## False when timing can't be trusted: no screen (headless) or a recording /
## fixed-step run (--write-movie, --fixed-fps), where frame time is fake.
static func can_measure() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	for arg: String in OS.get_cmdline_args():
		if arg.begins_with("--write-movie") or arg.begins_with("--fixed-fps"):
			return false
	return true


## Pure rule (unit tested). avg_fps was measured at the guessed quality
## (High on PC, Low on phones).
##  PC:     50+ FPS → High, 30+ → Medium, below → Low.
##  Phone:  always Low (CLAUDE.md); below 26 FPS also lower the 3D resolution.
static func pick(avg_fps: float, mobile: bool, render_scale: float) -> Dictionary:
	var quality: int = Settings.Quality.LOW
	var scale: float = render_scale
	if mobile:
		if avg_fps < 26.0:
			scale = minf(scale, 0.6)
	elif avg_fps >= 50.0:
		quality = Settings.Quality.HIGH
	elif avg_fps >= 30.0:
		quality = Settings.Quality.MEDIUM
	else:
		quality = Settings.Quality.LOW
		scale = minf(scale, 0.8)
	return {"quality": quality, "render_scale": scale}
