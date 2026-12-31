## What a CPU player learns about its opponent during a match: where it serves and hits to, which
## side it makes its mistakes on, and which of the CPU's own shots have won points. Older points
## count less and less, so that a new habit is noticed.
class_name OpponentMemory
extends RefCounted

## Where a serve goes in the service box
enum ServeSpot { T, BODY, WIDE }

## Distance from the middle (share of the half width of the court) up to which a serve goes down the
## T and at the body
const SERVE_SPOT_LIMITS: Vector2 = Vector2(0.33, 0.62)
## Share the past keeps with each new serve or shot seen
const DECAY: float = 0.88
## Share of the serves or shots going the same way from which that is a habit, and from which a
## certain one; and how many have to be seen for it to count in full
const HABIT: Vector2 = Vector2(0.42, 0.8)
const HABIT_SAMPLES: float = 4.0
## How much more a skill on one side than on the other says about the weaker side, before the match
## shows it
const SKILL_WEIGHT: float = 2.5
## The same for a side known to be a weak spot of the opponent (see WeakSpot)
const WEAK_SPOT_WEIGHT: float = 0.6
## How much a mistake or a winner on one side says about it
const RESULT_WEIGHT: float = 0.12
## Shots of a point the result is put down to: the last ones
const DECIDING_SHOTS: int = 2
## Points assumed for every pattern before it has been played: half of them won
const PATTERN_PRIOR: float = 3.0
## Factor of a pattern that always loses and of one that always wins
const PATTERN_FACTOR: Vector2 = Vector2(0.4, 1.8)
## Weight of the last shot in the share of high ones, and the shares from which on the next high
## ball is expected, and from which on surely: about the third and the fifth in a row
const HIGH_BALL_WEIGHT: float = 0.35
const HIGH_BALL_HABIT: Vector2 = Vector2(0.5, 0.82)

## Serves seen per side of the court served from (1: the deuce side, -1: the ad side) and ServeSpot
var _serves: Dictionary[int, PackedFloat32Array] = {}
## Shots seen per side they were hit on: cross court and down the line
var _shots: Dictionary[AiPointContext.BallSide, PackedFloat32Array] = {}
## How much weaker the backhand is than the forehand, in [-1, 1], from the match
var _backhand_weakness: float = 0.0
## Points won and played per pattern (see note_pattern)
var _patterns: Dictionary[StringName, Vector2] = {}
## Patterns of the current point
var _point_patterns: Array[StringName] = []
## Share of the last shots that were played high and safe
var _high_share: float = 0.0
var _last_was_high: bool = false
## Side of the opponent the last shot went to; null before the first
var _side_played: Variant = null


static func serve_spot_at(landing_x: float) -> ServeSpot:
	var share: float = absf(landing_x) / GameConstants.COURT_WIDTH_HALF
	if share < SERVE_SPOT_LIMITS.x:
		return ServeSpot.T
	return ServeSpot.BODY if share < SERVE_SPOT_LIMITS.y else ServeSpot.WIDE


func see_serve(from_side: int, spot: ServeSpot) -> void:
	_count(_serves, from_side, spot, ServeSpot.size())


## How surely the next serve from `from_side` goes to `spot`, in [0, 1]: 0 without a habit.
func serve_habit(from_side: int, spot: ServeSpot) -> float:
	return _habit(_serves, from_side, spot)


## The opponent hit a shot on its side `ball_side`, cross court or down the line.
func see_shot(ball_side: AiPointContext.BallSide, is_cross: bool) -> void:
	_count(_shots, ball_side, 0 if is_cross else 1, 2)


## How surely the opponent goes cross court (positive) or down the line (negative) from its side
## `ball_side`, in [-1, 1].
func cross_habit(ball_side: AiPointContext.BallSide) -> float:
	# Cross court is the usual shot: only more of it than usual is a habit.
	return _habit(_shots, ball_side, 0) * 0.5 - _habit(_shots, ball_side, 1)


## The opponent played a shot high over the net (see Stroke.Choice), or not.
func see_height(is_high: bool) -> void:
	_last_was_high = is_high
	_high_share = lerpf(_high_share, 1.0 if is_high else 0.0, HIGH_BALL_WEIGHT)


## How surely the player waited for the high ball coming in, in [0, 1]; 0 for any other ball. One
## high ball is a good defense, but whoever plays nothing else lets the player step in and take it
## before it kicks up.
func expected_high_ball() -> float:
	if not _last_was_high:
		return 0.0
	return clampf(inverse_lerp(HIGH_BALL_HABIT.x, HIGH_BALL_HABIT.y, _high_share), 0.0, 1.0)


## A shot of the player's own was played to the side `ball_side` of the opponent as `pattern`.
func note_pattern(pattern: StringName, ball_side: AiPointContext.BallSide) -> void:
	_point_patterns.append(pattern)
	_side_played = ball_side


## The point is over: `won` by the player itself, by a mistake of the loser or not.
func note_point(won: bool) -> void:
	for pattern in _point_patterns.slice(-DECIDING_SHOTS):
		var record: Vector2 = _patterns.get(pattern, Vector2.ZERO)
		_patterns[pattern] = record * DECAY + Vector2(1.0 if won else 0.0, 1.0)
	if _side_played != null:
		var on_backhand: float = 1.0 if _side_played == AiPointContext.BallSide.BACKHAND else -1.0
		_backhand_weakness += RESULT_WEIGHT * on_backhand * (1.0 if won else -1.0)
		_backhand_weakness = clampf(_backhand_weakness, -1.0, 1.0)
	_point_patterns.clear()
	_side_played = null


## Factor of the chance to play `pattern` again: above 1 if it has won points.
func pattern_factor(pattern: StringName) -> float:
	var record: Vector2 = _patterns.get(pattern, Vector2.ZERO)
	var won_share: float = (record.x + PATTERN_PRIOR * 0.5) / (record.y + PATTERN_PRIOR)
	if won_share < 0.5:
		return lerpf(PATTERN_FACTOR.x, 1.0, won_share * 2.0)
	return lerpf(1.0, PATTERN_FACTOR.y, won_share * 2.0 - 1.0)


## How much weaker the side `ball_side` of `opponent` is than its other one, in [-1, 1].
func weakness(opponent: Player, ball_side: AiPointContext.BallSide) -> float:
	var by_skill: float = (
		(opponent.stats.shot_side_skill01(false) - opponent.stats.shot_side_skill01(true))
		* SKILL_WEIGHT
	)
	var report: ScoutingReport = ScoutingReport.of(opponent.player_data)
	if report.has_weak_spot(WeakSpot.Kind.BACKHAND):
		by_skill += WEAK_SPOT_WEIGHT
	if report.has_weak_spot(WeakSpot.Kind.FOREHAND):
		by_skill -= WEAK_SPOT_WEIGHT
	var backhand: float = clampf(by_skill + _backhand_weakness, -1.0, 1.0)
	return backhand if ball_side == AiPointContext.BallSide.BACKHAND else -backhand


static func _count(counts: Dictionary, key: int, index: int, size: int) -> void:
	var seen := PackedFloat32Array()
	seen.resize(size)
	seen = counts.get(key, seen)
	for i in size:
		seen[i] *= DECAY
	seen[index] += 1.0
	counts[key] = seen


static func _habit(counts: Dictionary, key: int, index: int) -> float:
	if key not in counts:
		return 0.0
	var total: float = 0.0
	for count: float in counts[key]:
		total += count
	var share: float = counts[key][index] / total
	return (
		clampf(inverse_lerp(HABIT.x, HABIT.y, share), 0.0, 1.0) * minf(total / HABIT_SAMPLES, 1.0)
	)
