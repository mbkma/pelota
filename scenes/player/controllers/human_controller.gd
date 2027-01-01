## Human player controller: maps one InputDevice to movement, aiming and strokes.
##
## Rally: while the opponent's ball comes in, the player runs to it on its own. The direction says
## how to take it: forward steps in and takes it on the rise, back gives ground, to the side runs
## there (sooner than the player would start on its own). Pressing a stroke button takes the racket
## back: the longer it is held, the harder the ball is hit. Letting go as the racket comes forward,
## shortly before contact, times the shot. Meanwhile the direction or the mouse aims it (see
## ShotAim), until the racket meets the ball. What comes of it is worked out by HumanShot, and how
## much of it the ball allows by BallLimits.
## Changing one's mind: another stroke button pressed while one is held changes the stroke and keeps
## the load; a button pressed again after it was let go loads anew, until the racket swings.
## Reflex: a player who meets the ball without pressing a stroke button blocks it back weakly.
## Pressing one before the swing turns it into a proper shot.
## On its own: without a direction the player covers the court after its shot until the opponent
## hits (any direction takes over at once), and after a point (see PlaySession.locks_input).
## Without one a player around the service line closes in to the net after its shot.
## Serve: before the serve the direction slides the server along the baseline. Holding a serve
## button picks the serve (STRIKE flat, SLICE slice, DROP_SHOT kick), locks the server in place and
## loads the pace, the direction aims inside the service box. Letting go tosses the ball; pressing
## any stroke button as the racket meets the ball times the serve.
## Directions follow the screen: up on the stick points up in the camera view this player is
## seen through, whichever end of the court the player is on.
## A ball taken out of the air is volleyed; in the net zone the player steps in to cut it off
## before the bounce. A volley is a short punch: the load adds to the incoming pace it sends back,
## most on a ball above the net. The drop shot button plays a drop volley. A lob goes high over a
## player at the net: a tapped one very high, to win time, a loaded one low and with topspin, to win
## the point. The topspin button smashes a ball dropping from high up that the player gets under in
## time.
class_name HumanController
extends Controller

enum Mode {
	## The player gets to the ball, or the direction moves it.
	FREE,
	## A stroke button was pressed: the player runs to the ball, the direction aims.
	SHOT,
	## Waiting to serve: the direction slides the server along the baseline.
	SERVE_READY,
	## Serve button held: server locked, the direction aims into the service box.
	SERVE_AIM,
	## Serve button let go: toss and swing; a press near contact times the serve.
	SERVE_SWING,
	## No stroke button pressed but the ball comes within reach: a reflex block, the direction
	## still moves the player.
	REFLEX,
}

## Pace and spin of the rally strokes and serves (editable in the inspector).
const STROKES: HumanStrokes = preload("res://scenes/player/controllers/human_strokes.tres")
## A shot keeps its side (forehand or backhand) until the ball passes this far (m) on the other
## side of the player: switching sides starts the swing anew.
const SIDE_SWITCH_MARGIN: float = 0.3
## Seconds it takes the player to start for the ball on its own: whoever reads the shot and
## pushes the direction is faster.
const REACTION_TIME: float = 0.2
## Share of a full direction that steps in, gives ground or runs sideways
const PUSH: float = 0.5
## Reflex: a ball the player can reach without a stroke button pressed is blocked back once the
## contact is REFLEX_LEAD_TIME (s) away and the player will be within REFLEX_REACH (m) of where it
## should stand to meet it.
const REFLEX_LEAD_TIME: float = 0.5
const REFLEX_REACH: float = 0.6
## A blocked ball goes the aimed way, but less wide (BLOCK_LATERAL_FACTOR of the aim's distance from
## the middle) and shorter: BLOCK_DEPTH (m from the net, for the shortest and the deepest aim),
## within BLOCK_ERROR_RADIUS (m). Its speed follows from a flight time (s, without air drag) drawn
## per shot, about that of a rally ball, so it comes at ~70-90 km/h without looping up.
const BLOCK_LATERAL_FACTOR: float = 0.75
const BLOCK_DEPTH: Vector2 = Vector2(5.0, 8.0)
const BLOCK_ERROR_RADIUS: float = 1.6
const BLOCK_FLIGHT_TIME: Vector2 = Vector2(0.75, 0.95)
## A button pressed longer than this (s) before the serve meets the ball does not time it yet.
const SERVE_PRESS_TIME: float = 0.5

