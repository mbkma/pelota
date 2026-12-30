## Keeps the two computers of an online match together (see OnlinePlay). Each plays the whole match
## with the same rules and only needs to hear of what the other decides:
## - The own player plays without any delay. Its state goes to the opponent many times a second, and
##   the opponent's player follows the one that comes from there (see RemoteController).
## - Whoever hits the ball says how it flies. The opponent hears of it half a round trip later, and
##   the answer takes as long: therefore a ball flies slower to the opponent, by just so much that
##   it gets to the racket as the news of the next stroke arrives. The ball coming in always flies
##   at its true speed, so nobody has to react faster than in a match at home.
## - The computer of the player the ball flies to judges where it lands, for both (see
##   MatchManager).
## - A serve waits until both are ready.
class_name OnlineLink
extends Node

const STATES_PER_SECOND: float = 30.0
## Seconds it takes at most until everybody stands where they are put
const PLACING_TIME: float = 0.05
## Slowest and fastest a ball flies to the opponent, as a share of its true speed: faster to catch
## up if the opponent meets it earlier than it looked
const FLIGHT_RATES: Vector2 = Vector2(0.6, 1.25)

@export var match_manager: MatchManager

## Whether this is an online match
var is_active: bool = OnlinePlay.is_playing()

## How often the players have been put somewhere, the same on both computers at the same point of
## the match
var _placements: int = 0
## Balls hit by [the own player, the opponent]
var _own_hits: int = 0
var _opponent_hits: int = 0
## Whether the hit being taken over from the opponent was forced
var _opponent_forced: bool = false
var _seconds_to_state: float = 0.0
## The ball flying to the opponent, null for none, and how much longer (s) than it truly takes it
## still has to fly
var _outgoing_ball: Ball
var _seconds_to_lose: float = 0.0


func _ready() -> void:
	set_physics_process(is_active)
	if not is_active:
		return
	OnlinePlay.state_received.connect(_on_state_received)
	OnlinePlay.serve_received.connect(_on_serve_received)
	OnlinePlay.hit_received.connect(_on_hit_received)
	OnlinePlay.bounce_received.connect(match_manager.judge_opponent_bounce)
	local_player().serve_begun.connect(_on_serve_begun)


func _physics_process(delta: float) -> void:
	_pace_outgoing_ball(delta)
	_seconds_to_state -= delta
	if _seconds_to_state > 0.0 or not _is_match_on():
		return
	_seconds_to_state += 1.0 / STATES_PER_SECOND
	OnlinePlay.send_state(OnlineState.of(local_player(), _placements, _own_hits))


func local_player() -> Player:
	return match_manager.get_player(OnlinePlay.local_team)


## The player of the opponent
func remote_player() -> Player:
	return match_manager.get_player(1 - OnlinePlay.local_team)


## The gusts both computers draw alike, null offline
func gusts() -> RandomNumberGenerator:
	return OnlinePlay.gusts if is_active else null


## The players are put somewhere: the states from before do not count any more.
func count_placement() -> void:
	if not is_active:
		return
	_placements += 1
	_seconds_to_state = PLACING_TIME
	var controller: RemoteController = _remote_controller()
	if controller:
		controller.forget_state()


## `player` has hit the ball: tells the opponent if it is the own one. Returns whether the shot was
## forced, `forced` as this computer sees it, or as the opponent's does for its own.
func share_hit(player: Player, forced: bool) -> bool:
	if not is_active:
		return forced
	if player != local_player():
		return _opponent_forced
	_own_hits += 1
	OnlinePlay.send_hit(OnlineHit.of(player, forced))
	_outgoing_ball = player.ball
	_seconds_to_lose = OnlinePlay.round_trip()
	_pace_outgoing_ball(0.0)
	return forced


## Lets the ball fly to the opponent so slowly that the answer is there in time: at every moment for
## where the opponent goes to meet it. `delta` seconds have passed.
func _pace_outgoing_ball(delta: float) -> void:
	if not is_instance_valid(_outgoing_ball):
		_outgoing_ball = null
		return
	_seconds_to_lose -= delta * (1.0 - _outgoing_ball.flight_rate)
	var opponent: Player = remote_player()
	var stroke: Stroke = opponent.queued_stroke
	var depth: float = stroke.step.point.z if stroke and stroke.step else opponent.position.z
	var seconds: float = 0.0
	for step in _outgoing_ball.predict_trajectory():
		if step.point.z * signf(depth) >= absf(depth):
			break
		seconds = step.time * _outgoing_ball.flight_rate
	# Past the opponent it flies on as it did.
	if seconds > 0.0:
		_outgoing_ball.flight_rate = clampf(
			seconds / maxf(seconds + _seconds_to_lose, 0.01), FLIGHT_RATES.x, FLIGHT_RATES.y
		)


## Not during the warm-up, which each computer shows on its own, nor after the match.
func _is_match_on() -> bool:
	return (
		match_manager.current_state
		not in [MatchManager.MatchState.NOT_STARTED, MatchManager.MatchState.GAME_OVER]
	)


## Null during the warm-up
func _remote_controller() -> RemoteController:
	return remote_player().controller as RemoteController


func _on_state_received(state: OnlineState) -> void:
	var controller: RemoteController = _remote_controller()
	if controller and state.placements == _placements:
		controller.follow(state, state.hits - _opponent_hits)


func _on_serve_begun(stroke: Stroke) -> void:
	var serve := OnlineHit.new()
	serve.stroke = stroke
	OnlinePlay.send_serve(serve)


func _on_serve_received(serve: OnlineHit) -> void:
	var controller: RemoteController = _remote_controller()
	if controller and serve.stroke.stroke_type == Stroke.StrokeType.SERVE:
		controller.serve(serve.stroke)


func _on_hit_received(hit: OnlineHit) -> void:
	if not _remote_controller():
		return
	_opponent_hits += 1
	_outgoing_ball = null
	_opponent_forced = hit.was_forced
	remote_player().take_over_hit(hit)
