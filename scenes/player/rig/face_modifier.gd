## Life in the player's face on top of the played animation: the eyes follow what the player
## watches before the head does, the player blinks, presses the eyes and mouth together as the
## racket meets the ball, breathes through the open mouth when exhausted, and shows the look of a
## reaction (see FaceExpression). Comes last: it needs the head where it is.
class_name FaceModifier
extends SkeletonModifier3D

@export var model: Model
@export_group("Bones")
@export var head_bone: StringName = &"Head"
@export var eye_bones: Array[StringName] = [&"LeftEye", &"RightEye"]
@export var upper_lid_bones: Array[StringName] = [&"orbicularis03.L", &"orbicularis03.R"]
@export var lower_lid_bones: Array[StringName] = [&"orbicularis04.L", &"orbicularis04.R"]
@export var jaw_bone: StringName = &"Jaw"
@export_group("Eyes")
## How far the eyes turn from the head (sideways and up or down), and the seconds they take
@export_range(0.0, 45.0, 1.0, "radians_as_degrees") var max_eye_turn: float = deg_to_rad(28.0)
@export_range(0.0, 45.0, 1.0, "radians_as_degrees") var max_eye_tilt: float = deg_to_rad(16.0)
@export_range(0.005, 0.2, 0.005, "suffix:s") var eye_time: float = 0.035
## Share of the eyes' tilt the upper lids go along with
@export_range(0.0, 1.0, 0.05) var lid_follow: float = 0.6
@export_group("Blinking")
## Seconds between two blinks (shortest, longest), and those a blink takes
@export var blink_pause: Vector2 = Vector2(1.8, 5.5)
@export_range(0.05, 0.5, 0.01, "suffix:s") var blink_time: float = 0.16
## How far the lids turn to close the eyes
@export_range(0.0, 60.0, 1.0, "radians_as_degrees") var upper_lid_turn: float = deg_to_rad(30.0)
@export_range(0.0, 60.0, 1.0, "radians_as_degrees") var lower_lid_turn: float = deg_to_rad(6.0)
@export_group("Effort")
## How far the eyes close at contact, and the seconds around it in which they do
@export_range(0.0, 1.0, 0.05) var squint: float = 0.35
@export_range(0.05, 1.0, 0.01, "suffix:s") var effort_time: float = 0.22
## How far the mouth opens in the effort of a stroke, and breathing heavily
@export_range(0.0, 30.0, 0.5, "radians_as_degrees") var effort_jaw: float = deg_to_rad(3.0)
@export_range(0.0, 30.0, 0.5, "radians_as_degrees") var breath_jaw: float = deg_to_rad(3.5)
## How far it opens to speak (see Model.speaking)
@export_range(0.0, 30.0, 0.5, "radians_as_degrees") var speaking_jaw: float = deg_to_rad(9.0)
## Seconds of a breath
@export_range(0.5, 5.0, 0.1, "suffix:s") var breath_time: float = 1.3
@export_group("Expression")
## Seconds a look takes to come up on the face
@export_range(0.05, 2.0, 0.05, "suffix:s") var expression_time: float = 0.3

## The look on the face, blended from those shown: jaw, closed eyes and moves of the bones (m)
var _jaw: float = 0.0
var _eyes_closed: float = 0.0
var _moves: Dictionary[StringName, Vector3] = {}
## Turn of the eyes from the head (yaw, pitch; rad)
var _gaze: Vector2 = Vector2.ZERO
var _blink_wait: float = 1.0
var _breath: float = 0.0


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var head: Transform3D = _head_frame(skeleton)
	_blink_wait -= delta
	if _blink_wait < -blink_time:
		_blink_wait = randf_range(blink_pause.x, blink_pause.y)
	_breath = fmod(_breath + delta / breath_time, 1.0)
	_gaze = _gaze.lerp(_wanted_gaze(head), 1.0 - exp(-maxf(delta, 0.0) / eye_time))

	var effort: float = _effort()
	_follow_expression(1.0 - exp(-maxf(delta, 0.0) / expression_time * 3.0))
	var closed: float = maxf(_blink_share(), effort * squint + _eyes_closed)
	var side: Vector3 = head.basis.x
	var eyes := Quaternion(head.basis.y, _gaze.x) * Quaternion(side, -_gaze.y)
	for bone in eye_bones:
		_turn(skeleton, bone, eyes)
	for bone in upper_lid_bones:
		_turn(skeleton, bone, Quaternion(side, upper_lid_turn * closed - _gaze.y * lid_follow))
	for bone in lower_lid_bones:
		_turn(skeleton, bone, Quaternion(side, -lower_lid_turn * closed))
	var breathing: float = model.exhaustion * (0.6 + 0.4 * sin(_breath * TAU))
	var jaw: float = maxf(effort_jaw * effort, breath_jaw * breathing)
	jaw = maxf(jaw, speaking_jaw * model.speaking)
	_turn(skeleton, jaw_bone, Quaternion(side, maxf(jaw, _jaw)))
	for bone in _moves:
		_move(skeleton, bone, head.basis * _moves[bone])


