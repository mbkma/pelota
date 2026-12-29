## Asks for the decision that has come up (see CareerEvent). It stays until one is taken.
@tool
class_name EventWindow
extends OverlaidWindow

signal decided

var _season: Season

@onready var _text_label: Label = %TextLabel
@onready var _choices: Array[Node] = %Choices.get_children()


func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint():
		return
	close_button.hide()
	for i in _choices.size():
		(_choices[i].get_node(^"Button") as Button).pressed.connect(_on_choice_pressed.bind(i))


func open(season: Season) -> void:
	_season = season
	var event: CareerEvent = season.career.pending_event
	title = tr(event.title)
	_text_label.text = event.text(season.career)
	var rank: int = season.rank_of(season.player)
	for i in _choices.size():
		(_choices[i] as Control).visible = i < event.choices.size()
		if i >= event.choices.size():
			continue
		var choice: CareerChoice = event.choices[i]
		(_choices[i].get_node(^"Button") as Button).text = tr(choice.title)
		var effect: String = choice.effect_text(season.career.money_of(choice, rank))
		(_choices[i].get_node(^"EffectLabel") as Label).text = (
			effect if effect or event == season.career.rules.injury_event else tr("Nothing changes")
		)
	show()
	# After the window has taken the focus from what is behind it
	await get_tree().process_frame
	if visible:
		(_choices[0].get_node(^"Button") as Button).grab_focus()


func _on_choice_pressed(index: int) -> void:
	_season.career.pending_event.choices[index].take(_season)
	decided.emit()
	close()
