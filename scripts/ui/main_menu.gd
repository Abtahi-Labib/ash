## main_menu.gd
## The main menu (CLAUDE.md section 7.4): Play vs AI (Easy / Normal / Hard),
## Training, Local Multiplayer (Host / Join, see Lobby), Customize, Skills,
## Settings, Quit. Background: the sakura arena with a slowly drifting camera
## and falling petals.
class_name MainMenu
extends Node3D

## Camera drift: slow orbit around the ring.
const ORBIT_CENTER := Vector3(0, 1.2, -3.0)
const ORBIT_RADIUS: float = 17.0
const ORBIT_HEIGHT: float = 6.5
const ORBIT_SPEED: float = 0.035   # radians per second

var _angle: float = 0.65
var _camera: Camera3D

@onready var _main: Control = $UI/Left/Main
@onready var _play_box: Control = $UI/Left/PlayBox
@onready var _lan_box: Control = $UI/Left/LanBox
@onready var _settings: SettingsMenu = $SettingsMenu
@onready var _lobby: Lobby = $Lobby
@onready var _skills: SkillsMenu = $SkillsMenu
@onready var _lan_note: Label = $UI/Left/LanBox/Note


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	AudioDirector.play_music(AudioCue.Sfx.MUSIC_MENU)
	AudioDirector.set_ambience(true)
	_camera = $Arena.get_node("OverviewCamera")
	_camera.make_current()
	$Arena.set_banner_crest(SaveManager.get_player_profile())

	$UI/Left/Main/Play.pressed.connect(_show.bind(_play_box))
	$UI/Left/Main/Training.pressed.connect(_on_training)
	$UI/Left/Main/Lan.pressed.connect(_show.bind(_lan_box))
	$UI/Left/Main/Customize.pressed.connect(_on_customize)
	$UI/Left/Main/Skills.pressed.connect(_on_skills)
	$UI/Left/Main/Settings.pressed.connect(_on_settings)
	$UI/Left/Main/Quit.pressed.connect(func() -> void: get_tree().quit())
	$UI/Left/PlayBox/Easy.pressed.connect(_on_duel.bind(0))
	$UI/Left/PlayBox/Normal.pressed.connect(_on_duel.bind(1))
	$UI/Left/PlayBox/Hard.pressed.connect(_on_duel.bind(2))
	$UI/Left/PlayBox/Back.pressed.connect(_show.bind(_main))
	$UI/Left/LanBox/Host.pressed.connect(_open_lobby.bind(true))
	$UI/Left/LanBox/Join.pressed.connect(_open_lobby.bind(false))
	$UI/Left/LanBox/Back.pressed.connect(_show.bind(_main))
	_lobby.closed.connect(_on_lobby_closed)
	_skills.closed.connect(func() -> void:
		_main.visible = true
		$UI/Left/Main/Skills.grab_focus())
	_settings.closed.connect(func() -> void: $UI/Left/Main/Settings.grab_focus())

	var p: FighterProfile = SaveManager.get_player_profile()
	$UI/Fighter.text = "Your fighter: %s  ·  %s  ·  %s" % [p.display_name,
		String(p.resolved_style_id()).capitalize(), WeaponCatalog.load_weapon(p.weapon).display_name]
	_show(_main)
	# First launch with "Auto" quality: measure this device for a few seconds.
	if Settings.needs_benchmark() and QualityBenchmark.can_measure():
		add_child(QualityBenchmark.new())
	# Coming back from a LAN game: make sure it is closed, and say why we're here.
	SessionManager.leave_game()
	if SessionManager.menu_notice != "":
		_lan_note.text = SessionManager.menu_notice
		_lan_note.modulate = Color(1.0, 0.6, 0.5)
		SessionManager.menu_notice = ""
		_show(_lan_box)


## Esc / phone back: from a sub-menu back to the main buttons. On a phone,
## back on the main buttons closes the game.
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or _settings.visible or _lobby.visible or _skills.visible:
		return
	if not _main.visible:
		_show(_main)
		get_viewport().set_input_as_handled()
	elif OS.has_feature("mobile"):
		get_tree().quit()


func _process(delta: float) -> void:
	_angle += ORBIT_SPEED * delta
	_camera.global_position = ORBIT_CENTER + Vector3(cos(_angle) * ORBIT_RADIUS, ORBIT_HEIGHT,
		sin(_angle) * ORBIT_RADIUS)
	_camera.look_at(ORBIT_CENTER, Vector3.UP)


## Shows one button group (main / play / LAN) and focuses its first button.
func _show(box: Control) -> void:
	for b: Control in [_main, _play_box, _lan_box]:
		b.visible = b == box
	for c: Node in box.get_children():
		if c is Button and not (c as Button).disabled:
			(c as Button).grab_focus()
			break


func _on_duel(level: int) -> void:
	GameState.ai_difficulty = level
	GameState.set_mode(GameState.Mode.OFFLINE_AI)
	Screens.goto(get_tree(), &"goto_duel")


func _on_training() -> void:
	GameState.set_mode(GameState.Mode.TRAINING)
	Screens.goto(get_tree(), &"goto_training")


func _open_lobby(host: bool) -> void:
	_lan_box.visible = false
	if host:
		_lobby.open_host()
	else:
		_lobby.open_join()


func _on_lobby_closed() -> void:
	_show(_lan_box)


func _on_customize() -> void:
	Screens.goto(get_tree(), &"goto_customize")


func _on_skills() -> void:
	_main.visible = false
	_skills.open()


func _on_settings() -> void:
	_settings.open()
