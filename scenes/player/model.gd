## Player model: body, appearance, animation and stroke clips (racket contact points). The body
## is an imported player body (see scenes/player/rig/player_body_import.gd): its rig and its
## meshes by slot (Body, Shirt, Shorts, Shoes, Hair). It can turn away from the player's facing,
## e.g. to run backward; the stroke clips keep the player's facing. The longer the match, the more
## the player sweats: the skin gets wet and shiny, the shirt soaks through, and when it tires drops
## now and then fly off its head. On clay and grass its clothes and legs get dirty, too.
class_name Model
extends Node3D

## Match time (s) the player stays dry, and after which about two thirds of the sweat and of the
## dirt are there: they come fast at first, so both show clearly after two or three games (about 6
## to 8 minutes), and then more and more slowly.
const DRY_MATCH_TIME: float = 60.0
const SWEAT_TIME: float = 480.0
const DIRT_TIME: float = 800.0
## A shirt as soaked as this is changed at the next change of ends (see MatchManager)
const SOAKED_SHIRT: float = 0.92
## How each garment gets wet and dirty (see garment in kit.gdshader)
const GARMENTS: Dictionary[StringName, int] = {
	&"Shirt": 1,
	&"Collar": 1,
	&"Shorts": 2,
	&"Shoes": 3,
	&"Socks": 4,
	&"Headband": 5,
	&"WristbandLeft": 5,
	&"WristbandRight": 5,
	&"Cap": 5,
}
## Sweat drops fly off in short bursts, only from a tired player (stamina below
## SWEAT_DROP_STAMINA) running: at most this many bursts per second (when exhausted, fully
## sweating and running at SWEAT_DROP_SPEED m/s or faster), each this long (s)
const SWEAT_DROP_STAMINA: float = 0.35
const SWEAT_DROP_SPEED: float = 5.0
const SWEAT_DROP_BURSTS: float = 0.6
const SWEAT_DROP_BURST_TIME: float = 0.3
## A forehand is hit with a closed stance, the player stepping into the ball, unless it has to run
## farther than this (m) to the side or the ball is there sooner than this (s): then the feet stay
## open. A backhand needs the full turn and is only hit open when there is no time for it at all.
const OPEN_FOREHAND_RUN: float = 1.8
const OPEN_FOREHAND_TIME: float = 0.95
const OPEN_BACKHAND_TIME: float = 0.7
## A ball farther than this (m) to the side of where the player reaches standing, which it only gets
## to at this average speed (m/s) or faster, is hit on the run
const RUNNING_STROKE_RUN: float = 2.2
const RUNNING_STROKE_SPEED: float = 3.2
## Distance (m) to the side a ball is met at without a step
const STANDING_REACH: float = 0.8
## Seconds the body takes to turn
const BODY_TURN_TIME: float = 0.36
## Eyebrows are this much darker than the hair, so light ones still show
const EYEBROW_DARKENING: float = 0.15
## Garments logos are printed on (see KitLogo)
const LOGO_SLOTS: Array[StringName] = [&"Shirt", &"Shorts", &"Shoes", &"Cap", &"Headband"]
## Hair on the arms and legs is nearer to this than that on the head
const BODY_HAIR_COLOR := Color(0.24, 0.16, 0.10)
const EYELASH_COLOR := Color(0.05, 0.035, 0.03)
## Bone the racket is held by (see the body's RacketAttachment)
const RACKET_GRIP_BONE: StringName = &"RacketGrip"
const CHEST_BONE: StringName = &"UpperChest"
## Hand that holds and tosses the ball for a serve in the clips (see the body's TossAttachment), and
## that of a left-handed player
const TOSS_HAND_BONE: StringName = &"LeftHand"
const LEFT_HANDED_TOSS_HAND_BONE: StringName = &"RightHand"
const TOES_BONES: Array[StringName] = [&"LeftToes", &"RightToes"]
## The round front of the shoe, relative to the toes' bone: its middle and radius (m)
const SHOE_FRONT := Vector3(0.0, 0.05, 0.0)
const SHOE_FRONT_RADIUS: float = 0.05
## Gesture that bounces the held ball, and its markers where the ball leaves the hand and is back
const DEFAULT_SERVE_BOUNCE: StringName = &"serve_bounce"
const BOUNCE_DROP_MARKER: StringName = &"drop"
const BOUNCE_CATCH_MARKER: StringName = &"catch"
## Share of a bounce's time the ball takes down to the ground, and share of each way it would do at
## constant speed (the rest is gravity's)
const BOUNCE_DOWN_SHARE: float = 0.45
const BOUNCE_STEADY_SHARE: float = 0.55
## The version of the strokes is drawn from this many: any number of versions up to 6 divides it, so
## that all are as likely
const VERSION_DRAWS: int = 60

