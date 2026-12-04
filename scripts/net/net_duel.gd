## net_duel.gd
## The network side of one LAN duel (CLAUDE.md section 9). GameMode creates it
## when GameState.mode is LAN_HOST or LAN_CLIENT. All messages travel through
## the SessionManager autoload, which hands duel messages to this node.
##
## HOST (server-authoritative, also plays as player 1):
##  - player 2 is driven by a NetRemoteController fed with the client's input
##  - every physics tick: a snapshot of both fighters → client
##  - every combat event (hit, block, parry, dodge, posture break, finisher)
##    and round event (round start, FIGHT, round end, match end) → client
##  - waits for the client to say "ready" before the match starts
## CLIENT (plays as player 2):
##  - both fighters are puppets (NetPuppet) that copy the snapshots
##  - events are replayed locally so sparks, sounds, camera shake, hit-stop and
##    slow-mo look the same as offline. The client never decides damage.
## Both: if the other player leaves → "OPPONENT LEFT" → back to the menu.
class_name NetDuel
extends Node

## Seconds the "Opponent left" message stays before returning to the menu.
const LEFT_MESSAGE_TIME: float = 2.5
## Snapshots older than this are treated as this old (seconds).
const MAX_SNAPSHOT_AGE: float = 0.2

var mode: GameMode = null
var is_host: bool = false
## The object that sends / receives messages (the SessionManager autoload).
var link: Node = null
## Host: drives player 2 from the client's input.
var remote: NetRemoteController = null
## Host: the client has loaded the duel; snapshots + match may start.
var client_ready: bool = false
## Client: one puppet per fighter (index = player index).
var puppets: Array[NetPuppet] = []
## Snapshots / events received (debugging and tests).
var snapshots_received: int = 0
var events_received: int = 0

var _left_timer: float = -1.0


## Called by GameMode right after creating this node.
func setup(gm: GameMode, host: bool, link_node: Node) -> void:
	mode = gm
	is_host = host
	link = link_node
	name = "NetDuel"
	process_mode = Node.PROCESS_MODE_ALWAYS
	if is_host:
		remote = NetRemoteController.new()
		remote.name = "NetRemoteController"


## Called by GameMode once both fighters exist (before controllers are set).
func attach_fighters() -> void:
	if is_host:
		return
	for i: int in mode.fighters.size():
		var p := NetPuppet.new(mode.fighters[i], i == mode.local_index, link)
		mode.fighters[i].puppet = p
		puppets.append(p)


## Called at the end of GameMode._ready (everything exists now).
func bind() -> void:
	link.set("duel", self)
	if link.has_signal(&"opponent_left"):
		link.connect(&"opponent_left", _on_opponent_left)
	if is_host:
		for i: int in mode.fighters.size():
			var f: Fighter = mode.fighters[i]
			f.took_hit.connect(_on_took_hit.bind(i))
			f.blocked.connect(_on_blocked.bind(i))
			f.parried.connect(_on_parried.bind(i))
			f.posture_broken.connect(_on_posture_broken.bind(i))
			f.dodged_attack.connect(_on_dodged_attack.bind(i))
			f.defense.dodge_started.connect(_on_dodge_started.bind(i))
			f.died.connect(_on_died.bind(i))
		mode.round_started.connect(_on_round_started)
		mode.phase_changed.connect(_on_phase_changed)
		mode.round_ended.connect(_on_round_ended)
		mode.match_ended.connect(_on_match_ended)
		mode.finisher_director.finisher_started.connect(_on_finisher_started)
		if mode.hud != null:
			mode.hud.show_center("WAITING FOR OPPONENT", 3600.0)
	else:
		link.call(&"send_signal", "ready")


func _exit_tree() -> void:
	if link == null or not is_instance_valid(link):
		return
	if link.get("duel") == self:
		link.set("duel", null)
	# Leaving the duel scene (menu button, pause menu ...) ends the LAN game.
	if link.has_method(&"is_active") and link.call(&"is_active"):
		link.call(&"leave_game")


func _physics_process(_delta: float) -> void:
	if is_host and client_ready:
		link.call(&"send_snapshot", make_snapshot())


func _process(delta: float) -> void:
	if _left_timer < 0.0:
		return
	_left_timer -= delta
	if _left_timer <= 0.0:
		_left_timer = -1.0
		link.set("menu_notice", "Your opponent left the game.")
		link.call(&"leave_game")
		get_tree().paused = false
		Screens.goto(get_tree(), &"goto_menu")


