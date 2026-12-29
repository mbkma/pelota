## Logo of the event on a TV graphic: the US Open's, or the emblem on the boards of the tournament
## played instead.
class_name EventLogo
extends TextureRect


func _ready() -> void:
	if not GlobalGameData.venue().is_us_open():
		texture = UsOpenLogos.emblem(GlobalGameData.boards())