## Appearance every player's appearance builds on
@export var base_appearance: PlayerAppearance
@export_group("Materials")
## Materials the body's slots are drawn with, which the appearance sets the textures and colors of:
## the skin (skin.gdshader), the eyes, the hair (strand_hair.gdshader), the eyebrows and the beard
## (short_hairs.gdshader), the eyelashes (hair.gdshader, taking the strands from the body's own
## texture), and the kit (kit.gdshader): the shirt and the shorts (with their folds), the cloth of
## the socks and the accessories, and the shoes
@export var skin_material: ShaderMaterial
@export var eye_material: StandardMaterial3D
@export var hair_material: ShaderMaterial
@export var short_hairs_material: ShaderMaterial
@export var eyelash_material: ShaderMaterial
@export var necklace_material: StandardMaterial3D
@export var shirt_material: ShaderMaterial
@export var shorts_material: ShaderMaterial
@export var cloth_material: ShaderMaterial
@export var shoes_material: ShaderMaterial
@export_group("")
@export var animator: PlayerAnimator
## Racket held in the right hand: moved onto the body's RacketAttachment, keeping its transform
## as the grip
@export var racket: Racket
## Sweat drops flying off the head: moved onto the body's HeadAttachment
@export var sweat_drops: GPUParticles3D
@export var cloth_motion: ClothMotion
## The last of the modifiers: the loose hems lying on the body
@export var cloth_bones: ClothBones
## The stroke animations a player swings, unless it has its own (see load_stroke_style)
@export var stroke_clips: Array[StrokeClip] = []
## Ball held in the tossing hand before the serve: moved onto the body's TossAttachment
@export var held_ball: Node3D
## Sound of that ball meeting the ground, bounced before the serve
@export var held_ball_bounce: AudioStreamPlayer3D
## Skeleton modifiers moving the body on top of the animation (see TorsoModifier and
## FootworkModifier): moved onto the body's skeleton
@export var modifiers: Array[SkeletonModifier3D] = []
## The one of them that makes a left-handed player of the animations
@export var mirror_modifier: MirrorModifier
## The last of them, after which the pose is final
@export var final_pose: FinalPose
## How far (m) the serve toss falls from its highest point before the racket meets it
@export_range(0.0, 1.0, 0.01, "suffix:m") var toss_drop: float = 0.6

## Whether the player wears the shirt: the body under it is whole
@export var wears_shirt: bool = true:
	set(value):
		wears_shirt = value
		if is_node_ready():
			_show_shirt()

## Whether the player plays left-handed (see load_handedness)
var left_handed: bool = false
## Whether the held ball is on its way to the ground and back
var is_ball_bouncing: bool:
	get:
		var flight: float = _bounce_flight()
		return held_ball.visible and flight > 0.0 and flight < 1.0
## The gesture bouncing the ball before the player's serve (see StrokeStyle.serve_bounce)
var serve_bounce: StringName = DEFAULT_SERVE_BOUNCE
## Stance the player hits its groundstrokes in, where there are clips for both
var stance: StrokeClip.Stance = StrokeClip.Stance.CLOSED
## The player's appearance merged onto the base appearance (see load_appearance)
var appearance: PlayerAppearance
## How much the player sweats, in [0, 1]
var sweat: float = 0.0
## How soaked the shirt is, in [0, 1]: less than the player after changing it
var shirt_sweat: float = 0.0
## How dirty the player is, in [0, 1]
var dirt: float = 0.0
## How exhausted the player is, in [0, 1]: it breathes through the mouth (see FaceModifier)
var exhaustion: float = 0.0
## How far (m, in the world) the hips lunge toward a ball out of the swing's reach (see
## FootworkModifier)
var lunge_shift: Vector3 = Vector3.ZERO

## Look on the player's face, null for none (see PlayerReactions)
var expression: FaceExpression = null
## How far (0 to 1) the mouth is open to speak (see Coach)
var speaking: float = 0.0
## Whether the player carries the racket in the other hand, e.g. to shake hands with the racket hand
## (see RacketGripModifier)
var racket_in_other_hand: bool = false

## Whether the chest stays turned to the net while the legs run elsewhere, as in a rally
var faces_net: bool = true
## Velocity (m/s) the player moves with and how fast it changes (m/s²), see move
var velocity: Vector3 = Vector3.ZERO
var acceleration: Vector3 = Vector3.ZERO
## Point the player looks at (usually the ball), null when it looks ahead
var watched_point: Variant = null

## Yaw (rad) of the body relative to the player's facing, in [-PI, PI]
var body_yaw: float = 0.0
## How far (m, in the world) the ball passes off the swing's contact point, and the share of it the
## racket reaches out by now (see reach_for)
var _reach: Vector3 = Vector3.ZERO
var _reach_share: float = 0.0
## Whether the stance is chosen for the ball coming in
var _stance_chosen: bool = false
## The yaw the body turns to (see turn_to), and how it gets there
var _wanted_yaw: float = 0.0
var _turn := SmoothFollow.new()
## Which version of its strokes the player swings next, of those there are (see StrokeClip.version),
## and which of its serve
var _version: int = 0
var _serve_version: int = 0
## The gestures bouncing the ball before each version of the serve
var _serve_bounces: Array[StringName] = [DEFAULT_SERVE_BOUNCE]
## The stroke clips the player swings: stroke_clips with the player's own (see load_stroke_style)
var _swung_clips: Array[StrokeClip] = []
## Where the racket's sweet spot meets the ball in the stroke clips asked for so far, in model space
## with the body facing the player's facing (see _contact_point)
var _contact_points: Dictionary[StrokeClip, Vector3] = {}
## Poses of the racket hand and all it hangs on at contact, by the animation (see
## ClipPose.bone_chain)
var _contact_chains: Dictionary[StringName, Array] = {}
## Clips a stroke is swung with, found once (see _fitting_clips)
var _found_clips: Dictionary[Vector4i, Array] = {}
## Skeleton in model space with the body facing the player's facing, and the racket's sweet spot
## relative to the racket grip bone
var _skeleton_in_model: Transform3D
var _racket_sweet_spot: Vector3
## Body transform facing the player's facing
var _body_base_transform: Transform3D

