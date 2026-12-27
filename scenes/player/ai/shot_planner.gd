## Chooses the intent and target lane of an AI shot from the situation and the play style. The
## AI watches the opponent: it plays into the open court the farther the opponent is out of
## position, and it uses a short ball: it attacks it, and with the opponent in position it plays
## a short angle cross court to pull the opponent out wide for the next shot. It lobs an opponent at
## the net, and when it is stretched itself. It plays more to the opponent's weaker side, repeats
## the shots that have won points (see OpponentMemory), follows a shot out wide with one into the
## court it opened, and risks less or more by the score (see PlayerMentalState.boldness).
class_name ShotPlanner
extends RefCounted

## Chance that a fully deep incoming ball is played safe; a deep ball is not attacked.
const DEEP_BALL_SAFE_CHANCE: float = 0.5
## A player needing more than this share of the time until contact to get to the ball (from a
## standstill, see AiPointContext.stretch) is stretched and plays safe: about one ball in seven.
const STRETCHED: float = 1.2
## Incoming pace (m/s off the opponent's racket) of a ball the player can only defend: around the
## fastest tenth of Hawk-Eye tracked rally balls (the median is ~35 m/s).
const DEFENSIVE_PACE: float = 42.0
## Attack chance on a full chance (a short ball), and how much an opponent fully out of position
## adds to it.
const OPPORTUNITY_ATTACK_CHANCE: float = 0.9
const OUT_OF_POSITION_ATTACK_CHANCE: float = 0.3
## Weight added to the lane into the open court for an opponent fully out of position; the other
## lanes weigh about 1 in total.
const OPEN_COURT_WEIGHT: float = 4.0
## Chance of a short angle on an attacked short ball with the opponent in position, from the
## least to the most aggressive play style. From AiPointContext.opportunity ANGLE_MIN_OPPORTUNITY
## on the ball is short enough to angle.
const ANGLE_CHANCE: Vector2 = Vector2(0.45, 0.8)
const ANGLE_MIN_OPPORTUNITY: float = 0.5
## Chance of a lob over an opponent at the net with a ball the player is in position for, and with
## one it is stretched for
const LOB_CHANCE: Vector2 = Vector2(0.2, 0.55)
## Chance of a high lob to win time for a stretched player with the opponent at the baseline
const DEFENSIVE_LOB_CHANCE: float = 0.18
## Attack chance added with full boldness (taken away with none)
const BOLD_ATTACK_CHANCE: float = 0.18
const BOLD_LINE_WEIGHT: float = 0.2
## Attack chance added for a shot into the court the last one opened, and the weight of its lane
const PLANNED_ATTACK_CHANCE: float = 0.15
const PLANNED_WEIGHT: float = 1.2
## Weight added to the lane to the opponent's weaker side, if it is a lot weaker
const WEAK_SIDE_WEIGHT: float = 0.45
## Chances of a serve down the T, at the body and wide, first and second serve (see ShotExecutor),
## and the weight a much weaker side adds
const FIRST_SERVE_CHANCES: Vector3 = Vector3(0.45, 0.09, 0.46)
const SECOND_SERVE_CHANCES: Vector3 = Vector3(0.36, 0.35, 0.29)
const WEAK_SIDE_SERVE_WEIGHT: float = 0.3


## Sets `context.intent`, then aims (see aim).
static func plan(context: AiPointContext) -> void:
	context.intent = _choose_intent(context)
	if context.is_serve:
		context.serve_spot = _choose_serve_spot(context)
		return
	context.is_lob = _plays_lob(context)
	aim(context)


## Sets `context.target_lane` and `context.is_angle` for the intent of `context`.
static func aim(context: AiPointContext) -> void:
	if context.is_serve:
		return
	context.target_lane = _choose_lane(context)
	context.is_angle = _plays_angle(context)
	if context.is_angle:
		context.target_lane = AiPointContext.TargetLane.CROSS


static func _choose_intent(context: AiPointContext) -> AiPointContext.ShotIntent:
	if context.is_serve:
		return AiPointContext.ShotIntent.SERVE

	if context.is_smash():
		return AiPointContext.ShotIntent.ATTACK

	if _is_defensive_ball(context) or randf() < context.depth_pressure * DEEP_BALL_SAFE_CHANCE:
		return AiPointContext.ShotIntent.SAFE

	var attack_probability: float = lerpf(0.15, 0.45, context.play_style.aggression)
	attack_probability = lerpf(attack_probability, OPPORTUNITY_ATTACK_CHANCE, context.opportunity)
	attack_probability += OUT_OF_POSITION_ATTACK_CHANCE * context.opponent_out_of_position
	attack_probability += BOLD_ATTACK_CHANCE * context.boldness
	if context.planned_side != 0.0:
		attack_probability += PLANNED_ATTACK_CHANCE * context.difficulty.adaptation
	attack_probability *= context.difficulty.attack_factor * CourtSurface.current.attack_factor
	attack_probability *= 1.0 - context.depth_pressure
	attack_probability *= context.attackable

	return (
		AiPointContext.ShotIntent.ATTACK
		if randf() < attack_probability
		else AiPointContext.ShotIntent.NEUTRAL
	)


