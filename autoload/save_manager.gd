## SaveManager (autoload)
## Saves and loads the player's FighterProfile (look, fighting style and
## weapon) to user://profile.tres — slot name "AshProfile" — and their
## skill-tree progress (points, learned skills) to user://progress.tres.
## Everything else (settings) is saved by the Settings autoload.
extends Node

const SLOT_NAME: String = "AshProfile"

## Where the profile lives. Tests point this somewhere else.
var profile_path: String = "user://profile.tres"

var _profile: FighterProfile = null
## Where the skill progress lives. Tests point this somewhere else.
var progress_path: String = "user://progress.tres"
var _progress: PlayerProgress = null


## Returns true if a saved profile exists on this device.
func has_profile() -> bool:
	return FileAccess.file_exists(profile_path)


## The player's profile (loaded once, then kept in memory). Default look if
## nothing is saved yet or the file is unreadable.
func get_player_profile() -> FighterProfile:
	if _profile == null:
		var loaded: Resource = load_profile()
		_profile = loaded as FighterProfile if loaded is FighterProfile else FighterProfile.default_p1()
	return _profile


## Saves the player's profile (and keeps it as the current one).
func save_player_profile(p: FighterProfile) -> Error:
	_profile = p
	return save_profile(p)


## Saves any Resource as the profile. Returns a Godot Error code (OK = 0).
func save_profile(profile: Resource) -> Error:
	return ResourceSaver.save(profile, profile_path)


## Loads the profile file, or returns null if there is none yet.
func load_profile() -> Resource:
	if not has_profile():
		return null
	return ResourceLoader.load(profile_path, "", ResourceLoader.CACHE_MODE_IGNORE)


## Forget the in-memory copies (the next get_...() reads the files again).
func reload() -> void:
	_profile = null
	_progress = null


## Skill points and learned skills (empty progress if nothing saved yet).
func get_progress() -> PlayerProgress:
	if _progress == null:
		var loaded: Resource = null
		if FileAccess.file_exists(progress_path):
			loaded = ResourceLoader.load(progress_path, "", ResourceLoader.CACHE_MODE_IGNORE)
		_progress = loaded as PlayerProgress if loaded is PlayerProgress else PlayerProgress.new()
	return _progress


func save_progress() -> Error:
	return ResourceSaver.save(get_progress(), progress_path)
