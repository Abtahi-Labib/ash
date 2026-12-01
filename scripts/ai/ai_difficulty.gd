## ai_difficulty.gd
## How good the AI opponent is (CLAUDE.md section 8). One file per level:
## data/ai/ai_difficulty_easy.tres, _normal.tres, _hard.tres.
## The AI never reads your buttons: it sees your combat state `reaction_time`
## seconds late, like a human would, and rolls these chances to decide.
class_name AIDifficulty
extends Resource

@export var display_name: String = "Normal"

@export_group("Reading the opponent")
## How late the AI sees what you do. Lower = reacts faster.
## (A light attack's wind-up is 0.22 s, so above that the AI can't react to it.)
@export_range(0.05, 1.0, 0.01, "suffix:s") var reaction_time: float = 0.30

@export_group("Defence")
## Chance to perfectly parry an attack it saw in time (never more than ~0.4).
@export_range(0.0, 1.0, 0.01) var perfect_parry_chance: float = 0.20
## After any parry attempt, no new parry attempt for this long (can't parry everything).
@export_range(0.0, 5.0, 0.05, "suffix:s") var parry_cooldown: float = 1.1
## Chance to block (hold) an attack it doesn't parry.
@export_range(0.0, 1.0, 0.01) var block_chance: float = 0.40
## Chance to dodge a heavy or unparryable attack.
@export_range(0.0, 1.0, 0.01) var dodge_vs_heavy_chance: float = 0.45
## Chance to press parry too early on an attack (a human mistake → EARLY, gets hit).
@export_range(0.0, 1.0, 0.01) var mistake_chance: float = 0.15

@export_group("Offence")
## 0 = patient, 1 = relentless. Shortens waits and favours attacking.
@export_range(0.0, 1.0, 0.01) var aggression: float = 0.5
## Shortest / longest string of attacks (light chain is 3 hits; a 4th starts a new chain).
@export_range(1, 4) var chain_min: int = 2
@export_range(1, 4) var chain_max: int = 3
## Ends chains with a heavy (L-H, or the unparryable L-L-H) and other tricks.
@export var mixups: bool = false
## Chance that an attack is a single heavy instead of a chain.
@export_range(0.0, 1.0, 0.01) var heavy_chance: float = 0.2
## Chance to punish your whiffed attack or follow a perfect parry with a counter.
@export_range(0.0, 1.0, 0.01) var punish_chance: float = 0.6
## Chance to use the finisher when your posture is broken.
@export_range(0.0, 1.0, 0.01) var finisher_chance: float = 0.85

@export_group("Movement and rhythm")
## Distance the AI likes to circle at.
@export_range(1.5, 5.0, 0.05, "suffix:m") var preferred_distance: float = 2.6
## Wait between its own decisions (random between min and max), before aggression.
@export_range(0.1, 5.0, 0.05, "suffix:s") var think_min: float = 1.0
@export_range(0.1, 6.0, 0.05, "suffix:s") var think_max: float = 2.2
