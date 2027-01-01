## Gives the lessons of the tutorial (see TutorialLesson) one after the other: the coach explains,
## the player gets balls and is told how it went, until enough of them were played as asked. A
## lesson whose balls keep going wrong ends as well, so that nobody gets stuck. Skipping ends what
## the coach says, and after that the lesson.
class_name TutorialRunner
extends Node

signal lesson_started(lesson: TutorialLesson)
## `done` balls or marks of the lesson are done
signal progressed(done: int)
## All lessons are given
signal finished
## A ball showed what of ShotCheck was right, by its kind
signal checked(results: Dictionary[ShotCheck.Kind, bool])
## Every physics step that is not paused
signal ticked

## How a ball of the player went
enum Outcome { PENDING, GOOD, MISSED_BALL, WRONG_SHOT, OUT, NET, UNCHECKED, BEATEN }

const KIND := TutorialLesson.Kind
const PRAISE_LINES: Array[StringName] = [&"praise_1", &"praise_2", &"praise_3", &"praise_4"]
const AGAIN_LINES: Array[StringName] = [&"again_1", &"again_2"]
## Balls a lesson has at most beyond those it asks for, and failures in a row after which a ball in
## the court is enough
const EXTRA_BALLS: int = 7
const PATIENCE: int = 3
## Seconds after which a ball is over in any case
const BALL_TIME: float = 9.0
## Seconds between two balls, and those the flight of a ball shown stays to be seen
const BALL_PAUSE: float = 0.7
const WATCH_PAUSE: float = 1.3
## How near (m) the player has to come to a mark, and its size
const MARK_RADIUS: float = 0.85
const MARK_SIZE: float = 1.0
## The player is sent to its place from farther away than this (m), for this long (s) at most
const PLACE_RADIUS: float = 1.0
const WALK_TIME: float = 4.0
## Farther than this (m) the picture fades while the player goes to its place
const FADE_DISTANCE: float = 7.0
## A ball this close (m) to the mat still touches it
const ZONE_TOLERANCE: float = 0.3
## Where the coach plays the ball in a rally: how far to the side, and from and to which depth
const RALLY_WIDTH: float = 2.6
const RALLY_DEPTH := Vector2(7.0, 9.5)
const RALLY_SPEED: float = 19.0
const RALLY_CLEARANCE: float = 0.7
## Where (x, z) the coach goes to put his basket out of the way, and how long (s) at most
const BASKET_ASIDE := Vector2(4.8, -13.3)
const CARRY_WALK_TIME: float = 8.0
const SERVICE_BOXES: Array[Court.CourtRegion] = [
	Court.CourtRegion.LEFT_BACK_SERVICE_BOX, Court.CourtRegion.RIGHT_BACK_SERVICE_BOX
]

@export var session: TutorialSession
@export var lessons: Array[TutorialLesson] = []
@export var zone_scene: PackedScene

var lesson: TutorialLesson

var _is_skipped: bool = false
var _outcome: Outcome = Outcome.PENDING
## The ball being played, null once it is over
var _ball: Ball
var _old_balls: Array[Ball] = []
## Who hit the ball last
var _hitter: Player
var _stroke: Stroke
var _has_clipped_net: bool = false
## Whether the player's device moves the player now
var _is_player_free: bool = false
## What of ShotCheck the last ball had right
var _checks: Dictionary[ShotCheck.Kind, bool] = {}
## Balls of the lesson played so far, those played well, and failures in a row
var _balls: int = 0
var _done: int = 0
var _failures: int = 0
var _last_praise: StringName
var _zone: DrillZone

@onready var _player: Player = session.player
@onready var _coach: Coach = session.coach


func _ready() -> void:
	_player.ball_hit.connect(_on_player_hit)
	_player.ball_spawned.connect(_play)
	_coach.ball_hit.connect(_on_coach_hit)


func _physics_process(_delta: float) -> void:
	ticked.emit()


## Gives all lessons.
func run() -> void:
	for next in lessons:
		lesson = next
		_is_skipped = false
		await _give_lesson()
	finished.emit()


## Whether the player may move and hit: not while the coach explains something or between two balls.
func is_player_free() -> bool:
	return _is_player_free


