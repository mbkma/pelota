## A player standing at ease, as the player select menu shows the selected ones: the player's model
## (its body, kit and racket) in a small world of its own. Light, camera and ground are in the
## scene.
class_name PlayerPreview
extends SubViewportContainer

var _shown: PlayerData

@onready var _model: Model = %Model


## Shows `player`.
func show_player(player: PlayerData) -> void:
	if player == _shown:
		return
	_shown = player
	_model.load_body(player.body)
	_model.load_appearance(player.appearance)
	_model.load_handedness(player.is_left_handed())
	_model.racket.show_design(player.racket)
