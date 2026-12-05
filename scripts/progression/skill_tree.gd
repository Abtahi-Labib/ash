## skill_tree.gd
## The whole skill tree (data/skills/skill_tree.tres): the skills and how many
## points a win against the AI gives. Edit it in the Inspector.
class_name SkillTree
extends Resource

const PATH: String = "res://data/skills/skill_tree.tres"

## Skill ids the game code knows about.
const WIND_STEP: StringName = &"wind_step"
const CRESCENT_FINALE: StringName = &"crescent_finale"
const RIPOSTE: StringName = &"riposte"
const DEEP_BREATH: StringName = &"deep_breath"
const STILL_MIND: StringName = &"still_mind"
const PATIENT_BLADE: StringName = &"patient_blade"

@export var skills: Array[SkillData] = []
## Skill points for winning a match against Easy / Normal / Hard AI.
@export var points_per_win: Array[int] = [1, 2, 3]


static func load_default() -> SkillTree:
	return load(PATH)


func find(id: StringName) -> SkillData:
	for s: SkillData in skills:
		if s.id == id:
			return s
	return null


func of_branch(branch: SkillData.Branch) -> Array[SkillData]:
	var out: Array[SkillData] = []
	for s: SkillData in skills:
		if s.branch == branch:
			out.append(s)
	return out


## Points for winning against AI difficulty 0 (Easy) .. 2 (Hard).
func points_for_win(difficulty: int) -> int:
	if points_per_win.is_empty():
		return 1
	return points_per_win[clampi(difficulty, 0, points_per_win.size() - 1)]


## Total points needed to unlock everything.
func total_cost() -> int:
	var t: int = 0
	for s: SkillData in skills:
		t += s.cost
	return t
