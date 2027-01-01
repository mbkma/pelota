## Lets the crowd follow the match: it applauds a point the louder the more exciting it was (see
## PointReport.excitement), groans at mistakes, marvels at great gets and balls on the line, gasps
## when a ball clips the net cord, settles down for every serve, goes quiet before a big one and
## murmurs louder in a long rally. It has a favorite: a player of the home country, otherwise rather
## the better known one, and it takes to a player who is behind.
class_name CrowdDirector
extends Node

@export var match_manager: MatchManager
@export var crowd: Crowd
@export_group("Favorite")
## Country (see PlayerData.country_code) whose players the crowd is for
@export var home_country_code: String = "USA"
## Support for a player of the home country, for one far better ranked, and for one far behind
@export_range(0.0, 1.0, 0.05) var home_support: float = 0.6
@export_range(0.0, 1.0, 0.05) var rank_support: float = 0.25
@export_range(0.0, 1.0, 0.05) var underdog_support: float = 0.4
## How much more exciting a point won by the clear favorite is
@export_range(0.0, 0.5, 0.01) var favorite_excitement: float = 0.15
@export_group("Rally")
## A ball landing in at most this far from a line, faster than this, is marveled at.
@export_range(0.0, 0.5, 0.01, "suffix:m") var line_margin: float = 0.08
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var line_speed: float = 17.0
## So is a ball the player had to stretch this far for, or run for this fast.
@export_range(0.0, 1.0, 0.05, "suffix:m") var great_reach: float = 0.35
@export_range(0.0, 8.0, 0.1, "suffix:m/s") var great_run: float = 4.6
@export_range(0.0, 1.0, 0.05) var marvel_chance: float = 0.6
## Shots of a rally from which the crowd murmurs louder, and at which it is loudest
@export var tension_shots: Vector2i = Vector2i(6, 16)
## Shortest time between two reactions during a rally
@export_range(0.0, 10.0, 0.1, "suffix:s") var reaction_pause: float = 3.5
@export_group("Points")
## Chance that the crowd asks for silence before a break, set or match point (a set or match point
## twice as often)
@export_range(0.0, 1.0, 0.05) var shush_chance: float = 0.4
## Seconds the applause waits after a groan
@export_range(0.0, 3.0, 0.1, "suffix:s") var applause_after_groan: float = 0.9

var _since_reaction: float = INF


func _ready() -> void:
	match_manager.active_ball_changed.connect(_on_active_ball_changed)
	match_manager.point_played.connect(_on_point_played)
	for player: Player in [match_manager.player0, match_manager.player1]:
		player.ball_hit.connect(_on_player_ball_hit.bind(player))
		player.get_lifecycle_bus().serve_requested.connect(_on_serve_requested.unbind(1))


func _process(delta: float) -> void:
	_since_reaction += delta


## How much the crowd is for player `index` rather than the other one, in [-1, 1].
func support_for(index: int) -> float:
	var player: PlayerData = match_manager.get_player(index).player_data
	var opponent: PlayerData = match_manager.get_player(1 - index).player_data
	var support: float = home_support * (_is_home(player) - _is_home(opponent))
	var rank: int = GlobalGameData.rank_of(player)
	var opponent_rank: int = GlobalGameData.rank_of(opponent)
	if rank > 0 and opponent_rank > 0:
		# A tenth of the other one's rank makes a far better known player.
		var fame: float = log(float(opponent_rank) / rank) / log(10.0)
		support += rank_support * clampf(fame, -1.0, 1.0)
	support -= underdog_support * match_manager.match_data.score.standing(index)
	return clampf(support, -1.0, 1.0)


func _is_home(player: PlayerData) -> float:
	var tournament: Tournament = GlobalGameData.tournament
	var home: String = tournament.info.country_code if tournament else home_country_code
	return float(player.country_code == home)


func _on_active_ball_changed(ball: Ball) -> void:
	if ball:
		ball.on_ground.connect(_on_ball_on_ground.bind(ball))
		ball.on_net_cord.connect(_on_ball_on_net_cord)


## The crowd settles down for a serve, and is quiet for one that decides something.
func _on_serve_requested() -> void:
	if match_manager.current_state == MatchManager.MatchState.NOT_STARTED:
		return
	var score: Score = match_manager.match_data.score
	var importance: int = maxi(score.point_importance(0), score.point_importance(1))
	if importance < Score.PointImportance.BREAK:
		crowd.settle()
		return
	var chance: float = shush_chance
	if importance >= Score.PointImportance.SET:
		chance *= 2.0
	crowd.hush(randf() < chance)


func _on_player_ball_hit(player: Player) -> void:
	if not match_manager.is_ball_in_play():
		return
	var shots: int = match_manager.match_data.rally_length
	var tension: float = clampf(
		inverse_lerp(tension_shots.x, tension_shots.y, float(shots)), 0.0, 1.0
	)
	crowd.build_tension(tension)
	var speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	if shots > 1 and (player.model.get_reach().length() > great_reach or speed > great_run):
		_marvel(0.35 + 0.4 * tension)


func _on_ball_on_ground(ball: Ball) -> void:
	if match_manager.current_state != MatchManager.MatchState.PLAY:
		return
	var margin: float = minf(
		GameConstants.COURT_WIDTH_HALF - absf(ball.position.x),
		GameConstants.COURT_LENGTH_HALF - absf(ball.position.z)
	)
	if margin < line_margin and ball.impact.length() > line_speed:
		_marvel(0.45)


func _on_ball_on_net_cord() -> void:
	if match_manager.current_state == MatchManager.MatchState.PLAY and _may_react():
		crowd.gasp(0.7)


func _marvel(strength: float) -> void:
	if randf() < marvel_chance and _may_react():
		crowd.marvel(strength)


## Whether the last reaction is long enough ago; the next one counts from now on.
func _may_react() -> bool:
	if _since_reaction < reaction_pause:
		return false
	_since_reaction = 0.0
	return true


func _on_point_played(report: PointReport) -> void:
	crowd.calm_down()
	var support: float = support_for(report.winner)
	var excitement: float = clampf(report.excitement() + favorite_excitement * support, 0.0, 1.0)
	var groan: float = _groan_strength(report, -support)
	if groan > 0.0:
		crowd.groan(groan)
		await get_tree().create_timer(applause_after_groan, false).timeout
	crowd.cheer(excitement)


## How loud (0 to 1) the crowd groans at the mistake that ended the point, 0 for not at all;
## `support` is for the player who made it.
func _groan_strength(report: PointReport, support: float) -> float:
	if not report.is_error() or report.match_ended:
		return 0.0
	var strength: float = 0.5 * support
	if report.ending == PointReport.Ending.DOUBLE_FAULT:
		strength += 0.5
	if report.importance >= Score.PointImportance.BREAK:
		strength += 0.25
	strength += (
		0.2 * clampf(inverse_lerp(tension_shots.x, tension_shots.y, report.rally_length), 0.0, 1.0)
	)
	return strength if strength > 0.25 else 0.0
