## Human player controller: maps one InputDevice to movement, aiming and strokes.
##
## There are two ways to hit (see GameplaySettings.Hitting). By default the player reads the ball:
## it chooses with one press what to do with the ball and then flicks the aim, the way to the ball
## is automatic and nothing has to be timed (see ReadShot, BallLimits and _update_read_shot). What
## follows describes hitting by timing.
##
## Rally: the direction moves the player. Pressing a stroke button commits to a shot: the
## player runs to the incoming ball on its own, the aim moves inside the opponent's court until
## the racket meets the ball (see Aiming) and holding the button charges power.
## Releasing the button times the shot: the closer to contact, the smaller the area the ball
## may land in and the more of the shot's attack pace it gets. Releasing within the perfect
## window before contact is a perfect shot, which stands out with the full pace, spin and
## precision; still holding at contact plays a weak ball the aimed way, less wide and shorter.
## Risk: how far a shot may land off its aim depends on more than timing (see ShotRisk). Sending
## the ball back the way it came, a little across the body, is safe; changing its direction
## (a crosscourt ball down the line), hitting on the run and going for pace spread it more. A
## tapped stroke button plays a safe rally ball higher over the net, a held one goes for pace. The
## aim marker shows the landing area as an ellipse along the flight. Drop shots have tiny margins
## that only touch widens; they get harder from deep in the court and off a fast ball.
## Reflex: a player who meets the ball without pressing a stroke button still plays it, a weak
## block the aimed way. Pressing a stroke button before the swing turns it into a proper shot.
## On its own: without a direction the player covers the court after its shot until the opponent
## hits, and walks back after a point (see Controller). Any direction takes over at once.
## A shot that misses names what went wrong (e.g. "WIDE" and "CHANGED DIRECTION").
## Pace: every shot has a rally speed (ATP averages: forehand ~115 km/h, backhand ~105 km/h)
## and an attack pace on top (winners up to ~165 km/h) that only comes through in full when
## the shot is perfectly timed, met in position and the player was set early with time to
## spare (see ContactQuality and HumanStrokes).
## Serve: before the serve the direction slides the server along the baseline. Pressing and
## holding a serve button picks the serve (STRIKE flat, SLICE slice, DROP_SHOT kick) and
## locks the server in place; the direction aims inside the service box for as long as the
## button is held. Releasing tosses the ball. Pressing any serve button again right before
## the racket meets the ball times the serve: the closer to contact, the faster and more
## precise it is. A serve that is not timed is weak and imprecise. A perfectly timed flat first
## serve of an average server goes ~112 mph (ATP average first serve: ~118 mph, second
## serve: ~95 mph). The server stays locked
## until the ball is hit.
## Directions follow the screen: up on the stick points up in the camera view this player is
## seen through, whichever end of the court the player is on.
## Aiming depends on the device (see ShotAim): a gamepad aims with the direction, the keyboard
## with the mouse (the direction keeps moving the player during a shot; without a direction the
## player runs to the ball on its own) or, alone, by zones picked with the direction, keeping the
## zone held when the stroke button is released (when the ball is tossed for a serve).
## The aim only resets to the middle after this player hits the ball, a new serve, or the end of
## the point.
## The aim marker shows the landing area: every shot draws one random direction inside it,
## and the ball lands at the aim plus that direction times the current radius.
## Positioning: after the stroke button is pressed the player only shuffles toward the ball at
## GameplaySettings.POSITIONING_SPEED (a direction held toward it runs at full speed and brakes at
## the ball), so getting into position beforehand matters; a ball met off the racket's sweet spot
## loses pace and accuracy (see ContactQuality). The player decides how early to take a
## groundstroke (see ContactWindow) by where it stands: it meets the ball at the point of the
## contact window closest to it, so stepping in takes the ball early on the rise (more pace but
## harder to time) and staying back takes it late (safer but weaker). A marker shows the standard
## position to meet the opponent's ball and the range from the earliest to the latest contact,
## placed once from its real flight when the opponent hits it (only then is the shot decided)
## and kept until this player hits the ball. Its color shows how well the player stands in the
## range, red when far off to green when in place.
## A ball taken out of the air is volleyed; in the net zone the player steps in to cut it off
## before the bounce. A volley is a short punch: holding the button charges nothing, its pace
## is mostly the incoming pace sent back, and only a ball above the net can be put away (see
## ContactQuality). There is hardly time for it either: the player goes for the ball at full speed,
## and a volley that is not timed, or with the button still held, is a sound one all the same.
## Without a direction a player around the service line closes in to the net after its shot. The
## drop shot button plays a drop volley. A lob goes high over a player at the net: a tapped one very
## high, to win time, a held one low and with topspin, to win the point. The topspin button smashes
## a ball dropping from high up that the player gets under in time; out of position or badly timed a
## smash goes wrong. Player stats shape all of it: shot side and volley skill set the stroke speed,
## spin skills the spin, timing widens the perfect windows, precision (shot control, return skill,
## net game, serve accuracy, all reduced by pressure) shrinks the landing area and touch that of
## drop shots. Their curves (see ShotRisk) make a top player's edge clearly felt. A neutral aim goes
## deep crosscourt with room to the lines, the safest rally ball.
class_name HumanController
extends Controller

