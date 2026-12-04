## SessionManager (autoload)
## LAN multiplayer (CLAUDE.md section 9): host, find, join and leave local
## games, plus every network message of a duel.
##  - ENet (Godot high-level multiplayer) on UDP 7777. The host is the server
##    and also plays; only one opponent may join.
##  - LAN discovery broadcast on UDP 7778 (LanDiscovery) + "Join by IP".
##  - Ping every 0.5 s both ways: round-trip time (for the parry latency
##    allowance) and, on the client, the clock offset to the host's clock.
##  - Hello / welcome: protocol version check and fighter profile exchange.
##  - During a duel it only RELAYS messages; the duel logic lives in NetDuel
##    (scripts/net/net_duel.gd), which registers itself as `duel`.
## All RPC functions live here because this node has the same path
## (/root/SessionManager) on both devices.
extends Node

const GAME_PORT: int = NetTypes.GAME_PORT
const DISCOVERY_PORT: int = NetTypes.DISCOVERY_PORT
## Give up connecting after this many seconds.
const CONNECT_TIMEOUT: float = 6.0
const PING_INTERVAL: float = 0.5
## Clock-offset estimate = the sample with the lowest ping among the last N.
const OFFSET_SAMPLES: int = 10

enum Role { NONE, HOST, CLIENT }

## Hosts seen on the LAN changed (list of {"name", "ip", "port", "version"}).
signal hosts_updated(hosts: Array[Dictionary])
## Host: the server is open (ip = this device's LAN address, may be "").
signal hosting_started(ip: String)
## Client: connected and accepted by the host.
signal connected_to_game
## Host: an opponent joined (their profile is in opponent_profile).
signal opponent_joined
## Connecting / hosting failed. `reason` is a friendly sentence for the UI.
signal connection_failed(reason: String)
## The other player disconnected or left.
signal opponent_left

var role: Role = Role.NONE
## Smoothed round-trip time to the other device, seconds.
var rtt: float = 0.0
## Client: host clock minus our clock (seconds). Host: 0.
var clock_offset: float = 0.0
## Both profiles of the current LAN match (host = player 1, client = player 2).
var host_profile: FighterProfile = null
var client_profile: FighterProfile = null
## The duel currently using the connection (a NetDuel), or null.
var duel: Node = null
## A message for the main menu to show once (e.g. "Your opponent left").
var menu_notice: String = ""
## Test hook: delay every outgoing press message by this many seconds
## (simulates a slow network in tools/lan_test.gd). 0 in the real game.
var debug_press_delay: float = 0.0

var _peer: ENetMultiplayerPeer = null
var _discovery: LanDiscovery
var _opponent_id: int = 0
var _connect_left: float = 0.0
var _ping_left: float = 0.0
var _samples: Array[Vector2] = []   # (rtt, offset) pairs


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_discovery = LanDiscovery.new()
	_discovery.name = "LanDiscovery"
	add_child(_discovery)
	_discovery.hosts_changed.connect(func(h: Array[Dictionary]) -> void: hosts_updated.emit(h))
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


# ------------------------------------------------------------------ public API

## Opens a game on UDP 7777 and starts announcing it on the LAN.
func host_local_game() -> Error:
	leave_game()
	_peer = ENetMultiplayerPeer.new()
	var err: Error = _peer.create_server(GAME_PORT, 1)
	if err != OK:
		_peer = null
		connection_failed.emit("Could not open a game on port %d. Is another copy of Ash already hosting?" % GAME_PORT)
		return err
	multiplayer.multiplayer_peer = _peer
	role = Role.HOST
	host_profile = SaveManager.get_player_profile()
	_discovery.start_broadcast(device_name(), GAME_PORT)
	hosting_started.emit(get_local_ip())
	return OK


## Starts listening for hosts on the LAN (results arrive via hosts_updated).
func find_local_games() -> void:
	if not _discovery.is_listening():
		var err: Error = _discovery.start_listening()
		if err != OK:
			connection_failed.emit("Can't search for games (port %d is busy). Use \"Join by IP\" instead." % DISCOVERY_PORT)
	hosts_updated.emit(_discovery.get_hosts())


func stop_finding() -> void:
	_discovery.stop_listening()


func get_found_hosts() -> Array[Dictionary]:
	return _discovery.get_hosts()


## Joins the index-th host from the found list.
func join_local_game(index: int) -> Error:
	var hosts: Array[Dictionary] = get_found_hosts()
	if index < 0 or index >= hosts.size():
		connection_failed.emit("That game is no longer available. Press Refresh.")
		return ERR_DOES_NOT_EXIST
	return join_by_ip(hosts[index]["ip"], int(hosts[index]["port"]))


## Joins a host by its IP address (works even when broadcasts are blocked).
func join_by_ip(ip: String, port: int = GAME_PORT) -> Error:
	ip = ip.strip_edges()
	if not ip.is_valid_ip_address():
		connection_failed.emit("\"%s\" is not an IP address. It looks like 192.168.1.5" % ip)
		return ERR_INVALID_PARAMETER
	leave_game()
	_peer = ENetMultiplayerPeer.new()
	var err: Error = _peer.create_client(ip, port)
	if err != OK:
		_peer = null
		connection_failed.emit("Could not start connecting (error %d)." % err)
		return err
	multiplayer.multiplayer_peer = _peer
	role = Role.CLIENT
	client_profile = SaveManager.get_player_profile()
	_connect_left = CONNECT_TIMEOUT
	return OK


