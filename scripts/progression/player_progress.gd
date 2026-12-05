## player_progress.gd
## The player's skill points and unlocked skills, saved by SaveManager to
## user://progress.tres. Rules (pure, unit tested): a skill can be unlocked
## once, needs enough points, and needs its required skill first.
class_name PlayerProgress
extends Resource

## Points not spent yet.
@export var points: int = 0
## Ids of unlocked skills.
@export var unlocked: Array[StringName] = []
## Matches won against the AI (for the Skills screen).
@export var wins: int = 0


func has(id: StringName) -> bool:
	return id in unlocked


## "" if the skill can be unlocked now, otherwise the reason (for the UI).
func unlock_problem(tree: SkillTree, id: StringName) -> String:
	var s: SkillData = tree.find(id)
	if s == null:
		return "Unknown skill."
	if has(id):
		return "Already learned."
	if s.requires != &"" and not has(s.requires):
		var r: SkillData = tree.find(s.requires)
		return "Learn %s first." % (r.display_name if r != null else String(s.requires))
	if points < s.cost:
		return "Needs %d skill point%s (you have %d). Win duels against the AI to earn more." % [
			s.cost, "" if s.cost == 1 else "s", points]
	return ""


## Spends the points. Returns true on success.
func unlock(tree: SkillTree, id: StringName) -> bool:
	if unlock_problem(tree, id) != "":
		return false
	points -= tree.find(id).cost
	unlocked.append(id)
	return true


## A win against the AI at this difficulty: add its points.
func add_win(tree: SkillTree, difficulty: int) -> int:
	var gained: int = tree.points_for_win(difficulty)
	points += gained
	wins += 1
	return gained
