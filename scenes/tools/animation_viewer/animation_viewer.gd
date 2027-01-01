## Debug viewer of the player animations (in the main menu of a debug build under Debug, or run the
## scene on its own): plays every animation of the player's AnimationLibrary on the player model
## from beginning to end, with timing and motion stats. Two modes:
## - Clip: the bare clip on the AnimationPlayer, scrubbable, without the game's footwork on top.
## - Game: the way a match plays it. Strokes run on the PlayerAnimator's stroke clock with its
##   fades from and back to locomotion; with game timing, a serve holds the ball, tosses it at its
##   `toss` marker and is timed by the SwingTimer to meet it at `hit`, and any other stroke is
##   timed to meet a ball time_to_contact seconds away. Locomotion clips run through the
##   locomotion blend spaces at their own speed.
## In both modes a gait takes the player over the ground at the clip's speed and cadence: on the
## spot its feet would slide.
## For a clip with a `toss` marker (the serve) the stats suggest its markers as the
## clip moves the racket on the player's body: `hit` where the racket's sweet spot is highest,
## `toss` where the tossing hand first reaches its highest point before that, `swing` at the
## racket drop, the sweet spot's lowest point shortly before `hit`.
## An animation of a player is shown on that player's body, with its racket and hand.
## The list (see AnimationBrowser) has a search. Keys: Ctrl+F searches, Page Up / Page Down go to
## the same stroke of the previous / next player, F marks a favourite, Space pauses, comma and
## period step a frame. Left drag orbits the camera, the wheel zooms, 1/2/3 look from the front, the
## side and above. Escape leaves to the main menu.
## The UI sounds (on the SFX bus) are muted while the viewer runs.
class_name AnimationViewer
extends Node3D

enum Mode { CLIP, GAME }

## Frame rate the clips are authored at, for frame numbers and stepping
const FRAME_RATE: float = 30.0
## Locomotion directions (x = right, y = forward) of the gaits, played at their clip's travel speed
const LOCOMOTION_DIRECTIONS: Dictionary[StringName, Vector2] = {
	&"walk": Vector2(0, 1),
	&"jog": Vector2(0, 1),
	&"run": Vector2(0, 1),
	&"walk_backward": Vector2(0, -1),
	&"run_backward": Vector2(0, -1),
	&"crossover_left": Vector2(-1, 0),
	&"crossover_right": Vector2(1, 0),
	&"shuffle_left": Vector2(-1, 0),
	&"shuffle_right": Vector2(1, 0),
}
## Inputs of the player's AnimationTree that play a gesture begin with this.
const GESTURE_NODE_PREFIX: String = "Gesture_"
## The ball bounces before a serve end with this, and play this often in a row in Game mode.
const BOUNCE_SUFFIX: String = "_bounce"
const BOUNCES: int = 3
## Loops of a player waiting for the ball
const WAITING_ANIMATIONS: Array[StringName] = [
	&"ready", &"return_sway", &"return_twirl", &"return_wide", &"return_tall", &"rally_hop"
]
const TRAVEL_SPEED_META: StringName = &"travel_speed"
const CYCLE_TIME_META: StringName = &"cycle_time"
## Seconds a gait plays before the next animation follows
const LOCOMOTION_PLAY_TIME: float = 3.0
## Seconds to wait after an animation has finished before it repeats or the next one starts
const FINISHED_PAUSE: float = 0.6
## Seconds a tossed ball is kept
const BALL_LIFETIME: float = 3.0
## Frame times (s) the racket speed is measured over; shorter or longer frames (hitches, e.g. while
## loading) only take the racket's position
const SPEED_FRAME_TIME: Vector2 = Vector2(1.0 / 400.0, 1.0 / 15.0)
## Most points kept of the racket and hips trails
const TRAIL_POINTS: int = 600
## Most players named of those who swing a stroke
const SWINGERS_SHOWN: int = 6
## Half size (m) of the ground grid and size of the contact point cross
const GRID_HALF_SIZE: int = 4
const CROSS_SIZE: float = 0.08
## Camera orbit: radians per pixel dragged, zoom factor per wheel step, distance limits (m)
const ORBIT_SPEED: float = 0.008
const ZOOM_STEP: float = 1.1
const DISTANCE_RANGE: Vector2 = Vector2(1.5, 15.0)
const HIPS_BONE: StringName = &"Hips"
## Clips are sampled this often (Hz) for the suggested markers
const SAMPLE_RATE: float = 120.0
## The toss hand counts as at its highest within this distance (m) of it
const TOSS_HEIGHT_TOLERANCE: float = 0.03
## The racket drop is searched for within this time (s) before the hit
const RACKET_DROP_SEARCH_TIME: float = 0.4

