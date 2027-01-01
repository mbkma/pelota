## A drill in the drill menu, with the best medal won in it.
class_name DrillRow
extends Button

var drill: Drill

@onready var _medal_icon: MedalIcon = %MedalIcon


func show_drill(shown: Drill) -> void:
	drill = shown
	text = drill.title
	_medal_icon.visible = not drill.is_partner_practice()
	_medal_icon.medal = DrillRecords.best_medal(drill)
