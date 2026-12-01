## ai_defence_probe.gd
## A scripted "player" walks up to the AI and swings every 1.5 s (every 4th
## swing a heavy) for 15 minutes of game time; prints how the AI defended.
## Use it to check the difficulty levels after changing data/ai/*.tres:
##   godot --headless --path . --fixed-fps 60 -s tools/ai_defence_probe.gd -- level=0   (0 Easy, 1 Normal, 2 Hard)
## "reached" = swings whose blade touched the AI (dodged-away swings don't count).
extends SceneTree
var f := 0
var gm
var player_ctl
var counts := {"light": [0, 0, 0, 0], "heavy": [0, 0, 0, 0]}
var kind := "light"
var level := 1
func _physics_process(_dt: float) -> bool:
	f += 1
	if f == 1:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("level="): level = int(a.split("=")[1])
		root.get_node("GameState").ai_difficulty = level
		gm = load("res://scripts/core/game_mode.gd").new()
		gm.build_ui = false
		player_ctl = load("res://scripts/core/scripted_controller.gd").new()
		gm.p1_controller_override = player_ctl
		root.add_child(gm)
		gm.fighters[1].controller.rng.seed = 4242
		gm.fighters[0].vitals.infinite_health = true
		gm.fighters[1].vitals.infinite_health = true
		gm.fighters[0].combat.attack_resolved.connect(func(_t, a, o): counts["heavy" if a.is_heavy() else "light"][o] += 1)
	if f > 150 and gm.phase == 1:
		# keep close to the AI and swing every 1.5 s (alternating light / heavy blocks)
		var me = gm.fighters[0]
		var ai = gm.fighters[1]
		var d = ai.global_position - me.global_position
		d.y = 0
		player_ctl.move_dir = d.normalized() if d.length() > 1.8 else Vector3.ZERO
		if f % 90 == 0:
			player_ctl.press("heavy" if (f / 90) % 4 == 0 else "light")
		me.vitals.stamina = 100.0
	if f >= 60 * 900:
		for k in counts:
			var c = counts[k]
			var n = c[0] + c[1] + c[2] + c[3]
			print("level %d vs %s: reached %d -> hit %d%%  blocked %d%%  PARRIED %d%%  dodged %d%%" % [level, k, n, 100*c[0]/max(n,1), 100*c[1]/max(n,1), 100*c[2]/max(n,1), 100*c[3]/max(n,1)])
		print("level %d AI decisions: %s" % [level, str(gm.fighters[1].controller.brain.stats)])
		return true
	return false