enum Mode {
	## The direction moves the player.
	FREE,
	## A stroke button was pressed: auto-positioning to the ball, the direction aims.
	SHOT,
	## Waiting to serve: the direction slides the server along the baseline.
	SERVE_READY,
	## Serve button held: server locked, the direction aims into the service box.
	SERVE_AIM,
	## Serve button released: toss and swing; a press near contact times the serve.
	SERVE_SWING,
	## No stroke button pressed but the ball comes within reach: a reflex block, the direction
	## still moves the player.
	REFLEX,
}

## What spreads a rally shot and how the player's skills weigh in (editable in the inspector).
const SHOT_RISK: ShotRisk = preload("res://scenes/player/controllers/shot_risk.tres")
## Pace and spin of the rally strokes and serves (editable in the inspector).
const STROKES: HumanStrokes = preload("res://scenes/player/controllers/human_strokes.tres")
## Seconds a stroke button has to be held for the full attack pace.
const FULL_CHARGE_TIME: float = 0.8
## A shot keeps its side (forehand or backhand) until the ball passes this far (m) on the other
## side of the player: switching sides starts the swing anew.
const SIDE_SWITCH_MARGIN: float = 0.3
## Reflex: a ball the player can reach without a stroke button pressed is blocked back once the
## contact is REFLEX_LEAD_TIME (s) away and the player will be within REFLEX_REACH (m) of where it
## should stand to meet it. It lands within REFLEX_ERROR_RADIUS (m) of the late shot's target.
const REFLEX_LEAD_TIME: float = 0.5
const REFLEX_REACH: float = 0.6
const REFLEX_ERROR_RADIUS: float = 1.6

## Releasing the stroke button at most this many seconds before contact is perfect timing
## (for a player with average timing at the standard contact; the timing stat scales it).
const PERFECT_TIMING_WINDOW: float = 0.12
## Scale of the perfect window for a ball taken at the early end of the contact window (on the
## rise it is harder to time) and at its late end.
const EARLY_CONTACT_TIMING_WINDOW: float = 0.6
const LATE_CONTACT_TIMING_WINDOW: float = 1.25
## Releasing this many seconds or more before contact is the worst timing.
const EARLIEST_TIMING: float = 0.8
## Timing quality a volley gets at least, whenever the button is released
const VOLLEY_MIN_TIMING: float = 0.7
## Effects of the timing below perfect, from the worst timing to just outside the perfect
## window, and of perfect timing: a perfect shot gets its full rally speed and attack pace and
## clearly more spin (well-timed topspin dips and kicks more, slices skid lower and drop shots
## die after the bounce).
const TIMING_SPEED: Vector2 = Vector2(0.8, 0.92)
const TIMING_ATTACK: Vector2 = Vector2(0.0, 0.5)
const TIMING_SPIN: Vector2 = Vector2(0.85, 1.05)
const TIMING_SPIN_PERFECT: float = 1.3
## Still holding the stroke button at contact: a weak ball still goes the aimed way, but less
## wide (LATE_SHOT_LATERAL_FACTOR of the aim's distance from the middle) and shorter, landing
## between LATE_SHOT_DEPTH.x (m from the net, for the shortest aim) and LATE_SHOT_DEPTH.y (the
## deepest aim), within LATE_SHOT_ERROR_RADIUS (m). Its speed follows from a flight time (s,
## without air drag) drawn per shot, about that of a rally ball, so it comes at ~70-90 km/h
## without looping up: some come a little flatter, some a little higher.
const LATE_SHOT_LATERAL_FACTOR: float = 0.75
const LATE_SHOT_DEPTH: Vector2 = Vector2(5.0, 8.0)
const LATE_SHOT_ERROR_RADIUS: float = 1.0
const LATE_SHOT_FLIGHT_TIME: Vector2 = Vector2(0.75, 0.95)

## Pressing at most this many seconds before contact is a perfectly timed serve
## (for a player with average timing; the timing stat scales it).
const SERVE_PERFECT_WINDOW: float = 0.08
## Pressing this many seconds or more before contact (or not at all) is the worst timing.
const SERVE_EARLIEST_TIMING: float = 0.5
## Share of the serve speed from an untimed serve to just outside the perfect window; a
## perfectly timed serve gets the full speed.
const SERVE_TIMING_SPEED: Vector2 = Vector2(0.72, 0.9)
## Landing area radius (m) of a serve from untimed to just outside the perfect window, and
## perfectly timed.
const SERVE_ERROR_RADIUS: Vector2 = Vector2(1.6, 0.6)
const SERVE_ERROR_RADIUS_PERFECT: float = 0.2

## Camera this player is seen through when it is not the viewport's current camera
## (split screen).
var view_camera: Camera3D
var _device: InputDevice
var _mode: Mode = Mode.FREE

## Stroke button that started the current shot.
var _stroke_action: InputDevice.Action = InputDevice.Action.STRIKE
## Whether the stroke button is still held since the shot started.
var _charging: bool = false
var _charge_time: float = 0.0

## Aim within the current target area
var _aim := ShotAim.new()
## World position of the aim, derived from _aim.
var _aiming_at: Vector3 = Vector3.ZERO
## Sign of the server's x position, i.e. which half of the baseline it serves from.
var _serve_side: float = 1.0

