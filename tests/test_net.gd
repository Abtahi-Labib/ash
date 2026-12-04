## test_net.gd
## Milestone 10: LAN multiplayer logic that can be tested in one process —
## packet / snapshot formats, clock and latency math, profile sanitising,
## the host's remote controller, PARRY FAIRNESS over the network (a late
## message with an honest timestamp still counts as perfect; an old claim
## can't fake one), client puppets with prediction, and the LAN round flow
## of GameMode for host and client.
## The real two-device test is tools/lan_test.gd (two processes).
extends GutTest

const FIGHTER_SCENE: PackedScene = preload("res://scenes/fighters/fighter.tscn")
const R := ParryJudge.Result

var _world: Node3D


func before_each() -> void:
	_world = _make_world()
	add_child_autofree(_world)


func after_each() -> void:
	HitStop.tick(100.0)
	GameState.reset_match()


func _make_world() -> Node3D:
	var w := Node3D.new()
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	ground.add_child(shape)
	ground.position = Vector3(0, -0.5, 0)
	w.add_child(ground)
	return w


func _spawn(world: Node3D, pos: Vector3, face_toward: Vector3) -> Fighter:
	var f: Fighter = FIGHTER_SCENE.instantiate()
	f.position = pos
	f.rotation.y = Fighter.yaw_from_direction((face_toward - pos).normalized())
	world.add_child(f)
	return f


# ================================================================== formats and math

func test_discovery_packet_round_trip() -> void:
	var bytes: PackedByteArray = NetTypes.make_discovery_packet("Abtahi (PC)", 7777)
	var info: Dictionary = NetTypes.parse_discovery_packet(bytes)
	assert_eq(info.get("name"), "Abtahi (PC)")
	assert_eq(info.get("port"), 7777)
	assert_eq(info.get("version"), NetTypes.PROTOCOL_VERSION)


func test_discovery_ignores_other_packets() -> void:
	assert_true(NetTypes.parse_discovery_packet("hello".to_utf8_buffer()).is_empty())
	assert_true(NetTypes.parse_discovery_packet('{"game":"OTHER","name":"x","port":1}'.to_utf8_buffer()).is_empty())
	assert_true(NetTypes.parse_discovery_packet(PackedByteArray([0, 255, 3])).is_empty())


func test_latency_allowance_is_half_ping_capped_at_60ms() -> void:
	assert_almost_eq(NetTypes.latency_allowance(0.0), 0.0, 0.0001)
	assert_almost_eq(NetTypes.latency_allowance(0.03), 0.015, 0.0001)
	assert_almost_eq(NetTypes.latency_allowance(0.12), 0.06, 0.0001)
	assert_almost_eq(NetTypes.latency_allowance(2.0), 0.06, 0.0001, "high ping never gives more than 60 ms")


func test_clamp_press_time() -> void:
	assert_almost_eq(NetTypes.clamp_press_time(9.98, 10.0, 0.05), 9.98, 0.0001, "honest claim kept")
	assert_almost_eq(NetTypes.clamp_press_time(5.0, 10.0, 0.05), 9.95, 0.0001, "old claim clamped")
	assert_almost_eq(NetTypes.clamp_press_time(11.0, 10.0, 0.05), 10.0, 0.0001, "future claim clamped")
	assert_almost_eq(NetTypes.clamp_press_time(NAN, 10.0, 0.05), 10.0, 0.0001, "garbage = now")
	assert_almost_eq(NetTypes.clamp_press_time(5.0, 10.0, 3.0), 9.94, 0.0001, "allowance itself capped")


func test_clock_offset_estimate() -> void:
	# Client sends at 100.0 (its clock), host answers 250.01, client gets it at 100.02.
	# One-way = 10 ms, so the host clock was 250.02 when we got it: offset = 150.
	assert_almost_eq(NetTypes.clock_offset(100.0, 250.01, 100.02), 150.0, 0.0001)


func test_private_ip_detection() -> void:
	for ip: String in ["192.168.1.5", "10.0.0.2", "172.16.0.1", "172.31.255.1"]:
		assert_true(SessionManager.is_private_ipv4(ip), ip)
	for ip: String in ["8.8.8.8", "172.32.0.1", "127.0.0.1", "fe80::1", "192.168.1", "a.b.c.d"]:
		assert_false(SessionManager.is_private_ipv4(ip), ip)


