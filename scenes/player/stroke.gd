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
## Whether the player chose the shot by reading the ball (see ReadShot), and how strained it is
## because it asks for more than the ball allows, in [0, 1]
var is_read: bool = false
var strain: float = 0.0

# The TrajectoryStep nearest to the players z-position
var step: TrajectoryStep
## How early a groundstroke takes the ball after the bounce (see ContactWindow); the standard
## contact for other strokes.
var earliness: float = ContactWindow.STANDARD

# Shot intent for debug/UI display (mirrors AiPointContext.ShotIntent, -1 = unknown)
var stroke_intent: int = -1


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
