## game_mode.gd
## Runs a duel match (CLAUDE.md section 4.10): best of 3 rounds.
##   INTRO      - fighters at their spawns, bow (2 s), input locked, camera pulls in
##   FIGHTING   - "FIGHT!", input unlocked
##   ROUND_END  - someone died: slow-mo, score +1, short pause
##   MATCH_END  - one fighter has 2 round wins: victory screen (Rematch / Menu)
## Builds the whole duel: arena, both fighters, camera, combat feedback,
## finisher director and HUD. Who controls player 2 depends on GameState.mode.
## LAN (Milestone 10): the host runs this exactly like offline, with player 2
## driven over the network; the client's copy only SHOWS the host's fight
## (NetDuel, scripts/net/net_duel.gd) and its round flow follows the host.
class_name GameMode
extends Node3D

enum Phase { INTRO, FIGHTING, ROUND_END, MATCH_END }
## OFFLINE = vs AI / tests. HOST / CLIENT = LAN game (host is player 1).
enum NetRole { OFFLINE, HOST, CLIENT }

signal phase_changed(phase: Phase)
signal round_started(round_number: int)
## winner_index: 0 / 1, or -1 for a draw (both died at once: replay the round).
signal round_ended(winner_index: int)
signal match_ended(winner_index: int)

const FIGHTER_SCENE: PackedScene = preload("res://scenes/fighters/fighter.tscn")
const CAMERA_SCENE: PackedScene = preload("res://scenes/fighters/fighter_camera.tscn")
const HUD_SCENE: PackedScene = preload("res://scenes/ui/hud.tscn")
const VICTORY_SCENE: PackedScene = preload("res://scenes/ui/victory_screen.tscn")
const PAUSE_SCENE: PackedScene = preload("res://scenes/ui/pause_menu.tscn")

## The arena to fight in. Must have SpawnP1 / SpawnP2 markers.
@export var arena_scene: PackedScene = preload("res://scenes/arena/arena_sakura.tscn")
@export var tuning: CombatTuning = preload("res://data/combat/combat_tuning.tres")
## Build the HUD / victory screen (off in unit tests).
@export var build_ui: bool = true

var fighters: Array[Fighter] = []
var camera: FighterCamera
var feedback: CombatFeedback
var finisher_director: FinisherDirector
var hud: Hud = null
var victory_screen: VictoryScreen = null
var phase: Phase = Phase.INTRO
var round_number: int = 0
var _timer: float = 0.0
var _spawns: Array[Node3D] = []
## Optional: set before adding to the tree to choose player 2's controller.
var p2_controller_override: FighterController = null
## Optional: set before adding to the tree to choose player 1's controller.
var p1_controller_override: FighterController = null
## Optional: player 2's look / weapon (LAN opponent, tests). null = random AI look.
var p2_profile_override: FighterProfile = null
## LAN role. Taken from GameState.mode in _ready unless set before (tests).
var net_role: NetRole = NetRole.OFFLINE
var _net_role_set: bool = false
## Which fighter this device controls (0 offline / host, 1 on a LAN client).
var local_index: int = 0
## The NetDuel node in LAN games (typed loosely: NetDuel names GameMode).
var net: Node = null


## Set the LAN role before adding to the tree (tests); otherwise it comes
## from GameState.mode.
func set_net_role(role: NetRole) -> void:
	net_role = role
	_net_role_set = true


