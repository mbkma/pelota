## Asks at the start of a season for its goals (see SeasonGoals). It stays until they are agreed on.
@tool
class_name GoalsWindow
extends OverlaidWindow

signal agreed

var _season: Season

@onready var _intro_label: Label = %IntroLabel
@onready var _packages: Array[Node] = %Packages.get_children()


func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint():
		return
	close_button.hide()
	for i in _packages.size():
		(_packages[i] as GoalPackage).agreed.connect(_on_agreed.bind(i))


func open(season: Season) -> void:
	_season = season
	var coach: StaffMember = season.career.staff.get(StaffMember.Role.COACH)
	_intro_label.text = tr(
		"What do you want to reach this season? Sponsors and people who may work for you remember it."
	)
	if coach:
		_intro_label.text = (
			tr("%s wants to agree on this season's goals with you. Sponsors will remember them.")
			% coach.full_name
		)
	for i in _packages.size():
		(_packages[i] as GoalPackage).show_goals(season, i as SeasonGoals.Ambition)
	show()
	# After the window has taken the focus from what is behind it
	await get_tree().process_frame
	if visible:
		(_packages[0] as GoalPackage).focus_button()


func _on_agreed(index: int) -> void:
	SeasonGoals.agree(_season, index as SeasonGoals.Ambition)
	agreed.emit()
	close()
