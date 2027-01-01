## What a rally shot gets from how the racket meets the ball: the positioning, a deep or fast
## incoming ball, how early it is taken and the contact height of a volley change its pace, spin and
## accuracy.
class_name ContactQuality
extends RefCounted

## Ball within this distance (m) of the swing's contact point at contact: perfect positioning.
const PERFECT_CONTACT_DISTANCE: float = 0.15
## Ball this far (m) off it or farther: the worst positioning, a ball just reached with a lunge
const WORST_CONTACT_DISTANCE: float = 0.63
## At the worst control: extra landing error (m) and share of the target's width (from the middle)
const POOR_POSITION_ERROR_RADIUS: float = 1.2
const POOR_POSITION_LATERAL_FACTOR: float = 0.75
## Share of the target depth (distance from the net) reached at the worst control: a weak shot
## lands shorter instead of being looped up high.
const POOR_POSITION_DEPTH_FACTOR: float = 0.55
## Flight time of a shot at the worst control as a share of the clean shot's, drawn per shot. The
## shorter ball keeps about the clean flight time, so it is slower without looping up: some come
## a little flatter, some a little higher.
const POOR_POSITION_FLIGHT_TIME: Vector2 = Vector2(0.95, 1.2)
## Share of the spin kept at the worst control: a mishit comes off the racket flat, so it does
## not loop up.
const POOR_POSITION_SPIN_FACTOR: float = 0.35
## Depth pressure: a deep ball pushes the player back and rushes the shot. It rises from none
## for a ball bouncing DEEP_BALL_START (m from the net) to full at the baseline, and for a
## serve over the last DEEP_SERVE_RANGE (m) before the service line.
const DEEP_BALL_START: float = 8.0
const DEEP_SERVE_RANGE: float = 2.5
## Share of the shot control a fully deep ball takes away, for the weakest and for the best
## shot control. A deep ball cannot be attacked at all.
const DEEP_BALL_CONTROL_LOSS: Vector2 = Vector2(0.6, 0.35)
## Share of the incoming ball's speed a volley sends back: a punch volley redirects the pace,
## a drop volley absorbs it.
const VOLLEY_PACE_TRANSFER: float = 0.55
const DROP_VOLLEY_PACE_TRANSFER: float = 0.1
## Volley contact heights (m): a ball at LOW_VOLLEY_HEIGHT or lower has to be lifted over the
## net, so it is played slower (LOW_VOLLEY_PACE_FACTOR) and with more backspin; above the net
## cord it can be hit down with the put-away pace, fully from HIGH_VOLLEY_HEIGHT on, and flatter.
const LOW_VOLLEY_HEIGHT: float = 0.4
const HIGH_VOLLEY_HEIGHT: float = 1.7
const LOW_VOLLEY_PACE_FACTOR: float = 0.75
const LOW_VOLLEY_SPIN_FACTOR: float = 2.0
const HIGH_VOLLEY_SPIN_FACTOR: float = 0.3
## Contact earliness (see ContactWindow): a groundstroke taken early on the rise sends back up to
## EARLY_PACE_TRANSFER of the incoming ball's speed (as far as it is met cleanly), but risks up
## to EARLY_CONTROL_RISK of the control (for the worst timing; the best timing halves it). One
## taken late, low and deep, keeps LATE_ATTACK_SHARE of the attack pace.
const EARLY_PACE_TRANSFER: float = 0.15
const EARLY_CONTROL_RISK: float = 0.3
const LATE_ATTACK_SHARE: float = 0.5
## A fast ball is hard to control: from FAST_BALL_SPEED.x (m/s at contact; a rally ball arrives at
## ~10-14 m/s) it takes away control, at FAST_BALL_SPEED.y (a hard first serve) up to
## FAST_BALL_CONTROL_LOSS of it, for the least and for the most precise player (for a return, by
## its return skill). A big serve gets a weak return back: short, slower and scattered.
const FAST_BALL_SPEED: Vector2 = Vector2(13.0, 20.0)
const FAST_BALL_CONTROL_LOSS: Vector2 = Vector2(0.7, 0.35)
## Share of the control a deep, fast or early taken ball takes away that a lob gets back
const LOB_RELIEF: float = 0.6
## Above 1 the control of a smash falls faster than its positioning
const SMASH_CONTROL_EXPONENT: float = 1.5
## Share of its pace a smash from deep in the court keeps
const DEEP_SMASH_PACE: float = 0.9


