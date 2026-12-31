## The shot of a human player who plays by reading the ball (see GameplaySettings.reads_ball): the
## player watches the incoming ball, chooses what to do with it and where to, and the ball decides
## how much of that works (see BallLimits). There is nothing to time and nothing to watch but the
## ball:
## - Choice: a stroke button alone plays a solid rally ball, with the attack modifier it goes for
##   the point, with the high modifier it goes high and heavy over the net. The modifiers can also
##   be pressed after the button.
## - Preparation: the earlier the choice is made the better. It can be changed until the racket
##   swings, by another stroke button or modifier, but then it counts from there.
## - Stance: while the ball comes in, the direction says how to take it: forward steps in and takes
##   it on the rise, back gives ground, none waits at the usual place. The way there is automatic.
class_name ReadShot
extends RefCounted

const LIMITS: BallLimits = preload("res://scenes/player/controllers/ball_limits.tres")
## Seconds before contact at which a choice comes too late, and from which on it is fully prepared
const DECISION_TIME: Vector2 = Vector2(0.2, 0.6)
## A stroke button pressed this long (s) before the opponent hits still counts.
const EARLY_PRESS_TIME: float = 0.25
## Seconds it takes the player to start for the ball on its own: whoever reads the shot and
## pushes the direction is faster.
const REACTION_TIME: float = 0.2
## Share of a full direction that steps in, gives ground or runs sideways
const PUSH: float = 0.5
## Ball height (m) at which a player stepping in takes a rising ball, and farthest (m) it gives
## ground
const STEP_IN_HEIGHT: float = 1.0
const GIVE_GROUND: float = 3.0
## By choice: the share of the attack pace, of the rally speed and of the spin, the least height
## (m) over the net cord, the distance (m) kept from the lines and the depth of a neutral aim (see
## ShotAim)
const PACE: Dictionary[Stroke.Choice, float] = {
	Stroke.Choice.HIGH: 0.0, Stroke.Choice.RALLY: 0.2, Stroke.Choice.ATTACK: 0.45
}
const SPEED: Dictionary[Stroke.Choice, float] = {
	Stroke.Choice.HIGH: 0.83, Stroke.Choice.RALLY: 0.86, Stroke.Choice.ATTACK: 0.96
}
const SPIN: Dictionary[Stroke.Choice, float] = {
	Stroke.Choice.HIGH: 1.1, Stroke.Choice.RALLY: 0.95, Stroke.Choice.ATTACK: 0.9
}
const NET_CLEARANCE: Dictionary[Stroke.Choice, float] = {
	Stroke.Choice.HIGH: 1.3, Stroke.Choice.RALLY: 0.4, Stroke.Choice.ATTACK: 0.15
}
const LINE_MARGIN: Dictionary[Stroke.Choice, float] = {
	Stroke.Choice.HIGH: 1.1, Stroke.Choice.RALLY: 0.9, Stroke.Choice.ATTACK: 0.6
}
## Kept from the baseline on top of it (m): tracked ATP groundstrokes land ~3.7 to 4.1 m inside it
const DEPTH_MARGIN: float = 0.6
const NEUTRAL_DEPTH: Dictionary[Stroke.Choice, float] = {
	Stroke.Choice.HIGH: 0.0, Stroke.Choice.RALLY: -0.2, Stroke.Choice.ATTACK: -0.1
}
## The same for a serve: its share of the full speed, the radius (m) it lands within and its chance
## to end in the net. As on the tour about two of three first serves go in; one played high almost
## always does.
const SERVE_SPEED: Dictionary[Stroke.Choice, float] = {
	Stroke.Choice.HIGH: 0.9, Stroke.Choice.RALLY: 0.99, Stroke.Choice.ATTACK: 1.07
}
const SERVE_RADIUS: Dictionary[Stroke.Choice, float] = {
	Stroke.Choice.HIGH: 0.85, Stroke.Choice.RALLY: 2.05, Stroke.Choice.ATTACK: 2.5
}
const SERVE_NET_CHANCE: Dictionary[Stroke.Choice, float] = {
	Stroke.Choice.HIGH: 0.03, Stroke.Choice.RALLY: 0.22, Stroke.Choice.ATTACK: 0.35
}
## How far (m) below the cord a serve hits the net at most, and what the least (x) and the most
## precise server (y) make of its radius and its chance to end in the net
const SERVE_NET_MISS: float = 0.3
const SERVE_PRECISION: Vector2 = Vector2(1.45, 0.75)
## Share of its radius a serve lands short by at most
const SERVE_SHORT_SHARE: float = 0.4
## A serve landing this close (m) to where it was aimed is perfect.
const PERFECT_SERVE: float = 0.35
## What spreads a shot beyond its limit, by the ball
const CAUSES: Dictionary[BallLimits.Kind, ShotRisk.Cause] = {
	BallLimits.Kind.NEUTRAL: ShotRisk.Cause.FORCED,
	BallLimits.Kind.SIT_UP: ShotRisk.Cause.FORCED,
	BallLimits.Kind.DEEP: ShotRisk.Cause.DEEP_BALL,
	BallLimits.Kind.FAST: ShotRisk.Cause.FAST_BALL,
	BallLimits.Kind.KICKING: ShotRisk.Cause.HIGH_BALL,
	BallLimits.Kind.LOW: ShotRisk.Cause.LOW_BALL,
	BallLimits.Kind.EARLY: ShotRisk.Cause.TAKEN_EARLY,
	BallLimits.Kind.RUNNING: ShotRisk.Cause.ON_THE_RUN,
	BallLimits.Kind.LATE_DECISION: ShotRisk.Cause.DECIDED_LATE,
}

