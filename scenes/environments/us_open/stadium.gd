## The stadium: court, player start positions, serve clocks, serve speed and match time panels,
## the courtside props (the player benches with their spare rackets, towels, bottles and bags,
## the photographers' and TV camera operators' places; see CourtsidePropsBuilder), the courtside
## TV cameras (one on each player, one on the ball), the cameras on the TV camera platforms and
## the match cameras. The props and cameras are placed by hand: move them in the editor.
## The serve positions lie on the baseline's back edge; the server stands right behind it (see
## Player.place_to_serve). The receive positions give the side and width a returner stands at for an
## average depth; how deep it stands is its own (see ReturnPosition).
## The court, its lines and the surround are of the surface played on (see CourtSurface). The scene
## has the US Open's stadium; at another venue (see Venue) its own takes the place of it, with its
## boards, light and colors. In a night session the floodlights on the roof light the court instead
## of the sun.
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

## Materials of the props in the US Open's blue, which get the venue's color
const PROP_MATERIALS: Array[StringName] = [&"mat", &"fascia", &"cover", &"navy", &"cushion"]
## The towels on the benches
const TOWEL_MATERIAL: ShaderMaterial = preload(
	"res://scenes/environments/us_open/materials/towel.tres"
)

## How far (m) from where it points a floodlight lights the ground, and how far from the
## net that is
const FLOODLIGHT_REACH: float = 28.0
const FLOODLIGHT_AIM: float = 3.0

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
@onready var _cameras: MatchCameras = $Cameras
@onready var _crowd_camera: CrowdShotCamera = $Cameras/CrowdShot
@onready var _court_model: MeshInstance3D = $Court/CourtModel
@onready var _bowl: Node3D = $ArthurAshe
@onready var _broadcast_props: Array[Node3D] = [
	$PlatformCameras, $ServeClocks, $ServeSpeedPanel, $ServeSpeedPanel2, $RolexClock
]
## Photographers beside the court, and the operators of the TV cameras there, in the cameras' order
@onready var _photographers: PropRow = $Courtside/Photographers
@onready var _camera_operators: PropRow = $Courtside/CameraOperators
@onready var _courtside_cameras: Array[TargetTracker] = [
	_back_player_camera, _ball_camera, _front_player_camera
]
@onready var _benches: Array[Node3D] = [$Courtside/Player1Bench, $Courtside/Player2Bench]


func _ready() -> void:
	_serve_clock_timer.timeout.connect(stop_serve_clocks)
	set_process(false)
	var venue: Venue = GlobalGameData.venue()
	if venue.stadium_path:
		_move_to(venue)
	_lay_surface(CourtSurface.current, venue)
	UsOpenLogos.show_boards(GlobalGameData.boards())
	TOWEL_MATERIAL.set_shader_parameter(&"print", venue.towel)
	_light_session()


func _process(_delta: float) -> void:
	for clock: ServeClock in _serve_clocks:
		clock.show_seconds(int(_serve_clock_timer.time_left))


## Puts the stadium of `venue` in the place of the one in the scene. (Its baked light finds the
## stadium by the name "Venue".)
func _move_to(venue: Venue) -> void:
	var place: int = _bowl.get_index()
	remove_child(_bowl)
	_bowl.queue_free()
	_bowl = (load(venue.stadium_path) as PackedScene).instantiate()
	_bowl.name = "Venue"
	_paint_stadium(_bowl, venue.paint())
	_show_court_on_boards(_bowl, venue)
	add_child(_bowl)
	move_child(_bowl, place)
	day_light = load(venue.day_light_path) if venue.day_light_path else null
	night_light = load(venue.night_light_path) if venue.night_light_path else null
	_crowd_camera.seating = venue.seating()
	_place_floodlights(venue.floodlight_position)
	_cameras.has_aerial_shots = not venue.is_indoor
	if venue.camera_places:
		_cameras.set_up(venue.camera_places)
	for props in _broadcast_props:
		props.visible = not venue.is_practice
	_photographers.used_share = venue.press_share
	_camera_operators.used_share = venue.press_share
	for i in _courtside_cameras.size():
		_courtside_cameras[i].visible = _camera_operators.is_used(i)
	for displays: Node3D in _serve_speed_panels + _serve_clocks + [$RolexClock]:
		displays.position.x += signf(displays.position.x) * venue.display_shift
	for props: Node in [$Court, $Courtside]:
		swap_props(props, venue)
	if venue.prop_color.a > 0.0:
		for props: Node in [$Courtside, $PlatformCameras]:
			color_props(props, venue.prop_color)


