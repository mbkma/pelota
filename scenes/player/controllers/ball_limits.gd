## How much a player can do with an incoming ball, and how much a shot asks for. Both are numbers
## from 0 to about 1: a shot within the limit of the ball is reliable, the farther it goes beyond
## it the more it scatters and the more often it ends in the net (see ReadShot for how a human
## chooses its shot, and ShotPlanner for the CPU, who follows the same limits).
## The limit of a neutral rally ball is `neutral_limit`: enough to rally cross court, not for a
## winner. A sit-up ball (slow, short and at least at the height of the net) raises it. Pace,
## depth, a ball kicking up over the shoulder behind the baseline, a low one, hitting on the run and
## deciding late lower it.
## What a shot asks for follows from the choice (high and heavy asks for least, an attack for most)
## and from how far it leaves the natural direction of the ball (see ShotRisk).
class_name BallLimits
extends Resource

## What kind of ball it is: what helps or hampers the player most
enum Kind {
	NEUTRAL,
	SIT_UP,
	DEEP,
	FAST,
	KICKING,
	LOW,
	EARLY,
	RUNNING,
	LATE_DECISION,
}

## A hardship has to take at least this much off the limit to name the ball.
const KIND_THRESHOLD: float = 0.08

@export_group("Limit of the ball")
@export_range(0.0, 1.0, 0.01) var neutral_limit: float = 0.5
## What a full sit-up ball adds
@export_range(0.0, 1.0, 0.01) var sit_up_gain: float = 0.65
## What each hardship takes away at its worst. A deep ball takes `deep_slow_share` of it when it is
## slow.
@export_range(0.0, 1.0, 0.01) var deep_cost: float = 0.36
@export_range(0.0, 1.0, 0.01) var deep_slow_share: float = 0.6
@export_range(0.0, 1.0, 0.01) var pace_cost: float = 0.22
@export_range(0.0, 1.0, 0.01) var kick_cost: float = 0.35
@export_range(0.0, 1.0, 0.01) var low_cost: float = 0.32
@export_range(0.0, 1.0, 0.01) var early_cost: float = 0.1
@export_range(0.0, 1.0, 0.01) var running_cost: float = 0.5
## Share of it a ball met far out wide takes even from a player who got there in time
@export_range(0.0, 1.0, 0.01) var wide_share: float = 0.6
@export_range(0.0, 1.0, 0.01) var late_decision_cost: float = 0.3
## Gained or lost per point of the stroke's skill (0 to 1) above or below the average
@export_range(0.0, 2.0, 0.01) var skill_gain: float = 0.7
@export_range(0.0, 1.0, 0.01) var average_skill: float = 0.8

@export_group("When a ball is")
## Speed along the ground at contact from which a ball is fast, and from which fully
@export_custom(PROPERTY_HINT_NONE, "suffix:m/s") var fast_speed := Vector2(11.0, 17.0)
## The same up to which it is slow: not at all (x) and fully (y)
@export_custom(PROPERTY_HINT_NONE, "suffix:m/s") var slow_speed := Vector2(14.0, 8.5)
## Distance of the contact from the net from which on a ball is short, and from which fully
@export_custom(PROPERTY_HINT_NONE, "suffix:m") var short_depth := Vector2(12.5, 9.5)
## Contact height from which on a ball can be hit down into the court, and from which fully
@export_custom(PROPERTY_HINT_NONE, "suffix:m") var sit_up_height := Vector2(0.6, 1.0)
## Contact height from which on a ball kicks up over the strike zone, and from which fully, for a
## player this far from the net (from the first to the second distance)
@export_custom(PROPERTY_HINT_NONE, "suffix:m") var kick_height := Vector2(1.2, 1.6)
@export_custom(PROPERTY_HINT_NONE, "suffix:m") var kick_depth := Vector2(10.5, 12.0)
## Contact height below which a ball is low, and below which fully
@export_custom(PROPERTY_HINT_NONE, "suffix:m") var low_height := Vector2(0.75, 0.4)
## Distance of the contact from the middle from which on a ball is wide, and from which fully
@export_custom(PROPERTY_HINT_NONE, "suffix:m") var wide_distance := Vector2(3.4, 4.8)
## Speed of a player running flat out
@export_custom(PROPERTY_HINT_NONE, "suffix:m/s") var running_speed: float = 5.0