var choice: Stroke.Choice = Stroke.Choice.RALLY
## How early the choice was made, in [0, 1]
var preparation: float = 0.0
## How early to take the ball (see ContactWindow)
var stance: float = ContactWindow.STANDARD
## How well the shot fits the ball, in [0, 1]; 1 within the limit
var fit: float = 1.0
## The ball as it was read last (see BallLimits)
var reading: BallLimits.Reading = null
## Seconds the ball has been coming in
var seconds_incoming: float = 0.0
var _early_action: int = -1
var _early_seconds: float = 0.0


## The stroke button to start a shot with, -1 for none: `action` pressed this frame (-1: none) or
## a little before the ball came in.
func action_to_start(action: int, is_incoming: bool, delta: float) -> int:
	_early_seconds += delta
	if action >= 0:
		_early_action = action
		_early_seconds = 0.0
	if not is_incoming or _early_action < 0:
		return -1
	var started: int = _early_action if _early_seconds <= EARLY_PRESS_TIME else -1
	_early_action = -1
	return started


## Takes the stance the player's `direction` (y = forward) asks for.
func take_stance(direction: Vector2) -> void:
	stance = ContactWindow.STANDARD
	if absf(direction.y) >= PUSH and absf(direction.y) > absf(direction.x):
		stance = 1.0 if direction.y > 0.0 else 0.0


## Decides on the choice held on `device`, `seconds_to_contact` before the racket meets the ball.
func decide(device: InputDevice, seconds_to_contact: float) -> void:
	choice = held_choice(device)
	preparation = clampf(
		inverse_lerp(DECISION_TIME.x, DECISION_TIME.y, seconds_to_contact), 0.0, 1.0
	)


## Changes the choice if another modifier is pressed now; letting go of one changes nothing.
func follow_modifiers(device: InputDevice, seconds_to_contact: float) -> void:
	for modifier: InputDevice.Modifier in InputDevice.Modifier.values():
		if device.is_modifier_just_pressed(modifier):
			decide(device, seconds_to_contact)


static func held_choice(device: InputDevice) -> Stroke.Choice:
	if device.is_modifier_held(InputDevice.Modifier.ATTACK):
		return Stroke.Choice.ATTACK
	if device.is_modifier_held(InputDevice.Modifier.HIGH):
		return Stroke.Choice.HIGH
	return Stroke.Choice.RALLY


