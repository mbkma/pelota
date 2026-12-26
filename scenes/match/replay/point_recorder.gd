## Keeps the last seconds of the match as they were seen: the poses of the players and the ball in
## every frame drawn, and when it was hit and bounced. TV replays (see TvReplay) and the graphic of
## a close call (see CloseCall) show them again.
class_name PointRecorder
extends Node

## Seconds kept
const LENGTH: float = 14.0

@export var match_manager: MatchManager

## Whether new frames are noted; not while old ones are shown
var is_recording: bool = true
var frames: Array[Frame] = []
## Strokes and bounces of the current point
var hits: Array[Hit] = []
var bounces: Array[Bounce] = []
## Seconds the recorder has run
var clock: float = 0.0

## The times of the frames, to find one by
var _times: PackedFloat64Array = []


## What was seen at a time: the pose of each player and where the ball was (null without one).
class Frame:
	var time: float
	var poses: Array[Model.Pose] = []
	var ball: Variant = null


class Hit:
	var time: float
	var player: Player


class Bounce:
	var time: float
	var position: Vector3
	var velocity: Vector3


func _ready() -> void:
	RenderingServer.frame_pre_draw.connect(_note_frame)
	match_manager.active_ball_changed.connect(_on_active_ball_changed)
	for player: Player in [match_manager.player0, match_manager.player1]:
		player.ball_hit.connect(_on_ball_hit.bind(player))


func _process(delta: float) -> void:
	if is_recording:
		clock += delta


## The frame at or before `time`, by its index; -1 if there is none.
func index_at(time: float) -> int:
	return _times.bsearch(time, false) - 1


## Where the ball was at `time`, null without one.
func ball_at(time: float) -> Variant:
	var index: int = index_at(time)
	if index < 0 or frames[index].ball == null:
		return null
	var from: Transform3D = frames[index].ball
	if index + 1 >= frames.size() or frames[index + 1].ball == null:
		return from
	return from.interpolate_with(frames[index + 1].ball, _share_at(index, time))


## The pose of player `player_index` at `time`, which has to be recorded.
func pose_at(player_index: int, time: float) -> Model.Pose:
	var index: int = maxi(index_at(time), 0)
	var from: Model.Pose = frames[index].poses[player_index]
	if index + 1 >= frames.size():
		return from
	return from.interpolated(frames[index + 1].poses[player_index], _share_at(index, time))


func _share_at(index: int, time: float) -> float:
	return clampf(inverse_lerp(frames[index].time, frames[index + 1].time, time), 0.0, 1.0)


func _note_frame() -> void:
	if not is_recording or get_tree().paused:
		return
	if not frames.is_empty() and frames[-1].time == clock:
		return
	var frame := Frame.new()
	frame.time = clock
	for player: Player in [match_manager.player0, match_manager.player1]:
		frame.poses.append(player.model.current_pose)
	var ball: Ball = match_manager.get_visible_ball()
	if ball:
		frame.ball = ball.global_transform
	frames.append(frame)
	_times.append(frame.time)
	while _times[0] < clock - LENGTH:
		frames.pop_front()
		_times.remove_at(0)


func _on_active_ball_changed(ball: Ball) -> void:
	if ball:
		hits.clear()
		bounces.clear()
		ball.on_ground.connect(_on_ball_on_ground.bind(ball))


func _on_ball_on_ground(ball: Ball) -> void:
	var bounce := Bounce.new()
	bounce.time = clock
	bounce.position = ball.last_bounce_position
	bounce.velocity = ball.impact
	bounces.append(bounce)


func _on_ball_hit(player: Player) -> void:
	var hit := Hit.new()
	hit.time = clock
	hit.player = player
	hits.append(hit)