func test_join_by_ip_rejects_bad_address() -> void:
	watch_signals(SessionManager)
	assert_eq(SessionManager.join_by_ip("not an ip"), ERR_INVALID_PARAMETER)
	assert_signal_emitted(SessionManager, "connection_failed")
	assert_false(SessionManager.is_active())


func test_profile_from_network_is_sanitised() -> void:
	var good: FighterProfile = FighterProfile.default_p2()
	good.weapon = &"spear"
	var back: FighterProfile = FighterProfile.from_network(good.to_dict())
	assert_eq(back.display_name, good.display_name)
	assert_eq(back.weapon, &"spear")
	assert_eq(back.headwear, &"kasa")
	assert_eq(back.robe_color, good.robe_color)
	# Strings instead of StringNames (what JSON-ish senders do) are accepted.
	var loose: FighterProfile = FighterProfile.from_network({"weapon": "sword", "body": "body_b"})
	assert_eq(loose.weapon, &"sword")
	assert_eq(loose.body, &"body_b")
	# Bad data falls back to defaults instead of breaking the game.
	var bad: FighterProfile = FighterProfile.from_network({
		"display_name": "  A very very long name that never ends  ", "weapon": "../../evil",
		"body": "body_z", "style_id": "ninja", "robe_color": "red", "hacked": 1})
	assert_eq(bad.display_name.length(), 16)
	assert_eq(bad.weapon, &"katana")
	assert_eq(bad.body, &"body_a")
	assert_eq(bad.style_id, &"ronin")
	assert_eq(bad.robe_color, FighterProfile.new().robe_color, "wrong type ignored")
	assert_eq(FighterProfile.from_network({"display_name": "   "}).display_name, "Opponent")


func test_fighter_snapshot_round_trip() -> void:
	var f: Fighter = _spawn(_world, Vector3(1, 0, 2), Vector3.ZERO)
	await wait_physics_frames(2)
	f.vitals.health = 63.0
	f.vitals.posture = 41.0
	var packed: Array = NetTypes.pack_fighter(f, 1)
	assert_eq(packed.size(), NetTypes.FIGHTER_FIELDS)
	var d: Dictionary = NetTypes.unpack_fighter(packed)
	assert_almost_eq((d["pos"] as Vector3).x, 1.0, 0.05)
	assert_eq(d["health"], 63.0)
	assert_eq(d["posture"], 41.0)
	assert_eq(d["lock"], 1)
	assert_eq(d["attack"], -1)
	assert_true(NetTypes.unpack_fighter([1, 2, 3]).is_empty(), "malformed snapshot ignored")


# ================================================================== host: remote controller

func test_remote_controller_turns_messages_into_input() -> void:
	var c := NetRemoteController.new()
	c.on_input(Vector2(3.0, 0.0), false)
	c.on_press("light", 10.0, 10.0, 0.05)
	c.on_press("teleport", 10.0, 10.0, 0.05)   # unknown button: ignored
	var i: FighterInput = c.build_input(10.0)
	assert_almost_eq(i.move_dir.length(), 1.0, 0.001, "stick limited to 1")
	assert_true(i.light_pressed)
	assert_false(i.parry_pressed)
	var next: FighterInput = c.build_input(10.02)
	assert_false(next.light_pressed, "a press is used once")
	c.on_input(Vector2(NAN, 0.0), true)
	assert_almost_eq(c.move_dir.length(), 1.0, 0.001, "NaN input ignored")
	c.free()


func test_remote_parry_age_respects_allowance() -> void:
	var c := NetRemoteController.new()
	c.on_press("parry", 9.97, 10.0, 0.05)   # pressed 30 ms before it arrived
	var i: FighterInput = c.build_input(10.0)
	assert_true(i.parry_pressed)
	assert_true(i.parry_held, "a parry press also starts the hold")
	assert_almost_eq(i.parry_press_age, 0.03, 0.0001)
	c.on_press("parry", 8.0, 10.0, 0.05)    # claims 2 s ago: only 50 ms believed
	assert_almost_eq(c.build_input(10.0).parry_press_age, 0.05, 0.0001)
	for k: int in 20:
		c.on_press("light", 10.0, 10.0, 0.0)
	assert_lte(c._presses.size(), NetRemoteController.MAX_QUEUED, "press flood capped")
	c.free()


