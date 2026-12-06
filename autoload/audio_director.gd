## AudioDirector (autoload)
## Central place that plays sound effects by category (AudioCue.Sfx:
## PARRY_PERFECT, BLOCK, HIT_FLESH ...). Which file plays is set in
## data/audio/audio_catalog.tres, so sounds can be swapped without code.
## Uses a small pool of players so many sounds can overlap cheaply.
## Buses: Master, Music, SFX, UI.
## Also runs the background sound (Milestone 12):
##  - music: play_music(MUSIC_MENU / MUSIC_DUEL) cross-fades between tracks.
##    The duel has two layers in sync, calm + tense; set_tension(0..1) fades
##    the tense one in (game_mode: when a fighter is below 30% health).
##  - ambience: set_ambience(true) = a soft wind loop + a distant temple bell
##    every 25-50 s.
##  - every Button in the game clicks (UI_CLICK) when pressed.
extends Node

## Seconds for music to cross-fade / the tense layer to fade in or out.
const MUSIC_FADE: float = 1.5
const TENSION_FADE: float = 2.0
## Below this share of max health the duel music turns tense.
const TENSE_HEALTH: float = 0.3
const BELL_MIN: float = 25.0
const BELL_MAX: float = 50.0
const SILENT_DB: float = -60.0

const CATALOG_PATH: String = "res://data/audio/audio_catalog.tres"
const POOL_3D: int = 12
const POOL_2D: int = 6

var catalog: AudioCatalog = null
var _players_3d: Array[AudioStreamPlayer3D] = []
var _players_2d: Array[AudioStreamPlayer] = []
var _next_3d: int = 0
var _next_2d: int = 0
## Music: two layer players (main + tense) per slot; slot 0/1 swap on a cross-fade.
var _music: Array[AudioStreamPlayer] = []      # [main, tense] of the current track
var _music_old: Array[AudioStreamPlayer] = []  # fading out
var _old_start_db: Array[float] = [SILENT_DB, SILENT_DB]
var _music_category: int = -1
var _music_db: float = 0.0
var _tense_db: float = 0.0
var _fade: float = 1.0          # 0 -> 1 while cross-fading
var _tension: float = 0.0
var _tension_target: float = 0.0
var _wind: AudioStreamPlayer
var _ambience: bool = false
var _bell_left: float = 0.0


## True when there is no real audio output (headless runs, Movie Maker
## recording). Godot's "Dummy" driver never mixes, so sounds would never be
## released and would show up as "resources still in use at exit".
var _silent: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # music keeps playing in the pause menu
	_silent = AudioServer.get_driver_name() == "Dummy"
	get_tree().node_added.connect(_on_node_added)
	for i: int in 4:
		var m := AudioStreamPlayer.new()
		m.bus = &"Music"
		add_child(m)
		(_music if i < 2 else _music_old).append(m)
	_wind = AudioStreamPlayer.new()
	add_child(_wind)
	if ResourceLoader.exists(CATALOG_PATH):
		catalog = load(CATALOG_PATH) as AudioCatalog
	for i: int in POOL_3D:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 6.0          # stays loud across the arena
		p.max_db = 3.0
		add_child(p)
		_players_3d.append(p)
	for i: int in POOL_2D:
		var p2 := AudioStreamPlayer.new()
		add_child(p2)
		_players_2d.append(p2)


## Plays a sound. `position` (Vector3) places 3D sounds in the world; leave
## it null for UI / non-positional sounds. Missing cues are silently skipped.
func play(category: AudioCue.Sfx, position: Variant = null) -> void:
	if catalog == null or _silent:
		return
	var cue: AudioCue = catalog.find(category)
	if cue == null or cue.stream == null:
		return
	if cue.positional and position is Vector3:
		var p: AudioStreamPlayer3D = _players_3d[_next_3d]
		_next_3d = (_next_3d + 1) % POOL_3D
		p.stream = cue.stream
		p.volume_db = cue.volume_db
		p.bus = cue.bus
		p.global_position = position
		p.play()
	else:
		var p2: AudioStreamPlayer = _players_2d[_next_2d]
		_next_2d = (_next_2d + 1) % POOL_2D
		p2.stream = cue.stream
		p2.volume_db = cue.volume_db
		p2.bus = cue.bus
		p2.play()


## Plays a specific stream (e.g. a weapon's own swing sound) at a position.
func play_stream(stream: AudioStream, position: Vector3, volume_db: float = -6.0) -> void:
	if stream == null or _silent:
		return
	var p: AudioStreamPlayer3D = _players_3d[_next_3d]
	_next_3d = (_next_3d + 1) % POOL_3D
	p.stream = stream
	p.volume_db = volume_db
	p.bus = &"SFX"
	p.global_position = position
	p.play()