## Camera this player is seen through when it is not the viewport's current camera
## (split screen).
var view_camera: Camera3D
var _device: InputDevice
var _mode: Mode = Mode.FREE

## The shot or serve being played
var _shot := HumanShot.new()
## Stroke button pressed since the player last hit the ball and held since, -1 for none
var _held_action: int = -1
## Aim within the current target area
var _aim := ShotAim.new()
## World position of the aim, derived from _aim.
var _aiming_at: Vector3 = Vector3.ZERO
## Sign of the server's x position, i.e. which half of the baseline it serves from.
var _serve_side: float = 1.0
var _serve_type: HumanStrokes.ServeType = HumanStrokes.ServeType.FLAT
## Whether the serve being swung was timed by pressing a button
var _is_serve_timed: bool = false

## Stroke handed to the player (queued by the controller, executed by the player).
var _pending_stroke: Stroke = null
## Speed, attack pace and spin of the current shot or serve before HumanShot changes them
var _base_speed: float = 0.0
var _base_attack: float = 0.0
var _base_spin: Vector3 = Vector3.ZERO
## Skill in [0, 1] of the current rally shot: precision (shot control, return and volley skill),
## touch for a drop shot.
var _skill: float = 0.5
## Landing spread the current rally shot got (see ShotRisk); null for a reflex block
var _spread: ShotRisk.Spread = null
## Landing error (m) and flight time (s) of a reflex block, drawn once per block
var _block_error := Vector2.ZERO
var _block_flight_time: float = 0.0

## Whether the current shot is played on the forehand side; null until its side is picked.
var _forehand_side: Variant = null
## Whether the current shot meets the ball out of the air (it then aims like a volley).
var _is_volley_shot: bool = false
## Where to meet the opponent's ball, placed once it comes in
var _meeting := BallMeeting.new()
## Seconds the ball has been coming in
var _seconds_incoming: float = 0.0
## How early to take it (see ContactWindow)
var _stance: float = ContactWindow.STANDARD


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
	_device.is_muted = OnlinePlay.is_menu_open or player.session.locks_input(player)
	_device.poll()
	var is_incoming: bool = _meeting.is_incoming(player)
	_seconds_incoming = _seconds_incoming + delta if is_incoming else 0.0
	if is_incoming:
		_meeting.place(self)
	_follow_buttons()

	match _mode:
		Mode.FREE:
			_take_stance()
			# A button held since a little before the opponent hit counts from now on.
			if is_incoming and _held_action >= 0:
				_begin_shot(_held_action)
			elif _reflex_step():
				_begin_reflex()
		Mode.SHOT:
			_update_shot(delta)
		Mode.REFLEX:
			_update_reflex()
		Mode.SERVE_READY:
			var action: int = just_pressed_action()
			if action >= 0:
				_begin_serve_aim(action)
		Mode.SERVE_AIM:
			_update_serve_aim(delta)
		Mode.SERVE_SWING:
			_update_serve_swing()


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
			if _runs_to_ball():
				return _footwork()
			return _guided_direction(_to_world(get_direction()), _meeting.is_incoming(player))
		Mode.SHOT:
			return player.compute_move_dir()
		Mode.SERVE_READY:
			return _serve_slide_direction(get_direction().x, _serve_side)
	return Vector3.ZERO