## Ends what the coach says, or else the lesson.
func skip() -> void:
	if _coach.is_speaking() and lesson.kind not in [KIND.WATCH, KIND.TALK]:
		_coach.voice.stop()
	else:
		_coach.voice.stop()
		_is_skipped = true


func _give_lesson() -> void:
	_balls = 0
	_done = 0
	_failures = 0
	await _take_places()
	lesson_started.emit(lesson)
	progressed.emit(0)
	session.camera.show_view(lesson.view)
	_coach.say(lesson.line)
	_show_zone()
	match lesson.kind:
		KIND.MOVE:
			await _until(func() -> bool: return not _coach.is_speaking())
			_is_player_free = true
			await _run_to_marks()
		KIND.WATCH:
			await _show_balls()
		KIND.HIT, KIND.SERVE, KIND.RALLY:
			if lesson.kind == KIND.RALLY:
				await _clear_court()
			await _until(func() -> bool: return not _coach.is_speaking())
			await _play_balls()
	_is_player_free = false
	await _until(func() -> bool: return not _coach.is_speaking())
	_hide_zone()
	if lesson.end_line and not _is_skipped:
		_coach.say(lesson.end_line)
		await _until(func() -> bool: return not _coach.is_speaking())
	_end_ball()
	_remove_old_balls(0)
	session.trail.clear()


## Places
##########


## Brings the coach and the player to where the lesson begins: walking, or while the picture is dark
## if the coach has to go somewhere else or it is far.
func _take_places() -> void:
	var is_rally: bool = lesson.kind == KIND.RALLY
	var coach_moves: bool = _coach.global_position.distance_to(_coach_spot()) > 0.3
	var way: float = _player.global_position.distance_to(_start_spot())
	var fades: bool = coach_moves or way > FADE_DISTANCE or is_rally or lesson.kind == KIND.SERVE
	if fades:
		await session.fade_out()
		_remove_old_balls(0)
		session.camera.show_view(TutorialCamera.View.PLAYER, true)
	_coach.stop()
	_coach.set_warming_up(false)
	_player.stop()
	_set_phase(MatchLifecycleBus.Phase.IDLE)
	_player.looks_at = _coach
	_coach.looks_at = _player
	if fades:
		_coach.stand_at(_coach_spot())
		_player.place_at(_start_spot())
		if lesson.kind == KIND.SERVE:
			_player.place_to_serve(_serve_marker())
		session.settle_cameras()
		await session.fade_in()
	else:
		await _walk_to_start()


## The player goes back to where the lesson has it, unless its device moves it.
func _walk_to_start() -> void:
	if _distance_to_start() < PLACE_RADIUS:
		return
	_player.request_move_to(_start_spot())
	await _until(func() -> bool: return _distance_to_start() < PLACE_RADIUS, WALK_TIME)


func _distance_to_start() -> float:
	return _player.global_position.distance_to(_start_spot())


func _start_spot() -> Vector3:
	return Vector3(lesson.start.x, 0.0, lesson.start.y)


func _coach_spot() -> Vector3:
	return Vector3(-lesson.coach.x, 0.0, -lesson.coach.y)


func _set_phase(phase: MatchLifecycleBus.Phase) -> void:
	_player.get_lifecycle_bus().set_phase(phase)
	_coach.get_lifecycle_bus().set_phase(
		phase if lesson.kind == KIND.RALLY else MatchLifecycleBus.Phase.IDLE
	)


## Lessons
###########


func _run_to_marks() -> void:
	for mark in lesson.marks:
		var spot := Vector3(mark.x, 0.0, mark.y)
		_cover(Rect2(mark - Vector2.ONE * MARK_SIZE * 0.5, Vector2.ONE * MARK_SIZE))
		await _until(func() -> bool: return _player.global_position.distance_to(spot) < MARK_RADIUS)
		if _is_skipped:
			return
		_zone.flash()
		_done += 1
		progressed.emit(_done)


## The coach plays balls for the player to watch, while he tells about them.
func _show_balls() -> void:
	await _until(func() -> bool: return not session.camera.is_flying())
	while _done < lesson.successes and not _is_skipped:
		var ball: Ball = await _feed()
		if not ball:
			return
		await _until(func() -> bool: return ball.bounces_since_stroke >= 2, BALL_TIME)
		await _wait(WATCH_PAUSE)
		_done += 1
		progressed.emit(_done)


