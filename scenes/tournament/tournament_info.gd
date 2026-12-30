## A tournament of the tour: its name, place, time of the year and what it is played on (see the
## resources in scenes/tournament/events/).
class_name TournamentInfo
extends Resource

const US_OPEN_PATH: String = "res://scenes/tournament/events/us_open.tres"

@export var display_name: String = ""
@export var location: String = ""
## Three-letter code of the country, whose players the crowd is for
@export var country_code: String = ""
## Week of the year in which it begins (see SeasonCalendar)
@export_range(1, 48) var week: int = 1
## The season it is held in first, and how many seasons go by until the next time
@export var first_season: int = 1
@export var every_seasons: int = 1
@export var category: TournamentCategory
@export var surface: CourtSurface.Type = CourtSurface.Type.HARD
## The stadium it is played in
@export var venue: Venue


## Whether it is held in the season `number`.
func is_held_in(number: int) -> bool:
	return number >= first_season and (number - first_season) % every_seasons == 0


## The Grand Slam tournament of `at_venue`.
static func grand_slam(at_venue: Venue) -> TournamentInfo:
	for info in SeasonCalendar.load_calendar().events:
		if info.venue == at_venue:
			return info
	return us_open()


static func us_open() -> TournamentInfo:
	return load(US_OPEN_PATH)


func court_surface() -> CourtSurface:
	return venue.court_surface() if venue else CourtSurface.of_type(surface)
