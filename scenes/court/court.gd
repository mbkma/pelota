## Tennis court regions (service boxes and singles halves) built from the court markers.
class_name Court
extends Node3D

enum CourtRegion {
	LEFT_FRONT_SERVICE_BOX,
	RIGHT_FRONT_SERVICE_BOX,
	LEFT_BACK_SERVICE_BOX,
	RIGHT_BACK_SERVICE_BOX,
	BACK_SINGLES_BOX,
	FRONT_SINGLES_BOX,
}

## Seconds after which a net struck by a ball hangs still again
const NET_REST_TIME: float = 2.0
## Match time (s) after which about two thirds of the wear of a match shows on the court
const WEAR_TIME: float = 2400.0

## Material of the net (see net.gdshader)
@export var net_material: ShaderMaterial
## How far (m) the net gives for each m/s of the ball that strikes it, at most
@export_range(0.0, 0.05, 0.001) var net_give: float = 0.011
@export_range(0.0, 1.0, 0.01, "suffix:m") var max_net_give: float = 0.3

## Seconds since a ball struck the net
var _strike_age: float = 0.0
## Court regions as rectangles on the ground (x, z)
var _court_regions: Dictionary[CourtRegion, Rect2] = {}

## Marks of balls and slides, the prints of the shoes, and the dust on a clay or grass court
@onready var marks: CourtMarks = $Marks
@onready var prints: CourtMarks = $Prints
@onready var dust: GroundDust = $Dust
@onready var _net_led_bars: NetLedBars = $NetLedBars


func _ready() -> void:
	_strike_age = NET_REST_TIME
	var front_left_box: Vector3 = $front_left_service_box.position
	var front_right_box: Vector3 = $front_right_service_box.position
	var back_left_box: Vector3 = $back_left_service_box.position
	var back_right_box: Vector3 = $back_right_service_box.position
	var half_length: float = absf($front_sideline.position.z)
	var field_width: float = 2.0 * absf(front_left_box.x)
	var box_size := Vector2(absf(back_left_box.x), absf(back_left_box.z))

	_court_regions = {
		CourtRegion.LEFT_FRONT_SERVICE_BOX: Rect2(_ground(front_left_box), box_size),
		CourtRegion.RIGHT_FRONT_SERVICE_BOX: Rect2(_ground(front_right_box), box_size),
		CourtRegion.LEFT_BACK_SERVICE_BOX: Rect2(_ground(back_left_box), box_size),
		CourtRegion.RIGHT_BACK_SERVICE_BOX: Rect2(_ground(back_right_box), box_size),
		CourtRegion.BACK_SINGLES_BOX:
		Rect2(-field_width / 2.0, $back_sideline.position.z, field_width, half_length),
		CourtRegion.FRONT_SINGLES_BOX: Rect2(-field_width / 2.0, 0.0, field_width, half_length),
	}


func _process(delta: float) -> void:
	_strike_age += delta
	net_material.set_shader_parameter(&"strike_age", _strike_age)
	if _strike_age > NET_REST_TIME:
		set_process(false)


## A ball landed at `at` with the velocity `impact` and `spin`.
func mark_bounce(at: Vector3, impact: Vector3, spin: Vector3) -> void:
	marks.add_ball_mark(at, impact, spin)
	dust.puff_bounce(at, impact)


## A shoe slides at `at`, the player running with `velocity`.
func mark_slide(at: Vector3, velocity: Vector3) -> void:
	marks.add_slide_mark(at, velocity)
	dust.puff_slide(at, velocity)


## Sweeps all marks away.
func sweep() -> void:
	marks.sweep()
	prints.sweep()


## Shows the court as after `seconds` of a match.
func wear_down(seconds: float) -> void:
	var surface: CourtSurface = CourtSurface.current
	var worn: float = 1.0 - exp(-seconds / WEAR_TIME)
	for material in surface.worn_materials:
		material.set_shader_parameter(&"wear", lerpf(surface.wear.x, surface.wear.y, worn))


## Lets the net give where a ball struck it at `point` with the velocity `impact`.
func shake_net(point: Vector3, impact: Vector3) -> void:
	var at: Vector3 = to_local(point)
	net_material.set_shader_parameter(&"strike_point", Vector2(at.x, at.y))
	net_material.set_shader_parameter(
		&"strike_push", clampf(impact.z * net_give, -max_net_give, max_net_give)
	)
	_strike_age = 0.0
	set_process(true)


## Lights the light bars at the net's ends red: a ball was called out.
func signal_fault() -> void:
	_net_led_bars.flash_fault()


## Turns the light bars at the net's ends off: the next serve comes.
func clear_fault() -> void:
	_net_led_bars.turn_off()


func is_ball_in_court_region(ball_position: Vector3, court_region: CourtRegion) -> bool:
	return _court_regions[court_region].has_point(_ground(ball_position))


## How far (m) the mark of a ball that lands on `ball_position` with the velocity `impact` and
## `spin` reaches into the region, over the nearest line; negative by how far it is out.
func line_margin(
	ball_position: Vector3, impact: Vector3, spin: Vector3, court_region: CourtRegion
) -> float:
	return BounceMark.new(ball_position, impact, spin).margin(_court_regions[court_region])


func _ground(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)