## Ball tossed by the serve in Game mode (the player's ball scene)
@export var ball_scene: PackedScene
## Fastest the swing timer plays a swing to meet the ball (see Player.max_stroke_speed)
@export var max_stroke_speed: float = 1.8
## Racket of the model's own body
@export var default_racket: RacketDesign
## Animations without a racket in the hand, as in a match: on the bench, the ball kids', the trophy
@export var without_racket: Array[StringName] = [
	&"sit", &"sit_towel", &"kneel", &"stand_by", &"pick_up", &"lift_trophy"
]
## Those with the racket in the other hand of a right-handed player
@export var racket_in_other_hand: Array[StringName] = [&"handshake"]
@export var grid_color: Color = Color(1, 1, 1, 0.15)
@export var racket_trail_color: Color = Color(1.0, 0.85, 0.2)
@export var hips_trail_color: Color = Color(0.3, 0.8, 1.0)
@export var contact_color: Color = Color(1.0, 0.25, 0.25)

var _mode: Mode = Mode.CLIP
var _entry: AnimationEntry
var _animation: StringName = &""
## The model's own body, and the player shown (null: none in particular)
var _default_body: PackedScene
var _shown_player: PlayerData = null
var _paused: bool = false
## Seconds the current animation has played (Game mode), and since it finished (-1: not yet)
var _play_time: float = 0.0
var _finished_time: float = -1.0
## Clip mode: clip position (s) of the last frame, to notice a looping clip wrapping around
var _last_clip_position: float = 0.0
## Game mode: stroke swung, swing timer, locomotion velocity, seconds the simulated ball of a
## non-serve stroke has left to its contact point (INF: none), tossed ball
var _stroke: StrokeBlend = null
var _swing_timer: SwingTimer
var _locomotion: Vector2 = Vector2.ZERO
var _ball_time_left: float = INF
var _ball: Ball = null
var _ball_age: float = 0.0
## Stats of the current play: when the markers were passed (s played), seconds the stroke clock
## held, the racket sweet spot's last position, speed and top speed, the distance between ball
## and the swing's contact point at `hit` (-1: none; what the game's hit test checks), the hips'
## start position
var _marker_play_times: Dictionary[StringName, float] = {}
var _held_time: float = 0.0
var _last_stroke_time: float = -1.0
var _last_sweet_spot: Vector3
var _racket_speed: float = 0.0
var _peak_racket_speed: float = 0.0
var _hit_distance: float = -1.0
var _hips_start: Vector3
## Whether the next frame only takes the racket's position (after a restart jumped the pose)
var _measure_from_next_frame: bool = true
## Suggested serve markers of the selected animation ({} for none) and its racket's top height
var _suggested_markers: Dictionary[StringName, float] = {}
var _racket_top: Vector2 = Vector2.ZERO
var _racket_trail: PackedVector3Array = PackedVector3Array()
var _hips_trail: PackedVector3Array = PackedVector3Array()
## Camera orbit around the model
var _orbit_yaw: float = 0.6
var _orbit_pitch: float = -0.15
var _orbit_distance: float = 5.0
var _dragging: bool = false
var _line_material := StandardMaterial3D.new()

