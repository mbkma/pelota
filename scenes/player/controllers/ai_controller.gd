## AI controller: computes strokes and movement automatically
class_name AiController
extends Controller

enum Phase {
	SERVING,
	## Waiting for the opponent's shot to come toward the player
	ANTICIPATION,
	## Ball incoming: compute the stroke and move to meet the ball
	LOCK_IN,
	## Stroke queued: the player swings and hits when the ball arrives
	WAITING_FOR_HIT,
}

## Seconds the AI waits before it serves: it bounces the ball meanwhile (see PlayerGestures)
const SERVE_DELAY: float = 2.1
## Seconds the AI needs to react to the opponent's shot before it moves to meet the ball (a pro
## returner's first step comes ~0.25-0.3 s after the serve is hit); a fast serve away from the
## returner is an ace. A disguised drop shot adds to it (see Ball.reaction_delay).
const REACTION_TIME: float = 0.28
## Angle (rad) within which a ball moving toward the player counts as incoming
const INCOMING_ANGLE: float = PI / 6.0
## Ball speed (m/s) below which the ball does not count as incoming
const INCOMING_MIN_SPEED: float = 3.0
## Seconds before contact the AI commits to where its shot goes: it aims it then, from where the
## opponent stands at that moment.
const COMMIT_TIME: float = 0.35
## Seconds the AI needs to react at the net (see REACTION_TIME), waiting on its toes for a ball that
## is there twice as fast.
const NET_REACTION_TIME: float = 0.16
## Seconds added to both for a player without any stamina left
const TIRED_REACTION_TIME: float = 0.09
## Net play skill of a player who avoids the net, and of one who loves to be there: the stats of the
## professionals all lie in between.
const NET_PLAY_RANGE: Vector2 = Vector2(0.62, 0.9)
## Chance to follow a good offensive shot to the net, for NET_PLAY_RANGE
const NET_APPROACH_CHANCE: Vector2 = Vector2(0.25, 0.85)
## A ball played from around the service line leaves the player nearer to the net than to the
## baseline: it goes on to the net, always from NET_FOLLOW_DEPTH.x (m from the net) on, and hardly
## from NET_FOLLOW_DEPTH.y on, unless the shot is a good approach (see below).
const NET_FOLLOW_DEPTH: Vector2 = Vector2(8.2, 10.2)
## Chance to follow a first serve in to the net, for NET_PLAY_RANGE
const SERVE_AND_VOLLEY_CHANCE: Vector2 = Vector2(0.0, 0.14)
## The same for a player whose pattern that is (see GamePattern), and the chance to follow a good
## offensive shot of one whose pattern is to rush the net
const PATTERN_SERVE_AND_VOLLEY_CHANCE: float = 0.45
const PATTERN_APPROACH_CHANCE: float = 0.95
## Depth (m from the net) a player waits at after a drop shot from deep in the court
const DROP_SHOT_RECOVERY_DEPTH: float = 10.5
## A good offensive shot to approach behind: an attack met in position (positioning quality),
## landing deep or wide (share of the half length or width), and fast (m/s) or with the
## opponent stretched (m from the landing point).
const APPROACH_MIN_POSITIONING: float = 0.7
const APPROACH_DEEP: float = 0.77
const APPROACH_WIDE: float = 0.65
const APPROACH_MIN_SPEED: float = 28.0
const APPROACH_STRETCH_DISTANCE: float = 3.0
## The AI only follows an attack to the net when it hits from at least this far inside the
## baseline (m), i.e. after attacking a short ball, and when it gets to SPLIT_STEP_DEPTH (m from
## the net) before the opponent meets the ball (REPLY_DELAY s after the bounce at the earliest,
## later when it has to run to the ball): from there it volleys the reply and closes in, rather
## than being passed from the middle of the court.
const NET_APPROACH_INSIDE_BASELINE: float = 1.5
const SPLIT_STEP_DEPTH: float = 6.0
const REPLY_DELAY: float = 0.35
## Recovery depth behind the baseline (m) for the play style's court position: this far behind
## it on the baseline (0), up to COURT_POSITION_IN inside it (-1) and COURT_POSITION_BACK
## farther back (1). In Hawk-Eye tracking a player stands ~1.5 m behind the baseline when the
## opponent hits.
const RECOVERY_BEHIND_BASELINE: float = 1.0
const COURT_POSITION_IN: float = 1.5
const COURT_POSITION_BACK: float = 2.3
## After a weak shot (met out of position, played safe or landing short) the AI recovers this
## much deeper (m) to cover the opponent's attack; after a good attack it steps this much in.
const WEAK_SHOT_STEP_BACK: float = 0.6
const ATTACK_STEP_IN: float = 0.9
const WEAK_SHOT_POSITIONING: float = 0.5
const SHORT_SHOT_DEPTH: float = 8.0
## Earliness (see ContactWindow) the AI takes groundstrokes at, from the least to the most
## aggressive play style (an aggressive player takes the ball earlier), and its random variation
## per ball.
const EARLINESS: Vector2 = Vector2(0.3, 0.75)
const EARLINESS_VARIATION: float = 0.15
## Earliness of a short ball: the AI moves in and takes it early, inside the court, to attack it.
## A ball counts as short when it can be met on the rise SHORT_BALL_DEPTH.x (m from the net) or
## closer, fully from SHORT_BALL_DEPTH.y.
const SHORT_BALL_EARLINESS: float = 0.9
const SHORT_BALL_DEPTH: Vector2 = Vector2(10.0, 7.5)
## How far (m) to the side the AI waits for a serve, and moves back to after its own shot, for an
## opponent that always serves or hits there (see OpponentMemory)
const SERVE_LEAN: float = 0.6
const RALLY_LEAN: float = 0.6
## Seconds the AI reacts earlier to a serve going where the opponent always serves, and later to one
## that does not
const EXPECTED_SERVE_TIME: float = 0.07
const SURPRISING_SERVE_TIME: float = 0.05
## Share of the top speed the AI recovers at: it jogs back into position rather than sprinting,
## so like a tracked pro it is often still on its way when the opponent hits.
const RECOVERY_SPEED_FACTOR: float = 0.7
## Speeds (shares of the top speed) the AI runs to the ball at, the slowest first that gets it there
## APPROACH_SET_TIME seconds before contact.
const APPROACH_SPEED_FACTORS: Array[float] = [0.45, 0.55, 0.65, 0.75, 0.85]
const APPROACH_SET_TIME: float = 0.75

