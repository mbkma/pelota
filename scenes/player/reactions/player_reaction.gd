## How a player reacts to a point: a gesture, the look on the face and when it fits.
class_name PlayerReaction
extends Resource

## What the player feels: triumph after a point that decides much, joy over a good one, annoyance at
## a mistake, dejection as things go wrong, and being beaten by an ace or a winner: nothing to do
## but to let it go
enum Mood { TRIUMPH, JOY, ANNOYANCE, DEJECTION, BEATEN }
## What the player was doing as the point ended that the reaction goes on from
enum Before { ANYTHING, STANDING, RUNNING }

@export var mood: Mood = Mood.JOY
@export var before: Before = Before.ANYTHING
## Gesture of the animation tree (see PlayerAnimator.play_gesture), and how often it plays; none
## leaves it at the look on the face
@export var animation: StringName = &""
@export_range(1, 5) var plays: int = 1
## Seconds it fades in over, and whether the player walks on meanwhile
@export_range(0.05, 1.0, 0.05, "suffix:s") var fade_in: float = 0.25
@export var walking: bool = true
## Look on the face, and the seconds it stays
@export var expression: FaceExpression
@export_range(0.0, 10.0, 0.1, "suffix:s") var expression_time: float = 2.0
## How often the reaction is chosen compared to the others of its mood
@export_range(0.0, 10.0, 0.1) var weight: float = 1.0
