## ai_sim.gd
## Runs AI-vs-AI matches headless as fast as possible and prints statistics,
## to tune the AI and check that fights are short and tense (2-3 min target).
##
##   godot --headless --path . --fixed-fps 60 -s tools/ai_sim.gd -- p1=normal p2=normal matches=3 seed=1
##
## p1 / p2: easy | normal | hard. Each round is capped at 4 minutes of game time.
extends SceneTree

const LEVELS: Dictionary = {"easy": 0, "normal": 1, "hard": 2}
const ROUND_CAP_S: float = 240.0

var _args: Dictionary = {"p1": "normal", "p2": "normal", "matches": "2", "seed": "1"}
var _gm = null
var _ais: Array = []
var _frame: int = 0
var _round_start_frame: int = 0
var _match_index: int = 0
var _round_log: Array = []
var _counts: Dictionary = {}
var _match_wins: Array[int] = [0, 0]
## How every swing that reached someone ended: HIT, BLOCKED, PARRIED, DODGED.
var _totals: Array[int] = [0, 0, 0, 0]
var _total_swings: int = 0


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		if kv.size() == 2:
			_args[kv[0]] = kv[1]
	print("ai_sim: P1=%s vs P2=%s, %s matches" % [_args["p1"], _args["p2"], _args["matches"]])


func _start_match() -> void:
	if _gm != null:
		_gm.queue_free()
	_match_index += 1
	var gm_script: GDScript = load("res://scripts/core/game_mode.gd")
	var ai_script: GDScript = load("res://scripts/ai/ai_controller.gd")
	_gm = gm_script.new()
	_gm.build_ui = false
	_ais = [ai_script.new(), ai_script.new()]
	_gm.p1_controller_override = _ais[0]
	_gm.p2_controller_override = _ais[1]
	root.add_child(_gm)
	var base_seed: int = int(_args["seed"]) * 1000 + _match_index * 10
	_ais[0].setup(_gm.fighters[1], gm_script.load_difficulty(LEVELS[_args["p1"]]), base_seed + 1)
	_ais[1].setup(_gm.fighters[0], gm_script.load_difficulty(LEVELS[_args["p2"]]), base_seed + 2)
	_counts = {"hits": [0, 0], "parries": [0, 0], "blocks": [0, 0], "dodged": [0, 0],
		"breaks": [0, 0], "finishers": [0, 0], "damage": [0.0, 0.0], "swings": [0, 0]}
	for i: int in 2:
		var f = _gm.fighters[i]
		f.took_hit.connect(func(_a, attack, dmg) -> void:
			_counts["hits"][1 - i] += 1
			_counts["damage"][1 - i] += dmg
			if attack == null:
				_counts["finishers"][1 - i] += 1)
		f.parried.connect(func(_a, _p) -> void: _counts["parries"][i] += 1)
		f.blocked.connect(func(_a, _k, _p, _d) -> void: _counts["blocks"][i] += 1)
		f.dodged_attack.connect(func(_a, _k) -> void: _counts["dodged"][i] += 1)
		f.posture_broken.connect(func() -> void: _counts["breaks"][i] += 1)
		f.combat.attack_started.connect(func(_a) -> void: _counts["swings"][i] += 1)
		f.combat.attack_resolved.connect(func(_t, _a, o) -> void:
			_totals[o] += 1)
	_gm.round_started.connect(func(_n) -> void: _round_start_frame = _frame)
	_gm.round_ended.connect(_on_round_ended)
	_gm.match_ended.connect(_on_match_ended)
	_round_start_frame = _frame


func _on_round_ended(winner: int) -> void:
	var secs: float = (_frame - _round_start_frame) / 60.0
	var hp: Array = [_gm.fighters[0].vitals.health, _gm.fighters[1].vitals.health]
	print("  match %d round %d: winner P%d after %.1f s | swings %s hits %s parries %s blocks %s dodged %s breaks %s finishers %s | hp %s" % [
		_match_index, _gm.round_number, winner + 1, secs, _counts["swings"], _counts["hits"], _counts["parries"],
		_counts["blocks"], _counts["dodged"], _counts["breaks"], _counts["finishers"], hp])
	_total_swings += _counts["swings"][0] + _counts["swings"][1]
	_round_log.append(secs)
	for k: String in _counts.keys():
		_counts[k] = [0, 0] if k != "damage" else [0.0, 0.0]


func _on_match_ended(winner: int) -> void:
	_match_wins[winner] += 1
	print("  match %d winner: P%d" % [_match_index, winner + 1])
	if _match_index >= int(_args["matches"]):
		_finish()
	else:
		_start_match.call_deferred()


func _finish() -> void:
	var total: float = 0.0
	for s: float in _round_log:
		total += s
	print("ai_sim RESULT: matches won P1 %d / P2 %d | rounds %d | average round %.1f s" % [
		_match_wins[0], _match_wins[1], _round_log.size(), total / maxf(_round_log.size(), 1)])
	var reached: int = _totals[0] + _totals[1] + _totals[2] + _totals[3]
	print("ai_sim OUTCOMES: swings %d, reached a fighter %d -> hit %d%%, blocked %d%%, parried %d%%, dodged %d%% (rest whiffed)" % [
		_total_swings, reached, 100 * _totals[0] / maxi(reached, 1), 100 * _totals[1] / maxi(reached, 1),
		100 * _totals[2] / maxi(reached, 1), 100 * _totals[3] / maxi(reached, 1)])
	print("ai_sim AI stats P1: %s" % str(_ais[0].brain.stats))
	print("ai_sim AI stats P2: %s" % str(_ais[1].brain.stats))
	quit(0)


func _physics_process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		_start_match()  # the tree is running now, so _ready() happens at once
		return false
	if _gm != null and _gm.phase == 1 and (_frame - _round_start_frame) / 60.0 > ROUND_CAP_S:
		print("  match %d round %d: TIMEOUT after %d s (stalemate!) hp %s" % [_match_index, _gm.round_number,
			ROUND_CAP_S, [_gm.fighters[0].vitals.health, _gm.fighters[1].vitals.health]])
		_finish()
		return true
	return false
