## Draws how the shot the player is preparing will fly, with the same line a ball draws (see
## BallTrail), if it is turned on in the UI settings or the tutorial asks for it. The line goes
## where the shot is aimed and changes as the button loads the pace; its color shows how good the
## shot would be if the button were let go now: red, through amber, to green. Once the button is
## let go it stays as timed until the racket meets the ball.
class_name FlightPreview
extends Node

@export var player: Player
@export var trail: BallTrail
## Flight time from one point of the line to the next
@export_range(0.016, 0.2, 0.001, "suffix:s") var interval: float = 0.032
## Seconds between two looks at the flight, which takes the computer a while to work out
@export_range(0.0, 0.5, 0.01, "suffix:s") var refresh_time: float = 0.03

## Whether the line is drawn whatever the UI settings say
var is_always_shown: bool = false
## Flies the shots to be shown; it is never on the court
var _ball: Ball
var _seconds_to_refresh: float = 0.0


func _exit_tree() -> void:
	if is_instance_valid(_ball):
		_ball.free()


func _physics_process(delta: float) -> void:
	var stroke: Stroke = null
	if is_always_shown or UiSettings.is_shown(UiSettings.Element.FLIGHT_PREVIEW):
		stroke = player.controller.get_planned_shot()
	trail.visible = stroke != null
	_seconds_to_refresh -= delta
	if not stroke:
		_seconds_to_refresh = 0.0
	elif _seconds_to_refresh <= 0.0:
		_seconds_to_refresh = refresh_time
		var quality: float = player.controller.get_planned_quality()
		trail.draw_path(_flight_of(stroke), StrokeIndicator.color_of(quality))


func _flight_of(stroke: Stroke) -> PackedVector3Array:
	if not is_instance_valid(_ball):
		_ball = player.ball_scene.instantiate()
	var contact: Vector3
	if stroke.stroke_type == Stroke.StrokeType.SERVE:
		contact = player.model.get_racket_contact_point(stroke)
	else:
		contact = stroke.step.point
		ContactQuality.apply_clean(stroke, contact, player.ball.velocity.length())
	var launch: Vector3 = stroke.launch_velocity(_ball, contact, player.position)
	return _ball.flight_points(contact, launch, stroke.ball_spin(), interval)