## Paints the materials of `stadium` in `colors` (see Venue.paint), its seats before they are drawn.
static func _paint_stadium(stadium: Node, colors: Dictionary[StringName, Color]) -> void:
	if colors.is_empty():
		return
	var painted: Dictionary[Material, Material] = {}
	for node: Node in stadium.find_children("*"):
		if node is StadiumSeats:
			var seats := node as StadiumSeats
			seats.seat_mesh = seats.seat_mesh.duplicate()
			for i in seats.seat_mesh.get_surface_count():
				var plain: Material = seats.seat_mesh.surface_get_material(i)
				(seats.seat_mesh as ArrayMesh).surface_set_material(
					i, _paint(plain, colors, painted)
				)
		elif node is MeshInstance3D and (node as MeshInstance3D).mesh is ArrayMesh:
			var model := node as MeshInstance3D
			for i in model.mesh.get_surface_count():
				var plain: Material = model.mesh.surface_get_material(i)
				var paint: Material = _paint(plain, colors, painted)
				if paint != plain:
					model.set_surface_override_material(i, paint)


## Shows the court of `venue` on the video boards of `stadium`.
static func _show_court_on_boards(stadium: Node, venue: Venue) -> void:
	var boards: Array[Node] = stadium.find_children("Screen*", "MeshInstance3D")
	if boards.is_empty():
		return
	var picture: ShaderMaterial = (
		((boards[0] as MeshInstance3D).mesh as QuadMesh).material.duplicate()
	)
	picture.set_shader_parameter(&"court_color", _rgb(venue.drawn_court_color))
	picture.set_shader_parameter(&"field_color", _rgb(venue.drawn_surround_color))
	picture.set_shader_parameter(&"wall_color", _rgb(venue.drawn_wall_color))
	for board: MeshInstance3D in boards:
		board.material_override = picture


static func _rgb(color: Color) -> Vector3:
	return Vector3(color.r, color.g, color.b)


## `material` in its color of `colors`; itself if it has none. `painted` keeps those made before.
static func _paint(
	material: Material,
	colors: Dictionary[StringName, Color],
	painted: Dictionary[Material, Material]
) -> Material:
	var built := material as BaseMaterial3D
	if not built or StringName(built.resource_name) not in colors:
		return material
	if not painted.has(built):
		var paint: BaseMaterial3D = built.duplicate()
		paint.albedo_color = colors[StringName(built.resource_name)]
		if paint.emission_enabled:
			paint.emission = paint.albedo_color
		painted[built] = paint
	return painted[built]


## Puts the four floodlights where the lamps of the stadium are, `at` and mirrored, pointing at the
## court's halves. From closer by, they shine wider.
func _place_floodlights(at: Vector3) -> void:
	for light: SpotLight3D in _floodlights.get_children():
		var side := Vector3(signf(light.position.x), 1.0, signf(light.position.z))
		var aim := Vector3(0.0, 0.0, FLOODLIGHT_AIM * side.z)
		light.look_at_from_position(at * side, aim)
		var distance: float = (at * side).distance_to(aim)
		light.spot_angle = rad_to_deg(atan(FLOODLIGHT_REACH / distance))


## Shows the meshes `venue` has of its own (see Venue.props_path) in `parent` and below it.
static func swap_props(parent: Node, venue: Venue) -> void:
	if venue.props_path.is_empty():
		return
	var models: Array[Node] = parent.find_children("*", "MeshInstance3D", true, false)
	if parent is MeshInstance3D:
		models.append(parent)
	for model: MeshInstance3D in models:
		if not model.mesh or not model.mesh.resource_path.ends_with(".res"):
			continue
		var path: String = venue.props_path.path_join(model.mesh.resource_path.get_file())
		if ResourceLoader.exists(path):
			model.mesh = load(path)


