## The graphic of the electronic line calling: shows where a ball landed that was called close to
## the line, in a drawn court with the path of the ball, first flying along with it and then from
## right above its mark, and by how much it was in or out.
class_name CloseCall
extends CanvasLayer

@export var recorder: PointRecorder
@export var enabled: bool = true
## A call is close if the ball was at most this far in or out.
@export_range(0.0, 0.3, 0.005, "suffix:m") var close_margin: float = 0.05
@export_group("Timing")
## Seconds of the flight shown before and after the bounce, and those it takes to show them
@export_range(0.05, 1.0, 0.05, "suffix:s") var flight_before: float = 0.45
@export_range(0.05, 1.0, 0.05, "suffix:s") var flight_after: float = 0.15
@export_range(0.5, 5.0, 0.1, "suffix:s") var flight_time: float = 1.5
## Seconds the camera takes from there to right above the mark, and the call stays
@export_range(0.1, 3.0, 0.1, "suffix:s") var zoom_time: float = 1.0
@export_range(0.5, 5.0, 0.1, "suffix:s") var hold_time: float = 1.9
@export_group("Camera")
## Where the camera flies along: how far (m) behind the ball and above it
@export var chase: Vector2 = Vector2(3.2, 1.3)
## How far (m) ahead of the ball it looks at most
@export_range(0.0, 5.0, 0.1, "suffix:m") var look_ahead: float = 1.5
## Height (m) it looks down on the mark from
@export_range(0.2, 3.0, 0.05, "suffix:m") var top_height: float = 0.62
@export_group("Colors")
@export var in_color: Color = Color(0.13, 0.62, 0.3)
@export var out_color: Color = Color(0.82, 0.12, 0.14)
## Materials of the drawn court, in the colors of the venue
@export var court_material: StandardMaterial3D
@export var surround_material: StandardMaterial3D

var _tween: Tween
## Path of the ball (x, y, z) around the bounce, and which way it flew
var _path: PackedVector3Array = []
var _landing: Vector3
var _heading: Vector3
var _chase_end: Transform3D

@onready var _camera: Camera3D = %Camera
@onready var _ball: MeshInstance3D = %Ball
@onready var _trail: MultiMeshInstance3D = %Trail
@onready var _mark: MeshInstance3D = %Mark
@onready var _call: PanelContainer = %Call
@onready var _call_label: Label = %CallLabel
@onready var _distance_label: Label = %DistanceLabel
@onready var _viewport: SubViewport = %Viewport


func _ready() -> void:
	var venue: Venue = GlobalGameData.venue()
	court_material.albedo_color = venue.drawn_court_color
	surround_material.albedo_color = venue.drawn_surround_color
	hide()


## Whether the call that ended the point (`report`) was close and its bounce is recorded.
func wants(report: PointReport) -> bool:
	return enabled and absf(report.line_margin) <= close_margin and _read(report)


func is_playing() -> bool:
	return _tween != null and _tween.is_running()


## Shows the last call `wants` was asked about.
func play() -> void:
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_call.hide()
	_fly(0.0)
	show()
	_tween = create_tween()
	_tween.tween_method(_fly, 0.0, 1.0, flight_time)
	_tween.tween_method(_zoom, 0.0, 1.0, zoom_time).set_trans(Tween.TRANS_CUBIC).set_ease(
		Tween.EASE_IN_OUT
	)
	_tween.parallel().tween_callback(_call.show).set_delay(zoom_time * 0.7)
	_tween.tween_interval(hold_time)


func stop() -> void:
	if _tween:
		_tween.kill()
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	hide()


## Takes the path of the ball from the recording and lays out the mark and the call.
func _read(report: PointReport) -> bool:
	var landing: PointRecorder.Bounce = null
	for bounce in recorder.bounces:
		if bounce.position.is_equal_approx(report.landing):
			landing = bounce
	if not landing:
		return false
	_path.clear()
	for frame in recorder.frames:
		var off: float = frame.time - landing.time
		if frame.ball != null and off > -flight_before and off < flight_after:
			_path.append((frame.ball as Transform3D).origin)
	if _path.size() < 4:
		return false
	_landing = landing.position
	_heading = Vector3(landing.velocity.x, 0.0, landing.velocity.z).normalized()
	var mark := BounceMark.new(landing.position, landing.velocity)
	_mark.position = Vector3(_landing.x, _mark.position.y, _landing.z)
	_mark.basis = (
		Basis.looking_at(_heading)
		* Basis.from_scale(Vector3(BounceMark.HALF_WIDTH, 1.0, mark.half_length))
	)
	var is_in: bool = report.line_margin >= 0.0
	_call_label.text = tr("IN") if is_in else tr("OUT")
	_distance_label.text = "%d mm" % maxi(roundi(absf(report.line_margin) * 1000.0), 1)
	(_call.get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color = (
		in_color if is_in else out_color
	)
	return true


## Shows the ball `share` of the way along its path, the camera behind it.
func _fly(share: float) -> void:
	var at: Vector3 = _point(share)
	_ball.show()
	_ball.position = at
	_mark.visible = share >= flight_before / (flight_before + flight_after)
	_draw_trail(share)
	var focus: Vector3 = at + (_landing - at).limit_length(look_ahead)
	_camera.look_at_from_position(focus - _heading * chase.x + Vector3.UP * chase.y, focus)
	_chase_end = _camera.transform


## Moves the camera `share` of the way from behind the ball to right above the mark.
func _zoom(share: float) -> void:
	var top := Transform3D(
		Basis.looking_at(Vector3.DOWN, _heading), _landing + Vector3.UP * top_height
	)
	_camera.transform = _chase_end.interpolate_with(top, share)
	# From above the ball and its path would cover the mark.
	_ball.visible = share < 0.3
	_trail.transparency = smoothstep(0.2, 0.7, share)


## A dense row of balls makes the path a tube.
func _draw_trail(share: float) -> void:
	var dots: MultiMesh = _trail.multimesh
	_trail.transparency = 0.0
	dots.visible_instance_count = int(share * dots.instance_count)
	for i in dots.visible_instance_count:
		dots.set_instance_transform(
			i, Transform3D(Basis.IDENTITY, _point(float(i) / dots.instance_count))
		)


## Point `share` of the way along the path; the bounce itself is a corner of it.
func _point(share: float) -> Vector3:
	var place: float = clampf(share, 0.0, 1.0) * (_path.size() - 1)
	var index: int = mini(floori(place), _path.size() - 2)
	var from: Vector3 = _path[index]
	var to: Vector3 = _path[index + 1]
	if from.y > _landing.y and (_landing - from).dot(_heading) > 0.0:
		if (to - _landing).dot(_heading) > 0.0:
			var first: float = from.distance_to(_landing)
			var corner: float = first / maxf(first + _landing.distance_to(to), 0.001)
			var part: float = place - index
			if part < corner:
				return from.lerp(_landing, part / corner)
			return _landing.lerp(to, (part - corner) / (1.0 - corner))
	return from.lerp(to, place - index)