## Applies how well `player` meets the ball with the rally stroke `stroke`: `positioning_quality`
## (see positioning) sets the control, lowered by a deep, a fast and an early taken ball; the attack
## pace takes `readiness` in [0, 1], or for a volley a ball above the net cord.
static func apply(
	stroke: Stroke, player: Player, positioning_quality: float, readiness: float
) -> void:
	var ball: Ball = player.ball
	if stroke.is_volley() or stroke.is_read:
		# A smash forgives nothing: out of position it loses its pace and its direction. For a
		# groundstroke the ball has had its say (see BallLimits): one that asks for too much keeps the
		# pace it was hit with and misses instead.
		var exponent: float = SMASH_CONTROL_EXPONENT if stroke.is_smash() else 1.0
		var share: float = _take_pace(stroke, ball.global_position, ball.velocity.length())
		_apply_control(stroke, ball, pow(positioning_quality, exponent), share)
		return

	var stamina: float = player.get_stamina_ratio()
	var pressure: float = depth_pressure(ball.last_bounce_position.z, player.is_returning_serve())
	var control_loss: float = lerpf(
		DEEP_BALL_CONTROL_LOSS.x, DEEP_BALL_CONTROL_LOSS.y, player.stats.shot_control01(stamina)
	)
	var early: float = ContactWindow.early_share(stroke.earliness)
	var control: float = positioning_quality
	control *= 1.0 - pressure * control_loss
	control *= 1.0 - _fast_ball_control_loss(player)
	control *= 1.0 - EARLY_CONTROL_RISK * early * lerpf(1.0, 0.5, player.stats.timing01(stamina))
	if stroke.is_lob():
		# Lobbing is the way out of a hard ball: there is time and height to lift it.
		control = lerpf(control, positioning_quality, LOB_RELIEF)
	var attack_share: float = readiness * (1.0 - pressure)
	attack_share *= lerpf(1.0, LATE_ATTACK_SHARE, ContactWindow.late_share(stroke.earliness))
	stroke.stroke_power += ball.velocity.length() * EARLY_PACE_TRANSFER * early * control
	_apply_control(stroke, ball, control, attack_share)


## Gives `stroke` of a human player the pace and spin it has when the racket meets a ball of
## `ball_speed` (m/s) cleanly at `contact`.
static func apply_clean(stroke: Stroke, contact: Vector3, ball_speed: float) -> void:
	var share: float = _take_pace(stroke, contact, ball_speed)
	stroke.stroke_power += stroke.attack_power * share


## Positioning quality in [0, 1] for a ball passing `contact_distance` meters off the swing's
## contact point: 1 within PERFECT_CONTACT_DISTANCE, 0 from WORST_CONTACT_DISTANCE on.
static func positioning(contact_distance: float) -> float:
	var off_by: float = contact_distance - PERFECT_CONTACT_DISTANCE
	var tolerance: float = WORST_CONTACT_DISTANCE - PERFECT_CONTACT_DISTANCE
	return 1.0 - clampf(off_by / tolerance, 0.0, 1.0)


## Pressure in [0, 1] of a ball that bounced `bounce_z` (m) from the net: none for a ball
## landing short, full for one landing on the baseline (for a serve: on the service line).
static func depth_pressure(bounce_z: float, is_return: bool) -> float:
	var start: float = (
		GameConstants.SERVICE_LINE - DEEP_SERVE_RANGE if is_return else DEEP_BALL_START
	)
	var end: float = GameConstants.SERVICE_LINE if is_return else GameConstants.COURT_LENGTH_HALF
	return clampf(inverse_lerp(start, end, absf(bounce_z)), 0.0, 1.0)


## How deep in the court, in [0, 1], a ball smashed `depth` (m) from the net is met.
static func deep_smash_share(depth: float) -> float:
	return clampf(
		inverse_lerp(GameConstants.SMASH_DEEP.x, GameConstants.SMASH_DEEP.y, absf(depth)), 0.0, 1.0
	)


## Share in [0, 1] of a volley's put-away pace: only a ball above the net cord can be hit down.
static func volley_put_away_share(contact_height: float) -> float:
	return clampf(
		inverse_lerp(Ball.NET_CENTER_HEIGHT, HIGH_VOLLEY_HEIGHT, contact_height), 0.0, 1.0
	)


