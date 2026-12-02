## hit_detector.gd
## Swept blade hit detection (CLAUDE.md section 4.3). While the hit window is
## open, every physics tick it sweeps a small sphere (ShapeCast3D) from where
## each point of the blade WAS last tick to where it IS now, for several points
## from the guard to the tip. A fast swing can't skip through a body this way.
## Each swing can hit a given fighter only once. Because a sweep ignores
## bodies the blade already overlaps when it starts, plain overlaps at the
## blade points are checked too.
class_name HitDetector
extends Node

## Emitted once per (swing, target) when the blade touches a fighter.
signal blade_hit(target: Fighter, point: Vector3)

## How many points along the blade are swept (guard ... tip).
const SAMPLES: int = 4

var _owner_fighter: Fighter
var _base: Node3D
var _tip: Node3D
var _cast: ShapeCast3D
var _active: bool = false
var _prev_points: PackedVector3Array = PackedVector3Array()
var _already_hit: Array[Fighter] = []
var _query := PhysicsShapeQueryParameters3D.new()


## owner: the attacking fighter (never hits itself).
## base / tip: blade markers (BladeBase / BladeTip).
func setup(owner_fighter: Fighter, base: Node3D, tip: Node3D, radius: float) -> void:
	_owner_fighter = owner_fighter
	_base = base
	_tip = tip
	_cast = ShapeCast3D.new()
	_cast.name = "BladeCast"
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	_cast.shape = sphere
	_cast.enabled = false            # we update it by hand, only when needed
	_cast.top_level = true           # world-space positions
	_cast.collision_mask = 2         # physics layer 2 = fighters
	_cast.max_results = 4
	_cast.add_exception(owner_fighter)
	add_child(_cast)
	_query.shape = sphere
	_query.collision_mask = 2
	_query.collide_with_bodies = true
	_query.collide_with_areas = false


## Start of the active window: forget earlier victims, remember blade position.
func open_window() -> void:
	_active = true
	_already_hit.clear()
	_prev_points = _blade_points()


func close_window() -> void:
	_active = false


func is_open() -> bool:
	return _active


## Call once per physics tick AFTER the blade pose for this tick is set.
func sweep() -> void:
	if not _active:
		return
	var now: PackedVector3Array = _blade_points()
	for i: int in SAMPLES:
		_cast.global_transform = Transform3D(Basis.IDENTITY, _prev_points[i])
		_cast.target_position = now[i] - _prev_points[i]
		_cast.force_shapecast_update()
		for c: int in _cast.get_collision_count():
			var f: Fighter = _cast.get_collider(c) as Fighter
			if f == null or f == _owner_fighter or f in _already_hit:
				continue
			_already_hit.append(f)
			blade_hit.emit(f, _cast.get_collision_point(c))
	# A sweep ignores bodies the blade ALREADY overlaps at its start point
	# (e.g. a spear head that begins its thrust inside a very close opponent),
	# so also check plain overlaps at the current blade points.
	_check_overlaps(now)
	_prev_points = now


func _check_overlaps(points: PackedVector3Array) -> void:
	var space: PhysicsDirectSpaceState3D = _owner_fighter.get_world_3d().direct_space_state
	_query.exclude = [_owner_fighter.get_rid()]
	for p: Vector3 in points:
		_query.transform = Transform3D(Basis.IDENTITY, p)
		for hit: Dictionary in space.intersect_shape(_query, 4):
			var f: Fighter = hit["collider"] as Fighter
			if f == null or f == _owner_fighter or f in _already_hit:
				continue
			_already_hit.append(f)
			blade_hit.emit(f, p)


func _blade_points() -> PackedVector3Array:
	var pts := PackedVector3Array()
	var a: Vector3 = _base.global_position
	var b: Vector3 = _tip.global_position
	for i: int in SAMPLES:
		pts.append(a.lerp(b, float(i) / float(SAMPLES - 1)))
	return pts
