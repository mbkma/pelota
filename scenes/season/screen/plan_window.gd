## Picks the plan for the player's next match (see Playbook), with the coach's advice.
@tool
class_name PlanWindow
extends OverlaidWindow

@export var row_scene: PackedScene

var _season: Season

@onready var _intro_label: Label = %IntroLabel
@onready var _rows: VBoxContainer = %Rows
@onready var _no_plan_button: Button = %NoPlanButton


func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint():
		return
	_no_plan_button.pressed.connect(_pick.bind(null))


func open(season: Season) -> void:
	_season = season
	var tactics: Array[Tactic] = season.career.rules.tactics
	if _rows.get_child_count() == 0:
		for tactic in tactics:
			var new_row: TacticRow = row_scene.instantiate()
			_rows.add_child(new_row)
			new_row.picked.connect(_pick.bind(tactic))
	var playbook: Playbook = season.career.playbook
	var opponent: PlayerData = _opponent()
	var coach: StaffMember = season.career.staff.get(StaffMember.Role.COACH)
	var advised: Tactic = playbook.best_plan(season, opponent) if coach else null
	_intro_label.text = (
		tr("How do you want to beat %s? You play better the more you follow the plan.")
		% opponent.full_name()
	)
	if not coach:
		_intro_label.text += " " + tr("A coach would know which one suits best.")
	show()
	for i in tactics.size():
		var row: TacticRow = _rows.get_child(i)
		row.show_tactic(season, tactics[i], opponent, tactics[i] == advised)
	# After the window has taken the focus from what is behind it
	await get_tree().process_frame
	if visible:
		(_rows.get_child(maxi(tactics.find(playbook.plan), 0)) as TacticRow).focus_button()


func _opponent() -> PlayerData:
	return _season.tournament.player_match().opponent_of(_season.player)


func _pick(tactic: Tactic) -> void:
	_season.career.playbook.pick(_season, tactic, _opponent())
	close()
