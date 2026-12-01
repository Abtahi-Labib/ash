## build_audio_catalog.gd
## Builds data/audio/audio_catalog.tres from the placeholder WAVs in
## assets/audio/placeholders/. Each category gets an AudioStreamRandomizer
## (random pitch / volume, several variations for the parry clang).
##
## Run AFTER generating the WAVs and importing them:
##   python tools/generate_placeholder_audio.py
##   godot --headless --path . --import
##   godot --headless --path . -s tools/build_audio_catalog.gd
## Refuses to overwrite an existing catalog unless you add:  -- --force
## (so your real sounds assigned in the Inspector are never lost by accident).
extends SceneTree

const OUT: String = "res://data/audio/audio_catalog.tres"
const DIR: String = "res://assets/audio/placeholders/"


func _init() -> void:
	if ResourceLoader.exists(OUT) and not "--force" in OS.get_cmdline_user_args():
		print("build_audio_catalog: ", OUT, " already exists. Use -- --force to overwrite.")
		quit(0)
		return
	var catalog := AudioCatalog.new()
	# category, files, volume_db, pitch randomness, volume randomness (dB)
	_add(catalog, AudioCue.Sfx.PARRY_PERFECT,
		["parry_clang_1.wav", "parry_clang_2.wav", "parry_clang_3.wav"], 2.0, 1.04, 1.0)
	_add(catalog, AudioCue.Sfx.BLOCK, ["block_clang.wav"], -2.0, 1.08, 1.5)
	_add(catalog, AudioCue.Sfx.HIT_FLESH, ["hit_flesh.wav"], -1.0, 1.1, 1.5)
	_add(catalog, AudioCue.Sfx.SWING_LIGHT, ["swing_light.wav"], -8.0, 1.12, 2.0)
	_add(catalog, AudioCue.Sfx.SWING_HEAVY, ["swing_heavy.wav"], -5.0, 1.06, 1.5)
	_add(catalog, AudioCue.Sfx.DODGE, ["dodge_whoosh.wav"], -9.0, 1.1, 2.0)
	_add(catalog, AudioCue.Sfx.POSTURE_BREAK, ["posture_break.wav"], 1.0, 1.02, 0.5)
	_add(catalog, AudioCue.Sfx.FINISHER, ["finisher_slash.wav"], 2.0, 1.0, 0.0)
	_add(catalog, AudioCue.Sfx.ROUND_START, ["round_start_taiko.wav"], 0.0, 1.0, 0.0, false)
	var err: Error = ResourceSaver.save(catalog, OUT)
	print("build_audio_catalog: saved ", OUT, " -> ", error_string(err), " (", catalog.cues.size(), " cues)")
	quit(0 if err == OK else 1)


func _add(catalog: AudioCatalog, category: AudioCue.Sfx, files: Array, volume_db: float,
		pitch_random: float, volume_random_db: float, positional: bool = true) -> void:
	var rnd := AudioStreamRandomizer.new()
	rnd.random_pitch = pitch_random
	rnd.random_volume_offset_db = volume_random_db
	rnd.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS if files.size() > 1 \
		else AudioStreamRandomizer.PLAYBACK_RANDOM
	for f: String in files:
		var stream: AudioStream = load(DIR + f)
		if stream == null:
			push_error("build_audio_catalog: missing " + DIR + f + " (did you run --import?)")
			continue
		rnd.add_stream(-1, stream)
	var cue := AudioCue.new()
	cue.category = category
	cue.stream = rnd
	cue.volume_db = volume_db
	cue.positional = positional
	catalog.cues.append(cue)
