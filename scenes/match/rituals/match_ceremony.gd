## What follows the last point of a match: the players walk to the net and shake hands, the winner
## waves to the crowd and, after the final of a tournament, lifts the trophy.
class_name MatchCeremony
extends Node3D

const HANDSHAKE: StringName = &"handshake"
const HANDSHAKE_LEFT_HANDED: StringName = &"handshake_left"
const WAVE: StringName = &"wave"
const LIFT_TROPHY: StringName = &"lift_trophy"
## Seconds a player takes to reach out
const HANDSHAKE_FADE: float = 0.35
## How high above the winner the confetti starts (m)
const CONFETTI_HEIGHT: float = 5.0
const HAND_BONES: Array[StringName] = [&"LeftHand", &"RightHand"]

@export var cameras: MatchCameras
@export var crowd: Crowd
@export var winner_look: FaceExpression
@export var loser_look: FaceExpression
@export_group("Handshake")
## Where the players meet at the net (m from its middle), how far from the net each stands, and from
## where they come
@export var meeting_x: float = -1.5
@export_range(0.2, 1.5, 0.01, "suffix:m") var net_distance: float = 0.55
@export_range(1.0, 8.0, 0.1, "suffix:m") var approach_distance: float = 2.9
## Seconds they have to get there
@export_range(1.0, 10.0, 0.1, "suffix:s") var approach_time: float = 5.0
@export var handshake_camera: Vector3 = Vector3(3.6, 1.5, 1.1)
@export_group("Wave")
## Where the winner walks waving, from and to (m from the net)
@export var wave_from: float = 8.5
@export var wave_to: float = 5.0
@export var wave_camera: Vector3 = Vector3(1.6, 1.25, 1.2)
@export_group("Trophy")
@export var trophy_distance: float = 6.5
@export var trophy_camera: Vector3 = Vector3(-1.2, 1.3, 1.6)
## Seconds the winner is seen with the trophy
@export_range(1.0, 20.0, 0.5, "suffix:s") var trophy_time: float = 8.0
## Where the hands hold the trophy (m, from its foot)
@export var trophy_grip: Vector3 = Vector3(0.0, 0.21, 0.0)

var _is_playing: bool = false
var _winner: Player

@onready var _camera: RitualCamera = $Camera
@onready var _trophy: Node3D = $Trophy
@onready var _confetti: GPUParticles3D = $Confetti


func _ready() -> void:
	_trophy.hide()
	_confetti.emitting = false


func is_playing() -> bool:
	return _is_playing


## Plays the ceremony of the match `winner` won, with the trophy if `is_final`; stop() ends it
## early.
func play(winner: Player, is_final: bool) -> void:
	_is_playing = true
	_winner = winner
	await _shake_hands()
	if _is_playing:
		await _wave()
	if _is_playing and is_final:
		await _lift_trophy()
	_is_playing = false


func stop() -> void:
	_is_playing = false
	if not _winner:
		return
	for player: Player in _players():
		player.controller.walk_to(null)
		player.looks_at = null
		player.model.racket_in_other_hand = false
		player.model.racket.show()
		player.model.expression = null
		player.model.animator.stop_gesture()
	if _trophy.visible:
		_winner.model.pose_recorder.modification_processed.disconnect(_carry_trophy)
	_trophy.hide()
	_confetti.emitting = false
	cameras.end_cutaways()
	_winner = null


## Keeps the trophy in the hands of the winner, once their pose is final.
func _carry_trophy() -> void:
	var skeleton: Skeleton3D = _winner.model.get_skeleton()
	var left: Vector3 = _hand(skeleton, HAND_BONES[0])
	var right: Vector3 = _hand(skeleton, HAND_BONES[1])
	var across: Vector3 = left - right
	across.y = 0.0
	_trophy.global_basis = Basis(Vector3.UP, atan2(-across.z, across.x))
	_trophy.global_position = (left + right) * 0.5 - _trophy.global_basis * trophy_grip


