## Shows the end of a great point again like a tennis broadcast, while the players walk back: the
## last strokes in slow motion, slowest around the last one, from a camera low beside the court
## (see ReplayCamera). The live players and the ball stand still meanwhile and go on afterwards.
class_name TvReplay
extends Node3D

## Emitted when the replay is over or was stopped
signal finished

@export var match_manager: MatchManager
@export var cameras: MatchCameras
@export var recorder: PointRecorder
@export_group("When")
@export var enabled: bool = true
## Excitement (see PointReport.excitement) from which a point is shown again, and points at least
## between two replays (the end of a set or the match is always shown)
@export_range(0.0, 1.0, 0.05) var min_excitement: float = 0.6
@export_range(0, 20) var points_between: int = 3
@export_group("What")
## Seconds shown before the last stroke but one and after the end of the point
@export_range(0.0, 3.0, 0.1, "suffix:s") var lead_in: float = 0.5
@export_range(0.0, 3.0, 0.1, "suffix:s") var lead_out: float = 0.8
## Seconds of the point shown at most
@export_range(1.0, 10.0, 0.1, "suffix:s") var max_length: float = 3.6
@export_group("Slow motion")
## Speed of the replay, and around the last stroke
@export_range(0.05, 1.0, 0.05) var speed: float = 0.6
@export_range(0.05, 1.0, 0.05) var stroke_speed: float = 0.25
## Seconds around the last stroke in which it is slowest, and those it takes to get slower
@export_range(0.0, 1.0, 0.05, "suffix:s") var slow_time: float = 0.18
@export_range(0.01, 1.0, 0.01, "suffix:s") var slow_ease: float = 0.3
## Seconds after the last stroke the camera stays on the player, and those it takes to the ball
@export_range(0.0, 1.0, 0.05, "suffix:s") var stay_time: float = 0.12
@export_range(0.05, 2.0, 0.05, "suffix:s") var pan_time: float = 0.45

var _points_since: int = 100
var _is_playing: bool = false
## Time of the recording shown now, its end, and the last stroke
var _time: float = 0.0
var _end: float = 0.0
var _stroke: PointRecorder.Hit
var _ball: Ball

@onready var _camera: ReplayCamera = $Camera
@onready var _graphic: CanvasLayer = $Graphic
@onready var _flash: ColorRect = %Flash


func _ready() -> void:
	set_process(false)
	_graphic.hide()


## Whether the point just played (`report`) is worth a replay.
func wants(report: PointReport) -> bool:
	_points_since += 1
	if not enabled or get_viewport().disable_3d or report.ending == PointReport.Ending.DOUBLE_FAULT:
		return false
	if recorder.hits.is_empty() or recorder.index_at(recorder.hits[-1].time) < 0:
		return false
	if report.set_ended or report.match_ended:
		return true
	return report.excitement() >= min_excitement and _points_since > points_between


func is_playing() -> bool:
	return _is_playing


## Shows the last point; await `finished`.
func play() -> void:
	_points_since = 0
	_is_playing = true
	recorder.is_recording = false
	_stroke = recorder.hits[-1]
	var first: float = _stroke.time
	if recorder.hits.size() > 1:
		first = recorder.hits[-2].time
	_end = _stroke.time + lead_out
	for bounce in recorder.bounces:
		if bounce.time > _stroke.time:
			_end = bounce.time + lead_out
			break
	_end = minf(_end, recorder.frames[-1].time)
	_time = maxf(maxf(first - lead_in, _end - max_length), recorder.frames[0].time)
	for player: Player in _players():
		player.process_mode = Node.PROCESS_MODE_DISABLED
		player.model.is_in_playback = true
	var live_ball: Ball = match_manager.get_visible_ball()
	if live_ball:
		live_ball.process_mode = Node.PROCESS_MODE_DISABLED
		live_ball.hide()
	_ball = match_manager.player0.ball_scene.instantiate()
	_ball.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_ball)
	_camera.stand_by(_stroke_spot(_stroke.time))
	_show(0.0)
	cameras.activate(_camera)
	_graphic.show()
	_flash_over()
	set_process(true)


## Ends the replay and goes back to the match.
func stop() -> void:
	if not _is_playing:
		return
	_is_playing = false
	set_process(false)
	_flash_over()
	_ball.queue_free()
	for player: Player in _players():
		player.model.is_in_playback = false
		player.process_mode = Node.PROCESS_MODE_INHERIT
	var live_ball: Ball = match_manager.get_visible_ball()
	if live_ball:
		live_ball.process_mode = Node.PROCESS_MODE_INHERIT
		live_ball.show()
	recorder.is_recording = true
	cameras.end_cutaways()
	finished.emit()


func _process(delta: float) -> void:
	_time += delta * _speed_at(_time)
	if _time >= _end:
		stop()
		return
	_show(delta)


func _show(delta: float) -> void:
	var players: Array[Player] = _players()
	for i in players.size():
		players[i].model.play_pose(recorder.pose_at(i, _time))
	var ball: Variant = recorder.ball_at(_time)
	_ball.visible = ball != null
	if ball != null:
		var before: Vector3 = _ball.global_position
		_ball.global_transform = ball
		_ball.velocity = (_ball.global_position - before) / delta if delta > 0.0 else Vector3.ZERO
	var after_stroke: float = _time - _stroke.time - stay_time
	_camera.follow(_stroke_spot(_time), ball, smoothstep(0.0, pan_time, after_stroke))


## Where the player who hit the last stroke is at `time`.
func _stroke_spot(time: float) -> Vector3:
	var pose: Model.Pose = recorder.pose_at(_players().find(_stroke.player), time)
	return Vector3(pose.body.origin.x, 0.0, pose.body.origin.z)


func _speed_at(time: float) -> float:
	var off: float = absf(time - _stroke.time)
	return lerpf(stroke_speed, speed, smoothstep(slow_time, slow_time + slow_ease, off))


func _players() -> Array[Player]:
	return [match_manager.player0, match_manager.player1]


## A short flash covers the cut.
func _flash_over() -> void:
	_graphic.show()
	_flash.color.a = 0.85
	var fade: Tween = create_tween()
	fade.tween_property(_flash, ^"color:a", 0.0, 0.35)
	if not _is_playing:
		fade.tween_callback(_graphic.hide)