# ------------------------------------------------------------------ music and ambience

## Starts a music track (MUSIC_MENU or MUSIC_DUEL), cross-fading from the one
## playing. The same track again does nothing (menu -> customise keeps going).
func play_music(category: AudioCue.Sfx) -> void:
	if category == _music_category:
		return
	_music_category = category
	_tension = 0.0
	_tension_target = 0.0
	# The current players become the fading-out ones.
	var tmp: Array[AudioStreamPlayer] = _music_old
	_music_old = _music
	_music = tmp
	for i: int in 2:
		_old_start_db[i] = _music_old[i].volume_db
	_fade = 0.0
	for m: AudioStreamPlayer in _music:
		m.stop()
		m.stream = null
	if catalog == null or _silent:
		return
	var main: AudioCue = catalog.find(category)
	if main != null and main.stream != null:
		_music_db = main.volume_db
		_start(_music[0], main.stream, SILENT_DB)
	if category == AudioCue.Sfx.MUSIC_DUEL:
		var tense: AudioCue = catalog.find(AudioCue.Sfx.MUSIC_DUEL_TENSE)
		if tense != null and tense.stream != null:
			_tense_db = tense.volume_db
			_start(_music[1], tense.stream, SILENT_DB)   # same length + tempo, starts together


func stop_music() -> void:
	play_music(-1 as AudioCue.Sfx)


## 0 = calm, 1 = the tense layer fully in (fades over TENSION_FADE seconds).
func set_tension(t: float) -> void:
	_tension_target = clampf(t, 0.0, 1.0)


## The duel tension for these health shares (current / max): tense as soon
## as anyone is below TENSE_HEALTH (pure, unit tested).
static func tension_for(health_shares: Array[float]) -> float:
	for h: float in health_shares:
		if h < TENSE_HEALTH:
			return 1.0
	return 0.0


## Soft wind loop + an occasional distant temple bell.
func set_ambience(on: bool) -> void:
	if on == _ambience:
		return
	_ambience = on
	_bell_left = randf_range(BELL_MIN * 0.3, BELL_MAX * 0.5)
	_wind.stop()
	if not on or catalog == null or _silent:
		return
	var cue: AudioCue = catalog.find(AudioCue.Sfx.AMBIENT_WIND)
	if cue != null and cue.stream != null:
		_wind.bus = cue.bus
		_start(_wind, cue.stream, cue.volume_db)


func is_ambience_on() -> bool:
	return _ambience


func current_music() -> int:
	return _music_category


func _start(p: AudioStreamPlayer, stream: AudioStream, db: float) -> void:
	p.stream = stream
	p.volume_db = db
	p.play()


func _process(delta: float) -> void:
	if _fade < 1.0:
		_fade = minf(1.0, _fade + delta / MUSIC_FADE)
		for i: int in 2:
			var m: AudioStreamPlayer = _music_old[i]
			m.volume_db = maxf(SILENT_DB, _old_start_db[i] + linear_to_db(maxf(1.0 - _fade, 0.0001)))
			if _fade >= 1.0:
				m.stop()
				m.stream = null
	_tension = move_toward(_tension, _tension_target, delta / TENSION_FADE)
	if _music[0].playing:
		_music[0].volume_db = _music_db + linear_to_db(maxf(_fade, 0.0001))
	if _music[1].playing:
		_music[1].volume_db = _tense_db + linear_to_db(maxf(_fade * _tension, 0.0001))
	if _ambience:
		_bell_left -= delta
		if _bell_left <= 0.0:
			_bell_left = randf_range(BELL_MIN, BELL_MAX)
			play(AudioCue.Sfx.AMBIENT_TEMPLE_BELL)


# ------------------------------------------------------------------ UI clicks

## Every button in the game clicks when pressed (no per-menu code needed).
func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		var b := node as BaseButton
		if not b.pressed.is_connected(_on_button_pressed):
			b.pressed.connect(_on_button_pressed)


func _on_button_pressed() -> void:
	play(AudioCue.Sfx.UI_CLICK)


## On quit: stop every player and drop the streams, so a sound still ringing
## out (the long parry clang) doesn't leave resources "in use at exit".
func _exit_tree() -> void:
	for p: AudioStreamPlayer3D in _players_3d:
		p.stop()
		p.stream = null
	for p2: AudioStreamPlayer in _players_2d + _music + _music_old + [_wind]:
		p2.stop()
		p2.stream = null
	catalog = null


## True if a sound is assigned for this category (used by tests).
func has_cue(category: AudioCue.Sfx) -> bool:
	return catalog != null and catalog.find(category) != null
