## A situation a CPU player does not like: it misses more there and hits slower. The weak spots are
## the .tres files in weak_spots/; which ones a player has follows from its ratings and play style
## (see ScoutingReport), unless its play style names them.
class_name WeakSpot
extends Resource

enum Kind {
	FOREHAND,
	BACKHAND,
	HIGH_BALLS,
	LOW_BALLS,
	ON_THE_RUN,
	SHORT_BALLS,
	AT_THE_NET,
	SECOND_SERVE,
	RETURN,
	LONG_RALLIES,
	BIG_POINTS,
}

## Contact heights (m) from which a ball is uncomfortably high, and fully; the same for a low one
const HIGH_BALL: Vector2 = Vector2(1.15, 1.45)
const LOW_BALL: Vector2 = Vector2(0.65, 0.4)
## Stretch (see AiPointContext.stretch) from which the player is on the run, and fully
const RUN: Vector2 = Vector2(0.65, 1.0)
## Depth (m from the net) from which a ball lures the player forward, and fully
const SHORT_BALL: Vector2 = Vector2(8.5, 6.5)
## Shots of its own in a rally from which it is a long one, and fully
const LONG_RALLY: Vector2 = Vector2(3.0, 7.0)
## Pressure (see PlayerMentalState) from which it is a big point, and fully
const PRESSURE: Vector2 = Vector2(0.25, 0.55)

@export var kind: Kind = Kind.FOREHAND
## Where the player struggles, for the scouting report
@export var description: String = ""
## How to make use of it
@export var tip: String = ""
## How much more its shots scatter there (share), and the share of their pace they lose
@export_range(0.0, 1.5, 0.05) var error_growth: float = 0.5
@export_range(0.0, 0.5, 0.01) var pace_loss: float = 0.07


## How much the shot planned in `context` is played in this situation, in [0, 1].
func share(context: AiPointContext) -> float:
	if kind == Kind.BIG_POINTS:
		return _between(PRESSURE, context.player.mental_state.pressure)
	if context.is_serve:
		return 1.0 if kind == Kind.SECOND_SERVE and context.is_second_serve else 0.0
	if context.is_volley() or context.is_smash():
		return 1.0 if kind == Kind.AT_THE_NET else 0.0
	return _groundstroke_share(context)


func _groundstroke_share(context: AiPointContext) -> float:
	match kind:
		Kind.FOREHAND:
			return 1.0 if context.ball_side == AiPointContext.BallSide.FOREHAND else 0.0
		Kind.BACKHAND:
			return 1.0 if context.ball_side == AiPointContext.BallSide.BACKHAND else 0.0
		Kind.RETURN:
			return 1.0 if context.player.is_returning_serve() else 0.0
		_:
			return _circumstance_share(context)


func _circumstance_share(context: AiPointContext) -> float:
	var share_there: float = 0.0
	match kind:
		Kind.HIGH_BALLS:
			# The backhand suffers: a high forehand can still be hit down.
			if context.ball_side == AiPointContext.BallSide.BACKHAND:
				share_there = _between(HIGH_BALL, context.ball_position.y)
		Kind.LOW_BALLS:
			share_there = _between(LOW_BALL, context.ball_position.y)
		Kind.ON_THE_RUN:
			share_there = _between(RUN, context.stretch)
		Kind.SHORT_BALLS:
			share_there = _between(SHORT_BALL, absf(context.ball_position.z))
		Kind.LONG_RALLIES:
			share_there = _between(LONG_RALLY, context.shots_played)
	return share_there


static func _between(limits: Vector2, value: float) -> float:
	return clampf(inverse_lerp(limits.x, limits.y, value), 0.0, 1.0)