@onready var _model: Model = %Model
@onready var _animator: PlayerAnimator = _model.animator
@onready var _player: AnimationPlayer = _animator.get_node(_animator.anim_player)
@onready var _skeleton: Skeleton3D = _model.get_skeleton()
@onready var _model_start: Vector3 = _model.position
@onready var _pivot_start: Vector3 = (%CameraPivot as Node3D).position
@onready var _ground: Node3D = %Ground
@onready var _camera_pivot: Node3D = %CameraPivot
@onready var _camera: Camera3D = %Camera
@onready var _lines: MeshInstance3D = %Lines
@onready var _browser: AnimationBrowser = %Browser
@onready var _title: Label = %Title
@onready var _owner: Label = %Owner
@onready var _favourite: Button = %Favourite
@onready var _same_motion: OptionButton = %SameMotion
@onready var _own_body: CheckBox = %OwnBody
@onready var _mode_button: OptionButton = %Mode
@onready var _game_timing: CheckBox = %GameTiming
@onready var _time_to_contact: SpinBox = %TimeToContact
@onready var _repeat: CheckBox = %Repeat
@onready var _auto_advance: CheckBox = %AutoAdvance
@onready var _follow: CheckBox = %Follow
@onready var _trails: CheckBox = %Trails
@onready var _play_pause: Button = %PlayPause
@onready var _speed: HSlider = %Speed
@onready var _speed_label: Label = %SpeedLabel
@onready var _timeline: HSlider = %Timeline
@onready var _marker_bar: Control = %MarkerBar
@onready var _stats: RichTextLabel = %Stats


func _ready() -> void:
	_set_ui_sounds_muted(true)
	get_tree().call_group(MusicDirector.GROUP, &"stop")
	_swing_timer = SwingTimer.new(_animator, max_stroke_speed)
	_line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line_material.vertex_color_use_as_albedo = true
	_line_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_animator.stroke_marker_reached.connect(_on_stroke_marker_reached)
	_default_body = load(_model.get_node("Body").scene_file_path)
	_browser.animation_picked.connect(_on_animation_picked)
	_favourite.pressed.connect(_toggle_favourite)
	_same_motion.item_selected.connect(_on_same_motion_selected)
	%PreviousPlayer.pressed.connect(_browser.pick_same_motion.bind(-1))
	%NextPlayer.pressed.connect(_browser.pick_same_motion.bind(1))
	_own_body.toggled.connect(_on_own_body_toggled.unbind(1))
	_mode_button.item_selected.connect(_on_mode_selected)
	_game_timing.toggled.connect(_restart.unbind(1))
	%MainMenu.pressed.connect(_leave)
	_play_pause.pressed.connect(_toggle_pause)
	%Restart.pressed.connect(_restart)
	%StepBack.pressed.connect(_step.bind(-1))
	%StepForward.pressed.connect(_step.bind(1))
	_speed.value_changed.connect(_update_time_scale.unbind(1))
	_timeline.value_changed.connect(_on_timeline_changed)
	_marker_bar.draw.connect(_draw_markers)
	_update_time_scale()
	_load_look(null)
	_browser.open(
		AnimationCatalog.new(
			_player, GlobalGameData.get_players(), _model.stroke_clips, _browser.categories
		)
	)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	_set_ui_sounds_muted(false)


func _set_ui_sounds_muted(muted: bool) -> void:
	var bus: int = AudioServer.get_bus_index(&"SFX")
	AudioServer.set_bus_mute(bus, muted)


func _process(delta: float) -> void:
	_play_time += delta
	_travel(_locomotion * delta)
	if _mode == Mode.GAME:
		_update_game(delta)
	_check_finished(delta)
	_measure(delta)
	_update_camera()
	_draw_lines()
	_update_timeline()
	_update_stats()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			_dragging = button.pressed
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
			_orbit_distance = maxf(_orbit_distance / ZOOM_STEP, DISTANCE_RANGE.x)
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_orbit_distance = minf(_orbit_distance * ZOOM_STEP, DISTANCE_RANGE.y)
	elif event is InputEventMouseMotion and _dragging:
		var motion := event as InputEventMouseMotion
		_orbit_yaw -= motion.relative.x * ORBIT_SPEED
		_orbit_pitch = clampf(_orbit_pitch - motion.relative.y * ORBIT_SPEED, -1.5, 0.3)


## The keys work wherever the focus is, but for a field being typed in.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	if key.keycode == KEY_F and key.is_command_or_control_pressed():
		_browser.focus_search()
	elif get_viewport().gui_get_focus_owner() is LineEdit or not _press_key(key.keycode):
		return
	get_viewport().set_input_as_handled()


