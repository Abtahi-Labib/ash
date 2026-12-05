## skill_set.gd
## What one fighter can do in THIS match: which techniques it may use and
## which small boosts apply. Built by GameMode:
##  - the player vs AI / Training: their unlocked skills, boosts on
##  - the AI: techniques by difficulty, never boosts
##  - LAN: every technique for both players, no boosts (fair PvP)
## Fighters without a SkillSet use none.
class_name SkillSet
extends RefCounted

var techniques: Array[StringName] = []
## Multiplier on stamina regeneration (Deep Breath).
var stamina_regen_mult: float = 1.0
## Multiplier on posture decay (Still Mind).
var posture_decay_mult: float = 1.0
## Extra seconds of counter window after a perfect parry (Patient Blade).
var counter_window_bonus: float = 0.0


func has(id: StringName) -> bool:
	return id in techniques


## May an attack that needs `skill` be used? (empty = always)
func allows(skill: StringName) -> bool:
	return skill == &"" or has(skill)


static func from_progress(tree: SkillTree, progress: PlayerProgress, allow_boosts: bool) -> SkillSet:
	var s := SkillSet.new()
	for data: SkillData in tree.skills:
		if not progress.has(data.id):
			continue
		if data.branch == SkillData.Branch.TECHNIQUE:
			s.techniques.append(data.id)
		elif allow_boosts:
			s._apply_boost(data)
	return s


## Every technique, no boosts (LAN duels, Hard AI).
static func all_techniques(tree: SkillTree) -> SkillSet:
	var s := SkillSet.new()
	for data: SkillData in tree.of_branch(SkillData.Branch.TECHNIQUE):
		s.techniques.append(data.id)
	return s


## The AI's techniques: Easy none, Normal the first two, Hard all.
static func for_ai(tree: SkillTree, difficulty: int) -> SkillSet:
	var s := SkillSet.new()
	var list: Array[SkillData] = tree.of_branch(SkillData.Branch.TECHNIQUE)
	var count: int = [0, 2, list.size()][clampi(difficulty, 0, 2)]
	for i: int in mini(count, list.size()):
		s.techniques.append(list[i].id)
	return s


func _apply_boost(data: SkillData) -> void:
	match data.id:
		SkillTree.DEEP_BREATH:
			stamina_regen_mult += data.value
		SkillTree.STILL_MIND:
			posture_decay_mult += data.value
		SkillTree.PATIENT_BLADE:
			counter_window_bonus += data.value
