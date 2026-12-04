## lock_on_component.gd
## Child node of a Fighter. Picks the nearest opponent (group "fighters")
## within range when toggled, and drops the lock if the target gets too far
## or leaves the scene. The fighter and camera read `target`.
class_name LockOnComponent
extends Node

signal target_changed(new_target: Node3D)

## Current lock-on target, or null.
var target: Node3D = null

@onready var _fighter: Fighter = get_parent() as Fighter


## Lock onto the nearest opponent, or release if already locked.
func toggle() -> void:
	if target != null:
		release()
	else:
		var candidates: Array[Node3D] = []
		for n: Node in get_tree().get_nodes_in_group(Fighter.GROUP):
			if n != _fighter and n is Node3D:
				candidates.append(n as Node3D)
		_set_target(pick_target(_fighter.global_position, candidates, _fighter.tuning.lock_on_range))


func release() -> void:
	_set_target(null)


## LAN client: the server says who we are locked on to (null = nobody).
func force_target(t: Node3D) -> void:
	_set_target(t)


func is_locked() -> bool:
	return target != null


func _physics_process(_delta: float) -> void:
	if target == null:
		return
	if not is_instance_valid(target) or not target.is_inside_tree():
		release()
		return
	var dist: float = _fighter.global_position.distance_to(target.global_position)
	if dist > _fighter.tuning.lock_on_break_range:
		release()


## Nearest candidate within max_range (flat distance), or null.
## Pure function so it can be unit tested.
static func pick_target(from: Vector3, candidates: Array[Node3D], max_range: float) -> Node3D:
	var best: Node3D = null
	var best_dist: float = max_range
	for c: Node3D in candidates:
		var offset: Vector3 = c.global_position - from
		offset.y = 0.0
		var d: float = offset.length()
		if d <= best_dist:
			best = c
			best_dist = d
	return best


func _set_target(new_target: Node3D) -> void:
	if new_target == target:
		return
	target = new_target
	target_changed.emit(target)
