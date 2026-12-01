## SaveManager (autoload)
## Saves and loads the player's profile (cosmetic loadout, chosen weapon and
## style) to user://profile.tres, slot name "AshProfile".
## Milestone 1: works with any Resource. The real profile Resource is
## created in Milestone 9.
extends Node

const PROFILE_PATH: String = "user://profile.tres"
const SLOT_NAME: String = "AshProfile"


## Returns true if a saved profile exists on this device.
func has_profile() -> bool:
	return FileAccess.file_exists(PROFILE_PATH)


## Saves any Resource as the profile. Returns a Godot Error code (OK = 0).
func save_profile(profile: Resource) -> Error:
	return ResourceSaver.save(profile, PROFILE_PATH)


## Loads the profile, or returns null if there is none yet.
func load_profile() -> Resource:
	if not has_profile():
		return null
	return ResourceLoader.load(PROFILE_PATH, "", ResourceLoader.CACHE_MODE_IGNORE)