@export_group("What a shot asks for")
@export var demands: Dictionary[Stroke.Choice, float] = {
	Stroke.Choice.HIGH: 0.08,
	Stroke.Choice.RALLY: 0.35,
	Stroke.Choice.ATTACK: 0.85,
}
## The same for a slice, and for one hit hard; a lob asks for least
@export_range(0.0, 1.0, 0.01) var slice_demand: float = 0.15
@export_range(0.0, 1.0, 0.01) var slice_attack_demand: float = 0.5
@export_range(0.0, 1.0, 0.01) var lob_demand: float = 0.05
## Added `direction_degrees` off the natural direction, for a slow (x) and for a fast (y) ball; it
## grows faster the farther the shot leaves it, up to `direction_most`.
@export var direction_demand := Vector2(0.08, 0.35)
@export_range(1.0, 60.0, 0.5, "suffix:°") var direction_degrees: float = 20.0
@export_range(1.0, 3.0, 0.1) var direction_exponent: float = 1.5
@export_range(0.0, 1.0, 0.01) var direction_most: float = 0.55
## Share of it for a high ball, a slice or a lob, which have time
@export_range(0.0, 1.0, 0.01) var soft_direction_share: float = 0.6

@export_group("Attacking the right ball")
## Seconds an opponent reads an attack later that stays within the limit, off a neutral ball (x) and
## off one that sits up (y): with time and the whole court in front, the player can hit anywhere
@export var disguise_time := Vector2(0.05, 0.24)

@export_group("Beyond the limit")
## How soft the limit is: a shot this far within it already risks a little
@export_range(0.01, 0.5, 0.01) var edge: float = 0.14
## Spread of a shot within the limit, as a share of that of an average shot (see ShotRisk)
@export_range(0.0, 2.0, 0.01) var spread_within: float = 1.2
## Added to it for a shot that asks for 1 more than the ball allows
@export_range(0.0, 20.0, 0.1) var spread_beyond: float = 12.0
## Chance of such a shot to end in the net, and how far (m) below the cord at most
@export_range(0.0, 1.0, 0.01) var net_chance_beyond: float = 0.5
@export_range(0.0, 1.0, 0.01, "suffix:m") var net_miss_most: float = 0.35
## A shot this far beyond the limit is fully strained: weak, unless it is an attack
@export_range(0.05, 1.0, 0.01) var full_strain: float = 0.6


## An incoming ball as the player meets it.
class Reading:
	extends RefCounted
	## How much the ball lets the player do, and how much with a slice, which does not mind a low
	## ball
	var limit: float = 0.0
	var slice_limit: float = 0.0
	var kind: Kind = Kind.NEUTRAL
	## How much the ball sits up, in [0, 1]
	var sit_up: float = 0.0
	## Its speed along the ground at contact (m/s), and how fast that is, in [0, 1]
	var speed: float = 0.0
	var pace: float = 0.0


## The ball in play of `player` met at `step`, `earliness` early (see ContactWindow) on the side
## with `skill` in [0, 1]. `preparation` in [0, 1] says how early the player decided. How fast
## it runs now only counts if `counts_running`.
func read(
	player: Player,
	step: TrajectoryStep,
	earliness: float,
	skill: float,
	preparation: float,
	counts_running: bool = true
) -> Reading:
	var reading := Reading.new()
	var trajectory: Array[TrajectoryStep] = player.ball.predict_trajectory()
	reading.speed = _ground_speed(trajectory, step)
	var depth: float = absf(step.point.z)
	reading.pace = _share(fast_speed, reading.speed)
	reading.sit_up = (
		_share(slow_speed, reading.speed)
		* _share(short_depth, depth)
		* _share(sit_up_height, step.point.y)
	)
	var deep: float = ContactQuality.depth_pressure(
		_bounce_depth(player.ball, trajectory), player.is_returning_serve()
	)
	var run: float = Vector2(player.velocity.x, player.velocity.z).length() / running_speed
	run = minf(run, 1.0) if counts_running else 0.0
	var wide: float = _share(wide_distance, absf(step.point.x))
	var costs: Dictionary[Kind, float] = {
		Kind.DEEP: deep_cost * deep * lerpf(deep_slow_share, 1.0, reading.pace),
		Kind.FAST: pace_cost * reading.pace,
		Kind.KICKING: kick_cost * _share(kick_height, step.point.y) * _share(kick_depth, depth),
		Kind.LOW: low_cost * _share(low_height, step.point.y),
		Kind.EARLY: early_cost * ContactWindow.early_share(earliness) * (1.0 - reading.sit_up),
		Kind.RUNNING: running_cost * maxf(run * run, wide_share * wide),
		Kind.LATE_DECISION: late_decision_cost * (1.0 - preparation),
	}
	reading.limit = neutral_limit + sit_up_gain * reading.sit_up
	reading.limit += skill_gain * (skill - average_skill)
	if reading.sit_up > 0.5:
		reading.kind = Kind.SIT_UP
	var most: float = KIND_THRESHOLD
	for kind in costs:
		reading.limit -= costs[kind]
		if costs[kind] > most:
			most = costs[kind]
			reading.kind = kind
	reading.slice_limit = reading.limit + costs[Kind.LOW]
	return reading