## Stroke handed to the player (queued by the controller, executed by the player).
var _pending_stroke: Stroke = null
## Stroke speed, attack pace and spin of the current shot or serve before timing.
var _base_stroke_power: float = 0.0
var _base_attack_power: float = 0.0
var _base_stroke_spin: Vector3 = Vector3.ZERO
## Skill in [0, 1] of the current rally shot: precision (shot control, return and volley skill),
## touch for a drop shot.
var _shot_skill: float = 0.5
## Landing spread the current rally shot got (see ShotRisk); null for an untimed shot.
var _spread: ShotRisk.Spread = null

## Random direction inside the unit circle, drawn once per shot or serve.
var _error_direction: Vector2 = Vector2.ZERO
## Share in [0, 1] of the spread's net error the current shot gets, drawn once per shot.
var _net_error: float = 0.0
## Flight time (s) of the current shot if it ends up late, drawn once per shot.
var _late_flight_time: float = 0.0
## Timing quality in [0, 1] once the stroke button was released (shot) or pressed (serve).
var _timing_quality: float = 0.0
var _timed: bool = false

var _serve_type: HumanStrokes.ServeType = HumanStrokes.ServeType.FLAT
## Serve button held while aiming the serve.
var _serve_action: InputDevice.Action = InputDevice.Action.STRIKE

## Whether the current shot is played on the forehand side; null until its side is picked.
var _forehand_side: Variant = null
## Whether the current shot meets the ball out of the air (it then aims like a volley).
var _is_volley_shot: bool = false
## Whether the player hits by reading the ball (see GameplaySettings), and its shot if so
var _reads: bool = true
var _read := ReadShot.new()
## Where to meet the opponent's ball, placed once it comes in
var _meeting := BallMeeting.new()


func _ready() -> void:
	var device_id: int = GlobalGameData.get_match_input_device(player.team_index)
	assert(
		device_id != InputDevice.NO_DEVICE_ID,
		"HumanController: no input device assigned to team %d" % player.team_index
	)
	_device = InputDevice.create(device_id)
	player.ball_hit.connect(_on_player_ball_hit)


func _input(event: InputEvent) -> void:
	_device.handle_input_event(event)


## Update controller state - called by Player each frame
func update(delta: float) -> void:
	_device.is_muted = OnlinePlay.is_menu_open
	_device.poll()
	var is_incoming: bool = _meeting.is_incoming(player)
	_read.seconds_incoming = _read.seconds_incoming + delta if is_incoming else 0.0
	if _mode == Mode.FREE or _mode == Mode.SERVE_READY:
		_reads = GameplaySettings.reads_ball()
	if is_incoming:
		_meeting.place(self, _reads)

	match _mode:
		Mode.FREE:
			var action: int = _just_pressed_action()
			if _reads:
				_read.take_stance(_get_direction())
				action = _read.action_to_start(action, is_incoming, delta)
			if action >= 0:
				_begin_shot(action)
			elif _reflex_step():
				_begin_reflex()
		Mode.SHOT:
			_update_shot(delta)
		Mode.REFLEX:
			_update_reflex()
		Mode.SERVE_READY:
			var action: int = _just_pressed_action()
			if action >= 0:
				_begin_serve_aim(action)
		Mode.SERVE_AIM:
			_update_serve_aim(delta)
		Mode.SERVE_SWING:
			_update_serve_swing(delta)


func request_serve() -> void:
	_enter_free_mode()
	_meeting.clear()
	_mode = Mode.SERVE_READY
	_serve_side = signf(player.global_position.x)
	_aim.reset()
	_aiming_at = _serve_aim_target()


## The ideal position belongs to the ball it was placed for.
func ball_changed(_ball: Ball) -> void:
	_meeting.clear()


func on_lifecycle_phase_changed(current_phase: MatchLifecycleBus.Phase) -> void:
	match current_phase:
		MatchLifecycleBus.Phase.RALLY:
			if _mode == Mode.SERVE_SWING:
				_enter_free_mode()
			# A serve comes in from now on: until it was hit, there was only its toss to go by.
			_meeting.clear()
		MatchLifecycleBus.Phase.POINT_ENDED, MatchLifecycleBus.Phase.IDLE:
			_enter_free_mode()
			_aim.reset()
			_meeting.clear()


func get_move_direction() -> Vector3:
	match _mode:
		Mode.FREE, Mode.REFLEX:
			return _free_direction()
		Mode.SHOT:
			if _moves_freely():
				return _direction_to_spot(_to_world(_get_direction()))
			return player.compute_move_dir(_positioning_speed())
		Mode.SERVE_READY:
			return _serve_slide_direction(_get_direction().x, _serve_side)
	return Vector3.ZERO


func _free_direction() -> Vector3:
	if _reads and _runs_to_ball():
		return _footwork()
	var given: Vector3 = _to_world(_get_direction())
	if given == Vector3.ZERO and _runs_to_ball():
		player.request_move_to(_meeting.position)
		return player.compute_move_dir()
	return _guided_direction(given, _meeting.is_incoming(player))


## Whether the player gets into position by itself (see GameplaySettings.runs_to_ball).
func _runs_to_ball() -> bool:
	return (
		(_reads or GameplaySettings.runs_to_ball())
		and _mode == Mode.FREE
		and not is_strolling()
		and errand == null
		and _meeting.is_incoming(player)
		and _meeting.position != null
	)