## Gives the blue props in `parent` and below it (see PROP_MATERIALS) the color `color`.
static func color_props(parent: Node, color: Color) -> void:
	var painted: Dictionary[Material, Material] = {}
	var models: Array[Node] = parent.find_children("*", "MeshInstance3D", true, false)
	if parent is MeshInstance3D:
		models.append(parent)
	for model: MeshInstance3D in models:
		for i in model.mesh.get_surface_count() if model.mesh else 0:
			var built := model.mesh.surface_get_material(i) as BaseMaterial3D
			if not built or built.resource_name not in PROP_MATERIALS:
				continue
			if not painted.has(built):
				painted[built] = built.duplicate()
				(painted[built] as BaseMaterial3D).albedo_color = color
			model.set_surface_override_material(i, painted[built])


## Covers the court and its surround with `surface`, in the paint of `venue` if it has its own.
func _lay_surface(surface: CourtSurface, venue: Venue) -> void:
	var court_material: Material = surface.court_material
	var surround_material: Material = surface.surround_material
	if venue.surface == surface.type and venue.court_material:
		court_material = venue.court_material
		surround_material = venue.surround_material
	elif surface.type == CourtSurface.Type.HARD and venue.is_court_painted:
		court_material = _court_paint(court_material, venue.drawn_court_color)
		surround_material = _court_paint(surround_material, venue.drawn_surround_color)
	var court_materials: Dictionary[StringName, Material] = {
		COURT_MATERIAL: court_material, LINE_MATERIAL: surface.line_material
	}
	if not surface.shows_paint:
		court_materials[PAINT_MATERIAL] = NO_PAINT
	_replace_materials(_court_model, court_materials)
	court_materials[SURROUND_MATERIAL] = surround_material
	_replace_materials(_bowl.get_node(^"Courtside"), {SURROUND_MATERIAL: surround_material})
	# The other courts of a small tournament or a training ground
	if venue.is_practice:
		_replace_materials(_bowl.get_node(^"Courtside"), court_materials)
	elif _bowl.has_node(^"Grounds"):
		_replace_materials(_bowl.get_node(^"Grounds"), court_materials)


## `paint` in `color` (see Venue.drawn_court_color).
static func _court_paint(paint: Material, color: Color) -> Material:
	var painted: ShaderMaterial = paint.duplicate()
	painted.set_shader_parameter(&"paint_color", Color(color * Venue.COURT_PAINT_SHARE, 1.0))
	return painted


## Shows the surfaces of `model` whose material has one of the names with that material instead.
func _replace_materials(model: MeshInstance3D, materials: Dictionary[StringName, Material]) -> void:
	for i in model.mesh.get_surface_count():
		var built: Material = model.mesh.surface_get_material(i)
		if built and materials.has(built.resource_name):
			model.set_surface_override_material(i, materials[built.resource_name])


func _light_session() -> void:
	var is_lit: bool = night_session or GlobalGameData.venue().is_indoor
	_world_environment.environment = night_environment if is_lit else day_environment
	GraphicsSettings.apply_to(_world_environment)
	_sun.visible = not is_lit
	_floodlights.visible = is_lit
	_baked_light.light_data = night_light if is_lit else day_light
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
## show the player's racket, the bag is the one that goes with it.
func show_bench_equipment(players: Array[Player]) -> void:
	for i in players.size():
		_equip_bench(_benches[i], players[i].player_data)


## Gives each bench the racket of a random player, the spare rackets and the bag of a bench
## sharing its brand, e.g. for a stadium without a match.
func show_random_bench_equipment() -> void:
	var players: Array[PlayerData] = GlobalGameData.get_players()
	for bench in _benches:
		_equip_bench(bench, players.pick_random())


## Shows the racket of `player` as the spare rackets of `bench`, and the bag that goes with it.
func _equip_bench(bench: Node3D, player: PlayerData) -> void:
	for prop in bench.get_children():
		if prop is Racket:
			(prop as Racket).show_design(player.racket, player.grip_color)
		elif prop is TennisBag:
			(prop as TennisBag).design = player.racket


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
