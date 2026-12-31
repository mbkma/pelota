## Situation the AI decides a shot in: where the ball is met, how stretched the player is, where
## the opponent stands and the chosen intent and target lane.
class_name AiPointContext
extends RefCounted

enum BallSide {
	FOREHAND,
	BACKHAND,
}

enum ShotIntent {
	SAFE,
	NEUTRAL,
	ATTACK,
	SERVE,
}

enum TargetLane {
	CROSS,
	CENTER,
	DOWN_THE_LINE,
}

## The opponent covers the court best a little toward the side the ball is hit from: this share
## of the contact's distance from the middle.
const COVERING_SHARE: float = 0.35
## Distance (m) of the opponent sideways from its covering position from which it counts as out
## of position, and from which fully.
const OUT_OF_POSITION_START: float = 0.8
const OUT_OF_POSITION_FULL: float = 2.8
## Bounce depth (m from the net) from which an incoming ball is short, and from which fully; and
## its pace (m/s off the opponent's racket) from which it is weak, and from which fully. A short
## ball is a chance, a short and weak one a full chance; a serve, always short, is none. Hawk-Eye
## tracked rally balls bounce ~8 m from the net (3.7 m inside the baseline); a short ball lands
## around the service line.
const SHORT_BOUNCE_START: float = 7.5
const SHORT_BOUNCE_FULL: float = 5.5
const WEAK_PACE_START: float = 27.0
const WEAK_PACE_FULL: float = 20.0
## The player reaches the ball from this far (m) away.
const REACH: float = 0.8
## A ball met inside the service line below ATTACK_HEIGHT.x (m) has to be lifted over the net and
## cannot be attacked (e.g. a drop shot); fully from ATTACK_HEIGHT.y on, about the net cord.
const ATTACK_HEIGHT: Vector2 = Vector2(0.5, 0.9)

## Chance a high ball gives that the player waited for (see OpponentMemory.expected_high_ball)
const EXPECTED_HIGH_BALL_OPPORTUNITY: float = 0.8

## Share of the limit of a neutral ball (see BallLimits) below which a ball is hard
const NEUTRAL_SHARE: float = 0.7
## Longest time (s) an opponent on its way to the net is expected to keep running
const RUN_IN_TIME: float = 1.2
## Depth (m from the net) from which on the opponent is at the net, and up to which not at all
const AT_NET_DEPTH: Vector2 = Vector2(4.5, 7.5)

var player: Player
## How good the CPU is
var difficulty: AiDifficulty
## What it knows about the opponent
var memory: OpponentMemory
## How much it risks, in [-1, 1] (see PlayerMentalState.boldness)
var boldness: float = 0.0
## Side (sign of x) of the opponent's court the last shot was meant to open for this one; 0: none
var planned_side: float = 0.0
var play_style: AiPlayStyle
## The patterns the player follows and its weak spots
var habits: ScoutingReport
## Shots the player has hit in this rally, the serve included
var shots_played: int = 0
## Step the ball is met at; null for a serve.
var closest_step: TrajectoryStep
var is_serve: bool = false
var is_second_serve: bool = false

var player_position: Vector3
var ball_position: Vector3
var incoming_ball_speed: float = 0.0
## Share of the time until contact the player needs to get to the ball: near 1 it barely gets
## there.
var stretch: float = 0.0
var player_stamina_ratio: float = 1.0
## Where the opponent stands as the shot is decided
var opponent_position: Vector3
## How far out of position the opponent is, in [0, 1] (see OUT_OF_POSITION_START), and the side
## (sign of x) of the open court away from it; 0 while it is in position.
var opponent_out_of_position: float = 0.0
var open_side: float = 0.0
## How close to the net the opponent is when the ball is met, in [0, 1] (see AT_NET_DEPTH): one
## running in counts for where it gets to.
var opponent_at_net: float = 0.0

var ball_side: BallSide = BallSide.FOREHAND
## How much of a chance the incoming ball gives, in [0, 1]: a short ball can be attacked or
## angled away (see SHORT_BOUNCE_START).
var opportunity: float = 0.0
## How far the ball can be attacked where it is met, in [0, 1]: not when it is met low near the
## net (see ATTACK_HEIGHT)
var attackable: float = 1.0
## How much a deep incoming ball pushes the player back, in [0, 1] (see
## ContactQuality.depth_pressure)
var depth_pressure: float = 0.0
## How surely the player waited for this high ball, in [0, 1]: then neither its height nor its depth
## hurts it.
var expected_high_ball: float = 0.0
## How much the ball lets the player do, as for a human (see BallLimits); null for a serve or volley
var reading: BallLimits.Reading = null
var intent: ShotIntent = ShotIntent.NEUTRAL
var target_lane: TargetLane = TargetLane.CROSS
## Whether the shot is a short angle cross court that pulls the opponent out wide
var is_angle: bool = false
## Whether the shot is a lob
var is_lob: bool = false
## Whether the shot is a drop shot
var is_drop: bool = false
## Where a serve goes
var serve_spot: OpponentMemory.ServeSpot = OpponentMemory.ServeSpot.T


