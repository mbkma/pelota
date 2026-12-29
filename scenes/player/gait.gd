## A gait clip: one cycle of steps, as long as every other gait's, from touchdown to touchdown of
## the left foot. Its speed and cycle time come from the import (see AnimationClipImport), and the
## clip's markers say when each foot is on the ground.
class_name Gait
extends RefCounted

const LEFT_DOWN: StringName = &"left_down"
const LEFT_UP: StringName = &"left_up"
const RIGHT_DOWN: StringName = &"right_down"
const RIGHT_UP: StringName = &"right_up"

## Speed (m/s) the clip was captured at and the distance (m) it covers in a cycle
var speed: float
var stride: float
## Share of the cycle at which each foot (left, right) comes down, and for how much of it it stays
var down: Vector2
var stance: Vector2


func _init(clip: Animation) -> void:
	speed = clip.get_meta(&"travel_speed")
	stride = speed * float(clip.get_meta(&"cycle_time"))
	down = Vector2(_share(clip, LEFT_DOWN), _share(clip, RIGHT_DOWN))
	stance = Vector2(
		fposmod(_share(clip, LEFT_UP) - down.x, 1.0), fposmod(_share(clip, RIGHT_UP) - down.y, 1.0)
	)


func _share(clip: Animation, marker: StringName) -> float:
	assert(clip.has_marker(marker), "%s has no '%s' marker" % [clip.resource_name, marker])
	return clip.get_marker_time(marker) / clip.length
