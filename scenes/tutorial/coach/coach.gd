## The coach of the tutorial: a player who talks (see CoachVoice), takes balls out of the basket
## beside him and plays them to the pupil with his racket. In a rally he plays on like the partner
## in a drill (see WarmUpController).
class_name Coach
extends Player

## Seconds the hand takes to the basket, stays in it and takes back
const REACH_TIME: float = 0.7
const GRAB_TIME: float = 0.22
const LIFT_TIME: float = 0.6
## Balls slower than this (m/s) he feeds with an easy swing (see HandFeed); faster ones he
## hits like in a match
const FEED_SPEED: float = 28.0
## Seconds before the contact the hand lets go in those
const DROP_TIME: float = 0.5
## Seconds of a stroke's preparation that are seen
const SWING_TIME: float = 1.15
## Height (m) the racket meets a ball at that is fed
const FEED_HEIGHT: float = 0.95
## Seconds he takes to lift the basket, and to put it down
const CARRY_TIME: float = 0.6
## Farther away than this (m) the basket is out of reach: he has balls in his pocket, too
const REACH_DISTANCE: float = 1.2
## Seconds the mouth and the arm take to follow the voice
const MOUTH_TIME: float = 0.05
const ARM_TIME: float = 0.35

@export var arm: CoachArmModifier
@export var voice: CoachVoice
## Where the basket stands beside him (x to his racket side, y ahead)
@export var basket_offset := Vector2(-0.83, 0.12)
## Where he holds the free hand speaking, seen from the model
@export var talking_point := Vector3(-0.3, 1.12, -0.36)
## Where his pocket with balls is, seen from the model
@export var pocket_point := Vector3(-0.2, 0.9, -0.02)
@export var smile: FaceExpression
@export var praise: Array[PlayerReaction] = []

## The basket he takes the balls from
var basket: BallBasket

## Whether he feeds a ball now
var _is_feeding: bool = false
## Whether he has the basket in his hand, and how far (0 to 1) it is lifted
var _is_carrying: bool = false
var _lifted: float = 0.0
var _carry_tween: Tween


func _ready() -> void:
	super()
	var skeleton: Skeleton3D = model.get_skeleton()
	arm.model = model
	arm.grip = skeleton.find_children("*", "RacketGripModifier", true, false)[0]
	arm.talking_point = talking_point
	arm.reparent(skeleton, false)
	skeleton.move_child(arm, model.modifiers.back().get_index())


func _process(delta: float) -> void:
	super(delta)
	model.speaking = lerpf(model.speaking, voice.mouth(), 1.0 - exp(-delta / MOUTH_TIME))
	var is_busy: bool = _is_feeding or arm.basket_share > 0.0 or model.velocity.length() > 0.2
	var explains: bool = voice.playing and not is_busy
	arm.talking_share = move_toward(arm.talking_share, float(explains), delta / ARM_TIME)


func _physics_process(delta: float) -> void:
	super(delta)
	if _is_carrying:
		_carry_basket()
	elif arm.basket_share > 0.3 and _reaches_basket():
		model.watched_point = basket.balls_point()


## Stands beside the basket at `spot`, and puts it there.
func stand_at(spot: Vector3) -> void:
	_end_carrying()
	place_at(spot)
	basket.place(spot + basis * Vector3(basket_offset.x, 0.0, -basket_offset.y))


## Takes the basket in his free hand, to walk with it until put_basket_down.
func lift_basket() -> void:
	arm.basket_point = basket.rim_point(global_position)
	_carry_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_carry_tween.tween_property(arm, ^"basket_share", 1.0, REACH_TIME)
	_carry_tween.tween_property(self, ^"_is_carrying", true, 0.0)
	_carry_tween.tween_property(self, ^"_lifted", 1.0, CARRY_TIME)
	await _carry_tween.finished


func put_basket_down() -> void:
	_carry_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_carry_tween.tween_property(self, ^"_lifted", 0.0, CARRY_TIME)
	_carry_tween.tween_property(self, ^"_is_carrying", false, 0.0)
	_carry_tween.tween_property(arm, ^"basket_share", 0.0, LIFT_TIME)
	await _carry_tween.finished


func _end_carrying() -> void:
	if _carry_tween:
		_carry_tween.kill()
	_is_carrying = false
	_lifted = 0.0
	arm.basket_share = 0.0


## The basket goes along beside him and turns as he turns.
func _carry_basket() -> void:
	var side := Vector3(basket_offset.x, 0.0, -basket_offset.y)
	var body: Basis = model.global_basis.orthonormalized()
	basket.carry(model.global_position + body * side, model.global_rotation.y, _lifted)
	arm.basket_point = basket.rim_point(model.global_position)


func _reaches_basket() -> bool:
	return basket.global_position.distance_to(global_position) < REACH_DISTANCE


## Says `line` (see CoachVoice).
func say(line: StringName) -> void:
	voice.say(line)


func is_speaking() -> bool:
	return voice.playing


## Shows that he liked the ball.
func show_praise() -> void:
	if not _is_feeding and praise:
		reactions.play(praise.pick_random())
		reactions.show_expression(smile, 2.0)


## Takes a ball out of the basket and plays it as `lesson` says, to bounce on `target`. Returns the
## ball as it leaves the racket.
func feed(target: Vector3, lesson: TutorialLesson) -> Ball:
	_is_feeding = true
	cancel_movement()
	await _take_ball()
	var stroke := Stroke.new()
	stroke.stroke_type = (
		Stroke.StrokeType.FOREHAND_SLICE if lesson.spin.y < 0.0 else Stroke.StrokeType.FOREHAND
	)
	stroke.step = TrajectoryStep.new(
		global_position + basis * Vector3(0.7, FEED_HEIGHT, -0.5), SWING_TIME, 1
	)
	var ball_feed := HandFeed.new()
	ball_feed.target = target
	ball_feed.speed = lesson.speed
	ball_feed.spin = lesson.spin
	ball_feed.net_clearance = lesson.net_clearance
	ball_feed.lob_height = lesson.lob_height
	create_tween().tween_property(arm, ^"basket_share", 0.0, LIFT_TIME).set_trans(Tween.TRANS_SINE)
	var ball_fed: Ball
	if lesson.spin.y >= 0.0 and lesson.speed < FEED_SPEED:
		ball_fed = await ball_feed.play_easy(self, stroke)
	else:
		var swing: StrokeBlend = model.get_stroke_blend(stroke)
		ball_fed = await ball_feed.play(self, stroke, swing, SWING_TIME, DROP_TIME)
	_is_feeding = false
	return ball_fed


## The hand goes into the basket, or into the pocket if that is away, and comes out with a ball.
func _take_ball() -> void:
	arm.basket_point = (
		basket.balls_point() if _reaches_basket() else model.to_global(pocket_point)
	)
	var tween: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(arm, ^"basket_share", 1.0, REACH_TIME)
	tween.tween_interval(GRAB_TIME)
	await tween.finished
	model.hold_ball(true)