## Whether the player gets into position by itself.
func _runs_to_ball() -> bool:
	return (
		_mode == Mode.FREE
		and not is_strolling()
		and errand == null
		and _meeting.is_incoming(player)
		and _meeting.position != null
	)


## The way to the ball: running sideways is up to the human, otherwise the player goes to where its
## stance takes the ball.
func _footwork() -> Vector3:
	var direction: Vector2 = get_direction()
	var runs_sideways: bool = absf(direction.x) >= PUSH and absf(direction.x) > absf(direction.y)
	if runs_sideways or _seconds_incoming < REACTION_TIME:
		return _guided_direction(_to_world(direction), true)
	var spot: Vector3 = _meeting.position
	if not _meeting.position_range.is_empty():
		var step: TrajectoryStep = _stance_step(player.ball.predict_trajectory())
		if step:
			spot = ideal_position_for_step(step)
	player.request_move_to(spot)
	return player.compute_move_dir()


## Takes the stance the direction asks for.
func _take_stance() -> void:
	var direction: Vector2 = get_direction()
	_stance = ContactWindow.STANDARD
	if absf(direction.y) >= PUSH and absf(direction.y) > absf(direction.x):
		_stance = 1.0 if direction.y > 0.0 else 0.0


func _stance_step(trajectory: Array[TrajectoryStep]) -> TrajectoryStep:
	return groundstroke_contact_step(trajectory, _meeting.window, _stance)


func get_stroke() -> Stroke:
	return _pending_stroke


func get_expected_stroke() -> Stroke:
	var in_rally: bool = _mode in [Mode.FREE, Mode.REFLEX, Mode.SHOT]
	if not in_rally or player.is_playing_out() or _seconds_incoming < REACTION_TIME:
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
			if _spread:
				return Vector2(_spread.lateral, _spread.depth)
		Mode.SERVE_READY, Mode.SERVE_AIM, Mode.SERVE_SWING:
			return Vector2.ONE * _shot.serve_radius(_serve_precision())
	return Vector2.ONE * BallAimMarker.DEFAULT_RADIUS


## While a button is to be let go (or pressed, for the serve) the indicator shows the timing that
## would give right now, then the one the stroke got.
func get_stroke_indicator_quality() -> Variant:
	if player.is_playing_out():
		return null
	match _mode:
		Mode.FREE, Mode.REFLEX:
			# A reflex only comes for an incoming ball.
			return 0.0 if _meeting.is_incoming(player) else null
		Mode.SHOT, Mode.SERVE_SWING:
			return _shot.timing_quality()
		Mode.SERVE_AIM:
			return 0.0
	return null


func get_stroke_indicator_load() -> float:
	return _shot.load01() if _mode in [Mode.SHOT, Mode.SERVE_AIM, Mode.SERVE_SWING] else 0.0


func get_planned_shot() -> Stroke:
	match _mode:
		Mode.SHOT:
			# During the swing the player holds the stroke.
			var is_swinging: bool = player.get_current_state() == PlayerStateMachine.State.STROKING
			var stroke: Stroke = player.queued_stroke if is_swinging else _pending_stroke
			return _shot.planned(stroke) if stroke else null
		Mode.SERVE_AIM:
			var serve: Stroke = STROKES.create_serve(player, _serve_type)
			_shot.apply_serve(serve, _aiming_at, serve.stroke_power, _serve_precision())
			return _shot.planned(serve)
		Mode.SERVE_SWING:
			return _shot.planned(_pending_stroke)
	return null


func get_planned_quality() -> float:
	match _mode:
		Mode.SHOT:
			return _shot.quality(_pending_stroke) if _pending_stroke else 0.0
		Mode.SERVE_AIM:
			return _shot.serve_safety(_serve_precision())
		Mode.SERVE_SWING:
			return minf(_shot.serve_safety(_serve_precision()), _shot.timing_quality())
	return 0.0


func is_aim_marker_highlighted() -> bool:
	return _mode in [Mode.SHOT, Mode.SERVE_SWING] and _shot.timing_quality() >= 1.0


