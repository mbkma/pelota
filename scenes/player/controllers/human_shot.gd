## The shot or serve of a human player from the press of its button to the ball leaving the racket:
## - Aim: the shot goes where it is aimed (see ShotAim).
## - Load: the longer the button is held, the harder the ball is hit, whatever the stroke. Nothing
##   else changes its pace.
## - Timing: the button is let go as the racket comes forward, shortly before contact (a serve is
##   hit by pressing it again there). Too early pulls the ball across the body, too late pushes it
##   out, and both make it less accurate; a serve goes long or into the net. A cleanly timed ball
##   can be hit harder before it scatters: a normal one with full pace.
## - Height: the high button, held or pressed while the stroke button is, plays high and heavy.
## How much of that works follows from the ball coming in (see BallLimits). All numbers are in
## HitFeel.
class_name HumanShot
extends RefCounted

const FEEL: HitFeel = preload("res://scenes/player/controllers/hit_feel.tres")
const LIMITS: BallLimits = preload("res://scenes/player/controllers/ball_limits.tres")
const RISK: ShotRisk = preload("res://scenes/player/controllers/shot_risk.tres")
## Share of its radius a serve lands short by at most: one that does has to be slow.
const SERVE_SHORT_SHARE: float = 0.4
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
}

## The button of the shot, and whether it is still held
var action: InputDevice.Action = InputDevice.Action.STRIKE
var is_loading: bool = false
var is_high: bool = false
## Whether the button was let go (a serve: pressed again) in time for this shot: its timing counts
var is_timed: bool = false
## Error of the timing in [-1, 1] (see HitFeel.timing)
var timing: float = 0.0
## How well the shot fits the ball, in [0, 1]; 1 within the limit
var fit: float = 1.0
## The ball as it was read last (see BallLimits)
var reading: BallLimits.Reading = null
## Where the shot would land and how high it would pass the net without its random error
var _planned_target := Vector3.ZERO
var _planned_clearance: float = 0.0
## The same, timed cleanly
var _clean_target := Vector3.ZERO
var _clean_clearance: float = 0.0
var _seconds_held: float = 0.0
## Seconds it has to be held for the full pace
var _load_time: float = FEEL.load_time
## Random point in the unit circle and random number in [0, 1], drawn once per shot: where in its
## landing area the ball lands, and whether it ends in the net
var _error := Vector2.ZERO
var _luck: float = 0.0


## The button `pressed` is down: the load begins. Another button while one is held keeps the load.
func press(pressed: InputDevice.Action) -> void:
	action = pressed
	if is_loading:
		return
	is_loading = true
	is_high = false
	is_timed = false
	timing = 0.0
	fit = 1.0
	reading = null
	_seconds_held = 0.0
	_load_time = FEEL.load_time
	_error = Vector2.from_angle(randf() * TAU) * sqrt(randf())
	_luck = randf()


## Follows the button over `delta` seconds. Returns whether it was let go now.
func hold(device: InputDevice, delta: float) -> bool:
	if not is_loading:
		return false
	is_high = is_high or device.is_high_held()
	if not device.is_action_held(action):
		is_loading = false
		is_timed = true
		return true
	var was_full: bool = load01() >= 1.0
	_seconds_held += delta
	if load01() >= 1.0 and not was_full:
		device.vibrate(0.25, 0.0, 0.05)
	return false


## How hard the ball is hit, in [0, 1]
func load01() -> float:
	return minf(_seconds_held / _load_time, 1.0)


## Times the shot of `player` by letting go of the button (a serve: pressing it) `seconds` before
## contact.
func time(player: Player, seconds: float) -> void:
	var skill: float = player.stats.timing01(player.get_stamina_ratio())
	timing = FEEL.timing(seconds, RISK.timing_window_curve.sample(skill))


## Quality of the timing in [0, 1]
func timing_quality() -> float:
	return 1.0 - absf(timing)


## Sets how `aim` keeps from the lines for a groundstroke.
func guide(aim: ShotAim) -> void:
	aim.line_margin = FEEL.line_margin
	aim.depth_margin = FEEL.depth_margin
	aim.neutral_depth = FEEL.neutral_depth


