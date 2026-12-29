## The world ranking of the player over the weeks of the career, the first place at the top. Ranks
## near the top are farther apart, as they are harder to win.
class_name RankChart
extends Control

const LABEL_WIDTH: float = 44.0
const LABELED_RANKS: Array[int] = [1, 3, 10, 30, 100]
const LOWEST_RANK: float = 130.0

@export var line_color: Color = Palette.TEAL_LIGHT
@export var grid_color: Color = Palette.PURPLE
@export var season_color: Color = Palette.AMBER

var _ranks: Array[int] = []


func show_ranks(ranks: Array[int]) -> void:
	_ranks = ranks
	queue_redraw()


func _draw() -> void:
	var font: Font = get_theme_font(&"font", &"Label")
	var font_color: Color = get_theme_color(&"font_color", &"Label")
	for rank in LABELED_RANKS:
		var y: float = _y_of(rank)
		draw_line(Vector2(LABEL_WIDTH, y), Vector2(size.x, y), grid_color, 2.0)
		draw_string(
			font,
			Vector2(0.0, y + 6.0),
			str(rank),
			HORIZONTAL_ALIGNMENT_RIGHT,
			LABEL_WIDTH - 10.0,
			16,
			font_color
		)
	if _ranks.size() < 2:
		return
	var points: PackedVector2Array = []
	for i in _ranks.size():
		points.append(Vector2(_x_of(i), _y_of(_ranks[i])))
	for week in range(SeasonCalendar.WEEKS, _ranks.size(), SeasonCalendar.WEEKS):
		var x: float = _x_of(week)
		draw_dashed_line(Vector2(x, 0.0), Vector2(x, size.y), season_color, 1.0, 6.0)
	draw_polyline(points, line_color, 3.0, true)


func _x_of(index: int) -> float:
	return lerpf(LABEL_WIDTH, size.x - 4.0, index / float(maxi(_ranks.size() - 1, 1)))


func _y_of(rank: float) -> float:
	return lerpf(10.0, size.y - 10.0, log(rank) / log(LOWEST_RANK))
