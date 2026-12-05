## skill_data.gd
## One skill in the "Way of the Blade" skill tree (data/skills/skill_tree.tres).
##  - TECHNIQUE skills unlock new MOVES (no stat changes). In LAN duels every
##    player has all techniques, so PvP stays fair.
##  - DISCIPLINE skills are small boosts. They only work against the AI and in
##    Training; LAN duels ignore them.
class_name SkillData
extends Resource

enum Branch { TECHNIQUE, DISCIPLINE }

## Short id used in code and save files, e.g. "wind_step".
@export var id: StringName = &""
@export var display_name: String = ""
## Shown on the Skills screen (how to use it / what it does).
@export_multiline var description: String = ""
@export var branch: Branch = Branch.TECHNIQUE
## Skill points needed to unlock it.
@export_range(1, 10) var cost: int = 1
## Skill that must be unlocked first (empty = none).
@export var requires: StringName = &""
## For boosts: how strong (meaning depends on the skill, see SkillSet).
@export var value: float = 0.0
