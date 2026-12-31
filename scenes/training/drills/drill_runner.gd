## Plays a drill (see Drill): gives the player one ball after the other, judges where the player
## hits them and counts the points. The balls come from the ball machine or from a partner played by
## the CPU, who is on court only while a drill needs one. In a rally drill the player and the
## partner play on: every stroke of the player has a zone of its own (see DrillStep) and is judged
## as it lands, and the rally goes on until its last stroke or a mistake.
class_name DrillRunner
extends Node

## A drill has begun
signal started(drill: Drill)
## Ball `index` comes
signal ball_started(index: int)
## A ball is over and brought `gained` points: `headline` says how it went and `detail` why
signal ball_judged(gained: int, headline: String, detail: String)
## The player is to play `step` of a rally next
signal step_started(step: DrillStep)
## A stroke in a rally that goes on brought `gained` points (see ball_judged)
signal step_judged(gained: int, headline: String, detail: String)
## A ball does not count and is played again
signal ball_repeated(reason: String)
## All balls are played
signal finished(drill: Drill, points: int, is_record: bool)
## The drill has ended, played to the end or not
signal stopped

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")

## What is said about another stroke than the one that counts
const WRONG_SHOT_TEXTS: Dictionary[Drill.Shot, String] = {
	Drill.Shot.VOLLEY: "Only volleys count",
	Drill.Shot.SMASH: "Only smashes count",
	Drill.Shot.LOB: "Only lobs count",
	Drill.Shot.SLICE: "Only slices count",
	Drill.Shot.HIGH: "Only high balls count",
	Drill.Shot.RALLY: "Too early to attack: wait for the right ball",
	Drill.Shot.ATTACK: "This was the ball to attack",
}
## Seconds before the first ball, and between two balls
const START_DELAY: float = 2.5
const BALL_DELAY: float = 2.0
## Seconds to look again whether a partner still walking is at its place, and how close (m) to it
## is close enough
const WALK_CHECK_DELAY: float = 0.2
const PLACE_RADIUS: float = 0.5
## Seconds after which a ball is over in any case
const BALL_TIME: float = 9.0
## A ball this close (m) to a zone still touches it
const ZONE_TOLERANCE: float = 0.08
## Farthest (m) beside a zone a ball is told by how much it missed it
const NEAR_MISS: float = 3.0
const PARTNER_NET_DEPTH: float = 3.5
## Distance (m) behind the baseline the partner of a rally waits at, and how far it goes to the side
## the next ball is meant for, as a share of its distance from the middle
const PARTNER_BASELINE_GAP: float = 1.2
const PARTNER_LEAN: float = 0.75

@export var session: TrainingSession
@export var zone_scene: PackedScene

var drill: Drill = null
var points: int = 0
## Balls played
var ball_index: int = 0

## Plays with the player in return, passing and rally drills, null otherwise
var _partner: Player = null
var _ball: Ball = null
## Balls that are over; they fly on until the next one comes
var _old_balls: Array[Ball] = []
## Who hit the ball last, null for the machine
var _hitter: Player = null
var _has_clipped_net: bool = false
var _ball_seconds: float = 0.0
var _hit_speed_kmh: float = 0.0
## Whether the stroke played is the one the drill asks for
var _is_right_shot: bool = false
var _stroke: Stroke = null
## Rating of the last stroke (see ShotFeedback)
var _rating: String = ""
var _quality: float = 0.0
var _zones: Array[DrillZone] = []
## The drill the ball played comes from (see Drill.mix), and where it bounces
var _fed: Drill = null
var _bounce: Vector2 = Vector2.ZERO
## Drills of a mix still to come before it is shuffled again
var _mix: Array[Drill] = []
## Stroke of the rally the player is to play, and the points the rally has brought so far
var _step_index: int = 0
var _rally_points: int = 0

@onready var _delay: Timer = $Delay
@onready var _player: Player = session.player


