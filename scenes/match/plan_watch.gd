## Watches in a match of a season whether the player follows the plan for it (see Playbook): the
## more often, the better they play.
class_name PlanWatch
extends Node

## Latest points that count, and the fewest they are measured by
const POINTS: int = 8
const FEWEST_POINTS: int = 3
## Most shots of the player in a short point, and the fewest shots of a rally a pattern needs
const SHORT_POINT_SHOTS: int = 3
const PATTERN_SHOTS: int = 2
## Distance (m) from the net from which the player is at it
const NET_DISTANCE: float = 5.5

@export var match_manager: MatchManager
@export var note: PlanNote

var _plan: Tactic
## Stat points the plan is worth, followed all the time
var _bonus: float = 0.0
## Whether the plan was followed, for each of the latest points it could have been
var _followed: Array[bool] = []
## The point being played: where the serve went (-1 for none), where the shots landed (x, toward the
## opponent's forehand), whether there was a drop shot and whether the player was at the net
var _serve_spot: int = -1
var _shots: Array[float] = []
var _has_dropped: bool = false
var _was_at_net: bool = false


func _ready() -> void:
	var season: Season = GlobalGameData.season
	if season and season.tournament:
		_plan = season.career.playbook.plan
	set_physics_process(_plan != null)
	if not _plan:
		return
	_bonus = season.career.playbook.bonus(season, _plan, match_manager.player1.player_data)
	match_manager.player0.ball_hit.connect(_on_ball_hit)
	match_manager.point_played.connect(_on_point_played)


func _physics_process(_delta: float) -> void:
	if match_manager.is_ball_in_play() and match_manager.match_data.rally_length > 1:
		var distance: float = absf(match_manager.player0.global_position.z)
		_was_at_net = _was_at_net or distance < NET_DISTANCE


## How well the plan has been followed lately, in [0, 1].
func share() -> float:
	if _followed.is_empty():
		return 0.0
	var often: float = float(_followed.count(true)) / maxi(_followed.size(), FEWEST_POINTS)
	return minf(often / _plan.full_share, 1.0)


func _on_ball_hit() -> void:
	var player: Player = match_manager.player0
	if not match_manager.is_ball_in_play() or player.ball != match_manager.ball:
		return
	var stroke: Stroke = player.queued_stroke
	var landing: Variant = player.ball.landing_point()
	if landing == null:
		return
	if stroke.stroke_type == Stroke.StrokeType.SERVE:
		_serve_spot = OpponentMemory.serve_spot_at(landing.x)
		return
	_has_dropped = _has_dropped or stroke.is_drop()
	_shots.append(landing.x * signf(match_manager.player1.model.forehand_direction().x))


func _on_point_played(report: PointReport) -> void:
	if _could_follow(report):
		_followed.append(_has_followed(report))
		if _followed.size() > POINTS:
			_followed.pop_front()
		var worth: float = _bonus * share()
		match_manager.player0.stats.extra_form = worth
		note.show_share(tr(_plan.display_name), share(), worth, _followed[-1])
	_serve_spot = -1
	_shots.clear()
	_has_dropped = false
	_was_at_net = false


## Whether the point gave the player the chance to do what the plan says.
func _could_follow(report: PointReport) -> bool:
	match _plan.kind:
		Tactic.Kind.SERVE_WIDE, Tactic.Kind.SERVE_DOWN_THE_T:
			return report.server == 0 and _serve_spot >= 0
		Tactic.Kind.PLAY_THE_BACKHAND, Tactic.Kind.PLAY_THE_FOREHAND:
			return not _shots.is_empty()
		Tactic.Kind.SHORT_POINTS:
			return report.rally_length > 1
	return _shots.size() >= PATTERN_SHOTS


func _has_followed(report: PointReport) -> bool:
	var checks: Dictionary[Tactic.Kind, bool] = {
		Tactic.Kind.SERVE_WIDE: _serve_spot == OpponentMemory.ServeSpot.WIDE,
		Tactic.Kind.SERVE_DOWN_THE_T: _serve_spot == OpponentMemory.ServeSpot.T,
		Tactic.Kind.PLAY_THE_BACKHAND: _shots_to(-1.0) * 2 >= _shots.size(),
		Tactic.Kind.PLAY_THE_FOREHAND: _shots_to(1.0) * 2 >= _shots.size(),
		Tactic.Kind.COME_TO_THE_NET: _was_at_net,
		Tactic.Kind.DROP_SHOTS: _has_dropped,
		Tactic.Kind.MAKE_THEM_RUN: _changes_of_side() * 2 >= _shots.size() - 1,
		Tactic.Kind.SHORT_POINTS: _shots.size() + int(report.server == 0) <= SHORT_POINT_SHOTS,
	}
	return checks[_plan.kind]


func _shots_to(side: float) -> int:
	return _shots.filter(func(x: float) -> bool: return x * side > 0.0).size()


func _changes_of_side() -> int:
	var changes: int = 0
	for i in range(1, _shots.size()):
		changes += int(_shots[i] * _shots[i - 1] < 0.0)
	return changes