## Works out what comes of the groundstroke, slice or lob `stroke` played as described by `shot`:
## its speed, spin and height by the load (from `speed`, `attack` and `spin` of the stroke), its
## direction by the timing and its landing error by how far it goes beyond what the ball allows.
func apply(
	player: Player, stroke: Stroke, shot: ShotRisk.Shot, speed: float, attack: float, spin: Vector3
) -> ShotRisk.Spread:
	_mark(stroke)
	reading = LIMITS.read(player, stroke.step, stroke.earliness, shot.skill)
	var off_natural: float = RISK.off_natural(shot)
	var bonus: float = FEEL.clean_bonus * timing_quality()
	var beyond: float = maxf(LIMITS.overreach(stroke, reading, off_natural) - bonus, 0.0)
	fit = 1.0 - LIMITS.strain(beyond)
	var by_timing: float = FEEL.at(FEEL.timing_demand, absf(timing)) - bonus
	var risk_taken: float = LIMITS.risk(stroke, reading, off_natural, by_timing)
	var spread: ShotRisk.Spread = RISK.spread_by(shot, LIMITS.spread_factor(risk_taken))
	spread.cause = _cause(stroke, beyond)

	stroke.is_read = true
	stroke.strain = 1.0 - fit
	stroke.risk_cause = spread.cause
	stroke.stroke_power = speed * FEEL.at(FEEL.speed, stroke.effort)
	stroke.attack_power = attack * FEEL.at(FEEL.attack, stroke.effort)
	stroke.stroke_spin = spin * FEEL.at(FEEL.spin, stroke.effort)
	stroke.net_clearance = FEEL.at(FEEL.net_clearance, stroke.effort)
	if is_high:
		stroke.stroke_power *= FEEL.high_speed
		stroke.stroke_spin = spin * FEEL.high_spin
		stroke.net_clearance = FEEL.high_clearance
	if stroke.is_lob():
		stroke.apex_height = FEEL.at(GameConstants.LOB_APEX, stroke.effort)
		stroke.stroke_spin = Vector3(0.0, FEEL.at(GameConstants.LOB_SPIN, stroke.effort), 0.0)
	stroke.disguise_time = LIMITS.disguise(stroke, reading, beyond)
	stroke.net_miss = 0.0
	var net_chance: float = LIMITS.net_chance_beyond * risk_taken
	if _luck < net_chance and not stroke.is_lob():
		stroke.net_miss = LIMITS.net_miss_most * (1.0 - _luck / net_chance)
	_planned_clearance = stroke.net_clearance
	_clean_clearance = _planned_clearance
	_clean_target = shot.target
	_send(stroke, shot, spread, 1.0)
	return spread


## The same for a volley, a smash or a drop shot: how the ball is met decides there (see
## ContactQuality and ShotRisk), and a low volley or a smash from deep takes less load. A drop shot
## or drop volley lives from the timing: cleanly timed it dies behind the net, mistimed it sits up
## and goes long.
func apply_touch(
	stroke: Stroke, shot: ShotRisk.Shot, speed: float, attack: float, spin: Vector3
) -> ShotRisk.Spread:
	_mark(stroke)
	shot.timing = _touch_timing(stroke)
	fit = _touch_fit(stroke)
	var mistimed: float = absf(timing) if stroke.is_drop() else 0.0
	if stroke.is_drop():
		shot.target.z += FEEL.at(FEEL.drop_deeper, stroke.effort) * signf(shot.target.z)
	_clean_target = shot.target
	_clean_clearance = Player.STROKE_NET_CLEARANCE
	shot.target.z += FEEL.drop_mistimed_longer * mistimed * signf(shot.target.z)
	var spread: ShotRisk.Spread = RISK.spread(shot)
	spread.widen(lerpf(FEEL.overhit_spread, 1.0, fit))
	if absf(timing) >= FEEL.mistimed:
		spread.cause = _timing_cause()
	elif fit < 1.0 - FEEL.mistimed:
		spread.cause = ShotRisk.Cause.FORCED if stroke.is_smash() else ShotRisk.Cause.LOW_BALL
		spread.is_read = true
	stroke.risk_cause = spread.cause
	stroke.strain = 1.0 - fit
	var speed_share: Vector2 = FEEL.volley_speed
	var attack_share: Vector2 = FEEL.volley_attack
	if stroke.is_drop():
		speed_share = FEEL.drop_speed
	elif stroke.is_smash():
		speed_share = FEEL.smash_speed
		attack_share = FEEL.smash_attack
	stroke.stroke_power = speed * FEEL.at(speed_share, stroke.effort)
	stroke.attack_power = attack * FEEL.at(attack_share, stroke.effort)
	stroke.stroke_spin = spin * FEEL.touch_spin * lerpf(1.0, FEEL.drop_mistimed_spin, mistimed)
	_planned_clearance = Player.STROKE_NET_CLEARANCE + FEEL.drop_mistimed_height * mistimed
	stroke.net_clearance = _planned_clearance - spread.net * _luck
	stroke.disguise_time = RISK.disguise_time(shot.skill, shot.timing) if stroke.is_drop() else 0.0
	_send(stroke, shot, spread, FEEL.touch_pull_share)
	return spread