func _ready() -> void:
	_delay.timeout.connect(_next_ball)
	_player.ball_hit.connect(_on_player_hit)
	_player.shot_rated.connect(_on_shot_rated)
	_player.ball_spawned.connect(_on_ball_tossed)


func _physics_process(delta: float) -> void:
	if not _ball:
		return
	_ball_seconds += delta
	if _ball_seconds > BALL_TIME:
		_judge(0, tr("MISSED"), "")


func is_running() -> bool:
	return drill != null


## Begins `new_drill`; a running one ends.
func start(new_drill: Drill) -> void:
	stop()
	drill = new_drill
	points = 0
	ball_index = 0
	session.place_ball_machine(Vector3(drill.machine.x, 0.0, -drill.machine.y) * _side())
	_step_index = 0
	if drill.is_rally() or drill.kind in [Drill.Kind.RETURN, Drill.Kind.PASSING]:
		_add_partner()
	_mix.clear()
	_draw_ball()
	_take_places()
	_show_zones()
	started.emit(drill)
	if drill.is_rally():
		step_started.emit(_step())
	_delay.start(START_DELAY)


## Ends the drill and leaves the player to the ball machine.
func stop() -> void:
	if not drill:
		return
	_delay.stop()
	_drop_ball()
	_remove_old_balls()
	for zone in _zones:
		zone.queue_free()
	_zones.clear()
	if _partner:
		_player.opponent = null
		_partner.queue_free()
		_partner = null
	session.place_ball_machine()
	drill = null
	_player.stop()
	_player.get_lifecycle_bus().set_phase(MatchLifecycleBus.Phase.RALLY)
	stopped.emit()


## Whether the player returns the partner's serve next
func is_return_of_serve() -> bool:
	return drill != null and drill.kind == Drill.Kind.RETURN and _hitter != _player


## Whether the partner plays a second serve: in the first half of a return drill
func is_second_serve() -> bool:
	return is_return_of_serve() and ball_index < drill.balls / 2.0


## Where the opponent of the player stands, the machine if there is none
func get_opponent_position() -> Vector3:
	return _partner.global_position if _partner else session.ball_machine.global_position


## The zones of the ball played, on the court (x, z)
func get_zone_areas() -> Array[Rect2]:
	var areas: Array[Rect2] = []
	if drill.is_rally():
		areas.append(_to_court(_step().zone))
		return areas
	if drill.mix:
		return areas
	for choice in drill.choices:
		if choice.area.has_area():
			areas.append(_to_court(choice.area_for(_bounce.x < 0.0)))
	for zone in drill.active_zones(ball_index):
		areas.append(_to_court(zone))
	return areas


func _add_partner() -> void:
	_partner = PLAYER_SCENE.instantiate()
	_partner.name = "Partner"
	_partner.team_index = 1
	_partner.player_data = session.pick_partner()
	_partner.opponent = _player
	_partner.session = session
	_partner.position = Vector3(0.0, 0.0, -GameConstants.COURT_LENGTH_HALF * _side())
	session.add_child(_partner)
	_player.opponent = _partner
	if drill.is_rally():
		_partner.set_warming_up(true)
	_partner.ball_hit.connect(_on_partner_hit)
	_partner.ball_spawned.connect(_on_ball_tossed)
	_partner.get_lifecycle_bus().serve_completed.connect(_on_partner_served)


## Where the partner begins the next ball
func _partner_spot() -> Vector3:
	if drill.kind == Drill.Kind.RETURN:
		return _partner.get_serve_spot(session.get_serve_marker(_is_from_right(), -_side()))
	if drill.is_rally():
		var depth: float = GameConstants.COURT_LENGTH_HALF + PARTNER_BASELINE_GAP
		return Vector3(_partner_home(), 0.0, -depth * _side())
	return Vector3(0.0, 0.0, -PARTNER_NET_DEPTH * _side())