## Both fighters, packed (host).
func make_snapshot() -> Array:
	var out: Array = []
	for f: Fighter in mode.fighters:
		var lock_index: int = mode.fighters.find(f.lock_on.target) if f.lock_on.is_locked() else -1
		out.append(NetTypes.pack_fighter(f, lock_index))
	return out


# ------------------------------------------------------------------ messages from SessionManager

## Host: the client's stick + parry held (every tick).
func on_remote_input(move: Vector2, parry_held: bool) -> void:
	if remote != null:
		remote.on_input(move, parry_held)


## Host: the client pressed a button at `at_server_time` (host clock).
func on_remote_press(button: String, at_server_time: float) -> void:
	if remote == null:
		return
	var rtt: float = float(link.get("rtt"))
	remote.on_press(button, at_server_time, link.call(&"net_time"), NetTypes.latency_allowance(rtt))


## Client: a snapshot of both fighters, taken at host time `server_t`.
func on_snapshot(server_t: float, data: Array) -> void:
	if is_host or data.size() != mode.fighters.size() or puppets.is_empty():
		return
	var age: float = clampf(float(link.call(&"server_time")) - server_t, 0.0, MAX_SNAPSHOT_AGE)
	for i: int in data.size():
		if not (data[i] is Array):
			return
		var d: Dictionary = NetTypes.unpack_fighter(data[i])
		if d.is_empty():
			return
		puppets[i].apply_snapshot(d, age)
		var li: int = int(d["lock"])
		var target: Fighter = mode.fighters[li] if li >= 0 and li < mode.fighters.size() and li != i else null
		mode.fighters[i].lock_on.force_target(target)
	snapshots_received += 1


## Client: something happened on the host. args are plain values (indices).
func on_event(kind: String, args: Array) -> void:
	if is_host:
		return
	events_received += 1
	match kind:
		"hit": _replay_hit(args)
		"block": _replay_block(args)
		"parry": _replay_parry(args)
		"broken":
			_fighter(args, 0).posture_broken.emit()
		"dodge":
			_fighter(args, 0).defense.dodge_started.emit(args[1] as Vector3)
		"dodged": _replay_dodged(args)
		"died": _replay_died(args)
		"finisher": _replay_finisher(args)
		"round_start":
			mode.net_round_start(int(args[0]), _wins(args[1]))
		"fight":
			mode.net_begin_fight()
		"round_end":
			mode.net_round_end(int(args[0]), _wins(args[1]))
		"match_end":
			mode.net_match_end(int(args[0]), _wins(args[1]))


## Either side: a small signal from the other player.
func on_signal(kind: String) -> void:
	if not is_host:
		return
	match kind:
		"ready":
			if client_ready:
				return
			client_ready = true
			if mode.hud != null:
				mode.hud.show_center("", 0.0)
			mode.start_match()
		"rematch":
			if mode.phase == GameMode.Phase.MATCH_END:
				mode.rematch()


## Client: the Rematch button asks the host (the host restarts for both).
func request_rematch() -> void:
	link.call(&"send_signal", "rematch")


# ------------------------------------------------------------------ host: fighter events → client

func _event(kind: String, args: Array) -> void:
	if client_ready:
		link.call(&"send_event", kind, args)


func _attack_index(attacker: Fighter, attack: AttackData) -> int:
	return attacker.weapon.attacks.find(attack) if attack != null else -1


func _other(i: int) -> Fighter:
	return mode.fighters[1 - i]


func _on_took_hit(attacker: Fighter, attack: AttackData, damage: float, i: int) -> void:
	_event("hit", [i, _attack_index(attacker, attack), damage])


func _on_blocked(attacker: Fighter, attack: AttackData, point: Vector3, damage: float, i: int) -> void:
	_event("block", [i, _attack_index(attacker, attack), point, damage])


func _on_parried(_attacker: Fighter, point: Vector3, i: int) -> void:
	_event("parry", [i, point])


func _on_posture_broken(i: int) -> void:
	_event("broken", [i])


func _on_dodged_attack(attacker: Fighter, attack: AttackData, i: int) -> void:
	_event("dodged", [i, _attack_index(attacker, attack)])


func _on_dodge_started(dir: Vector3, i: int) -> void:
	_event("dodge", [i, dir])


func _on_died(i: int) -> void:
	_event("died", [i])


func _on_finisher_started(attacker: Fighter, victim: Fighter, data: FinisherData) -> void:
	_event("finisher", [mode.fighters.find(attacker), mode.fighters.find(victim),
		attacker.weapon.finishers.find(data)])


func _on_round_started(n: int) -> void:
	_event("round_start", [n, _wins_array()])


func _on_phase_changed(phase: GameMode.Phase) -> void:
	if phase == GameMode.Phase.FIGHTING:
		_event("fight", [])