func _ready() -> void:
	if not _net_role_set:
		net_role = role_for_mode(GameState.mode, SessionManager.is_active())
	local_index = 1 if net_role == NetRole.CLIENT else 0
	AudioDirector.play_music(AudioCue.Sfx.MUSIC_DUEL)
	AudioDirector.set_ambience(true)

	var arena: Node3D = arena_scene.instantiate()
	add_child(arena)
	_spawns = [arena.get_node("SpawnP1") as Node3D, arena.get_node("SpawnP2") as Node3D]

	var p1: FighterProfile = SaveManager.get_player_profile()
	var p2: FighterProfile = p2_profile_override
	if net_role != NetRole.OFFLINE:
		# LAN: the host is player 1, the client player 2 (profiles were swapped on join).
		if SessionManager.host_profile != null:
			p1 = SessionManager.host_profile
		if p2 == null:
			p2 = SessionManager.client_profile
	if p2 == null:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		p2 = CustomizationComponent.random_opponent(rng)
		if GameState.ai_weapon != &"":
			p2.weapon = GameState.ai_weapon
	fighters.append(_spawn_fighter(0, p1))
	fighters.append(_spawn_fighter(1, p2))
	if net_role != NetRole.OFFLINE:
		net = load("res://scripts/net/net_duel.gd").new()
		net.setup(self, net_role == NetRole.HOST, SessionManager)
		add_child(net)   # after the fighters: its snapshot sees this tick's result
		net.attach_fighters()
	# The arena's clan banners show the player's crest.
	if arena.has_method(&"set_banner_crest"):
		arena.set_banner_crest(SaveManager.get_player_profile())

	camera = CAMERA_SCENE.instantiate()
	add_child(camera)

	_setup_controllers()

	feedback = CombatFeedback.new()
	feedback.name = "CombatFeedback"
	feedback.camera = camera
	feedback.local_player = fighters[local_index]
	feedback.fx_parent = self
	add_child(feedback)

	finisher_director = FinisherDirector.new()
	finisher_director.name = "FinisherDirector"
	finisher_director.camera = camera
	finisher_director.fx_parent = self
	# LAN client: the host stages the finisher; we only show camera + effects.
	finisher_director.cosmetic_only = net_role == NetRole.CLIENT
	add_child(finisher_director)

	for i: int in fighters.size():
		var f: Fighter = fighters[i]
		feedback.watch(f)
		finisher_director.watch(f)
		f.died.connect(_on_fighter_died.bind(i))

	if build_ui:
		add_child(DebugOverlay.new())
		hud = HUD_SCENE.instantiate()
		add_child(hud)
		hud.bind(self)
		victory_screen = VICTORY_SCENE.instantiate()
		add_child(victory_screen)
		victory_screen.rematch_pressed.connect(_on_rematch_pressed)
		victory_screen.menu_pressed.connect(_on_menu_pressed)
		victory_screen.hide_screen()
		var pause: PauseMenu = PAUSE_SCENE.instantiate()
		# LAN: the other player keeps playing, so never freeze the game.
		pause.can_pause_tree = net_role == NetRole.OFFLINE
		add_child(pause)
		pause.blocked = func() -> bool: return phase == Phase.MATCH_END
		# Phones: on-screen stick and buttons (hidden on the victory screen).
		var touch: TouchControls = TouchControls.attach(self, fighters[local_index], camera, pause)
		if touch != null:
			touch.hidden_when = func() -> bool: return pause.visible or phase == Phase.MATCH_END

	_assign_skills()
	if net != null:
		net.bind()
	if net_role == NetRole.OFFLINE:
		start_match()
	else:
		# LAN: the host starts once the client has loaded (NetDuel); the
		# client waits for the host's "round start" message.
		for f: Fighter in fighters:
			f.input_locked = true
		camera.snap_behind(fighters[local_index])


## Skill tree (data/skills/skill_tree.tres): LAN = every technique for both
## players and no boosts (fair PvP); vs AI = the player's learned skills with
## boosts, the AI gets techniques by difficulty (never boosts).
func _assign_skills() -> void:
	var tree: SkillTree = SkillTree.load_default()
	if net_role != NetRole.OFFLINE:
		for f: Fighter in fighters:
			f.skills = SkillSet.all_techniques(tree)
		return
	if p1_controller_override == null or p1_controller_override is PlayerController:
		fighters[0].skills = SkillSet.from_progress(tree, SaveManager.get_progress(), true)
	if fighters[1].controller is AIController:
		fighters[1].skills = SkillSet.for_ai(tree, GameState.ai_difficulty)