func _is_partner_walking() -> bool:
	return (
		_partner != null
		and _partner.get_movement_target() != null
		and _partner.global_position.distance_to(_partner_spot()) > PLACE_RADIUS
	)


## Where (m, along x) the partner of a rally waits for the ball of the step being played
func _partner_home() -> float:
	return _to_court(_step().zone).get_center().x * PARTNER_LEAN


## Tells the partner of a rally where to play the ball after the step being played, and where to
## wait for the one after it.
func _instruct_partner() -> void:
	var step: DrillStep = _step()
	var partner := _partner.controller as WarmUpController
	partner.aim_next(
		Vector3(step.reply.x, 0.0, step.reply.y) * _side(), step.reply_speed, step.reply_clearance
	)
	if _step_index + 1 < drill.steps.size():
		var next: DrillStep = drill.step(ball_index, _step_index + 1)
		partner.home_x = _to_court(next.zone).get_center().x * PARTNER_LEAN


## The stroke of the rally the player is to play
func _step() -> DrillStep:
	return drill.step(ball_index, _step_index)


## Sends everybody to where the next ball finds them; to serve and return they are put there.
func _walk_to_places() -> void:
	if drill.kind in [Drill.Kind.SERVE, Drill.Kind.RETURN, Drill.Kind.SERVE_RALLY]:
		return
	if _partner:
		_partner.request_move_to(_partner_spot())
	_player.request_move_to(_start_spot())


## Puts the players where the first ball finds them.
func _take_places() -> void:
	if _partner:
		_partner.place_at(_partner_spot())
	match drill.kind:
		Drill.Kind.SERVE, Drill.Kind.SERVE_RALLY:
			_player.stop()
			_player.place_to_serve(session.get_serve_marker(true, _side()))
			_player.get_lifecycle_bus().set_phase(MatchLifecycleBus.Phase.IDLE)
		Drill.Kind.RETURN:
			_player.stop()
			_player.get_lifecycle_bus().set_phase(MatchLifecycleBus.Phase.IDLE)
			_player.place_at(_return_spot())
		_:
			_player.place_at(_start_spot())
			_player.get_lifecycle_bus().set_phase(MatchLifecycleBus.Phase.RALLY)


func _next_ball() -> void:
	if _is_partner_walking():
		_delay.start(WALK_CHECK_DELAY)
		return
	_remove_old_balls()
	_hitter = null
	_has_clipped_net = false
	_rating = ""
	_quality = 0.0
	_is_right_shot = false
	_step_index = 0
	_rally_points = 0
	_draw_ball()
	_show_zones()
	ball_started.emit(ball_index)
	if drill.is_rally():
		step_started.emit(_step())
		_partner.get_lifecycle_bus().set_phase(MatchLifecycleBus.Phase.RALLY)
	match drill.kind:
		Drill.Kind.SERVE:
			_player.stop()
			_player.place_to_serve(session.get_serve_marker(_is_from_right(), _side()))
			_player.request_serve()
		Drill.Kind.SERVE_RALLY:
			_partner.place_at(_partner_spot())
			_player.stop()
			_player.place_to_serve(session.get_serve_marker(_is_from_right(), _side()))
			_player.request_serve()
		Drill.Kind.RETURN:
			_prepare_return()
		Drill.Kind.PASSING:
			_feed()
			_partner.get_lifecycle_bus().set_phase(MatchLifecycleBus.Phase.RALLY)
			(_partner.controller as AiController).take_net()
		_:
			_feed()


## The partner serves to the player, diagonally from the side the player returns on.
func _prepare_return() -> void:
	for player: Player in [_player, _partner]:
		player.stop()
		player.get_lifecycle_bus().set_phase(MatchLifecycleBus.Phase.IDLE)
	_partner.place_to_serve(session.get_serve_marker(_is_from_right(), -_side()))
	_player.return_position.take(_return_spot())
	session.cameras.frame_return(_player)
	_partner.request_serve()


