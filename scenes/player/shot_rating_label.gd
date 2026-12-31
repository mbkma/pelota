## Short rating of the last shot (e.g. "PERFECT!") rising above the player and fading out (see
## ShotFeedback). Starts where the label is placed in the scene, or ahead of the player's eyes when
## the match is seen through them.
class_name ShotRatingLabel
extends Label3D

## How long the rating shows
@export_range(0.1, 5.0, 0.1, "suffix:s") var show_time: float = 1.4
## How far it rises meanwhile
@export_range(0.0, 2.0, 0.05, "suffix:m") var rise: float = 0.8
@export var player: Player
@export_group("First person")
## How far ahead of the player's own eyes, and below the line they look along, it starts
@export_range(0.5, 10.0, 0.1, "suffix:m") var sign_distance: float = 5.0
@export_range(-2.0, 3.0, 0.05, "suffix:m") var sign_below: float = 1.4

var _tween: Tween
## How far (m) it has risen
var _risen: float = 0.0

@onready var _start: Vector3 = position


func _process(_delta: float) -> void:
	if not visible:
		return
	if player.first_person_camera.current:
		global_position = player.first_person_camera.sign_point(sign_distance, sign_below - _risen)
	else:
		position = _start + Vector3.UP * _risen


## Shows `rating` in `color`, unless ratings are turned off in the UI settings.
func show_rating(rating: String, color: Color) -> void:
	if not UiSettings.is_shown(UiSettings.Element.SHOT_RATING):
		return
	text = rating
	modulate = color
	_risen = 0.0
	show()
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel()
	var rising: PropertyTweener = _tween.tween_property(self, ^"_risen", rise, show_time)
	rising.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	var fading: PropertyTweener = _tween.tween_property(self, ^"modulate:a", 0.0, show_time * 0.5)
	fading.set_delay(show_time * 0.5)
	_tween.chain().tween_callback(hide)
