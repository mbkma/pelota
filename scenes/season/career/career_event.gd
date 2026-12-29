## Something that comes up between two weeks and asks for a decision. The resources in
## scenes/season/career/events are those that can happen.
class_name CareerEvent
extends Resource

const NOBODY: int = -1

@export var title: String = ""
@export_multiline var description: String = ""
@export var choices: Array[CareerChoice] = []
@export_group("Only If")
## Energy the player has at most
@export_range(0.0, 100.0, 1.0) var highest_energy: float = 100.0
@export_range(0.0, 100.0, 1.0) var lowest_popularity: float = 0.0
@export var needs_rival: bool = false
## Somebody of the team it is about: only with one in the role, and the trust of the choices counts
## for them; NOBODY otherwise
@export var role: int = NOBODY
## Trust of that person at least and at most
@export_range(0.0, 100.0, 1.0) var lowest_trust: float = 0.0
@export_range(0.0, 100.0, 1.0) var highest_trust: float = 100.0
## Whether a tournament has to be entered for one of the coming weeks
@export var needs_entry: bool = false


func can_happen(career: Career, has_rival: bool, has_entry: bool) -> bool:
	return (
		(has_entry or not needs_entry)
		and career.energy <= highest_energy
		and career.popularity >= lowest_popularity
		and (has_rival or not needs_rival)
		and _fits_team(career)
	)


## The description with whom or what it is about: {member} of the team, {injury} and {weeks}.
func text(career: Career) -> String:
	var values: Dictionary = {
		"injury": TranslationServer.translate(career.injury), "weeks": career.injury_weeks
	}
	if career.staff.has(role):
		values["member"] = career.staff[role].full_name
	var type: InjuryType = InjuryCare.current(career)
	values["effect"] = TranslationServer.translate(type.effect) if type else ""
	return TranslationServer.translate(description).format(values)


func _fits_team(career: Career) -> bool:
	if role == NOBODY:
		return true
	var trust: float = career.trust.get(role, 50.0)
	return career.staff.has(role) and trust >= lowest_trust and trust <= highest_trust