# ================================================================== PARRY FAIRNESS over the network

## Defender driven like on the host: presses arrive as network messages, using
## the physics-tick clock as the host clock so the test is exact.
class NetTimed extends NetRemoteController:
	var tick: int = -1
	## tick -> [claimed seconds before arrival, allowance]
	var deliveries: Dictionary = {}

	func gather_input(_f: Fighter) -> FighterInput:
		tick += 1
		var now: float = DefenseComponent.tick_clock()
		if deliveries.has(tick):
			var d: Array = deliveries[tick]
			on_press("parry", now - float(d[0]), now, float(d[1]))
		return build_input(now)


class AttackOnce extends FighterController:
	var tick: int = -1

	func gather_input(_f: Fighter) -> FighterInput:
		tick += 1
		var i := FighterInput.new()
		i.light_pressed = tick == 5
		return i


## The parry message is DELIVERED `deliver_after` ticks after the blade hit,
## claiming it was pressed `claimed_ago` seconds before it arrived.
func _net_trial(deliver_after: int, claimed_ago: float, allowance: float) -> Dictionary:
	var w: Node3D = _make_world()
	add_child(w)
	var defender: Fighter = _spawn(w, Vector3.ZERO, Vector3(0, 0, 1.8))
	var attacker: Fighter = _spawn(w, Vector3(0, 0, 1.8), Vector3.ZERO)
	var dc := NetTimed.new()
	var ac := AttackOnce.new()
	w.add_child(dc)
	w.add_child(ac)
	defender.controller = dc
	attacker.controller = ac
	var info: Dictionary = {"judged": [], "impact": -1}
	defender.defense.parry_judged.connect(func(r: ParryJudge.Result, l: float) -> void:
		info["judged"].append([r, l]))
	attacker.combat.attack_resolved.connect(func(_t: Fighter, _a: AttackData, _o: int) -> void:
		if info["impact"] < 0:
			info["impact"] = dc.tick
			dc.deliveries[dc.tick + deliver_after] = [claimed_ago, allowance])
	while dc.tick < 90:
		await wait_physics_frames(1)
	info["health"] = defender.vitals.health
	info["attacker_state"] = attacker.state
	w.queue_free()
	HitStop.tick(100.0)
	await wait_physics_frames(2)
	return info


func test_net_parry_pressed_before_hit_but_arriving_after_is_perfect() -> void:
	# Pressed 50 ms before arrival, arrives 33 ms after the hit → pressed 17 ms
	# BEFORE the hit. Ping allows 60 ms: a perfect parry, no damage.
	var r: Dictionary = await _net_trial(2, 0.05, 0.06)
	gut.p("LAN parry, honest timestamp, 60 ms allowance: %s" % str(r["judged"]))
	assert_false(r["judged"].is_empty())
	if not r["judged"].is_empty():
		assert_eq(r["judged"][0][0], R.PERFECT)
	assert_eq(r["health"], 100.0, "perfect parry = no damage")


func test_net_parry_without_allowance_is_only_a_block() -> void:
	# Same message, but no measured ping (allowance 0): the press counts when
	# it arrived, 33 ms after the hit → late = block.
	var r: Dictionary = await _net_trial(2, 0.05, 0.0)
	assert_false(r["judged"].is_empty())
	if not r["judged"].is_empty():
		assert_eq(r["judged"][0][0], R.LATE_BLOCK)
	assert_almost_eq(r["health"], 96.0, 0.01, "block = 40% of 10 damage")


func test_net_parry_old_timestamp_cannot_fake_perfect() -> void:
	# Arrives 100 ms after the hit claiming it was pressed 1 s earlier. Only
	# 60 ms is believed → still 40 ms late: a block at best, never perfect.
	var r: Dictionary = await _net_trial(6, 1.0, 0.06)
	for j: Array in r["judged"]:
		assert_ne(j[0], R.PERFECT, "a client can't force a perfect parry")
	assert_lt(r["health"], 100.0, "took (block) damage")