func _on_round_ended(winner: int) -> void:
	_event("round_end", [winner, _wins_array()])


func _on_match_ended(winner: int) -> void:
	_event("match_end", [winner, _wins_array()])


static func _wins_array() -> Array:
	return [GameState.round_wins[0], GameState.round_wins[1]]


# ------------------------------------------------------------------ client: replay events

func _fighter(args: Array, at: int) -> Fighter:
	return mode.fighters[clampi(int(args[at]), 0, mode.fighters.size() - 1)]


func _both(a: Fighter, b: Fighter) -> Array[Node]:
	var out: Array[Node] = [a, b]
	return out


func _replay_hit(args: Array) -> void:
	var victim: Fighter = _fighter(args, 0)
	var attacker: Fighter = mode.fighters[1 - mode.fighters.find(victim)]
	var attack: AttackData = attacker.weapon.get_attack(int(args[1])) if int(args[1]) >= 0 else null
	if attack != null:
		var t: CombatTuning = victim.tuning
		var stop: float = t.hit_stop_heavy if attack.is_heavy() else t.hit_stop_light
		if stop > 0.0:
			HitStop.apply(_both(victim, attacker), 0.0, stop)
	victim.body.play_hit_reaction(1.0)
	victim.took_hit.emit(attacker, attack, float(args[2]))


func _replay_block(args: Array) -> void:
	var defender: Fighter = _fighter(args, 0)
	var attacker: Fighter = mode.fighters[1 - mode.fighters.find(defender)]
	var attack: AttackData = attacker.weapon.get_attack(int(args[1]))
	if attack == null:
		return
	HitStop.apply(_both(defender, attacker), 0.0, defender.tuning.block_hit_stop)
	defender.body.play_hit_reaction(0.35)
	defender.blocked.emit(attacker, attack, args[2] as Vector3, float(args[3]))


func _replay_parry(args: Array) -> void:
	var defender: Fighter = _fighter(args, 0)
	var attacker: Fighter = mode.fighters[1 - mode.fighters.find(defender)]
	var t: CombatTuning = defender.tuning
	var both: Array[Node] = _both(defender, attacker)
	HitStop.apply(both, 0.0, t.parry_hit_stop)
	HitStop.apply(both, t.parry_slowmo_scale, t.parry_hit_stop + t.parry_slowmo_time)
	attacker.combat.puppet_set(-1, 0.0, false, 0.0)   # the swing stops at once
	attacker.body.play_hit_reaction(0.6)
	defender.parried.emit(attacker, args[1] as Vector3)
	attacker.got_parried.emit(defender)


func _replay_dodged(args: Array) -> void:
	var f: Fighter = _fighter(args, 0)
	var attacker: Fighter = mode.fighters[1 - mode.fighters.find(f)]
	var attack: AttackData = attacker.weapon.get_attack(int(args[1]))
	if attack == null:
		return
	if attack.unparryable and f.tuning.near_miss_slowmo:
		HitStop.apply(_both(f, attacker), f.tuning.parry_slowmo_scale, f.tuning.parry_slowmo_time)
	f.dodged_attack.emit(attacker, attack)


func _replay_died(args: Array) -> void:
	if mode.finisher_director.is_active():
		return   # the finisher brings its own slow-mo
	var f: Fighter = _fighter(args, 0)
	var other: Fighter = mode.fighters[1 - mode.fighters.find(f)]
	HitStop.apply(_both(f, other), f.tuning.kill_slowmo_scale, f.tuning.kill_slowmo_time)


func _replay_finisher(args: Array) -> void:
	var attacker: Fighter = _fighter(args, 0)
	var victim: Fighter = _fighter(args, 1)
	var list: Array[FinisherData] = attacker.weapon.finishers
	var index: int = int(args[2])
	if attacker == victim or index < 0 or index >= list.size():
		return
	mode.finisher_director.start(attacker, victim, list[index])


static func _wins(value: Variant) -> Array[int]:
	var out: Array[int] = [0, 0]
	if value is Array and (value as Array).size() == 2:
		out = [int(value[0]), int(value[1])]
	return out


# ------------------------------------------------------------------ disconnect

func _on_opponent_left() -> void:
	if _left_timer >= 0.0:
		return
	for f: Fighter in mode.fighters:
		f.input_locked = true
	if mode.hud != null:
		mode.hud.show_center("OPPONENT LEFT", LEFT_MESSAGE_TIME + 1.0)
	if mode.victory_screen != null:
		mode.victory_screen.hide_screen()
	_left_timer = LEFT_MESSAGE_TIME
