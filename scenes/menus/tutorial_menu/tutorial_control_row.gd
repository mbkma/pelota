## A control in the tutorial (see TutorialMenu): its keyboard and gamepad buttons and what it does.
class_name TutorialControlRow
extends HBoxContainer

## Icon of one button
@export var icon_scene: PackedScene

@onready var _keyboard_icons: HBoxContainer = %KeyboardIcons
@onready var _separator: Label = %Separator
@onready var _gamepad_icons: HBoxContainer = %GamepadIcons
@onready var _description: Label = %Description


func show_control(control: TutorialControl) -> void:
	var uses_mouse: bool = (
		KeyboardInput.get_layout() == KeyboardInput.Layout.KEYBOARD_AND_MOUSE
		and not control.mouse_icons.is_empty()
	)
	_add_icons(_keyboard_icons, control.mouse_icons if uses_mouse else control.keyboard_icons)
	_add_icons(_gamepad_icons, control.gamepad_icons)
	_separator.visible = not control.gamepad_icons.is_empty()
	_description.text = control.description


func _add_icons(icons: HBoxContainer, textures: Array[Texture2D]) -> void:
	for texture in textures:
		var icon: TextureRect = icon_scene.instantiate()
		icon.texture = texture
		icons.add_child(icon)
	icons.visible = not textures.is_empty()