## The way to the ball of a player who hits by reading it: running sideways is up to the player, who
## otherwise goes to where its stance takes the ball (see ReadShot).
func _footwork() -> Vector3:
	var direction: Vector2 = _get_direction()
	var runs_sideways: bool = (
		absf(direction.x) >= ReadShot.PUSH and absf(direction.x) > absf(direction.y)
	)
	if runs_sideways or _read.seconds_incoming < ReadShot.REACTION_TIME:
		return _guided_direction(_to_world(direction), true)
	var spot: Vector3 = _meeting.position
	if not _meeting.position_range.is_empty():
		var step: TrajectoryStep = _stance_step(player.ball.predict_trajectory())
		if step:
			spot = ideal_position_for_step(step)
	player.request_move_to(spot)
	return player.compute_move_dir()


func _stance_step(trajectory: Array[TrajectoryStep]) -> TrajectoryStep:
	return groundstroke_contact_step(trajectory, _meeting.window, _read.stance)


func get_stroke() -> Stroke:
	return _pending_stroke


func get_expected_stroke() -> Stroke:
	var in_rally: bool = _mode in [Mode.FREE, Mode.REFLEX, Mode.SHOT]
	if not in_rally or player.is_playing_out() or _read.seconds_incoming < ReadShot.REACTION_TIME:
		return null
	return _meeting.expected_stroke(player, _shot_contact_step())


func get_aim_marker_position() -> Variant:
	if _mode == Mode.FREE or _mode == Mode.REFLEX:
		return null
	return _aiming_at


## Where the player should stand to meet the opponent's next ball, until the ball got past.
func get_ideal_position() -> Variant:
	return null if _meeting.has_passed(player) else _meeting.position


func get_ideal_range() -> PackedVector3Array:
	return PackedVector3Array() if _meeting.has_passed(player) else _meeting.position_range


func get_aim_marker_spread() -> Vector2:
	match _mode:
		Mode.SHOT:
			var spread: ShotRisk.Spread = _spread if _is_read_shot() else null
			if not spread:
				spread = _shot_spread(_displayed_shot_quality())
			return Vector2(spread.lateral, spread.depth)
		Mode.SERVE_READY, Mode.SERVE_AIM:
			# Before the toss the marker shows the best the serve can get.
			return Vector2.ONE * _serve_error_radius(1.0)
		Mode.SERVE_SWING:
			return Vector2.ONE * _serve_error_radius(_displayed_serve_quality())
	return Vector2.ONE * BallAimMarker.DEFAULT_RADIUS


## While the opponent's ball comes in the stroke button can start a shot (the timing is still
## the worst then); during a shot and the serve swing the indicator shows the timing a release
## (a press for the serve) right now would give, then the timing the stroke got. Gone after the
## racket meets the ball, or once the ball got past or the point ended.
func get_stroke_indicator_quality() -> Variant:
	if player.is_playing_out():
		return null
	match _mode:
		Mode.FREE, Mode.REFLEX:
			# A reflex only comes for an incoming ball.
			if _meeting.is_incoming(player):
				return 0.0
			return null
		Mode.SHOT:
			return _displayed_shot_quality()
		Mode.SERVE_SWING:
			return _displayed_serve_quality()
	return null


func is_aim_marker_highlighted() -> bool:
	match _mode:
		Mode.SHOT:
			return _displayed_shot_quality() >= 1.0
		Mode.SERVE_SWING:
			return _displayed_serve_quality() >= 1.0
	return false


## Returns the stroke button pressed this frame, or -1.
func _just_pressed_action() -> int:
	for action in InputDevice.Action.values():
		if _device.is_action_just_pressed(action):
			return action
	return -1


func _draw_error_direction() -> void:
	_error_direction = Vector2.from_angle(randf() * TAU) * sqrt(randf())
	_net_error = randf()


## Rally
##########


func _begin_shot(action: InputDevice.Action) -> void:
	_mode = Mode.SHOT
	_stroke_action = action
	_charging = true
	_charge_time = 0.0
	_timed = false
	_is_volley_shot = false
	_forehand_side = null
	_spread = null
	_shot_skill = player.stats.rally_precision01(
		player.get_stamina_ratio(), player.is_returning_serve(), false
	)
	_draw_error_direction()
	_late_flight_time = randf_range(LATE_SHOT_FLIGHT_TIME.x, LATE_SHOT_FLIGHT_TIME.y)
	if _reads:
		_aim.begin_flick(_get_direction())
		_decide()
	_aiming_at = _rally_aim_target()


## Starts a reflex block (see Mode.REFLEX): a shot that is never timed.
func _begin_reflex() -> void:
	_begin_shot(InputDevice.Action.STRIKE)
	_mode = Mode.REFLEX
	_charging = false


## Plays the reflex block for the ball within reach, or drops it once the player moved away from
## the ball. A stroke button pressed before the swing turns it into a proper shot.
func _update_reflex() -> void:
	if player.get_current_state() == PlayerStateMachine.State.STROKING:
		if player.queued_stroke:
			_apply_shot_timing(player.queued_stroke)
		return
	var action: int = _just_pressed_action()
	if action >= 0:
		_begin_shot(action)
		return
	var step: TrajectoryStep = _reflex_step()
	if not step:
		player.cancel_stroke(true)
		_enter_free_mode()
		return
	_aiming_at = _rally_aim_target()
	_pending_stroke = _build_rally_stroke(step)