## How much a stroke asks for that leaves the natural direction of the ball read as `reading` by
## `off_natural` (rad).
func demand(stroke: Stroke, reading: Reading, off_natural: float) -> float:
	var asked: float = demands[stroke.choice]
	var is_soft: bool = stroke.is_lob() or stroke.is_slice() or stroke.choice == Stroke.Choice.HIGH
	if stroke.is_lob():
		asked = lob_demand
	elif stroke.is_slice():
		asked = slice_attack_demand if stroke.choice == Stroke.Choice.ATTACK else slice_demand
	var direction: float = pow(
		absf(off_natural) / deg_to_rad(direction_degrees), direction_exponent
	)
	direction *= lerpf(direction_demand.x, direction_demand.y, reading.pace)
	direction = minf(direction, direction_most)
	return asked + direction * (soft_direction_share if is_soft else 1.0)


## How far a stroke goes beyond what the ball read as `reading` allows; 0 within the limit.
func overreach(stroke: Stroke, reading: Reading, off_natural: float) -> float:
	var allowed: float = reading.slice_limit if stroke.is_slice() else reading.limit
	return maxf(demand(stroke, reading, off_natural) - allowed, 0.0)


## What a stroke risks: how far it goes beyond the limit, and a little already close to it
func risk(stroke: Stroke, reading: Reading, off_natural: float) -> float:
	var allowed: float = reading.slice_limit if stroke.is_slice() else reading.limit
	var beyond: float = demand(stroke, reading, off_natural) - allowed
	return edge * log(1.0 + exp(beyond / edge))


## Spread of a shot of `risk_taken` (see risk and spread_within)
func spread_factor(risk_taken: float) -> float:
	return spread_within + spread_beyond * risk_taken


## Seconds the opponent reads `stroke` late that goes `beyond` its limit (see disguise_time)
func disguise(stroke: Stroke, reading: Reading, beyond: float) -> float:
	if stroke.choice != Stroke.Choice.ATTACK or stroke.is_lob() or stroke.is_slice():
		return 0.0
	return lerpf(disguise_time.x, disguise_time.y, reading.sit_up) * (1.0 - strain(beyond))


## How strained a shot `beyond` its limit is, in [0, 1]
func strain(beyond: float) -> float:
	return clampf(beyond / full_strain, 0.0, 1.0)


## Speed (m/s) along the ground the ball flying along `trajectory` has at `step`
static func _ground_speed(trajectory: Array[TrajectoryStep], step: TrajectoryStep) -> float:
	# By the place: the time of `step` counts from when it was predicted.
	var closest: int = 0
	var closest_distance: float = INF
	for i in range(1, trajectory.size()):
		var distance: float = trajectory[i].point.distance_squared_to(step.point)
		if trajectory[i].bounces == step.bounces and distance < closest_distance:
			closest = i
			closest_distance = distance
	if closest == 0:
		return 0.0
	var way: Vector3 = trajectory[closest].point - trajectory[closest - 1].point
	var seconds: float = trajectory[closest].time - trajectory[closest - 1].time
	return Vector2(way.x, way.z).length() / maxf(seconds, 0.001)


## Distance (m) from the net the ball bounces at on its way to the player
static func _bounce_depth(ball: Ball, trajectory: Array[TrajectoryStep]) -> float:
	if ball.bounces_since_stroke == 0:
		for step in trajectory:
			if step.bounces > 0:
				return absf(step.point.z)
	return absf(ball.last_bounce_position.z)


## How far `value` is on the way from `limits`.x (0) to `limits`.y (1)
static func _share(limits: Vector2, value: float) -> float:
	return clampf(inverse_lerp(limits.x, limits.y, value), 0.0, 1.0)