## Where the held ball lies in the tossing hand of the clips, and in that of the player
var _clip_ball_grip: Transform3D
var _held_ball_grip: Transform3D
## Whether the bounced ball is on its way back up
var _held_ball_rises: bool = false

## Seconds left of the current burst of sweat drops
var _drop_burst_left: float = 0.0
## Skin material, and the materials that show sweat and dirt
var _skin_material: ShaderMaterial
var _exerted_materials: Array[ShaderMaterial] = []

@onready var _body: Node3D = $Body
@onready var _skeleton: Skeleton3D = _body.get_node("%GeneralSkeleton")


func _ready() -> void:
	_clip_ball_grip = held_ball.transform
	_attach_to(_body)
	_body_base_transform = _body.transform
	set_body_yaw(0.0)
	load_stroke_style(null)
	load_handedness(false)
	_measure_body()


func _process(delta: float) -> void:
	_turn.value.y = body_yaw
	set_body_yaw(_turn.follow(Vector3(0.0, _wanted_yaw, 0.0), delta, BODY_TURN_TIME).y)
	var local: Vector3 = (global_basis * Basis(Vector3.UP, body_yaw)).inverse() * velocity
	animator.set_locomotion(Vector2(local.x, -local.z))
	if held_ball.visible:
		_place_held_ball()


## Shows `body` (an imported player body) instead of the scene's default body; none keeps the
## default.
func load_body(body: PackedScene) -> void:
	if body == null or body.resource_path == _body.scene_file_path:
		return
	var new_body: Node3D = body.instantiate()
	new_body.transform = _body.transform
	add_child(new_body)
	_attach_to(new_body)
	remove_child(_body)
	_body.free()
	new_body.name = &"Body"
	move_child(new_body, 0)
	_body = new_body
	_skeleton = new_body.get_node("%GeneralSkeleton")
	animator.clear_caches()
	_measure_body()


## Plays left- or right-handed. A left-handed player has every animation mirrored (the clips are of
## right-handed ones), the racket in the left hand (see MirrorModifier) and the ball for a serve in
## the right one.
func load_handedness(is_left_handed: bool) -> void:
	left_handed = is_left_handed
	animator.left_handed = left_handed
	mirror_modifier.active = left_handed
	_choose_toss_hand()


## Direction, in the world, of the player's forehand side.
func forehand_direction() -> Vector3:
	return -global_basis.x if left_handed else global_basis.x


## Swings the strokes of `style` in place of the model's; none swings the model's.
func load_stroke_style(style: StrokeStyle) -> void:
	_swung_clips = style.applied_to(stroke_clips) if style else stroke_clips
	_found_clips.clear()
	_serve_bounces.clear()
	_serve_bounces.append(style.serve_bounce if style else DEFAULT_SERVE_BOUNCE)
	if style:
		_serve_bounces.append_array(style.version_bounces)
	_serve_version = 0
	serve_bounce = _serve_bounces[0]
	for clip in _swung_clips:
		assert(
			animator.has_stroke_animation(clip.animation),
			"'%s' is not a stroke animation of the AnimationTree" % clip.animation
		)
		assert(
			animator.get_animation(clip.animation).has_marker(PlayerAnimator.HIT_MARKER),
			"'%s' has no 'hit' marker" % clip.animation
		)


## Chooses the stance and the version of the stroke once for every `ball` coming in (null: none in
## play), as soon as the opponent has hit it. The stance is chosen by how far and how soon it passes
## the player (see OPEN_FOREHAND_RUN and RUNNING_STROKE_RUN).
func update_stance(ball: Ball) -> void:
	var incoming: bool = (
		is_instance_valid(ball) and ball.velocity.z * signf(global_position.z) > 0.0
	)
	if incoming and not _stance_chosen:
		_choose_stance(ball)
		_choose_versions()
	_stance_chosen = incoming


func _choose_stance(ball: Ball) -> void:
	var passing: TrajectoryStep = null
	for step in ball.predict_trajectory():
		if step.bounces > 1:
			break
		passing = step
		if step.point.z * signf(global_position.z) >= absf(global_position.z):
			break
	if not passing:
		return
	var side: float = (passing.point - global_position).dot(forehand_direction())
	var is_open: bool = passing.time < OPEN_BACKHAND_TIME
	if side > 0.0:
		is_open = side - STANDING_REACH > OPEN_FOREHAND_RUN or passing.time < OPEN_FOREHAND_TIME
	stance = StrokeClip.Stance.OPEN if is_open else StrokeClip.Stance.CLOSED
	var run: float = absf(side) - STANDING_REACH
	if run > RUNNING_STROKE_RUN and run > RUNNING_STROKE_SPEED * passing.time:
		stance = StrokeClip.Stance.RUNNING


