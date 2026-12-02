## material_swap.gd
## Blender models come with simple preview materials named "M_Something".
## This replaces each of them with the real Godot material of the same name
## from a folder (e.g. assets/arena/materials/M_Stone.tres). Used by the arena
## and the weapons, so art can be re-exported from Blender without losing
## the Godot-side look (shaders, alpha scissor, customisable colours).
class_name MaterialSwap
extends RefCounted


## Walks `node` and all its children. `overrides` (name -> Material) wins over
## files in `dir` (used for per-player colour tints).
static func apply(node: Node, dir: String, overrides: Dictionary = {}, no_shadows: bool = false) -> void:
	var cache: Dictionary = {}
	_apply(node, dir, overrides, cache, no_shadows)


static func _apply(node: Node, dir: String, overrides: Dictionary, cache: Dictionary, no_shadows: bool) -> void:
	for child: Node in node.get_children():
		_apply(child, dir, overrides, cache, no_shadows)
	var mi := node as MeshInstance3D
	if mi == null or mi.mesh == null:
		return
	for s: int in mi.mesh.get_surface_count():
		var src: Material = mi.mesh.surface_get_material(s)
		if src == null or not src.resource_name.begins_with("M_"):
			continue
		var mat_name: String = src.resource_name
		var m: Material = overrides.get(mat_name, null)
		if m == null:
			m = _load(dir, mat_name, cache)
		if m != null:
			mi.set_surface_override_material(s, m)
	if no_shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Removes all surface override materials under `node`. Call before freeing a
## model: in headless runs Godot's dummy renderer otherwise logs a harmless
## "Parameter material is null" error for each freed override.
static func clear(node: Node) -> void:
	for child: Node in node.get_children():
		clear(child)
	var mi := node as MeshInstance3D
	if mi != null and mi.mesh != null:
		for s: int in mi.mesh.get_surface_count():
			mi.set_surface_override_material(s, null)


static func _load(dir: String, mat_name: String, cache: Dictionary) -> Material:
	if cache.has(mat_name):
		return cache[mat_name]
	var path: String = dir + mat_name + ".tres"
	var m: Material = load(path) if ResourceLoader.exists(path) else null
	cache[mat_name] = m
	return m
