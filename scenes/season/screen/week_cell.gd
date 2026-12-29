## A week of the calendar: its tournaments, and what the player plans or did.
class_name WeekCell
extends MarginContainer

signal picked(week: int)

const ENTERED_COLOR := Palette.AMBER
const PLAN_COLOR := Palette.TEAL_LIGHT
const INJURY_COLOR := Palette.RED_LIGHT
## Opacity of weeks that are over, and of tournaments the player may not enter
const PAST_ALPHA: float = 0.6
const CLOSED_ALPHA: float = 0.5

var _week: int = 1

@onready var _button: Button = %Button
@onready var _date_label: Label = %DateLabel
@onready var _points_label: Label = %PointsLabel
@onready var _event_rows: Array[Control] = [$Margin/Box/Event1, $Margin/Box/Event2]
@onready var _plan_label: Label = %PlanLabel


func _ready() -> void:
	_button.pressed.connect(func() -> void: picked.emit(_week))


func show_week(season: Season, week: int) -> void:
	_week = week
	_button.theme_type_variation = &"CalendarCellNow" if week == season.week else &"CalendarCell"
	_date_label.text = SeasonCalendar.date_text(week)
	modulate.a = PAST_ALPHA if week < season.week else 1.0
	var entered: TournamentInfo = season.entered_event_in(week)
	var indices: Array[int] = season.events_in(week)
	for i in _event_rows.size():
		_event_rows[i].visible = i < indices.size()
		if i < indices.size():
			_show_event(_event_rows[i], season, indices[i], entered)
	_show_plan(season, entered)


func _show_event(row: Control, season: Season, index: int, entered: TournamentInfo) -> void:
	var info: TournamentInfo = season.events()[index]
	(row.get_node(^"Chip") as ColorRect).color = info.court_surface().color
	var label: Label = row.get_node(^"NameLabel")
	label.text = tr(info.display_name)
	if info.week >= season.week and season.needs_qualifying(info):
		label.text = tr("%s (Q)") % label.text
	label.theme_type_variation = &"BoldLabel" if info == entered else &""
	var is_closed: bool = info.week >= season.week and not season.entry_refusal(info).is_empty()
	row.modulate.a = CLOSED_ALPHA if is_closed and info != entered else 1.0


func _show_plan(season: Season, entered: TournamentInfo) -> void:
	_points_label.text = ""
	var text: String = ""
	var color: Color = PLAN_COLOR
	var career: Career = season.career
	if entered:
		color = ENTERED_COLOR
		var result: SeasonResult = season.result_of_event(season.events().find(entered))
		if result:
			text = result.text()
			if _week == entered.week:
				_points_label.text = "+%d" % result.points
		else:
			text = tr("Entered") if _week == entered.week else tr("Second week")
	elif (
		career.is_sidelined() and _week >= season.week and _week < season.week + career.injury_weeks
	):
		text = tr("Injured")
		color = INJURY_COLOR
	elif career.plans.has(_week):
		text = career.plan_of(_week).text()
	_plan_label.text = text
	_plan_label.add_theme_color_override(&"font_color", color)