## The coach carries his basket out of the way and comes back to play along.
func _clear_court() -> void:
	# He walks as between two points.
	_coach.get_lifecycle_bus().set_phase(MatchLifecycleBus.Phase.POINT_ENDED)
	await _coach.lift_basket()
	await _walk_coach(Vector3(BASKET_ASIDE.x, 0.0, BASKET_ASIDE.y))
	await _coach.put_basket_down()
	await _walk_coach(_coach_spot())
	_coach.controller.walk_to(null)
	_coach.get_lifecycle_bus().set_phase(MatchLifecycleBus.Phase.IDLE)
	_coach.set_warming_up(true)


func _walk_coach(spot: Vector3) -> void:
	_coach.controller.walk_to(spot)
	await _until(
		func() -> bool: return _coach.global_position.distance_to(spot) < 0.35, CARRY_WALK_TIME
	)


func _play_balls() -> void:
	var most: int = lesson.successes + EXTRA_BALLS
	while _done < lesson.successes and _balls < most and not _is_skipped:
		await _start_ball()
		if _is_skipped:
			return
		await _until(func() -> bool: return _outcome != Outcome.PENDING, INF)
		if _is_skipped:
			return
		_balls += 1
		_comment()
		_end_ball()
		await _wait(BALL_PAUSE)
		await _until(func() -> bool: return not _coach.is_speaking())


## The next ball comes, or the player is to serve it.
func _start_ball() -> void:
	_outcome = Outcome.PENDING
	_hitter = null
	_stroke = null
	_has_clipped_net = false
	_checks.clear()
	if lesson.kind == KIND.SERVE:
		_player.stop()
		_player.place_to_serve(_serve_marker())
		_show_zone()
		_is_player_free = true
		_player.request_serve()
		return
	if lesson.kind == KIND.RALLY:
		_coach.cancel_stroke()
		_coach.request_move_to(_coach_spot())
		await _until(
			func() -> bool: return _coach.global_position.distance_to(_coach_spot()) < 0.3,
			WALK_TIME
		)
	_set_phase(MatchLifecycleBus.Phase.RALLY)
	await _walk_to_start()
	_is_player_free = true
	var ball: Ball = await _feed()
	if ball:
		_player.looks_at = null
		_play(ball)
		_player.set_active_ball(ball)


## The coach feeds the next ball of the lesson, which draws its flight if it is to be watched. Null
## if the lesson is skipped meanwhile.
func _feed() -> Ball:
	_remove_old_balls(1)
	if _is_skipped:
		return null
	var bounce: Vector2 = lesson.bounces[(_balls + _done) % lesson.bounces.size()]
	var ball: Ball = await _coach.feed(Vector3(bounce.x, 0.0, bounce.y), lesson)
	ball.struck_net.connect(session.court.shake_net)
	_old_balls.append(ball)
	if lesson.shows_trail and lesson.kind == KIND.WATCH:
		session.trail.follow(ball)
	return ball


## Balls
#########


## Watches `ball` from now on; a serve is played as it is tossed.
func _play(ball: Ball) -> void:
	_ball = ball
	ball.on_ground.connect(_on_ball_landed)
	ball.on_net_cord.connect(_on_net_clipped)
	if lesson.kind == KIND.SERVE:
		ball.struck_net.connect(session.court.shake_net)
		_old_balls.append(ball)
		_player.set_active_ball(ball)
	_time_out(ball)


## Ends a ball nothing happens with any more.
func _time_out(ball: Ball) -> void:
	await get_tree().create_timer(BALL_TIME, false).timeout
	if is_instance_valid(ball) and ball == _ball and lesson.kind != KIND.RALLY:
		_judge(Outcome.MISSED_BALL if _hitter != _player else Outcome.OUT)


func _on_player_hit() -> void:
	if not _ball or _player.ball != _ball:
		return
	_hitter = _player
	_stroke = _player.queued_stroke
	_check_stroke()
	if lesson.shows_trail:
		session.trail.follow(_ball)
	if lesson.kind == KIND.RALLY:
		var side: float = randf_range(-RALLY_WIDTH, RALLY_WIDTH)
		var depth: float = randf_range(RALLY_DEPTH.x, RALLY_DEPTH.y)
		(_coach.controller as WarmUpController).aim_next(
			Vector3(side, 0.0, depth), RALLY_SPEED, RALLY_CLEARANCE
		)
		_coach.looks_at = null
		_coach.set_active_ball(_ball)


