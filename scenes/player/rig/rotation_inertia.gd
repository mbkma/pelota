## Carries rotations over a sudden change of what they follow (inertialization): they go on from
## where they are, at the speed they turn at, and ease into the new motion, which plays on from
## the start. So neither the pose nor its speed jumps. Vectors (a position, an angle) are carried
## over the same way.
class_name RotationInertia
extends RefCounted

## Fastest (rad/s or m/s) a rotation goes on relative to the new motion: a limb in full swing would
## shoot far past it
const MAX_SPEED: float = 7.0

## Seconds the current change takes, and those of it that are over
var _length: float = 0.0
var _elapsed: float = 0.0
## What was shown in the last two frames, the seconds between them, and what was followed last
var _shown: Array[Quaternion] = []
var _shown_before: Array[Quaternion] = []
var _shown_vector: Vector3 = Vector3.ZERO
var _shown_vector_before: Vector3 = Vector3.ZERO
var _step: float = 0.0
var _followed: Array[Quaternion] = []
var _followed_vector: Vector3 = Vector3.ZERO
## How far each rotation is off the new motion at the change (rotation vectors), and how fast it
## moves away from it
var _offsets: PackedVector3Array = []
var _speeds: PackedVector3Array = []
var _vector_offset: Vector3 = Vector3.ZERO
var _vector_speed: Vector3 = Vector3.ZERO
## Frames of the change so far: the first one shows how far off the new motion is, the second one
## how fast it moves
var _frames: int = -1


## What is followed is about to change: gets into it over `seconds`.
func begin(seconds: float) -> void:
	if _shown.is_empty() or seconds <= 0.0:
		return
	_length = seconds
	_frames = 0


func is_changing() -> bool:
	return _frames >= 0


## Forgets what was shown, e.g. of a body put somewhere else.
func reset() -> void:
	_shown.clear()
	_shown_before.clear()
	_frames = -1


## Turns `rotations`, followed for `delta` seconds since the last call, into those to show; returns
## `vector` carried over with them.
func apply(rotations: Array[Quaternion], delta: float, vector := Vector3.ZERO) -> Vector3:
	var shown_vector: Vector3 = vector
	if _frames >= 0:
		_measure(rotations, vector, delta)
		_elapsed += delta
		if _elapsed >= _length:
			_frames = -1
		else:
			_followed.assign(rotations)
			_followed_vector = vector
			var share: Vector2 = _curve()
			for i in rotations.size():
				rotations[i] = (
					_rotation(_offsets[i] * share.x + _speeds[i] * share.y) * rotations[i]
				)
			shown_vector += _vector_offset * share.x + _vector_speed * share.y
	if delta > 0.0:
		_shown_before.assign(_shown)
		_shown_vector_before = _shown_vector
		_step = delta
	_shown.assign(rotations)
	_shown_vector = shown_vector
	return shown_vector


## Compares the new motion with the one shown until now.
func _measure(rotations: Array[Quaternion], vector: Vector3, delta: float) -> void:
	if _frames == 0:
		_elapsed = -delta
		_offsets.resize(rotations.size())
		_speeds.resize(rotations.size())
		var moving: bool = _shown_before.size() == rotations.size() and _step > 0.0
		for i in rotations.size():
			var speed := Vector3.ZERO
			if moving:
				speed = _vector_of(_shown[i] * _shown_before[i].inverse()) / _step
			_speeds[i] = speed
			_offsets[i] = _vector_of(_rotation(speed * delta) * _shown[i] * rotations[i].inverse())
		_vector_speed = (_shown_vector - _shown_vector_before) / _step if moving else Vector3.ZERO
		_vector_offset = _shown_vector + _vector_speed * delta - vector
		_frames = 1
	elif _frames == 1 and delta > 0.0:
		for i in rotations.size():
			var speed: Vector3 = _vector_of(rotations[i] * _followed[i].inverse()) / delta
			_speeds[i] = (_speeds[i] - speed).limit_length(MAX_SPEED)
		_vector_speed -= (vector - _followed_vector) / delta
		_vector_speed = _vector_speed.limit_length(MAX_SPEED)
		_frames = 2


## Shares of the offset and (in seconds) of the speed at the change that are left by now: a curve
## that starts and ends without a jerk.
func _curve() -> Vector2:
	var t: float = clampf(_elapsed / _length, 0.0, 1.0)
	var cube: float = t * t * t
	return Vector2(
		1.0 - cube * (10.0 - t * (15.0 - 6.0 * t)),
		(t - cube * (6.0 - t * (8.0 - 3.0 * t))) * _length
	)


static func _vector_of(rotation: Quaternion) -> Vector3:
	var short: Quaternion = rotation if rotation.w >= 0.0 else -rotation
	var axis := Vector3(short.x, short.y, short.z)
	var sine: float = axis.length()
	return axis * (2.0 * atan2(sine, short.w) / sine) if sine > 0.000001 else axis * 2.0


static func _rotation(vector: Vector3) -> Quaternion:
	var angle: float = vector.length()
	return Quaternion(vector / angle, angle) if angle > 0.000001 else Quaternion.IDENTITY
