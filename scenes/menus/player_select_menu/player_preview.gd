## A player standing at ease, as the player select menu shows the selected ones: the player's model
## (its body, kit and racket) in a small world of its own. Light, camera and ground are in the
## scene.
class_name PlayerPreview
extends SubViewportContainer

var _shown: PlayerData
var _worn: KitDesign

@onready var _model: Model = %Model


## Shows `player` in the outfit `worn`, or else in its usual one.
func show_player(player: PlayerData, worn: KitDesign = null) -> void:
	if player == _shown and worn == _worn:
		return
	_shown = player
	_worn = worn
	_model.load_body(player.body)
	_model.load_appearance(player.appearance, worn)
	_model.load_handedness(player.is_left_handed())
	_model.racket.show_design(player.racket, player.grip_color)
