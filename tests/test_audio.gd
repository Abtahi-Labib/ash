## test_audio.gd
## Milestone 12: every sound category has a cue, loops loop, the duel music
## turns tense below 30% health, footsteps follow the stride, every button
## clicks. (Headless runs use the "Dummy" audio driver, so nothing is heard;
## these tests check the wiring and the maths.)
extends GutTest


func test_every_category_has_a_sound() -> void:
	var cat: AudioCatalog = load(AudioDirector.CATALOG_PATH)
	for c: int in AudioCue.Sfx.values():
		var cue: AudioCue = cat.find(c)
		assert_not_null(cue, "cue for " + AudioCue.Sfx.keys()[c])
		if cue != null:
			assert_not_null(cue.stream, "stream for " + AudioCue.Sfx.keys()[c])


func test_music_and_ambience_loop_on_the_right_bus() -> void:
	var cat: AudioCatalog = load(AudioDirector.CATALOG_PATH)
	for c: int in [AudioCue.Sfx.MUSIC_MENU, AudioCue.Sfx.MUSIC_DUEL, AudioCue.Sfx.MUSIC_DUEL_TENSE,
			AudioCue.Sfx.AMBIENT_WIND]:
		var cue: AudioCue = cat.find(c)
		var wav := cue.stream as AudioStreamWAV
		assert_not_null(wav, "plain WAV (no randomizer) so it loops")
		if wav != null:
			assert_eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD, AudioCue.Sfx.keys()[c] + " loops")
		assert_false(cue.positional)
		assert_eq(cue.bus, &"SFX" if c == AudioCue.Sfx.AMBIENT_WIND else &"Music")
	assert_eq(cat.find(AudioCue.Sfx.UI_CLICK).bus, &"UI")
	# The two duel layers must be the same length to stay in sync.
	var calm: AudioStream = cat.find(AudioCue.Sfx.MUSIC_DUEL).stream
	var tense: AudioStream = cat.find(AudioCue.Sfx.MUSIC_DUEL_TENSE).stream
	assert_almost_eq(calm.get_length(), tense.get_length(), 0.01, "duel layers in sync")


func test_tension_rule() -> void:
	assert_eq(AudioDirector.tension_for([1.0, 1.0] as Array[float]), 0.0)
	assert_eq(AudioDirector.tension_for([0.31, 0.9] as Array[float]), 0.0)
	assert_eq(AudioDirector.tension_for([0.9, 0.29] as Array[float]), 1.0, "one fighter below 30%")
	assert_eq(AudioDirector.tension_for([] as Array[float]), 0.0)


func test_music_switches_and_ambience_toggles() -> void:
	var before: int = AudioDirector.current_music()
	AudioDirector.play_music(AudioCue.Sfx.MUSIC_MENU)
	assert_eq(AudioDirector.current_music(), AudioCue.Sfx.MUSIC_MENU)
	AudioDirector.play_music(AudioCue.Sfx.MUSIC_DUEL)
	assert_eq(AudioDirector.current_music(), AudioCue.Sfx.MUSIC_DUEL)
	AudioDirector.set_ambience(true)
	assert_true(AudioDirector.is_ambience_on())
	AudioDirector.set_ambience(false)
	assert_false(AudioDirector.is_ambience_on())
	AudioDirector.stop_music()
	assert_eq(AudioDirector.current_music(), -1)
	if before >= 0:
		AudioDirector.play_music(before as AudioCue.Sfx)


func test_footstep_stride() -> void:
	assert_almost_eq(PlaceholderBody.step_length(1.0), 0.67, 0.001, "walking: short steps")
	assert_gt(PlaceholderBody.step_length(5.5), PlaceholderBody.step_length(1.0), "running: longer strides")
	assert_lte(PlaceholderBody.step_length(20.0), 1.3)


func test_every_button_clicks() -> void:
	var b := Button.new()
	add_child_autofree(b)
	assert_true(b.pressed.is_connected(AudioDirector._on_button_pressed), "buttons get the UI click")


func test_duel_starts_duel_music() -> void:
	var gm: GameMode = load("res://scenes/duel.tscn").instantiate()
	add_child_autofree(gm)
	await wait_frames(2)
	assert_eq(AudioDirector.current_music(), AudioCue.Sfx.MUSIC_DUEL)
	assert_true(AudioDirector.is_ambience_on())
	AudioDirector.set_ambience(false)
	AudioDirector.stop_music()
