## The team of the player: for every role the people who can be hired.
@tool
class_name TeamWindow
extends OverlaidWindow

signal changed

@export var row_scene: PackedScene

var _season: Season

@onready var _balance_label: Label = %BalanceLabel
@onready var _rows: VBoxContainer = %Rows


func open(season: Season) -> void:
	_season = season
	if _rows.get_child_count() == 0:
		for role: StaffMember.Role in StaffMember.ROLE_NAMES:
			var row: StaffRow = row_scene.instantiate()
			_rows.add_child(row)
			row.setup(role, season.career.rules.staff_for(role))
			row.hire_requested.connect(_on_hire_requested)
			row.leave_requested.connect(_on_leave_requested)
	_refresh()
	show()


func _refresh() -> void:
	var career: Career = _season.career
	_balance_label.text = (
		tr("Balance: %s  ·  Wages per week: %s  ·  Signing costs %d weeks of wages.")
		% [
			LedgerEntry.money_text(career.balance),
			LedgerEntry.money_text(career.wages()),
			career.rules.signing_weeks,
		]
	)
	var rank: int = _season.rank_of(_season.player)
	for row: StaffRow in _rows.get_children():
		row.show_career(career, rank)


func _on_hire_requested(member: StaffMember) -> void:
	_season.career.hire(member, _season.number, mini(_season.week, SeasonCalendar.WEEKS))
	CareerNews.hired(_season, member)
	_refresh()
	changed.emit()


func _on_leave_requested(member: StaffMember) -> void:
	_season.career.let_go(member.role)
	_refresh()
	changed.emit()
