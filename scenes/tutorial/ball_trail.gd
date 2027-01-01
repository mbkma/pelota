## The line a ball draws behind it, so that the whole way it flew can be seen, or the way it would
## fly.
class_name BallTrail
extends Node3D

var _ball: Ball

@onready var _line: Trail3D = $Line


func _process(_delta: float) -> void:
	if not is_instance_valid(_ball):
		_line.emitting = false
		return
	global_position = _ball.get_global_transform_interpolated().origin


## Draws the way of `ball` from now on, until its second bounce. The line of the last one goes.
func follow(ball: Ball) -> void:
	stop()
	_ball = ball
	global_position = ball.global_position
	_line.clear()
	_line.emitting = true
	ball.on_ground.connect(_on_ball_landed)


## Draws the whole line through `points` at once, in `color`.
func draw_path(points: PackedVector3Array, color: Color) -> void:
	stop()
	_line.clear()
	# By their age, points drawn at the same moment would not show.
	_line.limit_mode = Trail3D.LIMIT_MODE_MAX_LENGTH
	_line.color = color
	_line.emitting = true
	for point in points:
		_line.global_position = point
		_line.force_update_transform()
		# The line takes one point every time it is processed.
		_line.notification(NOTIFICATION_INTERNAL_PROCESS)
	_line.emitting = false


func stop() -> void:
	if is_instance_valid(_ball) and _ball.on_ground.is_connected(_on_ball_landed):
		_ball.on_ground.disconnect(_on_ball_landed)
	_ball = null


func clear() -> void:
	stop()
	_line.clear()


func _on_ball_landed() -> void:
	if _ball.bounces_since_stroke >= 2:
		stop()
