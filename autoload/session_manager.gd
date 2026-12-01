## SessionManager (autoload)
## LAN multiplayer entry point (CLAUDE.md section 9): host, find, join and
## leave local games. ENet on UDP 7777, LAN discovery broadcast on UDP 7778.
## Milestone 1: stub with the public API. Implemented in Milestone 10.
extends Node

const GAME_PORT: int = 7777
const DISCOVERY_PORT: int = 7778

signal hosts_updated(hosts: Array[Dictionary])
signal connected_to_game
signal connection_failed(reason: String)
signal opponent_left


func host_local_game() -> Error:
	push_warning("SessionManager.host_local_game() is not implemented yet (Milestone 10).")
	return ERR_UNAVAILABLE


func find_local_games() -> void:
	pass


func join_local_game(_index: int) -> Error:
	return ERR_UNAVAILABLE


func join_by_ip(_ip: String) -> Error:
	return ERR_UNAVAILABLE


func leave_game() -> void:
	pass


## Returns the first private IPv4 address of this device (192.168.x.x,
## 10.x.x.x or 172.16-31.x.x), or an empty string if none is found.
func get_local_ip() -> String:
	for address: String in IP.get_local_addresses():
		if is_private_ipv4(address):
			return address
	return ""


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
