## Camera for what happens beside the match (the handshake, the trophy): it stands
## where it is put and follows its subject like an operator, slowly coming closer.
class_name RitualCamera
extends Camera3D

## How quickly (1/s) it turns after its subject
@export_range(0.1, 20.0, 0.1) var follow_rate: float = 3.0
## Share of the picture's height it comes closer by each second
@export_range(0.0, 0.1, 0.005) var push_in: float = 0.012
## Distance (m) in front of and behind the subject that stays sharp
@export_range(0.1, 5.0, 0.1, "suffix:m") var focus_depth: float = 0.9

var _subjects: Array[Node3D] = []
var _aim_height: float = 1.2
var _picture: float = 2.0
var _aim: Vector3


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	if not current:
		set_process(false)
		return
	_picture *= 1.0 - push_in * delta
	_aim = _aim.lerp(_subject_point(), 1.0 - exp(-follow_rate * delta))
	_point()


## Takes its place at `from` and shows `subjects` (their middle, `aim_height` m above the ground)
## in a picture `picture` m high.
func show_from(from: Vector3, subjects: Array[Node3D], aim_height: float, picture: float) -> void:
	global_position = from
	_subjects = subjects
	_aim_height = aim_height
	_picture = picture
	_aim = _subject_point()
	_point()
	set_process(true)


func _subject_point() -> Vector3:
	var middle := Vector3.ZERO
	for subject in _subjects:
		middle += subject.get_global_transform_interpolated().origin / _subjects.size()
	return middle + Vector3.UP * _aim_height


func _point() -> void:
	var distance: float = global_position.distance_to(_aim)
	look_at(_aim)
	fov = rad_to_deg(2.0 * atan(_picture * 0.5 / distance))
	CameraFocus.focus(self, distance, focus_depth)
