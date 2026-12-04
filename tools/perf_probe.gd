## perf_probe.gd
## Measures real performance of an AI-vs-AI duel in the sakura arena:
## average / worst FPS, draw calls, triangles on screen, CPU frame time.
##   godot --path . --resolution 1920x1080 -s tools/perf_probe.gd -- quality=high seconds=12
##   (add touch=1 to include the phone touch controls)
extends SceneTree

var f := 0
var t := 0.0
var gm
var seconds := 12.0
var samples: Array[float] = []
var draw_calls: Array[float] = []
var prims: Array[float] = []
var cpu_ms: Array[float] = []
var quality := "high"
var petal_us: Array[float] = []


func _process(delta: float) -> bool:
	f += 1
	if f == 1:
		for a: String in OS.get_cmdline_user_args():
			var kv := a.split("=")
			if kv[0] == "quality": quality = kv[1]
			if kv[0] == "seconds": seconds = float(kv[1])
			if kv[0] == "touch": root.get_node("Settings").set("touch_mode", int(kv[1]))
		var s = root.get_node("Settings")
		s.quality = 0 if quality == "low" else 2
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
		gm = load("res://scripts/core/game_mode.gd").new()
		var ai_a = load("res://scripts/ai/ai_controller.gd").new()
		gm.p1_controller_override = ai_a
		root.add_child(gm)
		ai_a.setup(gm.fighters[1], gm.load_difficulty(1), 3)
		return false
	t += delta
	if t > 3.0:   # skip loading / shader compile hitches
		samples.append(1.0 / maxf(delta, 0.0001))
		draw_calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		prims.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		cpu_ms.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		petal_us.append(root.find_child("PetalWind", true, false).last_update_usec)
	if t > 3.0 + seconds:
		samples.sort()
		var avg := 0.0
		for v in samples: avg += v
		avg /= samples.size()
		var p1 := samples[int(samples.size() * 0.01)]
		print("PERF quality=%s res=%s: avg FPS %.1f | 1%% low %.1f | draw calls avg %.0f max %.0f | triangles avg %.0f | petal update %.2f ms | petals %d" % [
			quality, str(DisplayServer.window_get_size()), avg, p1, _avg(draw_calls), draw_calls.max(), _avg(prims), _avg(petal_us) / 1000.0,
			root.find_child("PetalWind", true, false).get_petal_count()])
		return true
	return false


func _avg(a: Array[float]) -> float:
	var s := 0.0
	for v in a: s += v
	return s / maxf(a.size(), 1)