func test_net_parry_garbage_timestamp_counts_as_arrival() -> void:
	var r: Dictionary = await _net_trial(2, NAN, 0.06)
	for j: Array in r["judged"]:
		assert_ne(j[0], R.PERFECT)
	assert_lt(r["health"], 100.0)


# ================================================================== client: puppets

## Stands in for SessionManager in puppet tests.
class FakeLink extends Node:
	var rtt: float = 0.02
	var inputs: int = 0
	var presses: Array[String] = []

	func send_input(_m: Vector2, _h: bool) -> void:
		inputs += 1

	func send_press(b: String) -> void:
		presses.append(b)


class Pressing extends FighterController:
	var next: String = ""
	var move: Vector3 = Vector3.ZERO

	func gather_input(_f: Fighter) -> FighterInput:
		var i := FighterInput.new()
		i.move_dir = move
		i.light_pressed = next == "light"
		i.parry_pressed = next == "parry"
		next = ""
		return i


func _snapshot_of(f: Fighter, overrides: Dictionary) -> Dictionary:
	var d: Dictionary = NetTypes.unpack_fighter(NetTypes.pack_fighter(f, -1))
	for k: String in overrides.keys():
		d[k] = overrides[k]
	return d


func test_puppet_copies_snapshot() -> void:
	var f: Fighter = _spawn(_world, Vector3.ZERO, Vector3(0, 0, 3))
	var link := FakeLink.new()
	add_child_autofree(link)
	var p := NetPuppet.new(f, false, link)
	f.puppet = p
	await wait_physics_frames(2)
	p.apply_snapshot(_snapshot_of(f, {"pos": Vector3(0.5, f.global_position.y, 0.0),
		"health": 40.0, "posture": 77.0, "state": CombatTypes.State.BLOCKING}), 0.0)
	await wait_physics_frames(10)
	assert_eq(f.vitals.health, 40.0)
	assert_eq(f.vitals.posture, 77.0)
	assert_eq(f.state, CombatTypes.State.BLOCKING)
	assert_almost_eq(f.global_position.x, 0.5, 0.05, "glides to the host's position")
	assert_eq(link.inputs, 0, "the opponent's puppet sends nothing")


func test_local_puppet_sends_presses_and_predicts_attack() -> void:
	var f: Fighter = _spawn(_world, Vector3.ZERO, Vector3(0, 0, 3))
	var link := FakeLink.new()
	add_child_autofree(link)
	var c := Pressing.new()
	_world.add_child(c)
	f.controller = c
	var p := NetPuppet.new(f, true, link)
	f.puppet = p
	await wait_physics_frames(2)
	p.apply_snapshot(_snapshot_of(f, {}), 0.0)
	c.next = "light"
	await wait_physics_frames(2)
	assert_eq(link.presses, ["light"] as Array[String])
	assert_gt(link.inputs, 0, "stick sent every tick")
	assert_true(f.combat.is_busy(), "swing shown at once (prediction)")
	assert_true(p.is_predicting())
	# A snapshot from before the host saw the press must not cancel it.
	p.apply_snapshot(_snapshot_of(f, {"attack": -1}), 0.0)
	assert_true(f.combat.is_busy(), "prediction survives a stale snapshot")
	# The host says we got hit: prediction dropped, host wins.
	p.apply_snapshot(_snapshot_of(f, {"attack": -1, "state": CombatTypes.State.HIT_STUN}), 0.0)
	assert_false(p.is_predicting())
	assert_false(f.combat.is_busy())
	assert_eq(f.state, CombatTypes.State.HIT_STUN)


func test_local_puppet_unconfirmed_prediction_expires() -> void:
	var f: Fighter = _spawn(_world, Vector3.ZERO, Vector3(0, 0, 3))
	var link := FakeLink.new()
	add_child_autofree(link)
	var c := Pressing.new()
	_world.add_child(c)
	f.controller = c
	var p := NetPuppet.new(f, true, link)
	f.puppet = p
	await wait_physics_frames(2)
	p.apply_snapshot(_snapshot_of(f, {}), 0.0)
	c.next = "parry"
	await wait_physics_frames(2)
	assert_eq(f.state, CombatTypes.State.PARRY_WINDOW, "parry pose predicted")
	await wait_physics_frames(roundi(p.hold_time() * 60.0) + 4)
	assert_false(p.is_predicting())
	assert_eq(f.state, CombatTypes.State.IDLE, "host never confirmed: back to its state")


