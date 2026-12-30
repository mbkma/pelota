## Watches a match and notes what the players do again and again (see MatchTendencies), and knows
## whom there is to scout: the CPU opponent of a single human player.
class_name MatchScout
extends Node

@export var match_manager: MatchManager

## Whether the last rally shot of each player was a forehand; null for a serve or none
var _last_forehand: Array[Variant] = [null, null]
var _last_hitter: int = -1


func _ready() -> void:
	match_manager.player0.ball_hit.connect(_on_ball_hit.bind(0))
	match_manager.player1.ball_hit.connect(_on_ball_hit.bind(1))
	match_manager.point_played.connect(_on_point_played)


## The player worth a scouting report, null in a match without exactly one human.
func scouted_player() -> Player:
	if match_manager.online.is_active:
		return null
	var is_first_human: bool = GlobalGameData.is_human_controlled(0)
	if is_first_human == GlobalGameData.is_human_controlled(1):
		return null
	return match_manager.player1 if is_first_human else match_manager.player0


## What stood out about `player` in this match, a sentence each.
func findings(player: Player) -> PackedStringArray:
	var index: int = match_manager.get_player_index(player)
	var data: MatchData = match_manager.match_data
	return data.tendencies[index].findings(data.statistics[index])


func _on_ball_hit(index: int) -> void:
	var player: Player = match_manager.get_player(index)
	if not match_manager.is_ball_in_play() or player.ball != match_manager.ball:
		return
	_last_hitter = index
	var stroke: Stroke = player.queued_stroke
	var is_serve: bool = stroke.stroke_type == Stroke.StrokeType.SERVE
	_last_forehand[index] = null if is_serve else stroke.is_forehand()
	var landing: Variant = player.ball.landing_point()
	if landing == null or signf(landing.z) == signf(player.global_position.z):
		return
	var tendencies: MatchTendencies = match_manager.match_data.tendencies[index]
	if is_serve:
		tendencies.add_serve(
			match_manager.match_data.score.is_deuce_court(), OpponentMemory.serve_spot_at(landing.x)
		)
		return
	if stroke.is_volley() or stroke.is_lob() or absf(landing.x) < AiController.MIDDLE_WIDTH:
		return
	var is_cross: bool = signf(landing.x) != signf(player.ball.global_position.x)
	tendencies.add_shot(stroke.is_forehand(), is_cross)


func _on_point_played(report: PointReport) -> void:
	var is_miss: bool = report.ending in [PointReport.Ending.OUT, PointReport.Ending.NET]
	if is_miss and _last_hitter == 1 - report.winner and _last_forehand[_last_hitter] != null:
		match_manager.match_data.tendencies[_last_hitter].add_error(_last_forehand[_last_hitter])
	_last_hitter = -1
	_last_forehand = [null, null]
