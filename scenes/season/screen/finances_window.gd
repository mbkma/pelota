## The player's money in detail: what came in and went out this season and the last, and the latest
## bookings.
@tool
class_name FinancesWindow
extends OverlaidWindow

## Bookings listed
@export var booking_count: int = 40

@onready var _table: GridContainer = %Table
@onready var _bookings: GridContainer = %Bookings


func open(season: Season) -> void:
	_show_table(season)
	_show_bookings(season.career)
	show()


func _show_table(season: Season) -> void:
	_clear(_table)
	_add_text(_table, "")
	_add_text(_table, tr("This season"), &"MutedLabel")
	_add_text(_table, tr("Last season"), &"MutedLabel")
	var sums: Array[int] = [0, 0]
	for kind: LedgerEntry.Kind in LedgerEntry.KIND_NAMES:
		_add_text(_table, tr(LedgerEntry.KIND_NAMES[kind]))
		for i in 2:
			var sum: int = season.career.season_sum(kind, season.number - i)
			sums[i] += sum
			_add_money(_table, sum)
	_add_text(_table, tr("Total"), &"BoldLabel")
	for sum in sums:
		_add_money(_table, sum, &"BoldLabel")
	_add_text(_table, tr("Balance"), &"BoldLabel")
	_add_money(_table, season.career.balance, &"BoldLabel")


func _show_bookings(career: Career) -> void:
	_clear(_bookings)
	var latest: Array[LedgerEntry] = career.ledger.slice(-booking_count)
	latest.reverse()
	for entry in latest:
		_add_text(_bookings, SeasonCalendar.date_text(entry.week), &"MutedLabel")
		_add_text(_bookings, entry.kind_name())
		_add_money(_bookings, entry.amount)


func _clear(grid: GridContainer) -> void:
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()


func _add_text(grid: GridContainer, text: String, type: StringName = &"") -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = type
	label.add_theme_font_size_override(&"font_size", 18)
	grid.add_child(label)
	return label


func _add_money(grid: GridContainer, amount: int, type: StringName = &"") -> void:
	var label: Label = _add_text(grid, LedgerEntry.money_text(amount), type)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if amount < 0:
		label.add_theme_color_override(&"font_color", Palette.RED_LIGHT)
