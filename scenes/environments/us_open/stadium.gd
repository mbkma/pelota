## The stadium: court, player start positions, serve clocks, serve speed and match time panels,
## the courtside props (the player benches with their spare rackets, towels, bottles and bags,
## the photographers' and TV camera operators' places; see CourtsidePropsBuilder), the courtside
## TV cameras (one on each player, one on the ball), the cameras on the TV camera platforms and
## the match cameras. The props and cameras are placed by hand: move them in the editor.
## The serve positions lie on the baseline's back edge; the server stands right behind it (see
## Player.place_to_serve). The receive positions give the side and width a returner stands at for an
## average depth; how deep it stands is its own (see ReturnPosition).
## The court, its lines and the surround are of the surface played on (see CourtSurface), and the
## boards of the tournament (see UsOpenLogos.show_boards).
## In a night session the floodlights on the roof light the court instead of the sun.
class_name Stadium
extends Node3D

enum StadiumPosition {
	SERVE_FRONT_RIGHT,
	SERVE_FRONT_LEFT,
	RECEIVE_FRONT_RIGHT,
	RECEIVE_FRONT_LEFT,
	SERVE_BACK_RIGHT,
	SERVE_BACK_LEFT,
	RECEIVE_BACK_RIGHT,
	RECEIVE_BACK_LEFT
}

## Materials of the hard court the stadium is built with, by their names, and the slogan painted
## beside the court
const COURT_MATERIAL: StringName = &"court"
const LINE_MATERIAL: StringName = &"line"
const SURROUND_MATERIAL: StringName = &"field"
const PAINT_MATERIAL: StringName = &"logos"
const NO_PAINT: Material = preload("res://scenes/court/surfaces/materials/no_paint.tres")

## Seconds the server has between points
const SERVE_CLOCK_SECONDS: float = 25.0

@export var day_environment: Environment
@export var night_environment: Environment
## The light bouncing around the stadium, baked for either session: open stadium.tscn in the editor,
## show the session's lights and environment, select BakedLight with the session's data and bake.
@export var day_light: LightmapGIData
@export var night_light: LightmapGIData
## Whether the floodlights are on and the sky is dark
@export var night_session: bool = false:
	set(value):
		night_session = value
		if is_node_ready():
			_light_session()

@onready var positions: Dictionary[StadiumPosition, Vector3] = {
	StadiumPosition.SERVE_FRONT_RIGHT: $Positions/ServeFrontRight.position,
	StadiumPosition.SERVE_FRONT_LEFT: $Positions/ServeFrontLeft.position,
	StadiumPosition.RECEIVE_FRONT_RIGHT: $Positions/ReceiveFrontRight.position,
	StadiumPosition.RECEIVE_FRONT_LEFT: $Positions/ReceiveFrontLeft.position,
	StadiumPosition.SERVE_BACK_RIGHT: $Positions/ServeBackRight.position,
	StadiumPosition.SERVE_BACK_LEFT: $Positions/ServeBackLeft.position,
	StadiumPosition.RECEIVE_BACK_RIGHT: $Positions/ReceiveBackRight.position,
	StadiumPosition.RECEIVE_BACK_LEFT: $Positions/ReceiveBackLeft.position
}

@onready var _serve_speed_panels: Array[ServeSpeedPanel] = [$ServeSpeedPanel, $ServeSpeedPanel2]
@onready var _serve_clocks: Array[Node] = $ServeClocks.get_children()
@onready var _serve_clock_timer: Timer = $ServeClockTimer
@onready var _time_label: Label3D = $RolexClock/Time
@onready var _front_player_camera: TargetTracker = $FrontPlayerCamera
@onready var _back_player_camera: TargetTracker = $BackPlayerCamera
@onready var _ball_camera: TargetTracker = $BallCamera
@onready var _world_environment: WorldEnvironment = $WorldEnvironment
@onready var _sun: DirectionalLight3D = $Sun
@onready var _floodlights: Node3D = $Floodlights
@onready var _baked_light: LightmapGI = $BakedLight
@onready var _court_reflections: ReflectionProbe = $CourtReflections
@onready var _court_model: MeshInstance3D = $Court/CourtModel
@onready var _courtside: MeshInstance3D = $ArthurAshe/Courtside
@onready var _benches: Array[Node3D] = [$Courtside/Player1Bench, $Courtside/Player2Bench]