## A shot within this distance (m) of the middle goes neither cross court nor down the line
const MIDDLE_WIDTH: float = 0.8

var _strategy: PointStrategy
## Seconds the serve coming in is reacted to later than usual (see _surprise_of)
var _serve_surprise: float = 0.0
## Stroke handed to the player (queued by the controller, executed by the player)
var _pending_stroke: Stroke = null
var _current_phase: Phase = Phase.ANTICIPATION
## Whether the AI moved in to play at the net; it stays there until it has to play a groundstroke.
var _plays_at_net: bool = false
## Whether the AI committed to where the pending stroke goes (see COMMIT_TIME).
var _committed: bool = false
## Whether the AI is recovering into position after its shot (see RECOVERY_SPEED_FACTOR).
var _recovering: bool = false
## Share of the top speed the AI runs to the ball at (see _pace_approach)
var _approach_speed: float = 1.0
## Seconds the ball has been coming toward the player (see REACTION_TIME).
var _incoming_time: float = 0.0


func _ready() -> void:
	set_meta("logger_name", "%s (AI)" % player.player_data.last_name)
	_strategy = PointStrategy.new(player)
	player.ball_hit.connect(_on_player_ball_hit)


func request_serve() -> void:
	_current_phase = Phase.SERVING
	var stroke: Stroke = _strategy.compute_stroke(null)
	_log_stroke("Serve", stroke)
	await get_tree().create_timer(SERVE_DELAY).timeout
	_pending_stroke = stroke


func update(delta: float) -> void:
	if not player.ball:
		return

	match _current_phase:
		Phase.ANTICIPATION:
			_incoming_time = _incoming_time + delta if _is_ball_incoming() else 0.0
			if _incoming_time >= _reaction_time():
				_current_phase = Phase.LOCK_IN
		Phase.LOCK_IN:
			_lock_in()
		Phase.WAITING_FOR_HIT:
			_commit()


