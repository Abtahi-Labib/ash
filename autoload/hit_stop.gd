## HitStop (autoload)
## Per-fighter time scale helper. NEVER touches Engine.time_scale (that would
## freeze UI and networking). Each fighter multiplies its own delta and its
## AnimationPlayer.speed_scale by get_scale(self). Used for parry hit-stop
## and slow-motion.
## Milestone 1: the bookkeeping works; fighters start using it in Milestone 4.
extends Node

## fighter instance id -> Array of active effects {"scale": float, "time_left": float}
var _effects: Dictionary = {}


## Freezes/slows the given fighters. scale 0.0 = full freeze, 0.35 = slow-mo.
## duration is in real (unscaled) seconds.
func apply(fighters: Array[Node], scale: float, duration: float) -> void:
	for f: Node in fighters:
		var id: int = f.get_instance_id()
		if not _effects.has(id):
			_effects[id] = []
		(_effects[id] as Array).append({"scale": scale, "time_left": duration})


## The current local time scale for a fighter (1.0 when no effect is active).
## If several effects overlap, the slowest one wins.
func get_scale(fighter: Node) -> float:
	var id: int = fighter.get_instance_id()
	if not _effects.has(id):
		return 1.0
	var result: float = 1.0
	for e: Dictionary in _effects[id]:
		result = minf(result, e["scale"])
	return result


## Counts effects down by real time. Called every frame; public so tests
## can advance time without waiting.
func tick(real_delta: float) -> void:
	for id: int in _effects.keys():
		var list: Array = _effects[id]
		for i: int in range(list.size() - 1, -1, -1):
			list[i]["time_left"] -= real_delta
			if list[i]["time_left"] <= 0.0:
				list.remove_at(i)
		if list.is_empty():
			_effects.erase(id)


## Removes every effect (used when changing screens).
func clear_all() -> void:
	_effects.clear()


func _process(delta: float) -> void:
	tick(delta)