## Where a ball the player can reach without a stroke button is met (see REFLEX_LEAD_TIME), null
## if it cannot be reached in time or the point is over.
func _reflex_step() -> TrajectoryStep:
	if player.is_playing_out() or not _meeting.is_incoming(player):
		return null
	var step: TrajectoryStep = _shot_contact_step()
	if not step or step.time > REFLEX_LEAD_TIME:
		return null
	var travel := Vector3(player.velocity.x, 0.0, player.velocity.z) * step.time
	var offset: Vector3 = ideal_position_for_step(step) - (player.global_position + travel)
	offset.y = 0.0
	return step if offset.length() <= REFLEX_REACH else null


func _update_charge(delta: float) -> void:
	if not _charging:
		return
	if not _device.is_action_held(_stroke_action):
		_charging = false
		return
	_charge_time += delta


## Share in [0, 1] of the attack pace charged by holding the stroke button.
func _charge01() -> float:
	if _reads:
		return ReadShot.PACE[_read.choice]
	return clampf(_charge_time / FULL_CHARGE_TIME, 0.0, 1.0)


## The player has made up its mind how to play the ball (see ReadShot).
func _decide() -> void:
	var step: TrajectoryStep = _shot_contact_step()
	_read.decide(_device, step.time if step else INF)
	_charging = false
	_timed = true
	_timing_quality = _read.preparation


## Until the racket swings, another stroke button or modifier changes the shot.
func _update_read_shot() -> void:
	if player.get_current_state() != PlayerStateMachine.State.STROKING:
		var action: int = _just_pressed_action()
		if action >= 0:
			_stroke_action = action
			_decide()
		var seconds: float = player.get_seconds_to_contact()
		_read.follow_modifiers(_device, seconds)
		_timing_quality = _read.preparation
	_aim.line_margin = ReadShot.LINE_MARGIN[_read.choice]
	_aim.neutral_depth = ReadShot.NEUTRAL_DEPTH[_read.choice]
	_aim.depth_margin = ReadShot.DEPTH_MARGIN
	_flick_aim()


func _flick_aim() -> void:
	var pointer_motion: Vector2 = ShotAim.screen_to_player(
		player, view_camera, _device.get_pointer_motion()
	)
	_aim.flick(_device.get_aim_mode(), _get_direction(), pointer_motion)


## Whether the shot being played is a groundstroke whose success follows from how it fits the ball:
## volleys, smashes and drop shots have limits of their own (see ContactQuality and ShotRisk), and
## take the preparation for the timing.
func _is_read_shot() -> bool:
	return (
		_reads
		and _mode == Mode.SHOT
		and _pending_stroke != null
		and not _pending_stroke.is_volley()
		and not _pending_stroke.is_drop()
	)


func _update_shot(delta: float) -> void:
	if _reads:
		_update_read_shot()
	else:
		_update_timed_shot(delta)
	_aiming_at = _rally_aim_target()

	# During the swing the stroke still follows aim and timing until the racket meets the ball.
	if player.get_current_state() == PlayerStateMachine.State.STROKING:
		if player.queued_stroke:
			_apply_shot_timing(player.queued_stroke)
		return

	if not _meeting.is_incoming(player):
		# Released before the ball came, or the ball got past the player (the shot is missed
		# even while the button is still held).
		if not _charging or _meeting.has_passed(player):
			_enter_free_mode()
		return
	var step: TrajectoryStep = _shot_contact_step()
	if not step:
		return

	_pending_stroke = _build_rally_stroke(step)
	move_to_contact(step, _pending_stroke)


func _update_timed_shot(delta: float) -> void:
	var was_charging: bool = _charging
	_update_charge(delta)
	if was_charging and not _charging:
		_timed = true
		_timing_quality = _shot_timing_quality(player.get_seconds_to_contact())
	# Aiming by zones keeps the zone held at the release.
	if _charging or _device.get_aim_mode() != InputDevice.AimMode.ZONES:
		_update_aim(delta)


## Share of its top speed the player runs to the ball at on its own during a shot: at the net it
## throws itself at it.
func _positioning_speed() -> float:
	if _reads or absf(player.global_position.z) < GameConstants.NET_ZONE_DEPTH:
		return 1.0
	return GameplaySettings.get_positioning_speed()


## Whether the direction guides the player to the ball (aiming with a pointer, until the swing;
## see _direction_to_spot): otherwise the player runs there on its own.
func _moves_freely() -> bool:
	return (
		not _reads
		and _device.get_aim_mode() == InputDevice.AimMode.POINTER
		and _get_direction() != Vector2.ZERO
		and player.get_current_state() != PlayerStateMachine.State.STROKING
	)


## Where the shot meets the ball: in the net zone the player steps in and volleys it before the
## bounce; otherwise at the point of the contact window closest to where the player stands. A
## ball that does not bounce on this side, or is past the window, is met where it passes the
## player.
func _shot_contact_step() -> TrajectoryStep:
	var trajectory: Array[TrajectoryStep] = player.ball.predict_trajectory()
	var adjust_speed: float = _positioning_speed()
	if _stroke_action == InputDevice.Action.STRIKE and _mode == Mode.SHOT:
		var overhead: TrajectoryStep = _smash_step(
			trajectory, adjust_speed, _pending_stroke != null and _pending_stroke.is_smash()
		)
		if overhead:
			return overhead
	var step: TrajectoryStep = _closest_playable_step(trajectory)
	if step and step.is_in_net_zone() and step.is_volley_contact() and not step.is_smash_contact():
		var intercept: TrajectoryStep = _volley_intercept_step(trajectory, adjust_speed)
		return intercept if intercept else step
	if not _meeting.window:
		return step
	if _reads:
		var stance_step: TrajectoryStep = _stance_step(trajectory)
		return stance_step if stance_step else step
	var closest_contact: TrajectoryStep = null
	var closest_distance: float = INF
	for candidate in _meeting.window.steps_in(trajectory):
		if candidate.point.y > MAX_GROUNDSTROKE_HEIGHT:
			continue
		var distance: float = absf(ideal_position_for_step(candidate).z - player.global_position.z)
		if distance < closest_distance:
			closest_contact = candidate
			closest_distance = distance
	return closest_contact if closest_contact else step