## Closes the connection (if any) and stops discovery. Safe to call any time.
func leave_game() -> void:
	var had: bool = role != Role.NONE
	role = Role.NONE   # first, so the disconnect callbacks ignore our own leaving
	_discovery.stop_broadcast()
	_discovery.stop_listening()
	if _peer != null:
		_peer.close()
		_peer = null
	if had or multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_opponent_id = 0
	_connect_left = 0.0
	_samples.clear()
	rtt = 0.0
	clock_offset = 0.0
	duel = null


func is_active() -> bool:
	return role != Role.NONE


func is_host() -> bool:
	return role == Role.HOST


## True once the other player is connected (and accepted).
func has_opponent() -> bool:
	return _opponent_id != 0


## Host only: both players are here → load the duel on both devices.
func start_match() -> void:
	if role != Role.HOST or _opponent_id == 0:
		return
	_rpc_start_match.rpc(host_profile.to_dict(), client_profile.to_dict())


# ------------------------------------------------------------------ clocks

## This device's clock (seconds, real time, never paused).
static func net_time() -> float:
	return Time.get_ticks_usec() / 1000000.0


## The host's clock, as well as we can tell (host: its own clock).
func server_time() -> float:
	return net_time() + clock_offset


## Ping in milliseconds (for the debug overlay).
func ping_ms() -> int:
	return roundi(rtt * 1000.0)


# ------------------------------------------------------------------ duel messages (used by NetDuel)

## Client → host, every physics tick: stick direction + parry held.
func send_input(move: Vector2, parry_held: bool) -> void:
	if role == Role.CLIENT and _opponent_id != 0:
		_rpc_input.rpc_id(1, move, parry_held)


## Client → host: a button press, with the time it happened on the HOST clock.
func send_press(button: String) -> void:
	if role != Role.CLIENT or _opponent_id == 0:
		return
	var at: float = server_time()
	if debug_press_delay > 0.0:
		await get_tree().create_timer(debug_press_delay, true, false, true).timeout
		if role != Role.CLIENT:
			return
	_rpc_press.rpc_id(1, button, at)


## Host → client: the state of both fighters (60 times a second).
func send_snapshot(data: Array) -> void:
	if role == Role.HOST and _opponent_id != 0:
		_rpc_snapshot.rpc_id(_opponent_id, net_time(), data)


## Host → client: something happened (hit, parry, round over ...).
func send_event(kind: String, args: Array) -> void:
	if role == Role.HOST and _opponent_id != 0:
		_rpc_event.rpc_id(_opponent_id, kind, args)


## Either side: "I'm in the duel scene" / "I want a rematch".
func send_signal(kind: String) -> void:
	if _opponent_id != 0:
		_rpc_signal.rpc_id(_opponent_id, kind)


# ------------------------------------------------------------------ RPCs

@rpc("any_peer", "call_remote", "reliable")
func _rpc_hello(version: int, profile: Dictionary) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	if role != Role.HOST:
		return
	if version != NetTypes.PROTOCOL_VERSION:
		_rpc_rejected.rpc_id(sender, "The other device has a different version of Ash. Update both.")
		_kick_later(sender)
		return
	if _opponent_id != 0 and _opponent_id != sender:
		_rpc_rejected.rpc_id(sender, "That game is already full.")
		_kick_later(sender)
		return
	_opponent_id = sender
	client_profile = FighterProfile.from_network(profile)
	_discovery.stop_broadcast()
	_rpc_welcome.rpc_id(sender, host_profile.to_dict())
	opponent_joined.emit()


@rpc("authority", "call_remote", "reliable")
func _rpc_welcome(profile: Dictionary) -> void:
	if role != Role.CLIENT:
		return
	_opponent_id = 1
	_connect_left = 0.0
	host_profile = FighterProfile.from_network(profile)
	connected_to_game.emit()


@rpc("authority", "call_remote", "reliable")
func _rpc_rejected(reason: String) -> void:
	leave_game()
	connection_failed.emit(reason)


@rpc("authority", "call_local", "reliable")
func _rpc_start_match(p1: Dictionary, p2: Dictionary) -> void:
	host_profile = FighterProfile.from_network(p1)
	client_profile = FighterProfile.from_network(p2)
	if role == Role.HOST:
		host_profile = SaveManager.get_player_profile()   # our own, unfiltered
	GameState.set_mode(GameState.Mode.LAN_HOST if role == Role.HOST else GameState.Mode.LAN_CLIENT)
	Screens.goto(get_tree(), &"goto_duel")


@rpc("any_peer", "call_remote", "unreliable")
func _rpc_ping(sent_at: float) -> void:
	_rpc_pong.rpc_id(multiplayer.get_remote_sender_id(), sent_at, net_time())


