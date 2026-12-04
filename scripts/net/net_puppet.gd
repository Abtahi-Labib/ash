## net_puppet.gd
## LAN CLIENT only (CLAUDE.md section 9). The host is the authority: it runs
## the real fight and sends a snapshot of both fighters every physics tick.
## A NetPuppet makes one Fighter on the client COPY those snapshots instead of
## simulating itself (Fighter._physics_process hands over to physics_tick()).
##
## For this device's own fighter (`is_local`) it also:
##  - sends the stick + "parry held" to the host every tick, and every button
##    press the moment it happens (with a timestamp, for parry fairness)
##  - predicts movement, the start of an attack and the parry pose right away,
##    so the controls feel instant. The host's snapshots then correct it
##    ("cosmetic prediction": the client never decides hits or damage).
class_name NetPuppet
extends RefCounted

## Jump straight to the host's position when further away than this (metres).
const SNAP_DISTANCE: float = 1.5
## How fast our predicted position is pulled toward the host's (per second).
const LOCAL_CORRECTION: float = 6.0
## How fast the opponent glides to the host's position / facing (per second).
const REMOTE_SMOOTHING: float = 25.0
## Never extrapolate a snapshot further than this into the future (seconds).
const MAX_EXTRAPOLATION: float = 0.12
## States in which a prediction is cancelled at once (the host says we got
## hit, staggered, dodged ...).
const INTERRUPT_STATES: Array[CombatTypes.State] = [
	CombatTypes.State.HIT_STUN, CombatTypes.State.POSTURE_BROKEN, CombatTypes.State.DEAD,
	CombatTypes.State.DODGING, CombatTypes.State.FINISHER_ATTACKER,
	CombatTypes.State.FINISHER_VICTIM,
]

var fighter: Fighter
## True for this device's own fighter (send input + predict).
var is_local: bool = false
## Where input goes: SessionManager in the game, a fake in unit tests.
## Needs send_input(Vector2, bool), send_press(String) and a float `rtt`.
var link: Object = null

var _snap: Dictionary = {}
## Seconds since the snapshot was taken on the host (estimate).
var _snap_age: float = 0.0
## Prediction waiting for the host to confirm it (seconds left).
var _hold_left: float = 0.0
var _pred_attack: int = -1
var _pred_parry: bool = false


func _init(f: Fighter, local: bool, link_object: Object) -> void:
	fighter = f
	is_local = local
	link = link_object


## True once at least one snapshot arrived.
func has_snapshot() -> bool:
	return not _snap.is_empty()


## True while a predicted action is still waiting for the host.
func is_predicting() -> bool:
	return _hold_left > 0.0


## A new snapshot of this fighter (see NetTypes.unpack_fighter).
## age = how old it already is, in seconds (about half the ping).
func apply_snapshot(d: Dictionary, age: float) -> void:
	_snap = d
	_snap_age = age
	var v: StaminaPostureComponent = fighter.vitals
	v.health = float(d["health"])
	v.stamina = float(d["stamina"])
	v.posture = float(d["posture"])
	v.exhausted = bool(d["exhausted"])
	fighter.input_locked = bool(d["locked"])
	fighter.pose_override = d["pose"] if bool(d["has_pose"]) else null

	var state: int = int(d["state"])
	var attack: int = int(d["attack"])
	if _hold_left > 0.0:
		var interrupted: bool = state in INTERRUPT_STATES
		var confirmed: bool = (_pred_attack >= 0 and attack == _pred_attack) \
			or (_pred_parry and state in [CombatTypes.State.PARRY_WINDOW,
				CombatTypes.State.BLOCKING, CombatTypes.State.RECOVERY])
		if interrupted or confirmed:
			_end_prediction()
	if _hold_left > 0.0:
		return   # keep showing our prediction until the host catches up
	fighter.set_state(state as CombatTypes.State)
	fighter.combat.puppet_set(attack, float(d["attack_t"]), bool(d["counter"]), age)