## Whether `keycode` does something.
func _press_key(keycode: Key) -> bool:
	match keycode:
		KEY_1:
			_set_view(PI, -0.1)
		KEY_2:
			_set_view(PI / 2.0, -0.1)
		KEY_3:
			_set_view(PI, -1.5)
		KEY_SPACE:
			_toggle_pause()
		KEY_COMMA:
			_step(-1)
		KEY_PERIOD:
			_step(1)
		KEY_PAGEUP:
			_browser.pick_same_motion(-1)
		KEY_PAGEDOWN:
			_browser.pick_same_motion(1)
		KEY_F:
			_toggle_favourite()
		KEY_ESCAPE:
			_leave()
		_:
			return false
	return true


func _leave() -> void:
	SceneLoader.load_scene(AppConfig.main_menu_scene_path)


func _set_view(yaw: float, pitch: float) -> void:
	_orbit_yaw = yaw
	_orbit_pitch = pitch


func _on_animation_picked(entry: AnimationEntry) -> void:
	_entry = entry
	_animation = entry.animation
	_title.text = entry.title()
	_owner.text = entry.owner_name()
	_favourite.set_pressed_no_signal(_browser.is_favourite(entry))
	_same_motion.clear()
	for same in _browser.catalog.same_motion(entry):
		_same_motion.add_item(same.owner_name())
		_same_motion.set_item_metadata(-1, same)
		if same == entry:
			_same_motion.select(_same_motion.item_count - 1)
	for control: BaseButton in [_same_motion, %PreviousPlayer, %NextPlayer]:
		control.disabled = _same_motion.item_count < 2
	_show_player(entry.player if _own_body.button_pressed else null)
	_model.racket.visible = _animation not in without_racket
	_model.racket_in_other_hand = _animation in racket_in_other_hand
	_restart()


func _on_same_motion_selected(index: int) -> void:
	_browser.pick(_same_motion.get_item_metadata(index))


func _on_own_body_toggled() -> void:
	_show_player(_entry.player if _own_body.button_pressed else null)
	_restart()


func _toggle_favourite() -> void:
	_browser.toggle_favourite()
	_favourite.set_pressed_no_signal(_browser.is_favourite(_entry))


## Shows the model as `player`: its body, look, racket and hand; null shows the model's own body.
func _show_player(player: PlayerData) -> void:
	if player != _shown_player:
		_shown_player = player
		_load_look(player)


func _load_look(player: PlayerData) -> void:
	_swing_timer.cancel()
	_model.load_body(player.body if player and player.body else _default_body)
	_model.load_appearance(player.appearance if player else PlayerAppearance.new())
	_model.load_handedness(player != null and player.is_left_handed())
	if player and player.racket:
		_model.racket.show_design(player.racket, player.grip_color)
	else:
		_model.racket.show_design(default_racket)
	_skeleton = _model.get_skeleton()
	_player.clear_caches()


func _on_mode_selected(index: int) -> void:
	_mode = index as Mode
	_restart()


## Plays the selected animation from its beginning in the current mode.
func _restart() -> void:
	_reset_stats()
	_swing_timer.cancel()
	_free_ball()
	_stroke = null
	_ball_time_left = INF
	var animation: Animation = _player.get_animation(_animation)
	var direction: Vector2 = LOCOMOTION_DIRECTIONS.get(_animation, Vector2.ZERO)
	_locomotion = direction * float(animation.get_meta(TRAVEL_SPEED_META, 0.0))
	_model.position = _model_start
	_model.velocity = _model.basis * Vector3(_locomotion.x, 0.0, -_locomotion.y)
	_camera_pivot.position = _pivot_start
	_set_footwork_active(_mode == Mode.GAME)
	_timeline.max_value = animation.length
	_timeline.editable = _mode == Mode.CLIP
	_marker_bar.queue_redraw()
	_suggest_markers(animation)
	if _mode == Mode.CLIP:
		_animator.active = false
		_model.hold_ball(false)
		_player.speed_scale = _clip_speed(animation)
		_player.play(_animation)
		_player.seek(0.0, true)
		return
	_player.stop()
	_animator.active = true
	if _entry.clip:
		_play_stroke(_entry.clip)
		return
	if _animator.has_stroke_animation(_animation):
		# A stroke nobody swings in a match
		var clip := StrokeClip.new()
		clip.animation = _animation
		_play_stroke(clip)
		return
	_animator.stop_stroke()
	_animator.stop_gesture()
	var is_bounce: bool = _animation.ends_with(BOUNCE_SUFFIX)
	_model.hold_ball(is_bounce)
	_animator.ready_stance = _animation in WAITING_ANIMATIONS
	if _animator.ready_stance:
		_animator.waiting_animation = _animation
	elif _is_gesture():
		_animator.play_gesture(_animation, BOUNCES if is_bounce else 1)


