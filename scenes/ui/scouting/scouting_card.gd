## The scouting note on an opponent: the patterns to expect, the weak spots to play to (see
## ScoutingReport), what the match has shown so far and, in a season, how the player themselves
## comes on court. Shown before a match (see WarmUp) and in the ScoutingWindow.
class_name ScoutingCard
extends PanelContainer

@export var note_scene: PackedScene

@onready var _name_label: Label = %NameLabel
@onready var _flag: CountryFlag = %CountryFlag
@onready var _patterns: VBoxContainer = %Patterns
@onready var _weak_spots: VBoxContainer = %WeakSpots
@onready var _match_part: Control = %MatchPart
@onready var _findings: VBoxContainer = %Findings
@onready var _own_part: Control = %OwnPart
@onready var _own_notes: VBoxContainer = %OwnNotes


## The report on `player`, with the `findings` of the match so far (see MatchScout).
func show_player(player: PlayerData, findings: PackedStringArray = []) -> void:
	var report: ScoutingReport = ScoutingReport.of(player)
	_name_label.text = player.full_name()
	_flag.country_code = player.country_code
	_clear(_patterns)
	for pattern in report.patterns:
		_add_note(_patterns, tr(pattern.description), tr(pattern.tip))
	_clear(_weak_spots)
	for weak_spot in report.weak_spots:
		_add_note(_weak_spots, tr(weak_spot.description), tr(weak_spot.tip))
	_clear(_findings)
	for finding in findings:
		_add_note(_findings, finding)
	_match_part.visible = not findings.is_empty()
	_show_own_part()


func _show_own_part() -> void:
	_clear(_own_notes)
	var season: Season = GlobalGameData.season
	_own_part.visible = season != null
	if season == null:
		return
	for text in SkillEffect.new(season.career).match_notes():
		_add_note(_own_notes, text)


func _add_note(list: VBoxContainer, text: String, tip: String = "") -> void:
	var note: ScoutingNote = note_scene.instantiate()
	list.add_child(note)
	note.show_note(text, tip)


static func _clear(list: VBoxContainer) -> void:
	for note in list.get_children():
		list.remove_child(note)
		note.queue_free()
