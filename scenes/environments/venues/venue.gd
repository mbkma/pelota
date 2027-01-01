## Where a match is played: the stadium around the court, its boards, colors and light, and the
## court it has. The venues of the Grand Slam tournaments are the .tres files beside this script;
## the US Open's is the stadium the stadium scene comes with. Those of the other tournaments are in
## the folder tour/: they share a few stadiums, each painted in the tournament's colors. The
## training grounds are in practice/. A venue only names its big files, so the menus can list it
## without loading a stadium.
class_name Venue
extends Resource

const US_OPEN_BOARDS: String = "res://scenes/environments/us_open/sponsor_logos.png"
const US_OPEN: String = "res://scenes/environments/venues/us_open.tres"
## The venues of the Grand Slam tournaments
const PATHS: PackedStringArray = [
	US_OPEN,
	"res://scenes/environments/venues/australian_open.tres",
	"res://scenes/environments/venues/roland_garros.tres",
	"res://scenes/environments/venues/wimbledon.tres",
]

## Smaller venues a match outside a tournament can be played at, too: every stadium and surface
const TOUR_PATHS: PackedStringArray = [
	"res://scenes/environments/venues/tour/madrid_masters.tres",
	"res://scenes/environments/venues/tour/miami_masters.tres",
	"res://scenes/environments/venues/tour/season_finals.tres",
	"res://scenes/environments/venues/tour/tokyo_cup.tres",
	"res://scenes/environments/venues/tour/berlin_cup.tres",
	"res://scenes/environments/venues/tour/gstaad_trophy.tres",
	"res://scenes/environments/venues/tour/mallorca_trophy.tres",
	"res://scenes/environments/venues/tour/prague_challenger.tres",
	"res://scenes/environments/venues/tour/canberra_challenger.tres",
	"res://scenes/environments/venues/tour/nottingham_challenger.tres",
]
## The training grounds, by CourtSurface.Type
const PRACTICE_PATHS: Dictionary[CourtSurface.Type, String] = {
	CourtSurface.Type.HARD: "res://scenes/environments/venues/practice/hard.tres",
	CourtSurface.Type.CLAY: "res://scenes/environments/venues/practice/clay.tres",
	CourtSurface.Type.GRASS: "res://scenes/environments/venues/practice/grass.tres",
}
## What the paint colors of a hard court are multiplied with: drawn colors are how it looks in the
## sun.
const COURT_PAINT_SHARE: float = 0.72
## Altitude (m) from which it is worth a word, and the usual wind (m/s) up to which it is called so
const HIGH_ALTITUDE: float = 300.0
const WIND_NAMES: Dictionary[float, String] = {1.3: "Calm", 2.3: "Light wind", 5.0: "Windy"}

## The tournament, and the name of its court as on TV, empty for a court without one
@export var display_name: String = ""
@export var court_name: String = ""
@export var surface: CourtSurface.Type = CourtSurface.Type.HARD
## The stadium (see VenueBuilder), its seats, and its light baked for the day and the night session;
## empty for the US Open's, which are in the stadium scene
@export_file("*.tscn") var stadium_path: String = ""
@export_file("*.res") var seating_path: String = ""
@export_file("*.lmbake") var day_light_path: String = ""
@export_file("*.lmbake") var night_light_path: String = ""
## The logos on its boards, laid out like the US Open's (see UsOpenLogos)
@export_file("*.png") var boards_path: String = US_OPEN_BOARDS
## The print of the towels on the benches (see towel.gdshader)
@export var towel: Texture2D
## Paint of a hard court and of the surround; empty for the surface's own
@export var court_material: Material
@export var surround_material: Material

@export_group("Court")
## How much faster this court is than others of its surface, and how much higher the ball bounces
@export_range(0.8, 1.2, 0.01) var court_speed: float = 1.0
@export_range(0.9, 1.1, 0.01) var court_bounce: float = 1.0

@export_group("Weather")
## Height above the sea: the ball flies faster through thin air.
@export_range(0.0, 3000.0, 10.0, "suffix:m") var altitude: float = 0.0
## Usual temperature by day in the week of the tournament
@export_range(0.0, 45.0, 1.0, "suffix:°C") var temperature: float = 22.0
## Usual wind down on the court; none indoors
@export_range(0.0, 5.0, 0.1, "suffix:m/s") var wind: float = 1.5

@export_group("Stadium")
## Share of the seats that are taken when a big stadium is full
@export_range(0.0, 1.0, 0.05) var crowd_share: float = 1.0
## Share of the places for photographers and TV cameras beside the court that are used
@export_range(0.0, 1.0, 0.05) var press_share: float = 1.0
## How it sounds: its echo, its crowd and what is around it
@export var acoustics: VenueAcoustics
## Whether there is a closed roof: the lamps are always on
@export var is_indoor: bool = false
## Whether the players have to wear white here
@export var is_all_white: bool = false
## Whether it is a training ground: without clocks, panels and TV cameras
@export var is_practice: bool = false
## Where the cameras behind the baselines stand (see MatchCameras.set_up); null for the places in
## the stadium scene, which are in the stands of a big stadium
@export var camera_places: PackedScene
## Where the floodlight in the corner towards +x and +z is; the other three mirror it.
@export_custom(PROPERTY_HINT_NONE, "suffix:m") var floodlight_position := Vector3(27, 37.5, 33)

