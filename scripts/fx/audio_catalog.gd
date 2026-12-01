## audio_catalog.gd
## The list of sounds the AudioDirector can play (data/audio/audio_catalog.tres).
## Built by tools/build_audio_catalog.gd from the placeholder WAVs; edit it
## in the Inspector to assign real sounds.
class_name AudioCatalog
extends Resource

@export var cues: Array[AudioCue] = []


## The cue for a category, or null if none is assigned yet.
func find(category: AudioCue.Sfx) -> AudioCue:
	for c: AudioCue in cues:
		if c != null and c.category == category:
			return c
	return null
