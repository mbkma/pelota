## First person view of a player: the camera is where the player's eyes are and looks where a
## tennis player looks.
## - It goes with the head, but the bobbing of the steps is taken out, as the eyes and the brain do.
## - Without a ball it looks over the net at the opponent. A ball draws the gaze along: only partly
##   while it is in the middle of the view, all the way before it could leave it. The gaze never
##   turns further from the net than the neck does easily, so the court stays in sight.
## - The view angle never changes, so a ball that grows quickly is a fast one.
## The own racket, arms and body are in the picture; what sits on the own head is not, as no one
## sees it, nor are the head itself and the shirt right under the chin (own_eyes.gdshaderinc).
## Directions are those of the player facing the net, wherever it looks (see ShotAim).
class_name PlayerEyes
extends Camera3D

const LEFT_EYE: StringName = &"LeftEye"
const RIGHT_EYE: StringName = &"RightEye"
## What sits on the head: drawn on a layer of its own, which the player's own eyes do not see
const HEAD_SLOTS: Array[StringName] = [
	&"Hair",
	&"Cap",
	&"Headband",
	&"Eyebrows",
	&"Eyelashes",
	&"Eyes",
	&"Beard",
	&"Collar",
	&"Necklace",
]
## Meshes with the head itself and with the shirt
const COVERING_SLOTS: Array[StringName] = [&"Body", &"Shirt"]
## Layer (1 to 20) of the head of the player of team 0; that of team 1 is the next one
const FIRST_HEAD_LAYER: int = 19
## A player that moves this far (m) from one picture to the next was put there: the view cuts.
const CUT_DISTANCE: float = 1.0
## Height (m) the opponent is looked at
const OPPONENT_HEIGHT: float = 1.0
## A ball further (m) behind the eyes than this is no longer looked at.
const BEHIND: float = 0.3
## A ball closer (m) to the eyes than this does not turn them any further: it is past in a moment.
const TOO_CLOSE: float = 0.35

@export var player: Player
@export var teeth: Node3D
@export_group("Head")
## How far (m) the camera is in front of the eyes and above them, so that the arm of the
## follow-through passes below it instead of through it
@export_range(0.0, 0.2, 0.005, "suffix:m") var before_eyes: float = 0.1
@export_range(0.0, 0.2, 0.005, "suffix:m") var above_eyes: float = 0.11
## Seconds the camera takes to follow the head (relative to the player), and how far (m) it is
## behind at most: small movements are taken out, large ones like a lunge are not
@export_range(0.05, 2.0, 0.01, "suffix:s") var sway_time: float = 0.5
@export_range(0.0, 0.2, 0.005, "suffix:m") var sway_room: float = 0.05
@export_group("Gaze")
## Share of the way to the ball the gaze turns while the ball is well in the view
@export_range(0.0, 1.0, 0.01) var ball_share: float = 0.45
## The furthest (degrees) the ball gets from the middle of the view to the side, up and down
@export_range(0.0, 60.0, 0.5, "suffix:°") var side_room: float = 24.0
@export_range(0.0, 40.0, 0.5, "suffix:°") var height_room: float = 14.0
## The furthest (degrees) the gaze turns from the net to the side, up and down
@export_range(0.0, 90.0, 0.5, "suffix:°") var max_side: float = 42.0
@export_range(0.0, 80.0, 0.5, "suffix:°") var max_up: float = 60.0
## The same up while serving: the toss is just in the view, and the eyes are soon back on the court.
@export_range(0.0, 80.0, 0.5, "suffix:°") var max_up_serving: float = 50.0
@export_range(0.0, 80.0, 0.5, "suffix:°") var max_down: float = 28.0
## How far (degrees) below the opponent the gaze rests, to see more of the court
@export_range(-10.0, 20.0, 0.5, "suffix:°") var rest_down: float = 6.0
## Seconds the gaze takes to turn after the ball, and back to the opponent
@export_range(0.05, 1.0, 0.01, "suffix:s") var turn_time: float = 0.28
@export_range(0.05, 2.0, 0.01, "suffix:s") var return_time: float = 0.6

## Where the eyes are, relative to the player and its facing
var _place := SmoothFollow.new()
## Where they look: to the right (x) and up (y), in rad from straight at the net
var _gaze := SmoothFollow.new()
var _last_origin: Vector3 = Vector3.INF
var _left_eye: int = -1
var _right_eye: int = -1


