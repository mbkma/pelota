## Plans a week of the season: a tournament to enter, or rest, health work or training, alone or
## with a partner. Weeks that are over only show what was played.
@tool
class_name WeekWindow
extends OverlaidWindow

signal changed
signal partner_requested(week: int, skill: Skill)

@export var event_scene: PackedScene
@export var option_scene: PackedScene

var _season: Season
var _week: int = 1
var _group := ButtonGroup.new()
## The buttons of the skills, in the order of the skills
var _skill_buttons: Array[Button] = []
## The buttons of the tactics, in the order of the tactics
var _tactic_buttons: Array[Button] = []

@onready var _no_events_label: Label = %NoEventsLabel
@onready var _events: VBoxContainer = %Events
@onready var _plan: VBoxContainer = %Plan
@onready var _plan_title: Label = %PlanTitle
@onready var _options: GridContainer = %Options
@onready var _tactics_title: Label = %TacticsTitle
@onready var _tactics: GridContainer = %Tactics
@onready var _rest_button: Button = %RestButton
@onready var _health_button: Button = %HealthButton
@onready var _effect_label: Label = %EffectLabel
@onready var _partner_row: HBoxContainer = %PartnerRow
@onready var _partner_label: Label = %PartnerLabel
@onready var _invite_button: Button = %InviteButton


func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint():
		return
	_group.allow_unpress = true
	_rest_button.button_group = _group
	_health_button.button_group = _group
	_rest_button.pressed.connect(_on_plan_picked.bind(WeekPlan.rest()))
	_health_button.pressed.connect(_on_plan_picked.bind(WeekPlan.health_work()))
	_invite_button.pressed.connect(_on_invite_pressed)


func open(season: Season, week: int) -> void:
	_season = season
	_week = week
	title = SeasonCalendar.date_text(week)
	if _skill_buttons.is_empty():
		for skill in season.career.rules.skills:
			var button: Button = option_scene.instantiate()
			button.button_group = _group
			button.pressed.connect(_on_plan_picked.bind(WeekPlan.training(skill)))
			_options.add_child(button)
			_skill_buttons.append(button)
		for tactic in season.career.rules.tactics:
			var button: Button = option_scene.instantiate()
			button.button_group = _group
			button.tooltip_text = tr(tactic.description)
			button.pressed.connect(_on_plan_picked.bind(WeekPlan.tactics(tactic)))
			_tactics.add_child(button)
			_tactic_buttons.append(button)
	show()
	refresh()
	_focus_first()


func refresh() -> void:
	_show_events()
	_show_plan()


func _show_events() -> void:
	for card in _events.get_children():
		_events.remove_child(card)
		card.queue_free()
	var indices: Array[int] = _season.events_in(_week)
	var entered: TournamentInfo = _season.entered_event_in(_week)
	# The second week of a tournament
	if entered and entered.week != _week:
		indices.push_front(_season.events().find(entered))
	_no_events_label.visible = indices.is_empty()
	for index in indices:
		var card: EventCard = event_scene.instantiate()
		_events.add_child(card)
		card.show_event(_season, index)
		card.entry_toggled.connect(_on_entry_toggled)


func _show_plan() -> void:
	var career: Career = _season.career
	var is_now: bool = _week == _season.week
	_plan.visible = _week >= _season.week and not (is_now and _season.is_week_fixed())
	if not _plan.visible:
		return
	var is_injured: bool = career.is_sidelined() and _week < _season.week + career.injury_weeks
	_plan_title.text = tr("INJURED") if is_injured else tr("OR USE THE WEEK FOR")
	for part: Control in [_options, _tactics_title, _tactics]:
		part.visible = not is_injured
	var is_playing: bool = _season.entered_event_in(_week) != null
	var plan: WeekPlan = career.plan_of(_week)
	var is_planned: bool = career.plans.has(_week) and not is_playing
	_rest_button.set_pressed_no_signal(is_planned and plan.kind == WeekPlan.Kind.REST)
	_health_button.set_pressed_no_signal(is_planned and plan.kind == WeekPlan.Kind.HEALTH)
	for i in _skill_buttons.size():
		var skill: Skill = career.rules.skills[i]
		_skill_buttons[i].text = (
			"%s  %d" % [tr(skill.display_name), roundi(skill.value(career.stats))]
		)
		_skill_buttons[i].set_pressed_no_signal(is_planned and plan.skill == skill)
	for i in _tactic_buttons.size():
		var tactic: Tactic = career.rules.tactics[i]
		_tactic_buttons[i].text = (
			"%s  %d%%" % [tr(tactic.display_name), roundi(career.playbook.knowledge_of(tactic))]
		)
		_tactic_buttons[i].set_pressed_no_signal(is_planned and plan.tactic == tactic)
	_effect_label.visible = not is_injured
	_effect_label.text = "" if is_playing else TrainingCard.effect_text(career, plan)
	_partner_row.visible = (not is_injured and is_planned and plan.kind == WeekPlan.Kind.TRAINING)
	if plan.partner:
		_partner_label.text = tr("%s trains with you.") % plan.partner.full_name()
	else:
		_partner_label.text = tr("You train alone. A good partner makes it better.")


func _focus_first() -> void:
	# After the window has taken the focus from what is behind it
	await get_tree().process_frame
	# Nothing here takes the focus while another window is open in front
	if not visible or close_button.get_focus_mode_with_override() == Control.FOCUS_NONE:
		return
	for card: EventCard in _events.get_children():
		if card.focus_button():
			return
	if _plan.visible and _options.visible:
		_rest_button.grab_focus()
	else:
		close_button.grab_focus()


func _on_entry_toggled(info: TournamentInfo) -> void:
	if _season.has_entered(info):
		_season.withdraw(info)
	else:
		_season.enter(info)
	changed.emit()
	refresh()
	_focus_first()


## Pressing what is planned already changes nothing.
func _on_plan_picked(plan: WeekPlan) -> void:
	var old: WeekPlan = _season.career.plan_of(_week)
	var is_planned: bool = _season.career.plans.has(_week)
	if (
		not is_planned
		or old.kind != plan.kind
		or old.skill != plan.skill
		or old.tactic != plan.tactic
	):
		# A copy, as a partner may be added to it
		_season.set_plan(_week, plan.duplicate())
		changed.emit()
	refresh()


func _on_invite_pressed() -> void:
	partner_requested.emit(_week, _season.career.plan_of(_week).skill)