## Picks the ball to be played next.
func _draw_ball() -> void:
	_fed = drill
	var index: int = ball_index
	if drill.mix:
		if _mix.is_empty():
			_mix = drill.mix.duplicate()
			_mix.shuffle()
		_fed = _mix.pop_back()
		index = randi()
	_bounce = _fed.bounces[index % _fed.bounces.size()]


## Shoots the next ball of the drill from the machine.
func _feed() -> void:
	var bounce: Vector2 = _bounce
	bounce += Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _fed.scatter
	var ball: Ball = session.ball_machine.shoot(
		Vector3(bounce.x, 0.0, bounce.y) * _side(),
		randf_range(_fed.speed.x, _fed.speed.y),
		_fed.spin,
		_fed.lob_height
	)
	_player.get_lifecycle_bus().set_phase(MatchLifecycleBus.Phase.RALLY)
	_play(ball)
	_player.set_active_ball(ball)


## Watches `ball` from now on.
func _play(ball: Ball) -> void:
	_ball = ball
	_ball_seconds = 0.0
	ball.on_ground.connect(_on_ball_landed)
	ball.on_net_cord.connect(_on_net_clipped)
	ball.struck_net.connect(session.court.shake_net)


## A serve is tossed.
func _on_ball_tossed(ball: Ball) -> void:
	if not drill:
		return
	_play(ball)
	_player.set_active_ball(ball)
	# The partner of a rally only watches the serve, until it is hit.
	if _partner and not drill.is_rally():
		_partner.set_active_ball(ball)


func _on_partner_served(_server: Player) -> void:
	_player.get_lifecycle_bus().set_phase(MatchLifecycleBus.Phase.RALLY)
	session.stadium.show_serve_speed(_partner.ball)


func _on_partner_hit() -> void:
	if not _ball or _partner.ball != _ball:
		return
	var is_reply: bool = _hitter == _player
	_hitter = _partner
	if drill.is_rally():
		_ball_seconds = 0.0
		_has_clipped_net = false
	elif is_reply:
		_judge(0, tr("CUT OFF"), tr("Your partner reached the ball"))


func _on_player_hit() -> void:
	if not _ball or _player.ball != _ball:
		return
	_hitter = _player
	_ball_seconds = 0.0
	_hit_speed_kmh = _ball.velocity.length() * 3.6
	_stroke = _player.queued_stroke
	_is_right_shot = Drill.is_shot(_asked_shot(), _stroke)
	if drill.is_rally():
		_instruct_partner()
	if drill.kind == Drill.Kind.PASSING or drill.is_rally():
		_partner.set_active_ball(_ball)
	if _is_serving():
		session.stadium.show_serve_speed(_ball)


## Whether the player's stroke being played is a serve
func _is_serving() -> bool:
	return (
		drill.kind == Drill.Kind.SERVE
		or (drill.kind == Drill.Kind.SERVE_RALLY and _step_index == 0)
	)


## The stroke that counts now
func _asked_shot() -> Drill.Shot:
	return _step().shot if drill.is_rally() else drill.shot


func _on_shot_rated(rating: String, quality: float) -> void:
	_rating = rating
	_quality = quality


func _on_net_clipped() -> void:
	_has_clipped_net = true


func _on_ball_landed() -> void:
	# The rating of the shot, which the same bounce ends, may have judged the ball already.
	if not _ball:
		return
	if _hitter == _player:
		# In a rally the ball was in when it bounces again: the partner did not reach it.
		if _ball.bounces_since_stroke == 1:
			_judge_landing()
		else:
			_judge(drill.finish_points, tr("TOO GOOD"), tr("Your partner did not reach the ball"))
	elif drill.is_rally() and _hitter == _partner and _ball.bounces_since_stroke == 1:
		_check_partner_ball()
	elif _hitter == _partner and _partner and _ball.bounces_since_stroke == 1:
		_check_partner_serve()
	elif _ball.bounces_since_stroke >= 2:
		_judge(0, tr("MISSED"), tr("You did not reach the ball"))
	else:
		_check_taken_early()


