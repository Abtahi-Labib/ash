## AudioDirector (autoload)
## Central place that plays sound effects by category (AudioCue.Sfx:
## PARRY_PERFECT, BLOCK, HIT_FLESH ...). Which file plays is set in
## data/audio/audio_catalog.tres, so sounds can be swapped without code.
## Uses a small pool of players so many sounds can overlap cheaply.
## Buses: Master, Music, SFX, UI. Music layers come in Milestone 12.
extends Node

const CATALOG_PATH: String = "res://data/audio/audio_catalog.tres"
const POOL_3D: int = 12
const POOL_2D: int = 6

var catalog: AudioCatalog = null
var _players_3d: Array[AudioStreamPlayer3D] = []
var _players_2d: Array[AudioStreamPlayer] = []
var _next_3d: int = 0
var _next_2d: int = 0


## True when there is no real audio output (headless runs, Movie Maker
## recording). Godot's "Dummy" driver never mixes, so sounds would never be
## released and would show up as "resources still in use at exit".
var _silent: bool = false


func _ready() -> void:
	_silent = AudioServer.get_driver_name() == "Dummy"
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


## On quit: stop every player and drop the streams, so a sound still ringing
## out (the long parry clang) doesn't leave resources "in use at exit".
func _exit_tree() -> void:
	for p: AudioStreamPlayer3D in _players_3d:
		p.stop()
		p.stream = null
	for p2: AudioStreamPlayer in _players_2d:
		p2.stop()
		p2.stream = null
	catalog = null


## True if a sound is assigned for this category (used by tests).
func has_cue(category: AudioCue.Sfx) -> bool:
	return catalog != null and catalog.find(category) != null
