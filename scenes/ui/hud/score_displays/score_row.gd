## One player's row on the score panel (see ScoreDisplay): seed, name and country, then the serve
## swoosh, the games of each set and the points; a statistic's values take the place of the scores.
class_name ScoreRow
extends Control

const POINT_TEXTS: Dictionary[Score.TennisPoint, String] = {
	Score.TennisPoint.LOVE: "0",
	Score.TennisPoint.FIFTEEN: "15",
	Score.TennisPoint.THIRTY: "30",
	Score.TennisPoint.FORTY: "40",
	Score.TennisPoint.AD: "AD",
}

@export var games_color: Color = Color(0.96, 0.96, 0.98)
## Color of the games of a set the player won
@export var won_set_color: Color = Color(0.97, 0.8, 0.24)

@onready var _names: Control = %Names
@onready var _seed: Label = %Seed
@onready var _name: Label = %Name
@onready var _country: Label = %Country
@onready var _content: Control = %Content
@onready var _scores: Control = %Scores
@onready var _score_columns: Control = %ScoreColumns
@onready var _serve_icon: TextureRect = %ServeIcon
@onready var _games: Array[Node] = %Games.get_children()
@onready var _points_box: Panel = %PointsBox
@onready var _points: Label = %Points
@onready var _statistic: Control = %Statistic
@onready var _statistic_value: Label = %StatisticValue
@onready var _statistic_percent: Label = %StatisticPercent


func set_player(player_data: PlayerData) -> void:
	_seed.text = str(GlobalGameData.rank_of(player_data))
	_name.text = player_data.last_name.to_upper()
	_country.text = player_data.country_code


## Shows the score of player `player`, with a column per completed set and the current one.
func set_score(score: Score, player: int) -> void:
	var set_count: int = score.completed_sets.size()
	var is_over: bool = score.is_match_over()
	for i in _games.size():
		var label: Label = _games[i]
		label.visible = i < set_count or (i == set_count and not is_over)
		var games: int = score.games[player]
		var won: bool = false
		if i < set_count:
			games = score.completed_sets[i][player]
			won = games > score.completed_sets[i][1 - player]
		label.text = str(games)
		label.add_theme_color_override(&"font_color", won_set_color if won else games_color)
	_serve_icon.visible = score.current_server == player and not is_over
	_points_box.visible = not is_over
	if score.is_tiebreak:
		_points.text = str(score.tiebreak_points[player])
	else:
		_points.text = POINT_TEXTS[score.points[player] as Score.TennisPoint]


## Shows a statistic's value and percentage (or "").
func set_statistic(value: String, percent: String) -> void:
	_statistic_value.text = value
	_statistic_percent.text = percent


## Width the seed, name and country need.
func get_names_width() -> float:
	return _names.get_combined_minimum_size().x


## Width of all score columns.
func get_scores_width() -> float:
	return _score_columns.get_combined_minimum_size().x


func get_statistic_width() -> float:
	return _statistic.get_combined_minimum_size().x


## Places the scores behind names `names_width` wide, wiped away beyond `scores_shown`, and the
## statistic in the same place.
func lay_out(names_width: float, scores_shown: float, statistic_alpha: float) -> void:
	_content.position.x = names_width
	_scores.size.x = scores_shown
	_statistic.modulate.a = statistic_alpha
