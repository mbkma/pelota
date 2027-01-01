## How far a human player's rally shot may land off its aim (see HumanController). The error is
## made at the racket: an angle error across the flight (the farther the target, the wider it
## lands), a pace error along it and a net clearance error. Each is drawn inside the spread this
## resource works out, which the aim marker shows as an ellipse along the flight.
## What makes a groundstroke risky follows from what the ball allows (see BallLimits and spread_by).
## For the rest (see spread), and for what is natural to both:
## - Going against the natural direction. A ball is easiest sent back the way it came, pulled a
##   little across the body. Taking it early pulls it farther across, taking it late pushes it
##   out, and running carries it in the running direction. The farther the shot leaves that
##   direction (changing the direction of a crosscourt ball down the line), and the heavier the
##   incoming ball, the wider it spreads. A crosscourt rally ball stays the safe shot.
## - Hitting on the run.
## - Timing, and the player's precision (see precision_curve).
## A drop shot has its own, much smaller margins: touch (see touch_curve) decides it, and it gets
## harder from deep in the court, off a fast or heavy topspin ball and on the run. A cleanly
## timed drop shot of a player with fine touch is disguised: the AI reacts late to it.
## The court itself does the rest: crosscourt has the longer court and the lower net.
class_name ShotRisk
extends Resource

## What spreads a shot the most, for the feedback on a missed shot.
enum Cause {
	NONE,
	## Let go of the button too early or too late (see HumanShot)
	EARLY,
	LATE,
	DIRECTION_CHANGE,
	ON_THE_RUN,
	DROP_FROM_DEEP,
	DROP_OFF_PACE,
	## Beyond what the ball allows (see BallLimits)
	FORCED,
	DEEP_BALL,
	FAST_BALL,
	HIGH_BALL,
	LOW_BALL,
	TAKEN_EARLY,
}

## A factor at least this much above 1 counts as a cause of a miss.
const CAUSE_THRESHOLD: float = 0.25

@export_group("Rally")
## Angle error (degrees) across the flight of an average shot sent the natural way by a
## player with average precision.
@export var lateral_degrees: float = 1.5
## Pace error (m along the flight) of that shot.
@export var depth: float = 1.0
## Net clearance error (m): the shot may pass the net this much lower than planned.
@export var net: float = 0.3
## Spread at the worst timing (x) and cleanly timed (y)
@export var timing_factor: Vector2 = Vector2(2.6, 0.3)
## Spread by the player's precision in [0, 1] (shot control, mixed with the return and net game).
@export var precision_curve: Curve

@export_group("Natural direction")
## How far (degrees) a ball met at the standard contact goes across the body from the line it
## came along, and how much farther per unit of earliness (see ContactWindow): early pulls it
## across, late pushes it out.
@export var pull_degrees: float = 8.0
@export var pull_degrees_per_earliness: float = 20.0
## How far (degrees) running sideways at full speed carries the ball in the running direction.
@export var running_shift_degrees: float = 5.0
## Extra spread at `direction_reference_degrees` off the natural direction, for a ball arriving
## at heavy_ball_speed.x (x) and .y (y); it grows faster the farther the shot leaves it.
@export var direction_risk: Vector2 = Vector2(0.6, 1.5)
@export var direction_reference_degrees: float = 20.0
@export var direction_exponent: float = 1.5
## Share of the direction spread that also goes into the pace and net error.
@export var direction_depth_share: float = 0.4
## Speed (m/s) of an easy incoming ball (x) and of a heavy one (y).
@export var heavy_ball_speed: Vector2 = Vector2(10.0, 22.0)

@export_group("Running")
## Speed (m/s) of a player running flat out.
@export var running_speed: float = 5.0
## Extra spread hitting at full speed
@export var running_risk: float = 0.9

