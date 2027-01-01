## A stroke the player on the menu's court swings for a menu entry (see MenuStage).
class_name MenuStroke
extends Resource

## Which stroke: the player swings its own clip of it
@export var stroke_type: Stroke.StrokeType = Stroke.StrokeType.FOREHAND
## Height (m) the racket meets the ball at, 0 for the lowest the player has a clip for
@export_range(0.0, 3.0, 0.05, "suffix:m") var height: float = 0.0
## Seconds before the contact it starts at, shortly before the forward swing
@export var lead_time: float = 0.5
## Slow motion the stroke is swung in
@export_range(0.1, 1.0, 0.01) var speed: float = 0.4
## Color of the light the racket draws, and of the entry
@export var color := Color(1.0, 0.71, 0.2)