## Picks the versions the player hits its strokes in: those of the rally for the ball coming in, and
## that of its next serve already here, as a server takes its place by it before the point.
func _choose_versions() -> void:
	_version = randi() % VERSION_DRAWS
	_serve_version = randi() % _serve_bounces.size()
	serve_bounce = _serve_bounces[_serve_version]


## Moves the racket, the sweat drops and the held ball onto the attachments of `body`, and the
## modifiers onto its skeleton.
func _attach_to(body: Node3D) -> void:
	# Moving, it is lit by the probes of the stadium's baked light.
	for mesh: GeometryInstance3D in body.find_children("*", "GeometryInstance3D"):
		mesh.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	racket.reparent(body.get_node("%RacketAttachment"), false)
	sweat_drops.reparent(body.get_node("%HeadAttachment"), false)
	held_ball.reparent(body.get_node("%TossAttachment"), false)
	var skeleton: Skeleton3D = body.get_node("%GeneralSkeleton")
	for modifier in modifiers:
		modifier.reparent(skeleton, false)
	cloth_bones.hang_on(skeleton)
	_choose_toss_hand()


## Puts the held ball into the hand the player tosses it with.
func _choose_toss_hand() -> void:
	var attachment: BoneAttachment3D = held_ball.get_parent()
	attachment.bone_name = LEFT_HANDED_TOSS_HAND_BONE if left_handed else TOSS_HAND_BONE
	_held_ball_grip = _clip_ball_grip
	if left_handed:
		var skeleton: Skeleton3D = attachment.get_parent()
		var clip_hand: int = skeleton.find_bone(TOSS_HAND_BONE)
		var hand: int = skeleton.find_bone(LEFT_HANDED_TOSS_HAND_BONE)
		_held_ball_grip.origin = (
			skeleton.get_bone_global_rest(hand).affine_inverse()
			* (
				MirrorModifier.MIRROR
				* (skeleton.get_bone_global_rest(clip_hand) * _clip_ball_grip.origin)
			)
		)
	held_ball.transform = _held_ball_grip


## Reaches out for a ball passing `offset` (m, in the world) off the swing's contact point, `share`
## of the way.
func reach_for(offset: Vector3, share: float) -> void:
	_reach = offset
	_reach_share = share


## How far (m, in the world) the racket is reached out from the swing now
func get_reach() -> Vector3:
	return _reach * _reach_share


func get_skeleton() -> Skeleton3D:
	return _skeleton


## Where the skeleton is drawn: between the last two physics steps
func get_seen_transform() -> Transform3D:
	return _skeleton.get_global_transform_interpolated()


## Mesh of the body in `slot`, null if it has none.
func get_slot_mesh(slot: StringName) -> MeshInstance3D:
	return _body.find_child(slot, true, false)


## The player moves with `new_velocity` (m/s) from now on, `delta` seconds after it last changed.
func move(new_velocity: Vector3, delta: float) -> void:
	acceleration = (new_velocity - velocity) / delta
	velocity = new_velocity


## Lets the body turn toward `yaw` (rad, relative to the player's facing), always over its front (a
## player running back turns the side to the net it runs to, never its back).
func turn_to(yaw: float) -> void:
	_wanted_yaw = yaw


## Faces the net right away, for a player put somewhere else.
func face_net() -> void:
	move(Vector3.ZERO, INF)
	animator.carried_way = Vector3.ZERO
	_wanted_yaw = 0.0
	_turn.set_to(Vector3.ZERO)
	set_body_yaw(0.0)


## Yaw (rad, relative to the player's facing) of the chest in the stroke being played.
func get_stroke_chest_yaw() -> float:
	var chest: int = _skeleton.find_bone(CHEST_BONE)
	var rest: Quaternion = _skeleton.get_bone_global_rest(chest).basis.get_rotation_quaternion()
	var turn: Quaternion = animator.get_stroke_rotation(_skeleton, chest) * rest.inverse()
	var ahead: Vector3 = turn * Vector3.BACK
	return atan2(ahead.x, ahead.z)


func set_body_yaw(yaw: float) -> void:
	body_yaw = wrapf(yaw, -PI, PI)
	_body.transform = Transform3D(Basis(Vector3.UP, body_yaw)) * _body_base_transform


## Takes the measures of the current body the contact points depend on.
func _measure_body() -> void:
	var yaw: float = body_yaw
	set_body_yaw(0.0)
	_skeleton_in_model = global_transform.affine_inverse() * _skeleton.global_transform
	set_body_yaw(yaw)
	_racket_sweet_spot = racket.transform * racket.sweet_spot.position
	_contact_points.clear()
	_contact_chains.clear()
	_found_clips.clear()