## Takes the player, the camera and the ground along by `way` (m, x = right, y = forward).
func _travel(way: Vector2) -> void:
	var step: Vector3 = _model.basis * Vector3(way.x, 0.0, -way.y)
	_model.position += step
	_camera_pivot.position += step
	_ground.position = Vector3(_model.position.x, 0.0, _model.position.z)


## How fast the bare clip plays: the gaits' cycles are stored at one length (see
## AnimationClipImport).
func _clip_speed(animation: Animation) -> float:
	return animation.length / float(animation.get_meta(CYCLE_TIME_META, animation.length))


func _is_gait() -> bool:
	return _animation in LOCOMOTION_DIRECTIONS


## The footwork plants and moves the feet on top of the animation.
func _set_footwork_active(is_active: bool) -> void:
	for modifier in _model.modifiers:
		if modifier is FootworkModifier:
			modifier.active = is_active


func _is_gesture() -> bool:
	return (_animator.tree_root as AnimationNodeBlendTree).has_node(
		GESTURE_NODE_PREFIX + _animation
	)


func _play_stroke(clip: StrokeClip) -> void:
	_stroke = StrokeBlend.new(clip, clip, 0.0)
	if not _game_timing.button_pressed:
		_animator.play_stroke(_stroke)
	elif _player.get_animation(clip.animation).has_marker(PlayerAnimator.TOSS_MARKER):
		_model.hold_ball(true)
		_swing_timer.prepare_serve(_stroke)
	else:
		_ball_time_left = _time_to_contact.value


func _update_game(delta: float) -> void:
	if _stroke and _game_timing.button_pressed:
		if _player.get_animation(_stroke.low.animation).has_marker(PlayerAnimator.TOSS_MARKER):
			_swing_timer.update_serve(delta)
		elif _ball_time_left != INF:
			_swing_timer.update(_stroke, _ball_time_left)
			_ball_time_left -= delta
	if _ball:
		_ball_age += delta
		if _ball_age > BALL_LIFETIME:
			_free_ball()


func _on_stroke_marker_reached(marker: StringName) -> void:
	_marker_play_times[marker] = _play_time
	if marker == PlayerAnimator.TOSS_MARKER and _game_timing.button_pressed:
		_free_ball()
		_ball = ball_scene.instantiate()
		_swing_timer.toss(_model.toss(_ball))
		add_child(_ball)
	elif marker == PlayerAnimator.HIT_MARKER and _ball:
		_hit_distance = _ball.global_position.distance_to(_model.get_contact_point(_stroke))


func _free_ball() -> void:
	if _ball:
		_ball.queue_free()
	_ball = null
	_ball_age = 0.0


## Repeats the animation or goes on to the next one a moment after it has finished.
func _check_finished(delta: float) -> void:
	if _finished_time < 0.0:
		if _is_finished():
			_finished_time = 0.0
		return
	_finished_time += delta
	if _finished_time < FINISHED_PAUSE:
		return
	if _auto_advance.button_pressed:
		_browser.pick_next()
	elif _repeat.button_pressed:
		_restart()


func _is_finished() -> bool:
	if _is_gait():
		# A repeated gait just goes on.
		var goes_on: bool = _repeat.button_pressed and not _auto_advance.button_pressed
		return _play_time >= LOCOMOTION_PLAY_TIME and not goes_on
	if _mode == Mode.CLIP:
		# A looping clip has finished once it wraps around.
		var clip_position: float = _player.current_animation_position
		var wrapped: bool = clip_position < _last_clip_position
		_last_clip_position = clip_position
		return wrapped or clip_position >= _player.get_animation(_animation).length - 0.001
	if _stroke:
		return _animator.get_stroke() == null
	if _is_gesture():
		return _animator.get_gesture().is_empty()
	return _play_time >= LOCOMOTION_PLAY_TIME


