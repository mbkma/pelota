## A gamepad doing what an InputHint asks for: the left stick tilts, the buttons and the left
## trigger go down and light up. The signs on the buttons are those of the gamepad connected.
class_name GamepadPicture
extends DevicePicture

## Way (px) the stick goes at most, and a button and a trigger
const STICK_WAY: float = 17.0
const BUTTON_WAY: float = 3.0
const TRIGGER_WAY: float = 13.0
const PRESSED_SCALE: float = 0.88

## Signs of the buttons A, X, Y and B
@export var xbox_signs: Array[Texture2D] = []
## The same buttons of a PlayStation gamepad
@export var playstation_signs: Array[Texture2D] = []

@onready var _stick: Control = %Stick
@onready var _stick_glow: Control = %StickGlow
## By the buttons of the hint: topspin, slice, drop shot and lob
@onready var _buttons: Array[TextureRect] = [%ButtonA, %ButtonX, %ButtonY, %ButtonB]
@onready var _glows: Array[Control] = [%GlowA, %GlowX, %GlowY, %GlowB]
@onready var _right_trigger: Control = %RightTrigger
@onready var _left_trigger: Control = %LeftTrigger
@onready var _trigger_labels: Array[Label] = [%RightTriggerLabel, %LeftTriggerLabel]
@onready var _stick_home: Vector2 = _stick.position
@onready var _button_homes: Array = _buttons.map(func(b: Control) -> Vector2: return b.position)
@onready var _trigger_home: float = _left_trigger.position.y


func _ready() -> void:
	super()
	Input.joy_connection_changed.connect(_show_signs.unbind(2))
	_show_signs()


func _show_signs() -> void:
	var pads: Array[int] = Input.get_connected_joypads()
	var pad_name: String = Input.get_joy_name(pads.back()).to_lower() if pads else ""
	var is_playstation: bool = false
	for word: String in ["playstation", "dualsense", "dualshock", "ps4", "ps5", "sony"]:
		is_playstation = is_playstation or word in pad_name
	for i in _buttons.size():
		_buttons[i].texture = (playstation_signs if is_playstation else xbox_signs)[i]
	_trigger_labels[0].text = "R2" if is_playstation else "RT"
	_trigger_labels[1].text = "L2" if is_playstation else "LT"


func _mark_used() -> void:
	for i in _buttons.size():
		_buttons[i].modulate = Color.WHITE if i == hint.button - 1 else UNUSED
	_right_trigger.modulate = UNUSED
	_left_trigger.modulate = Color.WHITE if hint.is_high else UNUSED
	var uses_stick: bool = hint.aims or hint.move != InputHint.Move.NONE
	_stick.modulate = Color.WHITE if uses_stick else UNUSED


func _show(time: float) -> void:
	var push: Vector2 = (hint.move_at(time) + hint.aim_at(time)).limit_length(1.0)
	_stick.position = _stick_home + Vector2(push.x, -push.y) * STICK_WAY
	_stick_glow.modulate.a = push.length()
	for i in _buttons.size():
		var press: float = hint.press_at(time) if i == hint.button - 1 else 0.0
		_buttons[i].position = _button_homes[i] + Vector2(0.0, BUTTON_WAY * press)
		_buttons[i].scale = Vector2.ONE * lerpf(1.0, PRESSED_SCALE, press)
		_glows[i].modulate.a = press
	var high: float = hint.high_at(time)
	_left_trigger.position.y = _trigger_home + TRIGGER_WAY * high
	_left_trigger.self_modulate = Color.WHITE.lerp(Palette.AMBER, high)