## Called by Fighter._physics_process instead of the normal simulation.
## delta = real physics delta, dt = time-scaled (hit-stop / slow-mo).
func physics_tick(delta: float, dt: float, input: FighterInput) -> void:
	_snap_age += delta
	if _hold_left > 0.0:
		_hold_left -= delta
		if _hold_left <= 0.0:
			_end_prediction()   # the host never confirmed: drop it
			if has_snapshot():
				fighter.set_state(int(_snap["state"]) as CombatTypes.State)
	if is_local and link != null:
		_send_and_predict(input)
	fighter.combat.puppet_tick(dt)
	_move(delta, dt, input)
	fighter.tick_pose(dt)


# ------------------------------------------------------------------ local player

func _send_and_predict(input: FighterInput) -> void:
	link.send_input(Vector2(input.move_dir.x, input.move_dir.z), input.parry_held)
	if input.heavy_pressed:
		link.send_press("heavy")
		_predict_attack(true)
	elif input.light_pressed:
		link.send_press("light")
		_predict_attack(false)
	if input.parry_pressed:
		link.send_press("parry")
		_predict_parry()
	if input.dodge_pressed:
		link.send_press("dodge")
	if input.lock_on_pressed:
		link.send_press("lock_on")
	if input.finisher_pressed:
		link.send_press("finisher")


func _predict_attack(heavy: bool) -> void:
	if not fighter.vitals.can_use_stamina():
		return
	var action: CombatTypes.Action = CombatTypes.Action.HEAVY if heavy else CombatTypes.Action.LIGHT
	if not fighter.combat.is_busy() and not CombatTypes.can_do(fighter.state, action):
		return
	if fighter.combat.puppet_predict(heavy):
		_pred_attack = fighter.combat.current_attack_index()
		_pred_parry = false
		_hold_left = hold_time()


func _predict_parry() -> void:
	if fighter.combat.is_busy() or not CombatTypes.can_do(fighter.state, CombatTypes.Action.PARRY):
		return
	fighter.set_state(CombatTypes.State.PARRY_WINDOW)
	_pred_parry = true
	_pred_attack = -1
	_hold_left = hold_time()


## How long a prediction waits for the host: one round trip plus a margin.
func hold_time() -> float:
	var rtt: float = float(link.get("rtt")) if link != null else 0.0
	return clampf(rtt + 0.1, 0.12, 0.4)


func _end_prediction() -> void:
	_hold_left = 0.0
	_pred_attack = -1
	_pred_parry = false


# ------------------------------------------------------------------ movement

func _move(delta: float, dt: float, input: FighterInput) -> void:
	if _snap.is_empty():
		return
	var server_pos: Vector3 = _snap["pos"]
	var vel: Vector3 = _snap["vel"]
	server_pos += vel * fighter.local_time_scale * minf(_snap_age, MAX_EXTRAPOLATION)
	var free: bool = CombatTypes.can_move(fighter.state) and not fighter.combat.is_busy()
	if is_local and free:
		# Our own fighter: move from our stick now, drift toward the host.
		fighter.predict_free_motion(input, dt)
		var err: Vector3 = server_pos - fighter.global_position
		if err.length() > SNAP_DISTANCE:
			fighter.global_position = server_pos
		else:
			fighter.global_position += err * clampf(LOCAL_CORRECTION * delta, 0.0, 1.0)
		return
	# Opponent (or us while attacking / stunned / dodging): follow the host.
	var k: float = clampf(REMOTE_SMOOTHING * delta, 0.0, 1.0)
	if fighter.global_position.distance_to(server_pos) > SNAP_DISTANCE:
		fighter.global_position = server_pos
	else:
		fighter.global_position = fighter.global_position.lerp(server_pos, k)
	fighter.rotation.y = lerp_angle(fighter.rotation.y, float(_snap["rot_y"]), k)
	fighter.set_move_velocity(vel)