## Timing quality in [0, 1] of releasing the stroke button `seconds_to_contact` before contact.
## Taking the ball earlier narrows the perfect window, taking it later widens it; a drop shot
## narrows it too.
func _shot_timing_quality(seconds_to_contact: float) -> float:
	var window: float = PERFECT_TIMING_WINDOW
	if _stroke_action == InputDevice.Action.DROP_SHOT:
		window *= SHOT_RISK.drop_timing_window
	if _pending_stroke:
		window *= lerpf(
			1.0, EARLY_CONTACT_TIMING_WINDOW, ContactWindow.early_share(_pending_stroke.earliness)
		)
		window *= lerpf(
			1.0, LATE_CONTACT_TIMING_WINDOW, ContactWindow.late_share(_pending_stroke.earliness)
		)
	return ShotTiming.quality(player, seconds_to_contact, window, EARLIEST_TIMING)


## Timing quality the shot gets at contact: the release timing, or the worst while held.
func _effective_shot_quality() -> float:
	var quality: float = _timing_quality if _timed else 0.0
	return maxf(quality, VOLLEY_MIN_TIMING) if _is_punched() else quality


## Whether the shot is a volley the player pressed a button for, and no smash.
func _is_punched() -> bool:
	return (
		_mode == Mode.SHOT
		and _is_volley_shot
		and _pending_stroke != null
		and not _pending_stroke.is_smash()
	)


## Timing quality shown by the aim marker: the release timing, or while the button is held
## the timing a release right now would give.
func _displayed_shot_quality() -> float:
	if _is_read_shot():
		return _read.quality()
	if _timed:
		return _effective_shot_quality()
	var quality: float = _shot_timing_quality(player.get_seconds_to_contact())
	return maxf(quality, VOLLEY_MIN_TIMING) if _is_punched() else quality


## Landing spread of the current rally shot timed `quality` (see ShotRisk): where it is met (the
## player's position until the ball comes in), the incoming ball, the player's run and charge.
func _shot_spread(quality: float) -> ShotRisk.Spread:
	return SHOT_RISK.spread(_describe_shot(quality))


func _describe_shot(quality: float) -> ShotRisk.Shot:
	var shot := ShotRisk.Shot.new()
	shot.forward = -player.global_basis.z
	shot.right = player.global_basis.x
	shot.is_left_handed = player.player_data.is_left_handed()
	shot.contact = player.global_position
	shot.is_drop = _stroke_action == InputDevice.Action.DROP_SHOT
	if _pending_stroke:
		shot.contact = _pending_stroke.step.point
		shot.is_forehand = _pending_stroke.is_forehand()
		shot.earliness = _pending_stroke.earliness
	shot.target = _aiming_at
	shot.player_velocity = player.velocity
	if is_instance_valid(player.ball):
		shot.incoming_velocity = player.ball.velocity
		shot.incoming_topspin = player.ball.spin.y
	shot.timing = quality
	# A volley has no backswing to charge: it spreads like a rally ball.
	shot.charge = 0.5 if _is_volley_shot else _charge01()
	shot.skill = _shot_skill
	return shot


## Points a rally stroke at the current aim with its landing error, net clearance, speed and
## attack pace by timing. Still holding the button at contact (or a reflex block) plays a weak,
## shorter ball the aimed way.
func _apply_shot_timing(stroke: Stroke) -> void:
	if _reads and _mode == Mode.SHOT:
		stroke.choice = _read.choice
		if not stroke.is_volley() and not stroke.is_drop():
			var shot: ShotRisk.Shot = _describe_shot(1.0)
			shot.contact = stroke.step.point
			shot.is_forehand = stroke.is_forehand()
			shot.earliness = stroke.earliness
			_spread = _read.apply(
				player,
				stroke,
				shot,
				_base_stroke_power,
				_base_attack_power,
				_base_stroke_spin,
				_error_direction,
				_net_error
			)
			return
	else:
		stroke.choice = ReadShot.choice_of_charge(_charge01())
	var quality: float = _effective_shot_quality()
	stroke.stroke_spin = (
		_base_stroke_spin * ShotTiming.effect(quality, TIMING_SPIN, TIMING_SPIN_PERFECT)
	)
	if not _timed and not _is_punched():
		_apply_late_shot(stroke)
		return

	_spread = _shot_spread(quality)
	var error: Vector2 = _error_direction * Vector2(_spread.lateral, _spread.depth)
	var across: Vector3 = Vector3.UP.cross(_spread.along)
	stroke.intended_stroke_target = _aiming_at
	stroke.stroke_target = _aiming_at + across * error.x + _spread.along * error.y
	stroke.stroke_power = _base_stroke_power * ShotTiming.effect(quality, TIMING_SPEED, 1.0)
	stroke.attack_power = _base_attack_power * ShotTiming.effect(quality, TIMING_ATTACK, 1.0)
	var safe_clearance: float = 0.0
	if not stroke.is_volley() and not stroke.is_drop():
		safe_clearance = SHOT_RISK.extra_net_clearance(_charge01())
	stroke.net_clearance = Player.STROKE_NET_CLEARANCE + safe_clearance - _spread.net * _net_error
	stroke.disguise_time = 0.0
	if stroke.is_drop():
		stroke.disguise_time = SHOT_RISK.disguise_time(_shot_skill, quality)