# ================================================================== GameMode LAN flow

func _lan_match(role: GameMode.NetRole) -> GameMode:
	var gm := GameMode.new()
	gm.build_ui = false
	gm.set_net_role(role)
	add_child_autofree(gm)
	return gm


func test_host_waits_for_client_then_starts() -> void:
	var gm: GameMode = _lan_match(GameMode.NetRole.HOST)
	await wait_physics_frames(3)
	assert_eq(gm.round_number, 0, "no round before the client is ready")
	assert_true(gm.fighters[1].controller is NetRemoteController, "player 2 = the network")
	assert_eq(gm.local_index, 0)
	gm.net.on_signal("ready")
	assert_eq(gm.round_number, 1)
	assert_eq(gm.phase, GameMode.Phase.INTRO)
	var snap: Array = gm.net.make_snapshot()
	assert_eq(snap.size(), 2)
	assert_eq((snap[0] as Array).size(), NetTypes.FIGHTER_FIELDS)


func test_client_follows_host_round_flow() -> void:
	var gm: GameMode = _lan_match(GameMode.NetRole.CLIENT)
	await wait_physics_frames(2)
	assert_eq(gm.local_index, 1, "the client plays player 2")
	assert_not_null(gm.fighters[0].puppet)
	assert_not_null(gm.fighters[1].puppet)
	assert_true(gm.fighters[1].puppet.is_local)
	assert_eq(gm.feedback.local_player, gm.fighters[1])
	gm.net.on_event("round_start", [1, [0, 0]])
	assert_eq(gm.phase, GameMode.Phase.INTRO)
	assert_eq(gm.round_number, 1)
	# The intro timer must NOT start the fight on the client by itself.
	await wait_seconds(gm.tuning.bow_time + 0.3)
	assert_eq(gm.phase, GameMode.Phase.INTRO)
	gm.net.on_event("fight", [])
	assert_eq(gm.phase, GameMode.Phase.FIGHTING)
	watch_signals(gm.fighters[1])
	gm.net.on_event("hit", [1, 0, 10.0])
	assert_signal_emitted(gm.fighters[1], "took_hit", "hit replayed for sparks / sound")
	gm.net.on_event("round_end", [0, [1, 0]])
	assert_eq(gm.phase, GameMode.Phase.ROUND_END)
	assert_eq(GameState.round_wins, [1, 0] as Array[int])
	gm.net.on_event("match_end", [0, [2, 0]])
	assert_eq(gm.phase, GameMode.Phase.MATCH_END)
	gm.net.on_event("round_start", [1, [0, 0]])   # host accepted a rematch
	assert_eq(gm.phase, GameMode.Phase.INTRO)
	assert_eq(GameState.round_wins, [0, 0] as Array[int])


func test_client_ignores_bad_messages() -> void:
	var gm: GameMode = _lan_match(GameMode.NetRole.CLIENT)
	await wait_physics_frames(2)
	gm.net.on_snapshot(0.0, [1, 2])
	gm.net.on_snapshot(0.0, [[1], [2]])
	gm.net.on_event("parry", [7, Vector3.ZERO])     # index clamped, no crash
	gm.net.on_event("finisher", [0, 0, 99])         # bad finisher ignored
	assert_false(gm.finisher_director.is_active())
	assert_eq(gm.net.snapshots_received, 0)


func test_role_for_mode() -> void:
	assert_eq(GameMode.role_for_mode(GameState.Mode.LAN_HOST, true), GameMode.NetRole.HOST)
	assert_eq(GameMode.role_for_mode(GameState.Mode.LAN_CLIENT, true), GameMode.NetRole.CLIENT)
	assert_eq(GameMode.role_for_mode(GameState.Mode.LAN_CLIENT, false), GameMode.NetRole.OFFLINE,
		"no session open = offline (safety)")
	assert_eq(GameMode.role_for_mode(GameState.Mode.OFFLINE_AI, true), GameMode.NetRole.OFFLINE)