func _toggle_pause() -> void:
	_paused = not _paused
	_play_pause.text = "Play" if _paused else "Pause"
	_update_time_scale()


## Steps one frame (Clip mode: scrubs; Game mode: plays one frame's time).
func _step(frames: int) -> void:
	if not _paused:
		_toggle_pause()
	if _mode == Mode.CLIP:
		var length: float = _player.get_animation(_animation).length
		var time: float = _player.current_animation_position + frames / FRAME_RATE
		time = fposmod(time, length) if _is_gait() else clampf(time, 0.0, length)
		_player.seek(time, true)
		_travel(_locomotion * frames / FRAME_RATE / _player.speed_scale)
	elif frames > 0:
		Engine.time_scale = Engine.get_frames_per_second() / FRAME_RATE
		await get_tree().process_frame
		_update_time_scale()


func _update_time_scale() -> void:
	_speed_label.text = "x%.2f" % _speed.value
	Engine.time_scale = 0.0 if _paused else _speed.value


func _on_timeline_changed(time: float) -> void:
	if _mode == Mode.CLIP and not is_equal_approx(time, _player.current_animation_position):
		_player.seek(time, true)


func _update_timeline() -> void:
	_timeline.set_value_no_signal(_clip_time())


## Time (s) in the clip of the selected animation.
func _clip_time() -> float:
	if _mode == Mode.CLIP:
		return _player.current_animation_position
	if _stroke and _animator.get_stroke():
		return _animator.get_stroke_clip_times().x
	if not _animator.get_gesture().is_empty():
		return _animator.get_gesture_time()
	return 0.0


func _reset_stats() -> void:
	_play_time = 0.0
	_finished_time = -1.0
	_last_clip_position = 0.0
	_marker_play_times.clear()
	_held_time = 0.0
	_last_stroke_time = -1.0
	_racket_speed = 0.0
	_peak_racket_speed = 0.0
	_hit_distance = -1.0
	_racket_trail.clear()
	_hips_trail.clear()
	_measure_from_next_frame = true


func _measure(delta: float) -> void:
	if delta <= 0.0:
		return
	var sweet_spot: Vector3 = _sweet_spot()
	if _measure_from_next_frame:
		_measure_from_next_frame = false
		_last_sweet_spot = sweet_spot
		_hips_start = _hips()
	if delta < SPEED_FRAME_TIME.x or delta > SPEED_FRAME_TIME.y:
		_last_sweet_spot = sweet_spot
	_racket_speed = sweet_spot.distance_to(_last_sweet_spot) / delta
	_peak_racket_speed = maxf(_peak_racket_speed, _racket_speed)
	_last_sweet_spot = sweet_spot
	if _mode == Mode.GAME and _animator.get_stroke():
		var stroke_time: float = _animator.get_stroke_time()
		if is_equal_approx(stroke_time, _last_stroke_time):
			_held_time += delta
		_last_stroke_time = stroke_time
	_racket_trail.append(sweet_spot)
	_hips_trail.append(_hips())
	if _racket_trail.size() > TRAIL_POINTS:
		_racket_trail.remove_at(0)
		_hips_trail.remove_at(0)


func _sweet_spot() -> Vector3:
	return _model.racket.sweet_spot.global_position


func _hips() -> Vector3:
	return (
		_skeleton.global_transform
		* _skeleton.get_bone_global_pose(_skeleton.find_bone(HIPS_BONE)).origin
	)


func _update_camera() -> void:
	if _follow.button_pressed:
		var hips: Vector3 = _hips()
		_camera_pivot.global_position = Vector3(hips.x, 1.0, hips.z)
	_camera_pivot.rotation = Vector3(_orbit_pitch, _orbit_yaw, 0.0)
	_camera.position = Vector3(0.0, 0.0, _orbit_distance)