## Quality in [0, 1] of the rally shot `stroke` as it is loaded and timed now
func quality(stroke: Stroke) -> float:
	if stroke.is_volley() or stroke.is_drop():
		return minf(fit, _touch_timing(stroke))
	return minf(fit, timing_quality())


## The shot `stroke` as it would fly if the racket met the ball cleanly, without the random error:
## where it is aimed as long as its timing is open, then as it was timed.
func planned(stroke: Stroke) -> Stroke:
	var shot := Stroke.new()
	shot.stroke_type = stroke.stroke_type
	shot.step = stroke.step
	shot.take_shot_from(stroke)
	shot.stroke_target = _planned_target if is_timed else _clean_target
	shot.net_clearance = _planned_clearance if is_timed else _clean_clearance
	shot.net_miss = 0.0
	return shot


func _touch_timing(stroke: Stroke) -> float:
	if stroke.is_volley() and not stroke.is_smash() and not stroke.is_drop():
		return maxf(timing_quality(), FEEL.volley_least)
	return timing_quality()


## How well the load of the volley, smash or drop shot `stroke` fits the ball, in [0, 1]
func _touch_fit(stroke: Stroke) -> float:
	var allowed: float = 1.0
	if stroke.is_smash():
		var deep: float = ContactQuality.deep_smash_share(stroke.step.point.z)
		allowed = FEEL.at(FEEL.smash_allows, 1.0 - deep)
	elif stroke.is_volley() and not stroke.is_drop():
		var high: float = ContactQuality.volley_put_away_share(stroke.step.point.y)
		allowed = FEEL.at(FEEL.volley_allows, high)
	return 1.0 - clampf((stroke.effort - allowed) / FEEL.overhit_span, 0.0, 1.0)


## Works out what comes of the serve `stroke` aimed at `target`: its speed (from the full `speed`)
## by the load, and how surely it goes in by the load, the timing and the server's `precision` in
## [0, 1].
func apply_serve(stroke: Stroke, target: Vector3, speed: float, precision: float) -> void:
	_mark(stroke)
	var offset: Vector2 = _error * serve_radius(precision)
	if signf(offset.y) != signf(target.z):
		offset.y *= SERVE_SHORT_SHARE
	var long: float = maxf(-timing, 0.0) * FEEL.serve_long * signf(target.z)
	offset.y += long
	_planned_target = target + Vector3(0.0, 0.0, long)
	_planned_clearance = stroke.net_clearance
	_clean_target = target
	_clean_clearance = _planned_clearance
	stroke.stroke_power = speed * FEEL.at(FEEL.serve_speed, stroke.effort)
	if is_high:
		stroke.stroke_power *= FEEL.serve_high_speed
	var net_chance: float = _serve_net_chance(precision)
	net_chance += maxf(timing, 0.0) * FEEL.serve_late_net_chance
	stroke.intended_stroke_target = target
	stroke.stroke_target = target + Vector3(offset.x, 0.0, offset.y)
	stroke.net_miss = 0.0
	if _luck < net_chance:
		stroke.net_miss = FEEL.serve_net_miss * (1.0 - _luck / net_chance)
		stroke.stroke_target = target