## A ball to be volleyed or smashed must not bounce.
func _check_taken_early() -> void:
	if _asked_shot() in [Drill.Shot.VOLLEY, Drill.Shot.SMASH]:
		_judge(0, tr("TOO LATE"), tr("Take the ball before it bounces"))


## The rally is played again if the partner's ball is out.
func _check_partner_ball() -> void:
	var own_half: Court.CourtRegion = session.get_far_half(-_side())
	if session.court.line_margin(_ball.position, _ball.impact, own_half) < 0.0:
		_repeat(tr("PARTNER'S MISTAKE"))
	else:
		_check_taken_early()


## A serve of the partner that is not in is played again.
func _check_partner_serve() -> void:
	var box: Court.CourtRegion = session.get_service_box(_is_from_right(), -_side())
	var margin: float = session.court.line_margin(_ball.position, _ball.impact, box)
	if margin < 0.0 or _has_clipped_net:
		_repeat(tr("LET") if margin >= 0.0 else tr("FAULT"))


## The first bounce of the player's ball decides.
func _judge_landing() -> void:
	var landing: Vector3 = _ball.last_bounce_position
	var is_serve: bool = _is_serving()
	var region: Court.CourtRegion = (
		session.get_service_box(_is_from_right(), _side())
		if is_serve
		else session.get_far_half(_side())
	)
	var is_in: bool = session.court.line_margin(_ball.position, _ball.impact, region) >= 0.0
	if is_in and is_serve and _has_clipped_net:
		_repeat(tr("LET"))
		return
	if not is_in:
		_judge_miss(landing, is_serve)
		return
	if not _is_right_shot:
		_judge(0, tr("IN"), _wrong_shot_text())
		return

	var speed: String = "%d km/h" % roundi(_hit_speed_kmh)
	var bonus: int = drill.perfect_points if _quality >= ShotFeedback.RATING_PERFECT else 0
	var timing: String = _rating.replace("\n", " - ")
	if _fed.choices:
		if _is_good_choice(Vector2(landing.x, landing.z)):
			for zone in _zones:
				zone.flash()
			_judge(drill.zone_points + bonus, tr("GOOD CHOICE  %s") % speed, timing)
		else:
			_judge(drill.in_points, tr("IN  %s") % speed, tr(_fed.wrong_choice))
		return
	var distance: float = INF
	var areas: Array[Rect2] = get_zone_areas()
	for i in areas.size():
		var to_zone: float = _distance(areas[i], Vector2(landing.x, landing.z))
		if to_zone <= ZONE_TOLERANCE:
			_zones[i].flash()
			_judge_hit(drill.zone_points + bonus, tr("TARGET  %s") % speed, timing)
			return
		distance = minf(distance, to_zone)
	if distance < NEAR_MISS:
		timing = tr("%.1f m beside the target  -  %s") % [distance, timing]
	_judge_hit(drill.in_points + bonus, tr("IN  %s") % speed, timing)


## Whether the stroke that landed at `landing` (x, z) is one of the good answers to the ball
func _is_good_choice(landing: Vector2) -> bool:
	for choice in _fed.choices:
		if not choice.matches(_stroke):
			continue
		var area: Rect2 = choice.area_for(_bounce.x < 0.0)
		if not area.has_area() or _distance(_to_court(area), landing) <= ZONE_TOLERANCE:
			return true
	return false


## A ball that is in and counts: the end of it, or in a rally of one stroke, and the next follows.
func _judge_hit(gained: int, headline: String, detail: String) -> void:
	if not drill.is_rally():
		_judge(gained, headline, detail)
		return
	if _step_index + 1 == drill.steps.size():
		_judge(gained + drill.finish_points, tr("RALLY COMPLETE"), headline + "  -  " + detail)
		return
	points += gained
	_rally_points += gained
	step_judged.emit(gained, headline, detail)
	_step_index += 1
	_show_zones()
	step_started.emit(_step())


