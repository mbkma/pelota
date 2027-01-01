## A mod in the list of the mods menu: its name, whether something is wrong with it, and a switch.
class_name ModRow
extends HBoxContainer

signal selected
signal switched(is_on: bool)

@onready var _name_button: Button = %NameButton
@onready var _switch: CheckButton = %Switch


func _ready() -> void:
	_name_button.pressed.connect(selected.emit)
	_name_button.focus_entered.connect(selected.emit)
	_switch.toggled.connect(switched.emit)


func show_mod(mod: Mod) -> void:
	_name_button.text = mod.title()
	_switch.set_pressed_no_signal(mod.is_enabled)
	_switch.disabled = not mod.errors.is_empty()
	_switch.tooltip_text = tr("This mod has mistakes and cannot be used.") if mod.errors else ""
