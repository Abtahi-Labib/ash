## hud.gd
## Duel HUD (CLAUDE.md section 7.4): health bars in the top corners, a thin
## posture bar under each (glows when high), the local player's stamina at the
## bottom, round-win pips, big center text (ROUND 1 / FIGHT / K.O.) and the
## "FINISH!" prompt, shown only when a finisher is possible. No clutter.
## Layout lives in scenes/ui/hud.tscn; this script only feeds it values.
## (Colours are set here for now; a shared Theme comes in Milestone 9.)
class_name Hud
extends CanvasLayer

const HEALTH_COLOR := Color(0.78, 0.12, 0.1)
const POSTURE_COLOR := Color(0.95, 0.75, 0.3)
const POSTURE_HOT_COLOR := Color(1.0, 0.95, 0.6)
const STAMINA_COLOR := Color(0.85, 0.85, 0.8)
const PIP_OFF := Color(0.2, 0.17, 0.15, 0.8)
const PIP_ON := Color(0.95, 0.75, 0.3)

var _mode: GameMode = null
var _center_left: float = 0.0
var _pips: Array = [[], []]

@onready var _health: Array[ProgressBar] = [$Root/P1/Health, $Root/P2/Health]
@onready var _posture: Array[ProgressBar] = [$Root/P1/Posture, $Root/P2/Posture]
@onready var _stamina: ProgressBar = $Root/Stamina
@onready var _center: Label = $Root/Center
@onready var _finish: Label = $Root/FinishPrompt


func _ready() -> void:
	for bar: ProgressBar in _health:
		_style_bar(bar, HEALTH_COLOR)
	for bar: ProgressBar in _posture:
		_style_bar(bar, POSTURE_COLOR)
	_style_bar(_stamina, STAMINA_COLOR)
	_center.text = ""
	_finish.visible = false


## Connects the HUD to a running match.
func bind(mode: GameMode) -> void:
	_mode = mode
	# Names from the fighters' profiles (customise screen / AI opponent).
	var names: Array[Label] = [$Root/P1/Name, $Root/P2/Name]
	for i: int in 2:
		var loadout: FighterProfile = mode.fighters[i].body.loadout
		names[i].text = loadout.display_name.to_upper() if loadout != null else ("YOU" if i == 0 else "OPPONENT")
	var pip_boxes: Array[HBoxContainer] = [$Root/P1/Pips, $Root/P2/Pips]
	for side: int in 2:
		for i: int in mode.tuning.rounds_to_win:
			var pip := ColorRect.new()
			pip.custom_minimum_size = Vector2(14, 14)
			pip.color = PIP_OFF
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pip_boxes[side].add_child(pip)
			_pips[side].append(pip)
	mode.round_started.connect(func(n: int) -> void: show_center("ROUND %d" % n, mode.tuning.bow_time))
	mode.phase_changed.connect(_on_phase_changed)
	mode.round_ended.connect(func(w: int) -> void: show_center("DRAW" if w < 0 else "K.O.", 2.0))


## Big text in the middle of the screen for `seconds`.
func show_center(text: String, seconds: float) -> void:
	_center.text = text
	_center_left = seconds
	_center.modulate.a = 1.0


func _on_phase_changed(phase: GameMode.Phase) -> void:
	if phase == GameMode.Phase.FIGHTING:
		show_center("FIGHT", _mode.tuning.fight_text_time)
	elif phase == GameMode.Phase.MATCH_END:
		_center.text = ""


func _process(delta: float) -> void:
	if _mode == null:
		return
	for i: int in 2:
		var v: StaminaPostureComponent = _mode.fighters[i].vitals
		_health[i].max_value = v.max_health
		_health[i].value = v.health
		_posture[i].max_value = v.max_posture
		_posture[i].value = v.posture
		# Glow when posture is close to breaking.
		var hot: bool = v.posture >= v.max_posture * 0.7
		_posture[i].modulate = POSTURE_HOT_COLOR * (1.3 + 0.3 * sin(Time.get_ticks_msec() * 0.012)) \
			if hot else Color.WHITE
		for k: int in _pips[i].size():
			(_pips[i][k] as ColorRect).color = PIP_ON if GameState.round_wins[i] > k else PIP_OFF
	# Stamina and the finisher prompt belong to this device's player.
	var me: StaminaPostureComponent = _mode.fighters[_mode.local_index].vitals
	_stamina.max_value = me.max_stamina
	_stamina.value = me.stamina
	_stamina.modulate = Color(1, 0.4, 0.3) if me.exhausted else Color.WHITE

	var own: Fighter = _mode.fighters[_mode.local_index]
	_finish.visible = _mode.phase == GameMode.Phase.FIGHTING and own.can_start_finisher() \
		and own.find_finish_target() != null and not _mode.finisher_director.is_active()

	# Fade the HUD back during a finisher cinematic.
	var target_a: float = 0.15 if _mode.finisher_director.is_active() else 1.0
	$Root.modulate.a = move_toward($Root.modulate.a, target_a, delta * 4.0)

	if _center_left > 0.0:
		_center_left -= delta
		_center.modulate.a = clampf(_center_left / 0.3, 0.0, 1.0)


static func _style_bar(bar: ProgressBar, color: Color) -> void:
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.04, 0.04, 0.6)
	bg.border_color = Color(0, 0, 0, 0.8)
	bg.set_border_width_all(1)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", bg)
