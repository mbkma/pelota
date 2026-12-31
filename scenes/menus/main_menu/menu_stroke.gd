## A stroke the player on the menu's court swings for a menu entry (see MenuStage).
class_name MenuStroke
extends Resource

## Clip in the player animations
@export var animation: StringName
## Seconds into the clip it starts at, shortly before the forward swing
@export var start_time: float = 0.0
## Slow motion the stroke is swung in
@export_range(0.1, 1.0, 0.01) var speed: float = 0.4
## Color of the light the racket draws, and of the entry
@export var color := Color(1.0, 0.71, 0.2)