## Share of the control the incoming ball's pace takes away (see FAST_BALL_SPEED).
static func _fast_ball_control_loss(player: Player) -> float:
	var pace: float = clampf(
		inverse_lerp(FAST_BALL_SPEED.x, FAST_BALL_SPEED.y, player.ball.velocity.length()), 0.0, 1.0
	)
	var precision: float = player.stats.rally_precision01(
		player.get_stamina_ratio(), player.is_returning_serve(), false
	)
	return pace * lerpf(FAST_BALL_CONTROL_LOSS.x, FAST_BALL_CONTROL_LOSS.y, precision)


## Changes the pace of a volley or a smash by where it is met and how fast the ball comes. Returns
## the share of the attack pace that place allows.
static func _take_pace(stroke: Stroke, contact: Vector3, ball_speed: float) -> float:
	if stroke.is_smash():
		var deep: float = deep_smash_share(contact.z)
		stroke.stroke_power *= lerpf(1.0, DEEP_SMASH_PACE, deep)
		return 1.0 - deep
	if stroke.is_volley():
		_apply_volley_contact(stroke, contact.y, ball_speed)
		return volley_put_away_share(contact.y)
	return 1.0


## A volley is a short punch without a backswing: its pace is mostly the incoming ball's pace
## sent back. A ball below the net cord has to be lifted, so it is played slower and with more
## backspin; a high ball is hit flatter.
static func _apply_volley_contact(stroke: Stroke, contact_height: float, ball_speed: float) -> void:
	var transfer: float = DROP_VOLLEY_PACE_TRANSFER if stroke.is_drop() else VOLLEY_PACE_TRANSFER
	stroke.stroke_power += ball_speed * transfer
	var lift: float = clampf(
		inverse_lerp(LOW_VOLLEY_HEIGHT, Ball.NET_CENTER_HEIGHT, contact_height), 0.0, 1.0
	)
	stroke.stroke_power *= lerpf(LOW_VOLLEY_PACE_FACTOR, 1.0, lift)
	var height01: float = clampf(
		inverse_lerp(LOW_VOLLEY_HEIGHT, HIGH_VOLLEY_HEIGHT, contact_height), 0.0, 1.0
	)
	stroke.stroke_spin.y *= lerpf(LOW_VOLLEY_SPIN_FACTOR, HIGH_VOLLEY_SPIN_FACTOR, height01)


## Applies how well the ball was met (`control`: the positioning, lowered by a deep incoming
## ball): the stroke's attack pace only comes through in full with full control and its full
## share (readiness, or the contact height of a volley); with poor control it is also shortened,
## narrowed, flattened, a little scattered and weakened to about the clean shot's flight time
## over its shorter distance (see POOR_POSITION_FLIGHT_TIME).
static func _apply_control(stroke: Stroke, ball: Ball, control: float, attack_share: float) -> void:
	stroke.stroke_power += stroke.attack_power * control * attack_share
	var flight_time: float = (
		_forward_distance(ball, stroke.stroke_target)
		/ stroke.stroke_power
		* lerpf(randf_range(POOR_POSITION_FLIGHT_TIME.x, POOR_POSITION_FLIGHT_TIME.y), 1.0, control)
	)
	stroke.stroke_target.z *= lerpf(POOR_POSITION_DEPTH_FACTOR, 1.0, control)
	stroke.stroke_target.x *= lerpf(POOR_POSITION_LATERAL_FACTOR, 1.0, control)
	stroke.stroke_spin.y *= lerpf(POOR_POSITION_SPIN_FACTOR, 1.0, control)
	var error_radius: float = POOR_POSITION_ERROR_RADIUS * (1.0 - control)
	var error: Vector2 = Vector2.from_angle(randf() * TAU) * sqrt(randf()) * error_radius
	stroke.stroke_target += Vector3(error.x, 0.0, error.y)
	stroke.stroke_power = minf(
		stroke.stroke_power, _forward_distance(ball, stroke.stroke_target) / flight_time
	)


## Distance (m) along the court's length from the ball to `target`.
static func _forward_distance(ball: Ball, target: Vector3) -> float:
	return absf(target.z - ball.global_position.z)