func get_move_direction() -> Vector3:
	return _own_move_direction(
		RECOVERY_SPEED_FACTOR if _recovering and not _plays_at_net else _approach_speed
	)


func get_stroke() -> Stroke:
	return _pending_stroke


func get_aim_marker_position() -> Variant:
	if _pending_stroke:
		return _pending_stroke.stroke_target
	return null


## Plays at the net from now on.
func take_net() -> void:
	_plays_at_net = true


func get_current_phase() -> Phase:
	return _current_phase


func ball_changed(_ball: Ball) -> void:
	# The ball the server tosses is not one to return.
	if _current_phase != Phase.SERVING:
		_reset_to_anticipation()


func on_lifecycle_phase_changed(current_phase: MatchLifecycleBus.Phase) -> void:
	match current_phase:
		MatchLifecycleBus.Phase.SERVING:
			_current_phase = Phase.SERVING
		MatchLifecycleBus.Phase.RALLY:
			if _current_phase == Phase.SERVING:
				_current_phase = Phase.ANTICIPATION
		MatchLifecycleBus.Phase.POINT_ENDED, MatchLifecycleBus.Phase.IDLE:
			_reset_to_anticipation()
			_plays_at_net = false
			_recovering = false


func _reset_to_anticipation() -> void:
	_current_phase = Phase.ANTICIPATION
	_pending_stroke = null
	_incoming_time = 0.0
	_approach_speed = 1.0


## Notes where the opponent serves and hits to.
func watch_shot(is_serve: bool) -> void:
	_serve_surprise = 0.0
	var opponent: Player = player.opponent
	var landing: Variant = player.ball.landing_point()
	if landing == null or signf(landing.z) != signf(player.global_position.z):
		return
	if is_serve:
		var from_side: int = int(signf(opponent.global_position.x * opponent.global_position.z))
		var spot: OpponentMemory.ServeSpot = OpponentMemory.serve_spot_at(landing.x)
		_serve_surprise = _surprise_of(from_side, spot)
		_strategy.memory.see_serve(from_side, spot)
		return
	var stroke: Stroke = opponent.queued_stroke
	if stroke.is_volley() or stroke.is_lob():
		return
	var ball_side: AiPointContext.BallSide = (
		AiPointContext.BallSide.FOREHAND
		if stroke.is_forehand()
		else AiPointContext.BallSide.BACKHAND
	)
	_strategy.memory.see_height(stroke.choice == Stroke.Choice.HIGH)
	if absf(landing.x) > MIDDLE_WIDTH:
		_strategy.memory.see_shot(
			ball_side, signf(landing.x) != signf(player.ball.global_position.x)
		)


func point_played(won: bool) -> void:
	_strategy.point_played(won)


## Knows what an earlier opponent has shown before (see OpponentStudy).
func recall(study: OpponentStudy) -> void:
	study.recall(_strategy.memory)


## Leans toward where the opponent likes to serve.
func get_return_lean(marker: Vector3) -> float:
	# The server stands diagonally across the net.
	var from_side: int = int(signf(marker.x * marker.z))
	var wide: float = _strategy.memory.serve_habit(from_side, OpponentMemory.ServeSpot.WIDE)
	var to_t: float = _strategy.memory.serve_habit(from_side, OpponentMemory.ServeSpot.T)
	return (wide - to_t) * SERVE_LEAN * signf(marker.x) * _adaptation()


## Seconds the AI takes to react to the shot coming in.
func _reaction_time() -> float:
	return (
		(NET_REACTION_TIME if _is_at_net() else REACTION_TIME)
		+ player.ball.reaction_delay
		+ GameplaySettings.get_ai_difficulty(player).reaction_delay
		+ _serve_surprise
		+ TIRED_REACTION_TIME * (1.0 - player.get_stamina_ratio())
	)


## Whether the AI is where it volleys.
func _is_at_net() -> bool:
	return absf(player.global_position.z) < GameConstants.NET_ZONE_DEPTH


## How much the AI likes the net, in [0, 1] (see NET_PLAY_RANGE)
func _net_affinity() -> float:
	return clampf(
		inverse_lerp(NET_PLAY_RANGE.x, NET_PLAY_RANGE.y, player.stats.tactical_net_play01()),
		0.0,
		1.0
	)