static func _choose_lane(context: AiPointContext) -> AiPointContext.TargetLane:
	var aggression: float = context.play_style.aggression
	var weights: Dictionary[AiPointContext.TargetLane, float] = {
		AiPointContext.TargetLane.CROSS: lerpf(0.7, 0.4, aggression),
		AiPointContext.TargetLane.CENTER: lerpf(0.2, 0.1, aggression),
		AiPointContext.TargetLane.DOWN_THE_LINE: lerpf(0.1, 0.5, aggression),
	}

	if context.intent == AiPointContext.ShotIntent.SAFE:
		weights[AiPointContext.TargetLane.CROSS] += 0.12
		weights[AiPointContext.TargetLane.CENTER] += 0.05
		weights[AiPointContext.TargetLane.DOWN_THE_LINE] -= 0.17
	elif context.intent == AiPointContext.ShotIntent.ATTACK:
		weights[AiPointContext.TargetLane.CROSS] -= 0.12
		weights[AiPointContext.TargetLane.CENTER] -= 0.06
		weights[AiPointContext.TargetLane.DOWN_THE_LINE] += 0.18

	weights[AiPointContext.TargetLane.DOWN_THE_LINE] += BOLD_LINE_WEIGHT * context.boldness

	match context.play_style.preferred_pattern:
		AiPlayStyle.PreferredPattern.CROSS_CROSS:
			weights[AiPointContext.TargetLane.CROSS] += 0.15
			weights[AiPointContext.TargetLane.CENTER] -= 0.05
			weights[AiPointContext.TargetLane.DOWN_THE_LINE] -= 0.1
		AiPlayStyle.PreferredPattern.FOREHAND_INSIDE_OUT:
			if context.ball_side == AiPointContext.BallSide.FOREHAND:
				weights[AiPointContext.TargetLane.DOWN_THE_LINE] += 0.15
				weights[AiPointContext.TargetLane.CROSS] -= 0.1
			else:
				weights[AiPointContext.TargetLane.CROSS] += 0.08

	# The open court: the lane away from the opponent.
	for lane in weights:
		weights[lane] = maxf(weights[lane], 0.01)
		if context.open_side != 0.0 and context.lane_side(lane) == context.open_side:
			weights[lane] += OPEN_COURT_WEIGHT * context.opponent_out_of_position
		_weigh_by_memory(context, lane, weights)

	var total: float = 0.0
	for lane in weights:
		total += weights[lane]
	var roll: float = randf() * total
	for lane in weights:
		roll -= weights[lane]
		if roll < 0.0:
			return lane
	return AiPointContext.TargetLane.DOWN_THE_LINE


## Changes the weight of `lane` by what the player knows about its opponent and has planned.
static func _weigh_by_memory(
	context: AiPointContext,
	lane: AiPointContext.TargetLane,
	weights: Dictionary[AiPointContext.TargetLane, float]
) -> void:
	var adaptation: float = context.difficulty.adaptation
	var side: float = context.lane_side(lane)
	if side != 0.0:
		var weakness: float = context.memory.weakness(
			context.player.opponent, context.opponent_side(side)
		)
		weights[lane] += WEAK_SIDE_WEIGHT * maxf(weakness, 0.0) * adaptation
		if side == context.planned_side:
			weights[lane] += PLANNED_WEIGHT * adaptation
	weights[lane] *= lerpf(
		1.0, context.memory.pattern_factor(context.lane_pattern(lane)), adaptation
	)


static func _choose_serve_spot(context: AiPointContext) -> OpponentMemory.ServeSpot:
	var adaptation: float = context.difficulty.adaptation
	var chances: Vector3 = SECOND_SERVE_CHANCES if context.is_second_serve else FIRST_SERVE_CHANCES
	# The T and the wide serve go to different sides of the receiver.
	var wide_side: float = -signf(context.player_position.x)
	var wide_weakness: float = context.memory.weakness(
		context.player.opponent, context.opponent_side(wide_side)
	)
	chances[OpponentMemory.ServeSpot.WIDE] += (
		WEAK_SIDE_SERVE_WEIGHT * maxf(wide_weakness, 0.0) * adaptation
	)
	chances[OpponentMemory.ServeSpot.T] += (
		WEAK_SIDE_SERVE_WEIGHT * maxf(-wide_weakness, 0.0) * adaptation
	)
	var total: float = 0.0
	for spot: OpponentMemory.ServeSpot in OpponentMemory.ServeSpot.values():
		chances[spot] *= lerpf(
			1.0, context.memory.pattern_factor(context.serve_pattern(spot)), adaptation
		)
		total += chances[spot]
	var roll: float = randf() * total
	for spot: OpponentMemory.ServeSpot in OpponentMemory.ServeSpot.values():
		roll -= chances[spot]
		if roll < 0.0:
			return spot
	return OpponentMemory.ServeSpot.WIDE


## Whether the ball is lobbed: over an opponent at the net, or high and deep to win time.
static func _plays_lob(context: AiPointContext) -> bool:
	if context.is_volley():
		return false
	var stretched: float = clampf(inverse_lerp(0.8, 1.3, context.stretch), 0.0, 1.0)
	var chance: float = (
		lerpf(LOB_CHANCE.x, LOB_CHANCE.y, stretched)
		* context.opponent_at_net
		* (1.0 - context.opportunity * 0.6)
	)
	if context.stretch > STRETCHED:
		chance = maxf(chance, DEFENSIVE_LOB_CHANCE)
	return randf() < chance


## Whether an attacked short ball is played as a short angle: with the opponent in position, it
## is pulled out wide so the next ball can go into the open court.
static func _plays_angle(context: AiPointContext) -> bool:
	if context.is_lob:
		return false
	if context.intent != AiPointContext.ShotIntent.ATTACK or context.is_volley():
		return false
	if context.opportunity < ANGLE_MIN_OPPORTUNITY or context.opponent_out_of_position > 0.5:
		return false
	return randf() < lerpf(ANGLE_CHANCE.x, ANGLE_CHANCE.y, context.play_style.aggression)


static func _is_defensive_ball(context: AiPointContext) -> bool:
	return (
		context.stretch > STRETCHED
		or context.incoming_ball_speed > DEFENSIVE_PACE
		or context.player_stamina_ratio < 0.32
	)
