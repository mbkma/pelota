## Shows the wind during a match, with an arrow the way it blows as seen on the screen, and the
## temperature. Hidden where neither wind nor heat matter.
class_name WeatherDisplay
extends PanelContainer

## Temperature (°C) from which it is shown without wind, too
@export var hot_temperature: float = 28.0
## Camera of the split view it is in; null for the whole screen
@export var view_camera: Camera3D

var _shown_wind: Vector3 = Vector3.ZERO

@onready var _wind_row: Control = %WindRow
@onready var _arrow: Control = %Arrow
@onready var _wind_label: Label = %WindLabel
@onready var _temperature_label: Label = %TemperatureLabel


func _ready() -> void:
	MatchConditions.current.changed.connect(_show_weather)
	_show_weather()


func _process(_delta: float) -> void:
	# The split views have displays of their own.
	if not view_camera:
		modulate.a = 0.0 if get_viewport().disable_3d else 1.0
	var camera: Camera3D = view_camera if view_camera else get_viewport().get_camera_3d()
	if not camera:
		return
	# Toward the right of the screen, and up the screen along the ground (see HumanController)
	var right: Vector3 = Vector3(camera.global_basis.x.x, 0.0, camera.global_basis.x.z).normalized()
	var up: Vector3 = Vector3.UP.cross(right)
	_arrow.rotation = Vector2(_shown_wind.dot(right), -_shown_wind.dot(up)).angle()


func _show_weather() -> void:
	var weather: MatchConditions = MatchConditions.current
	_shown_wind = weather.wind_now()
	_wind_row.visible = not weather.is_calm()
	_wind_label.text = "%d km/h" % roundi(_shown_wind.length() * 3.6)
	_temperature_label.text = "%d °C" % roundi(weather.temperature)
	visible = _wind_row.visible or weather.temperature >= hot_temperature