## Seconds a serve from `from_side` to `spot` is reacted to later, negative if it was expected.
func _surprise_of(from_side: int, spot: OpponentMemory.ServeSpot) -> float:
	var expected: float = _strategy.memory.serve_habit(from_side, spot)
	if expected > 0.0:
		return -EXPECTED_SERVE_TIME * expected * _adaptation()
	var other: float = 0.0
	for other_spot: OpponentMemory.ServeSpot in OpponentMemory.ServeSpot.values():
		other = maxf(other, _strategy.memory.serve_habit(from_side, other_spot))
	return SURPRISING_SERVE_TIME * other * _adaptation()


## How far (m, along x) to the side the AI recovers to after a shot to `target`: toward where the
## opponent likes to hit from there.
func _recovery_lean(target: Vector3) -> float:
	if absf(target.x) < MIDDLE_WIDTH:
		return 0.0
	var forehand: float = player.opponent.model.forehand_direction().x
	var ball_side: AiPointContext.BallSide = (
		AiPointContext.BallSide.FOREHAND
		if target.x * forehand > 0.0
		else AiPointContext.BallSide.BACKHAND
	)
	var cross: float = _strategy.memory.cross_habit(ball_side)
	return -signf(target.x) * cross * RALLY_LEAN * _adaptation()


func _adaptation() -> float:
	return GameplaySettings.get_ai_difficulty(player).adaptation


## Whether the ball flies toward the player fast enough to prepare a stroke.
func _is_ball_incoming() -> bool:
	var ball_velocity: Vector3 = player.ball.velocity
	if ball_velocity.length() <= INCOMING_MIN_SPEED:
		return false
	var to_player: Vector3 = player.global_position - player.ball.global_position
	# On the ground: a lob climbs steeply.
	to_player.y = 0.0
	ball_velocity.y = 0.0
	return to_player.angle_to(ball_velocity) < INCOMING_ANGLE


## Computes the stroke for the incoming ball and moves to meet it.
func _lock_in() -> void:
	_current_phase = Phase.ANTICIPATION
	var trajectory: Array[TrajectoryStep] = player.ball.predict_trajectory()
	var step: TrajectoryStep = _volley_step(trajectory)
	var window: ContactWindow = null
	if not step:
		window = contact_window(trajectory)
		if window:
			step = groundstroke_contact_step(trajectory, window, _choose_earliness(window))
	# The ball does not reach this side (e.g. it ends up in the net).
	if not step:
		return

	_pending_stroke = _strategy.compute_stroke(step)
	_committed = false
	_recovering = false
	if window:
		_pending_stroke.earliness = window.earliness_of(step)
	player.label_3d.modulate = _intent_color(_pending_stroke.stroke_intent)
	_log_stroke("Stroke at t=%.3f" % step.time, _pending_stroke)
	move_to_contact(step, _pending_stroke)
	_pace_approach(step)
	_current_phase = Phase.WAITING_FOR_HIT


## Runs to the ball only as fast as it takes to be set in time: rather than sprinting there and
## waiting, the player arrives with the ball.
func _pace_approach(step: TrajectoryStep) -> void:
	var target: Vector3 = position_for_contact(step, _pending_stroke)
	_approach_speed = 1.0
	for speed_factor in APPROACH_SPEED_FACTORS:
		if player.time_to_reach(target, speed_factor) <= step.time - APPROACH_SET_TIME:
			_approach_speed = speed_factor
			return


## Aims the pending stroke once, COMMIT_TIME before contact, from where the opponent stands then.
func _commit() -> void:
	if _committed or not _pending_stroke or player.get_seconds_to_contact() > COMMIT_TIME:
		return
	_committed = true
	_strategy.reaim(_pending_stroke)
	_log_stroke("Committed", _pending_stroke)


## How early the AI takes the ball in `window`: by its play style, and early for a short
## ball or a high one it waited for.
func _choose_earliness(window: ContactWindow) -> float:
	var earliness: float = lerpf(EARLINESS.x, EARLINESS.y, player.player_data.play_style.aggression)
	earliness += randf_range(-EARLINESS_VARIATION, EARLINESS_VARIATION)
	var short_ball: float = clampf(
		inverse_lerp(SHORT_BALL_DEPTH.x, SHORT_BALL_DEPTH.y, window.early_depth), 0.0, 1.0
	)
	short_ball = maxf(short_ball, _strategy.memory.expected_high_ball())
	earliness = lerpf(earliness, SHORT_BALL_EARLINESS, short_ball)
	return clampf(earliness, 0.0, 1.0)


