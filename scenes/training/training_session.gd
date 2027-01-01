## Root of a training: one human player on court and a ball machine on the far baseline. In the
## drills, picked in a menu (see DrillMenu), the player scores points for medals; otherwise the
## player moves and plays freely and `request_ball` (E / right bumper) shoots the next ball. The
## HUD shows where the player's last shot went and how fast it was. Run directly, the player set
## in the scene trains with the keyboard.
class_name TrainingSession
extends PlaySession

## Seconds a ball stays on court after it was shot
const BALL_LIFETIME: float = 8.0
const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const RESULT_COLOR_IN := Palette.TEAL_LIGHT
const RESULT_COLOR_MISS := Palette.RED_LIGHT

@export var player: Player
@export var ball_machine: BallMachine
@export var stadium: Stadium
@export var court: Court
@export var cameras: MatchCameras
## Shows where the player's last shot went
@export var shot_result_label: Label
## Tells the controls of the free training
@export var controls_label: Label
@export var drill_runner: DrillRunner
@export var partner_runner: PartnerRunner
@export var drill_menu: DrillMenu
@export var drill_result_window: DrillResultWindow
## Where the training of a season goes back to
@export_file("*.tscn") var season_scene_path: String

## Ball the player hit last, until it lands or runs into the net
var _hit_ball: Ball
## Speed (km/h) the player hit that ball with
var _hit_speed_kmh: float = 0.0

@onready var _machine_home: Vector3 = ball_machine.position


func _enter_tree() -> void:
	# The menu music stops when the training begins (no music director when run directly).
	get_tree().call_group(MusicDirector.GROUP, &"stop")

	# The drills are as hard every day.
	MatchConditions.current = MatchConditions.new()
	if GlobalGameData.selected_training_player:
		player.player_data = GlobalGameData.selected_training_player
	player.session = self
	if not GlobalGameData.is_human_controlled(player.team_index):
		GlobalGameData.set_match_input_devices(KeyboardInput.DEVICE_ID, InputDevice.NO_DEVICE_ID)


func _ready() -> void:
	# The ball machine may shoot at any time: the player waits ready for it.
	player.get_lifecycle_bus().set_phase(MatchLifecycleBus.Phase.RALLY)
	player.ball_hit.connect(_on_player_ball_hit)
	stadium.show_bench_equipment([player])
	cameras.register_player_view(player)
	cameras.show_from_behind(player)
	shot_result_label.text = ""

	cameras.track_players(player, null)
	drill_runner.started.connect(_on_drill_started)
	drill_runner.finished.connect(_on_drill_finished)
	partner_runner.started.connect(_on_drill_started)
	partner_runner.finished.connect(_on_partner_game_finished)
	drill_menu.drill_picked.connect(start_drill)
	drill_result_window.menu_requested.connect(_on_drill_left)
	drill_result_window.again_pressed.connect(func() -> void: start_drill(_last_drill()))
	drill_result_window.next_pressed.connect(
		func() -> void: start_drill(drill_menu.catalog.next_drill(_last_drill()))
	)
	if GlobalGameData.training_drill:
		start_drill(GlobalGameData.training_drill)
	else:
		open_drill_menu.call_deferred()


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed(&"open_drills") and not GlobalGameData.season:
		open_drill_menu()
	# Polled rather than read from input events: a trigger sends a stream of motion events while
	# it is pulled, each of them "pressed".
	elif Input.is_action_just_pressed(&"request_ball"):
		if partner_runner.is_running():
			partner_runner.next_ball()
		elif not drill_runner.is_running():
			_shoot_ball()


## Ends the drill being played and lets the player pick another.
func open_drill_menu() -> void:
	drill_runner.stop()
	partner_runner.stop()
	_show_free_training(true)
	drill_menu.show()


## Plays `drill`; a restarted training begins with it again.
func start_drill(drill: Drill) -> void:
	GlobalGameData.training_drill = drill
	if player.ball:
		_remove_ball(player.ball)
	_show_free_training(false)
	drill_runner.stop()
	partner_runner.stop()
	if drill.is_partner_practice():
		partner_runner.start(drill)
		controls_label.visible = drill.kind == Drill.Kind.HITTING
	else:
		drill_runner.start(drill)


## The cameras cut to where the drill puts the player.
func _on_drill_started(_drill: Drill) -> void:
	cameras.track_players(player, null)
	cameras.settle_after_serve()


func _last_drill() -> Drill:
	return GlobalGameData.training_drill


## Back to the season after its drill, to the other drills otherwise.
func _on_drill_left() -> void:
	if GlobalGameData.season:
		SceneLoader.load_scene(season_scene_path)
	else:
		open_drill_menu()


## In a season the first result counts for the training week, and no other drill follows.
func _on_drill_finished(drill: Drill, points: int, is_record: bool) -> void:
	if GlobalGameData.season:
		GlobalGameData.season.career.drill_medal = drill.medal_for(points)
		GlobalGameData.season.save()
		drill_result_window.show_season_result(drill, points, is_record)
		return
	drill_result_window.show_result(drill, points, is_record, drill_menu.catalog.next_drill(drill))


func _on_partner_game_finished(drill: Drill, own: int, partner: int) -> void:
	drill_result_window.show_game_result(drill, own, partner)


func _show_free_training(is_free: bool) -> void:
	shot_result_label.text = ""
	shot_result_label.visible = is_free
	controls_label.visible = is_free


func is_return_of_serve(_player: Player) -> bool:
	return _player == player and drill_runner.is_return_of_serve()


func is_second_serve() -> bool:
	return drill_runner.is_second_serve()


## A drill is as hard for everybody: its medals would mean nothing otherwise.
func uses_difficulty() -> bool:
	return false


