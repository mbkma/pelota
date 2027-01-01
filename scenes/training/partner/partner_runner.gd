## Plays the exercises with a hitting partner (see Drill.Kind): cross court rallies that go on as
## long as the player likes, and a game to some points that the player starts with a feed out of the
## hand, which the partner has to play back nicely before every shot is allowed.
class_name PartnerRunner
extends Node

signal started(drill: Drill)
## The player is to feed the ball (`is_due`), or has done it
signal feed_asked(is_due: bool)
## `strokes` of the player were in so far in the rally, `best` in the longest one
signal rally_grown(strokes: int, best: int)
signal score_changed(own: int, partner: int)
## A ball is over: `headline` says how, `is_good` whether for the player
signal ball_ended(headline: String, is_good: bool)
## The game is over
signal finished(drill: Drill, own: int, partner: int)
signal stopped
## Every physics step that is not paused
signal ticked

## Seconds between two balls, and a ball lasts at most after a stroke
const PAUSE: float = 1.6
const BALL_TIME: float = 9.0
## The longest (s) the players take to their places, and how close (m) to them they have to be
const WALK_TIME: float = 7.0
const PLACE_RADIUS: float = 0.6
## Slower than this (m/s) the player stands to feed
const STANDING_SPEED: float = 0.2
## Distance (m) behind the baseline the partner waits at
const PARTNER_GAP: float = 1.2
## Where the player feeds to: how far to the side at most if aimed, how deep and how fast
const FEED_WIDTH: float = 2.4
const FEED_DEPTH: float = 8.6
const FEED_SPEED: float = 19.0
## The nice ball the partner plays back: how far to the side at most, how deep, fast and high
const NICE_WIDTH: float = 1.4
const NICE_DEPTH: float = 8.4
const NICE_SPEED: float = 21.0
const NICE_CLEARANCE: float = 0.8

@export var session: TrainingSession
@export var zone_scene: PackedScene

var drill: Drill = null
var own_points: int = 0
var partner_points: int = 0
## Balls of the player that were in, in this rally and in the longest one
var strokes: int = 0
var best_rally: int = 0

var _partner: Player = null
var _ball: Ball = null
var _old_balls: Array[Ball] = []
var _hitter: Player = null
## Strokes of the ball being played, the feed included
var _hits: int = 0
var _ball_seconds: float = 0.0
var _zone: DrillZone = null
## Whether the player's device moves the player now
var _is_player_free: bool = false
var _waits_for_feed: bool = false
## Counts the exercises begun: one that was ended or begun anew meanwhile goes on no more
var _turn: int = 0

@onready var _player: Player = session.player


func _ready() -> void:
	_player.ball_hit.connect(_on_hit.bind(_player))


func _physics_process(delta: float) -> void:
	ticked.emit()
	if not _ball:
		return
	_ball_seconds += delta
	if _ball_seconds > BALL_TIME:
		_end_ball(null, tr("AGAIN"))


func is_running() -> bool:
	return drill != null


func is_player_free() -> bool:
	return _is_player_free


func get_partner() -> Player:
	return _partner


## Begins `new_drill`; a running one ends.
func start(new_drill: Drill) -> void:
	stop()
	drill = new_drill
	own_points = 0
	partner_points = 0
	strokes = 0
	best_rally = DrillRecords.best(drill)
	session.place_ball_machine(Vector3(drill.machine.x, 0.0, -drill.machine.y) * _side())
	_partner = session.add_partner()
	_partner.ball_hit.connect(_on_hit.bind(_partner))
	_player.stop()
	_player.place_at(_player_spot())
	_partner.place_at(_partner_spot())
	if drill.kind == Drill.Kind.HITTING:
		_zone = zone_scene.instantiate()
		session.add_child(_zone)
		_zone.cover(_to_court(_mirrored(drill.zones[0])))
	started.emit(drill)
	_play(_turn)


## Ends the exercise and leaves the player alone.
func stop() -> void:
	if not drill:
		return
	_turn += 1
	_is_player_free = false
	_ask_for_feed(false)
	_ball = null
	_remove_old_balls()
	if _zone:
		_zone.queue_free()
		_zone = null
	_player.opponent = null
	_partner.queue_free()
	_partner = null
	session.place_ball_machine()
	drill = null
	_player.stop()
	_player.model.hold_ball(false)
	_set_phase(MatchLifecycleBus.Phase.RALLY)
	stopped.emit()


## Ends the ball being played; the partner feeds the next one.
func next_ball() -> void:
	if drill and drill.kind == Drill.Kind.HITTING and _ball:
		_end_ball(null, "")


## Course of an exercise
########################