## Where the racket's sweet spot is at the `hit` marker of `clip`, in model space.
func _contact_point(clip: StrokeClip) -> Vector3:
	if clip not in _contact_points:
		var animation: Animation = animator.get_animation(clip.animation)
		var hit_time: float = animation.get_marker_time(PlayerAnimator.HIT_MARKER)
		var grip: int = _skeleton.find_bone(RACKET_GRIP_BONE)
		_contact_points[clip] = _on_racket_side(
			(
				_skeleton_in_model
				* ClipPose.bone_pose(animation, _skeleton, grip, hit_time)
				* _racket_sweet_spot
			)
		)
	return _contact_points[clip]


## Poses of the racket hand and all it hangs on at the `hit` marker of `clip`.
func _contact_chain(clip: StrokeClip) -> Array[Transform3D]:
	if clip.animation not in _contact_chains:
		var animation: Animation = animator.get_animation(clip.animation)
		_contact_chains[clip.animation] = ClipPose.bone_chain(
			animation,
			_skeleton,
			_skeleton.find_bone(RACKET_GRIP_BONE),
			animation.get_marker_time(PlayerAnimator.HIT_MARKER)
		)
	return _contact_chains[clip.animation]


## `point` of a clip, in model space, where a left-handed player has it.
func _on_racket_side(point: Vector3) -> Vector3:
	return MirrorModifier.MIRROR * point if left_handed else point


## Swing that meets the ball of `stroke` at its contact height (or plays the first clip of its
## type without one): the two clips of its type whose contact heights lie around it, blended, or
## the lowest or highest clip for a ball below or above all of them. A groundstroke above its middle
## clip is prepared like that one.
func get_stroke_blend(stroke: Stroke) -> StrokeBlend:
	var clips: Array[StrokeClip] = _fitting_clips(stroke)
	if not stroke.step:
		return StrokeBlend.new(clips[0], clips[0], 0.0)
	var height: float = stroke.step.point.y - global_position.y
	if height <= _contact_point(clips[0]).y:
		return StrokeBlend.new(clips[0], clips[0], 0.0)
	for i in range(1, clips.size()):
		var high_height: float = _contact_point(clips[i]).y
		if height <= high_height:
			var low_height: float = _contact_point(clips[i - 1]).y
			var weight: float = inverse_lerp(low_height, high_height, height)
			return StrokeBlend.new(clips[i - 1], clips[i], weight, _is_rising(clips, i))
	if _is_rising(clips, clips.size() - 1):
		return StrokeBlend.new(clips[-2], clips[-1], 1.0, true)
	return StrokeBlend.new(clips[-1], clips[-1], 0.0)


## Whether a stroke up to the clip `index` of `clips` rises to the ball from the preparation of the
## clip below: the highest one of a groundstroke does.
func _is_rising(clips: Array[StrokeClip], index: int) -> bool:
	return (
		index == clips.size() - 1
		and index > 1
		and (
			clips[index].supports(Stroke.StrokeType.FOREHAND)
			or clips[index].supports(Stroke.StrokeType.BACKHAND)
		)
	)


## Clips to swing `stroke` with in the player's stance and version: for a ball to meet, from the
## lowest contact to the highest.
func _fitting_clips(stroke: Stroke) -> Array[StrokeClip]:
	var is_serve: bool = stroke.stroke_type == Stroke.StrokeType.SERVE
	var has_step: bool = stroke.step != null
	var key := Vector4i(
		stroke.stroke_type, stance, _serve_version if is_serve else _version, int(has_step)
	)
	if key in _found_clips:
		return _found_clips[key]
	var clips: Array[StrokeClip] = _swung_clips.filter(
		func(clip: StrokeClip) -> bool: return clip.supports(stroke.swung_type())
	)
	clips = _of_stance(clips)
	assert(not clips.is_empty(), "Model: no StrokeClip for stroke type %d" % stroke.stroke_type)
	clips = _of_one_version(clips, key.z)
	if has_step:
		clips.sort_custom(
			func(a: StrokeClip, b: StrokeClip) -> bool:
				return _contact_point(a).y < _contact_point(b).y
		)
	_found_clips[key] = clips
	return clips


## Those of the `clips` of one kind of stroke that are hit in the player's stance. A stroke there is
## no running clip for (e.g. a slice) is hit on the run like one in an open stance.
func _of_stance(clips: Array[StrokeClip]) -> Array[StrokeClip]:
	var fitting: Array[StrokeClip] = clips.filter(
		func(clip: StrokeClip) -> bool: return clip.has_stance(stance)
	)
	if fitting.is_empty() and stance == StrokeClip.Stance.RUNNING:
		return clips.filter(
			func(clip: StrokeClip) -> bool: return clip.has_stance(StrokeClip.Stance.OPEN)
		)
	return fitting


## Those of the `clips` of one kind of stroke that are of the version `number`.
func _of_one_version(clips: Array[StrokeClip], number: int) -> Array[StrokeClip]:
	var versions: Array[int] = []
	for clip in clips:
		if clip.version not in versions:
			versions.append(clip.version)
	versions.sort()
	var version: int = versions[number % versions.size()]
	return clips.filter(func(clip: StrokeClip) -> bool: return clip.version == version)