func _draw_lines() -> void:
	var mesh := _lines.mesh as ImmediateMesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, _line_material)
	var center := Vector3(round(_model.global_position.x), 0.005, round(_model.global_position.z))
	for i in range(-GRID_HALF_SIZE, GRID_HALF_SIZE + 1):
		_line(
			mesh,
			center + Vector3(i, 0, -GRID_HALF_SIZE),
			center + Vector3(i, 0, GRID_HALF_SIZE),
			grid_color
		)
		_line(
			mesh,
			center + Vector3(-GRID_HALF_SIZE, 0, i),
			center + Vector3(GRID_HALF_SIZE, 0, i),
			grid_color
		)
	if _trails.button_pressed:
		for i in range(1, _racket_trail.size()):
			if _model.racket.visible:
				_line(mesh, _racket_trail[i - 1], _racket_trail[i], racket_trail_color)
			_line(mesh, _hips_trail[i - 1], _hips_trail[i], hips_trail_color)
	var clip: StrokeClip = _entry.clip
	if clip:
		var contact: Vector3 = _model.get_contact_point(StrokeBlend.new(clip, clip, 0.0))
		for axis in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
			_line(mesh, contact - axis * CROSS_SIZE, contact + axis * CROSS_SIZE, contact_color)
	mesh.surface_end()


func _line(mesh: ImmediateMesh, from: Vector3, to: Vector3, color: Color) -> void:
	mesh.surface_set_color(color)
	mesh.surface_add_vertex(from)
	mesh.surface_set_color(color)
	mesh.surface_add_vertex(to)


## Draws the selected animation's markers over the timeline.
func _draw_markers() -> void:
	var animation: Animation = _player.get_animation(_animation)
	if not animation:
		return
	var font: Font = _marker_bar.get_theme_default_font()
	var width: float = _marker_bar.size.x
	for marker in animation.get_marker_names():
		var x: float = animation.get_marker_time(marker) / animation.length * width
		_marker_bar.draw_line(Vector2(x, 4), Vector2(x, _marker_bar.size.y), contact_color, 2.0)
		_marker_bar.draw_string(font, Vector2(x + 3, 12), marker, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)


func _update_stats() -> void:
	var animation: Animation = _player.get_animation(_animation)
	var time: float = _clip_time()
	var lines: PackedStringArray = [
		(
			"[b]%s[/b]  %.3f s  %d frames  loop: %s  tracks: %d"
			% [
				_animation,
				animation.length,
				roundi(animation.length * FRAME_RATE),
				"yes" if animation.loop_mode != Animation.LOOP_NONE else "no",
				animation.get_track_count()
			]
		),
		"clip time %.3f s  frame %d" % [time, roundi(time * FRAME_RATE)],
	]
	var markers: PackedStringArray = []
	for marker in animation.get_marker_names():
		var marker_time: float = animation.get_marker_time(marker)
		var passed: bool = time >= marker_time
		markers.append(
			(
				"%s%s %.3f%s"
				% [
					"[color=#ff6060]" if passed else "",
					marker,
					marker_time,
					"[/color]" if passed else ""
				]
			)
		)
	if not markers.is_empty():
		lines.append("markers: " + "  ".join(markers))
	if _mode == Mode.GAME:
		lines.append_array(_game_stats(animation))
	var hips: Vector3 = _hips()
	lines.append(
		(
			"hips height %.2f m  travel %.2f m"
			% [hips.y, Vector2(hips.x - _hips_start.x, hips.z - _hips_start.z).length()]
		)
	)
	if _model.racket.visible:
		lines.append(
			(
				"racket height %.2f m  speed %.1f m/s  peak %.1f m/s"
				% [_sweet_spot().y, _racket_speed, _peak_racket_speed]
			)
		)
	var clip: StrokeClip = _entry.clip
	if clip:
		lines.append(
			(
				"contact point height %.2f m"
				% (_model.get_contact_point(StrokeBlend.new(clip, clip, 0.0)).y)
			)
		)
	if not _entry.swung_by.is_empty():
		var names: PackedStringArray = []
		for swinger in _entry.swung_by.slice(0, SWINGERS_SHOWN):
			names.append(swinger.last_name)
		var more: int = _entry.swung_by.size() - names.size()
		lines.append(
			"in matches swung by " + ", ".join(names) + (" and %d more" % more if more > 0 else "")
		)
	if _model.racket.visible:
		lines.append("racket highest at %.3f s (%.2f m)" % [_racket_top.x, _racket_top.y])
	if not _suggested_markers.is_empty():
		var suggested: PackedStringArray = []
		for marker in _suggested_markers:
			suggested.append("%s %.3f" % [marker, _suggested_markers[marker]])
		lines.append("[color=#80ff80]suggested markers: %s[/color]" % "  ".join(suggested))
	_stats.text = "\n".join(lines)