func _hand(skeleton: Skeleton3D, bone: StringName) -> Vector3:
	return (
		skeleton.global_transform
		* skeleton.get_bone_global_pose(skeleton.find_bone(bone))
		* Vector3(0.0, 0.08, 0.0)
	)


func _shake_hands() -> void:
	for player: Player in _players():
		var side: float = signf(player.global_position.z)
		player.place_at(Vector3(meeting_x, player.global_position.y, side * approach_distance))
		player.looks_at = player.opponent
		# The left-handed have the right hand free anyway.
		player.model.racket_in_other_hand = not player.model.left_handed
		player.controller.walk_to(Vector3(meeting_x, player.global_position.y, side * net_distance))
	var subjects: Array[Node3D] = [_winner, _winner.opponent]
	_camera.show_from(Vector3(meeting_x, 0.0, 0.0) + handshake_camera, subjects, 1.15, 2.3)
	cameras.activate(_camera)
	await _wait(approach_time, _have_arrived)
	if not _is_playing:
		return
	# The last centimeters, so that the hands meet
	for player: Player in _players():
		var spot := Vector3(
			meeting_x, player.global_position.y, signf(player.global_position.z) * net_distance
		)
		create_tween().tween_property(player, ^"global_position", spot, HANDSHAKE_FADE)
	_winner.model.expression = winner_look
	_winner.opponent.model.expression = loser_look
	var length: float = 0.0
	for player: Player in _players():
		var animation: StringName = HANDSHAKE_LEFT_HANDED if player.model.left_handed else HANDSHAKE
		player.model.animator.play_gesture(animation, 1, HANDSHAKE_FADE)
		length = player.model.animator.get_animation(animation).length
	crowd.cheer(0.7)
	await _wait(length)


func _have_arrived() -> bool:
	return _players().all(func(player: Player) -> bool: return player.get_movement_target() == null)


func _wave() -> void:
	var loser: Player = _winner.opponent
	loser.controller.walk_to(
		Vector3(-6.5, loser.global_position.y, signf(loser.global_position.z) * 2.5)
	)
	loser.looks_at = null
	_winner.looks_at = null
	_winner.model.racket_in_other_hand = false
	var side: float = signf(_winner.global_position.z)
	_winner.place_at(Vector3(0.0, _winner.global_position.y, side * wave_from))
	_winner.controller.walk_to(Vector3(0.0, _winner.global_position.y, side * wave_to))
	_show_winner(wave_camera, side, 1.35, 2.15)
	crowd.cheer(1.0)
	var animator: PlayerAnimator = _winner.model.animator
	animator.play_gesture(WAVE, 1, 0.3, false, true)
	await _wait(animator.get_animation(WAVE).length)


func _lift_trophy() -> void:
	var side: float = signf(_winner.global_position.z)
	var spot := Vector3(0.0, _winner.global_position.y, side * trophy_distance)
	_winner.place_at(spot)
	_winner.controller.walk_to(spot)
	_winner.model.racket.hide()
	_winner.model.animator.play_gesture(LIFT_TROPHY, 1, 0.0, true)
	_winner.model.pose_recorder.modification_processed.connect(_carry_trophy)
	_trophy.show()
	_confetti.global_position = Vector3(0.0, CONFETTI_HEIGHT, side * trophy_distance)
	_confetti.restart()
	_show_winner(trophy_camera, side, 1.6, 2.1)
	crowd.cheer(1.0)
	await _wait(trophy_time)


## Shows the winner from `from`, on the net side of its half (`side`).
func _show_winner(from: Vector3, side: float, aim_height: float, picture: float) -> void:
	var subjects: Array[Node3D] = [_winner]
	_camera.show_from(Vector3(from.x * side, from.y, from.z * side), subjects, aim_height, picture)


func _players() -> Array[Player]:
	return [_winner, _winner.opponent]


## Returns after `seconds`, once `is_over`, or as the ceremony is stopped.
func _wait(seconds: float, is_over: Callable = Callable()) -> void:
	var left: float = seconds
	while _is_playing and left > 0.0 and not (is_over.is_valid() and is_over.call()):
		await get_tree().process_frame
		left -= get_process_delta_time()