## World position where the racket meets the ball when the player swings `swing` facing its
## facing.
func get_contact_point(swing: StrokeBlend) -> Vector3:
	if swing.low == swing.high or swing.weight == 0.0:
		return global_transform * _contact_point(swing.low)
	if swing.weight == 1.0:
		return global_transform * _contact_point(swing.high)
	var grip: Transform3D = ClipPose.blended_pose(
		_contact_chain(swing.low), _contact_chain(swing.high), swing.weight
	)
	return global_transform * _on_racket_side(_skeleton_in_model * grip * _racket_sweet_spot)


## World position where the racket meets the ball for the given stroke.
func get_racket_contact_point(stroke: Stroke) -> Vector3:
	return get_contact_point(get_stroke_blend(stroke))


## Where the racket is with `skeleton` in its current pose, relative to it.
func get_racket_pose(skeleton: Skeleton3D) -> Transform3D:
	var grip: int = skeleton.find_bone(RACKET_GRIP_BONE)
	return skeleton.get_bone_global_pose(grip) * racket.transform


## Height (m) the racket meets a smashed ball at.
func get_smash_height() -> float:
	var smash := Stroke.new()
	smash.stroke_type = Stroke.StrokeType.SMASH
	return get_contact_point(get_stroke_blend(smash)).y


## How far (m) the tips of the feet reach in front of the player standing ready to serve.
func get_serve_reach() -> float:
	var bounce: Animation = animator.get_animation(serve_bounce)
	var reach: float = 0.0
	for bone in TOES_BONES:
		var toes: Transform3D = (
			_skeleton_in_model
			* ClipPose.bone_pose(bounce, _skeleton, _skeleton.find_bone(bone), 0.0)
		)
		reach = maxf(reach, SHOE_FRONT_RADIUS - (toes * SHOE_FRONT).z)
	return reach


## Shows or hides the ball in the tossing hand.
func hold_ball(holding: bool) -> void:
	held_ball.visible = holding


## How far the held ball is on its way to the ground and back: up to 0 it is still in the hand,
## from 1 on it is back there.
func _bounce_flight() -> float:
	if animator.get_gesture().is_empty():
		return 0.0
	var bounce: Animation = animator.get_animation(animator.get_gesture())
	if not bounce.has_marker(BOUNCE_DROP_MARKER):
		return 0.0
	return inverse_lerp(
		bounce.get_marker_time(BOUNCE_DROP_MARKER),
		bounce.get_marker_time(BOUNCE_CATCH_MARKER),
		animator.get_gesture_time()
	)


## Puts the held ball into the tossing hand, or on its way to the ground and back during a bounce.
func _place_held_ball() -> void:
	held_ball.transform = _held_ball_grip
	var flight: float = _bounce_flight()
	var rises: bool = flight >= BOUNCE_DOWN_SHARE and flight < 1.0
	if rises and not _held_ball_rises:
		held_ball_bounce.play()
	_held_ball_rises = rises
	if flight <= 0.0 or flight >= 1.0:
		return
	# Seen from the ground, the way up is the way down played backward.
	var fallen: float = (
		flight / BOUNCE_DOWN_SHARE
		if flight < BOUNCE_DOWN_SHARE
		else (1.0 - flight) / (1.0 - BOUNCE_DOWN_SHARE)
	)
	var drop: float = fallen * lerpf(fallen, 1.0, BOUNCE_STEADY_SHARE)
	held_ball.global_position.y = lerpf(
		held_ball.global_position.y, global_position.y + Ball.RADIUS, drop
	)


## Tosses `ball` from the tossing hand, where it replaces the held ball: up so that it falls
## toss_drop from its highest point onto the contact point of the serve being played. Returns the
## seconds until it gets there.
func toss(ball: Ball) -> float:
	held_ball.transform = _held_ball_grip
	var release: Vector3 = held_ball.global_position
	var contact: Vector3 = get_contact_point(animator.get_stroke())
	var flight_time: float = _toss_flight_time(release, contact)
	ball.initial_position = release
	ball.initial_velocity = ball.velocity_to_reach(release, contact, flight_time)
	hold_ball(false)
	return flight_time


## Seconds until the racket meets the ball of the serve being played, before its toss: until the
## `toss` marker, and the flight of the toss from where the hand will be then.
func get_serve_seconds_to_contact() -> float:
	var serve: StrokeBlend = animator.get_stroke()
	var animation: Animation = animator.get_animation(serve.low.animation)
	var hand: Transform3D = ClipPose.bone_pose(
		animation,
		_skeleton,
		_skeleton.find_bone(TOSS_HAND_BONE),
		animation.get_marker_time(PlayerAnimator.TOSS_MARKER)
	)
	var release: Vector3 = (
		global_transform * _on_racket_side(_skeleton_in_model * hand * _clip_ball_grip.origin)
	)
	return (
		animator.seconds_until_marker(PlayerAnimator.TOSS_MARKER)
		+ _toss_flight_time(release, get_contact_point(serve))
	)


## Pose of the model for a replay: the animation and the body's yaw.
func get_snapshot() -> Dictionary:
	var snapshot: Dictionary = animator.get_snapshot()
	snapshot["body_yaw"] = body_yaw
	snapshot["holds_ball"] = held_ball.visible
	snapshot["velocity"] = velocity
	snapshot["watched_point"] = watched_point
	return snapshot