## Returns the stroke button pressed this frame, or -1.
func just_pressed_action() -> int:
	for action in InputDevice.Action.values():
		if _device.is_action_just_pressed(action):
			return action
	return -1


func _follow_buttons() -> void:
	var pressed: int = just_pressed_action()
	if pressed >= 0:
		_held_action = pressed
	elif _held_action >= 0 and not _device.is_action_held(_held_action):
		_held_action = -1


## Rally
##########


func _begin_shot(action: InputDevice.Action) -> void:
	_mode = Mode.SHOT
	_is_volley_shot = false
	_forehand_side = null
	_spread = null
	_shot.is_loading = false
	_shot.press(action)
	_aim.begin_flick(_device.get_aim_mode(), get_direction(), true)
	_aiming_at = _rally_aim_target()


## Starts a reflex block (see Mode.REFLEX).
func _begin_reflex() -> void:
	_mode = Mode.REFLEX
	_is_volley_shot = false
	_forehand_side = null
	_spread = null
	_shot.action = InputDevice.Action.STRIKE
	_block_error = Vector2.from_angle(randf() * TAU) * sqrt(randf()) * BLOCK_ERROR_RADIUS
	_block_flight_time = randf_range(BLOCK_FLIGHT_TIME.x, BLOCK_FLIGHT_TIME.y)
	_aim.begin_flick(_device.get_aim_mode(), get_direction(), true)
	_aiming_at = _rally_aim_target()


## Plays the reflex block for the ball within reach, or drops it once the player moved away from
## the ball. A stroke button pressed before the swing turns it into a proper shot.
func _update_reflex() -> void:
	if player.get_current_state() == PlayerStateMachine.State.STROKING:
		return
	if _held_action >= 0:
		_begin_shot(_held_action)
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


func _update_shot(delta: float) -> void:
	var is_swinging: bool = player.get_current_state() == PlayerStateMachine.State.STROKING
	var step: TrajectoryStep = null
	if not is_swinging and _meeting.is_incoming(player):
		step = _shot_contact_step()
	var pressed: int = just_pressed_action()
	if pressed >= 0 and not is_swinging:
		_shot.press(pressed)
	var was_loading: bool = _shot.is_loading
	_shot.hold(_device, delta)
	if was_loading:
		# As long as the button is held, the timing is the one letting go now would give.
		_shot.time(player, _seconds_to_contact(step))
	_shot.guide(_aim)
	_flick_aim()
	_aiming_at = _rally_aim_target()

	# During the swing the stroke still follows aim, load and timing until the racket meets the ball.
	if is_swinging:
		if player.queued_stroke:
			_apply_shot(player.queued_stroke)
		return
	if not _meeting.is_incoming(player):
		# Let go before the ball came, or the ball got past the player.
		if not _shot.is_loading or _meeting.has_passed(player):
			_enter_free_mode()
		return
	if step:
		_pending_stroke = _build_rally_stroke(step)
		move_to_contact(step, _pending_stroke)


## Seconds until the racket meets the ball, for a shot not swung yet where it is met at `step`
func _seconds_to_contact(step: TrajectoryStep) -> float:
	var seconds: float = player.get_seconds_to_contact()
	return step.time if seconds == INF and step else seconds


func _flick_aim() -> void:
	var pointer_motion: Vector2 = ShotAim.screen_to_player(
		player, view_camera, _device.get_pointer_motion()
	)
	_aim.flick(_device.get_aim_mode(), get_direction(), pointer_motion)