## LAN role for a GameState mode (only if a LAN session is really open).
static func role_for_mode(m: GameState.Mode, session_active: bool) -> NetRole:
	if not session_active:
		return NetRole.OFFLINE
	if m == GameState.Mode.LAN_HOST:
		return NetRole.HOST
	if m == GameState.Mode.LAN_CLIENT:
		return NetRole.CLIENT
	return NetRole.OFFLINE


func _spawn_fighter(index: int, profile: FighterProfile) -> Fighter:
	var f: Fighter = FIGHTER_SCENE.instantiate()
	f.name = "P%d" % (index + 1)
	f.player_index = index
	f.apply_profile(profile)
	# Place before adding: two bodies added at the same spot get pushed apart.
	f.transform = _spawns[index].global_transform
	add_child(f)
	return f


## Player 1 = this device's player. Player 2 = the AI at GameState.ai_difficulty
## (Easy / Normal / Hard), unless a test or LAN code sets an override.
## LAN host: player 2 = the network. LAN client: we are player 2 and player 1
## has no controller (its puppet copies the host).
func _setup_controllers() -> void:
	if net_role == NetRole.HOST and p2_controller_override == null:
		p2_controller_override = net.remote
	if net_role == NetRole.CLIENT:
		var own := PlayerController.new()
		own.name = "PlayerController"
		own.camera = camera
		add_child(own)
		fighters[1].controller = own
		return
	if p1_controller_override != null:
		add_child(p1_controller_override)
		fighters[0].controller = p1_controller_override
	else:
		var pc := PlayerController.new()
		pc.name = "PlayerController"
		pc.camera = camera
		add_child(pc)
		fighters[0].controller = pc
	if p2_controller_override != null:
		add_child(p2_controller_override)
		fighters[1].controller = p2_controller_override
	else:
		var ai := AIController.new()
		ai.name = "AIController"
		ai.setup(fighters[0], load_difficulty(GameState.ai_difficulty))
		add_child(ai)
		fighters[1].controller = ai


# ------------------------------------------------------------------ flow

func start_match() -> void:
	GameState.reset_match()
	round_number = 0
	if victory_screen != null:
		victory_screen.hide_screen()
	_start_round()


func rematch() -> void:
	start_match()


func _start_round() -> void:
	round_number += 1
	for i: int in fighters.size():
		var f: Fighter = fighters[i]
		f.revive()
		f.pose_override = null
		f.lock_on.release()
		f.global_transform = _spawns[i].global_transform
		f.reset_physics_interpolation()
		f.input_locked = true
		f.body.play_bow(tuning.bow_time * 0.8)
	camera.snap_behind(fighters[local_index])
	camera.play_intro(tuning.bow_time)
	_set_phase(Phase.INTRO)
	_timer = tuning.bow_time
	AudioDirector.play(AudioCue.Sfx.ROUND_START)
	round_started.emit(round_number)


func _begin_fight() -> void:
	for f: Fighter in fighters:
		f.input_locked = false
	# Duels start locked on; players can release with the lock-on button.
	fighters[0].lock_on.toggle()
	if net_role == NetRole.HOST:
		fighters[1].lock_on.toggle()   # the client's player too (the host decides)
	_set_phase(Phase.FIGHTING)


func _process(delta: float) -> void:
	# Music: the tense layer comes in when either fighter is below 30% health.
	var shares: Array[float] = []
	for f: Fighter in fighters:
		shares.append(f.vitals.health / maxf(f.vitals.max_health, 1.0))
	AudioDirector.set_tension(AudioDirector.tension_for(shares))
	if net_role == NetRole.CLIENT:
		return   # the host drives the round flow (net_* functions below)
	match phase:
		Phase.INTRO:
			_timer -= delta
			if _timer <= 0.0:
				_begin_fight()
		Phase.ROUND_END:
			_timer -= delta
			if _timer <= 0.0 and not finisher_director.is_active():
				_after_round()


