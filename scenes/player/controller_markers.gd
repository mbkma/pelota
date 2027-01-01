## Shows what a player's controller reports, as far as it is turned on in the UI settings: the
## stroke indicator above the head, and painted on the court where the shot is aimed and where to
## stand to meet the ball.
class_name ControllerMarkers
extends Node

@export var player: Player
## Where the shot is aimed, and the area it may land in
@export var ball_aim_marker: BallAimMarker
## Where to stand to meet the incoming ball (for controllers that provide it), colored by how well
## the player stands there
@export var ideal_position_marker: IdealPositionMarker
## Circle above the head while the stroke button can be used (see StrokeIndicator)
@export var stroke_indicator: StrokeIndicator
@export_group("First person")
## How far ahead of the player's own eyes, and below the line they look along, the circle is
@export_range(0.5, 10.0, 0.1, "suffix:m") var sign_distance: float = 4.0
@export_range(-2.0, 3.0, 0.05, "suffix:m") var sign_below: float = 1.5

@onready var _indicator_place: Vector3 = stroke_indicator.position


func update(controller: Controller) -> void:
	_update_stroke_indicator(
		controller.get_stroke_indicator_quality(), controller.get_stroke_indicator_load()
	)
	_update_ideal_position(controller.get_ideal_position(), controller.get_ideal_range())
	_update_aim(controller)


## `quality` is null while the stroke button cannot be used.
func _update_stroke_indicator(quality: Variant, load01: float) -> void:
	stroke_indicator.visible = (
		quality != null and UiSettings.is_shown(UiSettings.Element.STROKE_INDICATOR)
	)
	if stroke_indicator.visible:
		stroke_indicator.show_shot(quality, load01)
		if player.first_person_camera.current:
			stroke_indicator.global_position = player.first_person_camera.sign_point(
				sign_distance, sign_below
			)
		else:
			stroke_indicator.position = _indicator_place


## Colors the marker at `ideal` (null hides it) by how far the player stands from `ideal_range`,
## the range it may meet the ball from.
func _update_ideal_position(ideal: Variant, ideal_range: PackedVector3Array) -> void:
	ideal_position_marker.visible = (
		ideal != null and UiSettings.is_shown(UiSettings.Element.POSITION_MARKER)
	)
	if ideal == null:
		return
	ideal_position_marker.global_position = _on_court(ideal)
	var closest: Vector3 = ideal
	if ideal_range.is_empty():
		ideal_position_marker.hide_range()
	else:
		ideal_position_marker.show_range(ideal_range[0], ideal_range[1])
		closest = Geometry3D.get_closest_point_to_segment(
			player.global_position, ideal_range[0], ideal_range[1]
		)
	var offset: Vector3 = closest - player.global_position
	offset.y = 0.0
	ideal_position_marker.set_quality(ContactQuality.positioning(offset.length()))


func _update_aim(controller: Controller) -> void:
	var aim: Variant = controller.get_aim_marker_position()
	var element: UiSettings.Element = (
		UiSettings.Element.AIM_MARKER
		if controller is HumanController
		else UiSettings.Element.AI_AIM_MARKER
	)
	ball_aim_marker.visible = aim != null and UiSettings.is_shown(element)
	if aim == null:
		return
	ball_aim_marker.global_position = _on_court(aim)
	ball_aim_marker.set_spread(controller.get_aim_marker_spread(), player.global_position)
	ball_aim_marker.set_highlighted(controller.is_aim_marker_highlighted())


## `point` on the court's surface.
static func _on_court(point: Vector3) -> Vector3:
	return Vector3(point.x, 0.0, point.z)