## Where the shot meets the ball: in the net zone the player steps in and volleys it before the
## bounce; otherwise where its stance takes it. A ball that does not bounce on this side, or is
## past the window, is met where it passes the player.
func _shot_contact_step() -> TrajectoryStep:
	var trajectory: Array[TrajectoryStep] = player.ball.predict_trajectory()
	if _shot.action == InputDevice.Action.STRIKE and _mode == Mode.SHOT:
		var overhead: TrajectoryStep = _smash_step(
			trajectory, 1.0, _pending_stroke != null and _pending_stroke.is_smash()
		)
		if overhead:
			return overhead
	var step: TrajectoryStep = _closest_playable_step(trajectory)
	if step and step.is_in_net_zone() and step.is_volley_contact() and not step.is_smash_contact():
		var intercept: TrajectoryStep = _volley_intercept_step(trajectory, 1.0)
		return intercept if intercept else step
	if not _meeting.window:
		return step
	var stance_step: TrajectoryStep = _stance_step(trajectory)
	return stance_step if stance_step else step


func _describe_shot(stroke: Stroke) -> ShotRisk.Shot:
	var shot := ShotRisk.Shot.new()
	shot.forward = -player.global_basis.z
	shot.right = player.global_basis.x
	shot.is_left_handed = player.player_data.is_left_handed()
	shot.contact = stroke.step.point
	shot.is_forehand = stroke.is_forehand()
	shot.earliness = stroke.earliness
	shot.is_drop = stroke.is_drop()
	shot.target = _aiming_at
	shot.player_velocity = player.velocity
	if is_instance_valid(player.ball):
		shot.incoming_velocity = player.ball.velocity
		shot.incoming_topspin = player.ball.spin.y
	shot.skill = _skill
	return shot


## Points a rally stroke at the current aim, as hard, high and well timed as it is played.
func _apply_shot(stroke: Stroke) -> void:
	var shot: ShotRisk.Shot = _describe_shot(stroke)
	if stroke.is_volley() or stroke.is_drop():
		_spread = _shot.apply_touch(stroke, shot, _base_speed, _base_attack, _base_spin)
	else:
		_spread = _shot.apply(player, stroke, shot, _base_speed, _base_attack, _base_spin)


## Blocks the ball back: weak, the aimed way, but less wide and never deeper than the aim.
func _apply_block(stroke: Stroke) -> void:
	var depth: float = lerpf(BLOCK_DEPTH.x, BLOCK_DEPTH.y, (_aim.value.y + 1.0) * 0.5)
	depth = minf(depth, absf(_aiming_at.z))
	stroke.is_blocked = true
	stroke.choice = Stroke.Choice.HIGH
	stroke.intended_stroke_target = Vector3(
		_aiming_at.x * BLOCK_LATERAL_FACTOR, 0.0, depth * signf(_aiming_at.z)
	)
	stroke.stroke_target = (
		stroke.intended_stroke_target + Vector3(_block_error.x, 0.0, _block_error.y)
	)
	var distance: float = absf(stroke.stroke_target.z - stroke.step.point.z)
	stroke.stroke_power = minf(stroke.stroke_power, distance / _block_flight_time)
	stroke.attack_power = 0.0


## Builds the rally stroke for the given contact step, forehand or backhand by ball side (kept
## for a ball near the middle, see SIDE_SWITCH_MARGIN). One taken before the bounce is volleyed.
func _build_rally_stroke(step: TrajectoryStep) -> Stroke:
	var to_ball: Vector3 = step.point - player.global_position
	var side: float = to_ball.dot(player.model.forehand_direction())
	if _forehand_side == null or absf(side) > SIDE_SWITCH_MARGIN:
		_forehand_side = side > 0.0
	var stroke: Stroke = STROKES.create_rally_stroke(player, step, _shot.action, _forehand_side)
	_is_volley_shot = stroke.is_volley()
	if _meeting.window and not _is_volley_shot:
		stroke.earliness = _meeting.window.earliness_of(step)
	stroke.intended_stroke_power = stroke.stroke_power
	# A block needs them, too: a button pressed as it is swung turns it into a proper shot.
	_skill = _skill_for(stroke)
	_base_speed = stroke.stroke_power
	_base_attack = stroke.attack_power
	_base_spin = stroke.stroke_spin
	if _mode == Mode.REFLEX:
		_apply_block(stroke)
	else:
		_apply_shot(stroke)
	return stroke