@export_group("Drop shot")
## Errors of a drop shot by an average toucher played from the service line off
## an easy ball.
@export var drop_lateral_degrees: float = 3.0
@export var drop_depth: float = 1.0
@export var drop_net: float = 0.35
## Spread by the player's touch in [0, 1].
@export var touch_curve: Curve
## Distance from the net (m) from which a drop shot gets harder (x) until the baseline (y), and
## its extra spread there.
@export var drop_distance: Vector2 = Vector2(6.0, 11.885)
@export var drop_distance_risk: float = 1.5
## Extra spread off a heavy incoming ball and off full topspin.
@export var drop_pace_risk: float = 1.2
@export var drop_topspin_risk: float = 0.6
## Its spread at the worst timing (x) and cleanly timed (y): even then touch decides it.
@export var drop_timing_factor: Vector2 = Vector2(2.6, 0.6)
## Seconds the AI reacts late to a cleanly timed drop shot of a player with touch_for_disguise.y
## and more; none below touch_for_disguise.x.
@export var drop_disguise_time: float = 0.25
@export var touch_for_disguise: Vector2 = Vector2(0.72, 0.9)

@export_group("Timing")
## Scale of the clean time (see HitFeel) by the player's timing in [0, 1].
@export var timing_window_curve: Curve


## What a shot is: where it is hit from and to, what comes in and how the player meets it.
class Shot:
	extends RefCounted
	## Contact point and target on the court
	var contact: Vector3
	var target: Vector3
	## Player's forward (toward the net) and right, horizontal
	var forward: Vector3
	var right: Vector3
	var player_velocity: Vector3
	var incoming_velocity: Vector3
	## Topspin of the incoming ball in [-1, 1]
	var incoming_topspin: float = 0.0
	var is_forehand: bool = true
	var is_left_handed: bool = false
	var is_drop: bool = false
	var earliness: float = ContactWindow.STANDARD
	## Timing quality in [0, 1]
	var timing: float = 0.0
	## Precision (rally shots) or touch (drop shots) in [0, 1]
	var skill: float = 0.5


## Region a shot may land in around its aim, and how much lower it may pass the net.
class Spread:
	extends RefCounted
	## Radius (m) across the flight
	var lateral: float = 0.0
	## Radius (m) along the flight
	var depth: float = 0.0
	## Most (m) the shot may pass the net lower than planned
	var net: float = 0.0
	## Direction of the flight on the ground
	var along: Vector3 = Vector3.FORWARD
	## What spreads the shot the most
	var cause: Cause = Cause.NONE
	## Whether it follows from how the shot fits the ball (see BallLimits)
	var is_read: bool = false

	func widen(factor: float) -> void:
		lateral *= factor
		depth *= factor
		net *= factor


## Spread of the volley, smash or drop shot `shot`.
func spread(shot: Shot) -> Spread:
	var result := Spread.new()
	var flight: Vector3 = shot.target - shot.contact
	flight.y = 0.0
	var distance: float = flight.length()
	if distance > 0.01:
		result.along = flight / distance

	var factors: Dictionary[Cause, float] = {}
	var pace: float = clampf(
		inverse_lerp(heavy_ball_speed.x, heavy_ball_speed.y, shot.incoming_velocity.length()),
		0.0,
		1.0
	)
	factors[Cause.DIRECTION_CHANGE] = _direction_factor(shot, result.along, pace)
	var run: float = clampf(
		Vector2(shot.player_velocity.x, shot.player_velocity.z).length() / running_speed, 0.0, 1.0
	)
	factors[Cause.ON_THE_RUN] = 1.0 + running_risk * run * run

	var base_lateral: float = lateral_degrees
	var base_depth: float = depth
	var base_net: float = net
	var skill_factor: float = precision_curve.sample(shot.skill)
	var by_timing: Vector2 = timing_factor
	if shot.is_drop:
		base_lateral = drop_lateral_degrees
		base_depth = drop_depth
		base_net = drop_net
		skill_factor = touch_curve.sample(shot.skill)
		by_timing = drop_timing_factor
		var deep: float = clampf(
			inverse_lerp(drop_distance.x, drop_distance.y, absf(shot.contact.z)), 0.0, 1.0
		)
		factors[Cause.DROP_FROM_DEEP] = 1.0 + drop_distance_risk * deep
		factors[Cause.DROP_OFF_PACE] = (
			(1.0 + drop_pace_risk * pace)
			* (1.0 + drop_topspin_risk * clampf(shot.incoming_topspin, 0.0, 1.0))
		)

	var common: float = skill_factor * lerpf(by_timing.x, by_timing.y, shot.timing)
	for cause in factors:
		if cause != Cause.DIRECTION_CHANGE:
			common *= factors[cause]
	var direction: float = factors[Cause.DIRECTION_CHANGE]
	var direction_depth: float = 1.0 + (direction - 1.0) * direction_depth_share
	var angle: float = deg_to_rad(minf(base_lateral * common * direction, 30.0))
	result.lateral = distance * tan(angle)
	result.depth = base_depth * common * direction_depth
	result.net = base_net * common * direction_depth
	result.cause = _main_cause(factors)
	return result