## Samples `animation` on the model's skeleton for the racket's highest point and, for a clip with
## a `toss` marker, the suggested serve markers (see the class description).
func _suggest_markers(animation: Animation) -> void:
	var grip: int = _skeleton.find_bone(Model.RACKET_GRIP_BONE)
	var toss_hand: int = _skeleton.find_bone(Model.TOSS_HAND_BONE)
	var racket: Racket = _model.racket
	var sweet_spot_on_grip: Vector3 = racket.transform * racket.sweet_spot.position
	var to_world: Transform3D = _skeleton.global_transform
	var times: PackedFloat32Array = []
	var racket_heights: PackedFloat32Array = []
	var hand_heights: PackedFloat32Array = []
	for i in floori(animation.length * SAMPLE_RATE) + 1:
		var time: float = i / SAMPLE_RATE
		times.append(time)
		var grip_pose: Transform3D = ClipPose.bone_pose(animation, _skeleton, grip, time)
		racket_heights.append((to_world * grip_pose * sweet_spot_on_grip).y)
		var hand_pose: Transform3D = ClipPose.bone_pose(animation, _skeleton, toss_hand, time)
		hand_heights.append((to_world * hand_pose.origin).y)
	var hit: int = _argmax(racket_heights, 0, racket_heights.size())
	_racket_top = Vector2(times[hit], racket_heights[hit])
	_suggested_markers.clear()
	if not animation.has_marker(PlayerAnimator.TOSS_MARKER) or hit == 0:
		return
	var toss_top: float = hand_heights[_argmax(hand_heights, 0, hit)]
	var toss: int = 0
	while hand_heights[toss] < toss_top - TOSS_HEIGHT_TOLERANCE:
		toss += 1
	var drop_start: int = maxi(toss, hit - roundi(RACKET_DROP_SEARCH_TIME * SAMPLE_RATE))
	var swing: int = drop_start
	for i in range(drop_start, hit):
		if racket_heights[i] < racket_heights[swing]:
			swing = i
	_suggested_markers[PlayerAnimator.TOSS_MARKER] = times[toss]
	_suggested_markers[PlayerAnimator.SWING_MARKER] = times[swing]
	_suggested_markers[PlayerAnimator.HIT_MARKER] = times[hit]


## Index of the largest of `values` from `from` to before `to`.
func _argmax(values: PackedFloat32Array, from: int, to: int) -> int:
	var best: int = from
	for i in range(from, to):
		if values[i] > values[best]:
			best = i
	return best


func _game_stats(animation: Animation) -> PackedStringArray:
	var lines: PackedStringArray = []
	if not _stroke:
		lines.append("locomotion %.2f m/s" % _locomotion.length())
		return lines
	var stroke: StrokeBlend = _animator.get_stroke()
	lines.append(
		(
			"stroke clock %s  held %.2f s  played %.2f s"
			% [
				("%.3f s" % _animator.get_stroke_time()) if stroke else "done",
				_held_time,
				_play_time
			]
		)
	)
	if (
		animation.has_marker(PlayerAnimator.TOSS_MARKER)
		and animation.has_marker(PlayerAnimator.HIT_MARKER)
	):
		var clip_gap: float = (
			animation.get_marker_time(PlayerAnimator.HIT_MARKER)
			- animation.get_marker_time(PlayerAnimator.TOSS_MARKER)
		)
		var played_gap: String = "-"
		if (
			_marker_play_times.has(PlayerAnimator.TOSS_MARKER)
			and _marker_play_times.has(PlayerAnimator.HIT_MARKER)
		):
			played_gap = (
				"%.2f s"
				% (
					_marker_play_times[PlayerAnimator.HIT_MARKER]
					- _marker_play_times[PlayerAnimator.TOSS_MARKER]
				)
			)
		lines.append("toss to hit: clip %.2f s  played %s" % [clip_gap, played_gap])
	if _hit_distance >= 0.0:
		lines.append("ball to contact point at hit %.2f m" % _hit_distance)
	return lines