## Plays the weak, shorter ball of a late shot or a reflex block, scattered around its target.
func _apply_late_shot(stroke: Stroke) -> void:
	_spread = null
	var radius: float = REFLEX_ERROR_RADIUS if _mode == Mode.REFLEX else LATE_SHOT_ERROR_RADIUS
	var error: Vector2 = _error_direction * radius
	stroke.intended_stroke_target = _late_shot_target()
	stroke.stroke_target = stroke.intended_stroke_target + Vector3(error.x, 0.0, error.y)
	var distance: float = absf(stroke.stroke_target.z - stroke.step.point.z)
	stroke.stroke_power = minf(_base_stroke_power, distance / _late_flight_time)
	stroke.attack_power = 0.0
	stroke.net_clearance = Player.STROKE_NET_CLEARANCE
	stroke.disguise_time = 0.0


## Target of a late shot: the aimed way, less wide and shorter (never deeper than the aim).
func _late_shot_target() -> Vector3:
	var depth: float = minf(
		lerpf(LATE_SHOT_DEPTH.x, LATE_SHOT_DEPTH.y, (_aim.value.y + 1.0) * 0.5), absf(_aiming_at.z)
	)
	var target: Vector3 = _aiming_at * Vector3(LATE_SHOT_LATERAL_FACTOR, 0.0, 0.0)
	target.z = depth * signf(_aiming_at.z)
	return target


## Builds the rally stroke for the given contact step, forehand or backhand by ball side (kept
## for a ball near the middle, see SIDE_SWITCH_MARGIN).
## A ball taken before the bounce is volleyed (a drop shot becomes a drop volley).
func _build_rally_stroke(step: TrajectoryStep) -> Stroke:
	var to_ball: Vector3 = step.point - player.global_position
	var side: float = to_ball.dot(player.model.forehand_direction())
	if _forehand_side == null or absf(side) > SIDE_SWITCH_MARGIN:
		_forehand_side = side > 0.0
	var stroke: Stroke = STROKES.create_rally_stroke(player, step, _stroke_action, _forehand_side)
	_is_volley_shot = stroke.is_volley()
	if _meeting.window and not _is_volley_shot:
		stroke.earliness = _meeting.window.earliness_of(step)

	var stamina: float = player.get_stamina_ratio()
	if stroke.is_drop():
		_shot_skill = player.stats.spin_control01(stroke.stroke_type, stamina)
	elif _is_volley_shot:
		_shot_skill = player.stats.rally_precision01(stamina, player.is_returning_serve(), true)
	else:
		_shot_skill = player.stats.side_precision01(
			stamina, player.is_returning_serve(), not _forehand_side
		)
	# A volley has no backswing to charge.
	if not _is_volley_shot:
		stroke.attack_power *= _charge01()
	if stroke.is_lob():
		stroke.apex_height = lerpf(GameConstants.LOB_APEX.x, GameConstants.LOB_APEX.y, _charge01())
		stroke.stroke_spin.y = lerpf(
			GameConstants.LOB_SPIN.x, GameConstants.LOB_SPIN.y, _charge01()
		)
	stroke.intended_stroke_power = stroke.stroke_power
	_base_stroke_power = stroke.stroke_power
	_base_attack_power = stroke.attack_power
	_base_stroke_spin = stroke.stroke_spin
	_apply_shot_timing(stroke)
	return stroke


## Serve
##########


func _begin_serve_aim(action: InputDevice.Action) -> void:
	_mode = Mode.SERVE_AIM
	_serve_action = action
	match action:
		InputDevice.Action.SLICE:
			_serve_type = HumanStrokes.ServeType.SLICE
		InputDevice.Action.DROP_SHOT:
			_serve_type = HumanStrokes.ServeType.KICK
		_:
			_serve_type = HumanStrokes.ServeType.FLAT
	player.cancel_movement()
	if _reads:
		_aim.begin_flick(_get_direction())


func _update_serve_aim(delta: float) -> void:
	if _reads:
		_flick_aim()
	else:
		_update_aim(delta)
	_aiming_at = _serve_aim_target()
	if _device.is_action_held(_serve_action):
		return

	# Releasing the serve button tosses the ball.
	_timed = false
	_read.choice = ReadShot.held_choice(_device)
	_draw_error_direction()
	_pending_stroke = _build_serve_stroke()
	_mode = Mode.SERVE_SWING


func _update_serve_swing(delta: float) -> void:
	if _reads:
		_flick_aim()
		_aiming_at = _serve_aim_target()
		_apply_serve_timing(_pending_stroke)
		return
	# Aiming by zones keeps the zone held at the toss.
	if _device.get_aim_mode() != InputDevice.AimMode.ZONES:
		_update_aim(delta)
	_aiming_at = _serve_aim_target()
	if not _timed and _just_pressed_action() >= 0:
		_timed = true
		_timing_quality = _serve_timing_quality(player.get_seconds_to_contact())
	_apply_serve_timing(_pending_stroke)


