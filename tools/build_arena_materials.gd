## build_arena_materials.gd
## Creates the arena's materials as editable .tres files in
## assets/arena/materials/ (one per "M_" material name used by the Blender
## models). The arena script swaps the models' preview materials for these.
## Edit colours in the Inspector afterwards; this tool won't overwrite
## existing files unless you pass -- --force.
##
##   godot --headless --path . -s tools/build_arena_materials.gd
extends SceneTree

const DIR: String = "res://assets/arena/materials/"
const TEX: String = "res://assets/arena/textures/"
const SH: String = "res://assets/arena/shaders/"

var _force: bool = false


func _init() -> void:
	_force = "--force" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))

	# Cherry bark: texture with lenticel stripes + bump map, darkened near the
	# ground by the trees' vertex colours.
	var bark := _lit(Color(1, 1, 1), 0.95, true)
	bark.albedo_texture = load(TEX + "bark.png")
	bark.normal_enabled = true
	bark.normal_texture = load(TEX + "bark_normal.png")
	bark.normal_scale = 1.2
	_save("M_Bark", bark)
	# Canopy cards: wind sway, sunset glow and light through the petals.
	var blossom := ShaderMaterial.new()
	blossom.shader = load(SH + "blossom.gdshader")
	blossom.set_shader_parameter("atlas", load(TEX + "blossom_atlas.png"))
	_save("M_Blossom", blossom)
	# Rounded blossom clumps of the stylized trees.
	var clump := ShaderMaterial.new()
	clump.shader = load(SH + "blossom_clump.gdshader")
	_save("M_BlossomClump", clump)
	_save("M_Stone", _lit(Color(0.47, 0.44, 0.41), 0.85, true))
	# Rocks, mountains and the rolling ground carry their colours in the mesh
	# (tools/blender/env_props.py: mossy tops, hazy far ranges, grass / petals).
	_save("M_Rock", _lit(Color(1, 1, 1), 0.95, true))
	_save("M_Terrain", _lit(Color(1, 1, 1), 1.0, true))
	_save("M_Wood", _lit(Color(0.27, 0.16, 0.09), 0.8))
	_save("M_WoodDark", _lit(Color(0.11, 0.07, 0.05), 0.8))
	_save("M_LacquerRed", _lit(Color(0.55, 0.07, 0.05), 0.5))
	_save("M_Roof", _lit(Color(0.08, 0.075, 0.085), 0.7))
	var gold := _lit(Color(0.7, 0.52, 0.25), 0.4)
	gold.metallic = 0.75
	_save("M_Gold", gold)
	_save("M_Black", _lit(Color(0.04, 0.035, 0.035), 0.6))
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.65, 0.3)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.55, 0.2)
	glow.emission_energy_multiplier = 3.0
	_save("M_LanternGlow", glow)
	var mountain := _lit(Color(1, 1, 1), 1.0, true)
	_save("M_Mountain", mountain)
	var water := _lit(Color(0.16, 0.16, 0.2), 0.08)
	water.metallic = 0.3
	_save("M_Water", water)

	var banner := ShaderMaterial.new()
	banner.shader = load(SH + "banner.gdshader")
	banner.set_shader_parameter("crest_texture", load(TEX + "crest.png"))
	_save("M_Banner", banner)
	var fall := ShaderMaterial.new()
	fall.shader = load(SH + "waterfall.gdshader")
	fall.set_shader_parameter("streaks", load(TEX + "waterfall.png"))
	_save("M_Waterfall", fall)
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = load(SH + "ring_floor.gdshader")
	_save("Floor", floor_mat)
	var shaft := StandardMaterial3D.new()
	shaft.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shaft.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shaft.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shaft.cull_mode = BaseMaterial3D.CULL_DISABLED
	shaft.no_depth_test = false
	shaft.disable_receive_shadows = true
	shaft.albedo_texture = load(TEX + "light_shaft.png")
	shaft.albedo_color = Color(1.0, 0.7, 0.4, 0.16)
	_save("LightShaft", shaft)
	var mist := StandardMaterial3D.new()
	mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.albedo_texture = load(TEX + "mist.png")
	mist.albedo_color = Color(1.0, 0.82, 0.78, 0.32)
	mist.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mist.no_depth_test = false
	mist.disable_receive_shadows = true
	_save("Mist", mist)
	var petal := StandardMaterial3D.new()
	petal.albedo_texture = load(TEX + "petal.png")
	petal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	petal.alpha_scissor_threshold = 0.4
	petal.cull_mode = BaseMaterial3D.CULL_DISABLED
	petal.vertex_color_use_as_albedo = true
	petal.emission_enabled = true
	petal.emission = Color(0.35, 0.12, 0.16)
	petal.roughness = 1.0
	_save("Petal", petal)
	var far_trees := StandardMaterial3D.new()
	far_trees.albedo_texture = load(TEX + "blossom_atlas.png")
	far_trees.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	far_trees.alpha_scissor_threshold = 0.45
	far_trees.cull_mode = BaseMaterial3D.CULL_DISABLED
	far_trees.vertex_color_use_as_albedo = true
	far_trees.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_save("FarTrees", far_trees)
	var dust := StandardMaterial3D.new()
	dust.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	dust.albedo_texture = load(TEX + "glow.png")
	dust.albedo_color = Color(1.0, 0.8, 0.55, 0.5)
	dust.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dust.vertex_color_use_as_albedo = true
	_save("Dust", dust)
	var halo := StandardMaterial3D.new()
	halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo.albedo_texture = load(TEX + "glow.png")
	halo.albedo_color = Color(1.0, 0.55, 0.25, 0.55)
	halo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_save("LanternHalo", halo)
	_build_weapon_materials()
	print("build_arena_materials: done")
	quit(0)


## Weapon materials (assets/weapons/materials/). Handle and sheath colours are
## what the customisation screen will tint in Milestone 9.
func _build_weapon_materials() -> void:
	var wdir: String = "res://assets/weapons/materials/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(wdir))
	# Not a perfect mirror: a mirror blade reflects the purple dusk sky and looks blue.
	var steel := _lit(Color(0.8, 0.78, 0.76), 0.34)
	steel.metallic = 0.55
	steel.metallic_specular = 0.8
	_save_to(wdir, "M_Steel", steel)
	_save_to(wdir, "M_Handle", _lit(Color(0.07, 0.05, 0.05), 0.85))
	var guard := _lit(Color(0.08, 0.07, 0.065), 0.5)
	guard.metallic = 0.6
	_save_to(wdir, "M_Guard", guard)
	var gold := _lit(Color(0.7, 0.52, 0.25), 0.4)
	gold.metallic = 0.75
	_save_to(wdir, "M_Gold", gold)
	_save_to(wdir, "M_Saya", _lit(Color(0.05, 0.04, 0.04), 0.3))
	_save_to(wdir, "M_Wood", _lit(Color(0.24, 0.14, 0.08), 0.75))


func _save_to(dir: String, name: String, mat: Material) -> void:
	var path: String = dir + name + ".tres"
	if ResourceLoader.exists(path) and not _force:
		print("  keep ", path)
		return
	mat.resource_name = name
	print("  ", path, " -> ", error_string(ResourceSaver.save(mat, path)))


func _lit(color: Color, roughness: float, vertex_color: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.vertex_color_use_as_albedo = vertex_color
	return m


func _save(name: String, mat: Material) -> void:
	var path: String = DIR + name + ".tres"
	if ResourceLoader.exists(path) and not _force:
		print("  keep ", path)
		return
	mat.resource_name = name
	print("  ", path, " -> ", error_string(ResourceSaver.save(mat, path)))