## Plays ball after ball until the game is won, or the exercise `turn` is ended.
func _play(turn: int) -> void:
	while turn == _turn and not _is_won():
		await _take_places()
		if turn != _turn:
			return
		_remove_old_balls()
		if drill.kind == Drill.Kind.HITTING:
			await _feed_by_partner(turn)
		else:
			await _feed_by_player(turn)
		while turn == _turn and _ball:
			await ticked
		if turn != _turn:
			return
		await _wait(PAUSE, func() -> bool: return turn != _turn)
	if turn != _turn:
		return
	var played: Drill = drill
	var score := Vector2i(own_points, partner_points)
	stop()
	finished.emit(played, score.x, score.y)


func _is_won() -> bool:
	return (
		drill.kind == Drill.Kind.POINTS and maxi(own_points, partner_points) >= drill.target_points
	)


## Both go to where the next ball finds them, and stand there.
func _take_places() -> void:
	var turn: int = _turn
	_partner.set_warming_up(true)
	(_partner.controller as WarmUpController).home_x = _partner_spot().x
	_player.stop()
	_set_phase(MatchLifecycleBus.Phase.RALLY)
	_partner.request_move_to(_partner_spot())
	_player.request_move_to(_player_spot())
	await _wait(
		WALK_TIME,
		func() -> bool:
			return (
				turn != _turn
				or (
					_partner.global_position.distance_to(_partner_spot()) < PLACE_RADIUS
					and _player.global_position.distance_to(_player_spot()) < PLACE_RADIUS
				)
			)
	)


func _feed_by_partner(turn: int) -> void:
	_set_phase(MatchLifecycleBus.Phase.RALLY)
	_is_player_free = true
	_partner.model.hold_ball(true)
	var ball: Ball = await _feed(_partner, _reply_spot(), drill.speed.x, drill.feed_clearance)
	if turn == _turn and ball:
		_partner.cancel_movement()
		_begin_ball(ball, _partner)


## Waits until the player presses a shot button; the direction held then aims the feed.
func _feed_by_player(turn: int) -> void:
	_ask_for_feed(true)
	_player.model.hold_ball(true)
	_is_player_free = true
	while turn == _turn and not _wants_to_feed():
		await ticked
	if turn != _turn:
		return
	var direction: Vector2 = (_player.controller as HumanController).get_direction()
	_is_player_free = false
	_ask_for_feed(false)
	_player.cancel_movement()
	await _wait(
		1.0, func() -> bool: return turn != _turn or _player.velocity.length() < STANDING_SPEED
	)
	if turn != _turn:
		return
	var target := Vector3(direction.x * FEED_WIDTH, 0.0, -FEED_DEPTH) * _side()
	var ball: Ball = await _feed(_player, target, FEED_SPEED, drill.feed_clearance)
	if turn == _turn and ball:
		_is_player_free = true
		_set_phase(MatchLifecycleBus.Phase.RALLY)
		_begin_ball(ball, _player)
		_instruct_partner()


func _wants_to_feed() -> bool:
	var human := _player.controller as HumanController
	return human != null and human.just_pressed_action() >= 0


func _ask_for_feed(is_due: bool) -> void:
	_waits_for_feed = is_due
	feed_asked.emit(is_due)


func _feed(player: Player, target: Vector3, speed: float, net_clearance: float) -> Ball:
	var stroke := Stroke.new()
	stroke.stroke_type = Stroke.StrokeType.FOREHAND
	var hand_feed := HandFeed.new()
	hand_feed.target = target
	hand_feed.speed = speed
	hand_feed.net_clearance = net_clearance
	return await hand_feed.play_easy(player, stroke)


## Balls
#########


func _begin_ball(ball: Ball, feeder: Player) -> void:
	_ball = ball
	_hitter = feeder
	_hits = 1
	_ball_seconds = 0.0
	strokes = 0
	if drill.kind == Drill.Kind.HITTING:
		rally_grown.emit(strokes, best_rally)
	ball.on_ground.connect(_on_ball_landed)
	ball.struck_net.connect(session.court.shake_net)
	_player.set_active_ball(ball)
	_partner.set_active_ball(ball)


func _on_hit(hitter: Player) -> void:
	if not _ball or hitter.ball != _ball:
		return
	_hitter = hitter
	_hits += 1
	_ball_seconds = 0.0
	if hitter == _partner:
		return
	if drill.kind == Drill.Kind.HITTING:
		_instruct_partner()
	elif _hits == 3:
		_let_partner_loose()