func _on_fighter_died(index: int) -> void:
	if phase != Phase.FIGHTING or net_role == NetRole.CLIENT:
		return
	# Both down on the same tick = draw; the round is replayed, nobody scores.
	var other: int = 1 - index
	var winner: int = -1 if not fighters[other].is_alive() else other
	if winner >= 0:
		GameState.round_wins[winner] += 1
	_set_phase(Phase.ROUND_END)
	_timer = tuning.round_end_delay
	round_ended.emit(winner)


func _after_round() -> void:
	var w: int = match_winner()
	if w >= 0:
		_end_match(w)
	else:
		_start_round()


func _end_match(w: int) -> void:
	_set_phase(Phase.MATCH_END)
	for f: Fighter in fighters:
		f.input_locked = true
	if fighters[w].is_alive() and net_role != NetRole.CLIENT:
		fighters[w].pose_override = Vector3(150, 0, 15)   # sword raised: victory
		fighters[w].pose_override_sharpness = 6.0
	if fighters[w].is_alive():
		fighters[w].body.play_victory()
	var reward: String = _award_points(w)
	if victory_screen != null:
		# The victory screen speaks from this device's point of view.
		victory_screen.show_result(0 if w == local_index else 1, GameState.round_wins)
		victory_screen.set_reward(reward)
	match_ended.emit(w)


## Beating the AI earns skill points (Easy 1, Normal 2, Hard 3). Returns the
## text for the victory screen ("" when nothing was earned).
func _award_points(winner: int) -> String:
	if net_role != NetRole.OFFLINE or GameState.mode != GameState.Mode.OFFLINE_AI or winner != 0:
		return ""
	if not fighters[1].controller is AIController:
		return ""
	var tree: SkillTree = SkillTree.load_default()
	var progress: PlayerProgress = SaveManager.get_progress()
	var gained: int = progress.add_win(tree, GameState.ai_difficulty)
	SaveManager.save_progress()
	return "+%d skill point%s  (%d to spend in Skills)" % [gained, "" if gained == 1 else "s", progress.points]


# ------------------------------------------------------------------ LAN client round flow
# The host sends these through NetDuel; the client never decides them itself.

func net_round_start(n: int, wins: Array[int]) -> void:
	GameState.round_wins = wins
	if victory_screen != null:
		victory_screen.hide_screen()
	round_number = n - 1
	_start_round()


func net_begin_fight() -> void:
	_set_phase(Phase.FIGHTING)


func net_round_end(winner: int, wins: Array[int]) -> void:
	GameState.round_wins = wins
	_set_phase(Phase.ROUND_END)
	round_ended.emit(winner)


func net_match_end(winner: int, wins: Array[int]) -> void:
	GameState.round_wins = wins
	_end_match(winner)


## data/ai/ai_difficulty_*.tres for 0 = Easy, 1 = Normal, 2 = Hard.
static func load_difficulty(level: int) -> AIDifficulty:
	var names: Array[String] = ["easy", "normal", "hard"]
	return load("res://data/ai/ai_difficulty_%s.tres" % names[clampi(level, 0, 2)])


## Index of the fighter who has won the match, or -1 if nobody yet.
func match_winner() -> int:
	return winner_from_score(GameState.round_wins, tuning.rounds_to_win)


## Pure helper: who has reached `rounds_to_win`? -1 if nobody.
static func winner_from_score(wins: Array[int], rounds_to_win: int) -> int:
	for i: int in wins.size():
		if wins[i] >= rounds_to_win:
			return i
	return -1


func _set_phase(p: Phase) -> void:
	phase = p
	phase_changed.emit(p)


func _on_rematch_pressed() -> void:
	if net_role == NetRole.CLIENT:
		net.request_rematch()   # the host restarts the match for both of us
	else:
		rematch()


func _on_menu_pressed() -> void:
	Screens.goto(get_tree(), &"goto_menu")   # NetDuel closes a LAN game on exit