func _on_coach_hit() -> void:
	if _ball and _coach.ball == _ball:
		_hitter = _coach
		_has_clipped_net = false


func _on_net_clipped() -> void:
	_has_clipped_net = true


func _on_ball_landed() -> void:
	if not _ball:
		return
	if _hitter != _player:
		_judge_coach_ball()
		return
	if _ball.bounces_since_stroke >= 2:
		# Only in a rally a ball goes on after its first bounce: the coach did not get it.
		_judge(Outcome.BEATEN)
		return
	var is_serve: bool = lesson.kind == KIND.SERVE
	var region: Court.CourtRegion = (
		SERVICE_BOXES[_serve_side()] if is_serve else Court.CourtRegion.BACK_SINGLES_BOX
	)
	var is_in: bool = (
		session.court.line_margin(_ball.position, _ball.impact, _ball.impact_spin, region) >= 0.0
	)
	if is_serve:
		_check_serve(is_in)
	if not _checks.is_empty():
		checked.emit(_checks)
	if not is_in:
		_judge(Outcome.NET if _ball.last_bounce_position.z > 0.0 else Outcome.OUT)
	elif not _is_asked():
		var chose: bool = _stroke != null and not _stroke.is_blocked
		_judge(Outcome.WRONG_SHOT if chose else Outcome.MISSED_BALL)
	elif not _is_in_zone(_ball.last_bounce_position):
		_judge(Outcome.OUT)
	elif not _is_check_passed():
		_judge(Outcome.UNCHECKED)
	elif lesson.kind == KIND.RALLY:
		_count_good()
		if _done >= lesson.successes:
			_judge(Outcome.GOOD)
	else:
		_judge(Outcome.GOOD)


## The ball came from the coach: the player missed it once it bounces twice, or has to take it
## before it bounces. His own mistake in a rally is nobody's.
func _judge_coach_ball() -> void:
	var is_out: bool = (
		_ball.bounces_since_stroke == 1
		and lesson.kind == KIND.RALLY
		and (
			session.court.line_margin(
				_ball.position, _ball.impact, _ball.impact_spin, Court.CourtRegion.FRONT_SINGLES_BOX
			)
			< 0.0
		)
	)
	if is_out:
		_judge(Outcome.BEATEN)
	elif _ball.bounces_since_stroke >= 2 or _has_to_volley():
		_judge(Outcome.MISSED_BALL)


func _has_to_volley() -> bool:
	return lesson.answer != null and lesson.answer.shot in [Drill.Shot.VOLLEY, Drill.Shot.SMASH]


## Whether the player chose the stroke itself, and the one asked for. A ball is blocked back without
## a button, too (see HumanController), which is no choice.
func _is_asked() -> bool:
	return _stroke != null and not _stroke.is_blocked and lesson.is_asked(_stroke)


## Notes what of the lesson's checks the stroke just played has right.
func _check_stroke() -> void:
	_checks.clear()
	if lesson.kind != KIND.SERVE and _stroke and not _stroke.is_volley():
		for kind in lesson.checks:
			_checks[kind] = ShotCheck.passes(kind, _player, _stroke)


func _check_serve(is_in: bool) -> void:
	for kind in lesson.checks:
		_checks[kind] = (
			is_in
			and (
				kind != ShotCheck.Kind.SERVE_PLACED
				or ShotCheck.is_serve_placed(_ball.last_bounce_position)
			)
		)


## Whether the ball had right what the lesson is about; after many failures it need not.
func _is_check_passed() -> bool:
	return not lesson.has_to_pass or _failures >= PATIENCE or _checks.get(lesson.asked_check, true)


func _is_in_zone(landing: Vector3) -> bool:
	if not lesson.zone.has_area() or _failures >= PATIENCE:
		return true
	return _zone_area().grow(ZONE_TOLERANCE).has_point(Vector2(landing.x, landing.z))


