## A value that follows another one without a jerk, however suddenly that one changes: it speeds up
## and slows down (a critically damped spring, solved exactly: the same at any frame rate).
class_name SmoothFollow
extends RefCounted

var value: Vector3 = Vector3.ZERO

var _speed: Vector3 = Vector3.ZERO


func _init(start := Vector3.ZERO) -> void:
	value = start


## Moves on toward `wanted` for `delta` seconds, taking about `time` seconds to get there.
func follow(wanted: Vector3, delta: float, time: float) -> Vector3:
	if delta <= 0.0:
		return value
	var stiffness: float = 4.0 / time
	var off: Vector3 = value - wanted
	var push: Vector3 = _speed + off * stiffness
	var left: float = exp(-stiffness * delta)
	value = wanted + (off + push * delta) * left
	_speed = (_speed - push * stiffness * delta) * left
	return value


func set_to(new_value: Vector3) -> void:
	value = new_value
	_speed = Vector3.ZERO
