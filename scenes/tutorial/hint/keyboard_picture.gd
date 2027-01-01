## The keys of a keyboard the game is played with, and the mouse, doing what an InputHint asks for:
## keys go down and light up, and the mouse is pushed to where the shot is aimed. The keys are those
## of the layout picked in the input options (see KeyboardInput.Layout).
class_name KeyboardPicture
extends DevicePicture

## Way (px) the mouse goes at most
const MOUSE_WAY: float = 28.0
## Push from which a key for a direction is down
const KEY_PUSH: float = 0.35

@onready var _right: KeyCap = %RightKey
@onready var _left: KeyCap = %LeftKey
@onready var _forward: KeyCap = %ForwardKey
@onready var _back: KeyCap = %BackKey
@onready var _high: KeyCap = %HighKey
## By the buttons of the hint, without the mouse: topspin, slice, drop shot and lob
@onready var _stroke_keys: Array[KeyCap] = [%TopspinKey, %SliceKey, %DropKey, %LobKey]
@onready var _key_strokes: Control = %KeyStrokes
@onready var _mouse: Control = %Mouse
@onready var _mouse_buttons: Array[Control] = [%MouseLeft, %MouseRight]
@onready var _mouse_drop_key: KeyCap = %MouseDropKey
@onready var _mouse_lob_key: KeyCap = %MouseLobKey
@onready var _mouse_home: Vector2 = _mouse.position


func _has_mouse() -> bool:
	return KeyboardInput.get_layout() == KeyboardInput.Layout.KEYBOARD_AND_MOUSE


## The key for the button of the hint, null if it is one of the mouse.
func _stroke_key() -> KeyCap:
	if hint.button == InputHint.Shot.NONE:
		return null
	if not _has_mouse():
		return _stroke_keys[hint.button - 1]
	match hint.button:
		InputHint.Shot.DROP_SHOT:
			return _mouse_drop_key
		InputHint.Shot.LOB:
			return _mouse_lob_key
	return null


func _mark_used() -> void:
	var has_mouse: bool = _has_mouse()
	_mouse.visible = has_mouse
	_key_strokes.visible = not has_mouse
	_mouse_drop_key.visible = has_mouse
	_mouse_lob_key.visible = has_mouse
	var keys: Array[KeyCap] = [_high, _mouse_drop_key, _mouse_lob_key]
	keys.append_array(_stroke_keys)
	for key in keys:
		key.modulate = UNUSED
	var used: KeyCap = _stroke_key()
	if used:
		used.modulate = Color.WHITE
	if hint.is_high:
		_high.modulate = Color.WHITE
	var has_button: bool = hint.button != InputHint.Shot.NONE and not used
	_mouse.modulate = Color.WHITE if has_button or hint.aims else UNUSED
	var steers: bool = hint.move != InputHint.Move.NONE or (hint.aims and not has_mouse)
	for key: KeyCap in [_right, _left, _forward, _back]:
		key.modulate = Color.WHITE if steers else UNUSED


func _show(time: float) -> void:
	var has_mouse: bool = _has_mouse()
	var push: Vector2 = hint.move_at(time)
	if not has_mouse:
		push += hint.aim_at(time)
	_right.press = float(push.x > KEY_PUSH)
	_left.press = float(push.x < -KEY_PUSH)
	_forward.press = float(push.y > KEY_PUSH)
	_back.press = float(push.y < -KEY_PUSH)
	_high.press = hint.high_at(time)

	var press: float = hint.press_at(time)
	var used: KeyCap = _stroke_key()
	if used:
		used.press = press
	for i in _mouse_buttons.size():
		_mouse_buttons[i].modulate.a = press if not used and i == hint.button - 1 else 0.0
	_mouse.position = _mouse_home + Vector2(hint.aim_at(time).x, 0.0) * MOUSE_WAY
