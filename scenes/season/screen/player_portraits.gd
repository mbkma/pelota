## Takes the portraits of players for the newspaper: the player's model in a small world of its own,
## one player after the other. A portrait is taken once and kept.
class_name PlayerPortraits
extends SubViewport

const GROUP: StringName = &"player_portraits"
## Frames until the body before is gone and the model stands in its pose, and until it is drawn
const POSE_FRAMES: int = 6
const DRAW_FRAMES: int = 4

static var _portraits: Dictionary[PlayerData, Texture2D] = {}

## How far (m) the camera stands before the face
@export var distance: float = 1.15

## Pictures waiting for the portrait of their player
var _waiting: Dictionary[TextureRect, PlayerData] = {}
var _is_busy: bool = false

@onready var _model: Model = %Model
@onready var _camera: Camera3D = %Camera


## Shows the portrait of `player` in `picture`, as soon as it is taken.
func show_in(picture: TextureRect, player: PlayerData) -> void:
	_waiting.erase(picture)
	if _portraits.has(player):
		picture.texture = _portraits[player]
		return
	picture.texture = null
	# Nothing is drawn without a screen, as in the tests.
	if DisplayServer.get_name() == "headless":
		return
	_waiting[picture] = player
	if not _is_busy:
		_take_all()


func _take_all() -> void:
	_is_busy = true
	while not _waiting.is_empty():
		var player: PlayerData = _waiting.values()[0]
		if not _portraits.has(player):
			_portraits[player] = await _take(player)
		for picture: TextureRect in _waiting.keys():
			if not is_instance_valid(picture):
				_waiting.erase(picture)
			elif _waiting[picture] == player:
				picture.texture = _portraits[player]
				_waiting.erase(picture)
	_is_busy = false


func _take(player: PlayerData) -> Texture2D:
	_model.load_body(player.body)
	_model.load_appearance(player.appearance)
	_model.load_handedness(player.is_left_handed())
	for frame in POSE_FRAMES:
		await get_tree().process_frame
	var skeleton: Skeleton3D = _model.get_node(^"Body").get_node(^"%GeneralSkeleton")
	var head: Vector3 = (
		skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Head")).origin
	)
	var face: Vector3 = head + Vector3.UP * 0.06
	_camera.look_at_from_position(face + Vector3(0.25, 0.02, -1.0).normalized() * distance, face)
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for frame in DRAW_FRAMES:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	return ImageTexture.create_from_image(get_texture().get_image())