## Tells the partner where to play the next ball: back to the player's corner in a rally, and
## somewhere easy after the feed.
func _instruct_partner() -> void:
	var controller := _partner.controller as WarmUpController
	if drill.kind == Drill.Kind.HITTING:
		controller.aim_next(_reply_spot(), drill.speed.y, drill.feed_clearance)
		return
	var spot := Vector3(randf_range(-NICE_WIDTH, NICE_WIDTH), 0.0, NICE_DEPTH) * _side()
	controller.aim_next(spot, NICE_SPEED, NICE_CLEARANCE)


## From now on the partner plays to win the point.
func _let_partner_loose() -> void:
	_partner.set_warming_up(false)
	_partner.get_lifecycle_bus().set_phase(MatchLifecycleBus.Phase.RALLY)
	_partner.set_active_ball(_ball)
	_partner.controller.watch_shot(false)


func _on_ball_landed() -> void:
	if not _ball:
		return
	var is_own: bool = _hitter == _player
	if _ball.bounces_since_stroke >= 2:
		_end_ball(_hitter, tr("WINNER") if is_own else tr("MISSED"))
		return
	var region: Court.CourtRegion = session.get_far_half(signf(_hitter.global_position.z))
	if session.court.line_margin(_ball.position, _ball.impact, _ball.impact_spin, region) < 0.0:
		_end_ball(_player if not is_own else _partner, _miss_text())
	elif is_own and drill.kind == Drill.Kind.HITTING:
		_count_stroke()


func _count_stroke() -> void:
	strokes += 1
	if _zone.covers(_ball.last_bounce_position):
		_zone.flash()
	if strokes > best_rally:
		best_rally = strokes
		DrillRecords.submit(drill, strokes)
	rally_grown.emit(strokes, best_rally)


## How the ball missed the court
func _miss_text() -> String:
	var is_net: bool = signf(_ball.last_bounce_position.z) == signf(_hitter.global_position.z)
	return tr("NET") if is_net else tr("OUT")


## The ball is over and won by `winner`, null for nobody. A feed that fails and a mistake of the
## partner with its first ball count for nobody either.
func _end_ball(winner: Player, headline: String) -> void:
	var is_valid: bool = _hits > 2 or (_hits == 2 and winner == _partner)
	var is_point: bool = drill.kind == Drill.Kind.POINTS and winner != null and is_valid
	_ball.on_ground.disconnect(_on_ball_landed)
	_old_balls.append(_ball)
	_ball = null
	_is_player_free = false
	for player: Player in [_player, _partner]:
		player.end_point()
		player.set_active_ball(null)
	if is_point:
		if winner == _player:
			own_points += 1
		else:
			partner_points += 1
		score_changed.emit(own_points, partner_points)
	elif drill.kind == Drill.Kind.POINTS:
		headline = tr("%s  -  again") % headline
	ball_ended.emit(headline, winner == _player)


func _remove_old_balls() -> void:
	for ball in _old_balls:
		if is_instance_valid(ball):
			ball.queue_free()
	_old_balls.clear()


## Places
##########


## Side of the net (sign of z) the player plays on
func _side() -> float:
	return signf(_player.global_position.z)


func _player_spot() -> Vector3:
	return Vector3(_mirrored_x(drill.start.x), 0.0, drill.start.y) * _side()


## The partner waits cross court from the player.
func _partner_spot() -> Vector3:
	var depth: float = GameConstants.COURT_LENGTH_HALF + PARTNER_GAP
	return Vector3(-_mirrored_x(drill.start.x), 0.0, -depth) * _side()


func _reply_spot() -> Vector3:
	var bounce: Vector2 = drill.bounces[0]
	bounce += Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * drill.scatter
	return Vector3(_mirrored_x(bounce.x), 0.0, bounce.y) * _side()


## The exercises are laid out for a right-hander.
func _mirrored_x(x: float) -> float:
	return -x if _player.player_data.is_left_handed() else x


func _mirrored(area: Rect2) -> Rect2:
	if _player.player_data.is_left_handed():
		area.position.x = -area.end.x
	return area


## `area` as seen by the player (see Drill) on the court (x, z)
func _to_court(area: Rect2) -> Rect2:
	return (
		Rect2(
			Vector2(area.position.x, -area.position.y) * _side(),
			Vector2(area.size.x, -area.size.y) * _side()
		)
		. abs()
	)


func _set_phase(phase: MatchLifecycleBus.Phase) -> void:
	for player: Player in [_player, _partner]:
		if player:
			player.get_lifecycle_bus().set_phase(phase)


## Waits until `is_over` says so, for `seconds` at most.
func _wait(seconds: float, is_over: Callable) -> void:
	while seconds > 0.0 and not is_over.call():
		await ticked
		seconds -= get_physics_process_delta_time()