## Where the AI volleys the ball: at the net, or when the ball comes into the net zone out of
## the air, it steps in and takes it before the bounce if it gets there in time and the ball is
## not too high. A ball dropping from high up is smashed. Null if the ball is let bounce.
func _volley_step(trajectory: Array[TrajectoryStep]) -> TrajectoryStep:
	var step: TrajectoryStep = _closest_playable_step(trajectory)
	var overhead: TrajectoryStep = _smash_step(trajectory, 1.0)
	if overhead:
		return overhead
	var volley_chance: bool = step != null and step.is_volley_contact() and step.is_in_net_zone()
	if not (_plays_at_net or volley_chance):
		return null
	return _volley_intercept_step(trajectory, 1.0)


## After hitting, maybe follows a good offensive shot to the net, then covers the angles of the
## reply. An approach starts right away; otherwise the AI recovers after the follow-through. After
## a serve that misses it stays where it is, to serve again. A net player that had to play a
## groundstroke gives the net up.
func _on_player_ball_hit() -> void:
	var hit_stroke: Stroke = player.queued_stroke
	var landing: TrajectoryStep = _predicted_landing()
	if hit_stroke.stroke_type != Stroke.StrokeType.SERVE:
		player.mental_state.on_stroke(player.last_positioning_quality)
	if not hit_stroke.is_volley():
		_plays_at_net = false
	var approaches: bool = not _plays_at_net and randf() < _approach_chance(hit_stroke, landing)
	if approaches:
		_plays_at_net = true
		DebugLogger.log(self, "Following the shot to the net")
	var depth: float = (
		GameConstants.NET_POSITION_DEPTH if _plays_at_net else _recovery_depth(hit_stroke, landing)
	)
	var recovery: Vector3 = _calculate_angle_bisector_position(hit_stroke.stroke_target, depth)
	recovery.x += _recovery_lean(hit_stroke.stroke_target)
	_recovering = not approaches
	if approaches:
		player.request_move_to(recovery)
	elif hit_stroke.stroke_type != Stroke.StrokeType.SERVE or _is_serve_in(landing):
		player.move_to_defensive_position(recovery)
	_strategy.stroke_hit(hit_stroke.stroke_target)
	_reset_to_anticipation()


## Chance that the AI follows the ball just hit to the net.
func _approach_chance(hit_stroke: Stroke, landing: TrajectoryStep) -> float:
	if hit_stroke.stroke_type == Stroke.StrokeType.SERVE:
		if not _is_serve_in(landing) or player.session.is_second_serve():
			return 0.0
		return maxf(
			lerpf(SERVE_AND_VOLLEY_CHANCE.x, SERVE_AND_VOLLEY_CHANCE.y, _net_affinity()),
			PATTERN_SERVE_AND_VOLLEY_CHANCE * _habit(GamePattern.Kind.SERVE_AND_VOLLEY)
		)
	var chance: float = 0.0
	if _is_approach_shot(hit_stroke, landing):
		chance = lerpf(NET_APPROACH_CHANCE.x, NET_APPROACH_CHANCE.y, _net_affinity())
		chance = maxf(chance, PATTERN_APPROACH_CHANCE * _habit(GamePattern.Kind.RUSH_THE_NET))
	var depth: float = absf(player.global_position.z)
	return maxf(chance, 1.0 - smoothstep(NET_FOLLOW_DEPTH.x, NET_FOLLOW_DEPTH.y, depth))


## How strongly the AI follows the pattern `kind` (see ScoutingReport)
func _habit(kind: GamePattern.Kind) -> float:
	return ScoutingReport.of(player.player_data).strength(kind)


