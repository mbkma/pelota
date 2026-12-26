## The players on their benches during a changeover and after a set, shown by a camera of its own:
## they sit down, take the towel or drink, until the next game starts.
class_name Changeover
extends Node3D

@export var match_manager: MatchManager
@export var cameras: MatchCameras
## Where each player sits, by team; -z looks where the player does
@export var seats: Array[Marker3D] = []
## Gestures of a sitting player, one of which each plays
@export var gestures: Array[StringName] = [&"sit", &"sit_towel"]
## Gesture that goes with the towel in the hand
@export var towel_gesture: StringName = &"sit_towel"
@export var towel: PackedScene
@export_group("Picture")
## Where the camera stands relative to the seat (x to the player's right, -z in front of it)
@export var camera_offset: Vector3 = Vector3(0.9, 1.25, -3.4)
@export_range(0.5, 4.0, 0.05, "suffix:m") var picture_height: float = 1.5
@export_range(0.0, 2.0, 0.05, "suffix:m") var aim_height: float = 0.85
## Seconds each player is shown at a time
@export_range(1.0, 20.0, 0.5, "suffix:s") var shot_time: float = 4.5

var _is_playing: bool = false
var _seconds: float = 0.0
var _shown: int = 0
var _props: Array[Node3D] = []

@onready var _camera: RitualCamera = $Camera


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	_seconds += delta
	if _seconds >= shot_time:
		_show_player(1 - _shown)


## Sits both players down; await nothing, stop() ends it.
func play() -> void:
	_is_playing = true
	var chosen: Array[StringName] = gestures.duplicate()
	chosen.shuffle()
	for i in 2:
		var player: Player = match_manager.get_player(i)
		var gesture: StringName = chosen[i % chosen.size()]
		player.stop()
		player.sit_on(seats[i].global_transform, gesture)
		player.model.racket.hide()
		if gesture == towel_gesture:
			var held: Node3D = towel.instantiate()
			player.model.hold_prop(held)
			_props.append(held)
	# In split screen everybody keeps their own view.
	if not get_viewport().disable_3d:
		_show_player(randi() % 2)
		cameras.activate(_camera)
		set_process(true)


## The players get up: the match places them for the next game.
func stop() -> void:
	if not _is_playing:
		return
	_is_playing = false
	set_process(false)
	for prop in _props:
		prop.queue_free()
	_props.clear()
	for i in 2:
		match_manager.get_player(i).model.racket.show()
	match_manager.place_players()
	cameras.end_cutaways()


func _show_player(index: int) -> void:
	_shown = index
	_seconds = 0.0
	var seat: Marker3D = seats[index]
	var subjects: Array[Node3D] = [seat]
	# From the side away from the net for either bench: a ball kid kneels at its post
	var offset: Vector3 = camera_offset
	if seat.global_position.z < 0.0:
		offset.x = -offset.x
	_camera.show_from(seat.global_transform * offset, subjects, aim_height, picture_height)
