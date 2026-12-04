## net_types.gd
## Shared network constants and the small pack / unpack helpers used by the
## LAN code (CLAUDE.md section 9). Everything that travels over the network
## is packed here, so the format lives in one place and can be unit tested.
class_name NetTypes
extends RefCounted

const GAME_ID: String = "ASH"
## Bump when the network format changes; host and client must match.
const PROTOCOL_VERSION: int = 1
const GAME_PORT: int = 7777
const DISCOVERY_PORT: int = 7778
## Parry latency allowance is ping/2, but never more than this (LAN).
const MAX_LATENCY_ALLOWANCE: float = 0.06

## Buttons sent as reliable "press" messages (with a timestamp).
const PRESS_BUTTONS: Array[String] = ["light", "heavy", "parry", "dodge", "lock_on", "finisher"]


# ------------------------------------------------------------------ discovery

## The host's "I'm here" broadcast, as bytes.
static func make_discovery_packet(host_name: String, port: int) -> PackedByteArray:
	return JSON.stringify({"game": GAME_ID, "v": PROTOCOL_VERSION, "name": host_name,
		"port": port}).to_utf8_buffer()


## Parses a broadcast. Empty dictionary if it isn't a valid Ash packet.
static func parse_discovery_packet(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() < 2 or bytes.size() > 1024 or bytes[0] != 123:   # must start with "{"
		return {}
	# A JSON object (not JSON.parse_string, which prints an error for every
	# stray packet another program sends to this port).
	var json := JSON.new()
	if json.parse(bytes.get_string_from_utf8()) != OK or not (json.data is Dictionary):
		return {}
	var d: Dictionary = json.data
	if d.get("game", "") != GAME_ID or not d.has("port") or not d.has("name"):
		return {}
	return {"name": String(d["name"]), "port": int(d["port"]), "version": int(d.get("v", 0))}


# ------------------------------------------------------------------ timing

## Parry latency allowance for a measured round-trip time (seconds).
static func latency_allowance(rtt: float) -> float:
	return clampf(rtt * 0.5, 0.0, MAX_LATENCY_ALLOWANCE)


## Server side: when did the client really press? The client's claim is
## trusted only within [now - allowance, now] — older claims are clamped
## (a client can't "travel back in time" further than its ping allows) and
## claims from the future are clamped to now.
static func clamp_press_time(claimed: float, now: float, allowance: float) -> float:
	if not is_finite(claimed):
		return now   # garbage timestamp: treat the press as happening on arrival
	return clampf(claimed, now - clampf(allowance, 0.0, MAX_LATENCY_ALLOWANCE), now)


## Client side: new clock offset estimate from one ping round trip.
## offset = server_time - client_time.
static func clock_offset(client_sent: float, server_time: float, client_received: float) -> float:
	var rtt: float = client_received - client_sent
	return server_time + rtt * 0.5 - client_received


# ------------------------------------------------------------------ snapshots

## One fighter's visible state, packed for a snapshot.
static func pack_fighter(f: Fighter, lock_index: int) -> Array:
	var pose: Variant = f.pose_override
	return [
		f.global_position, f.rotation.y, int(f.state),
		f.vitals.health, f.vitals.stamina, f.vitals.posture,
		f.combat.current_attack_index(), f.combat.attack_time(), f.combat.is_counter_attack(),
		f.get_move_velocity(), lock_index, f.input_locked,
		pose if pose is Vector3 else Vector3.ZERO, pose is Vector3,
		f.vitals.exhausted,
	]


## Number of values in one packed fighter.
const FIGHTER_FIELDS: int = 15


## Named view of a packed fighter (used by NetPuppet). Empty if malformed.
static func unpack_fighter(a: Array) -> Dictionary:
	if a.size() != FIGHTER_FIELDS or not (a[0] is Vector3) or not (a[9] is Vector3) 			or not (a[12] is Vector3):
		return {}
	return {
		"pos": a[0], "rot_y": a[1], "state": a[2],
		"health": a[3], "stamina": a[4], "posture": a[5],
		"attack": a[6], "attack_t": a[7], "counter": a[8],
		"vel": a[9], "lock": a[10], "locked": a[11],
		"pose": a[12], "has_pose": a[13], "exhausted": a[14],
	}