func _ready() -> void:
	_serve_clock_timer.timeout.connect(stop_serve_clocks)
	set_process(false)
	_lay_surface(CourtSurface.current)
	UsOpenLogos.show_boards(GlobalGameData.is_at_us_open())
	_light_session()


func _process(_delta: float) -> void:
	for clock: ServeClock in _serve_clocks:
		clock.show_seconds(int(_serve_clock_timer.time_left))


## Covers the court and its surround with `surface`.
func _lay_surface(surface: CourtSurface) -> void:
	var court_materials: Dictionary[StringName, Material] = {
		COURT_MATERIAL: surface.court_material, LINE_MATERIAL: surface.line_material
	}
	if not surface.shows_paint:
		court_materials[PAINT_MATERIAL] = NO_PAINT
	_replace_materials(_court_model, court_materials)
	_replace_materials(_courtside, {SURROUND_MATERIAL: surface.surround_material})


## Shows the surfaces of `model` whose material has one of the names with that material instead.
func _replace_materials(model: MeshInstance3D, materials: Dictionary[StringName, Material]) -> void:
	for i in model.mesh.get_surface_count():
		var built: Material = model.mesh.surface_get_material(i)
		if built and materials.has(built.resource_name):
			model.set_surface_override_material(i, materials[built.resource_name])


func _light_session() -> void:
	_world_environment.environment = night_environment if night_session else day_environment
	GraphicsSettings.apply_to(_world_environment)
	_sun.visible = not night_session
	_floodlights.visible = night_session
	_baked_light.light_data = night_light if night_session else day_light
	# Being moved makes the probe, which is rendered once only, show the new light.
	_court_reflections.position.y += 0.01


func show_serve_speed(ball: Ball) -> void:
	for panel in _serve_speed_panels:
		panel.show_serve_speed(ball.velocity.length())


## Shows the match time as hours:minutes on the Rolex clock.
func show_match_time(elapsed_seconds: float) -> void:
	var total_minutes: int = floori(elapsed_seconds / 60.0)
	_time_label.text = "%d:%02d" % [floori(total_minutes / 60.0), total_minutes % 60]


## Points the courtside TV cameras at the player on their end of the court.
func track_players(front_player: Player, back_player: Player) -> void:
	_front_player_camera.target = front_player
	_back_player_camera.target = back_player


## Points the courtside ball camera at `target`: the ball during a point, the server between
## points.
func aim_ball_camera(target: Node3D) -> void:
	_ball_camera.target = target


## Gives each player's bench the player's equipment (`players` in team order): the spare rackets
## show the player's racket, the bag is of its brand.
func show_bench_equipment(players: Array[Player]) -> void:
	for i in players.size():
		_equip_bench(_benches[i], players[i].player_data.racket)


## Gives each bench the racket design of a random player, the spare rackets and the bag of a bench
## sharing its brand, e.g. for a stadium without a match.
func show_random_bench_equipment() -> void:
	var designs: Array[RacketDesign] = []
	for player in GlobalGameData.get_players():
		designs.append(player.racket)
	for bench in _benches:
		_equip_bench(bench, designs.pick_random())


## Shows `design` on the spare rackets of `bench` and the brand of it on its bag.
func _equip_bench(bench: Node3D, design: RacketDesign) -> void:
	for prop in bench.get_children():
		if prop is Racket:
			(prop as Racket).show_design(design)
		elif prop is TennisBag:
			(prop as TennisBag).brand = design.brand


func start_serve_clocks() -> void:
	_set_serve_clocks_visible(true)
	_serve_clock_timer.start(SERVE_CLOCK_SECONDS)


func stop_serve_clocks() -> void:
	_set_serve_clocks_visible(false)
	_serve_clock_timer.stop()


func _set_serve_clocks_visible(clocks_visible: bool) -> void:
	for clock: ServeClock in _serve_clocks:
		clock.set_running(clocks_visible)
	set_process(clocks_visible)
