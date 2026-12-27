## A line of the world ranking: rank, player and points.
class_name RankingRow
extends HBoxContainer

@onready var _rank_label: Label = %RankLabel
@onready var _flag: CountryFlag = %CountryFlag
@onready var _name_label: Label = %NameLabel
@onready var _points_label: Label = %PointsLabel


func show_entry(rank: int, entry: SeasonEntry, points: int, is_own: bool) -> void:
	_rank_label.text = str(rank)
	_flag.country_code = entry.player.country_code
	_name_label.text = entry.player.short_name()
	_points_label.text = str(points)
	if is_own:
		_name_label.add_theme_color_override(&"font_color", Palette.PLAYER_1)
