## What the ratings and the energy of the career do on court, in words and km/h.
class_name SkillEffect
extends RefCounted

const STROKES: HumanStrokes = preload("res://scenes/player/controllers/human_strokes.tres")
## Change of a skill since the start of the season from which it is worth a mention
const WORTH_A_MENTION: float = 1.0

var _career: Career


func _init(career: Career) -> void:
	_career = career


## How `skill` shows in the match and how much of it is new this season, "" if it has no number.
func text_of(skill: Skill) -> String:
	var speeds: Vector2 = _speeds(skill)
	if speeds == Vector2.ZERO:
		return ""
	var change: int = roundi(speeds.y) - roundi(speeds.x)
	var text: String = tr("%s: up to %d km/h")
	text = text % [tr(skill.display_name), roundi(speeds.y)]
	if change != 0:
		text += " (%+d km/h)" % change
	return text


## How the player comes on court: fresh or tired, and with what they have trained.
func match_notes() -> PackedStringArray:
	var notes: PackedStringArray = [_energy_text()]
	var gains: Dictionary[Skill, float] = {}
	for skill in _career.rules.skills:
		gains[skill] = skill.value(_career.stats) - skill.value(_career.season_start_stats)
	var skills: Array[Skill] = gains.keys()
	skills.sort_custom(func(a: Skill, b: Skill) -> bool: return gains[a] > gains[b])
	var best: Skill = skills[0]
	if gains[best] >= WORTH_A_MENTION:
		var text: String = text_of(best)
		if text.is_empty():
			text = (tr("%s: %+.1f since the season began") % [tr(best.display_name), gains[best]])
		notes.append(text)
	return notes


func _energy_text() -> String:
	if _career.freshness() < 0.75:
		return tr("Exhausted: slow feet, and mistakes will come early. Keep the points short.")
	if _career.freshness() < 1.0:
		return tr("Tired: your legs will get heavy in a long match.")
	return tr("Fresh legs: you can run all day.")


## Full pace (km/h) of the stroke `skill` is about, at the start of the season (x) and now (y);
## zero if it is not about one.
func _speeds(skill: Skill) -> Vector2:
	var before: PlayerStatsProfile = _career.season_start_stats
	var now: PlayerStatsProfile = _career.stats
	if &"serve_power" in skill.ratings:
		return Vector2(
			STROKES.full_serve_speed(before.serve_power01()),
			STROKES.full_serve_speed(now.serve_power01())
		)
	for is_backhand: bool in [false, true]:
		if (&"backhand" if is_backhand else &"forehand") in skill.ratings:
			return Vector2(
				STROKES.full_stroke_speed(is_backhand, before.shot_side_skill01(is_backhand)),
				STROKES.full_stroke_speed(is_backhand, now.shot_side_skill01(is_backhand))
			)
	return Vector2.ZERO