## Reproduce a pose recorded with `get_snapshot` (used by replays).
func apply_snapshot(snapshot: Dictionary) -> void:
	set_body_yaw(snapshot["body_yaw"])
	hold_ball(snapshot["holds_ball"])
	velocity = snapshot["velocity"]
	watched_point = snapshot["watched_point"]
	animator.apply_snapshot(snapshot)


## Seconds a toss from `release` takes to rise and fall toss_drop from its highest point onto
## `contact`.
func _toss_flight_time(release: Vector3, contact: Vector3) -> float:
	var rise: float = contact.y + toss_drop - release.y
	assert(rise > 0.0, "The toss is released above its highest point")
	return sqrt(2.0 * rise / Ball.GRAVITY) + sqrt(2.0 * toss_drop / Ball.GRAVITY)


## Shows the player's appearance on top of the base appearance, in the outfit `worn` or else in its
## usual one.
func load_appearance(player_appearance: PlayerAppearance, worn: KitDesign = null) -> void:
	appearance = player_appearance.merged_onto(base_appearance)
	if worn:
		appearance.kit = worn
	var kit: KitDesign = appearance.kit
	var beard_color: Color = appearance.beard_color
	if beard_color == PlayerAppearance.UNSET_COLOR:
		beard_color = appearance.hair_color
	_skin_material = _dress(
		&"Body",
		skin_material,
		{
			"skin_texture": appearance.skin_texture,
			"tint": appearance.skin_tint,
			"beard_color": beard_color,
			"hair_color": appearance.hair_color,
			"face_texture": appearance.face_texture,
			"plain_face_texture": appearance.plain_face_texture,
			"muscle_definition": appearance.muscle_definition,
			"body_hair": appearance.body_hair,
			"body_hair_color": appearance.hair_color.lerp(BODY_HAIR_COLOR, 0.35),
			"tan_strength": appearance.sun_tan,
		}
	)
	var eyes: StandardMaterial3D = eye_material.duplicate()
	eyes.albedo_texture = appearance.eye_texture
	_slot_mesh(&"Eyes").material_override = eyes
	if _has_slot(&"Hair"):
		_dress(&"Hair", hair_material, {"hair_color": appearance.hair_color})
	if _has_slot(&"Eyebrows"):
		_dress(
			&"Eyebrows",
			short_hairs_material,
			{"hair_color": appearance.hair_color.darkened(EYEBROW_DARKENING)}
		)
	_dress(
		&"Eyelashes",
		eyelash_material,
		{"hair_texture": _body_texture(&"Eyelashes"), "hair_color": EYELASH_COLOR}
	)
	if _has_slot(&"Beard"):
		_dress(&"Beard", short_hairs_material, {"hair_color": beard_color})
	if _has_slot(&"Cap"):
		_dress(&"Cap", cloth_material, {"pattern": null, "main_color": kit.accessory_color})
	if _has_slot(&"Collar"):
		_dress(
			&"Collar",
			cloth_material,
			{
				"pattern": null,
				"main_color": collar_color(kit),
				"sticking": 0.0,
			}
		)
	if _has_slot(&"Necklace"):
		_slot_mesh(&"Necklace").material_override = necklace_material
	_dress(
		&"Shirt",
		shirt_material,
		{
			"pattern": kit.shirt_pattern,
			"main_color": kit.shirt_color,
			"second_color": kit.shirt_second_color,
			"trim_color": kit.shirt_trim_color,
		}
	)
	_dress(
		&"Shorts",
		shorts_material,
		{
			"pattern": kit.shorts_pattern,
			"main_color": kit.shorts_color,
			"second_color": kit.shorts_second_color,
			"trim_color": kit.shorts_trim_color,
		}
	)
	_dress(
		&"Socks",
		cloth_material,
		{
			"pattern": kit.socks_pattern,
			"main_color": kit.socks_color,
			"trim_color": kit.socks_stripe_color,
		}
	)
	_dress(
		&"Shoes",
		shoes_material,
		{
			"main_color": kit.shoes_color,
			"second_color": kit.shoes_sole_color,
			"trim_color": kit.shoes_trim_color,
		}
	)
	for slot in [&"Headband", &"WristbandLeft", &"WristbandRight"]:
		_dress(slot, cloth_material, {"pattern": null, "main_color": kit.accessory_color})
	for slot in LOGO_SLOTS:
		if _has_slot(slot):
			_print_logos(slot, kit.get_logos(slot))
	_slot_mesh(&"Headband").visible = kit.headband
	_slot_mesh(&"WristbandLeft").visible = kit.wristbands
	_slot_mesh(&"WristbandRight").visible = kit.wristbands
	_exerted_materials = [_skin_material]
	for slot in GARMENTS:
		if _has_slot(slot):
			var garment: ShaderMaterial = _slot_mesh(slot).material_override
			garment.set_shader_parameter("garment", GARMENTS[slot])
			_exerted_materials.append(garment)
	set_exertion(sweat, dirt, shirt_sweat)
	_show_shirt()


## Sweats and gets dirty as after `seconds` of match time on the court played on, the shirt as after
## `shirt_seconds` of it.
func exert_after_match_time(seconds: float, shirt_seconds: float = seconds) -> void:
	set_exertion(
		_sweat_after(seconds),
		CourtSurface.current.dirtiness * (1.0 - exp(-seconds / DIRT_TIME)),
		_sweat_after(shirt_seconds)
	)


