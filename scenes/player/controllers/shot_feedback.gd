## Rating shown above a human player after its shot or serve (see ShotRatingLabel): the
## worse of timing and positioning decides it, and a poor rating names what went wrong. A rally
## shot that misses the opponent's court says how and why instead (e.g. "WIDE" and "CHANGED
## DIRECTION"). A well-hit shot lifts the player's confidence a little.
class_name ShotFeedback
extends RefCounted

enum Kind {
	SERVE,
	SHOT,
	## Played without a stroke button (see HumanController)
	REFLEX,
}

## Shot quality (worse of timing and positioning) for the ratings: a perfect rating takes perfect
## timing and the ball met in the racket's sweet spot.
const RATING_PERFECT: float = 1.0
const RATING_GREAT: float = 0.7
const RATING_GOOD: float = 0.4
const RATING_COLOR_PERFECT := Palette.AMBER
const RATING_COLOR_GREAT := Palette.TEAL_LIGHT
const RATING_COLOR_GOOD := Palette.CREAM
const RATING_COLOR_BAD := Palette.RED_LIGHT
## What a missed shot names as having gone wrong, by the main cause of its spread; without one it
## was aimed too close to the lines or too low over the net.
const MISS_CAUSE_TEXT: Dictionary[ShotRisk.Cause, String] = {
	ShotRisk.Cause.TIMING: "MISTIMED",
	ShotRisk.Cause.DIRECTION_CHANGE: "CHANGED DIRECTION",
	ShotRisk.Cause.ON_THE_RUN: "ON THE RUN",
	ShotRisk.Cause.PACE: "TOO MUCH PACE",
	ShotRisk.Cause.DROP_FROM_DEEP: "DROP SHOT FROM DEEP",
	ShotRisk.Cause.DROP_OFF_PACE: "DROP SHOT OFF PACE",
	ShotRisk.Cause.FORCED: "FORCED",
	ShotRisk.Cause.DEEP_BALL: "TOO MUCH FOR A DEEP BALL",
	ShotRisk.Cause.FAST_BALL: "TOO MUCH FOR A FAST BALL",
	ShotRisk.Cause.HIGH_BALL: "TOO MUCH FOR A HIGH BALL",
	ShotRisk.Cause.LOW_BALL: "TOO MUCH FOR A LOW BALL",
	ShotRisk.Cause.TAKEN_EARLY: "TAKEN TOO EARLY",
	ShotRisk.Cause.DECIDED_LATE: "DECIDED TOO LATE",
}


## Shows the rating of the ball `player` just hit with a stroke of `kind`, timed with `timing`
## in [0, 1] (null if it was not timed) and spread by `spread` (null without one).
static func show(player: Player, kind: Kind, timing: Variant, spread: ShotRisk.Spread) -> void:
	var timed: bool = timing != null
	var timing_quality: float = timing if timed else 0.0
	var positioning: float = player.last_positioning_quality
	var quality: float = minf(timing_quality, positioning)
	player.mental_state.on_stroke(quality)
	var miss: String = "" if kind == Kind.SERVE else predicted_miss(player)
	var rating: String = TranslationServer.translate("PERFECT!")
	var color: Color = RATING_COLOR_PERFECT
	if not miss.is_empty():
		rating = (
			"%s\n%s"
			% [
				TranslationServer.translate(miss),
				(
					TranslationServer.translate("WIND")
					if _is_blown_out(player)
					else _miss_cause(miss, kind, timed, positioning, spread)
				)
			]
		)
		color = RATING_COLOR_BAD
		quality = 0.0
	elif kind == Kind.REFLEX:
		rating = TranslationServer.translate("REFLEX")
		color = RATING_COLOR_BAD
	elif quality >= RATING_PERFECT:
		pass
	elif quality >= RATING_GREAT:
		rating = TranslationServer.translate("GREAT")
		color = RATING_COLOR_GREAT
	elif quality >= RATING_GOOD:
		rating = TranslationServer.translate("GOOD")
		color = RATING_COLOR_GOOD
	elif spread and spread.is_read and spread.cause != ShotRisk.Cause.NONE:
		rating = TranslationServer.translate(MISS_CAUSE_TEXT[spread.cause])
		color = RATING_COLOR_BAD
	else:
		rating = _weakness(kind, timed, timing_quality, positioning)
		color = RATING_COLOR_BAD
	player.shot_rating_label.show_rating(rating, color)
	player.shot_rated.emit(rating, quality)


## What went wrong with a shot rated less than good
static func _weakness(kind: Kind, timed: bool, timing_quality: float, positioning: float) -> String:
	if positioning < timing_quality:
		return TranslationServer.translate("OUT OF POSITION")
	if timed:
		return TranslationServer.translate("EARLY")
	return (
		TranslationServer.translate("MISTIMED")
		if kind == Kind.SERVE
		else TranslationServer.translate("LATE")
	)


## How the ball `player` just hit misses the opponent's court ("NET", "WIDE" or "LONG") by its
## predicted flight; empty if it lands in.
static func predicted_miss(player: Player) -> String:
	var own_side: float = signf(player.global_position.z)
	for step in player.ball.predict_trajectory():
		if step.bounces == 0:
			continue
		if signf(step.point.z) == own_side:
			return "NET"
		if absf(step.point.x) > GameConstants.COURT_WIDTH_HALF + Ball.RADIUS:
			return "WIDE"
		if absf(step.point.z) > GameConstants.COURT_LENGTH_HALF + Ball.RADIUS:
			return "LONG"
		return ""
	return ""


## Whether the ball `player` just hit, which misses, would have been in without the wind.
static func _is_blown_out(player: Player) -> bool:
	var target: Vector3 = player.queued_stroke.stroke_target
	return (
		not MatchConditions.current.is_calm()
		and predicted_miss(player) != "NET"
		and not MissMargin.is_out(target, player.global_position, false)
	)


## What made a shot `miss` (see predicted_miss).
static func _miss_cause(
	miss: String, kind: Kind, timed: bool, positioning: float, spread: ShotRisk.Spread
) -> String:
	if kind == Kind.REFLEX:
		return TranslationServer.translate("REFLEX")
	if not timed:
		return TranslationServer.translate("LATE")
	if positioning < RATING_GOOD:
		return TranslationServer.translate("OUT OF POSITION")
	if spread and spread.cause in MISS_CAUSE_TEXT:
		return TranslationServer.translate(MISS_CAUSE_TEXT[spread.cause])
	return (
		TranslationServer.translate("TOO LOW")
		if miss == "NET"
		else TranslationServer.translate("TOO CLOSE TO THE LINE")
	)
