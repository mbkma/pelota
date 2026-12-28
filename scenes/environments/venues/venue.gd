## Where a match is played: the stadium around the court, its boards, colors and light, and the
## court it has. The venues are the .tres files beside this script; the US Open's is the stadium the
## stadium scene comes with. A venue only names its big files, so the menus can list it without
## loading a stadium.
class_name Venue
extends Resource

const US_OPEN_BOARDS: String = "res://scenes/environments/us_open/sponsor_logos.png"
const US_OPEN: String = "res://scenes/environments/venues/us_open.tres"
## The venues a match outside a tournament can be played at
const PATHS: PackedStringArray = [
	US_OPEN,
	"res://scenes/environments/venues/australian_open.tres",
	"res://scenes/environments/venues/roland_garros.tres",
	"res://scenes/environments/venues/wimbledon.tres",
]

## The tournament, and the name of its court as on TV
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

@export_group("Colors")
## The court and what is around it in pictures of it: the replay of a close call, the video boards
@export var drawn_court_color: Color = Color(0.13, 0.3, 0.6)
@export var drawn_surround_color: Color = Color(0.2, 0.44, 0.33)
@export var drawn_wall_color: Color = Color(0.08, 0.18, 0.5)
## Color of the umpire's chair, the mats, benches and camera covers; transparent for the US Open's
@export var prop_color: Color = Color.TRANSPARENT
## The score panel of the broadcast, its edge and the color of its captions
@export var panel_color: Color = Color(0.06, 0.07, 0.22)
@export var panel_edge_color: Color = Color(0.26, 0.3, 0.78)
@export var caption_color: Color = Color(0.97, 0.8, 0.24)


static func us_open() -> Venue:
	return load(US_OPEN)


static func all() -> Array[Venue]:
	var venues: Array[Venue] = []
	for path in PATHS:
		venues.append(load(path))
	return venues


## The first venue with a court of `type`.
static func with_surface(type: CourtSurface.Type) -> Venue:
	for venue in all():
		if venue.surface == type:
			return venue
	return us_open()


func is_us_open() -> bool:
	return resource_path == US_OPEN


func court_surface() -> CourtSurface:
	return CourtSurface.of_type(surface)


func boards() -> Texture2D:
	return load(boards_path)


## Its seats, null for the US Open's.
func seating() -> StadiumSeating:
	return load(seating_path) as StadiumSeating if seating_path else null