## Whether the ball just hit is a good offensive shot to follow to the net: an attack from
## well inside the baseline, met in position, landing deep or wide and either fast or with the
## opponent far from where it lands, and the AI gets in to volley before the opponent replies.
func _is_approach_shot(hit_stroke: Stroke, landing: TrajectoryStep) -> bool:
	var inside_court: bool = (
		absf(player.global_position.z)
		<= GameConstants.COURT_LENGTH_HALF - NET_APPROACH_INSIDE_BASELINE
	)
	if not inside_court or hit_stroke.stroke_intent != AiPointContext.ShotIntent.ATTACK:
		return false
	if player.last_positioning_quality < APPROACH_MIN_POSITIONING:
		return false

	if not landing:
		return false
	var deep: bool = absf(landing.point.z) >= GameConstants.COURT_LENGTH_HALF * APPROACH_DEEP
	var wide: bool = absf(landing.point.x) >= GameConstants.COURT_WIDTH_HALF * APPROACH_WIDE
	var fast: bool = player.ball.velocity.length() >= APPROACH_MIN_SPEED
	var to_landing: Vector3 = landing.point - player.opponent.global_position
	to_landing.y = 0.0
	var stretches: bool = to_landing.length() >= APPROACH_STRETCH_DISTANCE
	if not ((deep or wide) and (fast or stretches)):
		return false
	var split_step: Vector3 = _calculate_angle_bisector_position(
		hit_stroke.stroke_target, SPLIT_STEP_DEPTH
	)
	var reply_time: float = maxf(
		landing.time + REPLY_DELAY, player.opponent.time_to_reach(landing.point)
	)
	return player.time_to_reach(split_step) <= reply_time


## Where the ball just hit lands in the opponent's court; null if it does not get there.
func _predicted_landing() -> TrajectoryStep:
	for step in player.ball.predict_trajectory():
		if step.bounces > 0:
			return step if signf(step.point.z) != signf(player.global_position.z) else null
	return null


## Whether a serve landing at `landing` is in the service box diagonally across.
func _is_serve_in(landing: TrajectoryStep) -> bool:
	if landing == null:
		return false
	var across: float = -landing.point.x * signf(player.global_position.x)
	return (
		absf(landing.point.z) <= GameConstants.SERVICE_LINE + Ball.RADIUS
		and across >= -Ball.RADIUS
		and across <= GameConstants.COURT_WIDTH_HALF + Ball.RADIUS
	)


## Baseline depth (m from the net) the AI's play style recovers to.
func _baseline_recovery_depth() -> float:
	var court_position: float = player.player_data.play_style.court_position
	var shift: float = (
		court_position * (COURT_POSITION_BACK if court_position > 0.0 else COURT_POSITION_IN)
	)
	return GameConstants.COURT_LENGTH_HALF + RECOVERY_BEHIND_BASELINE + shift


## Depth (m from the net) the AI recovers to after `hit_stroke`: deeper after a weak shot the
## opponent can attack, closer in after a good attack.
func _recovery_depth(hit_stroke: Stroke, landing: TrajectoryStep) -> float:
	if hit_stroke.is_drop():
		return DROP_SHOT_RECOVERY_DEPTH
	var depth: float = _baseline_recovery_depth()
	var weak: bool = (
		player.last_positioning_quality < WEAK_SHOT_POSITIONING
		or hit_stroke.stroke_intent == AiPointContext.ShotIntent.SAFE
		or not landing
		or absf(landing.point.z) < SHORT_SHOT_DEPTH
	)
	if weak:
		return depth + WEAK_SHOT_STEP_BACK
	if (
		hit_stroke.stroke_intent == AiPointContext.ShotIntent.ATTACK
		and player.last_positioning_quality >= APPROACH_MIN_POSITIONING
	):
		return depth - ATTACK_STEP_IN
	return depth


func _intent_color(intent: int) -> Color:
	match intent:
		AiPointContext.ShotIntent.ATTACK:
			return Color.RED
		AiPointContext.ShotIntent.SAFE:
			return Color.GREEN
	return Color.YELLOW


func _log_stroke(label: String, stroke: Stroke) -> void:
	(
		DebugLogger
		. log(
			self,
			(
				"%s: %s power=%.1f spin=%s target=%s (intended %s)"
				% [
					label,
					Stroke.StrokeType.keys()[stroke.stroke_type],
					stroke.stroke_power,
					stroke.stroke_spin,
					stroke.stroke_target,
					stroke.intended_stroke_target,
				]
			)
		)
	)
