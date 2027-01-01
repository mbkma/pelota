## The camera that flies to the side of the court to show how a ball flies, and back again to where
## the player sees the court from (see MatchCameras). Its places are the cameras under it: move them
## in the editor.
class_name TutorialCamera
extends Camera3D

enum View {
	## The camera picked in the options, behind the player
	PLAYER,
	## From beside the net: the flight of a ball from racket to racket
	SIDE,
	## The coach beside his basket
	COACH,
}

@export var cameras: MatchCameras
@export var side_place: Camera3D
@export var coach_place: Camera3D
## Seconds a flight takes
@export_range(0.2, 6.0, 0.1, "suffix:s") var flight_time: float = 2.0

var _view: View = View.PLAYER
var _from: Transform3D
var _from_fov: float = 50.0
## Share of the flight flown
var _flown: float = 1.0


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	_flown = minf(_flown + delta / flight_time, 1.0)
	var share: float = smoothstep(0.0, 1.0, _flown)
	var goal: Camera3D = _goal()
	global_transform = _from.interpolate_with(goal.get_global_transform_interpolated(), share)
	fov = lerpf(_from_fov, goal.fov, share)
	if _flown < 1.0:
		return
	set_process(false)
	if _view == View.PLAYER:
		cameras.activate(cameras.active_cam)


## Flies to `view`; `at_once` it is there without a flight.
func show_view(view: View, at_once: bool = false) -> void:
	if view == _view and not at_once:
		return
	_view = view
	var seen: Camera3D = get_viewport().get_camera_3d()
	_from = seen.get_global_transform_interpolated()
	_from_fov = seen.fov
	global_transform = _from
	fov = _from_fov
	make_current()
	_flown = 1.0 if at_once else 0.0
	set_process(true)


func is_flying() -> bool:
	return is_processing()


func _goal() -> Camera3D:
	match _view:
		View.SIDE:
			return side_place
		View.COACH:
			return coach_place
	return cameras.active_cam
