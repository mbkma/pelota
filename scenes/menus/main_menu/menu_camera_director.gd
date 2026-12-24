## Camera of the menu background, directed like a live tennis broadcast: it cuts between shots, one
## after the other in random order, each a slow move through the stadium. There is an airship
## shot high above, a crane rising from the baseline, a tracking shot along the sideline, a
## skycam gliding down the court, close shots of the bench and long lens pans over the crowd.
## The court is centered on the origin and its length runs along Z (see Stadium). The menu opens
## with the main camera behind the baseline slowly zooming in, the shots after it are random.
class_name MenuCameraDirector
extends Camera3D

## How much of the move's ease (slow start and end of a camera operator's move) is applied
const EASE: float = 0.6

## The shots, the one the menu opens with first
@export var shots: Array[CameraShot] = []

## Shots still to show before they are shuffled again
var _queue: Array[CameraShot] = []
var _shot: CameraShot
var _shot_time: float = 0.0


func _ready() -> void:
	# The stadium's own cameras take over when it is ready, which is before this camera is.
	make_current()
	_start_shot(shots[0])


func _process(delta: float) -> void:
	_shot_time += delta
	if _shot_time >= _shot.duration:
		_next_shot()
	apply(_shot, _shot_time / _shot.duration)


## Puts the camera where `shot` has it `progress` (0 to 1) of the way through.
func apply(shot: CameraShot, progress: float) -> void:
	var eased: float = lerpf(progress, smoothstep(0.0, 1.0, progress), EASE)
	global_position = shot.from_position.lerp(shot.to_position, eased)
	fov = lerpf(shot.from_fov, shot.to_fov, eased)
	look_at(shot.from_focus.lerp(shot.to_focus, eased), Vector3.UP)


## Cuts to the next shot: the shots in random order, none twice in a row.
func _next_shot() -> void:
	if _queue.is_empty():
		_queue = shots.duplicate()
		_queue.shuffle()
		if _queue.back() == _shot:
			_queue.reverse()
	_start_shot(_queue.pop_back())


func _start_shot(shot: CameraShot) -> void:
	_shot = shot
	_shot_time = 0.0
	apply(_shot, 0.0)
