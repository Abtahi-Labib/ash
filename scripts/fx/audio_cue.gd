## audio_cue.gd
## One sound category in the audio catalog (data/audio/audio_catalog.tres):
## which stream to play (usually an AudioStreamRandomizer holding several
## variations with random pitch/volume), how loud, and on which bus.
## Swap `stream` for real recordings later; nothing else needs to change.
class_name AudioCue
extends Resource

## Every sound category the game asks for (CLAUDE.md section 10).
enum Sfx {
	PARRY_PERFECT, BLOCK, HIT_FLESH, SWING_LIGHT, SWING_HEAVY, DODGE,
	FOOTSTEP_STONE, PETAL_RUSTLE, FINISHER, UI_CLICK, ROUND_START,
	AMBIENT_WIND, AMBIENT_TEMPLE_BELL, MUSIC_MENU, MUSIC_DUEL, POSTURE_BREAK,
	## The duel's second music layer, faded in when a fighter is below 30% health.
	MUSIC_DUEL_TENSE,
}

@export var category: Sfx = Sfx.PARRY_PERFECT
## The sound. Use an AudioStreamRandomizer for variations.
@export var stream: AudioStream
## Loudness offset in decibels (0 = as recorded, -6 = about half as loud).
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var volume_db: float = 0.0
## Audio bus: "SFX", "UI" or "Music".
@export var bus: StringName = &"SFX"
## Play in 3D at the event position (true) or flat / non-positional (false).
@export var positional: bool = true