@rpc("any_peer", "call_remote", "unreliable")
func _rpc_pong(sent_at: float, their_time: float) -> void:
	if multiplayer.get_remote_sender_id() != _opponent_id:
		return
	var now: float = net_time()
	var sample_rtt: float = now - sent_at
	if sample_rtt < 0.0 or sample_rtt > 5.0:
		return
	rtt = sample_rtt if rtt <= 0.0 else lerpf(rtt, sample_rtt, 0.25)
	if role == Role.CLIENT:
		_samples.append(Vector2(sample_rtt, NetTypes.clock_offset(sent_at, their_time, now)))
		if _samples.size() > OFFSET_SAMPLES:
			_samples.pop_front()
		var best: Vector2 = _samples[0]
		for s: Vector2 in _samples:
			if s.x < best.x:
				best = s
		clock_offset = best.y


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rpc_input(move: Vector2, parry_held: bool) -> void:
	if role == Role.HOST and multiplayer.get_remote_sender_id() == _opponent_id and duel != null:
		duel.on_remote_input(move, parry_held)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_press(button: String, at_server_time: float) -> void:
	if role == Role.HOST and multiplayer.get_remote_sender_id() == _opponent_id and duel != null:
		duel.on_remote_press(button, at_server_time)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_snapshot(server_t: float, data: Array) -> void:
	if role == Role.CLIENT and duel != null:
		duel.on_snapshot(server_t, data)


@rpc("authority", "call_remote", "reliable")
func _rpc_event(kind: String, args: Array) -> void:
	if role == Role.CLIENT and duel != null:
		duel.on_event(kind, args)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_signal(kind: String) -> void:
	if multiplayer.get_remote_sender_id() == _opponent_id and duel != null:
		duel.on_signal(kind)


# ------------------------------------------------------------------ connection events

func _on_peer_connected(_id: int) -> void:
	pass # the client introduces itself with _rpc_hello


func _on_peer_disconnected(id: int) -> void:
	if role == Role.HOST and id == _opponent_id:
		_opponent_id = 0
		_samples.clear()
		rtt = 0.0
		if duel == null:
			_discovery.start_broadcast(device_name(), GAME_PORT)   # still in the lobby: wait again
		opponent_left.emit()


func _on_connected_to_server() -> void:
	if role == Role.CLIENT:
		_rpc_hello.rpc_id(1, NetTypes.PROTOCOL_VERSION, client_profile.to_dict())


func _on_connection_failed() -> void:
	if role != Role.CLIENT:
		return
	leave_game()
	connection_failed.emit(cant_find_message())


func _on_server_disconnected() -> void:
	if role != Role.CLIENT:
		return
	var was_connected: bool = _opponent_id != 0
	leave_game()
	if was_connected:
		opponent_left.emit()
	else:
		connection_failed.emit(cant_find_message())


static func cant_find_message() -> String:
	return "Can't find a game there. Make sure both devices are on the same Wi-Fi / hotspot, the host is waiting, and the IP is right."


func _kick_later(id: int) -> void:
	await get_tree().create_timer(0.3, true, false, true).timeout
	if _peer != null and role == Role.HOST:
		_peer.disconnect_peer(id)


func _process(delta: float) -> void:
	if role == Role.NONE:
		return
	if _connect_left > 0.0:
		_connect_left -= delta
		if _connect_left <= 0.0 and _opponent_id == 0:
			leave_game()
			connection_failed.emit(cant_find_message())
			return
	if _opponent_id != 0:
		_ping_left -= delta
		if _ping_left <= 0.0:
			_ping_left = PING_INTERVAL
			_rpc_ping.rpc_id(_opponent_id, net_time())


# ------------------------------------------------------------------ helpers

## A friendly name for this device, shown in the other player's game list.
func device_name() -> String:
	var who: String = SaveManager.get_player_profile().display_name
	var model: String = OS.get_model_name()
	if model == "" or model == "GenericDevice":
		model = OS.get_environment("COMPUTERNAME")
	if model == "":
		model = OS.get_name()
	return ("%s (%s)" % [who, model]).left(40)


## Returns the first private IPv4 address of this device (192.168.x.x,
## 10.x.x.x or 172.16-31.x.x), or an empty string if none is found.
## Prefers 192.168.x.x (home Wi-Fi / phone hotspots usually use it).
func get_local_ip() -> String:
	var found: String = ""
	for address: String in IP.get_local_addresses():
		if is_private_ipv4(address):
			if address.begins_with("192.168."):
				return address
			if found == "":
				found = address
	return found


## True for private LAN IPv4 addresses. Pure function so it can be unit tested.
static func is_private_ipv4(address: String) -> bool:
	var parts: PackedStringArray = address.split(".")
	if parts.size() != 4:
		return false
	for p: String in parts:
		if not p.is_valid_int():
			return false
	var a: int = parts[0].to_int()
	var b: int = parts[1].to_int()
	if a == 10:
		return true
	if a == 192 and b == 168:
		return true
	if a == 172 and b >= 16 and b <= 31:
		return true
	return false
