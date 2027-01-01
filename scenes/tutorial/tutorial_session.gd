## Root of the tutorial: the player on a practice court with a coach, who gives the lessons (see
## TutorialRunner). The player steers with whatever device it used last, and the pictures of the
## lessons show that device. Run directly, the player's favorite plays.
class_name TutorialSession
extends PlaySession

## Seconds the picture takes to go dark, and to come back
const FADE_TIME: float = 0.35
## Seconds of calm before the first lesson
const START_DELAY: float = 0.8
## Push of a stick from which on a gamepad counts as used
const STICK_PUSH: float = 0.5

@export var player: Player
@export var coach: Coach
@export var basket: BallBasket
@export var stadium: Stadium
@export var court: Court
@export var cameras: MatchCameras
@export var camera: TutorialCamera
@export var trail: BallTrail
@export var runner: TutorialRunner
@export var curtain: ColorRect


func _enter_tree() -> void:
	# The menu music stops when the lessons begin (no music director when run directly).
	get_tree().call_group(MusicDirector.GROUP, &"stop")
	MatchConditions.current = MatchConditions.new()
	player.player_data = FavoritePlayer.get_player()
	player.session = self
	coach.session = self
	coach.opponent = player
	coach.basket = basket
	if not GlobalGameData.is_human_controlled(player.team_index):
		_use_device(InputDevice.get_connected_device_ids().back())


func _ready() -> void:
	curtain.color.a = 1.0
	stadium.show_bench_equipment([player])
	player.flight_preview.is_always_shown = true
	cameras.register_player_view(player)
	cameras.show_from_behind(player)
	cameras.track_players(player, null)
	runner.finished.connect(_leave)
	await fade_in()
	await get_tree().create_timer(START_DELAY, false).timeout
	runner.run()


func _input(event: InputEvent) -> void:
	var device_id: int = InputDevice.NO_DEVICE_ID
	if event is InputEventKey or event is InputEventMouseButton:
		device_id = KeyboardInput.DEVICE_ID
	elif event is InputEventJoypadButton:
		device_id = event.device
	elif event is InputEventJoypadMotion and absf(event.axis_value) > STICK_PUSH:
		device_id = event.device
	if device_id in [InputDevice.NO_DEVICE_ID, _device_id()]:
		return
	_use_device(device_id)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"request_ball"):
		runner.skip()


func _device_id() -> int:
	return GlobalGameData.get_match_input_device(player.team_index)


func _use_device(device_id: int) -> void:
	GlobalGameData.set_match_input_devices(device_id, InputDevice.NO_DEVICE_ID)


func fade_out() -> void:
	await create_tween().tween_property(curtain, ^"color:a", 1.0, FADE_TIME).finished


func fade_in() -> void:
	await create_tween().tween_property(curtain, ^"color:a", 0.0, FADE_TIME).finished


## The cameras find the player where it was put.
func settle_cameras() -> void:
	cameras.track_players(player, null)
	cameras.settle_after_serve()


## Back to the menu after the last lesson.
func _leave() -> void:
	await fade_out()
	SceneLoader.load_scene(AppConfig.main_menu_scene_path)


func is_return_of_serve(_player: Player) -> bool:
	return false


func is_second_serve() -> bool:
	return false


## The lessons are as hard for everybody.
func uses_difficulty() -> bool:
	return false


func hops_in_rallies() -> bool:
	return false


## The player only listens while the coach explains something, and between two balls.
func locks_input(_player: Player) -> bool:
	return not runner.is_player_free()


func get_opponent_position(of_player: Player) -> Vector3:
	return (coach if of_player == player else player).global_position