## Radius (m) a serve of `precision` in [0, 1] lands within
func serve_radius(precision: float) -> float:
	var radius: float = FEEL.at(FEEL.serve_radius, load01())
	radius *= FEEL.at(FEEL.serve_precision, precision)
	if is_high:
		radius *= FEEL.serve_high_risk
	radius *= lerpf(FEEL.serve_clean_risk, 1.0, absf(timing))
	return radius * (1.0 + FEEL.serve_mistimed_spread * absf(timing))


## How safe a serve of `precision` is as it is loaded now, from 0.5 for a full risk to 1
func serve_safety(precision: float) -> float:
	return 1.0 - 0.5 * clampf(_serve_net_chance(precision) / FEEL.serve_net_chance.y, 0.0, 1.0)


func _serve_net_chance(precision: float) -> float:
	var chance: float = FEEL.at(FEEL.serve_net_chance, load01())
	chance *= FEEL.at(FEEL.serve_precision, precision)
	chance *= lerpf(FEEL.serve_clean_risk, 1.0, absf(timing))
	return chance * (FEEL.serve_high_risk if is_high else 1.0)


## Quality in [0, 1] of a serve of `precision`, by how close to its aim it lands
func serve_quality(precision: float) -> float:
	var missed_by: float = _error.length() * serve_radius(precision)
	return timing_quality() * (1.0 if missed_by <= FEEL.perfect_serve else 0.8)


## Notes on `stroke` how it is played.
func _mark(stroke: Stroke) -> void:
	stroke.is_blocked = false
	var is_punch: bool = stroke.is_volley() and not stroke.is_smash()
	_load_time = FEEL.volley_load_time if is_punch else FEEL.load_time
	stroke.effort = load01()
	stroke.timing = timing
	stroke.choice = Stroke.Choice.RALLY
	if is_high:
		stroke.choice = Stroke.Choice.HIGH
	elif stroke.effort >= FEEL.attack_load:
		stroke.choice = Stroke.Choice.ATTACK


## Sends `stroke` to where it is aimed, turned by `pull_share` of what the timing does to a
## groundstroke, with its landing error within `spread`.
func _send(stroke: Stroke, shot: ShotRisk.Shot, spread: ShotRisk.Spread, pull_share: float) -> void:
	# Across the body is to the left of a right-hander's forehand, to the right of its backhand:
	# turned to the left the angle around the axis up is positive.
	var across_body: float = 1.0 if shot.is_forehand != shot.is_left_handed else -1.0
	var pull: float = deg_to_rad(FEEL.pull_degrees) * pull_share * -timing * across_body
	var flight: Vector3 = shot.target - shot.contact
	flight.y = 0.0
	var turned_by: Vector3 = flight.rotated(Vector3.UP, pull) - flight
	var across: Vector3 = Vector3.UP.cross(spread.along)
	stroke.intended_stroke_target = shot.target
	_planned_target = shot.target + turned_by
	stroke.stroke_target = (
		_planned_target
		+ across * _error.x * spread.lateral
		+ spread.along * _error.y * spread.depth
	)


## What makes `stroke`, `beyond` what the ball allows, go wrong most likely
func _cause(stroke: Stroke, beyond: float) -> ShotRisk.Cause:
	if absf(timing) >= FEEL.mistimed:
		return _timing_cause()
	if beyond <= 0.0:
		return ShotRisk.Cause.NONE
	var allowed: float = reading.limit + FEEL.clean_bonus * timing_quality()
	var fits_straight: bool = LIMITS.demand(stroke, reading, 0.0) <= allowed
	if reading.kind == BallLimits.Kind.NEUTRAL and fits_straight:
		return ShotRisk.Cause.DIRECTION_CHANGE
	return CAUSES[reading.kind]


func _timing_cause() -> ShotRisk.Cause:
	return ShotRisk.Cause.EARLY if timing < 0.0 else ShotRisk.Cause.LATE
