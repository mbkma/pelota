## A key of a keyboard: it goes down and lights up (see KeyboardPicture).
class_name KeyCap
extends PanelContainer

## Way (px) the key goes down
const WAY: float = 5.0

## The key, by its place on a US keyboard; it is shown as the player's own keyboard has it there
@export var key: Key = KEY_A
@export var pressed_color := Palette.AMBER

var press: float = 0.0:
	set(value):
		press = value
		_style.bg_color = _color.lerp(pressed_color, press)
		_style.border_width_bottom = roundi(lerpf(_depth, 1.0, press))
		_style.expand_margin_top = -WAY * press
		_label.offset_top = WAY * 0.5 * press
		_label.offset_bottom = WAY * 0.5 * press
		_label.add_theme_color_override(&"font_color", Palette.CREAM.lerp(Palette.INK, press))

@onready var _label: Label = %Label
@onready var _style: StyleBoxFlat = get_theme_stylebox(&"panel").duplicate()
@onready var _color: Color = _style.bg_color
@onready var _depth: float = _style.border_width_bottom


func _ready() -> void:
	add_theme_stylebox_override(&"panel", _style)
	match key:
		KEY_SPACE:
			_label.text = "Space"
		_:
			var shown: Key = key
			if DisplayServer.get_name() != "headless":
				shown = DisplayServer.keyboard_get_label_from_physical(key)
			_label.text = OS.get_keycode_string(shown if shown else key)