## Changes `share` of the way to the look of the reaction shown.
func _follow_expression(share: float) -> void:
	var expression: FaceExpression = model.expression
	_jaw = lerpf(_jaw, expression.jaw if expression else 0.0, share)
	_eyes_closed = lerpf(_eyes_closed, expression.eyes_closed if expression else 0.0, share)
	var wanted: Dictionary[StringName, Vector3] = {}
	if expression:
		for bone in expression.moves:
			var move: Vector3 = expression.moves[bone] * 0.001
			wanted[bone] = move
			if String(bone).ends_with(".L"):
				wanted[StringName(String(bone).trim_suffix(".L") + ".R")] = Vector3(
					-move.x, move.y, move.z
				)
	for bone: StringName in _moves.keys():
		_moves[bone] = _moves[bone].lerp(wanted.get(bone, Vector3.ZERO), share)
		if not wanted.has(bone) and _moves[bone].length() < 0.0001:
			_moves.erase(bone)
	for bone in wanted:
		if not _moves.has(bone):
			_moves[bone] = wanted[bone] * share


## The head in the skeleton's space: x to its left, y up, z where the face looks.
func _head_frame(skeleton: Skeleton3D) -> Transform3D:
	var bone: int = skeleton.find_bone(head_bone)
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	var rest: Basis = skeleton.get_bone_global_rest(bone).basis
	return Transform3D(
		pose.basis.orthonormalized() * rest.orthonormalized().inverse(),
		skeleton.get_bone_global_pose(skeleton.find_bone(eye_bones[0])).origin
	)


func _wanted_gaze(head: Transform3D) -> Vector2:
	if model.watched_point == null:
		return Vector2.ZERO
	var point: Vector3 = (
		model.get_seen_transform().affine_inverse() * (model.watched_point as Vector3)
	)
	var direction: Vector3 = head.affine_inverse() * point
	var yaw: float = atan2(direction.x, direction.z)
	var pitch: float = atan2(direction.y, Vector2(direction.x, direction.z).length())
	# What is behind the player is not to be seen: the eyes look ahead then.
	var behind: float = 1.0 - smoothstep(deg_to_rad(90.0), deg_to_rad(130.0), absf(yaw))
	return (
		Vector2(
			clampf(yaw, -max_eye_turn, max_eye_turn), clampf(pitch, -max_eye_tilt, max_eye_tilt)
		)
		* behind
	)


## How far (0 to 1) the eyes are closed in a blink: they close faster than they open.
func _blink_share() -> float:
	if _blink_wait > 0.0:
		return 0.0
	var progress: float = -_blink_wait / blink_time
	return smoothstep(0.0, 0.35, progress) * (1.0 - smoothstep(0.45, 1.0, progress))


## Effort (0 to 1) of the stroke being played, greatest as the racket meets the ball
func _effort() -> float:
	var from_contact: float = model.animator.get_seconds_from_contact()
	return 1.0 - smoothstep(0.0, effort_time, absf(from_contact))


## Turns `bone_name` by `turn` (in the skeleton's space).
func _turn(skeleton: Skeleton3D, bone_name: StringName, turn: Quaternion) -> void:
	var bone: int = skeleton.find_bone(bone_name)
	var parent: int = skeleton.get_bone_parent(bone)
	var parent_rotation: Quaternion = (
		skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion()
	)
	skeleton.set_bone_pose_rotation(
		bone,
		parent_rotation.inverse() * turn * parent_rotation * skeleton.get_bone_pose_rotation(bone)
	)


## Moves `bone_name` by `offset` (m, in the skeleton's space).
func _move(skeleton: Skeleton3D, bone_name: StringName, offset: Vector3) -> void:
	var bone: int = skeleton.find_bone(bone_name)
	var parent: Basis = skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis
	skeleton.set_bone_pose_position(
		bone, skeleton.get_bone_pose_position(bone) + parent.inverse() * offset
	)
