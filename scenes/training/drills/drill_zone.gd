## A mat lying on the court as a target of a drill. It lights up when it is hit.
class_name DrillZone
extends MeshInstance3D

## Height (m) of the mat over the court
const THICKNESS: float = 0.012

@export var hit_color := Palette.AMBER
@export_range(0.1, 3.0, 0.05, "suffix:s") var flash_time: float = 0.9

var _tween: Tween

@onready var _material: ShaderMaterial = material_override
@onready var _color: Color = _material.get_shader_parameter(&"color")


## Lays the mat over `area` (x, z) of the court.
func cover(area: Rect2) -> void:
	var center: Vector2 = area.get_center()
	position = Vector3(center.x, THICKNESS, center.y)
	scale = Vector3(area.size.x, 1.0, area.size.y)
	_material.set_shader_parameter(&"size", area.size)


## Whether `point` of the court is on the mat.
func covers(point: Vector3) -> bool:
	return (
		absf(point.x - position.x) <= scale.x * 0.5 and absf(point.z - position.z) <= scale.z * 0.5
	)


func flash() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_show_flash, 1.0, 0.0, flash_time)


func _show_flash(share: float) -> void:
	_material.set_shader_parameter(&"color", _color.lerp(hit_color, share))
