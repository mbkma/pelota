class_name Stroke
extends Resource

# Enum for stroke types
enum StrokeType {
	FOREHAND,
	FOREHAND_DROP_SHOT,
	BACKHAND,
	SERVE,
	BACKHAND_SLICE,
	BACKHAND_DROP_SHOT,
	FOREHAND_VOLLEY,
	BACKHAND_VOLLEY,
	FOREHAND_DROP_VOLLEY,
	BACKHAND_DROP_VOLLEY,
	FOREHAND_LOB,
	BACKHAND_LOB,
	SMASH,
	FOREHAND_SLICE,
}

## What the player wants from the shot (see BallLimits)
enum Choice {
	## High and heavy over the net: wins time and pushes the opponent back
	HIGH,
	## A solid rally ball
	RALLY,
	## Going for the point
	ATTACK,
}

## The strokes without a swing of their own, and those whose clips they are swung with: a sliced
## forehand is carved like a drop shot, only harder.
const SWUNG_AS: Dictionary[StrokeType, StrokeType] = {
	StrokeType.FOREHAND_LOB: StrokeType.FOREHAND,
	StrokeType.BACKHAND_LOB: StrokeType.BACKHAND,
	StrokeType.FOREHAND_SLICE: StrokeType.FOREHAND_DROP_SHOT,
}

## The effort a choice corresponds to
const EFFORTS: Dictionary[Choice, float] = {
	Choice.HIGH: 0.0,
	Choice.RALLY: 0.5,
	Choice.ATTACK: 0.875,
}

# Variables for stroke properties
var stroke_type: StrokeType
## Forward speed (m/s) of the ball off the racket for a shot played as planned.
var stroke_power: float
## Extra forward speed (m/s) the shot only gets when the player meets the ball in position and
## set early with time to spare (see ContactQuality); weaker contact gets a share of it.
var attack_power: float = 0.0
var stroke_spin: Vector3
var stroke_target: Vector3
var intended_stroke_power: float
var intended_stroke_target: Vector3
## Height (m) by which the ball is played to pass over the net cord; below zero it hits the net.
var net_clearance: float = Player.STROKE_NET_CLEARANCE
## How far (m) below the net cord the shot hits the net, for a miss into the net; 0 clears it.
var net_miss: float = 0.0
## Height (m) a lob rises to, which its pace follows from; 0 for every other stroke.
var apex_height: float = 0.0
## Seconds the opponent's AI reacts late to the shot (a disguised drop shot).
var disguise_time: float = 0.0
var choice: Choice = Choice.RALLY
## How hard the ball is hit, in [0, 1]: what a human player loads (see HumanShot), or what the
## choice of a CPU corresponds to (see choose)
var effort: float = EFFORTS[Choice.RALLY]
## Whether what comes of the shot was worked out by what the ball allows (see BallLimits), and how
## strained it is because it asks for more, in [0, 1]
var is_read: bool = false
var strain: float = 0.0
## How a human player timed it, from -1 (much too early) over 0 (clean) to 1 (much too late), and
## what makes it go wrong most likely
var timing: float = 0.0
var risk_cause: ShotRisk.Cause = ShotRisk.Cause.NONE
## The kind of serve a human player chose
var serve_type: HumanStrokes.ServeType = HumanStrokes.ServeType.FLAT
## Whether the ball was only blocked back, without the player having chosen a shot (see
## HumanController)
var is_blocked: bool = false

# The TrajectoryStep nearest to the players z-position
var step: TrajectoryStep
## How early a groundstroke takes the ball after the bounce (see ContactWindow); the standard
## contact for other strokes.
var earliness: float = ContactWindow.STANDARD

# Shot intent for debug/UI display (mirrors AiPointContext.ShotIntent, -1 = unknown)
var stroke_intent: int = -1


## Plays it as `wanted`, as hard as that usually is.
func choose(wanted: Choice) -> void:
	choice = wanted
	effort = EFFORTS[wanted]


## Takes over the shot of `other`: where it goes, how fast and with which spin, and its intent.
func take_shot_from(other: Stroke) -> void:
	intended_stroke_target = other.intended_stroke_target
	stroke_target = other.stroke_target
	intended_stroke_power = other.intended_stroke_power
	stroke_power = other.stroke_power
	attack_power = other.attack_power
	stroke_spin = other.stroke_spin
	net_clearance = other.net_clearance
	net_miss = other.net_miss
	apex_height = other.apex_height
	disguise_time = other.disguise_time
	stroke_intent = other.stroke_intent


## The spin the ball gets, in [-1, 1]: skill and timing bonuses cannot push it further.
func ball_spin() -> Vector3:
	return stroke_spin.clamp(-Vector3.ONE, Vector3.ONE)


## Velocity `ball`, met at `contact` by a player standing at `stand`, leaves the racket with (see
## net_miss for a stroke into the net).
func launch_velocity(ball: Ball, contact: Vector3, stand: Vector3) -> Vector3:
	var is_serve: bool = stroke_type == StrokeType.SERVE
	var target: Vector3 = MissMargin.tightened(stroke_target, stand, is_serve)
	if is_lob():
		return ball.calculate_lob_velocity(contact, target, apex_height, ball_spin())
	return ball.calculate_velocity(
		contact,
		target,
		-signf(stand.z) * stroke_power,
		ball_spin(),
		Player.SERVE_NET_CLEARANCE if is_serve else net_clearance
	)


## Whether the stroke is played on the forehand side.
func is_forehand() -> bool:
	return (
		stroke_type
		in [
			StrokeType.FOREHAND,
			StrokeType.FOREHAND_DROP_SHOT,
			StrokeType.FOREHAND_VOLLEY,
			StrokeType.FOREHAND_DROP_VOLLEY,
			StrokeType.FOREHAND_LOB,
			StrokeType.FOREHAND_SLICE,
			StrokeType.SMASH,
		]
	)


## Whether the stroke is played before the ball bounces, close to the net.
func is_volley() -> bool:
	return (
		stroke_type
		in [
			StrokeType.FOREHAND_VOLLEY,
			StrokeType.BACKHAND_VOLLEY,
			StrokeType.FOREHAND_DROP_VOLLEY,
			StrokeType.BACKHAND_DROP_VOLLEY,
			StrokeType.SMASH,
		]
	)


## Whether the stroke is a soft touch shot (drop shot or drop volley).
func is_drop() -> bool:
	return (
		stroke_type
		in [
			StrokeType.FOREHAND_DROP_SHOT,
			StrokeType.BACKHAND_DROP_SHOT,
			StrokeType.FOREHAND_DROP_VOLLEY,
			StrokeType.BACKHAND_DROP_VOLLEY,
		]
	)


func is_slice() -> bool:
	return stroke_type in [StrokeType.FOREHAND_SLICE, StrokeType.BACKHAND_SLICE]


func is_lob() -> bool:
	return stroke_type in [StrokeType.FOREHAND_LOB, StrokeType.BACKHAND_LOB]


func is_smash() -> bool:
	return stroke_type == StrokeType.SMASH


## The stroke type whose clips the stroke is swung with (see SWUNG_AS).
func swung_type() -> StrokeType:
	return SWUNG_AS.get(stroke_type, stroke_type)
