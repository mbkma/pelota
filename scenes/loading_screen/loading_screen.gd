## The loading screen, with a random tip about the game under the progress bar. A long load
## shows another tip whenever the TipTimer runs out; a tip is never shown twice in a row.
extends LoadingScreen

## Index in tips of the tip shown last, also by an earlier loading screen
static var _last_tip: int = -1

## The tips. Controls are named for keyboard and mouse, the keyboard alone, then the gamepad: "left
## click / J / A" (see KeyboardInput and GamepadInput).
@export_multiline var tips: PackedStringArray = []

@onready var _tip_label: Label = %TipLabel


func _ready() -> void:
	_show_next_tip()


func _show_next_tip() -> void:
	if _last_tip < 0:
		_last_tip = randi() % tips.size()
	# Any tip but the last one
	var tip: int = randi() % (tips.size() - 1)
	if tip >= _last_tip:
		tip += 1
	_last_tip = tip
	_tip_label.text = tips[tip]