## Sets how much the player sweats, how dirty it is and how soaked the shirt is, all in [0, 1].
func set_exertion(sweat_level: float, dirt_level: float, shirt_level: float = sweat_level) -> void:
	sweat = sweat_level
	dirt = dirt_level
	shirt_sweat = shirt_level
	for material in _exerted_materials:
		material.set_shader_parameter("sweat", sweat)
		material.set_shader_parameter("dirt", dirt)
		material.set_shader_parameter("dirt_color", CourtSurface.current.dirt_color)
	for slot: StringName in [&"Shirt", &"Collar"]:
		if _has_slot(slot) and _slot_mesh(slot).material_override:
			var material: ShaderMaterial = _slot_mesh(slot).material_override
			material.set_shader_parameter("sweat", shirt_sweat)
			# A fresh shirt is clean, too
			material.set_shader_parameter("dirt", dirt * shirt_sweat / maxf(sweat, 0.001))


## How much one sweats after `seconds` of match time in the weather played in.
func _sweat_after(seconds: float) -> float:
	var sweating_seconds: float = seconds * MatchConditions.current.sweating()
	return 1.0 - exp(-maxf(sweating_seconds - DRY_MATCH_TIME, 0.0) / SWEAT_TIME)


func _show_shirt() -> void:
	_slot_mesh(&"Shirt").visible = wears_shirt
	if _has_slot(&"Collar"):
		_slot_mesh(&"Collar").visible = wears_shirt
	if _skin_material:
		_skin_material.set_shader_parameter("shirt_worn", wears_shirt)
		var shorts: ShaderMaterial = _slot_mesh(&"Shorts").material_override
		shorts.set_shader_parameter("under_shirt", wears_shirt)


## Now and then sheds a burst of sweat drops while running at `speed` (m/s) tired
## (`stamina_ratio` low): more often the more tired, the sweatier and the faster.
func shed_sweat(speed: float, stamina_ratio: float, delta: float) -> void:
	_drop_burst_left -= delta
	if _drop_burst_left <= 0.0:
		var tiredness: float = clampf(
			inverse_lerp(SWEAT_DROP_STAMINA, 0.0, stamina_ratio), 0.0, 1.0
		)
		var rate: float = (
			SWEAT_DROP_BURSTS * tiredness * sweat * clampf(speed / SWEAT_DROP_SPEED, 0.0, 1.0)
		)
		if randf() < rate * delta:
			_drop_burst_left = SWEAT_DROP_BURST_TIME
	sweat_drops.emitting = _drop_burst_left > 0.0


## Color of a polo shirt's collar: the shirt's, or the trim's when the kit has one there.
static func collar_color(kit: KitDesign) -> Color:
	return kit.shirt_trim_color if kit.collar_trimmed else kit.shirt_color


## Whether the body has a mesh in `slot`: not every one has eyebrows (a face
## painted from photos has its own), a beard, a cap, a collar or a necklace.
func _has_slot(slot: StringName) -> bool:
	return get_slot_mesh(slot) != null


## Mesh of the body in `slot`.
func _slot_mesh(slot: StringName) -> MeshInstance3D:
	var mesh: MeshInstance3D = get_slot_mesh(slot)
	assert(mesh != null, "The body %s has no %s mesh" % [_body.scene_file_path, slot])
	return mesh


## Draws the mesh in `slot` with a copy of `material` with the shader `parameters`; returns the
## copy.
func _dress(slot: StringName, material: ShaderMaterial, parameters: Dictionary) -> ShaderMaterial:
	var dressed: ShaderMaterial = material.duplicate()
	for parameter in parameters:
		dressed.set_shader_parameter(parameter, parameters[parameter])
	_slot_mesh(slot).material_override = dressed
	return dressed


## Prints `logos` on the garment in `slot`.
func _print_logos(slot: StringName, logos: Array[KitLogo]) -> void:
	var material: ShaderMaterial = _slot_mesh(slot).material_override
	material.set_shader_parameter("logo_count", logos.size())
	material.set_shader_parameter("logos_mirrored", slot == &"Shoes")
	material.set_shader_parameter(
		"logo_textures", logos.map(func(logo: KitLogo) -> Texture2D: return logo.texture)
	)
	# As vectors: colors in an array would be converted to linear ones once more
	var colors := PackedVector4Array()
	for logo in logos:
		var color: Color = logo.color.srgb_to_linear()
		colors.append(Vector4(color.r, color.g, color.b, color.a))
	material.set_shader_parameter("logo_colors", colors)
	material.set_shader_parameter(
		"logo_places", logos.map(func(logo: KitLogo) -> Projection: return logo.get_projection())
	)


## The texture the body brings for the mesh in `slot` (the strands of its eyelashes).
func _body_texture(slot: StringName) -> Texture2D:
	var material: BaseMaterial3D = _slot_mesh(slot).mesh.surface_get_material(0)
	assert(
		material and material.albedo_texture,
		"The %s of the body %s has no texture" % [slot, _body.scene_file_path]
	)
	return material.albedo_texture
