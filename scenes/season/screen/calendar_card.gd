## The calendar of the season, three months at a time: a cell per week. The buttons at the top, the
## shoulder buttons and Page Up / Page Down turn the pages.
class_name CalendarCard
extends PanelContainer

signal week_picked(week: int)

var _season: Season
var _page: int = 0

@onready var _months_label: Label = %MonthsLabel
@onready var _earlier_button: Button = %EarlierButton
@onready var _later_button: Button = %LaterButton
@onready var _cells: Array[Node] = %Grid.get_children()


func _ready() -> void:
	_earlier_button.pressed.connect(turn.bind(-1))
	_later_button.pressed.connect(turn.bind(1))
	for cell: WeekCell in _cells:
		cell.picked.connect(week_picked.emit)


## Shows the page with the week being played.
func show_season(season: Season) -> void:
	_season = season
	_page = floori((mini(season.week, SeasonCalendar.WEEKS) - 1) / float(_cells.size()))
	_show_page()


## Turns `pages` pages.
func turn(pages: int) -> void:
	_page = clampi(_page + pages, 0, _page_count() - 1)
	_show_page()


func _page_count() -> int:
	return ceili(SeasonCalendar.WEEKS / float(_cells.size()))


func _show_page() -> void:
	var first: int = _page * _cells.size() + 1
	for i in _cells.size():
		(_cells[i] as WeekCell).show_week(_season, first + i)
	_months_label.text = (
		"%s – %s" % [SeasonCalendar.month_text(first), SeasonCalendar.month_text(first + 11)]
	)
	_earlier_button.disabled = _page == 0
	_later_button.disabled = _page == _page_count() - 1