## Tells how and why the player's ball missed the court.
func _judge_miss(landing: Vector3, is_serve: bool) -> void:
	var headline: String = "OUT"
	var depth: float = GameConstants.SERVICE_LINE if is_serve else GameConstants.COURT_LENGTH_HALF
	if signf(landing.z) == _side():
		headline = "NET"
	elif absf(landing.z) > depth + Ball.RADIUS:
		headline = "LONG"
	else:
		headline = "WIDE"
	# The rating of a rally shot already names the miss on its first line.
	var cause: String = _rating.get_slice("\n", 1) if "\n" in _rating else _rating
	if is_serve and _quality >= ShotFeedback.RATING_GOOD:
		cause = (
			tr("%s TIMING - %s")
			% [_rating, tr("TOO LOW") if headline == "NET" else tr("TOO CLOSE TO THE LINE")]
		)
	_judge(0, tr(headline), cause)


func _wrong_shot_text() -> String:
	return tr(WRONG_SHOT_TEXTS.get(_asked_shot(), ""))


func _judge(gained: int, headline: String, detail: String) -> void:
	_drop_ball()
	points += gained
	ball_index += 1
	_step_index = 0
	ball_judged.emit(gained, headline, detail)
	if ball_index >= drill.balls:
		_finish()
		return
	_delay.start(BALL_DELAY)
	_walk_to_places()


func _repeat(reason: String) -> void:
	_drop_ball()
	points -= _rally_points
	_rally_points = 0
	_step_index = 0
	ball_repeated.emit(reason)
	_delay.start(BALL_DELAY)
	_walk_to_places()


func _finish() -> void:
	var is_record: bool = DrillRecords.submit(drill, points)
	await get_tree().create_timer(BALL_DELAY, false).timeout
	# Stopped or restarted meanwhile
	if not drill or ball_index < drill.balls:
		return
	var played: Drill = drill
	var scored: int = points
	stop()
	finished.emit(played, scored, is_record)


## The ball is over; it flies on until the next one.
func _drop_ball() -> void:
	if not _ball:
		return
	_ball.on_ground.disconnect(_on_ball_landed)
	_ball.on_net_cord.disconnect(_on_net_clipped)
	_old_balls.append(_ball)
	_ball = null
	for player: Player in [_player, _partner]:
		if player:
			player.cancel_stroke()
			player.set_active_ball(null)


func _remove_old_balls() -> void:
	for ball in _old_balls:
		if is_instance_valid(ball):
			ball.queue_free()
	_old_balls.clear()


func _show_zones() -> void:
	var areas: Array[Rect2] = get_zone_areas()
	while _zones.size() > areas.size():
		_zones.pop_back().queue_free()
	while _zones.size() < areas.size():
		var zone: DrillZone = zone_scene.instantiate()
		session.add_child(zone)
		_zones.append(zone)
	for i in areas.size():
		_zones[i].cover(areas[i])


func _is_from_right() -> bool:
	return drill.is_from_right(ball_index)


## Side of the net (sign of z) the player plays on
func _side() -> float:
	return signf(_player.global_position.z)


func _start_spot() -> Vector3:
	return Vector3(drill.start.x, 0.0, drill.start.y) * _side()


func _return_spot() -> Vector3:
	return _player.return_position.spot_for(
		session.get_return_marker(_is_from_right(), _side()), false
	)


## `zone` of the drill (see Drill.zones) as an area of the court (x, z)
func _to_court(zone: Rect2) -> Rect2:
	var side: float = _side()
	var area := Rect2(
		Vector2(zone.position.x, -zone.position.y) * side, Vector2(zone.size.x, -zone.size.y) * side
	)
	return area.abs()


static func _distance(area: Rect2, point: Vector2) -> float:
	return point.distance_to(point.clamp(area.position, area.end))
