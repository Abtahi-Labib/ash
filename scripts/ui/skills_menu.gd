## skills_menu.gd
## The "Way of the Blade" skill tree screen (opened from the main menu).
## Two branches from data/skills/skill_tree.tres: Techniques (new moves) and
## Discipline (small boosts). Click a skill to read it, "Learn" to spend
## points. Points come from beating the AI (Easy 1, Normal 2, Hard 3).
## Layout: scenes/ui/skills_menu.tscn; the skill buttons are made here.
class_name SkillsMenu
extends CanvasLayer

signal closed

const LEARNED := Color(1.0, 0.85, 0.45)
const AVAILABLE := Color(1, 1, 1)
const LOCKED := Color(0.6, 0.55, 0.52)

var tree: SkillTree
var _selected: StringName = &""
var _buttons: Dictionary = {}   # skill id -> Button

@onready var _points: Label = $Center/Panel/Margin/Box/Points
@onready var _name: Label = $Center/Panel/Margin/Box/Details/Margin/Text/Name
@onready var _desc: Label = $Center/Panel/Margin/Box/Details/Margin/Text/Description
@onready var _status: Label = $Center/Panel/Margin/Box/Details/Margin/Text/Status
@onready var _learn: Button = $Center/Panel/Margin/Box/Buttons/Learn
@onready var _back: Button = $Center/Panel/Margin/Box/Buttons/Back


func _ready() -> void:
	visible = false
	tree = SkillTree.load_default()
	_build_column($Center/Panel/Margin/Box/Columns/Techniques, SkillData.Branch.TECHNIQUE)
	_build_column($Center/Panel/Margin/Box/Columns/Discipline, SkillData.Branch.DISCIPLINE)
	_learn.pressed.connect(_on_learn)
	_back.pressed.connect(close)


func open() -> void:
	visible = true
	if _selected == &"" and not tree.skills.is_empty():
		_selected = tree.skills[0].id
	_refresh()
	if _buttons.has(_selected):
		(_buttons[_selected] as Button).grab_focus()
	else:
		_back.grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _build_column(column: VBoxContainer, branch: SkillData.Branch) -> void:
	var list: Array[SkillData] = tree.of_branch(branch)
	for i: int in list.size():
		if i > 0:
			var link := Label.new()   # "needs the one above"
			link.text = "|"
			link.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			link.add_theme_font_size_override("font_size", 12)
			link.modulate = Color(1, 0.82, 0.55, 0.6)
			column.add_child(link)
		var b := Button.new()
		b.name = String(list[i].id)
		b.custom_minimum_size = Vector2(0, 46)
		b.pressed.connect(_select.bind(list[i].id))
		b.focus_entered.connect(_select.bind(list[i].id))
		column.add_child(b)
		_buttons[list[i].id] = b


func _select(id: StringName) -> void:
	_selected = id
	_refresh()


func _on_learn() -> void:
	var progress: PlayerProgress = SaveManager.get_progress()
	if progress.unlock(tree, _selected):
		SaveManager.save_progress()
		AudioDirector.play(AudioCue.Sfx.AMBIENT_TEMPLE_BELL)   # (every button already clicks)
	_refresh()


## Redraws buttons, points and the details box from the saved progress.
func _refresh() -> void:
	var progress: PlayerProgress = SaveManager.get_progress()
	_points.text = "Skill points: %d      Duels won against the AI: %d" % [progress.points, progress.wins]
	for id: StringName in _buttons.keys():
		var s: SkillData = tree.find(id)
		var b: Button = _buttons[id]
		var state: String
		if progress.has(id):
			state = "learned"
			b.modulate = LEARNED
		elif progress.unlock_problem(tree, id) == "":
			state = "%d pt - ready" % s.cost
			b.modulate = AVAILABLE
		else:
			state = "%d pt" % s.cost
			b.modulate = LOCKED
		b.text = "%s   (%s)" % [s.display_name, state]
	var sel: SkillData = tree.find(_selected)
	if sel == null:
		return
	_name.text = sel.display_name
	_desc.text = sel.description
	var problem: String = progress.unlock_problem(tree, _selected)
	_status.text = "Learned." if progress.has(_selected) else problem
	_status.modulate = LEARNED if progress.has(_selected) else Color.WHITE
	_learn.disabled = problem != ""
	_learn.text = "Learn  (%d pt)" % sel.cost if not progress.has(_selected) else "Learned"