## Timing quality in [0, 1] of pressing `seconds_to_contact` before the serve contact.
func _serve_timing_quality(seconds_to_contact: float) -> float:
	return ShotTiming.quality(
		player, seconds_to_contact, SERVE_PERFECT_WINDOW, SERVE_EARLIEST_TIMING
	)


func _displayed_serve_quality() -> float:
	if _reads:
		return 1.0
	if _timed:
		return _timing_quality
	return _serve_timing_quality(player.get_seconds_to_contact())


func _serve_error_radius(quality: float) -> float:
	var precision: float = player.stats.serve_accuracy01(player.get_stamina_ratio())
	if _reads:
		return _read.serve_radius(precision)
	var radius: float = ShotTiming.effect(quality, SERVE_ERROR_RADIUS, SERVE_ERROR_RADIUS_PERFECT)
	return radius * lerpf(1.25, 0.75, precision)


## Points the serve at the current aim with its landing error and speed by timing.
func _apply_serve_timing(stroke: Stroke) -> void:
	stroke.intended_stroke_target = _aiming_at
	if _reads:
		var precision: float = player.stats.serve_accuracy01(player.get_stamina_ratio())
		_read.apply_serve(
			stroke, _aiming_at, _base_stroke_power, precision, _error_direction, _net_error
		)
		return
	var quality: float = _timing_quality if _timed else 0.0
	var error: Vector2 = _error_direction * _serve_error_radius(quality)
	stroke.stroke_target = _aiming_at + Vector3(error.x, 0.0, error.y)
	stroke.stroke_power = _base_stroke_power * ShotTiming.effect(quality, SERVE_TIMING_SPEED, 1.0)
	stroke.stroke_spin = (
		_base_stroke_spin * ShotTiming.effect(quality, TIMING_SPIN, TIMING_SPIN_PERFECT)
	)


func _build_serve_stroke() -> Stroke:
	var stroke: Stroke = STROKES.create_serve(player, _serve_type)
	_base_stroke_power = stroke.stroke_power
	_base_stroke_spin = stroke.stroke_spin
	_apply_serve_timing(stroke)
	return stroke


## Shared
###########


## Moves the aim the way the device aims.
func _update_aim(delta: float) -> void:
	var pointer_motion: Vector2 = ShotAim.screen_to_player(
		player, view_camera, _device.get_pointer_motion()
	)
	_aim.update(_device.get_aim_mode(), _get_direction(), pointer_motion, delta)


func _enter_free_mode() -> void:
	if _mode != Mode.FREE:
		player.cancel_movement()
	_mode = Mode.FREE
	_pending_stroke = null
	_charging = false
	_charge_time = 0.0


## Device direction relative to this player (x = right, y = forward).
func _get_direction() -> Vector2:
	return ShotAim.screen_to_player(player, view_camera, _device.get_direction())


## Converts a direction relative to this player (x = right, y = forward) into a world direction.
func _to_world(direction: Vector2) -> Vector3:
	var right: Vector3 = player.global_basis.x
	var forward: Vector3 = -player.global_basis.z
	var world: Vector3 = right * direction.x + forward * direction.y
	world.y = 0.0
	return world


## Rally target in the opponent's court for the current aim (see ShotAim.rally_target).
func _rally_aim_target() -> Vector3:
	var contact_height: float = _pending_stroke.step.point.y if _pending_stroke else 0.0
	var is_drop: bool = _stroke_action == InputDevice.Action.DROP_SHOT
	if _stroke_action == InputDevice.Action.LOB and not _is_volley_shot:
		return _aim.lob_target(player)
	return _aim.rally_target(player, is_drop, _is_volley_shot, contact_height)


func _serve_aim_target() -> Vector3:
	return _aim.serve_target(player, _serve_side)


func _on_player_ball_hit() -> void:
	_show_shot_rating()
	_cover_court.call_deferred(player.queued_stroke.stroke_target)
	_meeting.clear()
	if _mode == Mode.SHOT or _mode == Mode.REFLEX:
		_enter_free_mode()
	_aim.reset()
	# A clean hit is short and crisp, a strained one dull and long.
	var strain: float = player.queued_stroke.strain
	_device.vibrate(lerpf(0.3, 0.9, strain), lerpf(0.6, 0.1, strain), lerpf(0.08, 0.22, strain))


## Shows how good the shot was, or how and why it misses (see ShotFeedback).
func _show_shot_rating() -> void:
	var kind: ShotFeedback.Kind = ShotFeedback.Kind.SHOT
	if _mode == Mode.SERVE_SWING:
		kind = ShotFeedback.Kind.SERVE
	elif _mode == Mode.REFLEX:
		kind = ShotFeedback.Kind.REFLEX
	var quality: Variant = _timing_quality if _timed else null
	if _is_read_shot():
		quality = _read.quality()
	elif _reads and kind == ShotFeedback.Kind.SERVE:
		var missed_by: float = _error_direction.length() * _serve_error_radius(1.0)
		quality = 1.0 if missed_by <= ReadShot.PERFECT_SERVE else 0.8
	elif _is_punched():
		quality = _effective_shot_quality()
	ShotFeedback.show(player, kind, quality, _spread)
