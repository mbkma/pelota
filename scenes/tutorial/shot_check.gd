## What makes a shot or a serve good or bad (see TutorialLesson.checks): the tutorial shows after
## every ball which of it was right, and the coach says what was not.
class_name ShotCheck
extends RefCounted

enum Kind {
	## The button was let go at the right moment
	TIMING,
	## The player stood well to the ball instead of hitting it on the run
	POSITION,
	## The shot did not ask for more than the ball allows
	FITTING,
	## The ball went back the way it came or cross court, not down the line
	DIRECTION,
	## The serve was in
	SERVE_IN,
	## The serve landed near one of the lines at the side
	SERVE_PLACED,
}

const TEXTS: Dictionary[Kind, String] = {
	Kind.TIMING: "Well timed",
	Kind.POSITION: "In position",
	Kind.FITTING: "Right for this ball",
	Kind.DIRECTION: "Safe direction",
	Kind.SERVE_IN: "In the box",
	Kind.SERVE_PLACED: "Close to a line",
}
## What the coach says when the timing was not right (see CoachVoice), and the rest
const EARLY_LINE: StringName = &"released_early"
const LATE_LINE: StringName = &"released_late"
const LINES: Dictionary[Kind, StringName] = {
	Kind.POSITION: &"on_the_run",
	Kind.FITTING: &"too_much",
	Kind.DIRECTION: &"changed_direction",
	Kind.SERVE_IN: &"serve_out",
	Kind.SERVE_PLACED: &"serve_middle",
}
## Largest error of the timing (see Stroke) of a well timed shot
const MOST_MISTIMED: float = 0.3
## Fastest (m/s) a player in position still moves as it hits, and least it meets the ball well (see
## ContactQuality)
const STANDING_SPEED: float = 2.5
const GOOD_POSITION: float = 0.5
## Most a shot may be strained (see Stroke)
const MOST_STRAIN: float = 0.25
## Farthest (m) from a line at the side a serve is close to it: a box is 4.1 m wide
const SERVE_LINE_DISTANCE: float = 1.3


## Whether `stroke`, just played by `player`, was right in `kind` (not for the kinds of a serve).
static func passes(kind: Kind, player: Player, stroke: Stroke) -> bool:
	match kind:
		Kind.TIMING:
			return absf(stroke.timing) <= MOST_MISTIMED and not stroke.is_blocked
		Kind.POSITION:
			var run := Vector2(player.velocity.x, player.velocity.z)
			return (
				run.length() <= STANDING_SPEED and player.last_positioning_quality >= GOOD_POSITION
			)
		Kind.DIRECTION:
			return stroke.risk_cause != ShotRisk.Cause.DIRECTION_CHANGE
		Kind.FITTING:
			# What the player mistimed or did on the run, or aimed elsewhere, is named for itself.
			return (
				stroke.strain <= MOST_STRAIN
				or (
					stroke.risk_cause
					in [
						ShotRisk.Cause.EARLY,
						ShotRisk.Cause.LATE,
						ShotRisk.Cause.ON_THE_RUN,
						ShotRisk.Cause.DIRECTION_CHANGE
					]
				)
			)
	return true


## What the coach says about `stroke`, which was not right in `kind`.
static func line_for(kind: Kind, stroke: Stroke) -> StringName:
	if kind == Kind.TIMING:
		return EARLY_LINE if stroke.timing < 0.0 else LATE_LINE
	return LINES[kind]


## Whether a serve that landed at `landing` is close to the middle line or to the sideline.
static func is_serve_placed(landing: Vector3) -> bool:
	var across: float = absf(landing.x)
	return minf(across, absf(GameConstants.COURT_WIDTH_HALF - across)) <= SERVE_LINE_DISTANCE