## Context for meeting the ball at `step`, or for a serve when `step` is null.
func _init(target_player: Player, step: TrajectoryStep, opponent_memory: OpponentMemory) -> void:
	player = target_player
	memory = opponent_memory
	difficulty = GameplaySettings.get_ai_difficulty(target_player)
	boldness = target_player.mental_state.boldness * difficulty.adaptation
	play_style = target_player.player_data.play_style
	habits = ScoutingReport.of(target_player.player_data)
	closest_step = step
	is_serve = step == null
	is_second_serve = is_serve and target_player.session.is_second_serve()

	player_position = target_player.global_position
	ball_position = step.point if step else player_position
	if target_player.ball:
		incoming_ball_speed = target_player.ball.velocity.length()
	player_stamina_ratio = target_player.get_stamina_ratio()
	observe_opponent()

	var side_dot: float = (ball_position - player_position).dot(
		target_player.model.forehand_direction()
	)
	ball_side = BallSide.FOREHAND if side_dot > 0.0 else BallSide.BACKHAND
	if not step:
		return
	var to_ball := Vector3(
		ball_position.x - player_position.x, 0.0, ball_position.z - player_position.z
	)
	var run: Vector3 = to_ball - to_ball.limit_length(REACH)
	stretch = target_player.time_to_reach(player_position + run) / maxf(step.time, 0.001)
	if absf(ball_position.z) < GameConstants.SERVICE_LINE:
		attackable = clampf(
			inverse_lerp(ATTACK_HEIGHT.x, ATTACK_HEIGHT.y, ball_position.y), 0.0, 1.0
		)
	if not step.is_volley_contact():
		var is_return: bool = target_player.is_returning_serve()
		var bounce_depth: float = absf(_bounce_point(target_player.ball).z)
		depth_pressure = ContactQuality.depth_pressure(bounce_depth, is_return)
		var skill: float = target_player.stats.side_precision01(
			player_stamina_ratio, is_return, ball_side == BallSide.BACKHAND
		)
		reading = ReadShot.LIMITS.read(
			target_player, step, ContactWindow.STANDARD, skill, 1.0, false
		)
		if is_return:
			return
		var short: float = clampf(
			inverse_lerp(SHORT_BOUNCE_START, SHORT_BOUNCE_FULL, bounce_depth), 0.0, 1.0
		)
		var weak: float = clampf(
			inverse_lerp(WEAK_PACE_START, WEAK_PACE_FULL, incoming_ball_speed), 0.0, 1.0
		)
		opportunity = maxf(short * lerpf(0.5, 1.0, weak) * attackable, reading.sit_up)
		expected_high_ball = memory.expected_high_ball()
		opportunity = maxf(opportunity, EXPECTED_HIGH_BALL_OPPORTUNITY * expected_high_ball)
		depth_pressure *= 1.0 - expected_high_ball


## How hard the ball read is to do anything with, in [0, 1]: 0 for a neutral ball
func hardship() -> float:
	if not reading:
		return 0.0
	var neutral: float = ReadShot.LIMITS.neutral_limit
	var hard: float = clampf(1.0 - maxf(reading.limit, 0.0) / (neutral * NEUTRAL_SHARE), 0.0, 1.0)
	return hard * (1.0 - expected_high_ball)


## Looks where the opponent stands now: how far out of position it is and where the open court
## is.
func observe_opponent() -> void:
	opponent_position = player.opponent.global_position
	var off_cover: float = opponent_position.x - ball_position.x * COVERING_SHARE
	opponent_out_of_position = clampf(
		inverse_lerp(OUT_OF_POSITION_START, OUT_OF_POSITION_FULL, absf(off_cover)), 0.0, 1.0
	)
	open_side = -signf(off_cover) if opponent_out_of_position > 0.0 else 0.0
	var time_left: float = player.get_seconds_to_contact()
	if closest_step and not is_finite(time_left):
		time_left = closest_step.time
	var run_in: float = -player.opponent.velocity.z * signf(opponent_position.z)
	var depth: float = absf(opponent_position.z) - maxf(run_in, 0.0) * minf(time_left, RUN_IN_TIME)
	opponent_at_net = clampf(inverse_lerp(AT_NET_DEPTH.y, AT_NET_DEPTH.x, depth), 0.0, 1.0)


## Where the incoming ball bounces on this side
static func _bounce_point(ball: Ball) -> Vector3:
	for step in ball.predict_trajectory():
		if step.bounces > ball.bounces_since_stroke:
			return step.point
	return ball.last_bounce_position


## Side (sign of x) of the opponent's court a shot into `lane` goes to: cross court goes to the
## other side than the ball is met on, down the line to the same side.
func lane_side(lane: TargetLane) -> float:
	var hit_side: float = signf(ball_position.x) if not is_zero_approx(ball_position.x) else 1.0
	match lane:
		TargetLane.CROSS:
			return -hit_side
		TargetLane.DOWN_THE_LINE:
			return hit_side
	return 0.0


## Whether the stroke is a volley: the ball is taken before it bounces.
func is_volley() -> bool:
	return closest_step != null and closest_step.is_volley_contact()


func is_smash() -> bool:
	return closest_step != null and closest_step.is_smash_contact()


## How much the player's weak spots spread the shot (share added), and the share of its pace they
## leave.
func weak_error_growth() -> float:
	var growth: float = 0.0
	for spot in habits.weak_spots:
		growth += spot.error_growth * spot.share(self)
	return growth


func weak_pace_share() -> float:
	var pace: float = 1.0
	for spot in habits.weak_spots:
		pace -= spot.pace_loss * spot.share(self)
	return pace


## Side of the opponent a ball to `side` (sign of x) of its court comes to
func opponent_side(side: float) -> BallSide:
	var forehand: float = player.opponent.model.forehand_direction().x
	return BallSide.FOREHAND if side * forehand > 0.0 else BallSide.BACKHAND


## Name of the shot into `lane` in the CPU's memory (see OpponentMemory.pattern_factor)
func lane_pattern(lane: TargetLane) -> StringName:
	return StringName("%s %s" % [BallSide.keys()[ball_side], TargetLane.keys()[lane]])


## Name of a serve to `spot` from the side the player serves from
func serve_pattern(spot: OpponentMemory.ServeSpot) -> StringName:
	return StringName("SERVE %d %d" % [signi(int(signf(player_position.x))), spot])
