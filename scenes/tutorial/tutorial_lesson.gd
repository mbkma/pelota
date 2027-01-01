## A lesson of the tutorial: what the coach says, the balls he feeds and what the player has to do
## with them. Edit the lessons in the inspector (scenes/tutorial/lessons); TutorialRunner gives them
## in the order of its list. Places on the court are given as seen by the player, as in a Drill: x
## to the right of the middle, y the distance from the net.
class_name TutorialLesson
extends Resource

enum Kind {
	## The coach only talks
	TALK,
	## The player runs to one mark after the other
	MOVE,
	## The coach plays balls for the player to watch
	WATCH,
	## The coach feeds balls and the player hits them
	HIT,
	SERVE,
	## The coach feeds a ball and plays on with the player
	RALLY,
}

@export var kind: Kind = Kind.HIT
@export var title: String
## What to do, shown under the picture of the buttons for it
@export_multiline var goal: String
## The buttons for it
@export var hint: InputHint
## What the coach says to begin with, and at the end: names of clips (see CoachVoice)
@export var line: StringName
@export var end_line: StringName
## Balls to be hit as asked, marks to run to, or balls shown
@export_range(1, 20) var successes: int = 3

@export_group("Places")
@export var start := Vector2(0.0, 12.6)
## Where the coach stands, beside his basket
@export var coach := Vector2(0.0, 12.4)
## The marks to run to
@export var marks: PackedVector2Array = []

@export_group("Feed")
## Where the balls bounce, in turn
@export var bounces: PackedVector2Array = PackedVector2Array([Vector2(1.5, 8.0)])
## Speed the balls leave the racket with
@export_range(5.0, 50.0, 0.5, "suffix:m/s") var speed: float = 18.0
## Spin of the balls (x: sidespin, y: topspin (+) / backspin (-)), each in [-1, 1]
@export var spin := Vector3(0.0, 0.5, 0.0)
## Height the balls rise to; 0 for flat balls
@export_range(0.0, 12.0, 0.1, "suffix:m") var lob_height: float = 0.0
## Height over the net cord a ball passes at the least
@export_range(0.0, 3.0, 0.05, "suffix:m") var net_clearance: float = 0.4

@export_group("Answer")
## The stroke that counts
@export var answer: DrillChoice
## The mat to hit, from the corner nearest to the net and farthest left; without a size anywhere in
## the court counts
@export var zone: Rect2

## What is shown after every ball to have been right or wrong, and the one of it a ball has to have
## right to count
@export var checks: Array[ShotCheck.Kind] = []
@export var has_to_pass: bool = false
@export var asked_check: ShotCheck.Kind = ShotCheck.Kind.TIMING

@export_group("Serve")
## The kind of serve that counts, and how it is to be played (a rally serve: in any way)
@export var serve_type: HumanStrokes.ServeType = HumanStrokes.ServeType.FLAT
@export var serve_choice: Stroke.Choice = Stroke.Choice.RALLY

@export_group("Picture")
## Whether the balls draw their flight behind them
@export var shows_trail: bool = false
## Where it is watched from
@export var view: TutorialCamera.View = TutorialCamera.View.PLAYER


## Whether `stroke` is the one asked for
func is_asked(stroke: Stroke) -> bool:
	if kind == Kind.SERVE:
		return (
			stroke.serve_type == serve_type and serve_choice in [Stroke.Choice.RALLY, stroke.choice]
		)
	return answer == null or answer.matches(stroke)
