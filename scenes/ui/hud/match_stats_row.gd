## A row of the match statistics (see MatchStatsPanel): the statistic's name between the values of
## both players.
class_name MatchStatsRow
extends HBoxContainer

@onready var _player1_value: Label = %Player1Value
@onready var _statistic_name: Label = %StatisticName
@onready var _player2_value: Label = %Player2Value


func show_values(statistic_name: String, player1_value: String, player2_value: String) -> void:
	_statistic_name.text = statistic_name
	_player1_value.text = player1_value
	_player2_value.text = player2_value