func _skill_for(stroke: Stroke) -> float:
	var stamina: float = player.get_stamina_ratio()
	if stroke.is_drop():
		return player.stats.spin_control01(stroke.stroke_type, stamina)
	if stroke.is_volley():
		return player.stats.rally_precision01(stamina, player.is_returning_serve(), true)
	return player.stats.side_precision01(
		stamina, player.is_returning_serve(), not stroke.is_forehand()
	)


## Serve
##########


func _begin_serve_aim(action: InputDevice.Action) -> void:
	_mode = Mode.SERVE_AIM
	match action:
		InputDevice.Action.SLICE:
			_serve_type = HumanStrokes.ServeType.SLICE
		InputDevice.Action.DROP_SHOT:
			_serve_type = HumanStrokes.ServeType.KICK
		_:
			_serve_type = HumanStrokes.ServeType.FLAT
	player.cancel_movement()
	_shot.is_loading = false
	_shot.press(action)
	_aim.begin_flick(_device.get_aim_mode(), get_direction(), false)


func _update_serve_aim(delta: float) -> void:
	_flick_aim()
	_aiming_at = _serve_aim_target()
	if not _shot.hold(_device, delta):
		return

	# Letting go of the serve button tosses the ball.
	_is_serve_timed = false
	_pending_stroke = STROKES.create_serve(player, _serve_type)
	_base_speed = _pending_stroke.stroke_power
	_shot.time(player, INF)
	_apply_serve(_pending_stroke)
	_mode = Mode.SERVE_SWING


func _update_serve_swing() -> void:
	_flick_aim()
	_aiming_at = _serve_aim_target()
	if not _is_serve_timed:
		var seconds: float = player.get_seconds_to_contact()
		_shot.time(player, seconds)
		_is_serve_timed = just_pressed_action() >= 0 and seconds < SERVE_PRESS_TIME
	_apply_serve(_pending_stroke)


func _apply_serve(stroke: Stroke) -> void:
	_shot.apply_serve(stroke, _aiming_at, _base_speed, _serve_precision())


func _serve_precision() -> float:
	return player.stats.serve_accuracy01(player.get_stamina_ratio())


## Shared
###########


func _enter_free_mode() -> void:
	if _mode != Mode.FREE:
		player.cancel_movement()
	_mode = Mode.FREE
	_pending_stroke = null
	_shot.is_loading = false


## Device direction relative to this player (x = right, y = forward).
func get_direction() -> Vector2:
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
	var is_drop: bool = _shot.action == InputDevice.Action.DROP_SHOT
	if _shot.action == InputDevice.Action.LOB and not _is_volley_shot:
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
	# A button still held belongs to this shot.
	_held_action = -1
	# A clean hit is short and crisp, a strained or mistimed one dull and long.
	var stroke: Stroke = player.queued_stroke
	var strain: float = maxf(stroke.strain, absf(stroke.timing))
	_device.vibrate(lerpf(0.3, 0.9, strain), lerpf(0.6, 0.1, strain), lerpf(0.08, 0.22, strain))


## Shows how good the shot was, or how and why it misses (see ShotFeedback).
func _show_shot_rating() -> void:
	var stroke: Stroke = player.queued_stroke
	match _mode:
		Mode.SERVE_SWING:
			var quality: float = _shot.serve_quality(_serve_precision())
			ShotFeedback.show(player, ShotFeedback.Kind.SERVE, quality, _shot.timing, null)
		Mode.REFLEX:
			ShotFeedback.show(player, ShotFeedback.Kind.REFLEX, 0.0, 0.0, null)
		_:
			ShotFeedback.show(
				player, ShotFeedback.Kind.SHOT, _shot.quality(stroke), _shot.timing, _spread
			)
