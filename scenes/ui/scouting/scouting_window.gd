## Window with the ScoutingCard, opened from the pause menu and from the draw of a tournament.
@tool
class_name ScoutingWindow
extends OverlaidWindow

@onready var _card: ScoutingCard = %ScoutingCard


func open(player: PlayerData, findings: PackedStringArray = []) -> void:
	_card.show_player(player, findings)
	show()
