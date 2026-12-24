## Short rating of the last shot (e.g. "PERFECT!") rising above the player and fading out (see
## ShotFeedback). Starts where the label is placed in the scene.
class_name ShotRatingLabel
extends Label3D

## How long the rating shows
@export_range(0.1, 5.0, 0.1, "suffix:s") var show_time: float = 1.4
## How far it rises meanwhile
@export_range(0.0, 2.0, 0.05, "suffix:m") var rise: float = 0.8

var _tween: Tween

@onready var _start_height: float = position.y


## Shows `rating` in `color`, unless ratings are turned off in the UI settings.
func show_rating(rating: String, color: Color) -> void:
	if not UiSettings.is_shown(UiSettings.Element.SHOT_RATING):
		return
	text = rating
	modulate = color
	position.y = _start_height
	show()
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel()
	var rising: PropertyTweener = _tween.tween_property(
		self, ^"position:y", _start_height + rise, show_time
	)
	rising.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	var fading: PropertyTweener = _tween.tween_property(self, ^"modulate:a", 0.0, show_time * 0.5)
	fading.set_delay(show_time * 0.5)
	_tween.chain().tween_callback(hide)
