## Strokes as they are seen: how a swing is timed to the ball, and both hands on the handle.
extends TestSuite

const MODEL_SCENE: String = "res://scenes/player/model.tscn"
const PLAYER_DIR: String = "res://scenes/player/resources/data/"
const STEP: float = 1.0 / 60.0
## Farthest (m) the middle of the second hand may be from the axis of the handle at the hit
const LOOSE_HAND: float = 0.05

var _model: Model
var _timer: SwingTimer
## How far (m) the second hand is from the handle in the pose shown
var _gap: float = 0.0


func before_each() -> void:
	_model = load(MODEL_SCENE).instantiate()
	add_child(_model)
	_model.final_pose.modification_processed.connect(_measure_second_hand)
	_timer = SwingTimer.new(_model.animator, 1.4)


func after_each() -> void:
	_model.queue_free()


## However little time the ball leaves for the turn, the swing itself is not hurried.
func test_only_the_turn_is_shortened() -> void:
	_play_as("sinner")
	for seconds: float in [2.0, 1.2, 0.8, 0.5]:
		var swing: StrokeBlend = _backhand(1.0)
		var hit: float = _model.animator.get_marker_time(swing, PlayerAnimator.HIT_MARKER)
		var fastest: float = 0.0
		var left: float = seconds
		while left > 0.0:
			_timer.update(swing, left)
			var before: float = _model.animator.get_stroke_time()
			_model.animator._process(STEP)
			if before > hit - SwingTimer.SWING_TIME + STEP * 2.0:
				fastest = maxf(fastest, (_model.animator.get_stroke_time() - before) / STEP)
			left -= STEP
		check_near(_model.animator.get_stroke_time(), hit, 0.05, "hit after %.1f s" % seconds)
		check(fastest < 1.5, "after %.1f s the swing plays %.2f times as fast" % [seconds, fastest])
		_timer.cancel()
		_model.animator.play_stroke(swing, 1.0, 10.0)
		for i in 60:
			_model.animator._process(STEP)


## A ball that leaves plenty of time is not waited for in slow motion.
func test_take_back_is_not_slowed_down() -> void:
	_play_as("djokovic")
	var swing: StrokeBlend = _backhand(1.0)
	var hit: float = _model.animator.get_marker_time(swing, PlayerAnimator.HIT_MARKER)
	var started: float = 0.0
	for i in 180:
		var left: float = 3.0 - i * STEP
		_timer.update(swing, left)
		if _timer.is_swinging() and started == 0.0:
			started = left
		_model.animator._process(STEP)
	check(started > hit, "starts %.2f s before the hit" % started)
	check(hit / started > 0.8, "plays at %.2f of its speed" % (hit / started))


## A high backhand is taken back like a normal one and meets the ball higher.
func test_high_stroke_is_prepared_like_a_normal_one() -> void:
	_play_as("djokovic")
	var normal: StrokeBlend = _backhand(1.0)
	var high: StrokeBlend = _backhand(1.8)
	check(high.rises, "rises to a high ball")
	check(high.low == normal.low, "is prepared like a normal stroke")
	var higher: float = _model.get_contact_point(high).y - _model.get_contact_point(normal).y
	check(higher > 0.25, "meets the ball %.2f m higher" % higher)
	var hit: float = _model.animator.get_marker_time(high, PlayerAnimator.HIT_MARKER)
	_model.animator.play_stroke(high, 1.0, hit - PlayerAnimator.RISE_TIME - 0.01)
	check_near(_model.animator._shown_weight(), 0.0, 0.001, "not up before the forward swing")
	for i in 30:
		_model.animator._process(STEP)
		if _model.animator.get_stroke_time() >= hit:
			break
	check(_model.animator._shown_weight() > 0.95, "up at the hit")


## Both hands stay on the handle, also when the racket has to reach for the ball.
func test_second_hand_stays_on_the_handle() -> void:
	for player_name: String in ["sinner", "djokovic", "shelton"]:
		_play_as(player_name)
		for reach: Vector3 in [Vector3.ZERO, Vector3.DOWN * 0.15, Vector3.UP * 0.1]:
			await _swing_to_hit(_backhand(1.0), reach)
			check(_gap < LOOSE_HAND, "%s reaching %s: %.1f cm" % [player_name, reach, _gap * 100.0])


func _play_as(player_name: String) -> void:
	var player: PlayerData = load(PLAYER_DIR + player_name + ".tres")
	_model.load_body(player.body)
	_model.load_handedness(player.is_left_handed())
	_model.load_stroke_style(player.stroke_style)


func _backhand(height: float) -> StrokeBlend:
	var stroke := Stroke.new()
	stroke.stroke_type = Stroke.StrokeType.BACKHAND
	stroke.step = TrajectoryStep.new(Vector3(0.0, height, 0.0), 1.0, 1)
	return _model.get_stroke_blend(stroke)


func _swing_to_hit(swing: StrokeBlend, reach: Vector3) -> void:
	var hit: float = _model.animator.get_marker_time(swing, PlayerAnimator.HIT_MARKER)
	_model.animator.play_stroke(swing)
	while _model.animator.get_stroke_time() < hit - STEP:
		var left: float = hit - _model.animator.get_stroke_time()
		_model.reach_for(reach, 1.0 - smoothstep(0.0, 0.3, left))
		await get_tree().process_frame


func _measure_second_hand() -> void:
	var skeleton: Skeleton3D = _model.get_skeleton()
	var side: String = "Right" if _model.left_handed else "Left"
	var wrist: Vector3 = _joint(skeleton, side + "Hand")
	var fingers: Vector3 = (_joint(skeleton, side + "MiddleIntermediate") - wrist).normalized()
	var across: Vector3 = (
		_joint(skeleton, side + "IndexIntermediate") - _joint(skeleton, side + "LittleIntermediate")
	)
	var back: Vector3 = across.cross(fingers).normalized() * (-1.0 if _model.left_handed else 1.0)
	var palm: Vector3 = wrist + fingers * 0.084 - back * 0.036
	var racket: Transform3D = _model.get_racket_pose(skeleton)
	var butt: Vector3 = racket * _model.racket.butt.position
	var shaft: Vector3 = (racket * _model.racket.sweet_spot.position - butt).normalized()
	_gap = (palm - butt).slide(shaft).length()


func _joint(skeleton: Skeleton3D, bone: String) -> Vector3:
	return skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
