## A tournament of the tour: its name, place, time of the year and what it is played on (see the
## resources in scenes/tournament/events/).
class_name TournamentInfo
extends Resource

const US_OPEN_PATH: String = "res://scenes/tournament/events/us_open.tres"

@export var display_name: String = ""
@export var location: String = ""
## Three-letter code of the country, whose players the crowd is for
@export var country_code: String = ""
## Month it is played in, as on a calendar (e.g. "Aug")
@export var month: String = ""
@export var category: TournamentCategory
@export var surface: CourtSurface.Type = CourtSurface.Type.HARD
## Whether the stadium shows the boards and logos of the US Open; it shows the game's own at the
## other tournaments
@export var us_open_boards: bool = false


static func us_open() -> TournamentInfo:
	return load(US_OPEN_PATH)


func court_surface() -> CourtSurface:
	return CourtSurface.of_type(surface)