## Spread of `shot` times `factor`, whatever makes it risky.
func spread_by(shot: Shot, factor: float) -> Spread:
	var result := Spread.new()
	var flight: Vector3 = shot.target - shot.contact
	flight.y = 0.0
	if flight.length() > 0.01:
		result.along = flight.normalized()
	var common: float = precision_curve.sample(shot.skill) * factor
	result.lateral = flight.length() * tan(deg_to_rad(minf(lateral_degrees * common, 30.0)))
	result.depth = depth * common
	result.is_read = true
	return result


## Seconds the AI reacts late to a drop shot timed `timing` in [0, 1] by a player with `touch`.
func disguise_time(touch: float, timing: float) -> float:
	if timing < 1.0:
		return 0.0
	return (
		drop_disguise_time
		* clampf(inverse_lerp(touch_for_disguise.x, touch_for_disguise.y, touch), 0.0, 1.0)
	)


## Spread from leaving the natural direction of the shot (see the class description).
func _direction_factor(shot: Shot, along: Vector3, pace: float) -> float:
	var risk: float = lerpf(direction_risk.x, direction_risk.y, pace)
	var off: float = _off_natural(shot, along)
	return 1.0 + risk * pow(off / deg_to_rad(direction_reference_degrees), direction_exponent)


## Angle (rad) `shot` leaves its natural direction by
func off_natural(shot: Shot) -> float:
	var flight: Vector3 = shot.target - shot.contact
	flight.y = 0.0
	return _off_natural(shot, flight.normalized())


func _off_natural(shot: Shot, along: Vector3) -> float:
	var back: Vector3 = -shot.incoming_velocity
	back.y = 0.0
	var natural: float = _ground_angle(back, shot) if back.length() > 0.01 else 0.0
	# Across the body is to the left of a right-hander's forehand, to the right of its backhand.
	var across: float = -1.0 if shot.is_forehand != shot.is_left_handed else 1.0
	var pull: float = (
		pull_degrees + (shot.earliness - ContactWindow.STANDARD) * pull_degrees_per_earliness
	)
	natural += deg_to_rad(pull) * across
	var sideways: float = clampf(shot.player_velocity.dot(shot.right) / running_speed, -1.0, 1.0)
	natural += deg_to_rad(running_shift_degrees) * sideways

	return absf(angle_difference(natural, _ground_angle(along, shot)))


## Angle (rad) of `direction` on the ground from the player's forward, positive to its right.
static func _ground_angle(direction: Vector3, shot: Shot) -> float:
	return atan2(direction.dot(shot.right), direction.dot(shot.forward))


static func _main_cause(factors: Dictionary[Cause, float]) -> Cause:
	var cause: Cause = Cause.NONE
	var largest: float = CAUSE_THRESHOLD
	for candidate in factors:
		var extra: float = factors[candidate] - 1.0
		if extra > largest:
			cause = candidate
			largest = extra
	return cause
