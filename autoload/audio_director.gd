## AudioDirector (autoload)
## Central place that plays sound effects and music by category
## (PARRY_PERFECT, BLOCK, HIT_FLESH ...). Sounds come from
## data/audio/audio_catalog.tres (Milestone 12). Buses: Master, Music, SFX, UI.
## Milestone 1: stub with the category list; play() does nothing yet.
extends Node

enum Sfx {
	PARRY_PERFECT, BLOCK, HIT_FLESH, SWING_LIGHT, SWING_HEAVY, DODGE,
	FOOTSTEP_STONE, PETAL_RUSTLE, FINISHER, UI_CLICK, ROUND_START,
	AMBIENT_WIND, AMBIENT_TEMPLE_BELL, MUSIC_MENU, MUSIC_DUEL,
}


## Plays a sound. position is used for 3D sounds (ignored when null).
## Stub: real playback is added in Milestone 12.
func play(_category: Sfx, _position: Variant = null) -> void:
	pass
