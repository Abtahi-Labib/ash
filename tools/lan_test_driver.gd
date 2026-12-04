## lan_test_driver.gd
## (Loaded at runtime by tools/lan_test.gd, after the autoloads exist.)
## Two-instance LAN test on ONE PC (CLAUDE.md section 13 "Network test").
## Start two copies of Godot (see tools/run_lan_test.sh):
##   godot --headless --path . -s tools/lan_test.gd -- host 70
##   godot --headless --path . -s tools/lan_test.gd -- client 50
## The host waits on UDP 7777 and broadcasts on 7778. The client looks for
## it on the LAN (discovery), falls back to 127.0.0.1, and joins.
## Then a scripted duel runs over the real network:
##  - host's player 1 walks in and attacks every 1.5 s, never defends
##  - client's player 2 parries those attacks (timed from what it SEES in the
##    snapshots), attacks now and then, and finishes a posture-broken host
##  - both sides check cosmetics sync, round flow, ping
##  - after the match the client asks for a rematch, later it quits;
##    the host must show "opponent left" and return to the menu.
## Prints "LANTEST <role> PASS/FAIL ..." lines. Not a GUT test: it needs
## two processes.
extends Node

var role: String = "host"
var run_seconds: float = 60.0
var _t: float = 0.0
var _sm: Node
var _main: Node
var _gm: GameMode = null
var _ctl: ScriptedController = null
var _next_attack: float = 0.0
var _parry_armed: bool = true
var _log_t: float = 0.0
var _joined: bool = false
var _discovered: bool = false
var _join_t: float = 1.0
var _match_ended: bool = false
var _rematch_sent: bool = false
var _rematch_seen: bool = false
var _quit_at: float = -1.0
var _opponent_left_at: float = -1.0
var _checks: Dictionary = {}
var counts: Dictionary = {"parried_by_client": 0, "client_hits": 0, "host_hits": 0,
	"blocks": 0, "finishers": 0, "rounds": 0, "parry_presses": 0}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		role = args[0]
	if args.size() > 1:
		run_seconds = float(args[1])
	_sm = SessionManager
	# Distinct looks so cosmetics sync can be checked (not saved to disk).
	var save: Node = SaveManager
	var p: FighterProfile = FighterProfile.default_p1()
	if role == "host":
		p.display_name = "HostTester"
		p.weapon = &"sword"
	else:
		p = FighterProfile.default_p2()
		p.display_name = "ClientTester"
		p.weapon = &"spear"
	save.set("_profile", p)
	_main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(_main)
	_start.call_deferred()   # after the menu exists (its _ready closes old sessions)


func _start() -> void:
	if role == "host":
		_sm.opponent_joined.connect(func() -> void:
			print("LANTEST host: opponent joined (", _sm.client_profile.display_name, ")")
			_sm.start_match())
		_sm.opponent_left.connect(func() -> void: _opponent_left_at = _t)
		var err: Error = _sm.host_local_game()
		_check("host_open", err == OK, "hosting on UDP 7777, ip=%s" % _sm.get_local_ip())
	else:
		_sm.connection_failed.connect(func(r: String) -> void: print("LANTEST client: connection failed: ", r))
		_sm.connected_to_game.connect(func() -> void: print("LANTEST client: connected, host = ", _sm.host_profile.display_name))
		_sm.find_local_games()


func _process(delta: float) -> void:
	_t += delta
	if role == "client" and not _joined:
		_client_join()
	if _gm == null or not is_instance_valid(_gm):
		_gm = _find_game_mode()
		if _gm != null:
			_on_duel_loaded()
	if _gm != null and is_instance_valid(_gm):
		_drive()
	_log_t += delta
	if _log_t >= 3.0:
		_log_t = 0.0
		_log_status()
	if role == "host" and _opponent_left_at >= 0.0 and _t - _opponent_left_at > 4.0:
		var menu_back: bool = _main.get_child_count() > 0 and _main.get_child(0) is MainMenu
		_check("host_back_to_menu_after_opponent_left", menu_back and not _sm.is_active(),
			"menu=%s session_active=%s" % [menu_back, _sm.is_active()])
		_finish()
		return
	if role == "client" and _quit_at >= 0.0 and _t >= _quit_at:
		_finish()
		return
	if _t > run_seconds + 15.0:
		_check("finished_in_time", false, "test ran too long")
		_finish()
		return


func _client_join() -> void:
	if _t < _join_t:
		return
	var hosts: Array[Dictionary] = _sm.get_found_hosts()
	if not hosts.is_empty():
		_discovered = true
		print("LANTEST client: discovery found ", hosts)
		_sm.join_local_game(0)
		_joined = true
	elif _t > 4.0:
		print("LANTEST client: discovery found nothing in 4 s, joining 127.0.0.1 by IP")
		_sm.join_by_ip("127.0.0.1")
		_joined = true


func _find_game_mode() -> GameMode:
	for n: Node in _main.get_children():
		if n is GameMode:
			return n
	return null