## The player waits for the ball machine standing ready.
func hops_in_rallies() -> bool:
	return false


## The ball machine stands in for the opponent, unless there is a partner.
func get_opponent_position(of_player: Player) -> Vector3:
	if of_player != player:
		return player.global_position
	if partner_runner.is_running():
		return partner_runner.get_partner().global_position
	return drill_runner.get_opponent_position()


## Between two balls with the partner the players act on their own.
func locks_input(of_player: Player) -> bool:
	if partner_runner.is_running():
		return not partner_runner.is_player_free()
	return super(of_player)


## Brings a partner played by the CPU on court, on the baseline across from the player.
func add_partner() -> Player:
	var partner: Player = PLAYER_SCENE.instantiate()
	partner.name = "Partner"
	partner.team_index = 1
	partner.player_data = pick_partner()
	partner.opponent = player
	partner.session = self
	partner.position = Vector3(
		0.0, 0.0, -GameConstants.COURT_LENGTH_HALF * signf(player.global_position.z)
	)
	add_child(partner)
	player.opponent = partner
	return partner


## Somebody other than the player to train with
func pick_partner() -> PlayerData:
	if GlobalGameData.training_partner():
		return GlobalGameData.training_partner()
	var others: Array[PlayerData] = GlobalGameData.get_ranked_players().filter(
		func(data: PlayerData) -> bool: return data != player.player_data
	)
	return others[0]


## Baseline position to serve from: the player's right side or left side, at the end `side` (sign
## of z)
func get_serve_marker(from_right: bool, side: float) -> Vector3:
	if side > 0.0:
		return stadium.positions[(
			Stadium.StadiumPosition.SERVE_FRONT_RIGHT
			if from_right
			else Stadium.StadiumPosition.SERVE_FRONT_LEFT
		)]
	return stadium.positions[(
		Stadium.StadiumPosition.SERVE_BACK_LEFT
		if from_right
		else Stadium.StadiumPosition.SERVE_BACK_RIGHT
	)]


## Position to return a serve from (see get_serve_marker)
func get_return_marker(from_right: bool, side: float) -> Vector3:
	if side > 0.0:
		return stadium.positions[(
			Stadium.StadiumPosition.RECEIVE_FRONT_RIGHT
			if from_right
			else Stadium.StadiumPosition.RECEIVE_FRONT_LEFT
		)]
	return stadium.positions[(
		Stadium.StadiumPosition.RECEIVE_BACK_LEFT
		if from_right
		else Stadium.StadiumPosition.RECEIVE_BACK_RIGHT
	)]


## Service box a serve from the end `server_side` (sign of z) has to land in
func get_service_box(from_right: bool, server_side: float) -> Court.CourtRegion:
	if server_side > 0.0:
		return (
			Court.CourtRegion.LEFT_BACK_SERVICE_BOX
			if from_right
			else Court.CourtRegion.RIGHT_BACK_SERVICE_BOX
		)
	return (
		Court.CourtRegion.RIGHT_FRONT_SERVICE_BOX
		if from_right
		else Court.CourtRegion.LEFT_FRONT_SERVICE_BOX
	)


## The half of the court a player at the end `side` (sign of z) plays into
func get_far_half(side: float) -> Court.CourtRegion:
	return Court.CourtRegion.BACK_SINGLES_BOX if side > 0.0 else Court.CourtRegion.FRONT_SINGLES_BOX


## Moves the ball machine to `spot`, or back to where it stands in the free training.
func place_ball_machine(spot: Vector3 = _machine_home) -> void:
	ball_machine.position = spot


## Shoots the next ball at the player; it replaces the ball the player tracks.
func _shoot_ball() -> void:
	var ball: Ball = ball_machine.shoot_at(player)
	player.set_active_ball(ball)
	ball.struck_net.connect(court.shake_net)
	get_tree().create_timer(BALL_LIFETIME, false).timeout.connect(_remove_ball.bind(ball))


func _remove_ball(ball: Ball) -> void:
	if not is_instance_valid(ball):
		return
	if player.ball == ball:
		player.set_active_ball(null)
	if _hit_ball == ball:
		_hit_ball = null
	ball.queue_free()


func _on_player_ball_hit() -> void:
	if drill_runner.is_running() or partner_runner.is_running():
		return
	if _hit_ball:
		_stop_tracking_hit_ball()
	_hit_ball = player.ball
	_hit_speed_kmh = _hit_ball.velocity.length() * 3.6
	_hit_ball.on_ground.connect(_on_hit_ball_landed)
	_hit_ball.on_net.connect(_on_hit_ball_in_net)


func _stop_tracking_hit_ball() -> void:
	_hit_ball.on_ground.disconnect(_on_hit_ball_landed)
	_hit_ball.on_net.disconnect(_on_hit_ball_in_net)
	_hit_ball = null


## The first bounce of the player's shot decides whether it was in.
func _on_hit_ball_landed() -> void:
	var is_in: bool = court.is_ball_in_court_region(
		_hit_ball.global_position, get_far_half(signf(player.global_position.z))
	)
	_show_shot_result(
		"%s  %d km/h" % [tr("IN") if is_in else tr("OUT"), roundi(_hit_speed_kmh)],
		RESULT_COLOR_IN if is_in else RESULT_COLOR_MISS
	)
	_stop_tracking_hit_ball()


func _on_hit_ball_in_net() -> void:
	_show_shot_result(tr("NET"), RESULT_COLOR_MISS)
	_stop_tracking_hit_ball()


func _show_shot_result(text: String, color: Color) -> void:
	shot_result_label.text = text
	shot_result_label.add_theme_color_override("font_color", color)