## Looks through the eyes of `model`, a body just loaded, which no longer see the own head. They
## move with its final pose of every frame.
func wear(model: Model) -> void:
	var layer: int = 1 << (FIRST_HEAD_LAYER - 1 + player.team_index)
	cull_mask &= ~layer
	for slot in HEAD_SLOTS:
		var mesh: MeshInstance3D = model.get_slot_mesh(slot)
		if mesh:
			mesh.layers = layer
	for mesh: MeshInstance3D in teeth.find_children("*", "MeshInstance3D", true, false):
		mesh.layers = layer
	# The skin and the shirt leave out what is in front of the own eyes (own_eyes.gdshaderinc).
	for slot in COVERING_SLOTS:
		var covering := model.get_slot_mesh(slot).material_override as ShaderMaterial
		covering.set_shader_parameter(&"head_layer", layer)
	_left_eye = model.get_skeleton().find_bone(LEFT_EYE)
	_right_eye = model.get_skeleton().find_bone(RIGHT_EYE)
	if not model.final_pose.modification_processed.is_connected(_look):
		model.final_pose.modification_processed.connect(_look)


func _look() -> void:
	var delta: float = get_process_delta_time()
	var seen: Transform3D = player.get_global_transform_interpolated()
	var cuts: bool = seen.origin.distance_to(_last_origin) > CUT_DISTANCE
	_last_origin = seen.origin
	# Everything relative to the player facing the net, so that nothing lags behind when it runs
	var facing := Transform3D(Basis(Vector3.UP, player.rotation.y), seen.origin)
	var eyes: Vector3 = facing.affine_inverse() * _eyes()
	if cuts:
		_place.set_to(eyes)
	else:
		_place.follow(eyes, delta, sway_time)
	var from: Vector3 = eyes + (_place.value - eyes).limit_length(sway_room)

	var rest: Vector2 = _rest_gaze(facing, from)
	var ball: Variant = _ball_place(facing, from)
	var wanted: Vector2 = rest if ball == null else _gaze_at_ball(rest, ball)
	if cuts:
		_gaze.set_to(Vector3(wanted.x, wanted.y, 0.0))
	else:
		var time: float = return_time if ball == null else turn_time
		_gaze.follow(Vector3(wanted.x, wanted.y, 0.0), delta, time)
	var look := Basis.from_euler(Vector3(_gaze.value.y, -_gaze.value.x, 0.0))
	global_transform = (
		facing * Transform3D(look, from + look * Vector3(0.0, above_eyes, -before_eyes))
	)


## Shows `camera` (of a split screen) what these eyes see.
func show_in(camera: Camera3D) -> void:
	camera.global_transform = global_transform
	camera.fov = fov
	camera.near = near
	camera.cull_mask = cull_mask


## Point in the lower middle of the view, `ahead` (m) of the eyes and `below` (m) the line they look
## along: for signs that are above the player's head for others.
func sign_point(ahead: float, below: float) -> Vector3:
	return global_transform * Vector3(0.0, -below, -ahead)


## Between the eyes, where they are drawn
func _eyes() -> Vector3:
	var skeleton: Skeleton3D = player.model.get_skeleton()
	var middle: Vector3 = (
		(
			skeleton.get_bone_global_pose(_left_eye).origin
			+ skeleton.get_bone_global_pose(_right_eye).origin
		)
		* 0.5
	)
	return player.model.get_seen_transform() * middle


## The gaze over the net to the opponent
func _rest_gaze(facing: Transform3D, from: Vector3) -> Vector2:
	var opponent: Vector3 = player.session.get_opponent_position(player)
	opponent.y = OPPONENT_HEIGHT
	var gaze: Vector2 = _angles(facing.affine_inverse() * opponent - from)
	return _within_reach(gaze - Vector2(0.0, deg_to_rad(rest_down)))


## Where the ball is, relative to the eyes; null without one to look at
func _ball_place(facing: Transform3D, from: Vector3) -> Variant:
	var ball: Ball = player.ball
	if ball == null or not ball.is_visible_in_tree():
		return null
	var place: Vector3 = facing.affine_inverse() * ball.get_global_transform_interpolated().origin
	place -= from
	return null if place.z > BEHIND else place


func _gaze_at_ball(rest: Vector2, ball: Vector3) -> Vector2:
	if ball.length() < TOO_CLOSE:
		return Vector2(_gaze.value.x, _gaze.value.y)
	var at_ball: Vector2 = _angles(ball)
	var room := Vector2(deg_to_rad(side_room), deg_to_rad(height_room))
	var wanted: Vector2 = rest.lerp(at_ball, ball_share)
	return _within_reach(wanted.clamp(at_ball - room, at_ball + room))


func _within_reach(gaze: Vector2) -> Vector2:
	var side: float = deg_to_rad(max_side)
	var is_serving: bool = player.get_lifecycle_bus().get_phase() == MatchLifecycleBus.Phase.SERVING
	var up: float = deg_to_rad(max_up_serving if is_serving else max_up)
	return gaze.clamp(Vector2(-side, -deg_to_rad(max_down)), Vector2(side, up))


## `direction` (relative to the player facing the net) in rad to the right (x) and up (y)
static func _angles(direction: Vector3) -> Vector2:
	var level: float = Vector2(direction.x, direction.z).length()
	return Vector2(atan2(direction.x, -direction.z), atan2(direction.y, level))