func _judge(outcome: Outcome) -> void:
	_outcome = outcome
	_is_player_free = false
	if outcome == Outcome.GOOD and lesson.kind != KIND.RALLY:
		_count_good()
	_ball = null


func _count_good() -> void:
	_done += 1
	_failures = 0
	progressed.emit(_done)
	if _zone and _zone.visible:
		_zone.flash()


## The coach tells how the ball went.
func _comment() -> void:
	match _outcome:
		Outcome.GOOD:
			# The last ball of a lesson leads over to what he says next.
			_praise()
		Outcome.MISSED_BALL:
			_failures += 1
			_coach.say(&"too_late")
		Outcome.WRONG_SHOT:
			_failures += 1
			_coach.say(&"wrong_shot")
		Outcome.OUT:
			_failures += 1
			_explain_miss(&"serve_out")
		Outcome.NET:
			_failures += 1
			_explain_miss(&"serve_net")
		Outcome.UNCHECKED:
			_failures += 1
			_coach.say(ShotCheck.line_for(lesson.asked_check, _stroke))
		Outcome.BEATEN:
			_coach.say(&"again_2")


## Says why a ball missed: a serve by `serve_line`, a stroke by the first thing that was not right.
func _explain_miss(serve_line: StringName) -> void:
	if lesson.kind == KIND.SERVE:
		_coach.say(serve_line)
		return
	for kind in _checks:
		if not _checks[kind]:
			_coach.say(ShotCheck.line_for(kind, _stroke))
			return
	_coach.say(AGAIN_LINES[_failures % AGAIN_LINES.size()])


func _praise() -> void:
	var lines: Array[StringName] = PRAISE_LINES.duplicate()
	lines.erase(_last_praise)
	_last_praise = lines.pick_random()
	_coach.say(_last_praise)
	_coach.show_praise()


## The ball counts no more; it flies on until later ones come.
func _end_ball() -> void:
	for player: Player in [_player, _coach]:
		player.cancel_stroke()
		player.set_active_ball(null)
	_ball = null
	for ball in _old_balls:
		if is_instance_valid(ball) and ball.on_ground.is_connected(_on_ball_landed):
			ball.on_ground.disconnect(_on_ball_landed)
			ball.on_net_cord.disconnect(_on_net_clipped)


## Takes all balls but the last `left` off the court.
func _remove_old_balls(left: int) -> void:
	while _old_balls.size() > left:
		var ball: Ball = _old_balls.pop_front()
		if is_instance_valid(ball):
			ball.queue_free()


## Serves
##########


## Which side (0: right, 1: left) the next serve is from: in turn, once one was in
func _serve_side() -> int:
	return _done % 2


func _serve_marker() -> Vector3:
	return session.stadium.positions[(
		Stadium.StadiumPosition.SERVE_FRONT_RIGHT
		if _serve_side() == 0
		else Stadium.StadiumPosition.SERVE_FRONT_LEFT
	)]


## Mat
#######


## The mat on the court (x, z): that of the lesson, or the service box to be hit
func _zone_area() -> Rect2:
	var zone: Rect2 = lesson.zone
	if lesson.kind == KIND.SERVE:
		var from: float = -GameConstants.COURT_WIDTH_HALF if _serve_side() == 0 else 0.0
		zone = Rect2(from, 0.0, GameConstants.COURT_WIDTH_HALF, GameConstants.SERVICE_LINE)
	return Rect2(Vector2(zone.position.x, -zone.end.y), zone.size)


func _show_zone() -> void:
	if lesson.zone.has_area() or lesson.kind == KIND.SERVE:
		_cover(_zone_area())


func _cover(area: Rect2) -> void:
	if not _zone:
		_zone = zone_scene.instantiate()
		session.add_child(_zone)
	_zone.show()
	_zone.cover(area)


func _hide_zone() -> void:
	if _zone:
		_zone.hide()


## Time
########


func _wait(seconds: float) -> void:
	await _until(func() -> bool: return false, seconds)


## Waits until `is_over` says so, for `seconds` at most, or until the lesson is skipped.
func _until(is_over: Callable, seconds: float = INF) -> void:
	while seconds > 0.0 and not _is_skipped and not is_over.call():
		await ticked
		seconds -= get_physics_process_delta_time()