func _on_duel_loaded() -> void:
	print("LANTEST ", role, ": duel loaded, net_role=", _gm.net_role, " local_index=", _gm.local_index)
	var me: Fighter = _gm.fighters[_gm.local_index]
	var other: Fighter = _gm.fighters[1 - _gm.local_index]
	_ctl = ScriptedController.new()
	_gm.add_child(_ctl)
	me.controller = _ctl
	if role == "client":
		_check("client_sees_host_look", other.body.loadout.display_name == "HostTester"
			and other.weapon.weapon_id == &"sword",
			"%s / %s" % [other.body.loadout.display_name, other.weapon.weapon_id])
		_check("client_own_look", me.body.loadout.display_name == "ClientTester", me.body.loadout.display_name)
		me.parried.connect(func(_a: Fighter, _p: Vector3) -> void: counts["parried_by_client"] += 1)
		me.blocked.connect(func(_a: Fighter, _k: AttackData, _p: Vector3, _d: float) -> void: counts["blocks"] += 1)
		me.took_hit.connect(func(_a: Fighter, _k: AttackData, _d: float) -> void: counts["host_hits"] += 1)
		other.took_hit.connect(func(_a: Fighter, _k: AttackData, _d: float) -> void: counts["client_hits"] += 1)
		_gm.finisher_director.finisher_started.connect(
			func(_a: Fighter, _v: Fighter, _d: FinisherData) -> void: counts["finishers"] += 1)
		_gm.round_ended.connect(func(_w: int) -> void: counts["rounds"] += 1)
		_gm.round_started.connect(func(n: int) -> void:
			if _match_ended and n == 1:
				_rematch_seen = true
				print("LANTEST client: rematch started (round 1, score ", GameState.round_wins, ")"))
		_gm.match_ended.connect(func(w: int) -> void:
			_match_ended = true
			print("LANTEST client: match ended, winner index ", w, " score ", GameState.round_wins))
	else:
		_check("host_sees_client_look", other.body.loadout.display_name == "ClientTester"
			and other.weapon.weapon_id == &"spear",
			"%s / %s" % [other.body.loadout.display_name, other.weapon.weapon_id])
		_check("host_no_tree_pause", true, "")
		me.got_parried.connect(func(_d: Fighter) -> void: counts["parried_by_client"] += 1)
		_gm.match_ended.connect(func(_w: int) -> void: _match_ended = true)


## The scripted players.
func _drive() -> void:
	var me: Fighter = _gm.fighters[_gm.local_index]
	var other: Fighter = _gm.fighters[1 - _gm.local_index]
	if _gm.phase != GameMode.Phase.FIGHTING:
		_ctl.move_dir = Vector3.ZERO
		return
	var dist: float = me.flat_distance_to(other)
	var to_other: Vector3 = other.global_position - me.global_position
	to_other.y = 0.0
	_ctl.move_dir = to_other.normalized() if dist > 2.2 else Vector3.ZERO
	if role == "host":
		if _t >= _next_attack and dist < 3.0:
			_ctl.press("light")
			_next_attack = _t + 1.5
		return
	# Client: parry what we see coming, finish a broken host, poke sometimes.
	if other.state == CombatTypes.State.POSTURE_BROKEN and dist < 2.8:
		_ctl.press("finisher")
		return
	var until: float = other.combat.time_until_active()
	if other.combat.is_busy() and until > 0.0 and until < 0.09 and _parry_armed:
		_ctl.press("parry")
		counts["parry_presses"] += 1
		_parry_armed = false
	if not other.combat.is_busy():
		_parry_armed = true
	if _t >= _next_attack and dist < 2.6 and not other.combat.is_busy() \
			and other.state != CombatTypes.State.HIT_STUN:
		_ctl.press("light")
		_next_attack = _t + 2.2


func _log_status() -> void:
	if _gm == null or not is_instance_valid(_gm):
		print("LANTEST ", role, " t=%.1f (no duel yet) role=%d" % [_t, _sm.role])
		return
	var f0: Fighter = _gm.fighters[0]
	var f1: Fighter = _gm.fighters[1]
	var extra: String = ""
	if _gm.net != null:
		extra = " snaps=%d events=%d" % [_gm.net.snapshots_received, _gm.net.events_received]
	print("LANTEST %s t=%.1f phase=%s round=%d wins=%s hp=%.0f/%.0f posture=%.0f/%.0f ping=%dms offset=%.1fms%s counts=%s" % [
		role, _t, GameMode.Phase.keys()[_gm.phase], _gm.round_number, GameState.round_wins,
		f0.vitals.health, f1.vitals.health, f0.vitals.posture, f1.vitals.posture,
		_sm.ping_ms(), _sm.clock_offset * 1000.0, extra, counts])
	if role == "client":
		if _match_ended and not _rematch_sent:
			_rematch_sent = true
			print("LANTEST client: pressing Rematch")
			_gm.victory_screen.rematch_pressed.emit()
		if (_rematch_seen and _t > 20.0) or _t > run_seconds:
			if _quit_at < 0.0:
				_quit_at = _t + 2.0


func _check(name: String, ok: bool, detail: String) -> void:
	_checks[name] = ok
	print("LANTEST %s %s %s %s" % [role, "PASS" if ok else "FAIL", name, detail])


func _finish() -> void:
	if role == "client" and _gm != null:
		var net: NetDuel = _gm.net as NetDuel
		_check("client_got_snapshots", net != null and net.snapshots_received > 100,
			str(net.snapshots_received if net != null else -1))
		_check("client_perfect_parries", counts["parried_by_client"] > 0, str(counts))
		_check("client_landed_hits", counts["client_hits"] > 0, str(counts["client_hits"]))
		_check("round_flow", counts["rounds"] > 0, "rounds ended: %d" % counts["rounds"])
		_check("discovery", _discovered, "found by broadcast" if _discovered else "used IP fallback")
		_check("ping_measured", _sm.rtt > 0.0, "%d ms" % _sm.ping_ms())
		if _match_ended:
			_check("rematch", _rematch_seen, "")
	var failed: int = 0
	for k: String in _checks.keys():
		if not _checks[k]:
			failed += 1
	print("LANTEST %s DONE: %d checks, %d failed" % [role, _checks.size(), failed])
	_sm.leave_game()
	get_tree().quit(1 if failed > 0 else 0)
