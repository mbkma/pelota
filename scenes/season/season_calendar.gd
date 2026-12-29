## The year on the tour: twelve months of four weeks, and the tournaments in the order they are
## played.
class_name SeasonCalendar
extends Resource

const PATH: String = "res://scenes/season/calendar.tres"
const WEEKS_PER_MONTH: int = 4
const MONTHS: PackedStringArray = [
	"Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"
]
## Weeks of a season; the first is week 1
const WEEKS: int = 48

@export var events: Array[TournamentInfo] = []


static func load_calendar() -> SeasonCalendar:
	return load(PATH)


## "Aug, week 3"
static func date_text(week: int) -> String:
	return (
		TranslationServer.translate("%s, week %d")
		% [month_text(week), (week - 1) % WEEKS_PER_MONTH + 1]
	)


static func month_text(week: int) -> String:
	@warning_ignore("integer_division")
	return TranslationServer.translate(MONTHS[(week - 1) / WEEKS_PER_MONTH])


## Indices of the tournaments that begin in `week`.
func events_starting_in(week: int) -> Array[int]:
	var indices: Array[int] = []
	for index in events.size():
		if events[index].week == week:
			indices.append(index)
	return indices