## What a shot timed by holding the button (see HumanController) was meant as, by the share of the
## attack pace `charge` it was held for
static func choice_of_charge(charge: float) -> Stroke.Choice:
	if charge > 0.6:
		return Stroke.Choice.ATTACK
	return Stroke.Choice.HIGH if charge < 0.3 else Stroke.Choice.RALLY


## Works out what comes of the groundstroke `stroke` played as described by `shot`: its speed, spin
## and height by the choice (from `speed`, `attack` and `spin` of the stroke), and its landing error
## by how far it goes beyond what the ball allows. `error` is a random point in the unit circle and
## `luck` a random number in [0, 1], both drawn once per shot.
func apply(
	player: Player,
	stroke: Stroke,
	shot: ShotRisk.Shot,
	speed: float,
	attack: float,
	spin: Vector3,
	error: Vector2,
	luck: float
) -> ShotRisk.Spread:
	var risk: ShotRisk = HumanController.SHOT_RISK
	reading = LIMITS.read(player, stroke.step, stroke.earliness, shot.skill, preparation)
	var off_natural: float = risk.off_natural(shot)
	var beyond: float = LIMITS.overreach(stroke, reading, off_natural)
	fit = 1.0 - LIMITS.strain(beyond)
	var risk_taken: float = LIMITS.risk(stroke, reading, off_natural)
	var spread: ShotRisk.Spread = risk.spread_by(shot, LIMITS.spread_factor(risk_taken))
	if beyond > 0.0:
		spread.cause = CAUSES[reading.kind]
		if (
			reading.kind == BallLimits.Kind.NEUTRAL
			and LIMITS.demand(stroke, reading, 0.0) <= reading.limit
		):
			spread.cause = ShotRisk.Cause.DIRECTION_CHANGE

	stroke.is_read = true
	stroke.strain = 1.0 - fit
	stroke.stroke_power = speed * SPEED[choice]
	stroke.attack_power = attack
	stroke.stroke_spin = spin * SPIN[choice]
	stroke.net_clearance = NET_CLEARANCE[choice]
	stroke.disguise_time = LIMITS.disguise(stroke, reading, beyond)
	stroke.net_miss = 0.0
	var net_chance: float = LIMITS.net_chance_beyond * risk_taken
	if luck < net_chance and not stroke.is_lob():
		stroke.net_miss = LIMITS.net_miss_most * (1.0 - luck / net_chance)
	var across: Vector3 = Vector3.UP.cross(spread.along)
	stroke.intended_stroke_target = shot.target
	stroke.stroke_target = (
		shot.target + across * error.x * spread.lateral + spread.along * error.y * spread.depth
	)
	return spread


## Radius (m) a serve of `precision` in [0, 1] lands within
func serve_radius(precision: float) -> float:
	return SERVE_RADIUS[choice] * lerpf(SERVE_PRECISION.x, SERVE_PRECISION.y, precision)


## What comes of the serve `stroke` aimed at `target`: its speed (from the full `speed`) and how
## surely it goes in by the choice. `error` and `luck` as in apply, `precision` is the server's.
func apply_serve(
	stroke: Stroke, target: Vector3, speed: float, precision: float, error: Vector2, luck: float
) -> void:
	var wildness: float = lerpf(SERVE_PRECISION.x, SERVE_PRECISION.y, precision)
	var offset: Vector2 = error * serve_radius(precision)
	# A serve that lands short has to be slow: it is rather a little long.
	if signf(offset.y) != signf(target.z):
		offset.y *= SERVE_SHORT_SHARE
	stroke.choice = choice
	stroke.stroke_power = speed * SERVE_SPEED[choice]
	stroke.stroke_target = target + Vector3(offset.x, 0.0, offset.y)
	var net_chance: float = SERVE_NET_CHANCE[choice] * wildness
	stroke.net_miss = 0.0
	if luck < net_chance:
		stroke.net_miss = SERVE_NET_MISS * (1.0 - luck / net_chance)
		stroke.stroke_target = target


## Quality in [0, 1] the player is rated with: how well the shot fits the ball and was prepared
func quality() -> float:
	return minf(fit, lerpf(0.4, 1.0, preparation))