@export_group("Colors")
## The court and what is around it in pictures of it: the replay of a close call, the video boards
@export var drawn_court_color: Color = Color(0.13, 0.3, 0.6)
@export var drawn_surround_color: Color = Color(0.2, 0.44, 0.33)
@export var drawn_wall_color: Color = Color(0.08, 0.18, 0.5)
## Color of the umpire's chair, the mats, benches and camera covers; transparent for the US Open's
@export var prop_color: Color = Color.TRANSPARENT
## Folder with the venue's own things on the court: a mesh there takes the place of the US Open's
## with the same file name (net_model.res, umpire_chair.res, bench_box.res...); empty for none
@export_dir var props_path: String = ""
## Whether the net posts have the light bars of the electronic line calling
@export var has_net_lights: bool = true
## How much farther out than at the US Open the clocks and panels on the walls behind the
## baselines are
@export_custom(PROPERTY_HINT_NONE, "suffix:m") var display_shift: float = 0.0
## What the ball kids wear; null for their usual kit
@export var ball_kid_kit: KitDesign
## Share of the spectators who surely come in white or light blue
@export_range(0.0, 1.0, 0.05) var light_clothes: float = 0.0
## Whether a hard court is painted in the colors above (it needs no court_material then)
@export var is_court_painted: bool = false
## Paint of the stadium: the seats, the walls and boards, their trim, and the roof's or tents'
## canvas; transparent to leave them as they are built
@export var seat_color: Color = Color.TRANSPARENT
@export var wall_color: Color = Color.TRANSPARENT
@export var trim_color: Color = Color.TRANSPARENT
@export var canvas_color: Color = Color.TRANSPARENT
## The score panel of the broadcast, its edge and the color of its captions
@export var panel_color: Color = Color(0.06, 0.07, 0.22)
@export var panel_edge_color: Color = Color(0.26, 0.3, 0.78)
@export var caption_color: Color = Color(0.97, 0.8, 0.24)

## Its court, made once: the chances of simulated matches are kept by it.
var _court: CourtSurface


static func us_open() -> Venue:
	return load(US_OPEN)


## The venues of the Grand Slam tournaments
static func all() -> Array[Venue]:
	var venues: Array[Venue] = []
	for path in PATHS:
		venues.append(load(path))
	return venues


## Every venue a match outside a tournament can be played at
static func for_matches() -> Array[Venue]:
	var venues: Array[Venue] = all()
	for path in TOUR_PATHS:
		venues.append(load(path))
	venues.append_array(Mods.venues)
	return venues


## The training ground with a court of `type`
static func practice(type: CourtSurface.Type) -> Venue:
	return load(PRACTICE_PATHS[type])


## The first venue with a court of `type`.
static func with_surface(type: CourtSurface.Type) -> Venue:
	for venue in all():
		if venue.surface == type:
			return venue
	return us_open()


func is_us_open() -> bool:
	return resource_path == US_OPEN


func court_surface() -> CourtSurface:
	if not _court:
		_court = CourtSurface.of_type(surface).tuned(court_speed, court_bounce)
	return _court


## How its court plays and the weather to expect ("Fast court  |  Low bounce  |  24 °C  |  Windy")
func play_text() -> String:
	var parts: PackedStringArray = [court_surface().play_text()]
	if not GameplaySettings.has_weather():
		return parts[0]
	if altitude >= HIGH_ALTITUDE:
		parts.append(TranslationServer.translate("%d m above the sea") % roundi(altitude))
	if is_indoor:
		parts.append(TranslationServer.translate("Indoors"))
		return "  |  ".join(parts)
	parts.append("%d °C" % roundi(temperature))
	for limit in WIND_NAMES:
		if wind <= limit:
			parts.append(TranslationServer.translate(WIND_NAMES[limit]))
			break
	return "  |  ".join(parts)


## The paint of the stadium's materials, by their names; without those that stay as they are.
func paint() -> Dictionary[StringName, Color]:
	var colors: Dictionary[StringName, Color] = {
		&"seat": seat_color,
		&"wall": wall_color,
		&"tier_wall": wall_color,
		&"fascia": trim_color,
		&"ribbon": trim_color,
		&"membrane": canvas_color,
	}
	for material: StringName in colors.keys():
		if colors[material].a == 0.0:
			colors.erase(material)
	return colors


func boards() -> Texture2D:
	return load(boards_path)


## Its seats, null for the US Open's.
func seating() -> StadiumSeating:
	return load(seating_path) as StadiumSeating if seating_path else null
