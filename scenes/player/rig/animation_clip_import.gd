## How one animation of an imported animation set is saved for the player (see
## player_animations_import.gd).
class_name AnimationClipImport
extends Resource

## Name of the animation in the imported file
@export var source: StringName
## Name the animation is saved under, as the player's AnimationLibrary and AnimationTree use it
@export var name: StringName
@export var loop: bool = false
## Seconds cut off the start of the imported animation (e.g. the toss of a serve that is played as a
## smash); the markers count from there
@export_range(0.0, 10.0, 0.001, "suffix:s") var start_time: float = 0.0
## Markers (s) the game times the clip by: `hit` (racket meets the ball), `toss` (serve toss
## released), `swing` (racket at its farthest back, the forward swing starts)
@export var markers: Dictionary[StringName, float] = {}
## A gait cycle (0: the clip is none): seconds a cycle takes in the captured motion and the speed
## (m/s) the player moves at in it. The clip itself is one cycle from touchdown to touchdown of the
## left foot, as long as every other gait's.
@export_range(0.0, 2.0, 0.001, "suffix:s") var cycle_time: float = 0.0
@export_range(0.0, 8.0, 0.01, "suffix:m/s") var travel_speed: float = 0.0
