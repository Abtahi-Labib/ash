## game_mode.gd
## Runs a duel match (CLAUDE.md section 4.10): best of 3 rounds.
##   INTRO      - fighters at their spawns, bow (2 s), input locked, camera pulls in
##   FIGHTING   - "FIGHT!", input unlocked
##   ROUND_END  - someone died: slow-mo, score +1, short pause
##   MATCH_END  - one fighter has 2 round wins: victory screen (Rematch / Menu)
## Builds the whole duel: arena, both fighters, camera, combat feedback,
## finisher director and HUD. Who controls player 2 depends on GameState.mode.
class_name GameMode
extends Node3D

enum Phase { INTRO, FIGHTING, ROUND_END, MATCH_END }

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


func _ready() -> void:
	var arena: Node3D = arena_scene.instantiate()
	add_child(arena)
	_spawns = [arena.get_node("SpawnP1") as Node3D, arena.get_node("SpawnP2") as Node3D]

	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var p2: FighterProfile = p2_profile_override if p2_profile_override != null 		else CustomizationComponent.random_opponent(rng)
	if GameState.ai_weapon != &"":
		p2.weapon = GameState.ai_weapon
	fighters.append(_spawn_fighter(0, SaveManager.get_player_profile()))
	fighters.append(_spawn_fighter(1, p2))
	# The arena's clan banners show the player's crest.
	if arena.has_method(&"set_banner_crest"):
		arena.set_banner_crest(SaveManager.get_player_profile())

	camera = CAMERA_SCENE.instantiate()
	add_child(camera)

	_setup_controllers()

	feedback = CombatFeedback.new()
	feedback.name = "CombatFeedback"
	feedback.camera = camera
	feedback.local_player = fighters[0]
	feedback.fx_parent = self
	add_child(feedback)

	finisher_director = FinisherDirector.new()
	finisher_director.name = "FinisherDirector"
	finisher_director.camera = camera
	finisher_director.fx_parent = self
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
		victory_screen.rematch_pressed.connect(rematch)
		victory_screen.menu_pressed.connect(_on_menu_pressed)
		victory_screen.hide_screen()
		var pause: PauseMenu = PAUSE_SCENE.instantiate()
		add_child(pause)
		pause.blocked = func() -> bool: return phase == Phase.MATCH_END

	start_match()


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
func _setup_controllers() -> void:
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
	camera.snap_behind(fighters[0])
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
	_set_phase(Phase.FIGHTING)


func _process(delta: float) -> void:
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
	if phase != Phase.FIGHTING:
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
		_set_phase(Phase.MATCH_END)
		for f: Fighter in fighters:
			f.input_locked = true
		if fighters[w].is_alive():
			fighters[w].pose_override = Vector3(150, 0, 15)   # sword raised: victory
			fighters[w].pose_override_sharpness = 6.0
		if victory_screen != null:
			victory_screen.show_result(w, GameState.round_wins)
		match_ended.emit(w)
	else:
		_start_round()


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


func _on_menu_pressed() -> void:
	Screens.goto(get_tree(), &"goto_menu")
