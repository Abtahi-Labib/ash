## lan_discovery.gd
## Finds games on the same Wi-Fi / hotspot (CLAUDE.md section 9).
##  - Host: broadcasts a small packet (game, version, host name, port) every
##    second to 255.255.255.255 on UDP 7778.
##  - Joiner: listens on UDP 7778 and keeps a list of hosts seen in the last
##    few seconds.
## Some hotspots / phones block broadcasts — that's why "Join by IP" exists.
class_name LanDiscovery
extends Node

signal hosts_changed(hosts: Array[Dictionary])

const BROADCAST_INTERVAL: float = 1.0
## A host disappears from the list if not heard for this long.
const HOST_TIMEOUT: float = 3.5

var _sender: PacketPeerUDP = null
var _listener: PacketPeerUDP = null
var _packet: PackedByteArray
var _send_timer: float = 0.0
## ip -> {"name", "ip", "port", "version", "seen"}
var _hosts: Dictionary = {}
var _clock: float = 0.0


func start_broadcast(host_name: String, port: int) -> Error:
	stop_broadcast()
	_sender = PacketPeerUDP.new()
	_sender.set_broadcast_enabled(true)
	var err: Error = _sender.set_dest_address("255.255.255.255", NetTypes.DISCOVERY_PORT)
	_packet = NetTypes.make_discovery_packet(host_name, port)
	_send_timer = 0.0
	return err


func stop_broadcast() -> void:
	if _sender != null:
		_sender.close()
		_sender = null


func start_listening() -> Error:
	stop_listening()
	_hosts.clear()
	_listener = PacketPeerUDP.new()
	var err: Error = _listener.bind(NetTypes.DISCOVERY_PORT)
	if err != OK:
		_listener = null
	return err


func stop_listening() -> void:
	if _listener != null:
		_listener.close()
		_listener = null


func is_listening() -> bool:
	return _listener != null


## Current list of hosts, newest first.
func get_hosts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for h: Dictionary in _hosts.values():
		out.append(h)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["seen"] > b["seen"])
	return out


func _process(delta: float) -> void:
	_clock += delta
	if _sender != null:
		_send_timer -= delta
		if _send_timer <= 0.0:
			_send_timer = BROADCAST_INTERVAL
			_sender.put_packet(_packet)
	if _listener != null:
		var changed: bool = false
		while _listener.get_available_packet_count() > 0:
			var bytes: PackedByteArray = _listener.get_packet()
			var ip: String = _listener.get_packet_ip()
			var info: Dictionary = NetTypes.parse_discovery_packet(bytes)
			if info.is_empty():
				continue
			info["ip"] = ip
			info["seen"] = _clock
			if not _hosts.has(ip):
				changed = true
			_hosts[ip] = info
		for ip: String in _hosts.keys():
			if _clock - float(_hosts[ip]["seen"]) > HOST_TIMEOUT:
				_hosts.erase(ip)
				changed = true
		if changed:
			hosts_changed.emit(get_hosts())


func _exit_tree() -> void:
	stop_broadcast()
	stop_listening()
